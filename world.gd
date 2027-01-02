extends Node2D

signal tile_changed(cell: Vector2i, old_type: int, new_type: int)

const TITLE_SCENE := "res://title.tscn"
const TILE := 16
const MAP_W := 192
const MAP_H := 192
const OCEAN_COLOR := Color("215590")
const CAMPFIRE_SAFE_RADIUS := 64.0   # px (4 tiles): no enemy damage, slimes keep out
const PLAYER_LIGHT_RADIUS := 44.0
const THORN_REACH := 40.0        # px: a shot from further off pricks nobody
const DIRS4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Tile ids used by code. Properties (walkable, art, ...) are in data/tiles.json.
## Append new ones at the END so existing ids never change.
enum T { WATER, SAND, GRASS, FOREST, ROCK, BUSH, BUSH_PICKED, STONE_FLOOR, CAMPFIRE, SNOW, SNOW_FOREST, DESERT, CACTUS, FOREST_FLOOR, SWAMP, MOUNTAIN, PALM, SWAMP_TREE, HERB, MUSHROOM, ORE, PEAK, BRAMBLE, THIN_ICE, QUICKSAND, BOG, VENT, URCHIN, LEANTO, WALL, DOOR, FLOOR, BED, STORAGE, CAVE_WALL, CAVE_FLOOR, COPPER_ORE, COAL, IRON_ORE, GOLD_ORE, CAVE_EXIT, FURNACE, TORCH, DIG_1, DIG_2, DIG_3, DUG_HOLE, ANVIL, CAVE_CHEST, CAVE_CHEST_OPEN, SUPPORT, CRYSTAL, STUMP, SNOW_STUMP, PALM_STUMP, SWAMP_STUMP, CACTUS_STUMP, DIRT, CLAY, MUD, GRAVEL, ICE, STEPPING_STONES, BOARDWALK, COBBLES, BRICKS, BIRCH_WALL, BIRCH_DOOR, BIRCH_FLOOR, PINE_WALL, PINE_DOOR, PINE_FLOOR, PALM_WALL, PALM_DOOR, PALM_FLOOR, MANGROVE_WALL, MANGROVE_DOOR, MANGROVE_FLOOR, CHARRED_WALL, CHARRED_DOOR, CHARRED_FLOOR, GRANITE_WALL, LIMESTONE_WALL, SANDSTONE_WALL, SLATE_WALL, BASALT_WALL, MARBLE_WALL, TIN_ORE, SILVER_ORE, QUARTZ_VEIN, AMBER_VEIN, RUBY_VEIN, SAPPHIRE_VEIN, EMERALD_VEIN, COTTON, WHITE_CLAY, BLUE_CLAY, BRICK_WALL, WHITE_BRICK_WALL, BLUE_BRICK_WALL, WHITE_BRICKS, BLUE_BRICKS, LADDER, STAIRS, BRIDGE, BRIDGE_NS, HANGING_ROPE, CAVE_STAIRS }


@export var world_seed: int = 0

var ground := TileMapLayer.new()  # the water under everything
var shore := TileMapLayer.new()   # foam and shallows along the coast
var player := Player.new()
var inventory: Inventory  # owned by GameState
var stats: SurvivalStats  # owned by GameState
var drops: Drops

var data := WorldData.new()  # what is on every tile
var _grid: Dictionary:       # Vector2i -> T, the topmost thing on each loaded tile
	get:
		return data.tiles
var _base: Dictionary:       # the map as generated, to work out which tiles changed
	get:
		return data.base
var _depth := {}    # water Vector2i -> distance to land (1 = touching land)
var map: WorldMap   # loads the endless map by chunk; null on the old fixed islands
var _chunks: ChunkRenderer
var _gathering: Gathering
var _actions: PlayerActions
var _saver: RunSaver
var regrow_timers := {}   # Vector2i -> seconds until a picked bush regrows
var marker: AimMarker
var hud: Hud
var craft_menu: CraftMenu
var pause_menu: PauseMenu
var audio: GameAudio
var animals: AnimalSpawner
var water_life: WaterLife
var people: People
var small_life: SmallLife
var wayfarers: Wayfarers
var favors: Favors
var talk_menu: TalkMenu
var journal: JournalMenu
var discoveries: Discoveries
var collection: Collection
var collection_menu: CollectionMenu
var fishing: Fishing
var clock: DayNight
var spawner: EnemySpawner
var weather: Weather
var seasons := Seasons.new(self)
var events := WorldEvents.new(self)   # falling stars, herds and so on (3.4)
var bosses: BossManager
var lights: CampfireLights
var landmarks: Landmarks
var inside: Interior        # tunnels in the hills
var bridges: Bridges
var carts: Carts
var boats: Boats
var beacons: Beacons
var isles: Isles
var currents: Currents
var boat_menu: BoatMenu
var companions: Companions        # animals that come along (3.4)
var companion_menu: CompanionMenu
var portal_menu: PortalMenu
var forge: Forge                  # upgrades and enchantments (3.3)
var forge_menu: ForgeMenu
var lifts: Lifts
var portals: Portals
var hazards: Hazards
var cave_ins: CaveIns
var minimap: Minimap
var regions: CaveRegions      # what the caves look like; null on old islands
var deep_regions: CaveRegions
var core_regions: CaveRegions
var dungeon_regions: CaveRegions
var dungeons: Dungeons
var survival: Survival
var stats_screen: StatsScreen
var building: Building
var roofs: Roofs
var furniture: Furniture
var hangings: Hangings
var farm: Farm
var keeping: Keeping
var diving: Diving        # under water
var seabed: Seabed        # what lies on the bottom of clear water
var kitchen: Kitchen
var field_things: FieldThings
var machines: Machines    # conveyors, hoppers and what runs on power
var power: Power          # wheels, mills, wires and lamps
var settlement: Settlement
var settlement_menu: SettlementMenu
var settlers: Settlers
var siege: Siege
var defence: Defence
var raids: Raids
var works: Works
var trade: Trade
var rooms: Rooms         # what your rooms are
var storeys: Storeys     # upper floors
var caves: Caves
var storage_menu: StorageMenu
var flow: RunFlow
var creative: Creative
var _together := false     # see change_together()
var _changed := {}
var _coast := {}
var controls: HandControls
var view_zoom: ViewZoom
var shield: Shield
var archery: Archery
var weapons: Weapons
var digging: Digging
var blocks := GroundBlocks.new(self)
var sleeping: Sleeping
var effects: HandEffects
var bodies := Bodies.new(self)
var ledges := Ledges.new(self)
var heights: Heights     # hills and cliffs; all flat in older worlds
var impacts: Impacts
var bag: BagMenu
var creative_menu: CreativeMenu
var _dead := false
var sailing := false  # leaving for the next island
var level := 0:       # the level you and all that moves is on (levels.gd)
	set(value):
		if value != level:
			var was := level
			level = value
			_on_level_changed(was)


## The regions of the level a cell is on, or null where there are none.
func regions_of(cell: Vector2i) -> CaveRegions:
	match Levels.of(cell):
		Levels.CAVES: return regions
		Levels.DEEPS: return deep_regions
		Levels.CORE: return core_regions
		Levels.DUNGEONS: return dungeon_regions
	return null


func _ready() -> void:
	RenderingServer.set_default_clear_color(OCEAN_COLOR)
	y_sort_enabled = true  # sprites and the player sort by their y position
	var restoring: bool = GameState.pending_load
	if restoring:
		GameState.pending_load = false
		world_seed = GameState.world_seed
	else:
		GameState.new_run()
		if world_seed == 0:
			world_seed = GameState.setup_seed if GameState.setup_seed != 0 else randi()
		GameState.setup_seed = 0  # a restart gets a new island
		GameState.hardcore = GameState.setup_hardcore
		GameState.creative = GameState.setup_creative and not GameState.hardcore
		GameState.look = CharacterArt.repaired(GameState.setup_look)
		GameState.world_seed = world_seed
	inventory = GameState.inventory
	stats = GameState.stats
	regrow_timers = GameState.regrow
	data.places = GameState.places
	_gathering = Gathering.new(self)
	_actions = PlayerActions.new(self)
	_saver = RunSaver.new(self)
	building = Building.new(self)
	furniture = Furniture.new(self)
	hangings = Hangings.new(self)
	farm = Farm.new(self)
	keeping = Keeping.new(self)
	add_child(keeping)
	kitchen = Kitchen.new(self)
	field_things = FieldThings.new(self)
	add_child(field_things)
	power = Power.new(self)
	machines = Machines.new(self)
	settlers = Settlers.new(self)
	settlement = Settlement.new(self)
	add_child(settlement)
	siege = Siege.new(self)
	defence = Defence.new(self)
	add_child(defence)
	raids = Raids.new(self)
	works = Works.new(self)
	add_child(works)
	trade = Trade.new(self)
	add_child(trade)
	roofs = Roofs.new(self)
	add_child(roofs)
	storeys = Storeys.new(self)
	add_child(storeys)
	flow = RunFlow.new(self)
	caves = Caves.new(self)
	ground.tile_set = TileArt.water_tileset()
	ground.z_index = -2
	shore.tile_set = TileArt.foam_tileset()
	shore.position = ChunkRenderer.CORNER_OFFSET
	add_child(ground)
	landmarks = Landmarks.new(self)
	CaveGenerator.rules = GameState.world_gen
	if GameState.world_gen >= 4:
		map = WorldMap.new(self)
		heights = map.generator.heights
		regions = CaveRegions.new(self)
		deep_regions = CaveRegions.new(self, Levels.DEEPS)
		core_regions = CaveRegions.new(self, Levels.CORE)
		dungeon_regions = CaveRegions.new(self, Levels.DUNGEONS)
		map.spawn = map.find_spawn()
	else:
		heights = Heights.new(null, world_seed, GameState.world_gen)
		data.tiles = WorldGenerator.generate(world_seed, MAP_W, MAP_H, GameState.world_gen)
		if GameState.world_gen >= 3:
			landmarks.plan(_grid, world_seed, world_to_cell(_find_spawn()))
		data.base = _grid.duplicate()
		if restoring:
			WorldData.apply_changes(_grid, GameState.places)
		_depth = WorldGenerator.water_depths(_grid)
	for cell: Vector2i in GameState.places:
		if Levels.of(cell) == 0:
			_note_climb(cell, WorldData.top(GameState.places[cell]))
		else:
			_note_deck(cell, WorldData.top(GameState.places[cell]))
	inside = Interior.new(self)
	boats = Boats.new(self)
	marker = AimMarker.new(self)
	add_child(marker)
	landmarks.draw()
	player.position = _find_spawn()
	if restoring:
		player.facing = GameState.facing
		# zero means "no saved spot" (just sailed, or a bed with nowhere to stand)
		player.set_boating(map != null and GameState.boating)
		level = GameState.player_level if map != null else 0
		if GameState.player_position != Vector2.ZERO and (GameState.creative or can_stand(GameState.player_position, false)):
			player.position = GameState.player_position
		else:
			level = 0
	add_child(player)
	player.set_boat(boats.mine() if player.boating else {})
	ViewZoom.watch(get_tree().root)  # before anything is drawn or spawned
	seabed = Seabed.new(self)
	beacons = Beacons.new(self)
	isles = Isles.new(self)
	add_child(isles)
	currents = Currents.new(self)
	seabed.add_child(currents)
	add_child(beacons)
	_chunks = ChunkRenderer.new(self)
	inside.start()
	storeys.start()
	power.start()
	machines.start()
	landmarks.rivers.start()
	bridges = Bridges.new(self)
	carts = Carts.new(self)
	companions = Companions.new(self)
	add_child(companions)
	lifts = Lifts.new(self)
	portals = Portals.new(self)
	add_child(portals)
	refresh_view()
	player.interacted.connect(_gathering.interact)
	player.ate.connect(_actions.eat)
	player.placed.connect(_actions.place)
	player.cycled_piece.connect(building.cycle)
	player.healed.connect(_actions.heal)
	rooms = Rooms.new(self)
	survival = Survival.new(self)
	player.drank.connect(survival.drink)
	player.walked.connect(func(tiles: float) -> void: GameState.count("distance", tiles))
	player.changed_clothes.connect(survival.change_clothes)
	stats.died.connect(_on_died)
	hud = Hud.new()
	add_child(hud)
	hud.setup(inventory, stats)
	# added before the craft menu, so Esc closes that menu first
	ScreenFilter.watch(get_tree().root)
	ScreenFilter.apply_settings()
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.save_requested.connect(_on_save_requested)
	pause_menu.quit_requested.connect(_on_quit_requested)
	craft_menu = CraftMenu.new()
	add_child(craft_menu)
	craft_menu.near_fire = survival.can_cook
	craft_menu.near_furnace = survival.near_furnace
	craft_menu.near_anvil = survival.near_anvil
	craft_menu.near_pot = survival.near_pot
	craft_menu.near_oven = survival.near_oven
	craft_menu.near_core_forge = survival.near_core_forge
	craft_menu.setup(inventory)
	var pinned := PinnedRecipe.new(inventory)
	pinned.ready_now.connect(func(named: String) -> void: hud.toast("You have everything for: %s. %s opens crafting" % [named, Keybinds.name_of("craft")], 3.0))
	hud.add_below_map(pinned)
	craft_menu.toggled.connect(_on_craft_menu_toggled)
	craft_menu.craft_requested.connect(_actions.craft)
	# after the other menus, so it hears Esc and C first
	storage_menu = StorageMenu.new(self)
	add_child(storage_menu)
	storage_menu.toggled.connect(_on_storage_toggled)
	lights = CampfireLights.new(self)
	# a small glow so the night is dark but playable
	lights.player_light = lights.make_light(PLAYER_LIGHT_RADIUS, 0.0, Color(1.0, 0.92, 0.8))
	player.add_child(lights.player_light)
	clock = DayNight.new()
	add_child(clock)
	if restoring:
		clock.set_clock(GameState.day, GameState.time)
	clock.night_started.connect(_on_night_started)
	clock.dawn_started.connect(_on_dawn_started)
	drops = Drops.new(self)
	add_child(drops)
	player.dropped.connect(func(whole_stack: bool) -> void:
		drops.throw(inventory.selected, Inventory.STACK if whole_stack else 1))
	if restoring:
		drops.restore(GameState.drops)
	spawner = EnemySpawner.new()
	add_child(spawner)
	spawner.setup(self)
	spawner.enemy_touched_player.connect(_on_enemy_touched)
	spawner.enemy_slain.connect(_gathering.on_slime_slain)
	spawner.active = clock.is_night()
	bosses = BossManager.new(self)
	add_child(bosses)
	effects = HandEffects.new(self)
	add_child(effects)
	impacts = Impacts.new(self)
	add_child(impacts)
	shield = Shield.new(self)
	add_child(shield)
	digging = Digging.new(self)
	sleeping = Sleeping.new(self)
	archery = Archery.new(self)
	add_child(archery)
	weapons = Weapons.new(self)
	add_child(weapons)
	controls = HandControls.new(self)
	add_child(controls)
	hud.add_above_hotbar(HammerBar.new(self))
	player.attacked.connect(controls.key_attack)
	audio = GameAudio.new()
	add_child(audio)
	audio.play_music("night" if clock.is_night() else "day")
	weather = Weather.new(self)
	add_child(weather)
	add_child(events)
	tile_changed.connect(lights.on_tile_changed)
	animals = AnimalSpawner.new()
	add_child(animals)
	animals.setup(self)
	animals.animal_killed.connect(_gathering.on_animal_killed)
	animals.animal_touched_player.connect(_on_enemy_touched)
	water_life = WaterLife.new()
	add_child(water_life)
	water_life.setup(self)
	water_life.killed.connect(_gathering.on_animal_killed)
	water_life.touched_player.connect(_on_enemy_touched)
	water_life.poisoned.connect(_on_poisoned)
	favors = Favors.new(self)
	add_child(favors)
	talk_menu = TalkMenu.new(self)
	add_child(talk_menu)
	talk_menu.toggled.connect(_on_storage_toggled)
	settlement_menu = SettlementMenu.new(self)
	add_child(settlement_menu)
	settlement_menu.toggled.connect(_on_storage_toggled)
	boat_menu = BoatMenu.new(self)
	add_child(boat_menu)
	boat_menu.toggled.connect(_on_storage_toggled)
	companion_menu = CompanionMenu.new(self)
	add_child(companion_menu)
	companion_menu.toggled.connect(_on_storage_toggled)
	portal_menu = PortalMenu.new(self)
	add_child(portal_menu)
	portal_menu.toggled.connect(_on_storage_toggled)
	forge = Forge.new(self)
	add_child(forge)
	forge_menu = ForgeMenu.new(self)
	add_child(forge_menu)
	forge_menu.toggled.connect(_on_storage_toggled)
	people = People.new(self)
	add_child(people)
	small_life = SmallLife.new(self)
	add_child(small_life)
	wayfarers = Wayfarers.new(self)
	add_child(wayfarers)
	hazards = Hazards.new(self)
	add_child(hazards)
	cave_ins = CaveIns.new(self)
	add_child(cave_ins)
	dungeons = Dungeons.new(self)
	add_child(dungeons)
	hud.add_below_map(DungeonKeys.new(self))
	minimap = Minimap.new(self)
	add_child(minimap)
	minimap.toggled_editing.connect(_on_storage_toggled)
	discoveries = Discoveries.new(self)
	journal = JournalMenu.new(self)
	add_child(journal)
	journal.toggled.connect(_on_storage_toggled)
	collection = Collection.new(self)
	collection_menu = CollectionMenu.new(self)
	add_child(collection_menu)
	collection_menu.toggled.connect(_on_storage_toggled)
	fishing = Fishing.new(self)
	add_child(fishing)
	player.hooked.connect(fishing.press)
	fishing.finished.connect(_gathering.on_fishing_finished)
	add_child(AmbientParticles.new(self))
	add_child(survival)
	stats_screen = StatsScreen.new(self)
	add_child(stats_screen)
	animals.animal_poisoned.connect(_on_poisoned)
	bag = BagMenu.new(self)
	add_child(bag)
	bag.toggled.connect(_on_storage_toggled)
	creative = Creative.new(self)
	add_child(creative)
	# added last, so its panel hears B and Esc first
	creative_menu = CreativeMenu.new(self)
	add_child(creative_menu)
	creative_menu.toggled.connect(_on_storage_toggled)
	pause_menu.creative_requested.connect(_on_creative_requested)
	pause_menu.show_creative(GameState.creative, not GameState.hardcore)
	if not restoring:
		GameState.count("runs")
	landmarks.homes.light_all()
	if restoring:
		_saver.restore_campfires_and_slimes()
		carts.restore()
		companions.restore()
		works.restore()
	diving = Diving.new(self)
	add_child(diving)
	player.dived.connect(func() -> void:
		if not companions.ride_key():
			diving.toggle())
	if GameState.arrived:
		GameState.arrived = false
		hud.toast("Island %d. Your old base stayed behind" % GameState.island, 4.0)
	elif not restoring:
		hud.toast("Survive. A raft %s" % ("takes you across water" if map != null else "reaches new islands"), 4.0)
	view_zoom = ViewZoom.new(self)
	add_child(view_zoom)
	flow.autosave()
	# gentle "lapping waves" pulse on the shoreline foam
	var tw := create_tween().set_loops()
	tw.tween_property(shore, "modulate:a", 0.6, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shore, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if is_over():
		return
	GameState.play_seconds += delta
	GameState.count("seconds", delta)
	if not GameState.creative:
		Totals.best("best_day", clock.day)
	RenderingServer.set_default_clear_color(OCEAN_COLOR * clock.color)  # the sea darkens too
	hud.set_time(clock.day, clock.clock_text(), clock.is_night(), GameState.island)
	if Building.PIECES.has(inventory.held()):
		GameState.build_choice = inventory.held()
	if level > 0 and not Levels.is_inside(heights.real(world_to_cell(player.position))):
		level = 0  # you flew or were moved out of the hill
	refresh_view()
	caves.update()
	inside.update(delta)
	bridges.update()
	carts.update(delta)
	diving.update(delta)
	boats.update(delta)
	if map != null:
		map.update(open_air(player.position + creative.away))
	_chunks.fade_around(player.position, _points_of_interest())
	_chunks.animate(delta)
	var climb: String = TileDefs.get_def(get_tile(heights.climb_at(world_to_cell(player.position)))).get("climb", "stairs")
	player.climb_scale = 1.0 if climb == "stairs" else Balance.num("climb", climb + "_speed")
	if _chunks.cliffs != null:
		_chunks.cliffs.look_from(bodies.player_height(), delta)
	_chunks.lower_walls(world_to_cell(player.position), building.changes)
	_chunks.open_doors(player.position, people.all())
	storeys.update(delta)
	roofs.update(delta)
	hangings.update()
	rooms.update()
	landmarks.fade_around(player.position)
	landmarks.old.update(delta)
	landmarks.places.update(delta)
	discoveries.update(delta)
	collection.update(delta)
	settlement.update(delta)
	settlers.update()
	raids.update(delta)
	seasons.update(delta)
	lights.update(delta, clock.color)
	_gathering.update_regrow(delta * creative.growth)
	field_things.advance(delta * creative.growth)
	power.advance(delta)
	machines.advance(delta)
	farm.advance(delta * creative.growth)
	keeping.advance(delta * creative.growth)
	seabed.advance(delta * creative.growth)
	kitchen.advance(delta * creative.growth)
	settlers.advance(delta * creative.growth)
	trade.advance(delta * creative.growth)
	boats.advance(delta * creative.growth)
	blocks.update()
	blocks.creep(delta * creative.growth)
	if fishing.active and ((not controls.mouse_aim and target_cell() != fishing.cell) or player.position.distance_to(fishing.position) > 2.0):
		fishing.cancel()
		hud.toast("Stopped fishing")


func _unhandled_input(event: InputEvent) -> void:
	if is_over() and event.is_action_pressed("restart"):
		if _dead:
			flow.restart()
	elif is_over() and event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file(TITLE_SCENE)


# --- Tile queries and changes -------------------------------------------------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return cell_on(world_pos, level)


## Are you inside a hill? On a bridge you have a level of your own too.
func in_hill() -> bool:
	return level > 0 and not heights.decks.has(cell_on(player.position, level))


## The cell at this point of the screen on some level.
func cell_on(world_pos: Vector2, on_level: int) -> Vector2i:
	return Levels.on(ground.local_to_map(ground.to_local(world_pos)), on_level)


## The same with the surface for the inside of a hill: what lies under the open sky here.
func open_air(world_pos: Vector2) -> Vector2i:
	return cell_on(world_pos, mini(level, 0))


## The place that you would step on here: the ground on your height, also in a tunnel that
## opens beside you.
func cell_here(world_pos: Vector2) -> Vector2i:
	return bodies.cell_for(open_air(world_pos), level, bodies.floor_of(level, player.position))


## The place that a creature is on.
func cell_of(one: Creature) -> Vector2i:
	return heights.real(cell_on(one.position, one.level))


## Is something at this spot on another floor than you, with rock in between? `on_level`: its own.
func apart(on_level: int, at: Vector2) -> bool:
	if on_level == level:
		return false
	return level < 0 or on_level < 0 or bodies.floor_of(on_level, at) != bodies.floor_of(level, player.position)


## Can you see what is on this cell? Not on another level, nor what the open hill took away.
func sees(cell: Vector2i) -> bool:
	if level < 0 or Levels.is_cave(cell):
		return Levels.of(cell) == level
	if storeys.has(cell):
		return storeys.shows(cell)
	return inside.shows(cell) if Levels.is_inside(cell) else not inside.hides(cell) and not storeys.hides(cell)


## The middle of a cell. It is the same on every level.
func cell_to_world(cell: Vector2i) -> Vector2:
	return ground.map_to_local(Levels.flat(cell))


## What is on another level goes out of sight.
func show_things() -> void:
	landmarks.show_level(mini(level, 0))
	works.show_level(mini(level, 0))
	if lights != null:
		lights.show_level()
	if drops != null:
		drops.show_level()


## Everything with a position belongs to one level. Creatures and shots don't follow you
## underground; into a hill and out of it they can just walk.
func _on_level_changed(was: int) -> void:
	show_things()
	if was >= 0 and level >= 0:
		return
	if spawner == null or water_life == null or bosses == null:
		return  # still starting up
	fishing.cancel()
	for one: Node2D in creatures() + water_life.all() + get_children().filter(func(n: Node) -> bool: return n is Projectile):
		one.hide()
		one.queue_free()
	bosses.dismiss()


## The cell that the player's hands act on.
func target_cell() -> Vector2i:
	if controls != null:
		return controls.target_cell()
	return world_to_cell(player.global_position) + player.facing


## The ground a cell stands on: under anything you built, otherwise the tile itself.
func ground_type(cell: Vector2i) -> int:
	cell = heights.real(cell)
	var top := get_tile(cell)  # loads the map there
	var type := data.ground(cell) if data.places.has(cell) or Levels.is_cave(cell) else top
	return original_tile(cell) if TileDefs.get_def(type).has("dig") else type  # dug earth keeps its ground


## The climate of a cell. Ground you laid yourself doesn't change it, so a patch of desert
## sand is no stove in the snow.
func biome_at(cell: Vector2i) -> String:
	if heights.decks.has(heights.real(cell)):
		cell = Levels.flat(cell)   # on a bridge it is as below
	var type := original_tile(cell) if GameState.laid.has(cell) or Levels.of(cell) != 0 else ground_type(cell)
	return TileDefs.get_def(type).get("biome", "")


## The floor or path laid here, showing or under a piece of furniture, or -1.
func cover_at(cell: Vector2i) -> int:
	return data.cover(heights.real(cell))


## Grows with days survived and islands reached, and is higher in the Deeps and the Core.
func difficulty_level() -> int:
	if creative != null and creative.danger >= 0:
		return creative.danger
	if level == Levels.DUNGEONS:
		return Difficulty.level(clock.day, GameState.island) + dungeons.harder()
	return Difficulty.level(clock.day, GameState.island) + (int(Balance.num("deeps", "harder" if level == Levels.DEEPS else "core")) if level <= Levels.DEEPS else 0)


## The tile that was generated here, before any changes.
func original_tile(cell: Vector2i) -> int:
	cell = heights.real(cell)
	if map != null:
		map.ensure(cell)
	return int(_base.get(cell, T.WATER))


## Draws the chunks around the player.
func refresh_view() -> void:
	_chunks.update_around(open_air(player.position + (creative.away if creative != null else Vector2.ZERO)))


## Distance from a water cell to land (1 to 3), or 99 for open sea.
func water_depth(cell: Vector2i) -> int:
	if map != null and not _depth.has(cell):
		_depth[cell] = _measure_depth(cell)
	return int(_depth.get(cell, 99))


## Water, also where a dock or a water wheel stands over it.
func is_wet(cell: Vector2i) -> bool:
	return get_tile(cell) == T.WATER or TileDefs.get_def(get_tile(cell)).has("afloat") or Docks.is_dock(self, cell)


## For chunk_renderer.gd, which must not depend on docks.gd.
func dock_picture(cell: Vector2i) -> Vector2i:
	return Docks.picture(self, cell)


func _measure_depth(cell: Vector2i) -> int:
	if not is_wet(cell):
		return 99
	for reach in range(1, 4):
		for x in range(-reach, reach + 1):
			var y := reach - absi(x)
			if not is_wet(cell + Vector2i(x, y)) or not is_wet(cell + Vector2i(x, -y)):
				return reach
	return 99


## False only past the edge of an old fixed island; the endless map has no edge.
func in_bounds(cell: Vector2i) -> bool:
	return map != null or _grid.has(cell)


## Tile type at a cell. Cells outside a fixed island count as WATER.
func get_tile(cell: Vector2i) -> int:
	if Levels.is_inside(cell):
		cell = heights.real(cell)
	if map != null and not _grid.has(cell):
		map.ensure(cell)
	return int(_grid.get(cell, T.WATER))


## A bridge only exists above the ground. False if this is no place for one. What is built in
## the air is an upper floor.
func _note_deck(cell: Vector2i, type: int) -> bool:
	if storeys.is_place_for(cell, type):
		heights.decks[cell] = type
		return true
	if not Bridges.is_deck(type):
		return true
	if Levels.is_inside(cell):
		heights.decks[cell] = type
	return Levels.is_inside(cell)


## Changes a tile (data and visuals) and announces it. Ignores cells outside the map.
func set_tile(cell: Vector2i, type: int) -> void:
	if not _note_deck(cell, type):
		return
	cell = heights.real(cell)
	if map != null:
		map.ensure(cell)
	if not _grid.has(cell):
		return
	var old := get_tile(cell)
	data.put(cell, type)
	_show_change(cell, old)


## Changes all that is on a cell at once: [ground, cover, object], where NOTHING leaves the
## ground as it is.
func set_place(cell: Vector2i, place: Array) -> void:
	if not _note_deck(cell, WorldData.top(place)):
		return
	cell = heights.real(cell)
	if map != null:
		map.ensure(cell)
	if not _grid.has(cell):
		return
	var old := get_tile(cell)
	for type: int in place:
		if type != WorldData.NOTHING:
			data.put(cell, type)
	_show_change(cell, old)


## Draws a cell again after something about it changed that is not its tile.
func redraw(cell: Vector2i) -> void:
	if storeys.has(cell):
		storeys.changed(cell)
	elif Levels.is_inside(cell):
		inside.changed(cell)
	else:
		_chunks.refresh(cell)


## Many changes in one go: they are drawn together at the end, which is much faster.
func change_together(changes: Callable) -> void:
	if _together:  # already inside one
		changes.call()
		return
	_together = true
	changes.call()
	_together = false
	_chunks.refresh_many(_changed, _coast)
	if not _coast.is_empty():
		seabed.changed(_coast.keys())
	_changed = {}
	_coast = {}


func _show_change(cell: Vector2i, old: int) -> void:
	var type := get_tile(cell)
	if storeys.has(cell):
		if not storeys.is_place_for(cell, type):
			if data.places.has(cell):   # only air is left
				data.put(cell, original_tile(cell))
			heights.decks.erase(cell)
		storeys.changed(cell)
		tile_changed.emit(cell, old, type)
		return
	if heights.decks.has(cell):
		if not Bridges.is_deck(type):
			heights.decks.erase(cell)
		bridges.changed()
		minimap.repaint(Levels.flat(cell))
		tile_changed.emit(cell, old, type)
		return
	if Levels.is_inside(cell):
		inside.changed(cell)
		tile_changed.emit(cell, old, type)
		return
	_note_climb(cell, type)
	if map != null and (old == T.WATER) != (type == T.WATER):  # how deep the water around it is
		landmarks.rivers.changed(cell)
		for x in range(-3, 4):
			for y in range(-3, 4):
				_depth.erase(cell + Vector2i(x, y))
		if _together:
			_coast[cell] = true
		else:
			_chunks.refresh_corners(cell, 3)
			seabed.changed([cell])
	if _together:
		_changed[cell] = true
	else:
		_chunks.refresh(cell)
	tile_changed.emit(cell, old, type)


## Ladders and stairs join two levels.
func _note_climb(cell: Vector2i, type: int) -> void:
	var climb: String = TileDefs.get_def(type).get("climb", "")
	if climb == "":
		heights.drop_climb(cell)
	else:
		heights.set_climb(cell, climb == "stairs")  # creatures can't use the others
	if _chunks != null and _chunks.cliffs != null:
		_chunks.cliffs.redraw(cell)


## Only open ground can be walked on. Water, trees, cacti, rocks, bushes and landmarks block.
func is_walkable(world_pos: Vector2) -> bool:
	return _is_open(world_to_cell(world_pos), world_pos)


## The same for the middle of a cell on any level.
func is_open(cell: Vector2i) -> bool:
	return _is_open(cell, cell_to_world(cell))


func _is_open(cell: Vector2i, at: Vector2) -> bool:
	cell = heights.real(cell)
	return TileDefs.is_walkable(get_tile(cell)) and not landmarks.blocks(cell) and not landmarks.is_solid_at(cell, at) \
		and not heights.is_cliff(cell)


## Where the player may go. The body's width counts (bodies.gd).
func can_move_to(world_pos: Vector2) -> bool:
	return bodies.player_can_go(world_pos)


## The right kind of tile for the player: water on the raft, open ground on foot.
func can_stand(world_pos: Vector2, minds_rocks: bool = true) -> bool:
	var cell := world_to_cell(world_pos)
	if player.diving:
		return diving.can_swim(cell) or diving.can_land(cell)
	if player.boating:
		return get_tile(cell) == T.WATER and not heights.is_cliff(cell) and not (minds_rocks and seabed.blocks(world_pos))
	return TileDefs.is_walkable(get_tile(cell)) and not heights.is_cliff(cell)


## Slimes and animals can't use doors.
func is_open_to_creatures(world_pos: Vector2) -> bool:
	return is_walkable(world_pos) and heights.creatures_fit(world_to_cell(world_pos)) and not TileDefs.is_door(get_tile(world_to_cell(world_pos))) \
		and not TileDefs.get_def(get_tile(world_to_cell(world_pos))).has("deadly")


## Open ground outdoors, away from campfires.
func can_spawn_at(cell: Vector2i) -> bool:
	return is_open(cell) and heights.creatures_fit(cell) and not TileDefs.is_door(get_tile(cell)) and not TileDefs.get_def(get_tile(cell)).has("deadly") \
		and not in_safe_zone(cell_to_world(cell)) and not works.is_lit(cell) and not building.is_enclosed(cell)


## Contents of a loot chest.
func give_loot(loot: Array, at: Vector2) -> void:
	_gathering.give(loot, at)


## Things near the player that trees should not hide.
func _points_of_interest() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for cell: Vector2i in lights.cells.keys().filter(sees):
		points.append(cell_to_world(cell))
	for enemy in spawner.enemies():
		points.append(enemy.position)
	if level >= 0:
		points.append_array(landmarks.chest_points())
	for cell: Vector2i in _chunks.objects:
		if get_tile(cell) == T.LEANTO:
			points.append(cell_to_world(cell))
	for child in get_children():
		if child is Animal or child is Boss or child is Person:
			points.append((child as Node2D).position)
	return points.filter(func(p: Vector2) -> bool: return p.distance_to(player.position) < ViewZoom.half_view().length())


# --- Interaction and survival -------------------------------------------------

## True if a point is within a campfire's safe radius.
func in_safe_zone(pos: Vector2) -> bool:
	return lights.covers(pos)


func _on_craft_menu_toggled(open: bool) -> void:
	hud.quiet = open
	player.locked = open


func _on_storage_toggled(open: bool) -> void:
	player.locked = open
	craft_menu.enabled = not open and not is_over()


func _on_creative_requested() -> void:
	creative.set_enabled(not creative.enabled())
	pause_menu.show_creative(creative.enabled(), not GameState.hardcore)
	pause_menu.show_status("Press %s for creative tools" % Keybinds.name_of("creative") if creative.enabled() else "Creative mode off")


func _on_save_requested() -> void:
	Totals.save()
	pause_menu.show_status("Game saved" if _saver.save() else "Could not save!")


func _on_quit_requested() -> void:
	flow.autosave()
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_night_started() -> void:
	spawner.active = true
	audio.play_music("night")
	hud.toast("Night falls. Stay by a campfire!")
	raids.at_night()


func _on_dawn_started() -> void:
	spawner.active = false
	if not caves.under:
		spawner.despawn_all()
		audio.play_music("day")
	siege.at_dawn()
	raids.at_dawn()
	events.at_dawn()
	var bad := kitchen.spoil() if GameSettings.food_spoils else 0
	var level := difficulty_level()
	if level == Siege.from_level() and siege.is_on():
		hud.toast("Day %d begins. From now on slimes gnaw through wood. Stone holds" % clock.day, 4.0)
		flow.autosave()
		return
	var worse := Difficulty.max_slimes(level) > Difficulty.max_slimes(maxi(0, level - 1)) \
		and level % 4 == 0 or Difficulty.slime_hp(level) > Difficulty.slime_hp(maxi(0, level - 1))
	if seasons.news() != "" and bad == 0:
		hud.toast(seasons.news(), 5.0)
		flow.autosave()
		return
	hud.toast("Day %d begins%s%s" % [clock.day, ". The nights grow worse" if worse else "", ". %d food went bad" % bad if bad > 0 else ""],
		2.0 if worse or bad > 0 else 0.9)
	flow.autosave()


func _exit_tree() -> void:
	Totals.save()


func _on_poisoned(seconds: float) -> void:
	if is_over():
		return
	stats.add_poison(seconds)
	hud.toast("Poisoned! Hold a salve and right click", 2.0)


## Fire keeps slimes and animals away, but whatever does reach you hurts (A-18).
func _on_enemy_touched(amount: float, from: Vector2) -> void:
	if not heights.joined(world_to_cell(from), world_to_cell(player.position)):
		return  # a cliff is between you
	_take_hit(amount, from)


func _on_boss_touched(amount: float, from: Vector2) -> void:
	_take_hit(amount, from)


func _take_hit(amount: float, from: Vector2) -> void:
	if is_over() or player.is_invulnerable() or boats.takes(amount):
		return
	var blocked := shield.block(from)
	player.start_hit_recovery(from)  # before the damage, so dying can clear it
	if blocked <= 0.0:
		player.flash_hurt()
		impacts.shake(Impacts.HURT_SHAKE)
		audio.play("hurt")
	stats.damage(amount * (1.0 - blocked) * (1.0 - survival.damage_blocked()) * (1.0 - stats.boon_value("tough")), "attack")
	_prick(from)


## Thorns you wear hurt whoever stands where the blow came from.
func _prick(from: Vector2) -> void:
	var thorns := int(survival.worn_value("thorns"))
	if thorns <= 0:
		return
	for one: Creature in creatures():
		if not one.is_dying() and one.global_position.distance_to(from) < 8.0 and from.distance_to(player.position) < THORN_REACH:
			one.hurt(thorns, from - player.position)
			return


## Hits every creature on the side of the swing (`way`, one of eight directions). Returns how
## many were hit. `exactly`: where you aim, for weapons that hit in a line.
func _on_player_attacked(way: Vector2i = player.facing, exactly: Vector2 = Vector2.ZERO) -> int:
	if is_over():
		return 0
	var line := WeaponDefs.word(inventory.held(), "shape") == "line" and exactly != Vector2.ZERO
	return weapons.strike(exactly if line else Vector2(way))


## Every slime, animal and boss that is around.
func creatures() -> Array:
	var out: Array = []
	out.append_array(spawner.enemies().filter(func(one: Enemy) -> bool: return not one.below))
	out.append_array(animals.animals())
	if water_life != null:
		out.append_array(water_life.hittable())
	if bosses != null:
		out.append_array(bosses.targets())
	return out


## What a swing does with the item in your hand.
func attack_damage() -> int:
	var held := inventory.held()
	return ItemDefs.damage(held, inventory.held_make()) + int(survival.worn_value("strength")) + int(stats.boon_value("strong"))


func _on_died() -> void:
	_dead = true
	flow.on_died()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and flow != null and hud != null:
		flow.autosave()


# --- The run ------------------------------------------------------------------

func is_over() -> bool:
	return _dead or sailing


func _find_spawn() -> Vector2:
	if map != null:
		return cell_to_world(map.spawn)
	var center := Vector2i(MAP_W / 2, MAP_H / 2)
	var best := center
	var best_d := INF
	for cell in _grid.keys():
		if _grid[cell] == T.GRASS:
			var d: float = Vector2(cell - center).length()
			if d < best_d:
				best_d = d
				best = cell
	return cell_to_world(best)