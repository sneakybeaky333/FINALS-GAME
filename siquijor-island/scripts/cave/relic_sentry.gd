extends StaticBody2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const DEATH_SFX := preload("res://assets/sfx/enemies/cave enemies death.wav")
const MAX_HP := 45

signal defeated

var hp := MAX_HP
var cave_profile := "north"
var guardian_index := 0
var arena_rect := Rect2(-540.0, -380.0, 1080.0, 760.0)
var altar_position := Vector2.ZERO
var _pattern_phase := 0.0
var _dead := false
var _encounter_active := false

const CAVE_MINION_TYPES := {
	"north": "slime",
	"east": "bat",
	"south": "fire",
	"west": "green_slime",
}
const MINION_FRAME_PATHS := {
	"slime": ["res://assets/sprites/minions/MIn_Slime1.png","res://assets/sprites/minions/MIn_Slime2.png","res://assets/sprites/minions/MIn_Slime3.png","res://assets/sprites/minions/MIn_Slime4.png","res://assets/sprites/minions/MIn_Slime5.png","res://assets/sprites/minions/MIn_Slime6.png"],
	"bat": ["res://assets/sprites/minions/MIn_Bat1.png","res://assets/sprites/minions/MIn_Bat2.png","res://assets/sprites/minions/MIn_Bat3.png","res://assets/sprites/minions/MIn_Bat4.png","res://assets/sprites/minions/MIn_Bat5.png","res://assets/sprites/minions/MIn_Bat6.png"],
	"fire": ["res://assets/sprites/minions/Min_FireElement1.png","res://assets/sprites/minions/Min_FireElement2.png","res://assets/sprites/minions/Min_FireElement3.png","res://assets/sprites/minions/Min_FireElement4.png","res://assets/sprites/minions/Min_FireElement5.png","res://assets/sprites/minions/Min_FireElement6.png"],
	"green_slime": ["res://assets/sprites/minions/MIn_GreenSlime1.png","res://assets/sprites/minions/MIn_GreenSlime2.png","res://assets/sprites/minions/MIn_GreenSlime3.png","res://assets/sprites/minions/MIn_GreenSlime4.png","res://assets/sprites/minions/MIn_GreenSlime5.png","res://assets/sprites/minions/MIn_GreenSlime6.png"],
}

@onready var body_visual: Polygon2D = $Body
@onready var sprite_visual: AnimatedSprite2D = $SpriteVisual

func _ready() -> void:
	add_to_group("enemies")
	_apply_profile_visuals()
	_setup_sprite()

func _setup_sprite() -> void:
	var type_name: String = CAVE_MINION_TYPES.get(cave_profile, "")
	if type_name == "" or not MINION_FRAME_PATHS.has(type_name):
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
		body_visual.visible = false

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
	if sprite_visual.visible:
		sprite_visual.modulate = Color(1.0, 0.5, 0.5, 1.0)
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
		_setup_sprite()

func _primary_rate() -> float:
	match cave_profile:
		"north":  return 2.2
		"east":   return 1.8
		"south":  return 2.0
		"west":   return 2.2
		_:        return 2.0

func _secondary_rate() -> float:
	match cave_profile:
		"north":  return 4.0
		"east":   return 3.4
		"south":  return 3.6
		"west":   return 3.8
		_:        return 3.6

func _fire_primary_pattern() -> void:
	match cave_profile:
		"north": _fire_aimed_fan(2, 0.24, 8, 210.0)
		"east":  _fire_aimed_fan(2, 0.18, 8, 240.0)
		"south": _fire_aimed_fan(3, 0.20, 8, 245.0)
		"west":  _fire_aimed_fan(2, 0.26, 7, 215.0)

func _fire_secondary_pattern() -> void:
	match cave_profile:
		"north": _fire_guardian_ring(4, 6, 195.0)
		"east":  _fire_guardian_ring(4, 7, 210.0)
		"south": _fire_diagonal_sweep()
		"west":  _fire_guardian_ring(3, 6, 200.0)

func _fire_aimed_fan(count: int, spread: float, orb_damage: int, speed: float) -> void:
	if not _is_active(): return
	var player := get_tree().get_first_node_in_group("player")
	if not player: return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.25)
	var middle := (count - 1) * 0.5
	for i in count:
		_spawn_orb(base_dir.rotated((float(i) - middle) * spread), orb_damage, speed)
	_restore_visual_flash()

func _fire_guardian_ring(count: int, orb_damage: int, speed: float) -> void:
	if not _is_active(): return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.3)
	for i in count:
		var angle := _pattern_phase + (TAU / count) * i
		_spawn_orb(Vector2.RIGHT.rotated(angle), orb_damage, speed)
	_pattern_phase += 0.28
	_restore_visual_flash()

func _fire_diagonal_sweep() -> void:
	if not _is_active(): return
	body_visual.color = GameState.cave_theme_color(cave_profile).lightened(0.25)
	var toward_center := (altar_position - global_position).normalized()
	for angle in [-0.22, 0.0, 0.22]:
		_spawn_orb(toward_center.rotated(angle), 7, 220.0)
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
	if sprite_visual.visible:
		sprite_visual.modulate = Color.WHITE

func _is_active() -> bool:
	return is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion() and not _dead and _encounter_active
