extends Node

const TRACKS := {
	"day":        "res://assets/sfx/music/day music.mp3",
	"night":      "res://assets/sfx/music/night.mp3",
	"cave":       "res://assets/sfx/music/cave music.mp3",
	"warlock":    "res://assets/sfx/music/warlock fight.mp3",
	"boss_north": "res://assets/sfx/music/boss_north.mp3",
	"boss_east":  "res://assets/sfx/music/boss_east.mp3",
	"boss_south": "res://assets/sfx/music/boss_south.mp3",
	"boss_west":  "res://assets/sfx/music/boss_west.mp3",
}

# Tracks that start from a specific position (seconds)
const TRACK_START_POSITIONS := {
	"day": 7.0,
}

var _player_a: AudioStreamPlayer = null
var _player_b: AudioStreamPlayer = null
var _current_track := ""
var _fade_tween: Tween = null

func _ready() -> void:
	_player_a = _make_player()
	_player_b = _make_player()

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	p.finished.connect(func() -> void: _on_finished(p))
	add_child(p)
	return p

func _on_finished(p: AudioStreamPlayer) -> void:
	# Loop the active player when track ends naturally
	if p == _player_a and not _current_track.is_empty():
		var start := float(TRACK_START_POSITIONS.get(_current_track, 0.0))
		p.play(start)

func play(track_key: String, fade_time := 1.2) -> void:
	if track_key == _current_track:
		return
	var path: String = TRACKS.get(track_key, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	_current_track = track_key
	if _fade_tween:
		_fade_tween.kill()
	var incoming := _player_b
	var outgoing := _player_a
	var start := float(TRACK_START_POSITIONS.get(track_key, 0.0))
	incoming.stream = load(path)
	incoming.volume_db = -80.0
	incoming.play(start)
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", -8.0, fade_time)
	_fade_tween.tween_property(outgoing, "volume_db", -80.0, fade_time)
	_fade_tween.chain().tween_callback(func() -> void:
		outgoing.stop()
	)
	_player_a = incoming
	_player_b = outgoing

func stop(fade_time := 0.8) -> void:
	_current_track = ""
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(_player_a, "volume_db", -80.0, fade_time)
	_fade_tween.tween_property(_player_b, "volume_db", -80.0, fade_time)
	_fade_tween.chain().tween_callback(func() -> void:
		_player_a.stop()
		_player_b.stop()
	)
