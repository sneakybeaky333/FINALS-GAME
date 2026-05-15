extends Area2D

const LIFETIME := 2.0

var damage := 10
var friendly := true
var _velocity := Vector2.ZERO
var _timer := 0.0

@onready var player_visual: CanvasItem = $PlayerVisual
@onready var enemy_visual: Sprite2D = $EnemyVisual

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func launch(direction: Vector2, speed: float) -> void:
	player_visual.visible = friendly
	enemy_visual.visible = not friendly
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
	if not friendly and body.is_in_group("enemies"):
		return
	if friendly:
		if body.has_method("take_damage"):
			body.take_damage(damage)
		elif body is CollisionObject2D and not body.is_in_group("player"):
			queue_free()
			return
	else:
		if body.is_in_group("player"):
			if body.has_method("take_damage"):
				body.take_damage(damage)
		elif body is CollisionObject2D and not body.is_in_group("enemies"):
			queue_free()
			return
	queue_free()
