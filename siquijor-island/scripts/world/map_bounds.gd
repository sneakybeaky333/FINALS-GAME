extends Node2D

const HALF := 900.0
const THICKNESS := 64.0
const WORLD_COLLISION_LAYER := 2

func _ready() -> void:
	_make_wall(Vector2(0, -HALF - THICKNESS / 2), Vector2(HALF * 2 + THICKNESS * 2, THICKNESS))
	_make_wall(Vector2(0,  HALF + THICKNESS / 2), Vector2(HALF * 2 + THICKNESS * 2, THICKNESS))
	_make_wall(Vector2(-HALF - THICKNESS / 2, 0), Vector2(THICKNESS, HALF * 2 + THICKNESS * 2))
	_make_wall(Vector2( HALF + THICKNESS / 2, 0), Vector2(THICKNESS, HALF * 2 + THICKNESS * 2))

func _make_wall(pos: Vector2, size: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = WORLD_COLLISION_LAYER
	wall.collision_mask = 0
	wall.position = pos
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	wall.add_child(shape)
	add_child(wall)
