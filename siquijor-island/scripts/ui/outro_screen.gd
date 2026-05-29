extends Control

const MINECRAFT_FONT := preload("res://assets/fonts/Minecraft.ttf")

@onready var fade: ColorRect = $Fade
@onready var title_label: Label = $Content/TitleLabel
@onready var end_label: Label = $Content/EndLabel

func _ready() -> void:
	title_label.modulate.a = 0.0
	end_label.modulate.a = 0.0
	fade.modulate.a = 1.0

	# Fade in from black
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 0.0, 1.0)
	await t.finished
	await get_tree().create_timer(0.5).timeout

	# Title appears
	t = create_tween()
	t.tween_property(title_label, "modulate:a", 1.0, 1.2)
	await t.finished
	await get_tree().create_timer(2.5).timeout

	# Title fades out
	t = create_tween()
	t.tween_property(title_label, "modulate:a", 0.0, 1.0)
	await t.finished
	await get_tree().create_timer(0.6).timeout

	# THE END fades in
	t = create_tween()
	t.tween_property(end_label, "modulate:a", 1.0, 1.2)
	await t.finished
	await get_tree().create_timer(3.0).timeout

	# THE END fades out to black, then main menu
	t = create_tween()
	t.tween_property(end_label, "modulate:a", 0.0, 1.0)
	t.parallel().tween_property(fade, "modulate:a", 1.0, 1.2)
	await t.finished
	get_tree().change_scene_to_file("res://scenes/intro/main_menu.tscn")
