class_name PlayerActions
extends RefCounted
## What the player does with what they carry: eating, drinking, healing and crafting.
## Placing is in building.gd; boarding and sailing are in run_flow.gd.

const SEA_SIZE := 1500  # water tiles

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


func eat() -> void:
	if _world.is_over() or _is_under() or _world.stats.hunger >= SurvivalStats.MAX_HUNGER:
		return
	var id := best_food()
	if id == "":
		_world.hud.toast("Nothing to eat")
		return
	consume(id)


## What F eats: safe food before raw, and the smallest meal that fills you up
## (so a stew isn't wasted on a nibble), otherwise the biggest.
func best_food() -> String:
	var missing: float = SurvivalStats.MAX_HUNGER - _world.stats.hunger
	var best := ""
	var best_score := INF
	for id in ItemDefs.food_ids():
		if _world.inventory.count(id) == 0:
			continue
		var food := ItemDefs.food_value(id)
		var score := food - missing if food >= missing else 1000.0 - food
		if ItemDefs.value(id, "risk") > 0.0:
			score += 10000.0
		elif String(ItemDefs.field(id, "boon")) != "":
			score += 3000.0   # you choose yourself when to eat a good meal
		if score < best_score:
			best_score = score
			best = id
	return best


## Eats or drinks one of an item and applies everything it does.
func consume(id: String) -> void:
	if _is_under() or not _world.inventory.remove(id, 1):
		return
	var stats: SurvivalStats = _world.stats
	var kitchen: bool = ItemDefs.food_value(id) > 0.0 and _world.rooms.here("kitchen")
	stats.eat(ItemDefs.food_value(id) * (Balance.num("rooms", "kitchen_food") if kitchen else 1.0))
	stats.drink(ItemDefs.value(id, "drink"))
	stats.feed_well(ItemDefs.value(id, "well_fed") * (Balance.num("rooms", "kitchen_well_fed") if kitchen else 1.0))
	stats.warm_up(ItemDefs.value(id, "warm"))
	var boon := ItemDefs.field(id, "boon")
	stats.give_boon(boon, ItemDefs.value(id, "boon_for") * (Balance.num("rooms", "kitchen_well_fed") if kitchen else 1.0))
	if ItemDefs.cures(id):
		stats.cure()
	GameState.count("meals" if ItemDefs.food_value(id) > 0.0 else "drinks")
	_world.audio.play("eat")
	_world.effects.use("eat" if ItemDefs.food_value(id) > 0.0 else "drink", id)
	if randf() < ItemDefs.value(id, "risk"):
		stats.add_poison(ItemDefs.value(id, "poison"))
		_world.hud.toast("Ugh, that was bad! Cook it next time", 2.0)
		return
	_world.hud.toast("%s %s%s" % ["Ate" if ItemDefs.food_value(id) > 0.0 else "Drank", ItemDefs.display_name(id), " in your kitchen" if kitchen else ""] + (". %s: %s" % SurvivalStats.BOONS[boon] if boon != "" else ""), 2.5 if boon != "" else 0.9)


## H: uses the first healing item you carry. Salve also cures poison.
func heal() -> void:
	if _world.is_over() or _is_under() or (_world.stats.health >= SurvivalStats.MAX_HEALTH and _world.stats.poison <= 0.0):
		return
	for id in ItemDefs.order():
		if ItemDefs.heal_value(id) > 0.0 and _world.inventory.remove(id, 1):
			_world.stats.cure()
			_world.stats.heal(ItemDefs.heal_value(id))
			_world.audio.play("eat")
			_world.effects.use("heal", id)
			_world.hud.toast("Used %s" % ItemDefs.display_name(id))
			return
	_world.hud.toast("No salve (craft from herbs)")


## Q: boards or leaves the raft, sails from an old island, or places the chosen piece.
func place() -> void:
	if _world.is_over():
		return
	var cell: Vector2i = _world.target_cell()
	if GameState.diving:
		_world.diving.reach(cell)
		return
	if _world.player.boating:
		_world.flow.go_ashore(cell)
		return
	if GroundBlocks.is_block(_world.inventory.held()):
		_world.blocks.lay(_world.inventory.held(), cell)
		return
	if _world.inventory.count("raft") > 0:
		if _world.get_tile(cell) == _world.T.WATER:
			if _world.map != null:
				_world.flow.board(cell)
			else:
				_world.flow.try_sail(cell)
			return
		if _world.building.choice() == "":
			_world.hud.toast("Face %s to launch the raft" % ("water" if _world.map != null else "the sea"))
			return
	_world.building.place()


## No eating, drinking or bandaging under water.
func _is_under() -> bool:
	if GameState.diving:
		_world.hud.toast("Not under water")
	return GameState.diving


func craft(recipe: Dictionary, times: int = 1) -> void:
	if _world.is_over():
		return
	if recipe.get("near", "") == "fire" and not Crafting.costless and not _world.survival.can_cook():
		_world.hud.toast("Stand by a campfire to cook")
		return
	for station: Array in [["pot", _world.survival.near_pot, "cooking pot"], ["oven", _world.survival.near_oven, "oven"]]:
		if recipe.get("near", "") == station[0] and not Crafting.costless and not station[1].call():
			_world.hud.toast("Stand by %s %s" % ["an" if station[0] == "oven" else "a", station[2]])
			return
	if recipe.get("near", "") == "furnace" and not Crafting.costless and not _world.survival.near_furnace():
		_world.hud.toast("Stand by a furnace to smelt")
		return
	if recipe.get("near", "") == "core_forge" and not Crafting.costless and not _world.survival.near_core_forge():
		_world.hud.toast("Only an ancient forge melts this. Look for one in the silent foundry of the Core", 4.0)
		return
	if recipe.get("near", "") == "anvil" and not Crafting.costless and not _world.survival.near_anvil():
		_world.hud.toast("Stand by an anvil to forge")
		return
	var made := Crafting.output_id(recipe, _world.inventory)   # before the ingredients are gone
	var amount := int(Crafting.result(recipe, _world.inventory, times)[made])
	var main := String(recipe["inputs"].keys()[0])
	var used: String = Crafting.ingredient(recipe, main, _world.inventory, times)["item"]
	if Crafting.craft(recipe, _world.inventory, times):
		var saved := _save_material(recipe, used, times)
		_world.audio.play("craft")
		GameState.count("cooked" if recipe.get("near", "") in ["fire", "pot", "oven"] else "crafted", times)
		_world.effects.use("craft", made)
		if ItemDefs.slot(made) != "" and _world.survival.is_upgrade(made):
			_world.survival.wear(made)
			return
		if made == "raft" or BoatDefs.is_boat(made):
			_world.hud.toast("Hold the %s and right click %s!" % [ItemDefs.display_name(made).to_lower(), "water" if _world.map != null else "the sea"], 4.0)
		else:
			_world.hud.toast("Crafted %s%s" % [ItemDefs.display_name(made), " x%d" % amount if amount > 1 else ""] + saved)
	elif Crafting.is_capped(recipe, _world.inventory):
		_world.hud.toast("You already have a %s" % Crafting.display_name(recipe))
	else:
		_world.hud.toast("Not enough materials")


## In a workshop one in four things made at a furnace or anvil gives back one of its main
## material. Returns words for the message.
func _save_material(recipe: Dictionary, used: String, times: int) -> String:
	if Crafting.costless or not recipe.get("near", "") in ["furnace", "anvil"] or not _world.rooms.here("workshop"):
		return ""
	var back := floori(times * Balance.num("rooms", "workshop_saves") + randf())
	if back == 0:
		return ""
	_world.building.keep({used: back}, _world.world_to_cell(_world.player.position))
	return ". Saved %d %s" % [back, ItemDefs.display_name(used).to_lower()]


## True if this water connects to the edge of the map (so not an inland pond).
func reaches_open_sea(start: Vector2i) -> bool:
	var queue: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		if _world.map == null and (cell.x <= 0 or cell.y <= 0 or cell.x >= _world.MAP_W - 1 or cell.y >= _world.MAP_H - 1):
			return true
		# no edge to reach on the endless map: a big enough body of water is the sea
		if _world.map != null:
			if queue.size() >= SEA_SIZE:
				return true
		for d in _world.DIRS4:
			var next: Vector2i = cell + d
			if not seen.has(next) and _world.get_tile(next) == _world.T.WATER:
				seen[next] = true
				queue.append(next)
	return false
