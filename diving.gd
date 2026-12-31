class_name Diving
extends Node2D
## Under water (3.1, D-147): down from the raft or the shore to the bottom of the sea, with air for
## a while. You stay on the cells of the surface, so what you swim over is what seabed.gd shows
## from above, and the caves (level -1) lie deeper still. `GameState.diving` says it all; you are
## `boating` as well, because nothing that needs dry land works down here.

const FLOOR_PATH := "res://assets/art/sea_floor.png"
const FLOOR_Z := 11              # over everything on land, birds and roofs too: they are up there
const BED_Z := 12
const PLAYER_Z := 13
const MURK_Z := 14
const VIEW := Rect2(-620, -420, 1240, 840)   # px: more than the widest view
const MARGIN := 6                # tiles of the map around it
const STEP := 4                  # tiles: so far you swim before the map moves along
const ROOM := 2                  # tiles from land: a pond needs water this deep
const BOAT_NEAR := 44.0          # px: this close to your boat you can climb into it
const LINE_LONG := 480.0         # px: the line that leads back to it
const RAFT_BEHIND := 30.0        # px: the raft floats after you
const LIGHT: Array[float] = [0.12, 0.55, 1.0]   # by Seabed.clearness()
const LINE := Color(0.05, 0.16, 0.28, 0.45)

const HEAD := """shader_type canvas_item;
uniform sampler2D map : filter_linear;     // one pixel per tile: red water, green light
uniform vec2 from;
uniform vec2 area = vec2(1.0);
uniform vec2 eye;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
"""
const FLOOR := HEAD + """
uniform sampler2D ground : filter_nearest, repeat_enable;

void fragment() {
	vec2 at = floor(world) + 0.5;
	vec4 here = texture(map, (at + vec2(sin(at.y * 0.21), sin(at.x * 0.17)) * 3.0 - from) / area);
	vec2 spot = fract(at / 128.0) * vec2(0.5, 1.0);
	float grain = fract(sin(dot(mod(floor(at * 0.5), 512.0), vec2(12.9898, 78.233))) * 4375.85);
	float light = smoothstep(0.2, 0.6, here.g + (grain - 0.5) * 0.12);
	vec3 color = mix(texture(ground, spot + vec2(0.5, 0.0)).rgb, texture(ground, spot).rgb, floor(light * 5.0 + 0.5) / 5.0);
	vec2 bend = at * 0.085 + vec2(sin(at.y * 0.06 + TIME * 0.6), cos(at.x * 0.05 - TIME * 0.5)) * 1.1;
	float net = abs(sin(bend.x + TIME * 0.25) + sin(bend.y * 1.3 - TIME * 0.2) + sin((bend.x + bend.y) * 0.8));
	color += vec3(0.07, 0.09, 0.08) * step(net, 0.15) * here.g;     // light that dances on the bottom
	COLOR = vec4(color, 1.0);
}
"""
const MURK := HEAD + """
uniform float glow = 0.0;     // px you see further, with something that gives light
uniform float flash = 0.0;    // the moment you go under

void fragment() {
	vec2 at = floor(world) + 0.5;
	vec2 sway = vec2(sin(at.y * 0.11 + TIME * 0.9), cos(at.x * 0.09 + TIME * 0.7)) * 1.6;
	vec4 here = texture(map, (at + sway - from) / area);
	float near = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = float(i) * 0.7854;
		near += texture(map, (at + sway + vec2(cos(turn), sin(turn)) * 22.0 - from) / area).r / 8.0;
	}
	float sight = mix(125.0, 250.0, here.g) + glow;
	float dark = smoothstep(sight * 0.5, sight * 1.3, distance(at, eye));
	dark = floor(dark * 12.0 + 0.5) / 12.0;
	vec3 color = mix(vec3(0.03, 0.10, 0.20), vec3(0.12, 0.38, 0.52), here.g);
	float cover = mix(0.12, 0.96, dark);
	if (here.r < 0.5) {       // land: from below you see only where the water ends
		float shine = floor(smoothstep(0.02, 0.55, near) * 6.0) / 6.0;
		float line = step(0.93, sin(at.y * 0.5 + 2.5 * sin(at.x * 0.07 + TIME * 0.8) + TIME)) * shine;
		vec3 top = mix(vec3(0.09, 0.27, 0.38), vec3(0.50, 0.80, 0.84), shine) + line * 0.14;
		color = mix(top, color, dark * 0.7);
		cover = 1.0;
	}
	COLOR = vec4(mix(color, vec3(0.62, 0.86, 0.92), flash), max(cover, flash));
}
"""


## What is above your head: the raft, seen from below, and the air you breathe out.
class Above extends Node2D:
	const LIFE := 1.9
	var raft := Vector2.INF
	var boat := {}               # yours, when it is near
	var mouth := Vector2.ZERO
	var turn := 0.0
	var _hull: Texture2D = load("res://assets/art/raft.png")
	var _bubbles: Array[Array] = []   # [where, age, size]
	var _wait := 0.0

	func breathe_out(many: int, wide: float) -> void:
		for i in many:
			_bubbles.append([mouth + Vector2(randf_range(-wide, wide), randf_range(-wide, wide)), randf() * -0.25, randi_range(1, 2)])

	func advance(delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(1.1, 1.9)
			breathe_out(randi_range(2, 3), 2.0)
		for one in _bubbles:
			one[1] += delta
		_bubbles = _bubbles.filter(func(one: Array) -> bool: return one[1] < LIFE)
		queue_redraw()

	func clear() -> void:
		_bubbles.clear()
		raft = Vector2.INF
		boat = {}

	func _draw() -> void:
		if not boat.is_empty():
			draw_line(boat["at"], mouth, LINE, 1.0)
			draw_set_transform(boat["at"], turn * 0.4)
			Boats.draw_shadow(self, boat, Color(0.02, 0.10, 0.20, 0.42))
			draw_set_transform(Vector2.ZERO)
		if raft != Vector2.INF:
			draw_line(raft, mouth, LINE, 1.0)
			draw_set_transform(raft.round(), turn)
			draw_texture_rect_region(_hull, Rect2(-20, -20, 40, 40), Rect2(0, 0, 32, 32), Color(0.02, 0.10, 0.20, 0.34))
			draw_set_transform(Vector2.ZERO)
		for one in _bubbles:
			var age: float = one[1]
			if age < 0.0:
				continue
			var at: Vector2 = (one[0] + Vector2(sin(age * 7.0 + one[0].x) * 1.6, -age * 17.0)).round()
			var size: float = one[2] + (1.0 if age > LIFE * 0.5 else 0.0)
			var fade := 1.0 - age / LIFE
			draw_circle(at, size, Color(0.60, 0.84, 0.94, 0.4 * fade))
			draw_arc(at, size, 0.0, TAU, 10, Color(0.88, 0.97, 1.0, 0.9 * fade), 1.0)


var _world: Node2D
var _floor := Node2D.new()
var _murk := Node2D.new()
var _above := Above.new()
var _map := ImageTexture.new()
var _lit := {}                  # cell -> its pixel on the map
var _corner := Vector2i.MAX     # the cell in the corner of the map
var _size := Vector2i.ZERO
var _warned := false
var _raft_at := Vector2.ZERO


func _init(world: Node2D) -> void:
	_world = world
	for one: Array in [[_floor, FLOOR, FLOOR_Z], [_murk, MURK, MURK_Z]]:
		var paint := ShaderMaterial.new()
		paint.shader = Shader.new()
		paint.shader.code = one[1]
		one[0].material = paint
		one[0].z_index = one[2]
		one[0].draw.connect((one[0] as Node2D).draw_rect.bind(VIEW, Color.WHITE))
		add_child(one[0])
	(_floor.material as ShaderMaterial).set_shader_parameter("ground", load(FLOOR_PATH))
	_above.z_index = MURK_Z + 1
	add_child(_above)
	visible = false


func _ready() -> void:
	_world.tile_changed.connect(func(_cell: Vector2i, _old: int, _type: int) -> void: _forget())
	if GameState.diving:   # from a save
		_go_under()


static func is_down() -> bool:
	return GameState.diving


# --- Going down and coming up -------------------------------------------------------------------

## The key: down, or up again.
func toggle() -> void:
	if _world.is_over() or _world.player.locked:
		return
	if is_down():
		come_up()
	else:
		dive()


## Water you can be under, at the height of the sea.
func can_swim(cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and _world.get_tile(cell) == _world.T.WATER and _world.heights.at(cell) == 0 and not _world.heights.is_cliff(cell)


## Land you can walk onto from the water.
func can_land(cell: Vector2i) -> bool:
	return Levels.of(cell) == 0 and _world.get_tile(cell) != _world.T.WATER and _world.is_open(cell) and _world.heights.at(cell) == 0


## Any water of the sea will do. A pond needs a deep spot close by.
func is_deep_enough(cell: Vector2i) -> bool:
	return _world.seabed.is_sea(cell) or BuildTools.filled(Rect2i(-ROOM, -ROOM, ROOM * 2 + 1, ROOM * 2 + 1)).any(
		func(step: Vector2i) -> bool: return can_swim(cell + step) and _world.water_depth(cell + step) > ROOM)


func dive() -> bool:
	var player: Player = _world.player
	if _world.map == null:
		_world.hud.toast("The sea around this island is too rough to dive")
		return false
	if player.carried != null or player.noclip:
		return false
	var cell: Vector2i = _world.world_to_cell(player.position) if player.boating else _world.target_cell()
	if not can_swim(cell):
		_world.hud.toast("Face the water to dive")
		return false
	if not is_deep_enough(cell):
		_world.hud.toast("Too shallow to dive here")
		return false
	if not player.boating:
		player.stand_up()
		player.position = _world.cell_to_world(cell)
	_go_under()
	_world.audio.play("splash")
	GameState.count("dives")
	_flash()
	_above.breathe_out(9, 7.0)
	_world.hud.toast("%s to come up. Watch your air" % Keybinds.name_of("dive"), 3.0)
	return true


func _go_under() -> void:
	_world.fishing.cancel()
	_world.boats.leave()   # it waits up there
	GameState.diving = true
	GameState.boating = true
	_world.player.set_diving(true)
	_raft_at = _world.player.position + Vector2(0, -RAFT_BEHIND)
	_warned = false
	_forget()
	_show(true)
	update(0.0)


func has_raft() -> bool:
	return GameState.creative or _world.inventory.count("raft") > 0


## Onto the raft, which floats over you, or onto land beside you.
func come_up() -> bool:
	var boat: Dictionary = _world.boats.near(_world.player.position, BOAT_NEAR)
	if not boat.is_empty():
		_leave()
		_world.boats.board(boat)
		return true
	if has_raft():
		_leave()
		return true
	var at: Vector2i = _world.world_to_cell(_world.player.position)
	for step: Vector2i in [_world.player.facing] + _world.DIRS4 + [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if can_land(at + step):
			_go_ashore(at + step)
			return true
	_world.hud.toast("Nothing to climb on up there. Swim to %s" % ("your boat" if not _world.boats.near(_world.player.position, LINE_LONG).is_empty() else "land"), 2.0)
	return false


func _go_ashore(cell: Vector2i) -> void:
	_leave()
	GameState.boating = false
	_world.player.set_boating(false)
	_world.player.position = _world.cell_to_world(cell)


## Out of the water. Also when something else moved you: a bed, creative mode.
func _leave() -> void:
	GameState.diving = false
	_world.player.set_boating(_world.player.boating)
	_show(false)
	_above.clear()
	_world.audio.play("splash")
	_world.seabed.splash(_world.player.position)


## Lifted out of the water by creative mode.
func surface() -> void:
	_leave()


## Hides the land and shows the bottom, or the other way round.
func _show(on: bool) -> void:
	visible = on
	_world.seabed.go_under(on, BED_Z)
	_world.marker.z_index = MURK_Z + 2 if on else 10
	_world.player.z_index = PLAYER_Z if on else 5 if _world.player.noclip else 0
	for one: Node2D in _world.water_life.all() if _world.water_life != null else []:
		one.z_index = BED_Z if on else -1


func _flash() -> void:
	create_tween().tween_method(func(much: float) -> void: (_murk.material as ShaderMaterial).set_shader_parameter("flash", much), 1.0, 0.0, 0.7)


# --- Every frame ----------------------------------------------------------------------------------

func update(delta: float) -> void:
	var stats: SurvivalStats = _world.stats
	stats.max_air = Balance.num("diving", "air") + _world.survival.worn_value("air")
	var player: Player = _world.player
	if is_down() and (not player.boating or _world.level != 0):
		_leave()   # taken away from here
		GameState.boating = player.boating
	var at: Vector2i = _world.world_to_cell(player.position)
	if is_down() and not player.noclip and can_land(at):
		_go_ashore(at)
	stats.breathe(delta, is_down() and not _over_spring(player.position))
	if not is_down():
		return
	player.swim_scale = Balance.num("diving", "speed") * (1.0 + _world.survival.worn_value("swim"))
	player.z_index = PLAYER_Z
	for one: Node2D in _world.water_life.all():
		one.z_index = BED_Z
	_warn(stats)
	_follow(delta)


## Bubbles that come out of the ground are air to breathe.
func _over_spring(at: Vector2) -> bool:
	var cell: Vector2i = _world.world_to_cell(at)
	return BuildTools.filled(Rect2i(-1, -1, 3, 3)).any(func(step: Vector2i) -> bool:
		return _world.seabed.here(cell + step) == "vent" and at.distance_to(_world.cell_to_world(cell + step)) < Balance.num("diving", "spring"))


func _warn(stats: SurvivalStats) -> void:
	var low := stats.air < stats.max_air * Balance.num("diving", "low")
	if low and not _warned:
		_world.hud.toast("Almost out of air! %s to come up" % Keybinds.name_of("dive"), 3.0)
	_warned = low


func _follow(delta: float) -> void:
	var player: Player = _world.player
	var middle: Vector2 = _world.player.camera.get_screen_center_position().round() if _world.player.is_inside_tree() else player.position
	_floor.position = middle
	_murk.position = middle
	_draw_map(_world.world_to_cell(middle))
	for one: Node2D in [_floor, _murk]:
		(one.material as ShaderMaterial).set_shader_parameter("eye", player.position + Player.CHEST)
	(_murk.material as ShaderMaterial).set_shader_parameter("glow", _world.survival.worn_value("light"))
	var gap := player.position - _raft_at
	if gap.length() > RAFT_BEHIND:
		_raft_at = _raft_at.lerp(player.position - gap.normalized() * RAFT_BEHIND, 1.0 - exp(-3.0 * delta))
	var boat: Dictionary = _world.boats.near(player.position, LINE_LONG)
	_above.raft = Vector2.INF if not has_raft() or not boat.is_empty() else _raft_at + Vector2(0, -6)
	_above.boat = boat
	_above.turn = sin(Time.get_ticks_msec() / 900.0) * 0.06
	_above.mouth = player.position + Vector2(player._swim_way.x * 10.0, -15.0 if player._swim_way.x == 0 else -7.0)
	_above.advance(delta)


func _forget() -> void:
	_lit.clear()
	_corner = Vector2i.MAX


## One pixel for each tile: where there is water, and how much light reaches the bottom.
func _draw_map(middle: Vector2i) -> void:
	var half := Vector2i((ViewZoom.half_view() / 16.0).ceil()) + Vector2i.ONE * MARGIN
	var corner := Vector2i((Vector2(middle - half) / STEP).floor()) * STEP
	var size := half * 2 + Vector2i.ONE * STEP
	if corner == _corner and size == _size:
		return
	_corner = corner
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var lit := {}
	for x in size.x:
		for y in size.y:
			var cell := corner + Vector2i(x, y)
			lit[cell] = _lit[cell] if _lit.has(cell) else _pixel(cell)
			image.set_pixel(x, y, lit[cell])
	_lit = lit
	if size == _size:
		_map.update(image)
	else:
		_map.set_image(image)
	_size = size
	for one: Node2D in [_floor, _murk]:
		var paint := one.material as ShaderMaterial
		paint.set_shader_parameter("map", _map)
		paint.set_shader_parameter("from", Vector2(corner) * 16.0)
		paint.set_shader_parameter("area", Vector2(size) * 16.0)


func _pixel(cell: Vector2i) -> Color:
	var wet: bool = _world.seabed._is_water(cell)
	if not wet:
		return Color(0.0, LIGHT[2], 0.0)
	return Color(1.0, LIGHT[_world.seabed.clearness(cell)] if _world.map.is_loaded(WorldMap.chunk_of(cell)) else LIGHT[0], 0.0)


# --- What you do down there -------------------------------------------------------------------------

## Right click or F: takes what lies there, or walks out onto land. Nothing else works.
func reach(cell: Vector2i) -> void:
	if _world.boats.open_sunk(cell) or _world.seabed.use(cell):
		return
	if can_land(cell):
		_go_ashore(cell)
	elif _world.seabed.here(cell) == "vent":
		_world.hud.toast("Swim into the bubbles to breathe", 1.5)
