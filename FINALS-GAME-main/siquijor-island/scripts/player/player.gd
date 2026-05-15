extends CharacterBody2D

var SPEED := 200.0
var MAX_HP := 100
var damage_reduction := 0.0
const CONTACT_DAMAGE_RATE := 1.0
const BANDAGE_HEAL := 30
const BANDAGE_COST := 2

var hp := MAX_HP
var _contact_timer := 0.0
var _invincible_timer := 0.0

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	var input := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	).normalized()
	velocity = input * SPEED
	move_and_slide()

	_contact_timer -= delta
	_invincible_timer -= delta
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body and body.is_in_group("enemies") and _contact_timer <= 0.0:
			take_damage(10)
			_contact_timer = CONTACT_DAMAGE_RATE

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("craft_bandage"):
		_craft_bandage()

func _craft_bandage() -> void:
	var inv := get_node("Inventory")
	if not inv.has_item("herb", BANDAGE_COST):
		return
	inv.remove_item("herb", BANDAGE_COST)
	hp = min(hp + BANDAGE_HEAL, MAX_HP)
	get_node("../HUD").update_hp(hp, MAX_HP)

func set_invincible(duration: float) -> void:
	_invincible_timer = duration

func take_damage(amount: int) -> void:
	if _invincible_timer > 0.0:
		return
	var actual := int(amount * (1.0 - damage_reduction))
	hp -= actual
	hp = max(hp, 0)
	get_node("../HUD").update_hp(hp, MAX_HP)
	if hp <= 0:
		var cave := get_node_or_null("/root/Cave")
		if cave:
			cave._on_player_died()
		else:
			var go := get_node_or_null("../GameOver")
			if go:
				go.show_game_over()
			else:
				get_tree().reload_current_scene()
