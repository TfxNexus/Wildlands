class_name Siege
extends RefCounted
## Slimes that a wall of wood stops gnaw their way through (2.6, D-111), once the nights are bad
## enough: "siege" in data/balance.json. Stone and brick always hold. What still stands in the
## morning is mended. Can be switched off in the settings (Play).

const NONE := Vector2i.MAX
const KINDS: Array[String] = ["wall", "window", "door", "halfwall", "fence", "gate"]
const PROBE := 4.0          # px: how far ahead something counts as in the way

const BAR_MSEC := 3000      # how long the bar stays after a bite
## The hole they gnaw, from the middle of the foot up: at which of the four stages each pixel goes.
const HOLE: Array[String] = [
	"......4.......",
	"......4.4.....",
	".....444......",
	"..4..43.......",
	"...4.33..4....",
	"...4433.44....",
	"....333344....",
	"..4.32233.....",
	"...33222334...",
	"....22122344..",
	"..33221122334.",
	"...3221112233.",
	"..4321111223..",
	".332111112234.",
	"..3211111123.."]
const STAGES := 4
const INSIDE := Color("1a0f16")

var worn := {}              # cell -> {"hits", "need", "at"}
var _told := false          # one warning a night

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(func(cell: Vector2i, _old: int, _new: int) -> void: 
		if worn.erase(cell):
			_world.redraw(cell))


static func from_level() -> int:
	return int(Balance.num("siege", "from_level"))


func is_on() -> bool:
	return GameSettings.break_walls and _world.difficulty_level() >= from_level()


## A wall, window, door, fence or gate of wood. Not one that carries the floor above.
func is_weak(cell: Vector2i) -> bool:
	var id: String = _world.building.piece_at(cell)
	if not _world.landmarks.homes.owner_of(cell).is_empty():
		return false
	return id.get_slice("_", id.get_slice_count("_") - 1) in KINDS and not Building._is_masonry(id) \
		and _world.storeys.keeps(cell, id) == ""


## The piece of wood that stops a creature on its way, or NONE. Never one in the light of a campfire.
func ahead(one: Creature, way: Vector2) -> Vector2i:
	if not is_on():
		return NONE
	var best := NONE
	var least := INF
	for cell: Vector2i in _world.bodies.in_the_way(one, way.normalized() * PROBE):
		var middle: Vector2 = _world.cell_to_world(cell)
		var far := middle.distance_to(one.global_position)
		if far < least and is_weak(cell) and not _world.in_safe_zone(middle):
			best = cell
			least = far
	return best


## One bite. At the last one it breaks, and half of what it was made of is left.
func bite(cell: Vector2i, strength: int) -> void:
	if not is_weak(cell):
		return
	var id: String = _world.building.piece_at(cell)
	var part: Dictionary = worn.get(cell, {"hits": 0, "need": need_of(id)})
	var before := _stage(part)
	part["hits"] = mini(part["hits"] + strength, part["need"])
	part["at"] = Time.get_ticks_msec()
	worn[cell] = part
	var broken: bool = part["hits"] >= part["need"]
	_world.impacts.hit_cell(cell, broken)
	if broken:
		_world.building.wreck(cell, id)
		_world.hud.toast("%s was broken. Stone holds" % ItemDefs.display_name(id), 2.5)
		return
	if _stage(part) != before:
		_world.redraw(cell)
	_world.effects.shake(cell, 1.0)
	_world.audio.play("chop")
	if not _told:
		_told = true
		_world.hud.toast("Slimes are gnawing at your %s!" % ItemDefs.display_name(id).to_lower(), 2.5)


## A strong piece takes longer, as it does by hand.
static func need_of(id: String) -> int:
	return Building._hits(id) * int(Balance.num("siege", "bites"))


func at_dawn() -> void:
	var cells := worn.keys()
	worn.clear()
	_told = false
	for cell: Vector2i in cells:
		_world.redraw(cell)


static func _stage(part: Dictionary) -> int:
	return ceili(float(part["hits"]) / part["need"] * STAGES)


## Cells that were bitten just now: hand_effects.gd shows a bar over them.
func bitten() -> Dictionary:
	var out := {}
	for cell: Vector2i in worn:
		if Time.get_ticks_msec() - int(worn[cell]["at"]) < BAR_MSEC:
			out[cell] = worn[cell]
	return out


## The hole in the picture of a piece (chunk_renderer.gd), only where that picture has something.
func picture(cell: Vector2i, piece: Sprite2D) -> Sprite2D:
	var whole: Image = _world.controls.aim.image_of(piece.texture).get_region(Rect2i(piece.region_rect))
	var stage := _stage(worn[cell])
	var image := Image.create_empty(whole.get_width(), whole.get_height(), false, Image.FORMAT_RGBA8)
	var corner := Vector2i(whole.get_width() / 2 - HOLE[0].length() / 2, whole.get_used_rect().end.y - 1 - HOLE.size())
	for y in range(HOLE.size() + 1):
		for x in HOLE[0].length():
			var at := corner + Vector2i(x, y)
			if not Rect2i(Vector2i.ZERO, whole.get_size()).has_point(at) or whole.get_pixelv(at).a < 0.3:
				continue
			if _is_hole(x, y, stage):
				image.set_pixelv(at, INSIDE)
			elif _is_hole(x, y - 1, stage) or _is_hole(x - 1, y, stage):
				image.set_pixelv(at, whole.get_pixelv(at).lightened(0.35))   # fresh wood catches the light
			elif _is_hole(x, y + 1, stage) or _is_hole(x + 1, y, stage):
				image.set_pixelv(at, whole.get_pixelv(at).darkened(0.45))
	var s := Sprite2D.new()
	s.name = "Gnawed"
	s.texture = ImageTexture.create_from_image(image)
	s.offset = piece.offset
	s.flip_h = piece.flip_h
	return s


static func _is_hole(x: int, y: int, stage: int) -> bool:
	return x >= 0 and x < HOLE[0].length() and y >= 0 and y < HOLE.size() and HOLE[y][x] != "." and int(HOLE[y][x]) <= stage
