extends Node

signal upgrades_ready(choices: Array)

const UPGRADES := [
	{ "id": "extra_projectile",  "category": "Offense",  "name": "Extra Shot",        "desc": "Fire one additional projectile." },
	{ "id": "damage_up",         "category": "Offense",  "name": "Sharp Rounds",      "desc": "+25% bullet damage." },
	{ "id": "attack_speed",      "category": "Offense",  "name": "Rapid Fire",        "desc": "25% faster fire rate." },
	{ "id": "max_hp",            "category": "Defense",  "name": "Fortitude",         "desc": "+25 max HP and heal 25." },
	{ "id": "move_speed",        "category": "Defense",  "name": "Fleet Foot",        "desc": "+30 movement speed." },
	{ "id": "damage_reduction",  "category": "Defense",  "name": "Thick Skin",        "desc": "Take 20% less damage." },
	{ "id": "gather_speed",      "category": "Utility",  "name": "Nimble Hands",      "desc": "Gathering respawns 50% faster." },
	{ "id": "build_radius",      "category": "Utility",  "name": "Expand Territory",  "desc": "+100 build radius." },
	{ "id": "backpack_t2",       "category": "Utility",  "name": "Backpack T2",       "desc": "Inventory: 5 → 10 slots." },
	{ "id": "backpack_t3",       "category": "Utility",  "name": "Backpack T3",       "desc": "Inventory: 10 → 25 slots." },
]

var _applied: Array[String] = []

func roll_choices() -> Array:
	var pool := UPGRADES.duplicate()
	pool.shuffle()
	return pool.slice(0, 3)

func apply(upgrade_id: String, player: Node) -> void:
	_applied.append(upgrade_id)
	var weapon := player.get_node("Weapon")
	var xp_mgr := player.get_node("XPManager")
	match upgrade_id:
		"extra_projectile":
			weapon.extra_projectiles += 1
		"damage_up":
			weapon.damage = int(weapon.damage * 1.25)
		"attack_speed":
			weapon.fire_rate *= 0.75
		"max_hp":
			player.MAX_HP += 25
			player.hp = min(player.hp + 25, player.MAX_HP)
			player.get_node("../HUD").update_hp(player.hp, player.MAX_HP)
		"move_speed":
			player.SPEED += 30
		"damage_reduction":
			player.damage_reduction = min(player.damage_reduction + 0.2, 0.6)
		"gather_speed":
			var nodes := player.get_tree().get_nodes_in_group("resource_nodes")
			for n in nodes:
				n.respawn_time *= 0.5
		"build_radius":
			GameState.build_radius_bonus += 100.0
			var bm := player.get_node_or_null("../BuildingManager")
			if bm and bm.has_method("sync_radius_from_state"):
				bm.sync_radius_from_state()
		"backpack_t2":
			player.get_node("Inventory").MAX_SLOTS = 10
		"backpack_t3":
			player.get_node("Inventory").MAX_SLOTS = 25
