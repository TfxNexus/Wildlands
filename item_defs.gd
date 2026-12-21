class_name ItemDefs
extends RefCounted
## Static item data. Add new items here (and an icon in assets/art/icons.png).

## Display order in the HUD hotbar.
const ORDER: Array[String] = ["wood", "stone", "berries"]

## "icon" is the column in icons.png. "food" is hunger restored when eaten.
const ITEMS := {
	"wood": {"name": "Wood", "icon": 0},
	"stone": {"name": "Stone", "icon": 1},
	"berries": {"name": "Berries", "icon": 2, "food": 12.0},
}


static func display_name(id: String) -> String:
	return String(ITEMS.get(id, {}).get("name", id.capitalize()))


static func icon_index(id: String) -> int:
	return int(ITEMS.get(id, {}).get("icon", 0))


static func food_value(id: String) -> float:
	return float(ITEMS.get(id, {}).get("food", 0.0))


static func food_ids() -> Array[String]:
	var out: Array[String] = []
	for id in ORDER:
		if food_value(id) > 0.0:
			out.append(id)
	return out
