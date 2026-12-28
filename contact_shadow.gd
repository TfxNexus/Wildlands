class_name ContactShadow
extends Sprite2D
## A soft, dark patch where something touches the ground. Two steps of see-through black,
## so it stays pixel art.

const RIM := Color(0.05, 0.04, 0.12, 0.16)
const CORE := Color(0.05, 0.04, 0.12, 0.32)

static var _pictures := {}  # width -> ImageTexture


## `y` is where the feet are, from the node the shadow is added to.
func _init(width: int, y: float) -> void:
	texture = _picture(width)
	position = Vector2(0, y)
	show_behind_parent = true


static func _picture(width: int) -> ImageTexture:
	if not _pictures.has(width):
		var size := Vector2i(width, maxi(4, roundi(width * 0.4)))
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for x in size.x:
			for y in size.y:
				var from_middle := (Vector2(x + 0.5, y + 0.5) / Vector2(size) - Vector2(0.5, 0.5)).length() * 2.0
				if from_middle <= 1.0:
					image.set_pixel(x, y, CORE if from_middle <= 0.7 else RIM)
		_pictures[width] = ImageTexture.create_from_image(image)
	return _pictures[width]
