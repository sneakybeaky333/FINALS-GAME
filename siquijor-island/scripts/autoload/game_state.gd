extends Node

# Persists across scene changes
var player_hp := 100
var player_max_hp := 100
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
var inventory_max_slots := 15
var inventory_max_stack := 64
var hp_debuff := false
var build_radius_bonus := 0.0
var current_cave_id := ""
var caves_cleared: Array[String] = []
var return_scene := "res://scenes/world/world.tscn"
var has_saved_player := false
var resource_positions := {}

const TOOLS_TEXTURE := preload("res://assets/imported/Tools.png")
const RELICS_TEXTURE := preload("res://assets/imported/relics_sprites.png")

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

func reset_run() -> void:
	has_saved_player = false
	player_hp = 100
	player_max_hp = 100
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

func cave_display_name(cave_id: String) -> String:
	match normalize_cave_id(cave_id):
		"north":
			return "Frost"
		"east":
			return "Arcane"
		"south":
			return "Inferno"
		"west":
			return "Jungle"
		_:
			return "Relic"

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
	match normalize_cave_id(cave_id):
		"north":
			return Color(0.45, 0.72, 1.0, 1.0)
		"east":
			return Color(0.66, 0.42, 1.0, 1.0)
		"south":
			return Color(1.0, 0.4, 0.34, 1.0)
		"west":
			return Color(0.45, 0.95, 0.35, 1.0)
		_:
			return Color(0.9, 0.9, 0.9, 1.0)

func relic_region_for_cave(cave_id: String) -> Rect2:
	match normalize_cave_id(cave_id):
		"north":
			return Rect2(64, 0, 16, 16)
		"east":
			return Rect2(48, 0, 16, 16)
		"south":
			return Rect2(32, 0, 16, 16)
		"west":
			return Rect2(0, 0, 16, 16)
		_:
			return Rect2(16, 0, 16, 16)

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
		"metal":
			region = Rect2(0, 16, 16, 16)
		_:
			return null
	var atlas := AtlasTexture.new()
	atlas.atlas = TOOLS_TEXTURE
	atlas.region = region
	return atlas
