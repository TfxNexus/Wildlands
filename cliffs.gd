class_name Cliffs
extends Node2D
## Draws the hills (2.5, heights.gd) over the ground, so that you always see which side is
## higher (D-090). Each chunk is one rectangle painted by hills.gdshader, which gets the
## levels of the tiles as a small picture and makes one smooth shape of them. The rock and its
## colours are in cliffs.png, cliff_colours.png and slopes.png (tools/draw_cliffs.py).
## What stands on a higher or lower level is tinted with its ground.

const TILE := 16
const CHUNK := 16
const PAD := 3        # tiles around the chunk the shader looks at
const MORE := 4       # tiles around those that decide what is near an edge
const LANDS: Array[String] = ["grassland", "forest", "desert", "snow", "swamp", "mountains"]
const DESERT := 2
const LOOK := 10      # tiles each way that decide the kind of rock, so small patches don't
const AREA := 16      # tiles that share one kind of rock
const LOWER_THINGS := Color(0.8, 0.82, 0.9)  # per level, for trees and rocks
const HIGHER_THINGS := Color(1.1, 1.09, 1.03)
const TINT_SECONDS := 0.4
const REPEAT := 8192  # px after which the shader's patterns start again, so its numbers stay small

var _world: Node2D
var _heights: Heights
var _shader: Shader = load("res://hills.gdshader")
var _white: Texture2D
var _drawn := {}      # chunk -> Sprite2D
var _rocks := {}      # area -> row of its rock
var _rows := {}       # tile id -> row of its land
var _level := -1
var _shown := 0.0     # the level the colours are seen from, which follows _level


func _init(world: Node2D) -> void:
	_world = world
	_heights = world.heights
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(white)


## The height the colours are seen from. They follow you up a slope, bit by bit.
func look_from(height: float, delta: float) -> void:
	var before := _shown
	_shown = height if _level < 0 else move_toward(_shown, height, delta / TINT_SECONDS)
	if _shown != before or _level < 0:
		for chunk: Vector2i in _drawn:
			_drawn[chunk].material.set_shader_parameter("look", _shown)
	if roundi(height) != _level:
		_level = roundi(height)
		for cell: Vector2i in _world._chunks.objects:
			tint(cell, _world._chunks.objects[cell])


## Colours what stands on a cell like the ground there. Leaves see-through trees see-through.
func tint(cell: Vector2i, thing: Sprite2D) -> void:
	var apart := _heights.at(cell) - maxi(0, _level)
	var step := HIGHER_THINGS if apart > 0 else LOWER_THINGS
	var colour := Color.WHITE
	for i in absi(apart):
		colour *= step
	colour.a = thing.modulate.a
	thing.modulate = colour


## The kind of land on a cell, as a row of the pictures; -1 for beaches and water. Asks the
## generator, not the world: that would load the chunks around.
func _land(cell: Vector2i) -> int:
	var tile: int = _world.map.generator._wild(cell)
	if not _rows.has(tile):
		_rows[tile] = LANDS.find(TileDefs.get_def(tile).get("biome", ""))
	return _rows[tile]


## The kind of rock: what most of the ground around here is, so a cliff rarely changes.
func _rock(cell: Vector2i) -> int:
	var votes := {}
	for x in range(-LOOK, LOOK + 1, LOOK / 2):
		for y in range(-LOOK, LOOK + 1, LOOK / 2):
			var row := _land(cell + Vector2i(x, y))
			if row >= 0:
				votes[row] = int(votes.get(row, 0)) + 1
	var best := 0
	for row: int in votes:
		if votes[row] > votes.get(best, 0):
			best = row
	return best


## The kind of rock at a cell, as a row of the pictures.
func rock_of(cell: Vector2i) -> int:
	var spot := Vector2i(floori(cell.x / float(AREA)), floori(cell.y / float(AREA)))
	if not _rocks.has(spot):
		_rocks[spot] = _rock(spot * AREA + Vector2i.ONE * (AREA / 2))
	return _rocks[spot]


func draw_chunk(chunk: Vector2i) -> void:
	if Levels.is_cave(chunk * CHUNK) or _drawn.has(chunk):
		return
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("cells", ImageTexture.create_from_image(_cells_of(chunk)))
	paint.set_shader_parameter("rock", load("res://assets/art/cliffs.png"))
	paint.set_shader_parameter("colours", load("res://assets/art/cliff_colours.png"))
	paint.set_shader_parameter("marks", load("res://assets/art/slopes.png"))
	paint.set_shader_parameter("origin", Vector2(posmod(chunk.x * CHUNK * TILE, REPEAT), posmod(chunk.y * CHUNK * TILE, REPEAT)))
	paint.set_shader_parameter("ramp", Vector2(_heights.ramp_width, _heights.ramp_length))
	paint.set_shader_parameter("wild", _world._chunks.blend.picture)
	paint.set_shader_parameter("ridges", _heights.ridges)
	paint.set_shader_parameter("look", _shown)
	var sheet := Sprite2D.new()
	sheet.texture = _white
	sheet.centered = false
	sheet.scale = Vector2.ONE * CHUNK * TILE
	sheet.position = chunk * CHUNK * TILE
	sheet.material = paint
	add_child(sheet)
	_drawn[chunk] = sheet


func erase_chunk(chunk: Vector2i) -> void:
	if _drawn.has(chunk):
		_drawn[chunk].queue_free()
		_drawn.erase(chunk)


func is_drawn(chunk: Vector2i) -> bool:
	return _drawn.has(chunk)


## The tiles of a chunk and those around it for the shader. Red: level, + 16 near an edge.
## Green: level of what you can stand on, so a face or slope has that of its foot. Blue: 0, or
## for a slope 1 + its way + 4 * tiles from its foot + 16 * tiles from its side (a ridge: _code()). Alpha: rock + 16 * land.
func _cells_of(chunk: Vector2i) -> Image:
	if _heights.is_flat(chunk):
		return _flat_cells()
	var size := CHUNK + 2 * PAD
	var wide := size + 2 * MORE
	var first := chunk * CHUNK - Vector2i.ONE * (PAD + MORE)
	var levels := PackedByteArray()  # read once: asking for each neighbour again is slow
	levels.resize(wide * wide)
	for y in wide:
		for x in wide:
			levels[y * wide + x] = _heights.at(first + Vector2i(x, y))
	var near := PackedByteArray()    # 1 where the shader has more to do than one colour
	near.resize(wide * wide)
	for y in wide - 1:
		for x in wide - 1:
			var here := levels[y * wide + x]
			if here == levels[y * wide + x + 1] and here == levels[(y + 1) * wide + x]:
				continue
			for ny in range(maxi(0, y - MORE), mini(wide, y + MORE + 1)):
				for nx in range(maxi(0, x - MORE), mini(wide, x + MORE + 1)):
					near[ny * wide + nx] = 1
	var codes := _codes_of(first, wide)   # place in `levels` -> how a slope is drawn there
	for from: int in codes:          # stairs, so far
		for ny in range(-1, 2):
			for nx in range(-1, 2):
				near[from + ny * wide + nx] = 1
	if _heights.ridges:
		for y in range(MORE - 1, wide - MORE + 1):
			for x in range(MORE - 1, wide - MORE + 1):
				var slope := _heights.slope_on(first + Vector2i(x, y))
				if slope == null or slope.climb != Vector2i.MAX or codes.has(y * wide + x):
					continue
				codes[y * wide + x] = _code(slope, first + Vector2i(x, y))
				for ny in range(y - 1, y + 2):
					for nx in range(x - 1, x + 2):
						near[ny * wide + nx] = 1
	var data := PackedByteArray()
	data.resize(size * size * 4)
	for y in size:
		for x in size:
			var cell := chunk * CHUNK + Vector2i(x - PAD, y - PAD)
			var from := (y + MORE) * wide + x + MORE
			var i := (y * size + x) * 4
			var level := levels[from]
			data[i] = level
			data[i + 1] = level
			if near[from] == 0:
				if level > 0:
					data[i + 3] = 16 * maxi(0, _land(cell))
				continue
			data[i] = level + 16
			var part: Array = _heights.ramp_part(cell) if not _heights.ridges else Heights.NO_RAMP
			if codes.has(from):
				data[i + 2] = codes[from]
			if part[0] != Vector2i.ZERO:
				data[i + 1] = level - 1
				data[i + 2] = 1 + Heights.DOWNS.find(part[0]) + 4 * int(part[1]) + 16 * int(part[2])
			elif level > levels[from + wide * _heights.face]:
				data[i + 1] = level - 1
			var land := _land(cell)
			data[i + 3] = 16 * (DESERT if land < 0 else land) + rock_of(cell)
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)


## The stairs in this square, `wide` tiles each way: they are cut into the hill like a narrow
## ridge. 128 + their way + 4 * tiles from the top + 20 * tiles from the side.
func _codes_of(first: Vector2i, wide: int) -> Dictionary:
	var out := {}
	var room := Rect2i(first, Vector2i.ONE * wide).grow(-MORE + 1)
	for cell: Vector2i in _heights.climbs:
		if not _heights.climbs[cell] or not room.grow(4).has_point(cell):
			continue
		var way := _heights.edge_way(cell)
		var slope := _heights.slope_on(cell + way)
		var parts := {}
		if way.x != 0 and slope != null and slope.climb == cell:
			for x in slope.cells.size.x:
				for y in slope.cells.size.y:
					var one := slope.cells.position + Vector2i(x, y)
					parts[one] = _code(slope, one) - 1
		elif way == Vector2i.DOWN and _heights.face == 2:
			parts = {cell + Vector2i.UP: 0, cell: 4}
		elif way == Vector2i.UP:
			parts = {cell: 3}
		for one: Vector2i in parts:
			if room.has_point(one):
				out[(one.y - first.y) * wide + one.x - first.x] = 128 + int(parts[one])
	return out


## Paints the chunks around a cell again, after stairs came or went there.
func redraw(cell: Vector2i) -> void:
	for chunk: Vector2i in _drawn:
		if Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK).grow(PAD + 3).has_point(cell):
			_drawn[chunk].material.set_shader_parameter("cells", ImageTexture.create_from_image(_cells_of(chunk)))


## Which part of a ridge: 1 + its way + 4 * tiles from the crest + 20 * tiles from its side.
static func _code(slope: Slope, cell: Vector2i) -> int:
	var at := cell - slope.cells.position
	var far := slope.cells.size - Vector2i.ONE - at
	var along: int = {Vector2i.DOWN: at.y, Vector2i.RIGHT: at.x, Vector2i.LEFT: far.x, Vector2i.UP: far.y}[slope.way]
	return 1 + Heights.DOWNS.find(slope.way) + 4 * along + 20 * (at.x if slope.way.x == 0 else at.y)


## Level 0 everywhere: the only colour it needs is that of a level below you.
func _flat_cells() -> Image:
	return Image.create_empty(CHUNK + 2 * PAD, CHUNK + 2 * PAD, false, Image.FORMAT_RGBA8)
