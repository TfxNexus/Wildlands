class_name Plans
extends RefCounted
## Whole buildings to put down with the hammer (2.6, D-112): twelve that come with the game
## (data/plans.json) and copies of your own, kept as blueprints. You pick one on the third page
## of the hammer's bar; R turns it. Things you craft, like a bed, are placed if you carry them.

const PATH := "res://data/plans.json"
const COPY := "copy"        # not a plan: the tool that makes one of your own
const OWN := "own:"         # before the name of one of your own
const MOST_OWN := 6         # shown on the bar
const LARGEST := 24         # tiles each way
const PAPER := 16           # px of the small picture
const TURNS := 4
## The letters in data/plans.json. Space is open ground, "." a floor.
const PIECES := {"#": "wall", "W": "window", "D": "door", "F": "fence", "G": "gate", "P": "pillar"}
const FURNITURE := {"T": "table", "C": "counter", "h": "chair", "o": "stool", "n": "bench", "B": "bookshelf",
	"U": "cupboard", "b": "barrel", "p": "planter", "L": "lamp"}
const CRAFTED := {"X": "bed", "S": "storage", "f": "campfire", "u": "furnace", "a": "anvil"}
const WALLS: Array[String] = ["wall", "window", "door"]

class Plan:
	var title := ""
	var info := ""
	var size := Vector2i.ONE
	var floors := {}        # Vector2i from the top left -> piece that lies there
	var things := {}        # and what stands on it
	var ways := {}          # -> way it faces, if someone turned it
	var hung := {}          # wall -> [item id, look]
	var roof := ""          # "" for none
	var roof_shape := 0

	func turn() -> void:
		var spin := func(at: Vector2i) -> Vector2i: return Vector2i(size.y - 1 - at.y, at.x)
		for all: String in ["floors", "things", "ways", "hung"]:
			var turned := {}
			for at: Vector2i in get(all):
				turned[spin.call(at)] = (get(all)[at] + 1) % TURNS if all == "ways" else get(all)[at]
			set(all, turned)
		size = Vector2i(size.y, size.x)

	func kind_at(at: Vector2i) -> String:
		var id: String = things.get(at, "")
		return id.get_slice("_", id.get_slice_count("_") - 1)

	## Closed rooms, as the game will see them.
	func rooms() -> Array:
		var found := []
		var seen := {}
		for start: Vector2i in floors:
			if seen.has(start) or kind_at(start) in WALLS:
				continue
			var room: Array[Vector2i] = [start]
			var open := false
			seen[start] = true
			var i := 0
			while i < room.size():
				for step: Vector2i in Furniture.WAYS:
					var next := room[i] + step
					if not Rect2i(Vector2i.ZERO, size).has_point(next):
						open = true
					elif not seen.has(next) and not kind_at(next) in WALLS:
						seen[next] = true
						room.append(next)
				i += 1
			if not open:
				found.append(room)
		return found

	## A wall that goes on to both sides and shows its front, so that things can hang on it.
	func has_front(at: Vector2i) -> bool:
		return kind_at(at) == "wall" and kind_at(at + Vector2i.LEFT) in WALLS and kind_at(at + Vector2i.RIGHT) in WALLS \
			and not kind_at(at + Vector2i.DOWN) in WALLS

	## Which way a piece will face: Furniture.own_way() before it is there.
	func way_of(at: Vector2i) -> int:
		if ways.has(at):
			return ways[at]
		if kind_at(at) == "chair":
			for way: int in [3, 1, 2, 0]:
				if kind_at(at + Furniture.WAYS[way]) in Furniture.TABLES:
					return way
		for way: int in [0, 3, 1, 2]:
			if kind_at(at - Furniture.WAYS[way]) in WALLS:
				return way
		return 0

	## White lines on blue paper, a pixel for each tile.
	func picture() -> ImageTexture:
		var image := Image.create_empty(PAPER, PAPER, false, Image.FORMAT_RGBA8)
		image.fill(Color("2c5a9c"))
		for i in PAPER:
			for edge: Vector2i in [Vector2i(i, 0), Vector2i(0, i)]:
				image.set_pixelv(edge, Color("4f86c8"))
			for edge: Vector2i in [Vector2i(i, PAPER - 1), Vector2i(PAPER - 1, i)]:
				image.set_pixelv(edge, Color("1c3a6c"))
		var room := PAPER - 2
		var most := maxi(size.x, size.y)
		var scale := 2.0 if most * 2 <= room else minf(1.0, float(room) / most)
		var drawn := Vector2i((Vector2(size) * scale).round())
		var corner := (Vector2i(PAPER, PAPER) - drawn) / 2
		for x in drawn.x:
			for y in drawn.y:
				var at := Vector2i((Vector2(x, y) / scale).floor())
				var kind := kind_at(at)
				var tone := Color("ffd95c") if kind in ["door", "gate"] else Color("9fd4ff") if kind == "window" \
					else Color.WHITE if kind in ["wall", "halfwall", "fence", "pillar"] else Color("7fb0e6") if kind != "" \
					else Color("3a6cb2") if floors.has(at) else Color.TRANSPARENT
				if tone.a > 0.0:
					image.set_pixelv(corner + Vector2i(x, y), tone)
		return ImageTexture.create_from_image(image)

var chosen := ""
var turns := 0

var _world: Node2D
var _own := {}              # "own:name" -> Blueprint
var _made: Plan
var _made_for := []

static var _ready_made := {}


func _init(world: Node2D) -> void:
	_world = world
	chosen = ready_made().keys()[0]


## The twelve and the old ones ("found": the land whose ruins teach it): id -> entry of data/plans.json.
static func ready_made() -> Dictionary:
	if _ready_made.is_empty():
		for entry: Dictionary in ItemDefs.load_json(PATH):
			_ready_made[entry["id"]] = entry
	return _ready_made


# --- Picking ----------------------------------------------------------------------------

## Everything on the page, in order: the twelve, the old ones you found, your own and the copy tool.
func names() -> Array:
	return ready_made().keys().filter(is_known) + _own.keys() + [COPY]


## Old plans have to be found in a ruin first. Creative mode knows them all.
static func is_known(named: String) -> bool:
	return not ready_made()[named].has("found") or GameState.creative or GameState.plans.has(named)


## Reads your own again: creative mode and other people's files can add to them.
func refresh() -> void:
	_own.clear()
	for plan: Blueprint in Blueprint.own():
		if _own.size() < MOST_OWN and maxi(plan.size.x, plan.size.y) <= LARGEST and not from_blueprint(plan).things.is_empty():
			_own[OWN + plan.title] = plan
	_made_for = []
	if not chosen in names():
		pick(names()[0])


func pick(named: String) -> void:
	chosen = named
	turns = 0


func next(by: int) -> void:
	var all := names()
	pick(all[posmod(all.find(chosen) + by, all.size())])


func turn() -> void:
	turns = (turns + 1) % TURNS
	_world.audio.play("click")


static func is_own(named: String) -> bool:
	return named.begins_with(OWN)


func title_of(named: String) -> String:
	return "Copy a building" if named == COPY else named.trim_prefix(OWN) if is_own(named) else String(ready_made()[named]["name"])


## The chosen one, turned, in the material you picked. Null while you hold the copy tool.
func now() -> Plan:
	if chosen == COPY:
		return null
	var hammer: Hammer = _world.building.hammer
	var wanted := [chosen, turns, hammer.kind(), hammer.wood()]
	if wanted != _made_for:
		_made_for = wanted
		_made = make(chosen, hammer.kind(), hammer.wood())
		for i in turns:
			_made.turn()
	return _made


func make(named: String, of: String, wood: String) -> Plan:
	return from_blueprint(_own[named]) if is_own(named) else from_entry(ready_made()[named], of, wood)


## One of the twelve: its walls in a material, its furniture in a wood.
static func from_entry(entry: Dictionary, of: String, wood: String) -> Plan:
	var out := Plan.new()
	out.title = entry["name"]
	out.info = entry["info"]
	out.size = Vector2i(String(entry["rows"][0]).length(), entry["rows"].size())
	for y in out.size.y:
		for x in out.size.x:
			var at := Vector2i(x, y)
			var mark: String = entry["rows"][y][x]
			if PIECES.has(mark):
				out.things[at] = Hammer.piece_of(PIECES[mark], of)
			elif FURNITURE.has(mark):
				out.things[at] = Hammer.piece_of(FURNITURE[mark], wood)
			elif CRAFTED.has(mark):
				out.things[at] = CRAFTED[mark]
			if mark != " " and not PIECES.has(mark):
				out.floors[at] = Hammer.piece_of("floor", of)
	for row: Array in entry["hung"]:
		var id: String = row[2]
		out.hung[Vector2i(int(row[0]), int(row[1]))] = [Hammer.piece_of(id, wood) if id == Hangings.SHELF else id, int(row[3])]
	if int(entry["roof"]) >= 0:
		out.roof = Hammer.piece_of("roof", of)
		out.roof_shape = Roofs.HIPPED if out.size.x > 8 else Roofs.GABLED
	else:   # nothing to stand on in a garden
		out.floors = out.floors if entry["rows"].any(func(row: String) -> bool: return row.contains(".")) else {}
	return out


## One of your own, or of someone else: only what a hammer builds and what you can carry.
static func from_blueprint(plan: Blueprint) -> Plan:
	var out := Plan.new()
	out.title = plan.title
	out.info = "Your own"
	out.size = plan.size
	for at: Vector2i in plan.cells:
		var place: Array = plan.cells[at]
		var under := piece_of_type(int(place[WorldData.COVER]))
		var on := piece_of_type(int(place[WorldData.OBJECT]))
		if under != "":
			out.floors[at] = under
		if on != "":
			out.things[at] = on
	for at: Vector2i in plan.ways:
		if out.things.has(at) and Furniture.turns(TileDefs.id_of(Building.PIECES[out.things[at]])):
			out.ways[at] = posmod(plan.ways[at], TURNS)
	for wall: Vector2i in plan.hung:
		var id: String = plan.hung[wall][0]
		if Hangings.can_hang(id) and ItemDefs.has_item(id):
			out.hung[wall] = [id, posmod(plan.hung[wall][1], Hangings.LOOKS.get(Hangings.kind_of(id), [""]).size())]
	if Roofs.is_roof(plan.roof) and not Hammer.parts(plan.roof).is_empty():
		out.roof = plan.roof
		out.roof_shape = posmod(plan.roof_shape, Roofs.SHAPE_NAMES.size())
	return out


## The item that becomes this tile, or "" for what can't be part of a plan.
static func piece_of_type(type: int) -> String:
	for id: String in Building.PIECES:
		if TileDefs.id_of(Building.PIECES[id]) == type:
			return "" if Building.is_climb(id) or Storeys.is_stairs(id) or id == "bridge" else id
	return ""


# --- What it takes ------------------------------------------------------------------------

## What has to be paid: {item id: amount}. Crafted things are not in it.
func price(plan: Plan) -> Dictionary:
	var out := {}
	var ids: Array = plan.floors.values() + plan.things.values()
	for wall: Vector2i in plan.hung:
		if plan.has_front(wall):
			ids.append(plan.hung[wall][0])
	if plan.roof != "":
		for room: Array in plan.rooms():
			for i in room.size():
				ids.append(plan.roof)
	for id: String in ids:
		if not _is_crafted(id):
			var worth := Hammer.worth(id)
			for raw: String in worth:
				out[raw] = int(out.get(raw, 0)) + int(worth[raw])
	return out


## The crafted things it has room for: {item id: amount}.
func extras(plan: Plan) -> Dictionary:
	var out := {}
	for id: String in plan.floors.values() + plan.things.values():
		if _is_crafted(id):
			out[id] = int(out.get(id, 0)) + 1
	for wall: Vector2i in plan.hung:
		var id: String = plan.hung[wall][0]
		if plan.has_front(wall) and _is_crafted(id):
			out[id] = int(out.get(id, 0)) + 1
	return out


static func _is_crafted(id: String) -> bool:
	return Hammer.parts(id).is_empty() and not id in Hammer.RAW.values()   # bricks are laid as they are


## "bed, 2 torch": what it has room for but you don't carry.
func missing(plan: Plan) -> String:
	var words: Array[String] = []
	var wanted := extras(plan)
	for id: String in wanted:
		var lacks: int = int(wanted[id]) - _world.building.stores.count(id)
		if lacks > 0:
			words.append(("%d x " % lacks if lacks > 1 else "") + ItemDefs.display_name(id).to_lower())
	return "" if Crafting.costless else ", ".join(words)


## The pieces that go down now: cell from the top left -> [ids, floor first]. Crafted things
## only as far as you have them.
func pieces(plan: Plan) -> Dictionary:
	var left := {}
	var out := {}
	var cells := plan.things.merged(plan.floors).keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	for at: Vector2i in cells:
		var ids: Array[String] = []
		for id: String in [plan.floors.get(at, ""), plan.things.get(at, "")]:
			if id == "":
				continue
			if _is_crafted(id) and not Crafting.costless:
				left[id] = int(left.get(id, _world.building.stores.count(id))) - 1
				if left[id] < 0:
					continue
			ids.append(id)
		if not ids.is_empty():
			out[at] = ids
	return out


## The top left corner when you point at a cell: the building lies on the far side of it, so
## that you are never in its way.
func corner(cell: Vector2i, plan: Plan) -> Vector2i:
	var way: Vector2i = cell - _world.world_to_cell(_world.player.position)
	var middle := (plan.size - Vector2i.ONE) / 2
	if absi(way.x) > absi(way.y):
		return cell - Vector2i(0 if way.x > 0 else plan.size.x - 1, middle.y)
	return cell - Vector2i(middle.x, 0 if way.y > 0 else plan.size.y - 1)


## Why it can't stand there, or "".
func problem(plan: Plan, from: Vector2i) -> String:
	if _world.level != 0:
		return "A building needs the open sky"
	var down := pieces(plan)
	for at: Vector2i in down:
		for id: String in down[at]:
			var why := _why_not(id, from + at)
			if why != "":
				return why
	if not Crafting.costless:
		var cost := price(plan)
		for raw: String in cost:
			var have: int = _world.building.stores.count(raw)
			if have < int(cost[raw]):
				return "Needs %d %s, you have %d" % [cost[raw], ItemDefs.display_name(raw).to_lower(), have]
	return ""


func is_there(id: String, cell: Vector2i) -> bool:
	return _world.building.piece_at(cell) == id or (Building.is_cover(id) and _world.cover_at(cell) == TileDefs.id_of(Building.PIECES[id]))


func _why_not(id: String, cell: Vector2i) -> String:
	return "" if is_there(id, cell) else _world.building.why_not(id, cell)


# --- Building -----------------------------------------------------------------------------

## Puts it down. Returns the steps, so that Ctrl+Z takes all of it back.
func build(plan: Plan, from: Vector2i) -> Array:
	var steps := []
	var down := pieces(plan)
	var furniture: Furniture = _world.furniture
	var was := furniture.next
	_world.change_together(func() -> void:
		for at: Vector2i in down:
			for id: String in down[at]:
				if is_there(id, from + at):
					continue
				furniture.next = plan.ways.get(at, Furniture.BY_ITSELF)
				steps.append(_world.building.put(id, from + at))
				if id == "bed" and GameState.bed == GameState.NO_BED:
					GameState.bed = from + at)
	furniture.next = was
	if plan.roof != "":
		for room: Array in plan.rooms():
			var what: Roofs.Plan = _world.roofs.plan_over(plan.roof, from + room[0])
			if what.why == "" and what.again == null:
				what.shape = plan.roof_shape
				steps.append(_world.roofs.lay(plan.roof, what, false))
	var hangings: Hangings = _world.hangings
	was = hangings.next_look
	for wall: Vector2i in plan.hung:
		var id: String = plan.hung[wall][0]
		if hangings.has_front(from + wall) and hangings.at(from + wall) == "" and _world.building.hammer.stock(id) > 0:
			hangings.next_look = plan.hung[wall][1]
			steps.append(hangings.put(id, from + wall))
	hangings.next_look = was
	return steps


# --- Your own -----------------------------------------------------------------------------

## Keeps what stands in a box as a plan of your own. Says how it went.
func copy(box: Rect2i) -> void:
	box = _around_pieces(box)
	var plan := Blueprint.new()
	plan.size = box.size
	var many := 0
	for x in box.size.x:
		for y in box.size.y:
			var at := Vector2i(x, y)
			var cell: Vector2i = box.position + at
			var under: int = _world.cover_at(cell)
			var on: int = _world.get_tile(cell)
			var place := [WorldData.NOTHING, WorldData.NOTHING, WorldData.NOTHING]
			if piece_of_type(under) != "":
				place[WorldData.COVER] = under
			if WorldData.slot_of(on) == WorldData.OBJECT and piece_of_type(on) != "":
				place[WorldData.OBJECT] = on
				many += 1
			plan.cells[at] = place
			if GameState.turned.has(cell):
				plan.ways[at] = GameState.turned[cell]
			if GameState.hung.has(cell):
				plan.hung[at] = GameState.hung[cell].duplicate()
			if GameState.roofs.has(cell) and plan.roof == "":
				plan.roof = GameState.roofs[cell][0]
				plan.roof_shape = GameState.roofs[cell][1]
	if many < 2:
		_world.hud.toast("Hold right click and drag over a building", 2.0)
		return
	refresh()
	if _own.size() >= MOST_OWN:
		_world.hud.toast("You have %d of your own. Right click one on the bar to throw it away" % MOST_OWN, 3.0)
		return
	var number := 1
	while Blueprint.exists("My building %d" % number):
		number += 1
	if not plan.save("My building %d" % number):
		_world.hud.toast("Could not save it")
		return
	refresh()
	pick(OWN + plan.title)
	_world.audio.play("craft")
	_world.hud.toast("Copied as %s. Now put it down somewhere" % plan.title, 3.0)


## The same box without the empty tiles on its sides.
func _around_pieces(box: Rect2i) -> Rect2i:
	var out := Rect2i()
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			var cell := Vector2i(x, y)
			if piece_of_type(_world.cover_at(cell)) != "" or piece_of_type(_world.get_tile(cell)) != "":
				out = Rect2i(cell, Vector2i.ONE) if out.size == Vector2i.ZERO else out.merge(Rect2i(cell, Vector2i.ONE))
	return out if out.size != Vector2i.ZERO else Rect2i(box.position, Vector2i.ONE)


func forget(named: String) -> void:
	Blueprint.remove(named.trim_prefix(OWN))
	refresh()
