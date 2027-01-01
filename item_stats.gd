class_name ItemStats
extends RefCounted
## The text that describes an item, worked out from its entry in data/items.json.


static func title(id: String, inventory: Inventory = null) -> String:
	var quality := inventory.quality(id) if inventory != null else 0
	return quality_prefix(quality) + ItemDefs.display_name(id)


static func quality_prefix(quality: int) -> String:
	return "Superb " if quality >= 2 else ("Fine " if quality == 1 else "")


## One line per stat. Every item has at least one.
## `found` is the quality of one you don't carry (loot on the ground).
static func lines(id: String, inventory: Inventory = null, found: int = 0) -> PackedStringArray:
	var out := PackedStringArray()
	var quality := inventory.quality(id) if inventory != null else found
	var slot := ItemDefs.slot(id)
	if quality > 0:
		out.append("Epic" if quality >= 2 else "Rare")
	if slot == "off":
		out.append("Shield (off hand)")
		out.append("Blocks %d%%" % roundi(ItemDefs.value(id, "block") * 100.0))
		out.append("Stamina %d per block" % int(ItemDefs.value(id, "block_cost")))
	elif slot == "ring":
		out.append("Accessory (wear any three)")
	elif slot != "":
		out.append("Armour (%s)" % slot)
		out.append("Defence %d" % ItemDefs.defense(id, quality))
		var insulation := int(ItemDefs.value(id, "insulation"))
		if insulation != 0:
			out.append("Warmth %+d" % insulation)
	if ItemDefs.value(id, "damage") > 0.0:
		out.append("Damage %d" % ItemDefs.damage(id, quality))
	match ItemDefs.tool_kind(id):
		"chop": out.append("Chop power +%d" % int(ItemDefs.value(id, "bonus")))
		"mine":
			out.append("Mine power +%d" % int(ItemDefs.value(id, "bonus")))
			out.append("Also digs stone and ice")
		"fish": out.append("Catches fish")
	for stat: Array in [["food", "Hunger +%d"], ["drink", "Thirst +%d"], ["heal", "Health +%d"],
			["well_fed", "Well fed %ds"], ["warm", "Warms +%d"]]:
		var amount := int(ItemDefs.value(id, stat[0]))
		if amount > 0:
			out.append(stat[1] % amount)
	var boon := ItemDefs.field(id, "boon")
	if boon != "":
		out.append("%s %ds: %s" % [SurvivalStats.BOONS[boon][0], int(ItemDefs.value(id, "boon_for")), SurvivalStats.BOONS[boon][1]])
	if ItemDefs.value(id, "lasts") > 0.0:
		out.append("Never goes bad")
	elif GameSettings.food_spoils and ItemDefs.value(id, "keeps") > 0.0:
		out.append("Keeps about %d days" % int(ItemDefs.value(id, "keeps")))
	if ItemDefs.value(id, "risk") > 0.0:
		out.append("%d%% poison risk" % roundi(ItemDefs.value(id, "risk") * 100.0))
	if ItemDefs.cures(id):
		out.append("Cures poison")
	var info := ItemDefs.info(id)
	if info != "":
		out.append(info)
	var uses := _uses(id)
	if not uses.is_empty():
		if out.is_empty():
			out.append("Material")
		out.append("Used in %d recipe%s" % [uses.size(), "" if uses.size() == 1 else "s"])
		out.append("e.g. " + ", ".join(uses.slice(0, 2)))
	return out


## Names of the things this item helps to craft.
static func _uses(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for recipe in Crafting.recipes():
		var made := Crafting.made_from(recipe, id)
		var name := ItemDefs.display_name(made if made != "" else Crafting.output_id(recipe))
		if Crafting.uses_item(recipe, id) and not out.has(name):
			out.append(name)
	return out


## Name and stats in one block, for tooltips.
static func describe(id: String, inventory: Inventory = null) -> String:
	return title(id, inventory) + "\n" + "\n".join(lines(id, inventory))


## The short form shown above the hotbar.
static func summary(id: String, inventory: Inventory = null) -> String:
	var parts := lines(id, inventory)
	var quality := inventory.quality(id) if inventory != null else 0
	if quality > 0:
		parts.remove_at(0)  # the name already says it
	return "%s  %s" % [title(id, inventory), ", ".join(parts.slice(0, 2))]
