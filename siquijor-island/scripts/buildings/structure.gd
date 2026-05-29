extends StaticBody2D

enum Type { FENCE, SPIKES }

const FENCE_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/fences.png")
const SPIKES_TEXTURE := preload("res://assets/sprites/sorted/buildables/exported/spikes.png")
const COSTS := {
	Type.FENCE:  { "wood": 2 },
	Type.SPIKES: { "wood": 1, "rock": 2 },
}
const MAX_HP := {
	Type.FENCE: 60, Type.SPIKES: 40,
}
const COLORS := {
	Type.FENCE:  Color(0.6, 0.45, 0.2),
	Type.SPIKES: Color(0.8, 0.3, 0.2),
}
const SPRITE_TEXTURES := {
	Type.FENCE:  FENCE_TEXTURE,
	Type.SPIKES: SPIKES_TEXTURE,
}
const SPRITE_REGIONS := {
	Type.FENCE:  Rect2(0, 0, 32, 32),
	Type.SPIKES: Rect2(0, 0, 32, 32),
}
const FENCE_HORIZONTAL_REGION  := Rect2(0,  0, 32, 32)
const FENCE_VERTICAL_REGION    := Rect2(32, 0, 32, 32)
const FENCE_VERT_LEFT_REGION   := Rect2(64, 0, 32, 32)
const FENCE_VERT_RIGHT_REGION  := Rect2(96, 0, 32, 32)
const FENCE_FULL_REGION        := Rect2(0,  0, 32, 32)
const FENCE_SINGLE_REGION      := Rect2(0,  0, 32, 32)
const FENCE_LEFT_REGION        := Rect2(64, 0, 32, 32)
const FENCE_RIGHT_REGION       := Rect2(96, 0, 32, 32)
const SPIKE_DAMAGE := 8
const SPIKE_RATE  := 0.8
const STRUCTURE_COLLISION_LAYER := 4

@export var structure_type: Type = Type.FENCE
var fence_orientation := 0  # 0 = horizontal, 1 = vertical

var hp: int = 60
var _spike_timers: Dictionary = {}

@onready var visual: Polygon2D = $Visual
@onready var solid_collision: CollisionShape2D = $CollisionShape2D
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar: ColorRect = $HPBar
var _sprite_visual: Sprite2D = null

func _ready() -> void:
	add_to_group("structures")
	hp = MAX_HP[structure_type]
	_configure_collision()
	_configure_visual()
	hp_bar_bg.visible = false
	hp_bar.visible = false
	if structure_type == Type.SPIKES:
		_add_effect_zone()

func _configure_collision() -> void:
	if structure_type == Type.SPIKES:
		collision_layer = 0
		collision_mask = 0
		solid_collision.disabled = true
	else:
		collision_layer = STRUCTURE_COLLISION_LAYER
		collision_mask = 0
		solid_collision.disabled = false

func _configure_visual() -> void:
	visual.visible = false
	_sprite_visual = Sprite2D.new()
	_sprite_visual.centered = true
	_sprite_visual.texture = SPRITE_TEXTURES[structure_type]
	_sprite_visual.region_enabled = true
	_sprite_visual.region_rect = SPRITE_REGIONS[structure_type]
	_sprite_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_visual.scale = Vector2(2.0, 2.0)
	add_child(_sprite_visual)

func set_orientation(orientation: int) -> void:
	if structure_type != Type.FENCE or _sprite_visual == null:
		return
	fence_orientation = orientation
	_sprite_visual.rotation = 0.0
	if orientation == 1:
		_sprite_visual.region_rect = FENCE_VERTICAL_REGION
	else:
		_sprite_visual.region_rect = FENCE_HORIZONTAL_REGION

func set_fence_connections(_has_left: bool, _has_right: bool, _has_up: bool, _has_down: bool) -> void:
	pass

func _add_effect_zone() -> void:
	var zone := Area2D.new()
	zone.collision_layer = 0
	zone.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	shape.shape = circle
	zone.add_child(shape)
	add_child(zone)
	zone.body_entered.connect(_on_zone_entered)
	zone.body_exited.connect(_on_zone_exited)

func _on_zone_entered(body: Node) -> void:
	if not body.is_in_group("enemies"):
		return
	_spike_timers[body] = 0.0
	body.take_damage(SPIKE_DAMAGE)

func _on_zone_exited(body: Node) -> void:
	if not body.is_in_group("enemies"):
		return
	_spike_timers.erase(body)

func _process(delta: float) -> void:
	if structure_type != Type.SPIKES:
		return
	for body in _spike_timers.keys():
		if not is_instance_valid(body):
			_spike_timers.erase(body)
			continue
		_spike_timers[body] -= delta
		if _spike_timers[body] <= 0.0:
			body.take_damage(SPIKE_DAMAGE)
			_spike_timers[body] = SPIKE_RATE

func take_damage(amount: int) -> void:
	hp -= amount
	var pct := float(hp) / float(MAX_HP[structure_type])
	hp_bar_bg.visible = true
	hp_bar.visible = true
	hp_bar.size.x = 28.0 * pct
	if hp <= 0:
		queue_free()

static func get_cost(type: Type) -> Dictionary:
	return COSTS[type]
