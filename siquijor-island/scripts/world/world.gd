extends Node2D

const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")
const RESOURCE_NODE_SCENE := preload("res://scenes/world/resources/resource_node.tscn")
const CHEST_OPEN_SFX := preload("res://assets/sfx/chest/open sfx.mp3")

@onready var day_night_timer: Timer = $DayNightTimer
@onready var player: CharacterBody2D = $Player
@onready var resource_nodes: Node2D = $ResourceNodes
@onready var iso_tile_map: TileMapLayer = $IsometricMap/TileMapLayer
@onready var iso_collision_map: TileMapLayer = $IsometricMap/CollisionLayer
@onready var hud = $HUD
@onready var building_manager: Node2D = $BuildingManager
@onready var wave_spawner: Node2D = $WaveSpawner
@onready var level_up_screen = $LevelUpScreen
@onready var night_modulate: CanvasModulate = $NightModulate
@onready var player_night_light: PointLight2D = $Player/NightLight
@onready var night_vignette_layer: CanvasLayer = $NightVignette
@onready var night_vignette_overlay: ColorRect = $NightVignette/Overlay

const TENT_POSITION := Vector2(0, 0)
const MAP_HALF := 800.0
const TENT_CLEAR_RADIUS := 150.0
const COLLISION_MARKER_ATLAS := Vector2i(0, 0)
const RESOURCE_RESPAWN_TIME := 20.0
const RESOURCE_TARGET_COUNTS := {
	0: 10,
	1: 6,
	2: 6,
	3: 3,
	4: 4,
}
const BLOCKED_TERRAIN_ROWS := {
	2: true,
}

var _night_count := 0
var _iso_spawn_cells: Array[Vector2i] = []
var _night_vignette_strength := 0.0

func _process(_delta: float) -> void:
	_update_night_vignette_center()

func _ready() -> void:
	add_to_group("world_root")
	_setup_ocean_background()
	MusicManager.play("day")
	_night_count = GameState.night_count
	if GameState.has_saved_player:
		GameState.load_player(player)
		hud.update_hp(player.hp, player.MAX_HP)
		if GameState.hp_debuff:
			day_night_timer.skip_to_sunset()
	_hide_runtime_collision_visuals()
	_ensure_resource_node_counts()
	_cache_iso_spawn_cells()
	_restore_or_randomize_resource_nodes()
	hud.update_day(GameState.days_survived)
	day_night_timer.phase_changed.connect(_on_phase_changed)
	hud.connect_day_night(day_night_timer)
	hud.connect_build_manager(building_manager)
	building_manager.build_mode_changed.connect(_on_build_placed)
	_update_night_filter("day", true)
	if GameState.pending_intro_objective:
		GameState.pending_intro_objective = false
		call_deferred("_show_intro_objective")
	for node in resource_nodes.get_children():
		node.gathered.connect(_on_resource_gathered.bind(node))
	wave_spawner.wave_cleared.connect(_on_wave_cleared)
	player.get_node("XPManager").leveled_up.connect(_on_leveled_up)

func _randomize_resource_nodes() -> void:
	var near_tree_count := 0
	for node in resource_nodes.get_children():
		if node.resource_type == 0 and near_tree_count < 3:
			node.global_position = _near_base_pos(180.0, 340.0)
			near_tree_count += 1
		else:
			node.global_position = _random_map_pos()
	_save_resource_positions()

func _near_base_pos(min_dist: float, max_dist: float) -> Vector2:
	for _attempt in 60:
		var angle := randf() * TAU
		var dist := randf_range(min_dist, max_dist)
		var pos := Vector2(cos(angle), sin(angle)) * dist
		if pos.length() >= TENT_CLEAR_RADIUS:
			return pos
	return Vector2(randf_range(-max_dist, max_dist), randf_range(-max_dist, max_dist))

func _restore_or_randomize_resource_nodes() -> void:
	if _can_restore_resource_positions():
		for node in resource_nodes.get_children():
			node.global_position = GameState.resource_positions[node.name]
		return
	_randomize_resource_nodes()

func _can_restore_resource_positions() -> bool:
	if GameState.resource_positions.size() == 0:
		return false
	for node in resource_nodes.get_children():
		if not GameState.resource_positions.has(node.name):
			return false
	return true

func _save_resource_positions() -> void:
	GameState.resource_positions.clear()
	for node in resource_nodes.get_children():
		GameState.resource_positions[node.name] = node.global_position

func _ensure_resource_node_counts() -> void:
	var counts := {}
	for node in resource_nodes.get_children():
		var type := int(node.resource_type)
		counts[type] = int(counts.get(type, 0)) + 1
		node.respawn_time = RESOURCE_RESPAWN_TIME

	for type in RESOURCE_TARGET_COUNTS:
		var target := int(RESOURCE_TARGET_COUNTS[type])
		var current := int(counts.get(type, 0))
		for i in range(target - current):
			var node := RESOURCE_NODE_SCENE.instantiate()
			node.name = "%sExtra%d" % [_resource_prefix(type), i + 1]
			node.resource_type = type
			node.respawn_time = RESOURCE_RESPAWN_TIME
			resource_nodes.add_child(node)

func _resource_prefix(type: int) -> String:
	match type:
		0:
			return "Tree"
		1:
			return "Rock"
		2:
			return "Herb"
		3:
			return "Chest"
		4:
			return "Metal"
	return "Resource"

func _hide_runtime_collision_visuals() -> void:
	if iso_collision_map:
		iso_collision_map.visible = false
	if iso_tile_map == null:
		return
	for cell in iso_tile_map.get_used_cells():
		if iso_tile_map.get_cell_atlas_coords(cell) == COLLISION_MARKER_ATLAS:
			iso_tile_map.erase_cell(cell)

func _cache_iso_spawn_cells() -> void:
	if iso_tile_map == null:
		return
	_iso_spawn_cells.clear()
	var iso_map := iso_tile_map.get_parent()
	for cell in iso_tile_map.get_used_cells():
		var atlas := iso_tile_map.get_cell_atlas_coords(cell)
		if BLOCKED_TERRAIN_ROWS.has(atlas.y):
			continue
		if iso_collision_map and iso_collision_map.get_cell_source_id(cell) != -1:
			continue
		if iso_map and iso_map.has_method("is_cell_walkable") and not iso_map.is_cell_walkable(cell):
			continue
		_iso_spawn_cells.append(cell)

func _random_map_pos() -> Vector2:
	if _iso_spawn_cells.size() > 0:
		for attempt in 80:
			var cell: Vector2i = _iso_spawn_cells.pick_random()
			var tile_pos: Vector2 = iso_tile_map.to_global(iso_tile_map.map_to_local(cell))
			if tile_pos.length() >= TENT_CLEAR_RADIUS:
				return tile_pos
	var pos := Vector2.ZERO
	while pos.length() < TENT_CLEAR_RADIUS:
		pos = Vector2(
			randf_range(-MAP_HALF, MAP_HALF),
			randf_range(-MAP_HALF, MAP_HALF)
		)
	return pos

func _on_phase_changed(phase: String) -> void:
	_update_night_filter(phase)
	if phase == "night":
		MusicManager.play("night")
		_clear_enemies()
		player.global_position = TENT_POSITION
		player.set_invincible(2.0)
		_night_count += 1
		wave_spawner.start_wave(_night_count)
		hud.update_wave(_night_count)
		# Advance from build step to survive-night step
		if GameState.quest_step == 1:
			var bm := building_manager
			if bm and bm.has_method("base_build_status") and bm.base_build_status()["ready"]:
				GameState.quest_step = 2
	elif phase == "day":
		MusicManager.play("day")
		_clear_enemies()
		GameState.days_survived += 1
		hud.update_day(GameState.days_survived)
		# Advance from survive-night step to collect relics step
		if GameState.quest_step == 2:
			GameState.quest_step = 3

func _update_night_filter(phase: String, instant := false) -> void:
	if night_modulate == null or player_night_light == null or night_vignette_layer == null:
		return
	var target_color := Color(0.5, 0.52, 0.68, 1.0) if phase == "night" else Color.WHITE
	var target_energy := 0.82 if phase == "night" else 0.0
	var target_vignette := 1.0 if phase == "night" else 0.0
	if instant:
		night_modulate.color = target_color
		player_night_light.energy = target_energy
		player_night_light.enabled = phase == "night"
		_set_night_vignette_strength(target_vignette)
		night_vignette_layer.visible = phase == "night"
		return
	player_night_light.enabled = true
	night_vignette_layer.visible = true
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(night_modulate, "color", target_color, 1.2)
	tween.tween_property(player_night_light, "energy", target_energy, 1.2)
	tween.tween_method(Callable(self, "_set_night_vignette_strength"), _night_vignette_strength, target_vignette, 1.2)
	if phase != "night":
		tween.chain().tween_callback(func() -> void:
			if is_instance_valid(player_night_light):
				player_night_light.enabled = false
			if is_instance_valid(night_vignette_layer):
				night_vignette_layer.visible = false
		)

func _set_night_vignette_strength(value: float) -> void:
	_night_vignette_strength = value
	if night_vignette_overlay == null:
		return
	var material := night_vignette_overlay.material as ShaderMaterial
	if material:
		material.set_shader_parameter("strength", value)

func _update_night_vignette_center() -> void:
	if night_vignette_overlay == null or not night_vignette_layer.visible:
		return
	var material := night_vignette_overlay.material as ShaderMaterial
	if material == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var player_screen_pos := viewport_size * 0.5
	var camera := get_viewport().get_camera_2d()
	if camera and player:
		player_screen_pos = (player.global_position - camera.global_position) * camera.zoom + viewport_size * 0.5
	material.set_shader_parameter("viewport_size", viewport_size)
	material.set_shader_parameter("player_screen_pos", player_screen_pos)

func _show_intro_objective() -> void:
	if hud and hud.has_method("play_objective_intro"):
		hud.play_objective_intro()

func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()


func _on_wave_cleared(_wave: int) -> void:
	player.get_node("XPManager").add_xp(50)
	if GameState.hp_debuff:
		GameState.clear_hp_debuff()
		player.MAX_HP = GameState.player_max_hp
	if day_night_timer.has_method("skip_to_morning"):
		day_night_timer.skip_to_morning()

func _on_leveled_up(level: int) -> void:
	var upgrade_mgr := player.get_node("UpgradeManager")
	var choices: Array = upgrade_mgr.roll_choices()
	level_up_screen.show_choices(choices, upgrade_mgr)
	hud.show_level(level)

func _on_build_placed(_active: bool, _type_name: String, _details: String = "") -> void:
	if GameState.quest_step != 1:
		return
	if building_manager.base_build_status()["ready"]:
		GameState.quest_step = 2

func _check_gather_quest() -> void:
	if GameState.quest_step != 0:
		return
	var inv := player.get_node_or_null("Inventory")
	if inv == null:
		return
	if inv.get_count("wood") >= 5 and inv.get_count("rock") >= 3:
		GameState.quest_step = 1

func _on_resource_gathered(type: int, amount: int, source_node: Node2D) -> void:
	if type == 3:
		_open_chest(source_node.global_position)
		return
	var item_type := _type_to_string(type)
	var added: int = player.get_node("Inventory").add_item(item_type, amount)
	_check_gather_quest()
	if added > 0:
		_spawn_collect_fly(
			GameState.make_item_texture(item_type),
			source_node.global_position,
			min(added, 3),
			Vector2(1.45, 1.45)
		)

func _open_chest(source_position: Vector2) -> void:
	_play_world_sfx(CHEST_OPEN_SFX, source_position, -5.0)
	if randf() < 0.25:
		# Buff - show upgrade cards
		hud.show_warning("A mysterious power emanates from the chest!")
		var upgrade_mgr := player.get_node("UpgradeManager")
		var choices: Array = upgrade_mgr.roll_choices()
		level_up_screen.show_choices(choices, upgrade_mgr, true)
	else:
		# Random loot drop
		var inv := player.get_node("Inventory")
		var loot := [
			["wood",  randi_range(2, 5)],
			["rock",  randi_range(1, 3)],
			["herb",  randi_range(1, 3)],
			["rock", randi_range(1, 2)],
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
		4: return "rock"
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

func _setup_ocean_background() -> void:
	# Replace the existing background polygon with a large ocean-colored one
	var bg := get_node_or_null("Background")
	if bg and bg is Polygon2D:
		(bg as Polygon2D).color = Color(0.08, 0.38, 0.62, 1.0)
		(bg as Polygon2D).polygon = PackedVector2Array([
			Vector2(-8000, -8000), Vector2(8000, -8000),
			Vector2(8000, 8000), Vector2(-8000, 8000)
		])
	# Add shimmer strips to suggest water movement
	for i in 6:
		var strip := Polygon2D.new()
		var sx := randf_range(-6000.0, 6000.0)
		var sy := randf_range(-6000.0, 6000.0)
		strip.polygon = PackedVector2Array([
			Vector2(sx, sy), Vector2(sx + randf_range(200, 600), sy),
			Vector2(sx + randf_range(200, 600), sy + 6), Vector2(sx, sy + 6)
		])
		strip.color = Color(0.4, 0.72, 0.9, 0.18)
		strip.z_index = -99
		add_child(strip)
		var tween := create_tween().set_loops()
		tween.tween_property(strip, "modulate:a", 0.0, randf_range(1.5, 3.0))
		tween.tween_property(strip, "modulate:a", 1.0, randf_range(1.5, 3.0))

func _play_world_sfx(stream: AudioStream, source_position: Vector2, volume_db: float = -3.0) -> void:
	if stream == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = stream
	sfx.volume_db = volume_db
	sfx.max_distance = 700.0
	add_child(sfx)
	sfx.global_position = source_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
