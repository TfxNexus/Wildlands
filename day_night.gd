class_name DayNight
extends CanvasModulate
## Day/night clock. Tints the world (the HUD is on its own CanvasLayer, so it is not tinted).
## time is 0..1 (0 = midnight, 0.25 = 06:00, 0.5 = noon). Night is 18:43 to 06:00.

signal night_started
signal dawn_started  ## also increases `day`

const DAY_SECONDS := 240.0   # one full day/night cycle in real seconds
const START_TIME := 0.30     # about 07:12, so the game starts in daylight
const NIGHT_START := 0.78
const NIGHT_END := 0.25
const NIGHT_COLOR := Color(0.27, 0.31, 0.55)
const DAWN_COLOR := Color(0.95, 0.72, 0.62)
const DAY_COLOR := Color(1, 1, 1)
const DUSK_COLOR := Color(1.0, 0.7, 0.52)
const CAVE_COLOR := Color(0.52, 0.5, 0.64)  # dark at any hour

var time := START_TIME
var day := 1
var running := true
var pace := 1.0           # creative mode: days pass this many times as fast
var underground := false
var glow := CAVE_COLOR    # the light of the caves where you are (cave_regions.gd)
var deep := 0.0           # how far you are inside a hill: 0 in daylight, 1 in the dark

var plain := DAY_COLOR    # the light without the weather

var _shade := Color.WHITE  # of the clouds (weather.gd)
var _gradient := Gradient.new()


func _ready() -> void:
	_gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.25, 0.32, 0.70, 0.78, 0.86, 1.0])
	_gradient.colors = PackedColorArray([
		NIGHT_COLOR, NIGHT_COLOR, DAWN_COLOR, DAY_COLOR, DAY_COLOR, DUSK_COLOR, NIGHT_COLOR, NIGHT_COLOR,
	])
	color = _gradient.sample(time)


func _process(delta: float) -> void:
	if running:
		advance(delta * pace)


## Moves the clock forward by `seconds` of real time (also used by the tests).
func advance(seconds: float) -> void:
	var was_night := is_night()
	time += seconds / DAY_SECONDS
	if time >= 1.0:
		time -= 1.0
	var now_night := is_night()
	if now_night and not was_night:
		night_started.emit()
	elif was_night and not now_night:
		day += 1
		dawn_started.emit()
	_tint()


## `light` is the colour of the region; it changes slowly while you walk from one to the next.
func set_underground(value: bool, light: Color = CAVE_COLOR, step: float = 1.0) -> void:
	if not value and not underground:
		return
	if value and not underground:
		step = 1.0
	underground = value
	glow = Color(move_toward(glow.r, light.r, step), move_toward(glow.g, light.g, step), move_toward(glow.b, light.b, step))
	_tint()


func set_deep(value: float) -> void:
	if value != deep:
		deep = value
		_tint()


## Clouds take some of the light.
func set_shade(value: Color) -> void:
	if value != _shade:
		_shade = value
		_tint()


func _tint() -> void:
	plain = glow if underground else _gradient.sample(time)
	if deep > 0.0 and not underground and plain.get_luminance() > CAVE_COLOR.get_luminance():
		plain = plain.lerp(CAVE_COLOR, deep)
	color = plain if underground else plain * Color.WHITE.lerp(_shade, 1.0 - deep)


## The light of the sky at this hour, also while you are below.
func sky() -> Color:
	return _gradient.sample(time)


func is_night() -> bool:
	return time >= NIGHT_START or time < NIGHT_END


## Share of a day since the last sunrise, when `day` went up.
func since_dawn() -> float:
	return fposmod(time - NIGHT_END, 1.0)


## Days since the world began. Unlike `day` and `time` it never jumps back.
func days() -> float:
	return day + NIGHT_END + since_dawn()


## Jumps to a saved moment without firing the night/dawn signals.
func set_clock(new_day: int, new_time: float) -> void:
	day = maxi(1, new_day)
	time = fposmod(new_time, 1.0)
	_tint()


## "HH:MM" for the HUD.
func clock_text() -> String:
	var minutes := int(time * 24.0 * 60.0)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]
