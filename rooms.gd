class_name Rooms
extends RefCounted
## Rooms are recognised by what stands in them (2.6, D-108) and give small bonuses while you use
## them. A room is what walls and doors close in (Building.room()); one room can be several
## kinds at once, so a hut with everything in it works too. Numbers: "rooms" in data/balance.json.

const KINDS: Array[String] = ["bedroom", "kitchen", "workshop", "hall", "greenhouse"]
## Which tiles count as what.
static var GROUPS := {"bed": ["BED"], "fire": ["CAMPFIRE", "COOKING_POT", "OVEN"], "furnace": ["FURNACE"], "anvil": ["ANVIL"], "light": Furniture.tiles_that("lamp") + ["CAMPFIRE", "ELECTRIC_LAMP"],
	"chest": Furniture.tiles_that("holds"), "table": Furniture.tables(), "seat": Furniture.tiles_that("seat"), "banner": [], "soil": [Farm.TILE], "glass": []}
const ON_WALLS := {"light": Hangings.TORCH, "banner": Hangings.BANNER}   # hangings that count too
const PLAIN: Array[String] = ["light", "chest", "table", "seat", "banner", "soil"]   # they stand anywhere, and say nothing yet
## What it takes: [in words, a group, how many]. The first one gives you the idea.
const NEEDS := {
	"bedroom": [["a bed", "bed", 1], ["a light", "light", 1]],
	"kitchen": [["a campfire, pot or oven", "fire", 1], ["a table or counter", "table", 1]],
	"workshop": [["a furnace", "furnace", 1], ["an anvil", "anvil", 1], ["a chest", "chest", 1]],
	"hall": [["a table", "table", 1], ["6 seats", "seat", 6], ["2 banners", "banner", 2]],
	"greenhouse": [["a glass roof", "glass", 1], ["4 tilled soil", "soil", 4]]}
const HALL_TILES := 40
const GIVES := {
	"bedroom": "You wake up rested",
	"kitchen": "Meals here do you more good",
	"workshop": "Work here saves material",
	"hall": "You heal faster here",
	"greenhouse": "Every crop loves it here and stays wet longer. No crow gets in"}

## What a room is right now.
class Look:
	var name := Vector2i.MAX           # its first cell: the same room keeps it
	var tiles := 0
	var kinds: Array[String] = []
	var missing := {}                  # kind that it nearly is -> what it lacks, in words

var _world: Node2D
var _looks := {}             # first cell of a room -> Look, for this state of the map
var _looks_for := []
var _seen := {}              # name -> the kinds you were told about
var _hinted := {}            # name -> what it lacked when you were told


func _init(world: Node2D) -> void:
	_world = world


## The room that this cell is in. Outdoors one without tiles.
func look(cell: Vector2i) -> Look:
	var now := [_world.building.changes, _world.roofs.changes]
	if _looks_for != now:
		_looks_for = now
		_looks.clear()
	var cells: Array[Vector2i] = _world.building.room(cell)
	if cells.is_empty():
		return Look.new()
	if not _looks.has(cells[0]):
		_looks[cells[0]] = _look_at(cells)
	return _looks[cells[0]]


func _look_at(cells: Array[Vector2i]) -> Look:
	var out := Look.new()
	out.tiles = cells.size()
	var counts := {}
	for cell in cells:
		out.name = cell if out.name == Vector2i.MAX or [cell.y, cell.x] < [out.name.y, out.name.x] else out.name
		var type: int = _world.get_tile(cell)
		counts[type] = int(counts.get(type, 0)) + 1
	for kind in KINDS:
		var lacks := PackedStringArray()
		var begun := false
		for need: Array in NEEDS[kind]:
			var have := 0
			for tile: String in GROUPS[need[1]]:
				have += int(counts.get(TileDefs.id_of(tile), 0))
			if need[1] == "glass":
				have = int(cells.all(_world.farm.under_glass))
			if ON_WALLS.has(need[1]):
				have += _world.hangings.count_in(cells, ON_WALLS[need[1]])
			if have < int(need[2]):
				lacks.append(need[0])
			elif not need[1] in PLAIN:
				begun = true
		if kind == "hall" and out.tiles < HALL_TILES:
			continue
		if lacks.is_empty():
			out.kinds.append(kind)
		elif begun or (kind == "hall" and lacks.size() < NEEDS[kind].size()):
			out.missing[kind] = " and ".join(lacks)
	return out


## Is this cell in a room of this kind?
func is_in(kind: String, cell: Vector2i) -> bool:
	return kind in look(cell).kinds


## Are you in one?
func here(kind: String) -> bool:
	return is_in(kind, _my_cell())


## Does something of this kind stand in the same room as you?
func has_here(tile: int) -> bool:
	return _world.building.room(_my_cell()).any(func(cell: Vector2i) -> bool: return _world.get_tile(cell) == tile)


func _my_cell() -> Vector2i:
	return _world.heights.real(_world.world_to_cell(_world.player.position))


## Call every frame. Tells you once what a room is, and what it lacks when you furnish it.
func update() -> void:
	var now := look(_my_cell())
	if now.tiles == 0 or Levels.is_cave(_my_cell()) and not _world.caves.place_at(_my_cell()).is_empty():   # you found it, you didn't furnish it
		return
	var known: Array = _seen.get(now.name, [])
	var fresh := now.kinds.filter(func(kind: String) -> bool: return not kind in known)
	_seen[now.name] = now.kinds.duplicate()
	if not fresh.is_empty():
		_hinted[now.name] = now.missing.duplicate()
		_world.hud.toast("%s. %s" % [title(fresh), GIVES[fresh[0]]] if fresh.size() == 1 else title(fresh), 3.5)
		return
	var told: Dictionary = _hinted.get(now.name, {})
	for kind: String in now.missing:
		if told.get(kind, "") != now.missing[kind]:
			_world.hud.toast("Add %s to make this a %s" % [now.missing[kind], kind], 3.5)
			break
	_hinted[now.name] = now.missing.duplicate()


## "Bedroom and kitchen".
static func title(kinds: Array) -> String:
	if kinds.is_empty():
		return ""
	var words: String = kinds[0]
	for i in range(1, kinds.size()):
		words += (" and " if i == kinds.size() - 1 else ", ") + kinds[i]
	return words[0].to_upper() + words.substr(1)


## For the stats screen, two short lines at most: what you are in, or what it could be.
func lines() -> Array[String]:
	var now := look(_my_cell())
	var out: Array[String] = []
	if now.kinds.size() > 2:
		out.append(title(now.kinds.slice(0, 2)).replace(" and ", ", ") + ",")
		out.append(" and ".join(now.kinds.slice(2)))
	elif not now.kinds.is_empty():
		out.append(title(now.kinds))
	elif not now.missing.is_empty():
		var kind: String = now.missing.keys()[0]
		out.append("no %s yet:" % kind)
		out.append("add " + now.missing[kind])
	if out.is_empty():
		out.append("a plain room" if now.tiles > 0 else "outdoors")
	return out
