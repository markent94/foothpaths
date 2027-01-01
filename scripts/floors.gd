class_name Floors
extends Sketch
## What lies on the ground and under everyone's feet: the floors of rooms, and beds and bedrolls with whoever is asleep
## in them. Rooms have no roof, so you look straight into them.

var _world: World
var _time := 0.0


func _init(world: World) -> void:
	_world = world


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for room in _world.rooms.all:
		_draw_floor(room)
	for piece in _world.rooms.pieces:
		if piece.kind == World.Kind.DOOR:
			_draw_mat(piece)
	for bed in _world.rooms.beds:
		_draw_bed(bed.centre(), _world.rooms.sleeper(_world, bed), true)
	for p: Person in _world.helpers + [_world.you]:
		if p.bed == null and (p != _world.you or p.doing == World.Doing.ASLEEP):
			_draw_bed(p.camp + Vector2(0.0, 0.1), p, false)


# Planks, up to the middle of the walls around them, and a rug if the room is a plain rectangle with space for one.
func _draw_floor(room: Rooms.Room) -> void:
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
	var bounds := Rect2(room.bounds())
	if bounds.get_area() == room.tiles.size() and bounds.size.x >= 3.0 and bounds.size.y >= 2.0:
		var rug := Rect2(bounds.get_center(), Vector2.ZERO).grow_individual(bounds.size.x * 0.27, bounds.size.y * 0.24, bounds.size.x * 0.27, bounds.size.y * 0.24)
		box(rug.position.x, rug.position.y, rug.size.x, rug.size.y, Look.RUG, Look.INK, 0.03)
		rug = rug.grow(-0.13)
		box(rug.position.x, rug.position.y, rug.size.x, rug.size.y, Color.TRANSPARENT, Look.CREAM, 0.03)


func _draw_mat(door: Thing) -> void:
	if door.joins & 3 != 0 or door.joins == 0:  # in a wall that runs from left to right
		box(door.tile.x + 0.12, door.tile.y + 0.62, 0.76, 0.42, Look.TIMBER, Look.LOG_DARK, 0.03)
	else:
		box(door.tile.x + 0.29, door.tile.y + 0.15, 0.42, 0.7, Look.TIMBER, Look.LOG_DARK, 0.03)


# A bed, or a bedroll on the ground, its blanket in the sleeper's colour and folded back while it is empty.
func _draw_bed(at: Vector2, sleeper: Person, framed: bool) -> void:
	var asleep := sleeper != null and sleeper.doing == World.Doing.ASLEEP
	var half := 0.4 if framed else 0.33
	if framed:
		box(at.x - 0.46, at.y - 0.8, 0.92, 1.66, Look.LOG_DARK, Look.INK)
	box(at.x - half, at.y - 0.7, half * 2.0, 1.48, Look.CREAM if framed else Look.TIMBER, Look.INK, 0.03)
	box(at.x - half * 0.7, at.y - 0.64, half * 1.4, 0.34, Color.WHITE, Look.CREAM_DIM, 0.03)
	if asleep:
		Figure.draw_head(self, sleeper, at + Vector2(0.0, -0.42), 0.0, false, true)
	var fold := at.y + (-0.22 + sin(_time * 1.8) * 0.02 if asleep else 0.16)
	var blanket := Look.CREAM_DIM if sleeper == null else Look.COATS[sleeper.coat]
	box(at.x - half - 0.02, fold, half * 2.0 + 0.04, at.y + 0.78 - fold, blanket, Look.INK, 0.03)
	box(at.x - half - 0.02, fold, half * 2.0 + 0.04, 0.14, blanket.lerp(Color.WHITE, 0.5), Look.INK, 0.03)
