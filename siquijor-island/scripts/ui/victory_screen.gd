extends CanvasLayer

const VICTORY_SFX := preload("res://assets/sfx/win/Victory1.ogg")

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func show_victory() -> void:
	visible = true
	get_tree().paused = true
	_play_ui_sfx(VICTORY_SFX)

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		get_tree().paused = false
		GameState.reset_run()
		get_tree().change_scene_to_file("res://scenes/world/world.tscn")

func _play_ui_sfx(stream: AudioStream) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = -4.0
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
