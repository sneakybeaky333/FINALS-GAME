extends Node

# Persists across scene changes
var player_hp := 150
var player_max_hp := 150
var player_speed := 200.0
var player_damage_reduction := 0.0
var inventory := {}
var xp := 0
var level := 1
var xp_to_next := 100
var weapon_damage := 10
var weapon_fire_rate := 0.3
var weapon_extra_projectiles := 0
var night_count := 0
var days_survived := 1
var relics := 0
var warlock_defeated := false
var inventory_max_slots := 15
var inventory_max_stack := 64
var hp_debuff := false
var build_radius_bonus := 0.0
var current_cave_id := ""
var caves_cleared: Array[String] = []
var return_scene := "res://scenes/world/world.tscn"
var has_saved_player := false
var intro_seen := false
var pending_intro_objective := false
var resource_positions := {}
# Quest steps: 0=gather, 1=build base, 2=survive night, 3=collect relics
var quest_step := 0

const TOOLS_TEXTURE := preload("res://assets/imported/Tools.png")
const RELICS_TEXTURE := preload("res://assets/imported/relics_sprites.png")
const CAVE_PROFILES := {
	"north": {
		"label": "Slime Grotto",
		"boss_name": "Slime King",
		"boss_texture": "res://assets/sprites/minibosses/MB_Slime_King.png",
		"theme": Color(0.34, 0.82, 0.9, 1.0),
		"relic_name": "Gel Relic",
		"relic_region": Rect2(64, 0, 16, 16),
		"voice": "cave1",
		"combat_profile": "north",
	},
	"east": {
		"label": "Moonlit Crypt",
		"boss_name": "Manananggal",
		"boss_texture": "res://assets/sprites/minibosses/MB_Manananggal.png",
		"theme": Color(0.78, 0.28, 0.88, 1.0),
		"relic_name": "Moonfang Relic",
		"relic_region": Rect2(48, 0, 16, 16),
		"voice": "cave2",
		"combat_profile": "east",
	},
	"south": {
		"label": "Santelmo Furnace",
		"boss_name": "Santelmo",
		"boss_texture": "res://assets/sprites/minibosses/MB_Santelmo.png",
		"theme": Color(1.0, 0.32, 0.16, 1.0),
		"relic_name": "Flame Relic",
		"relic_region": Rect2(32, 0, 16, 16),
		"voice": "cave3",
		"combat_profile": "south",
	},
	"west": {
		"label": "Engkanto Grove",
		"boss_name": "Engkanto",
		"boss_texture": "res://assets/sprites/minibosses/MB_Engkanto.png",
		"theme": Color(0.34, 0.86, 0.34, 1.0),
		"relic_name": "Grove Relic",
		"relic_region": Rect2(0, 0, 16, 16),
		"voice": "cave4",
		"combat_profile": "west",
	},
}

func save_player(player: CharacterBody2D) -> void:
	has_saved_player = true
	player_hp = player.hp
	player_max_hp = player.MAX_HP
	player_speed = player.SPEED
	player_damage_reduction = player.damage_reduction
	var inv := player.get_node("Inventory")
	inventory = inv.items.duplicate()
	inventory_max_slots = inv.MAX_SLOTS
	inventory_max_stack = inv.MAX_STACK
	var xp_mgr := player.get_node("XPManager")
	xp = xp_mgr.xp
	level = xp_mgr.level
	xp_to_next = xp_mgr._xp_to_next
	var wpn := player.get_node("Weapon")
	weapon_damage = wpn.damage
	weapon_fire_rate = wpn.fire_rate
	weapon_extra_projectiles = wpn.extra_projectiles

func load_player(player: CharacterBody2D) -> void:
	player.hp = player_hp
	player.MAX_HP = player_max_hp
	player.SPEED = player_speed
	player.damage_reduction = player_damage_reduction
	var inv := player.get_node("Inventory")
	inv.items = inventory.duplicate()
	inv.MAX_SLOTS = inventory_max_slots
	inv.MAX_STACK = inventory_max_stack
	var xp_mgr := player.get_node("XPManager")
	xp_mgr.xp = xp
	xp_mgr.level = level
	xp_mgr._xp_to_next = xp_to_next
	var wpn := player.get_node("Weapon")
	wpn.damage = weapon_damage
	wpn.fire_rate = weapon_fire_rate
	wpn.extra_projectiles = weapon_extra_projectiles

func drop_half_inventory() -> void:
	for key in inventory.keys():
		inventory[key] = inventory[key] / 2
		if inventory[key] == 0:
			inventory.erase(key)

func apply_hp_debuff() -> void:
	hp_debuff = true
	player_max_hp = int(player_max_hp * 0.85)
	player_hp = min(player_hp, player_max_hp)

func clear_hp_debuff() -> void:
	if hp_debuff:
		hp_debuff = false
		player_max_hp = int(player_max_hp / 0.85)

func start_new_game() -> void:
	reset_run(true)

func mark_intro_seen() -> void:
	intro_seen = true

func queue_intro_objective() -> void:
	pending_intro_objective = true

func should_play_intro() -> bool:
	return not intro_seen

func reset_run(reset_intro := false) -> void:
	has_saved_player = false
	player_hp = 150
	player_max_hp = 150
	player_speed = 200.0
	player_damage_reduction = 0.0
	relics = 0
	level = 1
	xp = 0
	xp_to_next = 100
	weapon_damage = 10
	weapon_fire_rate = 0.3
	weapon_extra_projectiles = 0
	night_count = 0
	days_survived = 1
	hp_debuff = false
	inventory = {}
	inventory_max_slots = 5
	inventory_max_stack = 64
	build_radius_bonus = 0.0
	resource_positions.clear()
	caves_cleared.clear()
	current_cave_id = ""
	return_scene = "res://scenes/world/world.tscn"
	pending_intro_objective = false
	quest_step = 0
	if reset_intro:
		intro_seen = false

func normalize_cave_id(cave_id: String) -> String:
	match cave_id.to_lower():
		"north", "east", "south", "west":
			return cave_id.to_lower()
		_:
			return "north"

func has_cleared_cave(cave_id: String) -> bool:
	return caves_cleared.has(normalize_cave_id(cave_id))

func mark_cave_cleared(cave_id: String) -> bool:
	var normalized := normalize_cave_id(cave_id)
	if has_cleared_cave(normalized):
		return false
	caves_cleared.append(normalized)
	relics = caves_cleared.size()
	return true

func clear_cave_context() -> void:
	current_cave_id = ""

func cave_profile(cave_id: String) -> Dictionary:
	return CAVE_PROFILES[normalize_cave_id(cave_id)]

func cave_display_name(cave_id: String) -> String:
	return String(cave_profile(cave_id).label)

func cave_boss_name(cave_id: String) -> String:
	return String(cave_profile(cave_id).boss_name)

func cave_boss_texture(cave_id: String) -> Texture2D:
	return load(String(cave_profile(cave_id).boss_texture)) as Texture2D

func cave_relic_name(cave_id: String) -> String:
	return String(cave_profile(cave_id).relic_name)

func cave_dialogue_voice_key(cave_id: String) -> String:
	return String(cave_profile(cave_id).voice)

func cave_combat_profile(cave_id: String) -> String:
	return String(cave_profile(cave_id).combat_profile)

func cave_short_code(cave_id: String) -> String:
	match normalize_cave_id(cave_id):
		"north":
			return "N"
		"east":
			return "E"
		"south":
			return "S"
		"west":
			return "W"
		_:
			return "?"

func cave_theme_color(cave_id: String) -> Color:
	return cave_profile(cave_id).theme

func relic_region_for_cave(cave_id: String) -> Rect2:
	return cave_profile(cave_id).relic_region

func yellow_relic_region() -> Rect2:
	return Rect2(16, 0, 16, 16)

func make_relic_texture(cave_id: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = RELICS_TEXTURE
	atlas.region = relic_region_for_cave(cave_id)
	return atlas

func make_yellow_relic_texture() -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = RELICS_TEXTURE
	atlas.region = yellow_relic_region()
	return atlas

func make_item_texture(item_type: String) -> Texture2D:
	var region := Rect2()
	match item_type:
		"wood":
			region = Rect2(32, 16, 16, 16)
		"rock":
			region = Rect2(0, 16, 16, 16)
		"herb":
			region = Rect2(16, 16, 16, 16)

			region = Rect2(0, 16, 16, 16)
		_:
			return null
	var atlas := AtlasTexture.new()
	atlas.atlas = TOOLS_TEXTURE
	atlas.region = region
	return atlas
