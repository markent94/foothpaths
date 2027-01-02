class_name Rooms
extends RefCounted
## Walls, doors and beds: which spaces the walls close off, and who sleeps where.
##
## Any space with walls and doors all around it is a room, where it is light and safe at night. With a door in it, people
## move in by themselves: as many as there are beds. Whoever has no bed there sleeps outside. Two pastimes or more make
## it a rec room, where evenings are better.

const MOST := 48  # tiles in the largest room; anything bigger is a yard
const REC_ROOM := 2  # how many pastimes that takes
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]  # in the order of the bits in Thing.joins
const KEEPS_OFF := 0.51 - Ways.BODY  # how far from its middle line a wall is in the way: people stay just out of its tile

const LIKES_IT_OUTSIDE := "A bed? Keep it for the others. I sleep best under the open sky."


class Room:
	var tiles := {}  # Vector2i -> true
	var has_door := false
	var pastimes := 0
	var keepsakes := 0

	func is_rec_room() -> bool:
		return has_door and pastimes >= REC_ROOM

	func bounds() -> Rect2i:
		var all := Rect2i(tiles.keys()[0], Vector2i.ONE)
		for tile: Vector2i in tiles:
			all = all.merge(Rect2i(tile, Vector2i.ONE))
		return all

	## x, y and radius of the light in it: enough to reach into every corner.
	func light() -> Vector3:
		var all := Rect2(bounds())
		return Vector3(all.get_center().x, all.get_center().y, (all.size + Vector2.ONE).length() * 0.5 + 0.4)


var all: Array[Room] = []
var pieces: Array[Thing] = []  # every wall and door
var beds: Array[Thing] = []

var _of := {}  # Vector2i -> the Room it is in


## The room a tile is in, or null.
func at(tile: Vector2i) -> Room:
	return _of.get(tile)


func count_with_door() -> int:
	return all.filter(func(room: Room) -> bool: return room.has_door).size()


func rec_rooms() -> Array[Room]:
	return all.filter(func(room: Room) -> bool: return room.is_rec_room())


## How many keepsakes stand where they make evenings better.
func keepsakes_in_use() -> int:
	var many := 0
	for room in rec_rooms():
		many += room.keepsakes
	return many


## Works out what the walls and doors close off, and how they join up.
func survey(things: Dictionary) -> void:
	all.clear()
	_of.clear()
	var seen := {}  # ground that has been looked at
	for piece in pieces:
		for y in range(-1, 2):
			for x in range(-1, 2):
				var tile := piece.tile + Vector2i(x, y)
				if not seen.has(tile) and not is_piece(things, tile):
					_fill(things, tile, seen)
	for piece in pieces:
		_join(things, piece)
	for room in all:
		_hang_lamp(things, room)


## Whether a wall or a door stands on a tile.
func is_piece(things: Dictionary, tile: Vector2i) -> bool:
	var thing: Thing = things.get(tile)
	return thing != null and thing.kind in [World.Kind.WALL, World.Kind.DOOR]


# Spreads out from a tile. If walls stop it on every side before it gets too big, that is a room. It also slips through
# where two walls only touch at their corners.
func _fill(things: Dictionary, from: Vector2i, seen: Dictionary) -> void:
	var room := Room.new()
	var next: Array[Vector2i] = [from]
	var closed := true
	room.tiles[from] = true
	while closed and not next.is_empty():
		var tile: Vector2i = next.pop_back()
		var thing: Thing = things.get(tile)
		if room.tiles.size() > MOST or seen.has(tile) or (thing != null and thing.kind in [World.Kind.POND, World.Kind.THICKET]):
			closed = false
		if thing != null and thing.item in Items.does:
			room.pastimes += 1
		if thing != null and thing.item in Items.keepsakes:
			room.keepsakes += 1
		for y in range(-1, 2):
			for x in range(-1, 2):
				var beside := tile + Vector2i(x, y)
				if not is_piece(things, beside):
					if not room.tiles.has(beside):
						room.tiles[beside] = true
						next.append(beside)
				elif things[beside].kind == World.Kind.DOOR and (x == 0 or y == 0):
					room.has_door = true
	seen.merge(room.tiles)
	if closed:
		all.append(room)
		for tile: Vector2i in room.tiles:
			_of[tile] = room


# A wall runs from the middle of its tile to every wall and door next to it.
func _join(things: Dictionary, piece: Thing) -> void:
	piece.joins = 0
	piece.lamp = false
	var below := at(piece.tile + Vector2i.DOWN)
	piece.is_indoors = below != null
	piece.is_festive = below != null and below.is_rec_room()
	var post := Rect2(piece.centre(), Vector2.ZERO).grow(KEEPS_OFF)
	piece.blocks.assign([post])
	for k in SIDES.size():
		if is_piece(things, piece.tile + SIDES[k]):
			piece.joins |= 1 << k
			var arm := Rect2(post.position + Vector2(SIDES[k]) * 0.5, post.size)
			piece.blocks.append(post.merge(arm).intersection(Rect2(piece.tile, Vector2.ONE)))


# The light in a room comes from a lamp on the wall at its far side.
func _hang_lamp(things: Dictionary, room: Room) -> void:
	var middle := room.bounds().get_center()
	var best: Thing = null
	for tile: Vector2i in room.tiles:
		var wall: Thing = things.get(tile + Vector2i.UP)
		if wall == null or wall.kind != World.Kind.WALL:
			continue
		if best == null or wall.tile.y < best.tile.y or (wall.tile.y == best.tile.y and absi(wall.tile.x - middle.x) < absi(best.tile.x - middle.x)):
			best = wall
	if best != null:
		best.lamp = true


# ---- beds ----

## Whose bed it is, or null.
func sleeper(world: World, bed: Thing) -> Person:
	for p: Person in world.helpers + [world.you]:
		if p.bed == bed:
			return p
	return null


## What keeps people from sleeping in a bed, or an empty text.
func problem(world: World, bed: Thing) -> String:
	var room := at(bed.tile)
	if room == null:
		return "There is no closed room around it."
	if not room.has_door:
		return "The room needs a door."
	return "Nobody can get to it." if side_of(world, bed) == Vector2.INF else ""


## Where someone stands before they lie down in a bed, or INF if everything around it is taken.
func side_of(world: World, bed: Thing) -> Vector2:
	var foot := bed.tile + Vector2i.DOWN
	for tile: Vector2i in [foot + Vector2i.RIGHT, foot + Vector2i.LEFT, bed.tile + Vector2i.RIGHT, bed.tile + Vector2i.LEFT, foot + Vector2i.DOWN, bed.tile + Vector2i.UP]:
		if not world.ways.is_solid(tile):
			return Vector2(tile) + World.MIDDLE
	return Vector2.INF


## Whether there is a room with space for one more bed.
func has_space(world: World) -> bool:
	for tile: Vector2i in _of:
		if _of[tile].has_door and _of.get(tile + Vector2i.DOWN) == _of[tile] and world.building.trouble(world, World.Item.BED, tile) == "":
			return true
	return false


## Gives everyone a place to sleep: you keep your bed, and the others take the free ones they can get to in rooms with a door.
func share(world: World) -> void:
	for p: Person in world.helpers + [world.you]:
		if p.bed != null and (not beds.has(p.bed) or (p != world.you and (p.bed == world.you.bed or not _suits(world, p, p.bed)))):
			_move(world, p, null)
	for bed in beds:
		if world.you.bed == null and sleeper(world, bed) == null:
			world.you.bed = bed
		for p in world.helpers:
			if sleeper(world, bed) != null or problem(world, bed) != "":
				break
			if p.bed == null and not p.sleeps_out and _suits(world, p, bed):
				_move(world, p, bed)
				world.told.emit("%s moves in." % p.name)
			elif p.sleeps_out and not p.has_refused:
				p.has_refused = true
				world.said.emit(p, LIKES_IT_OUTSIDE)
	for p in world.helpers:
		if p.bed == null and p.doing != World.Doing.ASLEEP and not world.is_open_ground(Vector2i(p.camp.floor())):
			p.camp = world.free_spot(p)


# Whether someone could sleep in a bed: nothing is wrong with it, and there is a way to it from where they are.
func _suits(world: World, p: Person, bed: Thing) -> bool:
	var from := world.bedside(p) if p.doing == World.Doing.ASLEEP else p.pos
	return problem(world, bed) == "" and world.ways.leads(from, side_of(world, bed))


# Whoever is asleep gets up for it, and goes to bed again in their new place.
func _move(world: World, p: Person, bed: Thing) -> void:
	if p.doing == World.Doing.ASLEEP:
		p.doing = World.Doing.STANDING
		p.pos = world.bedside(p)
	p.bed = bed
