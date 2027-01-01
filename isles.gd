class_name Isles
extends Node
## Island chains in the game (3.1, D-150): which creatures live where, and the map and journal.
## Where they lie is in island_chains.gd.

const SEEN := 34.0          # tiles from an island at which you see it
const LOOK := 1.0           # seconds between two looks

var _world: Node2D
var _look := 0.0


func _init(world: Node2D) -> void:
	_world = world


func chains() -> IslandChains:
	return _world.map.generator.chains if _world.map != null else null


## "frost isles", "palm isles", "fire isles", or "" anywhere else.
func kind_at(cell: Vector2i) -> String:
	if _world.map == null or Levels.of(cell) != 0:
		return ""
	var kind := chains().isle_at(cell)
	return "" if kind < 0 else IslandChains.NAMES[kind]


## The middle of the biggest island of the closest chain of a kind, or null.
func nearest(from: Vector2i, kind: String = "") -> Variant:
	if _world.map == null:
		return null
	var middle: Variant = chains().nearest(from, IslandChains.NAMES.find(kind))
	return null if middle == null else main_isle(chains().near(middle))


static func main_isle(chain: Dictionary) -> Vector2i:
	var best: Array = chain["isles"][0]
	for isle: Array in chain["isles"]:
		if isle[1] > best[1]:
			best = isle
	return Vector2i((best[0] as Vector2).round())


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		look()


## Puts a chain on the map and in the journal once you see it.
func look() -> void:
	if _world.map == null or _world.level != 0 or GameState.diving:
		return
	var here: Vector2i = Levels.flat(_world.world_to_cell(_world.player.position))
	var chain := chains().near(here)
	if chain.is_empty():
		return
	var spot := main_isle(chain)
	var off := chains().off_shore(chain, here)
	if off > SEEN or (GameState.found.has(spot) and (off > 0.0 or GameState.found[spot]["been"])):
		return
	_world.discoveries.note(spot, IslandChains.NAMES[chain["kind"]], off <= 0.0)
