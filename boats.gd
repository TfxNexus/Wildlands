class_name Boats
extends RefCounted
## Your boats (3.1, D-148): canoe, sailing boat and cargo ship. Unlike the raft they stay where you
## leave them, have a hold and their own health, and can be improved. Sharks and rocks harm the
## boat, not you. One that sinks lies on the bottom with what was in it. Numbers: data/boats.json,
## pictures: boat_picture.gd, on board: boat.gd and player.gd, the page: boat_menu.gd.
##
## GameState.boats: {"id", "kind", "at" (px), "way" (where the bow points, one of eight), "health",
## "parts" (what you built in), "hold" (slots, as in a chest), "sunk"}. GameState.boat: yours now.

const PLATES_ROCK := 0.5        # of the damage
const MORE_ROOM := 9            # slots
const LOW := 0.3                # of its health: it leaks
const REACH := 14.0             # px around the hull where you can grab it
const LAUNCH := 7               # tiles: how far out a big boat may have to lie
const STEP_OFF := 34.0          # px from the hull to the land you step on
const MOST := 20                # in a save
const LIGHT := 96.0             # px
const HAVEN := 260.0           # px from a harbour or landing
const CARE := 2.0               # seconds for 1 health in a harbour
const UNDER := Color(0.55, 0.78, 1.0, 0.42)
const SUNK := Color(0.76, 0.9, 0.96)
const TILT := 0.16

var _world: Node2D
var _shown := {}                # id -> Lying
var _pause := 0.0               # after a bump
var _leaks := false
var _care := 0.0
var _my_light: PointLight2D


## A boat that nobody is on.
class Lying extends Node2D:
	var picture := BoatPicture.new()
	var light: PointLight2D
	var time := randf() * 3.0

	func _init() -> void:
		add_child(picture.behind)
		add_child(picture.front)


func _init(world: Node2D) -> void:
	_world = world


# --- What a boat can do --------------------------------------------------------------------------

static func name_of(boat: Dictionary) -> String:
	return ItemDefs.display_name(boat["kind"])


static func cell_of(boat: Dictionary) -> Vector2i:
	return Vector2i((boat["at"] / 16.0).floor())


static func full_slots(boat: Dictionary) -> int:
	return boat["hold"].filter(func(slot: Variant) -> bool: return slot != null).size()


## The one you are on, {} for none.
func mine() -> Dictionary:
	return by_id(GameState.boat) if GameState.boat != 0 else {}


static func by_id(id: int) -> Dictionary:
	for boat in GameState.boats:
		if boat["id"] == id:
			return boat
	return {}


## The boat closest to a point, {} if there is none this near to its hull.
func near(at: Vector2, reach: float, sunk: bool = false) -> Dictionary:
	var best := {}
	for boat in GameState.boats:
		if boat["sunk"] != sunk or boat["id"] == GameState.boat:
			continue
		var away := _gap(boat, at)
		if away <= reach:
			reach = away
			best = boat
	return best


## px from a point to the hull, 0 on it.
static func _gap(boat: Dictionary, at: Vector2) -> float:
	var along := Vector2(boat["way"]).normalized() * maxf(0.0, BoatDefs.half(boat).x - BoatDefs.half(boat).y)
	along.y *= 0.7
	var on := Geometry2D.get_closest_point_to_segment(at, boat["at"] - along, boat["at"] + along)
	return maxf(0.0, at.distance_to(on) - BoatDefs.half(boat).y)


## Is there water enough? The same box whichever way it points, so it never gets stuck by turning.
func fits(at: Vector2, size: Vector2) -> bool:
	for x: float in _across(size.x):
		for y: float in _across(size.y):
			if not _is_free(at + Vector2(x, y)):
				return false
	return true


static func _across(far: float) -> Array:
	return [-far, 0.0, far] if far <= 15.0 else [-far, -far / 2.0, 0.0, far / 2.0, far]


func _is_free(at: Vector2) -> bool:
	var cell: Vector2i = _world.cell_on(at, 0)
	return _world.get_tile(cell) == _world.T.WATER and not _world.heights.is_cliff(cell) and not _world.seabed.blocks(at)


# --- Getting on and off ------------------------------------------------------------------------------

## Right click or the use key: launches the boat you hold, boards one, or opens the page of yours.
func use(cell: Vector2i) -> bool:
	if _world.level != 0 or _world.map == null and not BoatDefs.is_boat(_world.inventory.held()):
		return false
	var held: String = _world.inventory.held()
	var at: Vector2 = _world.get_global_mouse_position() if _world.controls.mouse_aim else _world.cell_to_world(cell)
	var boat := near(at, REACH)
	if not boat.is_empty() and _gap(boat, _world.player.position) <= 44.0 + _world.player.hull.x:
		board(boat)
		return true
	if BoatDefs.is_boat(held) and _world.get_tile(cell) == _world.T.WATER:
		launch(held, cell)
		return true
	var own := mine()
	if own.is_empty():
		return false
	if _world.controls.mouse_aim and _gap(own, at) <= 2.0:
		_world.boat_menu.open(own)
		return true
	return false


func launch(kind: String, cell: Vector2i) -> bool:
	if _world.map == null:
		_world.hud.toast("Only a raft gets away from this island")
		return false
	if GameState.boats.size() >= MOST:
		_world.hud.toast("You have too many boats")
		return false
	var size := Vector2(BoatDefs.def(kind)["half"][0], BoatDefs.def(kind)["half"][1])
	var spot := _free_spot(_world.cell_to_world(cell), size)
	if spot == Vector2.INF:
		_world.hud.toast("Not enough water here for a %s" % ItemDefs.display_name(kind).to_lower())
		return false
	if not Crafting.costless:
		_world.inventory.remove(kind, 1)
	var boat := make(kind, spot, Vector2i(1, 0) if _world.player.facing.x >= 0 else Vector2i(-1, 0))
	_world.audio.play("splash")
	board(boat)
	return true


## The closest place with room for a hull, INF if there is none.
func _free_spot(middle: Vector2, size: Vector2) -> Vector2:
	var spot := Vector2.INF
	for ring in range(0, LAUNCH):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var at := middle + Vector2(x, y) * 8.0
				if maxi(absi(x), absi(y)) == ring and fits(at, size) and (spot == Vector2.INF or at.distance_to(middle) < spot.distance_to(middle)):
					spot = at
		if spot != Vector2.INF:
			break
	return spot


static func make(kind: String, at: Vector2, way: Vector2i) -> Dictionary:
	var id := 1
	for other in GameState.boats:
		id = maxi(id, int(other["id"]) + 1)
	var hold := []
	hold.resize(int(BoatDefs.def(kind)["hold"]))
	var boat := {"id": id, "kind": kind, "at": at, "way": way, "health": float(BoatDefs.def(kind)["health"]), "parts": [], "hold": hold, "sunk": false}
	GameState.boats.append(boat)
	return boat


func board(boat: Dictionary) -> void:
	leave()
	if not fits(boat["at"], BoatDefs.half(boat)):   # something was built there, or a rock is new
		var spot := _free_spot(boat["at"], BoatDefs.half(boat))
		boat["at"] = spot if spot != Vector2.INF else boat["at"]
	_world.fishing.cancel()
	_world.player.stand_up()
	GameState.boating = true
	GameState.boat = boat["id"]
	_leaks = boat["health"] < BoatDefs.most_health(boat) * LOW
	_world.player.position = boat["at"]
	_world.player.set_boating(true)
	_world.player.set_boat(boat)
	_drop(boat["id"])
	_world.stats.changed.emit()
	_world.audio.play("craft")
	_world.hud.toast("Right click land to go ashore, the boat for its hold. %s to dive" % Keybinds.name_of("dive"), 4.0)


## Your boat stays here. You are on nothing, or on the raft.
func leave() -> void:
	if GameState.boat == 0:
		return
	GameState.boat = 0
	_world.player.set_boat({})
	_light_up(null, {}, 0.0)
	_world.stats.changed.emit()


## Right click on land: the nearest ground in that direction.
func land(cell: Vector2i) -> void:
	var to := _shore(cell)
	if to == Vector2.INF:
		_world.boat_menu.open(mine())
		return
	leave()
	_world.flow.go_ashore(_world.cell_on(to, 0))


## Where you would step off, INF if there is no land that way.
func _shore(cell: Vector2i) -> Vector2:
	var from: Vector2 = _world.player.position
	var aimed: Vector2 = _world.get_global_mouse_position() if _world.controls.mouse_aim else _world.cell_to_world(cell)
	if _world.controls.mouse_aim and not _world.is_walkable(aimed):
		return Vector2.INF
	var way := (aimed - from).normalized()
	var best := Vector2.INF
	var size: Vector2 = _world.player.hull
	var tiles := Vector2i(((size + Vector2.ONE * STEP_OFF) / 16.0).ceil())
	for x in range(-tiles.x, tiles.x + 1):
		for y in range(-tiles.y, tiles.y + 1):
			var at: Vector2 = _world.cell_to_world(_world.cell_on(from, 0) + Vector2i(x, y))
			var gap := ((at - from).abs() - size).max(Vector2.ZERO)
			if gap.length() > STEP_OFF or way.dot((at - from).normalized()) < 0.4 or not _world.is_walkable(at) or not _world.bodies.has_room(at):
				continue
			if best == Vector2.INF or at.distance_to(aimed) < best.distance_to(aimed):
				best = at
	return best


## With the keys you aim over the side of your boat, not at its planks.
func beside(cell: Vector2i) -> Vector2i:
	var way: Vector2i = _world.player.facing
	var from: Vector2 = _world.player.position
	var side: Vector2 = _world.player.hull + Vector2(4, 4)
	for i in 4:
		var away: Vector2 = (_world.cell_to_world(cell) - from).abs()
		if away.x > side.x or away.y > side.y:
			break
		cell += way
	return cell


# --- Harm and repair ----------------------------------------------------------------------------------

## A hit meant for you. True if a boat takes it.
func takes(amount: float) -> bool:
	var boat := mine()
	if boat.is_empty() or GameState.diving:
		return false
	hurt(boat, amount * (1.0 - _world.survival.worn_share("hull_guard")))
	return true


func hurt(boat: Dictionary, amount: float) -> void:
	if _world.stats.invincible or boat.is_empty():
		return
	boat["health"] = maxf(0.0, boat["health"] - amount)
	_world.player.flash_boat()
	_world.impacts.shake(Impacts.HURT_SHAKE)
	_world.audio.play("chop")
	_world.stats.changed.emit()
	if boat["health"] <= 0.0:
		_sink(boat)
	elif boat["health"] < BoatDefs.most_health(boat) * LOW and not _leaks:
		_leaks = true
		_world.hud.toast("Your boat is leaking! Repair it", 3.0)


## You ran into something at `speed` (1: walking pace). Land is soft, rocks are not.
func bump(at: Vector2, speed: float) -> void:
	var boat := mine()
	var rules: Dictionary = BoatDefs.data()["rock"]
	if _pause > 0.0 or boat.is_empty() or speed < float(rules["from"]):
		return
	for x: float in _across(_world.player.hull.x):
		for y: float in _across(_world.player.hull.y):
			if _world.seabed.is_rock(at + Vector2(x, y)):
				_pause = float(rules["pause"])
				hurt(boat, float(rules["damage"]) * (speed - 0.3) * (PLATES_ROCK if "plates" in boat["parts"] else 1.0))
				return


## You hold on to a few planks, which float like the raft. The rest lies on the bottom.
func _sink(boat: Dictionary) -> void:
	boat["sunk"] = true
	boat["at"] = _world.player.position
	boat["parts"] = []
	for id: String in BoatDefs.def(boat["kind"])["salvage"]:
		ChestSlots.add(boat["hold"], id, int(BoatDefs.def(boat["kind"])["salvage"][id]), 0, true)
	if _world.storage_menu.is_open:
		_world.storage_menu.set_open(false)
	_world.boat_menu.set_open(false)
	leave()
	_world.player.set_boating(true)
	_world.audio.play("splash")
	_world.seabed.splash(boat["at"])
	GameState.count("boats_lost")
	_world.hud.toast("Your boat went down! You hold on to its planks. Dive for what was in it", 5.0)


## "3 wood, 1 resin". A group has the name of the group.
static func in_words(inputs: Dictionary) -> String:
	return ", ".join(inputs.keys().map(func(id: String) -> String:
		return "%d %s" % [inputs[id], id.replace("_", " ") if Crafting.members(id).size() > 1 else ItemDefs.display_name(id).to_lower()]))


## A boat's page asks for this: costs like those of a recipe.
static func _bill(inputs: Dictionary) -> Dictionary:
	return {"id": "boat", "inputs": inputs, "output": {"wood": 0}, "also": {"plant_cloth": ["cotton_cloth", "wool_cloth", "silk_cloth"]}}


func can_pay(inputs: Dictionary) -> bool:
	return Crafting.costless or not Crafting._bill(_bill(inputs), _world.inventory, 1).is_empty()


func pay(inputs: Dictionary) -> bool:
	if not can_pay(inputs):
		_world.hud.toast("Not enough materials")
		return false
	if not Crafting.costless:
		var bill := Crafting._bill(_bill(inputs), _world.inventory, 1)
		for id: String in bill:
			_world.inventory.remove(id, bill[id])
	return true


func repair(boat: Dictionary) -> bool:
	if boat["health"] >= BoatDefs.most_health(boat) or not pay(BoatDefs.data()["repair"]["inputs"]):
		return false
	boat["health"] = minf(BoatDefs.most_health(boat), boat["health"] + float(BoatDefs.data()["repair"]["part"]))
	_leaks = boat["health"] < BoatDefs.most_health(boat) * LOW
	_world.audio.play("craft")
	_world.stats.changed.emit()
	return true


func build_in(boat: Dictionary, part: String) -> bool:
	if part in boat["parts"] or not pay(BoatDefs.def(boat["kind"])["parts"][part]["inputs"]):
		return false
	boat["parts"].append(part)
	if part == "room":
		boat["hold"].resize(boat["hold"].size() + MORE_ROOM)
	elif part == "plates":
		boat["health"] += BoatDefs.most_health(boat) - float(BoatDefs.def(boat["kind"])["health"])
	if GameState.boat == boat["id"]:
		_world.player.set_boat(boat)
	_drop(boat["id"])
	_world.audio.play("craft")
	_world.stats.changed.emit()
	return true


## The town whose harbour or landing a boat lies at, or NONE.
func haven(boat: Dictionary) -> Vector2i:
	for town: Vector2i in GameState.settlements:
		var stand := Trade.stand(town, "boat")
		if stand != Trade.NONE and _world.cell_to_world(stand).distance_to(boat["at"]) <= HAVEN:
			return town
	return Trade.NONE


## A finished harbour looks after the boats that lie there.
func is_cared_for(boat: Dictionary) -> bool:
	var town := haven(boat)
	return town != Trade.NONE and Works.has(town, "harbour")


## Mends boats in a harbour, also while you are away or asleep.
func advance(seconds: float) -> void:
	_care += seconds
	if _care < CARE:
		return
	var much := floorf(_care / CARE)
	_care -= much * CARE
	for boat in GameState.boats:
		if not boat["sunk"] and boat["health"] < BoatDefs.most_health(boat) and is_cared_for(boat):
			boat["health"] = minf(BoatDefs.most_health(boat), boat["health"] + much)
			if boat["id"] == GameState.boat:
				_leaks = boat["health"] < BoatDefs.most_health(boat) * LOW
				_world.stats.changed.emit()


## Brings the hold into the chests of the town it lies at. Returns how many things went.
func unload(boat: Dictionary) -> int:
	var town := haven(boat)
	if town == Trade.NONE:
		return 0
	_world.settlers.look(town)   # also a chest you put down just now
	var went := 0
	var hold: Array = boat["hold"]
	for i in hold.size():
		if hold[i] == null:
			continue
		var some: int = _world.settlers.store(town, hold[i][0], hold[i][1], hold[i][2])
		went += some
		hold[i][1] -= some
		if hold[i][1] <= 0:
			hold[i] = null
	var left := full_slots(boat)
	_world.hud.toast("The chests of %s take none of it" % Trade.name_of(town) if went == 0 else "%d brought into %s%s" % [went, Trade.name_of(town), ", the rest didn't fit" if left > 0 else ""], 2.5)
	if went > 0:
		_world.audio.play("craft")
		_world.stats.changed.emit()
	return went


## Why you can't take your boat out of the water, "" if you can.
func why_keep(boat: Dictionary) -> String:
	if full_slots(boat) > 0:
		return "Empty the hold first"
	if boat["health"] < BoatDefs.most_health(boat):
		return "Repair it first"
	if _world.inventory.count(boat["kind"]) > 0:
		return "You carry one already"
	return "" if _any_shore() != Vector2.INF else "Only beside land"


func _any_shore() -> Vector2:
	var way: Vector2i = _world.player.facing
	for step: Vector2i in [way, Vector2i(-way.y, way.x), Vector2i(way.y, -way.x), -way]:
		var mouse: bool = _world.controls.mouse_aim
		_world.controls.mouse_aim = false
		var to := _shore(_world.cell_on(_world.player.position, 0) + step * 4)
		_world.controls.mouse_aim = mouse
		if to != Vector2.INF:
			return to
	return Vector2.INF


## Back into your bag. What you built in comes back as materials.
func take_up(boat: Dictionary) -> bool:
	if why_keep(boat) != "":
		_world.hud.toast(why_keep(boat))
		return false
	var to := _any_shore()
	leave()
	GameState.boats.erase(boat)
	_world.flow.go_ashore(_world.cell_on(to, 0))
	_world.inventory.add(boat["kind"], 1)
	if not Crafting.costless:
		for part: String in boat["parts"]:
			_world.building.keep(BoatDefs.def(boat["kind"])["parts"][part]["inputs"], _world.cell_on(to, 0))
	return true


## Under water: right click on your sunken boat opens its hold.
func open_sunk(cell: Vector2i) -> bool:
	var at: Vector2 = _world.get_global_mouse_position() if _world.controls.mouse_aim else _world.cell_to_world(cell)
	var boat := near(at, REACH, true)
	if boat.is_empty() or _gap(boat, _world.player.position) > 40.0:
		return false
	_world.storage_menu.open_hold(boat)
	return true


# --- What you see ----------------------------------------------------------------------------------------

func update(delta: float) -> void:
	_pause = maxf(0.0, _pause - delta)
	var own := mine()
	if GameState.boat != 0 and (own.is_empty() or not _world.player.boating or _world.level != 0):
		leave()
		own = {}
	var dark := CampfireLights.darkness(_world.clock.color)
	if not own.is_empty():
		own["at"] = _world.player.position
		own["way"] = _world.player.boat_way()
	_light_up(_world.player, own, dark)
	for boat in GameState.boats.duplicate():
		if boat["sunk"] and full_slots(boat) == 0 and not (_world.storage_menu.is_open and _world.storage_menu.boat == boat):
			GameState.boats.erase(boat)
			_drop(boat["id"])
			continue
		if boat["id"] == GameState.boat:
			continue
		var seen: bool = _world.level == 0 and _world._chunks.is_drawn(cell_of(boat))
		if not seen:
			_drop(boat["id"])
			continue
		if not _shown.has(boat["id"]):
			_shown[boat["id"]] = _show(boat)
		_move(_shown[boat["id"]], boat, delta, dark)


func _show(boat: Dictionary) -> Lying:
	var one := Lying.new()
	one.picture.dress(boat["kind"], boat["parts"])
	one.picture.way = boat["way"]
	if "lamp" in boat["parts"]:
		one.light = _world.lights.make_light(LIGHT, 0.0, Color(1.0, 0.82, 0.55))
		one.add_child(one.light)
	_world.add_child(one)
	return one


func _move(one: Lying, boat: Dictionary, delta: float, dark: float) -> void:
	one.time += delta
	one.position = boat["at"]
	var under: bool = boat["sunk"]
	one.rotation = TILT if under else 0.0
	one.modulate = Color.WHITE if not under else SUNK if GameState.diving else UNDER
	one.z_index = 12 if under and GameState.diving else -1 if under else 0
	one.picture._foam.visible = not under
	one.picture.place(0.0 if under else roundf(sin(one.time * 1.7) * 0.7), false)
	if one.light != null:
		one.light.position = one.picture._light.position
		one.light.energy = dark


func _light_up(on: Node2D, boat: Dictionary, dark: float) -> void:
	var lit: bool = on != null and not boat.is_empty() and "lamp" in boat["parts"]
	if lit and _my_light == null:
		_my_light = _world.lights.make_light(LIGHT, 0.0, Color(1.0, 0.82, 0.55))
		on.add_child(_my_light)
	if _my_light != null:
		_my_light.visible = lit
		_my_light.energy = dark


func _drop(id: int) -> void:
	if _shown.has(id):
		(_shown[id] as Node).queue_free()
		_shown.erase(id)


## The hull from below, for divers.
static func draw_shadow(on: CanvasItem, boat: Dictionary, colour: Color) -> void:
	var kind := BoatDefs.def(boat["kind"])
	var cell := int(kind["cell"])
	var way: Vector2i = boat["way"]
	var column: int = BoatPicture.COLUMNS[Vector2i(absi(way.x), way.y)]
	var sheet: Texture2D = load("res://assets/art/boat_%s.png" % boat["kind"])
	on.draw_texture_rect_region(sheet, Rect2(-cell / 2.0, int(kind["seat"]) - cell, cell if way.x >= 0 else -cell, cell),
		Rect2(column * cell, BoatPicture.HULL * cell, cell, cell), colour)


# --- In a save -----------------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.boats.map(func(boat: Dictionary) -> Array:
		return [boat["kind"], [boat["id"], snappedf(boat["at"].x, 0.1), snappedf(boat["at"].y, 0.1), boat["way"].x, boat["way"].y, snappedf(boat["health"], 0.1), int(boat["sunk"])],
			boat["parts"], boat["hold"]])


static func from_rows(rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Array in rows.slice(0, MOST):
		if not BoatDefs.is_boat(row[0]):
			continue
		var n: Array = row[1]
		var way := Vector2i(clampi(int(n[3]), -1, 1), clampi(int(n[4]), -1, 1))
		var hold: Array = row[3].map(func(slot: Variant) -> Variant: return null if slot == null or not ItemDefs.has_item(slot[0]) else [String(slot[0]), int(slot[1]), int(slot[2])])
		var parts: Array = row[2].filter(func(part: String) -> bool: return BoatDefs.def(row[0])["parts"].has(part))
		var least := int(BoatDefs.def(row[0])["hold"]) + (MORE_ROOM if "room" in parts else 0)
		if hold.size() < least:
			hold.resize(least)
		out.append({"id": int(n[0]), "kind": String(row[0]), "at": Vector2(n[1], n[2]), "way": way if way != Vector2i.ZERO else Vector2i(1, 0),
			"health": float(n[5]), "parts": parts, "hold": hold, "sunk": int(n[6]) != 0})
	return out
