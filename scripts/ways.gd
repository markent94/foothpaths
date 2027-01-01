class_name Ways
extends RefCounted
## How people get around: what is in their way, how to get past it, and the trails they wear as they go.

const SUB := 2  # trail cells per tile, each way
const BODY := 0.28  # how wide a person is, as a radius
const TRAIL_PACE := 0.3  # how much faster a fully worn trail is
# How far things reach from the middle of their tile. Anything not listed fills its tile.
const GIRTH := {World.Kind.TREE: 0.34, World.Kind.BUSH: 0.4, World.Kind.ROCK: 0.42, World.Kind.THICKET: 0.5, World.Kind.FIRE: 0.36,
	World.Kind.GAMES: 0.42, World.Kind.DRUM: 0.34, World.Kind.FLOWERS: 0.42}

var trails := PackedFloat32Array()  # 0..1 per trail cell: how trodden the ground is
var layout := 0  # changes whenever something gets in the way or out of it

var _things: Dictionary  # Vector2i -> Thing
var _grid := AStarGrid2D.new()
var _fade_in := 1.0


func _init(things: Dictionary) -> void:
	_things = things
	trails.resize(World.W * SUB * World.H * SUB)
	_grid.region = Rect2i(0, 0, World.W, World.H)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()


## From now on nobody can walk across this tile.
func close(tile: Vector2i) -> void:
	_grid.set_point_solid(tile)
	layout += 1


## Lets people walk across it again.
func open(tile: Vector2i) -> void:
	_grid.set_point_solid(tile, false)
	layout += 1


func is_solid(tile: Vector2i) -> bool:
	return not _grid.is_in_boundsv(tile) or _grid.is_point_solid(tile)


## The points someone walks through from a to b. If b itself cannot be stood on, it ends right beside it, and if there
## is no way at all, as close to it as they can get.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var goes_all_the_way := not is_solid(Vector2i(b.floor()))
	if goes_all_the_way and _is_open(a, b):
		return PackedVector2Array([b])
	var points := PackedVector2Array()
	for id in _grid.get_id_path(Vector2i(a.floor()), Vector2i(b.floor()), true):
		points.append(Vector2(id) + World.MIDDLE)
	if goes_all_the_way and not points.is_empty() and points[-1] == b.floor() + World.MIDDLE:
		points[-1] = b
	# Cut every corner that can be cut.
	var way := PackedVector2Array()
	var here := a
	var i := 0
	while i < points.size():
		while i + 1 < points.size() and _is_open(here, points[i + 1]):
			i += 1
		here = points[i]
		way.append(here)
		i += 1
	return way


# Whether a person can walk from a to b in a straight line.
func _is_open(a: Vector2, b: Vector2) -> bool:
	var pieces := maxi(1, ceili(a.distance_to(b) / 0.25))
	for k in range(1, pieces + 1):
		var at := a.lerp(b, float(k) / pieces)
		for corner: Vector2 in [Vector2(-BODY, -BODY), Vector2(BODY, -BODY), Vector2(-BODY, BODY), Vector2(BODY, BODY)]:
			if is_solid(Vector2i((at + corner).floor())):
				return false
	return true


## Moves a point out of anything solid, so that you slide along things instead of getting stuck on them.
func push_clear(at: Vector2) -> Vector2:
	for again in 2:
		var here := Vector2i(at.floor())
		for y in range(here.y - 1, here.y + 2):
			for x in range(here.x - 1, here.x + 2):
				if is_solid(Vector2i(x, y)):
					at += _push(at, Vector2i(x, y))
	return at.clamp(Vector2(BODY, BODY), Vector2(World.W - BODY, World.H - BODY))


func _push(at: Vector2, tile: Vector2i) -> Vector2:
	var thing: Thing = _things.get(tile)
	var middle := Vector2(tile) + World.MIDDLE
	if thing != null and GIRTH.has(thing.kind):
		var gap: float = GIRTH[thing.kind] + BODY - at.distance_to(middle)
		return middle.direction_to(at) * gap if gap > 0.0 else Vector2.ZERO
	if thing != null and thing.kind == World.Kind.WALL:
		var clear := at
		for block in thing.blocks:
			clear += _push_out(clear, block)
		return clear - at
	return _push_out(at, Rect2(tile, Vector2.ONE))


func _push_out(at: Vector2, block: Rect2) -> Vector2:
	var edge := at.clamp(block.position, block.end)
	if edge == at:
		return block.get_center().direction_to(at) * BODY
	var overlap := BODY - at.distance_to(edge)
	return edge.direction_to(at) * overlap if overlap > 0.0 else Vector2.ZERO


func _trail_cell(at: Vector2) -> int:
	return clampi(floori(at.y * SUB), 0, World.H * SUB - 1) * World.W * SUB + clampi(floori(at.x * SUB), 0, World.W * SUB - 1)


## Wears the ground down around a point, spread over the four cells closest to it so that trails come out smooth.
func tread(at: Vector2, stride: float) -> void:
	var corner := at * SUB - World.MIDDLE
	var part := corner - corner.floor()
	for y in 2:
		for x in 2:
			var share := (part.x if x == 1 else 1.0 - part.x) * (part.y if y == 1 else 1.0 - part.y)
			var cell := _trail_cell((corner.floor() + Vector2(x, y) + World.MIDDLE) / SUB)
			trails[cell] = minf(1.0, trails[cell] + stride * share * 0.1)


## How much faster you get along on the ground at a point than on untrodden grass.
func pace(at: Vector2) -> float:
	return 1.0 + TRAIL_PACE * trails[_trail_cell(at)]


## Lets trails that nobody walks grow over, little by little.
func fade(dt: float) -> void:
	_fade_in -= dt
	if _fade_in <= 0.0:
		_fade_in += 1.0
		for i in trails.size():
			if trails[i] > 0.0:
				trails[i] = maxf(0.0, trails[i] - 0.0006)
