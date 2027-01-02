class_name Building
extends RefCounted
## Things you put down: walls, windows, doors, fences, gates, pillars, floors, paths, beds, chests, campfires and lean-tos.
## Placing, choosing, breaking (which gives the item back), using, rooms and the bed you wake in.

## Items that can be placed, and the tile each one becomes.
const BASIC := {"campfire": "CAMPFIRE", "leanto": "LEANTO", "wall": "WALL", "door": "DOOR",
	"floor": "FLOOR", "bed": "BED", "storage": "STORAGE", "furnace": "FURNACE", "torch": "TORCH",
	"anvil": "ANVIL", "stepping_stones": "STEPPING_STONES", "boardwalk": "BOARDWALK", "dock": "DOCK", "cobbles": "COBBLES",
	"bricks": "BRICKS", "ladder": "LADDER", "stairs": "STAIRS", "rope": "HANGING_ROPE", "bridge": "BRIDGE", "mine_shaft": "MINE_SHAFT",
	"rails": "RAILS", "mine_cart": "MINE_CART", "chest_cart": "CHEST_CART", "lift": "LIFT", "signpost": "SIGNPOST",
	"hen_house": "HEN_HOUSE", "goat_shed": "GOAT_SHED", "trough": "TROUGH", "hive": "HIVE",
	"cooking_pot": "COOKING_POT", "oven": "OVEN", "drying_rack": "DRYING_RACK",
	"scarecrow": "SCARECROW", "sprinkler": "SPRINKLER", "large_sprinkler": "LARGE_SPRINKLER",
	"settlement_banner": "SETTLEMENT_BANNER", "guard_tower": "GUARD_TOWER", "spike_trap": "SPIKE_TRAP", "sticky_trap": "STICKY_TRAP",
	"water_wheel": "WATER_WHEEL", "windmill": "WINDMILL", "burner": "BURNER", "solar_panel": "SOLAR_PANEL", "battery": "BATTERY",
	"power_switch": "POWER_SWITCH", "electric_lamp": "ELECTRIC_LAMP", "street_lamp": "STREET_LAMP",
	"auto_miner": "AUTO_MINER", "sawmill": "SAWMILL", "auto_furnace": "AUTO_FURNACE", "harvester": "HARVESTER", "electric_sprinkler": "ELECTRIC_SPRINKLER", "hopper": "HOPPER",
	"electric_door": "ELECTRIC_DOOR", "pressure_plate": "PRESSURE_PLATE", "electric_rails": "ELECTRIC_RAILS", "shock_trap": "SHOCK_TRAP", "calling_stone": "CALLING_STONE", "portal": "PORTAL",
	"trading_post": "TRADING_POST", "boat_landing": "BOAT_LANDING",
	"harbour": "HARBOUR", "market": "MARKET", "great_hall": "GREAT_HALL", "lighthouse": "LIGHTHOUSE"}
## With the walls, doors and floors of every wood and stone added.
static var PIECES: Dictionary = _all_pieces()
## Hits to break each piece by hand, so one stray swing doesn't wreck a base.
const HITS := {"campfire": 2, "leanto": 3, "wall": 4, "door": 4, "floor": 3, "bed": 3, "storage": 3,
	"furnace": 5, "torch": 2, "anvil": 5, "stepping_stones": 2, "boardwalk": 2, "dock": 2, "cobbles": 2, "bricks": 2, "ladder": 2, "stairs": 3, "rope": 2, "bridge": 4, "mine_shaft": 5,
	"rails": 2, "mine_cart": 3, "chest_cart": 3, "lift": 5, "signpost": 2, "hen_house": 4, "goat_shed": 5, "trough": 3, "hive": 3, "cooking_pot": 3, "oven": 5, "drying_rack": 3,
	"scarecrow": 2, "sprinkler": 3, "large_sprinkler": 4, "settlement_banner": 6, "guard_tower": 7, "spike_trap": 3, "sticky_trap": 2, "auto_miner": 5, "sawmill": 5, "auto_furnace": 6, "harvester": 4, "electric_sprinkler": 3, "hopper": 3, "pressure_plate": 2, "electric_rails": 2, "shock_trap": 3, "calling_stone": 5, "portal": 6, "water_wheel": 5, "windmill": 6, "burner": 5, "solar_panel": 3, "battery": 4, "power_switch": 2, "electric_lamp": 2, "street_lamp": 3, "trading_post": 5, "boat_landing": 5, "harbour": 14, "market": 14, "great_hall": 14, "lighthouse": 14,
	"window": 3, "halfwall": 3, "fence": 2, "gate": 3, "pillar": 4, "staircase": 3,
	"table": 3, "counter": 3, "bench": 3, "chair": 2, "stool": 2, "bookshelf": 3, "cupboard": 3, "barrel": 3, "planter": 2, "lamp": 2}
const HAMMER_HITS := 2     # for anything it can build
const STONE_ROWS := [6, 14]   # of walls.png: stone and brick
const STONE_EXTRA := 3     # hits more than the same piece of wood takes
const STONE_PIECES: Array[String] = ["furnace", "oven", "anvil", "stepping_stones", "cobbles", "bricks", "rails", "mine_cart", "chest_cart", "lift", "sprinkler", "large_sprinkler", "spike_trap", "auto_miner", "auto_furnace", "harvester", "electric_sprinkler", "hopper", "pressure_plate", "electric_rails", "shock_trap", "burner", "solar_panel", "battery", "power_switch", "electric_lamp", "street_lamp", "calling_stone", "portal"]
const ROOM_LIMIT := 400    # tiles: a bigger space than this does not count as indoors
const WAKE_REACH := 8      # tiles searched around the bed for somewhere to stand

var _world: Node2D
var drag: BuildDrag
var hammer: Hammer
var stores: Stores
var changes := 0  # goes up whenever the map changes
var _edge := -1  # how much of the map there was when a search came to its end
var _rooms := {}  # cell -> the closed room it is in, or [], cleared whenever the map changes


func _init(world: Node2D) -> void:
	_world = world
	drag = BuildDrag.new(world)
	hammer = Hammer.new(world)
	stores = Stores.new(world)
	_world.tile_changed.connect(func(_cell: Vector2i, _old: int, _new: int) -> void:
		changes += 1
		_rooms.clear())


## Every piece: the basic ones, and those named by "piece" in data/tiles.json.
static func _all_pieces() -> Dictionary:
	var out := BASIC.duplicate()
	for tile in TileDefs.names():
		var id: String = TileDefs.get_def(TileDefs.id_of(tile)).get("piece", "")
		if id != "":
			out[id] = tile
	return out


## A birch wall is as strong as an oak one, a stone wall stronger. The last word says what it is.
static func _hits(id: String) -> int:
	if HITS.has(id):
		return int(HITS[id])
	return int(HITS[id.get_slice("_", id.get_slice_count("_") - 1)]) + (STONE_EXTRA if _is_masonry(id) else 0)


## Of stone or brick: "masonry" in tiles.json, and the walls in STONE_ROWS.
static func _is_masonry(id: String) -> bool:
	var def := TileDefs.get_def(TileDefs.id_of(PIECES[id]))
	var art: Dictionary = def.get("object", {})
	return def.get("masonry", false) or (art.get("sheet", "") == "walls" and int(art["row"]) >= STONE_ROWS[0] and int(art["row"]) <= STONE_ROWS[1])


# --- Choosing and placing -----------------------------------------------------

func held() -> Array[String]:
	var out: Array[String] = []
	for id in ItemDefs.order():
		if PIECES.has(id) and _world.inventory.count(id) > 0:
			out.append(id)
	return out


## Floors and paths: they lie flat, and other pieces can stand on them.
static func is_cover(id: String) -> bool:
	return PIECES.has(id) and WorldData.slot_of(TileDefs.id_of(PIECES[id])) == WorldData.COVER


## Wires and conveyors: they lie beside the map and are laid in lines.
static func is_line(id: String) -> bool:
	return id == Power.WIRE or id == Machines.BELT


func line(id: String) -> Node2D:
	return _world.machines if id == Machines.BELT else _world.power


## Where this piece goes when you point at `cell`. A ladder finds the edge right beside it,
## from above or below.
func spot_for(id: String, cell: Vector2i) -> Vector2i:
	if is_climb(id) and not _world.heights.can_climb(cell, id == "stairs"):
		if can_place(id, _world.heights.foot(cell)):
			return _world.heights.foot(cell)
		for step: Vector2i in _world.DIRS4:
			var down: Vector2i = _world.heights.edge_way(cell + step)
			var edge: Vector2i = _world.heights.foot(cell + step)
			if (down == -step or (down == step and _world.heights.is_face(edge))) and can_place(id, edge):
				return edge
	return cell


## Ladders and stairs only go on the edge of a hill.
static func is_climb(id: String) -> bool:
	return PIECES.has(id) and TileDefs.get_def(TileDefs.id_of(PIECES[id])).has("climb")


## The piece that gets placed: the chosen one while you still have it, otherwise the first you carry.
func choice() -> String:
	if hammer.is_held():
		return hammer.piece()
	var pieces := held()
	if pieces.has(GameState.build_choice):
		return GameState.build_choice
	return pieces[0] if not pieces.is_empty() else ""


## V: the next piece you carry.
func cycle() -> void:
	if _world.is_over():
		return
	var pieces := held()
	if pieces.is_empty():
		_world.hud.toast("Nothing to place")
		return
	GameState.build_choice = pieces[(pieces.find(choice()) + 1) % pieces.size()]
	_world.hud.toast("Placing: %s" % ItemDefs.display_name(GameState.build_choice))


## Q: puts the chosen piece on the tile you face.
func place() -> void:
	if is_line(_world.inventory.held()):
		line(_world.inventory.held()).place(_world.target_cell())
		return
	var id := choice()
	if id == "":
		_world.hud.toast("Nothing to place")
		return
	if id in Hammer.WHOLE:
		if id in [Hammer.STOREY, Hammer.CELLAR]:
			_world.controls.secondary()
		elif drag.start(id, _world.target_cell()):
			drag.finish()
		return
	if id == "bridge":
		_world.bridges.build(_world.target_cell())
		return
	if Roofs.is_roof(id):
		_world.roofs.put_on(id, _world.target_cell())
		return
	var wall: Vector2i = _world.hangings.aimed()
	if Hangings.can_hang(id) and (wall != Hangings.NONE or id != Hangings.TORCH):
		_world.hangings.put_on(id, wall)
		return
	var cell := spot_for(id, _world.target_cell())
	if not can_place(id, cell):
		_world.hud.toast(why_not(id, cell), 1.6)
		return
	if hammer.stock(id) <= 0:
		_world.hud.toast(hammer.short_of(id), 1.6)
		return
	GameState.build_choice = id  # keep placing the same thing
	drag.note([put(id, cell)])
	_world.effects.puff(cell)
	_world.effects.pop(_world._chunks.objects.get(cell))
	_world.audio.play("chop")
	if id == "bed":
		GameState.bed = cell
		_world.hud.toast("No second chances in hardcore" if GameState.hardcore else "You will wake here", 2.0)
	else:
		_world.hud.toast("Placed %s" % ItemDefs.display_name(id))


## Puts a piece down and takes its price out of your bag. Returns what is needed to take it back.
func put(id: String, cell: Vector2i) -> Dictionary:
	if is_line(id):
		return line(id).lay(cell)
	if Storeys.is_stairs(id):
		return _world.storeys.put_stairs(id, cell)
	var before: Array = _world.data.at(cell) if not _world.storeys.is_gap(cell) else []
	var old := ""
	if replaces(id, cell) or (is_cover(id) and _world.cover_at(cell) != WorldData.NOTHING):
		old = piece_at(cell)  # the old wall, floor or path makes room
	var paid := hammer.pay(id)
	var gave := {} if old == "" or Crafting.costless else Hammer.worth(old)
	keep(gave, cell)
	_world.effects.clear(cell)  # hits on a floor don't carry over to what stands on it
	if Furniture.turns(TileDefs.id_of(PIECES[id])) and _world.furniture.next != Furniture.BY_ITSELF:
		GameState.turned[cell] = _world.furniture.next
	_world.set_tile(cell, TileDefs.id_of(PIECES[id]))
	return {"id": id, "cell": cell, "old": old, "before": before, "after": _world.data.at(cell), "paid": paid, "gave": gave}


## A cell as it was before, when a piece is taken back.
func restore(cell: Vector2i, place: Array) -> void:
	GameState.storage.erase(cell)
	if place.is_empty():   # there was only air
		_world.set_tile(cell, _world.original_tile(cell))
	else:
		_world.set_place(cell, place)
	if GameState.bed == cell:
		_choose_other_bed()


## Into your bag, or on the ground when it is full. What came out of a chest goes back there.
func keep(things: Dictionary, cell: Vector2i) -> void:
	if things.has(Stores.CHESTS):
		things = things.duplicate()
		var over := stores.put_back(things[Stores.CHESTS])
		things.erase(Stores.CHESTS)
		for id: String in over:
			things[id] = int(things.get(id, 0)) + int(over[id])
	for id: String in things:
		var fits := mini(int(things[id]), _world.drops.room(id))
		if fits > 0:
			_world.inventory.add(id, fits)
		if fits < int(things[id]):
			_give({id: int(things[id]) - fits}, cell)


## True if this wall, window or door can take the place of the one that stands there, or this
## fence or gate of another. You get the old one back.
func replaces(id: String, cell: Vector2i) -> bool:
	if _world.storeys.is_gap(cell):
		return false
	var type: int = _world.get_tile(cell)
	var there := TileDefs.get_def(type)
	var mine := TileDefs.get_def(TileDefs.id_of(PIECES[id]))
	if type == TileDefs.id_of(PIECES[id]) or not there.get("built", false):
		return false
	if there.get("connects", false) and mine.get("half", false):   # lower a wall, unless it carries something
		return not there.has("door") and _world.storeys.keeps(cell, id) == ""
	if there.get("half", false) and mine.get("connects", false):   # or raise it again
		return true
	return ["connects", "fence"].any(func(kind: String) -> bool: return there.get(kind, false) and mine.get(kind, false))


## A wall you look over.
static func is_half(id: String) -> bool:
	return PIECES.has(id) and TileDefs.get_def(TileDefs.id_of(PIECES[id])).get("half", false)


## Open ground (or your own floor), with nobody standing on it. Or a wall that makes room.
func can_place(id: String, cell: Vector2i) -> bool:
	return why_not(id, cell) == ""


const NOT_IN_DUNGEONS := "Nothing but a torch holds in a dungeon"


## "" if it can go there, otherwise what is in the way, in words you can act on.
func why_not(id: String, cell: Vector2i) -> String:
	if Levels.is_dungeon(cell) and id != "torch" and not GameState.creative:
		return NOT_IN_DUNGEONS
	if is_line(id):
		return line(id).line_problem(cell)
	if PIECES.has(id) and not is_cover(id) and GameState.belts.has(_world.heights.real(cell)):
		return "Take up the conveyor first"
	if _theirs(id, cell):
		return Homes.THEIRS
	if Keeping.TILES.has(id) and Levels.of(cell) != 0:
		return "It belongs under the open sky"
	if id == Settlement.PIECE and _world.settlement.problem(cell) != "":
		return _world.settlement.problem(cell)
	if Works.TILES.has(id):
		return _world.works.spot_problem(id, cell)
	if _world.works.at(cell) != Works.NONE:
		return "The %s stands here" % String(Works.def(_world.works.piece_at(cell))["name"]).to_lower()
	if id == Docks.ITEM:
		return Docks.problem(_world, cell)
	if PIECES.has(id) and TileDefs.get_def(TileDefs.id_of(PIECES[id])).has("power"):
		var why: String = _world.power.problem(id, cell)
		if why != "" or id == "water_wheel":
			return why
	if Docks.is_dock(_world, cell) and Docks.holds(id) != "":
		return Docks.holds(id)
	if id == "boat_landing" and _world.trade.landing_problem(cell) != "":
		return _world.trade.landing_problem(cell)
	if id == "mine_shaft" and _world.caves.shaft_problem(cell) != "":
		return _world.caves.shaft_problem(cell)
	if id == "portal" and Portals.problem(cell) != "":
		return Portals.problem(cell)
	if id == "lift":
		if _world.lifts.problem(cell) != "":
			return _world.lifts.problem(cell)
		if _world.lifts.goes_deeper(cell):
			return ""
	if id in ["rails", "electric_rails", "mine_cart", "chest_cart"] and _world.carts.problem(id, cell) != "":
		return _world.carts.problem(id, cell)
	if _world.storeys.is_gap(cell):
		if not is_cover(id):
			return "There is no floor here. Lay one first"
		return _world.storeys.floor_problem(cell) if not id in ["stepping_stones", "boardwalk", "cobbles"] else "Paths belong on the ground"
	if _world.farm.crop_at(cell) != "":
		return "Something grows here"
	if _fits(id, cell):
		return _world.storeys.stairs_problem(cell, id) if Storeys.is_stairs(id) else ""
	if is_climb(id):
		return "Point at the edge of a hill"
	if id == "bridge":
		return _world.bridges.plan(cell).why
	if not is_free(cell) and not is_cover(id):
		return "You stand in the way" if _world.world_to_cell(_world.player.position) == cell else "Someone is in the way"
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if piece_at(cell) == id or (is_cover(id) and _world.cover_at(cell) == TileDefs.id_of(PIECES[id])):
		return "That is there already"
	if def.has("chasm") or def.has("span"):
		return "Not on a bridge" if def.has("span") else "Nothing holds here. A bridge gets you across"
	if type == _world.T.WATER or def.get("terrain", 1) == 0:
		return "Not on water"
	if _world.heights.is_slope(cell) or _world.heights.is_edge(cell):
		return "Not on a slope or an edge"
	if def.has("dig"):
		return "Fill the hole first"
	if def.has("harvest"):
		return "Clear what grows or lies there first"
	return "Something is in the way" if def.get("built", false) else "Can't place that here"


## Would it take the place of something in the home of someone else?
func _theirs(id: String, cell: Vector2i) -> bool:
	return (is_cover(id) or replaces(id, cell)) and _world.landmarks.homes.is_theirs(cell)


func _fits(id: String, cell: Vector2i) -> bool:
	if id == "bridge":
		return _world.bridges.plan(cell).why == ""
	if replaces(id, cell):
		return is_free(cell)
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if not def["walkable"] or def.has("bridge") or def.has("span") or def.has("steps") or def.has("well") or def.has("hazard") or def.has("trap") or TileDefs.is_door(type) or _world.landmarks.blocks(cell) or def.has("climb") \
			or (not _world.heights.can_climb(cell, id == "stairs") if is_climb(id) else _world.heights.is_slope(cell)):
		return false
	if is_climb(id) and _world.inside.is_dug(Levels.on(cell, _world.heights.at(cell))):
		return false
	if is_climb(id) and not _world.heights.climb_room(cell, id == "stairs").all(func(low: Vector2i) -> bool: return _world.is_open(low)):
		return false
	if is_cover(id):  # it goes under your feet
		return type != TileDefs.id_of(PIECES[id]) and not def.has("dig")
	return is_free(cell)


## Nobody stands there.
func is_free(cell: Vector2i) -> bool:
	if _world.world_to_cell(_world.player.position) == cell:
		return false
	for creature: Node2D in _world.creatures() + _world.keeping.pets():
		if _world.cell_of(creature) == cell:
			return false
	return true


# --- Breaking -----------------------------------------------------------------

## One hit on the piece on a cell. The last hit breaks it. Does nothing to anything else.
## `quiet` leaves out the messages about why it did not work.
func strike(cell: Vector2i, quiet: bool = false) -> void:
	cell = _world.heights.climb_at(cell)
	if _world.landmarks.homes.forbids(cell) or _world.works.hit(cell):
		return
	if _world.works.at(cell) != Works.NONE:
		cell = _world.works.at(cell)
	if not quiet and _world.hangings.strike(cell):
		return
	var id := piece_at(cell)
	if id == "":
		return
	var why := ""
	if not GameState.storage.get(cell, {}).is_empty():
		why = "Empty the chest first" if id == "storage" else "Empty it first"
	elif id == "bridge" and _world.bridges.is_used(_world.bridges.whole(cell)):
		why = "Someone is on it"
	elif id == Docks.ITEM and not is_free(cell):
		why = "Someone stands on it"
	elif _world.world_to_cell(_world.player.position) == cell and not is_cover(id):
		why = "Step out of it first"
	else:
		why = _world.storeys.keeps(cell, id)
	if why != "":
		if not quiet:
			_world.hud.toast(why)
		return
	if _world.effects.strike(cell, hits_needed(id)):
		if id == "bridge":
			_world.bridges.take_down(cell)
		else:
			_take_back(cell, id)
	else:
		_world.audio.play(best_tool(id))


## The right tool needs fewer hits, but never only one: an axe for wood, a pickaxe for stone.
func hits_needed(id: String) -> int:
	if hammer.is_held() and not Hammer.parts(id).is_empty():
		return HAMMER_HITS
	return maxi(2, _hits(id) - mini(3, ItemDefs.tool_bonus(best_tool(id), _world.inventory)))


func best_tool(id: String) -> String:
	if Roofs.is_roof(id):
		return Roofs.best_tool(id)
	return "mine" if id in STONE_PIECES or (PIECES.has(id) and _is_masonry(id)) else "chop"


## Removes a piece, puts back what was under it and returns the item.
func _take_back(cell: Vector2i, id: String) -> void:
	GameState.storage.erase(cell)
	_world.set_tile(cell, _world.data.below_top(cell))
	if Storeys.is_stairs(id):
		_world.storeys.close_well(cell)
	_world.effects.puff(cell)
	_world.audio.play(best_tool(id))
	_world.digging.pause()
	_give(Hammer.worth(id), cell)
	if GameState.bed == cell:
		_choose_other_bed()


## A creature broke it (siege.gd): half of what it was made of lies there.
func wreck(cell: Vector2i, id: String) -> void:
	_world.set_tile(cell, _world.data.below_top(cell))
	_world.effects.puff(cell)
	_world.audio.play("mine")
	var things := Hammer.worth(id)
	for raw: String in things:
		things[raw] = int(things[raw]) / 2
	if things.values().any(func(many: int) -> bool: return many > 0):
		_give(things, cell)


func _give(things: Dictionary, cell: Vector2i) -> void:
	_world._gathering.give(things.keys().map(func(id: String) -> Dictionary:
		return {"item": id, "min": things[id], "max": things[id]}), _world.cell_to_world(cell))


## The item id of the placed piece on a cell, or "".
func piece_at(cell: Vector2i) -> String:
	if _world.storeys.is_gap(cell):
		return ""
	if _world.works.at(cell) != Works.NONE:
		return _world.works.piece_at(cell)
	var type: int = _world.get_tile(_world.heights.climb_at(cell))
	if Bridges.is_deck(type) or Bridges.is_span(type):
		return "bridge"
	for id: String in PIECES:
		if TileDefs.id_of(PIECES[id]) == type:
			return id
	return "electric_door" if type == TileDefs.id_of("ELECTRIC_DOOR_OPEN") else ""


func _choose_other_bed() -> void:
	GameState.bed = GameState.NO_BED
	var bed := TileDefs.id_of("BED")
	for cell: Vector2i in GameState.places:
		if GameState.places[cell][WorldData.OBJECT] == bed and _world.landmarks.homes.owner_of(cell).is_empty() and _world.settlers.sleeper(cell) == "":
			GameState.bed = cell


# --- Using --------------------------------------------------------------------

## Use on something you built. Returns true if there was something to do.
func interact(cell: Vector2i) -> bool:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	if def.has("seat"):
		_world.furniture.sit(cell)
		return true
	if def.has("claim"):
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.settlement_menu.open(_world.heights.real(cell))
		return true
	if def.has("sign"):
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.hud.toast(_world.landmarks.villages.directions(cell), 5.0)
		return true
	if def.has("cart") and not def.has("holds"):
		_world.carts.board(cell)
		return true
	if (def.has("holds") or type == _world.T.BED) and _world.landmarks.homes.forbids(cell):
		return true
	if def.has("holds"):
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.storage_menu.open_chest(cell)
		return true
	if type == _world.T.ANVIL:
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.forge_menu.set_open(true)
		return true
	if type == _world.T.BED and _world.settlers.sleeper(cell) != "":
		_world.hud.toast("This is where %s sleeps" % _world.settlers.sleeper(cell))
		return true
	if type == _world.T.BED:
		GameState.bed = cell
		if not _world.sleeping.start() and not _world.sleeping.asleep:
			_world.effects.use("sleep", "")
			_world.hud.toast(_world.sleeping.why_not() if GameState.hardcore
				else "You will wake here. " + _world.sleeping.why_not(), 3.0)
		return true
	return false


## A walkable spot to wake up on, next to the bed. Vector2.ZERO if there is none.
func wake_position() -> Vector2:
	if not GameState.has_bed():
		return Vector2.ZERO
	# breadth first, so a bed in a room wakes you inside that room
	var queue: Array[Vector2i] = [GameState.bed]
	var seen := {GameState.bed: true}
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		var type: int = _world.get_tile(cell)
		var pos: Vector2 = _world.cell_to_world(cell)
		if _world.is_open(cell) and not TileDefs.is_door(type) and not TileDefs.get_def(type).has("hazard"):
			return pos
		for step: Vector2i in _world.DIRS4:
			var next := cell + step
			var wall := is_wall(next)
			if not seen.has(next) and not wall and not _world.storeys.is_gap(next) and Vector2(next - GameState.bed).length() <= WAKE_REACH:
				seen[next] = true
				queue.append(next)
	return Vector2.ZERO


# --- Rooms --------------------------------------------------------------------

## True if walls, windows and doors close this cell into a space of at most ROOM_LIMIT tiles.
func is_enclosed(cell: Vector2i) -> bool:
	return not room(cell).is_empty()


## The tiles of the closed room that this cell is in, or none. Everyone shares the list: only
## read it. All that was looked at has the same answer, so it is worked out once.
func room(start: Vector2i) -> Array[Vector2i]:
	if _edge >= 0 and _world.map.loads != _edge:   # there is more land to look at now
		_rooms.clear()
		_edge = -1
	if not _rooms.has(start):
		var seen := {}
		var found := _find_room(start, seen)
		found.make_read_only()
		for cell: Vector2i in seen:
			_rooms[cell] = found
	return _rooms[start]


## Land that is not made yet counts as open, for as long as it isn't.
func _find_room(start: Vector2i, seen: Dictionary) -> Array[Vector2i]:
	seen[start] = true
	if is_wall(start):
		return []
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		for step: Vector2i in _world.DIRS4:
			var next: Vector2i = queue[i] + step
			if seen.has(next):
				continue
			if _world.map != null and not Levels.is_inside(next) and not _world.map.is_loaded(WorldMap.chunk_of(next)):
				_edge = _world.map.loads
				return []
			if is_wall(next):
				continue
			if _world.storeys.is_gap(next):   # an upper floor with a side open
				return []
			if queue.size() >= ROOM_LIMIT or _rooms.has(next):   # it goes on to a place that is open
				return []
			seen[next] = true
			queue.append(next)
		i += 1
	return queue


## A wall, window or door: what closes a room.
func is_wall(cell: Vector2i) -> bool:
	var def := TileDefs.get_def(_world.get_tile(cell))
	return def.get("connects", false) or (Levels.is_inside(cell) and def.get("rock", false))  # a room in a hill has walls of rock
