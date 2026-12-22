class_name CampfireLights
extends RefCounted
## Campfire glow and safe zones, kept in step with the map. Also makes the light textures.

const TEXTURE_SIZE := 128

var cells := {}  # Vector2i -> PointLight2D

var _world: Node2D
var _texture: Texture2D


func _init(world: Node2D) -> void:
	_world = world
	_texture = _make_texture()


func on_tile_changed(cell: Vector2i, old_type: int, new_type: int) -> void:
	if new_type == _world.T.CAMPFIRE:
		add(cell)
	elif old_type == _world.T.CAMPFIRE and cells.has(cell):
		(cells[cell] as Node).queue_free()
		cells.erase(cell)


func add(cell: Vector2i) -> void:
	if cells.has(cell):
		return
	var light := make_light(_world.CAMPFIRE_SAFE_RADIUS, 1.1, Color(1.0, 0.8, 0.5))
	light.position = _world.ground.map_to_local(cell)
	_world.add_child(light)
	cells[cell] = light


## True if a point is within any campfire's safe radius.
func covers(pos: Vector2) -> bool:
	for cell: Vector2i in cells:
		if pos.distance_to(_world.ground.map_to_local(cell)) <= _world.CAMPFIRE_SAFE_RADIUS:
			return true
	return false


func make_light(radius_px: float, energy: float, tint: Color) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _texture
	l.texture_scale = radius_px / (TEXTURE_SIZE / 2.0)
	l.energy = energy
	l.color = tint
	return l


func _make_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color.WHITE, Color(0.4, 0.4, 0.4), Color.BLACK])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = TEXTURE_SIZE
	gt.height = TEXTURE_SIZE
	return gt
