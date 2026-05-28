extends Control

const INTRO_SCENE := "res://scenes/intro/intro_video.tscn"
const WORLD_SCENE := "res://scenes/world/world.tscn"

@onready var title: Label = $Root/Title
@onready var menu: VBoxContainer = $Root/Menu
@onready var play_button: Button = $Root/Menu/PlayButton

var _time := 0.0

func _ready() -> void:
	menu.visible = true
	play_button.grab_focus()

func _process(delta: float) -> void:
	_time += delta
	title.modulate.a = lerpf(0.9, 1.0, (sin(_time * 1.2) + 1.0) * 0.5)

func _on_play_button_pressed() -> void:
	GameState.start_new_game()
	var target := INTRO_SCENE if GameState.should_play_intro() else WORLD_SCENE
	get_tree().change_scene_to_file(target)
