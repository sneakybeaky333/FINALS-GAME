extends Node2D

const MINIBOSS_SCENE := preload("res://scenes/cave/miniboss.tscn")
const RELIC_SENTRY_SCENE := preload("res://scenes/cave/relic_sentry.tscn")
const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")
const DialogueLibrary := preload("res://scripts/dialogue/dialogue_library.gd")
const RELIC_ACTIVATE_SFX := preload("res://assets/sfx/cave/when player activates the relic.wav")
const RELIC_REWARD_SFX := preload("res://assets/sfx/cave/when player get the relic after winning the cave.wav")
const DIALOGUE_DATA_PATH := "res://data/dialogue/cave_dialogue.json"
const ARENA_CLAMP_RECT := Rect2(-540.0, -380.0, 1080.0, 760.0)
const CAMERA_SHAKE_DURATION := 0.65
const CAMERA_SHAKE_STRENGTH := 10.0
const ENEMY_REVEAL_TIME := 0.55
const ENEMY_REVEAL_STAGGER := 0.18
const GUARDIAN_OFFSETS := [
	Vector2(-250, -170),
	Vector2(250, -170),
	Vector2(-260, 120),
	Vector2(260, 120),
]

@onready var player: CharacterBody2D = $Player
@onready var background: Polygon2D = $Background
@onready var altar: Area2D = $Altar
@onready var altar_visual: Polygon2D = $Altar/AltarVisual
@onready var relic_visual: Sprite2D = $Altar/RelicVisual
@onready var altar_label: Label = $Altar/AltarLabel
@onready var exit_area: Area2D = $ExitArea
@onready var exit_visual: Polygon2D = $ExitArea/Visual
@onready var entrance_door: Polygon2D = $EntranceDoor
@onready var entrance_label: Label = $EntranceLabel
@onready var hud = $HUD
@onready var level_up_screen = $LevelUpScreen
@onready var dialogue_box = $DialogueBox
@onready var boss_intro_banner = $BossIntroBanner

var _miniboss_spawned := false
var _miniboss_defeated := false
var _guardians_remaining := 0
var _reward_sequence_started := false
var _exit_unlocked := false
var _current_cave_id := "north"
var _relic_float_tween: Tween = null
var _altar_player_inside := false
var _dialogue_active := false
var _dialogue_data := {}

func _ready() -> void:
	_current_cave_id = GameState.normalize_cave_id(GameState.current_cave_id)
	GameState.current_cave_id = _current_cave_id
	GameState.load_player(player)
	hud.connect_build_manager(null)
	exit_area.body_entered.connect(_on_exit_entered)
	exit_area.monitoring = false
	exit_visual.color = Color(0.4, 0.4, 0.4)
	altar.body_entered.connect(_on_altar_entered)
	altar.body_exited.connect(_on_altar_exited)
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)
	# Lock entrance door visually
	entrance_door.color = Color(0.5, 0.1, 0.1)
	entrance_label.text = "Locked"
	_apply_cave_theme()
	_setup_altar_relic()
	_dialogue_data = DialogueLibrary.load_sequences(DIALOGUE_DATA_PATH)
	call_deferred("_play_entry_dialogue")

func _process(_delta: float) -> void:
	if _dialogue_active:
		return
	if _altar_player_inside and Input.is_action_just_pressed("interact"):
		_try_start_encounter()

func _physics_process(_delta: float) -> void:
	var pos := player.global_position
	player.global_position = Vector2(
		clampf(pos.x, ARENA_CLAMP_RECT.position.x, ARENA_CLAMP_RECT.end.x),
		clampf(pos.y, ARENA_CLAMP_RECT.position.y, ARENA_CLAMP_RECT.end.y)
	)

func _on_altar_entered(body: Node) -> void:
	if not body.is_in_group("player") or _miniboss_spawned:
		return
	_altar_player_inside = true
	altar_label.text = "%s\n[E] Awaken" % GameState.cave_relic_name(_current_cave_id).to_upper()

func _on_altar_exited(body: Node) -> void:
	if not body.is_in_group("player") or _miniboss_spawned:
		return
	_altar_player_inside = false
	altar_label.text = "%s ALTAR" % GameState.cave_relic_name(_current_cave_id).to_upper()

func _try_start_encounter() -> void:
	if _miniboss_spawned:
		return
	_miniboss_spawned = true
	_altar_player_inside = false
	altar_label.text = "%s\nAwakening..." % GameState.cave_relic_name(_current_cave_id).to_upper()
	call_deferred("_begin_encounter_sequence")

func _begin_encounter_sequence() -> void:
	await _play_dialogue("altar_awaken")
	_dialogue_active = true
	_set_player_controls_locked(true)
	_play_cave_sfx(RELIC_ACTIVATE_SFX, altar.global_position, -5.0)
	altar.set_deferred("monitoring", false)
	entrance_door.color = GameState.cave_theme_color(_current_cave_id).darkened(0.25)
	entrance_label.text = "Something wakes..."
	await _play_boss_intro_with_shake()
	var enemies := _spawn_encounter()
	await _reveal_enemies(enemies)
	_activate_enemies(enemies)
	entrance_label.text = "Survive the shrine!"
	_set_player_controls_locked(false)
	_dialogue_active = false

func _spawn_encounter() -> Array[Node2D]:
	var enemies: Array[Node2D] = []
	var boss := MINIBOSS_SCENE.instantiate() as Node2D
	add_child(boss)
	boss.global_position = Vector2(0, -150)
	boss.setup_profile(_current_cave_id, ARENA_CLAMP_RECT)
	boss.defeated.connect(_on_boss_defeated)
	_prepare_enemy_for_reveal(boss)
	enemies.append(boss)
	enemies.append_array(_spawn_guardians())
	return enemies

func _on_boss_defeated() -> void:
	_miniboss_defeated = true
	if _guardians_remaining > 0:
		entrance_label.text = "Guardians remain!"
		exit_visual.color = Color(0.6, 0.3, 0.3)
		return
	_start_reward_sequence()

func _spawn_guardians() -> Array[Node2D]:
	var guardians: Array[Node2D] = []
	for i in GUARDIAN_OFFSETS.size():
		var offset: Vector2 = GUARDIAN_OFFSETS[i]
		var guardian := RELIC_SENTRY_SCENE.instantiate() as Node2D
		add_child(guardian)
		guardian.global_position = altar.global_position + offset
		guardian.setup_profile(_current_cave_id, i, ARENA_CLAMP_RECT, altar.global_position)
		guardian.defeated.connect(_on_guardian_defeated)
		_prepare_enemy_for_reveal(guardian)
		guardians.append(guardian)
		_guardians_remaining += 1
	return guardians

func _on_guardian_defeated() -> void:
	_guardians_remaining = max(0, _guardians_remaining - 1)
	if _guardians_remaining == 0:
		if _miniboss_defeated:
			_start_reward_sequence()
		else:
			entrance_label.text = "Boss still alive!"

func _unlock_exit() -> void:
	_exit_unlocked = true
	exit_area.set_deferred("monitoring", true)
	exit_visual.color = Color(0.3, 1.0, 0.5)
	entrance_door.color = Color(0.3, 1.0, 0.5)
	entrance_label.text = "Exit open!"
	player.get_node("XPManager").add_xp(player.get_node("XPManager")._xp_to_next)

func _on_exit_entered(body: Node) -> void:
	if not body.is_in_group("player") or not _exit_unlocked:
		return
	GameState.save_player(player)
	GameState.clear_cave_context()
	get_tree().call_deferred("change_scene_to_file", GameState.return_scene)

func _on_leveled_up(_level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)

func _on_player_died() -> void:
	GameState.save_player(player)
	GameState.drop_half_inventory()
	GameState.apply_hp_debuff()
	GameState.player_hp = GameState.player_max_hp
	GameState.clear_cave_context()
	get_tree().call_deferred("change_scene_to_file", GameState.return_scene)

func _start_reward_sequence() -> void:
	if _reward_sequence_started:
		return
	_reward_sequence_started = true
	var granted_new := GameState.mark_cave_cleared(_current_cave_id)
	if granted_new:
		_play_cave_sfx(RELIC_REWARD_SFX, altar.global_position, -5.0)
		_show_relic_reward()
		await get_tree().create_timer(0.95).timeout
		await _play_dialogue("relic_reward")
	_unlock_exit()

func _play_entry_dialogue() -> void:
	await _play_dialogue("cave_entry")

func _play_dialogue(sequence_key: String) -> void:
	if dialogue_box == null:
		return
	var lines := DialogueLibrary.sequence(_dialogue_data, sequence_key, _dialogue_replacements())
	if lines.is_empty():
		return
	_dialogue_active = true
	_set_player_controls_locked(true)
	await dialogue_box.play_sequence(lines, _dialogue_voice_context())
	_set_player_controls_locked(false)
	_dialogue_active = false

func _dialogue_replacements() -> Dictionary:
	return {
		"cave_name": GameState.cave_display_name(_current_cave_id),
		"boss_name": GameState.cave_boss_name(_current_cave_id),
		"relic_name": GameState.cave_relic_name(_current_cave_id),
		"cave_code": GameState.cave_short_code(_current_cave_id),
		"cave_index": _cave_voice_index(),
	}

func _dialogue_voice_context() -> Dictionary:
	return {
		"cave": _cave_voice_key(),
	}

func _cave_voice_index() -> int:
	return clampi(GameState.caves_cleared.size() + 1, 1, 4)

func _cave_voice_key() -> String:
	return GameState.cave_dialogue_voice_key(_current_cave_id)

func _set_player_controls_locked(locked: bool) -> void:
	if player and player.has_method("set_controls_locked"):
		player.set_controls_locked(locked)

func _prepare_enemy_for_reveal(enemy: Node2D) -> void:
	enemy.scale = Vector2(0.08, 0.08)
	enemy.modulate.a = 0.0

func _reveal_enemies(enemies: Array[Node2D]) -> void:
	for i in enemies.size():
		var enemy := enemies[i]
		if not is_instance_valid(enemy):
			continue
		_play_spawn_pulse(enemy.global_position)
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(enemy, "scale", Vector2.ONE, ENEMY_REVEAL_TIME)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(enemy, "modulate:a", 1.0, ENEMY_REVEAL_TIME * 0.65)
		if i < enemies.size() - 1:
			await get_tree().create_timer(ENEMY_REVEAL_STAGGER).timeout
	await get_tree().create_timer(ENEMY_REVEAL_TIME).timeout

func _activate_enemies(enemies: Array[Node2D]) -> void:
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.has_method("activate_encounter"):
			enemy.activate_encounter()

func _play_spawn_pulse(spawn_position: Vector2) -> void:
	var pulse := Polygon2D.new()
	pulse.polygon = PackedVector2Array([
		Vector2(0, -14), Vector2(14, 0), Vector2(0, 14), Vector2(-14, 0)
	])
	pulse.color = GameState.cave_theme_color(_current_cave_id).lightened(0.4)
	pulse.scale = Vector2(0.25, 0.25)
	add_child(pulse)
	pulse.global_position = spawn_position
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(pulse, "scale", Vector2(2.8, 2.8), 0.36)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pulse, "modulate:a", 0.0, 0.36)
	tween.chain().tween_callback(pulse.queue_free)

func _play_boss_intro_with_shake() -> void:
	if boss_intro_banner and boss_intro_banner.has_method("play_intro"):
		boss_intro_banner.play_intro(
			GameState.cave_boss_name(_current_cave_id),
			"%s awakens" % GameState.cave_display_name(_current_cave_id).to_upper(),
			GameState.cave_theme_color(_current_cave_id),
			GameState.cave_boss_texture(_current_cave_id)
		)
	await _shake_camera(maxf(CAMERA_SHAKE_DURATION, 1.25), CAMERA_SHAKE_STRENGTH)

func _shake_camera(duration: float, strength: float) -> void:
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		await get_tree().create_timer(duration).timeout
		return
	var original_offset := camera.offset
	var elapsed := 0.0
	while elapsed < duration:
		var fade := 1.0 - elapsed / duration
		camera.offset = Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * fade
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	camera.offset = original_offset

func _apply_cave_theme() -> void:
	var theme := GameState.cave_theme_color(_current_cave_id)
	background.color = theme.darkened(0.82)
	altar_visual.color = theme.darkened(0.1)
	altar_label.text = "%s ALTAR" % GameState.cave_relic_name(_current_cave_id).to_upper()

func _setup_altar_relic() -> void:
	relic_visual.texture = GameState.make_relic_texture(_current_cave_id)
	relic_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	relic_visual.scale = Vector2(3.0, 3.0)
	relic_visual.position = Vector2(0, -14)
	relic_visual.visible = true
	relic_visual.modulate = Color.WHITE if not GameState.has_cleared_cave(_current_cave_id) else Color(1, 1, 1, 0.45)
	if _relic_float_tween:
		_relic_float_tween.kill()
	_relic_float_tween = create_tween()
	_relic_float_tween.set_loops()
	_relic_float_tween.tween_property(relic_visual, "position", Vector2(0, -22), 0.65)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_relic_float_tween.tween_property(relic_visual, "position", Vector2(0, -14), 0.65)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _show_relic_reward() -> void:
	var title := Label.new()
	title.text = "%s CLAIMED!" % GameState.cave_relic_name(_current_cave_id).to_upper()
	title.position = altar.global_position + Vector2(-88, -92)
	title.modulate = GameState.cave_theme_color(_current_cave_id)
	add_child(title)
	var title_tween := create_tween()
	title_tween.set_parallel(true)
	title_tween.tween_property(title, "position", altar.global_position + Vector2(-88, -120), 0.45)
	title_tween.tween_property(title, "modulate:a", 0.0, 0.3).set_delay(0.55)
	title_tween.chain().tween_callback(title.queue_free)

	if _relic_float_tween:
		_relic_float_tween.kill()
	relic_visual.visible = false

	var fly := FLYING_PICKUP_SCENE.instantiate()
	add_child(fly)
	fly.setup(
		GameState.make_relic_texture(_current_cave_id),
		relic_visual.global_position,
		player,
		Vector2(2.9, 2.9),
		Color.WHITE,
		0.05
	)

func _play_cave_sfx(stream: AudioStream, source_position: Vector2, volume_db: float = -3.0) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = stream
	sfx.volume_db = volume_db
	sfx.max_distance = 760.0
	add_child(sfx)
	sfx.global_position = source_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
