class_name Works
extends Node2D
## The great works of a town (3.0, D-144): harbour, market, town wall, great hall and lighthouse.
## You choose one on the page of the banner and put its plan down. Then the whole settlement
## carries materials out of the chests and builds, stage by stage; builders do most of it, everyone
## at work helps a little, and so does your hammer. It goes on while you are away, as all their work
## does. What each needs and gives: data/works.json. Pictures: tools/draw_works.py.
##
## GameState.works: cell (the middle of its foot; for the wall the banner) -> {"kind", "given"
## ({item id: how many}), "work"}. "why" says what it waits for and is not saved.

const NONE := Settlement.NONE
const WALL := "town_wall"
const SHEET := "res://assets/art/works.png"
const CELL := 160
const FOOT := 6                 # px below the foot in the picture
const TILES := {"harbour": "HARBOUR", "market": "MARKET", "great_hall": "GREAT_HALL", "lighthouse": "LIGHTHOUSE"}
const DONE := 3                 # column of works.png
const BARE := 4                 # only the ground, for one with "parts"
const SHORE := 3                # tiles of water a harbour needs beside it
const EDGE := 2                 # tiles between the wall and the end of the land
const LAMP := Vector2(12, -122) # of the lighthouse, from its foot
const BEAM := 420.0             # px
const TURN := 0.55              # radians a second
const LOOK := 1.0

static var _data := {}
static var _beam: Texture2D

var changes := 0

var _world: Node2D
var _pictures := {}             # cell -> Sprite2D
var _parts := {}                # cell -> the Sprite2Ds of a finished one you can walk about in
var _ground := {}               # tile -> cell of the work that stands on it
var _boxes := {}                # cell -> its solid Rect2s
var _rings := {}                # banner -> the cells of its wall, in order
var _lamps := {}                # cell of a lighthouse -> [glow, beam]
var _wait := 0.0
var _open: Array = []           # [banner, cell]: gaps in a wall where someone stood
var _traders := {}              # market -> the people there today
var _wares := {}                # [market, place] -> [day, what they remember]


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/works.json"))
	return _data


static func def(kind: String) -> Dictionary:
	for one: Dictionary in data()["works"]:
		if one["id"] == kind:
			return one
	return {}


## For what stands there after loading a game.
func restore() -> void:
	for cell: Vector2i in GameState.works:
		_stand(cell)


# --- What there is ----------------------------------------------------------------------------------

static func is_done(cell: Vector2i) -> bool:
	return GameState.works.has(cell) and float(GameState.works[cell]["work"]) >= float(def(GameState.works[cell]["kind"])["labour"])


## Where a work of this kind stands on the land of a settlement, or NONE.
static func find(town: Vector2i, kind: String) -> Vector2i:
	if not GameState.settlements.has(town):
		return NONE
	for cell: Vector2i in GameState.works:
		if GameState.works[cell]["kind"] == kind and (cell == town or Settlement.land(town).has_point(Levels.flat(cell))):
			return cell
	return NONE


## Is it there and finished?
static func has(town: Vector2i, kind: String) -> bool:
	return not GameState.works.is_empty() and is_done(find(town, kind))


## A number from data/works.json if the settlement has that work, otherwise `without`.
static func gift(town: Vector2i, kind: String, key: String, without: float) -> float:
	return float(data()["hall" if kind == "great_hall" else kind][key]) if has(town, kind) else without


static func count(town: Vector2i) -> int:
	return data()["works"].filter(func(one: Dictionary) -> bool: return has(town, one["id"])).size()


## The one being built: [cell, work], or [].
static func in_hand(town: Vector2i) -> Array:
	for cell: Vector2i in GameState.works:
		if not is_done(cell) and find(town, GameState.works[cell]["kind"]) == cell:
			return [cell, GameState.works[cell]]
	return []


## From 0 to 1.
static func progress(work: Dictionary) -> float:
	return clampf(float(work["work"]) / float(def(work["kind"])["labour"]), 0.0, 1.0)


static func stage(work: Dictionary) -> int:
	var far := progress(work)
	var from: Array = data()["stages"]
	return DONE if far >= 1.0 else 2 if far >= from[1] else 1 if far >= from[0] else 0


## How much of its materials is there, from 0 to 1.
static func supplied(work: Dictionary) -> float:
	var needs: Dictionary = def(work["kind"])["needs"]
	var all := 0
	var given := 0
	for id: String in needs:
		all += int(needs[id])
		given += int(work["given"].get(id, 0))
	return float(given) / all


static func missing(work: Dictionary) -> Dictionary:
	var out := {}
	var needs: Dictionary = def(work["kind"])["needs"]
	for id: String in needs:
		var left := int(needs[id]) - int(work["given"].get(id, 0))
		if left > 0:
			out[id] = left
	return out


## Any log will do for wood, any stone for stone, any cloth for cloth.
static func takes(id: String) -> Array:
	return Crafting.members("cloth" if id == "cotton_cloth" else id)


## The work whose ground a tile is part of, or NONE.
func at(cell: Vector2i) -> Vector2i:
	return _ground.get(cell, NONE)


## The item of the work on a cell, or "".
func piece_at(cell: Vector2i) -> String:
	var spot := at(cell)
	return GameState.works[spot]["kind"] if spot != NONE else ""


# --- Putting one down ------------------------------------------------------------------------------

## Why a settlement can't begin this one now, or "".
func problem(town: Vector2i, kind: String) -> String:
	if GameState.settlements[town]["rank"] < int(data()["from_rank"]):
		return "Great works begin with a town"
	if find(town, kind) != NONE:
		return "It has one already"
	var other := in_hand(town)
	if not other.is_empty():
		return "Finish the %s first" % String(def(other[1]["kind"])["name"]).to_lower()
	return ""


## The tiles it would stand on.
static func ground_of(kind: String, cell: Vector2i) -> Array[Vector2i]:
	var size: Array = def(kind)["size"]
	var out: Array[Vector2i] = []
	for y in range(1 - int(size[1]), 1):
		for x in range(-int(size[0]) / 2, int(size[0]) / 2 + 1):
			out.append(cell + Vector2i(x, y))
	return out


## Why it can't stand here, or "". For building.gd.
func spot_problem(kind: String, cell: Vector2i) -> String:
	var town := Settlement.at(cell)
	if Levels.of(cell) != 0 or town == NONE:
		return "It belongs on the land of your town"
	var why := problem(town, kind)
	if why != "":
		return why
	var ground := ground_of(kind, cell)
	var high: int = _world.heights.at(cell)
	var wide := "It needs %d x %d tiles of level ground. " % [int(def(kind)["size"][0]), int(def(kind)["size"][1])]
	for spot in ground:
		if not Settlement.land(town).has_point(spot):
			return "Not all of it is on your land"
		var type: int = _world.get_tile(spot)
		var there := TileDefs.get_def(type)
		if type == _world.T.WATER or int(there.get("terrain", 1)) == 0:
			return wide + "Here is water"
		if _world.heights.at(spot) != high or _world.heights.is_slope(spot) or _world.heights.is_edge(spot) or _world.heights.is_cliff(spot):
			return wide + "Here is a hill"
		if there.get("built", false) or _world.landmarks.blocks(spot) or _world.landmarks.is_solid_at(spot, _world.cell_to_world(spot)) or _ground.has(spot) or _world.farm.crop_at(spot) != "" \
				or GameState.roofs.has(spot) or there.has("dig") or there.has("chasm") or there.has("hazard"):
			return wide + "Something stands here"
		if not _world.building.is_free(spot):
			return "You stand in the way" if _world.world_to_cell(_world.player.position) == spot else "Someone is in the way"
	if kind == "harbour":
		var wet := {}
		for spot in ground:
			for step: Vector2i in _world.DIRS4:
				if _world.get_tile(spot + step) == _world.T.WATER:
					wet[spot + step] = true
		if wet.size() < SHORE:
			return "A harbour belongs right beside the water"
	return ""


func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	var kind := _kind_of(new)
	if kind != "" and not GameState.works.has(cell):
		_begin(cell, kind)
	elif kind == "" and GameState.works.has(cell) and (GameState.works[cell]["kind"] != WALL or not GameState.settlements.has(cell)):
		_take_down(cell)


static func _kind_of(tile: int) -> String:
	return TileDefs.get_def(tile).get("work", "")


func _begin(cell: Vector2i, kind: String) -> void:
	for spot in ground_of(kind, cell):   # trees and stones make room
		if spot != cell and not TileDefs.harvest(_world.get_tile(spot)).is_empty():
			_world.set_tile(spot, WorldData._bare(_world.get_tile(spot)))
	GameState.works[cell] = {"kind": kind, "given": {}, "work": 0.0}
	_stand(cell)
	changes += 1


## The wall needs no plan: it goes round the land by itself.
func begin_wall(town: Vector2i) -> void:
	GameState.works[town] = {"kind": WALL, "given": {}, "work": 0.0, "reach": Settlement.reach(town)}
	_rings.erase(town)
	changes += 1


## What went into it comes back, also out of one that is finished.
func _take_down(cell: Vector2i) -> void:
	var work: Dictionary = GameState.works[cell]
	GameState.works.erase(cell)
	_fall(cell)
	changes += 1
	if work["kind"] != WALL:
		_world.building.keep(work["given"], cell)


# --- Building ------------------------------------------------------------------------------------------

## So much labour goes into what is being built. Returns "", or why it can't go on.
func labour(town: Vector2i, much: float) -> String:
	var now := in_hand(town)
	if now.is_empty():
		return "Nothing to build. Choose a great work on the page Works"
	var cell: Vector2i = now[0]
	var work: Dictionary = now[1]
	work["owed"] = float(work.get("owed", 0.0)) + much
	if work["owed"] >= 1.0:   # a load from the chests with every bit of work
		work["owed"] = fmod(work["owed"], 1.0)
		_supply(town, work)
	var before := stage(work)
	var most := float(def(work["kind"])["labour"]) * supplied(work)
	work["work"] = maxf(float(work["work"]), minf(most, float(work["work"]) + much))
	work["why"] = ""
	if work["work"] >= most - 0.001 and most < float(def(work["kind"])["labour"]):
		var short := missing(work)
		work["why"] = "Needs %s" % _list(short)
	if work["kind"] == WALL:
		_lay_wall(cell, work)
	elif stage(work) != before:
		_show(cell)
	if is_done(cell):
		_finish(town, cell)
	return work["why"]


static func _list(things: Dictionary) -> String:
	return " and ".join(things.keys().slice(0, 2).map(func(id: String) -> String: return "%d %s" % [things[id], word(id)]))


static func word(id: String) -> String:
	return {"wood": "wood", "stone": "stone", "cotton_cloth": "cloth"}.get(id, ItemDefs.display_name(id).to_lower())


## Takes one load of something that is missing out of the chests.
func _supply(town: Vector2i, work: Dictionary) -> void:
	var there: Dictionary = _world.settlers.stock(town)
	var short := missing(work)
	for id: String in short:
		for each: String in takes(id):
			var many := mini(mini(int(data()["bundle"]), short[id]), int(there.get(each, 0)))
			if many > 0 and _world.settlers.fetch(town, each, many):
				work["given"][id] = int(work["given"].get(id, 0)) + many
				return


## What you carry goes into it. Returns how many pieces that were.
func give(cell: Vector2i) -> int:
	var work: Dictionary = GameState.works[cell]
	var short := missing(work)
	var gave := 0
	for id: String in short:
		var left: int = short[id]
		for each: String in takes(id):
			var many: int = left if Crafting.costless else mini(left, _world.inventory.count(each))
			if many > 0:
				if not Crafting.costless:
					_world.inventory.remove(each, many)
				left -= many
				gave += many
				work["given"][id] = int(work["given"].get(id, 0)) + many
	if gave > 0:
		work["why"] = ""
		changes += 1
	return gave


## Your hammer on something unfinished. False if this isn't one.
func hit(cell: Vector2i) -> bool:
	var spot := at(cell)
	if spot == NONE or is_done(spot) or not _world.building.hammer.is_held():
		return false
	var town := Settlement.at(spot)
	if town == NONE:
		_world.hud.toast("It isn't on the land of a settlement any more")
		return true
	var why := labour(town, float(data()["hammer"]))
	_world.audio.play("chop")
	_world.effects.puff(cell)
	if GameState.works.has(spot) and not is_done(spot):
		_world.hud.toast(why if why != "" else "%s: %d%%" % [def(GameState.works[spot]["kind"])["name"], roundi(progress(GameState.works[spot]) * 100.0)], 1.5)
	return true


## Right click: the page about it.
func use(cell: Vector2i) -> bool:
	var spot := at(cell)
	if spot == NONE or _world.player.boating:
		return false
	var town := Settlement.at(spot)
	if town == NONE:
		_world.hud.toast("It isn't on the land of a settlement any more")
	else:
		_world.settlement_menu.open_work(town, cell, GameState.works[spot]["kind"])
	return true


func _finish(town: Vector2i, cell: Vector2i) -> void:
	var kind: String = GameState.works[cell]["kind"]
	var one: Dictionary = GameState.settlements[town]
	one["projects"] = maxi(int(one["projects"]), count(town))
	changes += 1
	_show(cell)
	_light(cell)
	_world.settlement.look(town)
	_world.audio.play("chime")
	_world.hud.discovered(Icons.texture(kind), "%s has a %s now!" % [one["name"], String(def(kind)["name"]).to_lower()])
	_world.hud.toast(def(kind)["how"], 6.0)
	if kind == "lighthouse" and _world.minimap != null:
		_world.minimap.reveal_ring(Levels.flat(cell), 0.0, float(data()["lighthouse"]["map"]))


# --- The town wall -----------------------------------------------------------------------------------------

## As far as the land reached when the wall was begun: a city keeps the wall of the town it was.
static func walled_land(town: Vector2i) -> Rect2i:
	var far := int(GameState.works[town].get("reach", Settlement.reach(town))) - EDGE
	return Rect2i(Levels.flat(town) - Vector2i(far, far), Vector2i.ONE * (far * 2 + 1))


## The cells of the wall, from the gate in the south all the way round.
static func ring_of(town: Vector2i) -> Array[Vector2i]:
	var box := walled_land(town)
	var out: Array[Vector2i] = []
	var a := box.position
	var b := box.end - Vector2i.ONE
	for x in range(a.x, b.x + 1):
		out.append(Vector2i(x, b.y))
	for y in range(b.y - 1, a.y - 1, -1):
		out.append(Vector2i(b.x, y))
	for x in range(b.x - 1, a.x - 1, -1):
		out.append(Vector2i(x, a.y))
	for y in range(a.y + 1, b.y):
		out.append(Vector2i(a.x, y))
	return out


func _lay_wall(town: Vector2i, work: Dictionary) -> void:
	if not _rings.has(town):
		_rings[town] = ring_of(town)
		work["laid"] = int(work.get("laid", 0))
	var ring: Array = _rings[town]
	var until := roundi(progress(work) * ring.size())
	while int(work["laid"]) < until:
		if not _lay_one(town, ring[work["laid"]]):
			_open.append([town, ring[work["laid"]]])
		work["laid"] += 1
	if work["laid"] >= ring.size():
		_put_towers(town)


## False if someone stands there: it is tried again later.
func _lay_one(town: Vector2i, cell: Vector2i) -> bool:
	if _world.map != null:
		_world.map.ensure(cell)
	var type: int = _world.get_tile(cell)
	var there := TileDefs.get_def(type)
	var path: bool = _world.cover_at(cell) != WorldData.NOTHING or _world.landmarks.roads.cells.has(cell)
	var middle := Levels.flat(town)
	if type == _world.T.WATER or int(there.get("terrain", 1)) == 0 or _world.heights.is_slope(cell) or _world.heights.is_cliff(cell) or _world.heights.is_edge(cell) \
			or _world.landmarks.blocks(cell) or _ground.has(cell) or _world.landmarks.homes.is_theirs(cell):
		return true
	if there.get("built", false) and WorldData.slot_of(type) == WorldData.OBJECT:
		return true
	if there.has("dig") or there.has("chasm") or there.has("span") or there.has("well"):
		return true
	if not _world.building.is_free(cell):
		return false
	if not TileDefs.harvest(type).is_empty() or not there["walkable"]:
		_world.set_tile(cell, WorldData._bare(type))
	var gate := path or cell.x == middle.x or cell.y == middle.y
	_world.set_tile(cell, TileDefs.id_of("GRANITE_DOOR" if gate else "GRANITE_WALL"))
	return true


## One inside each corner, with arrows.
func _put_towers(town: Vector2i) -> void:
	var box := walled_land(town).grow(-2)
	for corner: Vector2i in [box.position, Vector2i(box.end.x - 1, box.position.y), box.end - Vector2i.ONE, Vector2i(box.position.x, box.end.y - 1)]:
		if _world.map != null:
			_world.map.ensure(corner)
		for step: Vector2i in [Vector2i.ZERO] + _world.DIRS4:
			if _world.building.can_place("guard_tower", corner + step):
				_world.set_tile(corner + step, TileDefs.id_of("GUARD_TOWER"))
				_world.defence.load_up(corner + step, 1000)
				break


# --- Pictures ----------------------------------------------------------------------------------------------

func _stand(cell: Vector2i) -> void:
	var kind: String = GameState.works[cell]["kind"]
	if kind == WALL:
		return
	for spot in ground_of(kind, cell):
		_ground[spot] = cell
	var foot := _foot(cell)
	var s := Sprite2D.new()
	s.texture = load(SHEET)
	s.region_enabled = true
	s.position = foot - Vector2(0, 2)
	s.offset = Vector2(0, 2 + FOOT - CELL / 2.0)
	s.visible = _world.level == 0
	_world.add_child(s)
	_pictures[cell] = s
	_show(cell)
	_light(cell)


func _fall(cell: Vector2i) -> void:
	for spot: Vector2i in _ground.keys():
		if _ground[spot] == cell:
			_ground.erase(spot)
	_open_up(cell)
	if _pictures.has(cell):
		(_pictures[cell] as Node).queue_free()   # and its lamp
		_pictures.erase(cell)
	for old: Node in _parts.get(cell, []):
		old.queue_free()
	_parts.erase(cell)
	_lamps.erase(cell)
	for one: Variant in _traders.get(cell, []):
		if is_instance_valid(one):
			one.queue_free()
	_traders.erase(cell)


## The middle of its front edge, in the world.
func _foot(cell: Vector2i) -> Vector2:
	return _world.cell_to_world(cell) + Vector2(0, 8)


func _show(cell: Vector2i) -> void:
	if not _pictures.has(cell):
		return
	var work: Dictionary = GameState.works[cell]
	var about := def(work["kind"])
	var row := int(about["row"]) * CELL
	var s: Sprite2D = _pictures[cell]
	var apart: bool = about.has("parts") and stage(work) == DONE
	s.region_rect = Rect2((BARE if apart else stage(work)) * CELL, row, CELL, CELL)
	s.z_index = -1 if apart else 0
	_close_off(cell, about["solid"] if stage(work) == DONE else [[-int(about["size"][0]) * 8 + 1, -int(about["size"][1]) * 16 + 4, int(about["size"][0]) * 16 - 2, int(about["size"][1]) * 16 - 6]])
	for old: Node in _parts.get(cell, []):
		old.queue_free()
	_parts.erase(cell)
	if not apart:
		return
	_parts[cell] = []
	for part: Array in about["parts"]:   # [left, top, right, bottom, foot] in its cell of the sheet
		var one := Sprite2D.new()
		one.texture = s.texture
		one.region_enabled = true
		one.region_rect = Rect2(DONE * CELL + part[0], row + part[1], part[2] - part[0], part[3] - part[1])
		one.position = _foot(cell) + Vector2((part[0] + part[2]) / 2.0 - CELL / 2.0, float(part[4]))
		one.offset = Vector2(0, (part[1] + part[3]) / 2.0 - CELL + FOOT - float(part[4]))
		one.visible = _world.level == 0
		_world.add_child(one)
		_parts[cell].append(one)


## Nobody walks through these boxes: [left, top, wide, deep] from its foot.
func _close_off(cell: Vector2i, boxes: Array) -> void:
	_open_up(cell)
	_boxes[cell] = []
	for box: Array in boxes:
		var solid := Rect2(_foot(cell) + Vector2(box[0], box[1]), Vector2(box[2], box[3]))
		_boxes[cell].append(solid)
		_world.landmarks.add_solid(solid)


func _open_up(cell: Vector2i) -> void:
	for solid: Rect2 in _boxes.get(cell, []):
		_world.landmarks.remove_solid(solid)
	_boxes.erase(cell)


## [picture, cell] each, for the pointer (aim.gd).
func pictures() -> Array:
	var out := []
	for cell: Vector2i in _pictures:
		for s: Sprite2D in _parts.get(cell, [_pictures[cell]]):
			out.append([s, cell])
	return out


## The tile of it that is closest to someone.
func closest(cell: Vector2i, from: Vector2i) -> Vector2i:
	var best := cell
	for spot in ground_of(GameState.works[cell]["kind"], cell):
		if (spot - from).length_squared() < (best - from).length_squared():
			best = spot
	return best


func show_level(level: int) -> void:
	for s in _all():
		s.visible = level == 0


func _all() -> Array:
	var out := _pictures.values()
	for parts: Array in _parts.values():
		out += parts
	return out


## A lighthouse shines: a glow at the top and two beams that go round.
func _light(cell: Vector2i) -> void:
	if GameState.works[cell]["kind"] != "lighthouse" or not is_done(cell) or _lamps.has(cell) or _world.lights == null or not _pictures.has(cell):
		return
	var glow: PointLight2D = _world.lights.make_light(150.0, 1.0, Color(1.0, 0.86, 0.6))
	glow.position = LAMP
	var beam := make_beam()
	beam.position = Vector2(LAMP.x, -30)
	for light: PointLight2D in [glow, beam]:
		(_pictures[cell] as Node2D).add_child(light)
	_lamps[cell] = [glow, beam]


## Two beams from one lamp, which process() or beacons.gd turn.
static func make_beam() -> PointLight2D:
	var beam := PointLight2D.new()
	beam.texture = _make_beam()
	beam.texture_scale = BEAM * 2.0 / beam.texture.get_width()
	beam.color = Color(1.0, 0.92, 0.72)
	return beam


static func _make_beam() -> Texture2D:
	if _beam == null:
		var wide := 192
		var image := Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8)
		for y in wide:
			for x in wide:
				var to := Vector2(x + 0.5, y + 0.5) - Vector2(wide, wide) / 2.0
				var far := to.length() / (wide / 2.0)
				var off := absf(to.y) / maxf(3.0, absf(to.x))        # how far from the middle of the beam
				var strong := clampf(1.0 - off / 0.24, 0.0, 1.0) * clampf(1.0 - far, 0.0, 1.0)
				strong = strong * strong * (3.0 - 2.0 * strong)
				image.set_pixel(x, y, Color(strong, strong, strong, 1.0))
		_beam = ImageTexture.create_from_image(image)
	return _beam


func _process(delta: float) -> void:
	if GameState.works.is_empty():
		return
	var dark := CampfireLights.darkness(_world.clock.color)
	for cell: Vector2i in _lamps:
		var glow: PointLight2D = _lamps[cell][0]
		var beam: PointLight2D = _lamps[cell][1]
		glow.energy = 0.9 * dark
		beam.energy = 1.1 * dark
		beam.enabled = dark > 0.05
		beam.rotation += TURN * delta
	for s: Sprite2D in _all():   # you behind it
		if s.z_index < 0:
			continue
		var at_: Vector2 = _world.player.position
		var hides: bool = s.visible and s.position.y > at_.y and s.position.distance_to(at_) < 180.0 and _world.controls != null and _world.controls.aim.hides(s, at_)
		s.modulate.a = 0.45 if hides else 1.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK
		_open_markets()
		for i in range(_open.size() - 1, -1, -1):
			if not GameState.works.has(_open[i][0]) or _lay_one(_open[i][0], _open[i][1]):
				_open.remove_at(i)


## By night nothing appears here.
func is_lit(cell: Vector2i) -> bool:
	if GameState.works.is_empty() or Levels.of(cell) < 0:
		return false
	for spot: Vector2i in GameState.works:
		if GameState.works[spot]["kind"] == "lighthouse" and is_done(spot) and (Levels.flat(cell) - spot).length() <= float(data()["lighthouse"]["light"]):
			return true
	return false


# --- Market days ------------------------------------------------------------------------------------------------

## Traders are there by day while you are near. Their goods are fresh once a day.
func _open_markets() -> void:
	var hours: Dictionary = data()["market"]
	var open: bool = _world.clock.time > float(hours["from"]) and _world.clock.time < float(hours["to"])
	for cell: Vector2i in _pictures:
		if GameState.works[cell]["kind"] != "market" or not is_done(cell):
			continue
		var there: Array = _traders.get(cell, []).filter(func(one: Variant) -> bool: return is_instance_valid(one))
		var near: bool = _world.level == 0 and Levels.flat(_world.world_to_cell(_world.player.position)).distance_to(cell) < 40.0
		if not open or not near:
			for one: Person in there:
				if _world.talk_menu.one != one and _world.wayfarers.hidden(one.position):
					one.queue_free()
			_traders[cell] = there
			continue
		if there.size() < int(hours["traders"]) and _world.people.enabled and Homes.enabled and _world.wayfarers.dressed("market trader"):
			var place := 0
			for i in int(hours["traders"]):
				if not there.any(func(one: Person) -> bool: return one.get_meta("place", -1) == i):
					place = i
					break
			var one: Person = _world.wayfarers.stand_at("market trader", cell + Vector2i(-2 if place == 0 else 2, -2))
			one.set_meta("place", place)
			if _wares.get([cell, place], [-1])[0] == _world.clock.day:
				one.notes = _wares[[cell, place]][1]
			_wares[[cell, place]] = [_world.clock.day, one.notes]
			there.append(one)
		_traders[cell] = there


## What builders stand beside: the ground of the work, or the last tiles of the wall.
func where_to_build(town: Vector2i) -> Array:
	var now := in_hand(town)
	if now.is_empty():
		return []
	if now[1]["kind"] == WALL:
		var at_ := int(now[1].get("laid", 0))
		return ring_of(town).slice(maxi(0, at_ - 3), at_ + 3)
	return ground_of(now[1]["kind"], now[0]).filter(func(cell: Vector2i) -> bool: return cell.y == now[0].y or absi(cell.x - now[0].x) == int(def(now[1]["kind"])["size"][0]) / 2)


# --- Creative mode ------------------------------------------------------------------------------------------------

## What is being built is finished. Its name, or "".
func finish_now(town: Vector2i) -> String:
	var now := in_hand(town)
	if now.is_empty():
		return ""
	var work: Dictionary = now[1]
	work["given"] = def(work["kind"])["needs"].duplicate()
	labour(town, float(def(work["kind"])["labour"]))
	return def(work["kind"])["name"]


## A town with materials, and a plan in your bag for all it hasn't got.
func hand_out() -> String:
	var town: Vector2i = _world.settlement.mine()
	if town == NONE:
		return "Plant a settlement banner first (\"A camp around you\")"
	while GameState.settlements[town]["rank"] < Settlement.TOWN:
		_world.settlement.raise(town)
	for pair: Array in [["wood", 200], ["stone", 260], ["cotton_cloth", 40], ["glass", 40], ["iron_ingot", 30], ["copper_ingot", 30], ["rope", 30]]:
		_world.settlers.store(town, pair[0], pair[1])
	var many := 0
	for kind: String in TILES:
		if find(town, kind) == NONE and _world.inventory.count(kind) == 0 and _world.drops.room(kind) > 0:
			_world.inventory.add(kind, 1)
			many += 1
	return "%d plans are in your bag. Put one down, then \"Finish what is built\". The wall begins on the page Works" % many


# --- Saving ---------------------------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.works.keys().map(func(cell: Vector2i) -> Dictionary:
		var work: Dictionary = GameState.works[cell]
		return {"at": Levels.to_row(cell), "kind": work["kind"], "given": work["given"], "work": work["work"], "laid": int(work.get("laid", 0)), "reach": int(work.get("reach", 0))})


## After the changed tiles and the settlements. Every one that stands gets an entry.
static func from_rows(rows: Array) -> Dictionary:
	var out := {}
	for cell: Vector2i in GameState.places:
		var kind := _kind_of(int(GameState.places[cell][WorldData.OBJECT]))
		if kind != "":
			out[cell] = {"kind": kind, "given": {}, "work": 0.0}
	for row: Dictionary in rows:
		var cell := Levels.from_row(row["at"])
		var kind: String = row["kind"]
		if not (out.has(cell) and out[cell]["kind"] == kind) and not (kind == WALL and GameState.settlements.has(cell)):
			continue
		var given := {}
		for id: String in def(kind)["needs"]:
			var many := clampi(int(row["given"].get(id, 0)), 0, int(def(kind)["needs"][id]))
			if many > 0:
				given[id] = many
		out[cell] = {"kind": kind, "given": given, "work": clampf(float(row["work"]), 0.0, float(def(kind)["labour"])), "laid": maxi(0, int(row["laid"]))}
		if kind == WALL:
			out[cell]["reach"] = clampi(int(row.get("reach", 0)), int(Settlement.rank(Settlement.CAMP)["reach"]), int(Settlement.rank(Settlement.CITY)["reach"]))
	return out
