extends Node
## Autoload "GameState": the state of the current run, and the only thing that gets saved.
## Inventory, stats, changed tiles and bush timers live here while you play. The clock,
## player and slimes are copied in by world.gd just before saving.

const NO_BED := Vector2i(-2147483648, -2147483648)  # (-1, -1) is a real place on the endless map

var world_seed := 0
var world_gen := SaveSystem.new_gen  # which map rules this run was started with
var inventory := Inventory.new()
var stats := SurvivalStats.new()
var changed_tiles := {}  # Vector2i -> tile type, only where it differs from the generated map
var regrow := {}         # Vector2i -> seconds until a picked bush regrows
var day := 1
var time := DayNight.START_TIME
var player_position := Vector2.ZERO
var facing := Vector2i(0, 1)
var enemies: Array = []  # [x, y, hp] per slime
var drops: Array = []    # loot on the ground, rows as in drops.gd
var explored := PackedByteArray()  # minimap, fixed islands: one byte per cell, 1 = seen
var explored_chunks := {}  # minimap, endless map: chunk -> PackedByteArray, one byte per cell
var opened_chests := {}  # Vector2i -> true
var waypoints: Array = []  # places marked on the map, see waypoints.gd
var play_seconds := 0.0  # run numbers for the win screen
var slimes_slain := 0
var rabbits_hunted := 0
var equipment := {}      # slot ("head", "body", "feet", "off") -> item id worn there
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
var boating := false     # on the raft (endless map)
var creative := false    # creative mode (creative.gd)
var setup_creative := false
var hardcore := false    # dying deletes the save, and beds don't bring you back
var bed := NO_BED        # where you wake up after dying
var under := {}          # Vector2i -> [tile types] buried under what you built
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
	changed_tiles = {}
	regrow = {}
	day = 1
	time = DayNight.START_TIME
	player_position = Vector2.ZERO
	facing = Vector2i(0, 1)
	enemies = []
	drops = []
	explored = PackedByteArray()
	explored_chunks = {}
	opened_chests = {}
	waypoints = []
	play_seconds = 0.0
	slimes_slain = 0
	rabbits_hunted = 0
	equipment = {}
	totals = {}
	island = 1
	boating = false
	creative = false
	hardcore = false
	bed = NO_BED
	under = {}
	laid = {}
	storage = {}
	build_choice = ""
	arrived = false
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
	changed_tiles = {}
	regrow = {}
	under = {}
	laid = {}
	storage = {}
	bed = NO_BED
	enemies = []
	drops = []
	explored = PackedByteArray()
	explored_chunks = {}
	opened_chests = {}
	day = from_day + 1  # the crossing takes the night
	time = DayNight.START_TIME
	player_position = Vector2.ZERO  # in the sea, so the world picks its start point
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
	var tiles: Array = []
	for cell: Vector2i in changed_tiles:
		tiles.append([cell.x, cell.y, changed_tiles[cell]])
	var timers: Array = []
	for cell: Vector2i in regrow:
		timers.append([cell.x, cell.y, regrow[cell]])
	var chests: Array = []
	for cell: Vector2i in opened_chests:
		chests.append([cell.x, cell.y])
	var buried: Array = []  # one row per layer, oldest first
	for cell: Vector2i in under:
		for type: int in under[cell]:
			buried.append([cell.x, cell.y, type])
	var ground: Array = []
	for cell: Vector2i in laid:
		ground.append([cell.x, cell.y, laid[cell]])
	var boxes: Array = []
	for cell: Vector2i in storage:
		boxes.append([cell.x, cell.y, storage[cell]])
	var seen_chunks: Array = []
	for chunk: Vector2i in explored_chunks:
		seen_chunks.append([chunk.x, chunk.y, Marshalls.raw_to_base64(explored_chunks[chunk])])
	return SaveSystem.write({
		"explored_chunks": seen_chunks,
		"island": island,
		"look": look,
		"boating": boating,
		"slots": inventory.layout(),
		"selected": inventory.selected,
		"creative": creative,
		"hardcore": hardcore,
		"bed": [bed.x, bed.y],
		"under": buried,
		"laid": ground,
		"storage": boxes,
		"explored": Marshalls.raw_to_base64(explored.compress()) if not explored.is_empty() else "",
		"chests": chests,
		"waypoints": Waypoints.to_rows(),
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
		"worn": worn,
		"equipment": equipment,
		"item_data": inventory.data,
		"totals": totals,
		"player": [player_position.x, player_position.y],
		"facing": [facing.x, facing.y],
		"inventory": inventory.all(),
		"tiles": tiles,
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
	worn = String(data["worn"])
	var gear: Dictionary = data.get("equipment", {})  # optional: head and feet
	for slot in gear:
		equipment[String(slot)] = String(gear[slot])
	for key in data["totals"]:
		totals[String(key)] = float(data["totals"][key])
	player_position = Vector2(data["player"][0], data["player"][1])
	facing = Vector2i(int(data["facing"][0]), int(data["facing"][1]))
	for id in data["inventory"]:
		inventory.add(String(id), int(data["inventory"][id]))
	if data.has("slots"):  # optional: where each stack sits
		inventory.restore_layout(data["slots"], int(data.get("selected", 0)))
	var found: Dictionary = data.get("item_data", {})  # optional
	for id in found:
		inventory.set_quality(String(id), int(found[id].get("quality", 0)))
	for row in data["tiles"]:
		changed_tiles[Vector2i(int(row[0]), int(row[1]))] = int(row[2])
	for row in data["regrow"]:
		regrow[Vector2i(int(row[0]), int(row[1]))] = float(row[2])
	enemies = data["enemies"]
	drops = data.get("drops", [])  # optional
	var seen: String = data.get("explored", "")
	if seen != "":
		explored = Marshalls.base64_to_raw(seen).decompress(Minimap.CELLS)
	for row in data.get("explored_chunks", []):
		var bytes := Marshalls.base64_to_raw(row[2])
		bytes.resize(Minimap.CHUNK * Minimap.CHUNK)
		explored_chunks[Vector2i(int(row[0]), int(row[1]))] = bytes
	for row in data.get("chests", []):
		opened_chests[Vector2i(int(row[0]), int(row[1]))] = true
	waypoints = Waypoints.from_rows(data.get("waypoints", []))  # optional
	play_seconds = float(data.get("play_seconds", 0.0))  # absent in older saves
	slimes_slain = int(data.get("slimes_slain", 0))
	rabbits_hunted = int(data.get("rabbits_hunted", 0))
	island = int(data["island"])
	look = CharacterArt.repaired(data.get("look", {}))  # optional (2.2)
	boating = bool(data.get("boating", false))  # optional
	creative = bool(data.get("creative", false))
	hardcore = bool(data["hardcore"])
	bed = Vector2i(int(data["bed"][0]), int(data["bed"][1]))
	if world_gen < 4 and bed == Vector2i(-1, -1):  # how older saves wrote "no bed"
		bed = NO_BED
	for row in data["under"]:
		var cell := Vector2i(int(row[0]), int(row[1]))
		if not under.has(cell):
			under[cell] = []
		under[cell].append(int(row[2]))
	for row in data.get("laid", []):  # optional (2.3)
		laid[Vector2i(int(row[0]), int(row[1]))] = row[2].filter(func(id: Variant) -> bool: return GroundBlocks.is_block(str(id)))
	for row in data["storage"]:
		var box: Array = []
		for slot: Variant in row[2]:  # JSON reads numbers back as floats
			box.append(null if slot == null else [String(slot[0]), int(slot[1]), int(slot[2])])
		storage[Vector2i(int(row[0]), int(row[1]))] = box
	pending_load = true
	return ""
