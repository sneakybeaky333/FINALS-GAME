extends Node2D

const CELL_SIZE := 32
const BASE_RADIUS := 320.0
const TENT_CLEAR_RADIUS := 110.0
const PLAYER_CLEAR_RADIUS := 28.0
const OPEN_BUILD_SFX := preload("res://assets/sfx/build and inventory/when you open build or inventory.mp3")
const FENCE_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/fences.png")
const SPIKES_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/spikes.png")
const TYPE_TEXTURES := {
	0: FENCE_TEXTURE,
	1: FENCE_TEXTURE,
	2: FENCE_TEXTURE,
	3: SPIKES_TEXTURE,
}
const TYPE_REGIONS := {
	0: Rect2(0, 0, 32, 32),
	1: Rect2(32, 0, 32, 32),
	2: Rect2(64, 0, 32, 32),
	3: Rect2(0, 0, 32, 32),
}

var build_radius := BASE_RADIUS
var _active := false
var _selected_type: int = 0
var _placed_cells: Dictionary = {}
var _ghost: Sprite2D = null

const STRUCTURE_SCENE := preload("res://scenes/buildings/structure.tscn")
const TYPE_NAMES := ["Fence", "Gate", "Barbed Wire", "Spikes"]

signal build_mode_changed(active: bool, type_name: String, details: String)

func _ready() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
	_create_ghost()
	call_deferred("_connect_inventory_changed")

func _create_ghost() -> void:
	_ghost = Sprite2D.new()
	_ghost.centered = true
	_ghost.region_enabled = true
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost.z_index = 20
	_update_ghost_sprite()
	_ghost.modulate = Color(0.4, 1.0, 0.4, 0.65)
	_ghost.visible = false
	add_child(_ghost)

func _update_ghost_sprite() -> void:
	if _ghost == null:
		return
	_ghost.texture = TYPE_TEXTURES[_selected_type]
	_ghost.region_rect = TYPE_REGIONS[_selected_type]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_toggle"):
		_active = !_active
		_ghost.visible = _active
		if _active:
			_play_ui_sfx(OPEN_BUILD_SFX)
		_emit_build_mode_changed()

	if not _active:
		return

	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_selected_type = (_selected_type + 1) % 4
			_update_ghost_sprite()
			_emit_build_mode_changed()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_selected_type = (_selected_type - 1 + 4) % 4
			_update_ghost_sprite()
			_emit_build_mode_changed()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_try_place()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_active = false
			_ghost.visible = false
			_emit_build_mode_changed()

func _process(_delta: float) -> void:
	if not _active:
		return
	var snapped_pos := _snap(get_global_mouse_position())
	_ghost.global_position = snapped_pos
	var valid := _is_valid(snapped_pos) and _can_afford_selected()
	_ghost.modulate = Color(0.4, 1.0, 0.4, 0.65) if valid else Color(1.0, 0.3, 0.3, 0.65)

func _snap(pos: Vector2) -> Vector2:
	var cell := Vector2i((pos / CELL_SIZE).floor())
	return Vector2(cell) * CELL_SIZE + Vector2(CELL_SIZE, CELL_SIZE) * 0.5

func _is_valid(world_pos: Vector2) -> bool:
	var cell := Vector2i((world_pos / CELL_SIZE).floor())
	if _placed_cells.has(cell):
		return false
	if world_pos.length() < TENT_CLEAR_RADIUS:
		return false
	var player := get_tree().get_first_node_in_group("player")
	if player and world_pos.distance_to(player.global_position) < PLAYER_CLEAR_RADIUS:
		return false
	return world_pos.distance_to(Vector2.ZERO) <= build_radius

func _try_place() -> void:
	var snapped_pos := _snap(get_global_mouse_position())
	if not _is_valid(snapped_pos):
		return
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return
	var inventory := player.get_node("Inventory")
	var cost := _get_cost()
	for item in cost:
		if not inventory.has_item(item, cost[item]):
			return
	for item in cost:
		inventory.remove_item(item, cost[item])
	_emit_build_mode_changed()
	var structure := STRUCTURE_SCENE.instantiate()
	structure.structure_type = _selected_type
	get_parent().add_child(structure)
	structure.global_position = snapped_pos
	var cell := Vector2i((snapped_pos / CELL_SIZE).floor())
	_placed_cells[cell] = structure
	structure.tree_exiting.connect(_on_structure_removed.bind(cell))
	_update_fence_connections_around(cell)

func _can_afford_selected() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return false
	var inventory := player.get_node_or_null("Inventory")
	if not inventory:
		return false
	var cost := _get_cost()
	for item in cost:
		if not inventory.has_item(item, cost[item]):
			return false
	return true

func _get_cost() -> Dictionary:
	return {
		0: { "wood": 2 },
		1: { "wood": 3 },
		2: { "wood": 2, "rock": 1 },
		3: { "wood": 1, "rock": 2 },
	}[_selected_type]

func _emit_build_mode_changed() -> void:
	build_mode_changed.emit(_active, TYPE_NAMES[_selected_type], _build_details())

func _build_details() -> String:
	var cost := _get_cost()
	var player := get_tree().get_first_node_in_group("player")
	var inventory := player.get_node_or_null("Inventory") if player else null
	var cost_parts: Array[String] = []
	var have_parts: Array[String] = []
	for item in ["wood", "rock", "metal", "herb"]:
		if cost.has(item):
			cost_parts.append("%d %s" % [cost[item], item])
			var have: int = inventory.get_count(item) if inventory else 0
			have_parts.append("%s %d" % [item, have])
	if cost_parts.is_empty():
		return ""
	return "Needs: %s | You: %s" % [", ".join(cost_parts), ", ".join(have_parts)]

func _connect_inventory_changed() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return
	var inventory := player.get_node_or_null("Inventory")
	if inventory and not inventory.inventory_changed.is_connected(_on_inventory_changed):
		inventory.inventory_changed.connect(_on_inventory_changed)

func _on_inventory_changed() -> void:
	if _active:
		_emit_build_mode_changed()

func _play_ui_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = -3.0
	get_tree().root.add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _on_structure_removed(cell: Vector2i) -> void:
	if _placed_cells.get(cell) == null:
		return
	_placed_cells.erase(cell)
	_update_fence_connections_around(cell)

func _update_fence_connections_around(cell: Vector2i) -> void:
	var neighbor_offsets: Array[Vector2i] = [
		Vector2i.ZERO,
		Vector2i.LEFT,
		Vector2i.RIGHT,
		Vector2i.UP,
		Vector2i.DOWN,
	]
	for offset: Vector2i in neighbor_offsets:
		var check_cell: Vector2i = cell + offset
		var structure: Node = _placed_cells.get(check_cell)
		if not is_instance_valid(structure) or not structure.has_method("set_fence_connections"):
			continue
		var has_horizontal := _has_structure_at(check_cell + Vector2i.LEFT) or _has_structure_at(check_cell + Vector2i.RIGHT)
		var has_vertical := _has_structure_at(check_cell + Vector2i.UP) or _has_structure_at(check_cell + Vector2i.DOWN)
		structure.set_fence_connections(has_horizontal, has_vertical)

func _has_structure_at(cell: Vector2i) -> bool:
	var structure: Node = _placed_cells.get(cell)
	return is_instance_valid(structure)

func expand_radius(amount: float) -> void:
	build_radius += amount

func sync_radius_from_state() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
