class_name Machines
extends Node2D
## Machines and what carries things between them (3.2, D-153): conveyors, hoppers, auto-miner,
## sawmill, auto-furnace, harvester and the electric sprinkler. They run at the share of power
## their line gets (power.gd); conveyors and hoppers need none.
##
## What a machine makes goes to a conveyor or chest that touches it. A hopper takes things out of
## what lies behind it and hands them on. "machine" in data/tiles.json says what a tile is, "reach"
## how far it works. Numbers: "machines" in data/balance.json.
##
## GameState.belts: cell -> {"way", "id", "quality", "at" 0 to 1 along it, "from"}. They lie beside
## the map, like wires. GameState.machines: cell -> {"way", "only", "in", "out", "doing", "many",
## "work", "finds"}. All of it runs wherever you are, asleep too (advance()).

const BELT := "conveyor"
const STEP := 0.25              # seconds between two looks
const SPEED := 2.0              # tiles a second
const PUSH := 26.0              # px a second it carries you along
const ENOUGH := 8               # of each thing in a furnace
const ROOM := 6                 # things waiting to go out, then a machine stops
const TILE := 16
const FRAMES := 4
const SIDES: Array[String] = ["north", "east", "south", "west"]
const NONE := Vector2i.MAX

static var _heats: Array[Dictionary] = []

var _world: Node2D
var _wait := 0.0
var _clock := 0.0
var _done := {}                 # belts that moved in this step
var _ahead := {}                # conveyor -> what it leads to, found again after a change
var _ahead_for := []
var _working := {}              # machines that do something now
var _seen: Array[Vector2i] = []
var _drawn_for := []
var _changes := 0
var _sheet: Texture2D


func _init(world: Node2D) -> void:
	_world = world
	z_index = -1
	_sheet = load("res://assets/art/conveyor.png")
	_world.tile_changed.connect(_on_tile_changed)


## After power.start(): conveyors lie over wires.
func start() -> void:
	_world.add_child(self)


# --- What there is ----------------------------------------------------------------------------

func _def(cell: Vector2i) -> Dictionary:
	if not GameState.places.has(cell):
		return {}
	var tile := int(GameState.places[cell][WorldData.OBJECT])
	return TileDefs.get_def(tile) if tile != WorldData.NOTHING else {}


## "miner", "saw", "furnace", "harvest", "sprinkle", "hopper" or "".
func kind(cell: Vector2i) -> String:
	return _def(cell).get("machine", "") if GameState.machines.has(cell) else ""


func is_store(cell: Vector2i) -> bool:
	return _def(cell).has("holds") and not _world.landmarks.homes.is_theirs(cell)


## Something a conveyor can lead to or away from.
func is_node(cell: Vector2i) -> bool:
	return GameState.belts.has(cell) or GameState.machines.has(cell) or is_store(cell) or _world.power.device(cell).get("from", "") == "fuel"


## Something changed on this cell: the conveyors round it look again where they lead to.
func note_change(cell: Vector2i) -> void:
	var levels := [Levels.of(cell)] if Levels.is_cave(cell) else range(Levels.HIGHEST + 1)
	for level: int in levels:
		var there := Levels.on(cell, level)
		_ahead.erase(there)
		for step: Vector2i in _world.DIRS4:
			_ahead.erase(there + step)


func is_working(cell: Vector2i) -> bool:
	return _working.has(cell)


## The cell on that side, as you would walk there, if there is something to hand things to.
func _beside(cell: Vector2i, way: int) -> Vector2i:
	var next: Vector2i = _world.power.next_to(cell, _world.DIRS4[way], is_node)
	return next if next != NONE and (not GameState.belts.has(next) or _world.heights.joined(cell, next)) else NONE


## What a furnace can make: {"in": ingredient -> [amount, what will do], "recipe"}.
static func heats() -> Array[Dictionary]:
	if _heats.is_empty():
		for recipe in Crafting.recipes():
			if recipe.get("near", "") == "furnace" and recipe["tab"] != "Tools":
				var needs := {}
				for id: String in recipe["inputs"]:
					needs[id] = [int(recipe["inputs"][id]), Crafting.takes(recipe, id)]
				_heats.append({"in": needs, "recipe": recipe})
	return _heats


static func melts(id: String) -> bool:
	return heats().any(func(heat: Dictionary) -> bool: return heat["in"].values().any(func(need: Array) -> bool: return id in need[1]))


# --- Conveyors: putting down --------------------------------------------------------------------

## "" if a conveyor can lie there (building.gd).
func line_problem(cell: Vector2i) -> String:
	if _world.storeys.is_gap(cell):
		return "There is no floor here. Lay one first"
	cell = _world.heights.real(cell)
	if GameState.belts.has(cell):
		return "That is there already"
	if _world.landmarks.homes.is_theirs(cell):
		return Homes.THEIRS
	var tile: int = _world.get_tile(cell)
	var def := TileDefs.get_def(tile)
	if tile == _world.T.WATER:
		return "Not on water. A dock or a bridge carries it across"
	if def.has("chasm"):
		return "Nothing holds here. A bridge gets you across"
	if def.has("dig"):
		return "Fill the hole first"
	if def.get("rock", false) or def.has("harvest"):
		return "Clear the way first"
	if _world.heights.is_slope(cell) or _world.heights.is_cliff(cell):
		return "Not on a slope or an edge"
	if _world.farm.crop_at(cell) != "":
		return "Something grows here"
	return "" if def["walkable"] and not def.has("climb") and not (def.get("built", false) and WorldData.slot_of(tile) == WorldData.OBJECT) else "Something is in the way"


## Which way it runs on a cell: along the drag, else on from the conveyor that leads here, else
## the way you look.
func way_on(cell: Vector2i) -> int:
	var path: Array = _world.building.drag.path
	var i := path.find(cell)
	if i >= 0 and path.size() > 1:
		return _way(path[i + 1] - cell if i + 1 < path.size() else cell - path[i - 1])
	for way in 4:
		var behind := _beside(cell, (way + 2) % 4)
		if behind != NONE and GameState.belts.has(behind) and GameState.belts[behind]["way"] == way:
			return way
	return _way(_world.player.facing)


func _way(step: Vector2i) -> int:
	return maxi(0, _world.DIRS4.find(step))


func lay(cell: Vector2i) -> Dictionary:
	var way := way_on(cell)
	cell = _world.heights.real(cell)
	var paid: Dictionary = _world.building.hammer.pay(BELT)
	GameState.belts[cell] = {"way": way, "id": "", "quality": 0, "at": 0.0, "from": way}
	_changes += 1
	return {"id": BELT, "cell": cell, "old": "", "wired": true, "paid": paid}


## A drag over conveyors that lie there already turns them along, all but the last: that is where
## the new ones lead to. Returns what Ctrl+Z needs.
func redirect(path: Array) -> Array:
	var out := []
	for i in path.size() - 1:
		var cell: Vector2i = _world.heights.real(path[i])
		var way := _way(path[i + 1] - path[i])
		if GameState.belts.has(cell) and GameState.belts[cell]["way"] != way:
			out.append({"id": BELT, "cell": cell, "old": "", "wired": true, "was": GameState.belts[cell]["way"]})
			GameState.belts[cell]["way"] = way
			_changes += 1
	return out


func undo(step: Dictionary) -> bool:
	var cell: Vector2i = step["cell"]
	if not GameState.belts.has(cell):
		return false
	if step.has("was"):
		GameState.belts[cell]["way"] = step["was"]
	else:
		_drop_load(cell)
		GameState.belts.erase(cell)
		_world.building.keep(step["paid"], cell)
	_changes += 1
	return true


func take_up(cell: Vector2i) -> void:
	if GameState.belts.has(cell):
		_drop_load(cell)
		GameState.belts.erase(cell)
		_changes += 1
		if not Crafting.costless:
			_world.building.keep({BELT: 1}, cell)


func _drop_load(cell: Vector2i) -> void:
	if GameState.belts[cell]["id"] != "":
		_world.building.keep({GameState.belts[cell]["id"]: 1}, cell)
		GameState.belts[cell]["id"] = ""


## A swing with a conveyor or the hammer in your hand takes one up. False if there is none.
func strike(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	if not GameState.belts.has(cell):
		return false
	take_up(cell)
	_world.effects.puff(cell)
	_world.audio.play("click")
	return true


## One conveyor, with the place key or a plain click.
func place(cell: Vector2i) -> bool:
	_world.building.drag.path = []
	var why := line_problem(cell)
	if why == "" and _world.building.hammer.stock(BELT) <= 0:
		why = _world.building.hammer.short_of(BELT)
	if why != "":
		_world.hud.toast(why, 1.6)
		return false
	_world.building.drag.note([lay(cell)])
	_world.audio.play("click")
	return true


func _on_tile_changed(cell: Vector2i, old: int, new: int) -> void:
	note_change(cell)
	var what: String = TileDefs.get_def(new).get("machine", "")
	if what == "":
		if GameState.machines.has(cell):
			_empty(cell, TileDefs.get_def(old).get("machine", "") == "lift")
			GameState.machines.erase(cell)
			_working.erase(cell)
	elif not GameState.machines.has(cell) or (old != new and what != "lift"):   # a lift that goes deeper keeps its load
		GameState.machines[cell] = fresh()
		if what == "hopper":   # it was drawn a moment ago, before this was known
			GameState.machines[cell]["way"] = _hopper_way(cell)
			_world.redraw(cell)
	if GameState.belts.has(cell):
		var why := TileDefs.get_def(new)
		if new == _world.T.WATER or why.has("chasm") or why.has("dig") or not why["walkable"] or _world.storeys.is_gap(cell):
			take_up(cell)
	for other: Vector2i in GameState.machines:   # ore was mined, a tree grew back
		var away := (other - cell).abs()
		if maxi(away.x, away.y) <= 4 and kind(other) in ["miner", "saw"]:
			look_round(other)


static func fresh() -> Dictionary:
	return {"way": 0, "only": "", "in": {}, "out": [], "doing": "", "many": 0, "work": 0.0, "finds": {}}


## A new hopper takes out of the chest or machine beside it, else it hands on the way you look.
func _hopper_way(cell: Vector2i) -> int:
	for way in 4:
		var behind := _beside(cell, (way + 2) % 4)
		if behind != NONE and not GameState.belts.has(behind) and kind(behind) != "hopper":
			return way
	return _way(_world.player.facing) if _world.player != null else 1


## What is in a machine comes back to you.
func _empty(cell: Vector2i, lift: bool = false) -> bool:
	var things := {}
	var mine: Dictionary = GameState.machines[cell]
	for row: Array in mine["out"]:
		things[row[0]] = int(things.get(row[0], 0)) + 1
	for id: String in mine["in"]:
		things[id] = int(things.get(id, 0)) + int(mine["in"][id])
	if lift and mine["doing"] != "":
		things[mine["doing"]] = int(things.get(mine["doing"], 0)) + 1
	mine["out"] = []
	mine["in"] = {}
	if not things.is_empty():
		_world.building.keep(things, cell)
	return not things.is_empty()


# --- Time ---------------------------------------------------------------------------------------

func advance(delta: float) -> void:
	_wait += delta
	while _wait >= STEP:
		_wait -= STEP
		_step()


func _step() -> void:
	_clock += STEP
	if not GameState.belts.is_empty():
		_done.clear()
		var now := [_changes, GameState.belts.size(), GameState.machines.size()]
		if now != _ahead_for:
			_ahead_for = now
			_ahead.clear()
		_take_loose()
		for cell: Vector2i in GameState.belts:
			_move(cell)
	for cell: Vector2i in GameState.machines:
		var busy := _run(cell)
		if busy != _working.has(cell):
			if busy:
				_working[cell] = true
			else:
				_working.erase(cell)
			if kind(cell) != "lift":
				_world.redraw(cell)


## The one in front goes first, so a full line moves as one.
func _move(cell: Vector2i) -> void:
	if _done.has(cell):
		return
	_done[cell] = true
	var belt: Dictionary = GameState.belts[cell]
	if belt["id"] == "":
		return
	if not _ahead.has(cell):
		_ahead[cell] = _beside(cell, belt["way"])
	var next: Vector2i = _ahead[cell]
	if next != NONE and GameState.belts.has(next):
		_move(next)
	belt["at"] = minf(1.0, belt["at"] + STEP * SPEED)
	if belt["at"] >= 1.0 and next != NONE and hand_to(next, belt["id"], belt["quality"], belt["way"]):
		belt["id"] = ""


## One thing goes into a conveyor, chest or machine. `way`: where it is heading. False if it is full.
func hand_to(cell: Vector2i, id: String, quality: int, way: int) -> bool:
	if GameState.belts.has(cell):
		var belt: Dictionary = GameState.belts[cell]
		if belt["id"] != "" or belt["way"] == (way + 2) % 4:
			return false
		belt["id"] = id
		belt["quality"] = quality
		belt["at"] = 0.0
		belt["from"] = way
		_done[cell] = true
		return true
	if GameState.machines.has(cell):
		return _accept(cell, id, quality)
	if is_store(cell):
		if not _may_hold(cell, id):
			return false
		var slots: Array = GameState.storage.get(cell, ChestSlots.empty())
		if ChestSlots.add(slots, id, 1, quality) == 0:
			return false
		GameState.storage[cell] = slots
		_world.settlers._changed(cell)
		_world.carts.touched(cell)
		return true
	return Power.fuel_of(id) > 0.0 and _world.power.feed(cell, id)


## A chest that is only for some things takes only those.
func _may_hold(cell: Vector2i, id: String) -> bool:
	return StoreRules.rule(cell) in [StoreRules.ANY, StoreRules.MINE, StoreRules.kind_of(id)]


func _accept(cell: Vector2i, id: String, quality: int) -> bool:
	var mine: Dictionary = GameState.machines[cell]
	match kind(cell):
		"furnace":
			if melts(id) and int(mine["in"].get(id, 0)) < ENOUGH:
				mine["in"][id] = int(mine["in"].get(id, 0)) + 1
				return true
			if mine["out"].size() >= ROOM:   # what it can't use goes on with the rest
				return false
		"lift":
			if mine["doing"] != "":
				return false
			mine["doing"] = id
			mine["many"] = quality
			mine["work"] = 0.0
			return true
		"hopper":
			if not mine["out"].is_empty() or (mine["only"] != "" and mine["only"] != id):
				return false
		_:
			return false
	mine["out"].append([id, quality])
	return true


## What lies on a conveyor rides along.
func _take_loose() -> void:
	for drop: Drops.Drop in _world.drops.all():
		if drop.landed() and drop.wait <= 0.0:
			var cell: Vector2i = _world.cell_on(drop.position, drop.level)
			if GameState.belts.has(cell) and hand_to(cell, drop.id, drop.quality, GameState.belts[cell]["way"]):
				_use_up(drop)


func _use_up(drop: Drops.Drop) -> void:
	drop.amount -= 1
	if drop.amount <= 0:
		drop.queue_free()


## One step of a machine. Does it do something?
func _run(cell: Vector2i) -> bool:
	var mine: Dictionary = GameState.machines[cell]
	var what := kind(cell)
	if what == "hopper":
		_hop(cell, mine)
		return false
	if not mine["out"].is_empty():
		_put_out(cell, mine)
	var share: float = _world.power.share(cell)
	if what == "sprinkle":
		var on := int(share > 0.25)
		if GameState.sprinklers.get(cell, 0) != on:
			GameState.sprinklers[cell] = on
			_world.redraw(cell)
		return false
	if not has_work(cell) or share <= Power.GLIMMER:
		return false
	mine["work"] += STEP * share * _pace(mine, what)
	if mine["work"] < Balance.num("machines", what):
		return true
	mine["work"] = 0.0
	match what:
		"lift": _send(cell, mine)
		"miner", "saw": _find(cell, mine)
		"furnace": _finish(mine)
		"harvest": _harvest(cell, mine)
	return true


## Is there something to do? Only then does it take power. A furnace starts here.
func has_work(cell: Vector2i) -> bool:
	var mine: Dictionary = GameState.machines[cell]
	if kind(cell) == "lift":
		return mine["doing"] != "" and _has_room(_world.lifts.far_end(cell))
	if mine["out"].size() >= ROOM:
		return false
	match kind(cell):
		"miner", "saw": return not mine["finds"].is_empty()
		"furnace": return mine["doing"] != "" or _begin(mine)
		"harvest": return _ripe(cell) != NONE
		"sprinkle": return true
	return false


func _has_room(cell: Vector2i) -> bool:
	return GameState.machines.has(cell) and GameState.machines[cell]["out"].size() < ROOM


## What was put into a lift comes out at the other end of its shaft.
func _send(cell: Vector2i, mine: Dictionary) -> void:
	GameState.machines[_world.lifts.far_end(cell)]["out"].append([mine["doing"], int(mine["many"])])
	mine["doing"] = ""


## More ore or trees around: faster, up to full speed.
func _pace(mine: Dictionary, what: String) -> float:
	if not what in ["miner", "saw"]:
		return 1.0
	var many := 0
	for id: String in mine["finds"]:
		many += int(mine["finds"][id])
	return minf(1.0, many / Balance.num("machines", "full"))


## Ore and trees in reach are worked, never used up: {item: how many of them}.
func look_round(cell: Vector2i) -> void:
	if not _world._grid.has(cell):
		return   # far away: what it found before still counts
	var what := kind(cell)
	var finds := {}
	for near in around(cell):
		var rule := TileDefs.harvest(_world.get_tile(near))
		if rule.is_empty() or rule.get("sound", "") != ("mine" if what == "miner" else "chop"):
			continue
		var id: String = rule["drops"][0]["item"] if what == "miner" else _world._gathering.kind_at(near, rule)
		if id != "" and id != "stone" and not id.ends_with("_rough"):   # gems are for your own hands
			finds[id] = int(finds.get(id, 0)) + 1
	GameState.machines[cell]["finds"] = finds


func around(cell: Vector2i) -> Array[Vector2i]:
	var reach := int(_def(cell).get("reach", 0))
	var out: Array[Vector2i] = []
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			out.append(cell + Vector2i(x, y))
	return out


func _find(cell: Vector2i, mine: Dictionary) -> void:
	var bag := []
	for id: String in mine["finds"]:
		for i in int(mine["finds"][id]):
			bag.append(id)
	mine["out"].append([bag.pick_random(), 0])
	if _world.sees(cell) and _world._chunks.is_drawn(cell):   # the one it came from shakes
		var sound := "mine" if kind(cell) == "miner" else "chop"
		var from := around(cell).filter(func(near: Vector2i) -> bool: return TileDefs.harvest(_world.get_tile(near)).get("sound", "") == sound)
		if not from.is_empty():
			_world.effects.shake(from.pick_random(), 1.0)


## Takes what goes in for the first thing it has everything for.
func _begin(mine: Dictionary) -> bool:
	for heat in heats():
		var using := {}
		for id: String in heat["in"]:
			for each: String in heat["in"][id][1]:
				if int(mine["in"].get(each, 0)) - int(using.get(each, 0)) >= heat["in"][id][0]:
					using[each] = int(using.get(each, 0)) + heat["in"][id][0]
					break
		if using.size() < heat["in"].size():
			continue
		var made := Crafting.made_from(heat["recipe"], using.keys()[0])
		mine["doing"] = made if made != "" else heat["recipe"]["output"].keys()[0]
		mine["many"] = int(heat["recipe"]["output"].values()[0])
		mine["work"] = 0.0
		for id: String in using:
			mine["in"][id] -= using[id]
			if mine["in"][id] <= 0:
				mine["in"].erase(id)
		return true
	return false


func _finish(mine: Dictionary) -> void:
	for i in int(mine["many"]):
		mine["out"].append([mine["doing"], 0])
	mine["doing"] = ""


func _ripe(cell: Vector2i) -> Vector2i:
	for near in around(cell):
		if GameState.farm.has(near) and _world.farm.is_ripe(near):
			return near
	return NONE


## Reaps one field and sows it again with a seed of its own.
func _harvest(cell: Vector2i, mine: Dictionary) -> void:
	var field := _ripe(cell)
	if field == NONE:
		return
	var crop: String = _world.farm.crop_at(field)
	_world.farm.reap(field)
	var again: bool = _world.farm.crop_at(field) == ""
	for row: Dictionary in Farm.rule(crop)["gives"]:
		if randf() < float(row.get("chance", 1.0)):
			var many := randi_range(int(row["min"]), int(row["max"]))
			if again and many > 0 and row["item"] == Farm.rule(crop)["seed"]:
				many -= 1
				again = false
				_world.farm.sow(crop, field)
			for i in many:
				mine["out"].append([row["item"], 0])
	if _world.sees(field) and _world._chunks.is_drawn(field):
		_world.effects.puff(field)


## The first thing that waits goes to a conveyor that leads away, else to a chest.
func _put_out(cell: Vector2i, mine: Dictionary) -> void:
	for belts: bool in [true, false]:
		for way in 4:
			var next := _beside(cell, way)
			if next != NONE and GameState.belts.has(next) == belts and (belts or is_store(next) or (kind(next) == "lift" and kind(cell) != "lift")) \
					and hand_to(next, mine["out"][0][0], mine["out"][0][1], way):
				mine["out"].pop_front()
				return


## Once a second: hands on what it has, then takes something new.
func _hop(cell: Vector2i, mine: Dictionary) -> void:
	mine["work"] += STEP
	var ahead := _beside(cell, mine["way"])
	if mine["work"] < Balance.num("machines", "hopper"):
		return
	if not mine["out"].is_empty():
		if ahead == NONE or not hand_to(ahead, mine["out"][0][0], mine["out"][0][1], mine["way"]):
			return
		mine["out"].pop_front()
		mine["work"] = 0.0
	if mine["out"].is_empty():
		var got := _pull(cell, mine, ahead)
		if not got.is_empty():
			mine["out"].append(got)


## Something from behind: out of a chest, a machine or off the ground. [] if there is nothing.
func _pull(cell: Vector2i, mine: Dictionary, ahead: Vector2i) -> Array:
	var back: int = (mine["way"] + 2) % 4
	var behind := _beside(cell, back)
	var wanted := func(id: String) -> bool:
		return (mine["only"] == "" or mine["only"] == id) and _has_use(ahead, id)
	if behind != NONE and GameState.machines.has(behind):
		var out: Array = GameState.machines[behind]["out"]
		return out.pop_front() if not out.is_empty() and wanted.call(out[0][0]) else []
	if behind != NONE and is_store(behind):
		for slot: Variant in GameState.storage.get(behind, []):
			if slot != null and wanted.call(slot[0]):
				var id: String = slot[0]
				_world.carts.touched(behind)
				return [id, _world.settlers.take_from(behind, id, 1)[1]]
		return []
	var spot: Vector2i = cell + _world.DIRS4[back]
	for drop: Drops.Drop in _world.drops.all():
		if drop.landed() and drop.wait <= 0.0 and _world.cell_on(drop.position, drop.level) == spot and wanted.call(drop.id):
			_use_up(drop)
			return [drop.id, drop.quality]
	return []


## A hopper that leads straight into a furnace or burner brings only what that can use now.
func _has_use(ahead: Vector2i, id: String) -> bool:
	if ahead == NONE or GameState.belts.has(ahead):
		return true
	if kind(ahead) == "furnace":
		return melts(id) and int(GameState.machines[ahead]["in"].get(id, 0)) < ENOUGH
	if is_store(ahead):
		return _may_hold(ahead, id)
	if kind(ahead) == "lift":
		return GameState.machines[ahead]["doing"] == ""
	return kind(ahead) == "hopper" or Power.fuel_of(id) > 0.0


# --- Your hands -------------------------------------------------------------------------------

## Right click or the use key. False if there is nothing of ours here.
func use(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	var held: String = _world.inventory.held()
	if _world.player.boating:
		return false
	if GameState.belts.has(cell):
		if held == BELT:
			turn(cell)
			return true
		if GameState.belts[cell]["id"] == "" or Aim.takes_tile(held):
			return false
		_drop_load(cell)
		_world.audio.play("click")
		return true
	if not GameState.machines.has(cell) or kind(cell) == "lift":   # you ride that one (lifts.gd)
		return false
	_world.effects.pop(_world._chunks.objects.get(cell))
	var mine: Dictionary = GameState.machines[cell]
	if kind(cell) == "hopper" and held != "" and held != BELT and held != Hammer.ITEM:
		mine["only"] = "" if mine["only"] == held else held
		_world.audio.play("click")
	elif kind(cell) == "furnace" and melts(held) and int(mine["in"].get(held, 0)) < ENOUGH:
		var many := ENOUGH - int(mine["in"].get(held, 0))
		if not Crafting.costless:
			many = mini(many, _world.inventory.count(held))
			_world.inventory.remove(held, many)
		mine["in"][held] = int(mine["in"].get(held, 0)) + many
		_world.audio.play("chop")
	elif not mine["out"].is_empty():
		var things := {}
		for row: Array in mine["out"]:
			things[row[0]] = int(things.get(row[0], 0)) + 1
		mine["out"] = []
		_world.building.keep(things, cell)
		_world.audio.play("click")
	_world.hud.toast(status(cell), 3.5)
	return true


## R: a conveyor or hopper faces the next side. False if there is none.
func turn(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	var what: Dictionary = GameState.belts.get(cell, GameState.machines[cell] if kind(cell) == "hopper" else {})
	if what.is_empty():
		return false
	what["way"] = (what["way"] + 1) % 4
	_changes += 1
	_world.audio.play("click")
	if kind(cell) == "hopper":
		_world.redraw(cell)
		_world.hud.toast(status(cell), 2.0)
	return true


static func _list(things: Dictionary) -> String:
	return ", ".join(things.keys().map(func(id: String) -> String: return "%d %s" % [things[id], ItemDefs.display_name(id).to_lower()]))


func status(cell: Vector2i) -> String:
	var mine: Dictionary = GameState.machines[cell]
	var what := kind(cell)
	if what == "hopper":
		return "Takes from the %s, gives to the %s. %s" % [SIDES[(mine["way"] + 2) % 4], SIDES[mine["way"]],
			"Only %s" % ItemDefs.display_name(mine["only"]).to_lower() if mine["only"] != "" else "Right click with something to let only that through"]
	var start := ""
	match what:
		"miner": start = "Digs %s. " % " and ".join(mine["finds"].keys().map(func(id: String) -> String: return ItemDefs.display_name(id).to_lower())) if not mine["finds"].is_empty() else "No ore or coal within %d tiles. " % int(_def(cell)["reach"])
		"saw": start = "Saws logs from %d trees. " % mine["finds"].values().reduce(func(a: int, b: int) -> int: return a + int(b), 0) if not mine["finds"].is_empty() else "No trees within %d tiles. " % int(_def(cell)["reach"])
		"furnace": start = "Makes %s. " % ItemDefs.display_name(mine["doing"]).to_lower() if mine["doing"] != "" else "Has %s. " % _list(mine["in"]) if not mine["in"].is_empty() else "Bring it ore and wood, by hand or conveyor. "
		"harvest": start = "Reaps and sows within %d tiles. " % int(_def(cell)["reach"])
		"sprinkle": start = "Waters within %d tiles. " % int(_def(cell)["reach"])
	if mine["out"].size() >= ROOM:
		return start + "Full! Put a chest or a conveyor beside it"
	if _world.power.share(cell) <= Power.GLIMMER:
		return start + "No power"
	return start + "Runs at %d%%" % roundi(100.0 * _world.power.share(cell))


## What carries you along, in px a second.
func push(at: Vector2) -> Vector2:
	if GameState.belts.is_empty():
		return Vector2.ZERO
	var cell: Vector2i = _world.heights.real(_world.world_to_cell(at))
	return Vector2(_world.DIRS4[GameState.belts[cell]["way"]]) * PUSH if GameState.belts.has(cell) else Vector2.ZERO


# --- Pictures ---------------------------------------------------------------------------------

## Which picture of a machine to show (chunk_renderer.gd).
func column(cell: Vector2i) -> int:
	match kind(cell):
		"hopper": return GameState.machines[cell]["way"]
		"lift": return 0
	return int(is_working(cell))


func _process(_delta: float) -> void:
	var now := [_world._chunks._center, _world.level, _world.in_hill(), _world.building.changes, GameState.belts.size(), _changes]
	if now != _drawn_for:
		_drawn_for = now
		_seen.assign(GameState.belts.keys().filter(func(cell: Vector2i) -> bool:
			return _world._chunks.is_drawn(Levels.on(cell, mini(Levels.of(cell), 0))) and _world.sees(cell)))
		_seen.sort()
		queue_redraw()
	elif not _seen.is_empty():
		queue_redraw()


## Only one that comes from the side and none from behind: it goes round the corner.
func _bend(cell: Vector2i, way: int, path: Array = []) -> int:
	var sides: Array[int] = []
	for from in 4:
		if from == way:
			continue
		var next := _beside(cell, from)
		var i := path.find(cell)
		if (next != NONE and GameState.belts.has(next) and GameState.belts[next]["way"] == (from + 2) % 4) or (i > 0 and path[i - 1] - cell == _world.DIRS4[from]):
			sides.append(from)
	return 0 if sides.size() != 1 or sides[0] == (way + 2) % 4 else 1 if sides[0] == (way + 3) % 4 else 2


## Where the picture of a conveyor is: {"texture", "region", "area" in the world}.
func line_picture(cell: Vector2i, _live: bool, also: Dictionary = {}) -> Dictionary:
	var laid: bool = GameState.belts.has(cell) and also.is_empty()
	var path: Array = [] if laid else _world.building.drag.path if _world.building.drag.is_active() else []
	var way: int = GameState.belts[cell]["way"] if laid else way_on(cell)
	var lift: float = _world.storeys.look(cell).y if _world.storeys.has(cell) else 0.0
	var frame := int((_clock + _wait) * SPEED * FRAMES) % FRAMES
	return {"texture": _sheet, "region": Rect2((_bend(cell, way, path) * FRAMES + frame) * TILE, way * TILE, TILE, TILE),
		"area": Rect2(_world.cell_to_world(cell) - Vector2(8, 8 + lift), Vector2(TILE, TILE))}


func _draw() -> void:
	for cell in _seen:
		var look := line_picture(cell, true)
		draw_texture_rect_region(look["texture"], look["area"], look["region"])
	for cell in _seen:
		var belt: Dictionary = GameState.belts[cell]
		if belt["id"] == "":
			continue
		var at := minf(1.0, belt["at"] + _wait * SPEED)
		var middle: Vector2 = _world.cell_to_world(cell) - Vector2(0, _world.storeys.look(cell).y if _world.storeys.has(cell) else 0.0)
		var way: int = belt["from"] if at < 0.5 else belt["way"]   # in from one side, out at the other
		var spot := (middle + Vector2(_world.DIRS4[way]) * (at - 0.5) * TILE).round()
		draw_rect(Rect2(spot + Vector2(-5, 4), Vector2(10, 2)), Color(0, 0, 0, 0.3))
		draw_texture(Icons.texture(belt["id"]), spot - Vector2(8, 11))


# --- Creative mode ----------------------------------------------------------------------------

## A whole line beside you: ore and trees, miner and sawmill, conveyors into a furnace, a chest,
## and a field with harvester and sprinkler. False if there is no open ground for it.
func make_line(around_you: Vector2i) -> bool:
	var at := func(x: int, y: int) -> Vector2i: return around_you + Vector2i(x, y)
	for x in range(-7, 7):
		for y in range(-5, 7):
			if Vector2i(x, y) != Vector2i.ZERO and (_world.building.why_not("furnace", at.call(x, y)) != "" or _world.power.is_node(at.call(x, y)) or GameState.belts.has(at.call(x, y))):
				return false
	var put := func(id: String, x: int, y: int) -> void: _world.building.put(id, at.call(x, y))
	for x in [-6, -5, -4]:
		_world.set_tile(at.call(x, -4), TileDefs.id_of("ORE"))
		_world.set_tile(at.call(-7, x + 6), _world.T.FOREST)
	put.call("auto_miner", -5, -3)
	put.call("sawmill", -5, 2)
	put.call("auto_furnace", 1, -1)
	put.call("storage", 4, -1)
	put.call("windmill", 4, -4)
	put.call("burner", 1, -3)
	for row: Array in [[-4, -3, 1], [-3, -3, 1], [-2, -3, 1], [-1, -3, 2], [-1, -2, 2], [-1, -1, 1], [0, -1, 1], [-4, 2, 1], [-3, 2, 1], [-2, 2, 1],
			[-1, 2, 0], [-1, 1, 0], [-1, 0, 0], [2, -1, 1], [3, -1, 1]]:
		GameState.belts[at.call(row[0], row[1])] = {"way": row[2], "id": "", "quality": 0, "at": 0.0, "from": row[2]}
	for spot: Array in [[-5, -2], [-5, -1], [-5, 0], [-5, 1], [-4, -2], [-3, -2], [-2, -2], [-1, -2], [0, -2], [1, -2], [2, -2], [3, -2], [4, -2], [4, -3],
			[1, 0], [1, 1], [1, 2], [1, 3], [1, 4], [2, 4], [4, 4]]:
		GameState.wires[at.call(spot[0], spot[1])] = true
	_world.power._dirty = true
	for x in range(2, 7):
		for y in range(3, 6):
			if not Vector2i(x, y) in [Vector2i(3, 4), Vector2i(5, 4), Vector2i(3, 5)]:
				_world.field_things._plant(at.call(x, y), ["wheat", "carrot", "tomato"][y - 3])
	put.call("harvester", 3, 4)
	put.call("electric_sprinkler", 5, 4)
	put.call("storage", 3, 5)
	_changes += 1
	_world.power.fill_all()
	return true


# --- Saving -----------------------------------------------------------------------------------

## [x, y, level, way, item, quality, how far along, where from] each.
static func belt_rows(belts: Dictionary) -> Array:
	return belts.keys().map(func(cell: Vector2i) -> Array:
		var belt: Dictionary = belts[cell]
		return Levels.to_row(cell) + [belt["way"], belt["id"], belt["quality"], belt["at"], belt["from"]])


static func belts_from(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var id: String = row[4] if ItemDefs.has_item(row[4]) else ""
		out[Levels.from_row(row)] = {"way": posmod(int(row[3]), 4), "id": id, "quality": Gear.checked(int(row[5])),
			"at": clampf(float(row[6]), 0.0, 1.0), "from": posmod(int(row[7]), 4)}
	return out


## [x, y, level, all about it] each.
static func to_rows(machines: Dictionary) -> Array:
	return machines.keys().map(func(cell: Vector2i) -> Array: return Levels.to_row(cell) + [machines[cell].duplicate(true)])


## `places` are the changed tiles of the same save.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if not places.has(cell) or int(places[cell][WorldData.OBJECT]) == WorldData.NOTHING or not TileDefs.get_def(int(places[cell][WorldData.OBJECT])).has("machine"):
			continue
		var was: Dictionary = row[3]
		var mine := fresh()
		mine["way"] = posmod(int(_number(was.get("way"))), 4)
		mine["work"] = clampf(_number(was.get("work")), 0.0, 1000.0)
		mine["many"] = clampi(int(_number(was.get("many"))), 0, 20)
		for key: String in ["only", "doing"]:
			if typeof(was.get(key)) == TYPE_STRING and ItemDefs.has_item(was[key]):
				mine[key] = was[key]
		for key: String in ["in", "finds"]:
			if typeof(was.get(key)) == TYPE_DICTIONARY:
				for id: Variant in was[key]:
					if typeof(id) == TYPE_STRING and ItemDefs.has_item(id) and _number(was[key][id]) >= 1.0:
						mine[key][id] = mini(100, int(_number(was[key][id])))
		if typeof(was.get("out")) == TYPE_ARRAY:
			for thing: Variant in was["out"].slice(0, 40):
				if typeof(thing) == TYPE_ARRAY and thing.size() == 2 and typeof(thing[0]) == TYPE_STRING and ItemDefs.has_item(thing[0]):
					mine["out"].append([thing[0], clampi(int(_number(thing[1])), 0, 2)])
		out[cell] = mine
	for cell: Vector2i in places:   # lifts of an older save
		if not out.has(cell) and int(places[cell][WorldData.OBJECT]) != WorldData.NOTHING and TileDefs.get_def(int(places[cell][WorldData.OBJECT])).get("machine", "") == "lift":
			out[cell] = fresh()
	return out


static func _number(value: Variant) -> float:
	return float(value) if typeof(value) in [TYPE_FLOAT, TYPE_INT] else 0.0
