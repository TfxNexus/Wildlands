class_name StatsScreen
extends CanvasLayer
## Tab: current values, then this run's totals next to the all-time ones. Pauses the game.

const ROWS := [  # label, key in the totals, how to show it
	["Best day", "best_day", ""], ["Time", "seconds", "time"], ["Walked", "distance", "tiles"],
	["Trees", "trees", ""], ["Rocks", "rocks", ""], ["Picked", "plants", ""],
	["Meals", "meals", ""], ["Drinks", "drinks", ""], ["Cooked", "cooked", ""], ["Crafted", "crafted", ""],
	["Chests", "chests", ""], ["At night", "slimes", ""], ["Hunted", "animals", ""], ["Elites", "elites", ""], ["Bosses", "bosses", ""],
	["Runs", "runs", ""], ["Deaths", "deaths", ""], ["Islands", "sailed", ""],
]
const TITLE_COLOR := Color("ffe9a8")
const DIM_COLOR := Color("cfc4e0")

var is_open := false
var enabled := true

var _world: Node2D
var _root := Control.new()
var _now := Label.new()
var _names := Label.new()
var _run := Label.new()
var _all := Label.new()


func _init(world: Node2D) -> void:
	_world = world
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.theme.default_font = Hud.title_font()  # its columns need fixed-width letters
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.1, 0.97)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	center.add_child(columns)
	columns.add_child(_column("NOW", _now))
	columns.add_child(_column(" ", _names))
	columns.add_child(_column("RUN", _run))
	columns.add_child(_column("ALL", _all))
	for label: Label in [_run, _all]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_names.add_theme_color_override("font_color", DIM_COLOR)


func _column(title: String, body: Label) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = title
	head.add_theme_color_override("font_color", TITLE_COLOR)
	if body != _now:
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(head)
	body.add_theme_constant_override("line_spacing", 3)
	box.add_child(body)
	return box


func set_open(value: bool) -> void:
	if value == is_open or (value and not enabled):
		return
	is_open = value
	_root.visible = value
	get_tree().paused = value
	if value:
		_world.craft_menu.set_open(false)
		_world.storage_menu.set_open(false)
		_world.talk_menu.set_open(false)
		_world.settlement_menu.set_open(false)
		_world.boat_menu.set_open(false)
		_world.companion_menu.set_open(false)
		_world.portal_menu.set_open(false)
		_world.journal.set_open(false)
		_world.collection_menu.set_open(false)
		_world.forge_menu.set_open(false)
		_world.minimap.set_full(false)
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("stats"):
		# not on top of the pause menu
		if is_open or not get_tree().paused:
			set_open(not is_open)
	elif is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventory")):
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func refresh() -> void:
	var stats: SurvivalStats = _world.stats
	var lines := PackedStringArray([
		"Health  %d" % ceili(stats.health), "Hunger  %d" % ceili(stats.hunger),
		"Thirst  %d" % ceili(stats.thirst), "Stamina %d" % ceili(stats.stamina),
		"Body    %.1f C" % (37.0 + (stats.warmth - 50.0) * 0.1),
		"Air     %s" % _describe(_world.survival.ambient()),
		"Wearing", " " + (ItemDefs.display_name(GameState.worn) if GameState.worn != "" else "nothing extra"),
		"Attack  %d" % _world.attack_damage(), "Defence %d" % _world.survival.defense(),
		"Near", " " + _nearby(), "Room"])
	for line: String in _world.rooms.lines():
		lines.append(" " + line)
	lines.append("Effects")
	var effects := stats.effects()
	for effect in (effects if not effects.is_empty() else (["none"] as Array[String])):
		lines.append(" " + effect)
	lines.append_array(["", "Tab to close"])
	_now.text = "\n".join(lines)
	var names := PackedStringArray()
	var run := PackedStringArray()
	var all := PackedStringArray()
	for row in ROWS:
		names.append(row[0])
		var mine: float = GameState.totals.get(row[1], 0.0)
		if row[1] == "best_day":
			mine = _world.clock.day
		run.append(_format(mine, row[2]))
		all.append(_format(float(Totals.all().get(row[1], 0.0)), row[2]))
	_names.text = "\n".join(names)
	_run.text = "\n".join(run)
	_all.text = "\n".join(all)


func _nearby() -> String:
	var found := PackedStringArray()
	if _world.survival.near_fire():
		found.append("fire")
	if _world.survival.is_sheltered():
		found.append("shelter")
	return ", ".join(found) if not found.is_empty() else "nothing"


static func _describe(temp: float) -> String:
	if temp < Balance.num("temperature", "freezing_below"):
		return "bitter"
	if temp < Balance.num("temperature", "cold_below"):
		return "cold"
	if temp > Balance.num("temperature", "overheating_above"):
		return "searing"
	if temp > Balance.num("temperature", "hot_above"):
		return "hot"
	return "mild"


static func _format(value: float, kind: String) -> String:
	var n := int(value)
	if kind == "time":
		return "%d:%02d" % [floori(n / 60.0), n % 60]
	return str(n)
