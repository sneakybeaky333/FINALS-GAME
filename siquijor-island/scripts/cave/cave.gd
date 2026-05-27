extends Node2D

const MINIBOSS_SCENE := preload("res://scenes/cave/miniboss.tscn")
const RELIC_SENTRY_SCENE := preload("res://scenes/cave/relic_sentry.tscn")
const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")
const RELIC_ACTIVATE_SFX := preload("res://assets/sfx/cave/when player activates the relic.wav")
const RELIC_REWARD_SFX := preload("res://assets/sfx/cave/when player get the relic after winning the cave.wav")
const ARENA_CLAMP_RECT := Rect2(-540.0, -380.0, 1080.0, 760.0)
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

var _miniboss_spawned := false
var _miniboss_defeated := false
var _guardians_remaining := 0
var _reward_sequence_started := false
var _exit_unlocked := false
var _current_cave_id := "north"
var _relic_float_tween: Tween = null
var _altar_player_inside := false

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

func _process(_delta: float) -> void:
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
	altar_label.text = "%s RELIC ALTAR\n[E] Awaken" % GameState.cave_display_name(_current_cave_id).to_upper()

func _on_altar_exited(body: Node) -> void:
	if not body.is_in_group("player") or _miniboss_spawned:
		return
	_altar_player_inside = false
	altar_label.text = "%s RELIC ALTAR" % GameState.cave_display_name(_current_cave_id).to_upper()

func _try_start_encounter() -> void:
	if _miniboss_spawned:
		return
	_miniboss_spawned = true
	_play_cave_sfx(RELIC_ACTIVATE_SFX, altar.global_position, -5.0)
	altar.set_deferred("monitoring", false)
	entrance_door.color = GameState.cave_theme_color(_current_cave_id).darkened(0.25)
	entrance_label.text = "Survive the shrine!"
	call_deferred("_spawn_encounter")

func _spawn_encounter() -> void:
	var boss := MINIBOSS_SCENE.instantiate()
	add_child(boss)
	boss.global_position = Vector2(0, -150)
	boss.setup_profile(_current_cave_id, ARENA_CLAMP_RECT)
	boss.defeated.connect(_on_boss_defeated)
	_spawn_guardians()

func _on_boss_defeated() -> void:
	_miniboss_defeated = true
	if _guardians_remaining > 0:
		entrance_label.text = "Guardians remain!"
		exit_visual.color = Color(0.6, 0.3, 0.3)
		return
	_start_reward_sequence()

func _spawn_guardians() -> void:
	for i in GUARDIAN_OFFSETS.size():
		var offset: Vector2 = GUARDIAN_OFFSETS[i]
		var guardian := RELIC_SENTRY_SCENE.instantiate()
		add_child(guardian)
		guardian.global_position = altar.global_position + offset
		guardian.setup_profile(_current_cave_id, i, ARENA_CLAMP_RECT, altar.global_position)
		guardian.defeated.connect(_on_guardian_defeated)
		_guardians_remaining += 1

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
	_unlock_exit()

func _apply_cave_theme() -> void:
	var theme := GameState.cave_theme_color(_current_cave_id)
	background.color = theme.darkened(0.82)
	altar_visual.color = theme.darkened(0.1)
	altar_label.text = "%s RELIC ALTAR" % GameState.cave_display_name(_current_cave_id).to_upper()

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
	title.text = "%s RELIC CLAIMED!" % GameState.cave_display_name(_current_cave_id).to_upper()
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

func _play_cave_sfx(stream: AudioStream, source_position: Vector2, volume_db: float = -6.0) -> void:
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
