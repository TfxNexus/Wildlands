class_name PackArt
extends RefCounted
## Optional third-party sprites in res://assets/third_party/ (gitignored: the licence
## does not allow sharing the art files). When they are missing, the game uses the
## generated art in assets/art/.

const ROOT := "res://assets/third_party/craftpix/"
## Keyed by the row of the large object in data/tiles.json.
const LARGE_OBJECTS := {
	0: ["trees/Tree3", "trees/Moss_tree3", "trees/Christmas_tree3"],
	1: ["trees/Snow_christmass_tree3", "trees/Snow_tree3"],
	2: ["rocks/Rock4_2", "rocks/Rock4_3", "rocks/Rock4_4"],
}

static var _bases := {}  # Texture2D -> offset that puts the drawn base on the sort point


## One sprite for this row chosen by r, or null if the pack is not installed.
static func large_object(row: int, r: int) -> Texture2D:
	var names: Array = LARGE_OBJECTS.get(row, [])
	if names.is_empty():
		return null
	var path: String = ROOT + names[r % names.size()] + ".png"
	return load(path) if ResourceLoader.exists(path) else null


## Pack images have empty margins, so line them up by their drawn pixels.
static func base_offset(texture: Texture2D) -> Vector2:
	if not _bases.has(texture):
		var used := texture.get_image().get_used_rect()
		var half := texture.get_size() / 2.0
		_bases[texture] = Vector2(half.x - used.get_center().x, 2.0 - (used.end.y - half.y)).round()
	return _bases[texture]


## Size of the drawn part, without the empty margins.
static func drawn_size(sprite: Sprite2D) -> Vector2:
	if sprite.region_enabled:
		return sprite.region_rect.size
	return Vector2(sprite.texture.get_image().get_used_rect().size)
