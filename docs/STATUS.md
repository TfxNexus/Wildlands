# Project Status (handoff file)

> **Update this file at the end of every work session.** Older session notes are in git history and `CHANGELOG.md`.

- **Last updated:** 2027-01-02
- **Where we are:** 2.0 (Water life), 2.1 (Feel and fixes), 2.2 (One look), 2.3 (Ground and materials) and 2.4 (Creative workshop) are built and released, but not every owner check below is ticked. 2.5 (Heights and ways down) has begun: hills are built and the caves have a level of their own; you can dig into hillsides, rope bridges join them, there are many ways down into the caves, and rivers with waterfalls. All its tasks are built; the owner's check is next. The plan is in `docs/ROADMAP.md`.
- **Released:** `v2.4.0` on 2026-12-28 (earlier: `v2.2.0`, `v0.1.0`, `v0.7.0`, `v0.8.0`, `v0.9.0`, `v1.0.0`, `v1.1.0`, `v1.3.0`, `v1.4.0`, `v1.6.0`). Project version is `2.4.0`.
- **Godot:** 4.8 stable. **World gen:** 21 (dungeons; 20 has shafts to the Core; 19 has homes of bosses; 18 has island chains; 17 has places on the surface; 16 has rune stones around ruins; 15 has villages and roads; 14 has people and their homes; 13 has chasms, rivers and regions underground; 12 has shafts to the Deeps; 11 has rivers; 10 has more ways down; 9 has slopes that climb, more hills; 8 has broad hills with cliffs two tiles high; 7 and 6 have low cliffs, 5 and before are flat). **Save version:** 8.
- **Tests:** 106 files in `tests/`, passing on Windows with Godot 4.8 (2027-01-02), except that `raids_test.gd` fails about one run in three (see Known issues).

## Next up (do this first)
1. **[owner]** The big playtest: follow `docs/PLAYTEST.md` (170 steps in playing order, covering everything since 2026-12-29). The check list below has the same things in full detail. When the owner sends results, tick them here too.
2. Fix what it finds and release it as `v2.4.1`.
3. **[owner]** Answer the question under "Decisions needed".
4. **2.2 One look** is built. Left: your approval of the reference scene (check list).
5. **2.3 Ground and materials** (D-074 to D-084) and **2.4 Creative workshop** (D-085) are built.
6. **2.5 Heights and ways down:** hills, ramps, ladders, stairs and hopping down are built (D-086 to D-096), caves are on level -1 (D-089), you can dig into hillsides (D-097) and there are ropes and bridges (D-098); there are new ways down (D-099), and rivers with waterfalls (D-100); all wait for the owner's check. The owner asked on 2026-12-29 to go on without checking in between. All tasks of 2.5 are built; after the check comes its release, then 2.6 (Homes and halls).
7. **2.6 Homes and halls** has begun: the matching sets are built (D-101). So are the preview, dragging, swapping in place and undo (D-102), and roofs (D-104). The hammer builds straight from materials, a whole house at once if you like, and walls are taller (D-105). Upper floors with stairs and balconies are built (D-106). So are cellars (D-107). Rooms are recognised by what is in them and give small bonuses (D-108). Furniture is built: ten pieces in six woods (D-109). Torches, banners, shelves and trophies hang on walls (D-110). Slimes gnaw through wood from day 6, stone holds (D-111). Twelve plans and copies of your own go down with one click (D-112). Half walls in all 15 materials (D-113). The hammer also builds from chests, cupboards and barrels nearby (D-114). Thatch, timber frame, cobble and iron are full sets too (D-115), so 2.6 is built; it waits for the owner's tests.
8. **2.7 Underground reborn** has begun: the Deeps, a second level below the caves (D-116), six kinds of cave that follow the land above (D-117), four regions of the Deeps (D-118), chasms, rivers and old bridges (D-119), a plant, an ore and a light colour for every region (D-120), three creatures for each (D-121), two special places for each (D-122), and a house with rooms for each, built from blueprints (D-123). Rails, mine carts and lifts between levels came last (D-124). Cave-ins, only where the rock looks cracked (D-125), were the last task of 2.7: everything on its list is built. **2.8 People and places** has begun: eight kinds of people with a name, a look, a house and a day of their own (D-126). They need a new world. You can talk to them, trade, give gifts and do what they ask, and they remember it (D-127). Villages with a square, a well and three to six homes stand in new worlds, joined by roads with bridges and signposts (D-128). Ruins have rune stones with a puzzle and teach old building plans, wrecks give salvage and parts for a sail, old chests fill up again (D-129). 24 places stand between the villages, each with something to do (D-130). Between them live deer, birds, butterflies and frogs, traders walk the roads and fishers row on the water (D-131). What you find goes on the map by itself and into a journal (J) (D-132). With that everything on the list of 2.8 is built. 2.9 Farming and food has begun: hoe, watering can, seeds and four crops that grow on while you are away (D-133). Then twelve crops, six fruit trees and six flowers, each with a soil and two lands it likes best (D-134). Hens, goats and bees with houses, a trough, young, milk, eggs, honey and compost are built too (D-135). So is the kitchen: pot, oven, 30 meals with effects, drying (D-136). Scarecrows and crows, sprinklers and a greenhouse of glass (D-137) were the last task of 2.9: everything on its list is built. **3.0 Your empire** has begun: a settlement banner claims land, and what stands and lives there makes it a camp, village, town and city (D-138). People who like you can move in, eat from your chests and take one of eight jobs, also while you are away (D-139). You say what each chest is for (D-140), settlers have a mood and a wish (D-141), and guard towers, traps and guards hold off raids that are announced a day ahead (D-142). Every town may found another settlement, and carts and boats carry goods between them and to villages (D-143). A town builds great works together: harbour, market, town wall, great hall, lighthouse (D-144). The map has a page "Yours" with everything you own (D-145). All tasks of 3.0 are built; the owner has not tested them. 3.1, the sea, has begun: clear water shows the bottom, with reefs, weed and sunken ships you can take things from (D-146). You can dive to it, with air to manage (D-147). Canoe, sailing boat and cargo ship have health, a hold and things to build in (D-148). Docks, harbours that look after your boats, old lighthouses and currents are built (D-149). Island chains with creatures of their own, and the kraken are built (D-150): you now react to a bite and fight the fish on the line (D-151). All tasks of 3.1 are built. **3.2 Power and automation** has begun: water wheels, windmills, solar panels and burners feed lamps through wires and switches, and batteries keep what is left over (D-152). Conveyors, hoppers, auto-miner, sawmill, auto-furnace, harvester and electric sprinkler run on it (D-153). Electric doors, pressure plates, electric rails, shock traps and lifts that carry goods run on it too (D-154). All of it goes on where the map is not loaded, carts too (D-155), so 3.2 is built. **3.3 Fighting and gear** has begun: eight kinds of weapons that play differently, each with a special move (D-156), five enemy families with five roles that help each other (D-157), three accessory slots with nine new things to wear (D-158), and gear of which every piece is its own, with upgrades, enchantments and sets (D-159), and a boss for every land with a home to find or a calling stone to build (D-160). All tasks of 3.3 are built. **3.4 Weather, seasons, companions** has begun: weather that drifts over the map and matters for fields, fires, power, travel and sailing (D-161), and four seasons that change the look of the land, the crops and the weather (D-162), and animals that come along: a fox, a wolf, a horse, a donkey and a camel (D-163), and world events: falling stars, northern lights, herds on the move and a night of slimes (D-164). That completes 3.4. 3.5 has begun: the Core, level -3, with magma, machines and two metals (D-165). Dungeons made of rooms, with keys, traps and three bosses, are on level -4 (D-167). Portals lead from one place you have built to another (D-168). The collection book shows all there is to find, with prizes (D-169). All tasks of 3.5 are built. Next: 3.6 (cloud saves), which needs your answer first: see "Decisions needed". The owner plans one big playtest of everything unticked below.

## Decisions needed from the owner
| Question | Why now | Suggested |
|---|---|---|
| Where should cloud saves (3.6) be kept, and do you want them now? (D-047) | It is the next task, it needs an account with an online service, and it may cost money later | Wait until after your big playtest and a release |
| Is "one connected world, from the Core to the tower tops" the game's own idea? (D-054) | Guides everything from 2.3 on | Yes |

## Owner check list
Built and passing the tests, but not confirmed by hand. The owner has seen everything since the slopes (2.5) only in pictures, not in the game (2026-12-29).

**New menus (off the roadmap, asked for on 2027-01-02)**
- [ ] **Crafting (C), as a beginner:** open it with a few things in your bag. Is it clear what you can make, what needs a furnace or anvil, and what you still need?
- [ ] **What to do next:** choose something you can't make yet. Does the line under the ingredients help? Click an ingredient, then "Back to ..."
- [ ] **Pin:** the pin next to a recipe keeps what it needs under the small map while you play. In the way, or useful?
- [ ] **Made at:** click the little campfire, pot, oven, furnace or anvil at the top: only what is made there. Click it again for everything
- [ ] **Names or pictures:** the button next to the cross switches to the old view with every picture at once. Which do you like better?
- [ ] **Creative panel (B), every page:** Items, Build, Blueprints, Creatures, World, Travel, Try out, Cheats. Do you find everything without thinking? Point at something and read the bottom line
- [ ] **Recent and Starred:** what you used last, and what you marked with a right click
- [ ] **Try out:** the old "Tests" page as a list with explanations. The five settlement steps in order, from a camp to a great work
- [ ] **World:** "Everything on this page back to normal" after you changed a lot

**3.5**
- [ ] **Collection book, try it fast:** creative mode, page "Try out", "Other": Fill the collection book. "Empty the collection book" starts it again
- [ ] **The book while you play (K):** do you look at it by yourself? Are the dark shapes and their hints enough to go and look?
- [ ] **The line below the map** when something new goes in: nice, or too often?
- [ ] **Prizes:** worth it, and at the right numbers?
- [ ] **Portals, try them fast:** creative mode, page "Try out", "Other": Two portals. Right click the one beside you and go to the other
- [ ] **Do they look right,** awake, asleep, in all six colours, and in the dark of a cave?
- [ ] **The page of a portal:** is it clear at once how to name it, colour it and travel?
- [ ] **Travelling:** is the moment of waiting right, or too long?
- [ ] **The price:** 20 stone, 6 obsidian, 2 gold, 4 crystal for each. Too cheap, too dear?
- [ ] **Dungeons, try them fast:** creative mode, page "Travel", "Dungeons": old crypt, drowned temple, clockwork vault. Page "Try out", "Fights": into the nearest, all keys, to the boss, wake it up again
- [ ] **Finding one yourself:** a new world. Do you notice the old crypt, the blue gate in the caves, the brass door in the Deeps?
- [ ] **Keys:** is it clear which door you need and what is still missing? Are the three small keys under the map enough?
- [ ] **Rooms:** do they feel different enough, is thirteen too many or too few?
- [ ] **Traps:** is the warning of the spikes long enough? Are the stone heads fair?
- [ ] **Guards:** fights in the crypt with iron or steel gear, in the temple and the vault with better. Too hard, too easy?
- [ ] **The three bosses:** how do they look and move, are their prizes worth it?
- [ ] **Getting out:** the stairs at the entrance, and those that appear behind the boss
- [ ] **The Core, try it fast:** creative mode, page "Travel": go to the magma fields, obsidian halls, silent foundry, or a place such as the ancient forge
- [ ] **The way down:** do you notice the shaft with the red light in the Deeps? Is a mine shaft from the Deeps clear enough?
- [ ] **How it looks:** magma, rock, machines. Too dark anywhere, too orange?
- [ ] **Magma:** is it clear that it burns, and can you get out in time? Cool some with water
- [ ] **Heat:** go without cooling things, then with cinder melons, then in adamant. Frightening, or only annoying?
- [ ] **Creatures:** all nine. Too hard with steel gear, too easy with adamant?
- [ ] **The ancient forge:** is it clear that it needs a machine heart, and where to get one?
- [ ] **Adamant and nightsteel:** is the gear worth the trip, how does it look on you and in your hand?
- [ ] **An older save:** the Deeps unchanged, and the Core reached by your own shaft

**3.4**
- [ ] **World events, try them fast:** creative mode, page "World", row "Event": Stars, Lights, Herds, Slimes. "Natural" goes back to what comes by itself
- [ ] **Falling star:** does it look good as it flies, do you find where it came down, is digging it up worth the walk?
- [ ] **Northern lights:** pretty, or in the way? Too bright, too dim?
- [ ] **Herds:** do they walk past nicely, do they get stuck? Win a horse over from one
- [ ] **Night of slimes:** fun, or too much? Try it on a later day too
- [ ] **How often:** play about ten days. Too many events, too few?
- [ ] **Animals, try them fast:** creative mode, page "Try out", "Tame animals for you" brings a fox, wolf, horse, donkey and camel, ready to go
- [ ] **Win one over yourself:** hold a carrot or an apple near a wild horse, meat near a wolf. Is it clear what to do? Too quick, too slow?
- [ ] **Riding:** H on and off. Does it look right from every side, does the speed feel good? Gallop over the edge of a hill
- [ ] **Fighting and working from the saddle:** swing a sword, chop a tree
- [ ] **Following:** do they get in your way, do they get stuck, do they turn up again after a boat trip or a cave?
- [ ] **Fox and wolf:** do you notice that they help? Is the growl too loud?
- [ ] **Bags:** donkey and camel, and what is in them after saving and loading
- [ ] **Their page** (right click): name, wait here, let it go
- [ ] **Seasons, try them fast:** creative mode, page "World", row "Season": pick one, and "Its special day". "Natural" follows the day
- [ ] **How each season looks** in grassland, forest and swamp. Is winter too white, autumn too orange? Can you still see everything well?
- [ ] **The change:** go from day 10 to day 11 and wait: does the land turn gently, and do trees get their snow bit by bit?
- [ ] **Crops:** point at a field to see if it grows well now. Is ten days a good length? Is winter too hard for a farm?
- [ ] **Finds:** wild garlic, raspberries, chestnuts, winterberries. Do you meet enough of them, do they look right, and are the dishes worth making?
- [ ] **Special days** on day 6, 16, 26 and 36. Do you notice them, are they fun?
- [ ] **Warmth in winter:** too cold without good clothes?
- [ ] **Settings, page "World":** "Four seasons" off: everything is green again
- [ ] **Weather, try it fast:** creative mode, page "World", row "Weather": nine pictures, and "Natural" for what comes by itself
- [ ] **How it looks:** rain, storm, fog, snow, blizzard, sandstorm, heat, by day and at night. Too much, too little, does one hide too much of the game?
- [ ] **In a house:** does it stay dry inside while you see it rain outside?
- [ ] **How often:** play from day 2 on. Does the weather change too fast, rain too much?
- [ ] **Sound:** rain, wind and thunder. Too loud, too soft, does the loop annoy you?
- [ ] **Lightning:** is there time to leave the ring? "Fewer flashes" in the settings makes the light weaker
- [ ] **Fields** get wet by themselves in the rain
- [ ] **A campfire in a storm** keeps you safe only close by. Is that clear, and is it fun?
- [ ] **At sea in a storm:** pushed east, and the boat loses health. Can you still get home?
- [ ] **Warmth:** do you need a fire or clothes in a storm at night? Too harsh?

**3.3**
- [ ] **Bosses, start a new world** (homes only stand in new worlds). Creative mode, page "Travel": slime court, boar den, crab altar, toad pond, yeti den, worm pit, giant seat, and "giant nest" for the Spider Queen. Does each home look like something lives there?
- [ ] **Calling one:** right click the home. It says what it wants. Take that from the creative panel, and right click twice. Is that clear without reading this?
- [ ] **Rings on the ground:** is there time to step out of each one? Too easy, too hard?
- [ ] **Each boss:** does it feel different from the others? Which one is unfair, which one is dull? All of them are also under "Creatures", "Bosses"
- [ ] **Tide Crab:** hit it from the front, from behind, and while it is in its shell. Is it clear when to hit?
- [ ] **Dune Worm:** can you follow the sand that moves while it is under the ground?
- [ ] **Calling stone:** build one (creative, page "Build") in two different lands. Does the right boss come?
- [ ] **Losing or running away:** do you keep your offering?
- [ ] **Prizes:** try the three weapons, the fur, the ring and the shield. Worth the fight?
- [ ] **Gear, try it fast:** creative mode, page "Try out", "Work on gear": the page of an anvil, free of cost. Or right click a real anvil
- [ ] **Several of one kind:** make two iron swords and enchant one. Is it clear which is which, in the bag, in a chest and on the ground?
- [ ] **Upgrades:** take a sword and an axe to +3. Is the price fair, and do you feel the difference?
- [ ] **Enchantments:** Flaming and Frozen on a sword, Generous on a pickaxe, Mending on armour. Which would you never take?
- [ ] **Sets:** the six set buttons under "Try out". Put one on, then look at a piece in the bag (E): does it say clearly what the set gives?
- [ ] **Your old save:** is all your gear still there, and did Fine and Superb pieces stay what they were?
- [ ] **Accessories, try it fast:** creative mode, page "Try out", "All accessories": one of each in your bag. Open the bag (E), shift click three of them
- [ ] **Three slots:** put a fourth on and the oldest comes off. Is that what you expect? Dragging onto a slot chooses which one goes
- [ ] **Magnet ring:** things on the ground fly to you from 5 tiles, but not what you threw away. Too strong?
- [ ] **Miner's lamp** in a cave: light enough to do without a torch?
- [ ] **Swift boots, runner's belt, work gloves, quiver:** do you notice each of them?
- [ ] **Thorn pendant, ice pendant, lucky scarab:** found on enemies and in old chests only. Worth looking for?
- [ ] **The new icons,** and the boots on your feet
- [ ] **Enemy families, try it fast:** creative mode on open grass, page "Try out", "A pack attacks": all five roles of the family that lives where you stand. Do it in a forest, in snow, in a desert and in a cave too
- [ ] **Telling them apart:** can you see at once who is the guard, the shooter, the healer and the digger?
- [ ] **Rusher:** crouches, then dashes in a straight line. Is there time to step aside?
- [ ] **Guard:** hit it from the front, then from behind, then stun it with a war hammer. Is it clear that the shield stops you, and how to get past it?
- [ ] **Healer:** a light grows in its staff, then everyone hurt near it gets health back. One hit breaks it off. Do you go for it first?
- [ ] **Digger:** the mound comes towards you and shakes, then it jumps out. Can you get away in time?
- [ ] **Packs at night:** too many, too few? The first night has only rushers and shooters, diggers come at danger 2, guards at 3, healers at 4
- [ ] **What they drop:** resin and herbs, ice and silver, cotton and gold, coal and tin. Worth the fight?
- [ ] **Weapons, try it fast:** creative mode on open grass, page "Try out", "Weapons and targets": one of every kind is in your bag, and six slimes stand still for you
- [ ] **Special moves:** click hits at once. Keep the button down until the bar over your head is gold, then let go. Is that clear without being told? Does it ever come when you don't want it?
- [ ] **Sword** (whirl), **spear** (far, through two in a line, over fences; lunge), **war hammer** (slow, stuns; slam), **dagger** (quick, 2.5 times in the back; steps behind the enemy): do they feel different? Which is too strong or too weak?
- [ ] **Crossbow:** shoots arrows at once, then loads (blue bar). Held: a bolt through everyone
- [ ] **Staffs:** ember bursts, frost holds still. They cost stamina, no arrows. Held: three at once
- [ ] **Throwing knives:** throw, pick up, throw again
- [ ] **Bow:** a full draw now goes through the first enemy
- [ ] **Too tired:** swings at enemies cost a little stamina now, and without any you hit half as hard. Fair?
- [ ] **Holding the button on a tree or rock** still keeps hitting it, as long as no enemy is near
- [ ] **How they look:** in the hand, in all directions, and the icons
- [ ] **Crafting page:** raw poultry and goat meat are under "Materials" now, so that everything fits. Found them?

**3.2**
- [ ] **Powered things, try it fast:** creative mode on open grass, page "Try out", "Powered doors, cart and traps": a cart that goes to and fro between two chests, a door with a switch, a door with a pressure plate and two shock traps
- [ ] **Electric door:** opens with power, shuts without. Put a switch in its line. Right click the door to turn that round. Does it ever shut on you? Is it clear that it's a door?
- [ ] **Pressure plate:** step on it, the line goes on, and off 3 seconds after you left. Anyone can set it off, raiders too. Long enough to walk through?
- [ ] **Electric rails:** a cart that stands on one sets off by itself, comes back from the end of the track, and waits while hoppers fill or empty it (at most 20 seconds). Cut the power: it stops there
- [ ] **Ride over electric rails** in a mine cart: faster? Do you still get over them without power?
- [ ] **Shock trap:** an enemy on it gets hurt and stands still a moment, with all who are close. Then it charges for 3 seconds
- [ ] **Lift with power:** lead a conveyor into the lift below, with a chest beside the lift above. Does the ore come up? Wires beside the lift above also power the caves below. Riding works as before, without power
- [ ] **Far away:** leave a cart line and machines running, walk or sail far off for a few minutes, come back: did everything go on? The same after sleeping
- [ ] **Save and load while a cart is on its way** (also the autosave): it should go on as if nothing happened
- [ ] **A big factory:** is the game still smooth with a hundred conveyors or more?
- [ ] **Crafting page:** harvester, electric sprinkler and guard tower are under "Camp" now, next to the sprinklers and the banner. Found them?
- [ ] **Machines, try it fast:** creative mode on open grass, page "Try out", "A machine line": a miner and a sawmill feed a furnace by conveyor, and the ingots go into a chest. Beside it a field with harvester and sprinkler. Watch it for a minute. Is it clear what does what?
- [ ] **Conveyors:** hold one, then hold right click and drag the way it should run. R turns one. Drag from the end of a line to go on round a corner. Hit one with the hammer or a conveyor in hand to take it up. Walk on one: does it carry you nicely?
- [ ] **Hopper:** between two chests it moves things over. Right click it with an item in your hand to let only that through, again to let all through. Is the arrow easy to read?
- [ ] **Auto-miner** beside ore or coal and **sawmill** near trees, each with a chest or conveyor touching it. They don't use up the ore and trees: does that feel right, or too easy?
- [ ] **Auto-furnace:** put ore and wood in by hand, then by conveyor. Anything it can't use should come out again
- [ ] **Harvester and electric sprinkler** in a field. Does the farm run by itself now?
- [ ] **Go far away or sleep,** and come back: did the machines go on?
- [ ] **Speed and price:** too fast, too slow, too dear? (auto-miner 2 steel and 3 bronze; 6 conveyors for 2 wood and 1 iron)
- [ ] **Crafting page:** the pictures on "All" stand a little closer so that everything still fits. Still easy to read?
- [ ] **Power, try it fast:** creative mode on open grass, page "Try out", "Ways to make power": a windmill, solar panel, burner, battery, switch and three lamps, all wired up. Make it night: do the lamps come on by themselves? Is the light nice, too bright or too dark?
- [ ] **Wires:** hold copper wire, then hold right click and drag from one machine to another. They run under walls and into a house. Green dots have power, red ones don't. Hit a wire with wire or the hammer in hand to take it up; Ctrl+Z takes back the last drag
- [ ] **Water wheel:** Go, "Waterfall", and put it on the river beside the bank. On a lake or the sea it says why not
- [ ] **Burner:** right click with wood, charred logs or coal in your hand. It burns only when wheel, mill, sun and battery are not enough
- [ ] **Switch:** right click cuts the line, again joins it
- [ ] **Too little power:** hang many lamps on one windmill. They should get dimmer, not go out. Right click a machine: does the text tell you enough?
- [ ] **Floors and caves:** a wire on the ground and one right below it in a cellar or right above on an upper floor join by themselves. Is that clear without being told?
- [ ] **How it looks:** wheel, windmill, burner, panel, battery, switch and both lamps, by day and by night

**3.0**
- [ ] **Try it fast:** creative mode, page "Try out", "A camp" on open grass. "Five more settlers" (with beds) and "The next rank" let it grow, "Settlers work a day" fills the chests
- [ ] **Settlement banner** (6 wood, 5 stone, 2 cloth): plant it on open ground. A green square shows your land before you place it, a dashed line afterwards
- [ ] **Right click the banner:** name, colour, and what the next rank needs. Is it clear what to do next?
- [ ] **Camp** needs a fire and a bed. **Village** and beyond need settlers
- [ ] **Invite someone:** a friend (3 hearts) has a page "Move in" when you talk to them. It says what is missing: a camp, a free bed, room. They are there the next morning
- [ ] **Beds:** everyone needs one of their own on the ground floor; you can't sleep in it. Take it away and they tell you
- [ ] **Jobs:** right click the banner, "People", choose a face, click a job. Or talk to them, page "Job". Eight jobs: farmer, woodcutter, miner, fisher, cook, smith, guard, hauler. A "+" marks what they are good at
- [ ] **What they make** goes into chests on your land. Too much, too little? (A woodcutter brings about 25 wood a day.)
- [ ] **Farmer:** leave fields dry, ripe and empty, with seeds in a chest. Everything looked after?
- [ ] **Cook and smith** take from the chests. Is it annoying when they use something you wanted to keep?
- [ ] **What a chest is for:** open a chest on your land and click the first button at the top (a chest). Choose food, wood, ore ... or "Only mine". Clear enough?
- [ ] **A whole store room at once:** tick "Also the others in this room" in that window, then choose
- [ ] **Hauler:** "Three mixed-up chests" on the Tests tab, give each chest a kind, make someone a hauler: everything ends up where it belongs
- [ ] **"Stores"** on the banner's page: all you own, with filters and search. A click locks something; settlers then never use it up
- [ ] **Mood:** a face on everyone's picture (banner, "People") and over their head when you are close. Green happy, yellow content, red unhappy, blue about to leave. "Change their mood" on the Tests tab goes through all four
- [ ] **The reason:** click someone, then point at the face or at Bed, Food, Safe. Is it clear what to do?
- [ ] **A wish:** the last picture in that row is what they would love near their bed (flowers, books, a light, a fire, a table, something on the wall, animals). Put it within 5 tiles of the bed
- [ ] **Leaving:** without a bed or food they get unhappy, say they will leave in 2 days, and go. Too soon, too late? Help or gifts keep them
- [ ] **Food:** each eats one thing a day, a meal if there is one, the plainest first, nothing raw. With empty chests they work half as fast
- [ ] **Guard:** fights slimes that walk onto your land, by day and night
- [ ] **Go away for a few days** and come back: did the work go on?
- [ ] **Try a raid fast:** creative mode, page "Try out": "A camp", "Towers and traps", then "Raid right now". "Raid tomorrow night" shows the warning
- [ ] **Guard tower** (14 wood, 10 stone, 2 iron ingots, 1 rope, at an anvil): right click it to load arrows. It shoots 8 tiles far, over walls, and takes more arrows from your chests by itself
- [ ] **Spike trap** (1 iron ingot, 2 wood give 2) and **sticky trap** (2 wood, 1 resin give 2): you and your people walk over them unharmed
- [ ] **The warning:** at dawn, one day before: how many and from which side, with crossed swords on the map. Is it noticed, and enough time?
- [ ] **"Defence"** on the banner's page: your defence next to the raiders, and what it is made of. Clear what to add?
- [ ] **At home when they come:** they go for your chests, grab a handful and run. Beat them and they drop it. Too many, too strong, too weak?
- [ ] **Walls:** they hack through wooden doors and fences, stone holds. Only a chest marked "Only mine" is left alone
- [ ] **Away when they come:** defence as strong as the raiders holds and the prize lies in your chests, otherwise a few things are gone. Fair?
- [ ] **Raids off, normal or hard:** in Settings, tab Play, or on the page "Defence"
- [ ] Look of tower, traps, raiders and their chief
- [ ] **Dive:** on the raft, or on the shore facing the water, press H. H again brings you up. Does it look and feel like being under water? Do you find your way back to land?
- [ ] **Air:** the bar with the bubble runs out in 40 seconds, warns you near the end, then you drown. Is that enough time? A diving mask (glass, hide, resin) gives 25 seconds more, a diving helmet (copper, glass, sponges) 80 more, flippers make you faster
- [ ] **What only divers find:** out where the water is dark: sponges, sea fans, old chests, bubble springs you can breathe from, and the hold of a sunken ship. Fast: creative mode, page "Travel", "Sea floor"
- [ ] **Fishing:** hold a rod and right click water. Don't click at the small twitch; click when the float goes under with a "!". Then hold the button to pull and let go to give line, so your line stays in the green. Is it fun, too easy or too hard? Try a tuna in deep sea, with a plain rod and with an iron rod
- [ ] **Island chains (new world):** creative mode, page "Travel", "Frost isles", "Palm isles" and "fire isles". Do they look different enough, and are they worth the journey? Sail to one without creative mode too
- [ ] **Island creatures:** penguins, seals, giant tortoises, coconut crabs, iguanas and lava crabs. Do any look or behave wrong?
- [ ] **Kraken:** creative mode, creatures, Kraken (it takes you out to sea). Better with a boat of your own and a good sword or bow. Can you see where the arms come up? Too hard or too easy?
- [ ] **Docks:** craft them (2 wood, tab "Build"), hold right click on the water at a beach and drag out. Chest and torches on it, a boat beside it: does it look and feel like a harbour?
- [ ] **Harbour:** with a boat at the boat landing or harbour of your settlement, open its page and click "Unload". A damaged boat at a finished harbour mends by itself
- [ ] **Old lighthouse:** creative mode, page "Travel", "Sea lighthouse". Right click it from your boat with 6 resin and a torch. See it at night too. Is the next one on your map?
- [ ] **Currents:** creative mode, "Current". White lines show where the water goes: too strong, too weak, easy to see?
- [ ] **Sail a boat:** make a canoe, sailing boat or cargo ship (craft menu, "Special"), hold it and right click water. It speeds up and slows down by itself: does steering feel good? Creative mode has all three as items
- [ ] **Getting on and off:** right click land to go ashore, the boat waits there; right click the boat to board it. Do you find it again (a small boat on the maps)?
- [ ] **The page of the boat:** aboard, right click the boat itself or open water: its hold, repairs, taking it out of the water, four things to build in. Is it clear?
- [ ] **Rocks and sharks:** rocks stick out of the sea (creative mode, page "Travel", "Sea rocks"). Running into one at speed hurts the boat, a shark too, you stay unhurt. Too much, too little?
- [ ] **Sinking:** a boat without health goes down and you float on its planks. Dive (H) and right click the wreck: is everything from the hold there?
- [ ] Look of the boats from all sides, with sails up and rolled up, with copper plates, at night with a lantern
- [ ] **Look into the water:** near the coast and on light sandbanks further out you see sand, weed, coral, shells and stones on the bottom. Do they look as if they lie under water?
- [ ] **Take something:** on the raft, right click coral, weed, shells or a giant clam beside you (a white square shows it). From the shore it works too. With a rod in your hand you fish instead. Is it clear what you can take and what not?
- [ ] **Sunken ships:** right click one three times for its cargo. Fast: creative mode, page "Travel", "Sunken ship" and "Reef" put you there on a raft
- [ ] **What it is for:** dry seaweed on a rack, seaweed and a shell make compost, a pearl and gold (or silver) make a ring for better fish, coral sells well
- [ ] **Everything you own:** open the map (M) and click "Yours". Your settlements, outposts and trade routes are listed; a click moves the map there and says how things are. A red "!" means something is wrong. Clear without explanation?
- [ ] **Outposts:** put a bed and a chest far from home, also in a cave: they are in the list. A waypoint you put there gives it its name. Fast: creative mode, page "Try out", "An outpost"
- [ ] **Icons on the map:** beds, chests, workplaces, fields, animals, towers, trade, great works. The small buttons hide one kind. Too crowded?
- [ ] **Try great works fast:** creative mode, page "Try out", "A camp", "Five more settlers", then "Plans for great works" (makes it a town, with materials and plans). Put a plan down on open ground, then "Finish the great work"
- [ ] **Without creative mode:** right click the banner of a town, page "Works", choose one, "Take the plan", right click where it should stand. Clear without explanation?
- [ ] **Watch it grow:** marked ground, walls, roof, finished. Settlers with the job Builder stand around it; hits with your hammer help. About two days with a few settlers: too fast or slow?
- [ ] **Harbour** (beside water), **market** (two traders by day, walk between the stalls), **great hall** (room for 10 more), **lighthouse** (look at it by night, and at your map)
- [ ] **Town wall:** begin it on the page. Does it go round well, with gates where you need them?
- [ ] Look of all four buildings in every stage
- [ ] **Try trade fast:** creative mode, page "Try out", "A camp", then "A trading post" (makes it a town, with goods and the nearest village on your map). Right click the post, "New route". "Carts arrive now" goes on to the next stop
- [ ] **Trading post** (12 wood, 2 cotton cloth, 2 rope, 1 copper ingot) and **boat landing** (16 wood, 4 stone, 3 rope, 1 iron ingot, beside water)
- [ ] **New route:** choose a place, by cart or by boat, what to send and what to bring back. Clear without explanation?
- [ ] **Prices:** a village sells what its land has and pays a quarter more for one kind of goods. Fair?
- [ ] **A road** you pave (cobbles, bricks, boards or dirt) makes a cart faster; the next trip uses it. Worth building?
- [ ] **On the way:** you meet the carrier with the mule, or the cargo boat, and can talk to them. Dots on the map show the route and where it is
- [ ] **Second settlement:** a town may found another, 84 tiles away or more. On the page "People", "To ..." sends someone there; they need a free bed
- [ ] Look of trading post, landing and cargo boat
- [ ] **How they look:** at the tree, the rock, the fire, the field; in bed at night
- [ ] **Your land:** no slime appears on it, and from a camp on the hammer builds from every chest on it. Enough of a reward?
- [ ] **On the map:** your border and flag, on the corner map too, and a page in the journal (J)
- [ ] Take the banner down and plant it elsewhere: name, colour and people move along
- [ ] Look of the banner in six colours, waving

**2.9**
- [ ] **Try it fast:** creative mode, page "Try out", "A greenhouse" on open ground (13 x 9 tiles): a glass house with crops and a large sprinkler, a field with a small one, and a scarecrow
- [ ] **Glass** (3 sand, 1 wood at the furnace give 3). **Glass wall** and **glass roof** (1 glass, 1 wood each): build walls with a door, till at least 4 tiles inside, right click with the roof in hand
- [ ] **Greenhouse:** every crop loves it there (grows half as fast again), its soil dries half as fast, no crow gets in
- [ ] **Sprinkler** (2 copper ingots, 2 stone) waters 3 x 3 tiles, **large sprinkler** (3 iron ingots, 2 copper ingots, 3 wood) 5 x 5. Right click with a watering can or water to fill it. A green square shows how far it reaches
- [ ] **Crows** come by day to 6 crops or more that are half grown. Walk up to chase them off, or they set a crop back a quarter. "Send crows" on the Tests tab. Fair, or annoying?
- [ ] **Scarecrow** (3 wood, 6 fiber, 1 cloth) keeps them off, 8 tiles each way. Three looks
- [ ] **Food pictures** redrawn with more depth: bowls, pies, cakes, jars, bread, corn, egg, milk, cheese
- [ ] **Try the kitchen fast:** creative mode, page "Try out", "A kitchen" on open ground: cooking pot, oven, drying rack and table. All food is under Items
- [ ] **Cooking pot** (4 iron ore, 4 wood, 4 stone) and **oven** (6 clay, 8 stone, 2 wood): right click one to see what you can cook there. Is it easy to find a meal?
- [ ] **Meals tab** in crafting (C): 30 meals in rows. Meals are not on the All tab, but a search there finds them. The arrows beside an ingredient show what else can go in
- [ ] **Effects:** each meal does one more thing for a few minutes (under the bars): stronger, faster, warmer and so on. The last meal counts. Are they worth cooking for?
- [ ] **Drying rack** (6 wood, 4 fiber): right click with raw meat, fish or fruit, four pieces at once; dry after three minutes, or press "Dry what hangs on racks"
- [ ] **Jam and pickles** in the pot
- [ ] **Food goes bad** is off. Switch it on in Settings, tab Play: a part of your fresh food spoils every morning, half as much in chests. What is dried, in a jar, cheese and honey keeps. Spoiled food makes compost. Fair, or too harsh?
- [ ] Look of pot, oven, rack and all meals
- [ ] **Try it fast:** creative mode, page "Try out", "A small farm" on open grass: a hen house, a goat shed, a full trough, a beehive, three hens and two goats. "A day for your farm animals" lets a day go by
- [ ] **Houses:** hen house (10 wood, 8 fiber, room for 4), goat shed (16 wood, 10 fiber, room for 3), trough (6 wood). All within 8 tiles of each other. Is it clear what an animal is missing from the picture above its head?
- [ ] **Hens** come from farmers: set one down near its house. **Goats** too, or tame a wild one in the mountains by feeding it. It no longer attacks while you hold feed
- [ ] **Trough:** right click it with grain, seeds, vegetables or fiber, then with a full watering can. Is filling it every few days too much or too little work?
- [ ] **Produce:** right click the hen house for eggs and manure, a goat with a bottle above its head for milk (sometimes wool)
- [ ] **Young:** two well fed animals and a free place in the house give a chick or kid after some days. Forgotten animals give nothing, but never die
- [ ] Animals come to feed in your hand, go in at night, and can't be hurt. A **rope** in hand takes one along in your bag
- [ ] **Bees:** a swarm sometimes comes out of a felled tree, or from a farmer. The hive makes honey, faster beside flowers and fruit trees, and helps crops near it
- [ ] **Manure and compost** on tilled soil (right click) make the crop there grow faster until you harvest it
- [ ] Look of the animals, houses, hive and trough. Fried egg, cheese and poultry by the fire
- [ ] **Twelve crops** on four soils: good soil (grass, forest floor, dirt), sand, mud and clay, each with its own colour. Snow and rock still need a dirt block. Can you tell the soils and the ripe crops apart?
- [ ] **Best place:** a seed says what it likes ("Likes sand, desert and beach"). When you plant it, a note says if it grows well there. Is that clear, without having to look anything up?
- [ ] **Seeds** you find while tilling mostly suit the land you till. Farmers, fishers, healers, traders, explorers and hermits sell some
- [ ] **Fruit trees:** plant a sapling on open ground with a right click, one tile away from the next. Water it until it has blossom; then it bears fruit again and again by itself. Saplings: sometimes when you fell a wild tree, or buy them
- [ ] **Look of the plants** (redrawn after your notes): fruit trees made from the game's own trees, saplings and crops with more depth. Can you make out each plant in a full field?
- [ ] An **axe** fells a fruit tree (you get the sapling back); a normal hit on a tree with fruit only picks it
- [ ] **Flowers** bloom again after picking, are good gifts, and make crops beside them grow faster
- [ ] Creative mode: all seeds and saplings are under Items; "Ripen crops" under "Try out" also works on trees
- [ ] **Till:** craft a hoe (4 wood, 2 stone) and swing it at grass or dirt, or hold the button. Sometimes seeds turn up in the grass. Often enough?
- [ ] **Plant and water:** right click with seeds, then with a watering can (5 wood, 1 rope; fill it at a pond or river). Hold the button to work along a row
- [ ] **Growth:** crops only grow in dark, wet soil, and wait when it is dry. Is watering about once a day too much work? Creative mode, page "World": "Plants grow" makes it faster, "Ripen crops" under "Try out" finishes it
- [ ] **Harvest** with any click on a ripe crop. Can you tell at a glance that wheat, carrots, potatoes and pumpkins are ripe?
- [ ] A shovel makes a field grass again; an empty dry field goes back by itself after two days
- [ ] Bread, baked potatoes and pumpkin soup by a fire. Farmers sell seeds

**2.8**
- [ ] **Found places:** walk around. A place shows up on both maps with its own icon as soon as you see it, with a note below the corner map. Are the icons clear? Too many?
- [ ] **Journal:** press **J** (or the button on the map). Try the tabs, the search, "Newest first", "Show on map" and "Set waypoint". Click an icon on the big map as well
- [ ] **Deer** in meadows and forests: a stag with a few does. When one runs, all run. Can you hunt them with a bow, and is that fun?
- [ ] **Birds, butterflies and frogs:** birds fly in, peck, and fly up when you come near; frogs jump into the water. Enough of them, or too many?
- [ ] **On the road:** by day a trader with a mule, an explorer or a guard walks along the roads between villages (new world needed for roads). Talk to them with a right click
- [ ] **Fishing boats** on lakes and the sea by day. Go up to one on your raft and talk
- [ ] **Places** (new world; creative mode, page "Travel": 24 new pictures, from "shrine" to "white lighthouse"): do they fit the land, and do you come across one often enough while walking?
- [ ] **Search** the windmill, farm, oak, dock, logging camp, graveyard, bones, fallen star and quarry with a right click. They fill up again after 20 days
- [ ] **Once a day:** the shrine, the old king and the mushroom ring heal and rest you; the brew at the witch's hut cures poison
- [ ] **Lookouts:** the watchtower and the lighthouse draw the land around them on your map. Standing stones, totem poles and the obelisk mark another place
- [ ] **Bandits** guard the chest in their camp. Is the fight fair?
- [ ] **The travelling merchant** is there on 4 of 6 days, and only comes or goes while you are far away
- [ ] The hot spring and the igloo warm you; the old workshop works as a furnace and an anvil
- [ ] **Ruins** (new world; creative mode, page "Travel", "ruin"): right click the four stones. There are two kinds of puzzle. Is it clear what to do, and are they fun?
- [ ] A solved ruin teaches an **old plan**. Hold a hammer, page "Plans": do the six new buildings look good?
- [ ] **Wrecks:** right click one for salvage. Two ship fittings make a **sail** (tab "Special"): carry it on the raft. Is it fast enough?
- [ ] Chests and wrecks have something again after 20 days (creative mode, page "World", day +10 twice)
- [ ] **A village** (new world; creative mode, page "Travel", "village"; again for the next one): does it feel lived in, and do the houses suit the land?
- [ ] At noon everyone meets at the square; at night they go home to sleep
- [ ] **Roads:** follow one from village to village, over bridges and slopes. Do any end oddly or look out of place?
- [ ] **Signposts:** right click one. You can make your own too (4 wood, tab "Camp")
- [ ] A village you walk into says its name and goes on your map
- [ ] New world: someone lives not far from the start (creative mode, page "Travel": any of the eight homes)
- [ ] They work by day, sit at the fire at noon, go in at dusk and sleep in their bed at night (creative mode, page "World": move the clock and watch)
- [ ] Right click on someone: they turn, wave, say who they are, and a window opens
- [ ] **Trade:** swap something; are the prices fair, and are there goods you want? New ones come every 3 days
- [ ] **Request:** say yes to one, follow the star on the map, come back for the thanks (creative mode, page "Creatures", "New request" until you like it)
- [ ] **Walk with someone** who asks for it (healer, trader or explorer): do they keep up, and is it fun?
- [ ] **Gift:** once a day; each kind of person has favourites. Hearts bring better prices and one more thing to trade
- [ ] Their house can't be broken, slept in or rebuilt; in creative mode it can
- [ ] The eight homes, the people and someone asleep look good

**2.7**
- [ ] **Cave-ins:** creative, B, Go, "cracked rock". Can you tell the cracks from ordinary rock? Hit it with a pickaxe and step back: is one second enough to get away, and does the fall feel heavy?
- [ ] Put a pillar within 2 tiles of cracked rock, then hit it: it should stay up.
- [ ] Lure a creature below cracked rock and bring it down. Is it a good trap?
- [ ] **Rails:** craft some, hold right click and drag. Do bends, crossings and dead ends join up the way you expect?
- [ ] **Mine cart:** place it on rails, right click it, hold a direction. Is the speed fun, and does it go where you steer at a crossing? Right click gets you out.
- [ ] **Chest cart:** walk against it to push it. Does it roll far enough? Push it with your own cart too.
- [ ] **Lift:** build one on the surface, ride down, build another on the station below: now it goes to the Deeps. Is up and down clear in the middle?
- [ ] Creative, B, Go, "mine": the old mine has a track with a cart round it (any world made since the chasms came).
- [ ] **Ten houses underground:** new world, creative, B, Go: miners' hall, hunters' lodge, snowed-in outpost, sunken temple, mushroom farm, old boathouse, alchemist's house, crystal observatory, house on the water, old prison. Which one do you like least?
- [ ] Walk in by the door. Do doors, lamps and chests work, and can you take a chair, a lamp or a wall with you? Is it still gone when you come back?
- [ ] Do the creatures inside make it exciting, or are the rooms too small to fight in?
- [ ] **Twenty special places:** new world, creative, B, Go: every place has a button (old forge, frozen ship, mushroom village, vault...). Which one do you like least? Do any look out of place?
- [ ] Walk around the big thing in a place. Does it stop you where you expect, and can you reach the chest?
- [ ] **Guards:** do creatures wait there when you come on foot, and are they gone after you opened the chest and came back? Is the chest worth it?
- [ ] Without creative: do you come across places often enough while exploring, or too often?
- [ ] **Creatures of every region:** new world, creative, B, Go to each kind of cave and region of the Deeps, and wait a little. Do they fit there? Which one do you like least? All of them stand still in the creature room (B)
- [ ] **Sleepers:** walk up to a heap of stones, a mushroom or a mound of sand. Is the surprise fun, and is there time to step back?
- [ ] **Shooters:** the toad (fungus bogs) and the wisp (buried city). Can you dodge, and block with a shield?
- [ ] Are the Deeps too hard now with an iron sword and iron armour? Is the loot worth the fight?
- [ ] **New gems in the rock** (sapphire, ruby, emerald, amber, quartz): creative, B, Go: "crystal fields". Do they fit the rock now?
- [ ] **A plant for every region:** new world, B, Go to each kind of cave and each region of the Deeps. Can you spot the plants, and do they look right there? Pick one of each and use it
- [ ] **Light:** does every region have its own mood? Is it bright enough everywhere? Does it change smoothly when you walk from one to the next?
- [ ] **Ore:** do you notice more of one ore in each region (copper under forest, silver under snow, gold under desert)?
- [ ] **Chasms:** new world, creative, B, Go: "chasm". Does it look deep? Walk against the edge and keep walking: you fall into the Deeps. Is it clear, and never by accident?
- [ ] **Rivers and old bridges:** B, Go: "underground river" and "old bridge". Do they look natural? Walk over a bridge from both sides
- [ ] Put your own rope bridge over a chasm and over a river in a cave, and take it down again
- [ ] Great halls: wide open places in the caves of a new world
- [ ] **New crystals:** creative, B, Go: "grotto". Do they fit the other art now?
- [ ] **Regions of the Deeps:** B, Go: "glowcap forest", "crystal fields", "sunless sea", "buried city". Do they feel like four different places?
- [ ] Can you find your way through the buried city, and walk or raft round the sunless sea?
- [ ] Cut a giant glowcap (axe), a crystal spire (iron pickaxe) and an old pillar (pickaxe)
- [ ] **Six kinds of cave:** creative, B, Go: "ice caves", "root caves" and so on. Does each look right? Can you tell floor from rock in all of them?
- [ ] Walk from one kind into the next. Does the border look natural?
- [ ] The name shows after a few seconds in a cave. Nice, or in the way?
- [ ] **The Deeps:** new world, creative, B, Go, "deep shaft". Right click the hole. Is it clear that it is a way down?
- [ ] Is it light enough down there with a torch, and without? Is it too much like the caves, or different enough?
- [ ] Build a mine shaft (8 wood, 2 iron ingots, 2 rope) in a cave of an older world and go down
- [ ] Are the creatures down there too strong? Is the ore worth the trip?
- [ ] Map (M): the button at the side goes through surface, caves and Deeps

**2.6**
- [ ] Ore boulders above ground, ore in cave walls, and the lock on chests after the redraw
- [ ] **Hammer:** craft one (2 wood, 2 stone), hold it, right click for a small house. Then drag one of your own size. Is it clear without explanation?
- [ ] Change shape and material by clicking the bar and with T and G; swap a wall for a window; take things down with left click
- [ ] Are the walls tall enough now? Walk in: the front wall should drop so you see the room
- [ ] **Thatch, timber frame, cobble, iron:** build a small house of each in creative mode (hammer, then G for the material). Which one do you like least?
- [ ] Is it clear that a timber frame needs wood **and** red clay?
- [ ] **Chests nearby:** put your wood and stone in a chest, stand within 8 tiles with the hammer and build. Is it clear on the bar what you have? Does Ctrl+Z put it back in the chest?
- [ ] **Half walls:** hold the hammer, press T until the low wall, and drag a yard in front of a house. Does it look right beside the tall walls? Click a wall of your house to lower it, and raise it again with a wall
- [ ] **Plans:** hold the hammer and press V until "Plans". Put down a hut and a cottage, turn one with R. Is it clear what it costs and what a bed or chest in your bag does? Copy your own house with the last picture and build it again
- [ ] Which of the twelve do you like least? Which one is missing?
- [ ] **Slimes break wood:** creative, B, Danger 5 or more, at night in a closed wooden house without a campfire. One slime needs about 30 seconds for a wall. Is that fair, or too fast? Try the same with stone, and with Settings, Play, "Slimes break wood" off
- [ ] **On the walls:** hold a torch and right click the back wall of a room, and beside the door outside. Craft a banner (1 wood, 2 cloth), change its colour with R. Shelves are last on the furniture page. Is it easy to hit the right spot?
- [ ] Trophies (creative, B, Things, Home): which head doesn't look good? Are they rare enough (1 in 10, bosses always)?
- [ ] **Furniture:** hold the hammer, press V for the second page, drag a table and put chairs round it. Is it clear? Turn a chair and a bookshelf with R
- [ ] Sit on a chair, a stool and a bench (F, or right click); put something in a cupboard and a barrel; look at a lamp at night
- [ ] Which pieces of furniture don't look good, and in which wood?
- [ ] **Rooms:** put a bed in your house, read the hint, add a torch. Do the same with a campfire and table, and with a furnace, anvil and chest. Are the messages clear? Do the bonuses feel right?
- [ ] **Cellar:** on the ground floor of your house choose the third picture on the bar, right click, walk down the stairs from behind. Is it clear which way to go? Try Ctrl+Z after you came up
- [ ] **Upper floor:** stand in your house, choose the second picture on the bar, right click, walk up the stairs. Is it clear where you are, upstairs and from outside?
- [ ] Build a balcony: upstairs choose floor, drag out over the front wall, put a door in the wall and a fence round it
- [ ] Add a third floor, sleep in a bed upstairs, save and load up there
- [ ] Roofs: with the hammer, right click in a closed room. Again for another shape
- [ ] Walk in, out and behind the house: does the roof open up the way you like?
- [ ] Take a roof off with an axe or pickaxe, and with Ctrl+Z. Pull the walls down under one
- [ ] Creative (B), Go, "Houses of every kind": which roofs don't you like? H hides them all
- [ ] New look (D-103): shipwreck, ruins, houses, furniture. Which ones still look flat?
- [ ] Walk over every kind of ground: enough detail, or too busy anywhere?
- [ ] Hill walls from the front, the sides and the back
- [ ] Walk through a cave and into a hill: is it clear what is wall and what is floor, and does the view feel right now?
- [ ] Ore in caves and in boulders above ground: does it look like ore?
- [ ] With a wall, fence or floor chosen: do you see where it will go, and red where it can't?
- [ ] Hold the right button and drag: a line of wall, a room, a floor, a fence. Left click cancels. Does it feel natural, and is a single click still easy?
- [ ] Click a window or door onto a wall, and drag stone walls over wooden ones: you get the old pieces back
- [ ] Ctrl+Z after each of those
- [ ] Creative (B), Go, "Houses of every kind": does each set match, and which ones don't you like?
- [ ] Build a small yard with a fence, a gate and pillars, in wood and in stone
- [ ] Shut an animal in a fenced yard: it should stay in

**2.5** (start a **new** world: old ones stay flat)
- [ ] Sinkholes, crevasses and river caves after the redraw: detailed enough, and does the water match?
- [ ] Do you still find anything that stands on two levels or clips through something?
- [ ] **Rivers (new world):** creative (B), Go: "Waterfall" and "River cave". Does the water look like it really falls? Follow a river from its spring to its end
- [ ] Walk into a river cave on the left and on the right of the water, and take the steps down
- [ ] New look of the mine head, the well and the stone steps inside hills: enough detail and depth now?
- [ ] Raft, fishing rod, waterskin and a rope bridge on a river
- [ ] Fill in the river right above a fall with sand, then dig it out again
- [ ] **New world:** creative (B), Go: visit a sinkhole, hollow tree, crevasse, well, mine head and hillside cave. Do they fit the land around them?
- [ ] Go down a sinkhole by day and by night, look at the ray of light, walk through the caves and find another way out
- [ ] Walk into a hillside cave, take the steps down and come back up: you should be in the hill again
- [ ] How does going down feel, now that the screen no longer turns black?
- [ ] Rope bridge: put one over a valley and one over water, from west to east and from north to south. Walk over it and under it, sail under it, take it down
- [ ] Is it clear at first sight what is on the bridge and what is below?
- [ ] Hang a rope from an edge and climb it
- [ ] Creative (B), Go, "Into a hill": walk in and out. Does the hill open and close nicely? Does the mouth look built into the rock?
- [ ] With a pickaxe, dig into a hill yourself, from the front, a side and the back
- [ ] Inside: is it dark enough to want a torch, and light enough near the mouth?
- [ ] Put a door in the mouth and a bed and chest inside; save, close and load while you are in there
- [ ] Walk over the top of your own tunnel: nothing should change up there
- [ ] Let a slime follow you in
- [ ] Open an old save: go into a cave you know, look at what you built there, come up again, save and load
- [ ] Put a campfire and some loot beside a cave mouth, go down and up: they stay above
- [ ] Slopes (new world): does walking up and down feel like going up and down, on every side?
- [ ] Biomes: do the borders blend naturally, on flat land and on hills?
- [ ] Shadows under trees, bushes, cacti, stumps and ruins: do they fit every ground?
- [ ] Stairs and ladder: do they look built into the hill, from the front, the back and both sides?
- [ ] Walk behind a slope, step onto its low end from the side, and hop off a ledge right beside its top: does anything still stop you?
- [ ] Trees near edges: does any still seem to stand on two floors?
- [ ] Iron ore, doors (each wood, open and shut), bed, chests, anvil, raft: enough depth now?
- [ ] Esc, Settings: every page, a slider, typing a number, the blur behind it, a colourblind mode; close the game and look if it was remembered
- [ ] Art style in `docs/ART_GUIDE.md` and its reference picture: is this the look you want?
- [ ] Hills (new world): do the cliffs, slopes, ladders and stairs look right, and do you always see which side is higher, from every side?
- [x] Ramps on every side of a hill: is there a way up close by now?
- [x] Craft a ladder and stairs (Crafting, Build), put them on a southern edge and on a side, climb them and take them down
- [x] Creative, Go: nearest hill. Walk up the ramp and down again
- [x] Walk against an edge until you hop down, on a southern edge and on a side. Too easy or too hard to do by accident?
- [x] Can you always tell what is higher and what is lower, without reading the level?
- [x] Nearest peak: walk down to level 0 and up again (too few ramps: fixed with D-087)
- [ ] Shoot at a creature from above, and from below a cliff
- [x] The map (M): can you find the hills?

**2.4**
- [ ] Creative (B), Build: pick a wall, draw a house with Frame, fill the floor, undo and redo
- [ ] Select a house, save it as a blueprint, put it down turned and mirrored
- [ ] Put down a few ready-made blueprints: is a village quick to make?
- [ ] Space twice to fly, over water and trees, and land again; the free camera (You)
- [ ] Add three wolves that follow you, then take only the wolves away
- [ ] World: very fast days, danger 40, no creatures by themselves
- [ ] Go: forest, swamp, mine and grotto
- [ ] Tests: walk through each room, then back to where you were

**2.3** (ground blocks and water confirmed by the owner on 2026-12-28)
- [x] The new crafting window (C)
- [ ] Find tin and silver in a cave; make bronze and steel in the furnace; wear a bronze and a steel set
- [ ] Dig white clay in the mountains and blue clay in a swamp, bake bricks, build a small brick house, make a jug and fill it
- [ ] Pick cotton, weave cloth, sew a tunic, wear it in the cold or heat; get wool from a goat, silk from a spider, scales from a snake
- [ ] Find a gem in a cave, cut it, make a ring, wear it (bag or right click), and feel what it does
- [ ] The silver sword against slimes, bats and spiders
- [ ] The same at every interface size (Settings), and with the keys only
- [ ] Craft arrows with birch (8) and with another wood (5); a torch from two charred logs without coal
- [ ] Look at rocks in different lands: do they have the colour of the stone they give?
- [ ] Fell a birch and dig out its stump: pale stump, birch log
- [ ] Lay ground blocks in a cave and take them up again
- [ ] Lay dirt next to grass and wait about ten minutes: it grows over. Under a path it doesn't
- [ ] Dig stone, ice and a mountain floor: a shovel shows a red marker and a pickaxe, the pickaxe digs it
- [ ] Hold the button on a rock: the pickaxe stops when the rock is gone, and digs the ground only when you press again
- [ ] Take down a stone wall with a pickaxe and a wooden one with an axe
- [ ] Fell different trees and mine rock in different lands: do you get different kinds?
- [ ] Crafting, Build: pick the kind with Q and build two houses that look different
- [ ] Craft each path (Crafting, Paths) and draw one with the button held; lift it again; lay another kind over it
- [ ] A path under a wall, bed or chest: is it still there when you take that away?
- [ ] Open your old save: is your base complete? (After saving, older versions can't open it; the old file stays as `.old`)

**2.2**
- [ ] Helmets and fur cap on both characters, also while carrying something
- [ ] Coasts and borders between grounds: do the waves and the ragged edges look right?
- [ ] New poses: dig with the shovel, fill the waterskin at a pond, and walk around with a bed, chest or wall in your hand. Do they look right from all sides, for both characters?
- [ ] Digging: does the dug earth fit on grass, sand, snow and in the swamp, and do the holes look deep?
- [ ] Camp set: bed, chests, furnace, anvil, campfire and floor. Do they fit the walls, and do the furnace and campfire stay in their own slot now? Also a treasure chest and a cave chest
- [ ] Creatures (Creative, Spawn): do they look right from all sides, walking, attacking and dying? Also the two bosses, and shark, turtle and jellyfish from the raft
- [ ] Fights: can you see an attack coming and step back in time? Too easy or too hard now?
- [ ] Shields: wear the wood one, then the iron one. Standing, walking and blocking (hold right click) in all four directions. Same shield in the bag?
- [ ] Draw the bow in all four directions, also while walking. Eat, drink and use a salve
- [ ] Caves: stand right below and right above rocks, chests and crystals. You should never be covered from below (fixed 2026-12-28)
- [ ] Hold a pickaxe, sword, shovel, bow, rod, torch and some food, facing all four ways, and look at yourself in the bag
- [ ] New faces, the wreck's right side, bow, iron shield, and the Leaf shelter (it was called Lean-to)
- [ ] New game: pick the man or the woman. Do both look right, standing, walking, sprinting (Shift), with armour and a shield?
- [ ] Punch, chop, mine and stab in all four directions. Eat, pick a plant, fish, get hurt, die
- [ ] Tools in the hand while walking: right size and place?
- [ ] Caves: stand close behind a rock and next to ore inside solid rock. Can you still see yourself, and is the light around ore too weak or too strong?
- [ ] Shipwreck (Creative, Travel, Go to wreck), and the icons of slime crown, coconut, shovel, waterskin and water
- [ ] Creative panel: search in Items, Spawn and Build; point at a picture to see its name
- [ ] Underground: go down (Creative B, or a cave mouth). Rock, floor, ores, crystals, mine supports; dig some rock and see the edges close up. Can you tell the four ores apart by torchlight?
- [ ] Build a house: do walls and door look like one set, also with the door in a side wall and open?
- [ ] Ore boulders in the mountains, and the six hazards. Is each one clear at a glance?
- [ ] Reference scene: open `tests/scenes/look.tscn` in Godot and press F6. Is this the picture all art is judged against?
- [ ] Torch: same look in the hand, placed and as an icon, and the flame in the hand moves
- [ ] Menus: bag, chest, crafting, creative, map, pause, settings and title. Do frames, buttons, slots and bars look like one set, also with Interface on Small and Large?
- [ ] The new shovel: icon, in the hand and while digging
- [ ] Each animal drops its own meat, and every cooked meat and fish looks like its raw one
- [ ] Cooking takes the meat or fish in your hand first
- [ ] Icons (all brought to one style): in the bag, crafting list, hotbar, on the ground and in the hand

**2.1**
- [ ] View: press + and - in the game. Is Normal the right default (D-055)? In a 1440 x 810 window Far is very small; it is meant for full screen
- [x] Settings: Interface Small, Normal and Large now look different (fixed 2026-12-28); Camera lean on and off. Does the lean feel good?
- [x] Aim: chop a tree by clicking its leaves; right click a chest or ladder beside a rock with a pickaxe in hand; hold an axe and point at a rock (red outline with a pickaxe)
- [x] Aim help Off, Light and Strong (Z). Is Light the right default? Swing at slimes on the diagonals
- [x] Clipping: walk round trees, rocks and walls from every side; walk through a door without lining up exactly
- [x] Ruins: walk under an arch and between the stones, go behind a wall (Creative, map or an endless walk to find one)
- [x] Soft shadows under you, animals, slimes and furniture: strong enough, or too strong?
- [x] Stumps: fell a tree, dig the stump out with a shovel. Do the stumps fit next to the trees?
- [x] Sleep: right click a bed after dusk (Creative: Night), alone and with a slime near
- [x] Holes: dig one, climb down and back, fill it
- [ ] Doors, trees being hit, and a campfire at night with slimes around it
- [ ] At night, slimes walk in from outside the view instead of appearing in it

**2.0**
- [ ] Water creatures: fish near a shoal (dark shapes); paddle out to turtles and jellyfish, then deep water for a shark (grey fin). Let them hit the raft, hit back, and check you are safe on land and in the shallows
- [ ] Fishing: a pond, the sea, a cave lake
- [x] Fishing from the raft (fixed and confirmed 2026-12-28): stop paddling, hold the rod, right click water. Tuna need sea with at least 3 tiles of water on every side of the float

**1.9 Underground** (new world)
- [ ] Shovel: craft it, dig on grass, sand and snow, climb down and back
- [ ] Torches: hold one underground and at night, place one, craft from gel
- [ ] Anvil and gold armour
- [ ] Bats, spiders, lakes, mines and grottos; bats stay out of walls; drinking from a lake
- [ ] Map button for the two layers

**1.8 Combat**
- [ ] Shields: hold right click, take hits from the front and from behind; stamina and speed
- [ ] Bow: slime, tree and wall; pick arrows up
- [ ] Spitter: find an orange slime at night, dodge, use cover, block its shot

**1.7 Art and animation.** Its style goal moved to 2.2, so judge only whether anything is broken:
- [ ] Character with armour and held item; the four batches of animations
- [ ] Impact feedback: is the shake comfortable at 50%?
- [ ] Redrawn items: tick the ones that pass in `docs/ART_REPLACEMENTS.md`

**1.5 and 1.6**
- [ ] Chest screen: sort, search, take all, quick stack
- [ ] Map: zoom, drag, make, edit and delete a waypoint, find it again, death marker, coordinates off and on

1.4 was checked by the owner.

## Known issues
All faults found in the audit are in `docs/AUDIT.md`. Others:
- `raids_test.gd` fails in about one run in three at "through wood they hack their way" (3 of 8 runs before the seabed too). Not known yet whether raiders sometimes really get stuck at a wooden wall or the test only waits too short. Once (2027-01-01) no raider showed up in time at "one after the other" either; four reruns passed.
- `smoke_test.gd` sometimes fails 12 checks at once, beginning with "mining rock with pickaxe" (1 of 4 runs before the boats too). It passes when run again. The cause is not known yet.
- `harbour_test.gd` failed once in a full run (2027-01-02, "and on your map") and passed every rerun (4, and 3 of the version before); `cave_in_test.gd` failed once at "rubble lies there", because rubble is left to chance.
- The maps and the big places on the surface (hollow tree, ruins) keep their summer colours in every season.
- `world.gd` is far over the 300-line guideline: put new features in their own scripts.
- Saves written now can't be opened by older builds.
- Difficulty, stat and underground numbers are first guesses (`data/balance.json`).
- Hardcore saves at the start, at each dawn and on quit. Force-closing goes back to the last of these.
- Water creatures and wildlife are not saved, and water creatures have no elites (D-053).
- The exe is unsigned, so Windows shows a warning. `export_presets.cfg` names it `WildlandsV2.4.exe`.
- The CraftPix art in this public repository is a known licence risk (D-031, D-061).

## Open questions (not urgent)
- Is half the materials the right price for waking at a bed (D-029)?
- Which licence should the repository have? Without one, others have no permission to reuse the code, but the page doesn't say so clearly.
- Is co-op wanted enough to do the work (3.7)?

## Session log
| Date | What |
|---|---|
| 2026-12-28 | 2.2 wave 1: reference scene, shared palette, `tools/check_art.py`, icons by name (`icons.gd`) |
| 2026-12-28 | 2.1 Odd mechanics: stumps, sleep (`sleeping.gd`), filling holes, campfire damage, door and tree shake, flaky test. Owner confirmed Clipping |
| 2026-12-28 | 2.1 Clipping: `bodies.gd`, `contact_shadow.gd`, `data/places.json`, ruins in parts. Owner confirmed Aim and Interface size |
| 2026-12-28 | 2.1 Aim: `aim.gd`, `aim_marker.gd`, aim help, 8-way swings. Fixed the Interface size setting (`view_zoom.gd`) |
| 2026-12-28 | 2.1 Camera: wider view, zoom steps, interface size, camera lean, spawning outside the view (`view_zoom.gd`) |
| 2026-12-28 | Owner check of 2.0: fixed fishing from the raft (`hand_controls.gd`, `catches.gd`), with tests |
| 2026-12-27 | Plan, scope, specs, art direction and decisions D-054 to D-066 rewritten; audit and world level design added. Docs only |
| 2026-12-27 | 2.0: fish kinds, iron rod, water creatures |
| 2026-12-27 | 1.8 and 1.9 finished: shields, bow, spitter, shovel, torches, anvil, cave life, maps per layer |
| 2026-12-26 | 1.5 chest screen, 1.6 map and waypoints, 1.7 raft, character, animations, impact feedback, redrawn items |
| 2026-12-25 | Owner playtest of M11 to 1.3, `v1.3.0`, 1.4 controls and combat, first loot drops |
