extends RefCounted
## Turns a save of today into one of version 7, where the caves lay far to the south.

const DEPTH := 32768


static func to_v7(data: Dictionary) -> Dictionary:
	for key: String in ["tiles", "regrow", "chests", "laid", "storage", "waypoints", "drops", "explored_chunks"]:
		for row: Array in data.get(key, []):
			_drop_level(row, {"drops": 16.0, "explored_chunks": 1.0 / 16.0}.get(key, 1.0))
	if int(data["player"][2]) < 0:
		for row: Array in data["enemies"]:
			row[1] += DEPTH * 16
	_drop_level(data["player"], 16.0)
	_drop_level(data["bed"], 1.0)
	data["version"] = 7
	return data


static func _drop_level(row: Array, unit: float) -> void:
	row[1] -= DEPTH * unit * row[2]
	row.remove_at(2)
