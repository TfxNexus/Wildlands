class_name Collection
extends RefCounted
## The collection book (3.5, D-169): fish, plants, creatures, places and blueprints, each of which
## goes in by itself the first time. Fish when you catch them, plants and things of the sea floor
## when you have them in your bag, creatures when you come near, places when they go into the
## journal, blueprints when you build one or learn an old one. GameState.collected keeps
## "page:id" -> [the day, how often]; collection_menu.gd shows it. Lists and prizes: data/collection.json.

const PATH := "res://data/collection.json"
const PAGES: Array[String] = ["fish", "plants", "creatures", "places", "blueprints"]
const NAMES: Array[String] = ["Fish", "Plants", "Creatures", "Places", "Blueprints"]
const ICONS: Array[String] = ["trout", "tulip", "", "", "plan_cottage"]   # two have a picture of their own
const TICK := 0.5           # seconds between looks
const NEAR := 112.0         # px: this close you have met a creature
const MANY := 999999

static var _data := {}

var changes := 0            # counts up, so that an open book knows when to draw again

var _world: Node2D
var _pages := {}            # page -> [[group, [entry]]]
var _known := {}            # "page:id" -> entry
var _wait := 0.0
var _bag_changed := true
var _places := -1           # how many places were found when last looked at
var _news: Array[String] = []        # keys to tell about


func _init(world: Node2D) -> void:
	_world = world
	world.inventory.changed.connect(func() -> void: _bag_changed = true)


static func data() -> Dictionary:
	if _data.is_empty():
		_data = ItemDefs.load_json(PATH)
	return _data


# --- What can be found -----------------------------------------------------------------------------

## The groups of a page: [[name, [{"id", "name", "about", "hint"}]]].
func groups(page: String) -> Array:
	if not _pages.has(page):
		_pages[page] = _make(page)
		for group: Array in _pages[page]:
			for entry: Dictionary in group[1]:
				_known[page + ":" + entry["id"]] = entry
	return _pages[page]


func entry(page: String, id: String) -> Dictionary:
	groups(page)
	return _known.get(page + ":" + id, {})


func size_of(page: String) -> int:
	return groups(page).reduce(func(sum: int, group: Array) -> int: return sum + group[1].size(), 0)


func _make(page: String) -> Array:
	match page:
		"fish", "plants":
			return data()[page].map(func(group: Array) -> Array: return [group[0], group[1].map(_item)])
		"creatures":
			return _creatures()
		"places":
			return _all_places()
	var old := []
	var new := []
	for id: String in Plans.ready_made():
		var plan: Dictionary = Plans.ready_made()[id]
		var land: String = plan.get("found", "")
		(new if land == "" else old).append({"id": id, "name": plan["name"], "about": plan["info"] + ".",
			"hint": "Build it once: hold a hammer and pick Plan." if land == "" else "%s: wake the stones of a ruin." % data()["lands"][land]})
	return [["Plans for your hammer", new], ["Old plans from ruins", old]]


static func _item(id: String) -> Dictionary:
	var hint := Sources.where(id)
	if Farm.crops().has(id):
		var crop: Dictionary = Farm.crops()[id]
		hint = "Grows from %s. At home in %s. Likes %s." % ["a sapling" if crop.get("tree", false) else "seeds", _words(crop["lands"]), _words(crop["seasons"])]
	for kind: Dictionary in Catches.table():
		if kind["item"] == id:
			var waters: Array = kind["waters"].map(func(water: String) -> String: return {"pond": "ponds and lakes", "sea": "the sea", "cave": "water underground"}[water])
			hint = "Bites in %s%s%s." % [_words(waters), ", far from the shore" if kind.get("deep", false) else "",
				", near " + _words(kind["biomes"]) if kind.has("biomes") else ""]
	return {"id": id, "name": ItemDefs.display_name(id), "about": hint, "hint": hint}


## "a, b and c"
static func _words(list: Array) -> String:
	return String(list[0]) if list.size() == 1 else ", ".join(list.slice(0, -1)) + " and " + String(list[-1])


func _creatures() -> Array:
	var sorted := {}
	for row: Array in CreativeMenu.creatures(_world):
		if row[2] == "People":
			continue
		var group: String = {"Land": "On land", "Night": "In the night", "Water": "In the water", "Caves": "In the caves", "Deeps": "In the Deeps",
			"Core": "In the Core", "Dungeons": "In dungeons", "Bosses": "Bosses"}[row[2]]
		if not SmallLife.kind(row[0]).is_empty():
			group = "Small life"
		if not sorted.has(group):
			sorted[group] = []
		var home := _home_of(row[0])
		sorted[group].append({"id": row[0], "name": row[1].left(1).to_upper() + row[1].substr(1).to_lower(), "about": home, "hint": home})
	var out := []
	for group: String in ["On land", "Small life", "In the night", "In the water", "In the caves", "In the Deeps", "In the Core", "In dungeons", "Bosses"]:
		out.append([group, sorted[group]])
	return out


## Where a creature lives, in a sentence.
func _home_of(id: String) -> String:
	var lands: Dictionary = data()["lands"]
	if Families.has(id):
		var family := Families.family(id)
		return "%s, at night." % _joined(family["biomes"]) if family["biomes"] != ["cave"] else "In the caves, by day and night."
	if id in ["raider", "raid_chief"]:
		return "Raids settlements that have grown."
	if not SmallLife.kind(id).is_empty():
		return _joined(SmallLife.kind(id)["biomes"]) + "."
	for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
		if def["id"] != id:
			continue
		if def.has("region"):
			return "In the %s, %s" % [String(def["region"]).to_lower(), data()["depths"][-CaveRegions.level_of(def["region"]) - 1]]
		if def.has("isle"):
			return "On the %s, far out at sea." % def["isle"]
		return _joined([def["biome"]] + def.get("also", [])) + "."
	for def: Dictionary in WaterLife.defs():
		if def["id"] == id:
			return _joined(def["waters"]) + "."
	var boss: Dictionary = _world.bosses.def_of(id)
	if boss.is_empty():
		return ""
	if boss.get("sea", false):
		return "Far out at sea. Call it with %s." % ItemDefs.display_name(boss["lure"]).to_lower()
	if boss.get("dungeon", false):
		return "Behind the last door of a dungeon."
	var words := "%s: it has a home there." % lands.get(boss["biome"], "")
	return words + (" A %s calls it." % ItemDefs.display_name(boss["lure"]).to_lower() if boss.has("lure") else "")


static func _joined(lands: Array) -> String:
	var parts: Array = lands.map(func(land: String) -> String: return String(data()["lands"][land]))
	for i in range(1, parts.size()):
		parts[i] = String(parts[i]).left(1).to_lower() + String(parts[i]).substr(1)
	return _words(parts)


func _all_places() -> Array:
	var out := [["Lands", data()["biomes"].keys().map(func(id: String) -> Dictionary:
		var says: Array = data()["biomes"][id]
		return {"id": id, "name": says[0], "about": says[1], "hint": says[1]})]]
	var below := []
	for i in CaveRegions.LEVELS.size():
		for region: String in CaveRegions.LEVELS[i]:
			below.append({"id": region.to_lower(), "name": region, "about": data()["levels"][i], "hint": data()["levels"][i]})
	out.append(["Below the ground", below])
	var listed := below.map(func(one: Dictionary) -> String: return one["id"])
	for group in Discoveries.GROUPS.slice(1):
		var kinds := Discoveries.kinds().filter(func(type: String) -> bool: return Discoveries.info(type)["group"] == group and not type in listed)
		out.append([{"People": "People", "Places": "Places outdoors", "Ways down": "Ways down", "Caves": "Places in the caves"}[group], kinds.map(func(type: String) -> Dictionary:
			var says := Discoveries.info(type)
			return {"id": type, "name": says["name"], "about": "%s %s." % [says["about"], String(says["good"]).trim_suffix(".")], "hint": says["about"]})])
	return out


static func picture(page: String, id: String) -> Texture2D:
	match page:
		"creatures": return CreativePictures.creature(id)
		"places": return CreativePictures.biome(id) if data()["biomes"].has(id) else CreativePictures.site(id)
		"blueprints": return Icons.texture("plan_" + id)
	return Icons.texture(id)


static func page_picture(page: int) -> Texture2D:
	return CreativePictures.creature("rabbit") if PAGES[page] == "creatures" else Discoveries.picture_of("village") if PAGES[page] == "places" else Icons.texture(ICONS[page])


# --- What you found --------------------------------------------------------------------------------

static func has(page: String, id: String) -> bool:
	return GameState.collected.has(page + ":" + id)


func found(page: String) -> int:
	return GameState.collected.keys().filter(func(key: String) -> bool: return key.begins_with(page + ":") and not entry(page, key.get_slice(":", 1)).is_empty()).size()


func total() -> int:
	return PAGES.reduce(func(sum: int, page: String) -> int: return sum + size_of(page), 0)


func found_in_all() -> int:
	return PAGES.reduce(func(sum: int, page: String) -> int: return sum + found(page), 0)


## Puts something in the book. `many`: caught, beaten or built now. Returns true if it is new.
func add(page: String, id: String, many: int = 0, quiet: bool = false) -> bool:
	if entry(page, id).is_empty():
		return false
	var key := page + ":" + id
	var fresh: bool = not GameState.collected.has(key)
	if fresh:
		GameState.collected[key] = [_world.clock.day, 0]
		if not quiet:
			_news.append(key)
	if fresh or many > 0:
		GameState.collected[key][1] = mini(MANY, int(GameState.collected[key][1]) + many)
		changes += 1
	return fresh


## A creature was beaten, by whom it may be.
func fell(one: Creature) -> void:
	add("creatures", Creative.kind_of(one), 1)


## Call every frame.
func update(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = TICK
	look_around()
	_tell()


func look_around() -> void:
	if _bag_changed:
		_bag_changed = false
		var swims := Catches.table().map(func(kind: Dictionary) -> String: return kind["item"])   # those you catch
		for page: String in ["fish", "plants"]:
			for group: Array in groups(page):
				for one: Dictionary in group[1]:
					if not has(page, one["id"]) and _world.inventory.count(one["id"]) > 0 and not one["id"] in swims:
						add(page, one["id"])
	var here: Vector2 = _world.player.position
	for one: Creature in _world.creatures():
		if one.visible and not one.is_dying() and not one is Person and one.position.distance_to(here) < NEAR and one.level == _world.level:
			add("creatures", Creative.kind_of(one))
	for one: Critter in _world.small_life.all():
		if one.visible and one.position.distance_to(here) < NEAR:
			add("creatures", one.def["id"])
	_look_at_places()
	for id: String in GameState.plans:
		add("blueprints", id, 0, true)   # the ruin has told you


func _look_at_places() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if _world.level == 0:
		add("places", _world.biome_at(here))
	elif _world.level < 0 and _world.map != null:
		var regions: CaveRegions = _world.regions_of(here)
		if regions != null:
			add("places", String(CaveRegions.LEVELS[-_world.level - 1][regions.at(here)]).to_lower())
	if GameState.found.size() != _places:
		_places = GameState.found.size()
		for one: Dictionary in GameState.found.values():
			add("places", one["type"], 0, true)   # the journal has told you


## One line below the map, once nothing else is said there.
func _tell() -> void:
	if _news.is_empty() or _world.hud.is_telling():
		return
	if _news.size() > 2:
		_world.hud.discovered(Discoveries.picture_of("village"), "%d new in your book (%s)" % [_news.size(), Keybinds.name_of("collection")])
	else:
		var page := _news[0].get_slice(":", 0)
		var id := _news[0].get_slice(":", 1)
		_world.hud.discovered(picture(page, id), "In your book: %s" % entry(page, id)["name"])
		if _news.size() == 2:
			_news.remove_at(0)
			return
	_news.clear()


# --- Prizes ----------------------------------------------------------------------------------------

## [{"need", "item", "amount", "taken"}], the easiest first.
func prizes(page: String) -> Array:
	var rows: Array = data()["prizes"][page]
	return range(rows.size()).map(func(i: int) -> Dictionary:
		return {"need": ceili(size_of(page) * float(rows[i][0])), "item": String(rows[i][1]), "amount": int(rows[i][2]), "taken": GameState.prizes.has("%s:%d" % [page, i])})


func is_waiting(page: String) -> bool:
	return prizes(page).any(func(prize: Dictionary) -> bool: return not prize["taken"] and found(page) >= prize["need"])


func take(page: String, number: int) -> bool:
	var prize: Dictionary = prizes(page)[number]
	if prize["taken"] or found(page) < prize["need"]:
		return false
	GameState.prizes["%s:%d" % [page, number]] = true
	changes += 1
	_world.give_loot([{"item": prize["item"], "min": prize["amount"], "max": prize["amount"]}], _world.player.position)
	_world.audio.play("chime")
	return true


# --- Creative mode ---------------------------------------------------------------------------------

## Everything but every fourth one, so that there is still something to look for.
func fill() -> void:
	for page in PAGES:
		var i := 0
		for group: Array in groups(page):
			for one: Dictionary in group[1]:
				i += 1
				if i % 4 != 0:
					add(page, one["id"], 1, true)


func empty() -> void:
	GameState.collected = {}
	GameState.prizes = {}
	_news.clear()
	_bag_changed = true
	_places = -1
	changes += 1


# --- Saving ----------------------------------------------------------------------------------------

static func to_rows() -> Array:
	return GameState.collected.keys().map(func(key: String) -> Array: return [key] + GameState.collected[key])


static func from_rows(rows: Array) -> Dictionary:
	var out := {}
	for row: Array in rows:
		if String(row[0]).get_slice(":", 0) in PAGES:
			out[String(row[0])] = [int(row[1]), clampi(int(row[2]), 0, MANY)]
	return out
