class_name RunFlow
extends RefCounted
## The big moments of a run: sailing to a new island, dying, waking at a bed, hardcore saving.

const CONFIRM_MSEC := 4000   # right click twice within this to sail
const SAIL_SECONDS := 2.5
const CAUSES := {"starved": "YOU STARVED", "thirst": "DIED OF THIRST", "froze": "YOU FROZE", "chasm": "YOU FELL TOO FAR", "cave_in": "CRUSHED BY ROCK",
	"trap": "CAUGHT IN A TRAP", "heat": "HEATSTROKE", "poison": "POISONED", "drowned": "YOU DROWNED"}

var _world: Node2D
var _asked_at := -CONFIRM_MSEC


func _init(world: Node2D) -> void:
	_world = world


# --- The raft on the endless map ----------------------------------------------

## Right click water with a raft: step aboard. The raft stays in your inventory.
func board(cell: Vector2i) -> void:
	_world.fishing.cancel()
	GameState.boating = true
	_world.player.set_boating(true)
	_world.player.position = _world.cell_to_world(cell)
	_world.audio.play("craft")
	_world.hud.toast("Steer to land and right click it to go ashore. %s to dive" % Keybinds.name_of("dive"), 4.0)


## Right click from aboard: step onto the land you face.
func go_ashore(cell: Vector2i) -> void:
	if GameState.boat != 0:
		_world.boats.land(cell)
		return
	var pos: Vector2 = _world.cell_to_world(cell)
	if not _world.is_walkable(pos):
		_world.hud.toast("Face open land to go ashore")
		return
	_world.fishing.cancel()
	GameState.boating = false
	_world.player.set_boating(false)
	_world.player.position = pos
	_world.audio.play("chop")


# --- Sailing (old fixed islands) ----------------------------------------------

## Right click water with a raft. The first press warns, the second sails.
func try_sail(cell: Vector2i) -> void:
	if not _world._actions.reaches_open_sea(cell):
		_world.hud.toast("This water doesn't reach the sea")
		return
	var now := Time.get_ticks_msec()
	if now - _asked_at > CONFIRM_MSEC:
		_asked_at = now
		_world.hud.toast("Your base stays behind. Right click again to sail", CONFIRM_MSEC / 1000.0)
		return
	_sail(cell)


func _sail(cell: Vector2i) -> void:
	_world.inventory.remove("raft", 1)
	var raft := Boat.still_sprite(_world.player.facing)
	raft.position = _world.cell_to_world(cell)
	_world.add_child(raft)
	_world.sailing = true
	_stop_the_world()
	_world.spawner.despawn_all()
	_world.bosses.dismiss()
	_world.player.locked = true
	_world.audio.play("craft")
	GameState.count("sailed")
	Totals.best("best_island", GameState.island + 1)
	GameState.next_island(_world.clock.day)
	Totals.save()
	_world.hud.show_sailing(GameState.island)
	_world.create_tween().tween_callback(_reload).set_delay(SAIL_SECONDS)


# --- Dying --------------------------------------------------------------------

func on_died() -> void:
	_stop_the_world()
	_world.companions.get_off()
	_world.carts.leave()
	_world.player.carried = null
	_world.player.set_dead()
	_world.audio.play_music("")
	GameState.count("deaths")
	if not GameState.hardcore:
		Waypoints.mark_death(_world.open_air(_world.player.position))
	Totals.save()
	var hint := "%s to start over\nEsc for title" % Keybinds.name_of("restart")
	if GameState.hardcore:
		SaveSystem.delete()
		hint = "Hardcore: this run is gone\n" + hint
	elif GameState.has_bed():
		hint = "%s to wake at your bed\n(half your materials are lost)\nEsc for title" % Keybinds.name_of("restart")
	_world.hud.show_death(CAUSES.get(_world.stats.last_cause, "YOU DIED"), summary() + "\n\n" + hint)


## The run in numbers, for the death screen.
func summary() -> String:
	var seconds := int(GameState.play_seconds)
	var t := GameState.totals
	var where := "" if _world.map != null else " on island %d" % GameState.island
	return "Day %d%s\nTime %d:%02d\nSlimes %d  Hunted %d\nTrees %d  Rocks %d\nCrafted %d  Chests %d" % [
		_world.clock.day, where, floori(seconds / 60.0), seconds % 60,
		GameState.slimes_slain, int(t.get("animals", 0.0)), int(t.get("trees", 0.0)), int(t.get("rocks", 0.0)),
		int(t.get("crafted", 0.0)), int(t.get("chests", 0.0))]


func can_respawn() -> bool:
	return GameState.has_bed() and not GameState.hardcore


## R after dying: the next morning at your bed, lighter than before.
func respawn() -> void:
	var rules := Balance.section("respawn")
	var share := float(rules["material_loss"])
	var items: Dictionary = _world.inventory.all()
	for id: String in items:
		if ItemDefs.max_stack(id) == 0:  # tools, clothes and the raft are kept
			_world.inventory.remove(id, floori(int(items[id]) * share))
	_world.stats.revive(float(rules["health"]), float(rules["hunger"]), float(rules["thirst"]))
	GameState.day = _world.clock.day + 1
	GameState.time = DayNight.START_TIME
	GameState.player_position = _world.building.wake_position()
	GameState.player_level = Levels.of(GameState.bed)
	GameState.facing = Vector2i(0, 1)
	GameState.enemies = []
	GameState.drops = _world.drops.to_rows()  # loot waits where it fell
	GameState.boating = false
	GameState.boat = 0   # it waits where you left it
	GameState.diving = false
	GameState.pending_load = true
	_reload()


## R after dying: a bed brings you back, otherwise it is a new run in the same slot.
func restart() -> void:
	if can_respawn():
		respawn()
		return
	GameState.setup_hardcore = GameState.hardcore
	GameState.setup_look = GameState.look
	_reload()


# --- Hardcore -----------------------------------------------------------------

## Hardcore saves by itself, so quitting can't undo a bad moment.
func autosave() -> void:
	if GameState.hardcore and not _world.is_over():
		_world._saver.save()


func _stop_the_world() -> void:
	_world.clock.running = false
	_world.spawner.active = false
	_world.fishing.cancel()
	_world.marker.visible = false
	_world.minimap.set_full(false)
	_world.craft_menu.enabled = false
	_world.craft_menu.set_open(false)
	_world.storage_menu.set_open(false)
	_world.talk_menu.set_open(false)
	_world.settlement_menu.set_open(false)
	_world.boat_menu.set_open(false)
	_world.companion_menu.set_open(false)
	_world.portal_menu.set_open(false)
	_world.forge_menu.set_open(false)
	_world.journal.set_open(false)
	_world.collection_menu.set_open(false)
	_world.pause_menu.enabled = false
	_world.stats_screen.enabled = false
	_world.stats_screen.set_open(false)


## Rebuilds the world from GameState. (The tests add worlds by hand, so only a world
## that is the current scene reloads itself.)
func _reload() -> void:
	var tree := _world.get_tree()
	if tree.current_scene == _world:
		tree.reload_current_scene()
