class_name CreativePictures
extends RefCounted
## One small picture for anything the creative panel can give, spawn or paint.
## The items have icons; the rest is cut from the sheets the game draws with.

static var _creatures := {}


static func tile(type: int) -> Texture2D:
	var def := TileDefs.get_def(type)
	if def.has("vein"):
		return _cut(TileArt.object_sheet("veins")["texture"], Vector2i(0, int(def["vein"])), 24)
	if def.has("object"):
		var art: Dictionary = def["object"]
		var sheet := TileArt.object_sheet(art.get("sheet", ""))
		var picture := _cut(sheet["texture"], Vector2i(int(art["col"]), int(art["row"])), sheet["cell"], sheet.get("high", sheet["cell"]))
		if art.get("sheet", "") == "stations":  # big cells with small things in them
			picture.region = Rect2(picture.region.position + Vector2(8, 16), Vector2(32, 32))
		return picture
	if def.has("overlay"):
		return _cut(load("res://assets/art/hazards.png"), TileArt.hazard_picture(int(def["overlay"]), 0), TileArt.TILE)
	if def.has("dig"):
		return _cut(load("res://assets/art/digging.png"), Vector2i(int(def["dig"]), 4), TileArt.TILE)
	if def.has("cover"):
		return _cut(load("res://assets/art/paths.png"), Vector2i(0, int(def["cover"]) * 4), TileArt.TILE)
	if def.get("slot", "") == "cover":
		return _cut(load("res://assets/art/pack/floor.png"), Vector2i(0, int(def.get("floor", 0)) * 4), TileArt.TILE)
	if int(def["terrain"]) == 0:
		return _cut(load("res://assets/art/water.png"), Vector2i.ZERO, TileArt.TILE)
	return _cut(load("res://assets/art/ground.png"), Vector2i(16, int(def["terrain"]) - 1), TileArt.TILE)


## A creature by its id: "slime", "wolf", "shark", "slime_king". Cut close, so small ones
## fill their card too.
static func creature(id: String) -> Texture2D:
	if not Homes.person(id).is_empty():
		return People.picture(id)
	if not SmallLife.kind(id).is_empty():
		return SmallLife.picture(id)
	if Wayfarers.KINDS.has(id):
		return Wayfarers.picture(id)
	if not _creatures.has(id):
		var picture := Creature.picture(id)
		var drawn := picture.atlas.get_image().get_region(Rect2i(picture.region)).get_used_rect()
		picture.region = Rect2(drawn)
		_creatures[id] = picture
	return _creatures[id]


## Open ground of a biome.
static func biome(named: String) -> Texture2D:
	for name in TileDefs.names():
		var def := TileDefs.get_def(TileDefs.id_of(name))
		if def["biome"] == named and def["walkable"] and not def.has("overlay") and not def.has("object"):
			return tile(TileDefs.id_of(name))
	return null


## A place you can travel to: "ruin", "wreck", "cave", "chest", "mine", "grotto", "hill" or "peak".
static func site(kind: String) -> Texture2D:
	if kind.ends_with("'s home"):
		return People.picture(kind.trim_suffix("'s home"))
	if Landmarks.WAYS.has(kind):
		return _cut(load(Landmarks.WAYS_SHEET), Vector2i(Landmarks.WAYS[kind][0], 0), Landmarks.WAYS_SIZE)
	if CavePlaces.def_of(kind).has("blueprint"):
		return CavePlaces.blueprint(CavePlaces.def_of(kind)["blueprint"]).picture()
	if kind in SurfacePlaces.ids():
		return SurfacePlaces.picture(kind)
	if kind in CavePlaces.ids():
		return tile(TileDefs.id_of(CavePlaces.def_of(kind)["thing"]))
	var region := CaveRegions.kind_named(kind)
	if region >= 0:   # a pillar of its rock
		return _part("res://assets/art/pack/%s_rock.png" % ("cave" if region == 0 else "region"), Rect2(0, maxi(0, region - 1) * 768, 24, 24))
	match CaveRegions.kind_named(kind, CaveRegions.DEEP_NAMES):
		0: return tile(TileDefs.id_of("GREAT_GLOWCAP"))
		1: return tile(TileDefs.id_of("CRYSTAL_SPIRE"))
		2: return _part("res://assets/art/pack/deep_region_rock.png", Rect2(0, 768, 24, 24))
		3: return tile(TileDefs.id_of("CITY_LAMP"))
	match CaveRegions.kind_named(kind, CaveRegions.CORE_NAMES):
		0: return tile(TileDefs.id_of("GLOWING_ROCK"))
		1: return tile(TileDefs.id_of("OBSIDIAN_SPIRE"))
		2: return tile(TileDefs.id_of("OLD_ENGINE"))
	match kind:
		"chasm": return _part("res://assets/art/chasm.png", Rect2(6 * 16, 0, 16, 16))
		"underground river": return tile(TileDefs.id_of("WATER"))
		"old bridge": return _part("res://assets/art/bridges.png", Rect2(192, 0, 48, 40))
		"settlement": return tile(TileDefs.id_of("SETTLEMENT_BANNER"))
		"village": return tile(TileDefs.id_of("SIGNPOST"))
		"ruin": return _cut(load(Landmarks.RUIN_SHEET), Vector2i.ZERO, 112)
		"waterfall": return _part("res://assets/art/waterfall.png", Rect2(0, 8, 48, 64))
		"river cave": return _part("res://assets/art/mouths.png", Rect2(32, 0, 96, 32))
		"hillside": return _part("res://assets/art/mouths.png", Rect2(0, 0, 32, 32))
		"wreck": return _cut(load(Landmarks.WRECK_SHEET), Vector2i.ZERO, 112)
		"chest": return tile(TileDefs.id_of("CAVE_CHEST"))
		"hill": return _part("res://assets/art/hill_sites.png", Rect2(0, 0, 32, 32))
		"peak": return _part("res://assets/art/hill_sites.png", Rect2(32, 0, 32, 32))
		"drowned temple": return tile(TileDefs.id_of("TEMPLE_GATE"))
		"clockwork vault": return tile(TileDefs.id_of("VAULT_GATE"))
		"deep shaft": return tile(TileDefs.id_of("DEEP_SHAFT"))
		"core shaft": return tile(TileDefs.id_of("CORE_SHAFT"))
		"reef": return _part("res://assets/art/seabed.png", Rect2(0, 128, 32, 32))
		"sea rocks": return _part("res://assets/art/sea_rocks.png", Rect2(0, 0, 48, 56))
		"sea lighthouse": return _part("res://assets/art/sea_lighthouse.png", Rect2(112, 8, 112, 152))
		"frost isles": return creature("penguin")
		"palm isles": return tile(TileDefs.id_of("PALM"))
		"fire isles": return tile(TileDefs.id_of("LAVA_ROCK"))
		"current": return tile(TileDefs.id_of("WATER"))
		"sea floor": return Icons.texture("diving_helmet")
		"sunken ship": return _part("res://assets/art/sunken.png", Rect2(0, 0, 96, 80))
		"mine": return tile(TileDefs.id_of("SUPPORT"))
	return tile(TileDefs.id_of("CRYSTAL"))


static func _part(path: String, area: Rect2) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = load(path)
	picture.region = area
	return picture


static func _cut(sheet: Texture2D, at: Vector2i, cell: int, high: int = cell) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = sheet
	picture.region = Rect2(at * Vector2i(cell, high), Vector2(cell, high))
	return picture
