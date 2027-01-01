class_name Survival
extends Node
## Ties the stats to the world: temperature from the surroundings, sprinting, drinking
## and clothing. The rules that don't need the world are in SurvivalStats.

const SLOTS: Array[String] = ["head", "body", "feet", "off", "ring", "ring2", "ring3"]
## Three for accessories: items whose slot is "ring" (rings, charms, belts, lamps) fit any of them (D-158).
const EXTRAS: Array[String] = ["ring", "ring2", "ring3"]
const WARNINGS := {"cold": "You're cold. Find a fire or shelter", "hot": "It's scorching. Watch your thirst",
	"thirsty": "You're thirsty. Find fresh water", "hungry": "You're hungry", "tired": "Out of breath"}

var _world: Node2D
var _biome := "grassland"  # last biome stood on (some tiles belong to none)
var _warned := {}


func _init(world: Node2D) -> void:
	_world = world


func _process(delta: float) -> void:
	advance(delta)


## One frame of survival (also used by the tests).
func advance(delta: float) -> void:
	if _world.is_over():
		return
	var stats: SurvivalStats = _world.stats
	var sprinting: bool = stats.can_sprint() and _world.player.wants_sprint()
	_world.player.sprint_scale = (Balance.num("stamina", "sprint_speed") if sprinting else 1.0) * (Balance.num("boons", "swift") if stats.boon == "swift" else 1.0) * (1.0 + worn_value("speed"))
	_check_worn()
	stats.water_saved = minf(1.0, worn_share("save_water") + stats.boon_value("quenched"))
	stats.stamina_saved = minf(1.0, worn_share("save_stamina") + stats.boon_value("tireless"))
	stats.poison_resisted = minf(1.0, worn_share("resist_poison") + stats.boon_value("cleansing"))
	stats.seated = _world.player.is_seated()
	stats.regen_scale = Balance.num("rooms", "hall_regen") if _world.rooms.here("hall") or _world.landmarks.places.is_at("warm") else 1.0
	stats.tick(delta, ambient(), sprinting)
	_warn("cold", stats.is_cold())
	_warn("hot", stats.is_hot())
	_warn("thirsty", stats.thirst < Balance.num("stamina", "weak_below"))
	_warn("hungry", stats.hunger < Balance.num("stamina", "weak_below"))
	_warn("tired", stats.exhausted)


func _warn(kind: String, active: bool) -> void:
	if active and not _warned.get(kind, false):
		_world.hud.toast(WARNINGS[kind], 2.5)
	_warned[kind] = active


## The temperature the body drifts towards right now.
func ambient() -> float:
	var rules := Balance.section("temperature")
	var biome: String = _world.biome_at(_world.world_to_cell(_world.player.position))
	if rules["biomes"].has(biome):
		_biome = biome
	var here: Dictionary = rules["biomes"][_biome]
	var temp: float = float(here["day"]) - float(here["night_drop"]) * CampfireLights.darkness(_world.clock.color) \
		- float(rules["height_drop"]) * _world.heights.at(_world.world_to_cell(_world.player.position))
	for id: String in GameState.equipment.values():
		temp += ItemDefs.value(id, "insulation")
	if is_indoors():
		var spot: Vector2i = _world.world_to_cell(_world.player.position)
		var roofed: bool = _world.roofs.covers(spot) or _world.storeys.is_covered(spot)
		temp = lerpf(temp, float(rules["comfort"]), float(rules["roof_share" if roofed else "room_share"]))
	elif is_sheltered():
		temp = lerpf(temp, float(rules["comfort"]), float(rules["shelter_share"]))
	if near_fire() and temp < float(rules["fire_max"]):
		temp = minf(float(rules["fire_max"]), temp + float(rules["fire_heat"]))
	if _world.landmarks.places.is_at("warm"):
		temp = maxf(temp, float(rules["comfort"]))
	if temp < float(rules["comfort"]):
		temp = lerpf(temp, float(rules["comfort"]), minf(1.0, worn_share("keep_warm") + _world.stats.boon_value("warm")))
	else:
		temp = lerpf(temp, float(rules["comfort"]), minf(1.0, worn_share("keep_cool") + _world.stats.boon_value("cool")))
	return temp


func near_fire() -> bool:
	return _world.in_safe_zone(_world.player.position)


## By anything with a fire, or anywhere in your kitchen.
func can_cook() -> bool:
	return near_fire() or near_pot() or near_oven() or _world.rooms.here("kitchen")


func near_pot() -> bool:
	return _in_kitchen(TileDefs.id_of("COOKING_POT"))


func near_oven() -> bool:
	return _in_kitchen(TileDefs.id_of("OVEN"))


## Close by, or anywhere in the same kitchen.
func _in_kitchen(tile: int) -> bool:
	return _near(tile) or (_world.rooms.here("kitchen")
		and _world.building.room(_world.world_to_cell(_world.player.position)).any(func(cell: Vector2i) -> bool: return _world.get_tile(cell) == tile))


## A furnace within a couple of tiles, or anywhere in your workshop.
func near_furnace() -> bool:
	return _near(_world.T.FURNACE) or _world.rooms.here("workshop") or _world.landmarks.places.is_at("work")


func near_anvil() -> bool:
	return _near(_world.T.ANVIL) or _world.rooms.here("workshop") or _world.landmarks.places.is_at("work")


func _near(tile: int) -> bool:
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	for x in range(-2, 3):
		for y in range(-2, 3):
			if _world.get_tile(here + Vector2i(x, y)) == tile:
				return true
	return false


## Inside a room closed off by walls and doors.
func is_indoors() -> bool:
	return _world.building.is_enclosed(_world.world_to_cell(_world.player.position))


## Indoors, next to a lean-to, or in the lee of a ruin or cave mouth.
func is_sheltered() -> bool:
	if is_indoors():
		return true
	var rules := Balance.section("temperature")
	var here: Vector2i = _world.world_to_cell(_world.player.position)
	var reach := float(rules["shelter_tiles"])
	var leanto := TileDefs.id_of("LEANTO")
	for x in range(-ceili(reach), ceili(reach) + 1):
		for y in range(-ceili(reach), ceili(reach) + 1):
			if Vector2(x, y).length() <= reach and _world.get_tile(here + Vector2i(x, y)) == leanto:
				return true
	for site: Dictionary in _world.landmarks.sites:
		if site["type"] in ["ruin", "cave", "hollow_tree"] and Vector2(here - site["cell"]).length() <= float(rules["ruin_tiles"]):
			return true
	return false


# --- Clothing and armour ------------------------------------------------------

## G: puts on the next body piece you own, then nothing, and round again.
func change_clothes() -> void:
	if _world.is_over():
		return
	var choices: Array[String] = [""]
	for id in ItemDefs.order():
		if ItemDefs.slot(id) == "body" and _world.inventory.count(id) > 0:
			choices.append(id)
	if choices.size() == 1:
		_world.hud.toast("No clothes yet (%s to craft)" % Keybinds.name_of("craft"))
		return
	wear(choices[(choices.find(GameState.worn) + 1) % choices.size()])


## Puts an item in its slot. "" takes off the body piece. An accessory goes to `into`, or else to a
## free slot. With all three full, the one you wore longest makes room.
func wear(id: String, into: String = "") -> void:
	if id == "":
		unequip("body")
		return
	var slot := ItemDefs.slot(id)
	if slot == "":
		return
	var gone := ""
	if slot == EXTRAS[0]:
		for other in EXTRAS:
			if GameState.equipment.get(other, "") == id:
				GameState.equipment.erase(other)
		slot = into if into in EXTRAS else _free_extra()
		if slot == "":
			gone = GameState.equipment[EXTRAS[0]]
			GameState.equipment[EXTRAS[0]] = GameState.equipment[EXTRAS[1]]
			GameState.equipment[EXTRAS[1]] = GameState.equipment[EXTRAS[2]]
			slot = EXTRAS[2]
	GameState.equipment[slot] = id
	_world.effects.use("wear", id)
	_world.hud.toast("Wearing: %s, no longer %s" % [ItemDefs.display_name(id), ItemDefs.display_name(gone)] if gone != "" else ("Shield: %s" if slot == "off" else "Wearing: %s") % ItemStats.title(id, _world.inventory))
	_world.stats.changed.emit()


func _free_extra() -> String:
	for slot in EXTRAS:
		if GameState.equipment.get(slot, "") == "":
			return slot
	return ""


## The slot you wear this in, or "".
func worn_in(id: String) -> String:
	for slot: String in GameState.equipment:
		if GameState.equipment[slot] == id:
			return slot
	return ""


## Takes off an item you no longer have, without a message.
func forget(id: String) -> void:
	for slot: String in GameState.equipment.keys():
		if GameState.equipment[slot] == id:
			GameState.equipment.erase(slot)
			_world.stats.changed.emit()


func unequip(slot: String) -> void:
	var id: String = GameState.equipment.get(slot, "")
	GameState.equipment.erase(slot)
	_world.hud.toast("Put your shield away" if slot == "off" else "Took off: %s" % ItemDefs.display_name(id) if slot in EXTRAS else "Took off your %s gear" % slot)
	_world.stats.changed.emit()


## One number of everything you wear added up, such as "strength" of a ring.
## Shares ("keep_warm", "resist_poison") may add up to more than all: `worn_share()`.
func worn_value(key: String) -> float:
	var total := 0.0
	for id: String in GameState.equipment.values():
		total += ItemDefs.value(id, key)
	return total


## The best of what you wear, for what doesn't add up: two lights reach no further than one.
func worn_best(key: String) -> float:
	var best := 0.0
	for id: String in GameState.equipment.values():
		best = maxf(best, ItemDefs.value(id, key))
	return best


func worn_share(key: String) -> float:
	return minf(worn_value(key), 1.0)


func defense() -> int:
	var total := 0
	for id: String in GameState.equipment.values():
		total += ItemDefs.defense(id, _world.inventory.quality(id))
	return total


## The share of an attack your armour stops.
func damage_blocked() -> float:
	return minf(defense() * Balance.num("combat", "defense_per_point"), Balance.num("combat", "defense_max"))


## True if this is at least as protective as what is in its slot now.
func is_upgrade(id: String) -> bool:
	if ItemDefs.slot(id) == EXTRAS[0]:
		return worn_in(id) == "" and _free_extra() != ""   # none is better than another: you choose
	var now := String(GameState.equipment.get(ItemDefs.slot(id), ""))
	if now != "" and ItemDefs.slot(id) == "off":
		return ItemDefs.value(id, "block") >= ItemDefs.value(now, "block")
	return now == "" or ItemDefs.defense(id, _world.inventory.quality(id)) \
		>= ItemDefs.defense(now, _world.inventory.quality(now))


func _check_worn() -> void:
	for slot: String in GameState.equipment.keys():
		if _world.inventory.count(GameState.equipment[slot]) == 0:
			GameState.equipment.erase(slot)
			_world.stats.changed.emit()


# --- Drinking -----------------------------------------------------------------

## How many sips you can carry: a waterskin and a clay jug add up.
func water_room() -> int:
	var sips := 0
	for vessel: Array in [["waterskin", "skin_charges"], ["jug", "jug_charges"]]:
		if _world.inventory.count(vessel[0]) > 0:
			sips += int(Balance.num("drink", vessel[1]))
	return sips


## Use on water. Drinks and fills the waterskin and jug at a fresh pond. Returns true if it did
## something (otherwise the caller may fish).
func use_water(cell: Vector2i) -> bool:
	var stats: SurvivalStats = _world.stats
	var charges := water_room()
	var thirsty := stats.thirst <= SurvivalStats.MAX_THIRST - 10.0
	var room: bool = _world.inventory.count("water") < charges
	if not thirsty and not room:
		return false
	if not Levels.is_cave(cell) and _world._actions.reaches_open_sea(cell):
		if ItemDefs.has_tool("fish", _world.inventory):
			return false  # fishing in the sea matters more than a reminder
		_world.hud.toast("Salt water. Find a pond")
		return true
	var parts := PackedStringArray()
	if thirsty:
		stats.drink(Balance.num("drink", "fresh_water"))
		GameState.count("drinks")
		parts.append("Drank")
		_world.effects.use("drink", "water")
	if room:
		var vessel := "waterskin" if _world.inventory.count("waterskin") > 0 else "jug"
		_world.effects.use("fill", vessel, _world.cell_to_world(cell) - _world.player.position)
		_world.inventory.add("water", charges - _world.inventory.count("water"))
		parts.append("Filled the %s" % vessel)
	_world.audio.play("eat")
	_world.hud.toast(". ".join(parts))
	return true


## T: a swig from the waterskin, or a coconut.
func drink() -> void:
	if _world.is_over() or _world._actions._is_under() or _world.stats.thirst >= SurvivalStats.MAX_THIRST:
		return
	if _world.inventory.remove("water", 1):
		_world.stats.drink(Balance.num("drink", "skin_water"))
		GameState.count("drinks")
		_world.audio.play("eat")
		_world.effects.use("drink", "water")
		_world.hud.toast("Drank from the %s" % ("waterskin" if _world.inventory.count("waterskin") > 0 else "jug"))
		return
	for id in ["coconut", "tea", "berries"]:
		if _world.inventory.count(id) > 0:
			_world._actions.consume(id)
			return
	_world.hud.toast("Nothing to drink. Right click a pond")
