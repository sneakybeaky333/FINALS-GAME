extends CharacterBody2D

const MAX_HP := 180
const BULLET_SPEED := 280.0
const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const FIREBALL_TEXTURE := preload("res://assets/imported/fireball_sprites.png")
const FIREBALL_REGIONS := [
	Rect2(0, 0, 16, 16),
	Rect2(16, 0, 16, 16),
	Rect2(32, 0, 16, 16),
	Rect2(48, 0, 16, 16),
]
const FIREBALL_SCALE := Vector2(2.8, 2.8)
const FIREBALL_HIT_RADIUS := 5.5
const WALK_REGIONS := [
	Rect2(0, 64, 64, 64),
	Rect2(64, 64, 64, 64),
	Rect2(128, 64, 64, 64),
	Rect2(192, 64, 64, 64),
	Rect2(256, 64, 64, 64),
]
const ATTACK_REGION := Rect2(320, 64, 64, 64)
const ANIM_STEP := 0.18
const ATTACK_POSE_TIME := 0.3

var hp := MAX_HP
var _phase_timer := 0.0
var _aoe_warning: Polygon2D = null
var _anim_timer := 0.0
var _anim_index := 0
var _attack_pose_timer := 0.0
var _dead := false
var _attack_index := 0

signal defeated

@onready var visual: Sprite2D = $Visual
@onready var ray: RayCast2D = $RayCast2D

func _ready() -> void:
	add_to_group("enemies")
	hp = MAX_HP
	visual.region_rect = WALK_REGIONS[_anim_index]
	_aoe_warning = Polygon2D.new()
	_aoe_warning.color = Color(1, 0.3, 0.0, 0.35)
	_aoe_warning.polygon = PackedVector2Array([
		Vector2(-60, -60), Vector2(60, -60), Vector2(60, 60), Vector2(-60, 60)
	])
	_aoe_warning.visible = false
	add_child(_aoe_warning)
	_start_attack_cycle()
	_start_aoe_loop()

func _process(delta: float) -> void:
	_advance_anim(delta)

func _start_attack_cycle() -> void:
	await _wait(1.0)
	while _is_active():
		match _attack_index % 4:
			0:
				await _attack_void_spiral()
			1:
				await _attack_prismatic_ring()
			2:
				await _attack_fan_bursts()
			_:
				await _attack_orbit_burst()
		_attack_index += 1
		await _wait(0.85 if _is_enraged() else 1.2)

func _start_aoe_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(6.0).timeout
		if not _is_active():
			return
		await _do_aoe()

func _attack_void_spiral() -> void:
	if not _is_active() or get_parent() == null:
		return
	_show_attack_pose()
	var volleys := 3 if _is_enraged() else 2
	var count := 10 if _is_enraged() else 8
	for volley in volleys:
		for i in count:
			var angle := (TAU / count) * i + _phase_timer + (volley * 0.24)
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED, 15)
		_phase_timer += 0.34
		var still_active := await _wait(0.24)
		if not still_active:
			return

func _attack_prismatic_ring() -> void:
	if not _is_active() or get_parent() == null:
		return
	_show_attack_pose()
	var count := 16 if _is_enraged() else 12
	for i in count:
		var angle := (TAU / count) * i + _phase_timer
		var color_index := i % FIREBALL_REGIONS.size()
		_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.82, 17, color_index, global_position, true)
	_phase_timer += 0.45
	await _wait(0.34)

func _attack_fan_bursts() -> void:
	if not _is_active() or get_parent() == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	var waves := 4 if _is_enraged() else 3
	var shots := 7 if _is_enraged() else 5
	var spread := deg_to_rad(52.0 if _is_enraged() else 40.0)
	for wave in waves:
		if not _is_active() or not is_instance_valid(player):
			return
		_show_attack_pose()
		var base_dir: Vector2 = (player.global_position - global_position).normalized()
		if base_dir == Vector2.ZERO:
			base_dir = Vector2.DOWN
		var base_angle := base_dir.angle()
		for i in shots:
			var t := 0.0 if shots == 1 else float(i) / float(shots - 1)
			var angle := base_angle - spread * 0.5 + spread * t
			var color_index := (wave + i) % FIREBALL_REGIONS.size()
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 1.05, 16, color_index, global_position, true)
		_spawn_projectile(base_dir.rotated((0.28 if wave % 2 == 0 else -0.28)), BULLET_SPEED * 0.9, 12)
		var still_active := await _wait(0.38)
		if not still_active:
			return

func _attack_orbit_burst() -> void:
	if not _is_active() or get_parent() == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	var count := 12 if _is_enraged() else 8
	var radius := 58.0
	_show_attack_pose()
	for i in count:
		if not _is_active() or not is_instance_valid(player):
			return
		var angle := (TAU / count) * i + _phase_timer
		var spawn_pos := global_position + Vector2(cos(angle), sin(angle)) * radius
		var dir: Vector2 = (player.global_position - spawn_pos).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2(cos(angle), sin(angle))
		var color_index := (i + 1) % FIREBALL_REGIONS.size()
		_spawn_projectile(dir, BULLET_SPEED * 0.72, 18, color_index, spawn_pos, true)
	_phase_timer += 0.35
	await _wait(0.45)

func _spawn_projectile(direction: Vector2, speed: float, damage_amount := 15, fireball_index := -1, spawn_position := Vector2.ZERO, use_spawn_position := false) -> void:
	if direction == Vector2.ZERO or get_parent() == null:
		return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = spawn_position if use_spawn_position else global_position
	bullet.damage = damage_amount
	bullet.friendly = false
	if fireball_index >= 0 and bullet.has_method("set_enemy_sprite"):
		var region: Rect2 = FIREBALL_REGIONS[fireball_index % FIREBALL_REGIONS.size()]
		bullet.set_enemy_sprite(FIREBALL_TEXTURE, region, FIREBALL_SCALE)
		if bullet.has_method("set_hit_radius"):
			bullet.set_hit_radius(FIREBALL_HIT_RADIUS)
	bullet.launch(direction.normalized(), speed)

func _do_aoe() -> void:
	if not _is_active():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	_aoe_warning.global_position = player.global_position
	_aoe_warning.visible = true
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(1.2).timeout
	if not _is_active() or not is_instance_valid(player):
		return
	_show_attack_pose()
	_aoe_warning.visible = false
	ray.target_position = ray.to_local(player.global_position)
	ray.force_raycast_update()
	var blocked: bool = ray.is_colliding() and ray.get_collider() != null and ray.get_collider().is_in_group("pillars")
	if not blocked:
		player.take_damage(35)

func take_damage(amount: int) -> void:
	if _dead:
		return
	hp -= amount
	if hp <= 0:
		_dead = true
		defeated.emit()
		call_deferred("queue_free")
		return
	visual.modulate = Color(1.0, 0.18, 0.12, 1.0)
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.1).timeout
	if _is_active():
		visual.modulate = Color.WHITE

func _advance_anim(delta: float) -> void:
	if _attack_pose_timer > 0.0:
		_attack_pose_timer -= delta
		if _attack_pose_timer <= 0.0:
			visual.region_rect = WALK_REGIONS[_anim_index]
		return
	_anim_timer += delta
	if _anim_timer < ANIM_STEP:
		return
	_anim_timer = 0.0
	_anim_index = (_anim_index + 1) % WALK_REGIONS.size()
	visual.region_rect = WALK_REGIONS[_anim_index]

func _show_attack_pose() -> void:
	_attack_pose_timer = ATTACK_POSE_TIME
	visual.region_rect = ATTACK_REGION

func _wait(seconds: float) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	await tree.create_timer(seconds).timeout
	return _is_active()

func _is_enraged() -> bool:
	return hp <= MAX_HP * 0.5

func _is_active() -> bool:
	return is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion() and not _dead
