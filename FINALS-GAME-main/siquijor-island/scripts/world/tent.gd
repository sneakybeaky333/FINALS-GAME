extends Area2D

const UPGRADE_COSTS := [
	{ "wood": 10, "metal": 2 },
	{ "wood": 20, "metal": 5 },
	{ "wood": 35, "metal": 10 },
]
const RADIUS_BONUS := 120.0
const MAX_TIER := 3
const HEAL_RATE := 2.0
const HEAL_AMOUNT := 1

var tier := 0
var _heal_timer := 0.0
var _player_inside := false

@onready var label: Label = $Label

func _ready() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(80, 80)
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh_label()

func _process(delta: float) -> void:
	if not _player_inside:
		return
	_heal_timer -= delta
	if _heal_timer <= 0.0:
		_heal_timer = HEAL_RATE
		var player := get_tree().get_first_node_in_group("player")
		if player and player.hp < player.MAX_HP:
			player.hp = min(player.hp + HEAL_AMOUNT, player.MAX_HP)
			player.get_node("../HUD").update_hp(player.hp, player.MAX_HP)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	if tier >= MAX_TIER:
		return
	var cost: Dictionary = UPGRADE_COSTS[tier]
	var inv: Node = body.get_node("Inventory")
	for item in cost:
		if not inv.has_item(item, cost[item]):
			label.text = "Tent T%d\n[E] Upgrade\nNeed: %s" % [tier, _cost_string(cost)]
			return
	for item in cost:
		inv.remove_item(item, cost[item])
	tier += 1
	var bm: Node = get_node("/root/World/BuildingManager")
	bm.expand_radius(RADIUS_BONUS)
	_refresh_label()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = false

func _refresh_label() -> void:
	if tier >= MAX_TIER:
		label.text = "Tent [MAX]\n+Healing"
	else:
		label.text = "Tent T%d\n[E] Upgrade\n%s" % [tier, _cost_string(UPGRADE_COSTS[tier])]

func _cost_string(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost:
		parts.append("%d %s" % [cost[k], k])
	return " + ".join(parts)
