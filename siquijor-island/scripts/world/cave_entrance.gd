extends Area2D

const CAVE_ENTER_SFX := preload("res://assets/sfx/cave/when entry cave.ogg")
const MINECRAFT_FONT := preload("res://assets/fonts/Minecraft.ttf")
const ENTRANCE_TEXTURES := {
	"north": "res://assets/sprites/cave/entrance_slime.png",
	"east":  "res://assets/sprites/cave/entrance_generic.png",
	"south": "res://assets/sprites/cave/entrance_fire.png",
	"west":  "res://assets/sprites/cave/entrance_druid.png",
}

@export_enum("north", "east", "south", "west") var cave_id := "north"

@onready var visual: Polygon2D = _find_child_polygon()
@onready var label: Label = _find_child_label()

var _entering := false
var _player_inside: Node = null
var _entrance_sprite: Sprite2D = null

func _ready() -> void:
	var shape := _find_or_create_collision_shape()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(110, 90)
	shape.shape = rect
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_setup_entrance_sprite()
	_setup_label()
	_refresh()

func _setup_label() -> void:
	if label == null:
		return
	label.offset_left = -110.0
	label.offset_top = -100.0
	label.offset_right = 110.0
	label.offset_bottom = -60.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", MINECRAFT_FONT)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1, 1, 0.7, 1))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)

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

func _base_status() -> Dictionary:
	var world := get_node_or_null("/root/World")
	if world == null:
		return {"ready": true, "fences": 0, "spikes": 0}
	var bm := world.get_node_or_null("BuildingManager")
	if bm == null or not bm.has_method("base_build_status"):
		return {"ready": true, "fences": 0, "spikes": 0}
	return bm.base_build_status()

func _enter_cave(body: Node) -> void:
	if _entering:
		return
	if GameState.has_cleared_cave(cave_id):
		return
	if GameState.quest_step < 3:
		return
	_entering = true
	GameState.return_scene = "res://scenes/world/world.tscn"
	var world := get_node("/root/World")
	GameState.save_player(body)
	GameState.night_count = world._night_count
	GameState.current_cave_id = cave_id
	_play_global_sfx(CAVE_ENTER_SFX)
	get_tree().call_deferred("change_scene_to_file", "res://scenes/cave/cave.tscn")

func _setup_entrance_sprite() -> void:
	var path: String = ENTRANCE_TEXTURES.get(cave_id, ENTRANCE_TEXTURES["east"])
	if not ResourceLoader.exists(path):
		return
	if visual:
		visual.color = Color(0, 0, 0, 0)  # hide the box
	_entrance_sprite = Sprite2D.new()
	_entrance_sprite.texture = load(path)
	_entrance_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_entrance_sprite.scale = Vector2(2.0, 2.0)
	_entrance_sprite.z_index = 1
	add_child(_entrance_sprite)

func _refresh() -> void:
	if is_instance_valid(_entrance_sprite):
		# Show natural sprite colors; dim slightly if already cleared
		_entrance_sprite.modulate = Color.WHITE
	elif visual:
		var theme := GameState.cave_theme_color(cave_id)
		visual.color = theme if not GameState.has_cleared_cave(cave_id) else theme.darkened(0.45)
	if label:
		if GameState.has_cleared_cave(cave_id):
			label.text = "%s CAVE\nCLEARED" % GameState.cave_display_name(cave_id).to_upper()
		else:
			if _player_inside and GameState.quest_step < 3:
				var hint := ""
				match GameState.quest_step:
					0: hint = "Gather resources first!"
					1: hint = "Build your base first!"
					2: hint = "Survive the night first!"
				label.text = "%s CAVE\n%s" % [GameState.cave_display_name(cave_id).to_upper(), hint]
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
