class_name ViewZoom
extends Node
## How much of the world you see and how big the interface is (D-055). Both are a whole
## number of screen pixels per art pixel, so the pixels stay square. Menus use the
## window's content scale; the world uses the camera on top of it. The static part
## also works on the title screen and tells the spawners where the view ends.

const TILE := 16
const NAMES: Array[String] = ["Close", "Normal", "Far"]
const SIZES: Array[Vector2] = [Vector2(480, 270), Vector2(640, 360), Vector2(960, 540)]
const INTERFACE_NAMES: Array[String] = ["Small", "Normal", "Large"]  # the sizes above, backwards
const LEAN := 2.0 * TILE         # how far the camera leans towards the pointer
const SPAWN_NEAR := 2.0 * TILE   # creatures appear this far outside the view ...
const SPAWN_FAR := 6.0 * TILE    # ... up to this far
const LEAVE := 10.0 * TILE       # and are let go this much further out than the view's corner
const CHUNK := 16                # tiles
const TALLEST := 5               # tiles: a tree below the view still reaches into it

static var window := Vector2(1440, 810)
static var _root: Window

var _world: Node2D


func _init(world: Node2D) -> void:
	_world = world


func _ready() -> void:
	watch(get_tree().root)
	_aim_camera()
	_world.player.camera.reset_smoothing()


# --- Sizes ----------------------------------------------------------------------

## Follows the window from now on. Safe to call from every scene.
static func watch(root: Window) -> void:
	_root = root
	if not root.size_changed.is_connected(ViewZoom.apply):
		root.size_changed.connect(ViewZoom.apply)
	apply()


## Call after the window or a setting changed.
static func apply() -> void:
	if _root == null:
		return
	window = Vector2(_root.size).max(SIZES[0])  # smaller than this just crops
	# no fixed size: the factor alone scales the canvas, exactly, at any window size
	_root.content_scale_size = Vector2i.ZERO
	if not is_equal_approx(_root.content_scale_factor, interface_pixels()):
		_root.content_scale_factor = interface_pixels()


## How many times a view fits the window. `slack` rounds up when it nearly fits, so a
## maximized window (a bit less tall than the screen) keeps the size of full screen.
static func _fits(view: Vector2, slack: float = 0.3) -> int:
	return maxi(1, floori(minf(window.x / view.x, window.y / view.y) + slack))


## Screen pixels per art pixel for each zoom step. When a step doesn't fit exactly you
## see a little more or less world; the three always differ unless the window is tiny.
static func world_pixels(step: int = GameSettings.view) -> int:
	var far := _fits(SIZES[2])
	var normal := maxi(_fits(SIZES[1]), far + 1 if window.y / (far + 1) >= 240.0 else far)
	if step == 2:
		return far
	if step == 1:
		return normal
	return maxi(_fits(SIZES[0]), normal + 1 if window.y / (normal + 1) >= 190.0 else normal)


## Screen pixels per interface pixel. Whole numbers where possible, but the three sizes
## must differ, so small windows use halves. The menus need 480 x 270 to fit.
static func interface_pixels(size: int = GameSettings.interface_size) -> float:
	var most := maxf(1.0, minf(window.x / SIZES[0].x, window.y / SIZES[0].y))
	var normal := minf(maxf(_fits(SIZES[1]), 2.0), maxf(1.0, floorf(most)))
	var large := floorf(most)
	if large <= normal:
		large = floorf(most * 2.0) / 2.0
	if large <= normal:
		large = most
	if large < normal + 0.3 and normal > 1.0:  # no room above: make the normal size smaller instead
		large = normal
		normal -= 0.5
	var small := float(_fits(SIZES[2]))
	if small < 2.0 or small >= normal:
		small = maxf(1.0, normal - 0.5)
	return [small, normal, large][size]


## Half of what you see, in world pixels.
static func half_view() -> Vector2:
	return window / float(world_pixels()) / 2.0


# --- What depends on the view -----------------------------------------------------

## Chunks to draw each way around the player's own.
static func load_radius() -> Vector2i:
	var tiles := (half_view() + Vector2(LEAN, LEAN)) / TILE + Vector2(1, TALLEST)
	return Vector2i((tiles / CHUNK).ceil())


## A random point just outside a view centred on `centre`.
static func outside(centre: Vector2) -> Vector2:
	var half := half_view() + Vector2.ONE * randf_range(SPAWN_NEAR, SPAWN_FAR)
	var side := -1.0 if randf() < 0.5 else 1.0
	if randf() * (half.x + half.y) < half.x:
		return centre + Vector2(randf_range(-half.x, half.x), half.y * side)
	return centre + Vector2(half.x * side, randf_range(-half.y, half.y))


## Where the view is centred right now, with the camera's lean and lag.
static func centre_of(world: Node2D) -> Vector2:
	return world.player.camera.get_screen_center_position()


## Far enough to reach every spawn point: how far night slimes notice you.
static func hunt_range() -> float:
	return (half_view() + Vector2.ONE * (SPAWN_FAR + LEAN)).length()


## Creatures further away than this are removed.
static func far_distance() -> float:
	return hunt_range() + LEAVE


## More creatures in a wider view, so it doesn't look empty. 480 x 270 is the measure.
static func crowd(amount: int) -> int:
	return roundi(amount * clampf(half_view().length() / (SIZES[0].length() / 2.0), 1.0, 2.0))


# --- In the game ------------------------------------------------------------------

func change(step: int) -> void:
	GameSettings.view = clampi(GameSettings.view + step, 0, NAMES.size() - 1)
	GameSettings.save()
	_aim_camera()
	_world.hud.toast("View: %s" % NAMES[GameSettings.view])


func _unhandled_input(event: InputEvent) -> void:
	if _world.is_over() or _world.player.locked or _world.minimap.full_open:
		return
	if event.is_action_pressed("view_in"):
		change(-1)
	elif event.is_action_pressed("view_out"):
		change(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_aim_camera()


func _aim_camera() -> void:
	var camera: Camera2D = _world.player.camera
	camera.zoom = Vector2.ONE * (float(world_pixels()) / interface_pixels())
	camera.position = _world.creative.away  # the free camera
	if _world.creative.away == Vector2.ZERO and GameSettings.lean and _world.controls.mouse_aim and not _world.player.locked \
			and not _world.is_over() and not _world.minimap.full_open:
		var view := get_viewport().get_visible_rect().size
		camera.position = lean_to(get_viewport().get_mouse_position() / view * 2.0 - Vector2.ONE)


## `pointer` runs from -1 to 1 across the view. Nothing moves near the middle.
static func lean_to(pointer: Vector2) -> Vector2:
	var far := clampf((pointer.length() - 0.3) / 0.7, 0.0, 1.0)
	return (pointer.normalized() * far * LEAN).round()
