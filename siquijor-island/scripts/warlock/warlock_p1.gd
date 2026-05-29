extends CharacterBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const FIREBALL_TEXTURE := preload("res://assets/imported/fireball_sprites.png")
const FIREBALL_REGIONS := [
	Rect2(0, 0, 16, 16),
	Rect2(16, 0, 16, 16),
	Rect2(32, 0, 16, 16),
	Rect2(48, 0, 16, 16),
]
const FIREBALL_SCALE := Vector2(2.8, 2.8)
const FIREBALL_HIT_RADIUS := 5.5
const MAX_HP := 350
const BULLET_SPEED := 260.0
const WALK_REGIONS := [
	Rect2(0, 64, 64, 64),
	Rect2(64, 64, 64, 64),
	Rect2(128, 64, 64, 64),
	Rect2(192, 64, 64, 64),
	Rect2(256, 64, 64, 64),
]
const ATTACK_REGION := Rect2(320, 64, 64, 64)
const ANIM_STEP := 0.18
const ATTACK_POSE_TIME := 0.3
const SFX_FIREBALL := preload("res://assets/sfx/enemies/warlock/fireball.wav")
const SFX_BOX := preload("res://assets/sfx/enemies/warlock/box attack.mp3")

var hp := MAX_HP
var _phase_timer := 0.0
var _anim_timer := 0.0
var _anim_index := 0
var _attack_pose_timer := 0.0
var _dead := false
var _attack_index := 0

signal phase1_defeated

@onready var visual: Sprite2D = $Visual

func _ready() -> void:
	add_to_group("enemies")
	hp = MAX_HP
	visual.region_rect = WALK_REGIONS[_anim_index]
	_start_attack_cycle()

func _process(delta: float) -> void:
	_advance_anim(delta)

func _start_attack_cycle() -> void:
	await _wait(1.2)
	while _is_active():
		match _attack_index % 4:
			0: await _attack_slime_cascade()
			1: await _attack_nightmare_spiral()
			2: await _attack_inferno_wheel()
			3: await _attack_petal_ring()
		_attack_index += 1
		await _wait(1.0)

func _attack_slime_cascade() -> void:
	if not _is_active(): return
	_show_attack_pose()
	_play_sfx(SFX_BOX, 0.9)
	var cols := 5
	var xs: Array[float] = [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]
	xs.shuffle()
	for x in xs.slice(0, cols):
		_spawn_projectile(Vector2.DOWN, BULLET_SPEED * 0.68, 14, -1, Vector2(x, -500.0), true)
	var still_active := await _wait(0.5)
	if not still_active: return
	xs.shuffle()
	for x in xs.slice(0, cols - 1):
		_spawn_projectile(Vector2.DOWN, BULLET_SPEED * 0.72, 13, -1, Vector2(x + 50.0, -500.0), true)

func _attack_nightmare_spiral() -> void:
	if not _is_active(): return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 0.85)
	var bursts := 3
	var per_burst := 5
	for burst in bursts:
		if not _is_active(): return
		for i in per_burst:
			var angle := _phase_timer + (TAU / per_burst) * i
			var color_index := (burst + i) % FIREBALL_REGIONS.size()
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.9, 15, color_index, global_position, true)
		_phase_timer += 0.48
		var still_active := await _wait(0.3)
		if not still_active: return

func _attack_inferno_wheel() -> void:
	if not _is_active(): return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 1.1)
	var rounds := 4
	var per_round := 4
	for rnd in rounds:
		if not _is_active(): return
		for i in per_round:
			var angle := _phase_timer + (TAU / per_round) * i
			var color_index := (rnd + i) % FIREBALL_REGIONS.size()
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.95, 14, color_index, global_position, true)
		_phase_timer += PI / float(per_round)
		var still_active := await _wait(0.24)
		if not still_active: return

func _attack_petal_ring() -> void:
	if not _is_active(): return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 0.75)
	var total := 12
	var gap := int(fmod(_phase_timer * total / TAU, total))
	for i in total:
		if i == gap or i == (gap + 1) % total: continue
		var angle := (TAU / float(total)) * i + _phase_timer
		var color_index := i % FIREBALL_REGIONS.size()
		_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.78, 15, color_index, global_position, true)
	_phase_timer += 0.46
	await _wait(0.4)

func _spawn_projectile(direction: Vector2, speed: float, damage_amount := 14, fireball_index := -1, spawn_position := Vector2.ZERO, use_spawn_position := false) -> void:
	if direction == Vector2.ZERO or get_parent() == null: return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = spawn_position if use_spawn_position else global_position
	bullet.damage = damage_amount
	bullet.friendly = false
	if fireball_index >= 0 and bullet.has_method("set_enemy_sprite"):
		var region: Rect2 = FIREBALL_REGIONS[fireball_index % FIREBALL_REGIONS.size()]
		bullet.set_enemy_sprite(FIREBALL_TEXTURE, region, FIREBALL_SCALE)
		if bullet.has_method("set_hit_radius"):
			bullet.set_hit_radius(FIREBALL_HIT_RADIUS)
	bullet.launch(direction.normalized(), speed)

func take_damage(amount: int) -> void:
	if _dead: return
	hp -= amount
	if hp <= 0:
		_dead = true
		phase1_defeated.emit()
		call_deferred("queue_free")
		return
	visual.modulate = Color(1.0, 0.18, 0.12, 1.0)
	var tree := get_tree()
	if tree == null: return
	await tree.create_timer(0.1).timeout
	if _is_active():
		visual.modulate = Color.WHITE

func _advance_anim(delta: float) -> void:
	if _attack_pose_timer > 0.0:
		_attack_pose_timer -= delta
		if _attack_pose_timer <= 0.0:
			visual.region_rect = WALK_REGIONS[_anim_index]
		return
	_anim_timer += delta
	if _anim_timer < ANIM_STEP: return
	_anim_timer = 0.0
	_anim_index = (_anim_index + 1) % WALK_REGIONS.size()
	visual.region_rect = WALK_REGIONS[_anim_index]

func _show_attack_pose() -> void:
	_attack_pose_timer = ATTACK_POSE_TIME
	visual.region_rect = ATTACK_REGION

func _wait(seconds: float) -> bool:
	var tree := get_tree()
	if tree == null: return false
	await tree.create_timer(seconds).timeout
	return _is_active()

func _play_sfx(stream: AudioStream, pitch: float = 1.0) -> void:
	if stream == null or get_parent() == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = stream
	sfx.volume_db = -4.0
	sfx.max_distance = 900.0
	sfx.pitch_scale = pitch
	get_parent().add_child(sfx)
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _is_active() -> bool:
	return is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion() and not _dead
