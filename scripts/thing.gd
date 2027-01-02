class_name Thing
extends RefCounted
## Something that stands on one tile, or on two for a bed.

var kind: int  # World.Kind
var item: int  # what you have in your hand once you take it back, as a World.Item, or -1 if you cannot
var tile: Vector2i  # for a bed, the one with the pillow
var stock := 0  # pieces left to gather, or the wood on a fire
var grow_in := 0.0  # until it is full again
var burn := 0.0  # fire: seconds left in the wood that is burning
var glow := 0.0  # fire and beacon: 0 for embers, 1 for a good blaze
var holds := -1  # trunk: the keepsake that is in it, or was, as a World.Item
var is_lit := false  # beacon: whether it burns again
var blocks: Array[Rect2] = []  # wall: the parts of its tile that are in the way
var joins := 0  # wall and door: a bit for each of Rooms.SIDES where the wall goes on
var is_indoors := false  # wall: the side you see belongs to a room
var is_festive := false  # wall: and that is a rec room
var lamp := false  # wall: a lamp hangs on that side
var ajar := 0.0  # door: 0 when shut, 1 when wide open


static func tiles_of(what: int, at: Vector2i) -> Array[Vector2i]:
	if what == World.Kind.BED:
		return [at, at + Vector2i.DOWN]
	return [at]


func tiles() -> Array[Vector2i]:
	return tiles_of(kind, tile)


func centre() -> Vector2:
	return Vector2(tile) + Vector2(0.5, tiles().size() * 0.5)


## The middle of whichever of its tiles is closest to a point.
func closest(to: Vector2) -> Vector2:
	return Vector2(tile) + Vector2(0.5, clampf(to.y - tile.y, 0.5, tiles().size() - 0.5))
