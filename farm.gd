class_name Farm
extends RefCounted
## Fields (2.9, D-133). A hoe turns grass or dirt into tilled soil, a cover on the ground
## ("field" in data/tiles.json). Seeds go on it, a watering can wets it, and while it is wet the
## crop grows. Dry soil only makes it wait. What grows is in data/crops.json.
## Everything is counted in seconds of play and kept in GameState.farm, so a field grows on
## while you are far away.

const TILE := "TILLED"
const RIPE := 4           # the last of the five pictures in crops.png
const TICK := 0.5         # seconds between two looks at the fields
const CELL := 32          # px, one picture in crops.png
const SHEET := "res://assets/art/crops.png"
const DATA := "res://data/crops.json"

static var _crops := {}   # id -> its entry in crops.json
static var _seeds := {}   # item id of a seed -> crop id

var _world: Node2D
var _wait := 0.0
var _told_water := false  # the hint about watering has been shown


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)


# --- What there is ----------------------------------------------------------------------

static func crops() -> Dictionary:
	if _crops.is_empty():
		var parsed: Variant = ItemDefs.load_json(DATA)
		if typeof(parsed) == TYPE_DICTIONARY:
			for crop: Dictionary in parsed["crops"]:
				_crops[crop["id"]] = crop
				_seeds[crop["seed"]] = crop["id"]
	return _crops


static func is_seed(id: String) -> bool:
	crops()
	return _seeds.has(id)


## Hoe, watering can and seeds: they work on the exact tile you point at.
static func is_for_fields(id: String) -> bool:
	return is_seed(id) or ItemDefs.tool_kind(id) in ["till", "pour"]


static func new_field() -> Dictionary:
	return {"crop": "", "grown": 0.0, "wet": 0.0, "bare": 0.0}


func is_field(cell: Vector2i) -> bool:
	return _world.get_tile(cell) == TileDefs.id_of(TILE)


## The crop on a cell, or "".
func crop_at(cell: Vector2i) -> String:
	return GameState.farm[cell]["crop"] if GameState.farm.has(cell) else ""


## Which picture: 0 sown to 4 ripe.
func stage(cell: Vector2i) -> int:
	return _stage(GameState.farm[cell])


static func _stage(field: Dictionary) -> int:
	return mini(RIPE, int(RIPE * float(field["grown"]) / float(crops()[field["crop"]]["seconds"])))


func is_ripe(cell: Vector2i) -> bool:
	return crop_at(cell) != "" and stage(cell) == RIPE


func is_wet(cell: Vector2i) -> bool:
	return GameState.farm.has(cell) and GameState.farm[cell]["wet"] > 0.0


# --- Your hands ---------------------------------------------------------------------------

## What a swing with this kind of tool does here: "ok" or "" (nothing). For aim.gd.
func judge(cell: Vector2i, kind: String) -> String:
	if is_ripe(cell) or (kind == "dig" and is_field(cell)):
		return "ok"
	return "ok" if kind == "till" and why_not(cell) == "" else ""


## "" if a hoe can till this, otherwise the reason.
func why_not(cell: Vector2i) -> String:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if def.has("field"):
		return "This is tilled already"
	if Levels.of(cell) != 0 or not def.get("till", false):
		if Levels.is_cave(cell):
			return "Crops need the open sky"
		return "Nothing grows here. Lay a dirt block first" if def.has("block") else "You can't till this"
	if _world.heights.is_slope(cell) or _world.heights.is_edge(cell):
		return "Too steep for a field"
	if not _world.landmarks.homes.owner_of(cell).is_empty():
		return Homes.THEIRS
	return "Something is in the way" if _world.landmarks.blocks(cell) or not _world.in_bounds(cell) else ""


## A swing at a field, or with a hoe at the ground. False if the swing is for something else.
func strike(cell: Vector2i, quiet: bool = false) -> bool:
	var kind := ItemDefs.tool_kind(_world.inventory.held())
	if is_ripe(cell):
		harvest(cell)
		return true
	if is_field(cell):
		if kind == "dig":
			clear(cell)
		elif not quiet and crop_at(cell) != "":
			_world.hud.toast(status(cell))
		return true
	if kind != "till" or TileDefs.get_def(_world.get_tile(cell)).has("harvest"):
		return false
	var why := why_not(cell)
	if why == "" and not _world.stats.spend_stamina(Balance.num("farm", "hoe_cost")):
		why = "Too tired. Rest a moment"
	if why == "":
		till(cell)
	elif not quiet:
		_world.hud.toast(why)
	return true


## Right click or the use key. False if there is nothing to do here with what you hold.
func use(cell: Vector2i) -> bool:
	var id: String = _world.inventory.held()
	if is_ripe(cell):
		harvest(cell)
	elif is_seed(id):
		plant(id, cell)
	elif ItemDefs.tool_kind(id) == "pour":
		water(cell)
	elif ItemDefs.tool_kind(id) == "till":
		_world.effects.swing(id, Aim.eight(_world.cell_to_world(cell) - _world.player.position))
		strike(cell)
	else:
		return false
	return true


## Would use() do something useful here? For working on with the button held down.
func fits(cell: Vector2i) -> bool:
	var id: String = _world.inventory.held()
	if is_ripe(cell):
		return true
	if is_seed(id):
		return is_field(cell) and crop_at(cell) == ""
	match ItemDefs.tool_kind(id):
		"pour":
			return is_field(cell) and _thirsty(cell) and (GameState.can > 0 or Crafting.costless)
		"till":
			return why_not(cell) == ""
	return false


## In words: how far it is, and what it needs.
func status(cell: Vector2i) -> String:
	var field: Dictionary = GameState.farm[cell]
	var done := int(100.0 * field["grown"] / float(crops()[field["crop"]]["seconds"]))
	return "%s: %d%% grown%s" % [ItemDefs.display_name(field["crop"]), done, "" if field["wet"] > 0.0 else ". Needs water"]


func till(cell: Vector2i) -> void:
	_world.regrow_timers.erase(cell)
	var grassy: bool = TileDefs.get_def(_world.get_tile(cell)).get("creeps", false)
	_world.set_tile(cell, TileDefs.id_of(TILE))
	_world.effects.puff(cell)
	_world.audio.play("mine")
	if grassy and randf() < Balance.num("farm", "seed_chance"):
		_world._gathering.give([{"item": wild_seed(), "min": 1, "max": 2}], _world.cell_to_world(cell))


## What turns up in the grass: common crops more often.
static func wild_seed() -> String:
	var sum := 0.0
	for crop: Dictionary in crops().values():
		sum += float(crop["wild"])
	var roll := randf() * sum
	for crop: Dictionary in crops().values():
		roll -= float(crop["wild"])
		if roll < 0.0:
			return crop["seed"]
	return crops().values()[0]["seed"]


func plant(seed_id: String, cell: Vector2i) -> bool:
	if not is_field(cell):
		_world.hud.toast("Seeds go on tilled soil. A hoe makes it")
		return false
	if crop_at(cell) != "":
		_world.hud.toast(status(cell))
		return false
	if not Crafting.costless and not _world.inventory.remove(seed_id, 1):
		return false
	var field: Dictionary = GameState.farm[cell]
	field["crop"] = _seeds[seed_id]
	field["grown"] = 0.0
	field["bare"] = 0.0
	_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	_world.audio.play("chop")
	_show(cell)
	if not _told_water and field["wet"] <= 0.0:
		_told_water = true
		_world.hud.toast("Water it with a watering can. It only grows in wet soil", 3.0)
	return true


## The watering can: fills up at fresh water, wets a field.
func water(cell: Vector2i) -> bool:
	var most := int(Balance.num("farm", "can"))
	if _world.get_tile(cell) == _world.T.WATER:
		if not Levels.is_cave(cell) and _world._actions.reaches_open_sea(cell):
			_world.hud.toast("Salt water kills plants. Find a pond or a river")
		elif GameState.can >= most:
			_world.hud.toast("The can is full")
		else:
			GameState.can = most
			_world.effects.use("fill", _world.inventory.held(), _world.cell_to_world(cell) - _world.player.position)
			_world.audio.play("eat")
			_world.hud.toast("Filled the can")
			return true
		return false
	if not is_field(cell):
		_world.hud.toast("Point at tilled soil. Water for %d tiles left" % GameState.can)
		return false
	if GameState.can <= 0 and not Crafting.costless:
		_world.hud.toast("The can is empty. Fill it at a pond or a river")
		return false
	if not _thirsty(cell):
		_world.hud.toast("The soil is wet")
		return false
	if not Crafting.costless:
		GameState.can -= 1
	GameState.farm[cell]["wet"] = Balance.num("farm", "wet_seconds")
	GameState.farm[cell]["bare"] = 0.0
	_world.effects.pour(_world.inventory.held(), cell)
	_world.audio.play("eat")
	_show(cell)
	return true


func _thirsty(cell: Vector2i) -> bool:
	return GameState.farm[cell]["wet"] < Balance.num("farm", "wet_seconds") * 0.8


## The soil stays, ready for the next seeds.
func harvest(cell: Vector2i) -> void:
	var crop: Dictionary = crops()[crop_at(cell)]
	GameState.farm[cell]["crop"] = ""
	GameState.farm[cell]["grown"] = 0.0
	GameState.count("plants")
	GameState.count("harvests")
	_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	_world.audio.play("chop")
	_show(cell)
	_world._gathering.give(crop["gives"], _world.cell_to_world(cell))


## A shovel levels the soil again. The seeds of a crop that was still growing come back.
func clear(cell: Vector2i) -> void:
	var crop := crop_at(cell)
	_world.set_tile(cell, _world.data.below_top(cell))
	_world.effects.puff(cell)
	_world.audio.play("mine")
	if crop != "" and not Crafting.costless:
		_world._gathering.give([{"item": crops()[crop]["seed"], "min": 1, "max": 1}], _world.cell_to_world(cell))


# --- Time -----------------------------------------------------------------------------------

## `delta` seconds go by on every field, also far away. It can be a whole night.
func advance(delta: float) -> void:
	_wait += delta
	if _wait < TICK:
		return
	var seconds := _wait
	_wait = 0.0
	var gone: Array[Vector2i] = []
	for cell: Vector2i in GameState.farm:
		var field: Dictionary = GameState.farm[cell]
		var was_wet: bool = field["wet"] > 0.0
		var changed := false
		if field["crop"] != "":
			var before := _stage(field)
			field["grown"] = minf(float(crops()[field["crop"]]["seconds"]), field["grown"] + minf(seconds, field["wet"]))
			changed = _stage(field) != before
		elif not was_wet:
			field["bare"] += seconds
			if field["bare"] >= Balance.num("farm", "bare_seconds"):
				gone.append(cell)
		field["wet"] = maxf(0.0, field["wet"] - seconds)
		if changed or was_wet != (field["wet"] > 0.0):
			_show(cell)
	for cell in gone:   # nobody uses it: it goes back to what it was, once you are near
		if int(_world.data.tiles.get(cell, 0)) == TileDefs.id_of(TILE):
			_world.set_tile(cell, _world.data.below_top(cell))


## Creative mode: everything planted near a cell is ripe at once. Returns how many.
func ripen(around: Vector2i, reach: int) -> int:
	var done := 0
	for cell: Vector2i in GameState.farm:
		var away := cell - around
		if crop_at(cell) != "" and not is_ripe(cell) and maxi(absi(away.x), absi(away.y)) <= reach:
			GameState.farm[cell]["grown"] = float(crops()[crop_at(cell)]["seconds"])
			_show(cell)
			done += 1
	return done


# --- Pictures ---------------------------------------------------------------------------------

func _show(cell: Vector2i) -> void:
	_world._chunks.refresh_field(cell)


## The crop on a cell as a sprite for chunk_renderer.gd, or null.
func picture(cell: Vector2i) -> Sprite2D:
	if crop_at(cell) == "":
		return null
	var s := Sprite2D.new()
	s.texture = load(SHEET)
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(stage(cell) * 2 + _world._chunks.look_of(cell) % 2, int(crops()[crop_at(cell)]["row"])) * CELL, Vector2(CELL, CELL))
	s.offset = Vector2(0, 2 - CELL / 2.0)
	return s


func _on_tile_changed(cell: Vector2i, _old: int, _new: int) -> void:
	if TileDefs.get_def(_world.cover_at(cell)).has("field"):
		if not GameState.farm.has(cell):
			GameState.farm[cell] = new_field()
			_show(cell)
		elif not is_field(cell):   # something was put on top of it
			GameState.farm[cell]["crop"] = ""
	else:
		GameState.farm.erase(cell)


# --- Saving -------------------------------------------------------------------------------------

## [x, y, level, crop, seconds grown, seconds wet, seconds bare] each.
static func to_rows(farm: Dictionary) -> Array:
	var rows := []
	for cell: Vector2i in farm:
		var field: Dictionary = farm[cell]
		rows.append(Levels.to_row(cell) + [field["crop"], field["grown"], field["wet"], field["bare"]])
	return rows


## `places` are the changed tiles of the same save: every field in them gets an entry.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var farm := {}
	var tilled := TileDefs.id_of(TILE)
	for cell: Vector2i in places:
		if int(places[cell][WorldData.COVER]) == tilled:
			farm[cell] = new_field()
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if farm.has(cell):
			farm[cell] = {"crop": String(row[3]) if crops().has(row[3]) else "", "grown": maxf(0.0, float(row[4])),
				"wet": maxf(0.0, float(row[5])), "bare": maxf(0.0, float(row[6]))}
	return farm
