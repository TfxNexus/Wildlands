class_name CreativeMenu
extends CanvasLayer
## The creative panel (B, or from the Esc menu). Mouse driven. UI only: see creative.gd,
## build_tools.gd and showrooms.gd. Every list comes from the data files, so new items, tiles,
## creatures and places appear by themselves (D-063). Things to try are in creative_tries.gd.
## The window keeps its size on every page, and its last line explains what you point at (D-166).

signal toggled(open: bool)

const TABS := ["Items", "Build", "Blueprints", "Creatures", "World", "Travel", "Try out", "Cheats"]
## What you do on each page, said at the bottom until you point at something.
const ABOUT := {
	"Items": "Click a thing to put it in your bag. Right click marks it with a star.",
	"Build": "Click a tile, then draw with the mouse in the world. Right click marks it with a star.",
	"Blueprints": "Put down whole buildings, or save your own to use again.",
	"Creatures": "Click a creature and it appears next to you. Right click marks it with a star.",
	"World": "Change the time, the weather and how the world behaves. All of it is normal again after loading.",
	"Travel": "Click a place and you are there: the nearest one. You can also click on the map (%s).",
	"Try out": "Click a line and it happens right where you stand.",
	"Cheats": "What you can do that a normal player can't. Click a line to switch it.",
}
## The first three are the same everywhere. A page without a list here has no filter.
const KINDS := {
	"Items": ["All", "Starred", "Recent", "Tools", "Wear", "Food", "Build", "Home", "Other"],
	"Build": ["All", "Starred", "Recent", "Ground", "Nature", "Caves", "Hazards", "Floors", "Walls", "Home", "Camp"],
	"Creatures": ["All", "Starred", "Recent", "Night", "Land", "Caves", "Deeps", "Core", "Dungeons", "Water", "People", "Bosses"],
	"Travel": ["All", "Starred", "Recent", "Lands", "Surface", "Caves", "Deeps", "Core", "Dungeons", "Sea", "People", "Marked"],
	"Try out": ["All", "Starred", "Recent", "Rooms", "Gear", "Farm", "Animals", "Settlement", "Machines", "Fights", "Other"],
}
const PACES := {"Stopped": 0.0, "Slow": 0.25, "Normal": 1.0, "Fast": 6.0, "Very fast": 30.0}
const GROWTHS := {"Stopped": 0.0, "Normal": 1.0, "10x": 10.0, "100x": 100.0}
const DANGERS := {"By the day": -1, "0": 0, "5": 5, "10": 10, "20": 20, "40": 40}
const MOODS := {"Wild": "", "Stand still": "still", "Follow you": "follow"}
const AMOUNTS := {"1": 1, "3": 3, "10": 10}
const GIFTS := {"1": 1, "10": 10, "99": 99}
const CARD := 40          # px, one picture you can click
const PAGE := Vector2(346, 186)   # at least; larger where the screen has room
const LARGEST := Vector2(428, 262)
const AROUND := Vector2(122, 84)  # px, what is beside and above a page
const LABEL := 74
const RECENT := 20
const GOLD := Color("ffd23c")

var is_open := false

var _creative: Creative
var _world: Node2D
var _tries: CreativeTries
var _root := Control.new()
var _rail := VBoxContainer.new()
var _body := VBoxContainer.new()
var _search := LineEdit.new()
var _count := CraftMenu.text(CraftMenu.HINT_COLOR)
var _told := CraftMenu.text(CraftMenu.TITLE_COLOR)     # the name of what you point at
var _about := CraftMenu.text(CraftMenu.HINT_COLOR)     # and what it is or does
var _tab := 0
var _gift := 10           # how many of an item a click gives
var _removing := false    # a click on a creature takes it away instead of adding it
var _sure := ""           # what was clicked once and asks "Sure?"
var _query := ""          # what is typed in the search box
var _kind := 0            # which of KINDS the pictures are narrowed to
var _recent: Array[String] = []      # keys of what was used last, the newest first
var _cards: Array[Dictionary] = []   # {"card", "words", "kind", "key"} on the open page
var _bar: BuildBar
var _speed := Label.new()
var _star := SlotTools.draw_icon(["....#....", "....#....", "...###...", "#########", ".#######.", "..#####..", "..#####..", ".##...##.", ".#.....#."])


func _init(world: Node2D) -> void:
	_world = world
	_creative = world.creative


func _ready() -> void:
	layer = 11
	_tries = CreativeTries.new(_world, self)
	var beside := Control.new()  # the tools next to the world
	beside.theme = Hud.make_theme()
	beside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beside.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(beside)
	_bar = BuildBar.new(_world)
	_bar.position = Vector2(4, 76)
	_bar.visible = false
	_bar.tiles_wanted.connect(show_build.bind(false))
	_bar.save_wanted.connect(show_build.bind(true))
	_bar.done.connect(_creative.tools.stop)
	beside.add_child(_bar)
	_speed.position = Vector2(78, 26)
	_speed.add_theme_constant_override("outline_size", 3)
	_speed.add_theme_color_override("font_outline_color", Color.BLACK)
	beside.add_child(_speed)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Hud.make_theme()
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Hud.panel_style(8))
	center.add_child(panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 4)
	panel.add_child(all)
	_build_top(all)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 6)
	all.add_child(halves)
	_rail.add_theme_constant_override("separation", 1)
	halves.add_child(_rail)
	for i in TABS.size():
		var button := MenuParts.rail_button(_page_picture(TABS[i]), TABS[i], _show_tab.bind(i))
		_rail.add_child(button)
		_tell(button, TABS[i], about(TABS[i]))
	_body.add_theme_constant_override("separation", 3)
	_body.clip_contents = true
	halves.add_child(_body)
	all.add_child(HSeparator.new())
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.max_lines_visible = 2
	_about.custom_minimum_size = Vector2(0, 22)
	_about.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_told.clip_text = true
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.add_child(_told)
	words.add_child(_about)
	all.add_child(words)
	_root.resized.connect(func() -> void:
		_fit()
		if is_open:
			_build.call_deferred())
	_fit()


func _fit() -> void:
	_body.custom_minimum_size = (_root.size - AROUND).clamp(PAGE, LARGEST).floor()


## Title, search box and the cross.
func _build_top(into: Control) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.custom_minimum_size = Vector2(0, 18)   # the same with and without the search box
	into.add_child(top)
	top.add_child(CraftMenu.text(CraftMenu.TITLE_COLOR, "CREATIVE MODE"))
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.clip_text = true
	top.add_child(_count)
	_search.placeholder_text = "Search this page"
	_search.right_icon = SlotTools.picture("search")
	_search.clear_button_enabled = true
	_search.add_theme_icon_override("clear", SlotTools.picture("close"))
	_search.context_menu_enabled = false
	_search.custom_minimum_size = Vector2(130, 0)
	_search.add_theme_stylebox_override("normal", UiStyle.box("field", 4, 1))
	_search.add_theme_stylebox_override("focus", UiStyle.box("focus", 4, 1))
	_search.text_changed.connect(func(typed: String) -> void:
		_query = typed
		_filter())
	_search.text_submitted.connect(func(_typed: String) -> void: _search.release_focus())
	top.add_child(_search)
	var close := MenuParts.chip(top, "", false, set_open.bind(false), SlotTools.picture("close"))
	_tell(close, "Close", "%s or Esc does the same." % Keybinds.name_of("creative"))


static func _page_picture(page: String) -> Texture2D:
	match page:
		"Items": return Icons.texture("storage")
		"Build": return Icons.texture("bricks")
		"Blueprints": return Icons.texture("hammer")
		"Creatures": return CreativePictures.creature("slime")
		"World": return _sky("res://assets/art/weather.png", 0)
		"Travel": return Icons.texture("signpost")
		"Try out": return Icons.texture("torch")
	return Icons.texture("gold_helmet")


static func _sky(path: String, which: int) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = load(path)
	picture.region = Rect2(which * Hud.SKY, 0, Hud.SKY, Hud.SKY)
	return picture


static func about(page: String) -> String:
	return ABOUT[page] % Keybinds.name_of("map") if "%s" in ABOUT[page] else ABOUT[page]


func set_open(value: bool) -> void:
	if value == is_open or (value and (not _creative.enabled() or _world.is_over())):
		return
	is_open = value
	_root.visible = value
	_sure = ""
	_search.release_focus()
	if value:
		_build()
	toggled.emit(value)


## Opens on the tiles or the blueprints.
func show_build(plans: bool) -> void:
	_tab = TABS.find("Blueprints" if plans else "Build")
	_kind = 0
	set_open(true)


func _process(_delta: float) -> void:
	_bar.visible = _creative.tools.active and not is_open and not _world.player.locked and not _world.minimap.full_open
	_speed.visible = _creative.enabled() and _creative.speed_check and not is_open
	if _speed.visible:
		_speed.text = "%d frames a second, %.1f ms each\n%d creatures, %d chunks, %d things" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, _creative.life().size(),
			_world._chunks.loaded_count(), _world.get_child_count()]


func _build() -> void:
	_cards.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for i in TABS.size():
		MenuParts.light_rail(_rail.get_child(i), i == _tab)
	_say("", "")
	_count.text = ""
	_search.visible = KINDS.has(TABS[_tab])
	if _search.text != _query:
		_search.text = _query
	if _search.visible:
		_build_kinds()
	match TABS[_tab]:
		"Items": _build_items()
		"Build": _build_tiles()
		"Blueprints": _build_plans()
		"Creatures": _build_creatures()
		"World": _build_world()
		"Travel": _build_travel()
		"Try out": _build_tries()
		"Cheats": _build_cheats()
	if _search.visible:
		_filter()


# --- The pages ----------------------------------------------------------------------------

func _build_items() -> void:
	var row := _line("A click gives")
	for named: String in GIFTS:
		_tell(_chip(row, named, _gift == GIFTS[named], func() -> void:
			_gift = GIFTS[named]
			_build.call_deferred()), "%s of it" % named, "Tools, weapons and clothes always come one at a time.")
	_tell(_chip(row, "One bag of everything", false, _creative.give_all), "One bag of everything", "99 of every thing in the game, and one of each tool.")
	_tell(_chip(row, "Sure?" if _sure == "bag" else "Empty my bag", false, _ask.bind("bag", _creative.empty_bag)), "Empty my bag",
		"Everything in it is gone, and what you hold. What you wear stays on.")
	var grid := _card_grid()
	for id in ItemDefs.order():
		_card(grid, Icons.texture(id), ItemDefs.display_name(id), "item:" + id, func() -> void: _creative.give(id, _gift), kind_of(id),
			func() -> String: return ", ".join(ItemStats.lines(id)))   # 700 of these take long


func _build_tiles() -> void:
	var grid := _card_grid()
	for tile in TileDefs.names():
		var type := TileDefs.id_of(tile)
		if TileDefs.get_def(type).get("hidden", false):
			continue   # only the room that a big thing takes up
		_card(grid, CreativePictures.tile(type), tile.capitalize(), "tile:" + tile, _pick_brush.bind(tile), kind_of_tile(tile),
			"Left button draws, right button takes it away. Esc when you are done.")


func _build_plans() -> void:
	var top := _line("Save your own", "Pick an area of your world, then give it a name.")
	if _creative.tools.selection.has_area():
		var size: Vector2i = _creative.tools.selection.size
		var box := LineEdit.new()
		box.placeholder_text = "Name for your %d x %d tiles" % [size.x, size.y]
		box.max_length = Blueprint.NAME_MAX
		box.custom_minimum_size = Vector2(170, 0)
		box.text_submitted.connect(func(text: String) -> void: _save_plan(text))
		top.add_child(box)
		_chip(top, "Save", true, func() -> void: _save_plan(box.text))
		box.grab_focus.call_deferred()
	else:
		_tell(_chip(top, "Mark an area in the world", true, _pick_tool.bind("select")), "Mark an area",
			"Drag over what you want to save, then click the save button in the tool bar.")
	_tell(_chip(top, "Open the folder", false, _open_folder), "Open the folder", "Blueprints are files. Share yours, or put in those of others.")
	var own := Blueprint.own()
	var into := _scroll_box()
	for group: Array in [["Yours", own], ["Ready to use", Blueprint.ready_made()]]:
		if group[1].is_empty():
			continue
		into.add_child(MenuParts.heading(group[0]))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 1)
		into.add_child(grid)
		for plan: Blueprint in group[1]:
			var row := HBoxContainer.new()
			row.custom_minimum_size = Vector2(floorf(_wide() / 2.0) - 2, 0)
			row.add_theme_constant_override("separation", 1)
			grid.add_child(row)
			var use := _chip(row, plan.title, false, _use_plan.bind(plan), plan.picture())
			use.expand_icon = true
			use.clip_text = true
			use.alignment = HORIZONTAL_ALIGNMENT_LEFT
			use.custom_minimum_size = Vector2(0, 26)
			use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_tell(use, "%s, %d x %d tiles" % [plan.title, plan.size.x, plan.size.y], "Click it, then click in the world. R turns it, T mirrors it.")
			if plan in own:
				_tell(_chip(row, "Sure?" if _sure == plan.title else "Delete", false, _delete_plan.bind(plan.title)), "Delete %s" % plan.title, "The file is gone then. What you built with it stays.")


func _build_creatures() -> void:
	var does := _line("A click")
	for off: bool in [false, true]:
		_tell(_chip(does, "takes it away" if off else "adds it", _removing == off, func() -> void:
			_removing = off
			_build.call_deferred()), "Take away" if off else "Add", "Takes every one of that kind away." if off else "It appears next to you.")
	if not _removing:
		for named: String in AMOUNTS:
			_chip(does, named, _creative.amount == AMOUNTS[named], _pick.bind("amount", AMOUNTS[named]))
		_tell(MenuParts.tick_box(does, "Elite", _creative.elite, _flip.bind("elite")), "Elite", "Larger and stronger, and it leaves more.")
		_choices("It will", MOODS, "mood", "Wild: as in the game. Stand still and Follow you are good for looking at them.")
	var all := _line("All here")
	for named: String in MOODS:
		_tell(_chip(all, named, false, _creative.set_all_moods.bind(MOODS[named])), "All creatures here: " + named.to_lower(), "For those that are here already.")
	_tell(_chip(all, "Take all away", false, _creative.clear_enemies), "Take all away", "Every creature, also the animals.")
	if _kinds()[_kind] == "People":
		var people := _line("People here")
		_tell(_chip(people, "+1 heart", false, _creative.to_people.bind("more_hearts")), "+1 heart", "People in sight like you more.")
		_tell(_chip(people, "New goods", false, _creative.to_people.bind("new_stock")), "New goods", "They have other things to swap.")
		_tell(_chip(people, "New request", false, _creative.to_people.bind("new_request")), "New request", "They ask you for something else.")
	var grid := _card_grid()
	for entry: Array in creatures(_world):
		_card(grid, CreativePictures.creature(entry[0]), entry[1], "life:" + entry[0], _on_creature.bind(entry[0], entry[2]), entry[2],
			"Takes you to an arena with it." if entry[2] == "Bosses" else "")


func _build_world() -> void:
	var page := _scroll_box()
	var clock: DayNight = _world.clock
	page.add_child(MenuParts.heading("Time"))
	var time := _line("Time of day", "", page)
	var shown := CraftMenu.text(CraftMenu.TITLE_COLOR, clock.clock_text())
	shown.custom_minimum_size = Vector2(28, 0)
	time.add_child(shown)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(90, 14)
	slider.focus_mode = Control.FOCUS_NONE
	slider.max_value = 0.99
	slider.step = 1.0 / 96.0
	slider.value = clock.time
	slider.value_changed.connect(func(value: float) -> void:
		_creative.set_time(value)
		shown.text = clock.clock_text())
	time.add_child(slider)
	for entry: Array in [["Morning", Creative.DAWN], ["Noon", Creative.NOON], ["Night", Creative.NIGHT]]:
		_chip(time, entry[0], false, func() -> void: slider.value = entry[1])
	var day := _line("Day %d" % clock.day, "", page)
	for step: int in [-10, -1, 1, 10]:
		_tell(_chip(day, "%+d" % step, false, func() -> void:
			_creative.next_day(step)
			_build.call_deferred()), "%+d days" % step, "Creatures get stronger and seasons change with the day.")
	_choices("Days pass", PACES, "pace", "How fast the clock runs.", page)

	page.add_child(MenuParts.heading("Season and weather"))
	var season := _line("Season", "", page)
	for which: String in [""] + Seasons.names():
		_tell(_chip(season, "Natural" if which == "" else Seasons.title(which), _creative.season == which, _pick.bind("season", which)),
			"Natural" if which == "" else Seasons.title(which), "Follows the day: ten days each." if which == "" else "Stays until you choose Natural.")
	_tell(MenuParts.tick_box(season, "Its special day", _creative.feast, _flip.bind("feast")), "Its special day", "Blossom Day, Midsummer, the Harvest Feast or the Long Night.")
	var weather := _line("Weather", "", page)
	for which: String in [""] + Weather.kinds():
		var named := "Natural" if which == "" else String(Weather.data()["kinds"][which]["name"])
		_tell(_chip(weather, "Natural" if which == "" else "", _creative.weather == which, _pick.bind("weather", which),
			null if which == "" else _sky("res://assets/art/weather.png", Weather.kinds().find(which))), named, "Comes and goes by itself." if which == "" else "Everywhere, until you choose Natural.")
	var event := _line("Event", "", page)
	for which: String in [""] + WorldEvents.kinds():
		var rule: Dictionary = WorldEvents.rule(which) if which != "" else {}
		_tell(_chip(event, "Natural" if which == "" else String(rule["short"]), _world.events.forced == which, func() -> void:
			_creative.start_event(which)
			_build.call_deferred(), null if which == "" else _sky(WorldEvents.SHEET, WorldEvents.kinds().find(which))),
			"Natural" if which == "" else String(rule["name"]), "About one day in three has one." if which == "" else "Begins at once.")

	page.add_child(MenuParts.heading("Nature and danger"))
	_choices("Plants grow", GROWTHS, "growth", "How fast what you picked or chopped comes back.", page)
	_choices("Danger", DANGERS, "danger", "How strong creatures are. By the day: as in the game, 0 is the first day, 40 is very hard.", page)
	var come := _line("Creatures", "", page)
	_tell(MenuParts.tick_box(come, "Come by themselves", _creative.spawning, _flip.bind("spawning")), "Creatures come by themselves", "Off: only those you add.")
	_tell(_chip(come, "Take all away", false, _creative.clear_enemies), "Take all away", "Every creature, also the animals.")
	var back := _line("", "", page)
	_tell(_chip(back, "Everything on this page back to normal", false, func() -> void:
		_creative.back_to_normal()
		_build.call_deferred()), "Back to normal", "All of the above but the day and the hour.")


func _build_travel() -> void:
	var row := _line("")
	for entry: Array in [["Start", "Where your game began.", _creative.go_home],
			["Up", "One level up: caves to surface. Page Up does the same.", _creative.change_level.bind(false)],
			["Down", "One level down: caves, Deeps, Core. Page Down does the same.", _creative.change_level.bind(true)],
			["Into a hill", "Digs a tunnel into the nearest hillside.", _creative.dig_tunnel]]:
		_tell(_chip(row, entry[0], false, _travel.bind(entry[2])), entry[0], entry[1])
	_tell(_chip(row, "Show the map", false, _creative.reveal_map), "Show the map", "Everything around you is on the map then, and its places in the journal.")
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var box := LineEdit.new()
	box.text = "%d %d" % [here.x, here.y]
	box.custom_minimum_size = Vector2(60, 0)
	box.add_theme_stylebox_override("normal", UiStyle.box("field", 4, 1))
	box.text_submitted.connect(func(_text: String) -> void: _go_to(box.text))
	row.add_child(box)
	_tell(box, "Where you are", "Type two numbers, as under the small map, and press Enter.")
	_tell(_chip(row, "Go", false, func() -> void: _go_to(box.text)), "Go to these numbers", "As under the small map: first east, then south.")
	var grid := _card_grid(maxi(2, int(_wide() / 112.0)))
	for biome in Creative.biomes():
		_named_card(grid, CreativePictures.biome(biome), biome.capitalize(), "biome:" + biome, _travel.bind(_creative.find_biome.bind(biome)), "Lands", "To the nearest one.")
	for site in Creative.sites():
		var named := String(Landmarks.CALLED.get(site, site))
		_named_card(grid, CreativePictures.site(site), named.left(1).to_upper() + named.substr(1), "site:" + site, _travel.bind(_creative.find_site.bind(site)), kind_of_site(site), "To the nearest one.")
	for cell: Vector2i in GameState.portals:
		_named_card(grid, Icons.texture("portal"), GameState.portals[cell]["name"], "portal:%s" % cell, _travel.bind(_creative.teleport.bind(cell + Vector2i.DOWN)), "Marked", "A portal you have built.")
	for i in GameState.waypoints.size():
		var point: Dictionary = GameState.waypoints[i]
		_named_card(grid, Discoveries.picture_of("settlement"), String(point["name"]), "mark:%s" % point["cell"], _travel.bind(_creative.teleport.bind(point["cell"])), "Marked", "A mark you put on the map.")


func _build_tries() -> void:
	var grid := _card_grid(1)
	var last := ""
	for one: Dictionary in _tries.all():
		if one["kind"] != last:
			last = one["kind"]
			var heading := MenuParts.heading(CreativeTries.HEADINGS[last])
			heading.custom_minimum_size.x = _wide()
			grid.add_child(heading)
			_cards.append({"card": heading, "words": "", "kind": last, "key": "", "heading": true})
		var button := _list_line(grid, one["name"], one["about"], _use.bind("try:" + one["name"], one["action"]))
		button.disabled = one.get("off", false)
		_enlist(button, one["name"], "try:" + one["name"], one["kind"], one["about"])


func _build_cheats() -> void:
	var page := _scroll_box()
	page.add_child(MenuParts.heading("You"))
	for entry: Array in [["god", "Nothing hurts", "No damage, hunger, thirst or cold."], ["costless", "Everything is free", "Crafting and building take nothing out of your bag."],
			["fast", "Run fast", "Four times as fast."], ["noclip", "Fly", "Through walls and over water. %s twice does the same." % Keybinds.name_of("attack")]]:
		_list_line(page, entry[1], entry[2], _flip.bind(entry[0]), _creative.get(entry[0]))
	page.add_child(MenuParts.heading("What you see"))
	_list_line(page, "Free camera", "The move keys move the view, and you stay where you are.", func() -> void:
		_creative.roam(not _creative.roaming)
		_build.call_deferred(), _creative.roaming)
	_list_line(page, "Hide roofs", "Look into every house. H does the same.", func() -> void:
		_creative.hide_roofs(not _world.roofs.unseen)
		_build.call_deferred(), _world.roofs.unseen)
	_list_line(page, "Show speed", "Frames a second, in the corner.", _flip.bind("speed_check"), _creative.speed_check)
	page.add_child(MenuParts.heading("Who you are"))
	var who := _line("Character", "", page)
	for person: Dictionary in CharacterArt.people():
		_chip(who, person["name"], person["look"] == GameState.look, func() -> void:
			GameState.look = person["look"].duplicate()
			_build.call_deferred())
	page.add_child(MenuParts.heading("Good to know"))
	for line: String in ["%s opens and closes this panel, Esc closes it too." % Keybinds.name_of("creative"), "Page Up and Page Down: one level up or down.",
			"Ctrl+Z takes back what you drew.", "The Esc menu switches creative mode off."]:
		page.add_child(CraftMenu.text(CraftMenu.HINT_COLOR, line))


# --- Pieces ---------------------------------------------------------------------------------

## The last lines of the window. Without a name: what this page is for.
func _say(named: String, what: Variant) -> void:
	_told.text = named if named != "" else TABS[_tab]
	if what is Callable:
		what = (what as Callable).call()
	_about.text = what if named != "" else about(TABS[_tab])


## Explains a button at the bottom while the mouse is on it. `what` is a text, or makes one.
func _tell(on: Control, named: String, what: Variant) -> void:
	on.mouse_entered.connect(_say.bind(named, what))
	on.mouse_exited.connect(func() -> void:
		if _told.text == named:
			_say("", ""))


func _wide() -> float:
	return _body.custom_minimum_size.x - 10


func _chip(row: Control, words: String, on: bool, action: Callable, picture: Texture2D = null) -> Button:
	return MenuParts.chip(row, words, on, action, picture)


## A name and room behind it for choices, which go on below when there are many.
func _line(named: String, what := "", into: Control = _body) -> HFlowContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	into.add_child(row)
	if named != "":
		var label := CraftMenu.text(CraftMenu.TEXT_COLOR, named)
		label.custom_minimum_size = Vector2(LABEL, 14)
		label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(label)
		if what != "":
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			_tell(label, named, what)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 2)
	flow.add_theme_constant_override("v_separation", 1)
	row.add_child(flow)
	return flow


## One chip per choice; the chosen one is lit. `key` is in creative.gd.
func _choices(title: String, choices: Dictionary, key: String, what: String, into: Control = _body) -> void:
	var row := _line(title, what, into)
	for named: String in choices:
		_tell(_chip(row, named, _creative.get(key) == choices[named], _pick.bind(key, choices[named])), "%s: %s" % [title, named.to_lower()], what)


func _pick(key: String, value: Variant) -> void:
	_creative.set(key, value)
	_creative.apply()
	_build.call_deferred()


func _flip(key: String) -> void:
	_pick(key, not _creative.get(key))


## A whole line to click: its name, and what it does. With `on` it is a tick box.
func _list_line(into: Control, named: String, what: String, action: Callable, on: Variant = null) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(_wide(), 16)
	button.pressed.connect(action)
	UiStyle.dress(button, "slot", "button_lit", "button_down", 3, 1)
	into.add_child(button)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	line.offset_left = 4
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	if on != null:
		line.add_child(MenuParts.small_picture(SlotTools.picture("ticked" if on else "box"), 9))
	var title := CraftMenu.text(CraftDetails.GOOD if on == true else CraftMenu.TEXT_COLOR, named)
	title.custom_minimum_size = Vector2(112 if on == null else 90, 0)
	line.add_child(title)
	var more := CraftMenu.text(CraftMenu.HINT_COLOR, what)
	more.modulate.a = 0.75
	more.clip_text = true
	more.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(more)
	_tell(button, named, what)
	return button


## A page that scrolls.
func _scroll_box() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var page := VBoxContainer.new()
	page.custom_minimum_size = Vector2(_wide(), 0)
	page.add_theme_constant_override("separation", 2)
	scroll.add_child(page)
	return page


## The chips that narrow a page down.
func _build_kinds() -> void:
	var row := _line("")
	for i in _kinds().size():
		_tell(_chip(row, _kinds()[i], i == _kind, _show_kind.bind(i)), _kinds()[i], ["Everything on this page.", "What you marked with a right click.", "What you used last."][i] if i < 3 else "Only these.")


func _kinds() -> Array:
	return KINDS.get(TABS[_tab], ["All", "Starred", "Recent"])


## A scrolling field of pictures that takes the room that is left.
func _card_grid(columns: int = 0) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns if columns > 0 else int(_wide() / (CARD + 1))
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	_scroll_box().add_child(grid)
	return grid


func _card(grid: GridContainer, picture: Texture2D, title: String, key: String, action: Callable, kind := "", what: Variant = "") -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(CARD, CARD)
	card.pressed.connect(_use.bind(key, action))
	UiStyle.dress(card, "slot", "button_lit", "button_down", 2, 2)
	grid.add_child(card)
	var image := MenuParts.small_picture(picture)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	card.add_child(image)
	card.tooltip_text = title
	_enlist(card, title, key, kind, what)
	return card


## A smaller picture with its name next to it.
func _named_card(grid: GridContainer, picture: Texture2D, title: String, key: String, action: Callable, kind: String, what: String) -> void:
	var card := _card(grid, picture, title, key, action, kind, what)
	card.custom_minimum_size = Vector2(floorf(_wide() / grid.columns) - 1, 24)
	var image: TextureRect = card.get_child(0)
	image.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 2)
	image.offset_right = 24
	var label := CraftMenu.text(CraftMenu.TEXT_COLOR, title)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 27
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(label)


## Makes a button findable, and lets a right click star it.
func _enlist(card: Button, title: String, key: String, kind: String, what: Variant) -> void:
	var star := TextureRect.new()
	star.texture = _star
	star.modulate = GOLD
	star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.visible = key in GameSettings.favourites
	card.add_child(star)
	if card.mouse_entered.get_connections().is_empty():
		_tell(card, title, what if what is Callable or what != "" else "Click to use it, right click to star it.")
	card.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			star.visible = star_it(key))
	var words := key.get_slice(":", 1)
	if key.begins_with("item:"):  # "wood" also finds birch, which has another name
		words += " " + ItemDefs.group(words)
	_cards.append({"card": card, "words": (title + " " + words + " " + (String(what) if key.begins_with("try:") else "")).to_lower(), "kind": kind, "key": key})


## Does what a card does, and remembers it under Recent.
func _use(key: String, action: Callable) -> void:
	_recent.erase(key)
	_recent.push_front(key)
	if _recent.size() > RECENT:
		_recent.resize(RECENT)
	action.call()


## The first click asks, the second does it.
func _ask(what: String, action: Callable) -> void:
	if _sure == what:
		_sure = ""
		action.call()
	else:
		_sure = what
	_build.call_deferred()


## Shows only what matches the search and the chosen kind.
func _filter() -> void:
	var words := _query.to_lower().strip_edges().split(" ", false)
	var found := 0
	var named: String = _kinds()[_kind]
	for entry in _cards:
		var fits: bool = _kind == 0 or entry["kind"] == named or (_kind == 1 and entry["key"] in GameSettings.favourites) \
			or (_kind == 2 and entry["key"] in _recent)
		if entry.has("heading"):
			(entry["card"] as Control).visible = fits and words.is_empty()
			continue
		for word in words:
			fits = fits and String(entry["words"]).contains(word)
		(entry["card"] as Control).visible = fits
		found += 1 if fits else 0
	_count.text = "%d shown" % found
	if found > 0:
		if _told.text == "Nothing here":
			_say("", "")
	elif _query != "":
		_say("Nothing here", "Nothing on this page is called \"%s\"%s. Empty the search box to see everything." % [_query, "" if _kind == 0 else " under %s" % named])
	else:
		_say("Nothing here", "Right click a picture to mark it with a star. It is listed here then." if _kind == 1 else "What you use is listed here." if _kind == 2 else "Nothing of this kind.")


## Stars a picture, or takes the star off. Returns whether it has one now.
func star_it(key: String) -> bool:
	if key in GameSettings.favourites:
		GameSettings.favourites.erase(key)
	else:
		GameSettings.favourites.append(key)
	GameSettings.save()
	return key in GameSettings.favourites


## Everything alive, from the data: [id, name, kind].
static func creatures(world: Node2D) -> Array:
	var all := Families.ids().map(func(id: String) -> Array: return [id, Families.name_of(id), "Night"])
	all.append_array([["raider", "Raider", "Night"], ["raid_chief", "Raid chief", "Night"]])
	for def: Dictionary in ItemDefs.load_json(AnimalSpawner.PATH):
		all.append([def["id"], String(def["id"]).capitalize(), ["Land", "Caves", "Deeps", "Core", "Dungeons"][maxi(1, -CaveRegions.level_of(def.get("region", "")))] if def["biome"] == "cave" else "Land"])
	for def: Dictionary in WaterLife.defs():
		all.append([def["id"], String(def["id"]).capitalize(), "Water"])
	for def: Dictionary in SmallLife.kinds():
		all.append([def["id"], String(def["id"]).capitalize(), "Land"])
	for id: String in Wayfarers.KINDS:
		all.append([id, id.capitalize(), "People"])
	for one: Dictionary in Homes.people()["people"]:
		all.append([one["id"], String(one["id"]).capitalize(), "People"])
	for id: String in world.bosses.ids():
		all.append([id, world.bosses.display_name(id), "Bosses"])
	return all


## Which of KINDS a tile belongs to, read from what the tile is.
static func kind_of_tile(tile: String) -> String:
	var type := TileDefs.id_of(tile)
	var def := TileDefs.get_def(type)
	if WorldData.slot_of(type) == WorldData.COVER:
		return "Floors"
	if def.has("furniture"):
		return "Home"
	if def.has("orchard"):
		return "Nature"
	if def.get("built", false):
		return "Walls" if TileDefs.joins_up(def) or tile.ends_with("PILLAR") else "Camp"
	if def.has("hazard"):
		return "Hazards"
	if def["biome"] == "cave":
		return "Caves"
	return "Nature" if def.has("object") else "Ground"


## Which of KINDS an item belongs to.
static func kind_of(id: String) -> String:
	if Hangings.can_hang(id) and id != Hangings.TORCH:
		return "Home"
	if ItemDefs.slot(id) != "":
		return "Wear"
	if Building.PIECES.has(id) and TileDefs.get_def(TileDefs.id_of(Building.PIECES[id])).has("furniture"):
		return "Home"
	if Building.PIECES.has(id) or Building.is_line(id) or Roofs.is_roof(id) or GroundBlocks.is_block(id):
		return "Build"
	if ItemDefs.tool_kind(id) != "" or ItemDefs.value(id, "damage") > 0.0 or id == "arrow":
		return "Tools"
	if ItemDefs.food_value(id) > 0.0 or ItemDefs.value(id, "drink") > 0.0 or ItemDefs.heal_value(id) > 0.0:
		return "Food"
	return "Other"


## Where a place is, for KINDS.
static func kind_of_site(site: String) -> String:
	if site == SurfacePlaces.CRYPT or not DungeonPlan.kind_of(site).is_empty():
		return "Dungeons"
	for named: String in CaveRegions.NAMES + CaveRegions.DEEP_NAMES + CaveRegions.CORE_NAMES:
		if named.to_lower() == site:
			return ["Surface", "Caves", "Deeps", "Core"][-CaveRegions.level_of(named)]
	if site in CavePlaces.ids():
		return ["Surface", "Caves", "Deeps", "Core"][maxi(1, -CaveRegions.level_of(CavePlaces.def_of(site).get("region", "")))]
	if CaveGenerator.PLACES.has(site) or Creative.CUTS.has(site) or site in ["cracked rock", "deep shaft"]:
		return "Caves"
	if site == "core shaft":
		return "Deeps"
	if site in ["reef", "sunken ship", "sea floor", "sea rocks", "current", "wreck", Beacons.KIND] or site in IslandChains.NAMES:
		return "Sea"
	return "People" if site == "village" or site.ends_with("'s home") else "Surface"


# --- What the buttons do ----------------------------------------------------------------------

func _show_tab(i: int) -> void:
	if i != _tab:
		_kind = 0
		_query = ""
	_tab = i
	_sure = ""
	_build.call_deferred()


func _show_kind(kind: int) -> void:
	_kind = kind
	_build.call_deferred()


func _next_person() -> void:
	var people := CharacterArt.people()
	var now := people.find_custom(func(person: Dictionary) -> bool: return person["look"] == GameState.look)
	GameState.look = people[(now + 1) % people.size()]["look"].duplicate()
	_build.call_deferred()


func _travel(action: Callable) -> void:
	set_open(false)
	action.call()


func _pick_brush(tile: String) -> void:
	set_open(false)
	_creative.tools.hold(tile)


func _pick_tool(tool_name: String) -> void:
	set_open(false)
	_creative.tools.choose(tool_name)


func _on_creature(id: String, kind: String) -> void:
	if _removing:
		_world.hud.toast("%d taken away" % _creative.clear_kind(id))
	elif kind == "Bosses":
		_travel(_creative.call_boss.bind(id))
	else:
		_creative.spawn(id)


func _use_plan(plan: Blueprint) -> void:
	set_open(false)
	_creative.tools.hold_blueprint(plan)


func _save_plan(named: String) -> void:
	if named.strip_edges() == "":
		_world.hud.toast("Give it a name first")
		return
	var known := Blueprint.exists(named)
	if Blueprint.copy(_world, _creative.tools.selection).save(named):
		_creative.tools.selection = BuildTools.NONE
		_world.hud.toast("Blueprint %s" % ("replaced" if known else "saved"))
	else:
		_world.hud.toast("Could not save it")
	_build.call_deferred()


func _delete_plan(named: String) -> void:
	_ask(named, Blueprint.remove.bind(named))


func _open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(Blueprint.folder)
	OS.shell_open(ProjectSettings.globalize_path(Blueprint.folder))


## "120 -40", or with a comma.
func _go_to(text: String) -> void:
	var parts := text.replace(",", " ").split(" ", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		_world.hud.toast("Type two whole numbers, like 120 -40")
		return
	_travel(_creative.teleport.bind(Vector2i(parts[0].to_int(), parts[1].to_int())))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggle: bool = key != null and key.pressed and not key.echo and event.is_action_pressed("creative")
	if toggle and _creative.enabled():
		set_open(not is_open)
	elif event.is_action_pressed("ui_cancel") and is_open:
		set_open(false)
	elif is_open and key != null and key.pressed and not key.echo and not _search.has_focus() and key.physical_keycode > KEY_0 and key.physical_keycode <= KEY_0 + TABS.size():
		_show_tab(key.physical_keycode - KEY_1)
	elif event.is_action_pressed("ui_cancel") and _creative.tools.active:
		_creative.tools.stop()
	else:
		return
	get_viewport().set_input_as_handled()
