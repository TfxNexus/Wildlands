class_name CreativePictures
extends RefCounted
## One small picture for anything the creative panel can give, spawn or paint.
## The items have icons; the rest is cut from the sheets the game draws with.


static func tile(type: int) -> Texture2D:
	var def := TileDefs.get_def(type)
	if def.has("vein"):
		return _cut(TileArt.object_sheet("veins")["texture"], Vector2i(0, int(def["vein"])), 24)
	if def.has("object"):
		var art: Dictionary = def["object"]
		var sheet := TileArt.object_sheet(art.get("sheet", ""))
		return _cut(sheet["texture"], Vector2i(int(art["col"]), int(art["row"])), sheet["cell"])
	if def.has("overlay"):
		return _cut(load("res://assets/art/hazards.png"), TileArt.hazard_picture(int(def["overlay"]), 0), TileArt.TILE)
	if def.has("dig"):
		return _cut(load("res://assets/art/digging.png"), Vector2i(int(def["dig"]), 0), TileArt.TILE)
	if def["name"] == "FLOOR":
		return _cut(load("res://assets/art/pack/floor.png"), Vector2i.ZERO, TileArt.TILE)
	if int(def["terrain"]) == 0:
		return _cut(load("res://assets/art/water.png"), Vector2i.ZERO, TileArt.TILE)
	return _cut(load("res://assets/art/ground.png"), Vector2i(16, int(def["terrain"]) - 1), TileArt.TILE)


## An animal, from its row in data/creatures.json.
static func animal(def: Dictionary) -> Texture2D:
	return _cut(load(String(def.get("sheet", Animal.SHEET_PATH))), Vector2i(0, int(def.get("row", 0))), int(def.get("cell", Animal.FRAME)))


static func swimmer(def: Dictionary) -> Texture2D:
	return _cut(load(WaterCreature.SHEET_PATH), Vector2i(0, int(def.get("row", 0))), WaterCreature.FRAME)


static func slime() -> Texture2D:
	return _cut(load(Enemy.SHEET_PATH), Vector2i.ZERO, Enemy.FRAME)


static func _cut(sheet: Texture2D, at: Vector2i, cell: int) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = sheet
	picture.region = Rect2(at * cell, Vector2(cell, cell))
	return picture
