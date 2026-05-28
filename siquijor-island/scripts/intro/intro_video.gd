extends Control

const DATA_PATH := "res://data/intro/intro_sequence.json"
const DEFAULT_DIALOGUE_SCENE := "res://scenes/intro/intro_dialogue.tscn"
const DEFAULT_VIDEO_STREAM := "res://assets/video/intro/video_intro.ogv"
const BAREK_VOICE := preload("res://assets/sfx/voice/mc voice.mp3")
const BLIP_INTERVAL := 0.045
const BLIP_LENGTH := 0.035
const SUBTITLE_HOLD_TIME := 0.25

@onready var video_player: VideoStreamPlayer = $VideoPlayer
@onready var subtitle_label: Label = $Overlay/Subtitles/SubtitleLabel
@onready var continue_label: Label = $Overlay/ContinueLabel
@onready var fade: ColorRect = $Fade
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

var _data := {}
var _subtitles: Array = []
var _dialogue_scene := DEFAULT_DIALOGUE_SCENE
var _finished := false
var _transitioning := false
var _active_subtitle_index := -1
var _last_visible_count := 0
var _last_blip_time := 0.0
var _blip_id := 0

func _ready() -> void:
	_data = _load_intro_data()
	_subtitles = _data.get("subtitles", [])
	_dialogue_scene = String(_data.get("dialogue_scene", DEFAULT_DIALOGUE_SCENE))
	var stream_path := String(_data.get("video_stream", DEFAULT_VIDEO_STREAM))
	var stream: VideoStream = load(stream_path) as VideoStream
	if stream != null:
		video_player.stream = stream
	video_player.finished.connect(_on_video_finished)
	voice_player.stream = BAREK_VOICE
	subtitle_label.text = ""
	continue_label.visible = false
	fade.modulate.a = 1.0
	video_player.play()
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 0.0, 0.45)

func _process(_delta: float) -> void:
	if _finished:
		var wave := (sin(Time.get_ticks_msec() / 220.0) + 1.0) * 0.5
		continue_label.modulate.a = lerpf(0.45, 1.0, wave)
		return
	_update_subtitle(video_player.stream_position)

func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if _is_skip_event(event):
		get_viewport().set_input_as_handled()
		_finish_video()
	elif _finished and _is_continue_event(event):
		get_viewport().set_input_as_handled()
		_go_to_dialogue()

func _load_intro_data() -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Intro data not found: %s" % DATA_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_warning("Intro data is not a dictionary: %s" % DATA_PATH)
	return {}

func _update_subtitle(position: float) -> void:
	for i in range(_subtitles.size()):
		var item: Variant = _subtitles[i]
		if not (item is Dictionary):
			continue
		var item_dict := item as Dictionary
		var start := float(item_dict.get("start", 0.0))
		var end := float(item_dict.get("end", start))
		if position >= start and position <= end:
			_type_subtitle(i, item_dict, position)
			return
	_clear_subtitle()

func _type_subtitle(index: int, item: Dictionary, position: float) -> void:
	var start := float(item.get("start", 0.0))
	var end := float(item.get("end", start))
	var text := String(item.get("text", ""))
	if index != _active_subtitle_index:
		_active_subtitle_index = index
		_last_visible_count = 0
		subtitle_label.text = ""
		_stop_voice_blip()

	var reveal_duration := maxf(0.1, (end - start) - SUBTITLE_HOLD_TIME)
	var progress := clampf((position - start) / reveal_duration, 0.0, 1.0)
	var visible_count := clampi(int(ceil(progress * text.length())), 0, text.length())
	if visible_count == _last_visible_count:
		return

	subtitle_label.text = text.substr(0, visible_count)
	if visible_count > _last_visible_count:
		var character := text.substr(visible_count - 1, 1)
		_play_voice_blip(character)
	_last_visible_count = visible_count

func _clear_subtitle() -> void:
	if _active_subtitle_index == -1 and subtitle_label.text == "":
		return
	_active_subtitle_index = -1
	_last_visible_count = 0
	subtitle_label.text = ""
	_stop_voice_blip()

func _on_video_finished() -> void:
	_finish_video()

func _finish_video() -> void:
	if _finished:
		return
	_finished = true
	video_player.stop()
	_clear_subtitle()
	continue_label.visible = true
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 0.28, 0.25)

func _play_voice_blip(character: String) -> void:
	if character == " " or character == "\n" or character == "\t":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_blip_time < BLIP_INTERVAL:
		return
	_last_blip_time = now
	_blip_id += 1
	var current_blip_id := _blip_id
	voice_player.stop()
	voice_player.pitch_scale = randf_range(0.92, 1.08)
	voice_player.play()
	await get_tree().create_timer(BLIP_LENGTH).timeout
	if current_blip_id == _blip_id:
		voice_player.stop()

func _stop_voice_blip() -> void:
	_blip_id += 1
	if voice_player.playing:
		voice_player.stop()

func _go_to_dialogue() -> void:
	_transitioning = true
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tween.finished
	get_tree().change_scene_to_file(_dialogue_scene)

func _is_skip_event(event: InputEvent) -> bool:
	var key_event := event as InputEventKey
	return key_event != null and key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE

func _is_continue_event(event: InputEvent) -> bool:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		return true
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == KEY_SPACE or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER
