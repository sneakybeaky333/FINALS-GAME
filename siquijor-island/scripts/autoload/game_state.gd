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
var caves_cleared: Array[int] = []
var return_scene := "res://scenes/world/world.tscn"

func save_player(player: CharacterBody2D) -> void:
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
