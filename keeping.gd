class_name Keeping
extends Node
## Animals you keep (2.9, D-135): hens, goats and bees. They need a house, feed and water, all
## within REACH of each other, and then give eggs, milk, wool, manure and honey and slowly have
## young. Nothing bad happens to one you forget: it just gives nothing. What kinds there are is in
## data/keeping.json.
##
## GameState.kept has an entry per animal, GameState.stalls one per house, trough and hive.
## Time passes for all of them wherever you are, asleep too (advance()). pet.gd is the picture.

const PATH := "res://data/keeping.json"
const REACH := 8              # tiles from a house to its trough, and how far one looks for a house
const SMELLS := 90.0          # px: they come to feed in your hand
const HAND := 46.0            # px you reach
const TICK := 1.0             # seconds
const STRIDE := 30.0          # a night goes by in steps of this many seconds
const BESIDE := 5             # tiles from a hive to the flowers that count
const NO_HOME := Vector2i.MAX
const KEYS: Array[String] = ["feed", "water", "egg", "manure", "honey", "young"]   # of a stall, as saved
const ITEMS := {"hen": "hen", "goat": "goat"}   # the item you carry one as, and its kind
const TILES := {"hen_house": "HEN_HOUSE", "goat_shed": "GOAT_SHED", "trough": "TROUGH", "hive": "HIVE"}

static var _data := {}

var _world: Node2D
var _wait := 0.0
var _look := 0.0
var _pets: Array[Pet] = []
var _bees := {}               # hive -> Bees


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func kinds() -> Dictionary:
	return data()["kinds"]


## How many portions an item is worth to them. 0: they don't eat it.
static func feed_of(id: String) -> int:
	return int(data()["feed"].get(id, 0))


## Whether something here comes to what you hold.
func lures(at: Vector2) -> bool:
	return not _world.player.dead and at.distance_to(_world.player.position) < SMELLS and feed_of(_world.inventory.held()) > 0


static func has_home(one: Dictionary) -> bool:
	return one["home"] != NO_HOME


static func is_grown(one: Dictionary) -> bool:
	return one["age"] >= float(kinds()[one["kind"]]["grows"])


static func sheet_of(one: Dictionary) -> String:
	var kind: Dictionary = kinds()[one["kind"]]
	return kind["looks"][int(one["look"]) % kind["looks"].size()] if is_grown(one) else kind["small"]


## "hen", "goat", "trough" or "hive" if the tile here is one of these, otherwise "".
func stall(cell: Vector2i) -> String:
	return TileDefs.get_def(_world.get_tile(cell)).get("keep", "")


static func _new_stall() -> Dictionary:
	var made := {}
	for key in KEYS:
		made[key] = 0.0
	return made


# --- Animals ----------------------------------------------------------------------------------

func add(kind: String, at: Vector2, grown: bool = true, look: int = -1) -> Dictionary:
	var names: Array = data()["names"].filter(func(n: String) -> bool:
		return not GameState.kept.any(func(other: Dictionary) -> bool: return other["name"] == n))
	var day := Balance.num("keeping", "portion")
	var one := {"kind": kind, "name": (names if not names.is_empty() else data()["names"]).pick_random(),
		"look": look if look >= 0 else randi() % kinds()[kind]["looks"].size(), "at": at, "home": NO_HOME,
		"age": float(kinds()[kind]["grows"]) if grown else 0.0, "food": day, "drink": day, "made": 0.0}
	GameState.kept.append(one)
	_settle(one)
	_look = 0.0
	return one


func remove(one: Dictionary) -> void:
	for i in GameState.kept.size():
		if is_same(GameState.kept[i], one):
			GameState.kept.remove_at(i)
			break
	for pet in _pets:
		if is_same(pet.one, one):
			pet.queue_free()
	_pets = _pets.filter(func(pet: Pet) -> bool: return not is_same(pet.one, one))
	if has_home(one):
		show_house(one["home"])


## Who lives in a house.
func residents(home: Vector2i) -> Array:
	return GameState.kept.filter(func(one: Dictionary) -> bool: return one["home"] == home)


func room(home: Vector2i) -> int:
	return int(TileDefs.get_def(_tile_at(home)).get("room", 0)) - residents(home).size()


## The nearest house of its kind that has room, or NO_HOME.
func house_near(kind: String, from: Vector2i) -> Vector2i:
	var best := NO_HOME
	for cell: Vector2i in GameState.stalls:
		if TileDefs.get_def(_tile_at(cell)).get("keep", "") == kind and _within(cell, from, REACH) and room(cell) > 0 \
				and (best == NO_HOME or (cell - from).length_squared() < (best - from).length_squared()):
			best = cell
	return best


## Also where the map isn't loaded: a stall is always something you put there.
func _tile_at(cell: Vector2i) -> int:
	return WorldData.top(GameState.places[cell]) if GameState.places.has(cell) else _world.get_tile(cell)


static func _within(a: Vector2i, b: Vector2i, reach: int) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= reach


func _settle(one: Dictionary) -> void:
	one["home"] = house_near(one["kind"], _world.cell_on(one["at"], 0))


func _cell_of(one: Dictionary) -> Vector2i:
	return one["home"] if has_home(one) else _world.cell_on(one["at"], 0)


## In front of a house.
func door(home: Vector2i) -> Vector2:
	return _world.cell_to_world(home) + Vector2(0, 14)


## The icon of what it needs or has for you, or "".
func need(one: Dictionary) -> String:
	if not has_home(one):
		return String(TILES.find_key(kinds()[one["kind"]]["house"]))
	if one["drink"] <= 0.0:
		return "water"
	if one["food"] <= 0.0:
		return "wheat"
	return kinds()[one["kind"]]["gives"] if can_milk(one) else ""


func can_milk(one: Dictionary) -> bool:
	return kinds()[one["kind"]]["at"] == "self" and one["made"] >= 1.0


## In words, for when you point at one.
func status(one: Dictionary) -> String:
	var kind: Dictionary = kinds()[one["kind"]]
	var who := "%s the %s" % [one["name"], String(kind["name"] if is_grown(one) else kind["young"]).to_lower()]
	if not has_home(one):
		return "%s needs a %s with room, within %d tiles" % [who, ItemDefs.display_name(need(one)).to_lower(), REACH]
	var missing := []
	if one["food"] <= 0.0:
		missing.append("feed")
	if one["drink"] <= 0.0:
		missing.append("water")
	if not missing.is_empty():
		return "%s has no %s. A trough near the house holds both" % [who, " and no ".join(missing)]
	if not is_grown(one):
		return "%s is doing well. %d%% grown" % [who, int(100.0 * one["age"] / float(kind["grows"]))]
	var next: String = "next %s" % ItemDefs.display_name(kind["gives"]).to_lower()
	return "%s is content. The %s is %d%% there" % [who, next, int(100.0 * minf(1.0, one["made"]))]


# --- Your hands -------------------------------------------------------------------------------

## Right click or the use key. False if nothing here has to do with animals.
func use(cell: Vector2i) -> bool:
	if _world.player.boating:
		return false
	var id: String = _world.inventory.held()
	var pet := _pointed(cell)
	if pet != null and (not Building.PIECES.has(id) or id == "rope"):
		_touch(pet, id)
		return true
	if feed_of(id) > 0:
		var wild := _wild(cell)
		if wild != null:
			_tame(wild, id)
			return true
	match stall(cell):
		"trough":
			_fill(cell, id)
			return true
		"hive":
			_take_honey(cell)
			return true
		"hen", "goat":
			if not ITEMS.has(id):
				_look_in(cell)
				return true
	if ITEMS.has(id):
		_release(id, cell)
		return true
	return false


func _pointed(cell: Vector2i) -> Pet:
	for pet in _pets:
		if is_instance_valid(pet) and not pet.in_bed and _is_pointed(pet, cell):
			return pet
	return null


func _is_pointed(one: Creature, cell: Vector2i) -> bool:
	if one.level != _world.level or one.position.distance_to(_world.player.position) > HAND:
		return false
	var pointer: Variant = _world.controls.pointer()
	if pointer == null:
		return _world.cell_on(one.position, 0) == cell
	return Rect2(one.position + Vector2(-9, one.bar_y + 2.0), Vector2(18, 6.0 - one.bar_y)).has_point(pointer)


## A wild animal that can be tamed.
func _wild(cell: Vector2i) -> Animal:
	for one: Animal in _world.animals.animals():
		if one.def.has("tame") and not one.is_dying() and _is_pointed(one, cell):
			return one
	return null


func _touch(pet: Pet, id: String) -> void:
	var one := pet.one
	var way: Vector2 = pet.position - _world.player.position
	_world.effects.use("pick", "", way)
	if id == "rope":
		_catch(one)
	elif can_milk(one):
		one["made"] = 0.0
		var kind: Dictionary = kinds()[one["kind"]]
		_world.audio.play("eat")
		GameState.count("animal_goods")
		var gives := [{"item": kind["gives"], "min": 1, "max": 1}]
		if kind.has("also") and randf() < float(kind["also"][1]):
			gives.append({"item": kind["also"][0], "min": 1, "max": 1})
		_world._gathering.give(gives, pet.position)
	elif feed_of(id) > 0 and one["food"] < Balance.num("keeping", "portion") * 0.9:
		_spend(id, 1)
		one["food"] = Balance.num("keeping", "portion") * mini(2, feed_of(id))
		pet.eat()
		_world.audio.play("eat")
		_world.hud.toast("%s likes that" % one["name"])
	else:
		_world.hud.toast(status(one), 3.0)


## With a rope in hand: into your bag, to live somewhere else.
func _catch(one: Dictionary) -> void:
	if not is_grown(one):
		_world.hud.toast("%s is too young to leave" % one["name"])
		return
	if _world.drops.room(one["kind"]) < 1:
		_world.hud.toast("Your bag is full")
		return
	_world.inventory.add(one["kind"], 1)
	_world.audio.play("click")
	_world.hud.toast("You take %s along" % one["name"])
	remove(one)


func _tame(wild: Animal, id: String) -> void:
	_spend(id, 1)
	_world.audio.play("eat")
	_world.effects.use("pick", "", wild.position - _world.player.position)
	if randf() >= Balance.num("keeping", "tame") * feed_of(id):
		_world.hud.toast("It eats and looks at you. Give it more")
		return
	var one := add(wild.def["tame"], wild.position, true, 0)
	wild.queue_free()
	GameState.count("tamed")
	_world.hud.toast("%s trusts you now, and follows what you hold to eat%s" % [one["name"], "" if has_home(one) else ". It needs a goat shed"], 4.0)


func _release(id: String, cell: Vector2i) -> void:
	if Levels.of(cell) != 0 or not _world.is_open(cell):
		_world.hud.toast("It wants to stand on open ground" if Levels.of(cell) == 0 else "It belongs under the open sky")
		return
	_spend(id, 1)
	var one := add(ITEMS[id], _world.cell_to_world(cell))
	_world.audio.play("click")
	_world.hud.toast("This is %s. %s" % [one["name"], "It moves right in" if has_home(one) else status(one)], 3.5)


## Feed or water into a trough. With anything else in hand it tells you what is in it.
func _fill(cell: Vector2i, id: String) -> void:
	var it: Dictionary = GameState.stalls[cell]
	var most := Balance.num("keeping", "trough")
	var pours: bool = ItemDefs.tool_kind(id) == "pour"
	if pours or id == "water":
		var worth := 1.0 if pours else 2.0
		var have: int = GameState.can if pours else _world.inventory.count(id)
		var takes := ceili((most - it["water"]) / worth)
		if takes <= 0:
			_world.hud.toast("The water is up to the brim")
			return
		if have <= 0 and not Crafting.costless:
			_world.hud.toast("The can is empty. Fill it at a pond or a river")
			return
		if not Crafting.costless:
			takes = mini(takes, have)
			if pours:
				GameState.can -= takes
			else:
				_world.inventory.remove(id, takes)
		it["water"] = minf(most, it["water"] + takes * worth)
		_world.effects.pour(id, cell)
	elif feed_of(id) > 0:
		var takes := int((most - it["feed"]) / feed_of(id))
		if takes <= 0:
			_world.hud.toast("No more feed fits in")
			return
		takes = mini(takes, _world.inventory.count(id))
		_spend(id, takes)
		it["feed"] += takes * feed_of(id)
		_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	else:
		_world.hud.toast(_trough_words(it) if it["feed"] + it["water"] > 0.0 else "Empty. They eat grain, seeds, vegetables and plant fiber, and need water from a can", 3.5)
		return
	_world.audio.play("eat")
	_show(cell)
	_world.hud.toast(_trough_words(it))


func _trough_words(it: Dictionary) -> String:
	return "Feed for %d animal days, water for %d" % [int(it["feed"]), int(it["water"])]


## What lies in a house, or who lives there.
func _look_in(cell: Vector2i) -> void:
	var it: Dictionary = GameState.stalls[cell]
	var found := _contents(it)
	_world.effects.pop(_world._chunks.objects.get(cell))
	if not found.is_empty():
		for key: String in ["egg", "manure"]:
			it[key] = fposmod(it[key], 1.0)
		GameState.count("animal_goods")
		_world.audio.play("chop")
		_world._gathering.give(found, _world.cell_to_world(cell))
		return
	var who := residents(cell).map(func(one: Dictionary) -> String: return one["name"])
	if who.is_empty():
		_world.hud.toast("Nobody lives here yet. Room for %d" % room(cell))
		return
	var words := "%s live%s here" % [" and ".join([", ".join(who.slice(0, -1)), who.back()]) if who.size() > 1 else who[0], "" if who.size() > 1 else "s"]
	if it["young"] > 0.0:
		words += ". Something small is on its way"
	_world.hud.toast(words, 3.0)


func _contents(it: Dictionary) -> Array:
	var found := []
	for key: String in ["egg", "manure", "honey"]:
		if int(it[key]) > 0:
			found.append({"item": key, "min": int(it[key]), "max": int(it[key])})
	return found


func _take_honey(cell: Vector2i) -> void:
	var it: Dictionary = GameState.stalls[cell]
	_world.effects.pop(_world._chunks.objects.get(cell))
	var ready := int(it["honey"])
	if ready == 0:
		var flowers := flowers_near(cell)
		_world.hud.toast("The honey is %d%% there. %s" % [int(100.0 * it["honey"]), "Flowers and fruit trees around it: %d" % flowers if flowers > 0 else "Bees work faster beside flowers and fruit trees"], 3.0)
		return
	it["honey"] -= ready
	GameState.count("animal_goods")
	_world.audio.play("chop")
	_show(cell)
	_world._gathering.give([{"item": "honey", "min": ready, "max": ready}], _world.cell_to_world(cell))


func _spend(id: String, amount: int) -> void:
	if not Crafting.costless:
		_world.inventory.remove(id, amount)


# --- Bees -------------------------------------------------------------------------------------

## Flowers in bloom and fruit trees old enough to blossom.
func flowers_near(hive: Vector2i) -> int:
	var count := 0
	for cell: Vector2i in GameState.farm:
		if not _within(cell, hive, BESIDE) or _world.farm.crop_at(cell) == "":
			continue
		var crop := Farm.rule(_world.farm.crop_at(cell))
		if (crop.get("flower", false) and _world.farm.is_ripe(cell)) or (crop.get("tree", false) and _world.farm.stage(cell) >= 3):
			count += 1
	return count


## Whether bees visit this field.
func has_bees(cell: Vector2i) -> bool:
	return GameState.stalls.keys().any(func(at: Vector2i) -> bool:
		return _within(at, cell, BESIDE) and TileDefs.get_def(_tile_at(at)).get("keep", "") == "hive")


# --- Time -------------------------------------------------------------------------------------

## `delta` seconds go by for every animal, also far away. It can be a whole night.
func advance(delta: float) -> void:
	_wait += delta
	if _wait < TICK:
		return
	var left := _wait
	_wait = 0.0
	var before := {}
	for cell: Vector2i in GameState.stalls:
		before[cell] = _column(cell)
	while left > 0.0:
		_live(minf(STRIDE, left))
		left -= STRIDE
	for cell: Vector2i in GameState.stalls:
		if _column(cell) != before.get(cell, -1):
			_show(cell)


func _live(seconds: float) -> void:
	for one: Dictionary in GameState.kept:
		if not has_home(one):
			_settle(one)
		var well: bool = one["food"] > 0.0 and one["drink"] > 0.0
		_feed(one, "food", "feed", seconds)
		_feed(one, "drink", "water", seconds)
		if not has_home(one) or not (well or (one["food"] > 0.0 and one["drink"] > 0.0)):
			continue
		var kind: Dictionary = kinds()[one["kind"]]
		var house: Dictionary = GameState.stalls[one["home"]]
		house["manure"] = minf(Balance.num("keeping", "heap"), house["manure"] + seconds / Balance.num("keeping", "manure"))
		if not is_grown(one):
			one["age"] += seconds
			if is_grown(one):
				_grown(one)
			continue
		one["made"] = minf(1.0, one["made"] + seconds / float(kind["every"]))
		if one["made"] >= 1.0 and kind["at"] == "house" and house[kind["gives"]] < Balance.num("keeping", "nest"):
			house[kind["gives"]] += 1.0
			one["made"] = 0.0
	for cell: Vector2i in GameState.stalls:
		var what: String = TileDefs.get_def(_tile_at(cell)).get("keep", "")
		var it: Dictionary = GameState.stalls[cell]
		if what == "hive":
			var speed := minf(2.0, 0.5 + 0.25 * flowers_near(cell))
			it["honey"] = minf(Balance.num("keeping", "comb"), it["honey"] + seconds * speed / Balance.num("keeping", "honey"))
		elif kinds().has(what):
			_breed(cell, it, what, seconds)


## Uses up what it has eaten, and takes a new portion from a trough by its house.
func _feed(one: Dictionary, belly: String, from: String, seconds: float) -> void:
	one[belly] = maxf(0.0, one[belly] - seconds)
	if one[belly] > 0.0:
		return
	for cell: Vector2i in GameState.stalls:
		if GameState.stalls[cell][from] >= 1.0 and _within(cell, _cell_of(one), REACH):
			GameState.stalls[cell][from] -= 1.0
			one[belly] = Balance.num("keeping", "portion")
			return


## Two that have all they need, in a house with room, have a little one after a while.
func _breed(home: Vector2i, it: Dictionary, kind: String, seconds: float) -> void:
	var well := residents(home).filter(func(one: Dictionary) -> bool: return is_grown(one) and one["food"] > 0.0 and one["drink"] > 0.0)
	if well.size() < 2 or room(home) < 1:
		return
	it["young"] += seconds / float(kinds()[kind]["breeds"])
	if it["young"] < 1.0:
		return
	it["young"] = 0.0
	var one := add(kind, door(home), false, int(well.pick_random()["look"]))
	one["home"] = home
	GameState.count("young")
	_world.hud.toast("A %s was born: %s" % [String(kinds()[kind]["young"]).to_lower(), one["name"]], 3.5)


func _grown(one: Dictionary) -> void:
	for pet in _pets:
		if is_same(pet.one, one):   # it comes back with another picture
			pet.queue_free()
	_pets = _pets.filter(func(pet: Pet) -> bool: return not is_same(pet.one, one))
	_look = 0.0


# --- Pictures ---------------------------------------------------------------------------------

func pets() -> Array[Pet]:
	return _pets


func _process(delta: float) -> void:
	_look -= delta
	if _look > 0.0 and (_world.level >= 0 or _pets.is_empty()):
		return
	_look = 0.5
	var far := ViewZoom.far_distance()
	var here: Vector2 = _world.player.position
	var stay: Array[Pet] = []
	for pet in _pets:
		if _world.level >= 0 and pet.position.distance_to(here) < far + 40.0:
			stay.append(pet)
		else:
			pet.queue_free()
	_pets = stay
	if _world.level < 0:
		_drop_bees(func(_cell: Vector2i) -> bool: return true)
		return
	for one: Dictionary in GameState.kept:
		if one["at"].distance_to(here) < far and not _pets.any(func(pet: Pet) -> bool: return is_same(pet.one, one)):
			var pet := Pet.new()
			pet.setup(_world, one)
			_world.add_child(pet)
			_pets.append(pet)
	_drop_bees(func(cell: Vector2i) -> bool: return not GameState.stalls.has(cell) or _world.cell_to_world(cell).distance_to(here) > far)
	for cell: Vector2i in GameState.stalls:
		if not _bees.has(cell) and stall(cell) == "hive" and _world.cell_to_world(cell).distance_to(here) < far:
			var bees := Bees.new(_world.clock)
			bees.position = _world.cell_to_world(cell) + Vector2(0, 9)
			_world.add_child(bees)
			_bees[cell] = bees


func _drop_bees(which: Callable) -> void:
	for cell: Vector2i in _bees.keys():
		if which.call(cell):
			_bees[cell].queue_free()
			_bees.erase(cell)


## The column in keeping.png for what is on a cell now.
func column(cell: Vector2i) -> int:
	return _column(cell)


func _column(cell: Vector2i) -> int:
	if not GameState.stalls.has(cell):
		return 0
	var it: Dictionary = GameState.stalls[cell]
	match TileDefs.get_def(_tile_at(cell)).get("keep", ""):
		"trough":
			var half := Balance.num("keeping", "trough") / 2.0
			return 3 * (2 if it["feed"] >= half else int(it["feed"] >= 1.0)) + (2 if it["water"] >= half else int(it["water"] >= 1.0))
		"hive":
			return mini(2, int(it["honey"]))
		"hen", "goat":
			return int(_world.clock != null and _world.clock.is_night() and not residents(cell).is_empty())
	return 0


func show_house(home: Vector2i) -> void:
	if GameState.stalls.has(home):
		_show(home)


func _show(cell: Vector2i) -> void:
	_world.redraw(cell)


func _on_tile_changed(cell: Vector2i, old: int, new: int) -> void:
	var is_stall: bool = TileDefs.get_def(new).has("keep")
	if GameState.stalls.has(cell) and (not is_stall or old != new):
		var found := _contents(GameState.stalls[cell])
		GameState.stalls.erase(cell)
		for one in residents(cell):
			one["home"] = NO_HOME
		if not found.is_empty() and not Crafting.costless:
			_world._gathering.give(found, _world.cell_to_world(cell))
	if is_stall and not GameState.stalls.has(cell):
		GameState.stalls[cell] = _new_stall()


# --- Creative mode ----------------------------------------------------------------------------

## A little farm around you to try everything at once. False if there is no open ground for it.
func make_farm(around: Vector2i) -> bool:
	var spots := {"hen_house": Vector2i(-4, -3), "goat_shed": Vector2i(3, -3), "trough": Vector2i(0, -3), "hive": Vector2i(-2, 3)}
	for id: String in spots:
		if _world.building.why_not(id, around + spots[id]) != "":
			return false
	for id: String in spots:
		_world.building.put(id, around + spots[id])
	GameState.stalls[around + spots["trough"]]["feed"] = Balance.num("keeping", "trough")
	GameState.stalls[around + spots["trough"]]["water"] = Balance.num("keeping", "trough")
	_show(around + spots["trough"])
	for i in 3:
		add("hen", door(around + spots["hen_house"]) + Vector2(i * 12 - 12, 6), true, i)
	for i in 2:
		add("goat", door(around + spots["goat_shed"]) + Vector2(i * 20 - 10, 6), true, i)
	return true


# --- Saving -----------------------------------------------------------------------------------

## [kind, name, look, x, y, has a home, home x, home y, home level, age, food, drink, made] each.
static func to_rows(kept: Array) -> Array:
	return kept.map(func(one: Dictionary) -> Array:
		var home: Array = Levels.to_row(one["home"]) if has_home(one) else [0, 0, 0]
		return [one["kind"], one["name"], one["look"], one["at"].x, one["at"].y, int(has_home(one))] + home + [one["age"], one["food"], one["drink"], one["made"]])


## Called after the stalls are there: a home that is gone is no home.
static func from_rows(rows: Array, stalls: Dictionary) -> Array:
	var kept := []
	for row: Array in rows:
		if not kinds().has(row[0]):
			continue
		var home := Levels.from_row(row.slice(6, 9))
		kept.append({"kind": String(row[0]), "name": String(row[1]), "look": maxi(0, int(row[2])), "at": Vector2(row[3], row[4]),
			"home": home if int(row[5]) == 1 and stalls.has(home) else NO_HOME, "age": maxf(0.0, float(row[9])),
			"food": maxf(0.0, float(row[10])), "drink": maxf(0.0, float(row[11])), "made": clampf(float(row[12]), 0.0, 1.0)})
	return kept


## [x, y, level, feed, water, eggs, manure, honey, young] each.
static func stall_rows(stalls: Dictionary) -> Array:
	var rows := []
	for cell: Vector2i in stalls:
		rows.append(Levels.to_row(cell) + KEYS.map(func(key: String) -> float: return stalls[cell][key]))
	return rows


## `places` are the changed tiles of the same save: every stall in them gets an entry.
static func stalls_from(rows: Array, places: Dictionary) -> Dictionary:
	var stalls := {}
	for cell: Vector2i in places:
		if TileDefs.get_def(int(places[cell][WorldData.OBJECT])).has("keep"):
			stalls[cell] = _new_stall()
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if stalls.has(cell):
			for i in KEYS.size():
				stalls[cell][KEYS[i]] = maxf(0.0, float(row[3 + i]))
	return stalls

