extends Area2D

@export_enum("north", "east", "south", "west") var cave_id := "north"

@onready var visual: Polygon2D = _find_child_polygon()
@onready var label: Label = _find_child_label()

func _ready() -> void:
	var shape := _find_or_create_collision_shape()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 48)
	shape.shape = rect
	body_entered.connect(_on_body_entered)
	_refresh()

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if GameState.has_cleared_cave(cave_id):
		return
	GameState.return_scene = "res://scenes/world/world.tscn"
	var world := get_node("/root/World")
	GameState.save_player(body)
	GameState.night_count = world._night_count
	GameState.current_cave_id = cave_id
	get_tree().change_scene_to_file("res://scenes/cave/cave.tscn")

func _refresh() -> void:
	var theme := GameState.cave_theme_color(cave_id)
	if visual:
		visual.color = theme if not GameState.has_cleared_cave(cave_id) else theme.darkened(0.45)
	if label:
		if GameState.has_cleared_cave(cave_id):
			label.text = "%s CAVE\nCLEARED" % GameState.cave_display_name(cave_id).to_upper()
		else:
			label.text = "%s CAVE [%s]" % [
				GameState.cave_display_name(cave_id).to_upper(),
				GameState.cave_short_code(cave_id)
			]

func _find_or_create_collision_shape() -> CollisionShape2D:
	for child in get_children():
		if child is CollisionShape2D:
			return child
	var shape := CollisionShape2D.new()
	add_child(shape)
	return shape

func _find_child_polygon() -> Polygon2D:
	for child in get_children():
		if child is Polygon2D:
			return child
	return null

func _find_child_label() -> Label:
	for child in get_children():
		if child is Label:
			return child
	return null
