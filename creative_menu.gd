class_name CreativeMenu
extends CanvasLayer
## The creative panel (B, or from the Esc menu). Mouse driven. UI only: see creative.gd,
## build_tools.gd and showrooms.gd. Every list comes from the data files, so new items, tiles,
## creatures and places appear by themselves (D-063).

signal toggled(open: bool)

const TABS := ["Things", "Build", "Life", "World", "Go", "Tests", "You"]
## The first two are the same everywhere. A tab without a list here has no filter.
const KINDS := {
	"Things": ["All", "Starred", "Tools", "Wear", "Food", "Build", "Home", "Other"],
	"Build": ["All", "Starred", "Ground", "Nature", "Caves", "Hazards", "Floors", "Walls", "Home", "Camp"],
	"Life": ["All", "Starred", "Night", "Land", "Caves", "Deeps", "Core", "Water", "People", "Bosses"],
}
const PACES := {"Stopped": 0.0, "Slow": 0.25, "Normal": 1.0, "Fast": 6.0, "Very fast": 30.0}
const GROWTHS := {"Stopped": 0.0, "Normal": 1.0, "10x": 10.0, "100x": 100.0}
const DANGERS := {"By the day": -1, "0": 0, "5": 5, "10": 10, "20": 20, "40": 40}
const MOODS := {"Wild": "", "Stand still": "still", "Follow you": "follow"}
const AMOUNTS := {"1": 1, "3": 3, "10": 10}
const CARD := 40          # px, one picture you can click
const CARDS_ACROSS := 10
const WIDE := CARDS_ACROSS * (CARD + 1) + 10
const AROUND := 106       # px: what is above and below a field of pictures
const GOLD := Color("ffd23c")

var is_open := false

var _creative: Creative
var _world: Node2D
var _root := Control.new()
var _body := VBoxContainer.new()
var _tab := 0
var _plans := false       # Build shows the blueprints instead of the tiles
var _removing := false    # a click on Life takes away instead of adding
var _sure := ""           # the blueprint whose delete button was pressed once
var _query := ""          # what is typed in the search box
var _kind := 0            # which of KINDS the pictures are narrowed to
var _cards: Array[Dictionary] = []   # {"card", "words", "kind", "key"} on the open tab
var _under_mouse := Label.new()      # names the picture you point at
var _bar: BuildBar
var _speed := Label.new()


func _init(world: Node2D) -> void:
	_world = world
	_creative = world.creative


func _ready() -> void:
	layer = 11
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
	_body.custom_minimum_size = Vector2(WIDE, 0)
	_body.add_theme_constant_override("separation", 4)
	panel.add_child(_body)


func set_open(value: bool) -> void:
	if value == is_open or (value and (not _creative.enabled() or _world.is_over())):
		return
	is_open = value
	_root.visible = value
	_sure = ""
	if value:
		_build()
	toggled.emit(value)


## Opens on the Build tab, with its tiles or its blueprints.
func show_build(plans: bool) -> void:
	_tab = TABS.find("Build")
	_plans = plans
	_kind = 0
	set_open(true)


func _process(_delta: float) -> void:
	_bar.visible = _creative.tools.active and not is_open and not _world.player.locked and not _world.minimap.full_open
	_speed.visible = _creative.enabled() and _creative.speed_check and not is_open
	if _speed.visible:
		_speed.text = "%d frames a second, %.1f ms each\n%d creatures, %d chunks, %d things" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, _creative.life().size(),
			_world._chunks.loaded_count(), _world.get_child_count()]


## Room for a field of pictures, so the panel fits every interface size.
func _height(rows_below: int = 0) -> float:
	return clampf(_root.size.y - AROUND - rows_below * 22, 82.0, 210.0)


func _build() -> void:
	_cards.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var tabs := _row()
	for i in TABS.size():
		_button(tabs, TABS[i], _show_tab.bind(i)).disabled = i == _tab
	match TABS[_tab]:
		"Things": _build_things()
		"Build": _build_build()
		"Life": _build_life()
		"World": _build_world()
		"Go": _build_go()
		"Tests": _build_tests()
		"You": _build_you()


func _build_things() -> void:
	_button(_search_box(), "Give all", _creative.give_all).tooltip_text = "99 of everything"
	var grid := _card_grid(_height())
	for id in ItemDefs.order():
		_card(grid, Icons.texture(id), ItemDefs.display_name(id), "item:" + id, _creative.give.bind(id, 10), kind_of(id)) \
			.tooltip_text = ItemStats.describe(id)
	_note("Click: 10 of it. Right click: star it. %s closes" % Keybinds.name_of("creative"))


func _build_build() -> void:
	if _plans:
		_build_plans()
		return
	_button(_search_box(), "Blueprints", _show_plans.bind(true))
	var grid := _card_grid(_height())
	for tile in TileDefs.names():
		if TileDefs.get_def(TileDefs.id_of(tile)).get("hidden", false):
			continue   # only the room that a big thing takes up
		_card(grid, CreativePictures.tile(TileDefs.id_of(tile)), tile.capitalize(), "tile:" + tile, _pick_brush.bind(tile), kind_of_tile(tile))
	_note("Click a tile and build with the mouse. Right click: star it")


func _build_plans() -> void:
	var top := _row()
	if _creative.tools.selection.has_area():
		var size: Vector2i = _creative.tools.selection.size
		var box := LineEdit.new()
		box.placeholder_text = "Name for your %d x %d selection" % [size.x, size.y]
		box.max_length = Blueprint.NAME_MAX
		box.custom_minimum_size = Vector2(210, 0)
		box.text_submitted.connect(func(text: String) -> void: _save_plan(text))
		top.add_child(box)
		_button(top, "Save", func() -> void: _save_plan(box.text))
		box.grab_focus.call_deferred()
	else:
		_button(top, "Select something to save", _pick_tool.bind("select"))
	_button(top, "Open folder", _open_folder).tooltip_text = "Share the files, or put in those of others"
	_button(top, "Tiles", _show_plans.bind(false))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDE, _height(-1))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	scroll.add_child(grid)
	var own := Blueprint.own()
	for plan: Blueprint in own + Blueprint.ready_made():
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(WIDE / 2 - 8, 0)
		grid.add_child(row)
		var use := _button(row, "  %s  %dx%d" % [plan.title, plan.size.x, plan.size.y], _use_plan.bind(plan))
		use.icon = plan.picture()
		use.expand_icon = true
		use.alignment = HORIZONTAL_ALIGNMENT_LEFT
		use.custom_minimum_size = Vector2(0, 24)
		use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if plan in own:
			_button(row, "Sure?" if _sure == plan.title else "Delete", _delete_plan.bind(plan.title))
	_note("Click one, then click in the world. R turns it, T mirrors it")


func _build_life() -> void:
	_button(_search_box(), "Click: %s" % ("take away" if _removing else "add"), func() -> void:
		_removing = not _removing
		_build.call_deferred())
	var grid := _card_grid(_height(4))
	for entry: Array in creatures(_world):
		_card(grid, CreativePictures.creature(entry[0]), entry[1], "life:" + entry[0], _on_creature.bind(entry[0], entry[2]), entry[2])
	var how := _row()
	_choices(how, "Add", AMOUNTS, "amount")
	_button(how, "Elite: %s" % ("On" if _creative.elite else "Off"), _flip.bind("elite"))
	_choices(_row(), "New ones", MOODS, "mood")
	var all := _row()
	_label(all, "All here")
	for named: String in MOODS:
		_button(all, named, _creative.set_all_moods.bind(MOODS[named]))
	_button(all, "Take away", _creative.clear_enemies)
	var people := _row()
	_label(people, "People near you")
	_button(people, "+1 heart", _creative.to_people.bind("more_hearts"))
	_button(people, "New goods", _creative.to_people.bind("new_stock"))
	_button(people, "New request", _creative.to_people.bind("new_request"))


func _build_world() -> void:
	var clock: DayNight = _world.clock
	var time := _row()
	var shown := _label(time, clock.clock_text())
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(150, 12)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.max_value = 0.99
	slider.step = 1.0 / 96.0
	slider.value = clock.time
	slider.value_changed.connect(func(value: float) -> void:
		_creative.set_time(value)
		shown.text = clock.clock_text())
	time.add_child(slider)
	for entry: Array in [["Morning", Creative.DAWN], ["Noon", Creative.NOON], ["Night", Creative.NIGHT]]:
		_button(time, entry[0], func() -> void: slider.value = entry[1])
	var day := _row()
	_label(day, "Day %d" % clock.day)
	for step: int in [-10, -1, 1, 10]:
		_button(day, "%+d" % step, func() -> void:
			_creative.next_day(step)
			_build.call_deferred())
	_choices(_row(), "Days pass", PACES, "pace")
	_build_seasons(_row())
	_build_weather(_row())
	_build_events(_row())
	_choices(_row(), "Growing back", GROWTHS, "growth")
	_choices(_row(), "Danger", DANGERS, "danger")
	var come := _row()
	_label(come, "Creatures")
	_button(come, "Come by themselves: %s" % ("On" if _creative.spawning else "Off"), _flip.bind("spawning"))
	_button(come, "Take all away", _creative.clear_enemies)
	_note("These go back to normal when you load the game again")


## One button for each season, one for what the day says, and the special day of it.
func _build_seasons(row: HBoxContainer) -> void:
	_label(row, "Season")
	for which: String in [""] + Seasons.names():
		_button(row, "Own" if which == "" else Seasons.title(which), func() -> void:
			_creative.season = which
			_creative.apply()
			_build.call_deferred()).disabled = _creative.season == which
	_button(row, "Special day: %s" % ("On" if _creative.feast else "Off"), func() -> void:
		_creative.feast = not _creative.feast
		_creative.apply()
		_build.call_deferred())


## One button for each kind of weather, and one for what comes by itself.
func _build_weather(row: HBoxContainer) -> void:
	_label(row, "Weather")
	for which: String in [""] + Weather.kinds():
		var button := _button(row, "Own" if which == "" else "", func() -> void:
			_creative.weather = which
			_creative.apply()
			_build.call_deferred())
		button.disabled = _creative.weather == which
		button.tooltip_text = "As it comes" if which == "" else String(Weather.data()["kinds"][which]["name"])
		if which != "":
			button.custom_minimum_size.x = 28
			var picture := AtlasTexture.new()
			picture.atlas = load("res://assets/art/weather.png")
			picture.region = Rect2(Weather.kinds().find(which) * Hud.SKY, 0, Hud.SKY, Hud.SKY)
			button.icon = picture
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


## One button for each world event: it begins at once.
func _build_events(row: HBoxContainer) -> void:
	_label(row, "Event")
	_button(row, "Own", func() -> void:
		_creative.start_event("")
		_build.call_deferred()).disabled = _world.events.forced == ""
	for which: String in WorldEvents.kinds():
		var button := _button(row, String(WorldEvents.rule(which)["short"]), func() -> void:
			_creative.start_event(which)
			_build.call_deferred())
		button.tooltip_text = WorldEvents.rule(which)["name"]
		var picture := AtlasTexture.new()
		picture.atlas = load(WorldEvents.SHEET)
		picture.region = Rect2(WorldEvents.kinds().find(which) * Hud.SKY, 0, Hud.SKY, Hud.SKY)
		button.icon = picture


func _build_go() -> void:
	var biomes := _card_grid(CARD + 4)
	for biome in Creative.biomes():
		_card(biomes, CreativePictures.biome(biome), "Nearest " + biome, "biome:" + biome, _travel.bind(_creative.find_biome.bind(biome)))
	var sites := _card_grid(CARD + 4)
	for site in Creative.sites():
		_card(sites, CreativePictures.site(site), "Nearest " + String(Landmarks.CALLED.get(site, site)), "site:" + site, _travel.bind(_creative.find_site.bind(site)))
	_under_mouse = Label.new()
	_under_mouse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_under_mouse.text = "Biomes above, places below"
	_body.add_child(_under_mouse)
	var more := _row()
	_button(more, "Start", _travel.bind(_creative.go_home))
	_button(more, "Up a level", _travel.bind(_creative.change_level.bind(false))).tooltip_text = "Page Up"
	_button(more, "Down a level", _travel.bind(_creative.change_level.bind(true))).tooltip_text = "Page Down"
	_button(more, "Reveal map", _creative.reveal_map).tooltip_text = "Also puts the places on it in the journal"
	_button(more, "Into a hill", _travel.bind(_creative.dig_tunnel)).tooltip_text = "Digs a tunnel into the nearest hillside"
	var to := _row()
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var box := LineEdit.new()
	box.text = "%d %d" % [here.x, here.y]
	box.custom_minimum_size = Vector2(110, 0)
	box.text_submitted.connect(func(_text: String) -> void: _go_to(box.text))
	to.add_child(box)
	_button(to, "Go to this spot", func() -> void: _go_to(box.text))
	if not GameState.waypoints.is_empty():
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(WIDE, 40)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_body.add_child(scroll)
		var marks := GridContainer.new()
		marks.columns = 4
		scroll.add_child(marks)
		for point: Dictionary in GameState.waypoints:
			_button(marks, String(point["name"]), _travel.bind(_creative.teleport.bind(point["cell"]))) \
				.custom_minimum_size = Vector2(WIDE / 4 - 6, 0)
	_note("Or click on the map (%s)" % Keybinds.name_of("map"))


func _build_tests() -> void:
	_note("Rooms with one of everything, far away from what you built")
	var grid := _grid(3)
	for i in Showrooms.ROOMS.size():
		_button(grid, Showrooms.ROOMS[i], _travel.bind(_creative.rooms.visit.bind(i))).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(grid, "Back to where you were", _travel.bind(_creative.rooms.leave)).disabled = not _creative.rooms.inside
	_note("Things to try where you stand")
	var scroll := ScrollContainer.new()   # there will be more of them
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDE, 132)
	_body.add_child(scroll)
	var more := _grid(3)
	more.add_theme_constant_override("h_separation", 1)
	more.reparent(scroll, false)
	_button(more, "Show speed: %s" % ("On" if _creative.speed_check else "Off"), _flip.bind("speed_check")).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Furnish this room", _travel.bind(_creative.furnish)).tooltip_text = "Bed, fire, pot, oven, furnace, anvil, chest and lights"
	_button(more, "Work on gear", func() -> void:
		set_open(false)
		_world.forge_menu.set_open(true)).tooltip_text = "The page of an anvil, wherever you are. Free in creative mode"
	for one: Dictionary in Gear.data()["sets"]:
		_button(more, "%s set" % one["name"], _world.forge.dress.bind(one)).tooltip_text = "\n".join(Gear.set_lines(one))
	_button(more, "Drop test loot", _creative.drop_loot).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Ripen crops near you", func() -> void:
		_world.hud.toast("%d crops are ripe" % _world.farm.ripen(_world.world_to_cell(_world.player.position), 12))).tooltip_text = "12 tiles each way"
	_button(more, "A small farm around you", func() -> void:
		if not _world.keeping.make_farm(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("No open ground here. Go to a meadow and try again")).tooltip_text = "Three hens, two goats, bees and a full trough"
	_button(more, "Tame animals for you", func() -> void:
		var many: int = _world.companions.make()
		_world.hud.toast("%d animals came to you, ready to go" % many if many > 0 else "You have one of each already")).tooltip_text = "Fox, wolf, horse, donkey and camel, with saddle and bags"
	_button(more, "A day for your animals", func() -> void:
		_world.keeping.advance(DayNight.DAY_SECONDS)
		_world.hud.toast("A day went by for %d animals" % GameState.kept.size())).tooltip_text = "Eggs, milk, honey and young come sooner"
	_button(more, "A greenhouse near you", func() -> void:
		if not _world.field_things.make_greenhouse(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("It needs 13 x 9 tiles of open ground. Go to a meadow and try again", 3.0)).tooltip_text = "Glass house, two sprinklers, a field and a scarecrow"
	_button(more, "A camp around you", func() -> void:
		var here: Vector2i = _world.world_to_cell(_world.player.position)
		var why: String = _world.settlement.problem(here + Vector2i(0, -2))
		if why != "" or not _world.settlement.make_camp(here):
			_world.hud.toast(why if why != "" else "No open ground here. Go to a meadow and try again")).tooltip_text = "Settlement banner, fire, bed and chest"
	_button(more, "5 settlers more", func() -> void:
		var many: int = _world.settlement.settle_more(5, true)
		_world.hud.toast("%d settlers live here" % many if many > 0 else "Plant a settlement banner first")).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Three chests, mixed up", func() -> void:
		if not _world.settlers.mix_up(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("No open ground here. Go to a meadow and try again")).tooltip_text = "On your land: say what each is for, and let a hauler sort it"
	_button(more, "Settlers work a day", func() -> void:
		_world.settlers.advance(DayNight.DAY_SECONDS)
		_world.hud.toast("%d settlers worked a day. Look into the chests" % GameState.folk.size())).tooltip_text = "What they make goes into chests on your land"
	_button(more, "Change their mood", func() -> void:
		_world.hud.toast("All settlers are %s" % _world.settlers.next_mood() if not GameState.folk.is_empty() else "No settlers yet")).tooltip_text = "Settlers: happy, content, unhappy, about to leave"
	_button(more, "Raise your settlement", func() -> void:
		var cell: Vector2i = _world.settlement.mine()
		if cell == Settlement.NONE:
			_world.hud.toast("Plant a settlement banner first")
		else:
			_world.settlement.raise(cell)).tooltip_text = "To the next rank, whatever it still needs"
	_button(more, "Defences around you", func() -> void:
		_world.hud.toast("%d towers and traps" % _world.defence.make(_world.world_to_cell(_world.player.position)), 2.5)).tooltip_text = "Two loaded guard towers, spike traps and sticky traps"
	_button(more, "Raid tomorrow night", _raid.bind(false)).tooltip_text = "On your settlement, announced as usual"
	_button(more, "Raid right now", _raid.bind(true)).tooltip_text = "On your settlement, at any hour"
	_button(more, "A trading post here", func() -> void:
		_world.hud.toast(_world.trade.make(_world.world_to_cell(_world.player.position)), 3.5)).tooltip_text = "Trading post, and a landing if there is water; goods, and the nearest village on your map"
	_button(more, "Carts arrive now", func() -> void:
		_world.hud.toast("%d routes went on to their next stop" % _world.trade.hurry())).tooltip_text = "Every trade route, by road and by boat"
	_button(more, "An outpost around you", func() -> void:
		if not _world.settlement.make_outpost(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("No open ground here. Go to a meadow and try again")
		else:
			_world.hud.toast("It is on the map now: M, then Yours", 3.0)).tooltip_text = "Bed, chest, furnace, fire and a small field. Far from your settlement it is a place of its own"
	_button(more, "Plans for great works", func() -> void:
		_world.hud.toast(_world.works.hand_out(), 4.0)).tooltip_text = "Makes your settlement a town. A plan for each work it hasn't got, and materials in its chests"
	_button(more, "Finish what is built", func() -> void:
		var done: String = _world.works.finish_now(_world.settlement.mine())
		if done == "":
			_world.hud.toast("No great work is being built")).tooltip_text = "The great work of your settlement"
	_button(more, "Fill the sprinklers", func() -> void:
		_world.hud.toast("%d sprinklers are full" % _world.field_things.fill_all())).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Power around you", func() -> void:
		if not _world.power.make_line(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("It needs 11 x 7 tiles of open ground. Go to a meadow and try again", 3.0)).tooltip_text = "Windmill, solar panel, burner, battery, switch and lamps, all wired up. A water wheel needs a river: look for a waterfall under Go"
	_button(more, "Machine line around you", func() -> void:
		if not _world.machines.make_line(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("It needs 14 x 12 tiles of open ground. Go to a meadow and try again", 3.0)).tooltip_text = "Auto-miner and sawmill feed a furnace by conveyor, which fills a chest. Beside it a field with harvester and sprinkler"
	_button(more, "Powered things", func() -> void:
		if not _world.power.make_moving(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("It needs 15 x 6 tiles of open ground. Go to a meadow and try again", 3.0)).tooltip_text = "A cart that goes to and fro by itself, a door with a switch, a door with a pressure plate, and shock traps"
	_button(more, "A pack near you", func() -> void:
		var here: Vector2i = _world.world_to_cell(_world.player.position)
		var family := Families.of_biome(_world.biome_at(here))
		var came := 0
		for step: Vector2i in [Vector2i(8, 0), Vector2i(-8, 0), Vector2i(0, 7), Vector2i(0, -7)]:
			if came == 0:
				came = _world.spawner.spawn_pack(here + step, family, Families.ROLES).size()
		_world.hud.toast("%d of the %ss are coming" % [came, String(family["name"]).to_lower()] if came > 0 else "No open ground here")).tooltip_text = "All five roles of the family that lives here. Try it in every biome"
	_button(more, "Weapons and targets", func() -> void:
		_world.hud.toast("All weapons are in your bag. %d slimes stand still for you" % _world.weapons.make_targets())).tooltip_text = "One of every kind of weapon. Click to hit, keep the button down for the special move"
	_button(more, "All accessories", func() -> void:
		for id: String in ItemDefs.order():
			if (ItemDefs.slot(id) == "ring" or id == "swift_boots") and _world.inventory.count(id) == 0:
				_world.inventory.add(id, 1)
		_world.drops.show_off()
		_world.hud.toast("In your bag. Wear three, and walk past the things on the ground")).tooltip_text = "One of each, and things on the ground around you to try the magnet ring with"
	_button(more, "Full batteries and burners", func() -> void:
		_world.hud.toast("%d are full" % _world.power.fill_all())).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Send crows to your crops", func() -> void:
		_world.hud.toast("%d crows are on their way" % _world.field_things.send_crows())).tooltip_text = "Only to 6 crops or more, half grown, in sight, under the open sky, with no scarecrow near"
	_button(more, "A kitchen around you", func() -> void:
		if not _world.kitchen.make_kitchen(_world.world_to_cell(_world.player.position)):
			_world.hud.toast("No room here. Go to open ground and try again")).tooltip_text = "Cooking pot, oven, drying rack and table"
	_button(more, "Dry what hangs on racks", func() -> void:
		_world.hud.toast("Dry on %d racks" % _world.kitchen.dry_all())).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Let your food go bad", func() -> void:
		_world.hud.toast("%d food went bad" % _world.kitchen.spoil())).tooltip_text = "What one dawn does with \"Food goes bad\" on"
	_button(more, "Solve the ruin near you", _travel.bind(_solve_ruin)).custom_minimum_size = Vector2(WIDE / 3 - 4, 0)
	_button(more, "Reset the ground around you", _reset_around).tooltip_text = "10 tiles each way, as the world was made. Undo works"


func _raid(now: bool) -> void:
	var town: Vector2i = _world.settlement.mine()
	if town == Settlement.NONE:
		_world.hud.toast("Plant a settlement banner first")
	elif _world.raids.is_on():
		_world.hud.toast("Raiders are here already")
	elif now:
		_world.raids.come_now(town)
	else:
		_world.raids.announce(town)


func _solve_ruin() -> void:
	if not _world.landmarks.old.solve_near(_world.world_to_cell(_world.player.position)):
		_world.hud.toast("No ruin nearby that still holds something. Go has a button for one")


func _build_you() -> void:
	var grid := _grid(2)
	for entry: Array in [["god", "Nothing hurts"], ["costless", "Free craft and place"], ["fast", "Fast walk"], ["noclip", "Fly"]]:
		var key: String = entry[0]
		_button(grid, "%s: %s" % [entry[1], "On" if _creative.get(key) else "Off"], _flip.bind(key)).custom_minimum_size = Vector2(170, 0)
	_button(grid, "Free camera: %s" % ("On" if _creative.roaming else "Off"), func() -> void:
		_creative.roam(not _creative.roaming)
		_build.call_deferred())
	_button(grid, "Hide roofs (H): %s" % ("On" if _world.roofs.unseen else "Off"), func() -> void:
		_creative.hide_roofs(not _world.roofs.unseen)
		_build.call_deferred())
	_button(grid, "Character: %s" % _person_name(), _next_person)
	_note("")
	_note("%s twice: fly or land" % Keybinds.name_of("attack"))
	_note("Page Up and Page Down: surface and caves")
	_note("Free camera: the move keys move the view, you stay")
	_note("%s or Esc closes" % Keybinds.name_of("creative"))


## A label and one button per choice; the chosen one is pressed in. `key` is in creative.gd.
func _choices(row: HBoxContainer, title: String, choices: Dictionary, key: String) -> void:
	_label(row, title)
	for named: String in choices:
		_button(row, named, func() -> void:
			_creative.set(key, choices[named])
			_creative.apply()
			_build.call_deferred()).disabled = _creative.get(key) == choices[named]


func _label(row: HBoxContainer, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(76, 0)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN  # rows with a label line up
	row.add_child(label)
	return label


## The box you type in, kept between tabs so you can look the same word up in each.
func _search_box() -> HBoxContainer:
	var row := _row()
	var box := LineEdit.new()
	box.placeholder_text = "Search"
	box.text = _query
	box.clear_button_enabled = true
	box.custom_minimum_size = Vector2(130, 0)
	box.text_changed.connect(func(text: String) -> void:
		_query = text
		_filter())
	row.add_child(box)
	_under_mouse = Label.new()
	_under_mouse.custom_minimum_size = Vector2(180, 0)
	_under_mouse.clip_text = true
	row.add_child(_under_mouse)
	_filter.call_deferred()
	var kinds := _row()
	kinds.add_theme_constant_override("separation", 1)
	for i in _kinds().size():
		_button(kinds, _kinds()[i], _show_kind.bind(i)).disabled = i == _kind
	return row


func _kinds() -> Array:
	return KINDS.get(TABS[_tab], ["All", "Starred"])


## A scrolling field of pictures.
func _card_grid(height: float) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDE, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = CARDS_ACROSS
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	scroll.add_child(grid)
	return grid


func _card(grid: GridContainer, picture: Texture2D, title: String, key: String, action: Callable, kind := "") -> Button:
	var card := _button(grid, "", action)
	card.custom_minimum_size = Vector2(CARD, CARD)
	var image := TextureRect.new()
	image.texture = picture
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	var star := TextureRect.new()
	star.texture = SlotTools.draw_icon(["....#....", "....#....", "...###...", "#########", ".#######.", "..#####..", "..#####..", ".##...##.", ".#.....#."])
	star.modulate = GOLD
	star.position = Vector2(2, 2)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.visible = key in GameSettings.favourites
	card.add_child(star)
	card.mouse_entered.connect(func() -> void: _under_mouse.text = title)
	if kind != "":
		card.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
				star.visible = star_it(key))
	var words := key.get_slice(":", 1)
	if key.begins_with("item:"):  # "wood" also finds birch, which has another name
		words += " " + ItemDefs.group(words)
	_cards.append({"card": card, "words": (title + " " + words).to_lower(), "kind": kind, "key": key})
	return card


## Shows only the pictures that match the search and, for items, the chosen kind.
func _filter() -> void:
	var words := _query.to_lower().strip_edges().split(" ", false)
	var found := 0
	for entry in _cards:
		var fits: bool = _kind == 0 or entry["kind"] == _kinds()[_kind] \
			or (_kind == 1 and entry["key"] in GameSettings.favourites)
		for word in words:
			fits = fits and String(entry["words"]).contains(word)
		(entry["card"] as Button).visible = fits
		found += 1 if fits else 0
	_under_mouse.text = ("Right click a picture to star it" if _kind == 1 and _query == "" else "Nothing called that") if found == 0 else "%d to pick from" % found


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
		all.append([def["id"], String(def["id"]).capitalize(), ["Land", "Caves", "Deeps", "Core"][maxi(1, -CaveRegions.level_of(def.get("region", "")))] if def["biome"] == "cave" else "Land"])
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


func _show_kind(kind: int) -> void:
	_kind = kind
	_build.call_deferred()


func _person_name() -> String:
	for person: Dictionary in CharacterArt.people():
		if person["look"] == GameState.look:
			return person["name"]
	return "Own"


func _next_person() -> void:
	var people := CharacterArt.people()
	var now := people.find_custom(func(person: Dictionary) -> bool: return person["look"] == GameState.look)
	GameState.look = people[(now + 1) % people.size()]["look"].duplicate()
	_build.call_deferred()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(row)
	return row


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(grid)
	return grid


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(38, 0)
	button.focus_mode = Control.FOCUS_NONE  # game keys must not press buttons
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(label)


func _show_tab(i: int) -> void:
	_tab = i
	_kind = 0
	_build.call_deferred()


func _flip(key: String) -> void:
	_creative.set(key, not _creative.get(key))
	_creative.apply()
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


func _show_plans(on: bool) -> void:
	_plans = on
	_build.call_deferred()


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


## The first press asks.
func _delete_plan(named: String) -> void:
	if _sure == named:
		Blueprint.remove(named)
		_sure = ""
	else:
		_sure = named
	_build.call_deferred()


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


func _reset_around() -> void:
	set_open(false)
	_creative.tools.reset(BuildTools.square(_world.world_to_cell(_world.player.position), 21))
	_world.hud.toast("As the world was made. %s" % "Ctrl+Z while building brings it back", 2.0)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggle: bool = key != null and key.pressed and not key.echo and event.is_action_pressed("creative")
	if toggle and _creative.enabled():
		set_open(not is_open)
	elif event.is_action_pressed("ui_cancel") and is_open:
		set_open(false)
	elif event.is_action_pressed("ui_cancel") and _creative.tools.active:
		_creative.tools.stop()
	else:
		return
	get_viewport().set_input_as_handled()
