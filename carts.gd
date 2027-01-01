class_name Carts
extends RefCounted
## Rails and mine carts (2.7, D-124). Rails are laid like a path and join up by themselves. A cart
## that stands still is a tile on them, so it is saved, broken and opened like anything else you
## build. While it rolls it is a Roll here. You ride a mine cart (right click it), and walking
## against any cart, or running into it with yours, pushes it along with all that is in it.
## Electric rails (D-154) speed up what rolls over them while they have power, and stop it when they
## have none. A cart that stands on one sets off by itself, once nothing more is loaded into it.
## Numbers: "cart" in data/balance.json. Pictures: tools/draw_mine_things.py.

const RAILS := "RAILS"
const CART := "MINE_CART"
const CHEST := "CHEST_CART"
const SHEET := "res://assets/art/carts.png"
const CELL := 32               # px of a picture on it
const HALF := 8.0              # px from the middle of a tile to its side
const FLOOR := 5.0             # px above the rails: you stand on it
const CREEP := 24.0            # px a second: to the middle of a tile, where it stops
const LEAN := 0.35             # how much of your direction has to point along the track
const AHEAD := 12.0            # px in front of your feet where a cart is pushed
const LOOK := 0.25             # seconds between two looks at the carts on electric rails
const HEARD := 200.0           # px: further away you don't hear it
const NOWHERE := Vector2i(2147483647, 0)

## A cart on the move: on its way over a tile, from one side to another.
class Roll:
	var type := 0
	var cell := Vector2i.ZERO
	var from := Vector2i.LEFT
	var to := Vector2i.RIGHT
	var along := 0.0           # px from the side it came in at
	var speed := 0.0
	var ends := false          # the track goes no further than the middle
	var box: Variant = null    # what is in it
	var picture: Sprite2D = null

	func length() -> float:
		return HALF * 2.0 if from == -to else HALF * PI / 2.0

	## From the middle of the tile.
	func place() -> Vector2:
		if from == -to:
			return Vector2(to) * (along - HALF)
		var turn := along / HALF
		return Vector2(from + to) * HALF - (Vector2(to) * cos(turn) + Vector2(from) * sin(turn)) * HALF

	func heading() -> Vector2:
		if from == -to:
			return Vector2(to)
		var turn := along / HALF
		return Vector2(to) * sin(turn) - Vector2(from) * cos(turn)

	func turn_back() -> void:
		var was := from
		from = to
		to = was
		along = length() - along
		ends = false

var mine: Roll = null          # the one you sit in

var _world: Node2D
var _rolling: Array[Roll] = []
var _back := Sprite2D.new()
var _front := Sprite2D.new()   # its near side goes over your legs
var _pushed := 0.0
var _hit := {}                 # creature -> when it was last run into
var _stands := {}              # cart on an electric rail -> seconds it has stood there
var _since := {}               # the same, however often something was put in
var _heading := {}             # the same -> the side it was going to
var _look := 0.0


func _init(world: Node2D) -> void:
	_world = world
	for part: Sprite2D in [_back, _front]:
		part.texture = load(SHEET)
		part.region_enabled = true
		part.position = Vector2(0, 1)
		part.offset = Vector2(0, -9)
		part.hide()
		world.player.add_child(part)
	world.player.move_child(_back, 0)
	world.tile_changed.connect(_on_tile_changed)


static func is_cart(type: int) -> bool:
	return TileDefs.get_def(type).has("cart")


## The end of a track, and a cart on it, look different with every rail beside them.
func _on_tile_changed(cell: Vector2i, _was: int, _now: int) -> void:
	for step: Vector2i in _world.DIRS4:
		var near := _beside(cell, step)
		if near != NOWHERE and (is_cart(_world.get_tile(near)) or Levels.of(near) != Levels.of(cell)):
			_world._chunks.refresh(near)


# --- The track ------------------------------------------------------------------------------

func has_rails(cell: Vector2i) -> bool:
	if Levels.is_cave(cell) and not _world._grid.has(cell) and not GameState.places.has(cell):
		_world.map.ensure(cell)
	return TileDefs.get_def(_world.cover_at(cell)).get("cover", -1) == ChunkRenderer.RAILS


## 0 for plain rails, 1 for electric ones without power, 2 with.
func electric(cell: Vector2i) -> int:
	if not _world.power.device(cell).has("rail"):
		return 0
	return 2 if _world.power.runs(cell) else 1


## Is there a cart on this rail? Only then does it take power.
func is_on(cell: Vector2i) -> bool:
	return _stands.has(cell) or _roll_on(cell) != null


## Something was put into it or taken out: it waits a little longer.
func touched(cell: Vector2i) -> void:
	if _stands.has(cell):
		_stands[cell] = 0.0


## Carts on electric rails set off: on the way they were going, or back from the end of the track.
func _send_off() -> void:
	var now := {}
	for cell: Vector2i in GameState.power:
		if not _world.power.device(cell).has("rail") or not is_cart(_tile(cell)):
			continue
		now[cell] = float(_stands.get(cell, -LOOK)) + LOOK if electric(cell) == 2 else 0.0
		_since[cell] = float(_since.get(cell, 0.0)) + LOOK if electric(cell) == 2 else 0.0
	_stands = now
	for cell: Vector2i in _since.keys():
		if not now.has(cell):
			_heading.erase(cell)
			_since.erase(cell)
	for cell: Vector2i in now:
		if (now[cell] < Balance.num("cart", "station") and _since[cell] < Balance.num("cart", "station_most")) or (_world.storage_menu.is_open and _world.storage_menu.cell == cell):
			continue
		var ways := sides(cell)
		if not ways.is_empty() and shove(cell, _heading[cell] if _heading.has(cell) and _heading[cell] in ways else ways[0], Balance.num("cart", "push_speed")):
			_stands.erase(cell)
			_since.erase(cell)


## The topmost thing on a tile. The land is not loaded for it: carts go on far away too, where
## GameState.places knows all that you built. Only old mines underground have rails of their own.
func _tile(cell: Vector2i) -> int:
	if not _world._grid.has(cell) and GameState.places.has(cell) and WorldData.top(GameState.places[cell]) != WorldData.NOTHING:
		return WorldData.top(GameState.places[cell])
	return _world.get_tile(cell)


## Puts a cart on a tile, or takes it away (NOTHING).
func _put(cell: Vector2i, type: int) -> void:
	if not _world._grid.has(cell) and GameState.places.has(cell) and int(GameState.places[cell][WorldData.COVER]) != WorldData.NOTHING:
		GameState.places[cell][WorldData.OBJECT] = type
		_world.machines.note_change(cell)
	else:
		_world.set_tile(cell, type if type != WorldData.NOTHING else _world.data.below_top(cell))


## The tile the rails go on to on this side, also into a tunnel and out of it, or NOWHERE.
func _beside(cell: Vector2i, side: Vector2i) -> Vector2i:
	var top := Levels.flat(cell) + side
	var next: Vector2i = _world.heights.real(Levels.on(top, Levels.of(cell)))
	if has_rails(next) and _world.heights.joined(cell, next):
		return next
	if Levels.of(cell) == 0 and _world.heights.hilly:
		var within := Levels.on(top, _world.heights.at(cell) + 1)
		if _world.inside.is_dug(within) and has_rails(within):
			return within
	return NOWHERE


func sides(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for step: Vector2i in _world.DIRS4:
		if _beside(cell, step) != NOWHERE:
			out.append(step)
	return out


## Which picture of the rails: a bit for each side they go on, in the order of DIRS4.
func mask(cell: Vector2i) -> int:
	var out := 0
	for i in 4:
		if _beside(cell, _world.DIRS4[i]) != NOWHERE:
			out |= 1 << i
	return out


## For a cart that stands here: [column of its picture, how far from the middle of the tile].
func resting(cell: Vector2i) -> Array:
	var ways := sides(cell)
	var upright := not ways.is_empty() and ways.all(func(way: Vector2i) -> bool: return way.x == 0)
	var off := Vector2.ZERO
	if ways.size() == 2 and ways[0] != -ways[1]:
		off = Vector2(ways[0] + ways[1]) * HALF * (1.0 - sqrt(0.5))
	return [1 if upright else 0, off]


## The way on for a cart that comes in at side `from`: where you steer, straight on, or round the bend.
func _way_on(cell: Vector2i, from: Vector2i, steer: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var most := -INF
	for way in sides(cell):
		if way == from:
			continue
		var pull := steer.dot(Vector2(way))
		var worth := (pull * 2.0 + (0.0 if way == -from else 1.0) if pull > LEAN else 0.0) + (0.5 if way == -from else 0.0)
		if worth > most:
			most = worth
			best = way
	return best


## Is there no room for a cart? Another one, a wall, a rock that fell on the track.
func _is_blocked(cell: Vector2i) -> bool:
	return not TileDefs.is_walkable(_tile(cell)) or _roll_on(cell) != null


func _roll_on(cell: Vector2i) -> Roll:
	for roll: Roll in _rolling + ([mine] if mine != null else []):
		if roll.cell == cell:
			return roll
	return null


# --- Rolling --------------------------------------------------------------------------------

## A cart that stands still, taken off the map with what is in it, about to go to side `to`.
func _lift_off(cell: Vector2i, to: Vector2i) -> Roll:
	var roll := Roll.new()
	roll.type = _tile(cell)
	roll.cell = cell
	roll.box = GameState.storage.get(cell)
	GameState.storage.erase(cell)
	_face(roll, to)
	_put(cell, WorldData.NOTHING)
	return roll


## Turns a cart in the middle of its tile towards one of the sides.
func _face(roll: Roll, to: Vector2i) -> void:
	var ways := sides(roll.cell)
	roll.to = to
	roll.from = -to
	if not ways.has(-to):
		for way in ways:
			if way != to:
				roll.from = way
	roll.along = roll.length() / 2.0
	roll.ends = not ways.has(to)


## Puts it down as a tile again.
func _set_down(roll: Roll) -> void:
	if roll.picture != null:
		roll.picture.queue_free()
	_put(roll.cell, roll.type)
	if electric(roll.cell) > 0:
		_heading[roll.cell] = roll.to
		_stands[roll.cell] = 0.0
		_since[roll.cell] = 0.0
	if roll.box != null:
		GameState.storage[roll.cell] = roll.box


## Gives the cart on a tile a push towards one side. False if it can't go there.
func shove(cell: Vector2i, way: Vector2i, speed: float) -> bool:
	var next := _beside(cell, way)
	if not is_cart(_tile(cell)) or next == NOWHERE:
		return false
	if _is_blocked(next) and not (is_cart(_tile(next)) and shove(next, way, speed)):
		return false   # a row of carts goes together
	var roll := _lift_off(cell, way)
	roll.speed = speed
	roll.picture = Sprite2D.new()
	roll.picture.texture = load(SHEET)
	roll.picture.region_enabled = true
	_world.add_child(roll.picture)
	_rolling.append(roll)
	_show(roll)
	return true


## You walk against something. True if it was a cart and it goes.
func push(way: Vector2i, delta: float) -> bool:
	var at: Vector2 = _world.player.position + Bodies.MIDDLE + Vector2(way) * AHEAD
	var cell: Vector2i = _world.bodies.cell_for(_world.cell_on(at, 0), _world.level, _world.bodies.floor_of(_world.level, _world.player.position))
	if not is_cart(_world.get_tile(cell)) or _beside(cell, way) == NOWHERE:
		_pushed = 0.0
		return false
	_pushed += delta
	if _pushed >= Balance.num("cart", "push_seconds"):
		_pushed = 0.0
		shove(cell, way, Balance.num("cart", "push_speed"))
	return true


## Moves a cart along. It stops in the middle of the last tile before whatever is in its way.
func _advance(roll: Roll, far: float, steer: Vector2) -> void:
	while far > 0.0:
		var middle := roll.length() / 2.0
		var held := roll != mine and electric(roll.cell) == 1   # yours you can pull over it
		var next := NOWHERE if roll.ends or held else _beside(roll.cell, roll.to)
		var stops := next == NOWHERE or _is_blocked(next)
		var room := (maxf(middle - roll.along, 0.0) if stops else roll.length() - roll.along)
		if far < room:
			roll.along += far
			return
		roll.along += room
		far -= room
		if stops:
			_bump(roll, next)
			return
		var back := -roll.to
		roll.cell = next
		roll.from = back
		roll.to = _way_on(next, back, steer)
		roll.ends = roll.to == Vector2i.ZERO
		if roll.ends:
			roll.to = -back
		roll.along = 0.0


func _bump(roll: Roll, next: Vector2i) -> void:
	if roll.speed > Balance.num("cart", "push_speed") * 0.5 and _world.sees(roll.cell) and _world.cell_to_world(roll.cell).distance_to(_world.player.position) < HEARD:
		_world.audio.play("mine")
	if next != NOWHERE and is_cart(_tile(next)):
		shove(next, roll.to, roll.speed)
	roll.speed = 0.0


## The last bit to the middle of the tile. True when it is there.
func _settle(roll: Roll, delta: float) -> bool:
	roll.along = move_toward(roll.along, roll.length() / 2.0, CREEP * delta)
	return is_equal_approx(roll.along, roll.length() / 2.0)


## Every frame: the carts that roll by themselves.
func update(delta: float) -> void:
	_look += delta
	if _look >= LOOK:
		_look = 0.0
		_send_off()
	for roll: Roll in _rolling.duplicate():
		if roll.speed > 0.0:
			roll.speed = maxf(0.0, roll.speed - Balance.num("cart", "friction") * delta)
			if electric(roll.cell) == 2:
				roll.speed = _faster(roll.speed, delta)
			_advance(roll, roll.speed * delta, Vector2.ZERO)
			_run_into(roll)
		elif _settle(roll, delta):
			_rolling.erase(roll)
			_set_down(roll)
			continue
		_show(roll)


func _faster(speed: float, delta: float) -> float:
	return minf(Balance.num("cart", "speed"), speed + Balance.num("cart", "boost") * delta)


func _column(roll: Roll) -> int:
	var way := roll.heading().abs()
	return 0 if way.x >= way.y else 1


func _show(roll: Roll) -> void:
	var at: Vector2 = _world.cell_to_world(roll.cell) + roll.place()
	roll.picture.position = at + Vector2(0, 6)
	roll.picture.offset = Vector2(0, -14)
	roll.picture.region_rect = Rect2(_column(roll) * CELL, int(TileDefs.get_def(roll.type)["cart"]) * CELL, CELL, CELL)
	roll.picture.visible = _world.sees(roll.cell)


## A fast cart hurts what stands on the track, and throws it aside.
func _run_into(roll: Roll) -> void:
	if roll.speed < Balance.num("cart", "hit_speed"):
		return
	var at: Vector2 = _world.cell_to_world(roll.cell) + roll.place()
	var now := Time.get_ticks_msec()
	for one: Creature in _world.creatures():
		if one.is_dying() or one.global_position.distance_to(at) > 10.0 + one.hit_radius or _world.apart(one.level, one.global_position) \
				or now - int(_hit.get(one.get_instance_id(), -1000)) < 700:
			continue
		_hit[one.get_instance_id()] = now
		one.hurt(int(Balance.num("cart", "damage")), (one.global_position - at).normalized() + roll.heading())
		roll.speed *= 0.7


## All that rolls is put down where it is.
func settle() -> void:
	for roll: Roll in _rolling:
		_set_down(roll)
	_rolling.clear()


## For a save: every cart is on the map for a moment, and GameState.rolling tells where it was going.
func put_down() -> void:
	GameState.rolling = []
	for roll: Roll in _rolling:
		_put(roll.cell, roll.type)
		if roll.box != null:
			GameState.storage[roll.cell] = roll.box
		GameState.rolling.append(Levels.to_row(roll.cell) + [roll.to.x, roll.to.y, roll.speed])


## And on they go.
func pick_up() -> void:
	for roll: Roll in _rolling:
		GameState.storage.erase(roll.cell)
		_put(roll.cell, WorldData.NOTHING)


## After loading: what was on its way goes on.
func _roll_on_again() -> void:
	var rows := GameState.rolling
	GameState.rolling = []
	for row: Array in rows:
		shove(Levels.from_row(row), Vector2i(int(row[3]), int(row[4])), clampf(float(row[5]), 0.0, Balance.num("cart", "speed")))


# --- Riding ---------------------------------------------------------------------------------

func is_riding() -> bool:
	return mine != null


## You climb into the cart on this tile.
func board(cell: Vector2i) -> void:
	var ways := sides(cell)
	_take_seat(_lift_off(cell, ways[0] if not ways.is_empty() else Vector2i.RIGHT))
	_world.audio.play("chop")
	_world.hud.toast("Hold a direction to roll. Right click to get out" if not ways.is_empty() else "It needs more rails to roll", 3.0)


func _take_seat(roll: Roll) -> void:
	mine = roll
	GameState.riding = true
	_world.player.stand_up()
	_world.player.raised = FLOOR
	_world.player.carried = self
	_carry_player()


## You were in a cart when the game was saved.
func restore() -> void:
	_roll_on_again()
	if not GameState.riding:
		return
	GameState.riding = false
	var cell: Vector2i = _world.world_to_cell(_world.player.position)
	if not has_rails(cell):
		_world.inventory.add("mine_cart", 1)
		return
	var roll := Roll.new()
	roll.type = TileDefs.id_of(CART)
	roll.cell = cell
	var ways := sides(cell)
	_face(roll, ways[0] if not ways.is_empty() else Vector2i.RIGHT)
	_take_seat(roll)


## You climb out beside it. The cart stays there.
func get_out() -> void:
	for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT]:
		var spot: Vector2i = _world.heights.real(Levels.on(Levels.flat(mine.cell) + step, Levels.of(mine.cell)))
		if not _world.is_open(spot) or not _world.heights.joined(mine.cell, spot) or not _world.bodies.has_room(_world.cell_to_world(spot)):
			continue
		leave()
		_world.level = Levels.of(spot)
		_world.player.hop(_world.cell_to_world(spot), 6.0, 0.2)
		return
	_world.hud.toast("No room to get out here")


## Leaves the cart where it is. You stay at that spot: call this when something moves you away.
func leave() -> void:
	if mine == null:
		return
	var roll := mine
	mine = null
	GameState.riding = false
	_back.hide()
	_front.hide()
	_world.player.raised = 0.0
	_world.player.carried = null
	_set_down(roll)


## Every physics frame while you sit in it (player.gd). `dir` is what you steer.
func carry(dir: Vector2, delta: float) -> void:
	if _world.player.noclip:
		leave()
		return
	if dir == Vector2.ZERO:
		mine.speed = maxf(0.0, mine.speed - Balance.num("cart", "friction") * delta)
	elif mine.speed <= 0.0:
		_set_off(dir)
	elif dir.dot(mine.heading()) < -LEAN:
		mine.speed = maxf(0.0, mine.speed - Balance.num("cart", "brake") * delta)
	else:
		mine.speed = minf(Balance.num("cart", "speed"), mine.speed + Balance.num("cart", "pull") * delta)
	if mine.speed > 0.0:
		if electric(mine.cell) == 2 and dir.dot(mine.heading()) >= -LEAN:
			mine.speed = _faster(mine.speed, delta)
		_advance(mine, mine.speed * delta, dir)
		_run_into(mine)
	elif dir == Vector2.ZERO:
		_settle(mine, delta)
	_carry_player()


## From a standstill: in the middle of a tile any side will do, elsewhere on or back.
func _set_off(dir: Vector2) -> void:
	if is_equal_approx(mine.along, mine.length() / 2.0):
		var best := Vector2i.ZERO
		for way in sides(mine.cell):
			if dir.dot(Vector2(way)) > maxf(LEAN, dir.dot(Vector2(best))):
				best = way
		if best == Vector2i.ZERO:
			return
		_face(mine, best)
	elif absf(dir.dot(mine.heading())) < LEAN:
		return
	elif dir.dot(mine.heading()) < 0.0:
		mine.turn_back()
	mine.speed = Balance.num("cart", "start")


func _carry_player() -> void:
	_world.player.position = _world.cell_to_world(mine.cell) + mine.place()
	_world.level = Levels.of(mine.cell)
	_world.player.behind = null
	var row := int(TileDefs.get_def(mine.type)["cart"])
	_back.region_rect = Rect2(_column(mine) * CELL, row * CELL, CELL, CELL)
	_front.region_rect = Rect2((_column(mine) + 2) * CELL, row * CELL, CELL, CELL)
	_back.show()
	_front.show()


## Why this can't go on a cell, or "" when that is not up to the rails.
func problem(id: String, cell: Vector2i) -> String:
	if id.ends_with("rails"):
		return "Rails belong on the ground" if _world.storeys.has(cell) or _world.storeys.is_gap(cell) else ""
	return "" if has_rails(cell) else "A cart goes on rails"
