class_name MarketTrader
extends Traveller
## Someone who sells at the market of your town for a day (3.0, D-144). works.gd brings them; they
## stay behind their stall.

func _next() -> void:
	_stay = randf_range(2.0, 5.0)
	_face([Vector2.DOWN, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT].pick_random())
