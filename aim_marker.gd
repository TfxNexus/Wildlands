class_name AimMarker
extends Node2D
## Outlines what your hands would act on: white when it works, red with the missing tool
## when it doesn't, and nothing at all when nothing would happen (D-056).

const GOOD := Color(1, 1, 1, 0.95)
const BAD := Color("ff5466")
const REACH := Color("9fe08a")             # how far a scarecrow or sprinkler works
const DARK := Color(0.07, 0.04, 0.12, 0.85)
const ICON := 16
const GHOST := Color(1, 1, 1, 0.62)         # what you are about to place
const GHOST_BAD := Color(1.0, 0.36, 0.4, 0.5)

var _world: Node2D
var _outlines := {}  # texture and region -> ImageTexture, two pixels bigger than the picture
var _icons: Texture2D = load(Icons.PATH)


func _init(world: Node2D) -> void:
	_world = world
	z_index = 10


func _process(_delta: float) -> void:
	queue_redraw()


## What to show now: {} or {"cell", "good", "picture" (or null), "tool"}.
func shown() -> Dictionary:
	if _world.controls == null or _world.is_over() or _world.player.locked or _world.creative.tools.active:
		return {}
	var aim: Aim = _world.controls.aim
	aim.pointer = _world.controls.pointer()
	var held: String = _world.controls.held_piece()
	var plain := aim.plain_cell()
	var water: bool = _world.get_tile(plain) == _world.T.WATER
	if water and ItemDefs.tool_kind(held) != "fish" and _world.seabed.has(_world.seabed.meant(plain)) \
			and (_world.player.boating or not (held == "raft" or BoatDefs.is_boat(held) or Building.PIECES.has(held) or GroundBlocks.is_block(held))):
		return _square(_world.seabed.meant(plain), true)
	if _world.player.boating and _world.beacons.aimed(plain) != Beacons.NOWHERE:
		return _square(plain, true)
	if _world.player.boating:
		var works: bool = water and ItemDefs.tool_kind(held) == "fish" or _world.is_walkable(_world.cell_to_world(plain))
		return _square(plain, true) if works else {}
	var use := aim.use()
	var block := GroundBlocks.is_block(held)
	if use.state == "ok" and aim.is_usable(use.cell) and (not block or aim.beats_block(use.cell)):
		return {"cell": use.cell, "good": true, "picture": aim.picture_of(use.cell), "tool": ""}
	if held == "bridge":
		var way: Bridges.Plan = _world.bridges.plan(plain)
		if way.cells.is_empty():
			return _square(plain, false)
		var enough: bool = Crafting.costless or _world.inventory.count(held) >= way.cells.size()
		return _square(way.cells[0], way.why == "" and enough).merged({"cells": way.cells})
	if held == Hammer.HOUSE:
		var whole: Dictionary = _world.building.drag.house_plan()
		return _square(plain, _world.building.drag.house_problem() == "").merged({"plan": whole, "piece": held})
	if held == Hammer.PLAN:
		var building: Dictionary = _world.building.drag.whole_plan()
		return _square(plain, _world.building.drag.plan_problem() == "").merged({"plan": building, "piece": held})
	if held == Hammer.COPY:
		return _square(plain, true).merged({"box": _world.building.drag.copy_box()} if _world.building.drag.is_active() else {})
	if held in [Hammer.STOREY, Hammer.CELLAR]:
		var next: Storeys.Plan = _world.storeys.plan_of(held, plain, _world.building.hammer.kind())
		return _square(plain, next.why == "").merged({"storey": next})
	if Roofs.is_roof(held):
		var what: Roofs.Plan = _world.roofs.plan(held, plain)
		return _square(plain, what.why == "").merged({"roof": what, "piece": held})
	var roof: Roofs.Group = _world.roofs.aimed()
	if roof != null and not Building.PIECES.has(held):
		return _square(plain, true).merged({"around": roof.box})
	var drag: BuildDrag = _world.building.drag
	if drag.is_active():
		return _square(drag.from, true).merged({"plan": drag.plan(), "piece": drag.id})
	if Hangings.can_hang(held):
		var wall: Vector2i = _world.hangings.aimed()
		if wall != Hangings.NONE:
			return _square(wall, _world.building.hammer.stock(held) > 0).merged({"hang": held})
		if held != Hangings.TORCH:   # that one can stand on the ground too
			return _square(plain, false)
	if Building.is_line(held):
		var can: bool = _world.building.line(held).line_problem(plain) == "" and _world.building.hammer.stock(held) > 0
		return _square(plain, can).merged({"plan": {plain: BuildDrag.OK if can else BuildDrag.BAD}, "piece": held})
	if Building.PIECES.has(held):
		var spot: Vector2i = _world.building.spot_for(held, plain)
		var fits: bool = _world.building.can_place(held, spot) and _world.building.hammer.stock(held) > 0
		return _square(spot, fits).merged({"plan": {spot: BuildDrag.OK if fits else BuildDrag.BAD}, "piece": held})
	if block:
		return _square(plain, _world.blocks.why_not(held, plain) == "")
	if Aim.takes_tile(held):
		return _square(plain, true) if water else {}
	var hit := aim.hit()
	if hit.state == "":
		var thirsty: bool = _world.stats.thirst <= SurvivalStats.MAX_THIRST - 10.0
		return _square(plain, true) if water and thirsty else {}
	return {"cell": hit.cell, "good": hit.state == "ok", "picture": aim.picture_of(hit.cell), "tool": hit.tool}


static func _square(cell: Vector2i, good: bool) -> Dictionary:
	return {"cell": cell, "good": good, "picture": null, "tool": ""}


func _draw() -> void:
	var mark := shown()
	if mark.is_empty() or _world.fishing.active:   # the float is what you look at
		return
	if mark.has("plan"):
		_draw_plan(mark["plan"], mark["piece"])
		if mark["plan"].size() > 1:
			return
	var color := GOOD if mark["good"] else BAD
	_draw_reach(mark)
	if mark.has("roof") and mark["roof"].again == null and not mark["roof"].cells.is_empty():
		for piece: Array in _world.roofs.ghost(mark["piece"], mark["roof"]):
			draw_texture_rect_region(piece[0], piece[1], piece[2], GHOST if mark["good"] else GHOST_BAD)
	if mark.has("storey"):
		_draw_storey(mark["storey"], color)
		return
	if mark.has("box"):
		var part: Rect2i = mark["box"]
		var line := Rect2(_world.cell_to_world(part.position) - Vector2(8, 8), part.size * 16)
		draw_rect(line, Color("4f86c8", 0.3))
		draw_rect(line, DARK, false, 3.0)
		draw_rect(line, color, false, 1.0)
		return
	if mark.has("around"):   # a whole roof
		var box: Rect2i = mark["around"]
		var edge := Rect2(box.position * 16 - Vector2i(2, Roofs.WALL + 2), box.size * 16 + Vector2i(4, 2))
		draw_rect(edge, DARK, false, 3.0)
		draw_rect(edge, color, false, 1.0)
		return
	var at: Vector2 = _world.cell_to_world(mark["cell"])
	var picture: Sprite2D = mark["picture"]
	var top := at.y - 8.0
	if picture == null:
		var area := Rect2(at - Vector2(8, 8), Vector2(16, 16))
		if mark.has("cells"):   # a whole bridge
			area = area.merge(Rect2(_world.cell_to_world(mark["cells"].back()) - Vector2(8, 8), Vector2(16, 16)))
		if mark.has("hang"):
			area = Rect2(Hangings.FACE.position + at, Hangings.FACE.size)
			if _world.hangings.at(mark["cell"]) != mark["hang"]:
				var look: Dictionary = _world.hangings.preview(mark["hang"], mark["cell"])
				draw_texture_rect_region(look["texture"], look["area"], look["region"], GHOST if mark["good"] else GHOST_BAD)
		draw_rect(area, DARK, false, 3.0)
		draw_rect(area, color, false, 1.0)
	else:
		var line := _outline(picture)
		if line == null:
			return
		var middle := picture.position + picture.offset
		draw_set_transform(middle, 0.0, Vector2(-1.0 if picture.flip_h else 1.0, 1.0))
		draw_texture(line, -line.get_size() / 2.0, color)
		draw_set_transform(Vector2.ZERO)
		top = maxf(middle.y - picture.region_rect.size.y / 2.0, at.y - 30.0)
	if mark["tool"] != "":
		var spot := Vector2(at.x - 8.0, top - 14.0).round()
		if Rect2(_world.player.position + Vector2(-10, -30), Vector2(20, 36)).intersects(Rect2(spot, Vector2(18, 18))):
			spot.y = at.y + 11.0   # below instead, so it doesn't cover you
		draw_rect(Rect2(spot - Vector2(1, 1), Vector2(18, 18)), DARK)
		draw_rect(Rect2(spot - Vector2(1, 1), Vector2(18, 18)), color, false, 1.0)
		draw_texture_rect_region(_icons, Rect2(spot, Vector2(ICON, ICON)),
			Icons.region(mark["tool"]))


## How far a scarecrow, sprinkler or settlement banner works: the one in your hand, or the one you point at.
func _draw_reach(mark: Dictionary) -> void:
	var reach := FieldThings.reach_of(mark.get("piece", ""))
	if reach == 0 and mark["picture"] != null:
		reach = Settlement.reach(mark["cell"]) if GameState.settlements.has(mark["cell"]) else FieldThings.reach_on(_world.get_tile(mark["cell"]))
	if reach > 0:
		var wide := reach * 16.0 + 8.0
		var area := Rect2(_world.cell_to_world(mark["cell"]) - Vector2(wide, wide), Vector2(wide, wide) * 2.0)
		draw_rect(area, Color(REACH, 0.14))
		draw_rect(area, Color(REACH, 0.7), false, 1.0)


## Where the next floor begins or what the cellar takes up, and the stairs that will lead there.
func _draw_storey(what: Storeys.Plan, color: Color) -> void:
	if what.cells.is_empty():
		return
	var spots := {}
	for cell: Vector2i in what.cells:
		spots[Levels.flat(cell)] = true
	var box := Roofs.box_of(spots)
	var deep := Levels.is_cave(what.cells.keys()[0])
	var edge := Rect2(box.position * 16 - Vector2i(1, Storeys.HIGH if not deep else 0), box.size * 16 + Vector2i(2, 0))
	draw_rect(edge, DARK, false, 3.0)
	draw_rect(edge, color, false, 1.0)
	if what.stairs != Vector2i.MAX:
		var look: Dictionary = _world._chunks.preview(what.stairs, TileDefs.id_of(Building.PIECES[what.stair_id])) if not deep \
			else _world._chunks.preview(Levels.flat(what.stairs), TileDefs.id_of("STAIRWELL"))
		draw_texture_rect_region(look["texture"], look["area"], look["region"], GHOST if what.why == "" else GHOST_BAD)


## The pieces themselves, see-through: red where they don't fit or where you run out.
func _draw_plan(plan: Dictionary, piece: String) -> void:
	var drag: BuildDrag = _world.building.drag
	var whole := piece in Hammer.WHOLE
	var piece_on := func(cell: Vector2i) -> String: return drag.piece_on(cell) if whole else piece
	var cells := plan.keys().filter(func(cell: Vector2i) -> bool: return plan[cell] != BuildDrag.SAME)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: 
		var flat := [Building.is_cover(piece_on.call(a)), Building.is_cover(piece_on.call(b))]
		return a.y < b.y if flat[0] == flat[1] else flat[0])   # floors first, walls over them
	var together := {}   # what will stand there
	var wished := {}     # and with the pieces you lack
	for cell: Vector2i in cells:
		if whole and Building.is_cover(piece_on.call(cell)):
			continue
		if plan[cell] == BuildDrag.OK:
			together[cell] = true
		if plan[cell] != BuildDrag.BAD:
			wished[cell] = true
	if piece == Hammer.PLAN:
		for cell: Vector2i in cells:
			if drag.floor_on(cell) != "":
				_draw_piece(cell, drag.floor_on(cell), {}, plan[cell] == BuildDrag.OK)
	for cell: Vector2i in cells:
		_draw_piece(cell, piece_on.call(cell), together if plan[cell] == BuildDrag.OK else wished, plan[cell] == BuildDrag.OK, piece == Hammer.PLAN)


func _draw_piece(cell: Vector2i, id: String, also: Dictionary, good: bool, planned: bool = false) -> void:
	if Building.is_line(id):
		var wire: Dictionary = _world.building.line(id).line_picture(cell, true, also)
		draw_texture_rect_region(wire["texture"], wire["area"], wire["region"], GHOST if good else GHOST_BAD)
		return
	var type := TileDefs.id_of(Building.PIECES[id])
	var look: Dictionary = _world._chunks.preview(cell, type, also)
	if look.is_empty():
		return
	var region: Rect2 = look["region"]
	if planned and Furniture.turns(type):   # its table and wall aren't there yet
		var drag: BuildDrag = _world.building.drag
		var way: int = _world.building.hammer.plans.now().way_of(cell - drag.plan_corner())
		region.position.x = (int(TileDefs.get_def(type)["object"]["col"]) + way) * region.size.x
	draw_texture_rect_region(look["texture"], look["area"], region, GHOST if good else GHOST_BAD)


## A one pixel line around the solid part of a picture, made once per picture.
func _outline(picture: Sprite2D) -> ImageTexture:
	var region := Rect2i(picture.region_rect)
	var key := [picture.texture, region]
	if not _outlines.has(key):
		_outlines[key] = _trace(_world.controls.aim.image_of(picture.texture), region)
	return _outlines[key]


static func _trace(image: Image, region: Rect2i) -> ImageTexture:
	if image == null:
		return null
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < region.size.x and y < region.size.y \
			and image.get_pixelv(region.position + Vector2i(x, y)).a > 0.3
	var line := Image.create(region.size.x + 2, region.size.y + 2, false, Image.FORMAT_RGBA8)
	for x in range(-1, region.size.x + 1):
		for y in range(-1, region.size.y + 1):
			if not solid.call(x, y) and (solid.call(x - 1, y) or solid.call(x + 1, y) \
					or solid.call(x, y - 1) or solid.call(x, y + 1)):
				line.set_pixel(x + 1, y + 1, Color.WHITE)
	return ImageTexture.create_from_image(line)
