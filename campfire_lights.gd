class_name CampfireLights
extends RefCounted
## Campfire glow and safe zones, kept in step with the map. Also makes the light textures.

const TEXTURE_SIZE := 128

const CAMPFIRE_ENERGY := 1.15
const PLAYER_ENERGY := 0.5
const DAY_SHARE := 0.2  # how much of a campfire's glow remains in full daylight
const NIGHT_LUMINANCE := 0.32  # DayNight's darkest tint

const LAMP_ENERGY := 0.6   # of a torch: they reach further, and a row of them must not blind you
const TORCH_RADIUS := 56.0
const HELD_TORCH_RADIUS := 80.0

var cells := {}  # Vector2i -> PointLight2D
var torches := {}  # the same for torches, which light and stop slimes appearing, but don't protect
var player_light: PointLight2D
var _time := 0.0

var _world: Node2D
var _texture: Texture2D


func _init(world: Node2D) -> void:
	_world = world
	_texture = _make_texture()


func on_tile_changed(cell: Vector2i, old_type: int, new_type: int) -> void:
	if TileDefs.get_def(new_type).has("lamp"):
		add_torch(cell)
	else:
		remove_torch(cell)
	if new_type == _world.T.CAMPFIRE:
		add(cell)
	elif old_type == _world.T.CAMPFIRE and cells.has(cell):
		(cells[cell] as Node).queue_free()
		cells.erase(cell)


## Something that was there before you came: does it shine?
func on_placed(cell: Vector2i, type: int) -> void:
	if type == _world.T.CAMPFIRE:
		add(cell)
	elif type != WorldData.NOTHING and TileDefs.get_def(type).has("lamp"):
		add_torch(cell)


func add(cell: Vector2i) -> void:
	if cells.has(cell):
		return
	var light := make_light(_world.CAMPFIRE_SAFE_RADIUS, 1.1, Color(1.0, 0.8, 0.5))
	light.position = _world.cell_to_world(cell)
	light.visible = _world.sees(cell)
	_world.add_child(light)
	cells[cell] = light


func remove_torch(cell: Vector2i) -> void:
	if torches.has(cell):
		(torches[cell] as Node).queue_free()
		torches.erase(cell)


func add_torch(cell: Vector2i) -> void:
	_add_lamp(cell, TORCH_RADIUS, Color(1.0, 0.82, 0.55))


## An electric one (power.gd). `bright`: how much of the power it needs it gets.
func add_lamp(cell: Vector2i, radius: float, bright: float) -> void:
	_add_lamp(cell, radius, Color(1.0, 0.95, 0.8))
	torches[cell].set_meta("bright", bright * LAMP_ENERGY)


func _add_lamp(cell: Vector2i, radius: float, tint: Color) -> void:
	if torches.has(cell):
		return
	var light := make_light(radius, 0.9, tint)
	light.position = _world.cell_to_world(cell)
	light.visible = _world.sees(cell)
	_world.add_child(light)
	torches[cell] = light


func show_level() -> void:
	for lamps: Dictionary in [cells, torches]:
		for cell: Vector2i in lamps:
			(lamps[cell] as Node2D).visible = _world.sees(cell)


## 0 in daylight, 1 in the middle of the night.
static func darkness(tint: Color) -> float:
	return clampf((1.0 - tint.get_luminance()) / (1.0 - NIGHT_LUMINANCE), 0.0, 1.0)


## Glows grow as the sun goes down, and campfires flicker gently.
func update(delta: float, tint: Color) -> void:
	_time += delta
	var dark := darkness(tint)
	if player_light:
		_update_player_light(dark)
	for light: PointLight2D in torches.values():
		light.energy = CAMPFIRE_ENERGY * lerpf(DAY_SHARE, 1.0, dark) * float(light.get_meta("bright", 1.0))
	for cell: Vector2i in cells:
		var flicker := 1.0 + 0.05 * sin(_time * 9.0 + cell.x) + 0.03 * sin(_time * 23.0 + cell.y)
		(cells[cell] as PointLight2D).energy = CAMPFIRE_ENERGY * lerpf(DAY_SHARE, 1.0, dark) * flicker
		var size: float = _world.CAMPFIRE_SAFE_RADIUS * burns(cell) / (TEXTURE_SIZE / 2.0)
		(cells[cell] as PointLight2D).texture_scale = move_toward((cells[cell] as PointLight2D).texture_scale, size, delta * 0.2)


## Your own faint glow, or a flickering torch while you hold one (1.9).
func _update_player_light(dark: float) -> void:
	var torch: bool = _world.inventory.held() == "torch" and not _world.player.dead and not _world.player.diving
	var ring: float = _world.survival.worn_best("light")   # a quartz ring or a lamp glows by itself
	var radius: float = HELD_TORCH_RADIUS if torch else maxf(ring, _world.PLAYER_LIGHT_RADIUS)
	player_light.texture_scale = radius / (TEXTURE_SIZE / 2.0)
	player_light.color = Color(1.0, 0.82, 0.55) if torch else (Color(1.0, 0.86, 0.62) if _world.survival.worn_in("miners_lamp") != "" else Color(0.9, 0.86, 1.0)) if ring > 0.0 else Color(1.0, 0.92, 0.8)
	var flicker := 1.0 + 0.05 * sin(_time * 11.0) + 0.03 * sin(_time * 27.0)
	player_light.energy = CAMPFIRE_ENERGY * lerpf(DAY_SHARE, 1.0, dark) * flicker if torch \
		else (PLAYER_ENERGY * 1.8 if ring > 0.0 else PLAYER_ENERGY) * dark


## True if a placed torch lights this point.
func torch_lit(pos: Vector2) -> bool:
	for cell: Vector2i in torches:
		if pos.distance_to(_world.cell_to_world(cell)) <= torches[cell].texture_scale * TEXTURE_SIZE / 2.0 and not _world.apart(Levels.of(cell), _world.cell_to_world(cell)):
			return true
	return false


## How big a campfire burns: rain and wind make it small, unless there is a roof over it.
func burns(cell: Vector2i) -> float:
	return _world.weather.effect(cell, "fire") if _world.weather != null else 1.0


## True if a point is within any campfire's safe radius.
func covers(pos: Vector2) -> bool:
	for cell: Vector2i in cells:
		if pos.distance_to(_world.cell_to_world(cell)) <= _world.CAMPFIRE_SAFE_RADIUS * burns(cell) and not _world.apart(Levels.of(cell), _world.cell_to_world(cell)):
			return true
	return _world.landmarks != null and _world.landmarks.places.has_fire(pos)


func make_light(radius_px: float, energy: float, tint: Color) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _texture
	l.texture_scale = radius_px / (TEXTURE_SIZE / 2.0)
	l.energy = energy
	l.color = tint
	return l


func _make_texture() -> Texture2D:
	var grad := Gradient.new()
	# many stops give a soft edge with no visible ring
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color(0.86, 0.86, 0.86), Color(0.6, 0.6, 0.6),
		Color(0.32, 0.32, 0.32), Color(0.1, 0.1, 0.1), Color.BLACK])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = TEXTURE_SIZE
	gt.height = TEXTURE_SIZE
	return gt
