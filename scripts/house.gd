class_name House
extends RefCounted
## A room with walls, one door in its south side and a bed. It has no roof, so you can look in.

const SIZE := Vector2i(5, 4)  # outer walls included
const WALL_THICK := 0.18

var tile: Vector2i  # its north-west corner
var owner: Person


func door() -> Vector2i:
	return tile + Vector2i(2, SIZE.y - 1)


## Where you stand just outside the door.
func doorstep() -> Vector2i:
	return door() + Vector2i(0, 1)


func bed() -> Vector2:
	return Vector2(tile) + Vector2(0.66, 1.1)


func beside_bed() -> Vector2:
	return Vector2(tile) + Vector2(1.55, 1.5)


func table() -> Vector2:
	return Vector2(tile) + Vector2(4.4, 0.62)


func middle() -> Vector2:
	return Vector2(tile) + Vector2(SIZE) * 0.5


func walls() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in SIZE.y:
		for x in SIZE.x:
			var edge := x == 0 or y == 0 or x == SIZE.x - 1 or y == SIZE.y - 1
			if edge and tile + Vector2i(x, y) != door():
				found.append(tile + Vector2i(x, y))
	return found


## What is in the way on one tile along its edge: thin walls, and the corners taken up by the bed and the table.
func blocks(at: Vector2i) -> Array[Rect2]:
	var size := Vector2(SIZE)
	var from := Vector2(tile)
	var found: Array[Rect2] = []
	for part: Rect2 in [
		Rect2(from, Vector2(size.x, WALL_THICK)), Rect2(from + Vector2(0.0, size.y - WALL_THICK), Vector2(size.x, WALL_THICK)),
		Rect2(from, Vector2(WALL_THICK, size.y)), Rect2(from + Vector2(size.x - WALL_THICK, 0.0), Vector2(WALL_THICK, size.y)),
		Rect2(from, bed() - from + Vector2(0.46, 0.86)), Rect2(table().x - 0.38, from.y, size.x - table().x + from.x + 0.38, table().y - from.y + 0.26),
	]:
		var here := part.intersection(Rect2(at, Vector2.ONE))
		if here.has_area():
			found.append(here)
	return found
