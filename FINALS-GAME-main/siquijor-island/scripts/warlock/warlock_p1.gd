extends CharacterBody2D

const SPEED := 55.0
const MAX_HP := 500
const DAMAGE := 25
const ATTACK_RATE := 1.5

var hp := MAX_HP
var _attack_timer := 0.0
var _target_wall: StaticBody2D = null

signal phase1_defeated

@onready var visual: Polygon2D = $Visual

func _ready() -> void:
	hp = MAX_HP

func _physics_process(delta: float) -> void:
	_attack_timer -= delta
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return

	if is_instance_valid(_target_wall):
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_target_wall.take_damage(DAMAGE)
			_attack_timer = ATTACK_RATE
		if global_position.distance_to(_target_wall.global_position) > 80.0:
			_target_wall = null
	else:
		var dir: Vector2 = (player.global_position - global_position).normalized()
		velocity = dir * SPEED
		move_and_slide()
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
		queue_free()
		return
	visual.color = Color(1, 0.5, 0.1)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		visual.color = Color(0.6, 0.0, 0.8)
