class_name People
extends Node
## Brings the people of the homes (homes.gd) into the world while you are near them, at the place
## where they should be at this hour. Far away nobody is worked out at all.

const COME := 40              # tiles: well outside the view
const GO := 56
const OUT_OF_SIGHT := 420.0   # px
const SECONDS := 0.4
const JUMP := 0.02            # of a day: more than this in one go is a night slept or a clock set

var enabled := true
var _world: Node2D
var _here := {}               # area -> Person
var _made: Array[Person] = [] # those without a home
var _sheets := {}             # area -> [by day, at night]
var _tasks := {}              # area -> [id of the task, what it fills]
var _wait := 0.0
var _time := -1.0


func _init(world: Node2D) -> void:
	_world = world
	CharacterArt.load_all()   # before another thread asks


func _exit_tree() -> void:
	for area: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[area][0])


## The pictures of someone: [by day, at night].
static func dress(def: Dictionary, look: Dictionary) -> Array:
	var night := look.duplicate()
	night.erase("hat")
	night["hair"] = String(look["hair"]).trim_suffix("_under")
	return [CharacterArt.build(look, def.get("wears", {})), CharacterArt.build(night, {})]


## Those without a home: made in creative mode, or on their way (wayfarers.gd).
func guests() -> Array[Person]:
	return all().filter(func(one: Person) -> bool: return one.home.is_empty())


func all() -> Array[Person]:
	var found: Array[Person] = []
	for one: Variant in _here.values() + _made:
		if is_instance_valid(one) and not (one as Person).is_queued_for_deletion():
			found.append(one)
	return found


func _process(delta: float) -> void:
	_wait -= delta
	var time: float = _world.clock.time
	var moved := absf(time - _time)
	if _time >= 0.0 and minf(moved, 1.0 - moved) > JUMP * maxf(1.0, _world.clock.pace):
		for one in all():
			one.place_now()
	_time = time
	if _wait <= 0.0:
		_wait = SECONDS
		look_around()


## Who should be here? `at_once` doesn't wait for their pictures.
func look_around(at_once: bool = false) -> void:
	if _world.map == null:
		return
	var here: Vector2i = _world.open_air(_world.player.position)
	var under: bool = _world.level < 0
	for area: Vector2i in _here.keys():
		if not is_instance_valid(_here[area]):
			_here.erase(area)
		elif (_here[area] as Person).following and not under and enabled:
			continue
		elif (_here[area] as Person).away and (_here[area] as Person).position.distance_to(_world.player.position) > OUT_OF_SIGHT:
			(_here[area] as Person).queue_free()   # and is home again when you get there
			_here.erase(area)
		elif under or not enabled or (_here[area] as Person).home.get("gone", false) or _far((_here[area] as Person).home, here) > GO and not (_here[area] as Person).away:
			(_here[area] as Person).queue_free()
			_here.erase(area)
	_made.assign(_made.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not (one as Person).is_queued_for_deletion()))
	for one in _made:
		if under or one.position.distance_to(_world.player.position) > GO * 16:
			one.queue_free()
	if under or not enabled:
		return
	_world.favors.tend()
	_world.landmarks.villages.look_around(here)
	var homes: Dictionary = _world.landmarks.homes.all
	for area: Vector2i in GameState.people:
		if not _here.has(area) and _walks_with_you(area):
			_world.landmarks.homes.door_of(area)
			if homes.has(area) and _ready_to_come(area, homes[area], at_once):
				_bring(area, homes[area])
				(_here[area] as Person).follow()
				(_here[area] as Person).catch_up()
	for area: Vector2i in homes:
		if not homes[area].get("gone", false) and not _here.has(area) and _far(homes[area], here) <= COME and _world._grid.has(homes[area]["door"]) and _ready_to_come(area, homes[area], at_once):
			_bring(area, homes[area])


## After loading a game, or coming up from a cave.
func _walks_with_you(area: Vector2i) -> bool:
	var asked: Dictionary = GameState.people[area]["request"]
	return _world.map != null and asked.get("accepted", false) and asked.get("walks", false)


static func _far(made: Dictionary, here: Vector2i) -> int:
	var away: Vector2i = made["door"] - here
	return maxi(absi(away.x), absi(away.y))


## Their pictures take a moment, so they are made beside the game.
func _ready_to_come(area: Vector2i, made: Dictionary, at_once: bool) -> bool:
	if _sheets.has(area):
		return true
	var def := Homes.person(made["person"])
	if _tasks.has(area):
		if not at_once and not WorkerThreadPool.is_task_completed(_tasks[area][0]):
			return false
		WorkerThreadPool.wait_for_task_completion(_tasks[area][0])
		_sheets[area] = _tasks[area][1]
		_tasks.erase(area)
		return true
	if at_once:
		_sheets[area] = dress(def, made["look"])
		return true
	var out := []
	var look: Dictionary = made["look"]
	_tasks[area] = [WorkerThreadPool.add_task(func() -> void: out.assign(dress(def, look))), out]
	return false


func _bring(area: Vector2i, made: Dictionary) -> void:
	var one := Person.new()
	one.setup(_world, Homes.person(made["person"]), made["name"], made, _sheets[area], made["door"])
	_world.add_child(one)
	one.place_now()
	_here[area] = one


## Creative mode: someone without a home, who stays about here.
func spawn_at(cell: Vector2i, id: String) -> Person:
	if _world.map == null or _world.level != 0 or Levels.of(cell) != 0 or not _world.is_open(cell):
		return null
	var def := Homes.person(id)
	var from := randi()
	var who := Homes.someone(def, func(salt: int) -> int: return WorldGenerator.cell_rand(from, cell, salt))
	var one := Person.new()
	one.setup(_world, def, who["name"], {}, dress(def, who["look"]), cell)
	welcome(one)
	return one


## Someone without a home comes into the world.
func welcome(one: Person) -> void:
	_world.add_child(one)
	_made.append(one)


static var _pictures := {}

## One of them, facing you, for the creative panel.
static func picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		var def := Homes.person(id)
		var who := Homes.someone(def, func(salt: int) -> int: return salt % 2)
		var figure := CharacterArt.build(who["look"], def.get("wears", {})).get_region(Rect2i(0, 0, CharacterArt.CELL, CharacterArt.CELL))
		_pictures[id] = ImageTexture.create_from_image(figure.get_region(figure.get_used_rect()))
	return _pictures[id]


## Says hello to whoever you point at, or who is on the cell you face. False if nobody is there.
func greet(cell: Vector2i) -> bool:
	var pointer: Variant = _world.controls.pointer()
	for one in all():
		if one.position.distance_to(_world.player.position) > Person.REACH or _world.level < 0:
			continue
		var pointed: bool = pointer != null and Rect2(one.position + Vector2(-9, -30), Vector2(18, 36)).has_point(pointer)
		if pointed or (pointer == null and _world.cell_on(one.position, 0) == cell):
			one.greet()
			return true
	return false
