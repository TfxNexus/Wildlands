class_name Roofs
extends Node2D
## Roofs over closed rooms (2.6, D-104). Right click with a roof in hand covers the whole room,
## again for another shape. From outside you see it; where you are under it, only its outline
## stays. Kept apart from the tiles, in GameState.roofs: cell -> [item id, shape, is it paid for].
## The picture is bent over the rooms from the tiles in roofs.png (tools/draw_roofs.py).

const SHEET := "res://assets/art/roofs.png"
const SHAPE_NAMES: Array[String] = ["sloped on every side", "pointed at the front", "flat"]
enum { HIPPED, GABLED, FLAT }
## Rows of roofs.png, by the material in the item's name.
const ROWS: Array[String] = ["", "birch", "pine", "palm", "mangrove", "charred", "granite", "limestone", "sandstone",
	"slate", "basalt", "marble", "brick", "white_clay", "blue_clay", "thatch", "timber", "cobble", "iron", "glass"]
const FIRST_STONE := 6
const SOFT: Array[String] = ["thatch_roof", "timber_roof", "glass_roof"]   # rows below the stones, but not of stone
const TILE := 16
const OVER := 2             # px that a roof sticks out
const WALL := 26            # px of the wall in front that stay in sight
const RISE := 22            # px, the most a roof rises
const TOP := RISE + 2
const SHADE := 4            # px of shadow under the edge
const BEHIND := 0.45        # how solid it is while it covers someone
const LINE := 0.4           # and its outline while you are under it
const FADE := 5.0           # per second
const NEAR := 44            # tiles: further roofs are not drawn
const HITS := 4
const AROUND: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const LOOK_AGAIN := 150     # ms

## Roof cells that hang together, of one material and shape.
class Group:
	var id := ""
	var shape := 0
	var cells := {}         # Vector2i -> true
	var box := Rect2i()     # in tiles
	var solid := 1.0        # how much you see of it
	var lift := 0.0         # px it is drawn higher: on an upper floor
	var parts: Array[Sprite2D] = []
	var lines: Array[Sprite2D] = []

## What a roof in hand would do: `why` says what stops it, `need` how many pieces it takes.
class Plan:
	var why := ""
	var cells: Array[Vector2i] = []   # the room and its walls
	var room: Array[Vector2i] = []    # the tiles that still need a piece
	var shape := 0
	var again: Group                  # there already: this one gets another shape

static var _art := PackedInt32Array()
static var _art_width := 0

var unseen := false         # creative: H
var groups: Array[Group] = []

var _world: Node2D
var changes := 0            # goes up whenever a roof comes or goes
var _dirty := true:
	set(value):
		_dirty = value
		changes += int(value)
var _loose := {}            # cells whose wall changed: does the roof still stand?
var _hits := 0              # on the roof that is being taken off
var _hit_at := 0
var _hit_id := 0
var _plan: Plan
var _plan_for := []
var _plan_at := 0
var _ghosts := {}           # key -> pictures of roofs you may place


func _init(world: Node2D) -> void:
	_world = world
	y_sort_enabled = true
	_world.tile_changed.connect(func(cell: Vector2i, _old: int, _new: int) -> void:
		if GameState.roofs.has(cell):
			_loose[cell] = true)


static func is_roof(id: String) -> bool:
	return id == "roof" or id.ends_with("_roof")


static func _row(id: String) -> int:
	return maxi(0, ROWS.find(id.trim_suffix("roof").trim_suffix("_")))


## The item for a row of the picture.
static func of_row(row: int) -> String:
	return "roof" if row == 0 else ROWS[row] + "_roof"


## Someone else changed GameState.roofs.
func changed() -> void:
	_dirty = true


func covers(cell: Vector2i) -> bool:
	return GameState.roofs.has(cell)


# --- Putting one on -------------------------------------------------------------------

## What happens if you use this roof here. Kept for a moment: the marker asks every frame.
func plan(id: String, cell: Vector2i) -> Plan:
	var wanted := [id, cell, _solid_at(_world.controls.aim.pointer)]
	if _plan == null or wanted != _plan_for or Time.get_ticks_msec() - _plan_at > LOOK_AGAIN:
		_plan = _look(id, cell, wanted[2])
		_plan_for = wanted
		_plan_at = Time.get_ticks_msec()
	return _plan


func _look(id: String, cell: Vector2i, pointed: Group) -> Plan:
	var out := Plan.new()
	if _world.level < 0 or (Levels.of(cell) != 0 and not _world.storeys.has(cell)):
		out.why = "Roofs go on houses under the open sky"
		return out
	if pointed != null and pointed.id == id and not pointed.cells.keys().any(_world.landmarks.homes.is_theirs):
		return _another_shape(out, pointed)
	var room: Array[Vector2i] = _world.building.room(cell)
	for step in AROUND:   # you may point at a wall from outside
		if room.is_empty() and _world.building.is_wall(cell):
			room = _world.building.room(cell + step)
	if room.is_empty() and pointed != null:
		room.assign(pointed.cells.keys().filter(func(c: Vector2i) -> bool: return GameState.roofs[c][2]))
	if room.is_empty():
		out.why = "Close the room first: walls all round and a door"
		return out
	if room.any(_world.landmarks.homes.is_theirs):
		out.why = Homes.THEIRS
		return out
	if room.any(_world.storeys.is_covered):
		out.why = "There is a floor above. Go up and put the roof there"
		return out
	for at in room:
		if not covers(at) or GameState.roofs[at][0] != id:
			out.room.append(at)
		else:
			out.shape = GameState.roofs[at][1]   # it grows on
	if out.room.is_empty():
		return _another_shape(out, group_of(room[0]))
	var seen := {}
	for at in room:
		seen[at] = true
	for at in room:
		for step in AROUND:
			var wall := at + step
			if not seen.has(wall) and _world.building.is_wall(wall) and (not covers(wall) or GameState.roofs[wall][0] == id or _is_lone(wall, seen)):
				seen[wall] = true
	out.cells.assign(seen.keys())
	var hammer: Hammer = _world.building.hammer
	if hammer.stock(id) < out.room.size():
		out.why = "This room needs %d pieces, you have enough for %d" % [out.room.size(), hammer.stock(id)]
	return out


## A roof over the room around a cell, wherever you point.
func plan_over(id: String, cell: Vector2i) -> Plan:
	return _look(id, cell, null)


func _another_shape(out: Plan, group: Group) -> Plan:
	out.again = group
	out.shape = (group.shape + 1) % SHAPE_NAMES.size()
	out.cells.assign(group.cells.keys())
	return out


## A roofed wall that no other room is behind: the new roof takes it over.
func _is_lone(wall: Vector2i, room: Dictionary) -> bool:
	return not AROUND.any(func(step: Vector2i) -> bool:
		return GameState.roofs.get(wall + step, ["", 0, false])[2] and not room.has(wall + step))


## Right click with a roof in hand. False if it did not work.
func put_on(id: String, cell: Vector2i) -> bool:
	_plan = null
	var what := plan(id, cell)
	_plan = null
	if what.why != "":
		_world.hud.toast(what.why, 2.0)
		return false
	lay(id, what)
	_world.audio.play(best_tool(id))
	if what.again != null:
		_world.hud.toast("Roof: %s" % SHAPE_NAMES[what.shape], 1.5)
		return true
	for i in mini(what.cells.size(), 8):
		_world.effects.puff(what.cells[i * what.cells.size() / mini(what.cells.size(), 8)])
	_world.hud.toast("%s on. Right click again: another shape" % ItemDefs.display_name(id), 3.0)
	return true


## Returns what Ctrl+Z needs. `alone`: it is a step of its own.
func lay(id: String, what: Plan, alone: bool = true) -> Dictionary:
	var before := {}
	var after := {}
	var back := {}   # pieces of the old roof
	for cell in what.cells:
		var old: Variant = GameState.roofs.get(cell)
		before[cell] = old
		var paid: bool = what.room.has(cell) or (old != null and old[2] and old[0] == id)
		if old != null and old[2] and old[0] != id:
			back[old[0]] = int(back.get(old[0], 0)) + 1
		after[cell] = [id, what.shape, paid]
		GameState.roofs[cell] = after[cell]
	for cell: Vector2i in _joined(what.cells[0], id):   # what it grew onto has the same shape
		if not after.has(cell) and GameState.roofs[cell][1] != what.shape:
			before[cell] = GameState.roofs[cell]
			after[cell] = [id, what.shape, GameState.roofs[cell][2]]
			GameState.roofs[cell] = after[cell]
	var paid: Dictionary = _world.building.hammer.pay(id, what.room.size()) if not what.room.is_empty() else {}
	if Crafting.costless:
		back = {}
	_give_back(back, what.cells[0])
	var step := {"id": id, "cell": what.cells[0], "old": "", "before": before, "after": after, "paid": paid, "back": back}
	if alone:
		_world.building.drag.note([step])
	_dirty = true
	return step


func _joined(from: Vector2i, id: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = [from]
	var seen := {from: true}
	var next := 0
	while next < found.size():
		for i in 4:
			var at := found[next] + AROUND[i]
			if not seen.has(at) and covers(at) and GameState.roofs[at][0] == id:
				seen[at] = true
				found.append(at)
		next += 1
	return found


func _give_back(pieces: Dictionary, cell: Vector2i) -> void:
	for id: String in pieces:
		_world.building.keep(Hammer.worth(id, int(pieces[id])), cell)


## Ctrl+Z (build_drag.gd). False if something else happened to it since.
func undo(step: Dictionary) -> bool:
	for cell: Vector2i in step["after"]:
		if GameState.roofs.get(cell) != step["after"][cell]:
			return false
	var price := {}
	for id: String in step["back"]:
		var worth := Hammer.worth(id, int(step["back"][id]))
		for raw: String in worth:
			price[raw] = int(price.get(raw, 0)) + int(worth[raw])
	if price.keys().any(func(raw: String) -> bool: return _world.inventory.count(raw) < int(price[raw])):
		return false
	for raw: String in price:
		_world.inventory.remove(raw, int(price[raw]))
	for cell: Vector2i in step["before"]:
		if step["before"][cell] == null:
			GameState.roofs.erase(cell)
		else:
			GameState.roofs[cell] = step["before"][cell]
	_world.building.keep(step["paid"], step["cell"])
	_dirty = true
	return true


# --- Taking it off --------------------------------------------------------------------

## The roof you point at, when you see it and it is within reach.
func aimed() -> Group:
	var pointer: Variant = _world.controls.aim.pointer
	if pointer == null or not _world.controls.aim.in_reach(_world.world_to_cell(pointer)):
		return null
	return _solid_at(pointer)


func _solid_at(pointer: Variant) -> Group:
	if pointer == null:
		return null
	for group in groups:
		if group.solid > 0.9 and group.parts.any(func(part: Sprite2D) -> bool: return _world.controls.aim.covers(part, pointer)):
			return group
	return null


static func _is_stone(id: String) -> bool:
	return _row(id) >= FIRST_STONE and not id in SOFT


static func best_tool(id: String) -> String:
	return "mine" if _is_stone(id) else "chop"


func hits_needed(id: String) -> int:
	if _world.building.hammer.is_held():
		return Building.HAMMER_HITS
	return maxi(2, HITS + (Building.STONE_EXTRA if _is_stone(id) else 0) \
		- mini(3, ItemDefs.tool_bonus(best_tool(id), _world.inventory)))


## A swing at a roof. The last one takes all of it off, and you get the pieces back.
func strike(group: Group) -> void:
	if group.cells.keys().any(_world.landmarks.homes.forbids):
		return
	var now := Time.get_ticks_msec()
	if _hit_id != _key(group) or now - _hit_at > 4000:
		_hits = 0
	_hit_id = _key(group)
	_hit_at = now
	_hits += 1
	_world.audio.play(best_tool(group.id))
	if _hits >= hits_needed(group.id):
		_hits = 0
		take_off(group)
		return
	for part in group.parts:
		var tween := part.create_tween()
		tween.tween_property(part, "self_modulate", Color(1.35, 1.3, 1.25), 0.05)
		tween.tween_property(part, "self_modulate", Color.WHITE, 0.15)


func take_off(group: Group, give: bool = true) -> void:
	var paid := 0
	var cells := group.cells.keys()
	for cell: Vector2i in cells:
		if GameState.roofs.get(cell, ["", 0, false])[2]:
			paid += 1
		GameState.roofs.erase(cell)
	for i in mini(cells.size(), 8):
		_world.effects.puff(cells[i * cells.size() / mini(cells.size(), 8)])
	if give and not Crafting.costless:
		_give_back({group.id: paid}, cells[0])
	_dirty = true


## A roof stays up while at least half of its outer walls stand.
func stands(group: Group) -> bool:
	var edge := 0
	var walls := 0
	for cell: Vector2i in group.cells:
		if range(4).any(func(i: int) -> bool: return not group.cells.has(cell + AROUND[i])):
			edge += 1
			walls += 1 if _world.building.is_wall(cell) else 0
	return walls * 2 >= edge


## Takes every roof in an area away and gives nothing back (test rooms).
func clear(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if GameState.roofs.erase(cell):
			_dirty = true


# --- Seeing it ------------------------------------------------------------------------

func group_of(cell: Vector2i) -> Group:
	_regroup()
	for group in groups:
		if group.cells.has(cell):
			return group
	return null


func update(delta: float) -> void:
	_regroup()
	if not _loose.is_empty():
		var cells := _loose.keys()
		_loose = {}
		for cell: Vector2i in cells:
			var group := group_of(cell)
			if group != null and not stands(group):
				take_off(group)
				_world.hud.toast("The roof came down: it needs walls", 2.5)
		_regroup()
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var looking: Vector2i = _world.open_air(_world.player.position + _world.creative.away)
	for group in groups:
		var first: Vector2i = group.cells.keys()[0]
		var shown: bool = _world.level >= 0 and group.box.grow(NEAR).has_point(looking) \
			and not (_world.in_hill() and group.cells.keys().any(_world.inside.hides))
		if shown and group.parts.is_empty():
			_dress(group)
			group.solid = _wanted(group, here)
		if not shown:
			_undress(group)
			continue
		group.solid = move_toward(group.solid, _wanted(group, here), FADE * delta)
		var seen := 1.0
		if _world.storeys.has(first):
			var look: Vector2 = _world.storeys.look(first)   # it goes with the floor it lies on
			seen = look.x
			group.solid = minf(group.solid, look.x)
			_lift(group, look.y)
		for part in group.parts:
			part.modulate.a = group.solid
			part.visible = group.solid > 0.0
		for line in group.lines:
			line.modulate.a = (1.0 - group.solid) * LINE if seen >= 1.0 else 0.0


## A roof on an upper floor is drawn that much higher.
func _lift(group: Group, px: float) -> void:
	if group.lift == px:
		return
	for part: Sprite2D in group.parts + group.lines:
		part.offset.y += group.lift - px
	group.lift = px


func _wanted(group: Group, here: Vector2i) -> float:
	if unseen or group.cells.has(here):
		return 0.0
	if _hides(group, _world.player.position):
		return BEHIND
	for one: Creature in _world.creatures():
		if not group.cells.keys().any(func(cell: Vector2i) -> bool: return Levels.flat(cell) == _world.cell_on(one.position, 0)) and _hides(group, one.position):
			return BEHIND
	return 1.0


func _hides(group: Group, at: Vector2) -> bool:
	return Rect2(group.box.position * TILE, group.box.size * TILE).grow(48.0).has_point(at) \
		and group.parts.any(func(part: Sprite2D) -> bool: return part.position.y > at.y and _world.controls.aim.hides(part, at))


static func _key(group: Group) -> int:
	var cells := group.cells.keys()
	cells.sort()
	return [group.id, group.shape, cells].hash()


func _regroup() -> void:
	if not _dirty:
		return
	_dirty = false
	var old := {}
	for group in groups:
		old[_key(group)] = group
	groups = []
	var seen := {}
	for start: Vector2i in GameState.roofs:
		if seen.has(start):
			continue
		var group := Group.new()
		group.id = GameState.roofs[start][0]
		group.shape = GameState.roofs[start][1]
		for cell in _joined(start, group.id):
			seen[cell] = true
			group.cells[cell] = true
		group.box = box_of(_spots(group.cells))
		var key := _key(group)
		if old.has(key):
			group = old[key]
			old.erase(key)
		groups.append(group)
	for key: int in old:
		_undress(old[key])


static func box_of(cells: Dictionary) -> Rect2i:
	var box := Rect2i(cells.keys()[0], Vector2i.ONE)
	for cell: Vector2i in cells:
		box = box.expand(cell).expand(cell + Vector2i.ONE)
	return box


## The cells without their level.
static func _spots(cells: Dictionary) -> Dictionary:
	var out := {}
	for cell: Vector2i in cells:
		out[Levels.flat(cell)] = true
	return out


func _dress(group: Group) -> void:
	for piece: Array in pictures(group.id, group.shape, _spots(group.cells)):
		for i in 2:
			var part := Sprite2D.new()
			part.texture = piece[i]
			part.region_enabled = true
			part.region_rect = piece[2]
			part.position = piece[3]
			part.offset = piece[4]
			add_child(part)
			(group.parts if i == 0 else group.lines).append(part)


func _undress(group: Group) -> void:
	for part: Sprite2D in group.parts + group.lines:
		part.queue_free()
	group.lift = 0.0
	group.parts.clear()
	group.lines.clear()


## The same pictures for a roof that isn't there yet: [texture, area in the world, region] each.
func ghost(id: String, what: Plan) -> Array:
	var key := [id, what.shape, what.cells].hash()
	if not _ghosts.has(key):
		_ghosts.clear()
		var cells := {}
		for cell in what.cells:
			cells[Levels.flat(cell)] = true
		_ghosts[key] = pictures(id, what.shape, cells).map(func(piece: Array) -> Array:
			var region: Rect2 = piece[2]
			return [piece[0], Rect2(piece[3] + piece[4] - region.size / 2.0, region.size), region])
	return _ghosts[key]


# --- Drawing it -----------------------------------------------------------------------

## A picture for every stretch of columns that ends at the same wall in the south, so that it
## sorts well with what stands around: [roof, outline, region, position, offset].
static func pictures(id: String, shape: int, cells: Dictionary) -> Array:
	var box := box_of(cells)
	var made := _bend(id, shape, cells, box)
	var width: int = made[0].get_width()
	var height: int = made[0].get_height()
	var out := []
	for x in range(box.position.x, box.end.x):
		var under := height
		for y in range(box.end.y - 1, box.position.y - 1, -1):
			var cell := Vector2i(x, y)
			if not cells.has(cell) or cells.has(cell + Vector2i.DOWN):
				continue
			var first := y
			while cells.has(Vector2i(x, first - 1)):
				first -= 1
			var bottom := mini(under, (y + 1 - box.position.y) * TILE + OVER * 2 + TOP + SHADE)
			var top := maxi(0, (first - box.position.y) * TILE) if range(box.position.y, first).any(func(up: int) -> bool: return cells.has(Vector2i(x, up))) else 0
			under = top
			var left := (x - box.position.x) * TILE + (0 if x == box.position.x else OVER)
			var right := (x + 1 - box.position.x) * TILE + (OVER * 2 if x == box.end.x - 1 else OVER)
			var foot := (y + 1) * TILE - 1
			if not out.is_empty():   # the column beside it ends the same way: one picture
				var last: Array = out.back()
				if last[5] == [x - 1, foot, top, bottom]:
					last[2].size.x += right - left
					last[5][0] = x
					continue
			out.append([made[0], made[1], Rect2(left, top, right - left, bottom - top), Vector2(0, foot), Vector2.ZERO, [x, foot, top, bottom]])
	var corner := Vector2(box.position * TILE) - Vector2(OVER, OVER + WALL + TOP)
	for piece: Array in out:
		var middle: Vector2 = corner + piece[2].position + piece[2].size / 2.0
		piece[3].x = floorf(middle.x)
		piece[4] = middle - piece[3]
	assert(width > 0)
	return out


static func _load_art() -> void:
	if _art.is_empty():
		var image: Image = (load(SHEET) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		_art_width = image.get_width()
		_art = image.get_data().to_int32_array()


## How far every pixel is from the edge of the roof, in rows of `wide`. In every direction for
## a roof with slopes all round, only sideways for one with a pointed front.
static func _distances(cells: Dictionary, box: Rect2i, wide: int, tall: int, sideways: bool) -> PackedInt32Array:
	var plan_image := Image.create_empty(wide, tall, false, Image.FORMAT_L8)
	for cell: Vector2i in cells:
		plan_image.fill_rect(Rect2i((cell - box.position) * TILE + Vector2i.ONE, Vector2i.ONE * (TILE + OVER * 2)), Color.WHITE)
	var inside := plan_image.get_data()
	var far := PackedInt32Array()
	far.resize(wide * tall)
	for i in range(wide, wide * (tall - 1)):
		if inside[i] > 0:
			var near := far[i - 1]
			if not sideways:
				near = mini(mini(near, far[i - wide]), mini(far[i - wide - 1], far[i - wide + 1]))
			far[i] = near + 1
	for i in range(wide * (tall - 1) - 1, wide, -1):
		if far[i] > 0:
			var near := far[i + 1]
			if not sideways:
				near = mini(mini(near, far[i + wide]), mini(far[i + wide - 1], far[i + wide + 1]))
			far[i] = mini(far[i], near + 1)
	return far


## Bends the shingles over the rooms. Every column is drawn from the south to the north; what
## rises hides what lies behind it. Returns the roof and its outline.
static func _bend(id: String, shape: int, cells: Dictionary, box: Rect2i) -> Array:
	_load_art()
	var width := box.size.x * TILE + OVER * 2
	var deep := box.size.y * TILE + OVER * 2
	var wide := width + 2          # with an empty edge, so that nothing looks outside
	var far := _distances(cells, box, wide, deep + 2, shape == GABLED)
	var highest := 1
	for value in far:
		highest = maxi(highest, value)
	var slope := minf(0.5, float(RISE) / highest)
	var height := deep + TOP + SHADE
	height += height % 2
	var row := _row(id) * 32 * _art_width
	var tones := PackedInt32Array()   # ridge light and dark, edge light, middle and dark, outline
	for i in 6:
		tones.append(_art[row + 128 + i * 4])
	var roof := PackedInt32Array()
	roof.resize(width * height)
	var line := roof.duplicate()
	for x in width:
		var top := -1                 # the highest row drawn so far in this stretch
		for y in range(deep - 1, -1, -1):
			var i := (y + 1) * wide + x + 1
			var d := far[i]
			if d == 0:
				top = -1
				continue
			var south := far[i + wide]
			var north := far[i - wide]
			var west := far[i - 1]
			var east := far[i + 1]
			var h := 0
			if shape == FLAT:
				h = 3 if d <= 4 else 0
			else:
				h = int((d - 1) * slope)
			var at := y + TOP - h
			var rim := south == 0 or north == 0 or west == 0 or east == 0
			if top < 0:               # the edge above the wall, and its shadow on it
				top = y + TOP + 1
				for s in SHADE:
					if top + s < height and roof[(top + s) * width + x] == 0:
						roof[(top + s) * width + x] = (110 - s * 26) << 24
			if top - at > 3 or (shape == FLAT and top - at > 1):   # the front under a pointed roof
				for r in range(at + 1, top):
					var tone := tones[4] if (x + 2) % 4 == 0 else tones[3]
					if r - at <= 3:
						tone = tones[2 if r - at < 3 else 4]
					if r == top - 1 and south == 0:
						tone = tones[5]
						line[r * width + x] = -1
					roof[r * width + x] = tone
				top = at + 1
			for r in range(at, top):
				var tone := 0
				if rim:
					tone = tones[5]
					line[r * width + x] = -1
				elif shape == FLAT:
					tone = tones[[2, 2, 3, 4][d - 1]] if d <= 4 else (tones[4] if d == 5 else _art[row + ((31 - r) & 31) * _art_width + (x & 31)])
				else:
					tone = _slope(far, i, wide, d, h, x, r, r - at, row, tones, shape)
				roof[r * width + x] = tone
			top = mini(top, at)
	return [_picture(roof, width, height), _picture(line, width, height)]


## One pixel of a slope: a ridge or a hip where two meet, an edge, or shingles.
static func _slope(far: PackedInt32Array, i: int, wide: int, d: int, h: int, x: int, r: int, down: int,
		row: int, tones: PackedInt32Array, shape: int) -> int:
	var south := shape == HIPPED and far[i + wide] < d
	var north := shape == HIPPED and far[i - wide] < d
	var west := far[i - 1] < d
	var east := far[i + 1] < d
	if west and far[i + mini(2, 1 + d)] <= d:
		return tones[0]
	if east and far[i - mini(2, 1 + d)] <= d:
		return tones[1]
	if north and far[i + wide] <= d:
		return tones[0]
	if south and far[i - wide] <= d:
		return tones[0] if down == 0 else tones[1]
	if (south or north) and (west or east):
		return tones[0] if west else tones[1]
	if not (south or north or west or east):
		return tones[4]               # a valley
	if d <= 3:
		return tones[2] if d == 2 else tones[3]
	if south:
		return _art[row + (31 - ((d + h - down) & 31)) * _art_width + (x & 31)]
	if north:
		return _art[row + ((d - h) & 31) * _art_width + 32 + (x & 31)]
	if west:
		return _art[row + (r & 31) * _art_width + 64 + (d & 31)]
	return _art[row + (r & 31) * _art_width + 96 + 31 - (d & 31)]


static func _picture(pixels: PackedInt32Array, width: int, height: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, pixels.to_byte_array()))


# --- Saving ---------------------------------------------------------------------------

## [x, y, level, item id, shape, is it paid for] per cell.
static func to_rows(roofs: Dictionary) -> Array:
	var rows := []
	for cell: Vector2i in roofs:
		rows.append(Levels.to_row(cell) + roofs[cell])
	return rows


static func from_rows(rows: Array) -> Dictionary:
	var found := {}
	for row: Array in rows:
		if is_roof(String(row[3])) and ItemDefs.has_item(String(row[3])):
			found[Levels.from_row(row)] = [String(row[3]), clampi(int(row[4]), 0, SHAPE_NAMES.size() - 1), bool(row[5])]
	return found
