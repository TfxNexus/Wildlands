class_name AmbientParticles
extends Node2D
## Drifting leaves, snow and sand, depending on what is around the player.
## The world (parent) provides get_tile() and `player`.

const SAMPLE_SECONDS := 0.5
const SAMPLE_STEP := 4                   # tiles between samples
const SAMPLE_REACH := Vector2i(3, 2)     # samples each way, about one screen
const EDGE := Vector2(40, 35)            # px the emitting box reaches past the view
const LEAF_SHARE := 0.08                 # share of samples that must be forest
const BIOME_SHARE := 0.3                 # share that must be snow or desert

var leaves: CPUParticles2D
var snow: CPUParticles2D
var sand: CPUParticles2D

var _world
var _timer := 0.0
var _area := Vector2.ZERO  # half size of the emitting box


func _init(world) -> void:
	_world = world
	z_index = 8  # above trees, under the target marker


func _ready() -> void:
	leaves = _emitter("leaf", 32, 6.0, Vector2(1, 0.7), 8.0, 20.0)
	leaves.angular_velocity_min = -90.0
	leaves.angular_velocity_max = 90.0
	snow = _emitter("snowflake", 90, 7.0, Vector2(0.25, 1), 10.0, 24.0)
	sand = _emitter("sand_grain", 45, 2.5, Vector2(1, 0.08), 90.0, 150.0)
	_update()


## Fits the box to the view, with as many bits per screen area as before.
func _fit() -> void:
	var area := ViewZoom.half_view() + EDGE
	if area == _area:
		return
	_area = area
	for p: CPUParticles2D in [leaves, snow, sand]:
		p.emission_rect_extents = area
		p.amount = roundi(int(p.get_meta("amount")) * area.x * area.y / (280.0 * 170.0))


func _process(delta: float) -> void:
	position = _world.player.position
	_timer -= delta
	if _timer <= 0.0:
		_update()


func _update() -> void:
	_timer = SAMPLE_SECONDS
	_fit()
	position = _world.player.position
	var found := shares(_world.world_to_cell(_world.player.position))
	var season: String = _world.seasons.now()
	leaves.texture = load("res://assets/art/%s.png" % {"spring": "petal", "autumn": "leaf_dry"}.get(season, "leaf"))
	leaves.emitting = found["forest"] >= LEAF_SHARE * (0.5 if season == "autumn" else 1.0) and season != "winter"
	snow.emitting = found["snow"] >= BIOME_SHARE
	sand.emitting = found["desert"] >= BIOME_SHARE


## What share of the surroundings of a cell is forest, snow or desert.
func shares(center: Vector2i) -> Dictionary:
	var count := {"forest": 0, "snow": 0, "desert": 0}
	var total := 0
	for x in range(-SAMPLE_REACH.x, SAMPLE_REACH.x + 1):
		for y in range(-SAMPLE_REACH.y, SAMPLE_REACH.y + 1):
			total += 1
			var tile: int = _world.get_tile(center + Vector2i(x, y) * SAMPLE_STEP)
			var biome: String = TileDefs.get_def(tile).get("biome", "")
			if count.has(biome):
				count[biome] += 1
	return {"forest": count["forest"] / float(total), "snow": count["snow"] / float(total),
		"desert": count["desert"] / float(total)}


func _emitter(sprite: String, amount: int, seconds: float, heading: Vector2, slowest: float, fastest: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load("res://assets/art/%s.png" % sprite)
	p.set_meta("amount", amount)
	p.lifetime = seconds
	p.local_coords = false  # particles stay put in the world as the camera moves
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = heading.normalized()
	p.spread = 8.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = slowest
	p.initial_velocity_max = fastest
	var fade := Gradient.new()  # fade in and out, so nothing pops
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.emitting = false
	add_child(p)
	return p
