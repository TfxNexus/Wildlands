class_name ChestSlots
extends RefCounted
## What a storage chest holds: a list of slots, each null or [item id, count, make] (gear.gd).
## There are SIZE of them; only a chest converted from an old save can have more.

const SIZE := 27
const SORTS: Array[String] = ["name", "type", "amount"]


static func empty() -> Array:
	var slots: Array = []
	slots.resize(SIZE)
	return slots


static func stack_limit(id: String) -> int:
	if ItemDefs.is_gear(id):
		return 1   # every piece is its own
	var cap := ItemDefs.max_stack(id)
	return cap if cap > 0 else Inventory.STACK


## {item id: count} over every slot.
static func totals(slots: Array) -> Dictionary:
	var out := {}
	for slot: Variant in slots:
		if slot != null:
			out[slot[0]] = int(out.get(slot[0], 0)) + int(slot[1])
	return out


## Fills matching stacks, then empty slots. Returns how many went in.
## With `grow`, makes extra slots so that nothing is left over.
static func add(slots: Array, id: String, amount: int, quality: int, grow: bool = false) -> int:
	var left := amount
	var limit := stack_limit(id)
	for slot: Variant in slots:
		if left > 0 and slot != null and slot[0] == id and int(slot[2]) == quality:
			var n := clampi(limit - int(slot[1]), 0, left)
			slot[1] = int(slot[1]) + n
			left -= n
	for i in slots.size():
		if left > 0 and slots[i] == null:
			slots[i] = [id, mini(limit, left), quality]
			left -= int(slots[i][1])
	while grow and left > 0:
		slots.append([id, mini(limit, left), quality])
		left -= int(slots[-1][1])
	return amount - left


## Takes up to `amount`, the best first. Returns [how many, the make of the best one taken].
## `alike`: only pieces of that same make, so that none of them loses what it is.
static func remove(slots: Array, id: String, amount: int, alike: bool = false) -> Array:
	var left := amount
	var makes: Array = []
	for slot: Variant in slots:
		if slot != null and slot[0] == id and not int(slot[2]) in makes:
			makes.append(int(slot[2]))
	makes.sort_custom(func(a: int, b: int) -> bool: return [Gear.rank(a), a] > [Gear.rank(b), b])
	var best: int = makes[0] if not makes.is_empty() and amount > 0 else 0
	for make: int in (makes.slice(0, 1) if alike else makes):
		for i in range(slots.size() - 1, -1, -1):
			var slot: Variant = slots[i]
			if left <= 0 or slot == null or slot[0] != id or int(slot[2]) != make:
				continue
			var n := mini(left, int(slot[1]))
			slot[1] = int(slot[1]) - n
			left -= n
			if int(slot[1]) <= 0:
				slots[i] = null
	while slots.size() > SIZE and slots[-1] == null:
		slots.pop_back()
	return [amount - left, best]


## The same stacks, merged and in order, without gaps: by "name", "type" or "amount".
static func sorted(slots: Array, mode: String) -> Array:
	var out: Array = []
	for slot: Variant in slots:
		if slot != null:
			add(out, slot[0], int(slot[1]), int(slot[2]), true)
	var sums := totals(out)
	var key := func(stack: Array) -> Array:
		var id: String = stack[0]
		var group: Variant = 0
		if mode == "type":
			group = ChestSlots.group(id)
		elif mode == "amount":
			group = -int(sums[id])
		var place: Variant = ItemDefs.order().find(id) if mode == "type" else ItemDefs.display_name(id)
		return [group, place, -Gear.rank(int(stack[2])), -int(stack[1])]
	out.sort_custom(func(a: Array, b: Array) -> bool: return key.call(a) < key.call(b))
	return out


## Tools and weapons, then armour, then things to eat or use up, then materials.
static func group(id: String) -> int:
	if ItemDefs.tool_kind(id) != "" or ItemDefs.value(id, "damage") > 0.0:
		return 0
	if ItemDefs.slot(id) != "":
		return 1
	for stat: String in ["food", "drink", "heal", "cures", "warm"]:
		if ItemDefs.value(id, stat) > 0.0:
			return 2
	return 3


## Version 5 chests were {item id: count}, with quality kept beside them.
static func from_counts(counts: Dictionary, item_data: Dictionary) -> Array:
	var slots := empty()
	for id: String in counts:
		var kept: Variant = item_data.get(id, {})
		var quality := int(kept.get("quality", 0)) if typeof(kept) == TYPE_DICTIONARY else 0
		add(slots, id, int(counts[id]), quality, true)
	return slots
