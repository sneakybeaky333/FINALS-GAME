extends Control

const DialogueLibrary := preload("res://scripts/dialogue/dialogue_library.gd")
const DATA_PATH := "res://data/intro/intro_sequence.json"
const DEFAULT_WORLD_SCENE := "res://scenes/world/world.tscn"

const BAREK_FRAMES := [
	"res://assets/sprites/characters/barek_talking1.png",
	"res://assets/sprites/characters/barek_talking2.png",
	"res://assets/sprites/characters/barek_talking3.png",
	"res://assets/sprites/characters/barek_talking4.png",
]
const ENTENG_FRAMES := [
	"res://assets/sprites/characters/enteng_talking1.png",
	"res://assets/sprites/characters/enteng_talking2.png",
]

const SPRITE_SCALE := Vector2(4.0, 4.0)
const DIM_MODULATE := Color(0.35, 0.35, 0.35, 1.0)
const ACTIVE_MODULATE := Color(1.0, 1.0, 1.0, 1.0)

@onready var dialogue_box: CanvasLayer = $DialogueBox
@onready var fade: ColorRect = $Fade
@onready var stage: Control = $Stage

var _barek_sprite: AnimatedSprite2D = null
var _enteng_sprite: AnimatedSprite2D = null
var _world_scene := DEFAULT_WORLD_SCENE

func _ready() -> void:
	var data: Dictionary = DialogueLibrary.load_sequences(DATA_PATH)
	_world_scene = String(data.get("world_scene", DEFAULT_WORLD_SCENE))
	_build_character_sprites()
	dialogue_box.speaker_changed.connect(_on_speaker_changed)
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

func _build_character_sprites() -> void:
	var viewport_size := get_viewport_rect().size
	var center_y := viewport_size.y * 0.38   # upper-center, above dialogue box

	# Barek — left side
	_barek_sprite = AnimatedSprite2D.new()
	_barek_sprite.sprite_frames = _make_frames(BAREK_FRAMES, 8.0)
	_barek_sprite.animation = "talking"
	_barek_sprite.scale = SPRITE_SCALE
	_barek_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_barek_sprite.position = Vector2(viewport_size.x * 0.2, center_y)
	_barek_sprite.modulate = DIM_MODULATE
	_barek_sprite.play("talking")
	stage.add_child(_barek_sprite)

	# Enteng — right side, flipped to face left
	_enteng_sprite = AnimatedSprite2D.new()
	_enteng_sprite.sprite_frames = _make_frames(ENTENG_FRAMES, 5.0)
	_enteng_sprite.animation = "talking"
	_enteng_sprite.scale = SPRITE_SCALE
	_enteng_sprite.flip_h = true
	_enteng_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_enteng_sprite.position = Vector2(viewport_size.x * 0.8, center_y)
	_enteng_sprite.modulate = DIM_MODULATE
	_enteng_sprite.play("talking")
	stage.add_child(_enteng_sprite)

func _make_frames(paths: Array, fps: float) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation("talking")
	sf.set_animation_speed("talking", fps)
	sf.set_animation_loop("talking", true)
	for path in paths:
		if ResourceLoader.exists(path):
			sf.add_frame("talking", load(path))
	return sf

func _on_speaker_changed(speaker: String) -> void:
	var is_barek := speaker == "Barek"
	var is_enteng := speaker.begins_with("Wizard") or speaker == "Enteng"
	_barek_sprite.modulate = ACTIVE_MODULATE if is_barek else DIM_MODULATE
	_enteng_sprite.modulate = ACTIVE_MODULATE if is_enteng else DIM_MODULATE
