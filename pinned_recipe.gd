class_name PinnedRecipe
extends PanelContainer
## The recipe you pinned in the crafting window, kept below the map: what it needs and how much
## of it you have. GameState.pinned remembers it, also in the save.

## You have everything for it now.
signal ready_now(named: String)

var _inventory: Inventory
var _lines := VBoxContainer.new()
var _shown := "-"         # what is written there now
var _complete := true     # a pin that is complete from the start says nothing


func _init(inventory: Inventory) -> void:
	_inventory = inventory
	size_flags_horizontal = Control.SIZE_SHRINK_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.box("chip", 4, 2))
	_lines.add_theme_constant_override("separation", 0)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lines)
	visible = false


func _ready() -> void:
	_inventory.changed.connect(refresh)


func _process(_delta: float) -> void:
	if GameState.pinned != _shown:
		_shown = GameState.pinned
		_complete = true
		refresh()


func refresh() -> void:
	for old in _lines.get_children():
		_lines.remove_child(old)
		old.queue_free()
	var found := Crafting.listed().filter(func(recipe: Dictionary) -> bool: return recipe["id"] == GameState.pinned)
	visible = not found.is_empty()
	if not visible:
		return
	var ways := Crafting.ways(found[0])
	var best: Dictionary = ways[0]
	for way in ways:
		if Crafting.can_craft(way, _inventory):
			best = way
			break
	var named := Crafting.display_name(best, _inventory)
	_add(Crafting.output_id(best, _inventory), named, CraftMenu.TITLE_COLOR)
	for id: String in best["inputs"]:
		var part := Crafting.ingredient(best, id, _inventory)
		var enough: bool = part["have"] >= part["need"]
		_add(part["item"], "%d/%d" % [mini(part["have"], part["need"]), part["need"]], CraftDetails.GOOD if enough else CraftMenu.TEXT_COLOR)
	var complete := Crafting.can_craft(best, _inventory)
	if complete and not _complete:
		ready_now.emit(named)
	_complete = complete
	reset_size()


func _add(item: String, words: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(CraftMenu.text(color, words))
	row.add_child(MenuParts.small_picture(Icons.texture(item), 12))
	_lines.add_child(row)
