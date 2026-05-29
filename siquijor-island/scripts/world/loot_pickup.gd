extends Area2D

const FLYING_PICKUP_SCENE := preload("res://scenes/effects/flying_pickup.tscn")

var item_type := "herb"
var amount := 1

@onready var label: Label = $Label
@onready var visual: Polygon2D = $Visual
@onready var sprite_visual: Sprite2D = $SpriteVisual

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	label.text = "%dx %s" % [amount, item_type]
	var texture := GameState.make_item_texture(item_type)
	if texture != null:
		sprite_visual.texture = texture
		sprite_visual.visible = true
	else:
		visual.visible = true

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var inv: Node = body.get_node("Inventory")
	var added: int = inv.add_item(item_type, amount)
	var texture := GameState.make_item_texture(item_type)
	if added > 0 and texture != null:
		for i in mini(added, 3):
			var fly := FLYING_PICKUP_SCENE.instantiate()
			get_parent().add_child(fly)
			fly.setup(
				texture,
				global_position + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
				body as Node2D,
				Vector2(1.25, 1.25),
				Color.WHITE,
				float(i) * 0.04
			)
	queue_free()
