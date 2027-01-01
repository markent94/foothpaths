class_name Thing
extends RefCounted
## Something that stands on one tile.

var kind: int  # World.Kind
var tile: Vector2i
var stock := 0  # pieces left to gather, or the wood on a fire
var grow_in := 0.0  # until it is full again
var burn := 0.0  # fire: seconds left in the wood that is burning
var glow := 0.0  # fire: 0 for embers, 1 for a good blaze
var blocks: Array[Rect2] = []  # wall: the parts of its tile that are in the way


func centre() -> Vector2:
	return Vector2(tile) + World.MIDDLE
