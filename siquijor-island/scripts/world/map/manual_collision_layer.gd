@tool
extends TileMapLayer

func _ready() -> void:
	if not Engine.is_editor_hint():
		visible = false
