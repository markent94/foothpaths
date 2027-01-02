class_name Floors
extends Sketch
## What lies on the ground and under everyone's feet: the bare boards of rooms, and the floors you lay. It is only redrawn
## when you build. Rooms have no roof, so you look straight into them.

var _world: World


func _init(world: World) -> void:
	_world = world
	world.rebuilt.connect(queue_redraw)


func _draw() -> void:
	for room in _world.rooms.all:
		_draw_boards(room)
	for tile: Vector2i in _world.floors:
		_draw_laid(tile)
	for room in _world.rooms.all:
		_draw_rug(Rect2(room.bounds()), room.tiles.size())
	for piece in _world.rooms.pieces:
		if piece.kind == World.Kind.DOOR:
			_draw_mat(piece)


# Planks, up to the middle of the walls around them.
func _draw_boards(room: Rooms.Room) -> void:
	for tile: Vector2i in room.tiles:
		var ground := Rect2(tile, Vector2.ONE)
		for side in Rooms.SIDES:
			if not room.tiles.has(tile + side):
				ground = ground.merge(Rect2(Vector2(tile) + Vector2(side) * 0.5, Vector2.ONE))
		box(ground.position.x, ground.position.y, ground.size.x + 0.01, ground.size.y + 0.01, Look.FLOOR)
	for tile: Vector2i in room.tiles:
		var from := tile.x - (0.0 if room.tiles.has(tile + Vector2i.LEFT) else 0.5)
		var to := tile.x + (1.0 if room.tiles.has(tile + Vector2i.RIGHT) else 1.5)
		for k in 2:
			line(Vector2(from, tile.y + 0.25 + k * 0.5), Vector2(to, tile.y + 0.25 + k * 0.5), Color(Look.LOG_DARK, 0.3), 0.03)


# A tile you have laid. It reaches under a wall beside it, unless it lies in a doorway, and has an edge where the floor ends.
func _draw_laid(tile: Vector2i) -> void:
	var ground := Rect2(tile, Vector2.ONE)
	for side in Rooms.SIDES:
		if not _world.floors.has(tile + side) and _world.rooms.is_piece(_world.things, tile + side) and not _world.rooms.is_piece(_world.things, tile):
			ground = ground.merge(Rect2(Vector2(tile) + Vector2(side) * 0.5, Vector2.ONE))
	lay(self, _world.floors[tile], ground, 1.0)
	for side in Rooms.SIDES:
		if not _world.floors.has(tile + side):
			var middle := ground.get_center() + Vector2(side) * ground.size * 0.5
			var along := Vector2(side).orthogonal().abs() * ground.size * 0.5
			line(middle - along, middle + along, Color(Look.INK, 0.55), 0.04)


## A piece of floor in its pattern, half a tile at a time. All of its stones are one shape, which keeps large floors quick.
static func lay(on: Sketch, item: int, ground: Rect2, solid: float) -> void:
	var cells: Array[Vector2] = []
	for y in int(ground.size.y * 2.0):
		for x in int(ground.size.x * 2.0):
			cells.append(ground.position + Vector2(x, y) * 0.5)
	var beneath := Look.PATH.darkened(0.12) if item == World.Item.PAVING else Look.TIMBER
	on.draw_rect(Rect2(ground.position * T, ground.size * T), Color(beneath, solid))
	if item == World.Item.PAVING:
		_lay_stones(on, cells, solid)
	else:
		_lay_blocks(on, cells, solid)


# Flat stones, each a little different, with a soft dark rim.
static func _lay_stones(on: Sketch, cells: Array[Vector2], solid: float) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for at in cells:
		var vary := fposmod(sin(at.x * 12.9898 + at.y * 78.233) * 43758.5453, 1.0)
		var stone := Color(Look.ROCK.lerp(Look.ROCK_LIGHT, 0.25 + vary * 0.6), solid)
		var rims: Array[Color] = [stone, Color(Look.INK, 0.45 * solid), Color(Look.INK, 0.0)]
		var middle := points.size()
		points.append((at + Vector2(0.25, 0.25)) * T)
		colors.append(stone)
		for k in 8:
			var way := Vector2.from_angle((k + 0.5) * TAU / 8.0)
			for rim in 3:
				points.append((at + Vector2(0.25, 0.25) + way * (0.215 + 0.035 * sin(k * 2.3 + vary * TAU) + rim * 0.02)) * T)
				colors.append(rims[rim])
			var here := middle + 1 + k * 3
			var next := middle + 1 + (k + 1) % 8 * 3
			corners.append_array([middle, here, next])
			for rim in 2:
				corners.append_array([here + rim, here + rim + 1, next + rim, next + rim, here + rim + 1, next + rim + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners, points, colors)


# Blocks of three short boards, each lying the other way than those beside it.
static func _lay_blocks(on: Sketch, cells: Array[Vector2], solid: float) -> void:
	var is_upright := func(at: Vector2) -> bool: return posmod(int(at.x * 2.0) + int(at.y * 2.0), 2) == 0
	for at: Vector2 in cells.filter(is_upright):
		on.draw_rect(Rect2(at * T, Vector2(0.5, 0.5) * T), Color(Look.CUT, solid * 0.45))
	for at in cells:
		var along := Vector2.DOWN if is_upright.call(at) else Vector2.RIGHT
		for k in 3:
			var from := at + Vector2(along.y, along.x) * k * 0.5 / 3.0
			on.line(from, from + along * 0.5, Color(Look.LOG_DARK, 0.45 * solid), 0.025)


# A rug if the room is a plain rectangle with space for one.
func _draw_rug(bounds: Rect2, tiles: int) -> void:
	if bounds.get_area() == tiles and bounds.size.x >= 3.0 and bounds.size.y >= 2.0:
		var rug := Rect2(bounds.get_center(), Vector2.ZERO).grow_individual(bounds.size.x * 0.27, bounds.size.y * 0.24, bounds.size.x * 0.27, bounds.size.y * 0.24)
		box(rug.position.x, rug.position.y, rug.size.x, rug.size.y, Look.RUG, Look.INK, 0.03)
		rug = rug.grow(-0.13)
		box(rug.position.x, rug.position.y, rug.size.x, rug.size.y, Color.TRANSPARENT, Look.CREAM, 0.03)


func _draw_mat(door: Thing) -> void:
	if door.joins & 3 != 0 or door.joins == 0:  # in a wall that runs from left to right
		box(door.tile.x + 0.12, door.tile.y + 0.62, 0.76, 0.42, Look.TIMBER, Look.LOG_DARK, 0.03)
	else:
		box(door.tile.x + 0.29, door.tile.y + 0.15, 0.42, 0.7, Look.TIMBER, Look.LOG_DARK, 0.03)
