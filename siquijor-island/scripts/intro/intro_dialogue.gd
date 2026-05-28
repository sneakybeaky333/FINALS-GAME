extends Control

const DialogueLibrary := preload("res://scripts/dialogue/dialogue_library.gd")
const DATA_PATH := "res://data/intro/intro_sequence.json"
const DEFAULT_WORLD_SCENE := "res://scenes/world/world.tscn"

@onready var dialogue_box: CanvasLayer = $DialogueBox
@onready var fade: ColorRect = $Fade

var _world_scene := DEFAULT_WORLD_SCENE

func _ready() -> void:
	var data: Dictionary = DialogueLibrary.load_sequences(DATA_PATH)
	_world_scene = String(data.get("world_scene", DEFAULT_WORLD_SCENE))
	fade.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 0.0, 0.35)
	await tween.finished
	await dialogue_box.play_sequence(DialogueLibrary.sequence(data, "dialogue"))
	GameState.mark_intro_seen()
	GameState.queue_intro_objective()
	tween = create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tween.finished
	get_tree().change_scene_to_file(_world_scene)
