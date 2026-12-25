class_name CaveGenerator
extends RefCounted
## The underground layer of the endless map. It shares the surface's coordinates, far to
## the south: the cave under surface cell (x, y) is at (x, y + DEPTH). So chunks, saving,
## building and the minimap work down there without any changes.

const DEPTH := 32768   # tiles between a cave mouth and the ladder below it
const EDGE := 16384    # every row from here on is underground

var _seed: int
var _tunnels: FastNoiseLite
var _rooms: FastNoiseLite
var _veins := {}  # tile name -> [noise, threshold]


func _init(world_seed: int) -> void:
	_seed = world_seed
	_tunnels = WorldGenerator._noise(world_seed + 11, 0.045)
	_rooms = WorldGenerator._noise(world_seed + 12, 0.06)
	# rarest first; a higher threshold means smaller, rarer veins
	var salt := 13
	for rule: Array in [["GOLD_ORE", 0.62], ["IRON_ORE", 0.55], ["COPPER_ORE", 0.48], ["COAL", 0.48]]:
		_veins[rule[0]] = [WorldGenerator._noise(world_seed + salt, 0.13), rule[1]]
		salt += 1


static func is_under(cell: Vector2i) -> bool:
	return cell.y >= EDGE


func tile_at(cell: Vector2i) -> int:
	if absf(_tunnels.get_noise_2d(cell.x, cell.y)) < 0.09 or _rooms.get_noise_2d(cell.x, cell.y) > 0.33:
		return TileDefs.id_of("CAVE_FLOOR")
	for tile: String in _veins:
		if (_veins[tile][0] as FastNoiseLite).get_noise_2d(cell.x, cell.y) > float(_veins[tile][1]):
			return TileDefs.id_of(tile)
	return TileDefs.id_of("CAVE_WALL")
