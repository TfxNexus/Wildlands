class_name Impacts
extends Node2D
## What flies off when you hit something (chips, leaves, sparks) and the small camera
## shake that goes with it. Drawn as single pixels and tiny squares, no textures.

const MAX_BITS := 200
const SHAKE_SECONDS := 0.1        # at full strength
const SHAKE_FLIP := 0.03          # seconds nudged, then seconds back
const HIT_SHAKE := 1.0            # pixels at full strength (the Settings slider scales them)
const BREAK_SHAKE := 2.0
const HURT_SHAKE := 3.0

const WOOD: Array[Color] = [Color("8a5a2c"), Color("b8803f"), Color("e0aa66")]
const LEAF: Array[Color] = [Color("56a844"), Color("86d060"), Color("b8e878")]
const SNOW: Array[Color] = [Color("ffffff"), Color("d8e8f4"), Color("a8c4dc")]
const STONE: Array[Color] = [Color("7b8096"), Color("9fa5ba"), Color("c8cddc")]
const SPARK: Array[Color] = [Color("fff4b0"), Color("ffd23c"), Color("ffffff")]
## Flecks of what is in the rock, by tile name.
const ORES := {"ORE": Color("f08830"), "COPPER_ORE": Color("e07a3c"), "COAL": Color("2a2632"),
	"IRON_ORE": Color("d8c8bc"), "GOLD_ORE": Color("ffd23c"), "TIN_ORE": Color("d0d0b4"), "SILVER_ORE": Color("e4e8f4"),
	"QUARTZ_VEIN": Color("b8a8dc"), "AMBER_VEIN": Color("e88c1c"), "RUBY_VEIN": Color("e03448"), "SAPPHIRE_VEIN": Color("4478e8"), "EMERALD_VEIN": Color("2cb46c")}

var _world: Node2D
var _bits: Array[Dictionary] = []
var _shake := 0.0
var _shake_left := 0.0
var _shake_time := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = 15
	GameSettings.load_once()


## One hit on a tree, rock, plant or built piece. Call before the tile changes.
func hit_cell(cell: Vector2i, broke: bool) -> void:
	var type: int = _world.get_tile(cell)
	var tile: String = TileDefs.get_def(type)["name"]
	var kind: String = TileDefs.harvest(type).get("sound", "")
	var at: Vector2 = _world.cell_to_world(cell)
	var more := 3 if broke else 1
	var chips := _chips(type, cell)
	var piece: String = _world.building.piece_at(cell)
	if kind == "mine" or TileDefs.get_def(type).get("dig_tool", "") == "mine" \
			or (piece != "" and _world.building.best_tool(piece) == "mine"):
		_burst(at, chips if not chips.is_empty() else STONE, 6 * more, 70.0)
		_burst(at + Vector2(0, -3), SPARK, 3 * more, 90.0, 0.22, 1, 0.0)
		if ORES.has(tile):
			_burst(at, [ORES[tile]] as Array[Color], 3 * more, 50.0)
	elif tile == "CACTUS":
		_burst(at, LEAF, 5 * more, 50.0)
	elif kind == "chop":
		_burst(at, chips if not chips.is_empty() else WOOD, 6 * more, 70.0)
		_leaves(at, SNOW if tile.begins_with("SNOW") else LEAF, 4 * more)
	elif _world.building.piece_at(cell) != "":
		_burst(at, chips if not chips.is_empty() else WOOD, 5 * more, 55.0)
	else:
		_burst(at, LEAF, 4 * more, 40.0)
	if kind == "chop" or kind == "mine" or _world.building.piece_at(cell) != "":
		shake(BREAK_SHAKE if broke else HIT_SHAKE)


## Chips in the colour of the wood or stone that is hit; none if it is neither.
func _chips(type: int, cell: Vector2i) -> Array[Color]:
	var rule := TileDefs.harvest(type)
	var kind: String = _world._gathering.kind_at(cell, rule) if not rule.is_empty() else ""
	if kind == "":
		kind = TileDefs.get_def(type).get("piece", "")
	if ItemDefs.has_item(kind):
		return Materials.colours(kind)
	return []


## A weapon landing on a creature. `push` points away from the attacker.
func hit_creature(at: Vector2, push: Vector2, killed: bool) -> void:
	_burst(at + Vector2(0, -5) - push.normalized() * 3.0, SPARK, 12 if killed else 6, 85.0, 0.25, 2, 0.0)
	shake(BREAK_SHAKE if killed else HIT_SHAKE)


## The stronger of two shakes wins; they do not add up.
func shake(pixels: float) -> void:
	var strength := float(GameSettings.shake) / GameSettings.STEPS
	if strength <= 0.0:
		return
	var nudge := maxf(1.0, roundf(pixels * strength))
	if _shake_left > 0.0 and nudge < _shake:
		return
	_shake = nudge
	_shake_time = SHAKE_SECONDS * (0.5 + 0.5 * strength)
	_shake_left = _shake_time


func count() -> int:
	return _bits.size()


## Bits thrown out from `at`, which fall and settle around the foot of what was hit.
func _burst(at: Vector2, colors: Array[Color], amount: int, speed: float,
		life: float = 0.45, size: int = 2, gravity: float = 220.0) -> void:
	for i in amount:
		var way := Vector2.from_angle(randf() * TAU)
		if gravity > 0.0:
			way.y = -absf(way.y) - 0.3  # chips jump up before they fall
		_add({"at": at + Vector2(randf_range(-3, 3), randf_range(-4, 1)),
			"vel": way * speed * randf_range(0.5, 1.0), "gravity": gravity, "floor": at.y + randf_range(3, 8),
			"life": life * randf_range(0.7, 1.2), "color": colors.pick_random(), "size": size, "sway": 0.0})


## Leaves (or snow) shaken loose from the crown, drifting down.
func _leaves(at: Vector2, colors: Array[Color], amount: int) -> void:
	for i in amount:
		_add({"at": at + Vector2(randf_range(-11, 11), randf_range(-30, -14)),
			"vel": Vector2(randf_range(-8, 8), randf_range(12, 26)), "gravity": 0.0, "floor": at.y + randf_range(2, 9),
			"life": randf_range(0.8, 1.4), "color": colors.pick_random(), "size": 2, "sway": randf_range(10, 22)})


## Dust and grit that trickles from the roof.
func dust(at: Vector2, colors: Array[Color], amount: int) -> void:
	for i in amount:
		var foot := at.y + randf_range(-6, 7)
		_add({"at": Vector2(at.x + randf_range(-8, 8), foot - randf_range(30, 60)), "vel": Vector2(0, randf_range(20, 50)), "gravity": 160.0,
			"floor": foot, "life": randf_range(0.6, 0.9), "color": colors.pick_random(), "size": randi_range(1, 2), "sway": 0.0})


func _add(bit: Dictionary) -> void:
	bit["age"] = 0.0
	_bits.append(bit)
	if _bits.size() > MAX_BITS:
		_bits.pop_front()


func _process(delta: float) -> void:
	_update_shake(delta)
	if _bits.is_empty():
		return
	for i in range(_bits.size() - 1, -1, -1):
		var bit := _bits[i]
		bit["age"] += delta
		if bit["age"] >= bit["life"]:
			_bits.remove_at(i)
			continue
		var at: Vector2 = bit["at"]
		if at.y >= float(bit["floor"]) and (bit["vel"] as Vector2).y > 0.0:
			continue  # landed: lies there until it fades
		var vel: Vector2 = bit["vel"]
		vel.y += float(bit["gravity"]) * delta
		bit["vel"] = vel
		at += vel * delta
		at.x += cos(float(bit["age"]) * 9.0) * float(bit["sway"]) * delta
		bit["at"] = at
	queue_redraw()


## Nudges one way and back, never past the middle, which keeps it gentle.
func _update_shake(delta: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(0.0, _shake_left - delta)
	var nudged := _shake_left > 0.0 and int((_shake_time - _shake_left) / SHAKE_FLIP) % 2 == 0
	_world.player.camera.offset = Vector2(_shake, 0) if nudged else Vector2.ZERO


func _draw() -> void:
	for bit in _bits:
		var color: Color = bit["color"]
		color.a = clampf((1.0 - float(bit["age"]) / float(bit["life"])) * 3.0, 0.0, 1.0)  # fades at the end
		var size: int = bit["size"]
		var at := (bit["at"] as Vector2).round()
		var edge := color.darkened(0.65)  # keeps green leaves visible on green grass
		draw_rect(Rect2(at + Vector2.ONE, Vector2(size, size)), edge)
		draw_rect(Rect2(at, Vector2(size, size)), color)
