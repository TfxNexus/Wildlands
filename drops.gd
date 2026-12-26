class_name Drops
extends Node2D
## Loot lying in the world (D-043). Items merge, slide to the player inside the pickup
## radius, stay put while there is no room for them, and are saved with the run.
## GameState.drops holds rows of [x, y, id, amount, quality, age].

const ICONS_PATH := "res://assets/art/pack/icons.png"
const ICON := 16
const PICK_DISTANCE := 6.0
const SLIDE_SPEED := 130.0

## Older tests hand loot straight to the inventory.
static var instant := false


class Drop extends Sprite2D:
	var id := ""
	var amount := 1
	var quality := 0
	var age := 0.0
	var wait := 0.0      # seconds before it can be picked up (you just dropped it)
	var pulled := false  # flies to the player from any distance (fishing)


var _world: Node2D
var _icons: Texture2D = load(ICONS_PATH)


func _init(world: Node2D) -> void:
	_world = world
	y_sort_enabled = true


func list() -> Array:
	return get_children().filter(func(d: Node) -> bool: return not d.is_queued_for_deletion())


## Puts loot on the ground at, or as near as possible to, `at`. Returns the drop.
func spawn(id: String, amount: int, quality: int, at: Vector2, pulled: bool = false) -> Drop:
	var pos := at if pulled else _open_spot(at)
	for other: Drop in list():
		if other.id == id and other.quality == quality and other.position.distance_to(pos) <= _num("merge_distance"):
			other.amount += amount
			other.age = 0.0
			return other
	var drop := Drop.new()
	drop.id = id
	drop.amount = amount
	drop.quality = quality
	drop.pulled = pulled
	drop.position = pos
	var atlas := AtlasTexture.new()
	atlas.atlas = _icons
	atlas.region = Rect2(ItemDefs.icon_index(id) * ICON, 0, ICON, ICON)
	drop.texture = atlas
	drop.scale = Vector2(0.75, 0.75)
	drop.offset = Vector2(0, -4)
	add_child(drop)
	_trim()
	return drop


## Drops up to `amount` from an inventory slot just ahead of the player.
func throw(index: int, amount: int) -> void:
	var inventory: Inventory = _world.inventory
	if _world.is_over() or inventory.slots[index] == null:
		return
	var id: String = inventory.slots[index][0]
	if _world.player.boating:
		_world.hud.toast("It would sink. Go ashore first")
		return
	if id == "water":
		_world.hud.toast("That stays in the waterskin")
		return
	var quality := inventory.quality(id)
	var taken := inventory.take_from(index, amount)
	if inventory.count(id) == 0:
		if id == "waterskin":
			inventory.remove("water", inventory.count("water"))
		_world.survival.forget(id)  # you can't wear what you gave up
	var ahead: Vector2 = _world.player.position + Vector2(_world.player.facing) * 24.0
	spawn(id, taken, quality, ahead).wait = _num("drop_delay")


## How many of an item the player can still take.
func room(id: String) -> int:
	var inventory: Inventory = _world.inventory
	var free := 0
	var partial := 0
	for slot: Variant in inventory.slots:
		if slot == null:
			free += 1
		elif slot[0] == id:
			partial += Inventory.STACK - int(slot[1])
	var fits := partial + free * Inventory.STACK
	var cap := ItemDefs.max_stack(id)
	return fits if cap <= 0 else mini(fits, maxi(0, cap - inventory.count(id)))


## Moves as much of a drop into the inventory as fits. A better find of gear you
## already carry upgrades it.
func _take(drop: Drop) -> void:
	var inventory: Inventory = _world.inventory
	var taken := mini(drop.amount, room(drop.id))
	var upgrade := drop.quality > inventory.quality(drop.id) and inventory.count(drop.id) > 0
	if taken <= 0 and not upgrade:
		return
	inventory.add(drop.id, taken)
	inventory.set_quality(drop.id, drop.quality)
	_world.hud.toast("+%d %s%s" % [maxi(taken, 1), ItemStats.quality_prefix(drop.quality), ItemDefs.display_name(drop.id)])
	drop.amount -= maxi(taken, 1)
	if drop.amount <= 0:
		drop.queue_free()


func _wanted(drop: Drop) -> bool:
	return room(drop.id) > 0 or (_world.inventory.count(drop.id) > 0 and drop.quality > _world.inventory.quality(drop.id))


func _physics_process(delta: float) -> void:
	if _world.is_over():
		return
	var target: Vector2 = _world.player.position
	for drop: Drop in list():
		drop.age += delta
		if ItemDefs.max_stack(drop.id) <= 0 and drop.age >= _num("despawn_seconds"):
			drop.queue_free()  # gear never despawns
			continue
		if drop.wait > 0.0:
			drop.wait -= delta
			continue
		var away := drop.position.distance_to(target)
		if not (drop.pulled or away <= _world.stats.pickup_radius) or not _wanted(drop):
			continue
		drop.position = drop.position.move_toward(target, SLIDE_SPEED * delta)
		if drop.position.distance_to(target) <= PICK_DISTANCE:
			_take(drop)


## Never in walls or water: the nearest open tile, else where the player is.
func _open_spot(at: Vector2) -> Vector2:
	if _world.is_walkable(at):
		return at
	var cell: Vector2i = _world.world_to_cell(at)
	for reach in range(1, 4):
		var best := Vector2.INF
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var pos: Vector2 = _world.ground.map_to_local(cell + Vector2i(x, y))
				if _world.is_walkable(pos) and pos.distance_to(_world.player.position) < best.distance_to(_world.player.position):
					best = pos
		if best != Vector2.INF:
			return best
	return _world.player.position


## Over the limit, the oldest ordinary drops go first. Gear is kept.
func _trim() -> void:
	var all := list()
	var extra := all.size() - int(_num("max_drops"))
	if extra <= 0:
		return
	var ordinary := all.filter(func(d: Drop) -> bool: return ItemDefs.max_stack(d.id) <= 0)
	ordinary.sort_custom(func(a: Drop, b: Drop) -> bool: return a.age > b.age)
	for drop: Drop in ordinary.slice(0, extra):
		drop.queue_free()


static func _num(key: String) -> float:
	return Balance.num("loot", key)


func to_rows() -> Array:
	return list().map(func(d: Drop) -> Array:
		return [d.position.x, d.position.y, d.id, d.amount, d.quality, d.age])


func restore(rows: Array) -> void:
	for row: Variant in rows:
		if typeof(row) == TYPE_ARRAY and row.size() == 6 and int(row[3]) > 0:
			var drop := spawn(String(row[2]), int(row[3]), int(row[4]), Vector2(row[0], row[1]))
			drop.age = float(row[5])
