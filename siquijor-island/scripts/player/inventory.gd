extends Node

var MAX_SLOTS := 5
var MAX_STACK := 64

var items: Dictionary = {}

signal inventory_changed

func add_item(type: String, amount: int = 1) -> int:
	var current: int = items.get(type, 0)
	var space: int = _free_space(type)
	var added: int = mini(amount, space)
	if added > 0:
		items[type] = current + added
		inventory_changed.emit()
	return added

func remove_item(type: String, amount: int = 1) -> bool:
	if items.get(type, 0) < amount:
		return false
	items[type] = (items[type] as int) - amount
	if items[type] == 0:
		items.erase(type)
	inventory_changed.emit()
	return true

func get_count(type: String) -> int:
	return items.get(type, 0)

func has_item(type: String, amount: int = 1) -> bool:
	return get_count(type) >= amount

func _free_space(type: String) -> int:
	var current: int = items.get(type, 0)
	var slot_count: int = items.size() if items.has(type) else items.size() + 1
	if slot_count > MAX_SLOTS and not items.has(type):
		return 0
	return MAX_STACK - current
