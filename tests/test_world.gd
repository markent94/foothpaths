extends SceneTree
## Checks of the valley's rules, played through the same controls a person uses: walking, pressing and holding
## the use key, and pointing and clicking with the mouse. Run from the project folder, all parts or only the ones named:
##   godot --headless --path . -s tests/test_world.gd [-- layout chores ...]
## Much quicker is tests/run_all.gd, which runs the parts at the same time, and the scripted plays too.

const PARTS: Array[String] = ["layout", "items", "beacons", "finds", "night", "chores", "pack", "bench", "mouse", "walking", "sleep", "stranger", "helpers", "rooms",
	"beds", "stuck", "floors", "anyhow", "dark", "rescue", "folk", "tired", "evening", "rec", "crowd", "month1", "month2", "month3"]
const DT := 1.0 / 30.0
const Item := World.Item
const Kind := World.Kind
const Doing := World.Doing

var _failed := 0
var _passed := 0
var _lowest_oil := 1.0  # of your lantern, on the last walk
var _news := PackedStringArray()


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part in PARTS:
		if wanted.is_empty() or wanted.has(part):
			print("-- ", part)
			call("_test_" + part)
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


func _to_dusk(world: World) -> void:
	_skip_to(world, World.DAY_SECONDS - 0.5)
	_advance(world, 1.0)


## Walks you somewhere with the movement keys. Returns false if you get stuck or do not make it.
func _walk(world: World, to: Vector2, reach := 0.3, limit := 60.0) -> bool:
	_lowest_oil = world.oil
	var way := world.ways.route(world.you.pos, to)
	var left := limit
	while left > 0.0 and world.you.doing != Doing.ASLEEP:
		if world.you.pos.distance_to(to) <= reach or way.is_empty():
			break
		if world.you.pos.distance_to(way[0]) < 0.15:
			way.remove_at(0)
			continue
		world.heading = world.you.pos.direction_to(way[0])
		world.step(DT)
		_lowest_oil = minf(_lowest_oil, world.oil)
		left -= DT
	world.heading = Vector2.ZERO
	return world.you.pos.distance_to(to) <= maxf(reach, World.REACH)


func _nearest(world: World, kind: int) -> Thing:
	var best: Thing = null
	for tile: Vector2i in world.things:
		var thing: Thing = world.things[tile]
		if thing.kind != kind or (World.YIELD.has(kind) and thing.stock == 0) or tile.x > World.GLOOM_FROM - 2:
			continue
		if best == null or thing.centre().distance_to(world.you.pos) < best.centre().distance_to(world.you.pos):
			best = thing
	return best


## Gathers by hand until your pack holds this many of what a kind of thing gives.
func _gather(world: World, kind: int, count: int) -> bool:
	var item: int = World.SOURCE[kind]
	for tries in 12:
		if world.you.pack.count(item) >= count:
			return true
		var thing := _nearest(world, kind)
		if thing == null or not _walk(world, thing.centre(), 1.0):
			return false
		world.you.face = world.you.pos.direction_to(thing.centre())
		world.using = true
		_advance_until(world, func() -> bool: return world.you.pack.count(item) >= count or (World.YIELD.has(kind) and thing.stock == 0), 12.0)
		world.using = false
	return world.you.pack.count(item) >= count


func _store_all(world: World) -> void:
	_walk(world, world.stores.centre(), 1.0)
	world.you.face = world.you.pos.direction_to(world.stores.centre())
	world.use()


func _press_at(world: World, at: Vector2, reach := 1.0) -> void:
	_walk(world, at, reach)
	world.you.face = world.you.pos.direction_to(at)
	world.use()


## Moves the mouse to a place, clicks there and lets go again. Returns whether that used something.
func _click(world: World, at: Vector2) -> bool:
	world.building.aim = at
	world.building.is_aiming = true
	var used := world.click()
	world.building.let_go(world)
	world.building.is_aiming = false
	return used


func _right_click(world: World, at: Vector2) -> void:
	world.building.aim = at
	world.building.take_back(world)


## Draws walls with the button held down, from one tile to another.
func _draw(world: World, from: Vector2i, to: Vector2i) -> void:
	world.building.aim = Vector2(from) + World.MIDDLE
	world.click()
	world.building.aim = Vector2(to) + World.MIDDLE
	world.building.let_go(world)


## Walks up to someone and presses the use key: to give them the tool in your hand, or else to talk.
func _press_on(world: World, p: Person) -> void:
	for tries in 5:
		_walk(world, p.pos, 0.9)
		world.you.face = world.you.pos.direction_to(p.pos)
		if world.target() == p:
			world.use()
			return
	_check("you can get at %s" % p.name, false)


func _go_to_bed(world: World) -> void:
	_walk(world, world.bedside(world.you), 0.2)
	world.you.face = world.you.pos.direction_to(world.you.bed.centre())
	world.use()


func _sleep(world: World) -> bool:
	_go_to_bed(world)
	var slept := world.you.doing == Doing.ASLEEP
	_advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 300.0)
	return slept


func _give(world: World, wood: int, stone := 0) -> void:
	world.store[Item.WOOD] += wood
	world.store[Item.STONE] += stone


## Takes something you carry in your hand.
func _hold(world: World, item: int) -> void:
	for i in World.SLOTS:
		if world.you.pack.slots[i].x == item:
			world.hand = i


## A fed fire in the yard, made and set down by you.
func _fire(world: World, wood := World.FIRE_HOLDS) -> Thing:
	_give(world, 5)
	world.craft(Item.FIRE)
	_walk(world, Vector2(15.5, 22.5), 0.2)
	_click(world, Vector2(16.5, 22.5))
	_check("a fire can be set down in the yard", world.fires.size() == 1 and world.held() == -1)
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


## The north-west corner of open ground for a building of some size, with free tiles all around it, close to home.
func _plot(world: World, size: Vector2i, around := 1) -> Vector2i:
	var best := Vector2i.ZERO
	for y in range(4, 34):
		for x in range(4, 34):
			if best != Vector2i.ZERO and world.stores.centre().distance_to(Vector2(x, y)) >= world.stores.centre().distance_to(best):
				continue
			var open := true
			for ty in range(y - around, y + size.y + around):
				for tx in range(x - around, x + size.x + around):
					open = open and world.building.trouble(world, Item.FIRE, Vector2i(tx, ty)) == ""
			if open:
				best = Vector2i(x, y)
	_check("there is open ground", best != Vector2i.ZERO)
	return best


## Gets what it takes to make something, and makes it.
func _make(world: World, item: int) -> void:
	for material: int in Items.cost[item]:
		world.store[material] += Items.cost[item][material]
	world.craft(item)


## Walls in some ground the way a player does: standing in it, and drawing from one corner to the other.
func _wall_in(world: World, inside: Rect2i) -> void:
	_make(world, Item.WALL)
	while world.you.pack.count(Item.WALL) < (inside.size.x + inside.size.y) * 2 + 4:
		_make(world, Item.WALL)
	_hold(world, Item.WALL)
	_walk(world, Rect2(inside).get_center(), 0.1)
	_draw(world, inside.position - Vector2i.ONE, inside.end)


## Puts a door in the wall on the south side of some ground that you stand in.
func _put_in_door(world: World, inside: Rect2i) -> Thing:
	_make(world, Item.DOOR)
	_hold(world, Item.DOOR)
	var tile := Vector2i(inside.position.x + 1, inside.end.y)
	_click(world, Vector2(tile) + World.MIDDLE)
	return world.things.get(tile)


## Puts something on a tile, straight from the workbench.
func _place(world: World, kind: int, tile: Vector2i) -> Thing:
	var thing := world.add(kind, tile)
	world._after_building()
	return thing


## Walls all around one tile, so that nobody can get to what stands there.
func _fence(world: World, tile: Vector2i) -> void:
	var put_up: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not world.things.has(tile + Vector2i(x, y)):
				world.add(Kind.WALL, tile + Vector2i(x, y))
				put_up.append(tile + Vector2i(x, y))
	world.building._step_aside(world, put_up)
	world._after_building()


## A room that is ready to live in, put up in one go.
func _room(world: World, inside: Rect2i) -> void:
	for y in range(inside.position.y - 1, inside.end.y + 1):
		for x in range(inside.position.x - 1, inside.end.x + 1):
			if not inside.has_point(Vector2i(x, y)):
				world.add(Kind.DOOR if Vector2i(x, y) == Vector2i(inside.position.x + 1, inside.end.y) else Kind.WALL, Vector2i(x, y))
	world._after_building()


# ---- the checks ----

func _test_layout() -> void:
	var reachable := true
	var enough := true
	var wander := Vector2(INF, 0.0)
	var fewest := 99
	for map_seed in 60:
		var world := World.new(map_seed)
		for kind: int in [Kind.TREE, Kind.BUSH, Kind.ROCK, Kind.POND]:
			var found := 0
			for tile: Vector2i in world.things:
				if world.things[tile].kind == kind and tile.x < World.GLOOM_FROM:
					found += 1
			enough = enough and found >= 6
			var close := _nearest(world, kind)
			var way := world.ways.route(world.you.pos, close.centre())
			reachable = reachable and way[-1].distance_to(close.centre()) < World.REACH
		var way := world.ways.route(world.you.pos, world.hideout)
		reachable = reachable and way[-1].distance_to(world.hideout) < 0.5
		var long := world.you.pos.distance_to(way[0])
		for k in way.size() - 1:
			long += way[k].distance_to(way[k + 1])
		wander = Vector2(minf(wander.x, long), maxf(wander.y, long))
		for beacon in world.beacons:
			way = world.ways.route(world.you.pos, beacon.centre())
			reachable = reachable and way[-1].distance_to(beacon.centre()) < World.REACH
		enough = enough and world.beacons.size() == 3
		for find in world.trunks + world.glowcaps:
			way = world.ways.route(world.you.pos, find.centre())
			reachable = reachable and way[-1].distance_to(find.centre()) < World.REACH
		var inside := world.trunks.map(func(trunk: Thing) -> int: return trunk.holds)
		enough = enough and Items.keepsakes.all(func(item: int) -> bool: return inside.count(item) == 1) and world.glowcaps.size() >= 16
		fewest = mini(fewest, world.glowcaps.size())
	_check("every map has at least 6 of each source in the meadow, and in the woods 3 beacons, every keepsake and 16 glowcaps (%d)" % fewest, enough)
	_check("sources, beacons, trunks, glowcaps and the lost one can be walked to on 60 maps", reachable)
	print("   way to the lost one: %.0f to %.0f tiles" % [wander.x, wander.y])
	var one := World.new(3)
	var other := World.new(3)
	_check("the same seed gives the same valley", one.things.keys() == other.things.keys() and one.hideout == other.hideout)


# Every item is described in full, so that a new one cannot be left half done.
func _test_items() -> void:
	var fields := {
		"tool": ["tint", "seconds", "past"], "cost": [], "batch": ["cost"], "becomes": [], "girth": ["becomes"], "tip": ["becomes"], "is_small": ["becomes"], "is_keepsake": ["becomes", "girth", "tip"],
		"does": ["becomes", "girth", "tip", "wish", "story"], "is_floor": ["cost", "batch"],
		"tint": ["tool"], "seconds": ["tool"], "past": ["tool"], "wish": ["does"], "story": ["does"], "name": ["about"], "about": ["name"],
	}  # and what goes with each of them
	for item: int in Item.values():
		var entry: Dictionary = Items.ALL.get(item, {})
		var complete := entry.has("name") and ["tool", "cost", "is_small", "is_keepsake"].filter(func(field: String) -> bool: return entry.has(field)).size() == 1
		for field: String in entry:
			complete = complete and fields.has(field) and entry.has_all(fields[field])
		_check("%s is described in full" % Item.find_key(item), complete)
		_check("and it is made of what you gather", entry.get("cost", {}).keys().all(func(part: int) -> bool: return part in Items.materials))
	_check("no two items share a name", Items.name.values().all(func(called: String) -> bool: return Items.name.values().count(called) == 1))
	_check("there is a key for everything you can make", Workbench.KEYS.size() >= Items.cost.size())
	var world := World.new(4)
	for item: int in Items.becomes:
		_check("what stands there is the %s you set down" % Items.name[item], world.add(Items.becomes[item], Vector2i(20, 22)).item == item)
	_check("and a tree is not yours to take", _nearest(world, Kind.TREE).item == -1)


# The old beacons in the woods: lighting them, what their light is good for, and who it brings.
func _test_beacons() -> void:
	var made_it := {}  # with the lantern still burning
	for lit: bool in [true, false]:
		made_it[lit] = 0
		for map_seed in 12:
			var world := _new(map_seed)
			world.you.pack.add(Item.LANTERN)
			for beacon in world.beacons:
				beacon.is_lit = lit
			_walk(world, world.beacons[2].centre() + Vector2.DOWN, 0.5, 120.0)
			_walk(world, Vector2(20.5, 21.5), 0.5, 120.0)
			made_it[lit] += int(world.falls == 0 and world.oil > 0.0)
	print("   to the furthest beacon and back on one lantern: %d of 12 past lit beacons, %d of 12 past cold ones" % [made_it[true], made_it[false]])
	_check("lit beacons take you to the far end of the woods and back", made_it[true] == 12)
	_check("without them your lantern goes out on the way", made_it[false] == 0)

	# One beacon takes you to the next, but not past it. To look for it and come back, you want a good evening first.
	var steps := {"to the second, none lit": [0, 1, 0.0], "to the second, past the first": [1, 1, 0.0], "to the third, past the first only": [1, 2, 0.0], "to the third, past both": [2, 2, 0.0],
		"to the second and back": [1, 1, 0.0], "to the second and back after an evening": [1, 1, 1.0], "to the second and back after one in a rec room": [1, 1, Evenings.SNUG]}
	var arrived := {}
	for what: String in steps:
		arrived[what] = 0
		for map_seed in 12:
			var world := _new(map_seed)
			world.you.pack.add(Item.LANTERN)
			world.you.joy = steps[what][2]
			for k: int in steps[what][0]:
				world.beacons[k].is_lit = true
			var burning := [true]
			var way_there: Array[Vector2] = [world.beacons[steps[what][1]].centre() + Vector2.DOWN]
			if steps[what][0] > 0:  # you stop to fill up beside the last one that is lit
				way_there.push_front(world.beacons[steps[what][0] - 1].centre() + Vector2.DOWN)
			if what.contains("back"):
				way_there.append(way_there[0])
			for stop in way_there:
				_walk(world, stop, 0.5, 120.0)
				burning[0] = burning[0] and world.falls == 0 and _lowest_oil > 0.0
				if steps[what][0] > 0 and stop == way_there[0]:
					_advance(world, World.REFILL_SECONDS)
			arrived[what] += int(burning[0])
	print("   with the lantern still burning, of 12 maps: %s" % [arrived])
	_check("each beacon takes you to the next", arrived["to the second, past the first"] == 12 and arrived["to the third, past both"] == 12)
	_check("and not past it", arrived["to the second, none lit"] == 0 and arrived["to the third, past the first only"] == 0)
	_check("a good evening is what gets you there and back", arrived["to the second and back"] < 9 and arrived["to the second and back after an evening"] == 12)

	var world := _new(3)
	var beacon := world.beacons[0]
	var beside := beacon.centre() + Vector2(0.0, 1.0)
	world.you.pack.add(Item.LANTERN)
	_check("a cold beacon gives no light", not world.is_lit(beacon.centre() + Vector2(4.0, 0.0)))
	_walk(world, beside, 0.2)
	_click(world, beacon.centre())
	_check("and it stays cold without a log bundle", not beacon.is_lit and world.prompt(beacon) == ["Needs a log bundle", false])
	_make(world, Item.LOGS)
	_check("with one a click lights it", _click(world, beacon.centre()) and beacon.is_lit and world.you.pack.count(Item.LOGS) == 0)
	_check("once only", not world.usable(beacon))
	_make(world, Item.LOGS)
	_check("you carry one log bundle at a time", world.why_not(Item.LOGS) == World.ONLY_ONE[Item.LOGS])
	world.oil = 0.2
	_advance(world, 5.0)
	_check("it lights the clearing", world.is_lit(beacon.centre() + Vector2(7.0, 0.0)))
	_check("and fills your lantern", world.oil == 1.0)
	_right_click(world, beacon.centre())
	_check("it is not yours to take", world.things[beacon.tile] == beacon)
	world.you.pack.slots.fill(Pack.EMPTY)
	world.lost = null  # who has a little light of their own
	_advance(world, 40.0)
	_check("the murks keep away from you there, even without a lantern", world.falls == 0)
	_skip_to(world, World.DAY_SECONDS - 1.0)
	_advance(world, World.CYCLE)
	_check("it burns for good", beacon.is_lit and world.is_lit(beacon.centre() + Vector2(7.0, 0.0)))
	world.you.pos = world.beacons[1].centre() + Vector2(1.0, 1.0)
	_make(world, Item.AXE)
	_make(world, Item.LOGS)
	_check("beside a cold one they catch you", _advance_until(world, func() -> bool: return world.falls == 1, 40.0))
	_check("and you lose your log bundle, but not your axe", world.you.pack.count(Item.LOGS) == 0 and world.you.pack.count(Item.AXE) == 1 and _news[-1] == "The dark caught you. You lost your log bundle.")

	world = _with_helper(4)
	var lines: Array[String] = []
	world.said.connect(func(_who: Person, line: String) -> void: lines.append(line))
	for k in 2:
		world.beacons[k].is_lit = true
	world.fires[0].stock = World.FIRE_HOLDS
	_check("nobody comes by day, even to a beacon", not _advance_until(world, func() -> bool: return world.helpers.size() > 1, 60.0))
	_skip_to(world, World.DAY_SECONDS)
	_check("someone comes at dusk", _advance_until(world, func() -> bool: return world.helpers.size() == 2, 15.0))
	_check("because of the beacon", _news[-1] == "Someone has seen the beacon.")
	_walk(world, Vector2(17.5, 23.5), 0.3)
	_check("and tells you so", _advance_until(world, func() -> bool: return Folk.SEEN_BEACON in lines, 30.0))
	_sleep(world)
	_check("two beacons do not bring two people in one night", world.helpers.size() == 2)
	world.fires[0].stock = 0
	world.fires[0].burn = 0.0
	world.fires[0].glow = 0.0
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("without a fire at home they pass by", world.helpers.size() == 2)
	world.fires[0].stock = World.FIRE_HOLDS
	_skip_to(world, World.DAY_SECONDS)
	_advance(world, 10.0)
	_sleep(world)
	_check("the next one comes as soon as there is one", world.helpers.size() == 3)
	world.fires[0].stock = World.FIRE_HOLDS
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("and then it is one for every beacon", world.helpers.size() == 3)

	# What to do next, once there is nothing left to do at home.
	world = _with_helper(4)
	world.lost = null
	world.helpers[0].sleeps_out = true
	world.helpers[0].settled = true
	world.helpers[0].chore = Item.WOOD
	world.store = PackedInt32Array([20, 20, 20, 20])
	world.fires[0].stock = World.FIRE_HOLDS
	var inside := Rect2i(_plot(world, Vector2i(5, 6)) + Vector2i.ONE, Vector2i(3, 4))
	_room(world, inside)
	for down: int in [0, 2]:
		_place(world, Kind.DRUM, inside.position + Vector2i(1, down))
	world.lay(Item.PAVING, Vector2i(18, 21))
	world.you.pack.slots.fill(Pack.EMPTY)
	world.you.pack.add(Item.LANTERN)
	var home := world.you.pos
	var wanted := ["Make a log bundle", "Light an old beacon", "Find the next beacon", "Light the beacon", "A light in the woods", "An old beacon", "Light the next beacon", "Look for old trunks", "Everyone is home"]
	var shown := [Hints.next(world)[0]]
	world.you.pack.add(Item.LOGS)
	shown.append(Hints.next(world)[0])
	world.you.pos = Vector2(World.GLOOM_TO, 20.5)
	shown.append(Hints.next(world)[0])
	world.you.pos = world.beacons[0].centre() + Vector2(0.0, 1.0)
	shown.append(Hints.next(world)[0])
	world._light_beacon(world.beacons[0])
	shown.append(Hints.next(world)[0])
	world.you.pos = world.beacons[1].centre() + Vector2(0.0, 1.0)
	shown.append(Hints.next(world)[0])
	world.you.pos = home
	world.you.pack.add(Item.LOGS)
	shown.append(Hints.next(world)[0])
	for far_one in world.beacons.slice(1):
		far_one.is_lit = true
	shown.append(Hints.next(world)[0])
	for trunk in world.trunks:
		trunk.stock = 0
	shown.append(Hints.next(world)[0])
	_check("the hints take you from one beacon to the next: %s" % [shown], shown == wanted)


# What there is to find in the woods: trunks with keepsakes for a rec room, and glowcaps to put anywhere.
func _test_finds() -> void:
	var world := _new(3)
	var trunk := world.trunks[0]
	var keepsake := trunk.holds
	world.you.pack.add(Item.LANTERN)
	_walk(world, trunk.centre(), 1.2)
	for k in 7:
		world.you.pack.add([Item.AXE, Item.PICK][k % 2])
	_check("a trunk stays shut while your pack is full", world.prompt(trunk) == ["Your pack is full", false])
	_click(world, trunk.centre())
	_check("whatever you press", trunk.stock == 1)
	world.you.pack.slots[7] = Pack.EMPTY
	_check("a click opens it", _click(world, trunk.centre()) and world.held() == keepsake and trunk.stock == 0)
	_check("once", not world.usable(trunk))
	_check("by the light of the glowcaps there you are safe", world.is_lit(trunk.centre()))
	for glowcap: Thing in world.glowcaps.duplicate():
		world._take_away(glowcap)
	world.oil = 0.0
	_check("if the dark catches you", _advance_until(world, func() -> bool: return world.falls == 1, 30.0))
	_check("the keepsake is back in its trunk", trunk.stock == 1 and world.you.pack.count(keepsake) == 0 and world.you.pack.count(Item.AXE) == 3)
	_check("and you hear about it", _news[-1] == "The dark caught you. The %s is back in its trunk." % Items.name[keepsake])

	# What keepsakes are worth, and where.
	world = _with_helper(3)
	var inside := Rect2i(_plot(world, Vector2i(7, 8), 0) + Vector2i.ONE, Vector2i(5, 5))
	_room(world, inside)
	var table := _place(world, Kind.GAMES, inside.position + Vector2i(2, 0))
	var first: int = Items.becomes[Items.keepsakes[0]]
	_place(world, first, inside.position)
	_check("a keepsake changes nothing with one pastime in the room", world.evenings.comfort(world, table) == 1.0 and world.rooms.keepsakes_in_use() == 0)
	_place(world, Kind.DRUM, inside.position + Vector2i(2, 2))
	_check("in a rec room it makes evenings better", world.evenings.comfort(world, table) == Evenings.SNUG + Evenings.CHEER)
	_news.clear()
	var spots: Array[Vector2i] = [Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 4), Vector2i(0, 2), Vector2i(0, 4)]
	for k in spots.size():
		_place(world, Items.becomes[Items.keepsakes[k + 1]], inside.position + spots[k])
	_check("and so does every other one", world.evenings.comfort(world, table) == Evenings.SNUG + Evenings.CHEER * 6.0 and _news[-1] == "Evenings in here are even better now.")
	var outdoors := _place(world, Kind.DRUM, _plot(world, Vector2i(3, 2)) + Vector2i(1, 0))
	_place(world, first, outdoors.tile + Vector2i(0, -1))
	_check("outdoors it does not", world.evenings.comfort(world, outdoors) == 1.0)
	_skip_to(world, World.DAY_SECONDS)
	_walk(world, world.evenings.seat(table, 2), 0.4)
	world.building.is_aiming = false
	world.you.face = Vector2.UP
	_check("you can still sit down in there", world.target() == table)
	world.use()
	_advance(world, 45.0)
	_check("with all of them your lantern burns for 150 seconds", is_equal_approx(world.lantern_lasts(), 150.0))
	var p := world.helpers[0]
	p.joy = Evenings.SNUG
	var brisk := world.pace(p)
	p.joy = world.you.joy
	_check("but nobody runs around like mad", world.pace(p) == brisk)

	# Glowcaps.
	world = _new(3)
	world.you.pack.add(Item.LANTERN)
	var wild := world.glowcaps.duplicate().slice(0, 3)
	for glowcap: Thing in wild:
		world.you.pos = glowcap.centre() + Vector2(0.0, 0.6)
		_press_at(world, glowcap.centre())
	_check("you pick glowcaps with a click, and they share a slot", world.you.pack.count(Item.GLOWCAP) == 3 and world.you.pack.slots[1] == Vector2i(Item.GLOWCAP, 3))
	_check("they are gone from there", wild.all(func(glowcap: Thing) -> bool: return not world.things.has(glowcap.tile) and not world.glowcaps.has(glowcap)))
	world.you.pos = Vector2(26.5, 21.5)
	_check("the stores have no use for them", not world.usable(world.stores))
	_hold(world, Item.GLOWCAP)
	_click(world, Vector2(26.5, 21.5))
	var tile := Vector2i(26, 21)
	_check("you can set one down right where you stand", world.things.has(tile) and world.things[tile].item == Item.GLOWCAP and not world.ways.is_solid(tile))
	_check("and at home a click leaves it alone", not world.usable(world.things[tile]))
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	world.you.pack.remove(Item.LANTERN)
	_advance(world, 60.0)
	_check("in its light you are safe all night", world.falls == 0)
	world.you.pack.add(Item.LANTERN)
	world.oil = 0.5
	_advance(world, 5.0)
	_check("and your lantern rests", world.oil == 0.5)
	_right_click(world, Vector2(tile) + World.MIDDLE)
	_check("a right-click takes it back", not world.things.has(tile) and world.you.pack.count(Item.GLOWCAP) == 3)
	_advance(world, 5.0)
	_check("and then the lantern burns again", world.oil < 0.5)


# At night the dark goes for everyone who is out in it, not just for you.
func _test_night() -> void:
	var world := _new(4)
	_fire(world)
	_to_dusk(world)
	_sleep(world)
	var p := world.helpers[0]
	p.sleeps_out = true
	p.chore = Item.STONE
	var pace := world.pace(p)
	var fire := world.fires[0]
	_to_dusk(world)
	fire.stock = World.FIRE_HOLDS
	_sleep(world)
	_check("with a fire burning nobody gets scared", not p.is_scared and p.rest > 0.9)

	# The fire goes out.
	_walk(world, world.bedside(world.you), 0.2)
	_to_dusk(world)
	fire.stock = 0
	fire.burn = 0.0
	_advance(world, World.DUSK_SECONDS - 1.0)
	p.pack.add(Item.STONE)
	p.joy = 1.0
	p.barred.append(world.stores)
	_news.clear()
	_check("with the fire out the dark gets to them", _advance_until(world, func() -> bool: return p.is_scared, 30.0))
	_check("but not at once", world.phase_left() < World.NIGHT_SECONDS - Murks.SHY)
	_check("and you hear about it", _news.size() == 1 and _news[0] == "The dark scared %s, who ran to your house." % p.name)
	_check("they drop what they had, and the evening is forgotten", p.pack.gathered() == 0 and p.joy == 0.0 and p.rest == 0.0)
	_check("they run to your house", _advance_until(world, func() -> bool: return p.doing == Doing.SITTING, 15.0) and Planting.HOME.has_point(Vector2i(p.pos.floor())))
	_advance_until(world, func() -> bool: return world.phase_left() < 2.0, World.NIGHT_SECONDS)
	_check("and stay there, awake, until morning", p.doing == Doing.SITTING and p.rest == 0.0 and _news.size() == 1)
	_check("out of your way", p.pos.distance_to(world.bedside(world.you)) > 1.2)
	p.pos = world.you.pos + Vector2(0.3, 0.0)
	world.you.face = Vector2.RIGHT
	_check("they do not keep you from your bed, even right beside it", world.target() == world.you.bed)
	_check("the dark leaves you alone in there", world.falls == 0)
	_advance(world, 3.0)
	_check("in the morning you read why", Hints.next(world)[0] == "%s had a bad night" % p.name)
	_check("they go back to work", _advance_until(world, func() -> bool: return p.doing == Doing.WORKING, 60.0))
	_check("but are tired", world.pace(p) < pace * 0.8)
	_to_dusk(world)
	fire.stock = World.FIRE_HOLDS
	_sleep(world)
	_check("after a good night all is well again", not p.is_scared and p.rest > 0.9)

	# What else keeps the dark off them.
	for way: String in ["glowcap", "room"]:
		_skip_to(world, World.DAY_SECONDS - 20.0)
		_walk(world, world.bedside(world.you), 0.2)
		if way == "glowcap":
			_place(world, Kind.GLOWCAP, Vector2i(p.camp.floor()) + Vector2i.LEFT)
		else:
			for glowcap: Thing in world.glowcaps.duplicate():
				world._take_away(glowcap)
			p.sleeps_out = false
			var inside := Rect2i(_plot(world, Vector2i(5, 5)) + Vector2i.ONE, Vector2i(3, 3))
			_room(world, inside)
			_place(world, Kind.BED, inside.position)
		_to_dusk(world)
		fire.stock = World.FIRE_HOLDS
		_check("they go to bed", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, World.DUSK_SECONDS + 20.0) and (p.bed != null) == (way == "room"))
		fire.stock = 0
		fire.burn = 0.0
		_advance_until(world, func() -> bool: return world.phase() == World.Phase.DAY, World.NIGHT_SECONDS)
		_check("a %s does as well as a fire" % way, not p.is_scared and p.rest > 0.5)

	# While you are away.
	world = _with_helper(5)
	world.helpers[0].sleeps_out = true
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS - 5.0)
	world.fires[0].stock = World.FIRE_HOLDS
	_advance(world, 5.0)
	world.you.pos = world.hideout
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.DAY, World.NIGHT_SECONDS)
	_check("they are just as safe while you are away", not world.helpers[0].is_scared)

	# In the dark with no house to run to.
	world = _with_helper(6)
	p = world.helpers[0]
	p.sleeps_out = true
	world.you.bed = null
	_check("without your bed they hide by the fire", world.refuge(p).distance_to(world.fires[0].centre()) < 2.0)
	world.fires[0].stock = 0
	world.fires[0].burn = 0.0
	_to_dusk(world)
	_news.clear()
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.DAY, World.CYCLE)
	_check("and get scared only once a night", p.is_scared and Array(_news).count("The dark scared %s." % p.name) == 1)


func _test_chores() -> void:
	var world := _new(1)
	_check("you chop wood by holding the key", _gather(world, Kind.TREE, 5))
	_check("a tree that gave everything is a stump", world._growing.size() >= 1)
	_check("what you carry counts for making things", world.why_not(Item.FIRE) == "")
	_store_all(world)
	_check("the stores take everything", world.you.pack.gathered() == 0 and world.store[Item.WOOD] == 5)
	_check("you pick berries", _gather(world, Kind.BUSH, 3))
	_check("you break stone", _gather(world, Kind.ROCK, 2))
	_check("you draw water", _gather(world, Kind.POND, 3))
	_check("each in a slot of its own", world.you.pack.slots.count(Pack.EMPTY) == World.SLOTS - 3)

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
	world.you.pack.add(Item.FOOD)
	world.you.pack.add(Item.FOOD)
	_advance(world, 1.0)
	_check("you eat what you carry", world.you.pack.count(Item.FOOD) < 2 and world.you.needs[Item.FOOD] > World.MEAL_AT)
	world.you.pack.drop_gathered()
	world.you.needs[Item.FOOD] = 0.05
	_advance(world, 20.0)
	_check("going without slows you but does not kill you", world.you.lack(0.0) == Person.Need.FOOD and world.you.needs[Item.FOOD] == 0.0)


func _test_pack() -> void:
	var world := _new(1)
	var pack := world.you.pack
	for n in World.STACK + 1:
		pack.add(Item.WOOD)
	_check("a slot holds 8 of a kind and the next one goes beside it", pack.slots[0] == Vector2i(Item.WOOD, 8) and pack.slots[1] == Vector2i(Item.WOOD, 1))
	pack.remove(Item.WOOD)
	_check("the smaller pile is used up first", pack.slots[0].y == 8 and pack.slots[1] == Pack.EMPTY)
	pack.add(Item.AXE)
	pack.add(Item.AXE)
	_check("every tool takes a slot", pack.slots[1].x == Item.AXE and pack.slots[2].x == Item.AXE)
	while pack.room_for(Item.PICK) >= 0:
		pack.add(Item.PICK)
	pack.remove(Item.WOOD)
	_check("a full pack still has room on a pile", pack.room_for(Item.WOOD) == 0 and pack.room_for(Item.FOOD) < 0)
	var bush := _nearest(world, Kind.BUSH)
	_walk(world, bush.centre(), 1.0)
	world.you.face = world.you.pos.direction_to(bush.centre())
	_check("but takes nothing new, and says so", world.prompt(world.target()) == ["Your pack is full", false])
	world.using = true
	_advance(world, 3.0)
	world.using = false
	_check("even if you try", pack.count(Item.FOOD) == 0 and bush.stock == 4)
	_give(world, 20, 20)
	_check("nor is there room for another tool", world.why_not(Item.AXE).begins_with("Your pack is full"))
	_store_all(world)
	_check("the stores take only what you gathered", pack.gathered() == 0 and pack.count(Item.AXE) == 2)

	for item: int in Items.materials:
		var took := PackedFloat32Array()
		for tool: bool in [false, true]:
			world = _new(1)
			if tool:
				world.you.pack.add(Items.tool[item])
				world.hand = 5
			var source := _nearest(world, World.SOURCE.find_key(item))
			_walk(world, source.centre(), 1.0)
			world.you.face = world.you.pos.direction_to(source.centre())
			var from := world.time
			world.using = true
			_advance_until(world, func() -> bool: return world.you.pack.count(item) == 3, 20.0)
			took.append(world.time - from)
		print("   3 %s: %.1f s by hand, %.1f s with the %s" % [Items.name[item], took[0], took[1], Items.name[Items.tool[item]]])
		_check("the %s in your pack makes you twice as fast" % Items.name[Items.tool[item]], took[0] > took[1] * 2.0)


func _test_bench() -> void:
	var world := _new(1)
	var opened: Array[int] = [0]
	world.bench_used.connect(func() -> void: opened[0] += 1)
	_press_at(world, world.bench.centre())
	_check("you use the workbench beside your door", opened[0] == 1)
	_check("it tells what is missing", world.why_not(Item.AXE) == "You need 3 more wood and 2 more stone for that.")
	world.craft(Item.AXE)
	_check("and makes nothing for free", world.you.pack.slots.count(Pack.EMPTY) == World.SLOTS)
	_give(world, 20, 20)
	world.you.pack.add(Item.WOOD)
	world.craft(Item.AXE)
	_check("a tool ends up in your hand", world.held() == Item.AXE)
	_check("made from your pack first, then the stores", world.you.pack.count(Item.WOOD) == 0 and world.store[Item.WOOD] == 18 and world.store[Item.STONE] == 18)
	world.craft(Item.AXE)
	_check("you can make a second one", world.you.pack.count(Item.AXE) == 2)
	world.craft(Item.LANTERN)
	_check("one lantern is enough", world.has_lantern() and world.why_not(Item.LANTERN) == "You have a lantern already.")

	# Putting things away in the stores, and taking them out again.
	world.oil = 0.5
	_make(world, Item.WALL)
	_make(world, Item.WALL)
	while world.you.pack.room_for(Item.PICK) >= 0:
		world.you.pack.add(Item.PICK)
	_check("a pack full of tools has no room for food", world.you.pack.room_for(Item.FOOD) < 0)
	for item: int in [Item.AXE, Item.AXE, Item.LANTERN, Item.WALL, Item.WALL, Item.PICK, Item.PICK, Item.PICK]:
		_hold(world, item)
		_press_at(world, world.stores.centre())
	_check("until you put them away", world.you.pack.slots.count(Pack.EMPTY) == World.SLOTS and world.kept == {Item.AXE: 2, Item.LANTERN: 1, Item.WALL: 16, Item.PICK: 3})
	world.store.fill(0)
	world.craft(Item.AXE)
	_check("one comes out again for nothing", world.held() == Item.AXE and world.kept[Item.AXE] == 1)
	world.craft(Item.LANTERN)
	_check("your lantern is as full as you left it", world.has_lantern() and world.oil == 0.5 and not world.kept.has(Item.LANTERN))
	world.craft(Item.WALL)
	_check("and walls come 8 at a time", world.you.pack.count(Item.WALL) == 8 and world.kept[Item.WALL] == 8)
	_check("with none put away you need the materials", world.why_not(Item.DOOR) == "You need 2 more wood for that.")
	world.you.pack.add(Item.FOOD)
	_press_at(world, world.stores.centre())
	_check("what you gathered goes first, and your hand keeps what it holds", world.store[Item.FOOD] == 1 and world.held() == Item.WALL)
	world.you.pack.slots.fill(Pack.EMPTY)
	world.you.pack.add(Item.AXE)

	# With a campfire in your hand you still chop the tree in front of you.
	_give(world, 20, 20)
	world.craft(Item.FIRE)
	var tree := _nearest(world, Kind.TREE)
	_walk(world, tree.centre() + Vector2(0.0, 1.0), 0.1)
	world.you.face = Vector2.UP
	world.using = true
	world.use()
	_advance(world, 1.0)
	world.using = false
	_check("the use key never sets anything down", world.fires.is_empty() and world.you.pack.count(Item.WOOD) > 0 and world.held() == Item.FIRE)


func _test_mouse() -> void:
	# Using what you point at.
	var world := _new(1)
	var tree: Thing = world.sources.filter(func(thing: Thing) -> bool: return thing.kind == Kind.TREE and range(-3, 4).all(func(y: int) -> bool: return y == 0 or not world.things.has(thing.tile + Vector2i(0, y))))[0]
	world.you.pos = tree.centre() + Vector2(0.0, 3.0)
	world.building.is_aiming = true
	for up: float in [0.0, 1.0, 1.9]:
		world.building.aim = tree.centre() - Vector2(0.0, up)
		_check("a tree can be pointed at %.1f tiles up" % up, world.under_mouse() == tree)
	_check("but not used from afar", not world.reaches(tree) and not world.click() and world.building.prompts(world).is_empty())
	world.you.pos = tree.centre() + Vector2(0.0, 1.0)
	world.you.face = Vector2.DOWN
	world.using = world.click()
	_check("up close a click uses it", world.using and world.target() == tree)
	_advance(world, 3.0)
	world.using = false
	_check("and chops for as long as you hold it", world.you.pack.count(Item.WOOD) >= 1)
	_check("a click on open ground does nothing", not _click(world, world.you.pos + Vector2(0.0, 1.0)))
	world = _with_helper(1)
	var p := world.helpers[0]
	_advance_until(world, func() -> bool: return p.doing == Doing.SITTING, 20.0)
	_walk(world, p.pos, 0.9)
	_check("you can click people", _click(world, p.pos - Vector2(0.0, 0.8)) and p.met)
	_walk(world, world.bench.centre() + Vector2(0.0, 1.0), 0.1)
	var opened: Array[int] = [0]
	world.bench_used.connect(func() -> void: opened[0] += 1)
	_make(world, Item.WALL)
	_check("and the workbench, even with a wall in your hand", _click(world, world.bench.centre()) and opened[0] == 1 and world.rooms.pieces.size() == 14 and world.building.gives_way(world))

	# What you point at and can use comes before setting something down beside it.
	for item: int in [Item.FIRE, Item.BED, Item.DRUM]:
		world = _with_helper(4)
		world.helpers[0].chore = Item.FOOD
		opened = [0]
		world.bench_used.connect(func() -> void: opened[0] += 1)
		_make(world, item)
		world.you.pack.add(Item.WOOD)
		_walk(world, world.bench.centre() + Vector2(0.0, 1.0), 0.1)
		_check("with a %s in your hand a click opens the workbench" % Items.name[item], _click(world, world.bench.centre()) and opened[0] == 1 and world.held() == item)
		_walk(world, world.stores.centre() + Vector2(0.0, 1.0), 0.1)
		_check("and unloads at the stores", _click(world, world.stores.centre()) and world.you.pack.gathered() == 0 and world.held() == item)
		p = world.helpers[0]
		p.met = false
		world.you.pos = p.pos + Vector2(0.9, 0.0)
		_check("and talks to people", _click(world, p.pos - Vector2(0.0, 0.5)) and p.met and world.held() == item)
		world.you.pos = world.bench.centre() + Vector2(0.0, 4.0)
		_check("from further off it still goes beside the workbench", not _click(world, world.bench.centre()) and world.you.pack.count(item) == 0)

	# Setting things down, and taking them back.
	world = _new(4)
	world.you.pos = Vector2(20.5, 24.5)
	var plot := _plot(world, Vector2i(5, 5))
	var middle := Vector2(plot) + Vector2(2.5, 2.5)
	world.you.pos = middle
	_make(world, Item.FIRE)
	world.building.aim = middle + Vector2(20.0, 0.0)
	var far := Vector2i((middle + Vector2(Building.ARM, 0.0)).floor())
	if world.things.has(far):
		world._take_away(world.things[far])
	_check("nothing goes further than your arm reaches", world.building.site(world) == far)
	_click(world, middle + Vector2(1.9, -1.9))
	_check("things go where you point, wherever you look", world.fires.size() == 1 and world.fires[0].tile == plot + Vector2i(4, 0) and world.held() == -1)
	world.fires[0].stock = 4
	world.fires[0].glow = 0.5
	_right_click(world, world.fires[0].centre())
	_check("a burning fire stays where it is, and you hear why", world.fires.size() == 1 and _news[-1] == "The fire is still burning.")
	world.fires[0].glow = 0.0
	var wood := world.store[Item.WOOD]
	_right_click(world, world.fires[0].centre())
	_check("a cold one comes back into your hand, and its wood to the stores", world.fires.is_empty() and world.held() == Item.FIRE and world.store[Item.WOOD] == wood + 4)
	_click(world, middle)
	_check("you step aside for what you set down on your own spot", world.fires[0].tile == plot + Vector2i(2, 2) and not world.ways.is_solid(Vector2i(world.you.pos.floor())) and world.you.pos.distance_to(middle) < 1.5)
	_make(world, Item.DRUM)
	_click(world, middle + Vector2(-1.0, 0.0))
	_check("and what does not fit there slips in beside it", world.evenings.spots.size() == 1 and world.evenings.spots[0].tile.distance_to(plot + Vector2i(1, 2)) < 1.5)
	world._take_away(world.fires[0])
	world._take_away(world.evenings.spots[0])

	# Drawing walls.
	world.you.pos = middle
	for n in 3:
		_make(world, Item.WALL)
	var before := world.rooms.pieces.size()
	_draw(world, plot, plot)
	_check("a click is one wall", world.rooms.pieces.size() == before + 1)
	_draw(world, plot, plot + Vector2i(4, 0))
	_check("drawing straight on from it makes a row of 5", world.rooms.pieces.size() == before + 5 and world.you.pack.count(Item.WALL) == 19)
	world.building.aim = Vector2(plot) + World.MIDDLE
	world.click()
	world.building.aim = Vector2(plot) + Vector2(4.5, 4.5)
	_check("it tells how many walls a room takes, without those that stand already", world.building.prompts(world)[0][1] == "Put up 11 walls, 3 by 3 inside")
	_check("and nothing goes up until you let go", world.rooms.pieces.size() == before + 5)
	world.building.corner = Building.NOWHERE
	world.building.let_go(world)
	_check("nor if you think better of it", world.rooms.pieces.size() == before + 5)
	_draw(world, plot + Vector2i(4, 4), plot)
	_check("drawn from any corner it makes a room", world.rooms.at(Vector2i(middle.floor())) != null and world.rooms.at(Vector2i(middle.floor())).tiles.size() == 9 and world.you.pack.count(Item.WALL) == 8)
	_make(world, Item.DOOR)
	world.building.aim = Vector2(plot) + World.MIDDLE
	_check("a door does not go into a corner, but beside it", world.building.site(world) in [plot + Vector2i(1, 0), plot + Vector2i(0, 1)])
	_click(world, Vector2(plot) + Vector2(2.5, 3.9))
	_check("and looks for the wall if you point a little off", world.things[plot + Vector2i(2, 4)].kind == Kind.DOOR and world.rooms.count_with_door() == 2)
	_hold(world, Item.WALL)
	_right_click(world, Vector2(plot) + World.MIDDLE)
	world.building.aim = Vector2(plot) + Vector2(1.5, 0.5)
	_check("with the button held you take more walls down", world.building.take_back(world, Item.WALL) == Item.WALL and world.rooms.pieces.size() == before + 14)
	world.building.aim = Vector2(plot) + Vector2(2.5, 4.5)
	_check("but not the door", world.building.take_back(world, Item.WALL) == -1 and world.things.has(plot + Vector2i(2, 4)))

	# Not enough walls, and people in the way.
	world = _with_helper(4)
	p = world.helpers[0]
	plot = _plot(world, Vector2i(5, 5))
	world.you.pos = Vector2(plot) + Vector2(2.5, 2.5)
	_make(world, Item.WALL)
	before = world.rooms.pieces.size()
	world.building.aim = Vector2(plot) + World.MIDDLE
	world.click()
	world.building.aim = Vector2(plot) + Vector2(4.5, 4.5)
	_check("it tells when your walls will not do", world.building.prompts(world)[0][1] == "Put up 8 of 16 walls, 3 by 3 inside")
	world.building.let_go(world)
	_check("and puts up those you have", world.rooms.pieces.size() == before + 8 and world.held() == -1)
	_make(world, Item.WALL)
	p.pos = Vector2(plot) + Vector2(0.5, 3.5)
	world.you.pos = Vector2(plot) + Vector2(1.5, 4.5)
	_draw(world, plot, plot + Vector2i(4, 4))
	_check("drawing it again with more finishes it", world.rooms.pieces.size() == before + 16 and world.rooms.at(plot + Vector2i(2, 2)) != null)
	_check("and whoever stood in the way steps aside", not world.ways.is_solid(Vector2i(p.pos.floor())) and not world.ways.is_solid(Vector2i(world.you.pos.floor())))
	_check("nobody gets lost over it", p.pos.distance_to(Vector2(plot) + Vector2(0.5, 3.5)) < 1.6)


func _test_walking() -> void:
	var world := _new(1)
	var home := Rect2(Planting.HOME).grow(-0.5)  # the middle line of its walls
	var inside := home
	world.you.pos = Vector2(13.5, 20.5)
	world.heading = Vector2.UP
	_advance(world, 2.0)
	_check("you can walk in through your door", inside.has_point(world.you.pos))
	_check("right up to the far wall", world.you.pos.y < home.position.y + 0.55)
	var held := true
	for start: Vector2 in [home.get_center(), home.position - Vector2(0.5, 0.5), home.end + Vector2(0.5, 0.5), home.position + Vector2(-0.5, 2.0), home.position + Vector2(4.5, 2.0), home.position + Vector2(1.0, -0.5)]:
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
		world.you.pack.add(Item.LANTERN)
		for leg in 120:
			world.oil = 1.0
			world.heading = Vector2.from_angle(rng.randf_range(0.0, TAU))
			for i in 30:
				world.step(DT)
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var tile := Vector2i(world.you.pos.floor()) + Vector2i(dx, dy)
						if world.ways.is_solid(tile) and world.ways._push(world.you.pos, tile).length() > 0.2:
							clean = false
	_check("you never end up inside a tree, wall, rock or the pond", clean)
	world = _new(1)
	world.you.pos = Vector2(15.5, 21.5)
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
	_check("rested, and beside your bed", world.you.rest == 1.0 and world.you.pos.distance_to(world.you.bed.centre()) < 1.2)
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
	_check("they go to sleep at night", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, World.DUSK_SECONDS + 20.0))
	_check("on a bedroll in the light of the fire", p.bed == null and p.camp.distance_to(fire.centre()) < 3.5 and world.is_lit(p.camp))
	_sleep(world)
	_check("the fire lasts until morning", fire.stock >= 0 and world.falls == 0)
	_check("only one comes", world.helpers.size() == 1)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("and nobody the next night either", world.helpers.size() == 1)


func _test_helpers() -> void:
	for item: int in Items.materials:
		var tool: int = Items.tool[item]
		var world := _with_helper(10 + item)
		var p := world.helpers[0]
		_press_on(world, p)
		_check("with empty hands you talk", p.chore < 0 and p.met)
		_give(world, 10, 10)
		world.craft(tool)
		_press_on(world, p)
		_check("the tool in your hand becomes their chore", p.chore == item and world.you.pack.count(tool) == 0)
		world.fires[0].stock = 0
		var before := world.store[item]
		_advance(world, 120.0)
		var brought := world.store[item] - before + (world.fires[0].stock if item == Item.WOOD else 0)
		print("   %s brings %d %s in 120 s (knack: %s)" % [p.name, brought, Items.name[item], Items.name[p.knack]])
		_check("they bring %s home" % Items.name[item], brought >= 4)
		if item == Item.WOOD:
			_check("and keep the fire fed", world.fires[0].stock == World.FIRE_HOLDS)
		_check("they stay out of the woods", p.pos.x < World.GLOOM_FROM)

	var world := _with_helper(20)
	var p := world.helpers[0]
	_give(world, 20, 10)
	world.craft(Item.AXE)
	world.craft(Item.BUCKET)
	world.you.pack.add(Item.FOOD)
	_hold(world, Item.FOOD)
	_press_on(world, p)
	_check("you do not give away what is not in your hand", p.chore < 0 and world.you.pack.count(Item.FOOD) == 1)
	_hold(world, Item.AXE)
	_check("the prompt names what you would give", world.prompt(p) == ["Give %s the axe" % p.name, true])
	_press_on(world, p)
	_check("they take what you hold", p.chore == Item.WOOD and world.you.pack.count(Item.BUCKET) == 1)
	_advance(world, 5.0)
	_hold(world, Item.BUCKET)
	_check("the prompt says it is a swap", world.prompt(p) == ["Swap %s's axe for the bucket" % p.name, true])
	_press_on(world, p)
	_check("a second tool is swapped for the first", p.chore == Item.WATER and world.held() == Item.AXE and world.you.pack.count(Item.BUCKET) == 0)
	world.craft(Item.BUCKET)
	_press_on(world, p)
	_check("nobody takes a tool they have", world.held() == Item.BUCKET and world.prompt(p)[0] == "Talk to %s" % p.name)
	_skip_to(world, World.DAY_SECONDS - 1.0)
	_check("they come to the fire at dusk", _advance_until(world, func() -> bool: return p.doing == Doing.SITTING, 21.0))
	_check("with empty hands", p.pack.gathered() == 0)


func _test_rooms() -> void:
	var world := _with_helper(4)
	var p := world.helpers[0]
	p.sleeps_out = false
	_check("you start with one room, and it has a door", world.rooms.all.size() == 1 and world.rooms.count_with_door() == 1)
	_check("a small one", world.rooms.all[0].tiles.size() == 6 and world.rooms.all[0].bounds().size == Vector2i(3, 2))
	_give(world, 4, 2)
	world.craft(Item.WALL)
	_check("you get 8 walls at once, in one slot", world.held() == Item.WALL and world.you.pack.slots[world.hand].y == 8)
	world.you.pack.slots.fill(Vector2i(Item.PICK, 1))
	world.you.pack.slots[2] = Vector2i(Item.WALL, 3)
	_give(world, 4, 2)
	_check("and none if they do not all fit", world.why_not(Item.WALL).begins_with("Your pack is full"))
	world.you.pack.slots.fill(Pack.EMPTY)

	var inside := Rect2i(_plot(world, Vector2i(6, 5)) + Vector2i.ONE, Vector2i(4, 3))
	var before := world.rooms.pieces.size()
	_news.clear()
	_wall_in(world, inside)
	_check("drawing from corner to corner puts up every wall (%d)" % (world.rooms.pieces.size() - before), world.rooms.pieces.size() - before == 18)
	var room := world.rooms.at(inside.position)
	_check("which closes it off", room != null and room.tiles.size() == 12 and room.bounds() == inside)
	_check("you hear that it needs a door", not room.has_door and _news[-1].contains("needs a door"))
	_check("without one you are walled in", world.shut_in)
	_check("and the walls are safe and light", world.is_lit(Vector2(inside.end) - World.MIDDLE))
	var bed := _place(world, Kind.BED, inside.position + Vector2i(3, 0))
	_check("nobody moves in without a door", p.bed == null and world.rooms.problem(world, bed) == "The room needs a door.")
	var walls := world.you.pack.count(Item.WALL)
	var door := _put_in_door(world, inside)
	_check("a door goes into the wall", door.kind == Kind.DOOR and not world.ways.is_solid(door.tile) and not world.shut_in)
	_check("and you get that wall back", world.you.pack.count(Item.WALL) == walls + 1)
	_check("then the follower moves in", p.bed == bed and _news[-1] == "%s moves in." % p.name)
	_check("nothing but a wall can go right before a door", world.building.trouble(world, Item.FIRE, door.tile + Vector2i.UP) == "That would block the door" and world.building.trouble(world, Item.DRUM, door.tile + Vector2i.DOWN) != "" and world.building.trouble(world, Item.WALL, door.tile + Vector2i.DOWN) == "")
	_check("you can walk out through it", _walk(world, Vector2(door.tile) + Vector2(0.5, 2.5), 0.3))
	_check("it opens for you", _walk(world, door.centre() + Vector2(0.0, 0.5), 0.2) and _advance_until(world, func() -> bool: return door.ajar == 1.0, 1.0))
	_walk(world, door.centre() + Vector2(0.0, 2.5), 0.3)
	_advance(world, 1.0)
	_check("and shuts behind you", door.ajar == 0.0)
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_check("they go in and sleep in the bed", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 40.0) and p.pos == bed.centre())

	# Taking things down again.
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = false
	_room(world, inside)
	bed = _place(world, Kind.BED, inside.position)
	_check("a finished room works the same", p.bed == bed)
	var wall: Thing = world.things[Vector2i(inside.end.x, inside.position.y + 1)]
	_walk(world, Vector2(inside.end.x + 1.5, inside.position.y + 1.5), 0.2)
	world.you.face = Vector2.LEFT
	_check("the use key leaves walls alone", world.target() != wall)
	world.building.aim = wall.centre()
	world.building.is_aiming = true
	_check("point at one and you can take it back", world.building.prompts(world) == [PackedStringArray(["Right-click", "Take the wall back"])])
	world.building.is_aiming = false
	_right_click(world, wall.centre())
	_check("which opens the room", world.held() == Item.WALL and world.you.pack.count(Item.WALL) == 1 and world.rooms.at(inside.position) == null and world.rooms.all.size() == 1)
	_check("so they are out again", p.bed == null and world.rooms.at(Vector2i(p.camp.floor())) == null)
	_click(world, wall.centre())
	_check("until you put it back", world.rooms.at(inside.position) != null and p.bed == bed)
	world._take_away(world.things[inside.position - Vector2i.ONE])
	world._after_building()
	_check("a missing corner is a gap too", world.rooms.at(inside.position) == null and p.bed == null)

	# Leaning on each of the walls, and into the corners.
	world = _new(4)
	var leans := true
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		world.you.pos = Vector2(14.5, 17.5)
		world.heading = way.normalized()
		_advance(world, 1.5)
		world._look_for_a_way_out()
		leans = leans and not world.ways.is_solid(Vector2i(world.you.pos.floor())) and not world.shut_in
	world.heading = Vector2.ZERO
	_check("leaning on a wall does not put you inside it", leans)

	# Building on to what is there.
	world = _new(4)
	var next_door := Rect2i(Planting.HOME.end.x, Planting.HOME.position.y + 1, 3, 2)
	for y in range(next_door.position.y - 1, next_door.end.y + 1):
		for x in range(next_door.position.x, next_door.end.x + 1):
			if not next_door.has_point(Vector2i(x, y)):
				world.add(Kind.WALL, Vector2i(x, y))
	world._after_building()
	_check("two rooms can share a wall", world.rooms.all.size() == 2 and world.rooms.count_with_door() == 1)
	world._take_away(world.things[Vector2i(Planting.HOME.end.x - 1, next_door.position.y)])
	world._after_building()
	_check("take that wall out and they are one room", world.rooms.all.size() == 1 and world.rooms.all[0].has_door and world.rooms.all[0].tiles.size() == 13)
	var yard := Rect2i(14, 21, 9, 7)
	world = World.new(4)
	for tile: Vector2i in world.things.keys():
		if yard.grow(1).has_point(tile) and world.things.has(tile):
			world._take_away(world.things[tile])
	_room(world, yard)
	_check("a yard of 63 tiles is no room", world.rooms.all.size() == 1)


func _test_beds() -> void:
	var world := _with_helper(4)
	var inside := Rect2i(_plot(world, Vector2i(6, 5)) + Vector2i.ONE, Vector2i(4, 3))
	world.you.pack.add(Item.LANTERN)
	world.helpers[0].sleeps_out = false
	world.lost.sleeps_out = false
	_room(world, inside)
	for k in 3:
		_place(world, Kind.BED, inside.position + Vector2i(k, 0))
	_walk(world, world.hideout, 1.0)
	world.use()
	_walk(world, Vector2(20.5, 21.5), 0.5)
	_walk(world, Vector2(inside.position) + Vector2(3.5, 2.5), 0.2)
	_check("people share a room, each in their own bed", world.helpers.size() == 2 and world.helpers.all(func(p: Person) -> bool: return p.bed != null and world.rooms.at(p.bed.tile) == world.rooms.at(inside.position)) and world.helpers[0].bed != world.helpers[1].bed)
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_advance(world, 45.0)
	_check("where they sleep side by side", world.helpers.all(func(p: Person) -> bool: return p.doing == Doing.ASLEEP and p.pos == p.bed.centre()))
	var theirs := world.helpers[0].bed
	_check("you cannot sleep in someone else's bed", world.prompt(theirs) == ["%s sleeps here" % world.helpers[0].name, false])
	_right_click(world, theirs.centre())
	_check("nor take it from under them", theirs in world.rooms.beds and _news[-1] == "%s is using that." % world.helpers[0].name)
	var spare: Thing = world.rooms.beds.filter(func(b: Thing) -> bool: return world.rooms.sleeper(world, b) == null)[0]
	_press_at(world, spare.centre(), 1.2)
	_check("but you can sleep in a free one, and then it is yours", world.you.doing == Doing.ASLEEP and world.you.bed == spare)
	_advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 300.0)
	_check("and wake up in that room", world.rooms.at(Vector2i(world.you.pos.floor())) == world.rooms.at(inside.position))

	# In your own house, and out in the open.
	world = _with_helper(4)
	var p := world.helpers[0]
	p.sleeps_out = false
	_check("there is space for one more bed in your house", world.rooms.has_space(world))
	_make(world, Item.BED)
	_walk(world, Vector2(20.5, 22.5), 0.3)
	_click(world, Vector2(20.5, 24.5))
	var bed := world.rooms.beds[-1]
	_check("a bed in the open is no good", world.rooms.beds.size() == 2 and p.bed == null and world.rooms.problem(world, bed) == "There is no closed room around it.")
	_right_click(world, bed.centre())
	_check("you can take it back", world.rooms.beds.size() == 1 and world.held() == Item.BED and not world.ways.is_solid(bed.tile))
	_walk(world, Vector2(13.5, 16.5), 0.2)
	_click(world, Vector2(14.5, 16.5))
	_check("and set it down in your own house", p.bed != null and p.bed == world.rooms.beds[-1] and world.rooms.at(p.bed.tile) == world.rooms.at(world.you.bed.tile))
	_check("which is full then", not world.rooms.has_space(world))
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_check("they sleep in the same room as you", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 45.0) and p.pos == p.bed.centre() and _sleep(world))
	_check("and everyone gets up and out again", _walk(world, Vector2(15.5, 21.5)) and p.doing != Doing.ASLEEP)
	_press_at(world, world.you.bed.centre(), 1.2)
	_check("the use key leaves your bed where it is", world.you.bed != null and world.prompt(world.you.bed) == ["You are not tired yet", false])
	_right_click(world, world.you.bed.centre())
	_check("a right-click lets you move it", world.you.bed == null and world.held() == Item.BED)
	world.time += 400.0
	world.you.pos = Vector2(20.5, 24.5)
	world.fall()
	_check("with no bed, you come round on the ground near home", world.you.pos == world.you.camp and world.you.camp.distance_to(world.stores.centre()) < 14.0)
	_check("and get up", _advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 400.0))
	_hold(world, Item.BED)
	_walk(world, Vector2(18.5, 22.5), 0.3)
	_click(world, Vector2(18.5, 24.0))
	_check("the next bed you set down is yours", world.you.bed == world.rooms.beds[-1] and world.rooms.sleeper(world, world.you.bed) == world.you)

	# A bed that nobody can get to, as the door is walled off.
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = false
	inside = Rect2i(_plot(world, Vector2i(6, 6)) + Vector2i.ONE, Vector2i(4, 3))
	_room(world, inside)
	_place(world, Kind.BED, inside.position)
	_check("someone moves into a bed they can get to", p.bed != null and _news[-1] == "%s moves in." % p.name)
	_news.clear()
	var doorstep := Vector2i(inside.position.x + 1, inside.end.y + 1)
	for x in range(-1, 2):
		world.add(Kind.WALL, doorstep + Vector2i(x, 0))
	world._after_building()
	_check("with its door walled off they move out", p.bed == null and world.rooms.problem(world, world.rooms.beds[-1]) == "")
	_check("and the hint says what is wrong", Hints._house(world, p)[1].begins_with("%s finds no way to it." % p.name))
	for night in 2:
		_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
		_check("they sleep on the ground", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 45.0) and p.pos == p.camp)
		_skip_to(world, 1.0)
		_advance(world, 1.0)
	_check("and nobody moves in every morning", not _news.has("%s moves in." % p.name))
	world._take_away(world.things[doorstep])
	world._after_building()
	_check("until there is a way again", p.bed == world.rooms.beds[-1] and _news[-1] == "%s moves in." % p.name)

	# Who would rather sleep outside.
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = true
	var lines: Array[String] = []
	world.said.connect(func(_who: Person, line: String) -> void: lines.append(line))
	_place(world, Kind.BED, Vector2i(14, 16))
	_check("some would rather sleep outside, and say so", p.bed == null and lines == [Rooms.LIKES_IT_OUTSIDE])
	_place(world, Kind.BED, Vector2i(21, 22))
	_check("but only once", lines.size() == 1)
	p.rest = 0.1
	_press_on(world, p)
	_check("they do not complain about the ground", lines[-1] != World.BAD_SLEEP)
	var day := _watch_a_day(world)
	_check("because they sleep well there", day[0] > 0.98 and day[1] == INF and p.bed == null)
	var outside := 0
	for map_seed in 200:
		var folk := Folk.new(RandomNumberGenerator.new())
		folk._rng.seed = map_seed
		var two := [folk.meet(Vector2.ZERO), folk.meet(Vector2.ZERO)]
		outside += int(two[0].sleeps_out) + int(two[1].sleeps_out)
		if two[0].sleeps_out and two[1].sleeps_out:
			outside += 1000
	print("   in 200 valleys %d of 400 people sleep outside" % outside)
	_check("about one in four, and never both", outside > 70 and outside < 130)


func _test_stuck() -> void:
	# You, walled in with nothing in your hands and a full pack.
	var world := _with_helper(4)
	var inside := Rect2i(_plot(world, Vector2i(6, 5)) + Vector2i.ONE, Vector2i(4, 3))
	_wall_in(world, inside)
	world.you.pack.slots.fill(Vector2i(Item.PICK, 1))
	_check("walled in with a full pack", world.shut_in)
	_right_click(world, Vector2(inside.position) + Vector2(-0.5, 0.5))
	_check("you can still take a wall down", not world.things.has(inside.position + Vector2i.LEFT))
	_check("and walk out", not world.shut_in and _walk(world, Vector2(15.5, 21.5), 0.5))
	_right_click(world, Vector2(15.5, 18.5))
	_check("then a full pack keeps you from taking more", world.things.has(Vector2i(15, 18)) and _news[-1].begins_with("Your pack is full"))

	# A helper, walled in by you.
	world = _with_helper(4)
	var p := world.helpers[0]
	p.sleeps_out = false
	p.chore = Item.WATER
	_room(world, inside)
	p.pos = Vector2(inside.position) + World.MIDDLE
	p.route_layout = -1
	p.pack.add(Item.WATER)
	world._take_away(world.things[Vector2i(inside.position.x + 1, inside.end.y)])
	world.add(Kind.WALL, Vector2i(inside.position.x + 1, inside.end.y))
	world._after_building()
	var water := world.store[Item.WATER]
	world.you.needs[Item.WATER] = 1.0
	p.needs[Item.WATER] = 1.0
	_skip_to(world, 1.0)
	_advance(world, 60.0)
	_check("a helper who is walled in brings nothing home", p.pack.count(Item.WATER) >= 1 and world.store[Item.WATER] <= water and inside.has_point(Vector2i(p.pos.floor())))
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS + 1.0)
	_check("and lies down where they are, with what they carry", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 20.0) and inside.has_point(Vector2i(p.pos.floor())))
	_skip_to(world, 1.0)
	_advance(world, 1.0)
	world._take_away(world.things[Vector2i(inside.position.x + 1, inside.end.y)])
	world._after_building()
	_check("once there is a way out they get back to work", _advance_until(world, func() -> bool: return world.store[Item.WATER] > water, 90.0))

	# What they want is out of reach, but there is more of it elsewhere.
	world = _with_helper(4)
	p = world.helpers[0]
	p.chore = Item.FOOD
	var bush := Routine._find_source(world, p)
	_fence(world, bush.tile)
	var food := world.store[Item.FOOD]
	_check("with one bush walled in they pick another", _advance_until(world, func() -> bool: return world.store[Item.FOOD] > food, 90.0) and bush.stock == 4)

	# The fire is out of reach, and then the stores.
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = true
	p.chore = Item.WOOD
	_fence(world, world.fires[0].tile)
	world.fires[0].stock = 1
	var wood := world.store[Item.WOOD]
	_check("with the fire walled in their wood goes to the stores", _advance_until(world, func() -> bool: return world.store[Item.WOOD] >= wood + 4, 120.0) and world.fires[0].stock == 1)
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_check("and they sleep at night", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 40.0))
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = true
	p.chore = Item.FOOD
	_fence(world, world.stores.tile)
	_check("with the stores walled in they gather what they can carry and sit down", _advance_until(world, func() -> bool: return p.pack.gathered() == 4 and p.doing == Doing.SITTING, 120.0))
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS)
	_check("sleep on it", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 40.0) and p.pack.gathered() == 4)
	_skip_to(world, 1.0)
	_advance(world, 1.0)
	world._take_away(world.things[world.stores.tile + Vector2i.DOWN])
	world._after_building()
	food = world.store[Item.FOOD]
	_check("and bring it home once there is a way", _advance_until(world, func() -> bool: return world.store[Item.FOOD] >= food + 3, 30.0))

	# Everyone is thrown out of bed in the middle of the night.
	world = _with_helper(4)
	p = world.helpers[0]
	p.sleeps_out = false
	_room(world, inside)
	_place(world, Kind.BED, inside.position)
	_skip_to(world, World.DAY_SECONDS)
	world.fires[0].stock = World.FIRE_HOLDS
	_advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, World.DUSK_SECONDS + 20.0)
	var light := _place(world, Kind.FIRE, inside.position + Vector2i(-2, 1))  # so that the dark does not get to them out there
	light.stock = World.FIRE_HOLDS
	light.glow = 1.0
	world._take_away(world.things[Vector2i(inside.end.x, inside.position.y)])
	world._after_building()
	_check("with a wall gone at night they get up", p.doing != Doing.ASLEEP and p.bed == null)
	_check("and sleep outside", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 20.0) and p.pos == p.camp)
	world.add(Kind.WALL, Vector2i(inside.end.x, inside.position.y))
	world._after_building()
	_check("with the wall back they go in again", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP and p.bed != null and p.pos == p.bed.centre(), 20.0))

	# A world with no light at all in it.
	world = _new(4)
	world.lost = null
	for glowcap: Thing in world.glowcaps.duplicate():
		world._take_away(glowcap)
	world._take_away(world.things[Planting.HOME.position])
	world._after_building()
	_skip_to(world, World.DAY_SECONDS + World.DUSK_SECONDS + 1.0)
	_check("with your house broken open the dark gets you", _advance_until(world, func() -> bool: return world.falls == 1, 40.0) and world.lights.is_empty())


func _test_floors() -> void:
	var world := _new(4)
	var plot := _plot(world, Vector2i(5, 5))
	var middle := Vector2(plot) + Vector2(2.5, 2.5)
	world.you.pos = middle
	_make(world, Item.PAVING)
	_make(world, Item.PAVING)
	_check("you get 8 tiles of floor at once", world.held() == Item.PAVING and world.you.pack.count(Item.PAVING) == 16)
	world.building.aim = Vector2(plot) + World.MIDDLE
	_check("you draw it like walls", world.building.prompts(world) == [PackedStringArray(["Drag", "Draw a floor"])])
	world.click()
	world.building.aim = Vector2(plot) + Vector2(3.5, 2.5)
	_check("but all over", world.building.prompts(world)[0][1] == "Lay 12 tiles, 4 by 3")
	world.building.let_go(world)
	_check("and it is laid when you let go", world.floors.size() == 12 and world.floors[plot + Vector2i(1, 1)] == Item.PAVING and world.you.pack.count(Item.PAVING) == 4)
	_check("people can stand and walk on it", not world.ways.is_solid(plot + Vector2i(1, 1)) and world.you.pos == middle)
	_draw(world, plot, plot + Vector2i(4, 2))
	_check("drawing over it again only fills in what is missing", world.floors.size() == 15 and world.you.pack.count(Item.PAVING) == 1)
	_make(world, Item.PLANKS)
	_hold(world, Item.PLANKS)
	_draw(world, plot, plot + Vector2i(1, 0))
	var before: int
	_check("another floor takes its place, and you get the old one back", world.floors.size() == 15 and world.floors[plot] == Item.PLANKS and world.you.pack.count(Item.PAVING) == 3 and world.you.pack.count(Item.PLANKS) == 6)
	_draw(world, plot, plot + Vector2i(4, 4))
	_check("what you have too little for is left out", world.floors.values().count(Item.PLANKS) == 8 and world.you.pack.count(Item.PLANKS) == 0)

	# Together with everything else that you build.
	_make(world, Item.DRUM)
	_click(world, middle)
	_check("things stand on it", world.evenings.spots.size() == 1 and world.floors.has(world.evenings.spots[0].tile))
	var drum := world.evenings.spots[0]
	world.hand = 7
	_right_click(world, drum.centre())
	_check("a right-click takes what stands there first", world.evenings.spots.is_empty() and world.floors.has(drum.tile))
	_click(world, middle)
	drum = world.evenings.spots[0]
	_hold(world, Item.PAVING)
	var under: int = world.floors[drum.tile]
	_right_click(world, drum.centre())
	_check("with a floor in your hand it takes the floor from under it", world.evenings.spots == [drum] and not world.floors.has(drum.tile) and world.held() == under)
	_hold(world, under)
	_draw(world, drum.tile, drum.tile)
	_check("and you can lay it there again", world.floors.get(drum.tile, -1) == under)
	world.building.aim = Vector2(plot) + World.MIDDLE
	_check("with the button held you take up more of the same", world.building.take_back(world) == Item.PLANKS and world.building.floor_there(world) == -1)
	world.building.aim = Vector2(plot) + Vector2(1.5, 0.5)
	var goes_on := world.building.take_back(world, Item.PLANKS) == Item.PLANKS
	world.building.aim = Vector2(plot) + Vector2(2.5, 2.5)
	var other: int = world.floors.get(plot + Vector2i(2, 2), -1)
	_check("but nothing else", goes_on and (other == Item.PLANKS or world.building.take_back(world, Item.PLANKS) == -1) and world.evenings.spots == [drum])
	var tree := _nearest(world, Kind.TREE)
	_check("no floor goes under trees or the pond", world.building.trouble(world, Item.PAVING, tree.tile) != "" and world.building.trouble(world, Item.PLANKS, _nearest(world, Kind.POND).tile) != "")
	_check("nor outside the valley", world.building.trouble(world, Item.PAVING, Vector2i(-1, 5)) != "")
	_check("but it goes under doors and beds", [world.you.bed.tile, Planting.DOOR].all(func(t: Vector2i) -> bool: return world.building.trouble(world, Item.PLANKS, t) == ""))
	_make(world, Item.PLANKS)
	_hold(world, Item.PLANKS)
	world.you.pos = Vector2(13.5, 20.0)
	before = world.floors.size()
	_draw(world, Planting.HOME.position, Planting.HOME.end - Vector2i.ONE)
	_check("drawn across your house it covers the inside and the doorway, and nothing under the walls", world.floors.size() == before + 7 and world.floors.has(Planting.DOOR) and world.floors.has(world.you.bed.tile) and not world.floors.has(Planting.HOME.position))
	world.you.pos = middle
	world.you.pack.slots.fill(Vector2i(Item.PICK, 1))
	var laid := world.floors.size()
	_right_click(world, Vector2(plot) + Vector2(3.5, 1.5))
	_check("with a full pack it stays where it is, and you hear why", world.floors.size() == laid and _news[-1] == Building.FULL)

	# What you replace with a full pack goes to the stores.
	world.lay(Item.PAVING, plot)
	world.you.pack.slots[0] = Vector2i(Item.PLANKS, 5)
	_hold(world, Item.PLANKS)
	_draw(world, plot, plot)
	_check("a floor you replace with a full pack goes to your stores, and you hear of it", world.floors[plot] == Item.PLANKS and world.kept == {Item.PAVING: 1} and _news[-1] == "Your pack is full, so the stone path went to your stores.")
	world.add(Kind.WALL, plot)
	world.you.pack.slots.fill(Vector2i(Item.PICK, 1))
	world.you.pack.slots[0] = Vector2i(Item.DOOR, 1)
	world.you.pack.slots[1] = Vector2i(Item.DOOR, 1)
	world.hand = 0
	_click(world, Vector2(plot) + World.MIDDLE)
	_check("a wall that makes way for a door lands in the slot of the door", world.things[plot].kind == Kind.DOOR and world.you.pack.count(Item.WALL) == 1)

	# Which way people take.
	world = _new(4)
	plot = _plot(world, Vector2i(6, 4))
	var from := Vector2(plot) + World.MIDDLE
	var to := Vector2(plot) + Vector2(5.5, 3.5)
	_check("on grass people walk straight", world.ways.route(from, to) == PackedVector2Array([to]))
	for y in 4:
		world.lay(Item.PAVING, plot + Vector2i(0, y))
	for x in 6:
		world.lay(Item.PAVING, plot + Vector2i(x, 3))
	var way := world.ways.route(from, to)
	_check("a path that is quicker they follow around its corner", way.size() > 1 and way[-1] == to and Array(way).all(func(at: Vector2) -> bool: return world.floors.has(Vector2i(at.floor()))))
	_check("one that leads away from where they go they leave alone", world.ways.route(from, Vector2(plot) + Vector2(5.5, 0.5)).size() == 1)
	world.ways.trails.fill(1.0)
	_check("and a well-worn trail that is quicker still they keep to", world.ways.route(from, to) == PackedVector2Array([to]))
	world = _with_helper(4)
	var walker := world.helpers[0]
	walker.sleeps_out = true
	walker.chore = Item.WATER
	var goal := Routine._find_source(world, walker).tile
	var at := world.stores.tile + Vector2i.DOWN
	while at.y < goal.y:  # down from the stores, around a corner, and on to the pond
		world.lay(Item.PAVING, at)
		at.y += 1
	while at.x > goal.x:
		world.lay(Item.PAVING, at)
		at.x -= 1
	_skip_to(world, 1.0)
	var walked := 0
	var on_path := 0
	for k in 3600:
		world.step(DT)
		walked += int(walker.doing == Doing.WALKING)
		on_path += int(walker.doing == Doing.WALKING and world.floors.has(Vector2i(walker.pos.floor())))
	print("   on a path with a corner for %d%% of the walk" % (100.0 * on_path / walked))
	_check("and so does a helper on the way to the pond", on_path > walked * 0.6)

	# How fast people walk on it.
	var took := {}
	for paved: bool in [false, true]:
		world = _new(1)
		for x in range(14, 30):
			if paved:
				world.lay(Item.PAVING, Vector2i(x, 21))
			for y in World.H * Ways.SUB:  # no trail here yet
				for half in Ways.SUB:
					world.ways.trails[y * World.W * Ways.SUB + x * Ways.SUB + half] = 0.0
		world.you.pos = Vector2(15.5, 21.5)
		world.heading = Vector2.RIGHT
		_advance(world, 1.0)
		took[paved] = world.you.pos.x - 15.5
	print("   in a second you walk %.1f tiles on grass and %.1f on a path" % [took[false], took[true]])
	_check("you walk half again as fast on it", absf(took[true] / took[false] - Ways.FLOOR_PACE) < 0.05)
	var brought := {}
	for paved: bool in [false, true]:
		brought[paved] = 0
		for map_seed: int in [2, 3, 4]:  # they carry four at a time, so one map alone may not show it
			world = _with_helper(map_seed)
			var p := world.helpers[0]
			p.sleeps_out = true
			p.chore = Item.WATER
			if paved:  # a path right where they walk
				for k in 2400:
					world.step(DT)
					if p.pack.gathered() > 0 or p.doing == Doing.WALKING:
						world.lay(Item.PAVING, Vector2i(p.pos.floor()))
			brought[paved] += _watch_a_day(world)[2]
		print("   %s: %d water in a day on three maps" % ["with a path" if paved else "without", brought[paved]])
	_check("a path where they walk gets more done", brought[true] > brought[false])

	# Someone who follows you keeps up.
	world = _new(3)
	world.you.pack.add(Item.LANTERN)
	_walk(world, world.hideout, 1.0)
	world.use()
	for x in World.W:
		for y in World.H:
			world.lay(Item.PAVING, Vector2i(x, y))
	_walk(world, Vector2(50.5, 20.5), 0.5, 4.0)
	_check("whoever follows you keeps up on a path", world.following and world.lost.pos.distance_to(world.you.pos) < 1.5)


## Builds, takes down and walks around at random, and checks that the valley still makes sense after every step.
func _test_anyhow() -> void:
	var sound := true
	var built := 0
	var most := 0
	for round in 6:
		var world := _with_helper(round)
		var rng := RandomNumberGenerator.new()
		rng.seed = round
		world.helpers[0].chore = Item.WOOD
		world.you.pos = Vector2(18.5, 22.5)
		for k in 300:
			world.you.pack.slots[0] = Vector2i([Item.WALL, Item.WALL, Item.WALL, Item.DOOR, Item.BED, Item.DRUM, Item.PLANKS, Item.PAVING, Item.GLOWCAP, Item.GLOBE, Item.FIRE][rng.randi_range(0, 10)] if world.fires.size() < 4 else Item.WALL, 1)
			world.you.pack.slots[1] = Vector2i(Item.WALL, 8)
			for slot in range(2, World.SLOTS):
				world.you.pack.slots[slot] = Pack.EMPTY
			world.hand = rng.randi_range(0, 2)
			world.using = rng.randf() < 0.5
			var at := world.you.pos + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-4.0, 4.0))
			match rng.randi_range(0, 5):
				0:
					world.use()
				1:
					_right_click(world, at)
				2, 3:
					_draw(world, Vector2i(at.floor()), Vector2i((at + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-5.0, 5.0))).floor()))
				_:
					_click(world, at)
			world.heading = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][rng.randi_range(0, 3)]
			_advance(world, 0.4)
			for tile: Vector2i in world.things:
				var thing: Thing = world.things[tile]
				sound = sound and tile in thing.tiles() and world.ways.is_solid(tile) == (not thing.kind in Ways.WALKED_OVER)
			for tile: Vector2i in world.floors:
				sound = sound and (not world.things.has(tile) or world.things[tile].item >= 0)
			sound = sound and world.fires.all(func(fire: Thing) -> bool: return world.things[fire.tile] == fire) and world.building.corner == Building.NOWHERE
			for p in world.helpers:
				sound = sound and (p.bed == null or (world.rooms.problem(world, p.bed) == "" and p.bed != world.you.bed))
			sound = sound and world.rooms.pieces.all(func(piece: Thing) -> bool: return world.things[piece.tile] == piece)
			most = maxi(most, world.rooms.all.size())
		world.heading = Vector2.ZERO
		built += world.rooms.pieces.size()
	print("   %d walls and doors standing at the end, at most %d rooms at once" % [built, most])
	_check("whatever you build, the valley stays in order", sound)
	_check("and rooms come of it", most >= 2)


func _test_dark() -> void:
	var caught := 0
	var world: World
	for map_seed in 10:
		world = _new(map_seed)
		world.you.pack.add(Item.FOOD)
		world.you.pack.add(Item.AXE)
		world.you.pos = Vector2(41.5, 20.5)
		_walk(world, world.hideout, 1.0)
		if world.falls == 0:
			world.use()
			_walk(world, Vector2(38.5, 20.5), 0.5)
		caught += world.falls
	_check("without a lantern you never make it there and back, even by day (%d of 10 caught)" % caught, caught == 10)
	_check("you lose what you gathered but not your tools", world.you.pack.gathered() == 0 and world.you.pack.count(Item.AXE) == 1)
	_check("you come round at home", world.you.pos == world.you.bed.centre())
	_check("and get up again", _advance_until(world, func() -> bool: return world.you.doing != Doing.ASLEEP, 300.0) and world.phase() == World.Phase.DAY)

	world = _new(1)
	world.you.pack.add(Item.LANTERN)
	world.you.pos = Vector2(47.5, 20.5)
	var trespass := false
	var seen := 0
	while world.oil > 0.0 and world.time < 200.0:
		world.step(DT)
		for m in world.murks.all:
			seen = maxi(seen, world.murks.all.size())
			if m.pos.distance_to(world.you.pos) < world.lantern_light() * 0.8 and not m.leaving:
				trespass = true
	_check("murks gather around your lantern", seen >= 4)
	_check("but never come into its light", not trespass and world.falls == 0)
	_check("it burns for as long as it should", absf(world.time - World.LANTERN_SECONDS) < 1.0)
	_check("you are warned twice", _news.size() == 2)
	_check("once it is out they come", _advance_until(world, func() -> bool: return world.falls == 1, 10.0))

	world = _new(1)
	world.you.pack.add(Item.LANTERN)
	world.oil = 0.0
	_advance(world, 1.0)
	_check("an empty lantern stays empty out in the yard", world.oil == 0.0)
	_walk(world, world.bedside(world.you), 0.5)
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
		world.you.pack.add(Item.LANTERN)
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
	world.you.pack.add(Item.LANTERN)
	_walk(world, world.hideout, 1.0)
	world.use()
	_check("they follow you", world.following)
	_walk(world, Vector2(50.5, 20.5), 0.5, 4.0)
	_check("and stay close", world.lost.pos.distance_to(world.you.pos) < 1.5)
	world.oil = 0.0
	_check("if the dark catches you on the way", _advance_until(world, func() -> bool: return world.falls == 1, 15.0))
	_check("they go back to their hiding place", not world.following and world.lost.pos == world.hideout)

	world = _new(3)
	world.you.pack.add(Item.LANTERN)
	_fire(world)
	_walk(world, world.hideout, 1.0)
	world.use()
	var found := world.lost
	_walk(world, Vector2(20.5, 21.5), 0.5)
	_check("once home they are one of your people", world.helpers == [found] and world.lost == null)
	_skip_to(world, World.DAY_SECONDS)
	_sleep(world)
	_check("a stranger still finds the fire", world.helpers.size() == 2)
	_check("and different bedrolls", world.helpers[0].camp != world.helpers[1].camp)


func _test_folk() -> void:
	var names := {}
	var looks := {}
	var knacks := {}
	var women := 0
	var apart := true
	for map_seed in 200:
		var folk := Folk.new(RandomNumberGenerator.new())
		folk._rng.seed = map_seed
		var you := Person.new()
		var two: Array[Person] = [folk.meet(Vector2.ZERO), folk.meet(Vector2.ZERO)]
		for p in two:
			names[p.name] = true
			looks[[p.cut, p.hair, p.skin, p.coat]] = true
			knacks[p.knack] = true
			women += int(p.is_woman)
			if p.coat == you.coat or not p.name in (Folk.WOMEN if p.is_woman else Folk.MEN):
				apart = false
		if two[0].name == two[1].name or two[0].coat == two[1].coat or two[0].knack == two[1].knack:
			apart = false
	print("   400 people: %d women, %d names, %d looks" % [women, names.size(), looks.size()])
	_check("about as many women as men", women > 160 and women < 240)
	_check("every name and every knack turns up", names.size() == Folk.WOMEN.size() + Folk.MEN.size() and knacks.size() == 4)
	_check("people rarely look the same", looks.size() > 250)
	_check("two people never share a name, a coat or a knack, nor wear your coat", apart)
	var folk := Folk.new(RandomNumberGenerator.new())
	var crowd: Array = range(40).map(func(_k: int) -> Person: return folk.meet(Vector2.ZERO))
	_check("however many come, everyone has a name, a coat and a knack", crowd.all(func(p: Person) -> bool: return p.name != "" and p.coat > 0 and p.knack in Items.materials))
	_check("and the first four all have another knack", range(4).all(func(k: int) -> bool: return crowd.slice(0, 4).any(func(p: Person) -> bool: return p.knack == k)))
	var first := _new(5)
	var again := _new(5)
	var other := _new(6)
	_check("another valley has other people", first.lost.name == again.lost.name and [first.lost.name, first.lost.cut] != [other.lost.name, other.lost.cut])


## Lets the first helper work a day, sleep, and work another day on plenty of food, while you stay at home. Returns how
## rested they were on the second morning, when they tired, how much water they brought that day, and how good the evening
## before it was.
func _watch_a_day(world: World) -> Array:
	var p := world.helpers[0]
	p.chore = Item.WATER
	_walk(world, world.bedside(world.you), 0.2)
	_skip_to(world, 0.0)
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.NIGHT, World.CYCLE)
	world.fires[0].stock = World.FIRE_HOLDS
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.DAY, World.CYCLE)
	var morning := p.rest
	var joy := p.joy
	world.store = PackedInt32Array([30, 30, 0, 0])
	var drunk := 0
	var tired_after := INF
	while world.phase() == World.Phase.DAY:
		var before := world.store[Item.WATER]
		world.step(DT)
		drunk += int(world.store[Item.WATER] < before)
		if p.lack(World.HELPERS_LOW) == Person.Need.REST:
			tired_after = minf(tired_after, fposmod(world.time, World.CYCLE))
	return [morning, tired_after, world.store[Item.WATER] - 30 + drunk, joy]


func _test_tired() -> void:
	var brought := {}
	for housed: bool in [false, true]:
		var world := _with_helper(4)
		world.helpers[0].sleeps_out = false
		if housed:
			_place(world, Kind.BED, Vector2i(14, 16))
		var day := _watch_a_day(world)
		brought[housed] = day[2]
		print("   %s: %d%% rested in the morning, tired after %.0f s, %d water that day" % ["in a bed" if housed else "on the ground", day[0] * 100.0, day[1], day[2]])
		if housed:
			_check("a night in bed gives all their rest back", day[0] > 0.98)
			_check("which lasts until dusk", day[1] == INF)
		else:
			_check("a night on the ground gives back only part", absf(day[0] - Routine.BEDROLL_REST) < 0.02)
			_check("so they tire in the middle of the day", day[1] > 60.0 and day[1] < World.DAY_SECONDS * 0.7)
	_check("people with a bed get more done", brought[true] > brought[false] * 1.15)

	var world := _with_helper(4)
	var p := world.helpers[0]
	var lines: Array[String] = []
	world.said.connect(func(_who: Person, line: String) -> void: lines.append(line))
	var rest := p.rest
	_advance(world, 60.0)
	p.sleeps_out = false
	_check("sitting by the fire does not tire them", p.doing == Doing.SITTING and p.rest > rest - 0.05)
	p.rest = 0.1
	_press_on(world, p)
	_check("they tell you that the ground is no bed", lines[-1] == World.BAD_SLEEP)
	p.rest = 1.0
	p.chore = Item.WOOD
	var fresh := world._slowness(p, Item.WOOD)
	world.store = PackedInt32Array([0, 30, 0, 0])
	_check("with no food in the stores they get hungry", _advance_until(world, func() -> bool: return p.lack(World.HELPERS_LOW) == Person.Need.FOOD, 200.0))
	_check("and work slower", is_equal_approx(world._slowness(p, Item.WOOD), fresh / World.WEAK_PACE))
	_press_on(world, p)
	_check("and say so", lines[-1] == World.LACKS[Person.Need.FOOD])
	world.store[Item.FOOD] = 5
	_advance(world, 0.1)
	_check("until there is food again", p.lack(World.HELPERS_LOW) != Person.Need.FOOD and world.store[Item.FOOD] == 4)


func _test_evening() -> void:
	var world := _with_helper(4)
	var p := world.helpers[0]
	p.loves = Item.DRUM
	p.chore = Item.WATER
	_give(world, 30, 10)
	world.craft(Item.GAMES)
	_walk(world, Vector2(21.5, 23.5), 0.3)
	_click(world, Vector2(21.5, 25.5))
	_check("a pastime goes down where you point", world.evenings.spots.size() == 1 and world.placing() == -1)
	var table := world.evenings.spots[0]
	_check("nothing else fits on its seats", world.evenings.seat_tiles(table.tile).all(func(t: Vector2i) -> bool: return world.building.trouble(world, Item.FIRE, t) != ""))
	_walk(world, table.centre(), 1.0)
	world.you.face = world.you.pos.direction_to(table.centre())
	var camp := Vector2i(p.camp.floor())
	world.add(Kind.WALL, camp)
	world._after_building()
	_check("a bedroll makes way for what you build", p.camp != Vector2(camp) + World.MIDDLE and world.is_open_ground(Vector2i(p.camp.floor())))
	_check("by day you can't sit down yet", world.prompt(table) == ["Wait until evening", false])
	_right_click(world, table.centre())
	_check("but you can take it back and have it in your hand again", world.evenings.spots.is_empty() and world.held() == Item.GAMES and not world.ways.is_solid(table.tile))
	_click(world, Vector2(table.tile) + World.MIDDLE)
	table = world.evenings.spots[0]

	_skip_to(world, World.DAY_SECONDS - 0.5)
	_check("in the evening they go and play", _advance_until(world, func() -> bool: return p.doing == Doing.PLAYING, 25.0) and p.spot == table)
	_advance(world, 30.0)
	_check("and enjoy it, though it is not what they love", is_equal_approx(p.joy, Evenings.LIKED))
	world.craft(Item.DRUM)
	_right_click(world, table.centre())
	_check("nobody takes the table from under them", world.evenings.spots.size() == 1 and _news[-1] == "%s is using that." % p.name)
	_walk(world, Vector2(18.5, 24.5), 0.3)
	_click(world, Vector2(18.5, 26.5))
	_check("they get up for what they love", _advance_until(world, func() -> bool: return p.doing == Doing.PLAYING and p.spot.kind == Kind.DRUM, 15.0))
	_check("at night they go to bed", _advance_until(world, func() -> bool: return p.doing == Doing.ASLEEP, 60.0) and p.spot == null)

	var lines: Array[String] = []
	world.said.connect(func(_who: Person, line: String) -> void: lines.append(line))
	_skip_to(world, 5.0)
	_press_on(world, p)
	_check("they tell you what they love", lines[-1] == Items.wish[Item.DRUM] and p.has_told)
	_skip_to(world, World.DAY_SECONDS - 0.5)
	_advance(world, 1.0)
	_check("the joy of the evening before is used up", p.joy < 0.05)
	_advance_until(world, func() -> bool: return p.doing == Doing.PLAYING, 25.0)
	var drum := p.spot
	_walk(world, drum.centre(), 1.1)
	world.you.face = world.you.pos.direction_to(drum.centre())
	_check("in the evening you can sit down too", world.prompt(world.target()) == ["Play the drum", true])
	world.use()
	_check("on a seat of your own", world.you.doing == Doing.PLAYING and world.you.spot == drum and world.you.pos.distance_to(p.pos) > 0.8)
	world.you.face = world.you.pos.direction_to(p.pos)
	_check("where you can talk to who is next to you", world.target() == p or world.you.pos.distance_to(p.pos) > World.REACH)
	world.you.pack.slots[world.hand] = Vector2i(Item.FIRE, 1)
	_check("with your hands busy, you set nothing down", world.placing() == -1)
	_check("they open up to you", _advance_until(world, func() -> bool: return p.settled, 15.0) and lines[-1] == Items.story[Item.DRUM])
	_check("and carry more from then on", p.pack.slots.size() == World.THEIR_ROOM + Routine.EXTRA_ROOM)
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.NIGHT, World.DUSK_SECONDS)
	_check("a whole evening makes your lantern burn much longer", world.lantern_lasts() > World.LANTERN_SECONDS * 1.3)
	world.heading = Vector2.DOWN
	_advance(world, 0.5)
	world.heading = Vector2.ZERO
	_check("you get up by walking away", world.you.doing != Doing.PLAYING and world.you.spot == null)

	world.helpers.append(Folk.new(RandomNumberGenerator.new()).meet(p.pos))
	var third := world.helpers[1]
	third.loves = Item.DRUM
	third.camp = Vector2(22.5, 21.5)
	_skip_to(world, World.DAY_SECONDS - 0.5)
	_advance(world, 25.0)
	_check("two who love the same share it", p.spot == drum and third.spot == drum and p.chair != third.chair)
	_check("and there is a seat left for you", world.evenings.free_chair(world, drum, world.you) >= 0)

	var brought := {}
	for loves: int in [-1, Item.GAMES, Item.DRUM]:  # no pastime at all, one they like, and the one they love
		world = _with_helper(4)
		_give(world, 30, 10)
		world.helpers[0].loves = loves
		if loves >= 0:
			world.craft(Item.DRUM)
			_walk(world, Vector2(21.5, 23.5), 0.3)
			_click(world, Vector2(21.5, 25.5))
		brought[loves] = _watch_a_day(world)[2]
	print("   water in a day: %d with no pastime, %d after one they like, %d after the one they love" % brought.values())
	_check("a good evening gets more done", brought[Item.GAMES] > brought[-1] and brought[Item.DRUM] > brought[Item.GAMES])


func _test_rec() -> void:
	var world := _with_helper(4)
	var p := world.helpers[0]
	p.sleeps_out = true
	p.loves = Item.DRUM
	p.chore = Item.WATER
	var inside := Rect2i(_plot(world, Vector2i(5, 6)) + Vector2i.ONE, Vector2i(3, 4))
	var upper := inside.position + Vector2i(1, 0)
	var lower := inside.position + Vector2i(1, 2)
	_room(world, inside)
	_check("two pastimes fit in a room of 3 by 4", world.building.trouble(world, Item.GAMES, upper) == "" and world.building.trouble(world, Item.GAMES, lower) == "")
	_news.clear()
	var table := _place(world, Kind.GAMES, upper)
	_check("one pastime does not make a rec room", world.rooms.rec_rooms().is_empty() and world.evenings.comfort(world, table) == 1.0 and world.building.trouble(world, Item.BED, upper) != "")
	var flowers := _place(world, Kind.FLOWERS, lower)
	_check("two do, and you hear about it", world.rooms.rec_rooms().size() == 1 and _news[-1].contains("rec room") and world.evenings.comfort(world, table) == Evenings.SNUG)
	_check("its far wall gets flags, and no other", world.rooms.pieces.filter(func(wall: Thing) -> bool: return wall.is_festive).size() == 3)
	var door: Thing = world.things[Vector2i(inside.position.x + 1, inside.end.y)]
	world._take_away(door)
	_place(world, Kind.WALL, door.tile)
	_check("without a door it is none", world.rooms.rec_rooms().is_empty())
	world._take_away(world.things[door.tile])
	_place(world, Kind.DOOR, door.tile)
	_check("with the door back it is one again", world.rooms.rec_rooms().size() == 1)

	# Where people go: inside, unless what they love stands outside and they like it just as much there.
	var outside := _place(world, Kind.FLOWERS, _plot(world, Vector2i(3, 2)) + Vector2i(1, 0))
	world.evenings.choose(world, p)
	_check("people would rather play inside", p.spot in [table, flowers])
	var drum := _place(world, Kind.DRUM, _plot(world, Vector2i(3, 2)) + Vector2i(1, 0))
	world.evenings.choose(world, p)
	_check("but not if what they love is outside", p.spot == drum)
	p.loves = Item.FLOWERS
	world.evenings.choose(world, p)
	_check("and best of all is what they love, inside", p.spot == flowers and p.spot != outside)
	p.spot = null

	_skip_to(world, World.DAY_SECONDS - 0.5)
	_walk(world, Vector2(door.tile) + Vector2(0.5, -0.5), 0.2)
	_check("they come in through the door and sit down", _advance_until(world, func() -> bool: return p.doing == Doing.PLAYING, 30.0) and p.spot == flowers and inside.has_point(Vector2i(p.pos.floor())))
	_press_at(world, flowers.centre(), 1.1)
	_check("you sit down with them", world.you.doing == Doing.PLAYING and world.you.spot == flowers and world.you.chair != p.chair)
	_check("and they open up", _advance_until(world, func() -> bool: return p.settled, 15.0))
	_advance_until(world, func() -> bool: return world.phase() == World.Phase.NIGHT, World.DUSK_SECONDS)
	_check("they had the best evening there is", is_equal_approx(p.joy, Evenings.SNUG))
	_advance(world, 10.0)
	_check("and so had you, safe until late at night", is_equal_approx(world.you.joy, Evenings.SNUG) and world.falls == 0)
	_check("your lantern burns for 105 seconds", is_equal_approx(world.lantern_lasts(), 105.0))
	world.heading = Vector2.DOWN
	_advance(world, 0.3)
	world.heading = Vector2.ZERO
	_skip_to(world, 5.0)
	_right_click(world, table.centre())
	_check("take one out by day and it is a plain room again", world.held() == Item.GAMES and world.rooms.rec_rooms().is_empty() and world.rooms.at(upper) != null)

	# What it is worth: a day's water after an evening outside and one in a rec room, the same way from home.
	var brought := {}
	for snug: bool in [false, true]:
		for loves: int in [Item.GAMES, Item.DRUM]:
			var joy := (Evenings.SNUG if snug else 1.0) * (1.0 if loves == Item.DRUM else Evenings.LIKED)
			brought[[snug, loves]] = 0
			for map_seed: int in [2, 3, 4]:  # they carry four at a time, so one map alone may not show it
				world = _with_helper(map_seed)
				world.helpers[0].sleeps_out = true
				world.helpers[0].loves = loves
				inside = Rect2i(_plot(world, Vector2i(5, 6)) + Vector2i.ONE, Vector2i(3, 4))
				_place(world, Kind.DRUM, inside.position + Vector2i(1, 0))
				_place(world, Kind.DRUM, inside.position + Vector2i(1, 2))
				if snug:
					_room(world, inside)
				var day := _watch_a_day(world)
				brought[[snug, loves]] += day[2]
				_check("they get all the joy there is to have", is_equal_approx(day[3], joy))
			print("   %s, %s: joy %.2f, %d water the next day on three maps" % ["in a rec room" if snug else "outside", "what they love" if loves == Item.DRUM else "something they like", joy, brought[[snug, loves]]])
	_check("a rec room gets more done", brought[[true, Item.GAMES]] > brought[[false, Item.GAMES]] and brought[[true, Item.DRUM]] > brought[[false, Item.DRUM]])


# Everyone who can come, living off the valley with one of them picking berries.
func _test_crowd() -> void:
	var world := _with_helper(2)
	while world.helpers.size() < 2 + world.beacons.size():
		world.settle_in(world._folk.meet(world.stores.centre() + Vector2(0.0, 2.0)))
	for k in world.helpers.size():
		world.helpers[k].met = true
		world.helpers[k].chore = [Item.FOOD, Item.WATER, Item.WOOD, Item.STONE, Item.WOOD][k]
	_walk(world, world.bedside(world.you), 0.2)
	world.store = PackedInt32Array([10, 10, 0, 0])
	var lowest := 1.0
	for second in int(World.CYCLE * 4.0):
		_advance(world, 1.0)
		world.fires[0].stock = World.FIRE_HOLDS
		for p in world.helpers:
			lowest = minf(lowest, minf(p.needs[Item.FOOD], p.needs[Item.WATER]))
	print("   five people after four days: %d food, %d water, and nobody below %d%%" % [world.store[Item.FOOD], world.store[Item.WATER], lowest * 100.0])
	_check("one basket and one bucket feed all five", lowest > 0.4 and world.store[Item.FOOD] > 10 and world.store[Item.WATER] > 10)


func _test_month1() -> void:
	_live_a_month(30)


func _test_month2() -> void:
	_live_a_month(31)


func _test_month3() -> void:
	_live_a_month(32)


func _live_a_month(map_seed: int) -> void:
	var world := _with_helper(map_seed)
	world.you.pack.add(Item.LANTERN)
	_walk(world, world.hideout, 1.0)
	world.use()
	_walk(world, Vector2(20.5, 21.5), 0.5)
	_give(world, 20, 10)
	world.craft(Item.AXE)
	_press_on(world, world.helpers[0])
	world.craft(Item.BASKET)
	_press_on(world, world.helpers[1])
	_check("both have a job", world.helpers.all(func(p: Person) -> bool: return p.chore >= 0))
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
	_check("nobody goes hungry with one basket", world.helpers.all(func(p: Person) -> bool: return p.needs[Item.FOOD] > 0.0))
	print("   after a month: %d food, %d wood" % [world.store[Item.FOOD], world.store[Item.WOOD]])
