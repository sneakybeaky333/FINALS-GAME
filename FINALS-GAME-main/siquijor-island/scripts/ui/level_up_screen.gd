extends CanvasLayer

@onready var cards: HBoxContainer = $VBox/Cards
@onready var title: Label = $VBox/Title

var _choices: Array = []
var _upgrade_manager: Node = null

func show_choices(choices: Array, upgrade_mgr: Node) -> void:
	_choices = choices
	_upgrade_manager = upgrade_mgr
	var btns := cards.get_children()
	for i in 3:
		var btn := btns[i] as Button
		var u: Dictionary = choices[i]
		btn.text = "[%s]\n%s\n\n%s" % [u["category"], u["name"], u["desc"]]
		if btn.pressed.is_connected(_on_card_pressed):
			btn.pressed.disconnect(_on_card_pressed)
		btn.pressed.connect(_on_card_pressed.bind(i))
	visible = true
	get_tree().paused = true

func _on_card_pressed(index: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	_upgrade_manager.apply(_choices[index]["id"], player)
	visible = false
	get_tree().paused = false
