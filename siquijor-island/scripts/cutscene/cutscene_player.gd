extends Control

const MINECRAFT_FONT := preload("res://assets/fonts/Minecraft.ttf")
const VOICES := {
	"mc":      "res://assets/sfx/voice/mc voice.mp3",
	"warlock": "res://assets/sfx/voice/Warlock boss.mp3",
	"enteng":  "res://assets/sfx/voice/1st cave.mp3",
}
const CHAR_DELAY := 0.028

@export var data_path: String = ""

@onready var video_player: VideoStreamPlayer = $VideoPlayer
@onready var speaker_label: Label = $Subtitles/SpeakerLabel
@onready var text_label: Label = $Subtitles/TextLabel
@onready var fade: ColorRect = $Fade
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

var _clips: Array = []
var _next_scene: String = ""
var _clip_index := 0
var _typewriter_active := false

func _ready() -> void:
	if data_path.is_empty():
		return
	var text := FileAccess.get_file_as_string(data_path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return
	_clips = data.get("clips", [])
	_next_scene = String(data.get("next_scene", ""))
	video_player.finished.connect(_on_clip_finished)
	MusicManager.stop(0.5)
	fade.modulate.a = 1.0
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 0.0, 0.4)
	await t.finished
	_play_clip(_clip_index)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_advance()

func _advance() -> void:
	if not video_player.is_playing():
		return
	# Skip typewriter first if still typing
	if _typewriter_active:
		_typewriter_active = false
		return
	video_player.stop()
	_on_clip_finished()

func _play_clip(index: int) -> void:
	if index >= _clips.size():
		_finish()
		return
	var clip: Dictionary = _clips[index]
	var video_path: String = clip.get("video", "")
	var speaker: String = clip.get("speaker", "")
	var subtitle: String = clip.get("text", "")
	var voice_key: String = clip.get("voice", "")

	if video_path.is_empty() or not ResourceLoader.exists(video_path):
		_clip_index += 1
		_play_clip(_clip_index)
		return

	# Stop voice on transition clips (no speaker)
	if voice_key.is_empty():
		voice_player.stop()

	video_player.stream = load(video_path)
	speaker_label.text = speaker
	speaker_label.visible = not speaker.is_empty()
	text_label.text = ""
	text_label.visible = not subtitle.is_empty()

	_play_voice(voice_key)
	video_player.play()

	if not subtitle.is_empty():
		_run_typewriter(subtitle)

func _run_typewriter(full_text: String) -> void:
	_typewriter_active = true
	text_label.text = ""
	for i in full_text.length():
		if not _typewriter_active:
			text_label.text = full_text
			voice_player.stop()
			return
		text_label.text = full_text.substr(0, i + 1)
		await get_tree().create_timer(CHAR_DELAY).timeout
	_typewriter_active = false
	voice_player.stop()

func _play_voice(voice_key: String) -> void:
	if voice_key.is_empty():
		return
	var path: String = VOICES.get(voice_key, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	voice_player.stream = load(path)
	voice_player.play()

func _on_clip_finished() -> void:
	_typewriter_active = false
	_clip_index += 1
	_play_clip(_clip_index)

func _finish() -> void:
	_typewriter_active = false
	voice_player.stop()
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 1.0, 0.4)
	await t.finished
	if not _next_scene.is_empty():
		get_tree().change_scene_to_file(_next_scene)
