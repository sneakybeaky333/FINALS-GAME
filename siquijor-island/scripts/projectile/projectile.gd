extends Area2D

const LIFETIME := 2.0

var damage := 10
var friendly := true
var _velocity := Vector2.ZERO
var _timer := 0.0
var _hit_radius := 6.0
var _has_hit := false

@onready var player_visual: CanvasItem = $PlayerVisual
@onready var enemy_visual: Sprite2D = $EnemyVisual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func set_enemy_sprite(texture: Texture2D, region: Rect2, visual_scale := Vector2.ONE) -> void:
	enemy_visual.texture = texture
	enemy_visual.region_enabled = true
	enemy_visual.region_rect = region
	enemy_visual.scale = visual_scale

func set_hit_radius(radius: float) -> void:
	_hit_radius = radius
	var circle := collision_shape.shape as CircleShape2D
	if circle:
		collision_shape.shape = circle.duplicate()
		circle = collision_shape.shape as CircleShape2D
		circle.radius = radius

func launch(direction: Vector2, speed: float) -> void:
	player_visual.visible = friendly
	enemy_visual.visible = not friendly
	_velocity = direction * speed
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	position += _velocity * delta
	if not friendly:
		_check_precise_player_hit()
	_timer += delta
	if _timer >= LIFETIME:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if _has_hit:
		return
	if friendly and body.is_in_group("player"):
		return
	if not friendly and body.is_in_group("enemies"):
		return
	if friendly:
		if body.is_in_group("structures"):
			return
		if body.has_method("take_damage"):
			body.take_damage(damage)
		elif body is CollisionObject2D and not body.is_in_group("player"):
			queue_free()
			return
	else:
		if body.is_in_group("player"):
			if _precise_player_hit(body) and body.has_method("take_damage"):
				_has_hit = true
				body.take_damage(damage)
			else:
				return
		elif body is CollisionObject2D and not body.is_in_group("enemies"):
			queue_free()
			return
	queue_free()

func _check_precise_player_hit() -> void:
	if _has_hit:
		return
	for body in get_overlapping_bodies():
		var body_2d := body as Node2D
		if body_2d and body_2d.is_in_group("player") and _precise_player_hit(body_2d):
			if body_2d.has_method("take_damage"):
				_has_hit = true
				body_2d.take_damage(damage)
			queue_free()
			return

func _precise_player_hit(player_body: Node2D) -> bool:
	var player_radius := 8.0
	if player_body.has_method("get_projectile_hurt_radius"):
		player_radius = float(player_body.get_projectile_hurt_radius())
	return global_position.distance_to(player_body.global_position) <= _hit_radius + player_radius
