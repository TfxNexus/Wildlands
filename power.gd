class_name Power
extends Node2D
## Power (3.2, D-152): water wheels, windmills, solar panels and burners make it, wires carry it,
## batteries keep it, and lamps, machines, doors, lifts, rails and traps (D-154) use it. What touches, by wires or side by side,
## is one line: everything on it shares. Too little power makes lamps dimmer and machines slower.
##
## "power" in data/tiles.json says what a tile does: {"from": "water", "wind", "sun" or "fuel",
## "makes"}, {"needs"}, {"holds"} or {"switch"}; also "door", "lift", "rail" (a cover), "plate". Numbers: "power" in data/balance.json.
##
## GameState.wires: cell -> true. Wires lie beside the map, like roofs, so they run under walls too.
## GameState.power: cell -> {"on", "fuel", "charge", "makes"}. Time passes for all of them wherever
## you are, asleep too (advance()).

const WIRE := "wire"
const TICK := 0.5              # seconds between two looks
const NONE := Vector2i.MAX
const TILE := 16
const LEVELS := 4              # pictures of a battery that fills up
const GLIMMER := 0.05          # less than this share and a lamp stays dark
const DUSK := 0.3              # how dark the sky is when lamps come on by themselves
const MOST_AT_ONCE := 5        # pieces of fuel in one go
const ALIVE := Color("8ef07a")
const DEAD := Color("ff5466")
const ENOUGH := 0.25           # of its power, and a door, rail or trap works
const PLATE_LOOK := 0.1        # seconds between two looks at who stands on a plate
const PLATE_HOLD := 3.0        # seconds a plate stays down after you left it

## One line: all that is joined.
class Net:
	var cells: Array[Vector2i] = []
	var devices: Array[Vector2i] = []
	var made := 0.0            # what wheels, mills and panels give now
	var asked := 0.0
	var given := 0.0           # from everything, batteries and burners too
	var share := 1.0           # of what was asked for
	var live := false

var nets: Array[Net] = []

var _world: Node2D
var _net_of := {}              # cell -> Net
var _dirty := true
var _wait := 0.0
var _lit := {}                 # lamps that shine: cell -> how bright
var _burning := {}             # burners with a fire in them
var _level_of := {}            # batteries -> the picture shown
var _over := Node2D.new()      # the wires over everything, while you lay them
var _sheet: Texture2D
var _drawn_for := []
var _plates := {}              # pressure plate -> seconds until it comes up again
var _plate_wait := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = -1
	_sheet = load("res://assets/art/wires.png")
	_over.z_index = 9
	_over.draw.connect(_draw_over)
	_world.tile_changed.connect(_on_tile_changed)


## Call once the floors of houses are there: wires lie on them.
func start() -> void:
	_world.add_child(self)
	_world.add_child(_over)


# --- What there is ----------------------------------------------------------------------------

static func def_of(tile: int) -> Dictionary:
	return TileDefs.get_def(tile).get("power", {})


## What a cell does for power, {} if nothing. Also where the map isn't loaded.
func device(cell: Vector2i) -> Dictionary:
	return def_in(GameState.places[cell]) if GameState.power.has(cell) and GameState.places.has(cell) else {}


## The same for a place [ground, cover, object]: a cart may stand on an electric rail.
static func def_in(place: Array) -> Dictionary:
	for slot: int in [WorldData.OBJECT, WorldData.COVER]:
		if int(place[slot]) != WorldData.NOTHING and not def_of(int(place[slot])).is_empty():
			return def_of(int(place[slot]))
	return {}


## Something that wires join: a wire, or a machine.
func is_node(cell: Vector2i) -> bool:
	return GameState.wires.has(cell) or GameState.power.has(cell)


func is_lit(cell: Vector2i) -> bool:
	return _lit.has(cell)


## How much of the power it needs something gets: 0 to 1. Machines run as fast as this.
func share(cell: Vector2i) -> float:
	_join_up()
	return _net_of[cell].share if _net_of.has(cell) else 0.0


## Has it got enough power to do anything at all?
func runs(cell: Vector2i) -> bool:
	return share(cell) > ENOUGH


func net_at(cell: Vector2i) -> Net:
	_join_up()
	return _net_of.get(cell)


## Does this place give a wheel or a mill anything? Worked out once, when it is put down.
func worth(tile: int, cell: Vector2i) -> float:
	var what := def_of(tile)
	match what.get("from", ""):
		"water": return float(what["makes"]) if runs_at(cell) else 0.0
		"wind": return float(what["makes"]) + Balance.num("power", "wind_higher") * _world.heights.at(cell) if Levels.of(cell) == 0 else 0.0
		"sun", "fuel": return float(what["makes"])
	return 0.0


## Is the water here a river? Under the ground all water runs, and worlds from before the rivers
## make do with any.
func runs_at(cell: Vector2i) -> bool:
	if _world.original_tile(cell) != _world.T.WATER:
		return false
	return Levels.of(cell) != 0 or GameState.world_gen < Rivers.GEN or _world.landmarks.rivers.running.has(cell)


## 0 at night, 1 by day.
func sunshine() -> float:
	return clampf(1.0 - CampfireLights.darkness(_world.clock.sky()) * 1.8, 0.0, 1.0)


## Lamps come on by themselves where it is dark.
func is_dark(cell: Vector2i) -> bool:
	if Levels.is_cave(cell) or (Levels.is_inside(cell) and not _world.storeys.has(cell)):
		return true
	return CampfireLights.darkness(_world.clock.sky()) > DUSK


# --- Putting down -----------------------------------------------------------------------------

## "" if a wheel, mill or panel can go there, as far as power goes (building.gd).
func problem(id: String, cell: Vector2i) -> String:
	var what := def_of(TileDefs.id_of(Building.PIECES[id]))
	match what.get("from", ""):
		"water":
			if _world.get_tile(cell) != _world.T.WATER or _world.original_tile(cell) != _world.T.WATER:
				return "A water wheel stands in a river"
			if not runs_at(cell):
				return "This water stands still. Find a river"
			if _world.landmarks.blocks(cell) or not _world.boats.near(_world.cell_to_world(cell), Docks.BOAT_ROOM).is_empty():
				return "Something is in the way"
			if not _world.DIRS4.any(func(step: Vector2i) -> bool: return _world.get_tile(cell + step) != _world.T.WATER):
				return "Put it beside the bank, so that a wire can reach it"
		"wind", "sun":
			if Levels.of(cell) != 0 or GameState.roofs.has(cell):
				return "It belongs under the open sky"
			if what["from"] == "wind":
				var room := int(Balance.num("power", "wind_room"))
				for other: Vector2i in GameState.power:
					if Levels.of(other) == 0 and maxi(absi(other.x - cell.x), absi(other.y - cell.y)) <= room and device(other).get("from", "") == "wind":
						return "Too close to another windmill. Leave %d tiles between them" % room
	return ""


## "" if a wire can lie there. Under walls and machines is fine.
func line_problem(cell: Vector2i) -> String:
	if _world.storeys.is_gap(cell):
		return "There is no floor here. Lay one first"
	cell = _world.heights.real(cell)
	if GameState.wires.has(cell):
		return "That is there already"
	if _world.landmarks.homes.is_theirs(cell):
		return Homes.THEIRS
	var tile: int = _world.get_tile(cell)
	var def := TileDefs.get_def(tile)
	if tile == _world.T.WATER or def.has("afloat"):
		return "Not on water. A dock or a bridge carries it across"
	if def.has("chasm"):
		return "Nothing holds here. A bridge gets you across"
	if def.has("dig"):
		return "Fill the hole first"
	if def.get("rock", false) or def.has("harvest"):
		return "Clear the way first"
	return "" if def["walkable"] or def.get("built", false) else "Something is in the way"


func lay(cell: Vector2i) -> Dictionary:
	cell = _world.heights.real(cell)
	var paid: Dictionary = _world.building.hammer.pay(WIRE)
	GameState.wires[cell] = true
	_dirty = true
	return {"id": WIRE, "cell": cell, "old": "", "wired": true, "paid": paid}


## Ctrl+Z (build_drag.gd).
func undo(step: Dictionary) -> bool:
	if not GameState.wires.erase(step["cell"]):
		return false
	_world.building.keep(step["paid"], step["cell"])
	_dirty = true
	return true


func take_up(cell: Vector2i) -> void:
	if GameState.wires.erase(cell):
		_dirty = true
		if not Crafting.costless:
			_world.building.keep({WIRE: 1}, cell)


## A swing with a wire or the hammer in your hand takes a wire up. False if there is none.
func strike(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	if not GameState.wires.has(cell) or GameState.power.has(cell) or (_world.inventory.held() != WIRE and _world.building.piece_at(cell) != ""):
		return false
	take_up(cell)
	_world.effects.puff(cell)
	_world.audio.play("click")
	return true


## One wire, with the place key or a plain click.
func place(cell: Vector2i) -> bool:
	var why := line_problem(cell)
	if why == "" and _world.building.hammer.stock(WIRE) <= 0:
		why = _world.building.hammer.short_of(WIRE)
	if why != "":
		_world.hud.toast(why, 1.6)
		return false
	_world.building.drag.note([lay(cell)])
	_world.audio.play("click")
	return true


func _on_tile_changed(cell: Vector2i, old: int, new: int) -> void:
	var what := def_of(new)
	if what.is_empty() and GameState.power.has(cell) and _world.cover_at(cell) != WorldData.NOTHING:
		what = def_of(_world.cover_at(cell))   # a cart came to stand on it
	if what.is_empty():
		if GameState.power.erase(cell):
			_forget(cell)
	elif not GameState.power.has(cell) or not (what.has("rail") or what == def_of(old)):   # a door that opens is the same door
		_forget(cell)
		GameState.power[cell] = {"on": not what.has("plate"), "fuel": 0.0, "charge": 0.0, "makes": worth(new, cell)}
	if GameState.wires.has(cell):
		var def := TileDefs.get_def(new)
		if new == _world.T.WATER or def.has("chasm") or def.has("dig") or _world.storeys.is_gap(cell):
			take_up(cell)


func _forget(cell: Vector2i) -> void:
	_lit.erase(cell)
	_burning.erase(cell)
	_level_of.erase(cell)
	if _world.lights != null:
		_world.lights.remove_torch(cell)
	_dirty = true


# --- Lines ------------------------------------------------------------------------------------

## What lies on the next cell, as you would walk there: into a tunnel and out of it too. NONE if
## there is nothing to join.
func next_to(cell: Vector2i, step: Vector2i, joins: Callable = is_node) -> Vector2i:
	var next := cell + step
	if joins.call(next):
		return next
	if _world.storeys.has(cell):
		return NONE
	if Levels.is_inside(cell):
		var out := Levels.flat(next)
		return out if joins.call(out) and _world.heights.at(out) == Levels.of(cell) - 1 else NONE
	if Levels.of(cell) == 0 and _world.heights.at(cell) + 1 <= Levels.HIGHEST:
		var inner := Levels.on(next, _world.heights.at(cell) + 1)
		return inner if joins.call(inner) and not _world.storeys.has(inner) else NONE
	return NONE


## Lines are found again after something changed.
func _join_up() -> void:
	if not _dirty:
		return
	_dirty = false
	nets.clear()
	_net_of.clear()
	var up := {}   # cell -> [cells]: wires right above each other join, so a line goes from floor to floor
	for cell: Vector2i in GameState.wires:
		if Levels.of(cell) >= Levels.HIGHEST:
			continue
		var above: Vector2i = _world.storeys.above(cell)
		if GameState.wires.has(above):
			_join_over(up, cell, above)
	for cell: Vector2i in GameState.power:   # and a lift carries it up and down its shaft
		if Levels.is_cave(cell) and device(cell).has("lift"):
			var top := Levels.on(cell, Levels.of(cell) + 1)
			if device(top).has("lift"):
				_join_over(up, cell, top)
	for first: Vector2i in GameState.wires.keys() + GameState.power.keys():
		if _net_of.has(first) or _is_open_switch(first):
			continue
		var net := Net.new()
		nets.append(net)
		net.cells.append(first)
		_net_of[first] = net
		var i := 0
		while i < net.cells.size():
			var cell := net.cells[i]
			i += 1
			if GameState.power.has(cell):
				net.devices.append(cell)
			var ways: Array = _world.DIRS4.map(func(step: Vector2i) -> Vector2i: return next_to(cell, step))
			ways.append_array(up.get(cell, []))
			for near: Vector2i in ways:
				if near != NONE and not _net_of.has(near) and not _is_open_switch(near):
					_net_of[near] = net
					net.cells.append(near)
	queue_redraw()
	_over.queue_redraw()


static func _join_over(up: Dictionary, cell: Vector2i, above: Vector2i) -> void:
	for pair: Array in [[cell, above], [above, cell]]:
		if not up.has(pair[0]):
			up[pair[0]] = []
		up[pair[0]].append(pair[1])


func _is_open_switch(cell: Vector2i) -> bool:
	return GameState.power.has(cell) and not GameState.power[cell]["on"] and device(cell).has("switch")


# --- Time ---------------------------------------------------------------------------------------

func advance(delta: float) -> void:
	_wait += delta
	_step_on_plates(delta)
	if _wait < TICK and not _dirty:
		return
	var passed := _wait
	_wait = 0.0
	settle(passed)


## Shares out the power of every line for so many seconds.
func settle(seconds: float) -> void:
	_join_up()
	var burning := {}
	var lit := {}
	var sun := sunshine()
	for net in nets:
		_share_out(net, seconds, sun, burning)
		for cell in net.devices:
			if net.share > GLIMMER and device(cell).has("radius") and is_dark(cell):
				lit[cell] = net.share
	for cell: Vector2i in GameState.power:
		if _burning.has(cell) != burning.has(cell):
			_burning[cell] = true
			if not burning.has(cell):
				_burning.erase(cell)
			_world.redraw(cell)
		if _lit.get(cell, 0.0) != lit.get(cell, 0.0):
			_shine(cell, lit.get(cell, 0.0))
		var what := device(cell)
		if (what.has("holds") or what.has("trap") or what.has("rail")) and _level_of.get(cell, -1) != column(cell):
			_level_of[cell] = column(cell)
			_world.redraw(cell)
	_move_doors()


## A door opens when it gets power and shuts when it has none, or the other way round ("on").
func _move_doors() -> void:
	var moves: Array[Vector2i] = []
	for cell: Vector2i in GameState.power:
		if device(cell).has("door") and is_open(cell) != (runs(cell) == GameState.power[cell]["on"]):
			moves.append(cell)
	if moves.is_empty():
		return
	var busy := _stood_on()
	for cell in moves:
		if busy.has(cell):
			continue   # it waits until nobody is in the doorway
		_world.set_tile(cell, TileDefs.id_of("ELECTRIC_DOOR" if is_open(cell) else "ELECTRIC_DOOR_OPEN"))
		if _world.sees(cell) and _world._chunks.is_drawn(cell):
			_world.audio.play("click", 0.7)


func is_open(cell: Vector2i) -> bool:
	return int(GameState.places[cell][WorldData.OBJECT]) == TileDefs.id_of("ELECTRIC_DOOR_OPEN")


## Every cell that someone stands on: you, your people, animals and enemies.
func _stood_on() -> Dictionary:
	var out := {_world.heights.real(_world.world_to_cell(_world.player.position)): true}
	for one: Node2D in _world.creatures() + _world.keeping.pets():
		out[_world.cell_of(one)] = true
	for one: Person in _world.people.all():
		out[_world.heights.real(_world.world_to_cell(one.position))] = true
	return out


## Pressure plates: a line goes on while someone stands there, and a moment longer.
func _step_on_plates(delta: float) -> void:
	_plate_wait += delta
	if _plate_wait < PLATE_LOOK:
		return
	var passed := _plate_wait
	_plate_wait = 0.0
	var plates := GameState.power.keys().filter(func(cell: Vector2i) -> bool: return device(cell).has("plate"))
	if plates.is_empty():
		return
	var busy := _stood_on()
	for cell: Vector2i in plates:
		_plates[cell] = PLATE_HOLD if busy.has(cell) else float(_plates.get(cell, 0.0)) - passed
		var down: bool = _plates[cell] > 0.0
		if GameState.power[cell]["on"] == down:
			continue
		GameState.power[cell]["on"] = down
		_dirty = true
		_world.redraw(cell)
		if _world.sees(cell) and _world._chunks.is_drawn(cell):
			_world.audio.play("click", 1.3 if down else 0.9)


## Does it take power now? Lamps in the dark, doors always, the rest only while there is work.
func _asks(cell: Vector2i, what: Dictionary) -> bool:
	if GameState.machines.has(cell):
		return _world.machines.has_work(cell)
	if what.has("rail"):
		return _world.carts.is_on(cell)
	if what.has("trap"):
		return _world.defence.is_charging(cell)
	return what.has("door") or is_dark(cell)


func _share_out(net: Net, seconds: float, sun: float, burning: Dictionary) -> void:
	net.made = 0.0
	net.asked = 0.0
	var batteries: Array[Vector2i] = []
	var burners: Array[Vector2i] = []
	for cell in net.devices:
		var what := device(cell)
		if what.has("needs"):
			net.asked += float(what["needs"]) if _asks(cell, what) else 0.0
		elif what.has("holds"):
			batteries.append(cell)
		elif what.get("from", "") == "fuel":
			burners.append(cell)
		elif what.has("from"):
			net.made += _gives(cell, what, sun)
	var left := net.asked - net.made
	var time := maxf(seconds, TICK)
	if left <= 0.0:
		_fill(batteries, -left * seconds)
	for cell in batteries:   # first what was saved, then fire
		var have: float = minf(maxf(left, 0.0), GameState.power[cell]["charge"] / time)
		GameState.power[cell]["charge"] -= have * seconds
		left -= have
	for cell in burners:
		var have: float = minf(maxf(left, 0.0), minf(GameState.power[cell]["makes"], GameState.power[cell]["fuel"] / time))
		if have > 0.0:
			GameState.power[cell]["fuel"] -= have * seconds
			burning[cell] = true
			left -= have
	net.given = net.asked - maxf(left, 0.0)
	net.share = net.given / net.asked if net.asked > 0.0 else 1.0 if net.made > 0.0 or _has_reserve(batteries, "charge") or _has_reserve(burners, "fuel") else 0.0
	if net.live != (net.share > GLIMMER):
		net.live = net.share > GLIMMER
		queue_redraw()
		_over.queue_redraw()


func _has_reserve(cells: Array[Vector2i], of: String) -> bool:
	return cells.any(func(cell: Vector2i) -> bool: return GameState.power[cell][of] > 0.0)


func _gives(cell: Vector2i, what: Dictionary, sun: float) -> float:
	if what["from"] in ["sun", "wind"] and GameState.roofs.has(cell):
		return 0.0
	var share := 1.0
	if _world.weather != null and what["from"] in ["sun", "wind"]:
		share = _world.weather.effect(cell, what["from"])
	return GameState.power[cell]["makes"] * share * (sun if what["from"] == "sun" else 1.0)


func _fill(batteries: Array[Vector2i], energy: float) -> void:
	for cell in batteries:
		var room: float = float(device(cell)["holds"]) - GameState.power[cell]["charge"]
		var more := minf(room, energy)
		GameState.power[cell]["charge"] += more
		energy -= more


func _shine(cell: Vector2i, bright: float) -> void:
	var was := _lit.has(cell)
	if bright <= 0.0:
		_lit.erase(cell)
		_world.lights.remove_torch(cell)
	else:
		_lit[cell] = bright
		_world.lights.add_lamp(cell, float(device(cell)["radius"]), bright)
	if was != _lit.has(cell):
		_world.redraw(cell)


# --- Your hands -------------------------------------------------------------------------------

## Right click or the use key. False if there is nothing of ours here.
func use(cell: Vector2i) -> bool:
	cell = _world.heights.real(cell)
	if _world.player.boating or not GameState.power.has(cell):
		return false
	var what := device(cell)
	if what.has("lift") or what.has("rail"):
		return false   # you ride it
	_world.effects.pop(_world._chunks.objects.get(cell))
	if what.has("door"):
		GameState.power[cell]["on"] = not GameState.power[cell]["on"]
		settle(0.0)
		_world.hud.toast(status(cell), 3.5)
		return true
	if what.has("switch") and not what.has("plate"):
		GameState.power[cell]["on"] = not GameState.power[cell]["on"]
		_dirty = true
		settle(0.0)
		_world.redraw(cell)
		_world.audio.play("click")
		_world.hud.toast("On. " + _line(cell) if GameState.power[cell]["on"] else "Off", 2.0)
		return true
	if what.get("from", "") == "fuel" and fuel_of(_world.inventory.held()) > 0.0:
		_stoke(cell)
		return true
	settle(0.0)
	_world.hud.toast(status(cell), 3.5)
	return true


static func fuel_of(id: String) -> float:
	return float(Balance.section("power")["fuel"].get(id, 0.0))


func _stoke(cell: Vector2i) -> void:
	var held: String = _world.inventory.held()
	var room: float = Balance.num("power", "tank") - GameState.power[cell]["fuel"]
	var many := mini(MOST_AT_ONCE, ceili(room / fuel_of(held)))
	if room < fuel_of(held) * 0.5:
		_world.hud.toast("The burner is full")
		return
	if not Crafting.costless:
		many = mini(many, _world.inventory.count(held))
		_world.inventory.remove(held, many)
	GameState.power[cell]["fuel"] = minf(Balance.num("power", "tank"), GameState.power[cell]["fuel"] + many * fuel_of(held))
	_world.audio.play("chop")
	settle(0.0)
	_world.hud.toast(status(cell), 2.5)


## A conveyor or hopper brings fuel. False if that is no burner, or it is full.
func feed(cell: Vector2i, id: String) -> bool:
	if device(cell).get("from", "") != "fuel" or GameState.power[cell]["fuel"] + fuel_of(id) > Balance.num("power", "tank"):
		return false
	GameState.power[cell]["fuel"] += fuel_of(id)
	return true


## In words: what it does, and how its line is doing.
func status(cell: Vector2i) -> String:
	var what := device(cell)
	var mine: Dictionary = GameState.power[cell]
	var start := ""
	match what.get("from", ""):
		"water", "wind": start = "Makes %s power. " % _round(_gives(cell, what, 1.0))
		"sun": start = "Makes %s power now, %s at noon. " % [_round(_gives(cell, what, sunshine())), _round(mine["makes"])]
		"fuel":
			start = "Fuel: %d%%. Burns only as much as is needed. " % roundi(100.0 * mine["fuel"] / Balance.num("power", "tank"))
			if mine["fuel"] <= 0.0:
				return "No fuel. Right click it with wood, charred logs or coal in your hand"
	if what.has("door"):
		start = "Opens with power. " if mine["on"] else "Shuts with power. "
	elif what.has("plate"):
		return "Joins the line while someone stands on it, and %d seconds longer" % int(PLATE_HOLD)
	elif what.has("trap"):
		start = "No power. " if not runs(cell) else "Charging. " if _world.defence.is_charging(cell) else "Ready. "
	if what.has("holds"):
		start = "%d%% full. " % roundi(100.0 * mine["charge"] / float(what["holds"]))
	elif what.has("radius"):
		start = "Comes on when it is dark. " if not is_dark(cell) else "" if _lit.has(cell) else "No power. "
	return start + _line(cell)


func _line(cell: Vector2i) -> String:
	var net := net_at(cell)
	if net == null:
		return ""
	if net.devices.size() < 2:
		return "Nothing else is joined to it. Lay wires"
	var words := "This line makes %s and needs %s" % [_round(net.made), _round(net.asked)]
	return words + (". Too little!" if net.share < 0.99 and net.asked > 0.0 else "")


static func _round(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")


# --- Pictures ---------------------------------------------------------------------------------

## Which picture of a machine to show (chunk_renderer.gd).
func column(cell: Vector2i) -> int:
	var what := device(cell)
	if what.has("switch"):
		return int(GameState.power[cell]["on"])
	if what.has("holds"):
		return ceili(LEVELS * clampf(GameState.power[cell]["charge"] / float(what["holds"]) - 0.01, 0.0, 1.0))
	if GameState.machines.has(cell):
		return _world.machines.column(cell)
	if what.has("trap"):
		return _world.defence.column(cell)
	if what.has("rail"):
		return int(runs(cell))
	return int(_burning.has(cell) or _lit.has(cell))


## Does its picture move?
func is_moving(cell: Vector2i) -> bool:
	if GameState.machines.has(cell):
		return _world.machines.is_working(cell)
	var from: String = device(cell).get("from", "")
	return _burning.has(cell) if from == "fuel" else from in ["water", "wind"] and GameState.power[cell]["makes"] > 0.0


func _process(_delta: float) -> void:
	var held: String = _world.controls.held_piece() if _world.controls != null else ""
	_over.visible = held == WIRE or (Building.PIECES.has(held) and not def_of(TileDefs.id_of(Building.PIECES[held])).is_empty())
	# wires go in and out of sight with the floor or hill they are in
	var now := [_world._chunks._center, _world.level, _world.in_hill(), _world.building.changes, GameState.wires.size()]
	if now != _drawn_for or _world.level > 0:
		_drawn_for = now
		queue_redraw()
		_over.queue_redraw()


func _mask(cell: Vector2i, also: Dictionary = {}) -> int:
	var mask := 0
	for i in 4:
		if next_to(cell, _world.DIRS4[i]) != NONE or also.has(cell + _world.DIRS4[i]):
			mask |= 1 << i
	return mask


## Where the picture of a wire is: {"texture", "region", "area" in the world}.
func line_picture(cell: Vector2i, live: bool, also: Dictionary = {}) -> Dictionary:
	return {"texture": _sheet, "region": Rect2(_mask(cell, also) * TILE, TILE if live else 0, TILE, TILE),
		"area": Rect2(_world.cell_to_world(cell) - Vector2(8, 8 + _lift(cell)), Vector2(TILE, TILE))}


func _lift(cell: Vector2i) -> float:
	return _world.storeys.look(cell).y if _world.storeys.has(cell) else 0.0


func _seen() -> Array:
	return GameState.wires.keys().filter(func(cell: Vector2i) -> bool: return _world._chunks.is_drawn(Levels.on(cell, mini(Levels.of(cell), 0))) and _world.sees(cell))


func _draw() -> void:
	for cell: Vector2i in _seen():
		var look := line_picture(cell, _net_of.has(cell) and _net_of[cell].live)
		draw_texture_rect_region(look["texture"], look["area"], look["region"])


## While you lay wires you see them through walls, and which machines have power.
func _draw_over() -> void:
	for cell: Vector2i in _seen():
		var look := line_picture(cell, _net_of.has(cell) and _net_of[cell].live)
		_over.draw_texture_rect_region(look["texture"], look["area"], look["region"], Color(1, 1, 1, 0.75))
	for cell: Vector2i in GameState.power:
		if not _world.sees(cell) or not _world._chunks.objects.has(cell):
			continue
		var at: Vector2 = _world.cell_to_world(cell) - Vector2(0, _lift(cell))
		var good: bool = _net_of.has(cell) and _net_of[cell].live
		_over.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color("1d1626"))
		_over.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), ALIVE if good else DEAD)


# --- Creative mode ----------------------------------------------------------------------------

## Everything wired up round you: a windmill, a panel, a burner and a battery behind a switch with
## lamps. False if there is no open ground for it.
func make_line(around: Vector2i) -> bool:
	var spots := {Vector2i(-5, -2): "windmill", Vector2i(-3, -2): "solar_panel", Vector2i(-1, -2): "burner", Vector2i(1, -2): "battery",
		Vector2i(3, -3): "power_switch", Vector2i(5, -2): "street_lamp", Vector2i(5, 2): "street_lamp", Vector2i(3, 2): "electric_lamp"}
	var wires: Array[Vector2i] = []
	for x in range(-5, 3):
		wires.append(Vector2i(x, -3))
	for y in range(-3, 4):
		wires.append(Vector2i(4, y))
	wires.append(Vector2i(3, 3))
	wires.append(Vector2i(5, 3))
	for step: Vector2i in spots:
		if not _world.building.can_place(spots[step], around + step):
			return false
	if not wires.all(func(step: Vector2i) -> bool: return line_problem(around + step) == ""):
		return false
	for step: Vector2i in spots:
		_world.building.put(spots[step], around + step)
	for step in wires:
		GameState.wires[_world.heights.real(around + step)] = true
	_dirty = true
	fill_all()
	return true


## Full batteries and burners.
func fill_all() -> int:
	var many := 0
	for cell: Vector2i in GameState.power:
		var what := device(cell)
		if what.has("holds"):
			GameState.power[cell]["charge"] = float(what["holds"])
			many += 1
		elif what.get("from", "") == "fuel":
			GameState.power[cell]["fuel"] = Balance.num("power", "tank")
			many += 1
	settle(0.0)
	return many


## Everything that power moves (D-154), round you: a cart that goes to and fro between two chests,
## a door with a lever, a door with a plate, and two shock traps. False without open ground.
func make_moving(around: Vector2i) -> bool:
	var spots := {Vector2i(-7, -3): "storage", Vector2i(-6, -3): "hopper", Vector2i(6, -3): "hopper", Vector2i(7, -3): "storage",
		Vector2i(-3, -1): "burner", Vector2i(-3, 0): "shock_trap", Vector2i(-4, 0): "shock_trap",
		Vector2i(1, -1): "power_switch", Vector2i(1, 1): "electric_door", Vector2i(5, 0): "pressure_plate", Vector2i(5, 1): "electric_door"}
	for x in range(-5, 6):
		spots[Vector2i(x, -3)] = "electric_rails" if x % 5 == 0 else "rails"
	for x in [-1, 0, 2, 3, 4, 6, 7]:
		spots[Vector2i(x, 1)] = "iron_wall"
	var wires: Array[Vector2i] = [Vector2i(1, 0), Vector2i(5, -1)]
	for x in range(-5, 6):
		wires.append(Vector2i(x, -2))
	if not spots.keys().all(func(step: Vector2i) -> bool: return _world.building.can_place(spots[step], around + step)) \
			or not wires.all(func(step: Vector2i) -> bool: return line_problem(around + step) == ""):
		return false
	for step: Vector2i in spots:
		_world.building.put(spots[step], around + step)
	_world.building.put("chest_cart", around + Vector2i(-5, -3))
	for step in wires:
		GameState.wires[_world.heights.real(around + step)] = true
	for x: int in [-6, 6]:
		GameState.machines[_world.heights.real(around + Vector2i(x, -3))]["way"] = 1
		_world.redraw(_world.heights.real(around + Vector2i(x, -3)))
	var slots := ChestSlots.empty()
	ChestSlots.add(slots, "stone", 60, 0)
	GameState.storage[_world.heights.real(around + Vector2i(-7, -3))] = slots
	_dirty = true
	fill_all()
	return true


# --- Saving -----------------------------------------------------------------------------------

static func wire_rows(wires: Dictionary) -> Array:
	return wires.keys().map(Levels.to_row)


static func wires_from(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		out[Levels.from_row(row)] = true
	return out


## [x, y, level, on, fuel, charge, makes] each.
static func to_rows(power: Dictionary) -> Array:
	return power.keys().map(func(cell: Vector2i) -> Array:
		return Levels.to_row(cell) + [int(power[cell]["on"]), power[cell]["fuel"], power[cell]["charge"], power[cell]["makes"]])


## `places` are the changed tiles of the same save.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var out := {}
	for row: Array in rows:
		var cell := Levels.from_row(row)
		var what := def_in(places[cell]) if places.has(cell) else {}
		if not what.is_empty():
			out[cell] = {"on": row[3] != 0, "fuel": clampf(float(row[4]), 0.0, Balance.num("power", "tank")),
				"charge": clampf(float(row[5]), 0.0, float(what.get("holds", 0))), "makes": clampf(float(row[6]), 0.0, 100.0)}
	for cell: Vector2i in places:   # lifts of an older save need power now too
		if not out.has(cell) and def_in(places[cell]).has("lift"):
			out[cell] = {"on": true, "fuel": 0.0, "charge": 0.0, "makes": 0.0}
	return out
