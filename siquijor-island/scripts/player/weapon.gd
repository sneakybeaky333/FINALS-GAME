extends Node2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const GUNSHOT_SFX := preload("res://assets/sfx/gun/gunshot.mp3")
const BULLET_SPEED := 500.0
const GUN_OFFSET := 16.0
const SWING_TIME := 0.24
const TOOL_SWING_RADIUS := 27.0
const TOOL_SWING_SIDE_OFFSET := 8.0
const TOOL_SWING_START_ANGLE := deg_to_rad(-118.0)
const TOOL_SWING_IMPACT_ANGLE := deg_to_rad(52.0)
const TOOL_SWING_RECOVER_ANGLE := deg_to_rad(82.0)
const TOOL_OUTWARD_ROTATION := deg_to_rad(135.0) + PI
const TOOL_AXE_REGION := Rect2(0, 0, 16, 16)
const TOOL_PICKAXE_REGION := Rect2(16, 0, 16, 16)

const MAX_AMMO := 7
const RELOAD_TIME := 1.5

var fire_rate := 0.3
var damage := 10
var extra_projectiles := 0
var controls_locked := false
var _cooldown := 0.0
var _swinging := false
var _swing_elapsed := 0.0
var _swing_dir := Vector2.RIGHT
var _swing_side := 1.0
var _ammo := MAX_AMMO
var _reloading := false
var _reload_elapsed := 0.0

@onready var gun_visual: Sprite2D = $GunVisual
@onready var tool_pivot: Node2D = $ToolPivot
@onready var tool_visual: Sprite2D = $ToolPivot/ToolVisual

func _process(delta: float) -> void:
	_cooldown -= delta
	if controls_locked:
		if _swinging:
			_finish_tool_action()
		_update_visuals()
		return

	# Reload tick
	if _reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= RELOAD_TIME:
			_reloading = false
			_reload_elapsed = 0.0
			_ammo = MAX_AMMO
			_notify_hud()
		_update_visuals()
		return

	# R to reload manually
	if Input.is_action_just_pressed("reload") and _ammo < MAX_AMMO:
		_start_reload()

	if _swinging:
		_update_tool_swing(delta)
	_update_visuals()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _cooldown <= 0.0 and not _is_build_mode_active():
		if _ammo <= 0:
			_start_reload()
		else:
			_fire()
			_cooldown = fire_rate

func _is_build_mode_active() -> bool:
	var world := get_tree().get_first_node_in_group("world_root")
	if world == null:
		return false
	var bm := world.get_node_or_null("BuildingManager")
	return bm != null and bool(bm.get("_active"))

func _start_reload() -> void:
	if _reloading or _ammo >= MAX_AMMO:
		return
	_reloading = true
	_reload_elapsed = 0.0
	_notify_hud()

func _fire() -> void:
	var base_dir := (get_global_mouse_position() - global_position).normalized()
	_spawn_bullet(base_dir)
	for i in extra_projectiles:
		var spread := deg_to_rad(10.0 * (i + 1))
		_spawn_bullet(base_dir.rotated(spread))
		_spawn_bullet(base_dir.rotated(-spread))
	_ammo -= 1
	_notify_hud()
	_play_gunshot()

func _notify_hud() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("update_ammo"):
		hud.update_ammo(_ammo, MAX_AMMO, _reloading)

func _play_gunshot() -> void:
	var sfx := AudioStreamPlayer.new()
	sfx.stream = GUNSHOT_SFX
	sfx.volume_db = -6.0
	sfx.pitch_scale = randf_range(0.92, 1.08)
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _spawn_bullet(dir: Vector2) -> void:
	var bullet := PROJECTILE_SCENE.instantiate()
	get_tree().root.add_child(bullet)
	bullet.global_position = global_position + dir * GUN_OFFSET
	var actual_damage := damage
	var p := get_parent()
	if p and p.get("adrenaline") == true and float(p.hp) / float(p.MAX_HP) < 0.3:
		actual_damage = int(actual_damage * 1.5)
	bullet.damage = actual_damage
	bullet.launch(dir, BULLET_SPEED)

func play_tool_action(resource_type: int, target_global_position: Vector2) -> void:
	var region := _tool_region_for_resource(resource_type)
	if region == Rect2():
		return
	_swinging = true
	_swing_elapsed = 0.0
	gun_visual.visible = false
	tool_pivot.visible = true
	tool_visual.region_rect = region
	_swing_dir = (target_global_position - global_position).normalized()
	if _swing_dir == Vector2.ZERO:
		_swing_dir = Vector2.RIGHT
	_swing_side = 1.0 if _swing_dir.x >= 0.0 else -1.0
	tool_visual.flip_h = false
	tool_visual.flip_v = _swing_side < 0.0
	_apply_swing_pose(0.0)

func _update_visuals() -> void:
	var dir := (get_global_mouse_position() - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	if not _swinging:
		gun_visual.visible = true
		tool_pivot.visible = false
	gun_visual.position = dir * GUN_OFFSET
	gun_visual.rotation = dir.angle()
	gun_visual.flip_h = false
	gun_visual.flip_v = dir.x < 0.0

func _update_tool_swing(delta: float) -> void:
	_swing_elapsed += delta
	var t: float = minf(_swing_elapsed / SWING_TIME, 1.0)
	_apply_swing_pose(t)
	if t >= 1.0:
		_finish_tool_action()

func _apply_swing_pose(t: float) -> void:
	var swing_angle: float
	if t < 0.78:
		var strike_t := t / 0.78
		var eased := 1.0 - pow(1.0 - strike_t, 3.0)
		swing_angle = lerp_angle(TOOL_SWING_START_ANGLE, TOOL_SWING_IMPACT_ANGLE, eased)
	else:
		var recover_t := (t - 0.78) / 0.22
		var eased_recover := recover_t * recover_t * (3.0 - 2.0 * recover_t)
		swing_angle = lerp_angle(TOOL_SWING_IMPACT_ANGLE, TOOL_SWING_RECOVER_ANGLE, eased_recover)
	tool_pivot.position = Vector2(_swing_side * TOOL_SWING_SIDE_OFFSET, 0.0)
	tool_pivot.rotation = swing_angle * _swing_side
	tool_visual.position = Vector2(_swing_side * TOOL_SWING_RADIUS, 0.0)
	tool_visual.rotation = _swing_side * TOOL_OUTWARD_ROTATION
	tool_visual.flip_h = false
	tool_visual.flip_v = _swing_side < 0.0

func _tool_region_for_resource(resource_type: int) -> Rect2:
	match resource_type:
		0:
			return TOOL_AXE_REGION
		1, 4:
			return TOOL_PICKAXE_REGION
		_:
			return Rect2()

func _finish_tool_action() -> void:
	_swinging = false
	_swing_elapsed = 0.0
	tool_pivot.visible = false
	gun_visual.visible = true
