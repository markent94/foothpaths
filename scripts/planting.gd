class_name Planting
## Lays out a new valley: the woods in the east, with their beacons and what people left there, the meadow around your house, and the road past it.

const HOME := Rect2i(11, 15, 5, 4)  # the walls of your house
const DOOR := Vector2i(13, 18)
const CLEARINGS: Array[float] = [65.5, 96.5, 127.5]  # how far east those in the woods are

# [kind, centre x, centre y, how many, spread]
const GROVES := [
	[World.Kind.TREE, 23, 15, 4, 2.5], [World.Kind.TREE, 9, 8, 9, 5.0], [World.Kind.TREE, 22, 7, 9, 5.0], [World.Kind.TREE, 33, 9, 8, 5.0],
	[World.Kind.TREE, 30, 31, 9, 5.0], [World.Kind.TREE, 18, 34, 6, 4.0],
	[World.Kind.BUSH, 24, 24, 4, 3.0], [World.Kind.BUSH, 33, 20, 4, 3.5], [World.Kind.BUSH, 18, 30, 3, 2.5],
	[World.Kind.ROCK, 30, 15, 4, 3.0], [World.Kind.ROCK, 36, 27, 4, 3.5], [World.Kind.ROCK, 8, 14, 2, 2.0],
]


## The room you start with: made of the same pieces that you can make yourself.
static func home(world: World) -> void:
	for y in range(HOME.position.y, HOME.end.y):
		for x in range(HOME.position.x, HOME.end.x):
			var tile := Vector2i(x, y)
			if not HOME.grow(-1).has_point(tile):
				world.add(World.Kind.DOOR if tile == DOOR else World.Kind.WALL, tile)
	world.add(World.Kind.BED, HOME.position + Vector2i.ONE)


## The woods: a winding way from one clearing to the next, and thickets everywhere else. A beacon stands in every clearing.
## Dead ends lead off that way: glowcaps grow in the short ones, and the long ones end at a trunk with a keepsake in it.
## Returns where the lost one waits, in the first clearing.
static func woods(world: World, rng: RandomNumberGenerator) -> Vector2:
	var open := {}
	var turns: Array[Vector2] = [Vector2(World.GLOOM_FROM - 2.0, 20.0), Vector2(45.5, 20.0)]
	var clearings: Array[Vector2] = []
	var keepsakes := Items.keepsakes.duplicate()
	var glowing: Array[Vector2i] = []
	var north := rng.randf() < 0.5
	for far in CLEARINGS:
		var bends: Array[Vector2] = []
		var x := turns[-1].x + 3.5
		while x < far - 5.0:
			bends.append(Vector2(x, rng.randf_range(6.0, 12.0) if north else rng.randf_range(28.0, 34.0)))
			north = not north
			x += 8.0
		turns.append_array(bends)
		clearings.append(Vector2(far, floorf(rng.randf_range(14.0, 27.0)) + 0.5))
		turns.append(clearings[-1])
		_clear_way(open, clearings[-1], clearings[-1], 3.2)
		world.add(World.Kind.BEACON, Vector2i(clearings[-1].floor()) - Vector2i.ONE)
		for bend: Vector2 in bends.slice(-2):
			var side := 1 if bend.x < World.GLOOM_TO + 8.0 or rng.randf() < 0.5 else -1  # the first one would be out in the open
			var end := (bend + Vector2(6.0 * side, rng.randf_range(-1.5, 1.5))).floor() + World.MIDDLE
			_clear_way(open, bend, end, 1.1)
			_clear_way(open, end, end, 1.6)
			var trunk := world.add(World.Kind.TRUNK, Vector2i(end.floor()) + Vector2i(side, 0))
			trunk.holds = keepsakes.pop_at(rng.randi_range(0, keepsakes.size() - 1))
			glowing.append(Vector2i(end.floor()) + Vector2i.UP)
	for i in turns.size() - 1:
		_clear_way(open, turns[i], turns[i + 1], 1.3)
	for i in range(2, turns.size() - 1):
		var middle := turns[i].lerp(turns[i + 1], 0.45)
		var end := middle + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-5.0, 5.0))
		_clear_way(open, middle, end, 1.1)
		glowing.append_array([Vector2i(end.floor()), Vector2i(middle.lerp(end, 0.5).floor())])
	for tile in glowing:
		if not world.things.has(tile):
			world.add(World.Kind.GLOWCAP, tile)
	for y in World.H:
		for x in World.W:
			var tile := Vector2i(x, y)
			var rim := x < 2 or y < 2 or x > World.W - 3 or y > World.H - 3
			if rim and not (x < 2 and absi(y - World.ROAD_Y) < 2):
				world.add(World.Kind.THICKET, tile)
			elif x > World.GLOOM_FROM and not open.has(tile) and not world.things.has(tile) and rng.randf() < 0.3 + 0.2 * (x - World.GLOOM_FROM):
				world.add(World.Kind.THICKET, tile)
	return clearings[0]


## The pond, and the trees, bushes and rocks around your house.
static func meadow(world: World, rng: RandomNumberGenerator) -> void:
	var pond := Vector2(8.0, 28.0) + Vector2(rng.randf_range(-1.0, 2.0), rng.randf_range(-1.0, 1.0))
	for y in range(23, 34):
		for x in range(3, 16):
			if ((Vector2(x, y) + World.MIDDLE - pond) / Vector2(3.9, 2.6)).length() < 1.0:
				world.add(World.Kind.POND, Vector2i(x, y))
	for grove: Array in GROVES:
		var planted := 0
		for tries in 200:
			if planted == grove[3]:
				break
			var at: Vector2 = Vector2(grove[1], grove[2]) + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * grove[4]
			if _has_room(world, Vector2i(at.round())):
				world.add(grove[0], Vector2i(at.round()))
				planted += 1


## A faint road runs from the western edge past your door to the edge of the woods.
static func road(ways: Ways) -> void:
	var x := 0.0
	while x < World.GLOOM_TO:
		ways.tread(Vector2(x, World.ROAD_Y + 0.4 - 0.5 * sin(x * 0.3)), 3.5)
		x += 0.25
	for k in 8:
		ways.tread(Vector2(DOOR) + Vector2(0.5, 1.1 + k * 0.25), 3.5)


static func _clear_way(open: Dictionary, a: Vector2, b: Vector2, radius: float) -> void:
	var pieces := maxi(1, ceili(a.distance_to(b) * 2.0))
	for k in pieces + 1:
		var at := a.lerp(b, float(k) / pieces)
		for y in range(floori(at.y - radius), ceili(at.y + radius) + 1):
			for x in range(floori(at.x - radius), ceili(at.x + radius) + 1):
				if (Vector2(x, y) + World.MIDDLE).distance_to(at) <= radius:
					open[Vector2i(x, y)] = true


# Whether something can grow on a tile: with a free tile all around it, and not in the yard or on the road.
static func _has_room(world: World, tile: Vector2i) -> bool:
	if tile.x < 3 or tile.y < 3 or tile.x > World.GLOOM_FROM - 2 or tile.y > World.H - 4:
		return false
	if Rect2i(9, 13, 13, 11).has_point(tile) or (tile.y in range(World.ROAD_Y - 1, World.ROAD_Y + 2) and tile.x < 20):
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if world.things.has(tile + Vector2i(x, y)):
				return false
	return true
