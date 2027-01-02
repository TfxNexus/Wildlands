class_name Aim
extends RefCounted
## Decides what your hands act on (D-056). What you point at always wins, judged by its
## picture and not only its tile. Help only nudges to something close by: Off, Light
## (one tile around the pointer) or Strong (everything in reach on the side you face).
## Nothing is ever chosen beyond your reach or behind you.

const REACH := 2           # tiles, for everything your hands do
const HELP_NAMES: Array[String] = ["Off", "Light", "Strong"]
const PICTURE_REACH := Vector2i(3, 5)  # tiles: how far a picture sticks out from its tile
const CREATURE_SIZE := 14.0            # px around a creature that count as pointing at it
const USABLE: Array[String] = ["STORAGE", "BED", "DUG_HOLE", "CAVE_CHEST", "CAVE_EXIT", "CAVE_STAIRS", "DEEP_SHAFT", "CORE_SHAFT", "CORE_FORGE", "TEMPLE_GATE", "VAULT_GATE", "DUNGEON_STAIRS", "COPPER_LOCK", "SILVER_LOCK", "GREAT_LOCK", "KEY_CHEST", "MINE_SHAFT", "MINE_CART", "LIFT", "LIFT_END"]

## "ok": your hands can act on it. "bad": they would need another tool.
class Target:
	var cell := Vector2i.ZERO
	var state := ""
	var tool := ""  # the item that is missing

	func _init(at: Vector2i, what: String = "", missing: String = "") -> void:
		cell = at
		state = what
		tool = missing

var pointer: Variant = null  # Vector2 in the world, or null when the keys aim

var _world: Node2D
var _images := {}  # texture -> Image


func _init(world: Node2D) -> void:
	_world = world


static func help() -> int:
	return 0 if ItemDefs.classic_tools else GameSettings.aim_help


## The closest of the eight directions.
static func eight(way: Vector2) -> Vector2i:
	if way == Vector2.ZERO:
		return Vector2i.DOWN
	return Vector2i(Vector2.from_angle(roundf(way.angle() / (PI / 4.0)) * PI / 4.0).round())


func _here() -> Vector2i:
	return _world.world_to_cell(_world.player.global_position)


func _centre(cell: Vector2i) -> Vector2:
	return _world.cell_to_world(cell)


func in_reach(cell: Vector2i) -> bool:
	var away := Levels.flat(cell) - Levels.flat(_here())
	return maxi(absi(away.x), absi(away.y)) <= REACH


## Which way you aim, as a direction.
func way() -> Vector2:
	var to: Vector2 = pointer - _world.player.global_position if pointer != null else Vector2.ZERO
	return to.normalized() if to.length() > 1.0 else Vector2(_world.player.facing)


## What your hands reach on a cell: beside a hill that is the tunnel in it, or with a pickaxe
## in hand the rock itself.
func touch(cell: Vector2i) -> Vector2i:
	if _world.storeys.is_gap(cell) and _world.storeys.player_is_up():
		return cell   # the air beside an upper floor, not the ground below it
	cell = _world.heights.real(cell)
	if not _world.heights.has_levels() or _world.level != 0 or Levels.of(cell) != 0 or _world.player.boating:
		return cell
	var ground: int = _world.bodies.floor_of(0, _world.player.position)
	var found: Vector2i = _world.bodies.cell_for(cell, 0, ground)
	if found != cell or ground == Bodies.NONE or _world.heights.at(cell) <= ground \
			or ItemDefs.tool_kind(_world.inventory.held()) != "mine" or TileDefs.harvest(_world.get_tile(cell)).get("sound", "") == "mine":
		return found
	var rock := Levels.on(cell, ground + 1)
	return rock if _world.inside.is_open_beside(rock) else cell


## The tile you point at, or the one in front of you if it is out of reach.
func plain_cell() -> Vector2i:
	return touch(_plain_cell())


func _plain_cell() -> Vector2i:
	var here := _here()
	if pointer == null:
		return here + _world.player.facing
	var at: Vector2i = _world.world_to_cell(pointer)
	if at == here:
		return here + _world.player.facing
	return at if in_reach(at) else here + eight(way())


# --- What can be done -------------------------------------------------------------

## Something right click opens, enters or sleeps in.
func is_usable(cell: Vector2i) -> bool:
	for tile in USABLE:
		if _world.get_tile(cell) == TileDefs.id_of(tile):
			return true
	var def := TileDefs.get_def(_world.get_tile(cell))
	if _world.works.at(cell) != Works.NONE:
		return true
	if def.has("seat") or def.has("holds") or def.has("keep") or def.has("cooks") or def.has("rack") or def.has("sprinkler") or def.has("power") or def.has("machine") or def.has("tower") or def.has("trade") or def.has("calls") or def.has("portal"):
		return true
	return _world.landmarks.is_usable(cell)


## What a swing with the held item would do to a cell.
func judge(cell: Vector2i) -> Target:
	cell = touch(cell)
	if _world.storeys.is_gap(cell):
		return Target.new(cell)
	if Levels.is_inside(cell) and TileDefs.get_def(_world.get_tile(cell)).get("rock", false) and not _world.inside.is_open_beside(cell):
		return Target.new(cell)
	if _world.building.piece_at(cell) != "":
		return Target.new(cell, "ok")
	var kind := ItemDefs.tool_kind(_world.inventory.held())
	if _world.farm.judge(cell, kind) != "":
		return Target.new(cell, "ok")
	if kind == "dig" or kind == "mine":
		var ground: String = _world.digging.judge(cell, kind)
		if ground != "":
			return Target.new(cell, ground, "" if ground == "ok" else ("pickaxe" if kind == "dig" else "shovel"))
	var rule := TileDefs.harvest(_world.get_tile(cell))
	if rule.is_empty():
		return Target.new(cell)
	var tier: int = _world._gathering.tier_needed(rule, _world._gathering.kind_at(cell, rule))
	if (rule.has("tool") and not ItemDefs.has_tool(rule["tool"], _world.inventory)) \
			or ItemDefs.tool_tier("mine", _world.inventory) < tier:
		return Target.new(cell, "bad", ["pickaxe", "copper_pickaxe", "iron_pickaxe", "steel_pickaxe", "adamant_pickaxe"][tier])
	return Target.new(cell, "ok")


## Something right click uses even with a ground block in your hand (a hole gets filled).
func beats_block(cell: Vector2i) -> bool:
	return is_usable(cell) and _world.get_tile(cell) != _world.T.DUG_HOLE


# --- Choosing ---------------------------------------------------------------------

## The cells you point at that are within reach, frontmost first.
func _aimed(plain: Vector2i) -> Array[Vector2i]:
	if pointer == null:
		return [plain]
	var cells: Array[Vector2i] = []
	for cell in pointed():
		if in_reach(cell):
			cells.append(cell)
	return cells


## What a swing hits.
func hit() -> Target:
	var plain := _plain_cell()
	var cells := _aimed(plain)
	for cell in cells:
		if is_usable(touch(cell)):
			return judge(cell)  # a ladder or chest never loses to a rock beside it
	if (pointer == null or help() == 2) and ItemDefs.tool_kind(_world.inventory.held()) == "mine":
		if TileDefs.harvest(_world.get_tile(touch(plain))).is_empty():
			var rock: Variant = _nudge(plain)  # you rather mean a rock than the ground beside it
			if rock != null:
				return Target.new(rock, "ok")
	for cell in cells:
		var found := judge(cell)
		if found.state != "":
			return found
	if judge(plain).state == "ok":
		return Target.new(touch(plain), "ok")
	var near: Variant = _nudge(plain)
	return Target.new(near, "ok") if near != null else Target.new(touch(plain))


## What right click and the use key act on. Things you use come before things you hit.
func use() -> Target:
	var plain := plain_cell()
	if _world.player.boating:
		return Target.new(plain)
	for cell in _aimed(plain):
		if is_usable(touch(cell)):
			return Target.new(touch(cell), "ok")
	var held: String = _world.inventory.held()
	if takes_tile(held):
		return Target.new(plain)
	return hit()


## Items that go on the exact tile you point at.
static func takes_tile(id: String) -> bool:
	return Building.PIECES.has(id) or Building.is_line(id) or Roofs.is_roof(id) or Hangings.can_hang(id) or GroundBlocks.is_block(id) or ItemDefs.tool_kind(id) == "fish" or Farm.is_for_fields(id) or Keeping.ITEMS.has(id) or id in [Hammer.ITEM, "raft", "water", "waterskin", "jug"]


## The closest thing the held tool is for, with help on. An empty hand takes whatever
## needs no tool. Weapons and other items get no help.
func _nudge(plain: Vector2i) -> Variant:
	var kind := ItemDefs.tool_kind(_world.inventory.held())
	var bare: bool = _world.inventory.held() == ""
	if help() == 0 or not (bare or kind == "chop" or kind == "mine"):
		return null
	if _world.get_tile(plain) == _world.T.WATER or _world.building.piece_at(plain) != "":
		return null  # you mean the water, or what you built
	var here := _here()
	var strong := help() == 2
	var middle := here if strong else plain
	var reach := REACH if strong else 1
	var from: Vector2 = pointer if pointer != null and in_reach(_world.world_to_cell(pointer)) else _centre(plain)
	var ahead := way()
	var best: Variant = null
	var best_d := INF
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var cell := middle + Vector2i(x, y)
			if cell == here or not in_reach(cell) or Vector2(cell - here).dot(ahead) <= 0.01:
				continue
			var rule := TileDefs.harvest(_world.get_tile(cell))
			if rule.is_empty() or (not bare and rule.get("sound", "") != kind) or judge(cell).state != "ok":
				continue
			var d := _centre(cell).distance_to(from)
			if d < best_d:
				best = touch(cell)
				best_d = d
	return best


## The creature you point at, if a swing can reach it. Strong help takes the closest one.
func creature(reach: float) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for one: Creature in _world.creatures():
		if one.position.distance_to(_world.player.position) - one.hit_radius > reach or _world.apart(one.level, one.position):
			continue
		var d := one.position.distance_to(_world.player.position)
		if pointer != null:
			var off := (one.position + Vector2(0, -6)).distance_to(pointer)
			if off <= CREATURE_SIZE + one.hit_radius:
				d = off - 1000.0  # pointing at it beats being close
			elif help() != 2:
				continue
		elif help() != 2:
			continue
		if d < best_d:
			best = one
			best_d = d
	return best


# --- Pictures -----------------------------------------------------------------------

## The cells whose picture is under the pointer, frontmost first, then the tile itself.
func pointed() -> Array[Vector2i]:
	var under: Array = []  # [foot line, cell]
	var at: Vector2i = _world.world_to_cell(pointer)
	for x in range(-PICTURE_REACH.x, PICTURE_REACH.x + 1):
		for y in range(-1, PICTURE_REACH.y + 1):
			var cell := at + Vector2i(x, y)
			var picture: Sprite2D = _world._chunks.objects.get(_world.heights.real(cell))
			if picture != null and picture.visible and covers(picture, pointer):
				under.append([picture.position.y, cell])
	for place: Array in _world.landmarks.pictures:
		if place[0].visible and covers(place[0], pointer):
			under.append([_world.cell_to_world(place[1]["cell"]).y + 6.0, _world.landmarks.closest_cell(place[1], _here())])
	for work: Array in _world.works.pictures():
		if work[0].visible and covers(work[0], pointer):
			under.append([work[0].position.y, _world.works.closest(work[1], _here())])
	under.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var cells: Array[Vector2i] = []
	for entry: Array in under:
		cells.append(entry[1])
	if not cells.has(at):
		cells.append(at)
	return cells


## The picture of what stands on a cell, or null.
func picture_of(cell: Vector2i) -> Sprite2D:
	var place: Sprite2D = _world.landmarks.picture_at(cell)
	return place if place != null else _world._chunks.objects.get(cell)


func image_of(texture: Texture2D) -> Image:
	if not _images.has(texture):
		var image := texture.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		_images[texture] = image
	return _images[texture]


## True if a picture covers more than a third of someone standing at `pos`.
func hides(picture: Sprite2D, pos: Vector2) -> bool:
	var hidden := 0
	for x: float in [-4.0, 0.0, 4.0]:
		for y: float in [-24.0, -18.0, -12.0, -6.0, 0.0]:
			if covers(picture, pos + Vector2(x, y)):
				hidden += 1
	return hidden > 5  # of 15


## True if a point is on a solid pixel of a picture.
func covers(picture: Sprite2D, point: Vector2) -> bool:
	var size := picture.region_rect.size
	var at := (point - picture.position - picture.offset + size / 2.0).floor()
	if at.x < 0.0 or at.y < 0.0 or at.x >= size.x or at.y >= size.y:
		return false
	if picture.flip_h:
		at.x = size.x - 1.0 - at.x
	var image := image_of(picture.texture)
	var pixel := Vector2i(picture.region_rect.position + at)
	return image != null and Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.3
