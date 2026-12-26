class_name Waypoints
extends RefCounted
## Named places marked on the map (roadmap 1.6). The list is GameState.waypoints, one
## Dictionary each: cell, name, icon, colour, hidden, island, death.

const NAME_MAX := 20
const DEATH_NAME := "Where I died"
const ICONS: Array[String] = ["home", "mine", "cave", "chest", "farm", "camp", "danger",
	"star", "flag", "fish", "village", "ruin"]
const COLOURS: Array[Color] = [Color("ff5466"), Color("ffd23c"), Color("7ad07a"),
	Color("5ab0ff"), Color("d080ff"), Color("f4efe6")]
# 7 x 7 pictures, drawn by code so no new art files are needed
const PIXELS := {
	"home": ["...#...", "..###..", ".#####.", "#######", ".##.##.", ".##.##.", ".##.##."],
	"mine": [".####..", "#...##.", "....##.", "...#.#.", "..#....", ".#.....", "#......"],
	"cave": ["..###..", ".#####.", "###.###", "##...##", "##...##", "##...##", "##...##"],
	"chest": [".......", ".#####.", "#######", ".......", "###.###", "#######", "#######"],
	"farm": ["...#...", ".#.#.#.", "..###..", "...#...", ".#.#.#.", "..###..", "...#..."],
	"camp": ["...#...", "..##...", "..###..", ".##.##.", ".#...#.", ".......", "#######"],
	"danger": ["..###..", "..###..", "..###..", "...#...", ".......", "..###..", "..###.."],
	"star": ["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#."],
	"flag": [".####..", ".######", ".####..", ".#.....", ".#.....", ".#.....", "###...."],
	"fish": [".......", "#..###.", "##.##.#", "#######", "##.####", "#..###.", "......."],
	"village": [".#.....", "###..#.", "###.###", "...####", ".#..#.#", "###....", "#.#...."],
	"ruin": ["#......", "#...##.", "##..##.", "##...#.", "##.#.#.", "##.#.##", "#######"],
}


static func add(cell: Vector2i, label: String, icon: String = "flag", colour: int = 0) -> Dictionary:
	var point := {"cell": cell, "name": clean(label), "icon": icon, "colour": colour,
		"hidden": false, "island": GameState.island, "death": false}
	GameState.waypoints.append(point)
	return point


static func remove(point: Dictionary) -> void:
	for i in GameState.waypoints.size():
		if is_same(GameState.waypoints[i], point):
			GameState.waypoints.remove_at(i)
			return


static func clean(label: String) -> String:
	var text := label.strip_edges().left(NAME_MAX)
	return text if text != "" else "Waypoint"


## One marker for the last death. An older one is replaced.
static func mark_death(cell: Vector2i) -> void:
	for point: Dictionary in GameState.waypoints.duplicate():
		if point["death"] and point["island"] == GameState.island:
			remove(point)
	add(cell, DEATH_NAME, "danger", 0)["death"] = true


## The waypoints of this island, on both layers.
static func here() -> Array:
	return GameState.waypoints.filter(func(p: Dictionary) -> bool: return p["island"] == GameState.island)


## Visible waypoints on the same layer (surface or underground) as `cell`.
static func shown_with(cell: Vector2i) -> Array:
	var under := CaveGenerator.is_under(cell)
	return here().filter(func(p: Dictionary) -> bool:
		return not p["hidden"] and CaveGenerator.is_under(p["cell"]) == under)


## A cell with the underground shift taken off, so both layers share coordinates.
static func flat(cell: Vector2i) -> Vector2i:
	return cell - Vector2i(0, CaveGenerator.DEPTH) if CaveGenerator.is_under(cell) else cell


## Tiles from spawn: east is +X, north is +Y.
static func coords(cell: Vector2i, spawn: Vector2i) -> Vector2i:
	var at := flat(cell)
	return Vector2i(at.x - spawn.x, spawn.y - at.y)


## "120 NE": how far `to` is from `from`, and which way.
static func bearing(from: Vector2i, to: Vector2i) -> String:
	var way := Vector2(flat(to) - flat(from))
	if way.length() < 1.0:
		return "here"
	var names := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	return "%d %s" % [roundi(way.length()), names[posmod(roundi(way.angle() / (PI / 4.0)), 8)]]


## Draws an icon centred on `at`, with a dark outline so it reads on any ground.
static func draw_icon(on: CanvasItem, icon: String, colour: int, at: Vector2) -> void:
	var rows: Array = PIXELS.get(icon, PIXELS["flag"])
	var corner := at.floor() - Vector2(3, 3)
	var dots: Array[Vector2] = []
	for y in rows.size():
		for x in String(rows[y]).length():
			if rows[y][x] == "#":
				dots.append(corner + Vector2(x, y))
	for dot in dots:
		on.draw_rect(Rect2(dot - Vector2.ONE, Vector2(3, 3)), Color(0.07, 0.04, 0.12))
	for dot in dots:
		on.draw_rect(Rect2(dot, Vector2.ONE), COLOURS[clampi(colour, 0, COLOURS.size() - 1)])


static func to_rows() -> Array:
	return GameState.waypoints.map(func(p: Dictionary) -> Array:
		return [p["cell"].x, p["cell"].y, p["name"], p["icon"], p["colour"], p["hidden"], p["island"], p["death"]])


static func from_rows(rows: Array) -> Array:
	return rows.map(func(row: Array) -> Dictionary:
		return {"cell": Vector2i(int(row[0]), int(row[1])), "name": clean(String(row[2])),
			"icon": String(row[3]), "colour": int(row[4]), "hidden": bool(row[5]),
			"island": int(row[6]), "death": bool(row[7])})
