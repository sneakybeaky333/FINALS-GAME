extends CharacterBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/cave enemies death.wav")
const SPEED := 60.0
const MAX_HP := 140
const DAMAGE := 20
const ATTACK_RATE := 1.2
const XP_VALUE := 150
const RETREAT_RADIUS := 96.0
const ORBIT_RADIUS := 165.0
const ORBIT_TOLERANCE := 26.0

var hp := MAX_HP
var _attack_timer := 0.0
var cave_profile := "north"
var arena_rect := Rect2(-540.0, -380.0, 1080.0, 760.0)
var _pattern_phase := 0.0
var _sweep_phase := 0
var _orbit_sign := 1.0
var _dead := false
var _encounter_active := false

signal defeated

@onready var visual: Polygon2D = $Visual
@onready var sprite_visual: Sprite2D = $SpriteVisual

func _ready() -> void:
	hp = MAX_HP
	add_to_group("enemies")
	_orbit_sign = -1.0 if randf() < 0.5 else 1.0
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

func take_damage(amount: int) -> void:
	if _dead or not _encounter_active:
		return
	hp -= amount
	if hp <= 0:
		_dead = true
		_spawn_death_burst()
		_play_death_sfx()
		defeated.emit()
		call_deferred("queue_free")
		return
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
		set_boss_texture(GameState.cave_boss_texture(profile_id))
		_apply_profile_visuals()

func set_boss_texture(texture: Texture2D) -> void:
	if sprite_visual == null:
		return
	sprite_visual.texture = texture
	sprite_visual.visible = texture != null
	visual.visible = texture == null

func _primary_rate() -> float:
	match cave_profile:
		"north":
			return 1.5
		"east":
			return 1.15
		"south":
			return 1.0
		"west":
			return 1.35
		_:
			return 1.3

func _secondary_rate() -> float:
	match cave_profile:
		"north":
			return 2.7
		"east":
			return 1.9
		"south":
			return 2.2
		"west":
			return 2.45
		_:
			return 2.4

func _fire_primary_pattern() -> void:
	match cave_profile:
		"north":
			_fire_aimed_fan(3, 0.28, 11, 225.0)
		"east":
			_fire_aimed_fan(3, 0.16, 11, 255.0)
		"south":
			_fire_aimed_fan(5, 0.11, 13, 290.0)
		"west":
			_fire_cross_snipes()

func _fire_secondary_pattern() -> void:
	match cave_profile:
		"north":
			_fire_falling_lanes()
		"east":
			_fire_spiral_volley()
		"south":
			_fire_side_sweeps()
		"west":
			_fire_bloom_ring()

func _fire_aimed_fan(count: int, spread: float, orb_damage: int, speed: float) -> void:
	if not _is_active():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	var middle := (count - 1) * 0.5
	for i in count:
		var angle := (float(i) - middle) * spread
		_spawn_orb(base_dir.rotated(angle), orb_damage, speed)
	_restore_visual_flash()

func _fire_falling_lanes() -> void:
	if not _is_active():
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.4)
	var lanes := 8
	var safe_start := randi_range(1, 5)
	for i in lanes:
		if i == safe_start or i == safe_start + 1:
			continue
		var t := float(i) / float(lanes - 1)
		var x := lerpf(arena_rect.position.x + 30.0, arena_rect.end.x - 30.0, t)
		var spawn := Vector2(x, arena_rect.position.y - 12.0)
		_spawn_orb_from(spawn, Vector2.DOWN, 10, 220.0)
	_restore_visual_flash()

func _fire_spiral_volley() -> void:
	if not _is_active():
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.4)
	var count := 12
	for i in count:
		var angle := _pattern_phase + (TAU / count) * i
		_spawn_orb(Vector2.RIGHT.rotated(angle), 10, 245.0)
	_pattern_phase += 0.34
	_restore_visual_flash()

func _fire_side_sweeps() -> void:
	if not _is_active():
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var lane_sets := [
		[-240.0, -60.0, 120.0],
		[-120.0, 60.0, 240.0],
	]
	var chosen: Array = lane_sets[_sweep_phase % lane_sets.size()]
	_sweep_phase += 1
	for lane_y in chosen:
		var left_spawn := Vector2(arena_rect.position.x - 10.0, lane_y)
		var right_spawn := Vector2(arena_rect.end.x + 10.0, lane_y + 28.0)
		_spawn_orb_from(left_spawn, Vector2.RIGHT, 11, 255.0)
		_spawn_orb_from(right_spawn, Vector2.LEFT, 11, 255.0)
	_restore_visual_flash()

func _fire_bloom_ring() -> void:
	if not _is_active():
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.35)
	var count := 8
	for i in count:
		var angle := _pattern_phase + (TAU / count) * i
		_spawn_orb(Vector2.RIGHT.rotated(angle), 10, 220.0)
	_pattern_phase += 0.22
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		var target: Vector2 = player.global_position
		var tree := get_tree()
		if tree == null:
			return
		var timer := tree.create_timer(0.35)
		timer.timeout.connect(func() -> void:
			if not _is_active():
				return
			_fire_edge_cross(target)
		)
	_restore_visual_flash()

func _fire_cross_snipes() -> void:
	if not _is_active():
		return
	visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not player:
		return
	_fire_edge_cross(player.global_position)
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
	bullet.launch(dir, speed)

func _spawn_orb_from(spawn_position: Vector2, dir: Vector2, orb_damage: int, speed: float) -> void:
	if not _is_active() or get_parent() == null:
		return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = spawn_position
	bullet.damage = orb_damage
	bullet.friendly = false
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
		sprite_visual.modulate = Color(1.0, 0.18, 0.12, 1.0)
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
	if sprite_visual:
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
