class_name FallingStar
extends Node2D
## A star that falls (world_events.gd). Small ones only cross the sky; a big one lights up the
## land and comes down where it ends. It shines by itself, so the night doesn't darken it.

signal landed

const GLOW := Color("a8e0ff")
const TONES: Array[Color] = [Color("ffffff"), Color("d4f6ff"), Color("84ccfa"), Color("ffd45c"), Color("f08a28"), Color("a84a20")]
const FLASH := 0.5

var light: PointLight2D

var _from: Vector2
var _to: Vector2
var _seconds: float
var _big: bool
var _age := 0.0
var _down := false


func _init(from: Vector2, to: Vector2, seconds: float, big: bool = false) -> void:
	_from = from
	_to = to
	_seconds = seconds
	_big = big
	position = from
	z_index = 10
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _ready() -> void:
	if light != null:
		add_child(light)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_age += delta
	var done := clampf(_age / _seconds, 0.0, 1.0)
	position = _from.lerp(_to, done * done if _big else done)
	if done >= 1.0 and not _down:
		_down = true
		landed.emit()
	if _down:
		var left := clampf(1.0 - (_age - _seconds) / FLASH, 0.0, 1.0) if _big else 0.0
		if light != null:
			light.energy = 2.4 * left * (0.4 if GameSettings.flashes else 1.0)
		if left <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var back := _to.direction_to(_from)
	if _down:
		var left := clampf(1.0 - (_age - _seconds) / FLASH, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.7))
		draw_arc(Vector2.ZERO, 12.0 + 46.0 * (1.0 - left), 0.0, TAU, 40, Color(GLOW, left * 0.8), 3.0)
		return
	var long := 44 if _big else 12
	for i in range(long, -1, -1):   # from the tail to the head
		var share := float(i) / long
		var wide := roundf(lerpf(12.0, 1.0, pow(share, 0.7))) if _big else (2.0 if i < 2 else 1.0)
		var at := back * i * (3.0 if _big else 2.0)
		if _big:
			at += back.orthogonal() * sin(i * 1.7 + _age * 30.0) * 2.0 * share
		var tone := TONES[mini(TONES.size() - 1, int(share * TONES.size()))] if _big else GLOW
		tone.a = 1.0 - share * (0.5 if _big else 0.95)
		draw_rect(Rect2((at - Vector2.ONE * wide / 2.0).round(), Vector2.ONE * wide), tone)
