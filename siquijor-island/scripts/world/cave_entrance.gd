extends Area2D

const CAVE_ENTER_SFX := preload("res://assets/sfx/cave/when entry cave.ogg")

@export_enum("north", "east", "south", "west") var cave_id := "north"

@onready var visual: Polygon2D = _find_child_polygon()
@onready var label: Label = _find_child_label()

var _entering := false
var _player_inside: Node = null

func _ready() -> void:
	var shape := _find_or_create_collision_shape()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 48)
	shape.shape = rect
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh()

func _process(_delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		_enter_cave(_player_inside)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = body
	_refresh()

func _on_body_exited(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		_refresh()

func _enter_cave(body: Node) -> void:
	if _entering:
		return
	if GameState.has_cleared_cave(cave_id):
		return
	_entering = true
	GameState.return_scene = "res://scenes/world/world.tscn"
	var world := get_node("/root/World")
	GameState.save_player(body)
	GameState.night_count = world._night_count
	GameState.current_cave_id = cave_id
	_play_global_sfx(CAVE_ENTER_SFX)
	get_tree().call_deferred("change_scene_to_file", "res://scenes/cave/cave.tscn")

func _refresh() -> void:
	var theme := GameState.cave_theme_color(cave_id)
	if visual:
		visual.color = theme if not GameState.has_cleared_cave(cave_id) else theme.darkened(0.45)
	if label:
		if GameState.has_cleared_cave(cave_id):
			label.text = "%s CAVE\nCLEARED" % GameState.cave_display_name(cave_id).to_upper()
		else:
			var action := "\n[E] Enter" if _player_inside else ""
			label.text = "%s CAVE [%s]%s" % [
				GameState.cave_display_name(cave_id).to_upper(),
				GameState.cave_short_code(cave_id),
				action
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

func _play_global_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = -3.0
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
