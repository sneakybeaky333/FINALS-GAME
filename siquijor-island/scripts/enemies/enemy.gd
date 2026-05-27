extends CharacterBody2D

const LOOT_PICKUP := preload("res://scenes/world/loot_pickup.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/normal enemies death.wav")
const SPEED := 80.0
const MAX_HP := 20
const DAMAGE := 10
const ATTACK_RANGE := 36.0
const ATTACK_RATE := 1.0
const SHOOT_RANGE := 240.0
const SHOOT_RATE := 1.6
const PROJECTILE_SPEED := 250.0
const PROJECTILE_DAMAGE := 8
const XP_VALUE := 20

var hp := MAX_HP
var _speed_mult := 1.0
var _state := 0  # 0=chase, 1=attack_wall
var _attack_timer := 0.0
var _shoot_timer := randf_range(0.15, 0.85)
var _target_wall: StaticBody2D = null

@onready var visual: Polygon2D = $Visual
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar: ColorRect = $HPBar

func _ready() -> void:
	add_to_group("enemies")

func _physics_process(delta: float) -> void:
	_attack_timer -= delta
	_shoot_timer -= delta
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return

	if _state == 0:
		var dir: Vector2 = (player.global_position - global_position).normalized()
		velocity = dir * SPEED * _speed_mult
		move_and_slide()
		if global_position.distance_to(player.global_position) <= SHOOT_RANGE and _shoot_timer <= 0.0:
			_fire_projectile(dir)
			_shoot_timer = SHOOT_RATE + randf_range(-0.15, 0.2)
		_check_wall_blocking()
	else:
		velocity = Vector2.ZERO
		if is_instance_valid(_target_wall):
			if _attack_timer <= 0.0:
				_target_wall.take_damage(DAMAGE)
				_attack_timer = ATTACK_RATE
			if global_position.distance_to(_target_wall.global_position) > ATTACK_RANGE * 2:
				_state = 0
				_target_wall = null
		else:
			_state = 0
			_target_wall = null

func _check_wall_blocking() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if is_instance_valid(collider) and collider.is_in_group("structures"):
			_target_wall = collider as StaticBody2D
			_state = 1
			return

func apply_slow(factor: float) -> void:
	_speed_mult = factor
	visual.color = Color(0.4, 0.4, 0.9)

func remove_slow() -> void:
	_speed_mult = 1.0
	visual.color = Color(0.8, 0.15, 0.15)

func take_damage(amount: int) -> void:
	hp -= amount
	_update_hp_bar()
	if hp <= 0:
		_die()
		return
	visual.color = Color(1, 0.5, 0.5)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		visual.color = Color(0.8, 0.15, 0.15)

func _update_hp_bar() -> void:
	var pct := float(hp) / float(MAX_HP)
	hp_bar.size.x = 28.0 * pct
	hp_bar.color = Color(1.0 - pct, pct, 0.0)

func _die() -> void:
	_spawn_death_burst(Color(1.0, 0.35, 0.22, 1.0), Color(1.0, 0.92, 0.65, 1.0))
	_play_death_sfx()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.get_node("XPManager").add_xp(XP_VALUE)
	_try_drop_loot()
	queue_free()

func _try_drop_loot() -> void:
	var roll := randf()
	var drop_type := ""
	if roll < 0.15:
		drop_type = "herb"
	elif roll < 0.25:
		drop_type = "metal"
	if drop_type == "":
		return
	var pickup := LOOT_PICKUP.instantiate()
	pickup.item_type = drop_type
	pickup.amount = 1
	get_parent().add_child(pickup)
	pickup.global_position = global_position

func _fire_projectile(dir: Vector2) -> void:
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + dir * 18.0
	bullet.damage = PROJECTILE_DAMAGE
	bullet.friendly = false
	bullet.launch(dir, PROJECTILE_SPEED)

func _spawn_death_burst(primary: Color, accent: Color) -> void:
	var burst := DEATH_BURST_SCENE.instantiate()
	burst.primary_color = primary
	burst.accent_color = accent
	get_parent().add_child(burst)
	burst.global_position = global_position

func _play_death_sfx() -> void:
	if DEATH_SFX == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = DEATH_SFX
	sfx.volume_db = -7.0
	sfx.max_distance = 650.0
	get_parent().add_child(sfx)
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
