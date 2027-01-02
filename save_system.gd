class_name SaveSystem
extends RefCounted
## Writes and reads the save file (JSON). A missing, damaged or unknown-version file is
## reported as an error message; it never crashes the game.

const VERSION := 8      # save format: when it changes, add a step to _migrate()
const OLDEST := 2       # older saves used a different map and can't be converted
const WORLD_GEN := 21   # bump if a seed would produce a different map (1: packed, 2: no moisture,
                        # 3: fixed island with climate, 4: endless, 6: hills, 7: ramps on every side,
                        # 8: broad hills with tall cliffs, 9: slopes that climb, more hills,
                        # 10: more ways down into the caves, 11: rivers,
                        # 12: shafts down to the Deeps, 13: chasms and rivers in the caves,
                        # 14: people and their homes, 15: villages and roads,
                        # 16: rune stones around ruins, 17: places on the surface,
                        # 18: island chains, 19: homes of bosses, 20: shafts down to the Core,
                        # 21: dungeons)

const SLOTS := 3

## Map rules for new runs. A variable so tests can still play the old fixed islands.
static var new_gen := WORLD_GEN

## Variables so the tests can use their own files and leave your real saves alone.
static var base := "user://save"
static var path := "user://save.json"  # the slot being played


static func slot_path(slot: int) -> String:
	# slot 1 keeps the old file name, so earlier saves show up there
	return base + (".json" if slot == 1 else "_%d.json" % slot)


static func use_slot(slot: int) -> void:
	path = slot_path(clampi(slot, 1, SLOTS))


## {"used": bool, "error": String, "day": int, "island": int, "hardcore": bool}
static func describe(slot: int) -> Dictionary:
	var keep := path
	use_slot(slot)
	var out := {"used": has_save(), "error": "", "day": 0, "island": 0, "hardcore": false, "creative": false}
	if out["used"]:
		var result := read()
		out["error"] = result["error"]
		if result["error"] == "":
			var data: Dictionary = result["data"]
			out["day"] = int(data["day"])
			out["island"] = int(data["island"])
			out["creative"] = data.get("creative", false) == true
			out["hardcore"] = bool(data["hardcore"])
	path = keep
	return out


## Removes the slot being played (a hardcore death).
static func delete() -> void:
	for suffix in ["", ".tmp", ".bak", ".old"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


static func has_save() -> bool:
	return FileAccess.file_exists(path)


## Another program, such as a virus scanner, can hold a file for a moment: try again.
const TRIES := 10
const TRY_MSEC := 20


## Returns true on success. Writes a temporary file first, so a crash can't leave half a save.
static func write(data: Dictionary) -> bool:
	# keep a copy of a file we can't read instead of destroying it
	if has_save() and read()["error"] != "":
		DirAccess.rename_absolute(path, path + ".bak")
	elif has_save() and _version_of(path) < VERSION:
		DirAccess.copy_absolute(path, path + ".old")  # as it was before the upgrade
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	for i in TRIES:
		if file != null:
			break
		OS.delay_msec(TRY_MSEC)
		file = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t", true, true))
	var failed := file.get_error() != OK
	file.close()
	if failed:
		return false
	for i in TRIES:
		if DirAccess.rename_absolute(tmp, path) == OK:
			return true
		OS.delay_msec(TRY_MSEC)
	return false


## Returns {"error": String, "data": Dictionary}. "error" is "" when the data is usable.
static func read() -> Dictionary:
	if not has_save():
		return {"error": "No save found", "data": {}}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {"error": "Save file is damaged", "data": {}}
	var data: Variant = _migrate(json.data)
	var error := _check(data)
	return {"error": error, "data": data if error == "" else {}}


## Upgrades an older save one version at a time. The file changes only on the next save.
static func _migrate(data: Variant) -> Variant:
	if typeof(data) != TYPE_DICTIONARY or not _is_number(data.get("version")):
		return data
	var version := int(data["version"])
	if version < OLDEST or version >= VERSION:
		return data
	if version == 2:  # v3 records which world generator made the map
		data["world_gen"] = 1
		version = 3
	if version == 3:  # v4 adds thirst, stamina, warmth, effects, clothing and totals
		data.merge({"thirst": 100.0, "stamina": 100.0, "warmth": 50.0, "poison": 0.0,
			"well_fed": 0.0, "worn": "", "totals": {}})
		version = 4
	if version == 4:  # v5 adds islands, hardcore, beds, buildings and chests
		data.merge({"island": 1, "hardcore": false, "bed": [-1, -1], "under": [], "storage": []})
		version = 5
	if version == 5:  # v6 turns each chest into a list of slots
		_migrate_chests(data)
		version = 6
	if version == 6:  # v7 gives every tile a ground, a cover and an object
		_migrate_tiles(data)
		version = 7
	if version == 7:  # v8 gives every place its real x and y, and a level
		_migrate_levels(data)
		version = 8
	data["version"] = version
	return data


## A damaged row is left as it is, for _check to report.
static func _migrate_chests(data: Dictionary) -> void:
	var boxes: Variant = data.get("storage")
	var extra: Variant = data.get("storage_data", [])
	if typeof(boxes) != TYPE_ARRAY or typeof(extra) != TYPE_ARRAY:
		return
	var kept := {}
	for row: Variant in extra:
		if typeof(row) == TYPE_ARRAY and row.size() == 3 and typeof(row[2]) == TYPE_DICTIONARY:
			kept["%s,%s" % [row[0], row[1]]] = row[2]
	for box: Variant in boxes:
		if typeof(box) == TYPE_ARRAY and box.size() == 3 and typeof(box[2]) == TYPE_DICTIONARY \
				and box[2].values().all(_is_number):
			box[2] = ChestSlots.from_counts(box[2], kept.get("%s,%s" % [box[0], box[1]], {}))
	data.erase("storage_data")


## A damaged row is left as it is, for _check to report.
static func _migrate_tiles(data: Dictionary) -> void:
	var tops: Variant = data.get("tiles")
	var under: Variant = data.get("under")
	if typeof(tops) != TYPE_ARRAY or typeof(under) != TYPE_ARRAY:
		return
	if (tops + under).all(func(row: Variant) -> bool: return _is_row(row, 3)):
		data["tiles"] = WorldData.rows_from_v6(tops, under)
	data.erase("under")


## Caves used to lie far to the south of the surface. A damaged row is left as it is.
static func _migrate_levels(data: Dictionary) -> void:
	const PIXELS := 16.0        # drops and the player are stored in pixels
	const CHUNKS := 1.0 / 16.0  # the explored map in chunks
	var units := {"tiles": 1.0, "regrow": 1.0, "chests": 1.0, "laid": 1.0, "storage": 1.0, "waypoints": 1.0,
		"drops": PIXELS, "explored_chunks": CHUNKS}
	for key: String in units:
		if typeof(data.get(key)) == TYPE_ARRAY:
			for row: Variant in data[key]:
				_add_level(row, units[key])
	_add_level(data.get("bed"), 1.0)
	_add_level(data.get("player"), PIXELS)
	if typeof(data.get("enemies")) == TYPE_ARRAY and _is_row(data.get("player"), 3) and data["player"][2] == -1:
		for row: Variant in data["enemies"]:  # they are on your level
			if typeof(row) == TYPE_ARRAY and row.size() > 1 and _is_number(row[1]) and row[1] >= Levels.EDGE * 16:
				row[1] -= Levels.DEPTH * 16


## Turns [x, y, ...] into [x, y, level, ...]. `unit`: how many of its steps make one tile.
static func _add_level(row: Variant, unit: float) -> void:
	if typeof(row) != TYPE_ARRAY or row.size() < 2 or not _is_number(row[1]):
		return
	var below: bool = row[1] >= Levels.EDGE * unit
	if below:
		row[1] -= Levels.DEPTH * unit
	row.insert(2, -1 if below else 0)


static func _version_of(file: String) -> int:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return VERSION
	return int(json.data.get("version", VERSION))


static func _is_slots(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	return value.all(func(slot: Variant) -> bool:
		return slot == null or (typeof(slot) == TYPE_ARRAY and slot.size() == 3
			and typeof(slot[0]) == TYPE_STRING and _is_number(slot[1]) and _is_number(slot[2])))


static func _check(data: Variant) -> String:
	const DAMAGED := "Save file is damaged"
	if typeof(data) != TYPE_DICTIONARY or not _is_number(data.get("version")):
		return DAMAGED
	if int(data["version"]) != VERSION:
		return "Save is from another version"
	if not _is_number(data.get("world_gen")) or int(data["world_gen"]) < 1 or int(data["world_gen"]) > WORLD_GEN:
		return "Save is from another version" if data.has("world_gen") else DAMAGED
	for key in ["seed", "day", "time", "health", "hunger", "thirst", "stamina", "warmth", "poison", "well_fed"]:
		if not _is_number(data.get(key)):
			return DAMAGED
	if float(data["health"]) <= 0.0:
		return DAMAGED
	if not _is_row(data.get("player"), 3) or not _is_row(data.get("facing"), 2):
		return DAMAGED
	for key in ["play_seconds", "slimes_slain", "rabbits_hunted", "rested"]:  # optional
		if not _is_number(data.get(key, 0)):
			return DAMAGED
	if typeof(data.get("explored", "")) != TYPE_STRING:  # optional (M12)
		return DAMAGED
	if typeof(data.get("slots", [])) != TYPE_ARRAY:  # optional
		return DAMAGED
	if not _is_number(data.get("air", 0)) or not _is_number(data.get("boat", 0)) or not _is_boats(data.get("boats", [])):   # optional (3.1)
		return DAMAGED
	for flag: String in ["boating", "diving", "creative"]:  # optional
		if typeof(data.get(flag, false)) != TYPE_BOOL:
			return DAMAGED
	for key: String in ["equipment", "look"]:  # optional (1.2, 2.2)
		if typeof(data.get(key, {})) != TYPE_DICTIONARY:
			return DAMAGED
	var makes: Variant = data.get("worn_makes", {})   # optional (3.3)
	if typeof(makes) != TYPE_DICTIONARY or not makes.values().all(_is_number):
		return DAMAGED
	if not _is_item_data(data.get("item_data", {})):  # optional
		return DAMAGED
	var seen_chunks: Variant = data.get("explored_chunks", [])  # optional (endless map)
	if typeof(seen_chunks) != TYPE_ARRAY:
		return DAMAGED
	for row in seen_chunks:
		if typeof(row) != TYPE_ARRAY or row.size() != 4 or not _is_row(row.slice(0, 3), 3) \
				or typeof(row[3]) != TYPE_STRING:
			return DAMAGED
	if not _is_found(data.get("found", [])):  # optional (2.8)
		return DAMAGED
	if not _is_settlements(data.get("settlements", [])) or not _is_folk(data.get("folk", [])) or not _is_store_rules(data):  # optional (3.0)
		return DAMAGED
	if not _is_waypoints(data.get("waypoints", [])):  # optional (1.6)
		return DAMAGED
	var chests: Variant = data.get("chests", [])
	if typeof(chests) != TYPE_ARRAY:
		return DAMAGED
	for row in chests:
		if not _is_row(row, 3) and not _is_row(row, 4):   # the day was added in 2.8
			return DAMAGED
	var plans: Variant = data.get("plans", [])  # optional (2.8)
	if typeof(plans) != TYPE_ARRAY or not plans.all(func(id: Variant) -> bool: return typeof(id) == TYPE_STRING):
		return DAMAGED
	if typeof(data.get("worn")) != TYPE_STRING or typeof(data.get("totals")) != TYPE_DICTIONARY:
		return DAMAGED
	for value in data["totals"].values():
		if not _is_number(value):
			return DAMAGED
	var inventory: Variant = data.get("inventory")
	if typeof(inventory) != TYPE_DICTIONARY:
		return DAMAGED
	for count in inventory.values():
		if not _is_number(count):
			return DAMAGED
	if not _is_number(data.get("island")) or int(data["island"]) < 1:
		return DAMAGED
	if typeof(data.get("hardcore")) != TYPE_BOOL or not _is_row(data.get("bed"), 3):
		return DAMAGED
	var boxes: Variant = data.get("storage")
	if typeof(boxes) != TYPE_ARRAY:
		return DAMAGED
	for box in boxes:
		if typeof(box) != TYPE_ARRAY or box.size() != 4 or not _is_row(box.slice(0, 3), 3) \
				or not _is_slots(box[3]):
			return DAMAGED
	var laid: Variant = data.get("laid", [])  # optional (2.3)
	if typeof(laid) != TYPE_ARRAY:
		return DAMAGED
	for row in laid:
		if typeof(row) != TYPE_ARRAY or row.size() != 4 or not _is_row(row.slice(0, 3), 3) \
				or typeof(row[3]) != TYPE_ARRAY:
			return DAMAGED
	var roofs: Variant = data.get("roofs", [])  # optional (2.6)
	if typeof(roofs) != TYPE_ARRAY:
		return DAMAGED
	for row in roofs:
		if typeof(row) != TYPE_ARRAY or row.size() != 6 or not _is_row(row.slice(0, 3), 3) \
				or typeof(row[3]) != TYPE_STRING or not _is_number(row[4]) or typeof(row[5]) != TYPE_BOOL:
			return DAMAGED
	var turned: Variant = data.get("turned", [])  # optional (2.6)
	if typeof(turned) != TYPE_ARRAY or not turned.all(func(row: Variant) -> bool: return _is_row(row, 4)):
		return DAMAGED
	var homes: Variant = data.get("homes", [])  # optional (2.8)
	if typeof(homes) != TYPE_ARRAY or not homes.all(func(row: Variant) -> bool: return _is_row(row, 2)):
		return DAMAGED
	var people: Variant = data.get("people", [])  # optional (2.8)
	if typeof(people) != TYPE_ARRAY or not people.all(func(row: Variant) -> bool:
			return typeof(row) == TYPE_ARRAY and row.size() == 3 and _is_row(row.slice(0, 2), 2) and typeof(row[2]) == TYPE_DICTIONARY):
		return DAMAGED
	var hung: Variant = data.get("hung", [])  # optional (2.6)
	if typeof(hung) != TYPE_ARRAY:
		return DAMAGED
	for row in hung:
		if typeof(row) != TYPE_ARRAY or row.size() != 5 or not _is_row(row.slice(0, 3), 3) \
				or typeof(row[3]) != TYPE_STRING or not _is_number(row[4]):
			return DAMAGED
	var farm: Variant = data.get("farm", [])  # optional (2.9)
	if typeof(farm) != TYPE_ARRAY or not _is_number(data.get("can", 0)):
		return DAMAGED
	for row in farm:
		if typeof(row) != TYPE_ARRAY or not row.size() in [7, 8, 9] or not _is_row(row.slice(0, 3), 3) or typeof(row[3]) != TYPE_STRING \
				or not _is_row(row.slice(4), row.size() - 4):
			return DAMAGED
	var boon: Variant = data.get("boon", ["", 0.0])  # optional (2.9)
	if typeof(boon) != TYPE_ARRAY or boon.size() != 2 or typeof(boon[0]) != TYPE_STRING or not _is_number(boon[1]):
		return DAMAGED
	var racks: Variant = data.get("racks", [])
	if typeof(racks) != TYPE_ARRAY or not racks.all(func(row: Variant) -> bool: return _is_row(row, 6)):
		return DAMAGED
	var finds: Variant = data.get("finds", [])   # optional (3.4)
	if typeof(finds) != TYPE_ARRAY or not finds.all(func(row: Variant) -> bool: return _is_row(row, 2)) or not _is_number(data.get("finds_of", -1)) or not _is_number(data.get("star_day", -1)):
		return DAMAGED
	if not _is_collected(data.get("collected", [])) or not _are_names(data.get("prizes", [])):   # optional (3.5)
		return DAMAGED
	if not _are_dungeons(data.get("dungeons", [])) or not _are_portals(data.get("portals", [])):   # optional (3.5)
		return DAMAGED
	var sprinklers: Variant = data.get("sprinklers", [])
	if typeof(sprinklers) != TYPE_ARRAY or not sprinklers.all(func(row: Variant) -> bool: return _is_row(row, 4)):
		return DAMAGED
	for part: Array in [["wires", 3], ["power", 7], ["rolling", 6]]:   # optional (3.2)
		var rows: Variant = data.get(part[0], [])
		if typeof(rows) != TYPE_ARRAY or not rows.all(func(row: Variant) -> bool: return _is_row(row, part[1])):
			return DAMAGED
	if not _are_machines(data.get("belts", []), data.get("machines", [])):
		return DAMAGED
	var towers: Variant = data.get("towers", [])   # optional (3.0)
	if typeof(towers) != TYPE_ARRAY or not towers.all(func(row: Variant) -> bool: return _is_row(row, 4)):
		return DAMAGED
	var raid: Variant = data.get("raid", [])
	if typeof(raid) != TYPE_ARRAY or not (raid.is_empty() or _is_row(raid, 10)) or not _is_number(data.get("raid_next", 0)):
		return DAMAGED
	if not _is_routes(data.get("routes", [])):
		return DAMAGED
	var bottom: Variant = data.get("seabed", [])   # optional (3.1)
	if typeof(bottom) != TYPE_ARRAY or not bottom.all(func(row: Variant) -> bool: return _is_row(row, 4)):
		return DAMAGED
	var lamps: Variant = data.get("beacons", [])   # optional (3.1)
	if typeof(lamps) != TYPE_ARRAY or not lamps.all(func(row: Variant) -> bool: return _is_row(row, 2)):
		return DAMAGED
	var works: Variant = data.get("works", [])   # optional (3.0)
	if typeof(works) != TYPE_ARRAY or not works.all(_is_work):
		return DAMAGED
	var last: Variant = data.get("raid_last", [])
	if typeof(last) != TYPE_ARRAY or not (last.is_empty() or (last.size() == 3 and _is_number(last[0]) and typeof(last[1]) == TYPE_BOOL and typeof(last[2]) == TYPE_STRING)):
		return DAMAGED
	var company: Variant = data.get("company", [])   # optional (3.4)
	if not _is_company(company) or not _is_number(data.get("mounted", -1)):
		return DAMAGED
	for key: String in ["kept", "stalls"]:  # optional (2.9)
		var rows: Variant = data.get(key, [])
		if typeof(rows) != TYPE_ARRAY or not rows.all(func(row: Variant) -> bool: return _is_row(row, 9) if key == "stalls" else _is_animal(row)):
			return DAMAGED
	for key in ["tiles", "regrow", "enemies"]:
		var rows: Variant = data.get(key)
		if typeof(rows) != TYPE_ARRAY:
			return DAMAGED
		for row in rows:
			# a slime has a fourth number if it is an elite (1.3)
			if not _is_row(row, {"tiles": 6, "regrow": 4, "enemies": 3}[key]) and not (key == "enemies" and (_is_row(row, 4) or _is_foe(row))):
				return DAMAGED
	return ""


## [x, y, health, flags, kind, number of its pack] per enemy of a family (3.3)
static func _is_foe(row: Variant) -> bool:
	return typeof(row) == TYPE_ARRAY and row.size() == 6 and _is_row(row.slice(0, 4), 4) and typeof(row[4]) == TYPE_STRING and _is_number(row[5])


## [x, y, level, type, name, day, been, land] per place you found
static func _is_found(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	return value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 8 and _is_row(row.slice(0, 3), 3) and _is_number(row[5]) \
			and typeof(row[3]) == TYPE_STRING and typeof(row[4]) == TYPE_STRING and typeof(row[6]) == TYPE_BOOL and typeof(row[7]) == TYPE_STRING)


## {"at", "kind", "given", "work", "laid"} per great work
static func _is_work(row: Variant) -> bool:
	return typeof(row) == TYPE_DICTIONARY and _is_row(row.get("at"), 3) and typeof(row.get("kind")) == TYPE_STRING and typeof(row.get("given")) == TYPE_DICTIONARY \
		and row["given"].values().all(_is_number) and _is_number(row.get("work")) and _is_number(row.get("laid")) and _is_number(row.get("reach", 0))


## "store_rules" [x, y, level, kind] per chest, and "kept_items", a list of ids
static func _is_store_rules(data: Dictionary) -> bool:
	var rows: Variant = data.get("store_rules", [])
	var items: Variant = data.get("kept_items", [])
	return typeof(rows) == TYPE_ARRAY and typeof(items) == TYPE_ARRAY and items.all(func(id: Variant) -> bool: return typeof(id) == TYPE_STRING) \
		and rows.all(func(row: Variant) -> bool: return typeof(row) == TYPE_ARRAY and row.size() == 4 and _is_row(row.slice(0, 3), 3) and typeof(row[3]) == TYPE_STRING)


## One Dictionary per trade route, see Trade.to_rows()
static func _is_routes(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_DICTIONARY and _is_row(row.get("from"), 3) and _is_row(row.get("to"), 3) \
			and typeof(row.get("path")) == TYPE_ARRAY and _is_row(row["path"], row["path"].size()) \
			and ["by", "last", "why"].all(func(key: String) -> bool: return typeof(row.get(key)) == TYPE_STRING) \
			and ["id", "time", "road", "leg", "left", "credit", "trips"].all(func(key: String) -> bool: return _is_number(row.get(key))) \
			and ["out", "back"].all(func(key: String) -> bool: return typeof(row.get(key)) == TYPE_ARRAY and row[key].all(func(id: Variant) -> bool: return typeof(id) == TYPE_STRING)) \
			and typeof(row.get("cargo")) == TYPE_DICTIONARY and row["cargo"].values().all(func(one: Variant) -> bool: return _is_row(one, 2)))


## One Dictionary per settler, see Settlers.to_rows()
static func _is_folk(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_DICTIONARY and _is_row(row.get("area"), 2) and typeof(row.get("look")) == TYPE_DICTIONARY and typeof(row.get("safe")) == TYPE_BOOL \
			and ["person", "name", "job"].all(func(key: String) -> bool: return typeof(row.get(key)) == TYPE_STRING) \
			and ["food", "work", "comes"].all(func(key: String) -> bool: return _is_number(row.get(key))) \
			and ["mood", "leaves"].all(func(key: String) -> bool: return _is_number(row.get(key, 0))) \
			and ["meal", "liked"].all(func(key: String) -> bool: return typeof(row.get(key, false)) == TYPE_BOOL) \
			and ["town", "bed"].all(func(key: String) -> bool: return row.get(key) == [] or _is_row(row.get(key), 3)))


## [area x, area y, x, y, level, keys, rooms, day] per dungeon
static func _are_dungeons(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 8 and _is_row(row.slice(0, 5), 5) and typeof(row[5]) == TYPE_ARRAY and _is_number(row[7]) \
			and typeof(row[6]) == TYPE_ARRAY and row[6].all(func(at: Variant) -> bool: return _is_row(at, 2)))


## ["page:id", day, how often] per thing in the collection book
static func _is_collected(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 3 and typeof(row[0]) == TYPE_STRING and _is_number(row[1]) and _is_number(row[2]))


static func _are_names(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(one: Variant) -> bool: return typeof(one) == TYPE_STRING)


## [x, y, level, name, colour] per portal
static func _are_portals(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 5 and _is_row(row.slice(0, 3), 3) and typeof(row[3]) == TYPE_STRING and _is_number(row[4]))


## [x, y, level, name, colour, rank, settlers, projects, day] per settlement
static func _is_settlements(value: Variant) -> bool:
	return typeof(value) == TYPE_ARRAY and value.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 9 and _is_row(row.slice(0, 3), 3) and typeof(row[3]) == TYPE_STRING and _is_row(row.slice(4), 5))


## [x, y, level, name, icon, colour, hidden, island, death] per waypoint
static func _is_waypoints(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	return value.all(func(row: Variant) -> bool:
		if typeof(row) != TYPE_ARRAY or row.size() != 9:
			return false
		for i: int in [0, 1, 2, 5, 7]:
			if not _is_number(row[i]):
				return false
		return typeof(row[3]) == TYPE_STRING and typeof(row[4]) == TYPE_STRING \
			and typeof(row[6]) == TYPE_BOOL and typeof(row[8]) == TYPE_BOOL)


## {item id: {"quality": number}}
static func _is_item_data(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	for entry in value.values():
		if typeof(entry) != TYPE_DICTIONARY or not _is_number(entry.get("quality", 0)):
			return false
	return true


static func _is_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT) and is_finite(float(value))


## A boat: its kind, eight numbers (boats.gd), what was built in, and the slots of its hold.
static func _is_boats(rows: Variant) -> bool:
	if typeof(rows) != TYPE_ARRAY:
		return false
	for row: Variant in rows:
		if typeof(row) != TYPE_ARRAY or row.size() != 4 or typeof(row[0]) != TYPE_STRING or not _is_row(row[1], 7) \
				or typeof(row[2]) != TYPE_ARRAY or typeof(row[3]) != TYPE_ARRAY:
			return false
		if not row[2].all(func(part: Variant) -> bool: return typeof(part) == TYPE_STRING):
			return false
		if not row[3].all(func(slot: Variant) -> bool: return slot == null or (typeof(slot) == TYPE_ARRAY and slot.size() == 3 and typeof(slot[0]) == TYPE_STRING and _is_row(slot.slice(1), 2))):
			return false
	return true


## Animals that come along: kind, name, eight numbers (companions.gd), and the slots of their bags.
static func _is_company(rows: Variant) -> bool:
	return typeof(rows) == TYPE_ARRAY and rows.all(func(row: Variant) -> bool:
		return typeof(row) == TYPE_ARRAY and row.size() == 4 and typeof(row[0]) == TYPE_STRING and typeof(row[1]) == TYPE_STRING and _is_row(row[2], 8) and typeof(row[3]) == TYPE_ARRAY \
			and row[3].all(func(slot: Variant) -> bool: return slot == null or (typeof(slot) == TYPE_ARRAY and slot.size() == 3 and typeof(slot[0]) == TYPE_STRING and _is_row(slot.slice(1), 2))))


## An animal you keep: its kind and name, then numbers (keeping.gd).
static func _is_animal(row: Variant) -> bool:
	return typeof(row) == TYPE_ARRAY and row.size() == 13 and typeof(row[0]) == TYPE_STRING and typeof(row[1]) == TYPE_STRING and _is_row(row.slice(2), 11)


## Conveyors: [x, y, level, way, item, quality, how far, where from]. Machines: [x, y, level, all about it].
static func _are_machines(belts: Variant, machines: Variant) -> bool:
	return typeof(belts) == TYPE_ARRAY and typeof(machines) == TYPE_ARRAY \
		and belts.all(func(row: Variant) -> bool: return typeof(row) == TYPE_ARRAY and row.size() == 8 and typeof(row[4]) == TYPE_STRING and _is_row(row.slice(0, 4) + row.slice(5), 7)) \
		and machines.all(func(row: Variant) -> bool: return typeof(row) == TYPE_ARRAY and row.size() == 4 and typeof(row[3]) == TYPE_DICTIONARY and _is_row(row.slice(0, 3), 3))


## True if value is an array of exactly `size` numbers.
static func _is_row(value: Variant, size: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != size:
		return false
	for item in value:
		if not _is_number(item):
			return false
	return true
