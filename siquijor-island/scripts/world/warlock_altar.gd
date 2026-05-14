extends Area2D

@onready var label: Label = $Label
@onready var visual: Polygon2D = $Visual

var _activated := false

func _ready() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 48)
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)
	_refresh()

func _refresh() -> void:
	var relics := GameState.relics
	if relics >= 4:
		label.text = "WARLOCK ALTAR\n[ENTER] Place Relics"
		visual.color = Color(0.9, 0.2, 0.2)
	else:
		label.text = "WARLOCK ALTAR\nRelics: %d/4" % relics
		visual.color = Color(0.5, 0.3, 0.6)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or _activated:
		return
	_refresh()
	if GameState.relics < 4:
		return
	_activated = true
	var world: Node = get_node("/root/World")
	world.activate_warlock()
