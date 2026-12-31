class_name Kitchen
extends RefCounted
## The kitchen (2.9, D-136): pots and ovens to cook at, racks that dry food so it keeps, and food
## that goes bad, for players who switch that on. Meals are items with a "boon" (data/items.json),
## see SurvivalStats.BOONS. Recipes are in data/recipes.json.
##
## GameState.racks: cell -> {"item": what it becomes, "count", "done": 0 to 1}. Time passes for
## all of them wherever you are, asleep too (advance()).

const HOLDS := 4
const DRIED: Array[String] = ["jerky", "dried_fish", "dried_fruit", "dried_seaweed"]   # in the order of kitchen.png
const SPOILED := "spoiled_food"

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world
	_world.tile_changed.connect(_on_tile_changed)


static func _is_rack(tile: int) -> bool:
	return TileDefs.get_def(tile).has("rack")


## Right click or the use key. False if there is nothing of a kitchen here.
func use(cell: Vector2i) -> bool:
	if _world.player.boating:
		return false
	var def := TileDefs.get_def(_world.get_tile(cell))
	if def.has("cooks"):
		_world.effects.pop(_world._chunks.objects.get(cell))
		_world.craft_menu.open_for(def["cooks"])
		return true
	if def.has("rack"):
		_use_rack(cell)
		return true
	return false


# --- Drying -----------------------------------------------------------------------------------

func _use_rack(cell: Vector2i) -> void:
	var held: String = _world.inventory.held()
	var into := ItemDefs.dries_to(held)
	var it: Dictionary = GameState.racks.get(cell, {})
	if not it.is_empty() and it["done"] >= 1.0:
		GameState.racks.erase(cell)
		GameState.count("preserved", it["count"])
		_world.audio.play("chop")
		_world.redraw(cell)
		_world._gathering.give([{"item": it["item"], "min": it["count"], "max": it["count"]}], _world.cell_to_world(cell))
		return
	if it.is_empty() and into == "":
		_world.hud.toast("Hang up raw meat, fish or fruit to dry. Dried food never goes bad", 3.0)
		return
	var free: int = HOLDS - int(it.get("count", 0))
	if into == "" or free == 0 or into != it.get("item", into):
		_world.hud.toast("%s: %d%% dry" % [ItemDefs.display_name(it["item"]), int(100.0 * it["done"])])
		return
	var more: int = free if Crafting.costless else mini(free, _world.inventory.count(held))
	if not Crafting.costless:
		_world.inventory.remove(held, more)
	var before := int(it.get("count", 0))
	# what is added is still wet
	GameState.racks[cell] = {"item": into, "count": before + more, "done": float(it.get("done", 0.0)) * before / (before + more)}
	_world.effects.use("pick", "", Vector2(cell - _world.world_to_cell(_world.player.position)))
	_world.audio.play("click")
	_world.redraw(cell)
	if before + more < HOLDS:
		_world.hud.toast("There is room for %d more" % (HOLDS - before - more))


## Also while you are far away or asleep.
func advance(delta: float) -> void:
	for cell: Vector2i in GameState.racks:
		var it: Dictionary = GameState.racks[cell]
		if it["done"] < 1.0:
			it["done"] = minf(1.0, it["done"] + delta / Balance.num("kitchen", "dry"))
			if it["done"] >= 1.0:
				_world.redraw(cell)


## Which picture of a rack to show.
func column(cell: Vector2i) -> int:
	if not GameState.racks.has(cell):
		return 0
	var it: Dictionary = GameState.racks[cell]
	return DRIED.find(it["item"]) * 8 + (4 if it["done"] >= 1.0 else 0) + int(it["count"])


## What hung there falls down, dry or not.
func _on_tile_changed(cell: Vector2i, _old: int, new: int) -> void:
	if not GameState.racks.has(cell) or _is_rack(new):
		return
	var it: Dictionary = GameState.racks[cell]
	GameState.racks.erase(cell)
	if it["done"] >= 0.5 and not Crafting.costless:
		_world._gathering.give([{"item": it["item"], "min": it["count"], "max": it["count"]}], _world.cell_to_world(cell))


# --- Going bad --------------------------------------------------------------------------------

## Every dawn a share of the fresh food you carry goes bad, half as much in chests. An item
## "keeps" about so many days; without that number it keeps for good. Returns how much went bad.
func spoil() -> int:
	var gone := 0
	var bag: Dictionary = _world.inventory.all()
	for id: String in bag:
		var bad := _bad(id, bag[id], 1.0)
		if bad > 0 and _world.inventory.remove(id, bad):
			_world.inventory.add(SPOILED, bad)
			gone += bad
	for cell: Vector2i in GameState.storage:
		var slots: Array = GameState.storage[cell]
		var inside := ChestSlots.totals(slots)
		for id: String in inside:
			var bad := _bad(id, inside[id], Balance.num("kitchen", "chest"))
			if bad > 0:
				ChestSlots.remove(slots, id, bad)
				ChestSlots.add(slots, SPOILED, bad, 0)
				gone += bad
	return gone


static func _bad(id: String, amount: int, share: float) -> int:
	var keeps := ItemDefs.value(id, "keeps")
	return mini(amount, int(amount * share / keeps + randf())) if keeps > 0.0 else 0


# --- Creative mode ----------------------------------------------------------------------------

## A pot, an oven, a rack and a table around you. False if there is no room for all of them.
func make_kitchen(around: Vector2i) -> bool:
	var spots := {Vector2i(-2, -2): "cooking_pot", Vector2i(0, -2): "oven", Vector2i(2, -2): "drying_rack", Vector2i(3, 0): "table"}
	for step: Vector2i in spots:
		if not _world.building.can_place(spots[step], around + step):
			return false
	for step: Vector2i in spots:
		_world.building.put(spots[step], around + step)
	return true


func dry_all() -> int:
	advance(Balance.num("kitchen", "dry"))
	return GameState.racks.size()


# --- Saving -----------------------------------------------------------------------------------

## [x, y, level, what (in DRIED), how many, how dry] each.
static func to_rows(racks: Dictionary) -> Array:
	return racks.keys().map(func(cell: Vector2i) -> Array:
		return Levels.to_row(cell) + [DRIED.find(racks[cell]["item"]), racks[cell]["count"], racks[cell]["done"]])


## `places` are the changed tiles of the same save.
static func from_rows(rows: Array, places: Dictionary) -> Dictionary:
	var racks := {}
	for row: Array in rows:
		var cell := Levels.from_row(row)
		if places.has(cell) and _is_rack(int(places[cell][WorldData.OBJECT])):
			racks[cell] = {"item": DRIED[clampi(int(row[3]), 0, DRIED.size() - 1)], "count": clampi(int(row[4]), 1, HOLDS), "done": clampf(float(row[5]), 0.0, 1.0)}
	return racks
