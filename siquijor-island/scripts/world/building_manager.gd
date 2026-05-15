extends Node2D

const CELL_SIZE := 32
const BASE_RADIUS := 320.0

var build_radius := BASE_RADIUS
var _active := false
var _selected_type: int = 0
var _placed_cells: Dictionary = {}
var _ghost: Polygon2D = null

const STRUCTURE_SCENE := preload("res://scenes/buildings/structure.tscn")
const TYPE_NAMES := ["Fence", "Gate", "Barbed Wire", "Spikes"]

signal build_mode_changed(active: bool, type_name: String)

func _ready() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
	_create_ghost()

func _create_ghost() -> void:
	_ghost = Polygon2D.new()
	_ghost.polygon = PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)])
	_ghost.color = Color(0.4, 1.0, 0.4, 0.5)
	_ghost.visible = false
	add_child(_ghost)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_toggle"):
		_active = !_active
		_ghost.visible = _active
		build_mode_changed.emit(_active, TYPE_NAMES[_selected_type])

	if not _active:
		return

	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_selected_type = (_selected_type + 1) % 4
			build_mode_changed.emit(_active, TYPE_NAMES[_selected_type])
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_selected_type = (_selected_type - 1 + 4) % 4
			build_mode_changed.emit(_active, TYPE_NAMES[_selected_type])
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_try_place()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_active = false
			_ghost.visible = false
			build_mode_changed.emit(false, TYPE_NAMES[_selected_type])

func _process(_delta: float) -> void:
	if not _active:
		return
	var snapped := _snap(get_global_mouse_position())
	_ghost.global_position = snapped
	var valid := _is_valid(snapped)
	_ghost.color = Color(0.4, 1.0, 0.4, 0.5) if valid else Color(1.0, 0.3, 0.3, 0.5)

func _snap(pos: Vector2) -> Vector2:
	var cell := Vector2i((pos / CELL_SIZE).floor())
	return Vector2(cell) * CELL_SIZE + Vector2(CELL_SIZE, CELL_SIZE) * 0.5

func _is_valid(world_pos: Vector2) -> bool:
	var cell := Vector2i((world_pos / CELL_SIZE).floor())
	if _placed_cells.has(cell):
		return false
	return world_pos.distance_to(Vector2.ZERO) <= build_radius

func _try_place() -> void:
	var snapped := _snap(get_global_mouse_position())
	if not _is_valid(snapped):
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
	var structure := STRUCTURE_SCENE.instantiate()
	structure.structure_type = _selected_type
	get_parent().add_child(structure)
	structure.global_position = snapped
	var cell := Vector2i((snapped / CELL_SIZE).floor())
	_placed_cells[cell] = structure

func _get_cost() -> Dictionary:
	return {
		0: { "wood": 2 },
		1: { "wood": 3 },
		2: { "wood": 2, "rock": 1 },
		3: { "wood": 1, "rock": 2 },
	}[_selected_type]

func expand_radius(amount: float) -> void:
	build_radius += amount

func sync_radius_from_state() -> void:
	build_radius = BASE_RADIUS + GameState.build_radius_bonus
