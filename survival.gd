class_name Survival
extends Node
## Ties the stats to the world: temperature from the surroundings, sprinting, drinking
## and clothing. The rules that don't need the world are in SurvivalStats.

const CLOTHES: Array[String] = ["coat", "sun_wrap"]  # item ids that can be worn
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
	_world.player.sprint_scale = Balance.num("stamina", "sprint_speed") if sprinting else 1.0
	_check_worn()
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
	var biome: String = TileDefs.get_def(_world.ground_type(_world.world_to_cell(_world.player.position))).get("biome", "")
	if rules["biomes"].has(biome):
		_biome = biome
	var here: Dictionary = rules["biomes"][_biome]
	var temp := float(here["day"]) - float(here["night_drop"]) * CampfireLights.darkness(_world.clock.color)
	temp += Balance.section("clothing").get(GameState.worn, 0.0)
	if is_indoors():
		temp = lerpf(temp, float(rules["comfort"]), float(rules["room_share"]))
	elif is_sheltered():
		temp = lerpf(temp, float(rules["comfort"]), float(rules["shelter_share"]))
	if near_fire() and temp < float(rules["fire_max"]):
		temp = minf(float(rules["fire_max"]), temp + float(rules["fire_heat"]))
	return temp


func near_fire() -> bool:
	return _world.in_safe_zone(_world.player.position)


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
		if site["type"] in ["ruin", "cave"] and Vector2(here - site["cell"]).length() <= float(rules["ruin_tiles"]):
			return true
	return false


# --- Clothing -----------------------------------------------------------------

## G: puts on the next piece of clothing you own, then nothing, and round again.
func change_clothes() -> void:
	if _world.is_over():
		return
	var choices: Array[String] = [""]
	for id in CLOTHES:
		if _world.inventory.count(id) > 0:
			choices.append(id)
	if choices.size() == 1:
		_world.hud.toast("No clothes yet (%s to craft)" % Keybinds.name_of("craft"))
		return
	wear(choices[(choices.find(GameState.worn) + 1) % choices.size()])


func wear(id: String) -> void:
	GameState.worn = id
	_world.hud.toast("Wearing: %s" % (ItemDefs.display_name(id) if id != "" else "nothing extra"))
	_world.stats.changed.emit()


func _check_worn() -> void:
	if GameState.worn != "" and _world.inventory.count(GameState.worn) == 0:
		GameState.worn = ""


# --- Drinking -----------------------------------------------------------------

## E on water. Drinks and fills the waterskin at a fresh pond. Returns true if it did
## something (otherwise the caller may fish).
func use_water(cell: Vector2i) -> bool:
	var stats: SurvivalStats = _world.stats
	var has_skin: bool = _world.inventory.count("waterskin") > 0
	var charges := int(Balance.num("drink", "skin_charges"))
	var thirsty := stats.thirst <= SurvivalStats.MAX_THIRST - 10.0
	var room: bool = has_skin and _world.inventory.count("water") < charges
	if not thirsty and not room:
		return false
	if _world._actions.reaches_open_sea(cell):
		if ItemDefs.has_tool("fish", _world.inventory):
			return false  # fishing in the sea matters more than a reminder
		_world.hud.toast("Salt water. Find a pond")
		return true
	var parts := PackedStringArray()
	if thirsty:
		stats.drink(Balance.num("drink", "fresh_water"))
		GameState.count("drinks")
		parts.append("Drank")
	if room:
		_world.inventory.add("water", charges - _world.inventory.count("water"))
		parts.append("Filled the waterskin")
	_world.audio.play("eat")
	_world.hud.toast(". ".join(parts))
	return true


## T: a swig from the waterskin, or a coconut.
func drink() -> void:
	if _world.is_over() or _world.stats.thirst >= SurvivalStats.MAX_THIRST:
		return
	if _world.inventory.remove("water", 1):
		_world.stats.drink(Balance.num("drink", "skin_water"))
		GameState.count("drinks")
		_world.audio.play("eat")
		_world.hud.toast("Drank from the waterskin")
		return
	for id in ["coconut", "tea", "berries"]:
		if _world.inventory.count(id) > 0:
			_world._actions.consume(id)
			return
	_world.hud.toast("Nothing to drink. E at a pond")
