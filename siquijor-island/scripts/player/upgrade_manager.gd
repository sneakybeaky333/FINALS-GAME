extends Node

const UPGRADES := [
	{ "id": "extra_projectile",  "category": "Offense",  "name": "Extra Shot",        "desc": "Fire one additional projectile." },
	{ "id": "damage_up",         "category": "Offense",  "name": "Sharp Rounds",      "desc": "+25% bullet damage." },
	{ "id": "attack_speed",      "category": "Offense",  "name": "Rapid Fire",        "desc": "25% faster fire rate." },
	{ "id": "max_hp",            "category": "Defense",  "name": "Fortitude",         "desc": "+25 max HP and heal 25." },
	{ "id": "move_speed",        "category": "Defense",  "name": "Fleet Foot",        "desc": "+30 movement speed." },
	{ "id": "damage_reduction",  "category": "Defense",  "name": "Thick Skin",        "desc": "Take 20% less damage." },
	{ "id": "life_drain",        "category": "Utility",  "name": "Life Drain",        "desc": "Killing enemies heals 3 HP." },
	{ "id": "adrenaline",        "category": "Utility",  "name": "Adrenaline",        "desc": "+50% damage when below 30% HP." },
	{ "id": "backpack_t2",       "category": "Utility",  "name": "Backpack T2",       "desc": "Inventory: 5 -> 10 slots." },
	{ "id": "backpack_t3",       "category": "Utility",  "name": "Backpack T3",       "desc": "Inventory: 10 -> 25 slots." },
]

var _applied: Array[String] = []

func roll_choices() -> Array:
	var pool := UPGRADES.duplicate()
	pool.shuffle()
	return pool.slice(0, 3)

func apply(upgrade_id: String, player: Node) -> void:
	_applied.append(upgrade_id)
	var weapon := player.get_node("Weapon")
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
		"life_drain":
			player.life_drain = true
		"adrenaline":
			player.adrenaline = true
		"backpack_t2":
			player.get_node("Inventory").MAX_SLOTS = 10
		"backpack_t3":
			player.get_node("Inventory").MAX_SLOTS = 25
