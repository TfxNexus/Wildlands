class_name Companions
extends Node
## Animals that come along (3.4, D-163): a fox that fetches, a wolf that guards, a horse to ride, a
## donkey with bags and a camel that does both. You win one over with food it likes, a few times,
## with a pause to chew. Then it is yours: it follows you or waits, and nothing can hurt it. What
## kinds there are is in data/companions.json.
##
## GameState.company has an entry per animal: {"kind", "look", "name", "at", "level", "stays", "spot"
## (where it waits), "ready" (wears its gear), "hold" (slots, as in a chest)}. GameState.mounted is the
## number of the one you ride, or -1. companion.gd is the picture of one.

const PATH := "res://data/companions.json"
const SMELLS := 110.0         # px: they come to food in your hand
const HAND := 46.0            # px you reach
const MOUNTS_FROM := 60.0     # the key gets you on one this close
const WHISTLE := "whistle"

static var _data := {}

var _world: Node2D
var _near: Array[Companion] = []
var _look := 0.0
var _back := Sprite2D.new()   # the animal under you
var _front := Sprite2D.new()  # its head, when it looks at you: in front of you
var _shade: ContactShadow
var _trot := 0.0
var _looked := 0.0
var _danger: Creature = null


func _init(world: Node2D) -> void:
	_world = world
	for part: Sprite2D in [_back, _front]:
		part.region_enabled = true
		part.hide()
		world.player.add_child(part)
	world.player.move_child(_back, 1)   # over the shadow
	world.player.ridden.assign([_back, _front])


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func kinds() -> Dictionary:
	return data()["kinds"]


static func kind(one: Dictionary) -> Dictionary:
	return kinds()[one["kind"]]


static func sheet_of(one: Dictionary) -> String:
	var looks: Array = kind(one)["looks"]
	return looks[int(one["look"]) % looks.size()] + ("_ready" if one["ready"] else "_tame")


static func likes(which: String, id: String) -> bool:
	return id != "" and kinds()[which]["likes"].any(func(food: String) -> bool: return food == id or ItemDefs.group(id) == food)


static func can_ride(one: Dictionary) -> bool:
	return kind(one).has("ride") and one["ready"]


static func can_load(one: Dictionary) -> bool:
	return kind(one).has("hold") and one["ready"]


static func full_slots(one: Dictionary) -> int:
	return one["hold"].filter(func(slot: Variant) -> bool: return slot != null).size()


## What it does for you, in a sentence.
static func does(one: Dictionary) -> String:
	var words: String = kind(one)["does"]
	return words % Keybinds.name_of("sprint") if words.contains("%s") else words


# --- Winning one over ---------------------------------------------------------------------------

## Whether a wild one comes to what you hold.
func lures(wild: Animal) -> bool:
	return not _world.player.dead and not is_riding() and wild.position.distance_to(_world.player.position) < SMELLS and likes(wild.def["comes"], _world.inventory.held())


## Right click or the use key. False if nothing here has to do with them.
func use(cell: Vector2i) -> bool:
	if _world.player.boating:
		return false
	var id: String = _world.inventory.held()
	if not is_riding():
		for one in _near:
			if is_instance_valid(one) and one.visible and _is_pointed(one, cell):
				_world.companion_menu.open(one.one)
				return true
		for wild: Animal in _world.animals.animals():
			if wild.def.has("comes") and not wild.is_dying() and _is_pointed(wild, cell) and likes(wild.def["comes"], id):
				_feed(wild, id)
				return true
	if id == WHISTLE:
		whistle()
		return true
	return false


func _is_pointed(one: Creature, cell: Vector2i) -> bool:
	if _world.apart(one.level, one.position) or one.position.distance_to(_world.player.position) > HAND:
		return false
	var pointer: Variant = _world.controls.pointer()
	if pointer == null:
		return _world.cell_on(one.position, 0) == Levels.flat(cell)
	return Rect2(one.position + Vector2(-13, one.bar_y + 4.0), Vector2(26, 4.0 - one.bar_y)).has_point(pointer)


func _feed(wild: Animal, id: String) -> void:
	var which: String = wild.def["comes"]
	var named := String(kinds()[which]["name"]).to_lower()
	if wild.chews > 0.0:
		_world.hud.toast("It is still chewing. Wait a moment")
		return
	if is_full():
		_world.hud.toast("%d animals is all you can look after. Let one go first" % int(data()["most"]))
		return
	if not Crafting.costless:
		_world.inventory.remove(id, 1)
	_world.audio.play("eat")
	_world.effects.use("pick", "", wild.position - _world.player.position)
	wild.trust += 1
	wild.chews = float(data()["chews"])
	var left := int(kinds()[which]["trust"]) - wild.trust
	if left > 0:
		_world.hud.toast("The %s eats out of your hand. %s" % [named, "Once more and it trusts you" if left == 1 else "%d more and it trusts you" % left], 3.0)
		return
	var one := add(which, wild.position, wild.look_id, wild.level)
	wild.queue_free()
	GameState.count("tamed")
	_world.audio.play("craft")
	_world.companion_menu.open(one)


func is_full() -> bool:
	return GameState.company.size() >= int(data()["most"])


func add(which: String, at: Vector2, look: int = -1, on_level: int = 0) -> Dictionary:
	var names: Array = data()["names"].filter(func(n: String) -> bool:
		return not GameState.company.any(func(other: Dictionary) -> bool: return other["name"] == n))
	var hold := []
	hold.resize(int(kinds()[which].get("hold", 0)))
	var one := {"kind": which, "look": look if look >= 0 else randi() % kinds()[which]["looks"].size(), "name": names.pick_random(),
		"at": at, "level": on_level, "stays": false, "spot": at, "ready": false, "hold": hold}
	GameState.company.append(one)
	_look = 0.0
	return one


static func number_of(one: Dictionary) -> int:
	for i in GameState.company.size():
		if is_same(GameState.company[i], one):
			return i
	return -1


# --- What you ask of one ------------------------------------------------------------------------

## Puts on what it needs to be ridden or loaded. False if you haven't got it.
func equip(one: Dictionary) -> bool:
	var gear: Array = kind(one).get("gear", [])
	if one["ready"] or gear.is_empty() or not has_gear(one):
		return false
	if not Crafting.costless:
		for id: String in gear:
			_world.inventory.remove(id, 1)
	one["ready"] = true
	_world.audio.play("craft")
	_dress_again(one)
	return true


func has_gear(one: Dictionary) -> bool:
	return Crafting.costless or kind(one).get("gear", []).all(func(id: String) -> bool: return _world.inventory.count(id) > 0)


func rename(one: Dictionary, to: String) -> void:
	to = to.strip_edges().left(14)
	if to != "":
		one["name"] = to


func set_stays(one: Dictionary, on: bool) -> void:
	one["stays"] = on
	one["spot"] = one["at"]


## "" if you can let it go now, otherwise why not.
func why_keep(one: Dictionary) -> String:
	return "Empty its bags first" if full_slots(one) > 0 else ""


## Back into the wild. Its gear falls off.
func let_go(one: Dictionary) -> bool:
	if why_keep(one) != "":
		return false
	if number_of(one) == GameState.mounted:
		get_off()
	if one["ready"] and not Crafting.costless:
		for id: String in kind(one)["gear"]:
			_world.drops.spawn(id, 1, 0, one["at"])
	var riding: Variant = GameState.company[GameState.mounted] if is_riding() else null
	GameState.company.remove_at(number_of(one))
	GameState.mounted = number_of(riding) if riding != null else -1
	_forget(one)
	_world.hud.toast("%s runs off" % one["name"])
	return true


## All of them come to you, also those that wait somewhere.
func whistle() -> void:
	_world.audio.play("whistle")
	_world.effects.use("pick", WHISTLE)
	if GameState.company.is_empty():
		_world.hud.toast("Nobody comes. Win an animal over with food it likes")
		return
	for one: Dictionary in GameState.company:
		one["stays"] = false
	_look = 0.0
	_world.hud.toast("Everyone comes to you" if GameState.company.size() > 1 else "%s comes to you" % GameState.company[0]["name"])


# --- Riding -------------------------------------------------------------------------------------

func is_riding() -> bool:
	return GameState.mounted >= 0


func mount() -> Dictionary:
	return GameState.company[GameState.mounted] if is_riding() else {}


## The key for getting on and off. False if it means something else here (diving).
func ride_key() -> bool:
	if is_riding():
		get_off()
		return true
	if _world.player.boating or _world.player.locked or _world.is_over() or _world.get_tile(_world.target_cell()) == _world.T.WATER:
		return false
	var best: Companion = null
	for one in _near:
		if is_instance_valid(one) and can_ride(one.one) and not _world.apart(one.level, one.position) and one.position.distance_to(_world.player.position) < MOUNTS_FROM \
				and (best == null or one.position.distance_to(_world.player.position) < best.position.distance_to(_world.player.position)):
			best = one
	if best != null:
		return get_on(best.one)
	if GameState.company.any(can_ride):
		_world.hud.toast("Go closer to your mount, or whistle for it")
		return true
	return false


func get_on(one: Dictionary) -> bool:
	var player: Player = _world.player
	if is_riding() or not can_ride(one) or player.boating or player.carried != null or player.noclip or _world.level < 0:
		return false
	GameState.mounted = number_of(one)
	player.stand_up()
	if _world.can_move_to(one["at"]) and not _world.apart(one["level"], one["at"]) and player.position.distance_to(one["at"]) < MOUNTS_FROM:
		player.step_to(one["at"])
	one["stays"] = false
	_forget(one)
	_saddle_up()
	_world.audio.play("chop")
	_world.hud.toast("%s to get off, %s to gallop" % [Keybinds.name_of("dive"), Keybinds.name_of("sprint")], 3.0)
	return true


func _saddle_up() -> void:
	var one := mount()
	var sheet := sheet_of(one)
	_back.texture = load(Creature.SHEETS % sheet)
	_front.texture = load("res://assets/art/%s.png" % sheet.replace("_ready", "_front"))
	var cell := _back.texture.get_height() / 3
	for part: Sprite2D in [_back, _front]:
		part.offset = Vector2(0, -cell / 4.0)
		part.show()
	if _shade == null:
		_shade = ContactShadow.new(int(kind(one)["shadow"]), 1.0)
		_world.player.add_child(_shade)
		_world.player.move_child(_shade, 0)
	_world.player.raised = float(kind(one)["height"])
	_world.player.pace = float(kind(one)["ride"])
	_world.player.riding = true


## It stays where it is, and you step down beside it.
func get_off() -> void:
	if not is_riding():
		return
	var one := mount()
	var player: Player = _world.player
	if not player.boating and _world.level >= 0:
		one["at"] = player.position
		one["level"] = _world.level
	one["spot"] = one["at"]
	GameState.mounted = -1
	player.raised = 0.0
	player.pace = 1.0
	player.riding = false
	_back.hide()
	_front.hide()
	if _shade != null:
		_shade.queue_free()
		_shade = null
	_look = 0.0
	if player.dead or player.boating or _world.level < 0:
		return
	for way: Vector2 in [Vector2(0, 12), Vector2(14, 2), Vector2(-14, 2), Vector2(0, -12)]:
		if _world.can_move_to(player.position + way) and _world.can_move_to(player.position + way * 0.5):
			player.hop(player.position + way, 5.0, 0.16)
			return


## Whether the ground here slows you down: some mounts don't mind.
func is_steady(tile: String) -> bool:
	return is_riding() and tile in kind(mount()).get("steady", [])


## The picture of the animal under you.
func _trots(delta: float) -> void:
	var player: Player = _world.player
	if player.boating or player.noclip or player.carried != null or player.dead or _world.level < 0 or player.climb_scale < 1.0:
		get_off()
		return
	var one := mount()
	one["at"] = player.position
	one["level"] = _world.level
	var moving: bool = player.position != player.was_at
	_trot += delta * (player.sprint_scale * 1.1 if moving else 1.0)
	var pose: Array = Creature.POSES["walk" if moving else "idle"]
	var column: int = pose[0] + int(fmod(_trot / (0.09 if moving else 0.55), pose[1]))
	var cell := _back.texture.get_height() / 3
	var way: Vector2i = player.heading
	var row := 1 if way.x != 0 else 0 if way.y > 0 else 2
	_back.region_rect = Rect2(column * cell, row * cell, cell, cell)
	_front.region_rect = Rect2(column * cell, 0, cell, cell)
	_front.visible = row == 0
	var bob := 1.0 if moving and column % 3 == 0 else 0.0
	player.raised = float(kind(one)["height"]) + bob + (3.0 if row == 0 else 0.0)   # over its head
	for part: Sprite2D in [_back, _front]:
		part.flip_h = way.x < 0
		part.position = Vector2(0, -player.in_the_air())


# --- Following ----------------------------------------------------------------------------------

func near() -> Array[Companion]:
	return _near


func _process(delta: float) -> void:
	if is_riding():
		_trots(delta)
	_looked -= delta
	if _looked <= 0.0:
		_looked = 0.25
		_danger = _find_danger()
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.4
	var row := 0
	var stay: Array[Companion] = []
	for one: Dictionary in GameState.company:
		var it := _picture(one)
		if number_of(one) == GameState.mounted:
			continue
		if _comes_here(one):
			if it == null:
				it = Companion.new()
				it.setup(_world, one)
				_world.add_child(it)
			it.place = row
			row += 0 if one["stays"] else 1
			stay.append(it)
	for it in _near:
		if is_instance_valid(it) and not it in stay:
			it.queue_free()
	_near = stay


## Big ones don't go below ground with you: they wait at the way down.
func _comes_here(one: Dictionary) -> bool:
	var below: bool = _world.level < 0
	if one["stays"]:
		return (one["level"] < 0) == below and (not below or one["level"] == _world.level) and one["at"].distance_to(_world.player.position) < ViewZoom.far_distance()
	return not below or not kind(one).has("gear")


func _picture(one: Dictionary) -> Companion:
	for it in _near:
		if is_instance_valid(it) and is_same(it.one, one):
			return it
	return null


func _forget(one: Dictionary) -> void:
	var it := _picture(one)
	if it != null:
		_near.erase(it)
		it.queue_free()
	_look = 0.0


func _dress_again(one: Dictionary) -> void:
	var it := _picture(one)
	if it != null:
		it.dress_up()


## Puts one that lost you on open ground near you, on the side you came from. False if there is none.
func bring(it: Companion) -> bool:
	var player: Player = _world.player
	if player.boating or player.dead or (_world.survival.is_indoors() and Companions.kind(it.one).has("gear")):
		return false
	var here: Vector2i = _world.world_to_cell(player.position)
	for reach in range(2, 6):
		for way: Vector2i in [-player.facing, Vector2i(player.facing.y, player.facing.x), -Vector2i(player.facing.y, player.facing.x), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), player.facing]:
			var cell: Vector2i = here + way * reach
			if not _world.is_open(cell) or _world.building.is_enclosed(cell) != _world.building.is_enclosed(here):
				continue
			it.level = _world.level
			it.position = _world.cell_to_world(cell)
			if not _world.bodies.creature_can_go(it, it.position):
				continue
			it._stuck = 0.0
			it.one["at"] = it.position
			it.one["level"] = it.level
			_world.effects.puff(cell)
			return true
	return false


## What hunts you and is nearest, for a guard. null when all is quiet.
func danger() -> Creature:
	return _danger if is_instance_valid(_danger) and not _danger.is_dying() else null


func _find_danger() -> Creature:
	if not GameState.company.any(func(one: Dictionary) -> bool: return kind(one).get("job", "") == "guard" and not one["stays"]) or _world.player.dead:
		return null
	var best: Creature = null
	var nearest := Balance.num("companion", "warns_from")
	for one: Variant in _world.creatures():
		if not one is Creature or one.is_dying() or one.mood != "" or one.below or _world.apart(one.level, one.position):
			continue
		if one is Animal and (not one.hunts() or one.asleep or one.trust > 0):
			continue
		var away: float = one.position.distance_to(_world.player.position)
		if away < nearest:
			nearest = away
			best = one
	return best


# --- Creative mode ------------------------------------------------------------------------------

## One of each around you, ready to go. Returns how many came.
func make() -> int:
	var many := 0
	for which: String in kinds():
		if is_full() or GameState.company.any(func(one: Dictionary) -> bool: return one["kind"] == which):
			continue
		var one := add(which, _world.player.position + Vector2.from_angle(many * 1.3) * 30.0, -1, _world.level)
		one["ready"] = kinds()[which].has("gear")
		many += 1
	return many


# --- Saving -------------------------------------------------------------------------------------

## You sat on one when the game was saved.
func restore() -> void:
	if is_riding():
		_saddle_up()


## [kind, name, [look, x, y, level, stays, ready, x and y where it waits], slots] each.
static func to_rows() -> Array:
	return GameState.company.map(func(one: Dictionary) -> Array:
		return [one["kind"], one["name"], [one["look"], one["at"].x, one["at"].y, one["level"], int(one["stays"]), int(one["ready"]), one["spot"].x, one["spot"].y], one["hold"]])


static func from_rows(rows: Array) -> Array:
	var company := []
	for row: Array in rows:
		if not kinds().has(row[0]):
			continue
		var n: Array = row[2]
		var hold: Array = row[3].map(func(slot: Variant) -> Variant: return null if slot == null or not ItemDefs.has_item(slot[0]) else [String(slot[0]), int(slot[1]), int(slot[2])])
		hold.resize(maxi(hold.size(), int(kinds()[row[0]].get("hold", 0))))
		company.append({"kind": String(row[0]), "name": String(row[1]), "look": maxi(0, int(n[0])), "at": Vector2(n[1], n[2]), "level": int(n[3]),
			"stays": int(n[4]) != 0, "ready": int(n[5]) != 0, "spot": Vector2(n[6], n[7]), "hold": hold})
	return company
