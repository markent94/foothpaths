extends SceneTree
## Checks of the valley's rules, played through the same controls a person uses: walking, holding the
## use key and pressing it. Run from the project folder, all parts or only the ones named:
##   godot --headless --path . -s tests/test_world.gd [-- layout chores ...]

const DT := 1.0 / 30.0
const Item := World.Item
const Kind := World.Kind
const Make := World.Make
const Doing := World.Doing

var _failed := 0
var _passed := 0
var _news := PackedStringArray()


func _initialize() -> void:
	var parts := {
		"layout": _test_layout, "chores": _test_chores, "walking": _test_walking, "sleep": _test_sleep,
		"stranger": _test_stranger, "helpers": _test_helpers, "building": _test_building,
		"dark": _test_dark, "rescue": _test_rescue, "month": _test_month,
	}
	var wanted := OS.get_cmdline_user_args()
	for part: String in parts:
		if wanted.is_empty() or wanted.has(part):
			print("-- ", part)
			parts[part].call()
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAILED: ", what)


# ---- playing ----

func _new(map_seed: int) -> World:
	var world := World.new(map_seed)
	_news.clear()
	world.told.connect(func(text: String) -> void: _news.append(text))
	return world


func _advance(world: World, seconds: float) -> void:
	for i in roundi(seconds / DT):
		world.step(DT)


func _advance_until(world: World, done: Callable, limit: float) -> bool:
	for i in roundi(limit / DT):
		if done.call():
			return true
		world.step(DT)
	return done.call()


## Jumps to a moment of the current or next day without playing what lies between.
func _skip_to(world: World, moment: float) -> void:
	var now := fposmod(world.time, World.CYCLE)
	world.time += moment - now if moment >= now else World.CYCLE - now + moment


## Walks you somewhere with the movement keys. Returns false if you get stuck or do not make it.
func _walk(world: World, to: Vector2, reach := 0.3, limit := 60.0) -> bool:
	var way := world.route(world.you.pos, to)
	var left := limit
	while left > 0.0 and world.you.doing != Doing.ASLEEP:
		if world.you.pos.distance_to(to) <= reach or way.is_empty():
			break
		if world.you.pos.distance_to(way[0]) < 0.15:
			way.remove_at(0)
			continue
		world.heading = world.you.pos.direction_to(way[0])
		world.step(DT)
		left -= DT
	world.heading = Vector2.ZERO
	return world.you.pos.distance_to(to) <= maxf(reach, World.REACH)


func _nearest(world: World, kind: int) -> World.Thing:
	var best: World.Thing = null
	for tile: Vector2i in world.things:
		var thing: World.Thing = world.things[tile]
		if thing.kind != kind or (World.YIELD.has(kind) and thing.stock == 0) or tile.x > World.GLOOM_FROM - 2:
			continue
		if best == null or thing.centre().distance_to(world.you.pos) < best.centre().distance_to(world.you.pos):
			best = thing
	return best


## Gathers by hand until your pack holds this many of what a kind of thing gives.
func _gather(world: World, kind: int, count: int) -> bool:
	var item: int = World.SOURCE[kind]
	for tries in 12:
		if world.you.pack[item] >= count:
			return true
		var thing := _nearest(world, kind)
		if thing == null or not _walk(world, thing.centre(), 1.0):
			return false
		world.you.face = world.you.pos.direction_to(thing.centre())
		world.using = true
		_advance_until(world, func() -> bool: return world.you.pack[item] >= count or (World.YIELD.has(kind) and thing.stock == 0), 12.0)
		world.using = false
	return world.you.pack[item] >= count


func _store_all(world: World) -> void:
	_walk(world, world.stores.centre(), 1.0)
	world.you.face = world.you.pos.direction_to(world.stores.centre())
	world.use()


func _press_at(world: World, at: Vector2, reach := 1.0) -> void:
	_walk(world, at, reach)
	world.you.face = world.you.pos.direction_to(at)
	world.use()


## Walks up to someone and presses the use key: to hand over a tool if you have one, or else to talk.
func _press_on(world: World, p: World.Person) -> void:
	for tries in 5:
		_walk(world, p.pos, 0.9)
		world.you.face = world.you.pos.direction_to(p.pos)
		if world.target() == p:
			world.use()
			return
	_check("you can get at %s" % p.name, false)


func _go_to_bed(world: World) -> void:
	_walk(world, world.you.home.beside_bed(), 0.2)
	world.you.face = world.you.pos.direction_to(world.you.home.bed())
	world.use()


func _sleep(world: World) -> bool:
	_go_to_bed(world)
	var slept := world.you.doing == Doing.ASLEEP
	_advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 300.0)
	return slept


func _give(world: World, wood: int, stone := 0) -> void:
	world.store[Item.WOOD] += wood
	world.store[Item.STONE] += stone


## A fed fire in the yard, as if you had built it.
func _fire(world: World, wood := World.FIRE_HOLDS) -> World.Thing:
	_give(world, 5)
	_walk(world, Vector2(15.5, 22.5), 0.2)
	world.you.face = Vector2.RIGHT
	_check("a fire can be built in the yard", world.build(Make.FIRE))
	world.fires[-1].stock = wood
	return world.fires[-1]


## A village with a fire and the first stranger in it, on the morning of day 2.
func _with_helper(map_seed: int) -> World:
	var world := _new(map_seed)
	_fire(world)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("the stranger is there in the morning", world.helpers.size() == 1)
	return world


# ---- the checks ----

func _test_layout() -> void:
	var reachable := true
	var enough := true
	var wander := Vector2(INF, 0.0)
	for map_seed in 60:
		var world := World.new(map_seed)
		for kind: int in [Kind.TREE, Kind.BUSH, Kind.ROCK, Kind.POND]:
			var found := 0
			for tile: Vector2i in world.things:
				if world.things[tile].kind == kind and tile.x < World.GLOOM_FROM:
					found += 1
			enough = enough and found >= 6
			var close := _nearest(world, kind)
			var way := world.route(world.you.pos, close.centre())
			reachable = reachable and way[-1].distance_to(close.centre()) < World.REACH
		var way := world.route(world.you.pos, world.hideout)
		reachable = reachable and way[-1].distance_to(world.hideout) < 0.5
		var long := world.you.pos.distance_to(way[0])
		for k in way.size() - 1:
			long += way[k].distance_to(way[k + 1])
		wander = Vector2(minf(wander.x, long), maxf(wander.y, long))
	_check("every map has at least 6 of each source in the meadow", enough)
	_check("sources and the lost one can be walked to on 60 maps", reachable)
	print("   way to the lost one: %.0f to %.0f tiles" % [wander.x, wander.y])
	var one := World.new(3)
	var other := World.new(3)
	_check("the same seed gives the same valley", one.things.keys() == other.things.keys() and one.hideout == other.hideout)


func _test_chores() -> void:
	var world := _new(1)
	_check("you chop wood by holding the key", _gather(world, Kind.TREE, 5))
	_check("a tree that gave everything is a stump", world._growing.size() >= 1)
	_check("building counts your pack", world.can_make(Make.FIRE))
	_store_all(world)
	_check("the stores take everything", world.you.carried() == 0 and world.store[Item.WOOD] == 5)
	_check("you pick berries", _gather(world, Kind.BUSH, 3))
	_check("you break stone", _gather(world, Kind.ROCK, 2))
	_check("you draw water", _gather(world, Kind.POND, 3))
	_check("your pack holds 8", world.you.carried() == 8)
	world.using = true
	_advance(world, 3.0)
	world.using = false
	_check("a full pack takes no more", world.you.carried() <= 8)
	_check("a full pack says so", world.prompt(world.target())[0] == "Your pack is full" or world.you.carried() < 8)

	world = _new(2)
	var tree := _nearest(world, Kind.TREE)
	_gather(world, Kind.TREE, 3)
	_check("the tree is used up", tree.stock == 0)
	_advance(world, World.REGROW[Kind.TREE] + 1.0)
	_check("and grows back", tree.stock == 3)

	world = _new(2)
	_walk(world, Vector2(25, 28))
	_advance(world, 110.0)
	_check("away from home you eat only from your pack", world.you.needs[Item.FOOD] < World.MEAL_AT and world.store[Item.FOOD] == 3)
	world.you.pack[Item.FOOD] = 2
	_advance(world, 1.0)
	_check("you eat what you carry", world.you.pack[Item.FOOD] < 2 and world.you.needs[Item.FOOD] > World.MEAL_AT)
	world.you.pack[Item.FOOD] = 0
	world.you.needs[Item.FOOD] = 0.05
	_advance(world, 20.0)
	_check("going without slows you but does not kill you", world.you.weak() and world.you.needs[Item.FOOD] == 0.0)


func _test_walking() -> void:
	var world := _new(1)
	var home := Rect2(world.you.home.tile, World.HOUSE_SIZE)
	var inside := home.grow(-World.WALL_THICK)
	world.you.pos = Vector2(13.5, 20.5)
	world.heading = Vector2.UP
	_advance(world, 2.0)
	_check("you can walk in through your door", inside.has_point(world.you.pos))
	_check("right up to the far wall", world.you.pos.y < home.position.y + World.WALL_THICK + World.BODY + 0.05)
	var held := true
	for start: Vector2 in [home.get_center(), home.position - Vector2(0.5, 0.5), home.end + Vector2(0.5, 0.5), home.position + Vector2(-0.5, 2.0), home.position + Vector2(5.5, 2.0), home.position + Vector2(1.0, -0.5)]:
		for k in 48:
			world.time = 0.0
			world.you.pos = start
			world.heading = Vector2.from_angle(k * TAU / 48.0)
			var was_in := inside.has_point(start)
			for i in 40:
				world.step(0.05)
				var is_in := inside.has_point(world.you.pos)
				if is_in != was_in and absf(world.you.pos.x - home.get_center().x) > 0.5:
					held = false
				was_in = is_in
	_check("but never through a wall, in or out", held)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var clean := true
	for k in 4:
		world = _new(k)
		world.lantern = true
		for leg in 120:
			world.oil = 1.0
			world.heading = Vector2.from_angle(rng.randf_range(0.0, TAU))
			for i in 30:
				world.step(DT)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var tile := Vector2i(world.you.pos.floor()) + Vector2i(dx, dy)
						if world.is_solid(tile) and world._push(world.you.pos, tile).length() > 0.2:
							clean = false
	_check("you never end up inside a tree, wall, rock or the pond", clean)
	world = _new(1)
	var path := world.you.pos
	world.heading = Vector2.RIGHT
	_advance(world, 1.0)
	_check("you walk 4 tiles a second, a little more on a trail", world.you.pos.x - path.x > 3.9 and world.you.pos.x - path.x < 5.3)


func _test_sleep() -> void:
	var world := _new(1)
	_go_to_bed(world)
	_check("you cannot go to bed fresh in the morning", world.you.doing != Doing.ASLEEP)
	_skip_to(world, World.DAY_SECONDS + 5.0)
	_check("you can sleep once it is dusk", _sleep(world))
	_check("you wake up on the next morning", world.day() == 2 and world.phase() == World.Phase.DAY)
	_check("rested, and beside your bed", world.you.rest == 1.0 and world.you.pos.distance_to(world.you.home.bed()) < 1.2)
	_check("a night at home is safe", world.falls == 0)
	_check("the new day is announced", _news.has("Day 2"))
	_check("you can walk out again", _walk(world, Vector2(15.5, 21.5)))


func _test_stranger() -> void:
	var world := _new(1)
	_advance(world, 0.1)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("nobody comes without a fire", world.helpers.is_empty())

	world = _new(1)
	_fire(world, 0)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("nobody comes to embers", world.helpers.is_empty())

	world = _new(1)
	var fire := _fire(world)
	_check("nobody comes by day", not _advance_until(world, func() -> bool: return not world.helpers.is_empty(), 60.0))
	_check("a fire keeps its wood by day", fire.stock == World.FIRE_HOLDS)
	_skip_to(world, World.DAY_SECONDS)
	_check("the first stranger comes at dusk", _advance_until(world, func() -> bool: return not world.helpers.is_empty(), 15.0))
	var p := world.helpers[0]
	_check("they sit down by the fire before night", _advance_until(world, func() -> bool: return p.doing == Doing.SITTING, 20.0))
	_check("inside its light", p.pos.distance_to(fire.centre()) < 2.0)
	_check("they greet you", _advance_until(world, func() -> bool: return p.met, 5.0))
	_check("they go to sleep at night", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 40.0))
	_check("on a bedroll that even embers light", p.home == null and p.camp.distance_to(fire.centre()) < 3.5 and world.is_lit(p.camp))
	_sleep(world)
	_check("the fire lasts until morning", fire.stock >= 0 and world.falls == 0)
	_check("only one comes", world.helpers.size() == 1)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("and nobody the next night either", world.helpers.size() == 1)


func _test_helpers() -> void:
	for item in World.ITEM_NAMES.size():
		var world := _with_helper(10 + item)
		var p := world.helpers[0]
		_press_on(world, p)
		_check("without a tool to give you talk", p.tool < 0 and p.met)
		_give(world, 10, 10)
		world.craft(World.MAKE_TOOL.find_key(item))
		_check("a tool is made from the stores", world.tools == [item])
		_press_on(world, p)
		_check("handing it over", p.tool == item and world.tools.is_empty())
		world.fires[0].stock = 0
		var before := world.store[item]
		_advance(world, 120.0)
		var brought := world.store[item] - before + (world.fires[0].stock if item == Item.WOOD else 0)
		print("   %s brings %d %s in 120 s (knack: %s)" % [p.name, brought, World.ITEM_NAMES[item], World.ITEM_NAMES[p.knack]])
		_check("they bring %s home" % World.ITEM_NAMES[item], brought >= 4)
		if item == Item.WOOD:
			_check("and keep the fire fed", world.fires[0].stock == World.FIRE_HOLDS)
		_check("they stay out of the woods", p.pos.x < World.GLOOM_FROM)

	var world := _with_helper(20)
	var p := world.helpers[0]
	_give(world, 20, 10)
	world.craft(Make.AXE)
	world.craft(Make.BUCKET)
	_check("the newest tool is offered first", world.offer() == Item.WATER)
	world.offered += 1
	_check("and you can switch", world.offer() == Item.WOOD)
	_press_on(world, p)
	_check("they take the one you offer", p.tool == Item.WOOD)
	_advance(world, 5.0)
	_press_on(world, p)
	_check("a second tool is swapped for the first", p.tool == Item.WATER and world.tools == [Item.WOOD])
	_skip_to(world, World.DAY_SECONDS - 1.0)
	_check("they come to the fire at dusk", _advance_until(world, func() -> bool: return p.doing == Doing.SITTING, 21.0))
	_check("with empty hands", p.carried() == 0)


func _test_building() -> void:
	var world := _with_helper(4)
	var p := world.helpers[0]
	_check("no house without the materials", not world.can_make(Make.HOUSE))
	_give(world, 24, 12)
	_walk(world, Vector2(20.5, 26.5), 0.3)
	var built := false
	for facing: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		world.you.face = facing
		if not built and world.fits(Make.HOUSE, world.site(Make.HOUSE)):
			built = world.build(Make.HOUSE)
	_check("a house fits near home", built)
	_check("the camper moves in", p.home == world.houses[1])
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_check("and sleeps in its bed", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 40.0) and p.pos == p.home.bed())
	_check("you are not walled in", _walk(world, world.you.home.beside_bed(), 0.5))
	_check("nothing can be built on a doorstep", not world.fits(Make.FIRE, world.houses[1].doorstep()))
	_check("nor inside a house", not world.fits(Make.FIRE, world.houses[1].tile + Vector2i(2, 2)))
	var lantern := _new(4)
	_give(lantern, 10, 10)
	lantern.craft(Make.LANTERN)
	_check("one lantern is enough", lantern.lantern and not lantern.can_make(Make.LANTERN) and lantern.store[Item.WOOD] == 7)


func _test_dark() -> void:
	var world := _new(1)
	world.you.pack[Item.FOOD] = 2
	world.you.pos = Vector2(45.5, 20.5)
	_walk(world, world.hideout, 0.3, 40.0)
	_check("without a lantern the woods catch you, even by day", world.falls == 1)
	_check("you lose what you carried", world.you.carried() == 0)
	_check("you come round at home", world.you.pos == world.you.home.bed())
	_check("and get up again", _advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 300.0) and world.phase() == World.Phase.DAY)

	world = _new(1)
	world.lantern = true
	world.you.pos = Vector2(47.5, 20.5)
	var trespass := false
	var seen := 0
	while world.oil > 0.0 and world.time < 200.0:
		world.step(DT)
		for m in world.murks:
			seen = maxi(seen, world.murks.size())
			if m.pos.distance_to(world.you.pos) < world.lantern_light() * 0.8 and not m.leaving:
				trespass = true
	_check("murks gather around your lantern", seen >= 4)
	_check("but never come into its light", not trespass and world.falls == 0)
	_check("it burns for as long as it should", absf(world.time - World.LANTERN_SECONDS) < 1.0)
	_check("you are warned twice", _news.size() == 2)
	_check("once it is out they come", _advance_until(world, func() -> bool: return world.falls == 1, 10.0))

	world = _new(1)
	world.lantern = true
	world.oil = 0.0
	_advance(world, 1.0)
	_check("an empty lantern stays empty out in the yard", world.oil == 0.0)
	_walk(world, world.you.home.beside_bed(), 0.5)
	_advance(world, World.REFILL_SECONDS)
	_check("and fills up at home", world.oil == 1.0)
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS + 1.0)
	_advance(world, 30.0)
	_check("at home nothing catches you at night", world.falls == 0)


func _test_rescue() -> void:
	var made_it := 0
	var left := Vector2(1.0, 0.0)
	var slowest := 0.0
	for map_seed in 25:
		var world := _new(map_seed)
		world.lantern = true
		var start := world.time
		_walk(world, world.hideout, 1.0)
		if world.target() == world.lost:
			world.use()
		if not world.following:
			continue
		_walk(world, Vector2(20.5, 21.5), 0.5)
		if world.lost == null and world.helpers.size() == 1 and world.falls == 0:
			made_it += 1
			left = Vector2(minf(left.x, world.oil), maxf(left.y, world.oil))
			slowest = maxf(slowest, world.time - start)
	_check("the lost one can be brought home on 25 of 25 maps (%d)" % made_it, made_it == 25)
	print("   knowing the way: lantern %d%% to %d%% full at the end, slowest trip %.0f s" % [left.x * 100.0, left.y * 100.0, slowest])

	var world := _new(3)
	world.lantern = true
	_walk(world, world.hideout, 1.0)
	world.use()
	_check("they follow you", world.following)
	_walk(world, Vector2(50.5, 20.5), 0.5, 4.0)
	_check("and stay close", world.lost.pos.distance_to(world.you.pos) < 1.5)
	world.oil = 0.0
	_check("if the dark catches you on the way", _advance_until(world, func() -> bool: return world.falls == 1, 15.0))
	_check("they go back to their hiding place", not world.following and world.lost.pos == world.hideout)

	world = _new(3)
	world.lantern = true
	_fire(world)
	_walk(world, world.hideout, 1.0)
	world.use()
	_walk(world, Vector2(20.5, 21.5), 0.5)
	_check("once home they are one of your people", world.helpers.size() == 1 and world.helpers[0].name == "Cleo")
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("a stranger still finds the fire", world.helpers.size() == 2)
	_check("the two have different knacks", world.helpers[0].knack != world.helpers[1].knack)
	_check("and different bedrolls", world.helpers[0].camp != world.helpers[1].camp)


func _test_month() -> void:
	for map_seed in 3:
		var world := _with_helper(30 + map_seed)
		world.lantern = true
		_walk(world, world.hideout, 1.0)
		world.use()
		_walk(world, Vector2(20.5, 21.5), 0.5)
		_give(world, 20, 10)
		world.craft(Make.AXE)
		_press_on(world, world.helpers[0])
		world.craft(Make.BASKET)
		_press_on(world, world.helpers[1])
		_check("both have a job", world.helpers.all(func(p: World.Person) -> bool: return p.tool >= 0))
		var awake_late := 0
		for night in 30:
			_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS + 60.0)
			_advance(world, 1.0)
			_skip_to(world, 1.0)
			world.store[Item.WATER] = 9
			_advance(world, World.DAY_SECONDS + World.DUSK_SECONDS + 35.0)
			for p in world.helpers:
				if p.doing != Doing.ASLEEP:
					awake_late += 1
		_check("for a month they are all in bed at night (%d late)" % awake_late, awake_late == 0)
		_check("nobody goes hungry with one basket", world.helpers.all(func(p: World.Person) -> bool: return p.needs[Item.FOOD] > 0.0))
		print("   after a month: %d food, %d wood" % [world.store[Item.FOOD], world.store[Item.WOOD]])
