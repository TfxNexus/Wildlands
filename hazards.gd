class_name Hazards
extends Node
## Dangerous ground: slows the player and may hurt. Rules are "hazard" in data/tiles.json.

const GRACE_SECONDS := 0.3  # time to step back off before the first hit
const TANGLED := 0.55       # of your speed, with something sticky on you

var _world: Node2D
var _on := -1      # hazard tile the player stands on, or -1
var _timer := 0.0
var _tangled := 0.0   # seconds left


func _init(world: Node2D) -> void:
	_world = world


func _process(delta: float) -> void:
	advance(delta)


## Something sticky hit you, such as the web of the spider queen: you walk slowly for a while.
func tangle(seconds: float) -> void:
	if seconds > 0.0:
		_tangled = maxf(_tangled, seconds)
		_world.hud.toast("You are caught in a web", 1.5)


func advance(delta: float) -> void:
	if _world.is_over():
		return
	_tangled = maxf(0.0, _tangled - delta)
	var type: int = _world.get_tile(_world.world_to_cell(_world.player.position))
	var rule: Dictionary = TileDefs.get_def(type).get("hazard", {})
	if rule.is_empty() or _world.companions.is_steady(TileDefs.get_def(type)["name"]):
		_on = -1
		_world.player.speed_scale = (TANGLED if _tangled > 0.0 else 1.0) * _world.weather.here("slow")
		return
	_world.player.speed_scale = float(rule["slow"]) * _world.weather.here("slow")
	if type != _on:
		_on = type
		_timer = GRACE_SECONDS
		_world.hud.toast(rule["message"])
	_timer -= delta
	if _timer > 0.0:
		return
	_timer += float(rule["every"])
	if float(rule["damage"]) > 0.0:
		_world.player.flash_hurt()
		_world.audio.play("hurt")
		_world.stats.damage(float(rule["damage"]) * (1.0 - _world.survival.worn_share("keep_cool") if rule.get("heat", false) else 1.0), "heat" if rule.get("heat", false) else "hazard")
		_world.stats.add_poison(float(rule.get("poison", 0.0)))
