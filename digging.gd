class_name Digging
extends RefCounted
## Digging down (1.9, D-045): a shovel takes soft ground, a pickaxe stone and ice (D-077). Open ground goes through three stages, then
## becomes a hole with a ladder to the same place underground. Endless map only.
## The stages are the "dig_next" chain in data/tiles.json. Every strike brings up a block,
## which you can lay somewhere else or put back to fill the hole (ground_blocks.gd).
## The shovel also digs out tree stumps, so the tree stays gone (A-12, A-13).

const STUMP_STRIKES := 3
const STONE_STRIKES := 3  # for stone and ice, one less for every step of the pickaxe
const TOOLS := {"dig": "shovel", "mine": "pickaxe"}
const NOWHERE := Vector2i(1 << 30, 0)

var _world: Node2D
var _fresh := NOWHERE  # the hole you just dug, until you let go of the button: no messages about it
var _paused := false   # a pickaxe just broke a rock: it leaves the ground alone until you let go


func _init(world: Node2D) -> void:
	_world = world


## What a "dig" or "mine" tool can do to the ground on a cell: "ok", "bad" (it takes the
## other tool) or "" (nothing). A pickaxe only counts as wrong in a pit.
func judge(cell: Vector2i, kind: String) -> String:
	var def := TileDefs.get_def(_world.get_tile(cell))
	if _world.get_tile(cell) == _world.T.DUG_HOLE:
		return "ok" if kind == "dig" else ""
	if not def.has("dig_next"):
		return ""
	if def.has("stump") or (_world.map == null and Levels.of(cell) == 0):
		return "ok" if kind == "dig" else ""
	if _world.blocks.tool_for(cell) == kind:
		return "ok"
	return "bad" if kind == "dig" or def.has("dig") else ""


## One strike with the shovel or pickaxe in hand. Returns true if it works on this cell,
## whether or not it could dig. `quiet` leaves out the messages.
func dig(cell: Vector2i, quiet: bool = false) -> bool:
	var type: int = _world.get_tile(cell)
	var def := TileDefs.get_def(type)
	var kind := ItemDefs.tool_kind(_world.inventory.held())
	var hole: bool = type == _world.T.DUG_HOLE and kind != "mine"
	if hole:
		if cell != _fresh and not quiet:
			_world.hud.toast("Hold a ground block and right click to fill the hole")
		return true
	if kind == "mine" and (_paused or cell == _fresh):
		return TileDefs.harvest(type).is_empty()
	var next: String = def.get("dig_next", "")
	var fits := judge(cell, kind)
	if fits == "":
		return false
	var why := "" if def.has("stump") else _why_not(cell)
	if why == "" and fits == "bad":
		why = "%s needs a %s" % [ItemDefs.display_name(_world.blocks.next_block(cell)), TOOLS[_world.blocks.tool_for(cell)]]
	var need := 1
	if kind == "mine":
		need = maxi(1, STONE_STRIKES - ItemDefs.tool_bonus("mine", _world.inventory) - int(_world.stats.boon_value("digger")) - int(_world.survival.worn_value("work")))
	if why == "" and not _world.stats.spend_stamina(Balance.num("stamina", "dig_cost") / need):
		why = "Too tired. Rest a moment"
	if why != "":
		if not quiet:
			_world.hud.toast(why)
		return true
	_world.audio.play("mine")
	if def.has("stump"):
		if _world.effects.strike(cell, STUMP_STRIKES):
			_world.regrow_timers.erase(cell)
			_world.set_tile(cell, TileDefs.id_of(next))
			_world._gathering.give([{"item": def["kinds"][_world._chunks.look_of(cell) % def["kinds"].size()], "min": 1, "max": 1}], _world.cell_to_world(cell))
		return true
	if kind == "mine":
		if not _world.effects.strike(cell, need):
			return true
		_fresh = cell
	else:
		_world.effects.strike(cell, 99)  # chips and a shake; the tile itself shows the progress
	_world.regrow_timers.erase(cell)
	_world._gathering.give([{"item": _world.blocks.dig_out(cell), "min": 1, "max": 1}], _world.cell_to_world(cell))
	if Levels.of(cell) != 0:
		next = _cave_floor(cell)
	if _world.original_tile(cell) == _world.T.WATER:
		GameState.laid.erase(cell)
		next = "WATER"  # land you made in the water goes back to water
	_world.set_tile(cell, TileDefs.id_of(next))
	_world.blocks.flood(cell)
	if next == "DUG_HOLE":
		_world.effects.clear(cell)
		_fresh = cell
		_world.hud.toast("A way down. Right click the hole", 3.0)
	return true


## The mouse button is up.
func let_go() -> void:
	_fresh = NOWHERE
	_paused = false


## Keeps a held pickaxe from digging on where a rock or wall just stood.
func pause() -> void:
	_paused = true


## A hole gets its first block, or a mine shaft is taken down: the ladder below it goes (A-13).
func close_below(cell: Vector2i) -> void:
	var below := Levels.on(cell, Levels.layer(cell) - 1)
	if _world.get_tile(below) == _world.T.CAVE_EXIT:
		_world.set_tile(below, _world.T.CAVE_FLOOR)


## Open ground like there was before digging: what grew there does not come back.
func ground_before(cell: Vector2i) -> int:
	var type: int = _world.original_tile(cell)
	for i in 3:  # at most tree, stump, bare ground
		var def := TileDefs.get_def(type)
		if def.has("stump"):
			type = TileDefs.id_of(def["dig_next"])
		elif def["walkable"]:
			return type
		elif def.has("harvest"):
			type = TileDefs.id_of(def["harvest"]["becomes"])
	return type if TileDefs.is_walkable(type) else TileDefs.id_of("GRASS")


## What is below a block laid in a cave: the rock, or the water that was there.
func _cave_floor(cell: Vector2i) -> String:
	var was := TileDefs.get_def(_world.original_tile(cell))
	return was["name"] if was["walkable"] else "CAVE_FLOOR"


func _why_not(cell: Vector2i) -> String:
	if Levels.of(cell) != 0:  # only what you laid there comes up
		return "" if _world.get_tile(cell) != _world.original_tile(cell) else "Solid rock. You can't dig any deeper"
	if _world.map == null:
		return "The ground is too hard here. New worlds can be dug"
	if _world.heights.is_slope(cell):
		return "You can't dig into a slope yet"
	if _world.landmarks.blocks(cell):
		return "Something is in the way"
	for level in range(1, _world.heights.at(cell) + 1):
		if _world.inside.is_dug(Levels.on(cell, level)):
			return "There is a tunnel right below"
	var below := Levels.on(cell, -1)
	_world.map.ensure(below)
	if TileDefs.get_def(_world.get_tile(below)).get("built", false):
		return "You built something right below"
	if _world.get_tile(below) == _world.T.CAVE_CHEST:
		return "Something is in the way"
	return ""
