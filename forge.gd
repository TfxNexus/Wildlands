class_name Forge
extends Node
## The work on your gear at an anvil (3.3, D-159): upgrades and enchantments. The page is
## forge_menu.gd, the numbers are in data/gear.json.

const MEND_SECONDS := 8.0

var _world: Node2D
var _mend := 0.0


func _init(world: Node2D) -> void:
	_world = world


## Armour with "mend" heals you slowly.
func _process(delta: float) -> void:
	var amount: float = _world.survival.worn_value("mend")
	if amount <= 0.0 or _world.is_over():
		return
	_mend += delta
	if _mend >= MEND_SECONDS:
		_mend = 0.0
		_world.stats.heal(amount)


## The bag slots that hold something you can work on, what you wear and hold first.
func pieces() -> Array[int]:
	var out: Array[int] = []
	var inventory: Inventory = _world.inventory
	for i in Inventory.SIZE:
		if inventory.slots[i] != null and Gear.kind(inventory.slots[i][0]) != "":
			out.append(i)
	out.sort_custom(func(a: int, b: int) -> bool: return [not is_worn(a), a] < [not is_worn(b), b])
	return out


func is_worn(index: int) -> bool:
	var stack: Array = _world.inventory.slots[index]
	return _world.survival.wears(stack[0], _world.inventory.make_at(index))


## What an item is mostly made of: its bars, or else the stuff it takes most of.
static func material(id: String) -> String:
	var named: Dictionary = Gear.data()["upgrades"]["materials"]
	if named.has(id):
		return named[id]
	var best := ""
	for recipe: Dictionary in Crafting.recipes():
		if not recipe["output"].has(id):
			continue
		for each: String in recipe["inputs"]:
			if each.ends_with("_ingot"):
				return each
			if best == "" or int(recipe["inputs"][each]) > int(recipe["inputs"][best]):
				best = each
		return best
	return "iron_ingot"


## What the next upgrade costs: {} if there is none.
static func upgrade_cost(id: String, make: int) -> Dictionary:
	var level := Gear.level(make)
	if Gear.kind(id) == "" or level >= Gear.most():
		return {}
	var rules: Dictionary = Gear.data()["upgrades"]
	var out := {material(id): int(rules["bars"][level])}
	for each: String in rules["extra"][level]:
		out[each] = int(out.get(each, 0)) + int(rules["extra"][level][each])
	return out


func can_pay(costs: Dictionary) -> bool:
	return Crafting.costless or costs.keys().all(func(id: String) -> bool: return Crafting.have(id, _world.inventory) >= int(costs[id]))


## Why the piece in a slot can't be upgraded now. "" if it can.
func why_not_upgrade(index: int) -> String:
	var costs := upgrade_cost(_world.inventory.slots[index][0], _world.inventory.make_at(index))
	if costs.is_empty():
		return "As good as it gets"
	return "" if can_pay(costs) else "Not enough"


func upgrade(index: int) -> bool:
	if why_not_upgrade(index) != "":
		return false
	var make: int = _world.inventory.make_at(index)
	return _change(index, make + 10, upgrade_cost(_world.inventory.slots[index][0], make))


func why_not_enchant(index: int, spell: Dictionary) -> String:
	if Gear.enchantment(_world.inventory.make_at(index)) == int(spell["n"]):
		return "It has this"
	return "" if can_pay(spell["inputs"]) else "Not enough"


## A new enchantment takes the place of the old one.
func enchant(index: int, spell: Dictionary) -> bool:
	if not spell in Gear.spells_for(_world.inventory.slots[index][0]) or why_not_enchant(index, spell) != "":
		return false
	return _change(index, _world.inventory.make_at(index) % 100 + int(spell["n"]) * 100, spell["inputs"])


func _change(index: int, make: int, costs: Dictionary) -> bool:
	var inventory: Inventory = _world.inventory
	var id: String = inventory.slots[index][0]
	var before := inventory.make_at(index)
	_pay(costs)
	for slot: String in GameState.equipment:   # what you wear stays on
		if GameState.equipment[slot] == id and _world.survival.make_worn(slot) == before:
			GameState.worn_makes[slot] = make
	inventory.set_make(index, make)
	_world.audio.play("craft")
	_world.hud.toast("%s%s%s" % [Gear.prefix(make), ItemDefs.display_name(id), Gear.suffix(make)], 2.5)
	_world.stats.changed.emit()
	return true


func _pay(costs: Dictionary) -> void:
	if Crafting.costless:
		return
	for id: String in costs:
		var left := int(costs[id])
		for each: String in Crafting.members(id):
			var n := mini(left, _world.inventory.count(each))
			_world.inventory.remove(each, n)
			left -= n


## Creative mode: a whole set on your back, with its weapon in the hand.
func dress(one: Dictionary) -> void:
	var slots := []
	for id: String in one["pieces"]:
		var slot := ItemDefs.slot(id)
		if slot in slots:
			continue
		slots.append(slot)
		if _world.inventory.count(id) == 0:
			_world.inventory.add(id, 1)
		_world.survival.wear(id)
