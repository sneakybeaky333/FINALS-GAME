extends Node2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const BULLET_SPEED := 500.0
const GUN_OFFSET := 16.0
const TOOL_OFFSET := 20.0
const SWING_TIME := 0.22
const SWING_RADIUS_BOOST := 8.0
const SWING_WINDUP_RATIO := 0.22
const TOOL_AXE_REGION := Rect2(0, 0, 16, 16)
const TOOL_PICKAXE_REGION := Rect2(16, 0, 16, 16)

var fire_rate := 0.3
var damage := 10
var extra_projectiles := 0
var _cooldown := 0.0
var _swinging := false
var _swing_elapsed := 0.0
var _swing_dir := Vector2.RIGHT
var _swing_base_angle := 0.0
var _swing_side := 1.0

@onready var gun_visual: Sprite2D = $GunVisual
@onready var tool_visual: Sprite2D = $ToolVisual

func _process(delta: float) -> void:
	_cooldown -= delta
	if _swinging:
		_update_tool_swing(delta)
	_update_visuals()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _cooldown <= 0.0:
		_fire()
		_cooldown = fire_rate

func _fire() -> void:
	var base_dir := (get_global_mouse_position() - global_position).normalized()
	_spawn_bullet(base_dir)
	for i in extra_projectiles:
		var spread := deg_to_rad(10.0 * (i + 1))
		_spawn_bullet(base_dir.rotated(spread))
		_spawn_bullet(base_dir.rotated(-spread))

func _spawn_bullet(dir: Vector2) -> void:
	var bullet := PROJECTILE_SCENE.instantiate()
	get_tree().root.add_child(bullet)
	bullet.global_position = global_position + dir * GUN_OFFSET
	bullet.damage = damage
	bullet.launch(dir, BULLET_SPEED)

func play_tool_action(resource_type: int, target_global_position: Vector2) -> void:
	var region := _tool_region_for_resource(resource_type)
	if region == Rect2():
		return
	_swinging = true
	_swing_elapsed = 0.0
	gun_visual.visible = false
	tool_visual.visible = true
	tool_visual.region_rect = region
	_swing_dir = (target_global_position - global_position).normalized()
	if _swing_dir == Vector2.ZERO:
		_swing_dir = Vector2.RIGHT
	_swing_base_angle = _swing_dir.angle()
	_swing_side = 1.0 if _swing_dir.x >= 0.0 else -1.0
	_apply_swing_pose(0.0)

func _update_visuals() -> void:
	var dir := (get_global_mouse_position() - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	if not _swinging:
		gun_visual.visible = true
		tool_visual.visible = false
	gun_visual.position = dir * GUN_OFFSET
	gun_visual.rotation = dir.angle()

func _update_tool_swing(delta: float) -> void:
	_swing_elapsed += delta
	var t: float = minf(_swing_elapsed / SWING_TIME, 1.0)
	_apply_swing_pose(t)
	if t >= 1.0:
		_finish_tool_action()

func _apply_swing_pose(t: float) -> void:
	var start_angle: float = _swing_base_angle + _swing_side * deg_to_rad(155.0)
	var impact_angle: float = _swing_base_angle - _swing_side * deg_to_rad(20.0)
	var end_angle: float = _swing_base_angle - _swing_side * deg_to_rad(70.0)
	var swing_angle: float = 0.0
	if t < SWING_WINDUP_RATIO:
		var prep: float = t / SWING_WINDUP_RATIO
		swing_angle = lerp_angle(start_angle + _swing_side * deg_to_rad(18.0), start_angle, prep)
	else:
		var strike: float = (t - SWING_WINDUP_RATIO) / (1.0 - SWING_WINDUP_RATIO)
		var eased: float = 1.0 - pow(1.0 - strike, 3.0)
		swing_angle = lerp_angle(start_angle, impact_angle, eased)
		if strike > 0.72:
			var recover: float = (strike - 0.72) / 0.28
			swing_angle = lerp_angle(impact_angle, end_angle, recover)
	var radius: float = TOOL_OFFSET + sin(t * PI) * SWING_RADIUS_BOOST
	tool_visual.position = Vector2.RIGHT.rotated(swing_angle) * radius
	tool_visual.rotation = swing_angle + _swing_side * deg_to_rad(135.0)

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
	tool_visual.visible = false
	gun_visual.visible = true
