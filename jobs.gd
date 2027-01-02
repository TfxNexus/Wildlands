class_name Jobs
extends RefCounted
## The work of settlers (3.0, D-139). Each job is one function here, "_" and its id, that does one
## go of it for a settlement and returns "", or why it can't. All of it works on what is saved
## (chests, fields, places), so it also works far away. How long a go takes: data/jobs.json.

const PLENTY := 20             # cooked meals in the chests, and two more per head: then the cook stops

var _world: Node2D
var _folk: Settlers


func _init(world: Node2D, folk: Settlers) -> void:
	_world = world
	_folk = folk


## One go of a job.
func go(id: String, town: Vector2i) -> String:
	return call("_" + id, town)


func _gain(town: Vector2i, rows: Array) -> String:
	var why := _folk.why_full(town, rows[0][0])
	if why != "":
		return why
	for row: Array in rows:
		if randf() < float(row[3]):
			_folk.store(town, row[0], randi_range(int(row[1]), int(row[2])))
	return ""


func _chop(town: Vector2i) -> String:
	var gives: Dictionary = Settlers.job("chop")["gives"]
	return _gain(town, gives.get(_folk.land_of(town), gives["grassland"]))


func _mine(town: Vector2i) -> String:
	return _gain(town, Settlers.job("mine")["gives"][""] + (Settlers.job("mine")["deep"] if _folk.town_of(town)["mine"] else []))


func _fish(town: Vector2i) -> String:
	var water := GameState.settlements[town].get("water", "") as String
	if _folk.map_of(town) != null:
		water = ""
		if not _folk.map_of(town).shore.is_empty():
			water = "sea" if _world._actions.reaches_open_sea(_folk.water_beside(_folk.map_of(town).shore[0])) else "pond"
		GameState.settlements[town]["water"] = water
	elif water == "":
		return ""   # not seen yet
	if water == "":
		return Settlers.job("fish")["lacks"]
	return _gain(town, [[Catches.pick(water, _folk.land_of(town), false, false), 1, 1, 1.0]])


func _farm(town: Vector2i) -> String:
	var todo := field_to_do(town)
	if todo == Settlement.NONE:
		return "" if fields(town).size() > 0 else Settlers.job("farm")["lacks"]
	var farm: Farm = _world.farm
	if farm.is_ripe(todo):
		var crop := farm.crop_at(todo)
		var rule := Farm.rule(crop)
		var why := _folk.why_full(town, rule["gives"][0]["item"])
		if why != "":
			return why
		farm.reap(todo)
		var again := farm.crop_at(todo) == ""
		for row: Dictionary in rule["gives"]:
			if randf() < float(row.get("chance", 1.0)):
				var many := randi_range(int(row["min"]), int(row["max"]))
				if again and row["item"] == rule["seed"]:   # one goes back into the soil
					many -= 1
					farm.sow(crop, todo)
				if many > 0:
					_folk.store(town, row["item"], many)
	elif farm.crop_at(todo) == "":
		var seed_id := _seed(town)
		if seed_id != "" and _folk.fetch(town, seed_id, 1):
			farm.sow(Farm.crop_of(seed_id), todo)
	else:
		farm.wet(todo)
	return ""


func fields(town: Vector2i) -> Array:
	var box := Settlement.land(town)
	return GameState.farm.keys().filter(func(cell: Vector2i) -> bool: return Levels.layer(cell) >= 0 and box.has_point(Levels.flat(cell)))


## The field that needs a hand most: ripe, then dry, then empty. Settlement.NONE if all is well.
func field_to_do(town: Vector2i) -> Vector2i:
	var dry := Settlement.NONE
	var bare := Settlement.NONE
	var seeds := _seed(town) != ""
	for cell: Vector2i in fields(town):
		if _world.farm.is_ripe(cell):
			return cell
		if _world.farm.crop_at(cell) == "":
			if bare == Settlement.NONE and seeds and _world._grid.has(cell) and _world.farm.is_field(cell):   # where they grow well is only known there
				bare = cell
		elif dry == Settlement.NONE and not _world.farm.is_wet(cell) and not Farm.drinks_itself(GameState.farm[cell]):
			dry = cell
	return dry if dry != Settlement.NONE else bare


## Seeds for a field, of the kind there is most of. No saplings.
func _seed(town: Vector2i) -> String:
	var best := ""
	var there := _folk.stock(town)
	var most := 0.0
	for id: String in there:
		if not Farm.is_seed(id) or Farm.rule(Farm.crop_of(id)).get("tree", false):
			continue
		var worth: float = there[id] * (1.0 if _world.seasons.now() in Farm.rule(Farm.crop_of(id))["seasons"] else 0.001)   # first what grows now
		if worth > most:
			most = worth
			best = id
	return best


func _cook(town: Vector2i) -> String:
	var near := {}
	for cell: Vector2i in _folk.town_of(town)["fires"]:
		near[{"COOKING_POT": "pot", "OVEN": "oven"}.get(TileDefs.get_def(WorldData.top(GameState.places[cell]))["name"], "fire")] = true
	if near.is_empty():
		return Settlers.job("cook")["lacks"]
	near["fire"] = true   # a pot or an oven is one too
	var there := _folk.stock(town)
	var ready := 0
	for id: String in there:
		if ItemDefs.food_value(id) > 0.0 and ItemDefs.value(id, "risk") <= 0.0 and ItemDefs.cooked(id) == "" and ItemDefs.food_value(id) >= 25.0:
			ready += there[id]
	if ready >= PLENTY + Settlers.of_town(town).size() * 2:
		return ""   # plenty
	return _make(town, there, near.keys(), func(out: String) -> bool: return ItemDefs.food_value(out) >= 20.0, "There is nothing to cook in the chests")


func _craft(town: Vector2i) -> String:
	if _folk.town_of(town)["furnaces"].is_empty():
		return Settlers.job("craft")["lacks"]
	return _make(town, _folk.stock(town), ["furnace"], func(out: String) -> bool: return out.ends_with("_ingot"), "There is no ore, wood or coal to work with")


## Makes the thing there is least of, out of what the chests have. Returns "", or why not: `none`
## if there is nothing to make it from.
func _make(town: Vector2i, there: Dictionary, near: Array, wanted: Callable, none: String) -> String:
	var all := _folk.everything(town)
	var why := none
	var best := {}
	var least := 1 << 30
	for recipe in Crafting.recipes():
		if not recipe.get("near", "") in near or recipe.has("made_of"):
			continue
		for raw: String in Crafting.takes(recipe, recipe["inputs"].keys()[0]) if recipe.get("cooks", false) else [""]:
			var out: String = ItemDefs.cooked(raw) if raw != "" else recipe["output"].keys()[0]
			if out == "" or not wanted.call(out):
				continue
			var using := {raw: 1} if raw != "" else _inputs(recipe, there)
			if using.is_empty() or using.keys().any(func(id: String) -> bool: return int(there.get(id, 0)) < int(using[id])):
				continue
			var have := int(all.get(out, 0))
			if have >= int(Settlers.data()["keep"]):
				why = "" if why == none else why   # enough of that
			elif have < least and _folk.why_full(town, out) != "":
				why = _folk.why_full(town, out)
			elif have < least:
				least = have
				best = {"in": using, "out": out, "many": int(recipe["output"].values()[0])}
	if best.is_empty():
		return why
	for id: String in best["in"]:
		_folk.fetch(town, id, best["in"][id])
	_folk.store(town, best["out"], best["many"])
	return ""


## What goes in for each ingredient, or {} if something is missing. Water is fetched from the well.
func _inputs(recipe: Dictionary, there: Dictionary) -> Dictionary:
	var out := {}
	for id: String in recipe["inputs"]:
		if id == "water":
			continue
		var need := int(recipe["inputs"][id])
		var from := Crafting.takes(recipe, id).filter(func(each: String) -> bool: return int(there.get(each, 0)) - int(out.get(each, 0)) >= need)
		if from.is_empty():
			return {}
		out[from[0]] = int(out.get(from[0], 0)) + need
	return out


func _haul(town: Vector2i) -> String:
	if _folk.town_of(town)["stores"].is_empty():
		return Settlers.job("haul")["lacks"]
	var why := ""
	for drop: Drops.Drop in _world.drops.all():
		if drop.level >= 0 and Settlement.at(_world.cell_on(drop.position, drop.level)) == town:
			var went := _folk.store(town, drop.id, drop.amount, drop.quality)
			if went >= drop.amount:
				drop.queue_free()
			elif went > 0:
				drop.amount -= went
			if went > 0:
				return ""
			why = _folk.why_full(town, drop.id)
	return "" if _folk.tidy(town) else why


func _build(town: Vector2i) -> String:
	return _world.works.labour(town, 1.0)


func _guard(_town: Vector2i) -> String:
	return ""
