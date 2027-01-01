class_name Hangings
extends RefCounted
## What hangs on walls (2.6, D-110): torches, banners, shelves and trophies. One on each tile
## of wall whose front you see, inside a room or outside. The wall itself stays a wall: this is
## kept beside the map, in GameState.hung. Pictures: tools/draw_hangings.py.

const NONE := Vector2i.MAX
const CELL := Vector2i(24, 34)      # hangings.png, the same as walls.png
const FACE := Rect2(-8, -18, 16, 26)   # the front of a wall, from the middle of its tile
const FLAME_MSEC := 130
const TORCH := "torch"
const BANNER := "banner"
const SHELF := "shelf"
const TROPHIES: Array[String] = ["rabbit_trophy", "goat_trophy", "boar_trophy", "wolf_trophy", "shark_trophy", "great_boar_trophy", "slime_king_trophy", "kraken_trophy",
	"yeti_trophy", "dune_worm_trophy", "bog_toad_trophy", "stone_giant_trophy", "tide_crab_trophy", "spider_queen_trophy"]
## How many looks there are to go through with R, and what they are called.
const LOOKS := {BANNER: ["Red", "Blue", "Green", "Golden", "Purple", "Grey"], SHELF: ["Books", "Jars", "Plants", "Treasure"]}

var next_look := 0          # for the next one you hang

var _world: Node2D
var _loose := {}            # walls that changed: does it still hold?


## The torch, with its flame moving.
class Flame extends Sprite2D:
	func _process(_delta: float) -> void:
		region_rect.position.x = float((Time.get_ticks_msec() / FLAME_MSEC) % 4 * CELL.x)


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(func(cell: Vector2i, _old: int, _new: int) -> void:
		for at: Vector2i in [cell, cell + Vector2i.UP, cell + Vector2i.LEFT, cell + Vector2i.RIGHT]:
			if GameState.hung.has(at):
				_loose[at] = true)


## "birch_shelf" -> "shelf", "wolf_trophy" -> "trophy". "" for anything that doesn't hang.
static func kind_of(id: String) -> String:
	if id in [TORCH, BANNER]:
		return id
	if id in TROPHIES:
		return "trophy"
	return SHELF if id == SHELF or id.ends_with("_shelf") else ""


static func can_hang(id: String) -> bool:
	return kind_of(id) != ""


func at(wall: Vector2i) -> String:
	return GameState.hung.get(wall, [""])[0]


# --- Where ---------------------------------------------------------------------------

## A wall that goes on to both sides and shows its front. Not a door or a window.
func has_front(cell: Vector2i) -> bool:
	if _world.storeys.is_gap(cell):
		return false
	var def := TileDefs.get_def(_world.get_tile(cell))
	if not def.get("connects", false) or def.has("door") or def["object"].get("sheet", "") != "walls":
		return false
	return _world._chunks.wall_mask(cell) & 14 == 10


## The wall you point at, on whose front you could hang something, or NONE. The front of a wall
## stands up over the tile behind it, so the mouse may well be on that one.
func aimed() -> Vector2i:
	var aim: Aim = _world.controls.aim
	var spot := aim.plain_cell()
	if aim.pointer != null:
		var under: Vector2i = _world.world_to_cell(aim.pointer)
		for cell: Vector2i in [under + Vector2i.DOWN, under]:
			var middle: Vector2 = _world.cell_to_world(cell)
			if aim.in_reach(cell) and Rect2(FACE.position + middle, FACE.size).has_point(aim.pointer) and _in_front(cell) and has_front(cell):
				return cell
		return NONE
	return spot if _in_front(spot) and has_front(spot) else NONE


func _in_front(wall: Vector2i) -> bool:
	var me: Vector2i = _world.world_to_cell(_world.player.position)
	return Levels.of(me) == Levels.of(wall) and me.y > wall.y


# --- Hanging and taking down -----------------------------------------------------------

## Right click with something that hangs. The same thing again: its next look.
func put_on(id: String, wall: Vector2i) -> bool:
	if wall == NONE:
		_world.hud.toast("Point at the front of a wall. Not a corner, door or window", 2.0)
		return false
	if at(wall) == id:
		if turn(wall):
			return true
		_world.hud.toast("That is there already")
		return false
	var hammer: Hammer = _world.building.hammer
	if hammer.stock(id) <= 0:
		_world.hud.toast(hammer.short_of(id), 1.6)
		return false
	_world.building.drag.note([put(id, wall)])
	_world.audio.play("chop")
	_world.effects.puff(wall)
	_world.hud.toast(ItemDefs.display_name(id) + (". R: another look" if LOOKS.has(kind_of(id)) else ""), 2.0)
	return true


## Hangs it up and pays for it. Returns what Ctrl+Z needs.
func put(id: String, wall: Vector2i) -> Dictionary:
	var old: Variant = GameState.hung.get(wall)
	var looks: Array = LOOKS.get(kind_of(id), [""])
	var paid: Dictionary = _world.building.hammer.pay(id)
	var gave := {} if old == null or Crafting.costless else Hammer.worth(old[0])
	_world.building.keep(gave, wall)
	GameState.hung[wall] = [id, next_look % looks.size()]
	_changed(wall)
	return {"id": id, "cell": wall, "old": "", "hung": GameState.hung[wall], "was": old, "paid": paid, "gave": gave}


## Ctrl+Z (build_drag.gd). False if something else happened to it since.
func undo(step: Dictionary) -> bool:
	var wall: Vector2i = step["cell"]
	if at(wall) != step["id"]:
		return false
	var gave: Dictionary = step["gave"]
	if gave.keys().any(func(raw: String) -> bool: return _world.inventory.count(raw) < int(gave[raw])):
		return false
	for raw: String in gave:
		_world.inventory.remove(raw, int(gave[raw]))
	if step["was"] == null:
		GameState.hung.erase(wall)
	else:
		GameState.hung[wall] = step["was"]
	_world.building.keep(step["paid"], wall)
	_changed(wall)
	return true


## A swing at it from the front: it comes off and goes back into your bag. False if there is
## nothing, so that the swing hits the wall.
func strike(wall: Vector2i) -> bool:
	if not GameState.hung.has(wall) or not _in_front(wall):
		return false
	_world.audio.play("chop")
	take_down(wall)
	return true


func take_down(wall: Vector2i) -> void:
	var id := at(wall)
	GameState.hung.erase(wall)
	if not Crafting.costless:
		_world.building.keep(Hammer.worth(id), wall)
	_changed(wall)


## R: the next look of what hangs there, or of what you are about to hang.
func turn(wall: Vector2i) -> bool:
	var kind := kind_of(at(wall))
	if not LOOKS.has(kind):
		return false
	next_look = (int(GameState.hung[wall][1]) + 1) % LOOKS[kind].size()
	GameState.hung[wall] = [at(wall), next_look]
	_world.audio.play("click")
	_world.hud.toast(LOOKS[kind][next_look], 1.0)
	_world.redraw(wall)
	return true


func turn_next(id: String) -> bool:
	if not LOOKS.has(kind_of(id)):
		return false
	next_look = (next_look + 1) % LOOKS[kind_of(id)].size()
	_world.audio.play("click")
	return true


func _changed(wall: Vector2i) -> void:
	_world.building.changes += 1
	if at(wall) == TORCH:
		_world.lights.add_torch(wall)
	else:
		_world.lights.remove_torch(wall)
	_world.redraw(wall)


## Every frame: what a changed wall no longer holds falls off.
func update() -> void:
	if _loose.is_empty():
		return
	var walls := _loose.keys()
	_loose = {}
	for wall: Vector2i in walls:
		if not GameState.hung.has(wall):
			continue
		if not has_front(wall):
			take_down(wall)
		elif at(wall) == TORCH:
			_world.lights.add_torch(wall)


## How many of a kind hang on the walls round a room, facing into it.
func count_in(cells: Array[Vector2i], kind: String) -> int:
	var found := 0
	for cell in cells:
		if GameState.hung.has(cell + Vector2i.UP) and kind_of(at(cell + Vector2i.UP)) == kind:
			found += 1
	return found


# --- Pictures ---------------------------------------------------------------------------

static func region(id: String, look: int) -> Rect2:
	var spot := Vector2i(look, 1)
	match kind_of(id):
		TORCH:
			spot = Vector2i.ZERO
		SHELF:
			spot.y = 2 + Hammer.WOODS.find(id.trim_suffix(SHELF).trim_suffix("_"))
		"trophy":
			spot = Vector2i(TROPHIES.find(id), 8)
	return Rect2(spot * CELL, CELL)


## The picture for the sprite of a wall (chunk_renderer.gd), or null.
func picture(wall: Vector2i) -> Sprite2D:
	if not GameState.hung.has(wall):
		return null
	var s: Sprite2D = Flame.new() if at(wall) == TORCH else Sprite2D.new()
	s.name = "Hung"
	s.texture = load("res://assets/art/hangings.png")
	s.region_enabled = true
	s.region_rect = region(at(wall), GameState.hung[wall][1])
	s.offset = Vector2(0, 2 - CELL.y / 2.0)
	return s


## How it would look there, for the marker: as ChunkRenderer.preview().
func preview(id: String, wall: Vector2i) -> Dictionary:
	var looks: Array = LOOKS.get(kind_of(id), [""])
	return {"texture": load("res://assets/art/hangings.png"), "region": region(id, next_look % looks.size()),
		"area": Rect2(_world._chunks.foot_of(wall, "walls") + Vector2(-CELL.x / 2.0, 2.0 - CELL.y), CELL)}


# --- Saving -----------------------------------------------------------------------------

## [x, y, level, item id, look] each.
static func to_rows(hung: Dictionary) -> Array:
	var rows := []
	for wall: Vector2i in hung:
		rows.append(Levels.to_row(wall) + hung[wall])
	return rows


static func from_rows(rows: Array) -> Dictionary:
	var hung := {}
	for row: Array in rows:
		var id := String(row[3])
		if can_hang(id) and ItemDefs.has_item(id):
			hung[Levels.from_row(row)] = [id, posmod(int(row[4]), LOOKS.get(kind_of(id), [""]).size())]
	return hung
