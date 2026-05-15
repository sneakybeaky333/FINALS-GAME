extends Node2D

const PROJECTILE_SCENE := preload("res://scenes/projectile/projectile.tscn")
const BULLET_SPEED := 500.0

var fire_rate := 0.3
var damage := 10
var extra_projectiles := 0
var _cooldown := 0.0

func _process(delta: float) -> void:
	_cooldown -= delta
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _cooldown <= 0.0:
		_fire()
		_cooldown = fire_rate

func _fire() -> void:
	var base_dir := (get_global_mouse_position() - global_position).normalized()
	_spawn_bullet(base_dir)
	for i in extra_projectiles:
		var spread := deg_to_rad(10.0 * (i + 1))
		_spawn_bullet(base_dir.rotated(spread))
		_spawn_bullet(base_dir.rotated(-spread))

func _spawn_bullet(dir: Vector2) -> void:
	var bullet := PROJECTILE_SCENE.instantiate()
	get_tree().root.add_child(bullet)
	bullet.global_position = global_position
	bullet.damage = damage
	bullet.launch(dir, BULLET_SPEED)
