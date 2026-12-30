class_name CaveIns
extends Node2D
## Cracked rock comes down when you hit it or the rock right beside it (2.7, D-125), after a second
## of warning: dust falls and shadows grow where stones will land. Nothing ever falls by itself.
## A pillar or mine support close by holds it up. Creatures get hurt too, so it is also a trap.
## Numbers: "cave_in" in data/balance.json. Where the cracks are: cracks.gd.

const RUBBLE := "RUBBLE"
const MOST := 14               # cells of one patch
const HOLDS := 2               # tiles from a pillar
const NOTICE := 3              # tiles from which you are told about cracks
const HEIGHT := 70.0           # px a stone falls
const DROP := 0.4              # seconds it takes, the last of the warning
const SIZE := 32               # px of a cell of rubble.png
const SHADE := Color(0.04, 0.02, 0.08)
const DUST: Array[Color] = [Color("b8ac9c"), Color("948a80"), Color("d8cebc")]

## A patch that is about to come down.
class Fall:
	var cells := {}            # cell -> was it cracked rock?
	var level := 0
	var left := 0.0
	var late := {}             # cell -> seconds after the others

var _world: Node2D
var _falls: Array[Fall] = []
var _stones := Node2D.new()    # over everyone's head
var _sheet: Texture2D = load("res://assets/art/rubble.png")
var _told := false
var _look := 0.0
var _dust := 0.0


func _init(world: Node2D) -> void:
	_world = world
	z_index = -1               # shadows lie on the floor
	_stones.z_as_relative = false
	_stones.z_index = 8
	_stones.draw.connect(_draw_stones)
	add_child(_stones)


static func is_cracked(type: int) -> bool:
	return TileDefs.get_def(type).get("cracked", false)


## A pickaxe hits the rock on this cell.
func disturb(cell: Vector2i) -> void:
	if not Levels.is_cave(cell):
		return
	for step: Vector2i in [Vector2i.ZERO] + ChunkRenderer.ROCK_AROUND:
		if is_cracked(_world.get_tile(cell + step)) and not is_falling(cell + step):
			var patch := patch_at(cell + step)
			if held_by(patch) == Vector2i.MAX:
				_loosen(patch)
			else:
				_world.hud.toast("The pillar holds it up", 1.5)
			return


func is_falling(cell: Vector2i) -> bool:
	return _falls.any(func(one: Fall) -> bool: return one.cells.has(cell))


## All cracked rock that hangs together with this.
func patch_at(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [cell]
	var i := 0
	while i < out.size() and out.size() < MOST:
		for step: Vector2i in ChunkRenderer.ROCK_AROUND:
			if is_cracked(_world.get_tile(out[i] + step)) and not out.has(out[i] + step):
				out.append(out[i] + step)
		i += 1
	return out


## The pillar that keeps it from falling, or Vector2i.MAX.
func held_by(patch: Array[Vector2i]) -> Vector2i:
	for cell in patch:
		for x in range(-HOLDS, HOLDS + 1):
			for y in range(-HOLDS, HOLDS + 1):
				var tile: String = TileDefs.get_def(_world.get_tile(cell + Vector2i(x, y)))["name"]
				if tile == "SUPPORT" or tile.ends_with("PILLAR"):
					return cell + Vector2i(x, y)
	return Vector2i.MAX


func _loosen(patch: Array[Vector2i]) -> void:
	var fall := Fall.new()
	fall.level = Levels.of(patch[0])
	fall.left = Balance.num("cave_in", "warning_seconds")
	for cell in patch:
		fall.cells[cell] = true
	for cell in patch:
		for step: Vector2i in ChunkRenderer.ROCK_AROUND:
			var near := cell + step
			if not fall.cells.has(near) and TileDefs.is_walkable(_world.get_tile(near)):
				fall.cells[near] = false
	for cell: Vector2i in fall.cells:
		fall.late[cell] = randf() * 0.15
	_falls.append(fall)
	_world.hud.toast("The rock is coming down!", 1.5)
	_world.audio.play("mine")
	_world.impacts.shake(Impacts.BREAK_SHAKE)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _world.is_over():
		return
	_notice(delta)
	if _falls.is_empty():
		return
	_dust -= delta
	var trickle := _dust <= 0.0
	if trickle:
		_dust = 0.12
	for fall: Fall in _falls.duplicate():
		if trickle and fall.level == _world.level:
			var cell: Vector2i = fall.cells.keys().pick_random()
			_world.impacts.dust(_world.cell_to_world(cell), DUST, 5)
			_world.impacts.shake(Impacts.HIT_SHAKE)
		fall.left -= delta
		if fall.left <= 0.0:
			_falls.erase(fall)
			_land(fall)
	queue_redraw()
	_stones.queue_redraw()


## Everything comes down at once: rubble on part of the floor, an opening where the rock was.
func _land(fall: Fall) -> void:
	var seen: bool = fall.level == _world.level
	var mine: Vector2i = _world.world_to_cell(_world.player.position)
	var hit: bool = seen and fall.cells.has(mine) and not _world.player.noclip
	var free := _taken()
	var floor_type := TileDefs.id_of("CAVE_FLOOR")
	_world.change_together(func() -> void:
		for cell: Vector2i in fall.cells:
			var type: int = _world.get_tile(cell)
			if fall.cells[cell] and not is_cracked(type):   # you mined it meanwhile
				continue
			if not fall.cells[cell] and type != floor_type:
				continue   # what you built or laid there breaks the stones
			var heap: bool = not free.has(cell) and randf() < Balance.num("cave_in", "rubble" if fall.cells[cell] else "rubble_beside")
			_world.effects.clear(cell)
			_world.set_tile(cell, TileDefs.id_of(RUBBLE) if heap else floor_type))
	for one: Creature in _world.creatures():
		if not one.is_dying() and fall.cells.has(_world.cell_of(one)):
			one.hurt(int(Balance.num("cave_in", "creature_damage")), Vector2.DOWN)
	if not seen:
		return
	for cell: Vector2i in fall.cells:
		_world.effects.puff(cell)
		_world.impacts.dust(_world.cell_to_world(cell), DUST, 3)
	_world.audio.play("mine")
	_world.impacts.shake(Impacts.HURT_SHAKE)
	if hit:
		_world.player.flash_hurt()
		_world.audio.play("hurt")
		_world.stats.damage(Balance.num("cave_in", "damage"), "cave_in")


## Cells where no heap may lie: someone's feet are there.
func _taken() -> Dictionary:
	var out := {}
	var feet: Vector2 = _world.player.position + Bodies.MIDDLE
	for x: float in [-8.0, 8.0]:
		for y: float in [-8.0, 8.0]:
			out[_world.world_to_cell(feet + Vector2(x, y))] = true
	for one: Creature in _world.creatures():
		out[_world.cell_of(one)] = true
	return out


## Tells you once what the cracks mean, when you come near the first.
func _notice(delta: float) -> void:
	_look -= delta
	if _told or _look > 0.0 or _world.level >= 0:
		return
	_look = 0.4
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-NOTICE, NOTICE + 1):
		for y in range(-NOTICE, NOTICE + 1):
			if is_cracked(_world.get_tile(here + Vector2i(x, y))):
				_told = true
				_world.hud.toast("Cracked rock. One hit nearby brings it down", 4.0)
				return


# --- Drawing -------------------------------------------------------------------------------

## How far the stone over a cell has come: below 0 it hasn't let go, 1 is on the floor.
func _done(fall: Fall, cell: Vector2i) -> float:
	return 1.0 - (fall.left + float(fall.late[cell]) - 0.15) / DROP


func _draw() -> void:
	for fall in _falls:
		if fall.level != _world.level:
			continue
		var grown := 1.0 - fall.left / Balance.num("cave_in", "warning_seconds")
		for cell: Vector2i in fall.cells:
			if fall.cells[cell]:
				continue   # it hangs over the floor beside it; the rock itself just breaks
			var wide := roundi(3.0 + 5.0 * grown)
			var at: Vector2 = _world.cell_to_world(cell)
			for row in range(-wide / 2, wide / 2 + 1):   # an ellipse in whole px
				var half := roundi(wide * sqrt(maxf(0.0, 1.0 - pow(row / (wide / 2.0 + 0.5), 2.0))))
				draw_rect(Rect2(at.x - half, at.y + row, half * 2, 1), Color(SHADE, 0.25 + 0.35 * grown))


func _draw_stones() -> void:
	for fall in _falls:
		if fall.level != _world.level:
			continue
		for cell: Vector2i in fall.cells:
			var t := _done(fall, cell)
			if t <= 0.0 or t >= 1.0:
				continue
			var up := HEIGHT * (1.0 - t * t)
			var row: int = _world._chunks.rubble_row(cell)
			var at: Vector2 = _world.cell_to_world(cell) + Vector2(-SIZE / 2.0, -20.0 - roundf(up))
			_stones.draw_texture_rect_region(_sheet, Rect2(at, Vector2(SIZE, SIZE)), Rect2(3 * SIZE, row * SIZE, SIZE, SIZE), Color(1, 1, 1, minf(1.0, t * 4.0)))
