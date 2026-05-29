extends CharacterBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/cave enemies death.wav")
const FIREBALL_TEXTURE := preload("res://assets/imported/fireball_sprites.png")
const FIREBALL_REGIONS := [
	Rect2(0, 0, 16, 16),
	Rect2(16, 0, 16, 16),
	Rect2(32, 0, 16, 16),
	Rect2(48, 0, 16, 16),
]
const FIREBALL_SCALE := Vector2(2.0, 2.0)
const CAVE_FIREBALL_INDEX := {
	"north": 0,
	"east": 3,
	"south": 1,
	"west": 2,
}
const BOSS_SFX := {
	"north": "res://assets/sfx/enemies/minibosses/slime.mp3",
	"east":  "res://assets/sfx/enemies/minibosses/manananggal.wav",
	"south": "res://assets/sfx/enemies/minibosses/fire_thing.wav",
	"west":  "res://assets/sfx/enemies/minibosses/druid.wav",
}
const SPEED := 60.0
const MAX_HP := 200
const DAMAGE := 20
const ATTACK_RATE := 1.2
const XP_VALUE := 150
const RETREAT_RADIUS := 96.0
const ORBIT_RADIUS := 165.0
const ORBIT_TOLERANCE := 26.0

const THEMATIC_MINION := {
	"north": "slime",
	"east":  "bat",
	"south": "fire",
	"west":  "green_slime",
}
const MINION_SPAWN_INTERVAL := 10.0

var hp := MAX_HP
var _attack_timer := 0.0
var cave_profile := "north"
var arena_rect := Rect2(-540.0, -380.0, 1080.0, 760.0)
var _pattern_phase := 0.0
var _sweep_phase := 0
var _orbit_sign := 1.0
var _dead := false
var _encounter_active := false
var _movement_locked := true

signal defeated

const BOSS_FRAME_PATHS := {
	"north": ["res://assets/sprites/minibosses/MB_Slime_King1.png","res://assets/sprites/minibosses/MB_Slime_King2.png","res://assets/sprites/minibosses/MB_Slime_King3.png","res://assets/sprites/minibosses/MB_Slime_King4.png","res://assets/sprites/minibosses/MB_Slime_King5.png","res://assets/sprites/minibosses/MB_Slime_King6.png"],
	"east": ["res://assets/sprites/minibosses/MB_Manananggal1.png","res://assets/sprites/minibosses/MB_Manananggal2.png","res://assets/sprites/minibosses/MB_Manananggal3.png","res://assets/sprites/minibosses/MB_Manananggal4.png","res://assets/sprites/minibosses/MB_Manananggal5.png","res://assets/sprites/minibosses/MB_Manananggal6.png"],
	"south": ["res://assets/sprites/minibosses/MB_Santelmo1.png","res://assets/sprites/minibosses/MB_Santelmo2.png","res://assets/sprites/minibosses/MB_Santelmo3.png","res://assets/sprites/minibosses/MB_Santelmo4.png","res://assets/sprites/minibosses/MB_Santelmo5.png","res://assets/sprites/minibosses/MB_Santelmo6.png"],
	"west": ["res://assets/sprites/minibosses/MB_Engkanto1.png","res://assets/sprites/minibosses/MB_Engkanto2.png","res://assets/sprites/minibosses/MB_Engkanto3.png","res://assets/sprites/minibosses/MB_Engkanto4.png","res://assets/sprites/minibosses/MB_Engkanto5.png","res://assets/sprites/minibosses/MB_Engkanto6.png"],
}

@onready var visual: Polygon2D = $Visual
@onready var sprite_visual: AnimatedSprite2D = $SpriteVisual

func _ready() -> void:
	hp = MAX_HP
	add_to_group("enemies")
	_orbit_sign = -1.0 if randf() < 0.5 else 1.0
	_setup_animated_sprite()
	_apply_profile_visuals()
	velocity = Vector2.ZERO

func activate_encounter() -> void:
	if _encounter_active or _dead:
		return
	_encounter_active = true
	_start_aimed_loop()
	_start_burst_loop()

func _physics_process(delta: float) -> void:
	if not _encounter_active:
		velocity = Vector2.ZERO
		return
	if _movement_locked:
		velocity = Vector2.ZERO
		return
	_attack_timer -= delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	var to_player: Vector2 = player.global_position - global_position
	var distance := to_player.length()
	var dir: Vector2 = to_player.normalized() if distance > 0.001 else Vector2.RIGHT
	velocity = _movement_vector(dir, distance) * SPEED
	move_and_slide()
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body and body.is_in_group("player") and _attack_timer <= 0.0:
			body.take_damage(DAMAGE)
			_attack_timer = ATTACK_RATE

func unlock_movement(spawn_minions: bool = false) -> void:
	_movement_locked = false
	if spawn_minions:
		_start_minion_spawn_cycle()

func _start_minion_spawn_cycle() -> void:
	var timer := Timer.new()
	timer.wait_time = MINION_SPAWN_INTERVAL
	timer.one_shot = false
	add_child(timer)
	timer.timeout.connect(_spawn_one_minion)
	timer.start()

func _spawn_one_minion() -> void:
	if not _is_active():
		return
	var enemy_scene := load("res://scenes/enemies/enemy.tscn")
	var minion_type: String = THEMATIC_MINION.get(cave_profile, "slime")
	var minion := enemy_scene.instantiate() as Node2D
	get_parent().add_child(minion)
	minion.global_position = global_position + Vector2(randf_range(-120, 120), randf_range(-80, 80))
	if minion.has_method("set_minion_type"):
		minion.set_minion_type(minion_type)

func take_damage(amount: int) -> void:
	if _dead or not _encounter_active or _movement_locked:
		return
	hp -= amount
	if hp <= 0:
		_dead = true
		_spawn_death_burst()
		_play_death_sfx()
		defeated.emit()
		call_deferred("queue_free")
		return
	_play_boss_sfx()
	_flash_damage()

func _start_aimed_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(_primary_rate()).timeout
		if not _is_active():
			return
		_fire_primary_pattern()

func _start_burst_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(_secondary_rate()).timeout
		if not _is_active():
			return
		_fire_secondary_pattern()

func setup_profile(profile_id: String, room_rect: Rect2) -> void:
	cave_profile = GameState.normalize_cave_id(profile_id)
	arena_rect = room_rect
	if is_node_ready():
		_setup_animated_sprite()
		_apply_profile_visuals()

const BOSS_SCALE := {
	"north": Vector2(0.72, 0.72),
	"east":  Vector2(1.6, 1.6),
	"south": Vector2(0.72, 0.72),
	"west":  Vector2(0.72, 0.72),
}

func _setup_animated_sprite() -> void:
	if not BOSS_FRAME_PATHS.has(cave_profile):
		return
	var paths: Array = BOSS_FRAME_PATHS[cave_profile]
	var frames := SpriteFrames.new()
	frames.add_animation("walk")
	frames.set_animation_loop("walk", true)
	frames.set_animation_speed("walk", 8.0)
	for path in paths:
		if ResourceLoader.exists(path):
			frames.add_frame("walk", load(path))
	if frames.get_frame_count("walk") > 0:
		sprite_visual.sprite_frames = frames
		sprite_visual.scale = BOSS_SCALE.get(cave_profile, Vector2(0.72, 0.72))
		sprite_visual.play("walk")
		sprite_visual.visible = true
		visual.visible = false

func _primary_rate() -> float:
	match cave_profile:
		"north":  return 1.8   # gel burst has internal 0.3s delay
		"east":   return 1.2
		"south":  return 1.1
		"west":   return 1.5
		_:        return 1.4

func _secondary_rate() -> float:
	match cave_profile:
		"north":  return 3.0
		"east":   return 2.6   # nightmare spiral has ~0.6s internal
		"south":  return 2.8   # inferno wheel has ~0.88s internal
		"west":   return 2.6
		_:        return 2.8

func _fire_primary_pattern() -> void:
	_play_boss_sfx()
	match cave_profile:
		"north": _fire_gel_burst()
		"east":  _fire_screech_blast()
		"south": _fire_flame_star()
		"west":  _fire_nature_barrage()

func _fire_secondary_pattern() -> void:
	_play_boss_sfx()
	match cave_profile:
		"north": _fire_slime_cascade()
		"east":  _fire_nightmare_spiral()
		"south": _fire_inferno_wheel()
		"west":  _fire_petal_ring()

func _play_boss_sfx() -> void:
	var path: String = BOSS_SFX.get(cave_profile, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = load(path)
	sfx.volume_db = -4.0
	sfx.max_distance = 800.0
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

# ── Slime King (north) ─────────────────────────────────────────────────────
# Gel Burst: two aimed waves with a short gap (like a bouncing glob)
func _fire_gel_burst() -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var dir := (player.global_position - global_position).normalized()
	for i in 3:
		_spawn_orb(dir.rotated((i - 1) * 0.22), 11, 210.0)
	var tree := get_tree()
	if tree == null: return
	tree.create_timer(0.3).timeout.connect(func() -> void:
		if not _is_active(): return
		for i in 4:
			_spawn_orb(dir.rotated((i - 1.5) * 0.30), 9, 190.0)
	)
	_restore_visual_flash()

# Slime Cascade: random columns of globs rain from top (like King Slime's bounce trail)
func _fire_slime_cascade() -> void:
	if not _is_active(): return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.4)
	var xs := [-300.0, -200.0, -100.0, 0.0, 100.0, 200.0, 300.0]
	xs.shuffle()
	for i in 5:
		_spawn_orb_from(Vector2(xs[i], arena_rect.position.y - 12.0), Vector2.DOWN, 10, 180.0)
	_restore_visual_flash()

# ── Manananggal (east) ─────────────────────────────────────────────────────
# Screech Blast: wide fast fan — the Manananggal's terrifying screech
func _fire_screech_blast() -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var dir := (player.global_position - global_position).normalized()
	for i in 5:
		_spawn_orb(dir.rotated((i - 2) * 0.24), 11, 310.0)
	_restore_visual_flash()

# Nightmare Spiral: 3 bursts of rotating shots — like bats spiralling inward
func _fire_nightmare_spiral() -> void:
	if not _is_active(): return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.4)
	var tree := get_tree()
	if tree == null: return
	for i in 5:
		_spawn_orb(Vector2.RIGHT.rotated(_pattern_phase + (TAU / 5.0) * i), 10, 250.0)
	var p2 := _pattern_phase + 0.44
	var p3 := _pattern_phase + 0.88
	_pattern_phase += 1.32
	tree.create_timer(0.25).timeout.connect(func() -> void:
		if not _is_active(): return
		for i in 5:
			_spawn_orb(Vector2.RIGHT.rotated(p2 + (TAU / 5.0) * i), 10, 250.0)
	)
	tree.create_timer(0.5).timeout.connect(func() -> void:
		if not _is_active(): return
		for i in 5:
			_spawn_orb(Vector2.RIGHT.rotated(p3 + (TAU / 5.0) * i), 10, 250.0)
	)
	_restore_visual_flash()

# ── Santelmo (south) ───────────────────────────────────────────────────────
# Flame Star: 8-way shot (cardinal + diagonal) — Santelmo explodes outward like a fireball
func _fire_flame_star() -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var dir := (player.global_position - global_position).normalized()
	for i in 4:
		_spawn_orb(dir.rotated((TAU / 4.0) * i), 13, 272.0)
	for i in 4:
		_spawn_orb(dir.rotated((TAU / 4.0) * i + PI / 4.0), 11, 242.0)
	_restore_visual_flash()

# Inferno Wheel: 4 rotating bursts of 4 — like Plantera's fire petals spinning
func _fire_inferno_wheel() -> void:
	if not _is_active(): return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var tree := get_tree()
	if tree == null: return
	# Fire 4 rotating bursts with staggered timers (0, 0.22, 0.44, 0.66s)
	for rnd in 4:
		var phase_r := _pattern_phase + rnd * (PI / 4.0)
		var delay := rnd * 0.22
		if delay == 0.0:
			for i in 4:
				_spawn_orb(Vector2.RIGHT.rotated(phase_r + (TAU / 4.0) * i), 12, 260.0)
		else:
			tree.create_timer(delay).timeout.connect(func() -> void:
				if not _is_active(): return
				for i in 4:
					_spawn_orb(Vector2.RIGHT.rotated(phase_r + (TAU / 4.0) * i), 12, 260.0)
			)
	_pattern_phase += PI
	_restore_visual_flash()

# ── Engkanto (west) ────────────────────────────────────────────────────────
# Nature Barrage: shots converge from all 4 arena corners toward the player
func _fire_nature_barrage() -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var target := player.global_position
	var r := arena_rect
	var corners: Array[Vector2] = [
		Vector2(r.position.x + 40.0, r.position.y + 40.0),
		Vector2(r.end.x - 40.0,      r.position.y + 40.0),
		Vector2(r.position.x + 40.0, r.end.y - 40.0),
		Vector2(r.end.x - 40.0,      r.end.y - 40.0),
	]
	for corner in corners:
		_spawn_orb_from(corner, (target - corner).normalized(), 9, 232.0)
	# Plus a small center fan toward player
	var base_dir := (target - global_position).normalized()
	for i in 3:
		_spawn_orb(base_dir.rotated((i - 1) * 0.28), 9, 220.0)
	_restore_visual_flash()

# Petal Ring: dense ring with 2 rotating safe gaps — dodge or die
func _fire_petal_ring() -> void:
	if not _is_active(): return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.35)
	var total := 14
	var gap := int(fmod(_pattern_phase * total / TAU, total))
	for i in total:
		if i == gap % total or i == (gap + 1) % total:
			continue
		var angle := (TAU / float(total)) * i + _pattern_phase
		_spawn_orb(Vector2.RIGHT.rotated(angle), 10, 208.0)
	_pattern_phase += 0.42
	_restore_visual_flash()

# ── Shared aimed-fan helper ────────────────────────────────────────────────
func _fire_aimed_fan(count: int, spread: float, orb_damage: int, speed: float) -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player: return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	var middle := (count - 1) * 0.5
	for i in count:
		var angle := (float(i) - middle) * spread
		_spawn_orb(base_dir.rotated(angle), orb_damage, speed)
	_restore_visual_flash()

func _fire_edge_cross(target: Vector2) -> void:
	if not _is_active():
		return
	var spawns := [
		Vector2(target.x, arena_rect.position.y - 14.0),
		Vector2(target.x, arena_rect.end.y + 14.0),
		Vector2(arena_rect.position.x - 14.0, target.y),
		Vector2(arena_rect.end.x + 14.0, target.y),
	]
	for spawn in spawns:
		_spawn_orb_from(spawn, (target - spawn).normalized(), 10, 235.0)

func _spawn_orb(dir: Vector2, orb_damage: int, speed: float) -> void:
	if not _is_active() or get_parent() == null:
		return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + dir * 20.0
	bullet.damage = orb_damage
	bullet.friendly = false
	var fi: int = CAVE_FIREBALL_INDEX.get(cave_profile, 0)
	bullet.set_enemy_sprite(FIREBALL_TEXTURE, FIREBALL_REGIONS[fi], FIREBALL_SCALE)
	bullet.set_hit_radius(5.0)
	bullet.launch(dir, speed)

func _spawn_orb_from(spawn_position: Vector2, dir: Vector2, orb_damage: int, speed: float) -> void:
	if not _is_active() or get_parent() == null:
		return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = spawn_position
	bullet.damage = orb_damage
	bullet.friendly = false
	var fi: int = CAVE_FIREBALL_INDEX.get(cave_profile, 0)
	bullet.set_enemy_sprite(FIREBALL_TEXTURE, FIREBALL_REGIONS[fi], FIREBALL_SCALE)
	bullet.set_hit_radius(5.0)
	bullet.launch(dir, speed)

func _restore_visual_flash() -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.12).timeout
	if _is_active():
		_apply_profile_visuals()

func _flash_damage() -> void:
	visual.color = Color(1.0, 0.18, 0.12, 1.0)
	if sprite_visual.visible:
		sprite_visual.modulate = Color(1.0, 0.4, 0.4, 1.0)
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.12).timeout
	if _is_active():
		_apply_profile_visuals()

func _spawn_death_burst() -> void:
	if get_parent() == null:
		return
	var burst := DEATH_BURST_SCENE.instantiate()
	burst.primary_color = Color(0.9, 0.35, 1.0, 1.0)
	burst.accent_color = Color(1.0, 0.95, 1.0, 1.0)
	get_parent().add_child(burst)
	burst.global_position = global_position

func _play_death_sfx() -> void:
	if DEATH_SFX == null or get_parent() == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = DEATH_SFX
	sfx.volume_db = -3.0
	sfx.max_distance = 700.0
	get_parent().add_child(sfx)
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _apply_profile_visuals() -> void:
	visual.color = GameState.cave_theme_color(cave_profile).darkened(0.15)
	if sprite_visual.visible:
		sprite_visual.modulate = Color.WHITE

func _movement_vector(dir: Vector2, distance: float) -> Vector2:
	if distance < RETREAT_RADIUS:
		return -dir
	if distance > ORBIT_RADIUS + ORBIT_TOLERANCE:
		return dir
	var tangent := Vector2(-dir.y, dir.x) * _orbit_sign
	var radial_bias := 0.0
	if distance > ORBIT_RADIUS + 6.0:
		radial_bias = 0.32
	elif distance < ORBIT_RADIUS - 6.0:
		radial_bias = -0.32
	var result := tangent + dir * radial_bias
	return result.normalized() if result.length() > 0.001 else tangent.normalized()

func _is_active() -> bool:
	return is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion() and not _dead and _encounter_active
