extends Area2D

var item_type := "herb"
var amount := 1

@onready var label: Label = $Label

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	label.text = "%dx %s" % [amount, item_type]

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var inv: Node = body.get_node("Inventory")
	inv.add_item(item_type, amount)
	queue_free()
