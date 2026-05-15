extends CanvasLayer

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func show_game_over() -> void:
	visible = true
	get_tree().paused = true
	$VBox/Sub.text = "Survived %d day(s). Siquijor Island remains cursed." % GameState.days_survived

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		get_tree().paused = false
		GameState.relics = 0
		GameState.level = 1
		GameState.xp = 0
		GameState.night_count = 0
		GameState.days_survived = 1
		GameState.hp_debuff = false
		GameState.inventory = {}
		get_tree().change_scene_to_file("res://scenes/world/world.tscn")
