class_name Ways
extends RefCounted
## How people get around: what is in their way, how to get past it, and the trails they wear as they go.

const SUB := 2  # trail cells per tile, each way
const BODY := 0.28  # how wide a person is, as a radius
const TRAIL_PACE := 0.3  # how much faster a fully worn trail is than untrodden grass
const FLOOR_PACE := 1.5  # how many times as fast a floor is
# How far what grows here reaches from the middle of its tile. For what you set down that is in Items. Anything else fills
# its tile.
const WALKED_OVER: Array[int] = [World.Kind.DOOR, World.Kind.GLOWCAP]  # these are in nobody's way
const GIRTH := {World.Kind.TREE: 0.34, World.Kind.BUSH: 0.4, World.Kind.ROCK: 0.42, World.Kind.THICKET: 0.5}

var trails := PackedFloat32Array()  # 0..1 per trail cell: how trodden the ground is
var layout := 0  # changes whenever something gets in the way or out of it

var _things: Dictionary  # Vector2i -> Thing
var _floors: Dictionary  # Vector2i -> what it is laid with
var _shortest := AStarGrid2D.new()  # finds the shortest way
var _paved := AStarGrid2D.new()  # finds the way that makes the most of floors
var _fade_in := 1.0


func _init(things: Dictionary, floors: Dictionary) -> void:
	_things = things
	_floors = floors
	trails.resize(World.W * SUB * World.H * SUB)
	for grid: AStarGrid2D in [_shortest, _paved]:
		grid.region = Rect2i(0, 0, World.W, World.H)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
	_paved.fill_weight_scale_region(_paved.region, FLOOR_PACE)


## From now on nobody can walk across this tile.
func close(tile: Vector2i) -> void:
	_set_solid(tile, true)


## Lets people walk across it again.
func open(tile: Vector2i) -> void:
	_set_solid(tile, false)


func _set_solid(tile: Vector2i, solid: bool) -> void:
	_shortest.set_point_solid(tile, solid)
	_paved.set_point_solid(tile, solid)
	layout += 1


## A floor has been laid on this tile, or taken up.
func notice_floor(tile: Vector2i) -> void:
	_paved.set_point_weight_scale(tile, 1.0 if _floors.has(tile) else FLOOR_PACE)
	layout += 1


func is_solid(tile: Vector2i) -> bool:
	return not _shortest.is_in_boundsv(tile) or _shortest.is_point_solid(tile)


## The points someone walks through from a to b: the shortest way, or a way across floors if that is quicker. If b itself
## cannot be stood on, it ends right beside it, and if there is no way at all, as close to it as they can get.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var shortest := PackedVector2Array([b])
	if is_solid(Vector2i(b.floor())) or not _is_open(a, b):
		shortest = _route_on(_shortest, a, b)
	if _floors.is_empty():
		return shortest
	var paved := _route_on(_paved, a, b)
	return paved if _effort(a, paved) < _effort(a, shortest) else shortest


## Whether there is a way from a to b.
func leads(a: Vector2, b: Vector2) -> bool:
	var way := route(a, b)
	return not way.is_empty() and way[-1] == b


func _route_on(grid: AStarGrid2D, a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for id in grid.get_id_path(Vector2i(a.floor()), Vector2i(b.floor()), true):
		points.append(Vector2(id) + World.MIDDLE)
	if not is_solid(Vector2i(b.floor())) and not points.is_empty() and points[-1] == b.floor() + World.MIDDLE:
		points[-1] = b
	# Cut every corner that can be cut, but not across the grass if that means leaving a floor.
	var way := PackedVector2Array()
	var here := a
	var i := 0
	while i < points.size():
		while i + 1 < points.size() and _is_open(here, points[i + 1]):
			if grid == _paved and i > 0 and _is_floor(points[i]) and not _steps(here, points[i + 1]).all(_is_floor):
				break
			i += 1
		here = points[i]
		way.append(here)
		i += 1
	return way


# The points at every quarter of a tile along a straight line from a to b.
func _steps(a: Vector2, b: Vector2) -> Array[Vector2]:
	var pieces := maxi(1, ceili(a.distance_to(b) / 0.25))
	var points: Array[Vector2] = []
	for k in range(1, pieces + 1):
		points.append(a.lerp(b, float(k) / pieces))
	return points


func _is_floor(at: Vector2) -> bool:
	return _floors.has(Vector2i(at.floor()))


# How long a way takes, measured in tiles of untrodden grass.
func _effort(from: Vector2, way: PackedVector2Array) -> float:
	var total := 0.0
	for to in way:
		var steps := _steps(from, to)
		for at in steps:
			total += from.distance_to(to) / steps.size() / pace(at)
		from = to
	return total


# Whether a person can walk from a to b in a straight line.
func _is_open(a: Vector2, b: Vector2) -> bool:
	for at in _steps(a, b):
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
	var girth: float = GIRTH.get(thing.kind, Items.girth.get(thing.item, 0.0)) if thing != null else 0.0
	if girth > 0.0:
		var gap := girth + BODY - at.distance_to(middle)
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
	return FLOOR_PACE if _is_floor(at) else 1.0 + TRAIL_PACE * trails[_trail_cell(at)]


## Lets trails that nobody walks grow over, little by little.
func fade(dt: float) -> void:
	_fade_in -= dt
	if _fade_in <= 0.0:
		_fade_in += 1.0
		for i in trails.size():
			if trails[i] > 0.0:
				trails[i] = maxf(0.0, trails[i] - 0.0006)
