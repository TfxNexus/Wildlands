class_name Caves
extends RefCounted
## Going down and up (roadmap 1.4, D-099). From the caves a shaft leads on to the Deeps (D-116),
## and from there to the Core (D-165).
## Every way down (landmarks.gd, a hole you dug, the
## steps in a hillside cave) leads to a ladder right below it, and the ladder leads back. They
## only exist on the endless map. Where a hole is open to the sky, daylight falls in.

const SHAFT := "MINE_SHAFT"   # the one you build
const FORGE := "CORE_FORGE"
const HEART := "machine_heart"
const REGION_SECONDS := 4.0
const SINK_SECONDS := 0.5
const SINK_ZOOM := 1.35      # how much what you leave grows as you go down past it
const SHAFT_RADIUS := 62.0   # px that the daylight reaches

var _world: Node2D
const LIGHT_SPEED := 0.08   # how fast the light takes the colour of the next region, per second

var _lit_level := 0
var _guards: PlaceGuards
var under := false  # the player is underground
var _place := ""    # the underground place you are in
var _told_water := false  # the drinking hint has been shown
var _told_deep := 0    # the lowest level you have been told about
var _region := ""         # the kind of cave you are in
var _region_for := 0.0    # seconds
var _named := {}
var _shafts := {}         # ladder -> [the ray, its light]


func _init(world: Node2D) -> void:
	_world = world
	_guards = PlaceGuards.new(world)
	world.tile_changed.connect(func(cell: Vector2i, was: int, now: int) -> void:
		if was == TileDefs.id_of(SHAFT) and now != was:
			world.digging.close_below(cell))


## Why a mine shaft can't be built on this cell, or "".
func shaft_problem(cell: Vector2i) -> String:
	if not Levels.is_cave(cell):
		return "Only in the caves: it leads down to the Deeps"
	if Levels.is_core(cell):
		return "The rock is too hard here"
	var below := Levels.on(cell, Levels.of(cell) - 1)
	_world.map.ensure(below)
	var type: int = _world.get_tile(below)
	return "Something is in the way below" if TileDefs.get_def(type).get("built", false) or type == _world.T.CAVE_CHEST else ""


## Call every frame: darkness and slimes follow whether the player is underground.
func update() -> void:
	var now: bool = _world.level < 0
	_world.spawner.underground = now
	if _world.level < mini(_told_deep, Levels.CAVES) and _world.level != Levels.DUNGEONS:
		_told_deep = _world.level
		_world.hud.toast("The Deeps. Better ore, and stronger creatures" if _told_deep == Levels.DEEPS else "The Core. It is as hot as an oven: wear what keeps you cool", 4.0)
	if now != _world.clock.underground or now:
		var at: Vector2i = _world.world_to_cell(_world.player.position)
		var regions: CaveRegions = _world.regions_of(at)
		var jump: bool = _world.level != _lit_level   # through a shaft: at once
		_lit_level = _world.level
		_world.clock.set_underground(now, regions.light(at) if regions != null else DayNight.CAVE_COLOR, 1.0 if jump else LIGHT_SPEED * _world.get_process_delta_time())
	if now != under:
		under = now
		_world.audio.play_music("night" if under or _world.clock.is_night() else "day")
	_show_daylight()
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if under and not _told_water and _world.DIRS4.any(func(d: Vector2i) -> bool:
			return _world.get_tile(here + d) == _world.T.WATER):
		_told_water = true
		_world.hud.toast("Fresh water. Point at it and right click to drink", 4.0)
	_tell_region(here)
	if under:
		_guards.update(_world.get_process_delta_time())
	var found := place_at(_world.world_to_cell(_world.player.position))
	var kind: String = "" if found.is_empty() else found[0]
	if kind != _place:
		_place = kind
		if kind != "":
			_world.hud.toast("You found %s" % CaveGenerator.PLACE_NAMES.get(kind, CavePlaces.def_of(kind).get("name", "")), 3.0)


## The place underground that covers a cell, as [kind, letter], or [].
func place_at(cell: Vector2i) -> Array:
	var place := CaveGenerator.place_at(GameState.world_seed, cell) if not Levels.is_core(cell) else []
	if Levels.is_deep(cell) and not place.is_empty() and place[0] == "mine":
		place = []   # there are no mines in the Deeps
	if not place.is_empty() or _world.map == null or not Levels.is_cave(cell):
		return place
	return _world.map.generator.places_of(cell).at(cell)


## The kind of the place that covers a cell, and the cell in its middle, or [].
func whole_place_at(cell: Vector2i) -> Array:
	var place := place_at(cell)
	if place.is_empty():
		return []
	if CaveGenerator.PLACES.has(place[0]):
		var rows: Array = CaveGenerator.PLACES[place[0]]
		var region := Vector2i((Vector2(cell) / CaveGenerator.REGION).floor())
		return [place[0], CaveGenerator.corner_in(GameState.world_seed, region) + Vector2i(String(rows[0]).length(), rows.size()) / 2]
	var whole: Dictionary = _world.map.generator.places_of(cell).in_area(CavePlaces.area_of(cell))
	return [place[0], whole["at"] + CavePlaces.size_of(whole["def"]) / 2]


## The drop table of a chest underground.
func _loot_of(cell: Vector2i) -> String:
	if Levels.is_dungeon(cell):
		return _world.dungeons.loot_of(cell)
	var place := place_at(cell)
	if place.is_empty():
		return "mine_chest"
	return CavePlaces.def_of(place[0]).get("chest", "grotto_chest" if place[0] == "grotto" else "mine_chest")


## Names the kind of cave when you have been in it for a moment, once for each until you go up.
func _tell_region(here: Vector2i) -> void:
	var regions: CaveRegions = _world.regions_of(here)
	if regions == null:
		_region_for = 0.0
		if _world.level >= 0:
			_named.clear()
		return
	var region := regions.names()[regions.at(here)]
	_region_for = _region_for + _world.get_process_delta_time() if region == _region else 0.0
	_region = region
	if _region_for > REGION_SECONDS and not _named.has(region):
		_named[region] = true
		_world.hud.toast(region, 2.5)


## Climbs down below a cell of the surface or the caves. The first visit digs out a landing with a ladder.
func enter(mouth: Vector2i, words: String = "") -> void:
	if _world.map == null:
		_world.hud.toast("The cave has collapsed. New worlds have open ones", 2.0)
		return
	var ladder := Levels.on(mouth, Levels.layer(mouth) - 1)
	if words == "":
		words = ["Down into the dark", "Down into the Deeps", "Down into the Core"][-Levels.of(ladder) - 1]
	if _world.get_tile(ladder) != _world.T.CAVE_EXIT:
		dig_landing(ladder, _world.T.CAVE_EXIT)
	arrive(ladder + Vector2i.DOWN)
	GameState.count("caves")
	_world.hud.toast(words + ". Right click the ladder to leave", 3.0)


## Room around the foot of a ladder or lift, and the thing itself.
func dig_landing(foot: Vector2i, type: int) -> void:
	for x in range(-2, 3):
		for y in range(-1, 3):
			# only clear rock, so nothing you built or could still mine is lost
			var cell := foot + Vector2i(x, y)
			_world.map.ensure(cell)
			var landing: bool = Vector2i(x, y) == Vector2i.DOWN and not TileDefs.get_def(_world.get_tile(cell)).get("built", false)
			if landing or _world.get_tile(cell) in [_world.T.CAVE_WALL, _world.T.WATER, TileDefs.id_of("CHASM"), TileDefs.id_of(Cracks.TILE)]:
				_world.set_tile(cell, _world.T.CAVE_FLOOR)
	_world.set_tile(foot, type)


## Down a chasm: you land a level below, and it hurts.
func fall(cell: Vector2i) -> void:
	arrive(Levels.on(cell, Levels.of(cell) - 1))
	_world.effects.puff(_world.world_to_cell(_world.player.position))
	_world.stats.damage(Balance.num("chasm", "damage"), "chasm")
	if not _world.is_over():
		_world.hud.toast("You fell into the %s. Look for a ladder up" % ("Core" if _world.level == Levels.CORE else "Deeps"), 3.0)


## Climbs the ladder on this cell. Returns true if there was one.
func interact(cell: Vector2i) -> bool:
	if _world.dungeons.interact(cell):
		return true
	if _world.get_tile(cell) in [_world.T.DUG_HOLE, _world.T.CAVE_STAIRS, TileDefs.id_of("DEEP_SHAFT"), TileDefs.id_of("CORE_SHAFT"), TileDefs.id_of(SHAFT)]:
		enter(cell)
		return true
	if _world.get_tile(cell) == TileDefs.id_of(FORGE):
		_wake(cell)
		return true
	if _world.get_tile(cell) == _world.T.CAVE_CHEST:
		_world.set_tile(cell, _world.T.CAVE_CHEST_OPEN)
		_world.audio.play("craft")
		_world._gathering.give(DropTables.roll(_loot_of(cell)), _world.cell_to_world(cell + Vector2i.DOWN))
		return true
	if _world.get_tile(cell) != _world.T.CAVE_EXIT:
		return false
	arrive(_above(cell) + Vector2i.DOWN)
	return true


## The forge of the people before burns again once a machine heart is in it (D-165).
func _wake(cell: Vector2i) -> void:
	if not Crafting.costless and not _world.inventory.remove(HEART, 1):
		_world.hud.toast("A great forge, gone cold. Something round belongs in the middle: a machine heart", 4.0)
		return
	_world.set_tile(cell, TileDefs.id_of(FORGE + "_LIT"))
	_world.audio.play("craft")
	_world.effects.puff(cell + Vector2i.DOWN)
	_world.hud.toast("The forge wakes up. It is hot enough for the metals of the Core", 4.0)


## Water on magma: it turns into black glass, and you can walk there.
func cool(cell: Vector2i) -> void:
	if not _world.inventory.remove("water", 1):
		_world.hud.toast("No water left to cool it")
		return
	_world.set_tile(cell, _world.T.CAVE_FLOOR)
	_world.audio.play("splash")
	_world.effects.puff(cell)
	_world._gathering.give([{"item": "obsidian", "min": 1, "max": 1}], _world.cell_to_world(cell))


## Where a ladder comes out: on the level above in the Deeps and the Core, in the hillside cave above it, or under the open sky.
func _above(ladder: Vector2i) -> Vector2i:
	if Levels.is_deep(ladder):
		return Levels.on(ladder, Levels.of(ladder) + 1)
	for level in range(1, Heights.TOP + 1):
		if _world.landmarks.hollow.has(Levels.on(ladder, level)):
			return Levels.on(ladder, level)
	return Levels.flat(ladder)


## A ray of daylight on every ladder in view that has the open sky above it.
func _show_daylight() -> void:
	var wanted := {}
	if under:
		for cell: Vector2i in _world._chunks.objects:
			if Levels.of(cell) == Levels.CAVES and _world.get_tile(cell) == _world.T.CAVE_EXIT:
				var top := Levels.flat(cell)
				if _world.landmarks.is_open_to_sky(top) or _world.get_tile(top) == _world.T.DUG_HOLE:
					wanted[cell] = true
			elif Levels.is_cave(cell) and _world.storeys.is_way_down(cell):
				wanted[cell] = true
	for cell: Vector2i in _shafts.keys():
		if not wanted.has(cell):
			for part: Node in _shafts[cell]:
				part.queue_free()
			_shafts.erase(cell)
	var sky: Color = _world.clock.sky()
	var bright := 1.0 - CampfireLights.darkness(sky)
	for cell: Vector2i in wanted:
		if not _shafts.has(cell):
			_shafts[cell] = _make_shaft(cell)
		if _world.storeys.is_way_down(cell):   # light from the house
			_shafts[cell][0].hide()
			_shafts[cell][1].energy = 0.7
			_shafts[cell][1].color = Color(1.0, 0.86, 0.64)
			continue
		_shafts[cell][0].modulate = Color(sky, 0.12 + 0.45 * bright)
		_shafts[cell][1].energy = 0.15 + 0.5 * bright
		_shafts[cell][1].color = sky.lerp(Color(1.0, 0.94, 0.8), 0.4)


func _make_shaft(cell: Vector2i) -> Array:
	var ray := Sprite2D.new()
	ray.texture = load("res://assets/art/daylight.png")
	var paint := CanvasItemMaterial.new()
	paint.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	paint.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ray.material = paint
	ray.position = _world.cell_to_world(cell)   # behind whoever stands in front of the ladder
	ray.offset = Vector2(0, -26)
	_world.add_child(ray)
	var light: PointLight2D = _world.lights.make_light(SHAFT_RADIUS, 1.0, Color.WHITE)
	light.position = _world.cell_to_world(cell) + Vector2(0, 10)
	_world.add_child(light)
	return [ray, light]


## The camera sinks: what you leave fades while it grows and slides up past you, and what is
## below shows through. On the way up it is the other way round.
func _sink(before: Image, down: bool) -> void:
	if before == null or before.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.layer = 0   # over the world, under the hearts and the map
	var left := TextureRect.new()
	left.texture = ImageTexture.create_from_image(before)
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(left)
	_world.add_child(layer)
	left.pivot_offset = _world.get_viewport().get_visible_rect().size / 2.0
	for i in 2:   # drawing the new place takes a moment, which is not part of the move
		await _world.get_tree().process_frame
		if not is_instance_valid(layer):
			return
	var tween := layer.create_tween().set_parallel()
	tween.tween_property(left, "scale", Vector2.ONE * (SINK_ZOOM if down else 1.0 / SINK_ZOOM), SINK_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(left, "modulate:a", 0.0, SINK_SECONDS)
	tween.chain().tween_callback(layer.queue_free)


## What the world looks like right now, without the hearts and the map.
func _view() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var hidden: Array[CanvasLayer] = []
	for layer: Node in _world.get_children():
		if layer is CanvasLayer and (layer as CanvasLayer).visible:
			hidden.append(layer)
			(layer as CanvasLayer).hide()
	RenderingServer.force_draw(false)
	var image: Image = _world.get_viewport().get_texture().get_image()
	for layer in hidden:
		layer.show()
	return image


## Creative mode: straight down from here, or a level back up.
func toggle() -> void:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	if Levels.is_dungeon(here):
		_world.dungeons.leave()
	elif Levels.is_cave(here):
		arrive(Levels.on(here, Levels.of(here) + 1))
	else:
		enter(here)


## Down or up the stairs of a cellar: you are on them already.
func walk(level: int) -> void:
	var before := _view()
	var down: bool = level < _world.level
	_world.level = level
	_sink(before, down)
	_world.map.update(_world.world_to_cell(_world.player.position))
	_world.refresh_view()
	update()


## You leave one level and come out on another, at the nearest open spot.
func arrive(cell: Vector2i) -> void:
	var before := _view()
	var was: int = _world.level
	_world.creative.teleport(cell)  # the nearest open spot
	_sink(before, _world.level < was)
	_world.map.update(_world.world_to_cell(_world.player.position))
	_world.refresh_view()
	for child in _world.player.get_children():
		if child is Camera2D:
			(child as Camera2D).reset_smoothing()
	update()
