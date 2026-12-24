class_name Hazards
extends Node
## Dangerous ground: slows the player and may hurt. Rules are "hazard" in data/tiles.json.

const GRACE_SECONDS := 0.3  # time to step back off before the first hit

var _world: Node2D
var _on := -1      # hazard tile the player stands on, or -1
var _timer := 0.0


func _init(world: Node2D) -> void:
	_world = world


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _world.is_over():
		return
	var type: int = _world.get_tile(_world.world_to_cell(_world.player.position))
	var rule: Dictionary = TileDefs.get_def(type).get("hazard", {})
	if rule.is_empty():
		_on = -1
		_world.player.speed_scale = 1.0
		return
	_world.player.speed_scale = float(rule["slow"])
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
		_world.stats.damage(float(rule["damage"]), "hazard")
		_world.stats.add_poison(float(rule.get("poison", 0.0)))
