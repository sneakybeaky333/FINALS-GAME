extends CharacterBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const SPEED := 55.0
const MAX_HP := 220
const DAMAGE := 25
const ATTACK_RATE := 1.5
const BULLET_SPEED := 255.0
const FAN_RATE := 1.35
const RING_RATE := 3.2
const SHOOT_RANGE := 420.0
const FAN_SPREAD := 0.55
const FAN_COUNT := 5
const RING_COUNT := 10
const WALK_REGIONS := [
	Rect2(0, 64, 64, 64),
	Rect2(64, 64, 64, 64),
	Rect2(128, 64, 64, 64),
	Rect2(192, 64, 64, 64),
	Rect2(256, 64, 64, 64),
]
const ATTACK_REGION := Rect2(320, 64, 64, 64)
const ANIM_STEP := 0.18
const ATTACK_POSE_TIME := 0.24

var hp := MAX_HP
var _attack_timer := 0.0
var _target_wall: StaticBody2D = null
var _anim_timer := 0.0
var _anim_index := 0
var _attack_pose_timer := 0.0
var _fan_timer := 0.55
var _ring_timer := 1.7

signal phase1_defeated

@onready var visual: Sprite2D = $Visual

func _ready() -> void:
	add_to_group("enemies")
	hp = MAX_HP
	visual.region_rect = WALK_REGIONS[_anim_index]

func _physics_process(delta: float) -> void:
	_advance_anim(delta)
	_attack_timer -= delta
	_fan_timer -= delta
	_ring_timer -= delta
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return

	if is_instance_valid(_target_wall):
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_show_attack_pose()
			_target_wall.take_damage(DAMAGE)
			_attack_timer = ATTACK_RATE
		if global_position.distance_to(_target_wall.global_position) > 80.0:
			_target_wall = null
	else:
		var to_player: Vector2 = player.global_position - global_position
		var dir: Vector2 = to_player.normalized()
		velocity = dir * SPEED
		move_and_slide()
		if to_player.length() <= SHOOT_RANGE and _fan_timer <= 0.0:
			_fire_aimed_fan(dir)
			_fan_timer = FAN_RATE
		if _ring_timer <= 0.0:
			_fire_ring()
			_ring_timer = RING_RATE
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			var collider := col.get_collider()
			if is_instance_valid(collider) and collider.is_in_group("structures"):
				_target_wall = collider as StaticBody2D
				break

func take_damage(amount: int) -> void:
	hp -= amount
	if hp <= 0:
		phase1_defeated.emit()
		call_deferred("queue_free")
		return
	visual.modulate = Color(1.0, 0.18, 0.12, 1.0)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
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

func _fire_aimed_fan(direction: Vector2) -> void:
	_show_attack_pose()
	if direction == Vector2.ZERO:
		return
	var base_angle := direction.angle()
	for i in FAN_COUNT:
		var t := 0.0 if FAN_COUNT == 1 else float(i) / float(FAN_COUNT - 1)
		var angle := lerpf(-FAN_SPREAD, FAN_SPREAD, t) + base_angle
		_spawn_bullet(Vector2.RIGHT.rotated(angle))

func _fire_ring() -> void:
	_show_attack_pose()
	for i in RING_COUNT:
		var angle := TAU * float(i) / float(RING_COUNT)
		_spawn_bullet(Vector2.RIGHT.rotated(angle))

func _spawn_bullet(direction: Vector2) -> void:
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + direction * 18.0
	bullet.damage = 14
	bullet.friendly = false
	bullet.launch(direction, BULLET_SPEED)
