extends CharacterBody2D

const LOOT_PICKUP := preload("res://scenes/world/loot_pickup.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/normal enemies death.wav")
const SPEED := 80.0
const MAX_HP := 35
const DAMAGE := 10
const ATTACK_RANGE := 36.0
const ATTACK_RATE := 1.0
const SHOOT_RANGE := 240.0
const SHOOT_RATE := 1.6
const PROJECTILE_SPEED := 250.0
const PROJECTILE_DAMAGE := 6
const XP_VALUE := 20

var hp := MAX_HP
var _speed_mult := 1.0
var _state := 0  # 0=chase, 1=attack_wall
var _attack_timer := 0.0
var _shoot_timer := randf_range(0.15, 0.85)
var _target_wall: StaticBody2D = null

const MOB_SFX := {
	"slime":      "res://assets/sfx/enemies/mobs/slime.mp3",
	"bat":        "res://assets/sfx/enemies/mobs/bat.wav",
	"fire":       "res://assets/sfx/enemies/mobs/fire_minion.wav",
	"green_slime":"res://assets/sfx/enemies/mobs/druid_minions.wav",
}

var _minion_type := ""

const MINION_FRAME_PATHS := {
	"slime": ["res://assets/sprites/minions/MIn_Slime1.png","res://assets/sprites/minions/MIn_Slime2.png","res://assets/sprites/minions/MIn_Slime3.png","res://assets/sprites/minions/MIn_Slime4.png","res://assets/sprites/minions/MIn_Slime5.png","res://assets/sprites/minions/MIn_Slime6.png"],
	"bat": ["res://assets/sprites/minions/MIn_Bat1.png","res://assets/sprites/minions/MIn_Bat2.png","res://assets/sprites/minions/MIn_Bat3.png","res://assets/sprites/minions/MIn_Bat4.png","res://assets/sprites/minions/MIn_Bat5.png","res://assets/sprites/minions/MIn_Bat6.png"],
	"fire": ["res://assets/sprites/minions/Min_FireElement1.png","res://assets/sprites/minions/Min_FireElement2.png","res://assets/sprites/minions/Min_FireElement3.png","res://assets/sprites/minions/Min_FireElement4.png","res://assets/sprites/minions/Min_FireElement5.png","res://assets/sprites/minions/Min_FireElement6.png"],
	"green_slime": ["res://assets/sprites/minions/MIn_GreenSlime1.png","res://assets/sprites/minions/MIn_GreenSlime2.png","res://assets/sprites/minions/MIn_GreenSlime3.png","res://assets/sprites/minions/MIn_GreenSlime4.png","res://assets/sprites/minions/MIn_GreenSlime5.png","res://assets/sprites/minions/MIn_GreenSlime6.png"],
}

@onready var visual: Polygon2D = $Visual
@onready var sprite_visual: AnimatedSprite2D = $SpriteVisual
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar: ColorRect = $HPBar

func _ready() -> void:
	add_to_group("enemies")

func set_minion_type(type_name: String) -> void:
	_minion_type = type_name
	if not MINION_FRAME_PATHS.has(type_name):
		return
	var paths: Array = MINION_FRAME_PATHS[type_name]
	var frames := SpriteFrames.new()
	frames.add_animation("walk")
	frames.set_animation_loop("walk", true)
	frames.set_animation_speed("walk", 8.0)
	for path in paths:
		if ResourceLoader.exists(path):
			frames.add_frame("walk", load(path))
	if frames.get_frame_count("walk") > 0:
		sprite_visual.sprite_frames = frames
		sprite_visual.play("walk")
		sprite_visual.visible = true
		visual.visible = false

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
	if sprite_visual.visible:
		sprite_visual.modulate = Color(0.4, 0.4, 0.9, 1.0)

func remove_slow() -> void:
	_speed_mult = 1.0
	visual.color = Color(0.8, 0.15, 0.15)
	if sprite_visual.visible:
		sprite_visual.modulate = Color.WHITE

func _play_mob_sfx() -> void:
	var path: String = MOB_SFX.get(_minion_type, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = load(path)
	sfx.volume_db = -6.0
	sfx.max_distance = 600.0
	sfx.pitch_scale = randf_range(0.9, 1.1)
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func take_damage(amount: int) -> void:
	hp -= amount
	_update_hp_bar()
	if hp <= 0:
		_die()
		return
	_play_mob_sfx()
	visual.color = Color(1, 0.5, 0.5)
	if sprite_visual.visible:
		sprite_visual.modulate = Color(1.0, 0.5, 0.5, 1.0)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(self):
		visual.color = Color(0.8, 0.15, 0.15)
		if sprite_visual.visible:
			sprite_visual.modulate = Color.WHITE

func _update_hp_bar() -> void:
	var pct := float(hp) / float(MAX_HP)
	hp_bar.size.x = 28.0 * pct
	hp_bar.color = Color(1.0 - pct, pct, 0.0)

func _die() -> void:
	_play_mob_sfx()
	_spawn_death_burst(Color(1.0, 0.35, 0.22, 1.0), Color(1.0, 0.92, 0.65, 1.0))
	_play_death_sfx()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.get_node("XPManager").add_xp(XP_VALUE)
		if player.get("life_drain") == true:
			player.hp = min(player.hp + 3, player.MAX_HP)
			var hud := player.get_node_or_null("../HUD")
			if hud:
				hud.update_hp(player.hp, player.MAX_HP)
	_try_drop_loot()
	queue_free()

func _try_drop_loot() -> void:
	var roll := randf()
	var drop_type := ""
	if roll < 0.15:
		drop_type = "herb"
	elif roll < 0.25:
		drop_type = "rock"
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
	sfx.volume_db = -3.0
	sfx.max_distance = 650.0
	get_parent().add_child(sfx)
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
