extends Node
## Autoload "GameState": the state of the current run, and the only thing that gets saved.
## Inventory, stats, changed tiles and bush timers live here while you play. The clock,
## player and slimes are copied in by world.gd just before saving.

var world_seed := 0
var world_gen := SaveSystem.WORLD_GEN  # which map rules this run was started with
var inventory := Inventory.new()
var stats := SurvivalStats.new()
var changed_tiles := {}  # Vector2i -> tile type, only where it differs from the generated map
var regrow := {}         # Vector2i -> seconds until a picked bush regrows
var day := 1
var time := DayNight.START_TIME
var player_position := Vector2.ZERO
var facing := Vector2i(0, 1)
var enemies: Array = []  # [x, y, hp] per slime
var explored := PackedByteArray()  # minimap: one byte per cell, 1 = seen
var opened_chests := {}  # Vector2i -> true
var play_seconds := 0.0  # run numbers for the win screen
var slimes_slain := 0
var rabbits_hunted := 0
var worn := ""           # item id of the clothing being worn, or ""
var totals := {}         # this run's numbers, for the stats screen
## True after load_game(): the next world restores this state instead of starting fresh.
var pending_load := false


func new_run() -> void:
	world_seed = 0
	world_gen = SaveSystem.WORLD_GEN
	inventory = Inventory.new()
	stats = SurvivalStats.new()
	changed_tiles = {}
	regrow = {}
	day = 1
	time = DayNight.START_TIME
	player_position = Vector2.ZERO
	facing = Vector2i(0, 1)
	enemies = []
	explored = PackedByteArray()
	opened_chests = {}
	play_seconds = 0.0
	slimes_slain = 0
	rabbits_hunted = 0
	worn = ""
	totals = {}
	pending_load = false


## Adds to this run's numbers and the all-time ones.
func count(key: String, amount: float = 1.0) -> void:
	totals[key] = float(totals.get(key, 0.0)) + amount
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
	return SaveSystem.write({
		"explored": Marshalls.raw_to_base64(explored.compress()) if not explored.is_empty() else "",
		"chests": chests,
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
		"totals": totals,
		"player": [player_position.x, player_position.y],
		"facing": [facing.x, facing.y],
		"inventory": inventory.all(),
		"tiles": tiles,
		"regrow": timers,
		"enemies": enemies,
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
	for key in data["totals"]:
		totals[String(key)] = float(data["totals"][key])
	player_position = Vector2(data["player"][0], data["player"][1])
	facing = Vector2i(int(data["facing"][0]), int(data["facing"][1]))
	for id in data["inventory"]:
		inventory.add(String(id), int(data["inventory"][id]))
	for row in data["tiles"]:
		changed_tiles[Vector2i(int(row[0]), int(row[1]))] = int(row[2])
	for row in data["regrow"]:
		regrow[Vector2i(int(row[0]), int(row[1]))] = float(row[2])
	enemies = data["enemies"]
	var seen: String = data.get("explored", "")
	if seen != "":
		explored = Marshalls.base64_to_raw(seen).decompress(Minimap.CELLS)
	for row in data.get("chests", []):
		opened_chests[Vector2i(int(row[0]), int(row[1]))] = true
	play_seconds = float(data.get("play_seconds", 0.0))  # absent in older saves
	slimes_slain = int(data.get("slimes_slain", 0))
	rabbits_hunted = int(data.get("rabbits_hunted", 0))
	pending_load = true
	return ""
