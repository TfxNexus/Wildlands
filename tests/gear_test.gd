extends SceneTree
## Every piece of gear its own, upgrades, enchantments and gear sets (3.3, D-159).
##   godot --headless --path . -s tests/gear_test.gd

var _failed := 0
var _w: Node2D
var _gear: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.base = "user://gear_test_save"  # never touch the real saves
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	GameSettings.path = "user://gear_test_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	Totals.path = "user://gear_test_totals.json"
	_w = load("res://main.tscn").instantiate()
	_w.world_seed = 12345
	root.add_child(_w)
	await process_frame
	await process_frame
	_w.spawner.enabled = false
	_w.animals.enabled = false
	_w.set_process(false)
	_w.survival.set_process(false)
	var state: Node = root.get_node("GameState")
	_gear = state.equipment
	var here: Vector2i = _w.world_to_cell(_w.player.position)
	for x in range(-8, 9):
		for y in range(-6, 7):
			_w.set_place(here + Vector2i(x, y), [_w.T.GRASS, -1, -1])
	_w.player.position = _w.cell_to_world(here)
	var inv: Inventory = _w.inventory
	var survival: Node = _w.survival
	for id: String in inv.all().keys():
		inv.remove(id, inv.count(id))

	print("Every piece is its own")
	inv.add("iron_sword", 1)
	inv.add("iron_sword", 1, 2)
	inv.add("iron_sword", 1, 110)
	_check(inv.count("iron_sword") == 3 and _slots_of("iron_sword").size() == 3, "three iron swords, three slots")
	inv.select(_slots_of("iron_sword")[0])
	var plain: int = _w.attack_damage()
	inv.select(_slots_of("iron_sword")[1])
	_check(_w.attack_damage() == plain + 2 and inv.held_make() == 2, "the superb one in your hand hits harder")
	var at := inv.selected
	inv.move(at, 20)
	_check(inv.make_at(20) == 2, "it stays superb where you put it")
	inv.move(20, _slots_of("iron_sword")[0])
	_check(_slots_of("iron_sword").size() == 3, "and never stacks with another")
	inv.sort_bag("name")
	_check(_makes("iron_sword") == [0, 2, 110], "sorting keeps them (%s)" % [_makes("iron_sword")])
	var box := here + Vector2i(3, 3)
	_w.storage_menu.cell = box
	_check(_w.storage_menu.put("iron_sword", 3) == 3 and inv.count("iron_sword") == 0, "into a chest")
	_check(_w.storage_menu.take("iron_sword", 3) == 3 and _makes("iron_sword") == [0, 2, 110], "and back, each what it was")
	_w.drops.throw(inv.find_piece("iron_sword", 110), 1)
	_check(_makes("iron_sword") == [0, 2] and _w.drops.list()[0].quality == 110, "thrown away it keeps its enchantment")
	_check(_w.drops.describe(_w.drops.list()[0]).begins_with("Flaming Iron sword +1"), "and says so")
	_w.drops._take(_w.drops.list()[0])
	_check(_makes("iron_sword") == [0, 2, 110], "and can be picked up")
	inv.add("iron_sword", 1)
	_check(_w.drops.room("iron_sword") == 0 and Crafting.is_capped(Crafting.recipes().filter(func(r: Dictionary) -> bool: return r["id"] == "iron_sword")[0], inv), "four are the most")
	_check(Gear.checked(110) == 110 and Gear.checked(9) == 0 and Gear.checked(9900) == 0 and Gear.checked(-4) == 0, "a broken make is an ordinary one")
	_empty()

	print("What you wear")
	inv.add("iron_boots", 1)
	inv.add("iron_boots", 1, 20)
	survival.wear("iron_boots", "", 0)
	var low: int = survival.defense()
	survival.wear("iron_boots")
	_check(survival.defense() == low + 2, "without asking, you wear the better pair")
	_w.bag.set_open(true)
	_w.bag.click(inv.find_piece("iron_boots", 0), false, true)
	_check(survival.make_worn("feet") == 0, "shift click on the other pair changes them")
	_w.bag.set_open(false)
	survival.wear("iron_boots")
	_w.drops.throw(inv.find_piece("iron_boots", 20), 1)
	_check(survival.defense() == low, "give the good ones away and the others are on")
	_w.drops.list()[0].free()
	_empty()

	print("Upgrades")
	for id: String in ["iron_sword", "iron_axe", "iron_helmet", "iron_shield", "bow", "hide_cap", "king_blade", "tusk_armor", "ember_staff"]:
		_check(Gear.kind(id) != "" and ItemDefs.has_item(_w.forge.material(id)), "%s: %s" % [id, _w.forge.material(id)])
	_check(Gear.kind("ruby_ring") == "" and Gear.kind("raft") == "" and Gear.kind("wood") == "" and Gear.kind("throwing_knife") == "", "not everything can be worked on")
	inv.add("iron_sword", 1)
	var i: int = _slots_of("iron_sword")[0]
	_check(_w.forge.why_not_upgrade(i) == "Not enough" and not _w.forge.upgrade(i), "it costs something")
	inv.add("iron_ingot", 12)
	inv.add("coal", 4)
	inv.add("amber_gem", 1)
	_check(_w.forge.upgrade(i) and _w.forge.upgrade(i) and _w.forge.upgrade(i), "three times")
	_check(inv.count("iron_ingot") == 0 and inv.count("coal") == 0 and inv.count("amber_gem") == 0, "paid to the last bar")
	_check(Gear.level(inv.make_at(i)) == 3 and not _w.forge.upgrade(i) and _w.forge.why_not_upgrade(i) == "As good as it gets", "then it is done")
	inv.select(0)
	inv.move(i, 0)
	_check(_w.attack_damage() == ItemDefs.damage("iron_sword") + 3, "+3 hits harder (%d)" % _w.attack_damage())
	var rule := TileDefs.harvest(_w.T.FOREST)
	_empty()
	_hold("copper_axe", 0)
	var tree: int = _w._gathering.hits_needed(rule, "wood")
	var yields: int = ItemDefs.tool_bonus("chop", inv)
	_hold("axe", 10)
	_check(ItemDefs.tool_bonus("chop", inv) == yields and _w._gathering.hits_needed(rule, "wood") == tree, "a stone axe +1 is as good as a copper one")
	inv.add("iron_shield", 1, 30)
	survival.wear("iron_shield")
	_check(is_equal_approx(Gear.block("iron_shield", survival.make_worn("off")), 0.95), "a shield +3 stops nearly everything")
	_empty()

	print("Enchantments")
	var numbers := {}
	for spell: Dictionary in Gear.data()["enchantments"]:
		numbers[int(spell["n"])] = true
		for id: String in spell["inputs"]:
			_check(not Crafting.members(id).is_empty(), "%s can be made with %s" % [spell["name"], id])
	_check(numbers.size() == Gear.data()["enchantments"].size(), "every one has its own number")
	_hold("iron_sword", 0)
	var flame: Dictionary = Gear.data()["enchantments"][0]
	var thorn: Dictionary = Gear.data()["enchantments"][9]
	_check(not _w.forge.enchant(0, flame), "not without a ruby")
	inv.add("ruby_gem", 1)
	inv.add("coal", 6)
	_check(not _w.forge.enchant(0, thorn) and _w.forge.enchant(0, flame) and inv.held_make() == 100 and inv.count("ruby_gem") == 0, "Flaming goes on, and Thorny doesn't suit a sword")
	_check(_w.forge.why_not_enchant(0, flame) == "It has this", "once is enough")
	var foe: Enemy = _w.spawner.spawn_kind(here + Vector2i(1, 0), "slime")
	foe.set_physics_process(false)
	foe.hp = 90
	_w.weapons._hurt(foe, 5.0, Vector2.RIGHT, "iron_sword", false)
	_check(foe.hp == 85, "the blow")
	for s in 8:
		_w.weapons.advance(0.5)
	_check(foe.hp == 79, "then it burns three times (%d)" % foe.hp)
	_hold("iron_sword", 200)
	seed(3)
	var frozen := 0
	for s in 80:
		_w.weapons._stunned.clear()
		_w.weapons.enchanted(foe, 200)
		frozen += int(_w.weapons.is_stunned(foe))
	_check(frozen > 8 and frozen < 34, "Frozen: %d of 80" % frozen)
	_w.weapons._stunned.clear()
	_w.stats.health = 40.0
	for s in 80:
		_w.weapons.enchanted(foe, 300)
	_check(_w.stats.health > 50.0 and _w.stats.health < 95.0, "Thirsty: %d health back" % (_w.stats.health - 40.0))
	var twice := 0
	for s in 200:
		twice += int(_w.weapons.lucky(400, foe) == 2.0)
	_check(twice > 12 and twice < 50, "Keen: %d of 200" % twice)
	_hold("iron_sword", 0)
	_w.weapons._rest("iron_sword")
	var wait: float = _w.weapons._cool
	_hold("iron_sword", 500)
	_w.weapons._rest("iron_sword")
	_check(is_equal_approx(_w.weapons._cool, wait * 0.8), "Quick")
	foe.position = _w.player.position + Vector2(40, 0)
	foe.hp = 90
	var shot := Projectile.new(_w)
	shot.position = _w.player.position
	shot.velocity = Vector2(300, 0)
	shot.make = 100
	_w.add_child(shot)
	for s in 12:
		shot.advance(0.02)
	_check(_w.weapons._burning.has(foe), "arrows of a flaming bow burn too")
	_w.weapons._burning.clear()
	foe.free()
	_hold("copper_axe", 0)
	var tired: float = _w._gathering.stamina_cost(rule)
	_hold("copper_axe", 600)
	_check(ItemDefs.tool_bonus("chop", inv) == yields + 2, "Generous")
	_hold("copper_axe", 700)
	_check(is_equal_approx(_w._gathering.stamina_cost(rule), tired * 0.5), "Light")
	_hold("copper_axe", 800)
	_check(_w._gathering.hits_needed(rule, "wood") == tree - 1, "Mighty")
	_empty()
	for row: Array in [[9, "ward", 2.0], [10, "thorns", 3.0], [11, "mend", 1.0], [12, "save_stamina", 0.25], [13, "keep_warm", 0.3], [14, "resist_poison", 0.4]]:
		inv.add("hide_cap", 1, row[0] * 100)
		survival.wear("hide_cap")
		_check(is_equal_approx(survival.worn_value(row[1]), row[2]), "%s on your head" % Gear.spell(row[0] * 100)["name"])
		_empty()
	inv.add("hide_cap", 1, 1100)
	survival.wear("hide_cap")
	_w.stats.health = 50.0
	for s in 17:
		_w.forge._process(1.0)
	_check(is_equal_approx(_w.stats.health, 52.0), "Mending heals (%s)" % _w.stats.health)
	_empty()
	inv.add("iron_helmet", 1)
	inv.add("iron_helmet", 1, 1)
	survival.wear("iron_helmet")
	_w.forge._change(inv.find_piece("iron_helmet", 1), 1001, {})
	_check(survival.make_worn("head") == 1001, "work on what you wear and it stays on")
	_empty()
	seed(1)
	var special := 0
	for s in 200:
		var found := Gear.found("iron_boots", 2)
		special += int(found > 2)
		if found != Gear.checked(found) or Gear.quality(found) != 2:
			_check(false, "a find that makes no sense: %d" % found)
	_check(special > 40 and special < 100 and Gear.found("iron_boots", 0) == 0 and Gear.found("wood", 2) == 2, "good finds sometimes come enchanted (%d of 200)" % special)

	var fine := 0
	for s in 200:
		var blades := DropTables.roll("slime_king").filter(func(row: Dictionary) -> bool: return row["item"] == "king_blade")
		fine += int(Gear.quality(blades[0]["quality"]) == 1)
		if blades.size() != 1:
			_check(false, "the Slime King gives %d blades" % blades.size())
			break
	_check(fine > 25 and fine < 80, "one blade from the Slime King, sometimes a fine one (%d of 200)" % fine)

	print("Sets")
	for one: Dictionary in Gear.data()["sets"]:
		_w.forge.dress(one)
		var many := Gear.worn_of(one, _gear)
		_check(many >= 2 and many == (3 if not one["three"].is_empty() else 2), "%s: %d worn" % [one["name"], many])
		for key: String in one["two"]:
			_check(survival.worn_value(key) >= float(one["two"][key]) - 0.001, "%s gives %s" % [one["name"], key])
		_empty()
	for id: String in ["steel_helmet", "steel_chestplate", "iron_boots"]:
		inv.add(id, 1)
		survival.wear(id)
	_check(survival.worn_value("ward") == 2.0 and survival.worn_value("strength") == 0.0, "two of a set: the first half")
	inv.add("steel_boots", 1)
	survival.wear("steel_boots")
	_check(survival.worn_value("strength") == 3.0, "all three: the second too")
	_empty()
	_check(survival.worn_value("strength") == 0.0, "off again")

	_gear["head"] = "steel_helmet"
	_gear["body"] = "steel_chestplate"
	_gear["feet"] = "steel_boots"
	inv.add("steel_helmet", 1)
	var thick: float = survival.damage_blocked()
	inv.set_make(_slots_of("steel_helmet")[0], 30)
	_check(survival.damage_blocked() > thick and thick > 0.6 and thick < 0.75, "even in full steel an upgrade helps (%.2f > %.2f)" % [survival.damage_blocked(), thick])
	_empty()

	print("The page")
	_w.set_tile(here + Vector2i.RIGHT, _w.T.ANVIL)
	_hold("iron_sword", 0)
	for id: String in ["iron_helmet", "iron_axe", "bow", "iron_shield", "ruby_gem", "coal", "iron_ingot"]:
		inv.add(id, 10 if not ItemDefs.is_gear(id) else 1)
	_check(_w.building.interact(here + Vector2i.RIGHT) and _w.forge_menu.is_open and _w.player.locked, "a right click on an anvil opens it")
	GameSettings.interface_size = 2
	root.size = Vector2i(960, 540)
	await process_frame
	await process_frame
	for piece: int in _w.forge.pieces():
		_w.forge_menu.choose(piece)
		await process_frame
		var size: Vector2 = _w.forge_menu._root.get_child(1).get_child(0).get_combined_minimum_size()
		_check(size.x <= 480.0 and size.y <= 270.0, "%s fits (%s)" % [inv.slots[piece][0], size])
	_w.forge_menu.choose(0)
	_w.forge_menu._upgrade.pressed.emit()
	_check(inv.held_make() == 10, "the button upgrades")
	_w.forge_menu._cards.get_child(0).pressed.emit()
	_check(inv.held_make() == 110, "a card enchants")
	_check(_w.forge_menu.changes("iron_sword", 110) == "Damage 10 > 11", "it says what changes (%s)" % _w.forge_menu.changes("iron_sword", 110))
	_w.forge_menu.set_open(false)
	_check(not _w.player.locked, "and closes")

	print("Saving")
	inv.add("iron_boots", 1, 1012)
	inv.add("iron_boots", 1)
	survival.wear("iron_boots")
	_w._saver.save()
	state.equipment = {}
	state.worn_makes = {}
	_check(state.load_game() == "" and state.inventory.make_at(0) == 110 and state.inventory.count("iron_boots") == 2, "every piece is in the save")
	_check(state.equipment["feet"] == "iron_boots" and state.worn_makes["feet"] == 1012, "and which pair you wore")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveSystem.path))
	old.erase("worn_makes")
	old["item_data"] = {"iron_axe": {"quality": 2}}
	var file := FileAccess.open(SaveSystem.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	_check(state.load_game() == "" and state.inventory.quality("iron_axe") == 2, "an older save gives its quality to the piece")

	SaveSystem.delete()
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL (%d)" % _failed))
	quit(1 if _failed > 0 else 0)

func _slots_of(id: String) -> Array:
	return range(Inventory.SIZE).filter(func(i: int) -> bool: return _w.inventory.slots[i] != null and _w.inventory.slots[i][0] == id)


func _makes(id: String) -> Array:
	var out := _slots_of(id).map(func(i: int) -> int: return _w.inventory.make_at(i))
	out.sort()
	return out


func _empty() -> void:
	_gear.clear()
	root.get_node("GameState").worn_makes.clear()
	for id: String in _w.inventory.all():
		_w.inventory.remove(id, _w.inventory.count(id))


## Only this, in your hand.
func _hold(id: String, make: int) -> void:
	_empty()
	_w.inventory.add(id, 1, make)
	_w.inventory.select(0)
	if _w.inventory.held() != id:
		_w.inventory.move(_slots_of(id)[0], 0)


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
