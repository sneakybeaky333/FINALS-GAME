extends CharacterBody2D

const MAX_HP := 420
const BULLET_SPEED := 280.0
const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")
const MINIBOSS_SCENE := preload("res://scenes/cave/miniboss.tscn")
const MINION_ATTACK_WINDOW := 10.0
const ARENA_RECT := Rect2(-540.0, -380.0, 1080.0, 760.0)
const WAVE_PROFILES := ["north", "east", "south", "west"]
const WAVE_MINION_TYPES := {
	"north": "slime",
	"east":  "bat",
	"south": "fire",
	"west":  "green_slime",
}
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
const SFX_SUMMON := preload("res://assets/sfx/enemies/warlock/summon.mp3")

var hp := MAX_HP
var _phase_timer := 0.0
var _aoe_warning: Polygon2D = null
var _anim_timer := 0.0
var _anim_index := 0
var _attack_pose_timer := 0.0
var _dead := false
var _attack_index := 0
var _invincible := false
var _minions_alive := 0
var _wave_index := 0

signal defeated
signal minion_wave_started
signal minion_wave_cleared

@onready var visual: Sprite2D = $Visual
@onready var ray: RayCast2D = $RayCast2D

func _ready() -> void:
	add_to_group("enemies")
	hp = MAX_HP
	visual.region_rect = WALK_REGIONS[_anim_index]
	_aoe_warning = Polygon2D.new()
	_aoe_warning.color = Color(1, 0.3, 0.0, 0.35)
	_aoe_warning.polygon = PackedVector2Array([
		Vector2(-60, -60), Vector2(60, -60), Vector2(60, 60), Vector2(-60, 60)
	])
	_aoe_warning.visible = false
	add_child(_aoe_warning)
	_start_attack_cycle()
	_start_aoe_loop()
	_start_minion_cycle()

func _process(delta: float) -> void:
	_advance_anim(delta)

func _start_attack_cycle() -> void:
	await _wait(1.0)
	while _is_active():
		match _attack_index % 4:
			0:
				await _attack_void_spiral()
			1:
				await _attack_prismatic_ring()
			2:
				await _attack_fan_bursts()
			_:
				await _attack_orbit_burst()
		_attack_index += 1
		await _wait(0.85 if _is_enraged() else 1.2)

func _start_aoe_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(6.0).timeout
		if not _is_active():
			return
		await _do_aoe()

# ── Slime Cascade (north secondary) — globs rain from top in random columns ──
func _attack_void_spiral() -> void:
	if not _is_active() or get_parent() == null: return
	_show_attack_pose()
	_play_sfx(SFX_BOX, 0.8)
	var cols := 7 if _is_enraged() else 5
	var xs: Array[float] = [-450.0, -300.0, -150.0, 0.0, 150.0, 300.0, 450.0]
	xs.shuffle()
	var active_cols := xs.slice(0, cols)
	for x in active_cols:
		_spawn_projectile(Vector2.DOWN, BULLET_SPEED * 0.68, 15, -1, Vector2(x, -500.0), true)
	var still_active := await _wait(0.5)
	if not still_active: return
	# Second wave offset
	xs.shuffle()
	for x in xs.slice(0, cols - 1):
		_spawn_projectile(Vector2.DOWN, BULLET_SPEED * 0.72, 14, -1, Vector2(x + 50.0, -500.0), true)

# ── Nightmare Spiral (east secondary) — rotating bat-flock bursts with fireballs ──
func _attack_prismatic_ring() -> void:
	if not _is_active() or get_parent() == null: return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 0.9)
	var bursts := 4 if _is_enraged() else 3
	var per_burst := 6 if _is_enraged() else 5
	for burst in bursts:
		if not _is_active(): return
		for i in per_burst:
			var angle := _phase_timer + (TAU / per_burst) * i
			var color_index := (burst + i) % FIREBALL_REGIONS.size()
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.95, 17, color_index, global_position, true)
		_phase_timer += 0.48
		var still_active := await _wait(0.28)
		if not still_active: return

# ── Inferno Wheel (south secondary) — rotating fire bursts spinning faster each round ──
func _attack_fan_bursts() -> void:
	if not _is_active() or get_parent() == null: return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 1.15)
	var rounds := 5 if _is_enraged() else 4
	var per_round := 5 if _is_enraged() else 4
	for rnd in rounds:
		if not _is_active(): return
		for i in per_round:
			var angle := _phase_timer + (TAU / per_round) * i
			var color_index := (rnd + i) % FIREBALL_REGIONS.size()
			_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.98, 16, color_index, global_position, true)
		_phase_timer += PI / float(per_round)
		var still_active := await _wait(0.22)
		if not still_active: return

# ── Petal Ring (west secondary) — dense ring with rotating safe gaps + fireballs ──
func _attack_orbit_burst() -> void:
	if not _is_active() or get_parent() == null: return
	_show_attack_pose()
	_play_sfx(SFX_FIREBALL, 0.7)
	var total := 18 if _is_enraged() else 14
	var gap := int(fmod(_phase_timer * total / TAU, total))
	var gaps := 2 if not _is_enraged() else 1  # fewer safe spots when enraged
	for i in total:
		var is_gap := false
		for g in gaps:
			if i == (gap + g) % total:
				is_gap = true
		if is_gap: continue
		var angle := (TAU / float(total)) * i + _phase_timer
		var color_index := i % FIREBALL_REGIONS.size()
		_spawn_projectile(Vector2(cos(angle), sin(angle)), BULLET_SPEED * 0.80, 18, color_index, global_position, true)
	_phase_timer += 0.46
	await _wait(0.38)

func _spawn_projectile(direction: Vector2, speed: float, damage_amount := 15, fireball_index := -1, spawn_position := Vector2.ZERO, use_spawn_position := false) -> void:
	if direction == Vector2.ZERO or get_parent() == null:
		return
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

func _do_aoe() -> void:
	if not _is_active():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	var warn_pos := player.global_position
	_aoe_warning.global_position = warn_pos
	_aoe_warning.visible = true
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(1.8).timeout
	if not _is_active() or not is_instance_valid(player):
		return
	_show_attack_pose()
	_play_sfx(SFX_BOX, 0.7)
	_aoe_warning.visible = false
	_aoe_land_shake()
	# Only hit if player is still inside the warning box (±60 units)
	var diff := player.global_position - warn_pos
	if abs(diff.x) > 60.0 or abs(diff.y) > 60.0:
		return
	player.take_damage(18)

func _aoe_land_shake() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if not p:
		return
	var camera := p.get_node_or_null("Camera2D") as Camera2D
	if not camera:
		return
	var t := camera.create_tween()
	t.tween_property(camera, "offset", Vector2(randf_range(-9, 9), randf_range(-9, 9)), 0.05)
	t.tween_property(camera, "offset", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_SINE)

func _start_minion_cycle() -> void:
	await _wait(MINION_ATTACK_WINDOW)
	while _is_active():
		_invincible = true
		minion_wave_started.emit()
		visual.modulate = Color(0.6, 0.3, 1.0, 1.0)
		_play_sfx(SFX_SUMMON, 1.0)
		_summon_shake()
		_spawn_minion_wave()
		while _minions_alive > 0 and _is_active():
			await get_tree().process_frame
		if not _is_active(): return
		_invincible = false
		visual.modulate = Color.WHITE
		minion_wave_cleared.emit()
		await _wait(MINION_ATTACK_WINDOW)

func _spawn_minion_wave() -> void:
	if get_parent() == null: return
	_minions_alive = 0
	var profile: String = WAVE_PROFILES[_wave_index % WAVE_PROFILES.size()]
	_wave_index += 1
	var minion_type: String = WAVE_MINION_TYPES[profile]

	# 1 mini boss at top-center
	var boss := MINIBOSS_SCENE.instantiate() as Node2D
	get_parent().add_child(boss)
	boss.global_position = global_position + Vector2(0, -160)
	boss.setup_profile(profile, ARENA_RECT)
	boss.activate_encounter()
	if boss.has_method("unlock_movement"):
		boss.unlock_movement()
	boss.add_to_group("warlock_minions")
	boss.tree_exited.connect(_on_minion_died)
	_minions_alive += 1

	# 2 matching minions flanking
	var minion_offsets: Array[Vector2] = [Vector2(-140, 80), Vector2(140, 80)]
	for offset in minion_offsets:
		var minion := ENEMY_SCENE.instantiate()
		get_parent().add_child(minion)
		minion.global_position = global_position + offset
		if minion.has_method("set_minion_type"):
			minion.set_minion_type(minion_type)
		minion.add_to_group("warlock_minions")
		minion.tree_exited.connect(_on_minion_died)
		_minions_alive += 1

func _summon_shake() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if not p:
		return
	var camera := p.get_node_or_null("Camera2D") as Camera2D
	if not camera:
		return
	var elapsed := 0.0
	var duration := 0.45
	var strength := 11.0
	while elapsed < duration and _is_active():
		var fade_amt := 1.0 - elapsed / duration
		camera.offset = Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * fade_amt
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	if is_instance_valid(camera):
		camera.offset = Vector2.ZERO

func _on_minion_died() -> void:
	_minions_alive = max(0, _minions_alive - 1)

func take_damage(amount: int) -> void:
	if _dead or _invincible:
		return
	hp -= amount
	if hp <= 0:
		_dead = true
		defeated.emit()
		call_deferred("queue_free")
		return
	visual.modulate = Color(1.0, 0.18, 0.12, 1.0)
	var tree := get_tree()
	if tree == null:
		return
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
	if _anim_timer < ANIM_STEP:
		return
	_anim_timer = 0.0
	_anim_index = (_anim_index + 1) % WALK_REGIONS.size()
	visual.region_rect = WALK_REGIONS[_anim_index]

func _show_attack_pose() -> void:
	_attack_pose_timer = ATTACK_POSE_TIME
	visual.region_rect = ATTACK_REGION

func _wait(seconds: float) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	await tree.create_timer(seconds).timeout
	return _is_active()

func _is_enraged() -> bool:
	return hp <= MAX_HP * 0.5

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
