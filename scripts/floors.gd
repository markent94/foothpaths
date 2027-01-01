class_name Floors
extends Sketch
## What lies on the ground and under everyone's feet: the rooms inside houses, and bedrolls with
## whoever is asleep in them. Houses have no roof, so you look straight into the room.

var _world: World
var _time := 0.0


func _init(world: World) -> void:
	_world = world


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for house in _world.houses:
		_draw_room(house)
	for p in _world.helpers:
		if p.home == null:
			_draw_bed(p.camp + Vector2(0.0, 0.1), p, false)


func _draw_room(house: World.House) -> void:
	var from := Vector2(house.tile)
	var size := Vector2(World.HOUSE_SIZE)
	box(from.x + 0.3, from.y + 0.3, size.x - 0.6, size.y - 0.3, Look.FLOOR)
	for k in range(1, 9):
		line(from + Vector2(0.5, k * 0.45), from + Vector2(size.x - 0.5, k * 0.45), Color(Look.LOG_DARK, 0.3), 0.03)
	box(from.x + 2.15, from.y + 1.65, 1.5, 0.95, Look.RUG, Look.INK, 0.03)
	box(from.x + 2.27, from.y + 1.77, 1.26, 0.71, Color.TRANSPARENT, Look.CREAM, 0.03)

	# a table with a candle that burns in the dark
	var table := from + Vector2(3.5, 1.3)
	box(table.x - 0.38, table.y - 0.3, 0.76, 0.56, Look.LOG, Look.INK)
	disc(table + Vector2(0.0, -0.06), 0.13, Look.CREAM, Look.INK, 0.03)
	disc(table + Vector2(0.0, -0.06), 0.07, Look.CREAM_DIM if _world.phase() == World.Phase.DAY else Look.FLAME)

	_draw_bed(house.bed(), house.owner, true)
	var door := Vector2(house.door())
	box(door.x + 0.1, door.y + 0.35, 0.8, 0.45, Look.TIMBER, Look.LOG_DARK, 0.03)


# A bed, or a bedroll on the ground, its blanket in the sleeper's colour and folded back while it is empty.
func _draw_bed(at: Vector2, sleeper: World.Person, framed: bool) -> void:
	var asleep := sleeper != null and sleeper.doing == World.Doing.ASLEEP
	var half := 0.4 if framed else 0.33
	if framed:
		box(at.x - 0.46, at.y - 0.8, 0.92, 1.66, Look.LOG_DARK, Look.INK)
	box(at.x - half, at.y - 0.7, half * 2.0, 1.48, Look.CREAM if framed else Look.TIMBER, Look.INK, 0.03)
	box(at.x - half * 0.7, at.y - 0.64, half * 1.4, 0.34, Color.WHITE, Look.CREAM_DIM, 0.03)
	if asleep:
		disc(at + Vector2(0.0, -0.44), 0.2, Look.HAIR[sleeper.style])
		disc(at + Vector2(0.0, -0.39), 0.155, Look.SKIN)
		for side: float in [-0.06, 0.06]:
			line(at + Vector2(side - 0.03, -0.38), at + Vector2(side + 0.03, -0.38), Look.INK, 0.025)
	var fold := at.y + (-0.22 + sin(_time * 1.8) * 0.02 if asleep else 0.16)
	var blanket := Look.CREAM_DIM if sleeper == null else Look.COATS[sleeper.style]
	box(at.x - half - 0.02, fold, half * 2.0 + 0.04, at.y + 0.78 - fold, blanket, Look.INK, 0.03)
	box(at.x - half - 0.02, fold, half * 2.0 + 0.04, 0.14, blanket.lerp(Color.WHITE, 0.5), Look.INK, 0.03)
