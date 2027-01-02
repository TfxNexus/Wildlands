class_name CreativeTries
extends RefCounted
## What is on the "Try out" page of the creative panel (creative_menu.gd): one line per thing to
## try, in groups. Add a line to all() for a new feature, and it is listed and can be searched.
## Most of them happen where you stand.

const HEADINGS := {
	"Rooms": "Rooms with one of everything, far from what you built",
	"Gear": "Gear and weapons",
	"Farm": "Farm and kitchen",
	"Animals": "Animals",
	"Settlement": "Your settlement",
	"Machines": "Power and machines",
	"Fights": "Fights and danger",
	"Other": "Other",
}
const MEADOW := " Needs open ground."

var _world: Node2D
var _creative: Creative
var _menu: CreativeMenu
var _list: Array[Dictionary] = []


func _init(world: Node2D, menu: CreativeMenu) -> void:
	_world = world
	_creative = world.creative
	_menu = menu


## {"kind", "name", "about", "action", "off"}, sorted by group.
func all() -> Array[Dictionary]:
	_list.clear()
	for i in Showrooms.ROOMS.size():
		_add("Rooms", Showrooms.ROOMS[i], "Takes you there.", _leave_for(_creative.rooms.visit.bind(i)))
	_add("Rooms", "Back to where you were", "Out of these rooms again.", _leave_for(_creative.rooms.leave))
	_list[-1]["off"] = not _creative.rooms.inside

	_add("Gear", "Weapons and targets", "Every weapon, and slimes that stand still. Click to hit, keep the button down for the special move.", func() -> void:
		_toast("All weapons are in your bag. %d slimes stand still for you" % _world.weapons.make_targets()))
	_add("Gear", "Work on gear", "The page of an anvil, wherever you are: upgrade, repair and enchant.", _leave_for(func() -> void:
		_world.forge_menu.set_open(true)))
	for one: Dictionary in Gear.data()["sets"]:
		_add("Gear", "Wear the %s set" % String(one["name"]).to_lower(), ", ".join(Gear.set_lines(one)) + ".", _world.forge.dress.bind(one))
	_add("Gear", "All accessories", "One of each, and things on the ground to try the magnet ring with.", _accessories)

	_add("Farm", "A small farm", "Three hens, two goats, bees and a full trough." + MEADOW, _make(func(at: Vector2i) -> bool: return _world.keeping.make_farm(at)))
	_add("Farm", "A greenhouse", "Glass house, two sprinklers, a field and a scarecrow. Needs 13 x 9 tiles of open ground.", _make(func(at: Vector2i) -> bool: return _world.field_things.make_greenhouse(at), "13 x 9 tiles of open ground"))
	_add("Farm", "A kitchen", "Cooking pot, oven, drying rack and table." + MEADOW, _make(func(at: Vector2i) -> bool: return _world.kitchen.make_kitchen(at)))
	_add("Farm", "Ripen crops", "Everything planted within 12 tiles of you.", func() -> void:
		_toast("%d crops are ripe" % _world.farm.ripen(_here(), 12)))
	_add("Farm", "Fill the sprinklers", "With water, all of them.", func() -> void:
		_toast("%d sprinklers are full" % _world.field_things.fill_all()))
	_add("Farm", "Send crows", "To 6 crops or more, half grown, in sight, under the open sky, with no scarecrow near.", func() -> void:
		_toast("%d crows are on their way" % _world.field_things.send_crows()))
	_add("Farm", "Dry what hangs on racks", "Meat, fish and fruit are ready at once.", func() -> void:
		_toast("Dry on %d racks" % _world.kitchen.dry_all()))
	_add("Farm", "Let your food go bad", "What one dawn does when \"Food goes bad\" is on.", func() -> void:
		_toast("%d food went bad" % _world.kitchen.spoil()))

	_add("Animals", "Tame animals for you", "Fox, wolf, horse, donkey and camel, with saddle and bags.", func() -> void:
		var many: int = _world.companions.make()
		_toast("%d animals came to you, ready to go" % many if many > 0 else "You have one of each already"))
	_add("Animals", "A day for your farm animals", "Eggs, milk, honey and young come sooner.", func() -> void:
		_world.keeping.advance(DayNight.DAY_SECONDS)
		_toast("A day went by for %d animals" % GameState.kept.size()))

	_add("Settlement", "1. A camp", "Start here: settlement banner, fire, bed and chest." + MEADOW, _camp)
	_add("Settlement", "2. Five more settlers", "They need your banner.", func() -> void:
		var many: int = _world.settlement.settle_more(5, true)
		_toast("%d settlers live here" % many if many > 0 else "Make a camp first"))
	_add("Settlement", "3. The next rank", "Camp, hamlet, village, town, whatever it still needs.", func() -> void:
		if _has_town():
			_world.settlement.raise(_world.settlement.mine()))
	_add("Settlement", "4. Plans for great works", "Makes it a town, with a plan for each work and the materials in its chests.", func() -> void:
		_toast(_world.works.hand_out(), 4.0))
	_add("Settlement", "5. Finish the great work", "The one that is being built.", func() -> void:
		if _has_town() and _world.works.finish_now(_world.settlement.mine()) == "":
			_toast("No great work is being built"))
	_add("Settlement", "Settlers work a day", "What they make goes into chests on your land.", func() -> void:
		_world.settlers.advance(DayNight.DAY_SECONDS)
		_toast("%d settlers worked a day. Look into the chests" % GameState.folk.size()))
	_add("Settlement", "Change their mood", "Happy, content, unhappy, about to leave, and round again.", func() -> void:
		_toast("All settlers are %s" % _world.settlers.next_mood() if not GameState.folk.is_empty() else "No settlers yet"))
	_add("Settlement", "Three mixed-up chests", "Say what each is for, and let a hauler sort them." + MEADOW, _make(func(at: Vector2i) -> bool: return _world.settlers.mix_up(at)))
	_add("Settlement", "A trading post", "With goods, a landing if there is water, and the nearest village on your map.", func() -> void:
		_toast(_world.trade.make(_here()), 3.5))
	_add("Settlement", "Carts arrive now", "Every trade route, by road and by boat.", func() -> void:
		_toast("%d routes went on to their next stop" % _world.trade.hurry()))
	_add("Settlement", "An outpost", "Bed, chest, furnace, fire and a field. Far from home it is a place of its own on the map.", _make(func(at: Vector2i) -> bool: return _world.settlement.make_outpost(at), "open ground", "It is on the map now"))

	_add("Machines", "A machine line", "Auto-miner, sawmill, furnace and chest on a conveyor, and a harvester. Needs 14 x 12 tiles of open ground.", _make(func(at: Vector2i) -> bool: return _world.machines.make_line(at), "14 x 12 tiles of open ground"))
	_add("Machines", "Ways to make power", "Windmill, solar panel, burner, battery and lamps, wired up. Needs 11 x 7 tiles of open ground.", _make(func(at: Vector2i) -> bool: return _world.power.make_line(at), "11 x 7 tiles of open ground"))
	_add("Machines", "Powered doors, cart and traps", "With a switch and a pressure plate. Needs 15 x 6 tiles of open ground.", _make(func(at: Vector2i) -> bool: return _world.power.make_moving(at), "15 x 6 tiles of open ground"))
	_add("Machines", "Fill batteries and burners", "All of them.", func() -> void:
		_toast("%d are full" % _world.power.fill_all()))

	_add("Fights", "A pack attacks", "All five roles of the family that lives in this land.", _pack)
	_add("Fights", "Towers and traps", "Two loaded guard towers, spike traps and sticky traps.", func() -> void:
		_toast("%d towers and traps" % _world.defence.make(_here()), 2.5))
	_add("Fights", "Raid right now", "On your settlement, at any hour.", _raid.bind(true))
	_add("Fights", "Raid tomorrow night", "On your settlement, announced as usual.", _raid.bind(false))
	_add("Fights", "Into the nearest dungeon", "Old crypt, drowned temple or clockwork vault, whichever is nearest. Travel has them one by one.", _into_dungeon)
	_add("Fights", "All keys of this dungeon", "Every locked door in it opens for you.", func() -> void:
		for key in DungeonPlan.KEYS if _in_dungeon() else []:
			_world.dungeons.take_key(key))
	_add("Fights", "To the boss of this dungeon", "Into its hall, past every door.", func() -> void:
		if _in_dungeon():
			_creative.teleport(_world.dungeons.here().lair + Vector2i(0, 6)))
	_add("Fights", "Wake this dungeon up again", "As after %d days: guards, doors, chests and the boss are back." % int(Balance.num("dungeons", "rest_days")), func() -> void:
		if _in_dungeon():
			_world.dungeons.start_over()
			_toast("Everyone in here is awake again"))
	_add("Fights", "Drop test loot", "On the ground around you, one of every rarity.", _creative.drop_loot)

	_add("Other", "Furnish this room", "Bed, fire, pot, oven, furnace, anvil, chest and lights. Stand inside a house.", _leave_for(_creative.furnish))
	_add("Other", "Two portals", "One beside you and one where your game began. Right click one to go to the other.", _make(func(at: Vector2i) -> bool: return _world.portals.make_pair(at), "open ground", "Right click the portal beside you"))
	_add("Other", "Fill the collection book", "Three of every four things are in it then, and prizes wait.", _leave_for(func() -> void:
		_world.collection.fill()
		_world.collection_menu.set_open(true)))
	_add("Other", "Empty the collection book", "As on your first day, its prizes too.", _leave_for(func() -> void:
		_world.collection.empty()
		_toast("The book is empty. %s opens it" % Keybinds.name_of("collection"))))
	_add("Other", "Solve the ruin near you", "Its stones turn as they should, and its chest opens.", _leave_for(_solve_ruin))
	_add("Other", "Reset the ground", "10 tiles each way, as the world was made. Ctrl+Z while building brings it back.", _leave_for(func() -> void:
		_creative.tools.reset(BuildTools.square(_here(), 21))
		_toast("As the world was made. Ctrl+Z while building brings it back")))
	return _list


func _add(kind: String, named: String, about: String, action: Callable) -> void:
	_list.append({"kind": kind, "name": named, "about": about, "action": action})


func _here() -> Vector2i:
	return _world.world_to_cell(_world.player.position)


func _toast(words: String, seconds: float = 2.0) -> void:
	_world.hud.toast(words, seconds)


## Closes the panel first.
func _leave_for(action: Callable) -> Callable:
	return func() -> void:
		_menu.set_open(false)
		action.call()


## Puts something down around you and closes the panel so that you see it, or says why not.
func _make(build: Callable, room := "open ground", done := "") -> Callable:
	return func() -> void:
		if not build.call(_here()):
			_toast("It needs %s. Go to a meadow and try again" % room, 3.0)
			return
		_menu.set_open(false)
		if done != "":
			_toast(done, 3.0)


func _has_town() -> bool:
	if _world.settlement.mine() == Settlement.NONE:
		_toast("Make a camp first")
		return false
	return true


func _camp() -> void:
	var why: String = _world.settlement.problem(_here() + Vector2i(0, -2))
	if why != "":
		_toast(why)
	else:
		_make(func(at: Vector2i) -> bool: return _world.settlement.make_camp(at)).call()


func _accessories() -> void:
	for id: String in ItemDefs.order():
		if (ItemDefs.slot(id) == "ring" or id == "swift_boots") and _world.inventory.count(id) == 0:
			_world.inventory.add(id, 1)
	_world.drops.show_off()
	_toast("In your bag. Wear three, and walk past the things on the ground")


func _in_dungeon() -> bool:
	if _world.dungeons.here() == null:
		_toast("Go into a dungeon first")
		return false
	return true


func _into_dungeon() -> void:
	if _world.dungeons.here() != null:
		_toast("You are in one")
	elif not _world.dungeons.enter_nearest(_here()):
		_toast("None near here. New worlds have them")


func _pack() -> void:
	var family := Families.of_biome(_world.biome_at(_here()))
	var came := 0
	for step: Vector2i in [Vector2i(8, 0), Vector2i(-8, 0), Vector2i(0, 7), Vector2i(0, -7)]:
		if came == 0:
			came = _world.spawner.spawn_pack(_here() + step, family, Families.ROLES).size()
	_toast("%d of the %ss are coming" % [came, String(family["name"]).to_lower()] if came > 0 else "No open ground here")


func _raid(now: bool) -> void:
	if not _has_town():
		return
	if _world.raids.is_on():
		_toast("Raiders are here already")
	elif now:
		_world.raids.come_now(_world.settlement.mine())
	else:
		_world.raids.announce(_world.settlement.mine())


func _solve_ruin() -> void:
	if not _world.landmarks.old.solve_near(_world.world_to_cell(_world.player.position)):
		_world.hud.toast("No ruin nearby that still holds something. Look for one under Travel")

