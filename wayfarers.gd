class_name Wayfarers
extends Node
## Sends people along the roads and fishers out on the water while you are near (2.8, D-131). They
## come from outside the view, live with the guests of people.gd and are not saved.

const KINDS := {"travelling trader": "trader", "travelling explorer": "explorer", "patrol": "guard", "fishing boat": "fisher", "cargo boat": "fisher"}
const OURS := {"carrier": "trader", "market trader": "trader"}   # with a trade route (trade.gd), not in the lists of creative mode
const ROUTES := ["carrier", "cargo boat", "market trader"]
const ON_ROAD := ["travelling trader", "travelling trader", "travelling trader", "travelling explorer", "patrol"]
const DAY := [0.27, 0.74]      # when they set out
const ROAD_WAIT := [45.0, 120.0]   # seconds from one to the next
const BOAT_WAIT := [15.0, 50.0]
const A_DAY := 4               # so that nobody lives off their fresh goods
const BOATS := 2
const NEAR := 22               # tiles: a road that passes you
const FAR := 42
const SHORTEST := 22           # tiles of road that are worth a walk
const GREETING := {
	"trader": "Well met on the road! {name}, and the one with the ears is Biscuit. Have a look, the packs are heavy.",
	"explorer": "Oh, someone else out here! I'm {name}. This road has to end somewhere, and I want to see it.",
	"guard": "Good day. {name}, on patrol. The road is safe as far as I walked it.",
	"market trader": "Fresh from the road! I'm {name}. They say this market is the best for days around, so here I am.",
	"cargo boat": "{name}, out with an empty hold. Know anyone with something to carry?",
	"fisher": "Ahoy! {name}. Mind the line, and don't rock the boat.",
}
const NEVER := 1 << 30         # a day for asking you something: they would be gone before you are back

var enabled := true
var _world: Node2D
var _road_wait := 20.0
var _boat_wait := 8.0
var _sent := 0                 # today
var _day := -1
var _coming := ""             # the next one on the road
var _tasks := {}               # kind -> [id of the task, sheets, who]


func _init(world: Node2D) -> void:
	_world = world


func _exit_tree() -> void:
	for kind: String in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[kind][0])


func out_there() -> Array[Person]:
	return _world.people.guests().filter(func(one: Person) -> bool: return (one is Traveller or one is Boatman) and not one.known_as in ROUTES)


func _process(delta: float) -> void:
	if not enabled or not Homes.enabled or _world.map == null or _world.level < 0 or not _world.people.enabled:
		return
	if _day != _world.clock.day:
		_day = _world.clock.day
		_sent = 0
	var boats := 0
	var walkers := 0
	for one in out_there():
		boats += int(one is Boatman)
		walkers += int(one is Traveller)
		if one is Boatman and (one as Boatman).is_home_time() and hidden(one.position):
			one.queue_free()
	if _world.clock.time < DAY[0] or _world.clock.time > DAY[1]:
		return
	_road_wait -= delta
	if _road_wait <= 0.0 and walkers == 0 and _sent < A_DAY:
		_road_wait = 3.0   # no road here, or still dressing: soon again
		if _send_walker():
			_road_wait = randf_range(ROAD_WAIT[0], ROAD_WAIT[1])
	_boat_wait -= delta
	if _boat_wait <= 0.0 and boats < BOATS:
		_boat_wait = 2.0
		if _send_boat():
			_boat_wait = randf_range(BOAT_WAIT[0], BOAT_WAIT[1])


func hidden(at: Vector2) -> bool:
	var away := (at - ViewZoom.centre_of(_world)).abs()
	var half := ViewZoom.half_view() + Vector2(40, 40)
	return away.x > half.x or away.y > half.y


## Whether the pictures of the next one of a kind are ready. They are made beside the game.
func dressed(kind: String) -> bool:
	if not _tasks.has(kind):
		var def := _def(kind)
		var from := randi()
		var who := Homes.someone(def, func(salt: int) -> int: return WorldGenerator.cell_rand(from, Vector2i.ZERO, salt))
		var out := []
		_tasks[kind] = [WorkerThreadPool.add_task(func() -> void: out.assign(People.dress(def, who["look"]))), out, who]
	return WorkerThreadPool.is_task_completed(_tasks[kind][0])


static func _def(kind: String) -> Dictionary:
	return Homes.person(KINDS[kind] if KINDS.has(kind) else OURS[kind])


func _make(kind: String, one: Person, cell: Vector2i) -> Person:
	dressed(kind)
	var ready: Array = _tasks[kind]
	WorkerThreadPool.wait_for_task_completion(ready[0])
	_tasks.erase(kind)
	one.setup(_world, _def(kind), ready[2]["name"], {}, ready[1], cell)
	one.known_as = kind
	one.first_words = GREETING.get(kind, GREETING[one.def["id"]])
	one.notes = Favors.blank()
	one.notes["next_day"] = NEVER
	_world.people.welcome(one)
	return one


# --- On the road ------------------------------------------------------------------------------------

func _send_walker() -> bool:
	var roads: Dictionary = _world.landmarks.roads.cells
	var here: Vector2i = _world.open_air(_world.player.position)
	var starts: Array[Vector2i] = []
	var passes := false
	for cell: Vector2i in roads:
		var away := maxi(absi(cell.x - here.x), absi(cell.y - here.y))
		passes = passes or away <= NEAR
		if away <= FAR and away > 12:
			starts.append(cell)
	if not passes or starts.is_empty():
		return false
	if _coming == "":
		_coming = ON_ROAD.pick_random()
	if not dressed(_coming):
		return false
	for i in 12:
		var from: Vector2i = starts.pick_random()
		if not hidden(_world.cell_to_world(from)) or not Traveller.is_way(_world, from):
			continue
		var way := Traveller.stretch(_world, from, roads, {})   # takes a moment, so one at a time
		if way.size() < SHORTEST or not way.any(func(cell: Vector2i) -> bool: return maxi(absi(cell.x - here.x), absi(cell.y - here.y)) <= NEAR):
			return false
		_walk_from(_coming, from, way)
		_coming = ""
		_sent += 1
		return true
	return false


func _walk_from(kind: String, from: Vector2i, way: Array[Vector2i]) -> Traveller:
	return _with_mule(_make(kind, Traveller.new(), from) as Traveller, way)


func _with_mule(one: Traveller, way: Array[Vector2i]) -> Traveller:
	one.set_out(way)
	if one.def["id"] == "trader":
		var mule := one.with_mule()
		_world.add_child(mule)
		one.tree_exiting.connect(mule.queue_free)
	return one


## The carrier or the boat of a trade route (trade.gd).
func carry(kind: String, cell: Vector2i, route: int) -> Person:
	if kind == "carrier":
		var walker := Carrier.new()
		walker.route = route
		_with_mule(_make(kind, walker, cell) as Traveller, [] as Array[Vector2i])
		return walker
	var boat := CargoBoat.new()
	boat.route = route
	return _make(kind, boat, cell)


## Behind a stall of your market (works.gd).
func stand_at(kind: String, cell: Vector2i) -> Person:
	return _make(kind, MarketTrader.new(), cell)


# --- On the water -----------------------------------------------------------------------------------

func _send_boat() -> bool:
	for i in 6:
		var cell: Vector2i = _world.open_air(ViewZoom.outside(ViewZoom.centre_of(_world)))
		if _world.water_depth(cell) >= 3 and Boatman.fits(_world, cell) and dressed("fishing boat"):
			_make("fishing boat", Boatman.new(), cell)
			return true
	return false


# --- Creative mode ------------------------------------------------------------------------------------

func has_kind(kind: String) -> bool:
	return KINDS.has(kind)


static func picture(kind: String) -> Texture2D:
	if not kind.ends_with("boat"):
		return People.picture(KINDS[kind])
	var made := AtlasTexture.new()
	if kind == "cargo boat":
		made.atlas = load(CargoBoat.SHIP)
		made.region = Rect2(Vector2.ZERO, CargoBoat.SIZE)
		return made
	made.atlas = load(Boatman.SHEET)
	made.region = Rect2(0, Boatman.CELL.y, Boatman.CELL.x, Boatman.CELL.y)
	return made


static func _boat(kind: String) -> Boatman:
	return CargoBoat.new() if kind == "cargo boat" else Boatman.new()


## Just standing there, for the test room.
func show_at(kind: String, cell: Vector2i) -> Person:
	return _make(kind, _boat(kind), cell) if kind.ends_with("boat") else _walk_from(kind, cell, [] as Array[Vector2i])


## On the road or the water closest to you; someone who walks makes do with open ground.
func spawn_near(kind: String) -> Person:
	if _world.map == null or _world.level != 0:
		return null
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var roads: Dictionary = _world.landmarks.roads.cells
	var ground := Vector2i.MAX
	for reach in range(3, 20):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				if maxi(absi(x), absi(y)) != reach:
					continue
				var cell := here + Vector2i(x, y)
				if kind.ends_with("boat"):
					if Boatman.fits(_world, cell) and not out_there().any(func(one: Person) -> bool: return one.position.distance_to(_world.cell_to_world(cell)) < 70.0):
						return _make(kind, _boat(kind), cell)
				elif Traveller.is_way(_world, cell):
					if roads.has(cell):
						return _walk_from(kind, cell, Traveller.stretch(_world, cell, roads, {}))
					if ground == Vector2i.MAX:
						ground = cell
	return null if ground == Vector2i.MAX else _walk_from(kind, ground, [] as Array[Vector2i])
