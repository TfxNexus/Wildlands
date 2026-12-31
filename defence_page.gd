class_name DefencePage
extends VBoxContainer
## How safe a settlement is (3.0, D-142): whether raiders are coming, how strong they are next to
## what defends the place, and what that is made of. On the page of a settlement
## (settlement_menu.gd). The rules are in raids.gd and defence.gd.

const WIDE := 290
const TITLE_COLOR := Color("ffe9a8")
const HINT_COLOR := Color("cfc4e0")
const GOOD := Color("9fe08a")
const BAD := Color("ff9a86")
const BAR := 9.0

var town := Settlement.NONE

var _world: Node2D
var _news := CraftMenu.text(TITLE_COLOR)
var _bars := Control.new()
var _verdict := CraftMenu.text(HINT_COLOR)
var _rows: Array[Array] = []    # [how many, note, points] of each part
var _choices: Array[Button] = []
var _last := CraftMenu.text(HINT_COLOR)
var _ours := 0
var _theirs := 0


func _init(world: Node2D) -> void:
	_world = world
	add_theme_constant_override("separation", 3)
	for label: Label in [_news, _verdict, _last]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WIDE
	add_child(_news)
	_bars.custom_minimum_size = Vector2(WIDE, BAR * 2.0 + 5.0)
	_bars.draw.connect(_draw_bars)
	add_child(_bars)
	add_child(_verdict)
	for i in 4:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		add_child(line)
		var icon := TextureRect.new()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size = Vector2(18, 18)
		line.add_child(icon)
		var what := CraftMenu.text(Color.WHITE)
		what.custom_minimum_size.x = 92
		line.add_child(what)
		var note := CraftMenu.text(HINT_COLOR)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(note)
		var points := CraftMenu.text(GOOD)
		line.add_child(points)
		_rows.append([icon, what, note, points])
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 2)
	add_child(line)
	var title := CraftMenu.text(HINT_COLOR)
	title.text = "Raids"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	for i in GameSettings.RAIDS.size():
		var made := Button.new()
		made.text = GameSettings.RAIDS[i]
		made.toggle_mode = true
		made.focus_mode = Control.FOCUS_NONE
		made.custom_minimum_size.x = 60
		made.tooltip_text = ["No one comes to rob you", "Every 6 to 9 days, from a village on", "More of them, every 4 to 6 days"][i]
		made.pressed.connect(func() -> void:
			GameSettings.change("raids", i)
			GameSettings.save()
			_world.raids.replan()
			refresh())
		line.add_child(made)
		_choices.append(made)
	add_child(_last)


func refresh() -> void:
	if not GameState.settlements.has(town):
		return
	var raid := GameState.raid
	var here: bool = not raid.is_empty() and raid["town"] == town
	var small: bool = GameState.settlements[town]["rank"] < int(Raids.data()["from_rank"])
	_ours = _world.raids.strength(town)
	_theirs = Raids.might(Raids.left() if here else Raids.size_for(town), Raids.has_chief(town))
	if here and raid["on"]:
		_news.text = "Raiders are here! %d left" % Raids.left()
	elif here:
		_news.text = "%d raiders come %s, from the %s" % [raid["size"], _world.raids.when(), Raids.side_name()]
	elif GameSettings.raids == 0:
		_news.text = "Raids are off. Nobody will come"
	else:
		_news.text = "Too small to be robbed. That begins with a village" if small else "No raid in sight. You will hear of one a day before"
	_news.add_theme_color_override("font_color", BAD if here else TITLE_COLOR)
	var holds := _ours >= _theirs
	_verdict.text = ("Strong enough, even while you are away" if holds else "Not enough while you are away: they would take things") if here else \
		("Strong enough for a raid of this size" if holds else "A raid of this size would take things while you are away")
	_verdict.add_theme_color_override("font_color", GOOD if holds else BAD)
	var parts: Array = _world.raids.parts(town)
	for i in parts.size():
		var part: Dictionary = parts[i]
		(_rows[i][0] as TextureRect).texture = Icons.texture(part["icon"])
		(_rows[i][1] as Label).text = part["name"] if part["id"] == "wall" else "%d  %s" % [part["many"], part["name"]]
		(_rows[i][2] as Label).text = part["note"]
		(_rows[i][3] as Label).text = "+%d" % int(part["points"]) if part["points"] >= 1.0 else "-"
	for i in _choices.size():
		_choices[i].set_pressed_no_signal(GameSettings.raids == i)
	_last.visible = not GameState.raid_last.is_empty()
	if _last.visible:
		_last.text = "Day %d: %s" % [int(GameState.raid_last[0]), GameState.raid_last[2]]
	_bars.queue_redraw()


## Two bars on one scale: yours over theirs.
func _draw_bars() -> void:
	var font := get_theme_default_font()
	var most := float(maxi(maxi(_ours, _theirs), 1))
	for i in 2:
		var many := [_ours, _theirs][i] as int
		var y := i * (BAR + 4.0)
		_bars.draw_string(font, Vector2(0, y + 8), ["Your defence", "Raiders"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
		var area := Rect2(72, y, WIDE - 96, BAR)
		_bars.draw_rect(area, Color("1a1020"))
		var full := Rect2(area.position + Vector2(1, 1), Vector2((area.size.x - 2) * many / most, BAR - 2))
		_bars.draw_rect(full, [Color("6cb85a"), Color("cc5a4c")][i])
		_bars.draw_rect(Rect2(full.position, Vector2(full.size.x, 2)), [Color("a8e08a"), Color("f0948a")][i])
		_bars.draw_string(font, Vector2(WIDE - 20, y + 8), str(many), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
