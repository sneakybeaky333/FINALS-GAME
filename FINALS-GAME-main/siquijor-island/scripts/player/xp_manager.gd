extends Node

signal leveled_up(level: int)

var xp := 0
var level := 1
var _xp_to_next := 100

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= _xp_to_next:
		xp -= _xp_to_next
		_level_up()

func _level_up() -> void:
	level += 1
	_xp_to_next = int(_xp_to_next * 1.4)
	leveled_up.emit(level)
