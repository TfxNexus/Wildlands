class_name Creative
extends Node
## Creative mode: the cheats behind the B panel (creative_menu.gd), for testing and building.
## Building with the mouse is in build_tools.gd, the test rooms in showrooms.gd.
## Does nothing unless GameState.creative is on.

const FAST := 4.0              # times walking speed
const DAWN := 0.30
const NOON := 0.50
const NIGHT := 0.80
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const CUTS := {"chasm": "CHASM", "underground river": "WATER", "old bridge": "BRIDGE"}   # chasms.gd
const SEARCH_STEP := 6         # tiles between samples when looking for a biome
const SEARCH_REACH := 2400     # tiles
const AWAY_SPEED := 420.0      # px a second, the free camera
const TUNNEL_REACH := 60   # tiles
const DOUBLE_TAP := 0.3        # seconds
const KEEP_CLOSE := 26.0       # px: how near a follower comes
const FOLLOW_SPEED := 60.0
const HIGH_RINGS := 22      # chunks looked at for a hill or a peak
const PLACE_RINGS := 40       # areas of cave_places.gd
const GATES: Array[String] = ["drowned temple", "clockwork vault"]   # the way into a crypt is a place on the surface
const GATE_RINGS := 12
const HOME_RINGS := 12       # areas of the map
const HOME_MSEC := 4000      # and no longer than this in one go
const PLACE_AREAS := [10, 20] # areas of the map each way: first the near ones, then further out
const PLACE_MSEC := 6000
const SITE_RINGS := 8          # areas searched around you for a landmark

var god := true
var costless := true           # crafting and placing cost nothing
var fast := false
var noclip := false            # flying
var frozen := false            # the clock stands still
var pace := 1.0                # days pass this many times as fast
var weather := ""              # one kind everywhere, "" = as it comes
var season := ""               # one of the four, "" = by the day
var feast := false             # the special day of the season
var growth := 1.0              # and plants grow back
var danger := -1               # difficulty level, -1 = by the days you survived
var spawning := true           # creatures come by themselves
var elite := false             # what Life adds: elites,
var amount := 1                # how many,
var mood := ""                 # and "still" or "follow" for tame ones
var brush := ""                # tile name the building tools use
var roaming := false           # the free camera is on
var away := Vector2.ZERO       # how far it is from you
var speed_check := false       # show how fast the game runs
var tools: BuildTools
var rooms: Showrooms

var _world: Node2D
var _tapped := -1.0            # when the jump key last went down


func _init(world: Node2D) -> void:
	_world = world
	tools = BuildTools.new(world)
	add_child(tools)
	rooms = Showrooms.new(world)


func _ready() -> void:
	apply()


func enabled() -> bool:
	return GameState.creative


func set_enabled(on: bool) -> void:
	if on and GameState.hardcore:
		return
	GameState.creative = on
	if not on:
		brush = ""
		tools.stop()
		roam(false)
		for one: Creature in life():
			set_mood(one, "")
		if not _world.can_move_to(_world.player.position):
			_move_near(_world.world_to_cell(_world.player.position))
	apply()


## Pushes the switches into the game. Everything is off outside creative mode.
func apply() -> void:
	var on := enabled()
	_world.stats.invincible = on and god
	Crafting.costless = on and costless
	if _world.player.noclip != (on and noclip):
		_world.player.noclip = on and noclip
		if not _world.player.noclip and not _world.can_move_to(_world.player.position):
			_move_near(_world.world_to_cell(_world.player.position))  # down on solid ground
	_world.player.cheat_speed = FAST if on and fast else 1.0
	_world.clock.running = not (on and frozen)
	_world.clock.pace = pace if on else 1.0
	if not on:
		weather = ""
		season = ""
		feast = false
		_world.events.start("")
		growth = 1.0
		danger = -1
	if _world.seasons.forced != season or _world.seasons.forced_feast != feast:
		_world.seasons.forced = season
		_world.seasons.forced_feast = feast
		_world.seasons.settle()
		_world.weather.settle()
	if _world.weather != null and _world.weather.forced != weather:
		_world.weather.forced = weather
		_world.weather.settle()
	for spawner: Node in [_world.spawner, _world.animals, _world.water_life]:
		spawner.enabled = not on or (spawning and not rooms.inside)


## The free camera: the keys move the view, and you stay where you are.
func roam(on: bool) -> void:
	roaming = on
	away = Vector2.ZERO
	_world.player.rooted = on


# --- Items and creatures ------------------------------------------------------

## Puts a few things on the ground just ahead, to try out picking up.
func drop_loot() -> void:
	var at: Vector2 = _world.player.position + Vector2(_world.player.facing) * 40.0
	for id: String in ["wood", "stone", "berries"]:
		_world.drops.spawn(id, 5, 0, at, false, _world.player.position)
		at += Vector2(0, 10)


func give(id: String, amount: int = 1) -> void:
	var cap := ItemDefs.max_stack(id)
	if ItemDefs.is_gear(id):
		amount = mini(amount, 1)   # each piece takes a slot
	if cap > 0:
		amount = mini(amount, cap - _world.inventory.count(id))
	_world.inventory.add(id, amount)


func give_all() -> void:
	for id in ItemDefs.order():
		if not ItemDefs.is_gear(id) or _world.inventory.count(id) == 0:
			give(id, 99)


## Everything in your bag is gone. What you wear stays on.
func empty_bag() -> void:
	for id: String in _world.inventory.all().keys():
		_world.inventory.remove(id, _world.inventory.count(id))


## What the World page changes, as it was. The day and the hour stay.
func back_to_normal() -> void:
	frozen = false
	pace = 1.0
	growth = 1.0
	danger = -1
	season = ""
	feast = false
	weather = ""
	spawning = true
	_world.events.start("")
	apply()


## Puts what a bedroom, kitchen, workshop and hall need into the room you are in.
func furnish() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var cells: Array = _world.building.room(here).duplicate()
	if cells.is_empty():
		_world.hud.toast("Stand in a closed room first")
		return
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return [a.y, a.x] < [b.y, b.x])
	for id: String in ["bed", "campfire", "cooking_pot", "oven", "furnace", "anvil", "storage", "table", "chair", "chair", "stool", "stool", "stool", "stool", "lamp"]:
		if not id in ["chair", "stool"] and cells.any(func(cell: Vector2i) -> bool: return _world.building.piece_at(cell) == id):
			continue
		for cell: Vector2i in cells:
			if cell != here and not TileDefs.is_door(_world.get_tile(cell + Vector2i.DOWN)) and _world.building.can_place(id, cell):
				_world.building.put(id, cell)
				cells.erase(cell)
				break
	var walls: Array = _world.building.room(here).map(func(cell: Vector2i) -> Vector2i: return cell + Vector2i.UP).filter(_world.hangings.has_front)
	for wall: Vector2i in walls:
		if _world.hangings.at(wall) == "" and _world.hangings.count_in(_world.building.room(here), Hangings.BANNER) < 2:
			_world.hangings.put(Hangings.BANNER, wall)


## "slime", "spitter", or an id from data/creatures.json, a few tiles from the player, or one
## from data/water_creatures.json on the nearest water deep enough for it. As many, as strong
## and as tame as chosen. False if not even one fitted.
func spawn(kind: String) -> bool:
	var made := 0
	if not SmallLife.kind(kind).is_empty():
		if _world.small_life.spawn_near(kind):
			return true
		_world.hud.toast("No bank of a pond or river nearby" if SmallLife.kind(kind)["does"] == "frog" else "No open ground here")
		return false
	for i in amount:
		var one := _spawn_one(kind)
		if one == null:
			break
		set_mood(one, mood)
		made += 1
	if made == 0:
		_world.hud.toast("No water deep enough nearby" if _world.water_life.has_kind(kind) or kind == "fishing boat" else "No open ground here")
	return made > 0


func _spawn_one(kind: String) -> Creature:
	if _world.water_life.has_kind(kind):
		return _world.water_life.spawn_near(kind)
	if _world.wayfarers.has_kind(kind):
		return _world.wayfarers.spawn_near(kind)
	var person := not Homes.person(kind).is_empty()
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var taken := life().map(func(one: Creature) -> Vector2i: return _world.cell_of(one))
	for reach in range(3, 12):
		for x in range(-reach, reach + 1):
			for y: int in [-reach, reach]:
				var cell := here + Vector2i(x, y)
				if cell in taken:
					continue
				var made: Creature = _world.people.spawn_at(cell, kind) if person else _world.spawner.spawn_kind(cell, kind, elite) if Families.has(kind) \
					else (_world.spawner.add_raider(cell, kind == "raid_chief") if _world.can_spawn_at(cell) else null) if kind in ["raider", "raid_chief"] \
					else _world.animals.spawn_at(cell, kind, elite)
				if made != null:
					return made
	return null


## Everything alive around you, fish included.
func life() -> Array:
	var all: Array = _world.spawner.enemies() + _world.animals.animals() + _world.water_life.all() + _world.people.guests()
	if _world.bosses.alive():
		all.append(_world.bosses.boss)
	return all


## The id of its picture and data: "slime", "wolf", "slime_king".
static func kind_of(one: Creature) -> String:
	if one is Person and (one as Person).known_as != "":
		return (one as Person).known_as
	return one.look() if one is Enemy else String(one.def["id"])


## "" lets it think for itself again.
func set_mood(one: Creature, to: String) -> void:
	one.mood = to
	one.set_physics_process(to == "" and not one.is_dying())


func set_all_moods(to: String) -> void:
	for one: Creature in life():
		set_mood(one, to)


func clear_kind(kind: String) -> int:
	if not SmallLife.kind(kind).is_empty():
		var small: Array = _world.small_life.all().filter(func(one: Critter) -> bool: return one.def["id"] == kind)
		for one: Critter in small:
			one.queue_free()
		return small.size()
	var gone := life().filter(func(one: Creature) -> bool: return kind_of(one) == kind)
	for one: Creature in gone:
		if one is Boss:
			_world.bosses.dismiss()
		else:
			one.queue_free()
	return gone.size()


## Moves the tame ones, which don't think for themselves.
func _lead(delta: float) -> void:
	for one: Creature in life():
		if one.mood == "" or one.is_dying():
			continue
		var way: Vector2 = _world.player.position - one.position
		var walks := one.mood == "follow" and way.length() > KEEP_CLOSE
		if walks:
			one._move(way.normalized() * FOLLOW_SPEED * (2.0 if way.length() > KEEP_CLOSE * 3.0 else 1.0) * delta)
			one._face(way)
		one._pose(delta, walks)


## Everyone in sight likes you more, has other goods or asks for something else (favors.gd).
func to_people(what: String) -> void:
	var near: Array = _world.people.all().filter(func(one: Person) -> bool: return one.position.distance_to(_world.player.position) < ViewZoom.half_view().length())
	for one: Person in near:
		_world.favors.call(what, one)
	_world.hud.toast("Nobody near" if near.is_empty() else {"more_hearts": "%s: %d hearts" % [near[0].called, _world.favors.hearts(near[0])],
		"new_stock": "New goods", "new_request": "New request"}[what], 1.5)


func clear_enemies() -> void:
	_world.spawner.despawn_all()
	_world.bosses.dismiss()
	for animal: Node in _world.animals.animals():
		animal.queue_free()
	_world.water_life.clear()
	for one: Person in _world.people.guests():
		one.queue_free()


# --- Time ---------------------------------------------------------------------

func set_time(time: float) -> void:
	var clock: DayNight = _world.clock
	clock.set_clock(clock.day, time)
	_world.spawner.active = clock.is_night()
	if not clock.is_night():
		_world.spawner.despawn_all()
	_world.audio.play_music("night" if clock.is_night() else "day")


## A world event right now, at an hour that suits it; "" stops it.
func start_event(kind: String) -> void:
	_world.events.start(kind)
	if kind != "":
		var night: bool = WorldEvents.rule(kind)["night"]
		if night != _world.clock.is_night():
			set_time(NIGHT if night else NOON)


func next_day(days: int = 1) -> void:
	_world.clock.set_clock(_world.clock.day + days, _world.clock.time)


# --- Travel -------------------------------------------------------------------

## Moves to the nearest open spot at or around a cell.
func teleport(cell: Vector2i) -> void:
	away = Vector2.ZERO
	_world.fishing.cancel()
	if GameState.diving:
		_world.diving.surface()
	_world.boats.leave()
	GameState.boating = false
	_world.player.set_boating(false)
	_world.carts.leave()
	_world.player.carried = null
	_move_near(cell)


func _move_near(cell: Vector2i) -> void:
	for reach in range(0, 60):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) != reach:
					continue
				var at: Vector2i = _world.heights.real(cell + Vector2i(x, y))
				if _world.in_bounds(at) and _world.is_open(at) and not TileDefs.get_def(_world.get_tile(at)).has("deadly"):
					_world.level = Levels.of(at)
					_world.player.position = _world.cell_to_world(at)
					return
	_world.hud.toast("Nowhere to stand there")


func go_home() -> void:
	teleport(Levels.flat(_world.world_to_cell(_world._find_spawn())))


## The nearest walkable tile of a biome. Returns false if none was found.
func find_biome(biome: String) -> bool:
	var here := _above()
	if biome == "cave":
		if _world.map == null or Levels.is_cave(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("You are in the caves" if _world.map != null else "No caves on this island")
			return false
		_world.caves.toggle()
		return true
	if biome == "volcano":   # its sand, not the rock in the middle
		if not _find_isles("fire isles"):
			return false
		var sand: int = TileDefs.id_of("BLACK_SAND")
		for step in BuildTools.filled(Rect2i(-14, -14, 29, 29)):
			if _world.map.generator.tile_at(_above() + step) == sand and _world.is_open(_above() + step):
				teleport(_above() + step)
				return true
		return false
	# start a little way out, so pressing again from inside a biome still moves you
	for ring in range(8, SEARCH_REACH / SEARCH_STEP):
		var points := ring * 6
		for i in points:
			var cell := here + Vector2i((Vector2.from_angle(TAU * i / points) * ring * SEARCH_STEP).round())
			if not _world.in_bounds(cell):
				continue
			var type: int = _world.map.generator.tile_at(cell) if _world.map != null else _world.get_tile(cell)
			var def := TileDefs.get_def(type)
			if def.get("biome", "") == biome and def["walkable"]:
				teleport(cell)
				return true
	_world.hud.toast("No %s found" % biome)
	return false


## Every biome you can stand in, straight from the tiles.
static func biomes() -> Array[String]:
	var found: Array[String] = []
	for tile in TileDefs.names():
		var def := TileDefs.get_def(TileDefs.id_of(tile))
		if def["walkable"] and def["biome"] != "" and not def["biome"] in found:
			found.append(def["biome"])
	return found


## Every kind of place, on the surface and below.
static func sites() -> Array[String]:
	var found: Array[String] = []
	found.assign(Landmarks.FOOTPRINT.keys() + CaveGenerator.PLACES.keys() + CavePlaces.ids() + SurfacePlaces.ids() + ["hillside", "river cave", "waterfall", "hill", "peak", "deep shaft", "core shaft", "cracked rock", "reef", "sunken ship", "sea floor", "sea rocks", Beacons.KIND, "current"] + IslandChains.NAMES)
	for one: Dictionary in Homes.people()["people"]:
		found.append(String(one["id"]) + "'s home")
	found.append("village")
	found.append_array(GATES)
	found.append_array(CUTS.keys())
	for region in CaveRegions.NAMES + CaveRegions.DEEP_NAMES + CaveRegions.CORE_NAMES:
		found.append(region.to_lower())
	return found


## Your cell, or the one above it when you are in the caves.
func _above() -> Vector2i:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	return Levels.flat(here)


## One level up or down, as far as they go.
func change_level(down: bool) -> void:
	if _world.map == null:
		_world.hud.toast("No caves on this island")
	elif down and _world.level > Levels.CORE:
		_world.caves.enter(_world.world_to_cell(_world.player.position))
	elif not down and _world.level < 0:
		_world.caves.toggle()
	else:
		_world.hud.toast("This is the %s level" % ("lowest" if down else "highest"))


## Digs a tunnel with a small room into the nearest hillside and takes you there. A southern
## side is taken first, as you see its mouth best.
func dig_tunnel() -> bool:
	var here := _above()
	for ways: Array in [[Vector2i.UP], [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]]:
		for reach in TUNNEL_REACH:
			for x in range(-reach, reach + 1):
				for y: int in (range(-reach, reach + 1) if absi(x) == reach else [-reach, reach]):
					for way: Vector2i in ways:
						if _dig_from(here + Vector2i(x, y), way):
							return true
	_world.hud.toast("No hillside nearby")
	return false


func _dig_from(low: Vector2i, way: Vector2i) -> bool:
	var ground: int = _world.heights.at(low)
	if _world.heights.at(low + way) <= ground or not _world.is_open(low) or _world.heights.slope_on(low) != null:
		return false
	var side := Vector2i(way.y, way.x).abs()
	var cells: Array[Vector2i] = []
	for along in range(1, 9):
		for across: int in (range(-2, 3) if along > 4 else [0]):
			var cell := Levels.on(low + way * along + side * across, ground + 1)
			if along == 1 and (_world.heights.slope_on(low + way + side) != null or _world.heights.slope_on(low + way - side) != null):
				return false
			if _world.heights.real(cell) != cell or _world.inside.why_not(cell) != "" or _world.inside.is_dug(cell) \
					or _world.inside.daylight(cell) != ([-way] if along == 1 else []):  # no other way out
				return false
			cells.append(cell)
	for cell in cells:
		_world.set_tile(cell, _world.T.CAVE_FLOOR)
	_world.set_tile(cells[4], _world.T.TORCH)
	teleport(low)
	return true


## The nearest mine or grotto. They are only in the caves.
func _find_below(kind: String) -> bool:
	var here := Levels.on(_above(), -1)
	var region := Vector2i((Vector2(here) / CaveGenerator.REGION).floor())
	var best := Vector2i.ZERO
	var best_d := INF
	if _world.map != null:
		for x in range(-SITE_RINGS, SITE_RINGS + 1):
			for y in range(-SITE_RINGS, SITE_RINGS + 1):
				var corner := (region + Vector2i(x, y)) * CaveGenerator.REGION
				for at in BuildTools.filled(Rect2i(corner.x, corner.y, 8, 8)):  # places are bigger than these steps
					var cell := corner + (at - corner) * 4
					var place := CaveGenerator.place_at(GameState.world_seed, cell)
					var d := Vector2(cell - here).length()
					if not place.is_empty() and place[0] == kind and d > 14.0 and d < best_d:
						best = cell
						best_d = d
	if best_d == INF:
		_world.hud.toast("No %s found" % kind)
		return false
	teleport(best)
	return true


## In front of the nearest one of the places that belong to a region.
func _find_place(id: String) -> bool:
	var here := Levels.on(_above(), CaveRegions.level_of(CavePlaces.def_of(id)["region"]))
	var place: Dictionary = {} if _world.map == null else _world.map.generator.places_of(here).nearest(id, here, PLACE_RINGS)
	if place.is_empty():
		_world.hud.toast("None here. New worlds have them")
		return false
	var chest := CavePlaces.cells_of(place, CavePlaces.CHEST)[0]
	_world.map.ensure(chest)
	for step: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		_world.map.ensure(chest + step)
		if _world.is_open(chest + step):
			teleport(chest + step)
			return true
	teleport(chest + Vector2i.DOWN)
	return true


## The nearest cave or part of the Deeps or the Core of a kind, a place in the names of its level.
func _find_region(kind: int, regions: CaveRegions, level: int) -> bool:
	var here := _above()
	for ring in range(2, SEARCH_REACH / 12 if regions != null else 0):
		var points := ring * 6
		for i in points:
			var cell := here + Vector2i((Vector2.from_angle(TAU * i / points) * ring * 12).round())
			var inside := DIRS.all(func(way: Vector2i) -> bool: return regions.at(cell + way * 9) == kind)   # not at its edge
			if inside and regions.at(cell) == kind and _world.map.generator.tile_at(Levels.on(cell, level)) == _world.T.CAVE_FLOOR:
				teleport(Levels.on(cell, level))
				return true
	_world.hud.toast("No such place found. Older islands have no caves")
	return false


## The nearest chasm, river or old bridge in the caves.
func _find_cut(what: String) -> bool:
	var here := Levels.on(_above(), Levels.CAVES)
	for ring in range(3, 120 if _world.map != null else 0):
		var points := ring * 6
		for i in points:
			var cell := here + Vector2i((Vector2.from_angle(TAU * i / points) * ring * 3).round())
			var chasms: Chasms = _world.map.generator.chasms_of(cell)
			if chasms.at(cell) == what or (what == "BRIDGE" and chasms.bridge_at(cell) != ""):
				teleport(cell)
				return true
	_world.hud.toast("None here. New worlds have them")
	return false


## Below the nearest cracked rock, on the level you are on.
func _find_cracks() -> bool:
	var here := Levels.on(_above(), mini(_world.level, Levels.CAVES))
	for ring in range(0, 12 if _world.map != null else 0):
		for step in BuildTools.filled(Rect2i(-ring, -ring, ring * 2 + 1, ring * 2 + 1)):
			if maxi(absi(step.x), absi(step.y)) != ring:
				continue
			for cell: Vector2i in _world.map.generator.cracks_of(here).patch_of(Cracks.area_of(here) + step) if CaveGenerator.rules >= Chasms.GEN else {}:
				_world.map.ensure(cell)
				if CaveIns.is_cracked(_world.get_tile(cell)) and _world.is_open(cell + Vector2i.DOWN) and _world.is_open(cell + Vector2i.DOWN * 2):
					teleport(cell + Vector2i.DOWN * 2)
					return true
	_world.hud.toast("None here. New worlds have them")
	return false


## On a raft beside the nearest sunken ship or over the nearest coral reef, or under water in deep sea.
func _find_seabed(kind: String) -> bool:
	var at: Vector2i = _world.seabed.nearest_deep(_above()) if kind == "sea floor" else _world.seabed.nearest_rocks(_above()) if kind == "sea rocks" else _world.beacons.nearest(_above()) if kind == Beacons.KIND else _world.currents.nearest(_above()) if kind == "current" else _world.seabed.nearest(kind, _above())
	if at == Seabed.NOWHERE:
		_world.hud.toast("No %s found" % kind)
		return false
	teleport(at)
	if kind in ["sunken ship", "sea rocks"]:
		at += Vector2i(0, 2)
	elif kind == Beacons.KIND:
		at += Vector2i(0, 3)
	_world.level = 0
	_world.player.position = _world.cell_to_world(at)
	GameState.boating = true
	_world.player.set_boating(true)
	if kind == "sea floor":
		_world.refresh_view()
		return _world.diving.dive()
	return true


## Calls a boss. For one of the sea you first go far out on it, in a boat.
func call_boss(id: String) -> bool:
	if _world.bosses.is_of_sea(id) and not _world.bosses.alive() and not _world.bosses.at_sea():
		var at: Vector2i = _world.seabed.nearest_deep(_above())
		if at == Seabed.NOWHERE:
			_world.hud.toast("No deep sea found")
			return false
		teleport(at)
		_world.level = 0
		_world.player.position = _world.cell_to_world(at)
		GameState.boating = true
		_world.player.set_boating(true)
		_world.refresh_view()
	return _world.bosses.summon(id)


## On the biggest island of the nearest chain of a kind; once more from there for the next one.
func _find_isles(kind: String) -> bool:
	var at: Variant = _world.isles.nearest(_above(), kind)
	if at == null:
		_world.hud.toast("Island chains lie in new worlds only" if GameState.world_gen < IslandChains.GEN else "No %s found" % kind)
		return false
	teleport(at)
	return true


## Beside the nearest shaft from the caves to the Deeps, or from there to the Core.
func _find_shaft(to_core: bool = false) -> bool:
	var here := Levels.on(_above(), Levels.DEEPS if to_core else Levels.CAVES)
	var best: Variant = null
	if _world.map != null:
		for step in BuildTools.filled(Rect2i(-3, -3, 7, 7)):
			var shaft: Variant = _world.map.generator.core_shaft_in(CoreGenerator.shaft_region(here) + step) if to_core else _world.map.generator.shaft_in(DeepGenerator.region_of(here) + step)
			if shaft != null and (shaft - here).length() > 4.0 and (best == null or (shaft - here).length() < (best - here).length()):
				best = shaft
	if best == null:
		_world.hud.toast("No shaft found. You can build one from the %s" % ("Deeps" if to_core else "caves"))
		return false
	teleport(best + Vector2i.DOWN)
	return true


## In front of the nearest gate to a dungeon of this kind.
func _find_gate(kind: String) -> bool:
	var found: Variant = nearest_gate(kind)
	if found == null:
		_world.hud.toast("None here. New worlds have them")
		return false
	teleport(found + Vector2i.DOWN)
	return true


func nearest_gate(kind: String) -> Variant:
	var dungeons: DungeonGenerator = _world.map.generator.dungeons() if _world.map != null else null
	var here := _above()
	var best: Variant = null
	for step in BuildTools.filled(Rect2i(Vector2i.ONE * -GATE_RINGS, Vector2i.ONE * (GATE_RINGS * 2 + 1))) if dungeons != null else []:
		var area := DungeonGenerator.area_of(here) + step
		if dungeons.kind_in(area).get("id", "") != kind or (best != null and (step.length() - 1.5) * DungeonGenerator.AREA > (Levels.flat(best) - here).length()):
			continue
		var gate: Variant = dungeons.gate_in(area)
		if gate != null and (Levels.flat(gate) - here).length() > 4.0 and (best == null or (Levels.flat(gate) - here).length() < (Levels.flat(best) - here).length()):
			best = gate
	return best


## The foot of the nearest ramp, or the nearest place on the highest level.
func _find_high(kind: String) -> bool:
	var center := WorldMap.chunk_of(_above())
	for ring in range(1, HIGH_RINGS if _world.heights.hilly else 0):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				for cell in BuildTools.filled(Rect2i((center + Vector2i(x, y)) * WorldMap.CHUNK, Vector2i.ONE * WorldMap.CHUNK)):
					if kind == "hill" and _world.heights.is_ramp_start(cell) and _world.heights.at(cell) == 1:
						teleport(cell + Vector2i.DOWN * (3 if _world.heights.ridges else 1))
						return true
					if kind == "peak" and _world.heights.at(cell) == Heights.TOP and not _world.heights.is_slope(cell) and _world.is_open(cell):
						teleport(cell)
						return true
	_world.hud.toast("No %s found" % kind if _world.heights.hilly else "This world is flat. New worlds have hills")
	return false


## The nearest ruin, wreck, cave, chest, mine or grotto, hill or peak.
func find_site(type: String) -> bool:
	if CaveGenerator.PLACES.has(type):
		return _find_below(type)
	if type in CavePlaces.ids():
		return _find_place(type)
	if type in SurfacePlaces.ids():
		return _find_surface(type)
	if CaveRegions.kind_named(type) >= 0:
		return _find_region(CaveRegions.kind_named(type), _world.regions, Levels.CAVES)
	if CaveRegions.kind_named(type, CaveRegions.DEEP_NAMES) >= 0:
		return _find_region(CaveRegions.kind_named(type, CaveRegions.DEEP_NAMES), _world.deep_regions, Levels.DEEPS)
	if CaveRegions.kind_named(type, CaveRegions.CORE_NAMES) >= 0:
		return _find_region(CaveRegions.kind_named(type, CaveRegions.CORE_NAMES), _world.core_regions, Levels.CORE)
	if type in GATES:
		return _find_gate(type)
	if CUTS.has(type):
		return _find_cut(CUTS[type])
	if type in ["reef", "sunken ship", "sea floor", "sea rocks", Beacons.KIND, "current"]:
		return _find_seabed(type)
	if type in IslandChains.NAMES:
		return _find_isles(type)
	if type in ["deep shaft", "core shaft"]:
		return _find_shaft(type == "core shaft")
	if type == "cracked rock":
		return _find_cracks()
	if type == "hill" or type == "peak":
		return _find_high(type)
	if type == "village":
		return _find_village()
	if type.ends_with(" home"):
		return _find_home(type)
	var here := _above()
	for ring in range(0, SITE_RINGS + 1):
		if _world.map != null:  # decide the areas of this ring so their sites exist
			var center := WorldMap.chunk_of(here)
			for x in range(-ring, ring + 1):
				for y in range(-ring, ring + 1):
					if maxi(absi(x), absi(y)) == ring:
						_world.landmarks.plan_region(center + Vector2i(x, y) * Landmarks.REGION)
		var best := Vector2i.ZERO
		var best_d := INF
		for site: Dictionary in _world.landmarks.sites:
			var d := Vector2(site["cell"] - here).length()
			if site["type"] == type and d > 6.0 and d < best_d:
				best = site["cell"]
				best_d = d
		var far_enough := _world.map != null and ring < SITE_RINGS \
			and best_d > ring * Landmarks.REGION * WorldMap.CHUNK
		if best_d < INF and not far_enough:
			teleport(best + Vector2i(0, 2))
			return true
	_world.hud.toast("No %s found" % Landmarks.CALLED.get(type, type))
	return false


## The nearest home of someone, or one a bit further if you are there.
func _find_home(type: String) -> bool:
	var here := _above()
	var size := Landmarks.REGION * WorldMap.CHUNK
	var center := Vector2i((Vector2(here) / size).floor())
	var until := Time.get_ticks_msec() + HOME_MSEC
	for ring in range(0, HOME_RINGS if _world.map != null and GameState.world_gen >= Homes.GEN else 0):
		var best := Vector2i.MAX
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var area := center + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != ring or not _world.landmarks.homes.may_live_in(area) or Time.get_ticks_msec() > until:
					continue
				_world.landmarks.plan_home(area)
				for made: Dictionary in _world.landmarks.homes.in_area(area):
					if made["person"] + "'s home" != type or Vector2(made["door"] - here).length() <= 6.0:
						continue
					if best == Vector2i.MAX or Vector2(made["door"] - here).length() < Vector2(best - here).length():
						best = made["door"]
		if best != Vector2i.MAX:
			teleport(best + Vector2i(0, 2))
			return true
	_world.hud.toast("None found yet, try again to look further" if Time.get_ticks_msec() > until else "None near here. New worlds have people", 2.0)
	return false


## One of the places on the surface that is near. The likely areas are worked out first, as that
## takes a while.
func _find_surface(id: String) -> bool:
	for i in PLACE_AREAS.size() if _world.map != null else 0:
		var found: Variant = _look_for_place(id, PLACE_AREAS[i], PLACE_AREAS[i - 1] if i > 0 else -1)
		if found != null:
			return found
	_world.hud.toast("None near here. New worlds have them", 2.0)
	return false


## True when it took you there, false when it ran out of time, null if there is none between `from`
## and `to` areas away.
func _look_for_place(id: String, to: int, from: int) -> Variant:
	var here := _above()
	var size := Landmarks.REGION * WorldMap.CHUNK
	var center := Vector2i((Vector2(here) / size).floor())
	var places: SurfacePlaces = _world.landmarks.places
	var areas := []
	for x in range(-to, to + 1):
		for y in range(-to, to + 1):
			if maxi(absi(x), absi(y)) > from and places.wanted(center + Vector2i(x, y)) == id:
				areas.append([Vector2(x, y).length(), center + Vector2i(x, y)])
	areas.sort()
	var until := Time.get_ticks_msec() + PLACE_MSEC
	for entry: Array in areas:
		if Time.get_ticks_msec() > until:
			_world.hud.toast("None found yet, try again to look further", 2.0)
			return false
		_world.landmarks.plan_home(entry[1])
		for site: Dictionary in _world.landmarks.sites:
			if site["type"] == id and site.get("area") == entry[1] and not site["gone"] and Vector2(site["cell"] - here).length() > 8.0:
				_visit(site["cell"])
				return true
	return null


## To the first open ground below a cell.
func _visit(cell: Vector2i) -> void:
	_world.map.ensure(cell)
	for down in range(1, 6):
		if _world.is_open(cell + Vector2i(0, down)):
			teleport(cell + Vector2i(0, down))
			return
	teleport(cell + Vector2i.DOWN)


## The nearest village, or the next one if you are in it.
func _find_village() -> bool:
	for one: Dictionary in _world.landmarks.villages.near(_above(), 3, 2):
		if Vector2(one["middle"] - _above()).length() > Villages.IN_IT:
			teleport(one["middle"] + Vector2i(0, 4))
			return true
	_world.hud.toast("None near here. New worlds have villages", 2.0)
	return false


func reveal_map(radius: int = 90) -> void:
	_world.minimap.reveal_area(_world.minimap.player_cell(), radius)


# --- Painting tiles -----------------------------------------------------------

## Puts the brush tile on a cell.
func paint(cell: Vector2i) -> void:
	cell = _world.heights.real(cell)
	if brush == "" or not _world.in_bounds(cell):
		return
	var type := TileDefs.id_of(brush)
	var under_player: bool = cell == _world.world_to_cell(_world.player.position)
	if _world.get_tile(cell) == type or (under_player and not TileDefs.is_walkable(type)):
		return
	GameState.storage.erase(cell)
	if WorldData.slot_of(type) == WorldData.GROUND:
		GameState.laid.erase(cell)
	_world.set_tile(cell, type)


## Puts back whatever the world had there to begin with.
func restore(cell: Vector2i) -> void:
	cell = _world.heights.real(cell)
	if not _world.in_bounds(cell):
		return
	var type: int = _world.original_tile(cell)
	if _world.get_tile(cell) == type:
		return
	GameState.storage.erase(cell)
	GameState.laid.erase(cell)
	_world.set_tile(cell, type)


## Did you give this key to something else?
static func _is_taken(key: int) -> bool:
	return Keybinds.ACTIONS.any(func(entry: Array) -> bool: return Keybinds.key_of(entry[0]) == key)


func hide_roofs(on: bool) -> void:
	_world.roofs.unseen = on
	_world.hud.toast("Roofs hidden" if on else "Roofs shown")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not enabled() or _world.is_over() or _world.player.locked:
		return
	if key.is_action_pressed("attack"):  # twice quickly: fly, or land. It still swings
		var now := Time.get_ticks_msec() / 1000.0
		if now - _tapped < DOUBLE_TAP:
			noclip = not noclip
			apply()
			_world.hud.toast("Flying" if noclip else "Back on the ground")
			now = -1.0
		_tapped = now
	elif key.physical_keycode == KEY_H and not _is_taken(KEY_H):
		hide_roofs(not _world.roofs.unseen)
	elif key.physical_keycode == KEY_PAGEUP:
		change_level(false)
	elif key.physical_keycode == KEY_PAGEDOWN:
		change_level(true)


func _process(delta: float) -> void:
	if not enabled():
		return
	_lead(delta)
	if roaming and not _world.player.locked:
		away += Input.get_vector("move_left", "move_right", "move_up", "move_down") * AWAY_SPEED * delta
