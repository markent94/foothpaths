class_name Walls
extends Sketch
## The thin walls of one house, seen from above and a little from the south. The front wall is a piece
## of its own, so that it stands before whoever is inside and the other three stand behind them.

const TALL := 0.45
const SIZE := Vector2(World.HOUSE_SIZE)
const THICK := World.WALL_THICK

var _is_front: bool


func _init(house: World.House, is_front: bool) -> void:
	_is_front = is_front
	position = (Vector2(house.tile) + Vector2(0.0, SIZE.y if is_front else THICK)) * T


func _draw() -> void:
	if _is_front:
		for side: Vector2 in [Vector2(0.0, 2.0), Vector2(3.0, SIZE.x)]:
			var wide := side.y - side.x
			box(side.x, -THICK - TALL, wide, THICK, Look.WALL_TOP, Look.INK)
			box(side.x, -TALL, wide, TALL, Look.LOG, Look.INK)
			for k in [1, 2]:
				line(Vector2(side.x, TALL * (k / 3.0 - 1.0)), Vector2(side.y, TALL * (k / 3.0 - 1.0)), Look.LOG_DARK, 0.03)
		return
	var top := -THICK - TALL
	var foot := top + SIZE.y
	box(0.0, top, SIZE.x, THICK, Look.WALL_TOP)
	for x: float in [0.0, SIZE.x - THICK]:
		box(x, top, THICK, SIZE.y, Look.WALL_TOP)
	box(THICK, -TALL, SIZE.x - THICK * 2.0, TALL, Look.PLASTER, Look.INK)
	_edge([Vector2(0.0, foot), Vector2(0.0, top), Vector2(SIZE.x, top), Vector2(SIZE.x, foot)])
	_edge([Vector2(THICK, foot), Vector2(THICK, -TALL), Vector2(SIZE.x - THICK, -TALL), Vector2(SIZE.x - THICK, foot)])


func _edge(corners: Array[Vector2]) -> void:
	for k in corners.size() - 1:
		line(corners[k], corners[k + 1], Look.INK, 0.04)
