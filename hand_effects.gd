class_name HandEffects
extends Node2D
## What your hands do: the tool swing, and cracks and a bar on trees and rocks being broken.

const SWING := 0.22     # seconds
const FORGET := 6.0     # a half-broken block heals after this long

var damage := {}        # cell -> {"hits", "need", "age"}

var _world: Node2D
var _swing_left := 0.0
var _swing_dir := Vector2.DOWN
var _tool := ""
var _icons: Texture2D = load(Hud.ICONS_PATH)


func _init(world: Node2D) -> void:
	_world = world
	z_index = 20


func swing(id: String, way: Vector2i) -> void:
	_tool = id
	_swing_dir = Vector2(way)
	_swing_left = SWING


## Counts a hit. Returns true when the block breaks.
func strike(cell: Vector2i, need: int) -> bool:
	var block: Dictionary = damage.get(cell, {"hits": 0, "need": need, "age": 0.0})
	block["hits"] += 1
	block["need"] = need
	block["age"] = 0.0
	_world.impacts.hit_cell(cell, block["hits"] >= need)
	if block["hits"] >= need:
		clear(cell)
		return true
	damage[cell] = block
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite != null:
		sprite.self_modulate = Color.WHITE.darkened(0.45 * block["hits"] / need)
		var home: float = _world.ground.map_to_local(cell).x
		var shake := sprite.create_tween()
		shake.tween_property(sprite, "position:x", home + 2.0 * signf(_swing_dir.x + 0.1), 0.05)
		shake.tween_property(sprite, "position:x", home, 0.08)
	return false


func clear(cell: Vector2i) -> void:
	damage.erase(cell)
	var sprite: Sprite2D = _world._chunks.objects.get(cell)
	if sprite != null:
		sprite.self_modulate = Color.WHITE


func _process(delta: float) -> void:
	_swing_left = maxf(0.0, _swing_left - delta)
	for cell: Vector2i in damage.keys():
		damage[cell]["age"] += delta
		if damage[cell]["age"] > FORGET:
			clear(cell)
	queue_redraw()


func _draw() -> void:
	for cell: Vector2i in damage:
		var done: float = damage[cell]["hits"] / float(damage[cell]["need"])
		var at: Vector2 = _world.ground.map_to_local(cell)
		# more cracks as it takes more damage
		var cracks := [[0, -6, -3, -2], [-3, -2, -1, 1], [1, -5, 4, -1], [-1, 1, -5, 3], [4, -1, 2, 4], [-1, 1, 1, 6]]
		for i in ceili(done * cracks.size()):
			var c: Array = cracks[i]
			var from := at + Vector2(c[0], c[1])
			var to := at + Vector2(c[2], c[3])
			draw_line(from, to, Color(0.08, 0.05, 0.08, 0.95), 2.5)
			draw_line(from, to, Color(1.0, 0.95, 0.8, 0.95), 1.0)
		var bar := Rect2(at + Vector2(-9, -20), Vector2(18, 4))
		draw_rect(bar, Color(0.07, 0.04, 0.12, 0.9))
		draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(16.0 * (1.0 - done), 2)), Color("ffd23c"))
	if _swing_left <= 0.0:
		return
	var t := 1.0 - _swing_left / SWING
	var angle := _swing_dir.angle() + lerpf(-1.4, 1.2, t)
	var center: Vector2 = _world.player.position + Vector2(0, -4)
	draw_arc(center, 13.0, _swing_dir.angle() - 1.4, angle, 10, Color(1, 1, 1, 0.55), 2.0)
	if _tool != "":
		draw_set_transform(center + Vector2.from_angle(angle) * 11.0, angle + PI / 4.0, Vector2.ONE)
		draw_texture_rect_region(_icons, Rect2(-8, -8, 16, 16), Rect2(ItemDefs.icon_index(_tool) * 16, 0, 16, 16))
		draw_set_transform(Vector2.ZERO)
