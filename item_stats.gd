class_name ItemStats
extends RefCounted
## The text that describes an item, worked out from its entry in data/items.json.


## "Fine Flaming Iron sword +2". `make` is what sets this piece apart (gear.gd).
static func named(id: String, make: int = 0) -> String:
	return Gear.prefix(make) + ItemDefs.display_name(id) + Gear.suffix(make)


## One line per stat. Every item has at least one.
static func lines(id: String, make: int = 0) -> PackedStringArray:
	var out := PackedStringArray()
	var slot := ItemDefs.slot(id)
	if slot == "off":
		out.append("Shield (off hand)")
		out.append("Blocks %d%%" % roundi(Gear.block(id, make) * 100.0))
		out.append("Stamina %d per block" % int(Gear.block_cost(id, make)))
	elif slot == "ring":
		out.append("Accessory (wear any three)")
	elif slot != "":
		out.append("Armour (%s)" % slot)
		out.append("Defence %d" % ItemDefs.defense(id, make))
		var insulation := int(ItemDefs.value(id, "insulation"))
		if insulation != 0:
			out.append("Warmth %+d" % insulation)
	if ItemDefs.value(id, "damage") > 0.0:
		out.append("Damage %d" % ItemDefs.damage(id, make))
	if id == "bow" and make > 0:
		out.append("Arrows hit %+d" % Gear.more_damage(ItemDefs.BOW_DAMAGE, make))
	var bonus := int(ItemDefs.value(id, "bonus")) + Gear.level(make)
	match ItemDefs.tool_kind(id):
		"chop": out.append("Chop power +%d" % bonus)
		"mine":
			out.append("Mine power +%d" % bonus)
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
	if Gear.enchantment(make) > 0:
		out.append("%s: %s" % [Gear.spell(make)["name"], String(Gear.spell(make)["words"]).to_lower()])
	var info := ItemDefs.info(id)
	if info != "":
		out.append(info)
	if not Gear.set_of(id).is_empty():
		out.append_array(Gear.set_lines(Gear.set_of(id)))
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
static func describe(id: String, make: int = 0) -> String:
	return named(id, make) + "\n" + "\n".join(lines(id, make))


## The short form shown above the hotbar.
static func summary(id: String, make: int = 0) -> String:
	var parts := lines(id, make)
	return "%s  %s" % [named(id, make), ", ".join(parts.slice(0, 2))]
