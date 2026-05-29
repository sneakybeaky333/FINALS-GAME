extends Node2D

const WARLOCK_P1 := preload("res://scenes/warlock/warlock_p1.tscn")
const WARLOCK_P2 := preload("res://scenes/warlock/warlock_p2.tscn")
const DialogueLibrary := preload("res://scripts/dialogue/dialogue_library.gd")
const DIALOGUE_DATA_PATH := "res://data/dialogue/cave_dialogue.json"

@onready var player: CharacterBody2D = $Player
@onready var hud = $HUD
@onready var level_up_screen = $LevelUpScreen
@onready var dialogue_box = $DialogueBox
@onready var boss_intro_banner = $BossIntroBanner
@onready var warlock_choice = $WarlockChoice

var _fade: ColorRect = null

var _dialogue_data := {}
var _p1: CharacterBody2D = null
var _p2: CharacterBody2D = null

func _ready() -> void:
	GameState.load_player(player)
	hud.connect_build_manager(null)
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)
	_dialogue_data = DialogueLibrary.load_sequences(DIALOGUE_DATA_PATH)
	_set_player_locked(true)
	# Build fade overlay on a CanvasLayer so it covers everything
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	# Fade in then start the fight
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 0.0, 1.2)
	await t.finished
	MusicManager.play("warlock")
	_set_player_locked(false)
	_spawn_phase1()

func _process(_delta: float) -> void:
	if is_instance_valid(_p1) and not _p1.is_queued_for_deletion():
		hud.show_boss_hp("The Warlock", int(_p1.get("hp")), int(_p1.get("MAX_HP")))
	elif is_instance_valid(_p2) and not _p2.is_queued_for_deletion():
		hud.show_boss_hp("The Warlock", int(_p2.get("hp")), int(_p2.get("MAX_HP")))
	else:
		hud.hide_boss_hp()

func _spawn_phase1() -> void:
	_p1 = WARLOCK_P1.instantiate() as CharacterBody2D
	add_child(_p1)
	_p1.global_position = Vector2(0, -190)
	_p1.phase1_defeated.connect(_on_phase1_defeated)

func _on_phase1_defeated() -> void:
	_set_player_locked(true)
	await _shake_camera(0.6, 12.0)
	_flash_screen()
	await _play_dialogue("phase_transition")
	await _shake_camera(0.5, 9.0)
	_set_player_locked(false)
	_spawn_phase2()

func _spawn_phase2() -> void:
	_p2 = WARLOCK_P2.instantiate() as CharacterBody2D
	add_child(_p2)
	_p2.global_position = Vector2(0, -190)
	_p2.defeated.connect(_on_phase2_defeated)
	_p2.minion_wave_started.connect(func() -> void:
		hud.show_warning("Minions! Clear them to hurt the Warlock!")
	)
	_p2.minion_wave_cleared.connect(func() -> void:
		hud.show_warning("Warlock vulnerable again!")
	)
	if boss_intro_banner and boss_intro_banner.has_method("play_intro"):
		boss_intro_banner.play_intro(
			"PHASE 2",
			"The Warlock unleashes his true power.",
			Color(0.6, 0.1, 0.8, 1.0),
			null
		)

func _on_phase2_defeated() -> void:
	_set_player_locked(true)
	MusicManager.stop()
	for minion in get_tree().get_nodes_in_group("warlock_minions"):
		minion.queue_free()
	await _play_dialogue("warlock_defeated")
	GameState.save_player(player)
	warlock_choice.show_choice()
	warlock_choice.return_to_earth.connect(_on_return_to_earth)
	warlock_choice.stay_on_island.connect(_on_stay_on_island)

func _on_return_to_earth() -> void:
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.4)
	await t.finished
	get_tree().change_scene_to_file("res://scenes/cutscene/return_to_earth_cutscene.tscn")

func _on_stay_on_island() -> void:
	GameState.warlock_defeated = true
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.4)
	await t.finished
	get_tree().change_scene_to_file("res://scenes/world/world.tscn")

func _flash_screen() -> void:
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.85)
	flash.anchors_preset = 15
	flash.anchor_right = 1.0
	flash.anchor_bottom = 1.0
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var t := create_tween()
	t.tween_property(flash, "modulate:a", 0.0, 0.35)
	t.chain().tween_callback(flash.queue_free)

func _play_dialogue(key: String) -> void:
	if dialogue_box == null: return
	var lines := DialogueLibrary.sequence(_dialogue_data, key, {})
	if lines.is_empty(): return
	await dialogue_box.play_sequence(lines)

func _shake_camera(duration: float, strength: float) -> void:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		await get_tree().create_timer(duration).timeout
		return
	var original := camera.offset
	var elapsed := 0.0
	while elapsed < duration:
		var fade_amt := 1.0 - elapsed / duration
		camera.offset = Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * fade_amt
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	camera.offset = original

func _set_player_locked(locked: bool) -> void:
	if player and player.has_method("set_controls_locked"):
		player.set_controls_locked(locked)

func _on_leveled_up(_level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)
