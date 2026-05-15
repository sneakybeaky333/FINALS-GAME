extends StaticBody2D

enum Type { FENCE, GATE, BARBED_WIRE, SPIKES }

const COSTS := {
	Type.FENCE:       { "wood": 2 },
	Type.GATE:        { "wood": 3 },
	Type.BARBED_WIRE: { "wood": 2, "rock": 1 },
	Type.SPIKES:      { "wood": 1, "rock": 2 },
}
const MAX_HP := {
	Type.FENCE: 60, Type.GATE: 60,
	Type.BARBED_WIRE: 40, Type.SPIKES: 40,
}
const COLORS := {
	Type.FENCE:       Color(0.6, 0.45, 0.2),
	Type.GATE:        Color(0.5, 0.75, 0.3),
	Type.BARBED_WIRE: Color(0.7, 0.7, 0.7),
	Type.SPIKES:      Color(0.8, 0.3, 0.2),
}
const SPIKE_DAMAGE := 8
const SPIKE_RATE  := 0.8
const SLOW_FACTOR := 0.4

@export var structure_type: Type = Type.FENCE

var hp: int = 60
var _spike_timers: Dictionary = {}

@onready var visual: Polygon2D = $Visual
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar: ColorRect = $HPBar

func _ready() -> void:
	add_to_group("structures")
	hp = MAX_HP[structure_type]
	visual.color = COLORS[structure_type]
	if structure_type == Type.GATE:
		collision_layer = 8
	if structure_type == Type.BARBED_WIRE or structure_type == Type.SPIKES:
		_add_effect_zone()

func _add_effect_zone() -> void:
	var zone := Area2D.new()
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
	if structure_type == Type.BARBED_WIRE:
		body.apply_slow(SLOW_FACTOR)
	elif structure_type == Type.SPIKES:
		_spike_timers[body] = 0.0
		body.take_damage(SPIKE_DAMAGE)

func _on_zone_exited(body: Node) -> void:
	if not body.is_in_group("enemies"):
		return
	if structure_type == Type.BARBED_WIRE:
		body.remove_slow()
	elif structure_type == Type.SPIKES:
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
	hp_bar.size.x = 28.0 * pct
	if hp <= 0:
		queue_free()

static func get_cost(type: Type) -> Dictionary:
	return COSTS[type]
