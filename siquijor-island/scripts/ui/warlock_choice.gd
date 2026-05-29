extends CanvasLayer

signal return_to_earth
signal stay_on_island

@onready var root: Control = $Root
@onready var btn_return: Button = $Root/Panel/VBox/Buttons/ReturnBtn
@onready var btn_stay: Button = $Root/Panel/VBox/Buttons/StayBtn

func _ready() -> void:
	root.visible = false
	btn_return.pressed.connect(func() -> void: return_to_earth.emit())
	btn_stay.pressed.connect(func() -> void: stay_on_island.emit())

func show_choice() -> void:
	root.visible = true
	root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.5)
	await t.finished
	btn_return.grab_focus()
