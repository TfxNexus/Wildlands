class_name Fishing
extends Node
## One cast at a time (3.1, D-151): wait for the float to go under, click in time, then hold the
## line in the green while the fish pulls. Holding the button pulls the line tight, letting go
## gives line. Numbers: "fishing" in data/balance.json, and "pull" of each fish in data/fish.json.
## The world cancels it if the player moves or turns away. fishing_view.gd draws it.

signal finished(caught: bool)

enum Phase { WAIT, BITE, FIGHT }

const CAST_SECONDS := 0.4   # the float flying out; counts as part of the wait
const FAR := 2              # tiles the float lands beyond the one you point at
const NIBBLE := 0.35        # seconds a small twitch lasts, which is no bite yet
const NERVES := 3.5         # how fast the line answers the button
const EDGE := 0.06          # never green at the very ends, so you can't just hold or just wait
const GRACE := 0.7          # seconds at the start in which you lose nothing
const STRONG := 0.7         # a fish that pulls this hard is a big one
const BOBBER_PATH := "res://assets/art/bobber.png"

var always_catch := false    # for the tests: the fish lands itself when it bites
var active := false
var phase := Phase.WAIT
var cell := Vector2i.ZERO
var position := Vector2.ZERO  # where the player stood when casting
var fish := ""               # what is on the hook, from the bite on
var good_rod := false
var pulling := false         # the button is held, set by hand_controls.gd
var line := 0.5              # how tight the line is, 0 to 1
var green := 0.5             # the middle of the green part, which the fish moves
var landed := 0.0            # how far in the fish is, 0 to 1

var _world: Node2D
var _pull := 0.0
var _speed := 0.0
var _green_to := 0.5
var _turn_in := 0.0
var _time_left := 0.0
var _nibble_at := 0.0
var _age := 0.0
var _phase_age := 0.0
var _bobber := Sprite2D.new()


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	_bobber.texture = load(BOBBER_PATH)
	_bobber.z_index = 1
	_bobber.visible = false
	add_child(_bobber)
	add_child(FishingView.new(self))


func start(water_cell: Vector2i, from: Vector2) -> void:
	active = true
	cell = water_cell
	position = from
	fish = ""
	good_rod = Catches.has_good_rod(_world)
	pulling = false
	_age = 0.0
	var way := _way(from)
	var far := water_cell
	for i in FAR:   # out over the water, as far as it goes
		if _world.get_tile(far + way) != _world.T.WATER:
			break
		far += way
	_bobber.position = (Vector2(Levels.flat(far)) + Vector2(0.5, 0.5)) * TileArt.TILE
	_bobber.visible = true
	_wait_again()
	_fly()


static func number(key: String) -> float:
	return Balance.num("fishing", key)


## Half the width of the green part. A good rod makes it wider.
func half() -> float:
	return (number("green") + (number("good_rod_green") if good_rod else 0.0)) / 2.0


func in_green() -> bool:
	return absf(line - green) <= half()


func is_strong() -> bool:
	return _pull >= STRONG


## How far through the cast, 0 to 1.
func cast_share() -> float:
	return minf(1.0, _age / CAST_SECONDS)


## Seconds since the bite, or since the fight began.
func phase_age() -> float:
	return _phase_age


func is_nibbling() -> bool:
	return phase == Phase.WAIT and absf(_time_left - _nibble_at) < NIBBLE / 2.0


## Where the float lies when nothing pulls it.
func water() -> Vector2:
	return _bobber.position


## One of eight directions from you to the water.
func _way(from: Vector2) -> Vector2i:
	var to := (Vector2(Levels.flat(cell)) + Vector2(0.5, 0.5)) * TileArt.TILE - from
	return Vector2i(to.normalized().round())


## Where the float is drawn right now.
func bobber_point() -> Vector2:
	return _bobber.position + _bobber.offset


## A click while you fish: hooks the fish when it bites, pulls the line in when it doesn't.
func press() -> void:
	if not active or cast_share() < 1.0:
		return
	if phase == Phase.BITE:
		_hook()
	elif phase == Phase.WAIT:
		var early := is_nibbling()
		cancel()
		_world.hud.toast("Too early. Wait until the float goes under" if early else "You pull the line in")


func cancel() -> void:
	active = false
	pulling = false
	_bobber.visible = false


func _wait_again() -> void:
	phase = Phase.WAIT
	_time_left = randf_range(number("wait_min"), number("wait_max")) * _world.weather.here("bites")
	if _world.water_life != null and _world.water_life.shoal_near(_bobber.position) != null:
		_time_left = number("wait_min")
	_nibble_at = _time_left * randf_range(0.3, 0.6)


func _bite() -> void:
	phase = Phase.BITE
	_phase_age = 0.0
	_time_left = number("bite") + (number("good_rod_bite") if good_rod else 0.0)
	fish = Catches.at(_world, cell)
	_pull = Catches.pull(fish)
	_world.audio.play("bite")


func _hook() -> void:
	phase = Phase.FIGHT
	_phase_age = 0.0
	line = 0.5
	green = 0.5
	_green_to = 0.5
	_turn_in = GRACE
	_speed = 0.0
	landed = number("start")
	_world.audio.play("splash", 1.5)
	_world.hud.toast("Something big! Hold to pull, let go to give line" if is_strong() else "Hold to pull, let go to give line")


func _process(delta: float) -> void:
	if phase != Phase.WAIT and _world.player.locked:
		return   # a menu is open: the fish waits for you
	advance(delta)


func advance(delta: float) -> void:
	if not active:
		return
	_age += delta
	_phase_age += delta
	match phase:
		Phase.WAIT:
			_time_left -= delta
			if _time_left <= 0.0:
				_bite()
				if always_catch:
					_end(true)
		Phase.BITE:
			_time_left -= delta
			if _time_left <= 0.0:
				_wait_again()
				_world.hud.toast("It let go. Click when the float goes under")
		Phase.FIGHT:
			_fight(delta)
	_fly()


func _fight(delta: float) -> void:
	_speed = move_toward(_speed, number("tighten") if pulling else -number("slacken"), NERVES * delta)
	line = clampf(line + _speed * delta, 0.0, 1.0)
	if line == 0.0 or line == 1.0:
		_speed = 0.0
	_turn_in -= delta
	if _turn_in <= 0.0:   # the fish turns; a strong one more often and further
		_turn_in = randf_range(0.7, 1.7) - 0.4 * _pull
		_green_to = clampf(green + randf_range(0.15, 0.3 + 0.5 * _pull) * (1.0 if randf() < 0.5 else -1.0), half() + EDGE, 1.0 - half() - EDGE)
	green = move_toward(green, _green_to, (0.14 + 0.4 * _pull) * delta)
	if in_green():
		landed += number("gain") / (1.0 + _pull) * delta
	elif _phase_age > GRACE:
		landed -= number("loss") * delta
	if landed >= 1.0:
		_end(true)
	elif landed <= 0.0:
		_end(false)


func _end(caught: bool) -> void:
	cancel()
	finished.emit(caught)


## Arcs out from the player, then bobs on the waves, goes under, or is dragged about.
func _fly() -> void:
	var share := cast_share()
	if share < 1.0:
		_bobber.offset = (position - _bobber.position) * (1.0 - share) + Vector2(0, -14.0 * sin(share * PI))
		return
	match phase:
		Phase.BITE:
			_bobber.offset = Vector2(0, 3.0 + roundf(sin(_phase_age * 22.0)))
		Phase.FIGHT:
			_bobber.offset = Vector2(roundf((green - 0.5) * 14.0), 2.0 + roundf(sin(_phase_age * (9.0 + 9.0 * _pull))))
		_:
			_bobber.offset = Vector2(0, 1.0 if is_nibbling() else roundf(sin(_time_left * 5.0)))
	_bobber.modulate.a = 0.45 if phase != Phase.WAIT else 1.0   # under water
