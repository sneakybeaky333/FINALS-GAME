extends CharacterBody2D

const SPEED := 60.0
const MAX_HP := 200
const DAMAGE := 20
const ATTACK_RATE := 1.2
const XP_VALUE := 150

var hp := MAX_HP
var _attack_timer := 0.0

signal defeated

@onready var visual: Polygon2D = $Visual

func _ready() -> void:
	hp = MAX_HP

func _physics_process(delta: float) -> void:
	_attack_timer -= delta
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return
	var dir: Vector2 = (player.global_position - global_position).normalized()
	velocity = dir * SPEED
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body and body.is_in_group("player") and _attack_timer <= 0.0:
			body.take_damage(DAMAGE)
			_attack_timer = ATTACK_RATE

func take_damage(amount: int) -> void:
	hp -= amount
	if hp <= 0:
		defeated.emit()
		queue_free()
		return
	visual.color = Color(1, 0.6, 0.1)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		visual.color = Color(0.7, 0.1, 0.7)
