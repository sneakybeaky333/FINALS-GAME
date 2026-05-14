extends CanvasLayer

func _ready() -> void:
	visible = false

func show_victory() -> void:
	visible = true
	get_tree().paused = true

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/world/world.tscn")
