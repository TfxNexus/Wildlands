class_name SurfacePlaces
extends RefCounted
## Places between the villages and ruins (2.8, D-130): a windmill, a graveyard, a hot spring and so
## on, one in most areas of the map. What stands where and what it is for is in
## data/surface_places.json, the pictures come from tools/draw_surface_places.py. Everything about
## them follows from the seed; only the day one was used is saved (GameState.opened_chests).

const PATH := "res://data/surface_places.json"
const THINGS := "res://data/place_things.json"
const SHEET := "res://assets/art/surface_places.png"
const GEN := 17
const CRYPT := "old crypt"     # where the seed put a dungeon under the area (dungeon_generator.gd)
const PERCENT := 85
const TRIES := 280
const EDGE := 4
const STEP_USEC := 4000
const DOCK := 4                # tiles out over the water
const DOCK_LOOK := 10          # tiles from a spot to the water
const PATCHED: Array[String] = ["grassland", "forest", "swamp", "mountains", "beach"]   # where bare earth fits in
const MERCHANT := 900          # the number of the merchant's "home" among those of an area
const ROUND := 6               # days: how often a merchant comes by
const STAYS := 4               # of those
const NEAR := 24.0             # tiles: what moves is moving
const SEE := 8.0               # tiles: you notice where you are
const AWAY := 42.0             # tiles: well outside the view
const GUARDS_COME := 30.0
const GUARDS_FORGET := 64.0
const FAR_ENOUGH := 30.0       # tiles to a place that another one tells you of
const TICK := 0.5
const VIEW_STEP := 0.5         # tiles a frame
const FPS := {"windmill": 5.0, "campfire": 8.0, "cauldron": 7.0}
## Things that shine at night: how far (px), where, and the colour.
const LIGHTS := {
	"campfire": [74.0, Vector2(0, -10), Color(1.0, 0.78, 0.5)], "cauldron": [48.0, Vector2(0, -10), Color(0.75, 1.0, 0.6)],
	"lantern_post": [58.0, Vector2(7, -22), Color(1.0, 0.86, 0.55)], "lighthouse_white": [130.0, Vector2(0, -72), Color(1.0, 0.92, 0.7)],
	"wagon": [56.0, Vector2(-30, -28), Color(1.0, 0.86, 0.55)], "workshop": [70.0, Vector2(-15, -14), Color(1.0, 0.72, 0.45)],
	"windmill": [56.0, Vector2(0, -34), Color(1.0, 0.86, 0.55)], "witch_hut": [56.0, Vector2(12, -24), Color(0.8, 1.0, 0.6)],
	"shrine": [60.0, Vector2(0, -18), Color(1.0, 0.86, 0.55)], "fallen_star": [90.0, Vector2(0, -20), Color(0.8, 0.7, 1.0)],
	"fairy_stone": [70.0, Vector2(0, -16), Color(0.8, 0.8, 1.0)], "igloo": [44.0, Vector2(0, -4), Color(1.0, 0.8, 0.5)],
	"giant_seat": [80.0, Vector2(0, -44), Color(1.0, 0.75, 0.4)], "crypt_gate": [70.0, Vector2(0, -12), Color(0.72, 0.95, 0.6)], "toad_idol": [64.0, Vector2(0, -36), Color(0.5, 1.0, 0.85)], "crab_altar": [60.0, Vector2(0, -26), Color(0.75, 0.85, 1.0)],
	"spring_pool": [80.0, Vector2(0, -20), Color(0.6, 0.95, 1.0)],
}

static var _defs: Array = []
static var _things := {}

var _world: Node2D
var _marks: Landmarks
var _lands := {}       # area -> its main kind of land
var _tried := {}       # area -> how many spots of it were looked at so far
var _parts := {}       # site cell -> [[Sprite2D, its thing, travels], ...]
var _glows: Array = [] # PointLight2D
var _awake := {}       # site cell -> true: its guards have come
var _seen := {}        # site cell -> true: you know where you are
var _view := []        # [cell, tiles]: what you see from up there, a little more every frame
var _wait := 0.0
var _time := 0.0


func _init(world: Node2D, marks: Landmarks) -> void:
	_world = world
	_marks = marks


static func all() -> Array:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string(PATH))["places"]
	return _defs


static func ids() -> Array:
	return all().map(func(def: Dictionary) -> String: return def["id"])


static func def_of(id: String) -> Dictionary:
	for def: Dictionary in all():
		if def["id"] == id:
			return def
	return {}


static func thing(id: String) -> Dictionary:
	if _things.is_empty():
		_things = JSON.parse_string(FileAccess.get_file_as_string(THINGS))
	return _things[id]


## What you would recognise it by, for the creative panel.
static func picture(id: String) -> Texture2D:
	var at: Array = thing(def_of(id)["things"][0][0])["at"]
	var out := AtlasTexture.new()
	out.atlas = load(SHEET)
	out.region = Rect2(at[0], at[1], at[2], at[3])
	return out


# --- Finding a spot ----------------------------------------------------------------------------

## Decides which place this area has, a few thousandths of a second at a time: call it until it is
## true.
func plan(area: Vector2i) -> bool:
	var size := Landmarks.REGION * EndlessGenerator.CHUNK
	if not _tried.has(area):
		if not may_have(area):
			return true
		_tried[area] = 0
	var until := Time.get_ticks_usec() + STEP_USEC
	while _tried[area] < TRIES:
		if Time.get_ticks_usec() > until:
			return false
		var i: int = _tried[area]
		_tried[area] += 1
		var middle := area * size + Vector2i(9 + _roll(area, 10 + i * 2) % (size - 18), 9 + _roll(area, 11 + i * 2) % (size - 18))
		if not _marks._is_free(middle):
			continue
		var biome := _biome(middle)
		var first := i < TRIES * 5 / 6   # what belongs here, before anything else
		if first and biome != land_of(area):
			continue
		var def := def_of(which(area, biome, 0 if first else i % 5))
		if def.is_empty():
			continue
		var wide := Vector2i(def["size"][0], def["size"][1])
		var box := Rect2i(middle - wide / 2, wide)
		var dock := {}
		if def.has("dock"):
			dock = _find_dock(middle, wide)
			if dock.is_empty():
				continue
			box = dock["box"]
		var inside := box if dock.is_empty() else box.expand(dock["end"])
		if not Rect2i(area * size, Vector2i.ONE * size).grow(-EDGE).encloses(inside) or not _marks.homes._may_fit(box):
			continue
		if not _marks.homes._fits(box, biome):
			continue
		_settle(area, def, biome, box, dock)
		break
	_tried.erase(area)
	return true


func may_have(area: Vector2i) -> bool:
	return GameState.world_gen >= GEN and Homes.enabled and not _marks.villages.is_spot(area) and _roll(area, 0) % 100 < PERCENT


## The place for this land. Areas next to each other never get the same one from the same land.
func which(area: Vector2i, biome: String, other: int) -> String:
	if _world.map != null and _world.map.generator.dungeons().kind_in(area).get("from", -1) == 0 and biome in def_of(CRYPT)["lands"]:
		return CRYPT
	var here := all().filter(func(def: Dictionary) -> bool: return biome in def["lands"] and not def.has("dungeon") and int(def.get("gen", GEN)) <= GameState.world_gen)
	if here.is_empty():
		return ""
	# five or eight places in a land would repeat with the steps of older worlds
	var step := Vector2i(1, 3) if GameState.world_gen >= 19 else Vector2i(5, 3)
	return here[posmod(area.x * step.x + area.y * step.y + absi(_world.world_seed) % 1000 + other, here.size())]["id"]


## The kind of land there is most of in an area, from a few samples; "" if it is nearly all water.
func land_of(area: Vector2i) -> String:
	if not _lands.has(area):
		var count := {}
		for x: int in [8, 20, 32, 44, 56]:
			for y: int in [8, 20, 32, 44, 56]:
				var type: int = _world.map.generator.roughly(area * Landmarks.REGION * EndlessGenerator.CHUNK + Vector2i(x, y))
				var biome: String = TileDefs.get_def(type).get("biome", "")
				if Landmarks.FLOOR.has(biome):
					count[biome] = count.get(biome, 0) + 1
		var most := ""
		for biome: String in count:
			if most == "" or count[biome] > count[most]:
				most = biome
		_lands[area] = most
	return _lands[area]


## What an area gets if there is room for it. Quick, so you can look for a place far away.
func wanted(area: Vector2i) -> String:
	return which(area, land_of(area), 0) if may_have(area) else ""


func _roll(area: Vector2i, salt: int) -> int:
	return WorldGenerator.cell_rand(_world.world_seed, area, 1700 + salt)


func _biome(cell: Vector2i) -> String:
	return TileDefs.get_def(_world.map.generator.tile_at(cell)).get("biome", "")


## {"box" on land, "from" the last dry cell, "end" of the dock, "way"} or {}.
func _find_dock(middle: Vector2i, wide: Vector2i) -> Dictionary:
	var generator: EndlessGenerator = _world.map.generator
	var level := generator.heights.at(middle)
	for way: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		for far in range(1, DOCK_LOOK):
			var cell := middle + way * far
			if not generator.is_water(cell):
				continue
			var wet := range(0, DOCK + 2).all(func(k: int) -> bool:
				return generator.is_water(cell + way * k) and generator.heights.at(cell + way * k) == level \
					and not _marks.blocks(cell + way * k) and not _marks.under_picture.has(cell + way * k))
			if not wet:
				break
			var from := cell - way
			var back := from - way * ((wide.x if way.x != 0 else wide.y) / 2 + 1)
			return {"box": Rect2i(back - wide / 2, wide), "from": from, "end": from + way * DOCK, "way": way}
	return {}


# --- Settling there ------------------------------------------------------------------------------

func _settle(area: Vector2i, def: Dictionary, biome: String, box: Rect2i, dock: Dictionary) -> void:
	_marks.homes._clear(box)
	var flip := _roll(area, 2) % 2 == 1
	var chest := {}
	if def.has("chest"):
		_marks._add_endless(_cell(box, def["chest"], flip), "chest", biome)
		chest = _marks.sites.back()
		chest["loot"] = def["loot"]
	if def.has("ground") and biome in PATCHED:
		_lay_ground(box, TileDefs.id_of(def["ground"]))
	if not dock.is_empty():
		var way: Vector2i = dock["way"]
		for k in range(1, DOCK + 1):
			_marks._cleared[dock["from"] + way * k] = TileDefs.id_of("RIVER_BRIDGE" if way.x != 0 else "RIVER_BRIDGE_NS")
		for k in range(0, 3):   # nothing grows on the way there
			_marks.clear_plant(dock["from"] - way * k)
			_marks.under_picture[dock["from"] - way * k] = true
	var things := []
	for one: Array in def["things"]:
		var x := float(one[1])
		things.append({"thing": one[0], "at": Vector2(box.size.x - x if flip else x, one[2]), "travels": one.size() > 3})
	var main: Vector2 = things[0]["at"]
	var site := {"type": def["id"], "cell": box.position + Vector2i(floori(main.x), floori(main.y - 0.4)), "biome": biome, "place": def,
		"area": area, "box": box, "things": things, "chest": chest, "gone": false, "blocked": [], "solids": [],
		"guards": def.get("guards", []).map(func(at: Array) -> Vector2i: return _cell(box, at, flip))}
	var number := _marks.sites.size()
	_marks.sites.append(site)
	for one: Dictionary in things:
		var solid: Array = thing(one["thing"])["solid"]
		if solid[0] <= 0:
			continue
		var foot: Vector2 = _corner(box) + (one["at"] as Vector2) * 16.0
		var stands := Rect2(foot - Vector2(solid[0] / 2.0, solid[1]), Vector2(solid[0], solid[1]))
		var cells := [_world.world_to_cell(foot - Vector2(0, 4))]
		for cell in BuildTools.filled(Rect2i(box.position - Vector2i(3, 3), box.size + Vector2i(6, 6))):
			if stands.has_point(_world.cell_to_world(cell)) and not cells.has(cell):
				cells.append(cell)
		for cell: Vector2i in cells:
			if not _marks._blocked.has(cell):
				_marks._blocked[cell] = number
				_marks._marks[cell] = "place"
				if one["travels"]:
					site["blocked"].append(cell)
		if one["travels"]:
			site["solids"].append(stands)
	if def["use"] == "trade":
		_invite_merchant(site, flip)
	if _marks._drawn:
		add_picture(site)


## The top left corner of a box in the world, px.
func _corner(box: Rect2i) -> Vector2:
	return _world.cell_to_world(box.position) - Vector2(8, 8)


static func _cell(box: Rect2i, at: Array, flip: bool) -> Vector2i:
	return box.position + Vector2i(box.size.x - 1 - int(at[0]) if flip else int(at[0]), int(at[1]))


## Trodden earth with an uneven edge.
func _lay_ground(box: Rect2i, ground: int) -> void:
	var middle := Vector2(box.position) + Vector2(box.size) / 2.0
	var turn := WorldGenerator.cell_rand(_world.world_seed, box.position, 1690) % 628 / 100.0
	for cell in BuildTools.filled(box):
		var way := (Vector2(cell) + Vector2(0.5, 0.5) - middle) / (Vector2(box.size) / 2.0)
		if way.length() < 0.8 + 0.11 * sin(way.angle() * 3.0 + turn) + 0.08 * sin(way.angle() * 5.0 - turn) and not _marks._cleared.get(cell, -1) == _world.T.WATER:
			_marks._cleared[cell] = ground


# --- What it looks like ----------------------------------------------------------------------------

func add_picture(site: Dictionary) -> void:
	var parts := []
	for one: Dictionary in site["things"]:
		var info := thing(one["thing"])
		var at: Array = info["at"]
		var s := Sprite2D.new()
		s.texture = load(SHEET)
		s.region_enabled = true
		s.region_rect = Rect2(at[0], at[1], at[2], at[3])
		s.position = (_corner(site["box"]) + (one["at"] as Vector2) * 16.0).round()
		s.offset = Vector2(at[2] / 2.0 - at[4], at[3] / 2.0 - at[5])
		s.visible = _world.level == 0
		if one["thing"] in ["spring_pool", "fallen_star", "pumpkins", "bone_pile", "ring_mushroom", "slime_pool", "lily_pool", "worm_pit"]:
			s.z_index = -1   # low enough to stand on
		_world.add_child(s)
		var solid: Array = info["solid"]
		if solid[0] > 0:
			if s.z_index == 0:
				s.add_child(ContactShadow.new(int(solid[0]) + 6, -solid[1] * 0.3))
			_marks._add_solid(Rect2(s.position - Vector2(solid[0] / 2.0, solid[1]), Vector2(solid[0], solid[1])))
		_shine(s, one["thing"])
		parts.append([s, one["thing"], one["travels"]])
	_parts[site["cell"]] = parts
	_marks.pictures.append([parts[0][0], site])
	var middle: Vector2 = _corner(site["box"]) + Vector2(site["box"].size) * 8.0
	var tall := parts.map(func(part: Array) -> Sprite2D: return part[0]).filter(func(s: Sprite2D) -> bool: return s.z_index == 0)
	_marks._big.append([middle, tall, 190.0])   # you are never behind what lies flat
	if site["gone"]:
		_pack(site, true)


func _shine(s: Sprite2D, id: String) -> void:
	if not LIGHTS.has(id) or _world.lights == null:
		return
	var glow: PointLight2D = _world.lights.make_light(LIGHTS[id][0], 0.0, LIGHTS[id][2])
	glow.position = LIGHTS[id][1]
	s.add_child(glow)
	_glows.append(glow)


# --- What it is for ----------------------------------------------------------------------------------

func _days(site: Dictionary) -> int:
	return 1 if site["place"]["use"] in ["bless", "brew"] else int(Balance.num("old_places", "refill_days"))


## Days until it can be used again; 0 for now.
func days_left(site: Dictionary) -> int:
	if not GameState.opened_chests.has(site["cell"]):
		return 0
	return maxi(0, int(GameState.opened_chests[site["cell"]]) + _days(site) - _marks.old._today())


func is_usable(site: Dictionary) -> bool:
	match site["place"]["use"]:
		"search", "bless", "brew": return days_left(site) == 0
		"view", "mark", "boss", "dungeon": return true
	return false


func use(site: Dictionary) -> void:
	var def: Dictionary = site["place"]
	var kind: String = def["use"]
	if kind in ["search", "bless", "brew"] and days_left(site) > 0:
		_marks.old.say_empty(site, def["empty"])
		return
	if kind == "boss":
		_world.bosses.offer(def["boss"])
		return
	if kind == "dungeon":
		_world.dungeons.enter(site["cell"])
		return
	_world.hud.toast(def["say"], 4.0)
	match kind:
		"search":
			_marks.old.empty(site)
			_marks.old._take(site, def["loot"])
		"bless", "brew":
			_marks.old.empty(site)
			_world.stats.heal(Balance.num("surface_places", kind + "_heal"))
			if kind == "bless":
				_world.stats.rested = maxf(_world.stats.rested, Balance.num("rooms", "rested_seconds"))
			else:
				_world.stats.cure()
				_world.stats.feed_well(Balance.num("surface_places", "brew_seconds"))
			_world.audio.play("chime")
			_world.effects.puff(site["cell"])
		"view":
			_view = [site["cell"], 0.0]
		"mark":
			_tell(site)


## Shows the way to the nearest place that you haven't seen yet.
func _tell(site: Dictionary) -> void:
	var area: Vector2i = site["area"]
	for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		_marks.plan_home(area + way)
	var best := {}
	for other: Dictionary in _marks.sites:
		if not other.has("place") or _seen.has(other["cell"]) or GameState.found.has(other["cell"]) or Vector2(other["cell"] - site["cell"]).length() < FAR_ENOUGH \
				or GameState.waypoints.any(func(p: Dictionary) -> bool: return p["cell"] == other["cell"]):
			continue
		if best.is_empty() or (other["cell"] - site["cell"]).length_squared() < (best["cell"] - site["cell"]).length_squared():
			best = other
	if best.is_empty():
		_world.hud.toast("The signs are too worn to tell you more", 3.0)
		return
	Waypoints.add(best["cell"], String(best["type"]).capitalize(), "star", 1)
	_world.hud.toast("The signs speak of the %s, %s of here. It is on your map" % [best["type"], Waypoints.bearing(site["cell"], best["cell"])], 5.0)


## Is the player at a place with this use?
func is_at(kind: String) -> bool:
	if _world.level != 0:
		return false
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	return _marks.sites.any(func(site: Dictionary) -> bool:
		return site.has("place") and site["place"]["use"] == kind and (site["box"] as Rect2i).grow(1).has_point(here))


## A fire you can warm yourself and cook at, unless its owners mind.
func has_fire(pos: Vector2) -> bool:
	if _world.level != 0:
		return false
	for site: Dictionary in _marks.sites:
		if not site.has("place") or not _parts.has(site["cell"]) or not site["guards"].is_empty() or (site["cell"] - _world.world_to_cell(pos)).length() > 20.0:
			continue
		for part: Array in _parts[site["cell"]]:
			if part[1] == "campfire" and (part[0] as Sprite2D).position.distance_to(pos) <= _world.CAMPFIRE_SAFE_RADIUS:
				return true
	return false


# --- The merchant ---------------------------------------------------------------------------------------

func _invite_merchant(site: Dictionary, flip: bool) -> void:
	var area: Vector2i = site["area"]
	var key := Villages.key_of(area, MERCHANT)
	var who := Homes.someone(Homes.person("trader"), func(salt: int) -> int: return _roll(area, 200 + salt))
	var spots: Dictionary = site["place"]["spots"]
	var cells := func(named: String) -> Array: return spots[named].map(func(at: Array) -> Vector2i: return _cell(site["box"], at, flip))
	site["gone"] = not _is_market_day(area)
	site["key"] = key
	_marks.homes.all[key] = {"area": key, "person": "trader", "name": who["name"], "look": who["look"], "biome": site["biome"], "box": site["box"],
		"places": {}, "house": {}, "door": cells.call("w")[0], "w": cells.call("w"), "m": cells.call("m"), "i": cells.call("m"), "shape": 0,
		"roof": "", "gone": site["gone"]}


func _is_market_day(area: Vector2i) -> bool:
	return posmod(_marks.old._today() + _roll(area, 5), ROUND) < STAYS


## The wagon comes and goes while nobody is looking.
func _move_on(site: Dictionary) -> void:
	var gone := not _is_market_day(site["area"])
	if gone == site["gone"]:
		return
	site["gone"] = gone
	_marks.homes.all[site["key"]]["gone"] = gone
	_pack(site, gone)


func _pack(site: Dictionary, away: bool) -> void:
	for part: Array in _parts[site["cell"]]:
		if part[2]:
			var at: Array = thing(part[1])["at"]
			(part[0] as Sprite2D).region_rect = Rect2() if away else Rect2(at[0], at[1], at[2], at[3])
			for child: Node in part[0].get_children():
				(child as CanvasItem).visible = not away
	for box: Rect2 in site["solids"]:
		for cell: Vector2i in _marks.solids.keys() if away else []:
			(_marks.solids[cell] as Array).erase(box)
		if not away and not _marks.solids.values().any(func(boxes: Array) -> bool: return boxes.has(box)):
			_marks._add_solid(box)
	for cell: Vector2i in site["blocked"]:
		if away:
			_marks._blocked.erase(cell)
		else:
			_marks._blocked[cell] = _marks.sites.find(site)


# --- Every frame ---------------------------------------------------------------------------------------

func update(delta: float) -> void:
	_time += delta
	_wait -= delta
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if _world.level == 0:
		_animate(here)
	if not _view.is_empty() and _is_ready(_view[0], _view[1] + VIEW_STEP):
		var from: float = _view[1]
		_view[1] = from + VIEW_STEP
		_world.minimap.reveal_ring(_view[0], from, _view[1])
		if _view[1] >= Balance.num("surface_places", "view_tiles"):
			_view = []
	if _wait > 0.0 or _world.map == null:
		return
	_wait = TICK
	var dark: float = CampfireLights.darkness(_world.clock.color)
	for glow: PointLight2D in _glows:
		glow.energy = 0.95 * dark
	for site: Dictionary in _marks.sites:
		if not site.has("place") or not _parts.has(site["cell"]):
			continue
		var away := Vector2(site["cell"] - Levels.flat(here)).length()
		if site.has("key") and away > AWAY:
			_move_on(site)
		if away > GUARDS_FORGET:
			_awake.erase(site["cell"])
		if _world.level != 0:
			continue
		if away < SEE and not _seen.has(site["cell"]):
			_seen[site["cell"]] = true
			_world.hud.toast(site["place"]["found"], 3.0)
		if away < GUARDS_COME and not site["guards"].is_empty() and not _awake.has(site["cell"]) and _world.animals.enabled:
			_call_guards(site)


## Is the land at this distance decided? If not, a bit of it is worked out now, so nothing stutters.
func _is_ready(middle: Vector2i, away: float) -> bool:
	var points := ceili(away) + 4
	for i in points:
		if not _marks.prepare(WorldMap.chunk_of(middle + Vector2i((Vector2.from_angle(TAU * i / points) * away).round()))):
			return false
	return true


func _animate(here: Vector2i) -> void:
	for site: Dictionary in _marks.sites:
		if not site.has("place") or not _parts.has(site["cell"]) or Vector2(site["cell"] - here).length() > NEAR:
			continue
		for part: Array in _parts[site["cell"]]:
			if FPS.has(part[1]):
				var info := thing(part[1])
				var frame := posmod(int(_time * FPS[part[1]]) + (site["cell"] as Vector2i).x, int(info["frames"]))
				(part[0] as Sprite2D).region_rect.position.x = info["at"][0] + frame * info["at"][2]


## They are there until their chest is empty, some of them only at night.
func _call_guards(site: Dictionary) -> void:
	var def: Dictionary = site["place"]
	var waiting: bool = days_left(site) == 0 if site["chest"].is_empty() else _marks.old.days_left(site["chest"]) == 0
	if not waiting or (def.has("night") and not _world.clock.is_night()):
		return
	_awake[site["cell"]] = true
	for cell: Vector2i in site["guards"]:
		_world.map.ensure(cell)
		_world.animals.spawn_at(cell, def["guard"], false, true)
