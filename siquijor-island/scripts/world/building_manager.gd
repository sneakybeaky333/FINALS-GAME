extends Node2D

const CELL_SIZE := 32
const BASE_RADIUS := 320.0
const TENT_CLEAR_RADIUS := 110.0
const PLAYER_CLEAR_RADIUS := 28.0
const OPEN_BUILD_SFX := preload("res://assets/sfx/build and inventory/when you open build or inventory.mp3")
const FENCE_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/fences.png")
const SPIKES_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/spikes.png")
# slots: 0=fence H, 1=fence V, 2=spikes
const TYPE_TEXTURES := {
	0: FENCE_TEXTURE,
	1: FENCE_TEXTURE,
	2: SPIKES_TEXTURE,
}
const TYPE_REGIONS := {
	0: Rect2(0,  0, 32, 32),  # fence horizontal
	1: Rect2(32, 0, 32, 32),  # fence vertical
	2: Rect2(0,  0, 32, 32),  # spikes
}
const TYPE_ROTATIONS := {
	0: 0.0,
	1: 0.0,
	2: 0.0,
}

var build_radius := BASE_RADIUS
var _active := false
var _selected_type: int = 0
var _placed_cells: Dictionary = {}
var _ghost: Sprite2D = null
var _grid_canvas: Node2D = null

const STRUCTURE_SCENE := preload("res://scenes/buildings/structure.tscn")
const TYPE_NAMES := ["Fence H", "Fence V", "Spikes"]

signal build_mode_changed(active: bool, type_name: String, details: String)

func _ready() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
	_create_ghost()
	_create_grid()
	call_deferred("_connect_inventory_changed")

func _create_grid() -> void:
	_grid_canvas = Node2D.new()
	_grid_canvas.z_index = -10
	_grid_canvas.visible = false
	add_child(_grid_canvas)
	_grid_canvas.draw.connect(_draw_grid)

func _draw_grid() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var cam_pos := camera.global_position
	var half := vp_size * 0.5 / camera.zoom
	var left   := int(floor((cam_pos.x - half.x) / CELL_SIZE)) * CELL_SIZE
	var top    := int(floor((cam_pos.y - half.y) / CELL_SIZE)) * CELL_SIZE
	var right  := int(ceil( (cam_pos.x + half.x) / CELL_SIZE)) * CELL_SIZE
	var bottom := int(ceil( (cam_pos.y + half.y) / CELL_SIZE)) * CELL_SIZE
	var line_col := Color(1.0, 0.15, 0.15, 0.35)
	var x := left
	while x <= right:
		_grid_canvas.draw_line(Vector2(x, top), Vector2(x, bottom), line_col, 1.0)
		x += CELL_SIZE
	var y := top
	while y <= bottom:
		_grid_canvas.draw_line(Vector2(left, y), Vector2(right, y), line_col, 1.0)
		y += CELL_SIZE
	# Highlight the hovered cell
	var snapped := _snap(get_global_mouse_position())
	var cell_tl := snapped - Vector2(CELL_SIZE, CELL_SIZE) * 0.5
	var highlight := Color(1.0, 0.2, 0.2, 0.55)
	_grid_canvas.draw_rect(Rect2(cell_tl, Vector2(CELL_SIZE, CELL_SIZE)), highlight, false, 2.0)

func _create_ghost() -> void:
	_ghost = Sprite2D.new()
	_ghost.centered = true
	_ghost.region_enabled = true
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost.scale = Vector2(1.0, 1.0)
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
	_ghost.rotation = TYPE_ROTATIONS[_selected_type]

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("build_toggle"):
		_active = !_active
		_ghost.visible = _active
		_grid_canvas.visible = _active
		if _active:
			_play_ui_sfx(OPEN_BUILD_SFX)
		_emit_build_mode_changed()

	if not _active:
		return

	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_selected_type = (_selected_type + 1) % 3
			_update_ghost_sprite()
			_emit_build_mode_changed()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_selected_type = (_selected_type - 1 + 3) % 3
			_update_ghost_sprite()
			_emit_build_mode_changed()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_try_place()
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if not _try_demolish():
				_active = false
				_ghost.visible = false
				_grid_canvas.visible = false
				_emit_build_mode_changed()
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _active and _grid_canvas != null:
		_grid_canvas.queue_redraw()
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
	structure.structure_type = 0 if _selected_type < 2 else 1
	get_parent().add_child(structure)
	structure.global_position = snapped_pos
	if _selected_type < 2:
		structure.call_deferred("set_orientation", _selected_type)
	var cell := Vector2i((snapped_pos / CELL_SIZE).floor())
	_placed_cells[cell] = structure
	structure.tree_exiting.connect(_on_structure_removed.bind(cell))
	call_deferred("_update_fence_connections_around", cell)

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
		1: { "wood": 2 },
		2: { "wood": 1, "rock": 2 },
	}[_selected_type]

func _emit_build_mode_changed() -> void:
	build_mode_changed.emit(_active, TYPE_NAMES[_selected_type], _build_details())

func _build_details() -> String:
	var cost := _get_cost()
	var player := get_tree().get_first_node_in_group("player")
	var inventory := player.get_node_or_null("Inventory") if player else null
	var cost_parts: Array[String] = []
	var have_parts: Array[String] = []
	for item in ["wood", "rock", "herb"]:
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
		structure.set_fence_connections(
			_has_structure_at(check_cell + Vector2i.LEFT),
			_has_structure_at(check_cell + Vector2i.RIGHT),
			_has_structure_at(check_cell + Vector2i.UP),
			_has_structure_at(check_cell + Vector2i.DOWN)
		)

func _has_structure_at(cell: Vector2i) -> bool:
	var structure: Node = _placed_cells.get(cell)
	return is_instance_valid(structure) and structure.structure_type == 0

const BASE_FENCE_REQUIRED := 12
const BASE_SPIKE_REQUIRED := 2

func base_build_status() -> Dictionary:
	var fences := 0
	var spikes := 0
	for cell in _placed_cells:
		var s: Node = _placed_cells[cell]
		if not is_instance_valid(s):
			continue
		if s.structure_type == 0:
			fences += 1
		elif s.structure_type == 1:
			spikes += 1
	return {
		"fences": fences,
		"spikes": spikes,
		"ready": fences >= BASE_FENCE_REQUIRED and spikes >= BASE_SPIKE_REQUIRED,
	}

func _try_demolish() -> bool:
	var snapped_pos := _snap(get_global_mouse_position())
	var cell := Vector2i((snapped_pos / CELL_SIZE).floor())
	var structure: Node = _placed_cells.get(cell)
	if not is_instance_valid(structure):
		return false
	# Refund half the cost
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var inventory := player.get_node_or_null("Inventory")
		if inventory:
			var cost: Dictionary = _get_cost_for_type(structure.structure_type)
			for item in cost:
				inventory.add_item(item, int(cost[item] * 0.5))
	structure.queue_free()
	return true

func _get_cost_for_type(type: int) -> Dictionary:
	# type here is structure_type (0=fence, 1=spikes)
	return {
		0: { "wood": 2 },
		1: { "wood": 1, "rock": 2 },
	}[type]

func expand_radius(amount: float) -> void:
	build_radius += amount

func sync_radius_from_state() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
