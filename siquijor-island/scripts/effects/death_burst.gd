extends Node2D

@export var primary_color := Color(1.0, 0.45, 0.2, 1.0)
@export var accent_color := Color(1.0, 0.95, 0.75, 1.0)
@export var shard_count := 8
@export var base_radius := 10.0

func _ready() -> void:
	z_index = 50
	_spawn_flash()
	_spawn_shards()
	_finish_later()

func _spawn_flash() -> void:
	var core := Polygon2D.new()
	core.polygon = _make_ngon(8, base_radius)
	core.color = accent_color
	add_child(core)
	core.scale = Vector2(0.45, 0.45)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(core, "scale", Vector2(2.4, 2.4), 0.18)
	tween.tween_property(core, "modulate:a", 0.0, 0.18)

func _spawn_shards() -> void:
	for i in shard_count:
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([
			Vector2(-3, -2), Vector2(3, -2), Vector2(2, 3), Vector2(-2, 3)
		])
		shard.color = primary_color
		add_child(shard)
		var angle := (TAU / shard_count) * i + randf_range(-0.18, 0.18)
		var distance := randf_range(20.0, 46.0)
		var target := Vector2.RIGHT.rotated(angle) * distance
		shard.rotation = angle
		var tween := shard.create_tween()
		tween.set_parallel(true)
		tween.tween_property(shard, "position", target, 0.28)
		tween.tween_property(shard, "rotation", angle + randf_range(-1.0, 1.0), 0.28)
		tween.tween_property(shard, "modulate:a", 0.0, 0.28)
		tween.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.28)

func _finish_later() -> void:
	await get_tree().create_timer(0.32).timeout
	queue_free()

func _make_ngon(points: int, radius: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in points:
		var angle := (TAU / points) * i
		polygon.append(Vector2.RIGHT.rotated(angle) * radius)
	return polygon
