class_name DungeonKeys
extends PanelContainer
## The keys of the dungeon you are in, below the map: dark until you have them.

const SHEET := "res://assets/art/keys.png"   # 16 px: copper, silver and great key
const MISSING := Color(0.3, 0.28, 0.4, 0.8)

var _world: Node2D
var _icons: Array[TextureRect] = []


func _init(world: Node2D) -> void:
	_world = world
	size_flags_horizontal = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.box("chip", 4, 2))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for i in DungeonPlan.KEYS.size():
		var icon := TextureRect.new()
		icon.texture = picture(i)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		_icons.append(icon)
	visible = false


static func picture(which: int) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = load(SHEET)
	made.region = Rect2(which * 16, 0, 16, 16)
	return made


func _process(_delta: float) -> void:
	var plan: DungeonPlan = _world.dungeons.here()
	visible = plan != null
	if plan == null:
		return
	var keys: Array = _world.dungeons.state(DungeonGenerator.area_of(plan.corner))["keys"]
	for i in _icons.size():
		_icons[i].modulate = Color.WHITE if DungeonPlan.KEYS[i] in keys else MISSING
