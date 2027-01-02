class_name SurvivalStats
extends RefCounted
## Health, hunger, thirst, stamina, body warmth and status effects.
## Call tick(delta, ambient) every frame while the player is alive. Numbers: data/balance.json.

signal changed
signal died

## What a meal does for a while besides filling you: [name, in words]. How much is "boons" in
## data/balance.json. Only one at a time: the last meal counts.
const BOONS := {"strong": ["Strong", "hits harder"], "tough": ["Tough", "less hurts you"], "swift": ["Swift", "walk faster"],
	"tireless": ["Tireless", "tire slowly"], "warm": ["Warm inside", "cold bites less"], "cool": ["Cool head", "heat bites less"],
	"quenched": ["Quenched", "thirst comes slowly"], "filling": ["Satisfied", "hunger comes slowly"], "healing": ["Mending", "heal faster"],
	"cleansing": ["Cleansed", "poison fades fast"], "digger": ["Hard worker", "chop and mine faster"]}

const MAX_HEALTH := 100.0
const MAX_HUNGER := 100.0
const MAX_THIRST := 100.0
const MAX_STAMINA := 100.0
const MAX_WARMTH := 100.0

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var thirst := MAX_THIRST
var stamina := MAX_STAMINA
var warmth := 50.0       # body temperature: 50 is comfortable
var poison := 0.0        # seconds left
var well_fed := 0.0      # seconds left
var rested := 0.0        # seconds left, after a night in a bedroom
var boon := ""            # of the last meal, in BOONS
var boon_left := 0.0     # seconds
var exhausted := false   # ran out of stamina: no sprinting until it recovers a bit
var is_dead := false
var pickup_radius := Balance.num("loot", "pickup_radius")  # px; a stat so it can be raised (D-043)
var water_saved := 0.0     # shares, from what you wear
var stamina_saved := 0.0   # only of sprinting
var poison_resisted := 0.0
var regen_scale := 1.0     # in a hall
var stamina_scale := 1.0   # under northern lights
var air := Balance.num("diving", "air")   # seconds, see diving.gd
var max_air := Balance.num("diving", "air")
var invincible := false   # creative mode: nothing drains or hurts
var last_cause := ""     # what did the most recent damage, for the death screen

var seated := false      # on a chair, stool or bench
var _rest := 0.0         # seconds until stamina starts to come back


## `ambient` is the temperature the body is drifting towards (see Survival).
func tick(delta: float, ambient: float = 50.0, sprinting: bool = false) -> void:
	if is_dead:
		return
	if invincible:
		health = MAX_HEALTH
		hunger = MAX_HUNGER
		thirst = MAX_THIRST
		stamina = MAX_STAMINA
		warmth = Balance.num("temperature", "comfort")
		poison = 0.0
		exhausted = false
		changed.emit()
		return
	_tick_warmth(delta, ambient)
	hunger = maxf(0.0, hunger - Balance.num("hunger", "drain") * delta
		* (Balance.num("hunger", "cold_multiplier") if is_cold() else 1.0) * (1.0 - boon_value("filling")))
	var thirst_rate := Balance.num("thirst", "drain")
	if is_hot():
		thirst_rate *= Balance.num("thirst", "hot_multiplier")
	if sprinting:
		thirst_rate *= Balance.num("thirst", "sprint_multiplier")
	thirst = maxf(0.0, thirst - thirst_rate * (1.0 - water_saved) * delta)
	_tick_stamina(delta, sprinting)
	well_fed = maxf(0.0, well_fed - delta)
	rested = maxf(0.0, rested - delta)
	_pass_boon(delta)

	if hunger <= 0.0:
		damage(Balance.num("hunger", "starve_damage") * delta, "starved")
	if thirst <= 0.0:
		damage(Balance.num("thirst", "parched_damage") * delta, "thirst")
	if warmth < Balance.num("temperature", "freezing_below"):
		damage(Balance.num("temperature", "freeze_damage") * delta, "froze")
	elif warmth > Balance.num("temperature", "overheating_above"):
		damage(Balance.num("temperature", "heat_damage") * delta, "heat")
	if poison > 0.0:
		damage(Balance.num("effects", "poison_damage") * minf(delta, poison), "poison")
		poison = maxf(0.0, poison - delta)
	elif can_regenerate() and health < MAX_HEALTH:
		var rate := Balance.num("health", "regen") * regen_scale * (Balance.num("boons", "healing") if boon == "healing" else 1.0)
		if well_fed > 0.0:
			rate *= Balance.num("effects", "well_fed_regen")
		health = minf(MAX_HEALTH, health + rate * delta)
	changed.emit()


## Air goes down under water and comes back quickly above it. Without any you drown.
func breathe(delta: float, under: bool) -> void:
	if is_dead:
		return
	var was := air
	air = clampf(air - delta, 0.0, max_air) if under and not invincible else minf(max_air, air + Balance.num("diving", "refill") * delta)
	if air <= 0.0:
		damage(Balance.num("diving", "drown_damage") * delta, "drowned")
	elif air != was:
		changed.emit()


func _tick_warmth(delta: float, ambient: float) -> void:
	var comfort := Balance.num("temperature", "comfort")
	var goal := clampf(ambient, 0.0, MAX_WARMTH)
	# recovering towards comfort is quicker than losing it
	var recovering := absf(goal - comfort) < absf(warmth - comfort)
	warmth = move_toward(warmth, goal, Balance.num("temperature", "drift_back" if recovering else "drift_away") * delta)


func _tick_stamina(delta: float, sprinting: bool) -> void:
	if sprinting:
		_use(Balance.num("stamina", "sprint_drain") * (1.0 - stamina_saved) * delta)
		return
	if _rest > 0.0:
		var waiting := minf(_rest, delta)
		_rest -= waiting
		delta -= waiting
	var rate := Balance.num("stamina", "regen") * stamina_scale
	if is_weak():
		rate *= Balance.num("stamina", "weak_regen_factor")
	if well_fed > 0.0:
		rate *= Balance.num("effects", "well_fed_stamina")
	if rested > 0.0:
		rate *= Balance.num("rooms", "rested_stamina")
	if seated:
		rate *= Balance.num("rooms", "seat_stamina")
	stamina = minf(MAX_STAMINA, stamina + rate * delta)
	if exhausted and stamina >= Balance.num("stamina", "recover_at"):
		exhausted = false


func _use(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_rest = Balance.num("stamina", "regen_delay")
	if stamina <= 0.0:
		exhausted = true


## Pays for a chop or a swing of the pickaxe. False (and nothing spent) if too tired.
func spend_stamina(amount: float) -> bool:
	if invincible:
		return true
	amount *= 1.0 - boon_value("tireless")
	if stamina < amount:
		return false
	_use(amount)
	changed.emit()
	return true


func can_sprint() -> bool:
	return not is_dead and not exhausted and stamina > 0.0


func is_cold() -> bool:
	return warmth < Balance.num("temperature", "cold_below")


func is_hot() -> bool:
	return warmth > Balance.num("temperature", "hot_above")


## Hungry, thirsty or cold: stamina comes back slowly.
func is_weak() -> bool:
	var low := Balance.num("stamina", "weak_below")
	return hunger < low or thirst < low or is_cold()


func can_regenerate() -> bool:
	return hunger >= Balance.num("health", "regen_min_hunger") \
		and thirst >= Balance.num("health", "regen_min_thirst") \
		and not is_cold() and not is_hot()


## Short words for the HUD and the stats screen.
func effects() -> Array[String]:
	var out: Array[String] = []
	if poison > 0.0:
		out.append("Poisoned %ds" % ceili(poison))
	if warmth < Balance.num("temperature", "freezing_below"):
		out.append("Freezing")
	elif is_cold():
		out.append("Cold")
	if warmth > Balance.num("temperature", "overheating_above"):
		out.append("Heatstroke")
	elif is_hot():
		out.append("Hot")
	if hunger <= 0.0:
		out.append("Starving")
	if thirst <= 0.0:
		out.append("Parched")
	if exhausted:
		out.append("Exhausted")
	if well_fed > 0.0:
		out.append("Well fed %ds" % ceili(well_fed))
	if rested > 0.0:
		out.append("Rested %ds" % ceili(rested))
	if boon != "":
		out.append("%s %ds" % [BOONS[boon][0], ceili(boon_left)])
	return out


func damage(amount: float, cause: String = "") -> void:
	if is_dead or invincible or amount <= 0.0:
		return
	last_cause = cause
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		is_dead = true
		died.emit()
	changed.emit()


## Back on your feet after waking at a bed. Effects are cleared.
func revive(new_health: float, new_hunger: float, new_thirst: float) -> void:
	is_dead = false
	air = max_air
	health = new_health
	hunger = maxf(hunger, new_hunger)
	thirst = maxf(thirst, new_thirst)
	stamina = MAX_STAMINA
	warmth = Balance.num("temperature", "comfort")
	poison = 0.0
	well_fed = 0.0
	rested = 0.0
	boon = ""
	boon_left = 0.0
	exhausted = false
	last_cause = ""
	changed.emit()


## A night's sleep of `seconds`: hungrier and thirstier, but rested. It never kills you.
## `in_bedroom`: you need less, and stay rested for a while.
func sleep(seconds: float, in_bedroom: bool = false) -> void:
	if is_dead or invincible:
		return
	if can_regenerate():
		health = minf(MAX_HEALTH, health + Balance.num("health", "regen") * seconds)
	health = maxf(minf(health, 1.0), health - Balance.num("effects", "poison_damage") * minf(poison, seconds))
	poison = maxf(0.0, poison - seconds)
	well_fed = maxf(0.0, well_fed - seconds)
	_pass_boon(seconds)
	var share := 1.0 - (Balance.num("rooms", "night_saves") if in_bedroom else 0.0)
	hunger = maxf(0.0, hunger - Balance.num("hunger", "drain") * seconds * share)
	thirst = maxf(0.0, thirst - Balance.num("thirst", "drain") * seconds * share)
	rested = Balance.num("rooms", "rested_seconds") if in_bedroom else 0.0
	stamina = MAX_STAMINA
	exhausted = false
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


func drink(amount: float) -> void:
	if is_dead:
		return
	thirst = minf(MAX_THIRST, thirst + amount)
	changed.emit()


func add_poison(seconds: float) -> void:
	if is_dead or invincible or seconds <= 0.0:
		return
	poison = maxf(poison, seconds * (1.0 - poison_resisted))
	changed.emit()


func cure() -> void:
	poison = 0.0
	changed.emit()


func feed_well(seconds: float) -> void:
	well_fed = maxf(well_fed, seconds)
	changed.emit()


## From a meal. The same one again lasts longer, another one takes its place.
func give_boon(kind: String, seconds: float) -> void:
	if is_dead or not BOONS.has(kind) or seconds <= 0.0:
		return
	boon_left = maxf(boon_left, seconds) if boon == kind else seconds
	boon = kind
	changed.emit()


## How much a boon is worth right now: 0 if you don't have it.
func boon_value(kind: String) -> float:
	return Balance.num("boons", kind) if boon == kind else 0.0


func _pass_boon(seconds: float) -> void:
	boon_left = maxf(0.0, boon_left - seconds)
	if boon_left <= 0.0:
		boon = ""


func warm_up(amount: float) -> void:
	# a hot drink helps the cold, but never overheats you
	if warmth < Balance.num("temperature", "comfort"):
		warmth = minf(Balance.num("temperature", "comfort"), warmth + amount)
		changed.emit()
