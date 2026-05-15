extends Area2D

const LIFETIME := 2.0

var damage := 10
var friendly := true
var _velocity := Vector2.ZERO
var _timer := 0.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func launch(direction: Vector2, speed: float) -> void:
	_velocity = direction * speed
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	position += _velocity * delta
	_timer += delta
	if _timer >= LIFETIME:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if friendly and body.is_in_group("player"):
		return
	if not friendly and not body.is_in_group("player"):
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()
