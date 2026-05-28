extends StaticBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/cave enemies death.wav")
const MAX_HP := 28

signal defeated

var hp := MAX_HP
var cave_profile := "north"
var guardian_index := 0
var arena_rect := Rect2(-540.0, -380.0, 1080.0, 760.0)
var altar_position := Vector2.ZERO
var _pattern_phase := 0.0
var _dead := false
var _encounter_active := false

@onready var body_visual: Polygon2D = $Body

func _ready() -> void:
	add_to_group("enemies")
	_apply_profile_visuals()

func activate_encounter() -> void:
	if _encounter_active or _dead:
		return
	_encounter_active = true
	_start_aimed_loop()
	_start_burst_loop()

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
	body_visual.color = Color(1.0, 0.78, 0.78, 1.0)
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.08).timeout
	if _is_active():
		_apply_profile_visuals()

func _start_aimed_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(_primary_rate() + randf_range(-0.08, 0.12)).timeout
		if not _is_active():
			return
		_fire_primary_pattern()

func _start_burst_loop() -> void:
	while _is_active():
		var tree := get_tree()
		if tree == null:
			return
		await tree.create_timer(_secondary_rate() + randf_range(-0.1, 0.12)).timeout
		if not _is_active():
			return
		_fire_secondary_pattern()

func setup_profile(profile_id: String, index: int, room_rect: Rect2, altar_pos: Vector2) -> void:
	cave_profile = GameState.normalize_cave_id(profile_id)
	guardian_index = index
	arena_rect = room_rect
	altar_position = altar_pos
	if is_node_ready():
		_apply_profile_visuals()

func _primary_rate() -> float:
	match cave_profile:
		"north":
			return 1.45
		"east":
			return 1.1
		"south":
			return 1.25
		"west":
			return 1.5
		_:
			return 1.35

func _secondary_rate() -> float:
	match cave_profile:
		"north":
			return 2.45
		"east":
			return 2.0
		"south":
			return 2.25
		"west":
			return 2.1
		_:
			return 2.2

func _fire_primary_pattern() -> void:
	match cave_profile:
		"north":
			_fire_aimed_fan(3, 0.22, 9, 225.0)
		"east":
			_fire_alternating_spread()
		"south":
			_fire_side_lane()
		"west":
			_fire_petal_burst()

func _fire_secondary_pattern() -> void:
	match cave_profile:
		"north":
			_fire_guardian_ring(6, 7, 205.0)
		"east":
			_fire_guardian_ring(5, 8, 220.0)
		"south":
			_fire_diagonal_sweep()
		"west":
			_fire_aimed_fan(2, 0.18, 8, 230.0)

func _fire_aimed_fan(count: int, spread: float, orb_damage: int, speed: float) -> void:
	if not _is_active():
		return
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.25)
	var middle := (count - 1) * 0.5
	for i in count:
		var angle := (float(i) - middle) * spread
		_spawn_orb(base_dir.rotated(angle), orb_damage, speed)
	_restore_visual_flash()

func _fire_alternating_spread() -> void:
	if not _is_active():
		return
	var player := get_tree().get_first_node_in_group("player")
	if not player:
		return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	var bias := -0.16 if guardian_index % 2 == 0 else 0.16
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.25)
	for angle in [bias - 0.12, bias, bias + 0.12]:
		_spawn_orb(base_dir.rotated(angle), 8, 240.0)
	_restore_visual_flash()

func _fire_side_lane() -> void:
	if not _is_active():
		return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.2)
	var side_sign := signf(global_position.x - altar_position.x)
	if side_sign == 0.0:
		side_sign = -1.0 if guardian_index % 2 == 0 else 1.0
	var base_dir := Vector2.LEFT if side_sign > 0.0 else Vector2.RIGHT
	for angle in [-0.14, 0.0, 0.14]:
		_spawn_orb(base_dir.rotated(angle), 9, 250.0)
	_restore_visual_flash()

func _fire_petal_burst() -> void:
	if not _is_active():
		return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.2)
	var count := 5
	for i in count:
		var angle := _pattern_phase + (TAU / count) * i
		_spawn_orb(Vector2.RIGHT.rotated(angle), 8, 215.0)
	_pattern_phase += 0.25
	_restore_visual_flash()

func _fire_guardian_ring(count: int, orb_damage: int, speed: float) -> void:
	if not _is_active():
		return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	for i in count:
		var angle := _pattern_phase + (TAU / count) * i
		_spawn_orb(Vector2.RIGHT.rotated(angle), orb_damage, speed)
	_pattern_phase += 0.22
	_restore_visual_flash()

func _fire_diagonal_sweep() -> void:
	if not _is_active():
		return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.25)
	var toward_center := (altar_position - global_position).normalized()
	for angle in [-0.2, 0.0, 0.2]:
		_spawn_orb(toward_center.rotated(angle), 8, 235.0)
	_restore_visual_flash()

func _spawn_orb(dir: Vector2, orb_damage: int, speed: float) -> void:
	if not _is_active() or get_parent() == null:
		return
	var bullet := PROJECTILE_SCENE.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + dir * 18.0
	bullet.damage = orb_damage
	bullet.friendly = false
	bullet.launch(dir, speed)

func _restore_visual_flash() -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.1).timeout
	if _is_active():
		_apply_profile_visuals()

func _spawn_death_burst() -> void:
	if get_parent() == null:
		return
	var burst := DEATH_BURST_SCENE.instantiate()
	burst.primary_color = Color(0.72, 0.3, 1.0, 1.0)
	burst.accent_color = Color(0.96, 0.88, 1.0, 1.0)
	get_parent().add_child(burst)
	burst.global_position = global_position

func _play_death_sfx() -> void:
	if DEATH_SFX == null or get_parent() == null:
		return
	var sfx := AudioStreamPlayer2D.new()
	sfx.stream = DEATH_SFX
	sfx.volume_db = -3.0
	sfx.max_distance = 650.0
	get_parent().add_child(sfx)
	sfx.global_position = global_position
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

func _apply_profile_visuals() -> void:
	var theme := GameState.cave_theme_color(cave_profile)
	body_visual.color = theme.darkened(0.15)

func _is_active() -> bool:
	return is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion() and not _dead and _encounter_active
