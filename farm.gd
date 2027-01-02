class_name Farm
extends RefCounted
## Fields (2.9, D-133). A hoe turns grass or dirt into tilled soil, a cover on the ground
## ("field" in data/tiles.json). Its soil comes from the ground below. Seeds go on it, a watering can wets it, and while it is wet the
## crop grows. Dry soil only makes it wait. What grows is in data/crops.json.
## Each crop likes one soil and two lands and grows faster there. Fruit trees (D-134) stand on open
## ground, on a tile of their own, and are kept in the same list.
## Everything is counted in seconds of play and kept in GameState.farm, so a field grows on
## while you are far away.

const TILE := "TILLED"
const ORCHARD := "ORCHARD"
const SOILS: Array[String] = ["loam", "sand", "mud", "clay"]   # "till" in data/tiles.json; the order in paths.png
const SOIL_NAMES := {"loam": "good soil", "sand": "sand", "mud": "mud", "clay": "clay"}
const LAND_NAMES := {"snow": "snowland"}
const RIPE := 4           # the last of the five pictures in crops.png
const TICK := 0.5         # seconds between two looks at the fields
const CELL := 32          # px, one picture in crops.png
const SHEET := "res://assets/art/crops.png"
const TREES := "res://assets/art/orchard.png"
const TREE_CELL := 64
const AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const DATA := "res://data/crops.json"
const RICH := {"manure": 1, "compost": 2}   # what you can dig in, worse to better

static var _crops := {}   # id -> its entry in crops.json
static var _seeds := {}   # item id of a seed -> crop id

var _world: Node2D
var _wait := 0.0
var _told_water := false  # the hint about watering has been shown
var _told := ""           # what planting said last, so a whole row says it once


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


static func crop_of(seed_id: String) -> String:
	crops()
	return _seeds.get(seed_id, "")


## Hoe, watering can and seeds: they work on the exact tile you point at.
static func is_for_fields(id: String) -> bool:
	return is_seed(id) or ItemDefs.tool_kind(id) in ["till", "pour"] or RICH.has(id)


static func new_field() -> Dictionary:
	return {"crop": "", "grown": 0.0, "wet": 0.0, "bare": 0.0, "likes": 0, "rich": 0}


static func rule(id: String) -> Dictionary:
	return crops()[id]


func is_field(cell: Vector2i) -> bool:
	return _world.get_tile(cell) == TileDefs.id_of(TILE)


func is_tree(cell: Vector2i) -> bool:
	return crop_at(cell) != "" and rule(crop_at(cell)).get("tree", false)


## The soil of a field: "loam", "sand", "mud" or "clay".
func soil_at(cell: Vector2i) -> String:
	return TileDefs.get_def(_world.ground_type(cell)).get("till", "loam")


## How well a crop likes a place, 0 to 2: one for the soil, one for the land.
func likes(id: String, cell: Vector2i) -> int:
	return int(rule(id)["soil"] == soil_at(cell)) + int(_world.biome_at(cell) in rule(id)["lands"])


## "Likes sand, desert and beach"
static func liking(id: String) -> String:
	var lands: Array = rule(id)["lands"].map(func(land: String) -> String: return LAND_NAMES.get(land, land))
	return "Likes %s, %s, %s" % [SOIL_NAMES[rule(id)["soil"]], " and ".join(PackedStringArray(lands)), Seasons.words_for(id)]


## Under a roof of glass every crop feels at home, and the soil dries slowly (D-137).
func under_glass(cell: Vector2i) -> bool:
	return GameState.roofs.has(cell) and GameState.roofs[cell][0] == "glass_roof"


## How well the crop on a cell likes it there, 0 to 2.
func liked(cell: Vector2i) -> int:
	return 2 if under_glass(cell) else int(GameState.farm[cell]["likes"])


## The crop on a cell, or "".
func crop_at(cell: Vector2i) -> String:
	return GameState.farm[cell]["crop"] if GameState.farm.has(cell) else ""


## Which picture: 0 sown to 4 ripe.
func stage(cell: Vector2i) -> int:
	return _stage(GameState.farm[cell])


static func _stage(field: Dictionary) -> int:
	var crop := rule(field["crop"])
	var whole := float(crop["seconds"])
	if not crop.has("again"):
		return mini(RIPE, int(RIPE * float(field["grown"]) / whole))
	if field["grown"] >= whole:
		return RIPE
	return mini(3, int(3.0 * float(field["grown"]) / (whole - float(crop["again"]))))   # 3: it only has to bear again


func is_ripe(cell: Vector2i) -> bool:
	return crop_at(cell) != "" and stage(cell) == RIPE


func is_wet(cell: Vector2i) -> bool:
	return GameState.farm.has(cell) and GameState.farm[cell]["wet"] > 0.0


# --- Your hands ---------------------------------------------------------------------------

## What a swing with this kind of tool does here: "ok" or "" (nothing). For aim.gd.
func judge(cell: Vector2i, kind: String) -> String:
	if is_ripe(cell) or (kind == "dig" and is_field(cell)) or (kind in ["dig", "chop"] and is_tree(cell)):
		return "ok"
	return "ok" if kind == "till" and why_not(cell) == "" else ""


## "" if a hoe can till this, otherwise the reason.
func why_not(cell: Vector2i) -> String:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if def.has("field"):
		return "This is tilled already"
	if def.has("orchard"):
		return "A tree grows here"
	if Levels.of(cell) != 0 or not def.has("till"):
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
	if is_tree(cell):
		if kind == "chop" or (kind == "dig" and stage(cell) < 2):
			fell(cell, kind)
		elif not quiet:
			_world.hud.toast(status(cell))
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
	elif RICH.has(id):
		enrich(id, cell)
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
		return (is_field(cell) and crop_at(cell) == "") if not rule(_seeds[id]).get("tree", false) else tree_problem(cell) == ""
	if RICH.has(id):
		return GameState.farm.has(cell) and GameState.farm[cell]["rich"] < RICH[id]
	match ItemDefs.tool_kind(id):
		"pour":
			return GameState.farm.has(cell) and is_thirsty(cell) and (GameState.can > 0 or Crafting.costless)
		"till":
			return why_not(cell) == ""
	return false


## In words: how far it is, and what it needs.
func status(cell: Vector2i) -> String:
	var field: Dictionary = GameState.farm[cell]
	var done := int(100.0 * field["grown"] / float(crops()[field["crop"]]["seconds"]))
	var where: String = ["", ". Likes it here", ". Loves it here"][liked(cell)]
	var year: float = _world.seasons.grows(field["crop"], cell)
	where += ". Rests until spring" if year == 0.0 else ". Slow now, its time: %s" % Seasons.words_for(field["crop"]) if year < 1.0 else ""
	return "%s: %d%% grown%s%s%s" % [ItemDefs.display_name(field["crop"]), done, where, ["", ". Manure in the soil", ". Compost in the soil"][int(field["rich"])], "" if field["wet"] > 0.0 or drinks_itself(field) else ". Needs water"]


## A fruit tree with blossom has roots deep enough.
static func drinks_itself(field: Dictionary) -> bool:
	return rule(field["crop"]).get("tree", false) and _stage(field) >= 3


func till(cell: Vector2i) -> void:
	_world.regrow_timers.erase(cell)
	var land := String(TileDefs.get_def(_world.get_tile(cell))["biome"])   # "" for a block you laid
	_world.set_tile(cell, TileDefs.id_of(TILE))
	_world.effects.puff(cell)
	_world.audio.play("mine")
	if land != "" and randf() < Balance.num("farm", "seed_chance"):
		_world._gathering.give([{"item": wild_seed(land), "min": 1, "max": 2}], _world.cell_to_world(cell))


## What turns up in the ground, or as a sapling under a felled tree: mostly what likes the land.
static func wild_seed(land: String, tree: bool = false) -> String:
	var kinds: Array = crops().values().filter(func(crop: Dictionary) -> bool: return crop.get("tree", false) == tree)
	var chances: Array = kinds.map(func(crop: Dictionary) -> float: return float(crop["wild"]) * (6.0 if land in crop["lands"] else 1.0))
	var roll: float = randf() * chances.reduce(func(sum: float, one: float) -> float: return sum + one, 0.0)
	for i in kinds.size():
		roll -= chances[i]
		if roll < 0.0:
			return kinds[i]["seed"]
	return kinds[0]["seed"]


## A tree was felled here (gathering.gd).
func look_for_sapling(cell: Vector2i) -> void:
	if Levels.of(cell) == 0 and randf() < Balance.num("farm", "swarm_chance"):
		_world._gathering.give([{"item": "swarm", "min": 1, "max": 1}], _world.cell_to_world(cell))
		_world.hud.toast("Bees lived in this tree. A beehive gives them a new home", 3.0)
	if Levels.of(cell) == 0 and randf() < Balance.num("farm", "sapling_chance"):
		_world._gathering.give([{"item": wild_seed(_world.biome_at(cell), true), "min": 1, "max": 1}], _world.cell_to_world(cell))


## "" if a fruit tree can be planted here, otherwise why not.
func tree_problem(cell: Vector2i) -> String:
	if crop_at(cell) != "":
		return "Something grows here"
	if not is_field(cell) and why_not(cell) != "":
		return why_not(cell)
	if _world.world_to_cell(_world.player.position) == cell:
		return "You stand in the way"
	if not _world.building.is_free(cell):
		return "Someone is in the way"
	if AROUND.any(func(step: Vector2i) -> bool: return is_tree(cell + step)):
		return "Too close to another fruit tree"
	return ""


func _plant_tree(seed_id: String, cell: Vector2i) -> bool:
	var why := tree_problem(cell)
	if why != "":
		_world.hud.toast(why)
		return false
	if not Crafting.costless and not _world.inventory.remove(seed_id, 1):
		return false
	var field := new_field()
	field["crop"] = _seeds[seed_id]
	field["likes"] = likes(field["crop"], cell)
	_world.set_place(cell, [_world.ground_type(cell), WorldData.NOTHING, TileDefs.id_of(ORCHARD)])
	GameState.farm[cell] = field
	_show(cell)
	_planted(cell)
	return true


## Seeds and saplings alike: the pose, the sound, and what the plant thinks of the place.
func _planted(cell: Vector2i) -> void:
	_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	_world.audio.play("chop")
	var id := crop_at(cell)
	var words: String = "%s: %s" % [ItemDefs.display_name(id), [liking(id), "grows well here", "loves it here"][liked(cell)]]
	if not _told_water and not is_wet(cell):
		_told_water = true
		words += ". Water it with a watering can, it only grows in wet soil"
	elif words == _told:
		return
	_told = words.get_slice(". Water", 0)
	_world.hud.toast(words, 3.0)


func plant(seed_id: String, cell: Vector2i) -> bool:
	if rule(_seeds[seed_id]).get("tree", false):
		return _plant_tree(seed_id, cell)
	if not is_field(cell):
		_world.hud.toast("Seeds go on tilled soil. A hoe makes it")
		return false
	if crop_at(cell) != "":
		_world.hud.toast(status(cell))
		return false
	if not Crafting.costless and not _world.inventory.remove(seed_id, 1):
		return false
	sow(_seeds[seed_id], cell)
	_planted(cell)
	return true


## A crop begins on a field, whoever put it there.
func sow(id: String, cell: Vector2i) -> void:
	var field: Dictionary = GameState.farm[cell]
	if _world._grid.has(cell) or field["crop"] != id:
		field["likes"] = likes(id, cell)
	field["crop"] = id
	field["grown"] = 0.0
	field["bare"] = 0.0
	_show(cell)


func wet(cell: Vector2i) -> void:
	GameState.farm[cell]["wet"] = Balance.num("farm", "wet_seconds")
	GameState.farm[cell]["bare"] = 0.0
	_show(cell)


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
	if not GameState.farm.has(cell):
		_world.hud.toast("Point at tilled soil. Water for %d tiles left" % GameState.can)
		return false
	if GameState.can <= 0 and not Crafting.costless:
		_world.hud.toast("The can is empty. Fill it at a pond or a river")
		return false
	if not is_thirsty(cell):
		_world.hud.toast("The soil is wet" if is_wet(cell) else "It finds its own water now")
		return false
	if not Crafting.costless:
		GameState.can -= 1
	wet(cell)
	_world.effects.pour(_world.inventory.held(), cell)
	_world.audio.play("eat")
	return true


## Would water do something here?
func is_thirsty(cell: Vector2i) -> bool:
	return not (is_tree(cell) and drinks_itself(GameState.farm[cell])) and GameState.farm[cell]["wet"] < Balance.num("farm", "wet_seconds") * 0.8


## Manure or compost: the crop on it grows faster, until you harvest it.
func enrich(id: String, cell: Vector2i) -> bool:
	if not GameState.farm.has(cell):
		_world.hud.toast("This goes into tilled soil. A hoe makes it")
		return false
	if GameState.farm[cell]["rich"] >= RICH[id]:
		_world.hud.toast("The soil is rich already")
		return false
	if not Crafting.costless:
		_world.inventory.remove(id, 1)
	GameState.farm[cell]["rich"] = RICH[id]
	_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	_world.audio.play("chop")
	_show(cell)
	return true


## The soil stays, ready for the next seeds. What bears "again" stays as well.
func harvest(cell: Vector2i) -> void:
	var crop := rule(crop_at(cell))
	reap(cell)
	GameState.count("plants")
	GameState.count("harvests")
	_world.effects.use("pick", "", _world.cell_to_world(cell) - _world.player.position)
	_world.audio.play("chop")
	for i in 2 if _world.seasons.is_feast_of("autumn") else 1:
		_world._gathering.give(crop["gives"], _world.cell_to_world(cell))


## Takes what is ripe off a field, without giving it to anyone.
func reap(cell: Vector2i) -> void:
	var crop := rule(crop_at(cell))
	if crop.has("again"):
		GameState.farm[cell]["grown"] = float(crop["seconds"]) - float(crop["again"])
	else:
		GameState.farm[cell]["crop"] = ""
		GameState.farm[cell]["grown"] = 0.0
	GameState.farm[cell]["rich"] = 0   # used up
	_show(cell)


## A shovel levels the soil again. The seeds of a crop that was still growing come back.
func clear(cell: Vector2i) -> void:
	var crop := crop_at(cell)
	_world.set_tile(cell, _world.data.below_top(cell))
	_world.effects.puff(cell)
	_world.audio.play("mine")
	if crop != "" and not Crafting.costless:
		_world._gathering.give([{"item": crops()[crop]["seed"], "min": 1, "max": 1}], _world.cell_to_world(cell))


## An axe fells a fruit tree. You get the sapling back, and wood from a big one. A shovel takes out a small one.
func fell(cell: Vector2i, kind: String) -> void:
	var crop := crop_at(cell)
	var big := stage(cell) >= 2
	_world.audio.play("chop")
	if big and not _world.effects.strike(cell, maxi(1, 5 - mini(3, ItemDefs.tool_bonus(kind, _world.inventory)))):
		return
	_world.set_place(cell, [_world.ground_type(cell), WorldData.NOTHING, WorldData.NOTHING])
	_world.effects.puff(cell)
	if not Crafting.costless:
		_world._gathering.give([{"item": rule(crop)["seed"], "min": 1, "max": 1}] + ([{"item": "wood", "min": 2, "max": 4}] if big else []), _world.cell_to_world(cell))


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
		var dries: float = Balance.num("fields", "glass_dries") if under_glass(cell) else _world.weather.effect(cell, "dries")
		if field["wet"] < Balance.num("farm", "wet_seconds") and _world.weather.wets(cell):
			field["wet"] = Balance.num("farm", "wet_seconds")
		if field["crop"] != "":
			var before := _stage(field)
			field["grown"] = minf(float(crops()[field["crop"]]["seconds"]), field["grown"] + (seconds if drinks_itself(field) else minf(seconds, field["wet"] / dries)) * speed(cell))
			changed = _stage(field) != before
		elif not was_wet:
			field["bare"] += seconds
			if field["bare"] >= Balance.num("farm", "bare_seconds"):
				gone.append(cell)
		field["wet"] = maxf(0.0, field["wet"] - seconds * dries)
		if changed or was_wet != (field["wet"] > 0.0):
			_show(cell)
	for cell in gone:   # nobody uses it: it goes back to what it was, once you are near
		if int(_world.data.tiles.get(cell, 0)) == TileDefs.id_of(TILE):
			_world.set_tile(cell, _world.data.below_top(cell))


## How fast the crop on a cell grows: more in its soil, in its lands, and with a flower beside it.
func speed(cell: Vector2i) -> float:
	var field: Dictionary = GameState.farm[cell]
	var fast := 1.0 + Balance.num("farm", "likes") * liked(cell) + float(Balance.section("farm")["rich"][int(field["rich"])])
	if _world.keeping.has_bees(cell):
		fast += Balance.num("farm", "bees")
	if not rule(field["crop"]).get("flower", false) and AROUND.any(func(step: Vector2i) -> bool:
			return is_ripe(cell + step) and rule(crop_at(cell + step)).get("flower", false)):
		fast += Balance.num("farm", "flower")
	return fast * _world.events.value("aurora", "grows") * _world.weather.effect(cell, "grows") * _world.seasons.grows(field["crop"], cell)


## A crow ate from it: a share of its time to grow again (field_things.gd).
func set_back(cell: Vector2i, share: float) -> void:
	GameState.farm[cell]["grown"] = maxf(0.0, GameState.farm[cell]["grown"] - share * float(rule(crop_at(cell))["seconds"]))
	_show(cell)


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
	var rich := int(GameState.farm[cell]["rich"]) if GameState.farm.has(cell) else 0
	var crumbs := _crumbs(rich) if rich > 0 else null
	if crop_at(cell) == "":
		return crumbs
	var s := Sprite2D.new()
	if crumbs != null:
		crumbs.z_index = -1
		s.add_child(crumbs)
	var size := TREE_CELL if is_tree(cell) else CELL
	s.texture = load(TREES if is_tree(cell) else SHEET)
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(stage(cell) * 2 + _world._chunks.look_of(cell) % 2, int(crops()[crop_at(cell)]["row"])) * size, Vector2(size, size))
	s.offset = Vector2(0, 2 - size / 2.0)
	return s


## What was dug in, lying around the plant.
func _crumbs(rich: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://assets/art/keeping.png")
	s.region_enabled = true
	s.region_rect = Rect2(32 * (rich - 1), 128, 32, 32)
	s.offset = Vector2(0, -14)
	return s


func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	if TileDefs.get_def(new).has("orchard"):
		if not is_tree(cell):   # put there in creative mode: an apple tree, grown
			GameState.farm[cell] = new_field()
			GameState.farm[cell]["crop"] = "apple"
			GameState.farm[cell]["grown"] = float(rule("apple")["seconds"])
			_show(cell)
	elif TileDefs.get_def(_world.cover_at(cell)).has("field"):
		if not GameState.farm.has(cell):
			GameState.farm[cell] = new_field()
			_show(cell)
		elif not is_field(cell):   # something was put on top of it
			GameState.farm[cell]["crop"] = ""
	else:
		GameState.farm.erase(cell)


# --- Saving -------------------------------------------------------------------------------------

## [x, y, level, crop, seconds grown, seconds wet, seconds bare, how well it likes the place, what was dug in] each.
static func to_rows(farm: Dictionary) -> Array:
	var rows := []
	for cell: Vector2i in farm:
		var field: Dictionary = farm[cell]
		rows.append(Levels.to_row(cell) + [field["crop"], field["grown"], field["wet"], field["bare"], field["likes"], field["rich"]])
	return rows


## `places` are the changed tiles of the same save: every field in them gets an entry.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var farm := {}
	var tilled := TileDefs.id_of(TILE)
	var orchard := TileDefs.id_of(ORCHARD)
	for cell: Vector2i in places:
		if int(places[cell][WorldData.OBJECT]) == orchard:
			farm[cell] = new_field()
			farm[cell]["crop"] = "apple"
		elif int(places[cell][WorldData.COVER]) == tilled:
			farm[cell] = new_field()
	for row: Array in rows:
		var cell := Levels.from_row(row)
		var id := String(row[3]) if crops().has(row[3]) else ""
		# a tree stands on a tree tile, a crop on soil
		if farm.has(cell) and (farm[cell]["crop"] != "") == (id != "" and rule(id).get("tree", false)):
			farm[cell] = {"crop": id, "grown": maxf(0.0, float(row[4])),
				"wet": maxf(0.0, float(row[5])), "bare": maxf(0.0, float(row[6])), "likes": clampi(int(row[7]), 0, 2) if row.size() > 7 else 0,
				"rich": clampi(int(row[8]), 0, 2) if row.size() > 8 else 0}
	return farm
