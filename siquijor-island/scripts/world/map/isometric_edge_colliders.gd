extends TileMapLayer

const BLOCKER_SOURCE_ID := 0
const BLOCKER_ATLAS_COORDS := Vector2i.ZERO
const ICE_ATLAS_COORDS := [
	Vector2i(0, 2),
	Vector2i(1, 2),
	Vector2i(2, 2),
	Vector2i(3, 2),
	Vector2i(4, 2),
]

@export var source_map_path: NodePath = NodePath("../TileMapLayer")

func _ready() -> void:
	call_deferred("_build_edge_colliders")

func _build_edge_colliders() -> void:
	clear()

	var source_map := get_node_or_null(source_map_path) as TileMapLayer
	if source_map == null:
		source_map = self

	var filled_tiles := source_map.get_used_cells()
	for filled_tile: Vector2i in filled_tiles:
		if source_map.get_cell_source_id(filled_tile) == BLOCKER_SOURCE_ID and source_map.get_cell_atlas_coords(filled_tile) in ICE_ATLAS_COORDS:
			set_cell(filled_tile, BLOCKER_SOURCE_ID, BLOCKER_ATLAS_COORDS)

		for neighbor: Vector2i in source_map.get_surrounding_cells(filled_tile):
			if source_map.get_cell_source_id(neighbor) == -1 and get_cell_source_id(neighbor) == -1:
				set_cell(neighbor, BLOCKER_SOURCE_ID, BLOCKER_ATLAS_COORDS)
