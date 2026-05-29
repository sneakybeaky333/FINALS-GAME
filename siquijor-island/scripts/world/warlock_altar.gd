extends Area2D

const ALTAR_TEXTURE := preload("res://assets/sprites/cave/altar.png")

const GEM_POSITIONS := {
	"north": Vector2(0, -18),
	"east": Vector2(18, 0),
	"south": Vector2(0, 18),
	"west": Vector2(-18, 0),
}

@onready var label: Label = $Label
@onready var visual: Polygon2D = $Visual

var _activated := false
var _relic_sprites: Dictionary = {}
var _center_sprite: Sprite2D = null
var _player_inside := false

func _ready() -> void:
	var shape := _find_or_create_collision_shape()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(120, 120)
	shape.shape = rect
	# Replace placeholder polygon with the altar sprite
	if visual:
		visual.visible = false
	var altar_sprite := Sprite2D.new()
	altar_sprite.texture = ALTAR_TEXTURE
	altar_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	altar_sprite.scale = Vector2(0.1, 0.1)
	altar_sprite.z_index = 1
	add_child(altar_sprite)
	_setup_relic_display()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_refresh()

func _process(_delta: float) -> void:
	if _player_inside and Input.is_action_just_pressed("interact"):
		_try_activate()

func _refresh() -> void:
	var relics := GameState.relics
	if relics >= 4:
		var action := "\n[E] Place Relics" if _player_inside else ""
		label.text = "WARLOCK ALTAR%s" % action
		visual.color = Color(0.9, 0.2, 0.2)
	else:
		label.text = "WARLOCK ALTAR\nRelics: %d/4" % relics
		visual.color = Color(0.5, 0.3, 0.6)
	_refresh_relic_display()

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = true
	_refresh()

func _on_body_exited(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = false
	_refresh()

func _try_activate() -> void:
	if _activated:
		return
	_refresh()
	if GameState.relics < 4:
		return
	_activated = true
	var p := get_tree().get_first_node_in_group("player")
	if p:
		GameState.save_player(p)
	get_tree().change_scene_to_file("res://scenes/cutscene/warlock_cutscene.tscn")

func _setup_relic_display() -> void:
	for cave_id in GEM_POSITIONS.keys():
		var gem := Sprite2D.new()
		gem.texture = GameState.make_relic_texture(cave_id)
		gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gem.scale = Vector2(0.75, 0.75)
		gem.position = GEM_POSITIONS[cave_id]
		gem.z_index = 1
		add_child(gem)
		_relic_sprites[cave_id] = gem
	_center_sprite = Sprite2D.new()
	_center_sprite.texture = GameState.make_yellow_relic_texture()
	_center_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_center_sprite.scale = Vector2(0.8, 0.8)
	_center_sprite.position = Vector2.ZERO
	_center_sprite.z_index = 2
	add_child(_center_sprite)

func _refresh_relic_display() -> void:
	for cave_id in _relic_sprites.keys():
		var gem: Sprite2D = _relic_sprites[cave_id]
		if GameState.has_cleared_cave(cave_id):
			gem.visible = true
			gem.modulate = Color(1, 1, 1, 1)
		else:
			gem.visible = true
			gem.modulate = Color(0.2, 0.2, 0.2, 0.65)
	if _center_sprite:
		_center_sprite.visible = GameState.relics >= 4
		_center_sprite.modulate = Color(1, 1, 1, 1)

func _find_or_create_collision_shape() -> CollisionShape2D:
	for child in get_children():
		if child is CollisionShape2D:
			return child
	var shape := CollisionShape2D.new()
	add_child(shape)
	return shape
