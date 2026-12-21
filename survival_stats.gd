class_name SurvivalStats
extends RefCounted
## Health and hunger. Call tick(delta) every frame while the player is alive.

signal changed
signal died

const MAX_HEALTH := 100.0
const MAX_HUNGER := 100.0
const HUNGER_DRAIN := 0.35       # hunger lost per second
const STARVE_DAMAGE := 2.0       # health lost per second at 0 hunger
const REGEN_RATE := 0.8          # health gained per second while well fed
const REGEN_MIN_HUNGER := 60.0   # hunger needed to regenerate

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var is_dead := false


func tick(delta: float) -> void:
	if is_dead:
		return
	hunger = maxf(0.0, hunger - HUNGER_DRAIN * delta)
	if hunger <= 0.0:
		damage(STARVE_DAMAGE * delta)
	elif hunger >= REGEN_MIN_HUNGER and health < MAX_HEALTH:
		health = minf(MAX_HEALTH, health + REGEN_RATE * delta)
	changed.emit()


func damage(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		is_dead = true
		died.emit()
	changed.emit()


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(MAX_HEALTH, health + amount)
	changed.emit()


func eat(amount: float) -> void:
	if is_dead:
		return
	hunger = minf(MAX_HUNGER, hunger + amount)
	changed.emit()
