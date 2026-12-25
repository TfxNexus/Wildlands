# Feature specs (1.4 onwards)

What each roadmap item should do. **1.4 is built; nothing from 1.5 on is.** Numbers are first guesses and belong in `data/balance.json`. "Today" notes come from reading the code on 2026-12-25 and were not run.

## 1.4 Controls and combat feel

### Controls

| Input | Does |
|---|---|
| WASD, Shift | Move, sprint |
| Left click | Use the held thing as a tool or weapon: hit, chop, mine, punch, break (hold to repeat) |
| Right click | Use: interact with what you point at, otherwise use the held item |
| E | Open inventory; close any open screen |
| Q | Drop one held item (from 1.5); Ctrl+Q drops the stack |
| 1-9, wheel | Hotbar (wheel over the minimap zooms it instead, from 1.6) |
| C, M, Tab, Z, F1, Esc, Space | Craft, map, stats, smart aim, help, pause, swing |

- **Right click order:** 1) thing pointed at (chest, door, bed, NPC, ladder) 2) held item's use 3) raise shield (from 1.8).
- F (eat), T (drink), H (heal), G (wear), V (pick piece), Q (place) and X (take back) stop being default keys. F becomes a keyboard "use" for players without a mouse; I is freed.
- `keybinds.gd` saves custom keys. Clear or convert old entries so nobody keeps E on "Use".

### Smart aim
Today `TargetMarker` in `world.gd` draws a dotted line and pulsing gold corners. Remove the line only.

### One swing, many targets
Today `HandControls.primary()` either attacks or gathers, so a creature in range blocks the tree. New rule: a swing hits every creature in its arc **and** the target tile. Stamina and the swing sound are charged once per swing, not per target.

### Punching and breaking
- Trees and plants can be hit with anything that has no special use on the target; an axe is much faster.
- Weak built pieces (campfire, lean-to, wall, door, floor, bed, chest) can be broken by hand, slowly. They return their item.
- A chest with something in it can't be broken (from 1.5 it may spill its contents instead).
- Rock, ore and peaks need a pickaxe (unchanged from D-016).
- A floor or wall needs a few hits, so one stray swing does not wreck a base.

### I-frames
Today each slime has its own cooldown, so several can hit in the same frame.
- After a hit from a creature or projectile: 0.8 s invulnerable, sprite blinks, short knockback.
- Poison, starving, cold and hazard ticks ignore i-frames and do not grant them.
- Creatures get a very short window too, only if fast weapons make it necessary.

## 1.5 Loot on the ground and chests

### Dropped items
- Every source spawns a world drop: harvesting, breaking, creatures, bosses, loot chests, fishing (flies to you).
- Pickup radius: 1 tile to start, stored as a stat so 2.3 can raise it. Items slide to you when in range.
- A dropped-by-you item can't be picked up for 1 s.
- Full inventory: the item stays on the ground.
- Identical drops merge. Drops keep quality data, are saved, and are never placed in walls or deep water.
- Performance: cap loose drops (about 200) and merge aggressively. Ordinary resources may despawn after 10 minutes; gear never does.

### Chest screen
Layout like Core Keeper or Terraria: chest grid on top, your whole backpack and hotbar below.

| Control | Result |
|---|---|
| Sort | Cycle by name, type, amount; merges stacks. Separate button for chest and backpack |
| Search | Typing dims items that don't match. While typing, E and Q are letters; Esc leaves the box |
| Take all | Chest to inventory, as much as fits |
| Deposit all | Backpack to chest; the hotbar is left alone |
| Quick stack to chest | Move only items the chest already holds |
| Quick stack to inventory | Take only items you already carry |
| Shift-click, drag, right click | Jump across, move, split |
| E or Esc | Close |

- Today a chest is `{item id: count}`. It becomes a list of slots (27 to start). Save version 6 converts old chests; anything over capacity goes into extra slots, never lost.

## 1.6 Map, coordinates, waypoints

### Zoom
Three or four fixed steps for the corner map. Wheel while the pointer is over it, **+ / -** buttons beside it, and a rebindable "Map zoom" key that cycles. The full map zooms with the wheel and pans by dragging.

### Coordinates
- `X, Y` in tiles from world spawn. East is +X, north is +Y. Spawn is 0, 0, wherever your bed is.
- Small text under the corner map, visible during play. Underground adds the layer name.
- On by default. Toggled from a button on the full map and from Settings; both change one value in `settings.cfg`.
- Older island saves use that island's start as 0, 0.

### Waypoints
- **Create:** "Add waypoint" at your position, or right click a spot on the full map.
- **Set:** name (up to 20 characters), icon (about 12: home, mine, cave, chest, farm, camp, danger, star, flag, fish, village, ruin), colour.
- **List:** on the full map, with distance and direction, sorted by distance; rename, change icon, show or hide, delete (with a confirm step).
- Hidden or off-screen rules: visible waypoints sit on the edge of the corner map pointing the way.
- Saved per slot, with the layer (and island, for old saves). A death marker is added automatically and can be deleted.

## 1.7 Art and animation
- **Boat:** today `raft.png` is one still sprite. Draw down, up and side views (side mirrored), plus a turn step if it reads poorly. The player sits or stands to match, with paddle frames, gentle bob and wake particles.
- **Player animations:** add frames to `player.png` for tool arcs (chop, mine), punch, eat or drink, fishing cast and reel, shield raise, bow draw.
- **World reactions:** tree shake and fall, rock crumble, bush rustle, chest lid, door swing, crop sway, splash.
- Short actions (eat, craft at furnace) show a small progress ring so they can be interrupted by damage.

## 1.8 Shields and projectiles
- Off-hand is a new equipment slot. Shields have `block` (share of damage stopped) and a stamina cost per block; they never break (D-037).
- Holding right click raises the shield when nothing else claims right click. Blocking slows you and only covers the direction you face. No stamina, no block.
- Projectiles: one class with speed, damage, owner, lifetime; stops at walls and trees; used by players, creatures and later turrets.
- Bow in hand: hold **left click** to draw, release to shoot toward the mouse. Right click stays free for blocking only when the off hand holds a shield and the bow is not drawn.
- Arrows: crafted from wood, stone and fiber; some can be picked up again.

## 1.9 Underground

### How you get there (D-045)
**Shovel anywhere, with cave entrances as shortcuts.** Cave sites only appear in some mountain areas of an endless map, so entrances alone would be hard to find.
- Dig open ground (not water, not under buildings): three stages of digging, getting darker, then a hole with a ladder.
- You arrive at the same X, Y on the cave layer in a small cleared pocket. The ladder goes back up.
- Cave entrances lead straight down and open into larger, richer caves.
- "Slowly" comes from digging time, stamina cost and a short climb-down animation. There are no height levels within a layer.

### Contents
- Layer map: solid rock you mine through, open chambers, underground lakes.
- Ores by distance from spawn and by chamber: copper, iron, gold, crystal. Existing `ore` becomes iron ore, so old saves keep their items.
- Pickaxe tiers gate ores: wood mines stone and copper, copper mines iron, iron mines gold and crystal.
- Torch: wood + resin, or wood + slime gel. Held (lights around you, takes the hand) or placed.
- Furnace: stone, placed; takes ore + fuel over time into bars. Anvil for metal gear.
- Darkness is always on; monsters spawn in unlit areas; torches keep spawns away.
- Temperature is stable underground.
- Points of interest: abandoned mine, crystal grotto, underground camp.

## 2.0 Water life and farming
- Water creatures: fish shoals (visual and catchable), turtle, jellyfish, shark in deep sea, crab (exists). Hostile ones can hit the boat.
- Fishing: species by biome and depth, rarer catches with better rods.
- Farming: hoe tills grass or forest floor; seeds from wild plants and chests; watering can filled at fresh water; rain can water later.
- Growth uses in-game time, so it continues while the chunk is unloaded. Unwatered crops pause, they do not die.

## 2.1 NPCs and places
- NPCs: trader (swap goods, no coins at first), healer, smith, explorer (marks a place on your map). Simple requests ("bring 10 fish"), no dialogue trees.
- Uses for existing places: ruins hold blueprints; wrecks give salvage and boat upgrades; caves lead underground; chests restock after many days.
- New places: village (traders), shrine (temporary buff), lookout tower (reveals a large area), fishing dock (boat spot and fish trade), old workshop (parts for 2.2).

## 2.2 Electricity and automation
- Power: burner generator, water wheel, solar panel. Wires connect tiles; a network has supply and demand.
- Devices: lamp, switch, pressure plate, conveyor, auto-miner (on ore only), auto-furnace, sprinkler, harvester, turret.
- Machines are simulated as production over time, not item by item while unloaded: on load, add what would have been made, limited by fuel and storage.

## 2.3 Accessories and upgrades
Two or three accessory slots. Examples: magnet ring (pickup radius), swift boots, miner's lamp, warm charm, quiver. Found in points of interest and boss drops.

## 2.4 Cloud saves
Free options checked on 2026-12-25 (terms can change, re-check before building):

| Option | For | Against |
|---|---|---|
| Epic Online Services, Player Data Storage | Free; same service can do multiplayer relay | Needs an add-on (EOSG, MIT) and an Epic developer account; per-player size cap; players may need to sign in to carry a save across PCs |
| Talo (open source, has a Godot plugin with saves) | Simpler to set up | Free-tier limits not checked |
| Supabase | Full database | Free projects are reported to pause after about a week idle |

Suggested: try Epic first. Upload on manual save and quit, ask which to keep on conflict, never delete the local file.

## 2.5 Multiplayer
- Godot's built-in high-level multiplayer is free (LAN or direct IP, which may need port forwarding). Epic's relay could remove that need.
- Host-authoritative: the host owns the world and saves it; clients send inputs.
- This touches nearly every script, because they assume one player (`world.player`). From 1.4 on, write new systems to take "which player" as an argument so the change stays possible.
- No free dedicated servers are planned.
