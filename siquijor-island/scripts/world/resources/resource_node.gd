extends StaticBody2D

enum ResourceType { WOOD, ROCK, HERB, CHEST, METAL }

const SPRITE_REGIONS := {
	ResourceType.WOOD: Rect2(32, 16, 16, 16),
	ResourceType.ROCK: Rect2(0, 16, 16, 16),
	ResourceType.HERB: Rect2(16, 16, 16, 16),
	ResourceType.METAL: Rect2(0, 16, 16, 16),
}
const COLORS := {
	ResourceType.WOOD:  Color(0.4, 0.25, 0.1),
	ResourceType.ROCK:  Color(0.6, 0.6, 0.6),
	ResourceType.HERB:  Color(0.2, 0.8, 0.3),
	ResourceType.CHEST: Color(0.85, 0.7, 0.1),
	ResourceType.METAL: Color(0.5, 0.6, 0.7),
}
const DAMAGED_COLORS := {
	ResourceType.WOOD:  Color(0.65, 0.45, 0.2),
	ResourceType.ROCK:  Color(0.8, 0.8, 0.8),
	ResourceType.HERB:  Color(0.5, 1.0, 0.5),
	ResourceType.CHEST: Color(1.0, 0.9, 0.4),
	ResourceType.METAL: Color(0.75, 0.85, 0.95),
}
const HIT_PROMPTS := {
	ResourceType.WOOD:  "[E] Chop",
	ResourceType.ROCK:  "[E] Mine",
	ResourceType.HERB:  "[E] Pick",
	ResourceType.CHEST: "[E] Open",
	ResourceType.METAL: "[E] Mine",
}
const HITS_REQUIRED := {
	ResourceType.WOOD: 3, ResourceType.ROCK: 4,
	ResourceType.HERB: 1, ResourceType.CHEST: 2,
	ResourceType.METAL: 5,
}
const GATHER_AMOUNTS := {
	ResourceType.WOOD: 3, ResourceType.ROCK: 2,
	ResourceType.HERB: 2, ResourceType.CHEST: 1,
	ResourceType.METAL: 1,
}
const INTERACT_RANGE := 80.0
const RESET_TIME := 2.5

var respawn_time := 30.0

@export var resource_type: ResourceType = ResourceType.WOOD

var _depleted := false
var _respawn_timer := 0.0
var _hits := 0
var _in_range := false
var _reset_timer := 0.0
var _active_visual: Node2D = null

@onready var fallback_visual: Polygon2D = $FallbackVisual
@onready var sprite_visual: Sprite2D = $SpriteVisual
@onready var prompt: Label = $Prompt
@onready var progress_bar_bg: ColorRect = $ProgressBG
@onready var progress_bar: ColorRect = $ProgressBar

signal gathered(type: ResourceType, amount: int)

func _ready() -> void:
	add_to_group("resource_nodes")
	_configure_visual()
	progress_bar_bg.visible = false
	progress_bar.visible = false

func _process(delta: float) -> void:
	if _depleted:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_depleted = false
			_hits = 0
			_active_visual.visible = true
			_active_visual.scale = Vector2.ONE if _active_visual == fallback_visual else Vector2(2, 2)
			_set_visual_damage_pct(0.0)
			prompt.visible = false
			progress_bar_bg.visible = false
			progress_bar.visible = false
		return

	var player: Node = get_tree().get_first_node_in_group("player")
	_in_range = player != null and global_position.distance_to((player as Node2D).global_position) <= INTERACT_RANGE

	if _in_range:
		prompt.text = HIT_PROMPTS[resource_type]
		prompt.visible = true
		if Input.is_action_just_pressed("interact"):
			_hit()
	else:
		prompt.visible = false
		if _hits > 0:
			_reset_timer -= delta
			if _reset_timer <= 0.0:
				_reset_progress()

func _hit() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player:
		var weapon := player.get_node_or_null("Weapon")
		if weapon and weapon.has_method("play_tool_action") and resource_type != ResourceType.HERB:
			weapon.play_tool_action(resource_type, global_position)
	_hits += 1
	_reset_timer = RESET_TIME
	_shake()
	_spawn_particles()
	var required: int = HITS_REQUIRED[resource_type]
	var pct := float(_hits) / float(required)
	var base_scale := Vector2.ONE if _active_visual == fallback_visual else Vector2(2, 2)
	_active_visual.scale = base_scale * (1.0 - pct * 0.12)
	_set_visual_damage_pct(pct)
	if required > 1:
		progress_bar_bg.visible = true
		progress_bar.visible = true
		progress_bar.size.x = 32.0 * pct
	if _hits >= required:
		gathered.emit(resource_type, GATHER_AMOUNTS[resource_type])
		_depleted = true
		_respawn_timer = respawn_time
		_active_visual.visible = false
		prompt.visible = false
		progress_bar_bg.visible = false
		progress_bar.visible = false

func _reset_progress() -> void:
	_hits = 0
	_active_visual.scale = Vector2.ONE if _active_visual == fallback_visual else Vector2(2, 2)
	_set_visual_damage_pct(0.0)
	progress_bar_bg.visible = false
	progress_bar.visible = false

func _shake() -> void:
	var tween := create_tween()
	tween.tween_property(_active_visual, "position",
		Vector2(randf_range(-4, 4), randf_range(-4, 4)), 0.05)
	tween.tween_property(_active_visual, "position", Vector2.ZERO, 0.05)

func _spawn_particles() -> void:
	var color: Color = COLORS[resource_type]
	for i in randi_range(3, 6):
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([
			Vector2(-3, -3), Vector2(3, -3), Vector2(3, 3), Vector2(-3, 3)
		])
		p.color = color.lightened(0.3)
		get_parent().add_child(p)
		p.global_position = global_position
		var dir := Vector2(randf_range(-1, 1), randf_range(-1.5, -0.2)).normalized()
		var tween := p.create_tween()
		tween.set_parallel(true)
		tween.tween_property(p, "global_position",
			global_position + dir * randf_range(20, 50), 0.4)
		tween.tween_property(p, "modulate:a", 0.0, 0.4)
		tween.chain().tween_callback(p.queue_free)

func _configure_visual() -> void:
	if SPRITE_REGIONS.has(resource_type):
		sprite_visual.visible = true
		fallback_visual.visible = false
		sprite_visual.region_rect = SPRITE_REGIONS[resource_type]
		_active_visual = sprite_visual
	else:
		sprite_visual.visible = false
		fallback_visual.visible = true
		fallback_visual.color = COLORS[resource_type]
		_active_visual = fallback_visual
	_set_visual_damage_pct(0.0)

func _set_visual_damage_pct(pct: float) -> void:
	if _active_visual == sprite_visual:
		var base := Color.WHITE
		if resource_type == ResourceType.METAL:
			base = Color(0.8, 0.9, 1.0)
		sprite_visual.modulate = base.lerp(Color.WHITE, pct * 0.4)
	else:
		fallback_visual.color = COLORS[resource_type].lerp(DAMAGED_COLORS[resource_type], pct)
