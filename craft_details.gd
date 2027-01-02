class_name CraftDetails
extends VBoxContainer
## The right side of the crafting window: one recipe, what it needs, which kind to use for
## each ingredient, how many to make, and the button that makes it. UI only.

signal make(recipe: Dictionary, times: int)
## An ingredient or station was clicked: show how to make that.
signal look_up(item: String)
## The pin was clicked: keep this recipe on the screen, or stop that.
signal pin(recipe: Dictionary)
## Another kind was picked, so what the recipe makes may have changed.
signal kind_changed

const WIDTH := 156
const ROWS := 4           # the most ingredients a recipe has
const TURN := 0.9         # seconds each kind is shown when any will do
const GOOD := Color("9be08a")
## How a recipe's "near" is called, and the item you place to get one.
const STATIONS := {"fire": ["Campfire", "campfire"], "furnace": ["Furnace", "furnace"], "anvil": ["Anvil", "anvil"],
	"pot": ["Cooking pot", "cooking_pot"], "oven": ["Oven", "oven"],
	"core_forge": ["Ancient forge", "machine_heart"]}

## Returns true if a station (a key of STATIONS) is close enough.
var is_near := Callable()

var _inventory: Inventory
var _tools: SlotTools
var _listed := {}         # the recipe chosen on the left
var _way := 0             # which way of making it
var _times := 1
var _clock := 0.0
var _picture := TextureRect.new()
var _name := CraftMenu.text()
var _owned := CraftMenu.text(CraftMenu.HINT_COLOR)
var _about := CraftMenu.text(CraftMenu.HINT_COLOR)
var _way_row := HBoxContainer.new()
var _way_name := CraftMenu.text(CraftMenu.TITLE_COLOR)
var _pin: Button
var _needs := HBoxContainer.new()
var _hint := CraftMenu.text(CraftMenu.HINT_COLOR)   # what to do next
var _rows: Array[Dictionary] = []   # {"box", "button", "icon", "name", "amount", "left", "right", "id", "part"}
var _station := Button.new()
var _station_icon: TextureRect
var _station_name: Label
var _best := CraftMenu.text(CraftMenu.TITLE_COLOR)
var _number := CraftMenu.text()
var _less: Button
var _more: Button
var _max := Button.new()
var _craft := Button.new()


func _init(tools: SlotTools) -> void:
	_tools = tools
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override("separation", 2)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	add_child(head)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box("tray", 3, 3))
	head.add_child(frame)
	_picture.custom_minimum_size = Vector2(32, 32)   # twice the picture, so its pixels stay square
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.pivot_offset = Vector2(16, 16)
	frame.add_child(_picture)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(names)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(_name)
	names.add_child(_owned)
	_pin = _small(head, "pin", "", func() -> void: pin.emit(_listed))
	_pin.size_flags_vertical = SIZE_SHRINK_BEGIN
	_pin.set_meta("about", func() -> String: return "Take it off the screen" if GameState.pinned == _listed["id"] else "Keep what it needs on the screen while you play")

	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.max_lines_visible = 2
	_about.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_about)

	add_child(_way_row)
	_way_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_way_row.add_child(_way_name)
	_small(_way_row, "left", "Another way to make it", _step_way.bind(-1))
	_small(_way_row, "right", "Another way to make it", _step_way.bind(1))

	_needs = MenuParts.heading("What it needs")
	_needs.add_child(CraftMenu.text(CraftMenu.HINT_COLOR, "have / need"))
	add_child(_needs)
	for i in ROWS:
		_rows.append(_make_row(i))
	add_child(_station)
	var parts := _dress_line(_station)
	_station_icon = parts[0]
	_station_name = parts[1]
	_station.pressed.connect(func() -> void: look_up.emit(STATIONS[_recipe()["near"]][1]))
	_station.set_meta("item", "")
	_best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_best)

	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_hint)
	var gap := Control.new()   # keeps the buttons in the same place for every recipe
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(gap)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 1)
	add_child(last)
	_less = _small(last, "less", "Make fewer", func() -> void: set_times(_times - 1))
	_number.custom_minimum_size = Vector2(16, 0)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last.add_child(_number)
	_more = _small(last, "more", "Make more", func() -> void: set_times(_times + 1))
	_max.text = "Max"
	_max.focus_mode = FOCUS_NONE
	_max.pressed.connect(func() -> void: set_times(Crafting.most(_recipe(), _inventory)))
	UiStyle.dress(_max, "button", "button_lit", "button_down", 4, 2)
	last.add_child(_max)
	_craft.focus_mode = FOCUS_NONE
	_craft.size_flags_horizontal = SIZE_EXPAND_FILL
	_craft.custom_minimum_size = Vector2(0, 18)
	_craft.pressed.connect(press_craft)
	last.add_child(_craft)


func setup(inventory: Inventory) -> void:
	_inventory = inventory


func _small(row: HBoxContainer, icon: String, about: String, action: Callable) -> Button:
	var button := _tools.button(row, icon, func() -> String: return about, action)
	button.custom_minimum_size = Vector2(14, 14)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("disabled", UiStyle.box("button_off", 2, 2))
	return button


## A line with a picture and a name that lights up under the mouse.
func _dress_line(button: Button) -> Array:
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 18)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.clip_contents = true
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	for state in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, UiStyle.box("row", 0, 0))
	var line := HBoxContainer.new()
	line.set_anchors_preset(PRESET_FULL_RECT)
	line.add_theme_constant_override("separation", 3)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(line)
	var icon := CraftMenu.icon_rect()
	line.add_child(icon)
	var label := CraftMenu.text()
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.clip_text = true
	line.add_child(label)
	return [icon, label, line]


func _make_row(index: int) -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	add_child(box)
	var button := Button.new()
	box.add_child(button)
	var parts := _dress_line(button)
	var amount := CraftMenu.text()
	parts[2].add_child(amount)
	button.set_meta("item", "")
	button.pressed.connect(func() -> void: look_up.emit(_rows[index]["part"]["item"]))
	return {"box": box, "button": button, "icon": parts[0], "name": parts[1], "amount": amount, "id": "", "part": {},
		"left": _small(box, "left", "Use another kind", _step_kind.bind(index, -1)),
		"right": _small(box, "right", "Use another kind", _step_kind.bind(index, 1))}


# --- Choosing -------------------------------------------------------------------

func show_recipe(recipe: Dictionary) -> void:
	_listed = recipe
	_times = 1
	_way = 0
	var all := Crafting.ways(recipe)
	for i in all.size():   # start with a way you can use
		if Crafting.can_craft(all[i], _inventory):
			_way = i
			break
	refresh()


func _recipe() -> Dictionary:
	return Crafting.ways(_listed)[_way]


func _step_way(by: int) -> void:
	_way = posmod(_way + by, Crafting.ways(_listed).size())
	_times = 1
	refresh()


func _step_kind(row: int, by: int) -> void:
	Crafting.step_kind(_recipe(), _rows[row]["id"], _inventory, by)
	_times = 1
	kind_changed.emit()


## The key for it: the next kind of the first ingredient that comes in several.
func next_kind() -> void:
	for i in ROWS:
		if _rows[i]["box"].visible and _rows[i]["right"].visible:
			_step_kind(i, 1)
			return
	if _way_row.visible:
		_step_way(1)


func set_times(value: int) -> void:
	_times = clampi(value, 1, maxi(1, Crafting.most(_recipe(), _inventory)))
	refresh()


func press_craft() -> void:
	if _listed.is_empty():
		return
	if _craft.disabled:   # by key: a small shake says no
		_nudge(Vector2(1.12, 0.9))
		return
	var before := _inventory.count(Crafting.output_id(_recipe(), _inventory))
	make.emit(_recipe(), _times)
	if _inventory.count(Crafting.output_id(_recipe(), _inventory)) != before:
		_nudge(Vector2(1.3, 1.3))
	set_times(_times)


func _nudge(size_now: Vector2) -> void:
	_picture.scale = size_now
	create_tween().tween_property(_picture, "scale", Vector2.ONE, 0.18)


# --- Showing ----------------------------------------------------------------------

func refresh() -> void:
	visible = not _listed.is_empty()
	if not visible:
		return
	var recipe := _recipe()
	var made := Crafting.output_id(recipe, _inventory)
	var amount: int = Crafting.result(recipe, _inventory, _times)[made]
	_picture.texture = Icons.texture(made)
	_name.text = ItemDefs.display_name(made) + (" x%d" % amount if amount > 1 else "")
	_owned.text = "You have %d" % _inventory.count(made)
	_about.text = ", ".join(CraftMenu.facts(made))
	_about.visible = _about.text != ""
	var all := Crafting.ways(_listed)
	_way_row.visible = all.size() > 1
	_way_name.text = recipe.get("way", "Way %d of %d" % [_way + 1, all.size()])

	var ids: Array = recipe["inputs"].keys()
	for i in ROWS:
		var row := _rows[i]
		row["box"].visible = i < ids.size()
		if i < ids.size():
			row["id"] = ids[i]
			row["part"] = Crafting.ingredient(recipe, ids[i], _inventory, _times)
			_fill(row, recipe)
	var near: String = recipe.get("near", "")
	_station.visible = near != ""
	_about.max_lines_visible = 1 if ids.size() + int(near != "") > 3 else 2   # room for what it needs
	if near != "":
		var here: bool = is_near.call(near)
		_station_icon.texture = Icons.texture(STATIONS[near][1])
		_station_name.text = "%s is near you" % STATIONS[near][0] if here else "No %s near you" % STATIONS[near][0].to_lower()
		_station_name.add_theme_color_override("font_color", GOOD if here else CraftMenu.LACKING_COLOR)
		_station.set_meta("item", STATIONS[near][1])
	_best.text = "Best: " + Crafting.best_text(recipe) if recipe.has("best") else ""
	_best.visible = _best.text != ""

	var most := Crafting.most(recipe, _inventory)
	_number.text = str(_times)
	_less.disabled = _times <= 1
	_more.disabled = _times >= most
	_max.disabled = _times >= most
	var why := CraftMenu.why_not(recipe, _inventory, is_near)
	_craft.disabled = why != ""
	UiStyle.dress(_craft, "button_lit" if why == "" else "button", "button_lit", "button_down", 4, 2)
	_pin.icon = SlotTools.picture("pin")
	_pin.modulate = CraftMenu.TITLE_COLOR if GameState.pinned == _listed["id"] else Color(1, 1, 1, 0.7)
	UiStyle.dress(_pin, "button_lit" if GameState.pinned == _listed["id"] else "button", "button_lit", "button_down", 2, 2)
	_craft.text = why if why != "" else ("Craft" if _times == 1 else "Craft %d" % _times)
	_turn()
	var tip := next_step(recipe)
	_hint.text = tip[0]
	_hint.add_theme_color_override("font_color", tip[1])


## What to do to get it, in plain words: [words, colour].
func next_step(recipe: Dictionary) -> Array:
	if Crafting.is_capped(recipe, _inventory):
		return ["You can't carry more of these.", CraftMenu.HINT_COLOR]
	for row in _rows:
		if row["box"].visible and row["part"]["have"] < row["part"]["need"] and not Crafting.costless:
			var item: String = row["part"]["item"]
			var missing := "%d more %s" % [row["part"]["need"] - row["part"]["have"], String(row["name"].text).trim_prefix("Any ").to_lower()]
			var where := "Click it to see how." if not Sources.recipe_for(item).is_empty() else Sources.where(item)
			return ["You need %s. %s" % [missing, where], CraftMenu.TITLE_COLOR]
	var near: String = recipe.get("near", "")
	if near == "core_forge" and not is_near.call(near):
		return ["Look for an ancient forge in the Core, and wake it with a machine heart.", CraftMenu.TITLE_COLOR]
	if not is_near.call(near):
		return ["Stand next to %s %s. Click it to see how to make one." % ["an" if STATIONS[near][0][0] in "AO" else "a", STATIONS[near][0].to_lower()], CraftMenu.TITLE_COLOR]
	return ["You have everything.", GOOD]


func _fill(row: Dictionary, recipe: Dictionary) -> void:
	var part: Dictionary = row["part"]
	var enough: bool = part["have"] >= part["need"] or Crafting.costless
	row["amount"].text = "Free" if Crafting.costless else "%d/%d" % [part["have"], part["need"]]
	row["amount"].add_theme_color_override("font_color", GOOD if enough else CraftMenu.LACKING_COLOR)
	var several := Crafting.choices(recipe, row["id"], _inventory).size() > 1
	row["left"].visible = several
	row["right"].visible = several


## Where any kind will do, the picture goes through the ones you have (or could get).
func _turn() -> void:
	for row in _rows:
		if not row["box"].visible or row["part"].is_empty():
			continue
		var kinds: Array = row["part"]["kinds"]
		var any := kinds.size() > 1
		var shown: Array = kinds.filter(func(id: String) -> bool: return _inventory.count(id) > 0)
		if shown.is_empty():
			shown = kinds
		var id: String = shown[int(_clock / TURN) % shown.size()]
		row["icon"].texture = Icons.texture(id)
		row["button"].set_meta("item", id)
		row["name"].text = "Any " + String(row["id"]).trim_suffix("_block") if any and Crafting.members(row["id"]).size() > 1 else ItemDefs.display_name(id)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_clock += delta
		_turn()


## The item under the mouse, for the tooltip, or "".
func item_at(at: Vector2) -> String:
	for row in _rows:
		if row["box"].visible and row["button"].get_global_rect().has_point(at):
			return row["button"].get_meta("item")
	if _station.visible and _station.get_global_rect().has_point(at):
		return _station.get_meta("item")
	return ""
