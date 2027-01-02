class_name Murks
extends RefCounted
## The shy things that live in the dark. They gather around you, and at night around anyone who is out in the dark. They
## never step into the light.

const MOST := 7
const EVERY := 1.1  # between one murk gathering and the next
const SPEED := 3.1
const SIGHT := 9.0
const SHY := 5.0  # seconds that a helper is out in the dark before they dare to go there; you get no such start
const STRAYS := 20.0  # how far from everyone they vanish again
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
	var out := _out_in_the_dark(world, dt)
	_next_in = maxf(0.0, _next_in - dt)
	if _next_in == 0.0 and all.size() < MOST:
		_next_in = EVERY
		_gather(world, ([world.you] + out)[_rng.randi_range(0, out.size())])
	for i in range(all.size() - 1, -1, -1):
		var m := all[i]
		var stays := world.is_dark(m.pos) and not m.leaving and not world.is_lit(m.pos) and ([world.you] + out).any(func(p: Person) -> bool: return m.pos.distance_to(p.pos) < STRAYS)
		m.presence = move_toward(m.presence, 1.0 if stays else 0.0, dt * (0.8 if stays else 1.5))
		if m.presence == 0.0 and not stays:
			all.remove_at(i)
		else:
			_step_murk(world, m, out, dt)


# Everyone they can get to. Sleepers are not safe, but whoever had a fright tonight already is, and so are you in your bed.
func _out_in_the_dark(world: World, dt: float) -> Array[Person]:
	var out: Array[Person] = []
	for p: Person in world.helpers + [world.you]:
		if world.is_dark(p.pos) and not world.is_lit(p.pos) and not p.is_scared and not (p == world.you and p.doing == World.Doing.ASLEEP):
			p.in_the_dark += dt
			out.append(p)
		else:
			p.in_the_dark = 0.0
	return out


# They gather around someone, out of the light and never close by.
func _gather(world: World, around: Person) -> void:
	for tries in 10:
		var at := around.pos + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(7.0, 12.0)
		if not Rect2(0, 0, World.W, World.H).has_point(at) or not world.is_dark(at) or world.is_lit(at):
			continue
		var m := Murk.new()
		m.id = _rng.randi_range(0, 999)
		m.pos = at
		all.append(m)
		return


func _step_murk(world: World, m: Murk, out: Array[Person], dt: float) -> void:
	var light := _nearest_light(world, m.pos)
	var gap := _light_gap(m.pos, light)
	var away := Vector2(light.x, light.y).direction_to(m.pos)
	var going := Vector2.ZERO
	var prey: Person = null
	var apart := SIGHT
	for p in out:
		if m.pos.distance_to(p.pos) < apart and (p == world.you or p.in_the_dark > SHY):
			apart = m.pos.distance_to(p.pos)
			prey = p
	if not m.leaving and prey != null:
		going = m.pos.direction_to(prey.pos) * SPEED
		if gap < 0.3 and going.dot(away) < 0.0:
			going -= away * going.dot(away)  # slide along the edge of the light instead of entering it
		if m.presence == 1.0 and apart < REACH:
			for other in all:
				other.leaving = true
			if prey == world.you:
				world.fall()
			else:
				world.scare(prey)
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
