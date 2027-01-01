class_name Families
extends RefCounted
## The families of enemies that come at night and live in the caves (3.3, D-157): which biome has
## which, the five roles they share, and who comes together. From data/families.json.

const PATH := "res://data/families.json"
const ROLES: Array[String] = ["rusher", "shooter", "digger", "guard", "healer"]

static var _data := {}
static var _kinds := {}     # id -> {"family", "role"}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = ItemDefs.load_json(PATH)
		for family: Dictionary in _data["families"]:
			for role in ROLES:
				_kinds[id_of(family, role)] = {"family": family, "role": role}
	return _data


static func all() -> Array:
	return data()["families"]


## "thorn_guard". Some slimes were there before and keep their names.
static func id_of(family: Dictionary, role: String) -> String:
	return family.get("ids", {}).get(role, "%s_%s" % [family["id"], role])


static func ids() -> Array:
	data()
	return _kinds.keys()


static func has(id: String) -> bool:
	data()
	return _kinds.has(id)


static func family(id: String) -> Dictionary:
	data()
	return _kinds.get(id, {}).get("family", {})


static func role(id: String) -> String:
	data()
	return _kinds.get(id, {}).get("role", "")


static func num(role_name: String, key: String) -> float:
	return float(data()["roles"][role_name].get(key, 0.0))


static func name_of(id: String) -> String:
	return family(id)["names"][role(id)]


static func of_biome(biome: String) -> Dictionary:
	for one: Dictionary in all():
		if biome in one["biomes"]:
			return one
	return all()[0]


## Who lives here. Now and then slimes wander in from the meadows.
static func pick(biome: String) -> Dictionary:
	return all()[0] if randf() < float(data()["slimes_too"]) else of_biome(biome)


## How many come together at a danger level.
static func pack_size(level: int) -> int:
	var rule: Dictionary = data()["pack"]
	if level < int(rule["from"]):
		return 1
	return randi_range(1, mini(int(rule["most"]), 2 + (level - int(rule["from"])) / int(rule["every"])))


## The roles of a pack of `size`. Later nights bring more kinds. Nobody comes alone who can't fight.
static func pack(size: int, level: int) -> Array[String]:
	var out: Array[String] = []
	for i in size:
		var bag := {}
		for role_name in ROLES:
			if level >= num(role_name, "from") and out.count(role_name) < num(role_name, "most") \
					and not (role_name in ["healer", "guard"] and size == 1):
				bag[role_name] = num(role_name, "weight")
		var left: float = randf() * bag.values().reduce(func(sum: float, each: float) -> float: return sum + each, 0.0)
		for role_name: String in bag:
			left -= bag[role_name]
			if left <= 0.0:
				out.append(role_name)
				break
	if size > 1 and not "rusher" in out:
		out[0] = "rusher"   # somebody has to go first
	return out
