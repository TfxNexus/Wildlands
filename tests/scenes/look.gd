extends Node
## The reference scene (2.2): the real game, with one of everything side by side on three
## grounds, to judge new art. Open look.tscn in Godot and press F6. Buttons switch day, night
## and a torch. Drop PNG files on the window to stand them in the scene at their real size.
## It uses its own save, so your worlds are safe.

const SAVE := "user://look_save"
const WIDE := 12          # tiles per ground
const CLIFF := Vector2(48, 16)
const PERSON := Vector2(14, 26)
# ground, tree, stump, animal
const STRIPS := [["GRASS", "FOREST", "STUMP", "boar"], ["DESERT", "CACTUS", "CACTUS_STUMP", "scorpion"], ["SNOW", "SNOW_FOREST", "SNOW_STUMP", "wolf"]]
# tile -> places in each strip
const THINGS := {
	"ROCK": [Vector2i(4, -2)], "BUSH": [Vector2i(1, 1)],
	"STORAGE": [Vector2i(9, 2)], "FURNACE": [Vector2i(6, 2)], "BED": [Vector2i(10, -2)],
	"WALL": [Vector2i(7, -4), Vector2i(8, -4), Vector2i(9, -4), Vector2i(10, -4), Vector2i(7, -3),
		Vector2i(7, -2), Vector2i(7, -1), Vector2i(9, -1), Vector2i(10, -1)],
	"DOOR": [Vector2i(8, -1)],
	"FLOOR": [Vector2i(8, -3), Vector2i(9, -3), Vector2i(10, -3), Vector2i(8, -2), Vector2i(9, -2)],
}

var world: Node2D
var newcomers: Array[Sprite2D] = []  # pictures dropped on the window

var _was_base := SaveSystem.base
var _was_path := SaveSystem.path
var _was_totals := Totals.path
var _home := Vector2i.ZERO


func _ready() -> void:
	SaveSystem.base = SAVE
	SaveSystem.use_slot(1)
	SaveSystem.delete()
	Totals.path = "user://look_totals.json"
	GameSettings.load_once()
	GameState.setup_seed = 12345
	GameState.setup_hardcore = false
	GameState.setup_creative = true
	world = load("res://main.tscn").instantiate()
	add_child(world)
	world.spawner.set_process(false)
	world.animals.set_process(false)
	for animal: Node in world.animals.animals():
		animal.free()
	world.creative.frozen = true
	world.creative.apply()
	_build()
	_add_buttons()
	set_light(0.5)
	get_window().files_dropped.connect(_on_files_dropped)


func _exit_tree() -> void:
	SaveSystem.base = _was_base
	SaveSystem.path = _was_path
	Totals.path = _was_totals


## The time of day, 0 to 1. The game sends slimes away by day, so they are put back.
func set_light(time: float) -> void:
	world.creative.set_time(time)
	for slime: Node in world.spawner.enemies():
		slime.free()
	for i in STRIPS.size():
		var slime: Node = world.spawner._add(_spot(i, Vector2i(2, 3)), false)
		slime.set_physics_process(false)


func set_torches(on: bool) -> void:
	for i in STRIPS.size():
		world.set_tile(_cell(i, Vector2i(4, 3)), TileDefs.id_of("TORCH" if on else STRIPS[i][0]))


## Stands a picture below the player, with a shadow. Returns null if it can't be read.
func add_picture(path: String) -> Sprite2D:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	var from: float = world.player.position.x - 8.0
	if not newcomers.is_empty():
		from = newcomers[-1].position.x + newcomers[-1].texture.get_width() / 2.0 + 8.0
	var made := _stand(ImageTexture.create_from_image(image),
		Vector2(from + image.get_width() / 2.0, world.player.position.y + 56.0))
	newcomers.append(made)
	return made


func clear_pictures() -> void:
	for sprite in newcomers:
		sprite.queue_free()
	newcomers.clear()


func _build() -> void:
	_home = world.world_to_cell(world.player.position)
	for i in STRIPS.size():
		var strip: Array = STRIPS[i]
		for x in WIDE:
			for y in range(-7, 9):
				world.set_tile(_cell(i, Vector2i(x, y)), TileDefs.id_of(strip[0]))
		world.set_tile(_cell(i, Vector2i(2, -3)), TileDefs.id_of(strip[1]))
		world.set_tile(_cell(i, Vector2i(4, 1)), TileDefs.id_of(strip[2]))
		for tile: String in THINGS:
			for at: Vector2i in THINGS[tile]:
				world.set_tile(_cell(i, at), TileDefs.id_of(tile))
		var animal: Node = world.animals.spawn_at(_cell(i, Vector2i(9, 4)), strip[3])
		if animal != null:
			animal.set_physics_process(false)
	world.player.position = _spot(1, Vector2i(6, 3))
	# not drawn yet: plain blocks of the size they should get (docs/ART_GUIDE.md)
	_stand(_block(PERSON), _spot(1, Vector2i(5, 4)))
	_stand(_block(CLIFF), _spot(1, Vector2i(3, 6)))


func _cell(strip: int, at: Vector2i) -> Vector2i:
	return _home + Vector2i((strip - 1) * WIDE - WIDE / 2, 0) + at


func _spot(strip: int, at: Vector2i) -> Vector2:
	return world.ground.map_to_local(_cell(strip, at))


func _block(size: Vector2) -> Texture2D:
	var image := Image.create(int(size.x), int(size.y), false, Image.FORMAT_RGBA8)
	image.fill(Color("4a4458"))
	image.fill_rect(Rect2i(1, 1, int(size.x) - 2, int(size.y) - 2), Color("8a8498"))
	return ImageTexture.create_from_image(image)


## `feet` is the middle of the bottom edge.
func _stand(picture: Texture2D, feet: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.centered = false
	sprite.offset = Vector2(-picture.get_width() / 2, -picture.get_height())
	sprite.position = feet.round()
	sprite.add_child(ContactShadow.new(mini(picture.get_width() + 2, 40), 0.0))
	world.add_child(sprite)
	return sprite


func _add_buttons() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var row := HBoxContainer.new()
	row.theme = Hud.make_theme()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.position.y = 22
	layer.add_child(row)
	for entry: Array in [["Day", set_light.bind(0.5)], ["Dusk", set_light.bind(0.77)], ["Night", set_light.bind(0.95)],
			["Torches on", set_torches.bind(true)], ["Torches off", set_torches.bind(false)], ["Clear pictures", clear_pictures]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = Control.FOCUS_NONE  # the keyboard stays with the player
		button.pressed.connect(entry[1])
		row.add_child(button)


func _on_files_dropped(files: PackedStringArray) -> void:
	for path in files:
		if path.get_extension().to_lower() != "png" or add_picture(path) == null:
			world.hud.toast("Only PNG pictures can be shown here")
