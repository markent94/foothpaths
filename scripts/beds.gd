class_name Beds
extends Sketch
## Beds and bedrolls, with whoever is asleep in them.

var _world: World
var _time := 0.0


func _init(world: World) -> void:
	_world = world


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for bed in _world.rooms.beds:
		_draw_bed(bed.centre(), _world.rooms.sleeper(_world, bed), true)
	for p: Person in _world.helpers + [_world.you]:
		if p.bed == null and (p != _world.you or p.doing == World.Doing.ASLEEP):
			_draw_bed(p.camp + Vector2(0.0, 0.1), p, false)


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
