extends Node2D

signal arrived

const SCATTER_TIME := 0.12
const START_SPEED := 110.0
const MAX_SPEED := 720.0
const ACCEL := 1800.0

var _target: Node2D = null
var _delay := 0.0
var _scatter_timer := SCATTER_TIME
var _velocity := Vector2.ZERO
var _homing_speed := START_SPEED

@onready var sprite: Sprite2D = $Sprite

func setup(
	texture: Texture2D,
	start_position: Vector2,
	target: Node2D,
	start_scale := Vector2.ONE,
	tint := Color.WHITE,
	delay := 0.0
) -> void:
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = start_scale
	sprite.modulate = tint
	global_position = start_position
	_target = target
	_delay = delay
	_velocity = Vector2(randf_range(-95.0, 95.0), randf_range(-140.0, -45.0))

func _process(delta: float) -> void:
	if _delay > 0.0:
		_delay -= delta
		global_position += _velocity * delta * 0.35
		_velocity = _velocity.lerp(Vector2.ZERO, delta * 7.0)
		return
	if _scatter_timer > 0.0:
		_scatter_timer -= delta
		global_position += _velocity * delta
		_velocity = _velocity.lerp(Vector2.ZERO, delta * 8.0)
		sprite.scale = sprite.scale.lerp(sprite.scale * 0.98, delta * 4.0)
		return
	if not is_instance_valid(_target):
		arrived.emit()
		queue_free()
		return
	var target_pos := _target.global_position
	var to_target: Vector2 = target_pos - global_position
	_homing_speed = minf(_homing_speed + ACCEL * delta, MAX_SPEED)
	if to_target.length() <= _homing_speed * delta + 8.0:
		global_position = target_pos
		arrived.emit()
		queue_free()
		return
	global_position += to_target.normalized() * _homing_speed * delta
	sprite.scale = sprite.scale.lerp(Vector2(0.8, 0.8), delta * 6.0)
