extends CharacterBody2D

var SPEED := 200.0
var MAX_HP := 100
var damage_reduction := 0.0
const CONTACT_DAMAGE_RATE := 1.0
const BANDAGE_HEAL := 30
const BANDAGE_COST := 2
const WALK_FRAME_RATE := 10.0
const PROJECTILE_HURT_RADIUS := 7.0

var hp := MAX_HP
var controls_locked := false
var _contact_timer := 0.0
var _invincible_timer := 0.0
var _walk_frame_time := 0.0

@onready var visual: Sprite2D = $Visual
@onready var footstep_sfx: AudioStreamPlayer2D = $FootstepSfx

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	if controls_locked:
		velocity = Vector2.ZERO
		_update_visual(Vector2.ZERO, delta)
		_update_footsteps(Vector2.ZERO)
		move_and_slide()
		return

	var input := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	).normalized()
	velocity = input * SPEED
	_update_visual(input, delta)
	_update_footsteps(input)
	move_and_slide()

	_contact_timer -= delta
	_invincible_timer -= delta
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body and body.is_in_group("enemies") and _contact_timer <= 0.0:
			take_damage(10)
			_contact_timer = CONTACT_DAMAGE_RATE

func _update_visual(input: Vector2, delta: float) -> void:
	if not visual:
		return
	if input.length_squared() > 0.0:
		_walk_frame_time += delta * WALK_FRAME_RATE
		visual.frame = int(_walk_frame_time) % max(visual.hframes, 1)
		if abs(input.x) > 0.01:
			visual.flip_h = input.x < 0.0
	else:
		_walk_frame_time = 0.0
		visual.frame = 0

func _update_footsteps(input: Vector2) -> void:
	if not footstep_sfx:
		return
	if not _footsteps_enabled_for_scene():
		if footstep_sfx.playing:
			footstep_sfx.stop()
		return
	if input.length_squared() > 0.0:
		if not footstep_sfx.playing:
			footstep_sfx.pitch_scale = randf_range(0.96, 1.04)
			footstep_sfx.play()
	elif footstep_sfx.playing:
		footstep_sfx.stop()

func _footsteps_enabled_for_scene() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return true
	var path := scene.scene_file_path
	return not (path.begins_with("res://scenes/cave/") or path.begins_with("res://scenes/warlock/"))

func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event.is_action_pressed("craft_bandage"):
		_craft_bandage()

func set_controls_locked(locked: bool) -> void:
	controls_locked = locked
	var weapon := get_node_or_null("Weapon")
	if weapon:
		weapon.controls_locked = locked

func get_projectile_hurt_radius() -> float:
	return PROJECTILE_HURT_RADIUS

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
