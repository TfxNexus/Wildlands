class_name FieldThings
extends Node2D
## What helps a field (2.9, D-137): sprinklers that water it, scarecrows that keep crows off it, and
## the crows. A glass roof does its part in farm.gd (under_glass()). How far each one reaches is
## "reach" in data/tiles.json: so many tiles each way. Numbers: "fields" in data/balance.json.
##
## GameState.sprinklers: cell -> water left. One round of watering takes one. Time passes for all of
## them wherever you are, asleep too (advance()). This node draws the water they throw.

const TICK := 1.0              # seconds between two looks
const FULL := 4                # columns with water in the tank, then one without
const CELL := 48               # px, one picture in field_things.png
const SPRAY := 3.0             # seconds
const TURN := 0.12             # seconds for each picture of the turning head
const NOZZLE := {"sprinkler": 19.0, "large_sprinkler": 25.0, "electric_sprinkler": 22.0}   # px over the ground
const DROPS := 26              # for each tile of reach
const CROW := "crow"

var _world: Node2D
var _wait := 0.0
var _sprays := {}              # cell -> seconds it goes on
var _crow_wait := 0.0
var _crows: Array = []         # [Critter, the cell it eats from, seconds it still needs]
var _told_day := -1            # the last day you were told about crows


func _init(world: Node2D) -> void:
	_world = world
	z_index = 1
	_crow_wait = Balance.num("fields", "crow_every") * 0.6
	_world.tile_changed.connect(_on_tile_changed)


# --- What there is ----------------------------------------------------------------------------

static func is_sprinkler(tile: int) -> bool:
	return TileDefs.get_def(tile).has("sprinkler")


## How many tiles each way an item or a tile works, 0 if it doesn't.
static func reach_of(id: String) -> int:
	return reach_on(TileDefs.id_of(Building.PIECES[id])) if Building.PIECES.has(id) else 0


static func reach_on(tile: int) -> int:
	return int(TileDefs.get_def(tile).get("reach", 0))


func tank(cell: Vector2i) -> int:
	return int(TileDefs.get_def(_world.get_tile(cell))["sprinkler"])


## For chunk_renderer.gd: is there water in it?
func column(cell: Vector2i) -> int:
	return 0 if GameState.sprinklers.get(cell, 0) > 0 else FULL


## Is there a scarecrow near this cell?
func is_guarded(cell: Vector2i) -> bool:
	var tile := TileDefs.id_of("SCARECROW")
	var reach := reach_on(tile)
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			if _world.get_tile(cell + Vector2i(x, y)) == tile:
				return true
	return false


# --- Your hands -------------------------------------------------------------------------------

## Right click or the use key: fills a sprinkler, or tells how it is. False if there is none here.
func use(cell: Vector2i) -> bool:
	if _world.player.boating or not is_sprinkler(_world.get_tile(cell)) or GameState.machines.has(cell):   # machines.gd has those with power
		return false
	var held: String = _world.inventory.held()
	var pours: bool = ItemDefs.tool_kind(held) == "pour"
	if not pours and held != "water":
		_world.hud.toast(status(cell), 3.0)
		return true
	var worth := 1 if pours else 2
	var takes := ceili(float(tank(cell) - int(GameState.sprinklers.get(cell, 0))) / worth)
	var have: int = GameState.can if pours else _world.inventory.count(held)
	if takes <= 0:
		_world.hud.toast("The tank is full")
		return true
	if have <= 0 and not Crafting.costless:
		_world.hud.toast("The can is empty. Fill it at a pond or a river")
		return true
	if not Crafting.costless:
		takes = mini(takes, have)
		if pours:
			GameState.can -= takes
		else:
			_world.inventory.remove(held, takes)
	_fill(cell, takes * worth)
	_world.effects.pour(held, cell)
	_world.audio.play("eat")
	_world.hud.toast(status(cell), 2.5)
	return true


func _fill(cell: Vector2i, water: int) -> void:
	GameState.sprinklers[cell] = mini(tank(cell), int(GameState.sprinklers.get(cell, 0)) + water)
	_world.redraw(cell)


func status(cell: Vector2i) -> String:
	var water := int(GameState.sprinklers.get(cell, 0))
	var wide := reach_on(_world.get_tile(cell)) * 2 + 1
	if water == 0:
		return "Empty. Fill it with a watering can. It waters %d x %d tiles" % [wide, wide]
	return "Water for %d of %d rounds. It waters %d x %d tiles when they are dry" % [water, tank(cell), wide, wide]


# --- Time ---------------------------------------------------------------------------------------

func advance(delta: float) -> void:
	_wait += delta
	if _wait < TICK:
		return
	_wait = 0.0
	for cell: Vector2i in GameState.sprinklers:
		if GameState.sprinklers[cell] > 0:
			_water_round(cell)


## Waters everything in reach once a crop there runs dry.
func _water_round(cell: Vector2i) -> void:
	var reach := reach_on(int(GameState.places[cell][WorldData.OBJECT]))
	var dry: Array[Vector2i] = []
	var needed := false
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var near := cell + Vector2i(x, y)
			if GameState.farm.has(near) and _world.farm.is_thirsty(near):
				dry.append(near)
				needed = needed or (_world.farm.crop_at(near) != "" and not _world.farm.is_wet(near) and not _world.farm.is_ripe(near))
	if not needed:
		return
	for near in dry:
		_world.farm.wet(near)
	if not GameState.machines.has(cell):
		GameState.sprinklers[cell] -= 1
	if _in_sight(cell):
		_sprays[cell] = SPRAY
	if GameState.sprinklers[cell] == 0:
		_world.redraw(cell)


func _process(delta: float) -> void:
	if not _world.get_tree().paused:
		_live_crows(delta)
	if _sprays.is_empty():
		return
	for cell: Vector2i in _sprays.keys():
		_sprays[cell] -= delta
		var sprite: Sprite2D = _world._chunks.objects.get(cell)
		if sprite == null or not is_sprinkler(_world.get_tile(cell)):
			_sprays.erase(cell)
			continue
		var over: bool = _sprays[cell] <= 0.0
		sprite.region_rect.position.x = CELL * (column(cell) if over else int(_sprays[cell] / TURN) % FULL)
		if over:
			_sprays.erase(cell)
	queue_redraw()


## Drops on their way out of the turning head, and the rings where they land.
func _draw() -> void:
	for cell: Vector2i in _sprays:
		var at: Vector2 = _world.cell_to_world(cell)
		var kind := String(TileDefs.get_def(_world.get_tile(cell))["name"]).to_lower()
		var high: float = NOZZLE[kind]
		var reach := reach_on(_world.get_tile(cell))
		var now: float = SPRAY - _sprays[cell]
		var arms := 4 if reach > 1 else 2
		for i in DROPS * arms * reach:
			var born := fmod(i * 0.618, 1.0) * 0.55
			var age := fmod(now + born, 0.55) / 0.55
			if now + born - age * 0.55 > SPRAY - 0.55 or now < age * 0.55:
				continue   # the last ones are out, or the first ones not yet
			var way := Vector2.from_angle((now - age * 0.55) * -4.2 + TAU * (i % arms) / arms + sin(i * 7.3) * 0.25)
			var far := (reach + 0.45) * 16.0 * (0.35 + 0.65 * fmod(i * 0.382, 1.0))
			var spot := at + way * far * age * Vector2(1.0, 0.86)
			var up := high * (1.0 - age) + sin(age * PI) * 9.0
			if age > 0.9:
				draw_rect(Rect2(spot.round() - Vector2(1, 0), Vector2(3, 1)), Color("e4fbf2", 0.4))
			else:
				draw_rect(Rect2((spot - Vector2(0, up)).round(), Vector2(1, 1) if i % 4 == 0 else Vector2(1, 2)), Color("78c8e8", 0.95) if i % 3 else Color("e4fbf2", 0.95))


# --- Crows ----------------------------------------------------------------------------------------

func _in_sight(cell: Vector2i) -> bool:
	var away: Vector2 = (_world.cell_to_world(cell) - ViewZoom.centre_of(_world)).abs()
	return Levels.of(cell) == _world.level and _world._chunks.is_drawn(cell) and away.x < ViewZoom.half_view().x and away.y < ViewZoom.half_view().y


## Now and then, by day, crows come to crops you can see that no scarecrow watches. They set a crop
## back a little unless you walk up to them. Small gardens are left alone.
func _live_crows(delta: float) -> void:
	for visit: Array in _crows.duplicate():
		var one: Variant = visit[0]
		if not is_instance_valid(one) or one.is_queued_for_deletion() or one.state == "leave":
			_crows.erase(visit)
		elif one.state == "ground":
			visit[2] -= delta
			if visit[2] <= 0.0:
				_eat(visit[1])
				one.leave(_world.player.position)
				_crows.erase(visit)
	_crow_wait -= delta
	if _crow_wait <= 0.0:
		_crow_wait = Balance.num("fields", "crow_every") * randf_range(0.7, 1.4)
		if _world.small_life.enabled and not _world.clock.is_night() and _world.level == 0:
			send_crows()


## The crops near you that crows could eat from.
func open_crops() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in GameState.farm:
		if _world.farm.crop_at(cell) != "" and not _world.farm.is_tree(cell) and _world.farm.stage(cell) >= 2 \
				and _in_sight(cell) and not GameState.roofs.has(cell):
			out.append(cell)
	return out


## Returns how many come.
func send_crows() -> int:
	var crops := open_crops()
	if crops.size() < Balance.num("fields", "crow_from"):
		return 0
	crops = crops.filter(func(cell: Vector2i) -> bool:
		return _world.cell_to_world(cell).distance_to(_world.player.position) > 64.0 and not is_guarded(cell))
	crops.shuffle()
	var many := mini(randi_range(2, 3), crops.size())
	for i in many:
		var spot: Vector2 = _world.cell_to_world(crops[i]) + Vector2(randf_range(-4, 4), 4)
		_crows.append([_world.small_life.send(CROW, spot), crops[i], Balance.num("fields", "crow_eats")])
	if many > 0 and _told_day != _world.clock.day:
		_told_day = _world.clock.day
		_world.hud.toast("Crows are after your crops! Chase them off. A scarecrow keeps them away", 3.5)
	return many


## Nothing dies: the crop only has to grow a part of it again.
func _eat(cell: Vector2i) -> void:
	if _world.farm.crop_at(cell) != "":
		_world.farm.set_back(cell, Balance.num("fields", "crow_takes"))
		_world.effects.puff(cell)


func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	if not is_sprinkler(new):
		GameState.sprinklers.erase(cell)
		_sprays.erase(cell)
	elif not GameState.sprinklers.has(cell):
		GameState.sprinklers[cell] = 0


# --- Creative mode ----------------------------------------------------------------------------

func fill_all() -> int:
	for cell: Vector2i in GameState.sprinklers:
		if not GameState.machines.has(cell):
			_fill(cell, 1000)
	return GameState.sprinklers.size()


## A greenhouse beside you with crops and a sprinkler, and a field with a scarecrow in front of it.
## False if there is no open ground for it.
func make_greenhouse(around: Vector2i) -> bool:
	var house := Rect2i(around + Vector2i(-4, -8), Vector2i(9, 7))
	var field := Rect2i(around + Vector2i(-3, 2), Vector2i(7, 3))
	for box: Rect2i in [house, field]:
		for x in range(box.position.x, box.end.x):
			for y in range(box.position.y, box.end.y):
				var cell := Vector2i(x, y)
				if _world.farm.why_not(cell) != "" or not _world.building.can_place("glass_wall", cell):
					return false
	var inner := house.grow(-1)
	var door := Vector2i(around.x, house.end.y - 1)
	var kinds: Array = Farm.crops().keys().filter(func(id: String) -> bool: return not Farm.rule(id).get("tree", false))
	for x in range(house.position.x, house.end.x):
		for y in range(house.position.y, house.end.y):
			var cell := Vector2i(x, y)
			if cell == door:
				_world.building.put("door", cell)
			elif not inner.has_point(cell):
				_world.building.put("glass_wall", cell)
			elif x != around.x:
				_plant(cell, kinds[posmod(y * 7 + x, kinds.size())])
	for x in range(field.position.x, field.end.x):
		for y in range(field.position.y, field.end.y):
			_plant(Vector2i(x, y), kinds[posmod(x, kinds.size())])
	for spot: Array in [["large_sprinkler", inner.get_center()], ["scarecrow", around + Vector2i(4, 3)], ["sprinkler", around + Vector2i(0, 3)]]:
		if _world.farm.crop_at(spot[1]) != "":
			_world.farm.clear(spot[1])
		_world.building.put(spot[0], spot[1])
	fill_all()
	return _world.roofs.put_on("glass_roof", inner.position)


func _plant(cell: Vector2i, crop: String) -> void:
	_world.set_tile(cell, TileDefs.id_of(Farm.TILE))
	GameState.farm[cell]["crop"] = crop
	GameState.farm[cell]["likes"] = _world.farm.likes(crop, cell)
	GameState.farm[cell]["grown"] = float(Farm.rule(crop)["seconds"]) * randf_range(0.5, 0.9)
	_world.farm.wet(cell)


# --- Saving -----------------------------------------------------------------------------------

## [x, y, level, water] each.
static func to_rows(sprinklers: Dictionary) -> Array:
	return sprinklers.keys().map(func(cell: Vector2i) -> Array: return Levels.to_row(cell) + [sprinklers[cell]])


## `places` are the changed tiles of the same save: every sprinkler in them gets an entry.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var out := {}
	for cell: Vector2i in places:
		if is_sprinkler(int(places[cell][WorldData.OBJECT])):
			out[cell] = 0
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if out.has(cell):
			out[cell] = clampi(int(row[3]), 0, int(TileDefs.get_def(int(places[cell][WorldData.OBJECT]))["sprinkler"]))
	return out
