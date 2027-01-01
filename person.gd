class_name Person
extends Creature
## Someone with a name, a look, a home and a day of their own (2.8, D-126). What they do is in
## data/people.json; people.gd brings them into the world while you are near. They walk through
## doors, never come to harm and don't stand in your way.

const SPEED := 34.0
const LEAVES := 8             # tiles from their home that they walk at most, unless "walks" says more
const FORGET := 6.0           # seconds after which the way is looked up again
const NEAR := 44.0            # px: they notice you, and you see their name
const REACH := 46.0           # px: close enough to greet
const HAIL := 1.6             # seconds
const HEAD := Rect2(14, 6, 21, 18)   # of a standing figure, down to the chin
const EYES := Vector2(6, 12)  # in that head: the first eye; the other is 6 px to the right
const FPS := {"idle": 4.0, "hold": 4.0, "walk": 9.0, "holdwalk": 9.0, "carry": 4.0, "carrywalk": 9.0}
const CLOSE := 26.0           # px behind you when they walk with you
const LEFT_BEHIND := 230.0    # px
const NONE := Vector2i.MAX
const SWING := 0.45           # seconds

var def := {}
var called := ""              # their name
var home := {}                # from homes.gd; {} for someone made in creative mode, who stays about
var part := ""                # of their day: "work", "noon", "sleep" and so on
var asleep := false
var notes := {}               # what a guest remembers of you (favors.gd); those with a home keep it in the save
var first_words := ""        # instead of those of their kind (data/talk.json)
var looks := {}              # for characters.json, so they can move somewhere
var known_as := ""           # in creative mode, if it isn't their kind
var following := false        # you, on the way somewhere
var packing := false         # to your land, tomorrow (settlers.gd)
var away := false             # got there; goes home when nobody looks

var _middle := Vector2i.ZERO  # where they belong
var _ground := 0              # and how high that is
var _held: PlayerLook
var _day: Texture2D
var _bare: Texture2D          # without hat and armour, for the night
var _tag := Node2D.new()
var _shadow := ContactShadow.new(14, 3.0)
var _goal := NONE
var _path: Array[Vector2i] = []
var _spot := 0
var _stay := 0.0              # seconds left at this spot
var _hail := 0.0
var _late := 0.0              # nobody keeps the same time
var _grid: AStarGrid2D
var _stuck := false
var _swing := 0.0             # seconds left of a stroke with a weapon
var _lost_for := 0.0
var _grid_age := 0.0
var _grid_of := Vector2i.ZERO  # how the map was when it was made
var _way := Vector2i.DOWN     # where they look
var _tagged := false


## `sheets`: [by day, at night], from People.dress().
func setup(world: Node2D, kind: Dictionary, name_of: String, made: Dictionary, sheets: Array, cell: Vector2i) -> void:
	_world = world
	def = kind
	called = name_of
	home = made
	looks = made.get("look", {})
	hp = 1
	_middle = made.get("door", cell)
	_ground = world.heights.at(_middle)
	_day = ImageTexture.create_from_image(sheets[0])
	_bare = ImageTexture.create_from_image(sheets[1])
	_held = PlayerLook.new(sheets[0])
	_late = (WorldGenerator.cell_rand(world.world_seed, _middle, 450) % 100 - 50) * 0.00016
	position = world.cell_to_world(cell)


func _ready() -> void:
	add_child(_shadow)
	_sprite.texture = _day
	_sprite.region_enabled = true
	_sprite.position = Player.SPRITE_OFFSET
	_sprite.add_child(_held)
	add_child(_sprite)
	_tag.z_as_relative = false
	_tag.z_index = 9
	_tag.draw.connect(_draw_tag)
	add_child(_tag)
	_pose(0.0, false)


func middle() -> Vector2i:
	return _middle


func portrait() -> Texture2D:
	return _day


## What they are, under their name.
func title() -> String:
	return def["id"]


## The cell they are or go to, for those who share a place.
func heads_for() -> Vector2i:
	return NONE


# --- The day --------------------------------------------------------------------------------

static func part_at(of: Dictionary, time: float) -> String:
	var parts: Array = of.get("day", Homes.people()["day"])
	var found: String = parts.back()[1]   # it began before midnight
	for row: Array in parts:
		if time >= float(row[0]):
			found = row[1]
	return found


## What they do at this hour. In a storm they stay inside, if they have an inside.
func _part_now() -> String:
	var now := part_at(def, fposmod(_world.clock.time - _late, 1.0))
	if now != "sleep" and not home.get("i", []).is_empty() and _world.weather.hides(_middle):
		return "evening"
	return now


## Where they want to be now.
func _choose() -> Vector2i:
	var spots: Array = []
	match part:
		"sleep":
			if home.has("bed"):
				return home["bed"]
		"work": spots = home.get("w", [])
		"morning", "noon": spots = home.get("m", [])
		"evening": spots = home.get("i", [])
	spots = spots.filter(_is_open)
	if not spots.is_empty():
		_spot += 1
		return spots[_spot % spots.size()]
	var reach := int(def.get("walks", 5)) if part == "work" else 5
	var from := _middle + Vector2i(0, 2) if not home.is_empty() else _middle
	for i in 12:
		var cell := from + Vector2i(randi_range(-reach, reach), randi_range(-reach, reach))
		if _is_open(cell) and not home.get("house", {}).has(cell):
			return cell
	return NONE


func _stay_for() -> float:
	if part == "work":
		return float(def["work"]["seconds"]) * randf_range(0.8, 1.3)
	return randf_range(3.0, 8.0) if part == "stroll" else 20.0


## Straight to where they should be: when you come near, and after a night's sleep.
func place_now() -> void:
	if following:
		return
	away = false
	part = _part_now()
	_path.clear()
	_goal = _choose()
	_wake()
	if _goal != NONE:
		position = _world.cell_to_world(_goal if part != "sleep" or home.has("bed") else _middle)
		_arrive()


func _next() -> void:
	_goal = _choose()
	_stay = _stay_for()
	_path.clear()
	if _goal == NONE or _goal == _at_cell():
		_arrive()
		return
	_path = _find_path(_goal)
	if _path.is_empty():   # you walled them in or built on it: they wait and try again
		_stay = 4.0


## From where they are, with what they should do now.
func start_over() -> void:
	part = _part_now()
	_next()


func _arrive() -> void:
	_path.clear()
	_stay = _stay_for()
	if part == "sleep" and home.has("bed") and _goal == home["bed"]:
		_lie_down()
		return
	_way = _look_at(_goal if _goal != NONE else _at_cell())
	_turn(_way)


## What stands beside the spot is what they came for; water for a fisher.
func _look_at(cell: Vector2i) -> Vector2i:
	for way: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT]:
		var type: int = _world.get_tile(cell + way)
		if type == _world.T.WATER if def["work"]["pose"] == "fish" and part == "work" else not TileDefs.is_walkable(type) and not _world.building.is_wall(cell + way):
			return way
	return Vector2i.DOWN


func _turn(way: Vector2i) -> void:
	_row = 1 if way.x != 0 else (2 if way.y < 0 else 0)
	_sprite.flip_h = way.x < 0


# --- Walking ----------------------------------------------------------------------------------

func _at_cell() -> Vector2i:
	return _world.cell_on(position, 0)


func _is_open(cell: Vector2i) -> bool:
	if following:   # up and down hills too
		return _world.is_open(cell) and not TileDefs.get_def(_world.get_tile(cell)).has("hazard")
	return _world._grid.has(cell) and _world.is_open(cell) and _world.heights.at(cell) == _ground and _world.heights.slope_on(cell) == null \
		and not TileDefs.get_def(_world.get_tile(cell)).has("hazard")


## Where one can walk around here.
func _ways() -> AStarGrid2D:
	var seen := Vector2i(_world.building.changes, _world.map.loads)
	if _grid == null or (_grid_age <= 0.0 and seen != _grid_of):   # it takes a while, so only if the map is another
		_grid_of = seen
		_grid = AStarGrid2D.new()
		_grid.region = (home["box"] as Rect2i if not home.is_empty() else Rect2i(_middle, Vector2i.ONE)).grow(maxi(int(def.get("walks", 0)), LEAVES) + 5)
		if home.has("square"):   # where a village meets
			_grid.region = _grid.region.merge((home["square"] as Rect2i).grow(2))
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for x in range(_grid.region.position.x, _grid.region.end.x):
			for y in range(_grid.region.position.y, _grid.region.end.y):
				if not _is_open(Vector2i(x, y)):
					_grid.set_point_solid(Vector2i(x, y))
		_grid_age = FORGET
	return _grid


func _find_path(to: Vector2i) -> Array[Vector2i]:
	var grid := _ways()
	var from := _at_cell()
	if grid == null or not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):
		return []
	var ends: Array[Vector2i] = [from, to]   # out of the bed, and into it
	var solid := ends.map(func(cell: Vector2i) -> bool: return grid.is_point_solid(cell))
	for cell in ends:
		grid.set_point_solid(cell, false)
	var path := grid.get_id_path(from, to)
	for i in 2:
		grid.set_point_solid(ends[i], solid[i])
	return path.slice(1)


func _physics_process(delta: float) -> void:
	_grid_age -= delta
	var now := _part_now()
	if following or away:
		part = now
	elif now != part:
		part = now
		if asleep and part != "sleep":
			_wake()
		_next()
	var near: bool = _world.level >= 0 and position.distance_to(_world.player.position) < NEAR
	if near != _tagged:
		_tagged = near
		_tag.queue_redraw()
	if asleep:
		_tag.queue_redraw()   # the z over their head
		return
	if _world.talk_menu.one == self:
		_hail = maxf(_hail, delta * 2.0)   # they stay while you talk
	if _hail > 0.0:
		_hail -= delta
		_pose(delta, false)
		return
	if following or away:
		_pose(delta, following and _come_along(delta))
		return
	if not _path.is_empty():
		_walk(delta)
		_pose(delta, true)
		return
	_stay -= delta
	if _stay <= 0.0:
		_next()
	if near and not (part == "work" and String(def["work"]["pose"]) not in ["idle", "hold"]):
		_face(_world.player.position - position)
	_pose(delta, false)


func _walk(delta: float) -> void:
	var left := SPEED * delta
	while left > 0.0 and not _path.is_empty():
		var to: Vector2 = _world.cell_to_world(_path[0])
		var last := _path.size() == 1
		if not last and not _is_open(_path[0]):   # something is in the way now
			_path.clear()
			_grid = null
			_stay = 0.5
			return
		var way := to - position
		_face(way)
		if way.length() <= left:
			left -= way.length()
			position = to
			_path.pop_front()
			if last:
				_arrive()
		else:
			position += way.normalized() * left
			left = 0.0


## Creative mode leads the tame ones (creative.gd).
func _move(step: Vector2) -> void:
	for axis in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if _is_open(_world.cell_on(position + axis, 0)):
			position += axis


# --- With you -----------------------------------------------------------------------------------

func follow() -> void:
	if asleep:
		_wake()
	following = true
	away = false
	_path.clear()


## Not any more: back to their day, from here if home isn't far.
func stay() -> void:
	following = false
	away = position.distance_to(_world.cell_to_world(_middle)) > LEAVES * 16
	_path.clear()
	_grid = null
	_stay = 1.0


## Off to a new home: gone as soon as nobody looks.
func leave() -> void:
	packing = true
	stay()
	away = true


func arrive() -> void:
	stay()
	away = true


## A few steps behind you. True while they walk. Who falls far behind, behind water or a wall,
## catches up; it would be no fun to go and look for them.
func _come_along(delta: float) -> bool:
	var player: Vector2 = _world.player.position
	var way: Vector2 = player - position
	_lost_for = _lost_for + delta if way.length() > CLOSE * 2.5 and _stuck else 0.0
	if (way.length() > LEFT_BEHIND or _lost_for > 1.5) and not _world.player.boating and _world.level >= 0:
		catch_up()
		return false
	if way.length() <= CLOSE:
		_face(way)
		return false
	var step := way.normalized() * SPEED * (3.4 if way.length() > CLOSE * 2.5 else 2.2) * delta
	var from := position
	_move(step)
	_stuck = position.distance_to(from) < step.length() * 0.4
	_face(way)
	return true


func catch_up() -> void:
	var here: Vector2i = _world.open_air(_world.player.position)
	_lost_for = 0.0
	for reach in range(2, 5):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var cell := here + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == reach and _is_open(cell) and _world.heights.at(cell) == _world.heights.at(here):
					position = _world.cell_to_world(cell)
					return


# --- You ----------------------------------------------------------------------------------------

func greet() -> void:
	if asleep:
		_world.hud.toast("%s is asleep" % called, 2.0)
		return
	if not is_instance_valid(_world.talk_menu.one):
		_world.talk_menu.talk(self)
	_hail = HAIL
	_face(_world.player.position - position)


func cheer() -> void:
	_hail = HAIL


func hurt(_amount: int, _push: Vector2 = Vector2.ZERO) -> void:
	pass


# --- What you see ---------------------------------------------------------------------------------

func _lie_down() -> void:
	asleep = true
	_shadow.visible = false
	_held.visible = false
	var foot: Vector2 = _world._chunks.foot_of(home["bed"], "stations")
	position = foot + Vector2(0, 1)
	_sprite.texture = _bare
	_sprite.flip_h = false
	_sprite.position = Vector2(0.5, -16)
	_sprite.region_rect = HEAD
	_sprite.offset = Vector2(0, -HEAD.size.y / 2.0)
	_tag.queue_redraw()


func _wake() -> void:
	if not asleep:
		return
	asleep = false
	position = _world.cell_to_world(home["bed"])
	_shadow.visible = true
	_sprite.texture = _day
	_sprite.position = Player.SPRITE_OFFSET
	_sprite.offset = Vector2.ZERO
	_tag.queue_redraw()


func _pose(delta: float, moving: bool) -> void:
	_anim += delta
	var pose := "idle"
	var item := ""
	var busy := _is_busy() and not moving and _hail <= 0.0
	var work: Dictionary = def["work"]
	if (part == "work" or work["pose"] == "hold") and String(work.get("hold", "")) != "" and part != "evening":
		item = work["hold"]
	if _swing > 0.0:
		pose = "chop"
	elif _hail > HAIL * 0.5:
		pose = "cheer"
		item = ""
	elif moving:
		pose = "walk" if item == "" else "carrywalk" if work["pose"] == "carry" else "holdwalk"
	elif busy:
		pose = work["pose"]
	elif part == "noon" and fmod(_anim, 4.0) < 1.6:
		pose = "eat"
		item = "berries"
	elif item != "":
		pose = "hold"
	var place: Array = CharacterArt.poses()["poses"][pose]
	var step := 0
	if FPS.has(pose):
		step = int(_anim * float(FPS[pose])) % int(place[1])
	elif _swing > 0.0:
		step = Player.pose_frame(pose, 1.0 - _swing / SWING, place[1])
	elif pose == "fish":
		step = int(place[1]) - 1
	elif pose == "eat":
		step = Player.pose_frame(pose, fmod(_anim, 4.0) / 1.6, place[1])
	elif pose != "cheer":   # a stroke of work, then a breath
		var t := fmod(_anim, 2.0) / 1.0
		if t >= 1.0:
			pose = "hold" if item != "" else "idle"
			place = CharacterArt.poses()["poses"][pose]
			step = int(_anim * 4.0) % int(place[1])
		else:
			step = Player.pose_frame(pose, t, place[1])
	var column := int(place[0]) + step
	_sprite.region_rect = Rect2(column * CharacterArt.CELL, _row * CharacterArt.CELL, CharacterArt.CELL, CharacterArt.CELL)
	_held.hold("shovel" if pose == "dig" else item, pose, CharacterArt.DIRS[_row], column, _sprite.flip_h)


func _is_busy() -> bool:
	return part == "work"


func _shows_bar() -> bool:
	return false


func _draw_tag() -> void:
	if asleep:
		var skin := _bare.get_image().get_pixelv(Vector2i(HEAD.position + EYES + Vector2(3, 0))) if _lid == Color() else _lid
		_lid = skin
		var corner := _sprite.position + Vector2(-HEAD.size.x / 2.0, -HEAD.size.y) + EYES
		for x: float in [0.0, 6.0]:
			_tag.draw_rect(Rect2(corner + Vector2(x, 0), Vector2(2, 3)), skin)
			_tag.draw_rect(Rect2(corner + Vector2(x, 2), Vector2(2, 1)), skin.darkened(0.55))
		for i in 2:
			var t := fmod(Time.get_ticks_msec() / 2600.0 + i * 0.5, 1.0)
			var at := (Vector2(8 + t * 5.0 + i, -32 - t * 14.0)).round()
			var white := Color(0.93, 0.95, 1.0, 1.0 - t)
			for bit: Rect2 in [Rect2(0, 0, 4, 1), Rect2(2, 1, 1, 1), Rect2(1, 2, 1, 1), Rect2(0, 3, 4, 1)]:
				_tag.draw_rect(Rect2(at + bit.position, bit.size), white)
	elif _tagged:
		var font: Font = load(Hud.TEXT_FONT_PATH)
		var text := "%s, %s" % [called, title()]
		var wide := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
		var at := Vector2(-roundf(wide / 2.0), -40)
		_tag.draw_rect(Rect2(at + Vector2(-3, -8), Vector2(wide + 6, 11)), Color(0.07, 0.05, 0.11, 0.72))
		_tag.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("f6ecd2"))


var _lid := Color()
