extends CanvasLayer

const DEFAULT_CHAR_DELAY := 0.028
const FAST_CHAR_DELAY := 0.012
const BLIP_INTERVAL := 0.045
const BLIP_LENGTH := 0.035
const BLIP_START_OFFSETS := {
	"cave2": 0.08,
	"cave3": 0.08,
	"cave4": 0.08,
}

const VOICES := {
	"mc": preload("res://assets/sfx/voice/mc voice.mp3"),
	"barek": preload("res://assets/sfx/voice/mc voice.mp3"),
	"enteng": preload("res://assets/sfx/voice/1st cave.mp3"),
	"wizard": preload("res://assets/sfx/voice/1st cave.mp3"),
	"warlock": preload("res://assets/sfx/voice/Warlock boss.mp3"),
	"cave1": preload("res://assets/sfx/voice/1st cave.mp3"),
	"cave2": preload("res://assets/sfx/voice/2nd cave.mp3"),
	"cave3": preload("res://assets/sfx/voice/3rd cave.mp3"),
	"cave4": preload("res://assets/sfx/voice/4th cave.mp3"),
	"notes": preload("res://assets/sfx/voice/notes.mp3"),
}

@onready var speaker_label: Label = $Root/Panel/SpeakerLabel
@onready var body_label: Label = $Root/Panel/BodyLabel
@onready var prompt_label: Label = $Root/Panel/PromptLabel
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

signal speaker_changed(speaker: String)

var _active := false
var _typing := false
var _waiting_for_advance := false
var _skip_requested := false
var _advance_requested := false
var _last_blip_time := 0.0
var _voice_context := {}
var _current_voice_key := ""
var _blip_id := 0

func _ready() -> void:
	visible = false
	prompt_label.visible = false

func _process(_delta: float) -> void:
	if _waiting_for_advance:
		var wave := (sin(Time.get_ticks_msec() / 180.0) + 1.0) * 0.5
		prompt_label.modulate.a = lerpf(0.45, 1.0, wave)

func _unhandled_input(event: InputEvent) -> void:
	if not _active or not _is_advance_event(event):
		return
	get_viewport().set_input_as_handled()
	if _typing:
		_skip_requested = true
	else:
		_advance_requested = true

func play_sequence(lines: Array, voice_context := {}) -> void:
	if lines.is_empty():
		return
	_voice_context = voice_context
	_active = true
	visible = true
	for line in lines:
		if line is Dictionary:
			await _play_line(line)
			await _wait_for_advance()
	visible = false
	_active = false
	_voice_context = {}

func _play_line(line: Dictionary) -> void:
	var speaker := String(line.get("speaker", ""))
	var text := String(line.get("text", ""))
	var voice_key := String(line.get("voice", ""))
	var char_delay := float(line.get("char_delay", DEFAULT_CHAR_DELAY))
	var resolved_voice_key := _resolve_voice_key(voice_key)
	var stream := _voice_stream_for(resolved_voice_key)

	speaker_label.text = speaker
	speaker_changed.emit(speaker)
	body_label.text = ""
	prompt_label.visible = false
	_skip_requested = false
	_advance_requested = false
	_typing = true
	_current_voice_key = resolved_voice_key

	for i in text.length():
		if _skip_requested:
			body_label.text = text
			break
		var character := text.substr(i, 1)
		body_label.text += character
		_play_voice_blip(character, stream)
		await get_tree().create_timer(char_delay).timeout

	_typing = false
	_current_voice_key = ""
	_stop_voice_blip()
	prompt_label.visible = true

func _wait_for_advance() -> void:
	_waiting_for_advance = true
	while not _advance_requested:
		await get_tree().process_frame
	_waiting_for_advance = false
	prompt_label.visible = false
	_advance_requested = false

func _resolve_voice_key(voice_key: String) -> String:
	if _voice_context.has(voice_key):
		return String(_voice_context[voice_key])
	return voice_key

func _voice_stream_for(voice_key: String) -> AudioStream:
	return VOICES.get(voice_key, null)

func _play_voice_blip(character: String, stream: AudioStream) -> void:
	if stream == null or character == " " or character == "\n" or character == "\t":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_blip_time < BLIP_INTERVAL:
		return
	_last_blip_time = now
	_blip_id += 1
	var current_blip_id := _blip_id
	voice_player.stop()
	voice_player.stream = stream
	voice_player.pitch_scale = randf_range(0.92, 1.08)
	voice_player.play(float(BLIP_START_OFFSETS.get(_current_voice_key, 0.0)))
	await get_tree().create_timer(BLIP_LENGTH).timeout
	if current_blip_id == _blip_id:
		voice_player.stop()

func _stop_voice_blip() -> void:
	_blip_id += 1
	if voice_player.playing:
		voice_player.stop()

func _is_advance_event(event: InputEvent) -> bool:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		return true
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == KEY_SPACE or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER
