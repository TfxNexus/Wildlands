"""Writes the places with rooms underground: data/cave_blueprints.json (the same files that the
creative panel saves, see blueprint.gd) and their entries in data/cave_places.json.

    python tools/make_cave_rooms.py

You can also build one in creative mode, save it as a blueprint and put the text of that file into
data/cave_blueprints.json by hand; then add an entry to data/cave_places.json. Keep it to 18 x 16
tiles or less, with a ring of cave floor around it. Entries that aren't in this script stay."""
import json

PLACES = "data/cave_places.json"
BLUEPRINTS = "data/cave_blueprints.json"
# Walls and what goes in them, in the material of the place; furniture in its wood
PIECES = {"W": "WALL", "N": "WINDOW", "D": "DOOR", "F": "FENCE", "E": "GATE", "P": "PILLAR"}
FURNITURE = {"t": "TABLE", "h": "CHAIR", "s": "STOOL", "b": "BARREL", "u": "CUPBOARD", "k": "BOOKSHELF", "n": "BENCH", "c": "COUNTER", "l": "LAMP", "r": "PLANTER"}
THINGS = {"e": "BED", "f": "FURNACE", "a": "ANVIL", "T": "TORCH"}
LAND = {"C": "CAVE_CHEST", "w": "WATER", "G": "GLOWCAP", "*": "CRYSTAL", "S": "CRYSTAL_SPIRE", "O": "OLD_PILLAR", "L": "CITY_LAMP", "#": "SUPPORT", "R": "CAVE_WALL", "I": "PRISON_BARS", "B": "PRISON_DOOR"}

# id, blueprint, what you read when you find it, region, guard, walls, wood, floor, fence, plant, ore, rows
# g is a guard, p and o the plant and ore, - a walk of boards
ROOMS = [
    ("miners' hall", "Miners' hall", "the old miners' hall", "Granite caves", "bat", "TIMBER", "", "TIMBER_FLOOR", "TIMBER", "PALE_CAP", "COAL", [
        "...............",
        ".WWNWWWWWNWWWW.",
        ".We.e.e.W.k.uW.",
        ".W......W....W.",
        ".W.l....D.th.W.",
        ".W...C..W.th.W.",
        ".WWWDWWWW....W.",
        ".#....bWl..nnW.",
        ".o.g...WWWDWWW.",
        ".o...#.b..g.#..",
        "..............."]),
    ("hunters' lodge", "Hunters' lodge", "a hunters' lodge", "Root caves", "root_rat", "", "", "FLOOR", "", "SWEET_ROOT", "COPPER_ORE", [
        "..............",
        ".WWNWWWWNWW...",
        ".Wuc.l..eeW.p.",
        ".W........W...",
        ".W.nttn...N.F.",
        ".W.nttn.C.W.F.",
        ".W.....l..W.F.",
        ".WWWDWWWWWW...",
        ".p..g..b.b..g.",
        ".............."]),
    ("snowed-in outpost", "Snowed-in outpost", "a snowed-in outpost", "Ice caves", "ice_hound", "PINE", "PINE", "PINE_FLOOR", "PINE", "FROST_BELL", "SILVER_ORE", [
        "..............",
        ".WWWNWWWWWWWW.",
        ".Wf.a.uWb.b.W.",
        ".W.....Wb...W.",
        ".We..l.D..C.W.",
        ".We....W.l..W.",
        ".WWWDWWWWWWWW.",
        ".F.....F.p..p.",
        ".F.g...F..g...",
        ".FFF.FFF......",
        ".............."]),
    ("sunken temple", "Sunken temple", "a sunken temple", "Sandstone halls", "sand_lizard", "SANDSTONE", "", "SANDSTONE_FLOOR", "SANDSTONE", "STONE_PEAR", "GOLD_ORE", [
        "...............",
        ".WWWWWWWWWWWWW.",
        ".WC..W.l.W..CW.",
        ".W.g.W.O.W.g.W.",
        ".W...D...D...W.",
        ".WWWWW...WWWWW.",
        ".W.P.......P.W.",
        ".W.....g.....W.",
        ".W.P.......P.W.",
        ".Wl.........lW.",
        ".WWWWW...WWWWW.",
        "..............."]),
    ("mushroom farm", "Mushroom farm", "a mushroom farm", "Fungus bogs", "toad", "THATCH", "", "THATCH_FLOOR", "THATCH", "PUFFBALL", "COAL", [
        "...............",
        ".WWWNWW.FFFFFF.",
        ".Wu.k.W.Fp.ppF.",
        ".We.l.W.Fp.ppF.",
        ".W...CW.F....F.",
        ".WWDWWW.FFEFFF.",
        "....g......g...",
        ".FFFFFF..b.b...",
        ".Fp.ppE....ts..",
        ".Fp.ppF........",
        ".FFFFFF.b......",
        "..............."]),
    ("old boathouse", "Old boathouse", "an old boathouse", "Sea caves", "blue_crab", "MANGROVE", "MANGROVE", "MANGROVE_FLOOR", "MANGROVE", "SEA_GRAPES", "TIN_ORE", [
        "...............",
        ".WWWWNWWWW.....",
        ".Wb.b..k.W.www.",
        ".W.......D--ww.",
        ".Wtsl..C.W.-ww.",
        ".W.......W.-ww.",
        ".WWDWWWWWW.-ww.",
        "...g...b....ww.",
        ".nn..g...b.www.",
        "..............."]),
    ("alchemist's house", "Alchemist's house", "an alchemist's house", "Glowcap forest", "sporeling", "BIRCH", "BIRCH", "BIRCH_FLOOR", "BIRCH", "GLOWCAP", "COAL", [
        "...............",
        ".WWNWWWWWNWW...",
        ".Wkkk.Wr.r.W.G.",
        ".W....W....W...",
        ".W.ts.D..l.W.G.",
        ".Wl..CW.c.cW...",
        ".WWWWWWWDWWW.G.",
        "..G...g....g...",
        ".G..G.....G..b.",
        "..............."]),
    ("crystal observatory", "Crystal observatory", "a crystal observatory", "Crystal fields", "crystal_crab", "MARBLE", "", "MARBLE_FLOOR", "MARBLE", "GLASS_LILY", "SILVER_ORE", [
        "...............",
        ".S.WWWNWWWW..S.",
        "...Wkk.l.kW....",
        ".*.W..ts..W..*.",
        "...WC.....W....",
        ".WWWW.....WWWW.",
        ".W..D.....D..W.",
        ".Wu.W.g.g.W.aW.",
        ".W..Wl...lW..W.",
        ".WWWWWWDWWWWWW.",
        "..............."]),
    ("house on the water", "House on the water", "a house on the water", "Sunless sea", "abyss_crab", "PINE", "PINE", "PINE_FLOOR", "PINE", "MOON_REED", "IRON_ORE", [
        "...............",
        ".wwwwwwwwwwwww.",
        ".wwWWNWWNWWwww.",
        ".wwWe.k.u.Wwww.",
        ".wwW..l...W-ww.",
        ".wwWts..C.D--w.",
        ".wwW......W-ww.",
        ".wwWWWDWWWWbww.",
        ".wwwww-wwwwwww.",
        ".wwww---wwwwww.",
        "..g..---...g...",
        "..............."]),
    ("old prison", "Old prison", "the prison of the city", "Buried city", "stone_guard", "IRON", "", "", "IRON", "GHOST_ORCHID", "GOLD_ORE", [
        "RRRRRRRRRRRRR",
        "Re..Re..Re.CR",
        "R...R...R.g.R",
        "RIBIRIBIRIBIR",
        "R...L...L...R",
        "R.....g.....R",
        "RIBIR...RIBIR",
        "Re..R...R...R",
        "R..CR...Rb..R",
        "RRRRR...RRRRR"]),
]


def inside(rows):
    """Cells you can't get to from the edge without going through a wall, and the walls."""
    wide, high = len(rows[0]), len(rows)
    wall = lambda x, y: rows[y][x] in "WND"
    seen, todo = set(), [(x, y) for x in range(wide) for y in range(high) if (x in (0, wide - 1) or y in (0, high - 1)) and not wall(x, y)]
    while todo:
        x, y = todo.pop()
        if (x, y) in seen or not (0 <= x < wide and 0 <= y < high) or wall(x, y):
            continue
        seen.add((x, y))
        todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    return {(x, y) for x in range(wide) for y in range(high)} - seen


def build(room):
    named, title, text, region, guard, walls, wood, floor, fence, plant, ore, rows = room
    wide = len(rows[0])
    assert all(len(row) == wide for row in rows), "%s: %s" % (named, [len(row) for row in rows])
    of = lambda kind, what: "%s_%s" % (kind, what) if kind else what
    indoors = inside(rows)
    if named == "sunken temple":           # open to the front
        indoors = {(x, y) for x in range(1, wide - 1) for y in range(1, len(rows) - 1)}
    ground, cover, things, guards = [], [], [], []
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            own = LAND.get(c) or {"p": plant, "o": ore}.get(c, "")
            ground.append(own or "CAVE_FLOOR")
            cover.append("" if own else "BOARDWALK" if c == "-" else floor if (x, y) in indoors else "")
            things.append(of(fence if c in "FE" else walls, PIECES[c]) if c in PIECES else of(wood, FURNITURE[c]) if c in FURNITURE else THINGS.get(c, ""))
            if c == "g":
                guards.append([x, y])
            assert own or c in ".-g" or things[-1], (named, c)
    plan = {"version": 1, "name": title, "size": [wide, len(rows)], "levels": [{"level": 0, "ground": ground, "cover": cover, "object": things}]}
    entry = {"id": named, "name": text, "region": region, "blueprint": title, "guard": guard, "chest": region.lower().replace(" ", "_") + "_chest", "guards": guards}
    if region == "Buried city":
        entry["house"] = True
    return plan, entry


def write(path, old, new, key):
    names = {e[key] for e in new}
    kept = [e for e in old if e.get(key) not in names]
    lines = []
    for e in kept + new:
        rows = e.get("rows")
        text = json.dumps({k: v for k, v in e.items() if k != "rows"}, ensure_ascii=False)
        if rows:
            text = text[:-1] + ', "rows": [\n' + ",\n".join("\t\t" + json.dumps(r) for r in rows) + "\n\t]}"
        lines.append("\t" + text)
    open(path, "w", encoding="utf-8", newline="\n").write("[\n" + ",\n".join(lines) + "\n]\n")


def read(path):
    try:
        return json.load(open(path, encoding="utf-8"))
    except FileNotFoundError:
        return []


if __name__ == "__main__":
    made = [build(room) for room in ROOMS]
    write(BLUEPRINTS, read(BLUEPRINTS), [plan for plan, _ in made], "name")
    write(PLACES, read(PLACES), [entry for _, entry in made], "id")
    print("cave rooms")
