class_name BoatDefs
extends RefCounted
## What the kinds of boat can do (data/boats.json). Apart from boats.gd, because the player's
## pictures need it and must not depend on GameState.

const PATH := "res://data/boats.json"
const PLATES_HEALTH := 1.5
const BETTER_SPEED := 1.2

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func def(kind: String) -> Dictionary:
	return data()["boats"][kind]


static func is_boat(item: String) -> bool:
	return data()["boats"].has(item)


static func most_health(boat: Dictionary) -> float:
	return float(def(boat["kind"])["health"]) * (PLATES_HEALTH if "plates" in boat["parts"] else 1.0)


static func pace(boat: Dictionary) -> float:
	return float(def(boat["kind"])["pace"]) * (BETTER_SPEED if "speed" in boat["parts"] else 1.0)


static func half(boat: Dictionary) -> Vector2:
	return Vector2(def(boat["kind"])["half"][0], def(boat["kind"])["half"][1])
