extends Area2D

func _ready() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 48)
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	GameState.return_scene = "res://scenes/world/world.tscn"
	var world := get_node("/root/World")
	GameState.save_player(body)
	GameState.night_count = world._night_count
	get_tree().change_scene_to_file("res://scenes/cave/cave.tscn")
