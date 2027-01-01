class_name Inventory
extends RefCounted
## Item container. Item ids are lowercase strings, e.g. "wood".
## Counts are what the game rules use; `slots` is where the items sit on screen
## (the first HOTBAR slots are the hotbar).

signal changed

const HOTBAR := 9
const SIZE := 36
const STACK := 99

var selected := 0  # hotbar slot in the player's hand
## Each null, or [item id, amount], or [item id, 1, make] for gear that is not ordinary (gear.gd).
## Every piece of gear has a slot of its own, so you can own several that differ.
var slots: Array = []

var _items: Dictionary = {}


func _init() -> void:
	slots.resize(SIZE)


## `make` is what sets this piece of gear apart (gear.gd).
func add(item_id: String, amount: int = 1, make: int = 0) -> void:
	if amount <= 0:
		return
	if make > 0:
		for i in SIZE:
			if slots[i] == null and amount > 0:
				slots[i] = [item_id, 1, make]
				_items[item_id] = count(item_id) + 1
				amount -= 1
	_items[item_id] = count(item_id) + amount
	_arrange()
	changed.emit()


## Returns true if the items were removed, false if there weren't enough.
func remove(item_id: String, amount: int = 1) -> bool:
	if amount <= 0 or count(item_id) < amount:
		return false
	var left: int = count(item_id) - amount
	if left == 0:
		_items.erase(item_id)
	else:
		_items[item_id] = left
	# take from the hand first, then from the last slots
	var order: Array = [selected]
	order.append_array(range(SIZE - 1, -1, -1))
	for i: int in order:
		if amount > 0 and slots[i] != null and slots[i][0] == item_id:
			var taken: int = mini(amount, slots[i][1])
			slots[i][1] -= taken
			amount -= taken
			if slots[i][1] == 0:
				slots[i] = null
	_arrange()
	changed.emit()
	return true


## Takes up to `amount` out of one particular slot. Returns how many came out.
func take_from(index: int, amount: int) -> int:
	if slots[index] == null or amount <= 0:
		return 0
	var id: String = slots[index][0]
	var taken := mini(amount, int(slots[index][1]))
	slots[index][1] -= taken
	if slots[index][1] == 0:
		slots[index] = null
	_items[id] = count(id) - taken
	if count(id) <= 0:
		_items.erase(id)
	_arrange()
	changed.emit()
	return taken


## Adds to one particular slot, if it is empty or holds the same. Returns how many fit.
func put_at(index: int, id: String, amount: int, make: int = 0) -> int:
	var slot: Variant = slots[index]
	if amount <= 0 or (slot != null and slot[0] != id):
		return 0
	var there := 0 if slot == null else int(slot[1])
	var n := mini(amount, limit(id) - there)
	if n <= 0:
		return 0
	slots[index] = [id, there + n] if make == 0 else [id, 1, make]
	_items[id] = count(id) + n
	changed.emit()
	return n


## Merges and orders the backpack. The hotbar stays as you arranged it.
func sort_bag(mode: String) -> void:
	var stacks: Array = []
	for i in range(HOTBAR, SIZE):
		if slots[i] != null:
			stacks.append([slots[i][0], slots[i][1], make_at(i)])
	var ordered := ChestSlots.sorted(stacks, mode)
	for i in range(HOTBAR, SIZE):
		var at := i - HOTBAR
		slots[i] = null if at >= ordered.size() else ordered[at].duplicate() if int(ordered[at][2]) > 0 else [ordered[at][0], ordered[at][1]]
	changed.emit()


func count(item_id: String) -> int:
	return int(_items.get(item_id, 0))


## How many of an item go into one slot.
static func limit(id: String) -> int:
	return 1 if ItemDefs.is_gear(id) else STACK


## What sets the piece in a slot apart: 0 if it is ordinary.
func make_at(index: int) -> int:
	return int(slots[index][2]) if slots[index] != null and slots[index].size() > 2 else 0


func set_make(index: int, make: int) -> void:
	if slots[index] != null:
		slots[index] = [slots[index][0], slots[index][1]] if make == 0 else [slots[index][0], 1, make]
		changed.emit()


## Where a particular piece sits, or -1.
func find_piece(item_id: String, make: int) -> int:
	for i in SIZE:
		if slots[i] != null and slots[i][0] == item_id and make_at(i) == make:
			return i
	return -1


func held_make() -> int:
	return make_at(selected)


## The make of the best one you carry.
func quality(item_id: String) -> int:
	var best := 0
	if count(item_id) > 0:
		for i in SIZE:
			if slots[i] != null and slots[i][0] == item_id and Gear.rank(make_at(i)) > Gear.rank(best):
				best = make_at(i)
	return best


## Gives the first ordinary one you carry a make.
func set_quality(item_id: String, make: int) -> void:
	var at := find_piece(item_id, 0)
	if make > 0 and at >= 0:
		set_make(at, make)


## Returns a copy, so callers can't modify the inventory by accident.
func all() -> Dictionary:
	return _items.duplicate()


## The item id in the player's hand, or "".
func held() -> String:
	return slots[selected][0] if slots[selected] != null else ""


func select(index: int) -> void:
	selected = posmod(index, HOTBAR)
	changed.emit()


## Moves up to `amount` from one slot to another: stacks, fills, or swaps.
func move(from: int, to: int, amount: int = STACK) -> void:
	if from == to or slots[from] == null:
		return
	var source: Array = slots[from]
	amount = mini(amount, source[1])
	if slots[to] == null:
		slots[to] = source.duplicate()
		slots[to][1] = amount
		source[1] -= amount
	elif slots[to][0] == source[0] and not ItemDefs.is_gear(source[0]):
		var fits: int = mini(amount, STACK - int(slots[to][1]))
		slots[to][1] += fits
		source[1] -= fits
	elif amount == source[1]:
		slots[from] = slots[to]
		slots[to] = source
		changed.emit()
		return
	if source[1] == 0:
		slots[from] = null
	changed.emit()


## Shift-click: between the hotbar and the bag.
func quick_move(from: int) -> void:
	var targets := range(HOTBAR, SIZE) if from < HOTBAR else range(0, HOTBAR)
	for i: int in targets:
		if slots[from] != null and slots[i] != null and slots[i][0] == slots[from][0] and not ItemDefs.is_gear(slots[i][0]):
			move(from, i)
	for i: int in targets:
		if slots[from] != null and slots[i] == null:
			move(from, i)


func layout() -> Array:
	var out: Array = []
	for i in SIZE:
		if slots[i] != null:
			out.append([i] + slots[i])
	return out


## Puts a saved layout back. Counts stay in charge, so a wrong layout loses nothing.
func restore_layout(rows: Array, hand: int) -> void:
	slots.fill(null)
	for row in rows:
		if typeof(row) == TYPE_ARRAY and row.size() in [3, 4] and int(row[0]) >= 0 and int(row[0]) < SIZE:
			slots[int(row[0])] = [String(row[1]), clampi(int(row[2]), 1, STACK)]
			if row.size() == 4:
				set_make(int(row[0]), Gear.checked(int(row[3])))
	selected = clampi(hand, 0, HOTBAR - 1)
	_arrange()
	changed.emit()


## Makes the slots agree with the counts: trims extras, then places what has no slot.
func _arrange() -> void:
	var placed := {}
	for i in SIZE:
		if slots[i] == null:
			continue
		var id: String = slots[i][0]
		var room: int = count(id) - int(placed.get(id, 0))
		if room <= 0:
			slots[i] = null
			continue
		slots[i][1] = mini(mini(slots[i][1], room), limit(id))
		placed[id] = int(placed.get(id, 0)) + int(slots[i][1])
	for id: String in _items:
		var loose: int = count(id) - int(placed.get(id, 0))
		for i in SIZE:
			if loose > 0 and slots[i] != null and slots[i][0] == id:
				var fits: int = mini(loose, limit(id) - int(slots[i][1]))
				slots[i][1] += fits
				loose -= fits
		for i in SIZE:
			if loose > 0 and slots[i] == null:
				slots[i] = [id, mini(loose, limit(id))]
				loose -= slots[i][1]
