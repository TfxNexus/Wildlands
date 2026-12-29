class_name Hammer
extends RefCounted
## Building with a hammer (2.6, D-062): you pick a shape and a material, and pay with the raw
## wood, stone or bricks themselves. There is nothing to craft first. hammer_bar.gd shows the choice.

const ITEM := "hammer"
const HOUSE := "house"
const STOREY := "storey"   # one more floor on a house (storeys.gd)
const CELLAR := "cellar"   # a room below a house (cellars.gd)
const PLAN := "plan"       # a building from plans.gd
const COPY := Plans.COPY   # the tool that makes one of your own
const WHOLE: Array[String] = [HOUSE, STOREY, CELLAR, PLAN, COPY]
const PAGES: Array[String] = ["House", "Furniture", "Plans"]
## What there is to build, in the order you need it for a house, and what one costs.
const COST := {"house": 0, "storey": 0, "cellar": 0, "floor": 1, "wall": 1, "halfwall": 1, "door": 3, "window": 2, "roof": 1, "staircase": 4, "pillar": 2, "fence": 1, "gate": 2}
## Furniture (furniture.gd), a page of its own on the bar. Only of wood; oak needs one less (D-079).
const FURNITURE := {"table": 4, "counter": 5, "chair": 3, "stool": 3, "bench": 3, "bookshelf": 6, "cupboard": 6, "barrel": 4, "planter": 3, "lamp": 3, "shelf": 2}
const WOODS: Array[String] = ["", "birch", "pine", "palm", "mangrove", "charred"]
const OAK_SAVES := 1
## What each shape is for, in a few words.
const HINTS := {
	"house": "Right click: a small house. Hold and drag: your own size",
	"storey": "Right click in your house: one more floor, with stairs",
	"cellar": "Right click in your house: a room below it, with stairs",
	"floor": "Hold right click and drag to fill a room",
	"wall": "Hold right click and drag: a line, or a whole room",
	"halfwall": "You look over it. Click a wall to lower it",
	"door": "Right click a wall to put a door in it",
	"window": "Right click a wall to put a window in it",
	"roof": "Right click in a closed room. Again: another shape",
	"staircase": "Right click: leads to the floor above, away from you",
	"pillar": "Right click: holds up a porch or an upper floor",
	"fence": "Hold right click and drag: a line, or round a field",
	"gate": "Right click a fence to put a gate in it",
	"table": "Hold right click and drag for a big table",
	"counter": "Hold right click and drag along a wall",
	"chair": "Turns to the table by itself. %s turns it",
	"stool": "Right click it to sit, with no hammer in hand",
	"bench": "Hold right click and drag for a long one",
	"bookshelf": "Turns its back to the wall. %s turns it",
	"cupboard": "Holds things, like a chest. %s turns it",
	"barrel": "Holds things, like a chest",
	"planter": "A little green for indoors",
	"lamp": "Lights a room, like a torch",
	"shelf": "Point at the front of a wall. %s: other things on it"}
## The first part of a piece's name, in the order of the pictures -> what it is built from.
const RAW := {"": "wood", "birch": "birch_log", "pine": "pine_log", "palm": "palm_log", "mangrove": "mangrove_log",
	"charred": "charred_log", "granite": "stone", "limestone": "limestone_chunk", "sandstone": "sandstone_chunk",
	"slate": "slate_chunk", "basalt": "basalt_chunk", "marble": "marble_chunk",
	"brick": "bricks", "white_clay": "white_clay_bricks", "blue_clay": "blue_clay_bricks",
	"thatch": "fiber", "timber": "wood", "cobble": "cobbles", "iron": "iron_ingot"}
## What a set needs besides, one for every piece: the clay between the beams.
const ALSO := {"timber": "clay_block"}
## Never chosen for you while you have anything else: you carry these for other things too.
const ON_REQUEST: Array[String] = ["thatch", "timber", "iron"]
const SMALL := Vector2i(7, 5)   # tiles: a house from one click
const LEAST := 4                # tiles each way, with the walls

const NOTHING := "-"            # no material: oak is ""

var shape := HOUSE
var material := ""

var _world: Node2D
var plans: Plans
var _last: Array[String] = [HOUSE, "table", PLAN]   # the shape you had on each page
var _chosen := false   # did you pick the material yourself?


func _init(world: Node2D) -> void:
	_world = world
	plans = Plans.new(world)


# --- What a piece is made of ------------------------------------------------------------

## "birch_wall" is ["wall", "birch"]. Empty for anything a hammer doesn't make.
static func parts(id: String) -> Array[String]:
	var last := id.get_slice("_", id.get_slice_count("_") - 1)
	var first := id.trim_suffix(last).trim_suffix("_")
	if last in WHOLE or not (COST.has(last) or (FURNITURE.has(last) and first in WOODS)) or not RAW.has(first):
		return []
	return [last, first]


## The piece of a shape in a material. Bricks are laid as they are.
static func piece_of(what: String, of: String) -> String:
	if what in WHOLE:
		return what
	if what == "floor" and RAW[of].ends_with("bricks"):
		return RAW[of]
	return what if of == "" else "%s_%s" % [of, what]


## What a piece costs, and what you get when it is taken down: {item id: amount}. Anything that
## is crafted, like a bed, is worth itself.
static func worth(id: String, times: int = 1) -> Dictionary:
	var part := parts(id)
	if part.is_empty():
		return {id: times}
	var out := {RAW[part[1]]: cost_of(part[0], part[1]) * times}
	if ALSO.has(part[1]):
		out[ALSO[part[1]]] = times
	return out


static func cost_of(what: String, of: String) -> int:
	return int(COST[what]) if COST.has(what) else int(FURNITURE[what]) - (OAK_SAVES if of == "" else 0)


# --- What you picked ---------------------------------------------------------------------

func is_held() -> bool:
	return _world.inventory.held() == ITEM


## What the hammer places now: "birch_wall", "house", "storey" or "cellar".
func piece() -> String:
	if shape == PLAN and plans.chosen == COPY:
		return COPY
	return piece_of(shape, kind())


## The material: the one you picked while you still have some, else what you have most of.
func kind() -> String:
	if FURNITURE.has(shape):
		return wood()
	if Crafting.costless or (_chosen and has(material) > 0):
		return material
	var best := _most_of(RAW.keys().filter(func(of: String) -> bool: return not of in ON_REQUEST))
	if best == NOTHING:
		best = _most_of(ON_REQUEST)
	if best != NOTHING:
		material = best
	return material


## How much of a material you have, in your bag and near you. Of two things, the one there is less of.
func has(of: String) -> int:
	var out: int = _world.building.stores.count(RAW[of])
	return mini(out, _world.building.stores.count(ALSO[of])) if ALSO.has(of) else out


## The material you carry most of, else the one the chests near you have most of.
func _most_of(all: Array) -> String:
	for chests: bool in [false, true]:
		var most := 0
		var best := NOTHING
		for each: String in all:
			var have: int = _world.building.stores.in_chests(RAW[each]) if chests else _world.inventory.count(RAW[each])
			if have > most:
				most = have
				best = each
		if best != NOTHING:
			return best
	return NOTHING


## The same among the woods. What you picked for the walls is kept.
func wood() -> String:
	if material in WOODS and (Crafting.costless or (_chosen and has(material) > 0)):
		return material
	var best := _most_of(WOODS)
	return best if best != NOTHING else ""


## The shapes on the page of the bar that is open.
func page() -> Dictionary:
	return FURNITURE if FURNITURE.has(shape) else {PLAN: 0} if shape == PLAN else COST


func page_of(what: String) -> int:
	return 1 if FURNITURE.has(what) else 2 if what == PLAN else 0


## The next page, where you were on it.
func turn_page(to: int = page_of(shape) + 1) -> void:
	pick_shape(_last[to % PAGES.size()])
	if shape == PLAN:
		plans.refresh()


## The materials you can pick from, and always the one in use.
func kinds() -> Array[String]:
	var now := kind()
	var out: Array[String] = []
	for each: String in RAW:
		if FURNITURE.has(shape) and not each in WOODS:
			continue
		if Crafting.costless or each == now or has(each) > 0:
			out.append(each)
	return out


func pick_shape(what: String) -> void:
	shape = what
	_last[page_of(what)] = what
	_world.furniture.next = Furniture.BY_ITSELF


func pick_kind(of: String) -> void:
	material = of
	_chosen = true


func next_shape(by: int = 1) -> void:
	if shape == PLAN:
		plans.next(by)
		return
	var all := page().keys()
	pick_shape(all[posmod(all.find(shape) + by, all.size())])


func next_kind(by: int = 1) -> void:
	var all := kinds()
	pick_kind(all[posmod(all.find(kind()) + by, all.size())])


# --- Paying -------------------------------------------------------------------------------

## How many of a piece you can place: those you have, and with the hammer in hand what
## your material is enough for.
func stock(id: String) -> int:
	if Crafting.costless:
		return 1 << 20
	var have: int = _world.building.stores.count(id)
	var price := worth(id)
	if is_held() and not price.has(id):
		have += price.keys().map(func(raw: String) -> int: return _world.building.stores.count(raw) / int(price[raw])).min()
	return have


## Why there is nothing to place.
func short_of(id: String) -> String:
	var price := worth(id)
	return "You need %s" % " and ".join(price.keys().map(func(raw: String) -> String: return "%d %s" % [price[raw], ItemDefs.display_name(raw).to_lower()]))


## Takes the price of some pieces out of your bag and the chests near you. Returns what it took, to give it back.
func pay(id: String, times: int = 1) -> Dictionary:
	if Crafting.costless:
		return {}
	var ready := mini(times, _world.building.stores.count(id))   # pieces from before the hammer go first
	var price := {} if ready == times else worth(id, times - ready)
	if ready > 0:
		price[id] = int(price.get(id, 0)) + ready
	return _world.building.stores.take(price)


# --- A whole house ---------------------------------------------------------------------------

## The box of a house: what you dragged, or a small one with its door where you clicked.
static func house_box(from: Vector2i, to: Vector2i) -> Rect2i:
	if from == to:
		return Rect2i(from - Vector2i(SMALL.x / 2, SMALL.y - 1), SMALL)
	return Rect2i(from.min(to), (from - to).abs() + Vector2i.ONE)


## The pieces of a house: cell -> id. The door is in the middle of the front, with windows
## on both sides of it, at the back and in long side walls.
static func house(box: Rect2i, of: String) -> Dictionary:
	var out := {}
	var last := box.size - Vector2i.ONE
	var door := last.x / 2
	var apart := 2 if door >= 3 else 1
	for x in box.size.x:
		for y in box.size.y:
			var what := "floor"
			if x == 0 or x == last.x or y == 0 or y == last.y:
				what = "wall"
				var corner := (x == 0 or x == last.x) and (y == 0 or y == last.y)
				if y == last.y and x == door:
					what = "door"
				elif not corner and (y == 0 or y == last.y):
					if absi(x - door) % apart == 0 and (x != door or apart > 1):
						what = "window"
				elif not corner and last.y >= 4 and y == last.y / 2:
					what = "window"
			out[box.position + Vector2i(x, y)] = piece_of(what, of)
	return out


## How the roof of a house begins: pointed on a small one, sloped all round on a wide one.
static func house_roof(box: Rect2i) -> int:
	return Roofs.HIPPED if box.size.x > 8 else Roofs.GABLED


## What a whole house costs: {item id: amount}, roof included.
static func house_price(box: Rect2i, of: String) -> Dictionary:
	var out := {}
	for id: String in house(box, of).values():
		for raw: String in worth(id):
			out[raw] = int(out.get(raw, 0)) + int(worth(id)[raw])
	var rooms := maxi(0, box.size.x - 2) * maxi(0, box.size.y - 2)
	var roof := worth(piece_of("roof", of), rooms)
	for raw: String in roof:
		out[raw] = int(out.get(raw, 0)) + int(roof[raw])
	return out


## Why a house can't stand there, or "".
func house_problem(box: Rect2i, of: String) -> String:
	if box.size.x < LEAST or box.size.y < LEAST:
		return "Drag a bigger box: at least %d x %d tiles" % [LEAST, LEAST]
	if (box.size.x - 2) * (box.size.y - 2) > Building.ROOM_LIMIT:
		return "That is too big for one room"
	if _world.level != 0:
		return "A house needs the open sky"
	var plan := house(box, of)
	for cell: Vector2i in plan:
		var why: String = _world.building.why_not(plan[cell], cell)
		if why != "" and _world.building.piece_at(cell) != plan[cell]:
			return why
	if not Crafting.costless:
		var price := house_price(box, of)
		for raw: String in price:
			if _world.building.stores.count(raw) < int(price[raw]):
				return "Needs %d %s, you have %d" % [price[raw], ItemDefs.display_name(raw).to_lower(), _world.building.stores.count(raw)]
	return ""


## Builds it. Returns the steps, so that Ctrl+Z takes all of it back.
func build_house(box: Rect2i, of: String) -> Array:
	var steps := []
	var plan := house(box, of)
	_world.change_together(func() -> void:
		for cell: Vector2i in plan:
			if _world.building.piece_at(cell) != plan[cell]:
				steps.append(_world.building.put(plan[cell], cell)))
	var id := piece_of("roof", of)
	var what: Roofs.Plan = _world.roofs.plan_over(id, box.position + Vector2i.ONE)
	if what.why == "" and what.again == null:
		what.shape = house_roof(box)
		steps.append(_world.roofs.lay(id, what, false))
	return steps
