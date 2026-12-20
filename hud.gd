class_name Hud
extends CanvasLayer
## Minimal on-screen display. Built entirely in code.

var _label := Label.new()
var _inventory: Inventory


func _ready() -> void:
	_label.position = Vector2(4, 4)
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
	_refresh()


func setup(inventory: Inventory) -> void:
	_inventory = inventory
	_inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var lines: Array[String] = ["[E] Chop / Mine"]
	if _inventory != null:
		var items := _inventory.all()
		var keys := items.keys()
		keys.sort()
		for id in keys:
			lines.append("%s: %d" % [String(id).capitalize(), items[id]])
	_label.text = "\n".join(lines)