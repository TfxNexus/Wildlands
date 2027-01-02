class_name Gathering
extends RefCounted
## Using and swinging: harvesting (rules in data/tiles.json), fishing, hunting rewards and regrowth.

const REGROW_RETRY_SECONDS := 10.0  # when something is standing where a tree wants to grow

var _world: Node2D
var _told_stump := false  # the hint about stumps has been shown


func _init(world: Node2D) -> void:
	_world = world


func interact() -> void:
	if _world.is_over():
		return
	if _world.carts.is_riding():
		_world.carts.get_out()
		return
	var cell: Vector2i = _world.target_cell()
	if GameState.diving:
		_world.diving.reach(cell)
		return
	if _world.beacons.use(cell) or _world.people.greet(cell) or _world.companions.use(cell) or _world.keeping.use(cell) or _world.kitchen.use(cell) or _world.field_things.use(cell) or _world.machines.use(cell) or _world.power.use(cell) or _world.defence.use(cell) or _world.trade.use(cell) or _world.works.use(cell) or _world.bosses.use(cell):
		return
	if _world.building.interact(cell) or _world.landmarks.interact(cell) or _world.caves.interact(cell) or _world.lifts.interact(cell) or _world.portals.interact(cell) or _world.farm.use(cell):
		return
	var type: int = _world.get_tile(cell)
	if type == _world.T.WATER:
		if _world.seabed.use(cell):
			return
		if not _world.survival.use_water(cell):
			if ItemDefs.has_tool("fish", _world.inventory) \
					or (Levels.of(cell) == 0 and _world._actions.reaches_open_sea(cell)):
				_fish(cell)
			else:
				_world.hud.toast("You're not thirsty yet")
		return
	strike(cell)


## One hit on whatever can be harvested on a cell. Does nothing to anything else.
## `quiet` leaves out the messages about why it did not work.
func strike(cell: Vector2i, quiet: bool = false) -> void:
	if Dungeons.is_hard(_world, cell):
		if not quiet:
			_world.hud.toast("No pick gets through these walls. Look for a key")
		return
	if _world.farm.strike(cell, quiet):
		return
	if ItemDefs.tool_kind(_world.inventory.held()) in ["dig", "mine"] and _world.digging.dig(cell, quiet):
		return
	var rule := TileDefs.harvest(_world.get_tile(cell))
	if rule.is_empty():
		return
	if rule.has("tool") and not ItemDefs.has_tool(rule["tool"], _world.inventory):
		if not quiet:
			_world.hud.toast("Hold your tool (1-9)" if ItemDefs.owns_tool(rule["tool"], _world.inventory) \
				else String(rule["missing_tool"]).replace("(C ", "(%s " % Keybinds.name_of("craft")))
		return
	if Levels.is_inside(cell) and _world.inside.why_not(cell) != "":
		if not quiet:
			_world.hud.toast(_world.inside.why_not(cell))
		return
	var kind := kind_at(cell, rule)
	var tier := tier_needed(rule, kind)
	if ItemDefs.tool_tier("mine", _world.inventory) < tier:
		if not quiet:
			var what := ItemDefs.display_name(kind) + " is too" if ItemDefs.value(kind, "tier") >= tier else "Too"
			_world.hud.toast("%s hard. Needs %s pick" % [what, ["a copper", "a copper", "an iron", "a steel", "an adamant"][tier]])
		return
	var need := hits_needed(rule, kind)
	var cost := stamina_cost(rule) / need
	if cost > 0.0 and not _world.stats.spend_stamina(cost):
		if not quiet:
			_world.hud.toast("Too tired. Rest a moment")
		return
	if rule.get("sound", "") != "chop" and rule.get("sound", "") != "mine":
		_world.effects.use("pick", "", Vector2(cell - _world.world_to_cell(_world.player.position)))
	if rule.get("sound", "") == "mine":
		_world.cave_ins.disturb(cell)
	if not _world.effects.strike(cell, need):
		if rule.has("sound"):
			_world.audio.play(rule["sound"])
		return
	var job := {"chop": "trees", "mine": "rocks"}
	GameState.count(job.get(rule.get("sound", ""), "plants"))
	if rule.has("regrow_seconds"):
		_world.regrow_timers[cell] = randf_range(rule["regrow_seconds"], rule.get("regrow_seconds_max", rule["regrow_seconds"]))
	var drops := Materials.sort_drops(rule["drops"], _world, cell, _world._chunks.look_of(cell))
	if TileDefs.get_def(_world.get_tile(cell)).has("find"):
		_world.seasons.clear(cell)   # the ground it stood on
	else:
		_world.set_tile(cell, TileDefs.id_of(rule["becomes"]))
	if rule.has("sound"):
		_world.audio.play(rule["sound"])
	if rule.get("sound", "") == "chop":
		_world.farm.look_for_sapling(cell)
	if rule.get("sound", "") == "mine":
		_world.digging.pause()  # the ground under the rock stays until you press again
	if not _told_stump and TileDefs.get_def(_world.get_tile(cell)).has("stump"):
		_told_stump = true
		_world.hud.toast("It grows back. Dig the stump out to stop it", 3.0)
	_give(drops, _world.cell_to_world(cell))


## The wood or stone on a cell, "" if it is neither. Ore is ore, whatever stone it lies in.
func kind_at(cell: Vector2i, rule: Dictionary) -> String:
	if rule.get("sound", "") == "mine" and rule["drops"][0]["item"] != "stone":
		return ""
	return Materials.kind_of(rule["drops"], _world, cell, _world._chunks.look_of(cell))


## Which pickaxe this takes: 0 any, 1 copper, 2 iron.
func tier_needed(rule: Dictionary, kind: String) -> int:
	return maxi(int(rule.get("tier", 0)), int(ItemDefs.value(kind, "tier")))


## Trees and rocks take several hits, more or fewer by what they are made of; a better tool
## in hand needs fewer. Plants take one.
func hits_needed(rule: Dictionary, made_of: String = "") -> int:
	var kind: String = rule.get("sound", "")
	if ItemDefs.classic_tools or (kind != "chop" and kind != "mine"):
		return 1
	return maxi(1, 5 + int(ItemDefs.value(made_of, "hard")) - mini(3, ItemDefs.tool_bonus(kind, _world.inventory)) - int(_world.stats.boon_value("digger")) - int(_world.survival.worn_value("work")) - (int(Gear.value(_world.inventory.held_make(), "sure")) if ItemDefs.has_tool(kind, _world.inventory) else 0))


## Chopping and mining tire you out; a good tool makes it easier. Picking is free.
func stamina_cost(rule: Dictionary) -> float:
	var kind: String = rule.get("sound", "")
	if kind != "chop" and kind != "mine":
		return 0.0
	var cost := Balance.num("stamina", kind + "_cost")
	if ItemDefs.has_tool(kind, _world.inventory):
		cost *= Balance.num("stamina", "tool_cost_factor") * (1.0 - Gear.value(_world.inventory.held_make(), "light_work"))
	return cost


## Drops loot at `at` (the player's feet if not given). `pulled` makes it fly over.
func _give(drops: Array, at: Vector2 = Vector2.INF, pulled: bool = false) -> void:
	if at == Vector2.INF:
		at = _world.player.position
	var parts := PackedStringArray()
	for drop: Dictionary in drops:
		if randf() >= float(drop.get("chance", 1.0)):
			continue
		var amount := randi_range(int(drop["min"]), int(drop["max"]))
		if amount <= 0:
			continue
		if drop.has("bonus"):
			amount += ItemDefs.tool_bonus(drop["bonus"], _world.inventory)
		var id: String = drop["item"]
		var quality := int(drop.get("quality", 0))
		var cap := ItemDefs.max_stack(id)
		if not Drops.instant:
			if cap > 0:
				amount = mini(amount, cap)
				if not worth_taking(id, quality):   # not worth leaving on the ground
					continue
			# spread different items out a little so each one shows
			_world.drops.spawn(id, amount, quality, at + Vector2.from_angle(randf() * TAU) * randf_range(6, 12), pulled, at)
			continue
		if cap > 0:
			amount = mini(amount, cap - _world.inventory.count(id))
			if amount <= 0 or not worth_taking(id, quality):
				continue
		_world.inventory.add(id, amount, quality)
		parts.append("+%d %s" % [amount, ItemStats.named(id, quality)])
	if not parts.is_empty():
		_world.hud.toast(" ".join(parts))


## Found gear you carry already is left behind, unless this piece is better or has another
## enchantment.
func worth_taking(id: String, make: int) -> bool:
	var inventory: Inventory = _world.inventory
	if inventory.count(id) == 0:
		return true
	if inventory.count(id) >= ItemDefs.max_stack(id) or inventory.find_piece(id, make) >= 0:
		return false
	return Gear.enchantment(make) > 0 or Gear.rank(make) > Gear.rank(inventory.quality(id))


func _fish(cell: Vector2i) -> void:
	if not ItemDefs.has_tool("fish", _world.inventory):
		_world.hud.toast("Need a fishing rod (%s to craft)" % Keybinds.name_of("craft"))
	elif not _world.fishing.active:
		_world.fishing.start(cell, _world.player.position)
		_world.hud.toast("Wait until the float goes under, then click")


func on_fishing_finished(caught: bool) -> void:
	var water: Vector2 = _world.fishing.water()
	_world.effects.use("reel", "")
	if not caught:
		_world.hud.toast("It got away")
		return
	# near a shoal they bite at once, and two come up together (2.0)
	var shoal: WaterCreature = _world.water_life.shoal_near(water) if _world.water_life != null else null
	_world.audio.play("craft")
	var fish: Array = []
	for i in (2 if shoal != null else 1):
		fish.append({"item": _world.fishing.fish if i == 0 and _world.fishing.fish != "" else Catches.at(_world, _world.fishing.cell), "min": 1, "max": 1})
	for one: Dictionary in fish:
		_world.collection.add("fish", one["item"], 1)
	_give(fish, water, true)
	if shoal != null:
		shoal.scatter()
		_world.hud.toast("Two fish from the shoal!")


func on_animal_killed(creature: Dictionary, elite: bool = false, at: Vector2 = Vector2.INF) -> void:
	if creature["id"] == "rabbit":
		GameState.rabbits_hunted += 1
	GameState.count("animals")
	_give(_loot(creature["id"], elite), at)


func on_slime_slain(elite: bool = false, at: Vector2 = Vector2.INF, table: String = "slime") -> void:
	GameState.slimes_slain += 1
	GameState.count("slimes")
	_give(_loot(table, elite), at)


## An elite drops its table twice, plus something from the "elite" table.
func _loot(table: String, elite: bool) -> Array:
	var drops := DropTables.roll(table)
	if randf() < _world.survival.worn_share("luck") or (table == "slime" and _world.events.is_on("slimes")) or (table != "elite" and _world.seasons.is_feast_of("winter") and _world.clock.is_night()):
		drops.append_array(DropTables.roll(table))
	if elite:
		GameState.count("elites")
		drops.append_array(DropTables.roll(table))
		drops.append_array(DropTables.roll("elite"))
	return drops


## Hands the player a list of drops (used by loot chests too).
## `pulled` makes them fly to you, as what lies on water could not be picked up.
func give(drops: Array, at: Vector2 = Vector2.INF, pulled: bool = false) -> void:
	_give(drops, at, pulled)


func update_regrow(delta: float) -> void:
	var timers: Dictionary = _world.regrow_timers
	for cell: Vector2i in timers.keys():
		timers[cell] -= delta * _world.seasons.pace(cell)
		if timers[cell] > 0.0:
			continue
		var original: int = _world.original_tile(cell)
		var now: int = _world.get_tile(cell)
		var rule := TileDefs.harvest(original)
		if not rule.is_empty() and TileDefs.id_of(rule["becomes"]) == now:
			# don't grow something solid on top of whoever is standing there
			if TileDefs.is_walkable(now) and not TileDefs.is_walkable(original) and _is_occupied(cell):
				timers[cell] = REGROW_RETRY_SECONDS
				continue
			_world.set_tile(cell, original)
		timers.erase(cell)


## True if the player or a creature is on or right next to a cell.
func _is_occupied(cell: Vector2i) -> bool:
	var pos: Vector2 = _world.cell_to_world(cell)
	if _world.player.position.distance_to(pos) < _world.TILE * 2:
		return true
	for creature: Node2D in _world.creatures():
		if creature.position.distance_to(pos) < _world.TILE:
			return true
	return false
