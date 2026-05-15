extends Node2D

const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")

@onready var day_night_timer: Timer = $DayNightTimer
@onready var player: CharacterBody2D = $Player
@onready var resource_nodes: Node2D = $ResourceNodes
@onready var hud = $HUD
@onready var building_manager: Node2D = $BuildingManager
@onready var wave_spawner: Node2D = $WaveSpawner
@onready var level_up_screen = $LevelUpScreen

const TENT_POSITION := Vector2(0, 0)
const WARLOCK_P1_SCENE := preload("res://scenes/warlock/warlock_p1.tscn")
const MAP_HALF := 800.0
const TENT_CLEAR_RADIUS := 150.0

var _night_count := 0
var _warlock_active := false
var _phase2_transition_started := false

func _ready() -> void:
	if GameState.level > 1:
		GameState.load_player(player)
		hud.update_hp(player.hp, player.MAX_HP)
		if GameState.hp_debuff:
			day_night_timer.skip_to_sunset()
	_randomize_resource_nodes()
	hud.update_day(GameState.days_survived)
	day_night_timer.phase_changed.connect(_on_phase_changed)
	hud.connect_day_night(day_night_timer)
	hud.connect_build_manager(building_manager)
	for node in resource_nodes.get_children():
		node.gathered.connect(_on_resource_gathered.bind(node))
	wave_spawner.wave_cleared.connect(_on_wave_cleared)
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)

func _randomize_resource_nodes() -> void:
	for node in resource_nodes.get_children():
		node.global_position = _random_map_pos()

func _random_map_pos() -> Vector2:
	var pos := Vector2.ZERO
	while pos.length() < TENT_CLEAR_RADIUS:
		pos = Vector2(
			randf_range(-MAP_HALF, MAP_HALF),
			randf_range(-MAP_HALF, MAP_HALF)
		)
	return pos

func _on_phase_changed(phase: String) -> void:
	if phase == "night":
		_clear_enemies()
		player.global_position = TENT_POSITION
		player.set_invincible(2.0)
		_night_count += 1
		wave_spawner.start_wave(_night_count)
		hud.update_wave(_night_count)
		if _warlock_active:
			_spawn_warlock_p1()
	elif phase == "day":
		_clear_enemies()
		_randomize_resource_nodes()
		GameState.days_survived += 1
		hud.update_day(GameState.days_survived)

func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()

func _spawn_warlock_p1() -> void:
	var boss := WARLOCK_P1_SCENE.instantiate()
	add_child(boss)
	boss.global_position = Vector2(500, 500)
	boss.phase1_defeated.connect(_on_warlock_p1_defeated)

func _on_warlock_p1_defeated() -> void:
	if _phase2_transition_started:
		return
	_phase2_transition_started = true
	GameState.save_player(player)
	call_deferred("_enter_warlock_arena")

func _enter_warlock_arena() -> void:
	get_tree().change_scene_to_file("res://scenes/warlock/arena.tscn")

func activate_warlock() -> void:
	_warlock_active = true
	hud.show_warning("THE WARLOCK COMES AT NIGHTFALL!")

func _on_wave_cleared(_wave: int) -> void:
	player.get_node("XPManager").add_xp(50)
	if GameState.hp_debuff:
		GameState.clear_hp_debuff()
		player.MAX_HP = GameState.player_max_hp

func _on_leveled_up(level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)
	hud.show_level(level)

func _on_resource_gathered(type: int, amount: int, source_node: Node2D) -> void:
	if type == 3:
		_open_chest(source_node.global_position)
		return
	var item_type := _type_to_string(type)
	var added: int = player.get_node("Inventory").add_item(item_type, amount)
	if added > 0:
		_spawn_collect_fly(
			GameState.make_item_texture(item_type),
			source_node.global_position,
			min(added, 3),
			Vector2(1.45, 1.45)
		)

func _open_chest(source_position: Vector2) -> void:
	if randf() < 0.25:
		# Buff - show upgrade cards
		hud.show_warning("A mysterious power emanates from the chest!")
		var upgrade_mgr := player.get_node("UpgradeManager")
		var choices: Array = upgrade_mgr.roll_choices()
		level_up_screen.show_choices(choices, upgrade_mgr)
	else:
		# Random loot drop
		var inv := player.get_node("Inventory")
		var loot := [
			["wood",  randi_range(2, 5)],
			["rock",  randi_range(1, 3)],
			["herb",  randi_range(1, 3)],
			["metal", randi_range(1, 2)],
		]
		loot.shuffle()
		var dropped: Array[String] = []
		for entry in loot.slice(0, randi_range(2, 4)):
			var added: int = inv.add_item(entry[0], entry[1])
			if added > 0:
				dropped.append("%dx %s" % [added, entry[0]])
				_spawn_collect_fly(GameState.make_item_texture(entry[0]), source_position, min(added, 3), Vector2(1.35, 1.35))
		if dropped.size() > 0:
			hud.show_warning("Chest: " + ", ".join(dropped))

func _type_to_string(type: int) -> String:
	match type:
		0: return "wood"
		1: return "rock"
		2: return "herb"
		3: return "chest"
		4: return "metal"
	return "unknown"

func _spawn_collect_fly(texture: Texture2D, source_position: Vector2, count: int, icon_scale: Vector2) -> void:
	if texture == null or not is_instance_valid(player):
		return
	for i in count:
		var fly := FLYING_PICKUP_SCENE.instantiate()
		add_child(fly)
		fly.setup(
			texture,
			source_position + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
			player,
			icon_scale,
			Color.WHITE,
			float(i) * 0.04
		)
