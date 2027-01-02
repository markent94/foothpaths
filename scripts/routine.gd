class_name Routine
extends Object
## How helpers spend their day: they look after the chore you gave them, bring home what they gathered, sit down together in
## the evening, and go to bed. If the dark gets to them at night, they hide in your house until morning.

const SPEED := 2.7
const EXTRA_ROOM := 2  # how many more pieces they carry once they feel at home
const BEDROLL_REST := 0.6  # the most that a night on the ground gives; a bed gives all of it


## One moment of a helper's day.
static func step(world: World, p: Person, dt: float) -> void:
	world.step_needs(p, dt)
	if p.route_layout != world.ways.layout:
		p.barred.clear()
	if not p.met and world.you.doing != World.Doing.ASLEEP and p.pos.distance_to(world.you.pos) < 3.0:
		p.met = true
		world.said.emit(p, p.hello)
	if p.doing in [World.Doing.WALKING, World.Doing.WORKING]:
		p.rest = maxf(0.0, p.rest - dt / World.AWAKE_SECONDS)
	if world.phase() != World.Phase.DUSK:
		p.spot = null
	if world.phase() == World.Phase.NIGHT:
		if p.is_scared:
			if _go(world, p, world.refuge(p), dt, 0.1) or _is_stuck(p):
				p.doing = World.Doing.SITTING
				p.face = Vector2.DOWN
			return
		if p.doing == World.Doing.ASLEEP:
			if p.bed != null or p.sleeps_out or p.rest < BEDROLL_REST:
				p.rest = minf(1.0, p.rest + dt / World.SLEEP_SECONDS)
			return
		if _drop_off(world, p) != null:
			_deliver(world, p, dt)
		elif _go(world, p, world.bedside(p), dt, 0.1):
			p.doing = World.Doing.ASLEEP
			p.pos = p.lies_at()
		elif _is_stuck(p):  # they lie down where they are
			p.bed = null
			p.camp = p.pos
		return
	if p.doing == World.Doing.ASLEEP:
		p.doing = World.Doing.STANDING
		p.pos = world.bedside(p)
		world.rooms.share(world)
	if _drop_off(world, p) != null and (p.pack.gathered() >= p.pack.slots.size() or world.phase() == World.Phase.DUSK):
		_deliver(world, p, dt)
	elif world.phase() == World.Phase.DUSK:
		_unwind(world, p, dt)
	elif p.chore < 0:
		_sit_down(world, p, dt)
	else:
		_gather(world, p, dt)


# In the evening people go to a pastime, or sit by the fire if there is none for them.
static func _unwind(world: World, p: Person, dt: float) -> void:
	world.evenings.choose(world, p)
	if p.spot == null:
		_sit_down(world, p, dt)
	elif _go(world, p, world.evenings.seat(p.spot, p.chair), dt, 0.1):
		p.doing = World.Doing.PLAYING
		p.face = p.pos.direction_to(p.spot.centre())
		world.evenings.enjoy(world, p, dt)
		if not p.settled and p.spot.item == p.loves and p.joy > 0.2 and world.you.doing == World.Doing.PLAYING and world.you.spot == p.spot:
			_open_up(world, p)
	elif _is_stuck(p):
		p.barred.append(p.spot)


# You have sat down with them at what they love: they tell you about it, and from now on this is their home.
static func _open_up(world: World, p: Person) -> void:
	p.settled = true
	for n in EXTRA_ROOM:
		p.pack.slots.append(Pack.EMPTY)
	world.said.emit(p, Items.story[p.loves])
	world.told.emit("%s feels at home here now, and will carry more." % p.name)


# By the fire, or as close to it as they can get.
static func _sit_down(world: World, p: Person, dt: float) -> void:
	if p.doing == World.Doing.SITTING and p.route_layout == world.ways.layout and p.route_to == _seat(world, p):
		return
	if _go(world, p, _seat(world, p), dt, 0.1) or _is_stuck(p):
		p.doing = World.Doing.SITTING
		var fire := world.home_fire()
		p.face = p.pos.direction_to((fire if fire != null else world.stores).centre())


# Where someone sits in the evening: around the fire, each on their own side of it.
static func _seat(world: World, p: Person) -> Vector2:
	var fire := world.home_fire()
	var around := fire if fire != null else world.stores
	for k in 8:
		var at := around.centre() + Vector2.from_angle(world.helpers.find(p) * 2.1 + k * TAU / 8.0) * 1.3
		if not world.ways.is_solid(Vector2i(at.floor())):
			return at
	return world.bedside(p)


static func _gather(world: World, p: Person, dt: float) -> void:
	if p.goal == null or not world.usable(p.goal) or World.SOURCE[p.goal.kind] != p.chore:
		p.goal = _find_source(world, p)
		p.work = 0.0
	if p.goal == null or p.pack.room_for(p.chore) < 0:
		if _drop_off(world, p) != null:
			_deliver(world, p, dt)
		else:
			_sit_down(world, p, dt)
	elif _go(world, p, p.goal.centre(), dt, 1.1) and world.work_on(p, p.goal, dt):
		p.doing = World.Doing.WORKING
	elif _is_stuck(p):
		p.barred.append(p.goal)
		p.goal = null


# The handiest source for their chore: close to them and to the stores, out of the woods, and not someone else's.
static func _find_source(world: World, p: Person) -> Thing:
	var best: Thing = null
	var closest := INF
	for thing in world.sources:
		if World.SOURCE[thing.kind] != p.chore or not world.usable(thing) or thing in p.barred or thing.tile.x > World.GLOOM_FROM - 2.0:
			continue
		var trek := thing.centre().distance_to(p.pos) + thing.centre().distance_to(world.stores.centre())
		if trek >= closest or (thing.kind != World.Kind.POND and world.helpers.any(func(o: Person) -> bool: return o != p and o.goal == thing)):
			continue
		closest = trek
		best = thing
	return best


# Where someone takes what they carry: wood to a fire that has room for it first, and everything else to the stores. Null if
# they carry nothing, or found no way there.
static func _drop_off(world: World, p: Person) -> Thing:
	var fire := world.home_fire()
	if p.pack.count(World.Item.WOOD) > 0 and fire != null and fire.stock < World.FIRE_HOLDS and not fire in p.barred:
		return fire
	return world.stores if p.pack.gathered() > 0 and not world.stores in p.barred else null


static func _deliver(world: World, p: Person, dt: float) -> void:
	var to := _drop_off(world, p)
	if _go(world, p, to.centre(), dt, 1.1):
		if to == world.stores:
			p.doing = World.Doing.STANDING
			p.work = 0.0
			world.unload(p)
		elif world.work_on(p, to, dt):
			p.doing = World.Doing.WORKING
	elif _is_stuck(p):
		p.barred.append(to)


# Walks a helper toward a point. Returns true once within reach of it, or next to it with no way to get closer.
static func _go(world: World, p: Person, at: Vector2, dt: float, reach: float) -> bool:
	if p.route_to != at or p.route_layout != world.ways.layout:
		p.route = world.ways.route(p.pos, at)
		p.route_to = at
		p.route_layout = world.ways.layout
	if p.pos.distance_to(at) <= reach or (p.route.is_empty() and p.pos.distance_to(at) < World.NEXT_TO):
		p.face = p.pos.direction_to(at) if p.pos.distance_to(at) > 0.2 else p.face
		return true
	p.work = 0.0
	if p.route.is_empty():
		p.doing = World.Doing.STANDING
		return false
	p.doing = World.Doing.WALKING
	p.face = p.pos.direction_to(p.route[0])
	var stride := SPEED * world.pace(p) * dt
	world.ways.tread(p.pos, stride)
	p.pos = p.pos.move_toward(p.route[0], stride)
	if p.pos == p.route[0]:
		p.route.remove_at(0)
	return false


# Whether there is no way to where they want to go, as far as they have got.
static func _is_stuck(p: Person) -> bool:
	return p.route.is_empty() and p.doing == World.Doing.STANDING and p.pos.distance_to(p.route_to) >= World.NEXT_TO
