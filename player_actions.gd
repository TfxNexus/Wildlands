class_name PlayerActions
extends RefCounted
## What the player does with what they carry: eating, placing, crafting and launching the raft.

## Items that can be placed with Q, and the tile each one becomes.
const PLACE_TILE := {"campfire": "CAMPFIRE", "leanto": "LEANTO"}
const RAFT_PATH := "res://assets/art/raft.png"

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


func eat() -> void:
	if _world.is_over() or _world.stats.hunger >= SurvivalStats.MAX_HUNGER:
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
		if score < best_score:
			best_score = score
			best = id
	return best


## Eats or drinks one of an item and applies everything it does.
func consume(id: String) -> void:
	if not _world.inventory.remove(id, 1):
		return
	var stats: SurvivalStats = _world.stats
	stats.eat(ItemDefs.food_value(id))
	stats.drink(ItemDefs.value(id, "drink"))
	stats.feed_well(ItemDefs.value(id, "well_fed"))
	stats.warm_up(ItemDefs.value(id, "warm"))
	if ItemDefs.cures(id):
		stats.cure()
	GameState.count("meals" if ItemDefs.food_value(id) > 0.0 else "drinks")
	_world.audio.play("eat")
	if randf() < ItemDefs.value(id, "risk"):
		stats.add_poison(ItemDefs.value(id, "poison"))
		_world.hud.toast("Ugh, that was bad! Cook it next time", 2.0)
		return
	_world.hud.toast("%s %s" % ["Ate" if ItemDefs.food_value(id) > 0.0 else "Drank", ItemDefs.display_name(id)])


## H: uses the first healing item you carry. Salve also cures poison.
func heal() -> void:
	if _world.is_over() or (_world.stats.health >= SurvivalStats.MAX_HEALTH and _world.stats.poison <= 0.0):
		return
	for id in ItemDefs.order():
		if ItemDefs.heal_value(id) > 0.0 and _world.inventory.remove(id, 1):
			_world.stats.cure()
			_world.stats.heal(ItemDefs.heal_value(id))
			_world.audio.play("eat")
			_world.hud.toast("Used %s" % ItemDefs.display_name(id))
			return
	_world.hud.toast("No salve (craft from herbs)")


## Q: places the first placeable item you carry (a campfire) on the tile you face.
func place() -> void:
	if _world.is_over():
		return
	if _world.inventory.count("raft") > 0 and _world.get_tile(_world.target_cell()) == _world.T.WATER:
		_launch_raft(_world.target_cell())
		return
	for id in ItemDefs.order():
		if PLACE_TILE.has(id) and _world.inventory.count(id) > 0:
			var cell: Vector2i = _world.target_cell()
			if not _can_place_on(cell):
				_world.hud.toast("Can't place that here")
				return
			_world.inventory.remove(id, 1)
			_world.set_tile(cell, TileDefs.id_of(PLACE_TILE[id]))
			_world.hud.toast("Placed %s" % ItemDefs.display_name(id))
			return
	_world.hud.toast("Face the sea to launch the raft" if _world.inventory.count("raft") > 0 else "Nothing to place")


## Items can only be placed on open ground.
func _can_place_on(cell: Vector2i) -> bool:
	var def := TileDefs.get_def(_world.get_tile(cell))
	return def["walkable"] and not def.has("hazard") and not _world.landmarks.blocks(cell)


func craft(recipe: Dictionary) -> void:
	if _world.is_over():
		return
	if recipe.get("near", "") == "fire" and not _world.survival.near_fire():
		_world.hud.toast("Stand by a campfire to cook")
		return
	if Crafting.craft(recipe, _world.inventory):
		_world.audio.play("craft")
		GameState.count("cooked" if recipe.get("near", "") == "fire" else "crafted")
		if Crafting.output_id(recipe) in Survival.CLOTHES:
			_world.survival.wear(Crafting.output_id(recipe))
			return
		if Crafting.output_id(recipe) == "raft":
			_world.hud.toast("Face the sea and press Q!", 4.0)
		else:
			_world.hud.toast("Crafted %s" % Crafting.display_name(recipe))
	elif Crafting.is_capped(recipe, _world.inventory):
		_world.hud.toast("You already have a %s" % Crafting.display_name(recipe))
	else:
		_world.hud.toast("Not enough materials")


## True if this water connects to the edge of the map (so not an inland pond).
func reaches_open_sea(start: Vector2i) -> bool:
	var queue: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		if cell.x <= 0 or cell.y <= 0 or cell.x >= _world.MAP_W - 1 or cell.y >= _world.MAP_H - 1:
			return true
		for d in _world.DIRS4:
			var next: Vector2i = cell + d
			if not seen.has(next) and _world.get_tile(next) == _world.T.WATER:
				seen[next] = true
				queue.append(next)
	return false


func _launch_raft(cell: Vector2i) -> void:
	if not reaches_open_sea(cell):
		_world.hud.toast("This water doesn't reach the sea")
		return
	_world.inventory.remove("raft", 1)
	var raft := Sprite2D.new()
	raft.texture = load(RAFT_PATH)
	raft.position = _world.ground.map_to_local(cell)
	_world.add_child(raft)
	_world.won = true
	GameState.count("wins")
	Totals.save()
	_world.stats_screen.enabled = false
	_world.stats_screen.set_open(false)
	_world.minimap.set_full(false)
	_world.clock.running = false
	_world.spawner.active = false
	_world.spawner.despawn_all()
	_world.fishing.cancel()
	_world.craft_menu.enabled = false
	_world.craft_menu.set_open(false)
	_world.pause_menu.enabled = false
	_world.player.locked = true
	_world.marker.visible = false
	_world.audio.play("craft")
	var seconds := int(GameState.play_seconds)
	_world.hud.show_win("Days survived: %d\nTime: %d:%02d\nSlimes slain: %d\nRabbits hunted: %d" % [
		_world.clock.day, floori(seconds / 60.0), seconds % 60, GameState.slimes_slain, GameState.rabbits_hunted])
