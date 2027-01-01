class_name Murks
extends RefCounted
## The shy things that live in the dark. They gather around you and never step into the light.

const MOST := 7
const EVERY := 1.1  # between one murk gathering and the next
const SPEED := 3.1
const SIGHT := 9.0
const REACH := 0.55


class Murk:
	var id: int
	var pos: Vector2
	var presence := 0.0  # 0..1: how far it has gathered out of the dark
	var leaving := false


var all: Array[Murk] = []

var _next_in := 0.0  # until another one gathers
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator) -> void:
	_rng = rng


func step(world: World, dt: float) -> void:
	_next_in = maxf(0.0, _next_in - dt)
	if _next_in == 0.0 and all.size() < MOST:
		_next_in = EVERY
		_gather(world)
	for i in range(all.size() - 1, -1, -1):
		var m := all[i]
		var stays := world.is_dark(m.pos) and not m.leaving and not world.is_lit(m.pos) and m.pos.distance_to(world.you.pos) < 20.0
		m.presence = move_toward(m.presence, 1.0 if stays else 0.0, dt * (0.8 if stays else 1.5))
		if m.presence == 0.0 and not stays:
			all.remove_at(i)
		else:
			_step_murk(world, m, dt)


# They gather around wherever you are, out of the light and never close by.
func _gather(world: World) -> void:
	for tries in 10:
		var at := world.you.pos + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(7.0, 12.0)
		if not Rect2(0, 0, World.W, World.H).has_point(at) or not world.is_dark(at) or world.is_lit(at):
			continue
		var m := Murk.new()
		m.id = _rng.randi_range(0, 999)
		m.pos = at
		all.append(m)
		return


func _step_murk(world: World, m: Murk, dt: float) -> void:
	var light := _nearest_light(world, m.pos)
	var gap := _light_gap(m.pos, light)
	var away := Vector2(light.x, light.y).direction_to(m.pos)
	var going := Vector2.ZERO
	var apart := m.pos.distance_to(world.you.pos)
	if not m.leaving and world.you.doing != World.Doing.ASLEEP and apart < SIGHT and world.is_dark(world.you.pos) and not world.is_lit(world.you.pos):
		going = m.pos.direction_to(world.you.pos) * SPEED
		if gap < 0.3 and going.dot(away) < 0.0:
			going -= away * going.dot(away)  # slide along the edge of the light instead of entering it
		if m.presence == 1.0 and apart < REACH:
			for other in all:
				other.leaving = true
			world.fall()
	else:
		# Nobody to chase: circle the nearest light at arm's length, looking in.
		var margin := 0.6 + 0.5 * (m.id % 3)
		going = away.orthogonal() * (0.6 if m.id % 2 == 0 else -0.6)
		if gap > margin + 0.3:
			going -= away * 1.6
		elif gap < margin:
			going += away * 3.4
	m.pos += going * dt


func _nearest_light(world: World, at: Vector2) -> Vector3:
	var best := Vector3.ZERO if world.lights.is_empty() else world.lights[0]
	for l in world.lights:
		if _light_gap(at, l) < _light_gap(at, best):
			best = l
	return best


func _light_gap(at: Vector2, light: Vector3) -> float:
	return at.distance_to(Vector2(light.x, light.y)) - light.z
