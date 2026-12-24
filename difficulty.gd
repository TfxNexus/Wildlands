class_name Difficulty
extends RefCounted
## How dangerous things are. The level rises with every day survived and every island
## reached; level 0 (day 1) plays like the game did before. Numbers: data/balance.json.


static func level(day: int, island: int) -> int:
	return maxi(0, day - 1) + maxi(0, island - 1) * int(Balance.num("difficulty", "levels_per_island"))


static func max_slimes(at_level: int) -> int:
	return mini(int(Balance.num("difficulty", "slimes") + Balance.num("difficulty", "slimes_per_level") * at_level),
		int(Balance.num("difficulty", "slimes_max")))


static func slime_hp(at_level: int) -> int:
	return mini(int(Balance.num("difficulty", "slime_hp") + Balance.num("difficulty", "slime_hp_per_level") * at_level),
		int(Balance.num("difficulty", "slime_hp_max")))


## Multiplies the damage of slimes and wild creatures.
static func damage_scale(at_level: int) -> float:
	return minf(1.0 + Balance.num("difficulty", "damage_per_level") * at_level, Balance.num("difficulty", "damage_max"))


static func spawn_seconds(at_level: int) -> float:
	return maxf(Balance.num("difficulty", "spawn_seconds") - Balance.num("difficulty", "spawn_seconds_per_level") * at_level,
		Balance.num("difficulty", "spawn_seconds_min"))
