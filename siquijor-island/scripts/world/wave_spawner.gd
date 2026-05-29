extends Node2D

const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")
const SPAWN_RADIUS := 350.0
const BASE_COUNT := 5
const COUNT_PER_WAVE := 3

const MINION_TYPES := ["slime", "bat", "fire", "green_slime"]

var _wave := 0
var _active := false

signal wave_started(wave: int)
signal wave_cleared(wave: int)

func start_wave(wave_number: int) -> void:
	_wave = wave_number
	_active = true
	wave_started.emit(_wave)
	var count := BASE_COUNT + (_wave - 1) * COUNT_PER_WAVE
	for i in count:
		_spawn_enemy()

func _spawn_enemy() -> void:
	var angle := randf() * TAU
	var pos := global_position + Vector2(cos(angle), sin(angle)) * SPAWN_RADIUS
	var enemy := ENEMY_SCENE.instantiate()
	get_parent().add_child(enemy)
	enemy.global_position = pos
	enemy.set_minion_type(MINION_TYPES[randi() % MINION_TYPES.size()])

func _process(_delta: float) -> void:
	if not _active:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_active = false
		wave_cleared.emit(_wave)
