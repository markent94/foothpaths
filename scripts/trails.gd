class_name Trails
extends Node2D
## The paths people have trodden, as one soft-edged texture laid over the meadow.

const REFRESH_SECONDS := 0.4

var _world: World
var _refresh_in := 0.0
var _texture: ImageTexture


func _init(world: World) -> void:
	_world = world
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _process(delta: float) -> void:
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = REFRESH_SECONDS
	var cells := PackedByteArray()
	cells.resize(_world.ways.trails.size() * 2)
	for i in _world.ways.trails.size():
		cells[i * 2] = 255
		cells[i * 2 + 1] = int(minf(1.0, _world.ways.trails[i] * 1.3) * 235.0)
	var image := Image.create_from_data(World.W * Ways.SUB, World.H * Ways.SUB, false, Image.FORMAT_LA8, cells)
	if _texture == null:
		_texture = ImageTexture.create_from_image(image)
		queue_redraw()
	else:
		_texture.update(image)


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(0, 0, World.W * Sketch.T, World.H * Sketch.T), false, Look.PATH)
