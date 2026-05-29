extends Node2D

const MINIBOSS_SCENE := preload("res://scenes/cave/miniboss.tscn")
const RELIC_SENTRY_SCENE := preload("res://scenes/cave/relic_sentry.tscn")
const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")
const DialogueLibrary := preload("res://scripts/dialogue/dialogue_library.gd")
const RELIC_ACTIVATE_SFX := preload("res://assets/sfx/cave/when player activates the relic.wav")
const RELIC_REWARD_SFX := preload("res://assets/sfx/cave/when player get the relic after winning the cave.wav")
const DIALOGUE_DATA_PATH := "res://data/dialogue/cave_dialogue.json"
const CHEST_CLOSED_TEXTURE := preload("res://assets/sprites/cave/chest_closed.png")
const CHEST_OPEN_TEXTURE := preload("res://assets/sprites/cave/chest_open.png")
const MINECRAFT_FONT := preload("res://assets/fonts/Minecraft.ttf")
const CAVE_HALF_WIDTH := 700.0
const CAVE_HALF_HEIGHT := 460.0
const CAVE_WALL_THICKNESS := 32.0
const ARENA_CLAMP_RECT := Rect2(-CAVE_HALF_WIDTH, -CAVE_HALF_HEIGHT, CAVE_HALF_WIDTH * 2.0, CAVE_HALF_HEIGHT * 2.0)
const EXIT_TRIGGER_RADIUS := 78.0
const CAMERA_SHAKE_DURATION := 0.65
const CAMERA_SHAKE_STRENGTH := 10.0
const ENEMY_REVEAL_TIME := 0.55
const ENEMY_REVEAL_STAGGER := 0.18
const GUARDIAN_OFFSETS := [
	Vector2(-330, -220),
	Vector2(330, -220),
	Vector2(-340, 180),
	Vector2(340, 180),
]

@onready var player: CharacterBody2D = $Player
@onready var background: Polygon2D = $Background
@onready var altar: Area2D = $Altar
@onready var altar_visual: Polygon2D = $Altar/AltarVisual
@onready var relic_visual: Sprite2D = $Altar/RelicVisual
@onready var altar_label: Label = $Altar/AltarLabel
@onready var exit_area: Area2D = $ExitArea
@onready var exit_visual: Polygon2D = $ExitArea/Visual
@onready var exit_frame: Polygon2D = $ExitArea/ExitFrame
@onready var exit_glow: Polygon2D = $ExitArea/ExitGlow
@onready var exit_label: Label = $ExitArea/ExitLabel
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
var _dialogue_active := false
var _dialogue_data := {}
var _guardian_nodes: Array[Node2D] = []
var _entrance_status_text := ""
var _encounter_refresh_timer := 0.0
var _boss_node: Node2D = null
var _boss_player_inside := false
var _boss_unlocked := false

var _reward_chest: Node2D = null
var _chest_sprite: Sprite2D = null
var _chest_label: Label = null
var _chest_glow: Polygon2D = null
var _chest_glow_tween: Tween = null
var _chest_player_inside := false
var _chest_opened := false

func _ready() -> void:
	MusicManager.play("cave")
	_current_cave_id = GameState.normalize_cave_id(GameState.current_cave_id)
	GameState.current_cave_id = _current_cave_id
	GameState.load_player(player)
	hud.connect_build_manager(null)
	_draw_cave_walls()
	exit_area.body_entered.connect(_on_exit_entered)
	exit_area.monitoring = false
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)
	entrance_door.color = Color(0.08, 0.05, 0.08, 1.0)
	entrance_label.visible = true
	altar_label.visible = false
	_apply_cave_theme()
	_setup_altar_relic()
	_dialogue_data = DialogueLibrary.load_sequences(DIALOGUE_DATA_PATH)
	call_deferred("_play_entry_dialogue")
	call_deferred("_pre_spawn_boss")

func _process(delta: float) -> void:
	if is_instance_valid(_boss_node) and _miniboss_spawned and not _reward_sequence_started:
		var boss_hp: int = int(_boss_node.get("hp") if _boss_node.get("hp") != null else 0)
		var boss_max: int = int(_boss_node.get("MAX_HP") if _boss_node.get("MAX_HP") != null else 1)
		var movement_locked: bool = bool(_boss_node.get("_movement_locked"))
		if movement_locked:
			var alive := _living_guardian_count()
			var label := "%s  [IMMUNE — Kill Guardians %d/4]" % [GameState.cave_boss_name(_current_cave_id), 4 - alive]
			hud.show_boss_hp(label, boss_hp, boss_max)
		else:
			hud.show_boss_hp(GameState.cave_boss_name(_current_cave_id), boss_hp, boss_max)
	elif _reward_sequence_started:
		hud.hide_boss_hp()
	if _dialogue_active:
		return
	if _boss_player_inside and not _miniboss_spawned and Input.is_action_just_pressed("interact"):
		_try_start_encounter()
	if _chest_player_inside and not _chest_opened and Input.is_action_just_pressed("interact"):
		_open_reward_chest()
	if _miniboss_spawned and _guardian_nodes.size() > 0 and not _reward_sequence_started and not _exit_unlocked:
		_encounter_refresh_timer -= delta
		if _encounter_refresh_timer <= 0.0:
			_encounter_refresh_timer = 0.35
			_refresh_encounter_status()

func _physics_process(_delta: float) -> void:
	var pos := player.global_position
	player.global_position = Vector2(
		clampf(pos.x, ARENA_CLAMP_RECT.position.x, ARENA_CLAMP_RECT.end.x),
		clampf(pos.y, ARENA_CLAMP_RECT.position.y, ARENA_CLAMP_RECT.end.y)
	)

func _pre_spawn_boss() -> void:
	_boss_node = MINIBOSS_SCENE.instantiate() as Node2D
	add_child(_boss_node)
	_boss_node.global_position = Vector2(0, -220)
	_boss_node.setup_profile(_current_cave_id, ARENA_CLAMP_RECT)
	_boss_node.defeated.connect(_on_boss_defeated)
	# Proximity area for E-press interaction
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 88.0
	shape.shape = circle
	area.add_child(shape)
	_boss_node.add_child(area)
	area.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("player") and not _miniboss_spawned:
			_boss_player_inside = true
			hud.show_warning("[E] Talk to %s" % GameState.cave_boss_name(_current_cave_id))
	)
	area.body_exited.connect(func(body: Node) -> void:
		if body.is_in_group("player"):
			_boss_player_inside = false
			if not _miniboss_spawned:
				hud.show_warning("")
	)

func _try_start_encounter() -> void:
	if _miniboss_spawned:
		return
	_miniboss_spawned = true
	_boss_player_inside = false
	hud.show_warning("")
	call_deferred("_begin_encounter_sequence")

func _begin_encounter_sequence() -> void:
	await _play_cave_dialogue("altar_awaken")
	_dialogue_active = true
	_set_player_controls_locked(true)
	_play_cave_sfx(RELIC_ACTIVATE_SFX, altar.global_position, -5.0)
	entrance_door.color = GameState.cave_theme_color(_current_cave_id).darkened(0.55)
	_set_entrance_status("SOMETHING\nWAKES...", "Something stirs in the dark...")
	await _play_boss_intro_with_shake()
	# Fade out relic with burst effect
	await _dismiss_relic()
	# Switch to boss fight music
	MusicManager.play("boss_" + _current_cave_id)
	# Activate the pre-spawned boss
	if is_instance_valid(_boss_node) and _boss_node.has_method("activate_encounter"):
		_boss_node.activate_encounter()
	# Spawn + reveal guardians
	_guardian_nodes.clear()
	_guardians_remaining = 0
	var guardians := _spawn_guardians()
	await _reveal_enemies(guardians)
	_activate_enemies(guardians)
	altar_label.visible = false
	_set_entrance_status("SURVIVE\nTHE SHRINE!", "Survive the shrine!")
	_set_player_controls_locked(false)
	_dialogue_active = false

func _on_boss_defeated() -> void:
	_miniboss_defeated = true
	call_deferred("_refresh_encounter_status")

func _refresh_encounter_status() -> void:
	if _reward_sequence_started or _exit_unlocked:
		return
	_guardians_remaining = _living_guardian_count()
	if _guardians_remaining > 0:
		if _miniboss_defeated:
			_set_entrance_status("GUARDIANS\nREMAIN!", "Guardians remain!")
			exit_visual.color = Color(0.6, 0.3, 0.3)
		return
	if not _miniboss_defeated:
		if not _boss_unlocked:
			_boss_unlocked = true
			if is_instance_valid(_boss_node) and _boss_node.has_method("unlock_movement"):
				_boss_node.unlock_movement(true)
		_set_entrance_status("BOSS STILL\nALIVE!", "Boss still alive!")
		return
	_start_reward_sequence()

func _living_guardian_count() -> int:
	var count := 0
	for guardian in _guardian_nodes:
		if not is_instance_valid(guardian) or guardian.is_queued_for_deletion():
			continue
		if bool(guardian.get("_dead")):
			continue
		count += 1
	return count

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
		_guardian_nodes.append(guardian)
		_guardians_remaining += 1
	return guardians

func _on_guardian_defeated() -> void:
	_guardians_remaining = max(0, _guardians_remaining - 1)
	call_deferred("_refresh_encounter_status")

func _unlock_exit() -> void:
	_exit_unlocked = true
	exit_area.set_deferred("monitoring", true)
	entrance_door.color = Color(0.08, 0.28, 0.2, 1.0)
	exit_visual.color = Color(0.01, 0.02, 0.025, 1.0)
	if exit_frame:
		exit_frame.color = Color(0.36, 0.48, 0.5, 1.0)
	if exit_glow:
		exit_glow.visible = true
		exit_glow.color = GameState.cave_theme_color(_current_cave_id).lightened(0.35)
		exit_glow.modulate.a = 0.45
	exit_label.visible = true
	_set_entrance_status("EXIT\nOPEN!", "Exit open! Head to the door.")
	player.get_node("XPManager").add_xp(player.get_node("XPManager")._xp_to_next)
	call_deferred("_leave_if_player_on_exit")

func _on_exit_entered(body: Node) -> void:
	if not body.is_in_group("player") or not _exit_unlocked:
		return
	_leave_cave()

func _leave_if_player_on_exit() -> void:
	if not _exit_unlocked or player == null:
		return
	if player.global_position.distance_to(exit_area.global_position) <= EXIT_TRIGGER_RADIUS:
		_leave_cave()

func _leave_cave() -> void:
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
	MusicManager.play("cave")
	altar_label.visible = false
	_set_entrance_status("LOCKED", "A chest appeared at the shrine!")
	await get_tree().create_timer(0.5).timeout
	_spawn_reward_chest()

func _spawn_reward_chest() -> void:
	if _relic_float_tween:
		_relic_float_tween.kill()
	relic_visual.visible = false
	_reward_chest = Node2D.new()
	add_child(_reward_chest)
	_reward_chest.global_position = altar.global_position

	# Pulsing glow behind chest
	_chest_glow = Polygon2D.new()
	_chest_glow.polygon = PackedVector2Array([
		Vector2(-18, -10), Vector2(18, -10), Vector2(18, 10), Vector2(-18, 10)
	])
	_chest_glow.color = GameState.cave_theme_color(_current_cave_id)
	_chest_glow.modulate.a = 0.0
	_reward_chest.add_child(_chest_glow)

	# Chest sprite
	_chest_sprite = Sprite2D.new()
	_chest_sprite.texture = CHEST_CLOSED_TEXTURE
	_chest_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chest_sprite.scale = Vector2(0.65, 0.65)
	_chest_sprite.z_index = 2
	_reward_chest.add_child(_chest_sprite)

	# Prompt label
	_chest_label = Label.new()
	_chest_label.text = "[E] Open"
	_chest_label.offset_left = -76.0
	_chest_label.offset_top = -64.0
	_chest_label.offset_right = 76.0
	_chest_label.offset_bottom = -34.0
	_chest_label.visible = false
	_chest_label.z_index = 2
	_style_cave_label(_chest_label, Color(1, 1, 0.6, 1), 14)
	_reward_chest.add_child(_chest_label)

	# Proximity detection
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 72.0
	shape.shape = circle
	area.add_child(shape)
	_reward_chest.add_child(area)
	area.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("player"):
			_chest_player_inside = true
			if _chest_label and not _chest_opened:
				_chest_label.visible = true
	)
	area.body_exited.connect(func(body: Node) -> void:
		if body.is_in_group("player"):
			_chest_player_inside = false
			if _chest_label:
				_chest_label.visible = false
	)

	# Pop-in: scale from tiny with bounce + fade in
	_reward_chest.scale = Vector2(0.05, 0.05)
	_reward_chest.modulate.a = 0.0
	var spawn_tween := create_tween()
	spawn_tween.set_parallel(true)
	spawn_tween.tween_property(_reward_chest, "scale", Vector2.ONE, 0.45)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	spawn_tween.tween_property(_reward_chest, "modulate:a", 1.0, 0.28)
	await spawn_tween.finished

	# Shake after landing
	await _shake_node(_reward_chest, 0.32, 5.0)

	# Start glow pulse
	_chest_glow_tween = create_tween()
	_chest_glow_tween.set_loops()
	_chest_glow_tween.tween_property(_chest_glow, "modulate:a", 0.65, 0.6)\
		.set_trans(Tween.TRANS_SINE)
	_chest_glow_tween.tween_property(_chest_glow, "modulate:a", 0.0, 0.6)\
		.set_trans(Tween.TRANS_SINE)

	# Periodic sparkles
	_start_chest_sparkles()

func _open_reward_chest() -> void:
	_chest_opened = true
	if _chest_label:
		_chest_label.visible = false
	if _chest_glow_tween:
		_chest_glow_tween.kill()

	# Shake before opening
	await _shake_node(_reward_chest, 0.28, 7.0)

	# Swap to open sprite
	if _chest_sprite:
		_chest_sprite.texture = CHEST_OPEN_TEXTURE

	# Burst particles outward
	var theme := GameState.cave_theme_color(_current_cave_id)
	for i in 10:
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([Vector2(-4,-4), Vector2(4,-4), Vector2(4,4), Vector2(-4,4)])
		p.color = theme.lightened(0.4 + randf() * 0.3)
		add_child(p)
		p.global_position = _reward_chest.global_position
		var angle := (TAU / 10.0) * i + randf_range(-0.2, 0.2)
		var dir := Vector2(cos(angle), sin(angle))
		var burst := p.create_tween()
		burst.set_parallel(true)
		burst.tween_property(p, "global_position", p.global_position + dir * randf_range(45, 85), 0.55)
		burst.tween_property(p, "modulate:a", 0.0, 0.55).set_delay(0.15)
		burst.chain().tween_callback(p.queue_free)

	# Bump scale
	var bump := create_tween()
	bump.tween_property(_reward_chest, "scale", Vector2(1.18, 0.82), 0.07)
	bump.tween_property(_reward_chest, "scale", Vector2.ONE, 0.18)\
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	# Give reward
	_play_cave_sfx(RELIC_REWARD_SFX, _reward_chest.global_position, -5.0)
	var granted_new := GameState.mark_cave_cleared(_current_cave_id)
	if granted_new:
		var relic_tex := GameState.make_relic_texture(_current_cave_id)
		boss_intro_banner.play_intro(
			GameState.cave_relic_name(_current_cave_id) + " Claimed!",
			"The relic accepts you.",
			GameState.cave_theme_color(_current_cave_id),
			relic_tex
		)
		var fly := FLYING_PICKUP_SCENE.instantiate()
		add_child(fly)
		fly.setup(relic_tex, _reward_chest.global_position, player, Vector2(2.9, 2.9), Color.WHITE, 0.05)
		await get_tree().create_timer(0.95).timeout
		await _play_cave_dialogue("relic_reward")

	# Fade out chest
	await get_tree().create_timer(0.4).timeout
	if is_instance_valid(_reward_chest):
		var fade := create_tween()
		fade.tween_property(_reward_chest, "modulate:a", 0.0, 0.4)
		fade.chain().tween_callback(_reward_chest.queue_free)

	_unlock_exit()

func _start_chest_sparkles() -> void:
	while is_instance_valid(_reward_chest) and not _chest_opened:
		await get_tree().create_timer(randf_range(0.25, 0.6)).timeout
		if not is_instance_valid(_reward_chest) or _chest_opened:
			break
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([Vector2(-3,-3), Vector2(3,-3), Vector2(3,3), Vector2(-3,3)])
		p.color = GameState.cave_theme_color(_current_cave_id).lightened(0.55)
		add_child(p)
		p.global_position = _reward_chest.global_position + Vector2(randf_range(-22, 22), randf_range(-8, 4))
		var dir := Vector2(randf_range(-0.4, 0.4), -1.0).normalized()
		var t := p.create_tween()
		t.set_parallel(true)
		t.tween_property(p, "global_position", p.global_position + dir * randf_range(28, 55), 0.65)
		t.tween_property(p, "modulate:a", 0.0, 0.65).set_delay(0.12)
		t.chain().tween_callback(p.queue_free)

func _shake_node(node: Node2D, duration: float, strength: float) -> void:
	var original_pos := node.position
	var elapsed := 0.0
	while elapsed < duration and is_instance_valid(node):
		var fade := 1.0 - elapsed / duration
		node.position = original_pos + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * fade
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	if is_instance_valid(node):
		node.position = original_pos

func _play_cave_dialogue(base_key: String) -> void:
	var specific_key := base_key + "_" + _current_cave_id
	if not DialogueLibrary.sequence(_dialogue_data, specific_key, {}).is_empty():
		await _play_dialogue(specific_key)
	else:
		await _play_dialogue(base_key)

func _play_entry_dialogue() -> void:
	await _play_cave_dialogue("cave_entry")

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

func _draw_cave_walls() -> void:
	var cave_theme := GameState.cave_theme_color(_current_cave_id)
	var cave_base := Color(0.105, 0.095, 0.13, 1.0)
	var cave_accent := cave_theme.darkened(0.58)
	var cave_floor_color := cave_base.lerp(cave_accent, 0.32)
	var cave_floor := Polygon2D.new()
	cave_floor.name = "CaveFloor"
	cave_floor.polygon = PackedVector2Array([
		Vector2(-CAVE_HALF_WIDTH, -CAVE_HALF_HEIGHT),
		Vector2(CAVE_HALF_WIDTH, -CAVE_HALF_HEIGHT),
		Vector2(CAVE_HALF_WIDTH, CAVE_HALF_HEIGHT),
		Vector2(-CAVE_HALF_WIDTH, CAVE_HALF_HEIGHT),
	])
	cave_floor.color = cave_floor_color
	cave_floor.z_index = -90
	add_child(cave_floor)

	var cave_wall_color := Color(0.18, 0.15, 0.2, 1.0).lerp(cave_theme.darkened(0.45), 0.18)
	var cave_border_color := Color(0.38, 0.34, 0.46, 1.0).lerp(cave_theme.darkened(0.18), 0.16)
	var wall_half := CAVE_WALL_THICKNESS * 0.5
	var wall_x := CAVE_HALF_WIDTH + wall_half
	var wall_y := CAVE_HALF_HEIGHT + wall_half
	var wall_specs := [
		{
			"position": Vector2(0, -wall_y),
			"polygon": PackedVector2Array([
				Vector2(-CAVE_HALF_WIDTH, -wall_half), Vector2(CAVE_HALF_WIDTH, -wall_half), Vector2(CAVE_HALF_WIDTH, wall_half), Vector2(-CAVE_HALF_WIDTH, wall_half),
			]),
			"line": PackedVector2Array([Vector2(-CAVE_HALF_WIDTH, wall_half), Vector2(CAVE_HALF_WIDTH, wall_half)]),
		},
		{
			"position": Vector2(0, wall_y),
			"polygon": PackedVector2Array([
				Vector2(-CAVE_HALF_WIDTH, -wall_half), Vector2(CAVE_HALF_WIDTH, -wall_half), Vector2(CAVE_HALF_WIDTH, wall_half), Vector2(-CAVE_HALF_WIDTH, wall_half),
			]),
			"line": PackedVector2Array([Vector2(-CAVE_HALF_WIDTH, -wall_half), Vector2(CAVE_HALF_WIDTH, -wall_half)]),
		},
		{
			"position": Vector2(-wall_x, 0),
			"polygon": PackedVector2Array([
				Vector2(-wall_half, -CAVE_HALF_HEIGHT), Vector2(wall_half, -CAVE_HALF_HEIGHT), Vector2(wall_half, CAVE_HALF_HEIGHT), Vector2(-wall_half, CAVE_HALF_HEIGHT),
			]),
			"line": PackedVector2Array([Vector2(wall_half, -CAVE_HALF_HEIGHT), Vector2(wall_half, CAVE_HALF_HEIGHT)]),
		},
		{
			"position": Vector2(wall_x, 0),
			"polygon": PackedVector2Array([
				Vector2(-wall_half, -CAVE_HALF_HEIGHT), Vector2(wall_half, -CAVE_HALF_HEIGHT), Vector2(wall_half, CAVE_HALF_HEIGHT), Vector2(-wall_half, CAVE_HALF_HEIGHT),
			]),
			"line": PackedVector2Array([Vector2(-wall_half, -CAVE_HALF_HEIGHT), Vector2(-wall_half, CAVE_HALF_HEIGHT)]),
		},
	]
	for wall in wall_specs:
		var fill := Polygon2D.new()
		fill.polygon = wall.polygon
		fill.color = cave_wall_color
		fill.position = wall.position
		fill.z_index = -80
		add_child(fill)

		var line := Line2D.new()
		line.points = wall.line
		line.default_color = cave_border_color
		line.width = 4.0
		line.position = wall.position
		line.z_index = -79
		add_child(line)
	return

	var theme := GameState.cave_theme_color(_current_cave_id)
	var floor_color := theme.darkened(0.18)
	var wall_color := Color(0.38, 0.32, 0.22, 1.0)   # warm stone brown, clearly ≠ black
	var border_color := Color(0.62, 0.54, 0.36, 1.0) # lighter stone trim

	# Background is the black outside. These generated pieces stay behind gameplay.
	var floor_fill := Polygon2D.new()
	floor_fill.polygon = PackedVector2Array([-560, -400, 560, -400, 560, 400, -560, 400])
	floor_fill.color = floor_color
	floor_fill.z_index = -90
	add_child(floor_fill)

	var walls := [
		[Vector2(0, -416),  PackedVector2Array([-560,-16, 560,-16, 560,16, -560,16])],
		[Vector2(0,  416),  PackedVector2Array([-560,-16, 560,-16, 560,16, -560,16])],
		[Vector2(-576, 0),  PackedVector2Array([-16,-400, 16,-400, 16,400, -16,400])],
		[Vector2( 576, 0),  PackedVector2Array([-16,-400, 16,-400, 16,400, -16,400])],
	]
	for wall_data in walls:
		var pos: Vector2 = wall_data[0]
		var poly: PackedVector2Array = wall_data[1]
		var fill := Polygon2D.new()
		fill.polygon = poly
		fill.color = wall_color
		fill.position = pos
		fill.z_index = -80
		add_child(fill)
		var line := Line2D.new()
		line.default_color = border_color
		line.width = 4.0
		match pos:
			Vector2(0, -416):  line.points = PackedVector2Array([Vector2(-560, 16), Vector2(560, 16)])
			Vector2(0, 416):   line.points = PackedVector2Array([Vector2(-560, -16), Vector2(560, -16)])
			Vector2(-576, 0):  line.points = PackedVector2Array([Vector2(16, -400), Vector2(16, 400)])
			Vector2(576, 0):   line.points = PackedVector2Array([Vector2(-16, -400), Vector2(-16, 400)])
		line.position = pos
		line.z_index = -79
		add_child(line)

func _apply_cave_theme() -> void:
	var theme := GameState.cave_theme_color(_current_cave_id)
	altar_visual.visible = false
	_style_cave_label(altar_label, Color(1, 1, 0.65, 1), 15)
	_style_cave_label(exit_label, Color(0.78, 1, 0.74, 1), 14)
	_style_cave_label(entrance_label, Color(1, 0.82, 0.4, 1), 13)
	exit_visual.color = Color(0.035, 0.025, 0.045, 1.0)
	if exit_frame:
		exit_frame.color = Color(0.22, 0.2, 0.26, 1.0)
	if exit_glow:
		exit_glow.visible = false
	altar_label.text = "%s\nALTAR" % GameState.cave_relic_name(_current_cave_id).to_upper()
	_set_entrance_status("LOCKED")
	exit_label.text = "EXIT"
	exit_label.visible = false

func _set_entrance_status(text: String, hud_text: String = "") -> void:
	if entrance_label == null:
		return
	var changed := _entrance_status_text != text
	_entrance_status_text = text
	entrance_label.text = text
	if changed and hud_text != "" and hud != null:
		hud.show_warning(hud_text)

func _style_cave_label(label: Label, color: Color, font_size: int) -> void:
	if label == null:
		return
	label.z_index = 20
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", MINECRAFT_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)

func _setup_altar_relic() -> void:
	relic_visual.texture = GameState.make_relic_texture(_current_cave_id)
	relic_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	relic_visual.scale = Vector2(3.0, 3.0)
	relic_visual.position = Vector2(0, 0)
	relic_visual.visible = true
	relic_visual.modulate = Color.WHITE if not GameState.has_cleared_cave(_current_cave_id) else Color(1, 1, 1, 0.45)
	if _relic_float_tween:
		_relic_float_tween.kill()
	_relic_float_tween = create_tween()
	_relic_float_tween.set_loops()
	_relic_float_tween.tween_property(relic_visual, "position", Vector2(0, -8), 0.65)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_relic_float_tween.tween_property(relic_visual, "position", Vector2(0, 0), 0.65)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _dismiss_relic() -> void:
	if not is_instance_valid(relic_visual) or not relic_visual.visible:
		return
	if _relic_float_tween:
		_relic_float_tween.kill()
	var theme := GameState.cave_theme_color(_current_cave_id)
	# Burst particles outward from the relic
	for i in 12:
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([Vector2(-3,-3), Vector2(3,-3), Vector2(3,3), Vector2(-3,3)])
		p.color = theme.lightened(0.4 + randf() * 0.3)
		add_child(p)
		p.global_position = relic_visual.global_position
		var angle := (TAU / 12.0) * i + randf_range(-0.15, 0.15)
		var dir := Vector2(cos(angle), sin(angle))
		var burst := p.create_tween()
		burst.set_parallel(true)
		burst.tween_property(p, "global_position", p.global_position + dir * randf_range(30, 65), 0.5)
		burst.tween_property(p, "modulate:a", 0.0, 0.5).set_delay(0.1)
		burst.chain().tween_callback(p.queue_free)
	# Flash bright then fade out the relic
	var flash := create_tween()
	flash.tween_property(relic_visual, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.12)
	flash.tween_property(relic_visual, "modulate", Color(1, 1, 1, 0.0), 0.35)
	flash.tween_callback(func() -> void: relic_visual.visible = false)
	await flash.finished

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
