class_name Settler
extends Person
## Someone who lives on your land (3.0, D-139): goes to where their job is, and a guard goes after
## what comes near. What their work brings is counted in settlers.gd, seen or not.

const SEES := 110.0           # px: a guard
const HITS := 20.0
const DAMAGE := 3
const EVERY := 0.9            # seconds
const FACE_AT := -32.0
const FACE_NEAR := 56.0           # px: then you see how anyone feels
const FACE_FAR := 200.0

var _target := NONE           # what they stand beside
var _foe: Enemy
var _again := 0.0
var _look_out := 0.0          # seconds until a guard looks for the nearest raider again
var _feels := Sprite2D.new()  # the face over their head


func _ready() -> void:
	super()
	_feels.position = Vector2(0, FACE_AT)
	_feels.z_index = 5
	_feels.visible = false
	add_child(_feels)


## You see it when you are close, and from further away if someone is unhappy.
func _show_mood() -> void:
	var one: Dictionary = GameState.folk.get(home["area"], {})
	var far: float = position.distance_to(_world.player.position)
	_feels.visible = not one.is_empty() and not asleep and not away and far < (FACE_FAR if Moods.is_sad(one) else FACE_NEAR)
	if _feels.visible:
		_feels.texture = Moods.picture(one)
		_feels.position.y = FACE_AT + roundf(sin(Time.get_ticks_msec() / 400.0))


func job() -> String:
	return GameState.folk[home["area"]]["job"] if GameState.folk.has(home["area"]) else "rest"


func title() -> String:
	return String(Settlers.job(job())["name"]).to_lower() if job() != "rest" else String(def["id"])


## Where they are or go to, so that nobody else does.
func heads_for() -> Vector2i:
	return _goal


func can_stand(cell: Vector2i) -> bool:
	return _is_open(cell)


func _choose() -> Vector2i:
	_target = NONE
	if part == "sleep" and home.has("bed"):
		return home["bed"]
	if part != "stroll" and not (part == "work" and job() in ["guard", "rest"]):
		var found: Array = _world.settlers.spot(self, part)
		if not found.is_empty():
			_target = found[1]
			return found[0]
	var reach := 14 if job() == "guard" else 6
	for i in 12:
		var cell := _middle + Vector2i(randi_range(-reach, reach), randi_range(-reach, reach))
		if _is_open(cell) and Settlement.at(cell) == home["town"] and _world.building.room(cell).is_empty():
			return cell
	return super()


func _stay_for() -> float:
	return 2.0 if part == "work" and _target == NONE and job() != "guard" else super()


func _look_at(cell: Vector2i) -> Vector2i:
	if _target == NONE:
		return super(cell)
	var way := _target - cell
	return Vector2i(signi(way.x), 0) if absi(way.x) > absi(way.y) else Vector2i(0, signi(way.y))


## They only pretend to work where there is something to work at.
func _is_busy() -> bool:
	return super() and (_target != NONE or job() == "guard")


## One map for everyone who lives here.
func _ways() -> AStarGrid2D:
	return _world.settlers.ways(home["town"])


func _physics_process(delta: float) -> void:
	_show_mood()
	if job() == "guard" and not following and not away and _world.raids.is_on_at(home["town"]):
		_stand_watch(delta)
		return
	if job() == "guard" and not asleep and not following and not away and _fight(delta):
		return
	super(delta)


## Raiders are here: no guard sleeps, and they find their way to the nearest one.
func _stand_watch(delta: float) -> void:
	if asleep:
		_wake()
	_again -= delta
	_swing = maxf(0.0, _swing - delta)
	_look_out -= delta
	if _look_out <= 0.0 or not is_instance_valid(_foe) or _foe.is_dying():
		_look_out = 1.0
		_foe = null
		var near := INF
		for one: Enemy in _world.spawner.enemies():
			var far := one.position.distance_to(position)
			if far < near and Settlement.at(_world.world_to_cell(one.position)) == home["town"]:
				near = far
				_foe = one
		_path.clear()
		if _foe != null and near > HITS * 2.0:
			_path = _find_path(_world.world_to_cell(_foe.position))
	if _foe == null:
		_pose(delta, false)
		return
	var way := _foe.position - position
	if way.length() <= HITS:
		_face(way)
		if _again <= 0.0:
			_again = EVERY
			_swing = SWING
			_foe.hurt(DAMAGE, way)
		_pose(delta, false)
	elif not _path.is_empty():
		_walk(delta * 1.8)
		_pose(delta, true)
	else:
		_face(way)
		_move(way.normalized() * SPEED * 1.8 * delta)
		_pose(delta, true)


## Goes after a creature on your land. False if there is none.
func _fight(delta: float) -> bool:
	_again -= delta
	_swing = maxf(0.0, _swing - delta)
	if not is_instance_valid(_foe) or _foe.is_dying() or _foe.position.distance_to(position) > SEES * 1.5:
		if _foe != null:   # it is over: back to the round
			_foe = null
			_next()
		var near := SEES
		for one: Enemy in _world.spawner.enemies():
			var away := one.position.distance_to(position)
			if away < near and not one.is_dying() and Settlement.owns(_world.world_to_cell(one.position)):
				near = away
				_foe = one
		if _foe == null:
			return false
	var way := _foe.position - position
	_face(way)
	if way.length() > HITS:
		_move(way.normalized() * SPEED * 2.0 * delta)
		_pose(delta, true)
		return true
	if _again <= 0.0:
		_again = EVERY
		_swing = SWING
		_foe.hurt(DAMAGE, way)
	_pose(delta, false)
	return true
