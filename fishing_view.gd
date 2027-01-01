class_name FishingView
extends Node2D
## Draws what fishing.gd does: rings around the float, the "!" of a bite, and in the fight the bar
## with the green part, your line and how far in the fish is.

const WIDTH := 64.0
const DARK := Color("120a1e")
const FRAME := Color("b8803f")
const EMPTY := Color("3a2f45")
const GREEN := Color("5fc26a")
const GREEN_TOP := Color("a6ee9c")
const LOST := Color("ff5466")
const GOLD := Color("ffd23c")
const FISH: Array[String] = ["b...aaa..", "bb.aaaaa.", ".bbbbbboa", "bb.cccca.", "b...ccc.."]
const FISH_COLORS := {"a": Color("8fd0ea"), "b": Color("5a9cc4"), "c": Color("e2f4fa"), "o": Color("120a1e")}
const ABOVE := 46.0      # from your feet up to the bar
const BELOW := 12.0

var _fishing: Node       # a Fishing, which makes this


func _init(fishing: Node) -> void:
	_fishing = fishing
	z_index = 30
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED   # as clear at night as by day
	material = bright


func _process(_delta: float) -> void:
	visible = _fishing.active
	if visible:
		queue_redraw()


func _draw() -> void:
	if not _fishing.active or _fishing.cast_share() < 1.0:
		return
	var water: Vector2 = _fishing.bobber_point().round()
	match _fishing.phase:
		Fishing.Phase.WAIT:
			if _fishing.is_nibbling():
				_ring(water, 4.0, 0.5)
		Fishing.Phase.BITE:
			var t: float = _fishing.phase_age()
			for i in 2:
				_ring(water, 4.0 + fmod(t * 14.0 + i * 5.0, 10.0), 0.9 - fmod(t * 14.0 + i * 5.0, 10.0) * 0.08)
			_call_out(water + Vector2(0, -15.0 - absf(sin(t * 9.0)) * 2.0))
		Fishing.Phase.FIGHT:
			_ring(water, 4.0 + fmod(_fishing.phase_age() * 10.0, 6.0), 0.6)
			_bar(water)


func _ring(at: Vector2, size: float, alpha: float) -> void:
	draw_set_transform(at + Vector2(0, 1), 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, size, 0.0, TAU, 20, Color(0.85, 0.95, 1.0, alpha), 1.0)
	draw_set_transform(Vector2.ZERO)


## The "!" over the float, large enough to see from the corner of your eye.
func _call_out(at: Vector2) -> void:
	at = at.round()
	draw_rect(Rect2(at + Vector2(-3, -8), Vector2(6, 9)), DARK)
	draw_rect(Rect2(at + Vector2(-3, 1), Vector2(6, 6)), DARK)
	draw_rect(Rect2(at + Vector2(-2, -7), Vector2(4, 8)), GOLD)
	draw_rect(Rect2(at + Vector2(-2, -7), Vector2(1, 8)), Color.WHITE)
	draw_rect(Rect2(at + Vector2(-2, 2), Vector2(4, 4)), GOLD)


func _bar(water: Vector2) -> void:
	var you: Vector2 = _fishing.position
	var from := (you + Vector2(-WIDTH / 2.0, BELOW if water.y < you.y - 12.0 else -ABOVE)).round()
	draw_rect(Rect2(from + Vector2(-3, -3), Vector2(WIDTH + 6, 20)), DARK)
	draw_rect(Rect2(from + Vector2(-2, -2), Vector2(WIDTH + 4, 18)), FRAME, false, 1.0)
	# the line
	draw_rect(Rect2(from, Vector2(WIDTH, 7)), EMPTY)
	var half: float = _fishing.half()
	var left := roundf((_fishing.green - half) * WIDTH)
	var wide := roundf(half * 2.0 * WIDTH)
	draw_rect(Rect2(from + Vector2(left, 0), Vector2(wide, 7)), GREEN)
	draw_rect(Rect2(from + Vector2(left, 0), Vector2(wide, 2)), GREEN_TOP)
	var good: bool = _fishing.in_green()
	var mark := from + Vector2(roundf(_fishing.line * (WIDTH - 2.0)), 0)
	draw_rect(Rect2(mark + Vector2(-1, -2), Vector2(4, 11)), DARK)
	draw_rect(Rect2(mark + Vector2(0, -1), Vector2(2, 9)), Color.WHITE if good else LOST)
	# how far in the fish is
	draw_rect(Rect2(from + Vector2(0, 11), Vector2(WIDTH, 2)), EMPTY)
	var far := roundf(clampf(_fishing.landed, 0.0, 1.0) * WIDTH)
	draw_rect(Rect2(from + Vector2(0, 11), Vector2(far, 2)), GOLD if good else LOST)
	_fish(from + Vector2(clampf(far, 4.0, WIDTH - 4.0), 11))


## A small fish at the end of the lower bar.
func _fish(at: Vector2) -> void:
	var from := at - Vector2(4, 2)
	for y in FISH.size():
		for x in FISH[y].length():
			if FISH[y][x] != ".":
				draw_rect(Rect2(from + Vector2(x - 1, y - 1), Vector2(3, 3)), DARK)
	for y in FISH.size():
		for x in FISH[y].length():
			if FISH[y][x] != ".":
				draw_rect(Rect2(from + Vector2(x, y), Vector2.ONE), FISH_COLORS[FISH[y][x]])
