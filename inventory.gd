class_name Inventory
extends RefCounted
## Simple item container. Item ids are lowercase strings, e.g. "wood".

signal changed

var _items: Dictionary = {}


func add(item_id: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	_items[item_id] = count(item_id) + amount
	changed.emit()


## Returns true if the items were removed, false if there weren't enough.
func remove(item_id: String, amount: int = 1) -> bool:
	if amount <= 0 or count(item_id) < amount:
		return false
	var left: int = count(item_id) - amount
	if left == 0:
		_items.erase(item_id)
	else:
		_items[item_id] = left
	changed.emit()
	return true


func count(item_id: String) -> int:
	return int(_items.get(item_id, 0))


## Returns a copy, so callers can't modify the inventory by accident.
func all() -> Dictionary:
	return _items.duplicate()