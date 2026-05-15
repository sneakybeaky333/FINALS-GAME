extends CharacterBody2D

const MAX_HP := 180
const BULLET_SPEED := 280.0
const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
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
	_start_spiral_loop()
	_start_aoe_loop()

func _process(delta: float) -> void:
	_advance_anim(delta)

func _start_spiral_loop() -> void:
	while is_instance_valid(self):
		await get_tree().create_timer(2.5).timeout
		if not is_instance_valid(self): return
		_fire_spiral()

func _start_aoe_loop() -> void:
	while is_instance_valid(self):
		await get_tree().create_timer(4.0).timeout
		if not is_instance_valid(self): return
		await _do_aoe()

func _fire_spiral() -> void:
	_show_attack_pose()
	var count := 8
	for i in count:
		var angle := (TAU / count) * i + (_phase_timer * 2.0)
		var dir := Vector2(cos(angle), sin(angle))
		var bullet := PROJECTILE_SCENE.instantiate()
		get_parent().add_child(bullet)
		bullet.global_position = global_position
		bullet.damage = 15
		bullet.friendly = false
		bullet.launch(dir, BULLET_SPEED)
	_phase_timer += 0.4

func _do_aoe() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not player: return
	_aoe_warning.global_position = player.global_position
	_aoe_warning.visible = true
	await get_tree().create_timer(1.2).timeout
	if not is_instance_valid(self): return
	_show_attack_pose()
	_aoe_warning.visible = false
	ray.target_position = ray.to_local(player.global_position)
	ray.force_raycast_update()
	var blocked: bool = ray.is_colliding() and ray.get_collider() != null and ray.get_collider().is_in_group("pillars")
	if not blocked:
		player.take_damage(35)

func take_damage(amount: int) -> void:
	hp -= amount
	if hp <= 0:
		defeated.emit()
		call_deferred("queue_free")
		return
	visual.modulate = Color(1, 0.6, 0.0)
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
