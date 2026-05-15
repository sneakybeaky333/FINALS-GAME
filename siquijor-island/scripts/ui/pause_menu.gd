extends CanvasLayer

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	$VBox/Resume.pressed.connect(_on_resume_pressed)
	$VBox/Quit.pressed.connect(_on_quit_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if get_tree().paused and not visible:
			return
		visible = !visible
		get_tree().paused = visible

func _on_resume_pressed() -> void:
	visible = false
	get_tree().paused = false

func _on_quit_pressed() -> void:
	get_tree().paused = false
	GameState.relics = 0
	GameState.level = 1
	GameState.xp = 0
	GameState.night_count = 0
	GameState.days_survived = 1
	GameState.hp_debuff = false
	GameState.inventory = {}
	get_tree().change_scene_to_file("res://scenes/world/world.tscn")
