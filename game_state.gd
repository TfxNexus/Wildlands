extends Node
## Autoload "GameState": the state of the current run, and the only thing that gets saved.
## Inventory, stats, changed tiles and bush timers live here while you play. The clock,
## player and slimes are copied in by world.gd just before saving.

const NO_BED := Vector2i(-2147483648, -2147483648)  # (-1, -1) is a real place on the endless map

var world_seed := 0
var world_gen := SaveSystem.new_gen  # which map rules this run was started with
var inventory := Inventory.new()
var stats := SurvivalStats.new()
var places := {}         # Vector2i -> [ground, cover, object], only where it differs from the generated map (world_data.gd)
var roofs := {}          # Vector2i -> [item id, shape, paid], see roofs.gd
var turned := {}         # Vector2i -> which way furniture faces that you turned yourself (furniture.gd)
var hung := {}           # Vector2i of a wall -> [item id, look], see hangings.gd
var farm := {}           # Vector2i -> what grows on tilled soil, see farm.gd
var kept: Array = []      # animals you keep (keeping.gd)
var company: Array = []   # animals that come along, and which of them you ride (companions.gd)
var mounted := -1
var stalls := {}          # cell -> what is in a house, trough or hive of theirs
var racks := {}           # cell -> what hangs there to dry (kitchen.gd)
var sprinklers := {}      # cell -> water left in it (field_things.gd)
var wires := {}           # cells with a wire on the ground (power.gd)
var power := {}           # cell of a wheel, lamp, switch and so on -> how it is
var belts := {}           # conveyors and what lies on them (machines.gd)
var machines := {}        # cell of a machine or hopper -> how it is
var towers := {}          # cell of a guard tower -> arrows in it (defence.gd)
var raid := {}            # the raid that is coming or going on, see raids.gd
var raid_next := 0        # the day the next one may be announced, 0: not decided yet
var works := {}           # cell -> a great work of a town, see works.gd
var routes: Array[Dictionary] = []   # trade routes, see trade.gd
var raid_last := []       # what became of the last one: [day, won, words]
var can := 0             # how many tiles the watering can still wets
var seabed := {}         # Vector2i -> seconds until it grows back; below zero: taken for good (seabed.gd)
var finds := {}          # block of the map -> where its plant of the season stands (seasons.gd)
var finds_of := -1       # the season they belong to
var star_day := -1       # the last night a star fell (world_events.gd)
var dungeons := {}        # area -> what you did in the dungeon there (dungeons.gd)
var collected := {}       # "page:id" -> the day and how often: the collection book (collection.gd)
var prizes := {}          # "page:number" -> true: the prizes of the book you took
var portals := {}         # cell -> the name and colour of the portal there (portals.gd)
var pinned := ""         # the recipe kept on the screen (pinned_recipe.gd)
var regrow := {}         # Vector2i -> seconds until a picked bush regrows
var day := 1
var time := DayNight.START_TIME
var player_position := Vector2.ZERO
var player_level := 0    # see levels.gd
var facing := Vector2i(0, 1)
var enemies: Array = []  # [x, y, hp] per slime
var drops: Array = []    # loot on the ground, rows as in drops.gd
var explored := PackedByteArray()  # minimap, fixed islands: one byte per cell, 1 = seen
var explored_chunks := {}  # minimap, endless map: chunk -> PackedByteArray, one byte per cell
var opened_chests := {}  # Vector2i -> the day it was emptied (ruins, wrecks and chests)
var plans := {}          # id of an old building plan you found -> true (old_places.gd)
var homes := {}          # areas of the map whose home has been built, see homes.gd
var people := {}         # area -> what the one who lives there remembers of you, see favors.gd
var found := {}           # places you found: Vector2i -> what it is, see discoveries.gd
var settlements := {}     # cell of a settlement banner -> what you made there, see settlement.gd
var rolled_up := {}       # the settlement whose banner you took down
var folk := {}            # who lives in your settlements: the area they came from -> see settlers.gd
var store_rules := {}     # cell of a chest -> what settlers put into it, see store_rules.gd
var kept_items := {}      # item id -> true: settlers don't use it up
var waypoints: Array = []  # places marked on the map, see waypoints.gd
var play_seconds := 0.0  # run numbers for the win screen
var slimes_slain := 0
var rabbits_hunted := 0
var worn_makes := {}     # slot -> which of several of that kind it is (gear.gd)
var equipment := {}      # slot ("head", "body", "feet", "off", "ring", "ring2", "ring3") -> item id worn there
var worn: String:        # the body slot
	get:
		return String(equipment.get("body", ""))
	set(id):
		if id == "":
			equipment.erase("body")
		else:
			equipment["body"] = id
var totals := {}         # this run's numbers, for the stats screen
var island := 1
var look := {}           # how you look: names from data/characters.json (character_art.gd)
var diving := false      # under water (diving.gd); then boating is true as well
var boating := false     # on the raft or a boat (endless map)
var boats: Array[Dictionary] = []   # yours, wherever they lie (boats.gd)
var beacons: Array[Vector2i] = []    # lighthouses at sea that you lit (beacons.gd)
var boat := 0            # the one you are on, 0 on the raft
var riding := false      # in a mine cart (carts.gd)
var rolling: Array = []  # carts on their way: [x, y, level, side x, side y, speed]
var creative := false    # creative mode (creative.gd)
var setup_creative := false
var hardcore := false    # dying deletes the save, and beds don't bring you back
var bed := NO_BED        # where you wake up after dying
var laid := {}           # Vector2i -> [block ids] below ground you laid, see ground_blocks.gd
var storage := {}        # Vector2i -> slots (see ChestSlots), one per placed chest
var build_choice := ""   # the building piece last held or picked
# chosen on the title screen for the next new run; not part of a run
var setup_seed := 0      # 0 = random
var setup_hardcore := false
var setup_look := {}
var arrived := false     # just sailed here: the next world says so
## True after load_game(): the next world restores this state instead of starting fresh.
var pending_load := false


func new_run() -> void:
	world_seed = 0
	world_gen = SaveSystem.new_gen
	inventory = Inventory.new()
	stats = SurvivalStats.new()
	places = {}
	roofs = {}
	turned = {}
	hung = {}
	farm = {}
	kept = []
	company = []
	mounted = -1
	stalls = {}
	racks = {}
	sprinklers = {}
	finds = {}
	finds_of = -1
	star_day = -1
	dungeons = {}
	portals = {}
	pinned = ""
	wires = {}
	power = {}
	belts = {}
	machines = {}
	towers = {}
	raid = {}
	raid_next = 0
	raid_last = []
	routes = []
	works = {}
	regrow = {}
	seabed = {}
	day = 1
	time = DayNight.START_TIME
	player_position = Vector2.ZERO
	player_level = 0
	facing = Vector2i(0, 1)
	enemies = []
	drops = []
	explored = PackedByteArray()
	explored_chunks = {}
	opened_chests = {}
	homes = {}
	people = {}
	plans = {}
	collected = {}
	prizes = {}
	waypoints = []
	found = {}
	settlements = {}
	rolled_up = {}
	folk = {}
	store_rules = {}
	kept_items = {}
	play_seconds = 0.0
	slimes_slain = 0
	rabbits_hunted = 0
	equipment = {}
	worn_makes = {}
	totals = {}
	island = 1
	boating = false
	boats = []
	beacons = []
	boat = 0
	diving = false
	riding = false
	rolling = []
	creative = false
	hardcore = false
	bed = NO_BED
	laid = {}
	storage = {}
	build_choice = ""
	arrived = false
	can = 0
	pending_load = false


func has_bed() -> bool:
	return bed != NO_BED


## Leaves this island behind: what you carry and wear comes along, everything else stays.
func next_island(from_day: int) -> void:
	island += 1
	var old_seed := world_seed
	while world_seed == old_seed or world_seed == 0:
		world_seed = randi()
	world_gen = SaveSystem.new_gen
	places = {}
	roofs = {}
	turned = {}
	hung = {}
	farm = {}
	kept = []
	stalls = {}
	racks = {}
	sprinklers = {}
	finds = {}
	finds_of = -1
	star_day = -1
	dungeons = {}
	portals = {}
	pinned = ""
	wires = {}
	power = {}
	belts = {}
	machines = {}
	towers = {}
	raid = {}
	raid_next = 0
	raid_last = []
	routes = []
	works = {}
	regrow = {}
	seabed = {}
	laid = {}
	storage = {}
	bed = NO_BED
	enemies = []
	drops = []
	explored = PackedByteArray()
	explored_chunks = {}
	opened_chests = {}
	homes = {}
	people = {}
	found = {}
	settlements = {}
	rolled_up = {}
	folk = {}
	store_rules = {}
	kept_items = {}
	day = from_day + 1  # the crossing takes the night
	time = DayNight.START_TIME
	player_position = Vector2.ZERO  # in the sea, so the world picks its start point
	player_level = 0
	facing = Vector2i(0, 1)
	stats.warmth = Balance.num("temperature", "comfort")
	arrived = true
	pending_load = true


## Adds to this run's numbers and the all-time ones.
func count(key: String, amount: float = 1.0) -> void:
	totals[key] = float(totals.get(key, 0.0)) + amount
	if not creative:  # cheated runs stay out of the all-time records
		Totals.add(key, amount)


func save_game() -> bool:
	var timers: Array = []
	for cell: Vector2i in regrow:
		timers.append(Levels.to_row(cell) + [regrow[cell]])
	var chests: Array = []
	for cell: Vector2i in opened_chests:
		chests.append(Levels.to_row(cell) + [int(opened_chests[cell])])
	var ground: Array = []
	for cell: Vector2i in laid:
		ground.append(Levels.to_row(cell) + [laid[cell]])
	var boxes: Array = []
	for cell: Vector2i in storage:
		boxes.append(Levels.to_row(cell) + [storage[cell]])
	var seen_chunks: Array = []
	for chunk: Vector2i in explored_chunks:
		var corner := Levels.to_row(chunk * Minimap.CHUNK)
		seen_chunks.append([corner[0] / Minimap.CHUNK, corner[1] / Minimap.CHUNK, corner[2], Marshalls.raw_to_base64(explored_chunks[chunk])])
	return SaveSystem.write({
		"explored_chunks": seen_chunks,
		"island": island,
		"look": look,
		"boating": boating,
		"diving": diving,
		"boats": Boats.to_rows(),
		"boat": boat,
		"beacons": Beacons.to_rows(),
		"air": stats.air,
		"riding": riding,
		"rolling": rolling,
		"slots": inventory.layout(),
		"selected": inventory.selected,
		"creative": creative,
		"hardcore": hardcore,
		"bed": Levels.to_row(bed),
		"laid": ground,
		"storage": boxes,
		"explored": Marshalls.raw_to_base64(explored.compress()) if not explored.is_empty() else "",
		"chests": chests,
		"plans": plans.keys(),
		"collected": Collection.to_rows(),
		"prizes": prizes.keys(),
		"people": people.keys().map(func(area: Vector2i) -> Array: return [area.x, area.y, people[area]]),
		"homes": homes.keys().map(func(area: Vector2i) -> Array: return [area.x, area.y]),
		"waypoints": Waypoints.to_rows(),
		"found": Discoveries.to_rows(),
		"settlements": Settlement.to_rows(),
		"folk": Settlers.to_rows(),
		"store_rules": StoreRules.to_rows(),
		"kept_items": kept_items.keys(),
		"version": SaveSystem.VERSION,
		"world_gen": world_gen,
		"seed": world_seed,
		"day": day,
		"time": time,
		"health": stats.health,
		"hunger": stats.hunger,
		"thirst": stats.thirst,
		"stamina": stats.stamina,
		"warmth": stats.warmth,
		"poison": stats.poison,
		"well_fed": stats.well_fed,
		"rested": stats.rested,
		"worn": worn,
		"equipment": equipment,
		"worn_makes": worn_makes,
		"totals": totals,
		"player": [player_position.x, player_position.y, player_level],
		"facing": [facing.x, facing.y],
		"inventory": inventory.all(),
		"tiles": WorldData.to_rows(places),
		"roofs": Roofs.to_rows(roofs),
		"turned": Furniture.to_rows(turned),
		"hung": Hangings.to_rows(hung),
		"farm": Farm.to_rows(farm),
		"can": can,
		"kept": Keeping.to_rows(kept),
		"company": Companions.to_rows(),
		"mounted": mounted,
		"stalls": Keeping.stall_rows(stalls),
		"racks": Kitchen.to_rows(racks),
		"sprinklers": FieldThings.to_rows(sprinklers),
		"finds": Seasons.to_rows(finds),
		"finds_of": finds_of,
		"star_day": star_day,
		"dungeons": Dungeons.to_rows(),
		"portals": Portals.to_rows(),
		"pinned": pinned,
		"wires": Power.wire_rows(wires),
		"power": Power.to_rows(power),
		"belts": Machines.belt_rows(belts),
		"machines": Machines.to_rows(machines),
		"towers": FieldThings.to_rows(towers),
		"raid": Raids.to_row(raid),
		"raid_next": raid_next,
		"raid_last": raid_last,
		"routes": Trade.to_rows(),
		"works": Works.to_rows(),
		"seabed": Seabed.to_rows(),
		"boon": [stats.boon, stats.boon_left],
		"regrow": timers,
		"enemies": enemies,
		"drops": drops,
		"play_seconds": play_seconds,
		"slimes_slain": slimes_slain,
		"rabbits_hunted": rabbits_hunted,
	})


## Reads the save into this object. Returns "" on success, otherwise a message for the player.
func load_game() -> String:
	var result := SaveSystem.read()
	if result["error"] != "":
		return result["error"]
	var data: Dictionary = result["data"]
	new_run()
	world_seed = int(data["seed"])
	world_gen = int(data["world_gen"])
	day = int(data["day"])
	time = float(data["time"])
	stats.health = float(data["health"])
	stats.hunger = float(data["hunger"])
	stats.thirst = float(data["thirst"])
	stats.stamina = float(data["stamina"])
	stats.warmth = float(data["warmth"])
	stats.poison = float(data["poison"])
	stats.well_fed = float(data["well_fed"])
	stats.rested = float(data.get("rested", 0.0))
	var boon: Array = data.get("boon", ["", 0.0])   # optional (2.9)
	stats.give_boon(boon[0], float(boon[1]))
	worn = String(data["worn"])
	var makes: Dictionary = data.get("worn_makes", {})   # optional (3.3)
	for slot in makes:
		worn_makes[String(slot)] = Gear.checked(int(makes[slot]))
	var gear: Dictionary = data.get("equipment", {})  # optional: head and feet
	for slot in gear:
		equipment[String(slot)] = String(gear[slot])
	for key in data["totals"]:
		totals[String(key)] = float(data["totals"][key])
	player_position = Vector2(data["player"][0], data["player"][1])
	player_level = clampi(int(data["player"][2]), Levels.LOWEST, Levels.HIGHEST)
	facing = Vector2i(int(data["facing"][0]), int(data["facing"][1]))
	for id in data["inventory"]:
		inventory.add(String(id), int(data["inventory"][id]))
	if data.has("slots"):  # optional: where each stack sits
		inventory.restore_layout(data["slots"], int(data.get("selected", 0)))
	var made: Dictionary = data.get("item_data", {})  # from before every piece was its own
	for id in made:
		inventory.set_quality(String(id), int(made[id].get("quality", 0)))
	places = WorldData.from_rows(data["tiles"])
	roofs = Roofs.from_rows(data.get("roofs", []))  # optional (2.6)
	turned = Furniture.from_rows(data.get("turned", []))
	hung = Hangings.from_rows(data.get("hung", []))
	farm = Farm.from_rows(data.get("farm", []), places)  # optional (2.9)
	stalls = Keeping.stalls_from(data.get("stalls", []), places)  # optional (2.9)
	kept = Keeping.from_rows(data.get("kept", []), stalls)
	company = Companions.from_rows(data.get("company", []))  # optional (3.4)
	mounted = int(data.get("mounted", -1)) if int(data.get("mounted", -1)) < company.size() else -1
	racks = Kitchen.from_rows(data.get("racks", []), places)
	sprinklers = FieldThings.from_rows(data.get("sprinklers", []), places)
	finds = Seasons.from_rows(data.get("finds", []))   # optional (3.4)
	finds_of = int(data.get("finds_of", -1))
	star_day = int(data.get("star_day", -1))
	dungeons = Dungeons.from_rows(data.get("dungeons", []))   # optional (3.5)
	portals = Portals.from_rows(data.get("portals", []), places)   # optional (3.5)
	pinned = str(data.get("pinned", ""))
	wires = Power.wires_from(data.get("wires", []))  # optional (3.2)
	power = Power.from_rows(data.get("power", []), places)
	belts = Machines.belts_from(data.get("belts", []))
	machines = Machines.from_rows(data.get("machines", []), places)
	towers = Defence.from_rows(data.get("towers", []), places)  # optional (3.0)
	can = clampi(int(data.get("can", 0)), 0, int(Balance.num("farm", "can")))
	seabed = Seabed.from_rows(data.get("seabed", []))  # optional (3.1)
	for row in data["regrow"]:
		regrow[Levels.from_row(row)] = float(row[3])
	enemies = data["enemies"]
	drops = data.get("drops", [])  # optional
	var seen: String = data.get("explored", "")
	if seen != "":
		explored = Marshalls.base64_to_raw(seen).decompress(Minimap.CELLS)
	for row in data.get("explored_chunks", []):
		var bytes := Marshalls.base64_to_raw(row[3])
		bytes.resize(Minimap.CHUNK * Minimap.CHUNK)
		var corner := Vector2i(int(row[0]), int(row[1])) * Minimap.CHUNK
		explored_chunks[Levels.from_row([corner.x, corner.y, row[2]]) / Minimap.CHUNK] = bytes
	for row in data.get("people", []):  # optional (2.8)
		people[Vector2i(int(row[0]), int(row[1]))] = Favors.mended(row[2])
	for row in data.get("homes", []):  # optional (2.8)
		homes[Vector2i(int(row[0]), int(row[1]))] = true
	for row in data.get("chests", []):
		opened_chests[Levels.from_row(row)] = int(row[3]) if row.size() > 3 else day   # older saves don't say when
	for id in data.get("plans", []):  # optional (2.8)
		if Plans.ready_made().has(String(id)):
			plans[String(id)] = true
	collected = Collection.from_rows(data.get("collected", []))   # optional (3.5)
	for key in data.get("prizes", []):   # optional (3.5)
		prizes[String(key)] = true
	waypoints = Waypoints.from_rows(data.get("waypoints", []))  # optional
	found = Discoveries.from_rows(data.get("found", []))  # optional (2.8)
	Settlement.from_rows(data.get("settlements", []))  # optional (3.0)
	Settlers.from_rows(data.get("folk", []))  # optional (3.0)
	raid = Raids.from_row(data.get("raid", []))  # optional (3.0)
	raid_next = int(data.get("raid_next", 0))
	raid_last = data.get("raid_last", [])
	works = Works.from_rows(data.get("works", []))
	routes = Trade.from_rows(data.get("routes", []))  # optional (3.0), after the settlements and found places
	StoreRules.from_save(data.get("store_rules", []), data.get("kept_items", []))  # optional (3.0)
	play_seconds = float(data.get("play_seconds", 0.0))  # absent in older saves
	slimes_slain = int(data.get("slimes_slain", 0))
	rabbits_hunted = int(data.get("rabbits_hunted", 0))
	island = int(data["island"])
	look = CharacterArt.repaired(data.get("look", {}))  # optional (2.2)
	boating = bool(data.get("boating", false))  # optional
	diving = boating and bool(data.get("diving", false))  # optional (3.1)
	stats.air = clampf(float(data.get("air", stats.air)), 0.0, 1000.0)
	boats = Boats.from_rows(data.get("boats", []))   # optional (3.1)
	beacons = Beacons.from_rows(data.get("beacons", []))
	boat = int(data.get("boat", 0)) if boating and not diving else 0
	riding = bool(data.get("riding", false))  # optional (2.7)
	rolling = data.get("rolling", [])  # optional (3.2)
	creative = bool(data.get("creative", false))
	hardcore = bool(data["hardcore"])
	bed = Levels.from_row(data["bed"])
	if world_gen < 4 and bed == Vector2i(-1, -1):  # how older saves wrote "no bed"
		bed = NO_BED
	for row in data.get("laid", []):  # optional (2.3)
		laid[Levels.from_row(row)] = row[3].filter(func(id: Variant) -> bool: return GroundBlocks.is_block(str(id)))
	for row in data["storage"]:
		var box: Array = []
		for slot: Variant in row[3]:  # JSON reads numbers back as floats
			box.append(null if slot == null else [String(slot[0]), int(slot[1]), int(slot[2])])
		storage[Levels.from_row(row)] = box
	pending_load = true
	return ""
