class_name Drops
extends Node2D
## Loot lying in the world (D-043). Items arc into place, bob and glow, stack up, slide to the player inside the pickup
## radius, stay put while there is no room for them, and are saved with the run.
## GameState.drops holds rows of [x, y, level, id, amount, quality, age].

const PICK_DISTANCE := 6.0
const SLIDE_SPEED := 130.0
const MERGE_EVERY := 0.2    # seconds between stacking passes
const HOVER_REACH := 9.0    # px from the icon that counts as pointing at it
const BOB := 2.0

## Older tests hand loot straight to the inventory.
static var instant := false


class Drop extends Sprite2D:
	var id := ""
	var amount := 1
	var level := 0       # which level it lies on (levels.gd)
	var quality := 0
	var age := 0.0
	var wait := 0.0      # seconds before it can be picked up (you just dropped it)
	var thrown := false  # by you: a magnet ring leaves it there
	var pulled := false  # flies to the player from any distance (fishing)
	var toss := 0.0      # seconds left of the arc it was thrown in
	var toss_from := Vector2.ZERO  # where the arc starts, relative to the drop
	var time := 0.0      # drives the bob and the glow
	var _glow := Node2D.new()

	func _init() -> void:
		time = randf() * TAU  # neighbours don't bob in step
		_glow.show_behind_parent = true
		_glow.draw.connect(_draw_glow)
		add_child(_glow)

	func landed() -> bool:
		return toss <= 0.0

	## Moves the picture only; `position` is always where the loot really lies.
	func animate(delta: float) -> void:
		time += delta
		toss = maxf(0.0, toss - delta)
		var lift := -4.0 - (sin(time * 3.0) + 1.0) * 0.5 * Drops.BOB
		var shift := Vector2.ZERO
		if toss > 0.0:
			var left := toss / Balance.num("loot", "toss_seconds")
			shift = toss_from * left
			lift -= sin(left * PI) * Balance.num("loot", "toss_height")
		offset = shift + Vector2(0, lift)
		_glow.position = shift
		_glow.queue_redraw()

	## A shadow, a pulsing ring (gold for gear), and a second icon behind a stack.
	func _draw_glow() -> void:
		var pulse := (sin(time * 4.0) + 1.0) * 0.5
		var colour := Color("ffd23c") if ItemDefs.max_stack(id) > 0 else Color("fff6d8")
		_glow.draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
		_glow.draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.35))
		_glow.draw_circle(Vector2.ZERO, 9.0 + pulse * 2.0, Color(colour, 0.18 + pulse * 0.12))
		_glow.draw_arc(Vector2.ZERO, 9.0 + pulse * 2.0, 0.0, TAU, 24, Color(colour, 0.5 + pulse * 0.4), 1.0)
		_glow.draw_set_transform(Vector2.ZERO)
		if amount > 1 and texture != null:
			_glow.draw_texture(texture, offset - _glow.position - texture.get_size() * 0.5 + Vector2(3, -2),
				Color(0.75, 0.75, 0.75))
		# a sparkle that blinks above it now and then
		if fmod(time, 2.2) < 0.3:
			var at := offset - _glow.position + Vector2(6, -6)
			_glow.draw_line(at - Vector2(2, 0), at + Vector2(3, 0), Color.WHITE, 1.0)
			_glow.draw_line(at - Vector2(0, 2), at + Vector2(0, 3), Color.WHITE, 1.0)


var _world: Node2D
var _merge_in := 0.0
var _hovered: Drop
var _hover_time := 0.0
var _card: PanelContainer
var _card_text: Label


func _init(world: Node2D) -> void:
	_world = world
	y_sort_enabled = true


## The piles on your level.
func list() -> Array:
	return all().filter(func(d: Drop) -> bool: return not _world.apart(d.level, d.position))


## The piles on every level.
func all() -> Array:
	return get_children().filter(func(d: Node) -> bool: return not d.is_queued_for_deletion())


func show_level() -> void:
	for drop: Drop in all():
		drop.visible = _world.sees(_world.cell_on(drop.position, drop.level))


## The most one pile can hold.
static func limit(id: String) -> int:
	var cap := ItemDefs.max_stack(id)
	return cap if cap > 0 else Inventory.STACK


## Puts loot on the ground at, or as near as possible to, `at`, thrown from `from`.
## More than a full stack makes several piles. Piles close together stack up once
## they have landed. Returns the last pile made.
func spawn(id: String, amount: int, quality: int, at: Vector2, pulled: bool = false,
		from: Vector2 = Vector2.INF, wait: float = 0.0) -> Drop:
	var pos := at if pulled else _open_spot(at)
	var drop: Drop
	while amount > 0:
		drop = Drop.new()
		drop.id = id
		drop.amount = mini(amount, limit(id))
		amount -= drop.amount
		drop.quality = quality
		drop.level = Levels.of(_world.cell_here(pos))
		drop.pulled = pulled
		drop.wait = wait
		drop.position = pos
		if from != Vector2.INF and not pulled:
			drop.toss = _num("toss_seconds")
			drop.toss_from = from - pos
		drop.texture = Icons.texture(id)
		add_child(drop)
		drop.animate(0.0)
	_trim()
	return drop


## Stacks landed piles of the same thing that lie close, up to a full stack.
func _merge() -> void:
	var piles := list()
	for i in piles.size():
		var into: Drop = piles[i]
		for j in range(i + 1, piles.size()):
			var other: Drop = piles[j]
			var space := limit(into.id) - into.amount
			if space <= 0:
				break
			if other.amount <= 0 or other.id != into.id or other.quality != into.quality \
					or into.pulled or other.pulled or not into.landed() or not other.landed() \
					or other.position.distance_to(into.position) > _num("merge_distance"):
				continue
			var moved := mini(space, other.amount)
			into.amount += moved
			other.amount -= moved
			into.age = minf(into.age, other.age)
			into.wait = maxf(into.wait, other.wait)
			if other.amount <= 0:
				other.queue_free()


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
		_world.hud.toast("The water stays in your bag")
		return
	var quality := inventory.quality(id)
	var taken := inventory.take_from(index, amount)
	if inventory.count(id) == 0:
		if id in ["waterskin", "jug"]:
			inventory.remove("water", maxi(0, inventory.count("water") - _world.survival.water_room()))
		_world.survival.forget(id)  # you can't wear what you gave up
	var ahead: Vector2 = _world.player.position + Vector2(_world.player.facing) * 24.0
	_world.effects.use("toss", id)
	var made := spawn(id, taken, quality, ahead, false, _world.player.position, _num("drop_delay"))
	if made != null:
		made.thrown = true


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
	_world.effects.gained(drop.id)
	drop.amount -= maxi(taken, 1)
	if drop.amount <= 0:
		drop.queue_free()


func _wanted(drop: Drop) -> bool:
	return room(drop.id) > 0 or (_world.inventory.count(drop.id) > 0 and drop.quality > _world.inventory.quality(drop.id))


func _physics_process(delta: float) -> void:
	if _world.is_over():
		return
	_merge_in -= delta
	if _merge_in <= 0.0:
		_merge_in = MERGE_EVERY
		_merge()
	var target: Vector2 = _world.player.position
	for drop: Drop in all():
		drop.age += delta
		if drop.visible:
			drop.animate(delta)
		if ItemDefs.max_stack(drop.id) <= 0 and drop.age >= _num("despawn_seconds"):
			drop.queue_free()  # gear never despawns
			continue
		if _world.apart(drop.level, drop.position):
			continue
		if drop.wait > 0.0:
			drop.wait -= delta
			continue
		if not drop.landed():
			continue
		var away := drop.position.distance_to(target)
		var pull: float = 0.0 if drop.thrown else _world.survival.worn_value("pull")
		if not (drop.pulled or away <= _world.stats.pickup_radius + pull) or not _wanted(drop):
			continue
		drop.position = drop.position.move_toward(target, SLIDE_SPEED * delta)
		if drop.position.distance_to(target) <= PICK_DISTANCE:
			_take(drop)


## The pile whose icon is under a point in the world, or null. Any distance.
func at_point(point: Vector2) -> Drop:
	var found: Drop = null
	var nearest := HOVER_REACH
	for drop: Drop in list():
		var away := point.distance_to(drop.position + drop.offset)
		if away <= nearest:
			nearest = away
			found = drop
	return found


## What the hover card says about a pile.
func describe(drop: Drop) -> String:
	var title := ItemStats.quality_prefix(drop.quality) + ItemDefs.display_name(drop.id)
	if drop.amount > 1:
		title += " x%d" % drop.amount
	var about := ItemStats.lines(drop.id, null, drop.quality)
	if drop.quality > 0:
		about.remove_at(0)  # the name already says it
	return title + "\n" + "\n".join(about.slice(0, 4))


## Shows the card once the mouse has rested on a pile for a moment.
func _process(delta: float) -> void:
	var under: Drop = null
	if not _world.player.locked and not _world.is_over():
		under = at_point(get_global_mouse_position())
	hover(under, delta)


func hover(under: Drop, delta: float) -> void:
	_hover_time = _hover_time + delta if under != null and under == _hovered else 0.0
	_hovered = under
	var showing := under != null and _hover_time >= _num("hover_seconds")
	if _card == null:
		if not showing:
			return
		_make_card()
	_card.visible = showing
	if not showing:
		return
	_card_text.text = describe(under)
	_card.reset_size()
	# above the pile, kept on screen
	var at: Vector2 = get_viewport().get_canvas_transform() * (under.position + under.offset)
	var view := get_viewport_rect().size
	var spot := at - Vector2(_card.size.x * 0.5, _card.size.y + 14.0)
	if spot.y < 2.0:
		spot.y = at.y + 14.0
	_card.position = spot.clamp(Vector2(2, 2), view - _card.size - Vector2(2, 2)).round()


func _make_card() -> void:
	_card = PanelContainer.new()
	_card.theme = _world.hud.make_theme()
	_card.add_theme_stylebox_override("panel", _world.hud.panel_style(4))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_text = Label.new()
	_card_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_text)
	_world.hud.add_child(_card)


## Never in walls or water: the nearest open tile, else where the player is.
func _open_spot(at: Vector2) -> Vector2:
	if _world.is_walkable(at) or _world.is_open(_world.cell_here(at)):
		return at
	var cell: Vector2i = _world.open_air(at)
	for reach in range(1, 4):
		var best := Vector2.INF
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var pos: Vector2 = _world.cell_to_world(cell + Vector2i(x, y))
				if _world.is_open(_world.cell_here(pos)) and pos.distance_to(_world.player.position) < best.distance_to(_world.player.position):
					best = pos
		if best != Vector2.INF:
			return best
	return _world.player.position


## Over the limit, the oldest ordinary drops go first. Gear is kept.
func _trim() -> void:
	var piles := all()
	var extra := piles.size() - int(_num("max_drops"))
	if extra <= 0:
		return
	var ordinary := piles.filter(func(d: Drop) -> bool: return ItemDefs.max_stack(d.id) <= 0)
	ordinary.sort_custom(func(a: Drop, b: Drop) -> bool: return a.age > b.age)
	for drop: Drop in ordinary.slice(0, extra):
		drop.queue_free()


static func _num(key: String) -> float:
	return Balance.num("loot", key)


func to_rows() -> Array:
	return all().map(func(d: Drop) -> Array:
		return [d.position.x, d.position.y, d.level, d.id, d.amount, d.quality, d.age])


func restore(rows: Array) -> void:
	for row: Variant in rows:
		if typeof(row) == TYPE_ARRAY and row.size() == 7 and int(row[4]) > 0:
			var at := Vector2(row[0], row[1])
			var drop := spawn(String(row[3]), int(row[4]), int(row[5]), at)
			drop.age = float(row[6])
			if int(row[2]) != drop.level:  # it lies where it lay: the open spot was looked for here
				drop.level = int(row[2])
				drop.position = at
				drop.visible = _world.sees(_world.cell_on(at, drop.level))


## Creative mode: things in a ring around you, to try a magnet ring with.
func show_off() -> void:
	for i in 10:
		var at: Vector2 = _world.player.position + Vector2.from_angle(i * TAU / 10.0) * (56.0 + 14.0 * (i % 3))
		if _world.can_move_to(at):
			spawn(["gel", "shell", "coal", "fiber"][i % 4], 1, 0, at, false, at, 1.0)
