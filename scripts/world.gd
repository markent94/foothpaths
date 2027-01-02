class_name World
extends RefCounted
## The valley and its rules: plain data with no scene nodes, so it runs headless and in tests.
##
## You are one person, and at first you do every chore by hand: pick berries, draw water, chop wood,
## break stone, feed the fire. At the workbench you make tools, which speed up your own chores. But give
## someone a tool and they take that chore over from then on, in their own way. The first of them is a
## stranger who sees your fire at dusk; another is lost in the woods to the east, where it is dark even
## by day.
##
## Everything you carry sits in the slots of your pack, and one of those slots is in your hand. That is
## what you give away or set down.
##
## Murks live in the dark and never step into the light. A lantern keeps them off for as long as it
## burns. Without light they catch you, and you come round at home without what you gathered.
##
## Murks, Evenings (what people do after work), Rooms (walls, and who sleeps where), Folk (who turns up), Ways (getting
## around) and Planting (laying out the map) hold the rest of the rules.
##
## Distances are in tiles and times in seconds.

signal added(thing: Thing)  # something new stands in the valley
signal removed(thing: Thing)
signal rebuilt  # walls or doors have changed
signal struck(thing: Thing)  # a blow landed, or a piece came off
signal regrown(thing: Thing)
signal gained(at: Vector2, item: int)
signal said(who: Person, line: String)
signal told(text: String)  # news worth a line across the screen
signal bench_used  # you want to make something

enum Item { FOOD, WATER, WOOD, STONE, AXE, BASKET, BUCKET, PICK, LANTERN, FIRE, WALL, DOOR, BED, GAMES, DRUM, FLOWERS }
enum Kind { TREE, BUSH, ROCK, POND, THICKET, STORES, BENCH, FIRE, WALL, DOOR, BED, GAMES, DRUM, FLOWERS }
enum Phase { DAY, DUSK, NIGHT }
enum Doing { STANDING, WALKING, WORKING, SITTING, PLAYING, ASLEEP }

const W := 72
const H := 40
const GLOOM_FROM := 42.0  # where the woods start to close in, as an x position
const GLOOM_TO := 46.0  # from here on it is dark even at noon
const ROAD_Y := 21  # the row along which strangers walk in from the west
const MIDDLE := Vector2(0.5, 0.5)  # from a tile's corner to its centre

const DAY_SECONDS := 180.0
const DUSK_SECONDS := 60.0  # the evening, when work is done
const NIGHT_SECONDS := 80.0
const CYCLE := DAY_SECONDS + DUSK_SECONDS + NIGHT_SECONDS

const YOUR_SPEED := 4.0
const THEIR_SPEED := 2.7
const WEAK_PACE := 0.6  # how fast you walk, and helpers walk and work, while weak
const REACH := 1.35  # how far you can use things from
const NEXT_TO := 1.6  # how far apart the middles of two tiles side by side are at most, and a little more
const PEOPLE_FIRST := 0.4  # how much closer people count as being, so that you can talk beside a fire
const SLOTS := 8  # in your pack
const STACK := 8  # how many of the same piece fit in a slot
const THEIR_ROOM := 4  # how many pieces a helper carries
const EXTRA_ROOM := 2  # and how many more once they feel at home
const HOMELY := 8.0  # how close to the stores counts as being at home

const NEED_SECONDS := 240.0  # from full to starving, and from full to parched
const MEAL_AT := 0.6  # people eat and drink once they are down to this
const MEAL := 0.4
const AWAKE_SECONDS := 300.0  # from fully rested to worn out
const SLEEP_SECONDS := 60.0
const BEDROLL_REST := 0.6  # the most that a night on the ground gives; a bed gives all of it
const HELPERS_LOW := 0.25  # helpers with this little left of something are weak, and you can see it

const ITEM_NAMES: Array[String] = ["food", "water", "wood", "stone", "axe", "basket", "bucket", "pick", "lantern", "campfire", "wall", "door", "bed", "game table", "drum", "flower bed"]
const MATERIALS: Array[int] = [Item.FOOD, Item.WATER, Item.WOOD, Item.STONE]  # what you gather; the rest is made
const STACKED: Array[int] = [Item.FOOD, Item.WATER, Item.WOOD, Item.STONE, Item.WALL]  # what shares a slot with more of its kind
const TOOL_OF := {Item.FOOD: Item.BASKET, Item.WATER: Item.BUCKET, Item.WOOD: Item.AXE, Item.STONE: Item.PICK}
const SOURCE := {Kind.TREE: Item.WOOD, Kind.BUSH: Item.FOOD, Kind.ROCK: Item.STONE, Kind.POND: Item.WATER}
const YIELD := {Kind.TREE: 3, Kind.BUSH: 4, Kind.ROCK: 4}  # a pond never runs dry
const REGROW := {Kind.TREE: 150.0, Kind.BUSH: 110.0, Kind.ROCK: 200.0}  # since something was last taken
const GATHER_SECONDS := {Item.FOOD: 0.45, Item.WATER: 0.45, Item.WOOD: 0.6, Item.STONE: 0.7}  # for you, with the right tool
const BARE_HANDS := 2.2  # how much longer you take without it
const HELPER_SLOWER := 6.0  # how much longer a helper takes
const KNACK_SLOWER := 3.0  # and how much longer at what they are good at
const FEED_SECONDS := 0.35  # to put one wood on a fire

const COSTS := {
	Item.FIRE: {Item.WOOD: 5},
	Item.LANTERN: {Item.WOOD: 3, Item.STONE: 2},
	Item.AXE: {Item.WOOD: 3, Item.STONE: 2},
	Item.BASKET: {Item.WOOD: 4},
	Item.BUCKET: {Item.WOOD: 4},
	Item.PICK: {Item.WOOD: 3, Item.STONE: 3},
	Item.WALL: {Item.WOOD: 4, Item.STONE: 2},
	Item.DOOR: {Item.WOOD: 2},
	Item.BED: {Item.WOOD: 4},
	Item.GAMES: {Item.WOOD: 4, Item.STONE: 1},
	Item.DRUM: {Item.WOOD: 4},
	Item.FLOWERS: {Item.WOOD: 2, Item.WATER: 3},
}
const MAKES := {Item.WALL: 8}  # how many you get at once; one of everything else
const BECOMES := {  # what you can set down, and what it is once it stands there
	Item.FIRE: Kind.FIRE, Item.WALL: Kind.WALL, Item.DOOR: Kind.DOOR, Item.BED: Kind.BED,
	Item.GAMES: Kind.GAMES, Item.DRUM: Kind.DRUM, Item.FLOWERS: Kind.FLOWERS,
}

const FIRE_HOLDS := 6  # how much wood fits on a fire
const BURN_SECONDS := 28.0  # how long one wood burns
const FIRE_LIGHT := 6.5
const EMBER_LIGHT := 2.2  # a fire with nothing to burn
const CANDLE_LIGHT := 1.7  # beside whoever is lost
const LANTERN_LIGHT := 3.8
const LANTERN_SECONDS := 60.0
const LANTERN_LOW := 15.0  # it shrinks over this many last seconds
const REFILL_SECONDS := 4.0

const CALL_EVERY := 6.0  # how often the lost one calls out
const CALL_CARRIES := 32.0

# What people say, by the item they have a knack for.
const PASTS := {
	Item.FOOD: "I grew up picking berries. Give me a basket and I'll keep us fed.",
	Item.WATER: "I carried water for a whole village once. All I need is a bucket.",
	Item.WOOD: "I used to fell trees. Hand me an axe and I'll get to work.",
	Item.STONE: "My family cut stone. With a pick I'd be useful here.",
}
const WELL_SUITED := "This is what I do best. Leave it to me."
const ILL_SUITED := "I'll manage. I'd be quicker with a %s, mind."
const AT_WORK: Array[String] = ["Off you go. I've got this.", "It's good to have something to do again.", "I like it here, you know."]
const AT_THE_FIRE: Array[String] = ["Sit a while. They won't come into the light.", "It's been long since I slept this well.", "Nice fire."]
const LACKS: Array[String] = ["I'm hungry, and there is no food in the stores.", "My throat is dry. We are out of water.", "I'm worn out. It's been a long day."]  # by Person.Need
const BAD_SLEEP := "I'm so tired. I can't sleep well on the ground."
const CALLS: Array[String] = ["Hello? Is somebody there?", "Over here!", "Please, my candle is nearly out!"]

var time := 0.0
var things := {}  # Vector2i -> Thing
var ways := Ways.new(things)
var fires: Array[Thing] = []
var stores: Thing
var bench: Thing
var store := PackedInt32Array([3, 3, 0, 0])  # what is in the stores, by Item
var lights: Array[Vector3] = []  # x, y, radius
var murks: Murks
var evenings := Evenings.new()
var rooms := Rooms.new()

var you: Person
var helpers: Array[Person] = []
var lost: Person  # whoever is still out in the woods, or null
var following := false  # the lost one is on your heels
var hideout: Vector2  # where the lost one waits
var heading := Vector2.ZERO  # which way you are trying to walk
var using := false  # the use key is held down
var hand := 0  # which slot of your pack is in your hand
var oil := 1.0  # how full the lantern is
var falls := 0  # how often the dark has caught you
var shut_in := false  # there is no way from you to the stores

var _growing: Array[Thing] = []
var _sources: Array[Thing] = []
var _busy_with: Thing  # what you are working on while the use key is down
var _wall_side := Vector2i.ZERO  # on which side of you a wall is going up as you walk, if any
var _wall_along := Vector2i.ZERO  # and which way you are walking beside it
var _welcomed := false
var _call_in := 2.0
var _crumbs := PackedVector2Array()  # your steps, for whoever follows you
var _folk: Folk
var _rng := RandomNumberGenerator.new()


func _init(map_seed: int) -> void:
	_rng.seed = map_seed
	murks = Murks.new(_rng)
	_folk = Folk.new(_rng)

	Planting.home(self)
	stores = add(Kind.STORES, Vector2i(18, 19))
	bench = add(Kind.BENCH, Vector2i(15, 19))
	hideout = Planting.woods(self, _rng)
	Planting.meadow(self, _rng)
	Planting.road(ways)

	you = Person.new()
	you.pos = Vector2(13.5, 20.5)
	you.pack = Pack.new(SLOTS, STACK)
	you.bed = rooms.beds[0]
	rooms.survey(things)
	lost = _folk.meet(hideout)
	lost.doing = Doing.SITTING
	lights = _find_lights()


func step(dt: float) -> void:
	var was_day := phase() == Phase.DAY
	time += dt
	if was_day and phase() == Phase.DUSK:
		for p: Person in helpers + [you]:
			p.joy = 0.0
	for i in range(_growing.size() - 1, -1, -1):
		var thing := _growing[i]
		thing.grow_in -= dt
		if thing.grow_in <= 0.0:
			thing.stock = YIELD[thing.kind]
			_growing.remove_at(i)
			regrown.emit(thing)
	for fire in fires:
		_step_fire(fire, dt)
	_step_you(dt)
	_step_lantern(dt)
	_swing_doors(dt)
	lights = _find_lights()
	_step_newcomer()
	for p in helpers:
		_step_helper(p, dt)
	if lost != null:
		_step_lost(dt)
	murks.step(self, dt)
	ways.fade(dt)


# ---- time and light ----

func phase() -> int:
	var t := fposmod(time, CYCLE)
	if t < DAY_SECONDS:
		return Phase.DAY
	return Phase.DUSK if t < DAY_SECONDS + DUSK_SECONDS else Phase.NIGHT


## Seconds until nightfall, or until morning once it is night.
func phase_left() -> float:
	var t := fposmod(time, CYCLE)
	return DAY_SECONDS + DUSK_SECONDS - t if t < DAY_SECONDS + DUSK_SECONDS else CYCLE - t


func day() -> int:
	return floori(time / CYCLE) + 1


## Whether a place would be dark if nothing shone on it.
func is_dark(at: Vector2) -> bool:
	return phase() == Phase.NIGHT or at.x > (GLOOM_FROM + GLOOM_TO) * 0.5


func is_lit(at: Vector2) -> bool:
	if rooms.at(Vector2i(at.floor())) != null:
		return true
	for l in lights:
		if at.distance_squared_to(Vector2(l.x, l.y)) <= l.z * l.z:
			return true
	return false


func fire_light(fire: Thing) -> float:
	return lerpf(EMBER_LIGHT, FIRE_LIGHT, fire.glow)


func has_lantern() -> bool:
	return you.pack.count(Item.LANTERN) > 0


## How many seconds a full lantern burns.
func lantern_lasts() -> float:
	return LANTERN_SECONDS * (1.0 + Evenings.GLOW * you.joy)


## How far your lantern reaches right now; 0 while it is not burning.
func lantern_light() -> float:
	if not has_lantern() or oil <= 0.0 or you.doing == Doing.ASLEEP or not (is_dark(you.pos) or phase() == Phase.DUSK):
		return 0.0
	return LANTERN_LIGHT * clampf(oil * lantern_lasts() / LANTERN_LOW, 0.4, 1.0)


func _find_lights() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for fire in fires:
		found.append(_light(fire.centre(), fire_light(fire)))
	for room in rooms.all:
		found.append(room.light())
	if lost != null:
		found.append(_light(hideout, CANDLE_LIGHT))
	if lantern_light() > 0.0:
		found.append(_light(you.pos, lantern_light()))
	return found


func _light(at: Vector2, radius: float) -> Vector3:
	return Vector3(at.x, at.y, radius)


# A fire burns only while it is dark around it; the rest of the time its wood keeps.
func _step_fire(fire: Thing, dt: float) -> void:
	if is_dark(fire.centre()) or phase() == Phase.DUSK:
		fire.burn = maxf(0.0, fire.burn - dt)
		if fire.burn == 0.0 and fire.stock > 0:
			fire.stock -= 1
			fire.burn = BURN_SECONDS
		fire.glow = move_toward(fire.glow, 1.0 if fire.burn > 0.0 else 0.0, dt * 0.5)
	else:
		fire.glow = move_toward(fire.glow, 0.0, dt * 0.2)


# The lantern burns only where nothing else gives light, and fills up again beside a fire or in a room.
func _step_lantern(dt: float) -> void:
	if not has_lantern():
		return
	var before := oil * lantern_lasts()
	if fires.any(func(f: Thing) -> bool: return f.centre().distance_to(you.pos) < 3.0) or rooms.at(Vector2i(you.pos.floor())) != null:
		oil = minf(1.0, oil + dt / REFILL_SECONDS)
	elif lantern_light() > 0.0 and is_dark(you.pos):
		oil = maxf(0.0, oil - dt / lantern_lasts())
		var after := oil * lantern_lasts()
		if before >= lantern_lasts() * 0.5 and after < lantern_lasts() * 0.5:
			told.emit("Your lantern is half empty.")
		elif before >= LANTERN_LOW and after < LANTERN_LOW:
			told.emit("Your lantern is going out. Get to a light!")


# ---- you ----

## What you could use from where you stand: a Thing, a Person, or null.
func target() -> Variant:
	if you.doing == Doing.ASLEEP:
		return null
	if using and _busy_with != null and _usable(_busy_with) and _busy_with.centre().distance_to(you.pos) < REACH:
		return _busy_with
	var ahead: Thing = things.get(site(Item.WALL))
	if ahead != null and ahead.kind in [Kind.WALL, Kind.DOOR] and (shut_in or held() in [Item.WALL, Item.DOOR]):
		return ahead
	var best: Variant = null
	var closest := INF
	var here := Vector2i(you.pos.floor())
	for y in range(here.y - 2, here.y + 3):
		for x in range(here.x - 2, here.x + 3):
			var thing: Thing = things.get(Vector2i(x, y))
			if thing != null and _usable(thing) and _nearness(thing.closest(you.pos)) < closest:
				closest = _nearness(thing.closest(you.pos))
				best = thing
	var people := helpers.duplicate()
	if lost != null and not following:
		people.append(lost)
	for p: Person in people:
		# A free seat beside someone comes before talking to them, until you sit down yourself.
		var sit_first := p.doing == Doing.PLAYING and you.spot != p.spot and chore_to_give(p) < 0 and evenings.free_chair(self, p.spot, you) >= 0
		if p.doing != Doing.ASLEEP and not sit_first and _nearness(p.pos) - PEOPLE_FIRST < closest:
			closest = _nearness(p.pos) - PEOPLE_FIRST
			best = p
	return best


## What using the target does, as [text, possible]. The text is empty if there is no target.
func prompt(what: Variant) -> Array:
	if what is Person:
		if what == lost:
			return ["Take %s home" % lost.name, true]
		if chore_to_give(what) >= 0 and what.chore >= 0:
			return ["Swap %s's %s for the %s" % [what.name, ITEM_NAMES[TOOL_OF[what.chore]], ITEM_NAMES[held()]], true]
		if chore_to_give(what) >= 0:
			return ["Give %s the %s" % [what.name, ITEM_NAMES[held()]], true]
		return ["Talk to %s" % what.name, true]
	if what is Thing:
		if what.kind == Kind.STORES:
			return ["Put away what you gathered", true]
		if what.kind == Kind.BENCH:
			return ["Make something", true]
		if what.kind == Kind.FIRE:
			var level := "%d of %d wood on it" % [what.stock, FIRE_HOLDS]
			if what.stock >= FIRE_HOLDS:
				return ["Enough wood for the night", false]
			return ["Add wood, %s" % level, true] if have(Item.WOOD) > 0 else ["Needs wood, %s" % level, false]
		if what.kind in Evenings.DOES and phase() != Phase.DAY:
			return [Evenings.DOES[what.kind], true] if evenings.free_chair(self, what, you) >= 0 else ["Every seat is taken", false]
		if what.kind == Kind.BED and may_sleep():
			var sleeper := rooms.sleeper(self, what)
			return ["Sleep until morning", true] if sleeper in [you, null] else ["%s sleeps here" % sleeper.name, false]
		if what == you.bed and not held() in [Item.WALL, Item.DOOR]:
			return ["You are not tired yet", false]
		var item: int = SOURCE[what.kind] if SOURCE.has(what.kind) else BECOMES.find_key(what.kind)
		if you.pack.room_for(item) < 0 and not (shut_in and what.kind == Kind.WALL):
			return ["Your pack is full", false]
		if what.kind in [Kind.WALL, Kind.DOOR]:
			return ["Take the %s back" % ITEM_NAMES[item], true]
		if what.kind == Kind.BED:
			var problem := rooms.problem(self, what)
			return ["Pick up the bed" if problem == "" else "Pick up the bed. %s" % problem, true]
		if BECOMES.has(item):
			return ["Pick up the %s" % ITEM_NAMES[item], true]
		match what.kind:
			Kind.TREE:
				return ["Chop", true]
			Kind.BUSH:
				return ["Pick berries", true]
			Kind.ROCK:
				return ["Break stone", true]
			Kind.POND:
				return ["Draw water", true]
	return ["", false]


## Whether the target is worked on by holding the key down instead of pressing it once.
func is_held(what: Variant) -> bool:
	return what is Thing and (SOURCE.has(what.kind) or what.kind == Kind.FIRE)


## The use key was pressed. Chores go on for as long as it stays down; everything else happens once.
func use() -> void:
	_wall_side = Vector2i.ZERO
	if can_set_down():
		_set_down()
		return
	var what: Variant = target()
	if what is Person:
		if what == lost:
			following = true
			_crumbs.clear()
			said.emit(lost, "You came! Stay close, please.")
		elif chore_to_give(what) >= 0:
			_hand_over(what)
		else:
			_chat(what)
	elif what is Thing and what.kind == Kind.STORES:
		_unload(you)
	elif what is Thing and what.kind == Kind.BENCH:
		bench_used.emit()
	elif what is Thing and BECOMES.values().has(what.kind) and what.kind != Kind.FIRE and prompt(what)[1]:
		if what.kind == Kind.BED and may_sleep():
			you.bed = what
			rooms.share(self)
			_go_to_bed()
		elif phase() == Phase.DAY or not what.kind in Evenings.DOES:
			_pick_up(what)
		else:
			you.chair = evenings.free_chair(self, what, you)
			you.spot = what
			you.pos = evenings.seat(what, you.chair)
			you.face = you.pos.direction_to(what.centre())
			you.doing = Doing.PLAYING


func may_sleep() -> bool:
	return phase() != Phase.DAY or you.rest < 0.4


## How much of an item you have to spend, in your pack and the stores together.
func have(item: int) -> int:
	return you.pack.count(item) + store[item]


## What you have in your hand, as an Item, or -1.
func held() -> int:
	return you.pack.slots[hand].x


## The chore someone would take over if you gave them what is in your hand, or -1.
func chore_to_give(p: Person) -> int:
	var chore: Variant = TOOL_OF.find_key(held())
	return -1 if chore == null or chore == p.chore else chore


## What keeps you from making something, or an empty text if nothing does.
func why_not(item: int) -> String:
	if item == Item.LANTERN and has_lantern():
		return "You have a lantern already."
	var needs := PackedStringArray()
	for material: int in COSTS[item]:
		if have(material) < COSTS[item][material]:
			needs.append("%d more %s" % [COSTS[item][material] - have(material), ITEM_NAMES[material]])
	if not needs.is_empty():
		return "You need %s for that." % " and ".join(needs)
	return "Your pack is full. Put something away first." if not you.pack.can_take(item, MAKES.get(item, 1)) else ""


## Makes something out of what is in your pack and the stores, and puts it in your hand.
func craft(item: int) -> void:
	if why_not(item) != "":
		return
	_pay(COSTS[item])
	for n: int in MAKES.get(item, 1):
		hand = you.pack.add(item)
	if item == Item.LANTERN:
		oil = 1.0
	struck.emit(bench)


## What is in your hand to set down, as an Item, or -1.
func placing() -> int:
	return held() if BECOMES.has(held()) and not you.doing in [Doing.ASLEEP, Doing.PLAYING] else -1


## Whether the use key sets down what is in your hand. While something is in the way, you use that instead.
func can_set_down() -> bool:
	return placing() >= 0 and fits(placing(), site(placing()))


## Where something would go: right in front of you. For a bed this is the end with the pillow.
func site(building: int) -> Vector2i:
	var here := Vector2i(you.pos.floor())
	var ahead := here + _toward(you.face)
	if building == Item.BED and (ahead.y < here.y or (ahead.y == here.y and not is_free(building, ahead))):
		return ahead + Vector2i.UP
	return ahead


# The side that a direction points to most.
func _toward(way: Vector2) -> Vector2i:
	if absf(way.x) > absf(way.y):
		return Vector2i.RIGHT if way.x > 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if way.y > 0.0 else Vector2i.UP


## Every tile that something needs free: a pastime also needs its seats.
func footprint(building: int, tile: Vector2i) -> Array[Vector2i]:
	var tiles := Thing.tiles_of(BECOMES[building], tile)
	if building in Evenings.KINDS:
		tiles.append_array(evenings.seat_tiles(tile))
	return tiles


## Whether nothing stands where something would go. A door can also go into a wall. Apart from walls, nothing can go
## right before a door.
func is_free(building: int, tile: Vector2i) -> bool:
	if building == Item.DOOR and things.has(tile) and things[tile].kind == Kind.WALL:
		return true
	for t in footprint(building, tile):
		if ways.is_solid(t) or things.has(t) or evenings.is_seat(t):
			return false
	if building in [Item.WALL, Item.DOOR]:
		return true
	for t in Thing.tiles_of(BECOMES[building], tile):
		for side in Rooms.SIDES:
			if things.has(t + side) and things[t + side].kind == Kind.DOOR:
				return false
	return true


## Whether it is free, and nobody is in the way. You can stand where a seat will be.
func fits(building: int, tile: Vector2i) -> bool:
	if not is_free(building, tile):
		return false
	var taken := Thing.tiles_of(BECOMES[building], tile)
	for p: Person in helpers + [you]:
		var at := Vector2i(p.pos.floor())
		if at in taken or (p.doing == Doing.ASLEEP and at + Vector2i.DOWN in taken):
			return false
	return true


func _set_down() -> void:
	var building := placing()
	if building == Item.WALL:
		_wall_side = _toward(you.face)
		_wall_along = Vector2i.ZERO
	_put(building, site(building))


# Puts up one of what is in your hand. If there are more of them in your pack, the next one is in your hand.
func _put(building: int, tile: Vector2i) -> void:
	var left := you.pack.slots[hand].y - 1
	you.pack.slots[hand] = Vector2i(building, left) if left > 0 else Pack.EMPTY
	if left == 0 and you.pack.count(building) > 0:
		hand = you.pack.find(building)
	if things.has(tile):  # a door that goes into a wall
		_take_away(things[tile])
		if you.pack.room_for(Item.WALL) >= 0:
			you.pack.add(Item.WALL)
	struck.emit(add(BECOMES[building], tile))
	_after_building()


# Takes something you made back into your hand. When you are shut in with a full pack, a wall just comes down.
func _pick_up(thing: Thing) -> void:
	_take_away(thing)
	var item: int = BECOMES.find_key(thing.kind)
	if you.pack.room_for(item) >= 0:
		hand = you.pack.add(item)
	_after_building()


func _take_away(thing: Thing) -> void:
	for tile in thing.tiles():
		things.erase(tile)
		ways.open(tile)
	evenings.spots.erase(thing)
	rooms.pieces.erase(thing)
	rooms.beds.erase(thing)
	removed.emit(thing)


# Works out again which rooms there are, who sleeps where, and whether you have shut yourself in.
func _after_building() -> void:
	var closed := rooms.all.size()
	var finished := rooms.count_with_door()
	var festive := rooms.rec_rooms().size()
	rooms.survey(things)
	if rooms.count_with_door() > finished:
		told.emit("That makes a room! Put as many beds in it as you like.")
	elif rooms.all.size() > closed:
		told.emit("The walls are closed. Now it needs a door.")
	rooms.share(self)
	if rooms.rec_rooms().size() > festive:
		told.emit("Now you have a rec room! Evenings are better in here.")
	_look_for_a_way_out()
	rebuilt.emit()


func _look_for_a_way_out() -> void:
	var way := ways.route(you.pos, stores.centre())
	shut_in = (you.pos if way.is_empty() else way[-1]).distance_to(stores.centre()) > NEXT_TO


# With the key held down after you set down a wall, the wall goes on beside you as you walk, and it turns corners with you.
func _go_on_building() -> void:
	if not using or held() != Item.WALL:
		_wall_side = Vector2i.ZERO
	if _wall_side == Vector2i.ZERO or heading == Vector2.ZERO:
		return
	var here := Vector2i(you.pos.floor())
	var going := _toward(heading)
	if going == -_wall_side:
		if _wall_along != Vector2i.ZERO:
			_go_on_with(here + _wall_side + _wall_along)
		_wall_side = _wall_along
	if going != _wall_side:
		_wall_along = going
	if _wall_side == Vector2i.ZERO:
		return
	_go_on_with(here + _wall_side)
	var ahead: Thing = things.get(here + _wall_along)
	if ahead != null and ahead.kind == Kind.WALL:
		_go_on_with(here + _wall_side + _wall_along)


func _go_on_with(tile: Vector2i) -> void:
	if held() == Item.WALL and fits(Item.WALL, tile):
		_put(Item.WALL, tile)


func _pay(cost: Dictionary) -> void:
	for item: int in cost:
		for n in cost[item]:
			if you.pack.count(item) > 0:
				you.pack.remove(item)
			else:
				store[item] -= 1


func _usable(thing: Thing) -> bool:
	if thing.kind == Kind.STORES:
		return you.pack.gathered() > 0
	if thing.kind in Evenings.DOES:
		return thing != you.spot
	return thing.stock > 0 if YIELD.has(thing.kind) else thing.kind in [Kind.POND, Kind.BENCH, Kind.FIRE, Kind.BED]


# How close something is, counting what you face as a little closer. INF when out of reach.
func _nearness(at: Vector2) -> float:
	var away := you.pos.distance_to(at)
	return away - 0.5 * you.face.dot(you.pos.direction_to(at)) if away < REACH else INF


func _step_you(dt: float) -> void:
	_step_needs(you, dt)
	if you.doing == Doing.ASLEEP:
		you.rest = minf(1.0, you.rest + dt / SLEEP_SECONDS)
		if you.rest == 1.0 and phase() == Phase.DAY:
			you.doing = Doing.STANDING
			you.pos = bedside(you)
			you.face = Vector2.DOWN
			_look_for_a_way_out()
			told.emit("Day %d%s" % [day(), ". After that evening, your lantern burns longer." if you.joy > 0.2 else ""])
		return
	you.rest = maxf(0.0, you.rest - dt / AWAKE_SECONDS)
	if you.doing == Doing.PLAYING and heading == Vector2.ZERO and phase() != Phase.DAY:
		evenings.enjoy(self, you, dt)
		return
	you.spot = null
	var what: Variant = target() if using and (_busy_with != null or not can_set_down()) else null
	_busy_with = what if what is Thing else null
	if heading != Vector2.ZERO:
		you.face = heading.normalized()
		you.doing = Doing.WALKING
		you.work = 0.0
		var stride := you.face * minf(1.0, heading.length()) * YOUR_SPEED * _pace(you) * dt
		ways.tread(you.pos, stride.length())
		you.pos = ways.push_clear(you.pos + stride)
		_go_on_building()
	elif _busy_with != null and _work_on(you, _busy_with, dt):
		you.doing = Doing.WORKING
		you.face = you.pos.direction_to(_busy_with.centre())
	else:
		you.doing = Doing.STANDING
		you.work = 0.0


func _go_to_bed() -> void:
	if you.bed == null:
		you.camp = free_spot(you)
	you.doing = Doing.ASLEEP
	you.pos = you.lies_at()
	you.work = 0.0
	you.spot = null


# They take the tool from your hand. If they had one already, you get that one back.
func _hand_over(p: Person) -> void:
	var chore := chore_to_give(p)
	you.pack.slots[hand] = Pack.EMPTY if p.chore < 0 else Vector2i(TOOL_OF[p.chore], 1)
	p.chore = chore
	p.goal = null
	p.met = true
	said.emit(p, WELL_SUITED if chore == p.knack else ILL_SUITED % ITEM_NAMES[TOOL_OF[p.knack]])


func _chat(p: Person) -> void:
	p.met = true
	p.face = p.pos.direction_to(you.pos)
	var lack := p.lack(HELPERS_LOW)
	if lack == Person.Need.REST and p.bed == null and not p.sleeps_out:
		said.emit(p, BAD_SLEEP)
	elif lack >= 0:
		said.emit(p, LACKS[lack])
	elif p.chore < 0:
		said.emit(p, PASTS[p.knack])
	elif not p.has_told or (not evenings.has(p.loves) and _rng.randf() < 0.4):
		p.has_told = true
		said.emit(p, Evenings.WISHES[p.loves])
	elif phase() == Phase.DAY:
		said.emit(p, Evenings.AFTERWARDS if p.joy > Evenings.LIKED and _rng.randf() < 0.5 else _pick(AT_WORK))
	else:
		var at_play := Evenings.IN_REC_ROOM if p.doing == Doing.PLAYING and evenings.comfort(self, p.spot) > 1.0 else Evenings.AT_PLAY
		said.emit(p, _pick(at_play if p.doing == Doing.PLAYING else AT_THE_FIRE))


func _pick(lines: Array[String]) -> String:
	return lines[_rng.randi_range(0, lines.size() - 1)]


# ---- chores, shared by you and your helpers ----

# One moment of work on a thing. Returns false if there is nothing to be done there.
func _work_on(p: Person, thing: Thing, dt: float) -> bool:
	if thing.kind == Kind.FIRE:
		var wood := have(Item.WOOD) if p == you else p.pack.count(Item.WOOD)
		if thing.stock >= FIRE_HOLDS or wood == 0:
			return false
		p.task = -1
		p.work += dt / FEED_SECONDS
		if p.work >= 1.0:
			p.work = 0.0
			thing.stock += 1
			if p == you:
				_pay({Item.WOOD: 1})
			else:
				p.pack.remove(Item.WOOD)
			struck.emit(thing)
		return true
	if not SOURCE.has(thing.kind) or not _usable(thing) or p.pack.room_for(SOURCE[thing.kind]) < 0:
		return false
	var item: int = SOURCE[thing.kind]
	p.task = item
	p.work += dt / GATHER_SECONDS[item] / _slowness(p, item)
	if p.work >= 1.0:
		p.work = 0.0
		p.pack.add(item)
		if YIELD.has(thing.kind):
			thing.stock -= 1
			thing.grow_in = REGROW[thing.kind]
			if not _growing.has(thing):
				_growing.append(thing)
		struck.emit(thing)
		gained.emit(p.pos, item)
	return true


# How much longer a chore takes someone than it takes you with the right tool. Yours helps from inside your pack.
func _slowness(p: Person, item: int) -> float:
	if p == you:
		return 1.0 if you.pack.count(TOOL_OF[item]) > 0 else BARE_HANDS
	return (KNACK_SLOWER if p.knack == item else HELPER_SLOWER) / _vigour(p)


func _unload(p: Person) -> void:
	for item in MATERIALS:
		store[item] += p.pack.count(item)
	p.pack.drop_gathered()
	struck.emit(stores)


# People eat and drink on their own: you from your pack, and everyone from the stores when at home.
func _step_needs(p: Person, dt: float) -> void:
	for item: int in [Item.FOOD, Item.WATER]:
		p.needs[item] = maxf(0.0, p.needs[item] - dt / NEED_SECONDS)
		if p.needs[item] > MEAL_AT:
			continue
		if p == you and p.pack.count(item) > 0:
			p.pack.remove(item)
		elif store[item] > 0 and (p != you or p.pos.distance_to(stores.centre()) < HOMELY):
			store[item] -= 1
		else:
			continue
		p.needs[item] += MEAL


func _pace(p: Person) -> float:
	return _vigour(p) * ways.pace(p.pos)


# You keep going until something has run out. Helpers slow down once they are low on it, and a good evening makes
# them faster.
func _vigour(p: Person) -> float:
	if p == you:
		return WEAK_PACE if p.lack(0.0) >= 0 else 1.0
	return (WEAK_PACE if p.lack(HELPERS_LOW) >= 0 else 1.0) * (1.0 + Evenings.SPIRIT * p.joy)


# ---- helpers ----

# The first stranger finds you at the first dusk, or night, when a fire burns near your stores.
func _step_newcomer() -> void:
	if _welcomed or phase() == Phase.DAY:
		return
	var fire := _home_fire()
	if fire == null or fire.glow < 0.5:
		return
	_welcomed = true
	_settle_in(_folk.meet(Vector2(0.5, ROAD_Y + 0.5)))
	told.emit("Someone has seen your fire.")


func _settle_in(p: Person) -> void:
	helpers.append(p)
	p.camp = free_spot(p)
	rooms.share(self)


## Where someone stands before they lie down.
func bedside(p: Person) -> Vector2:
	var side := rooms.side_of(self, p.bed) if p.bed != null else p.camp
	return ways.push_clear(p.bed.centre()) if side == Vector2.INF else side


# The fire people gather at: the one closest to the stores, if any is close enough.
func _home_fire() -> Thing:
	var best: Thing = null
	var closest := 14.0
	for fire in fires:
		if fire.centre().distance_to(stores.centre()) < closest:
			closest = fire.centre().distance_to(stores.centre())
			best = fire
	return best


## Whether a bedroll can lie on a tile. It is longer than a tile, so the one below has to be free too.
func is_open_ground(tile: Vector2i) -> bool:
	return rooms.at(tile) == null and is_free(Item.FIRE, tile) and is_free(Item.FIRE, tile + Vector2i.DOWN)


## A place for a bedroll, close to the fire, or to the stores while there is none.
func free_spot(p: Person) -> Vector2:
	var fire := _home_fire()
	var around := fire if fire != null else stores
	for ring: float in [1.6, 2.3, 3.2, 4.2]:
		for k in 8:
			var tile := Vector2i((around.centre() + Vector2.from_angle(PI * 0.75 + k * TAU / 8.0) * ring).floor())
			var taken := helpers.any(func(o: Person) -> bool: return o != p and o.bed == null and Vector2i(o.camp.floor()) == tile)
			if not taken and is_open_ground(tile):
				return Vector2(tile) + MIDDLE
	return around.centre() + Vector2(0.0, 1.2)


# Where someone sits in the evening: around the fire, each on their own side of it.
func _seat(p: Person) -> Vector2:
	var fire := _home_fire()
	var around := fire if fire != null else stores
	for k in 8:
		var at := around.centre() + Vector2.from_angle(helpers.find(p) * 2.1 + k * TAU / 8.0) * 1.3
		if not ways.is_solid(Vector2i(at.floor())):
			return at
	return bedside(p)


func _step_helper(p: Person, dt: float) -> void:
	_step_needs(p, dt)
	if not p.met and you.doing != Doing.ASLEEP and p.pos.distance_to(you.pos) < 3.0:
		p.met = true
		said.emit(p, "I saw your fire from the road. May I stay?")
	if p.doing in [Doing.WALKING, Doing.WORKING]:
		p.rest = maxf(0.0, p.rest - dt / AWAKE_SECONDS)
	if phase() != Phase.DUSK:
		p.spot = null
	if phase() == Phase.NIGHT:
		if p.doing == Doing.ASLEEP:
			if p.bed != null or p.sleeps_out or p.rest < BEDROLL_REST:
				p.rest = minf(1.0, p.rest + dt / SLEEP_SECONDS)
			return
		if p.pack.gathered() > 0:
			_deliver(p, dt)
		elif _go(p, bedside(p), dt, 0.1):
			p.doing = Doing.ASLEEP
			p.pos = p.lies_at()
		elif _is_stuck(p):  # they lie down where they are
			p.bed = null
			p.camp = p.pos
		return
	if p.doing == Doing.ASLEEP:
		p.doing = Doing.STANDING
		p.pos = bedside(p)
		rooms.share(self)
	if p.pack.gathered() >= p.pack.slots.size() or (p.pack.gathered() > 0 and phase() == Phase.DUSK):
		_deliver(p, dt)
	elif phase() == Phase.DUSK:
		_unwind(p, dt)
	elif p.chore < 0:
		_sit_down(p, dt)
	else:
		_gather(p, dt)


# In the evening people go to a pastime, or sit by the fire if there is none for them.
func _unwind(p: Person, dt: float) -> void:
	evenings.choose(self, p)
	if p.spot == null:
		_sit_down(p, dt)
	elif _go(p, evenings.seat(p.spot, p.chair), dt, 0.1):
		p.doing = Doing.PLAYING
		p.face = p.pos.direction_to(p.spot.centre())
		evenings.enjoy(self, p, dt)
		if not p.settled and p.spot.kind == p.loves and p.joy > 0.2 and you.doing == Doing.PLAYING and you.spot == p.spot:
			_open_up(p)
	elif _is_stuck(p):
		p.barred.append(p.spot)


# You have sat down with them at what they love: they tell you about it, and from now on this is their home.
func _open_up(p: Person) -> void:
	p.settled = true
	for n in EXTRA_ROOM:
		p.pack.slots.append(Pack.EMPTY)
	said.emit(p, Evenings.STORIES[p.loves])
	told.emit("%s feels at home here now, and will carry more." % p.name)


func _sit_down(p: Person, dt: float) -> void:
	if p.doing == Doing.SITTING and p.route_layout == ways.layout:
		return
	if _go(p, _seat(p), dt, 0.1):
		p.doing = Doing.SITTING
		var fire := _home_fire()
		p.face = p.pos.direction_to((fire if fire != null else stores).centre())


func _gather(p: Person, dt: float) -> void:
	if p.goal == null or not _usable(p.goal) or SOURCE[p.goal.kind] != p.chore:
		p.goal = _find_source(p)
		p.work = 0.0
	if p.goal == null:
		if p.pack.gathered() > 0:
			_deliver(p, dt)
		else:
			_sit_down(p, dt)
	elif _go(p, p.goal.centre(), dt, 1.1) and _work_on(p, p.goal, dt):
		p.doing = Doing.WORKING
	elif _is_stuck(p):
		p.barred.append(p.goal)
		p.goal = null


# The handiest source for their chore: close to them and to the stores, out of the woods, and not someone else's.
func _find_source(p: Person) -> Thing:
	var best: Thing = null
	var closest := INF
	for thing in _sources:
		if SOURCE[thing.kind] != p.chore or not _usable(thing) or thing in p.barred or thing.tile.x > GLOOM_FROM - 2.0:
			continue
		var trek := thing.centre().distance_to(p.pos) + thing.centre().distance_to(stores.centre())
		if trek >= closest or (thing.kind != Kind.POND and helpers.any(func(o: Person) -> bool: return o != p and o.goal == thing)):
			continue
		closest = trek
		best = thing
	return best


# Wood goes to a fire that has room for it first, and everything else to the stores.
func _deliver(p: Person, dt: float) -> void:
	var fire := _home_fire()
	if p.pack.count(Item.WOOD) > 0 and fire != null and fire.stock < FIRE_HOLDS:
		if _go(p, fire.centre(), dt, 1.1) and _work_on(p, fire, dt):
			p.doing = Doing.WORKING
	elif _go(p, stores.centre(), dt, 1.1):
		p.doing = Doing.STANDING
		p.work = 0.0
		_unload(p)


# Walks a helper toward a point. Returns true once within reach of it, or next to it with no way to get closer.
func _go(p: Person, at: Vector2, dt: float, reach: float) -> bool:
	if p.route_layout != ways.layout:
		p.barred.clear()
	if p.route_to != at or p.route_layout != ways.layout:
		p.route = ways.route(p.pos, at)
		p.route_to = at
		p.route_layout = ways.layout
	if p.pos.distance_to(at) <= reach or (p.route.is_empty() and p.pos.distance_to(at) < NEXT_TO):
		p.face = p.pos.direction_to(at) if p.pos.distance_to(at) > 0.2 else p.face
		return true
	p.work = 0.0
	if p.route.is_empty():
		p.doing = Doing.STANDING
		return false
	p.doing = Doing.WALKING
	p.face = p.pos.direction_to(p.route[0])
	var stride := THEIR_SPEED * _pace(p) * dt
	ways.tread(p.pos, stride)
	p.pos = p.pos.move_toward(p.route[0], stride)
	if p.pos == p.route[0]:
		p.route.remove_at(0)
	return false


# Whether there is no way to where they want to go, as far as they have got.
func _is_stuck(p: Person) -> bool:
	return p.route.is_empty() and p.doing == Doing.STANDING and p.pos.distance_to(p.route_to) >= NEXT_TO


# ---- the one who is lost ----

func _step_lost(dt: float) -> void:
	if not following:
		_call_in -= dt
		var away := you.pos.distance_to(lost.pos)
		if _call_in <= 0.0 and you.doing != Doing.ASLEEP and you.pos.x > GLOOM_FROM - 4.0 and away < CALL_CARRIES and away > 2.5:
			_call_in = CALL_EVERY
			said.emit(lost, _pick(CALLS))
		return
	if _crumbs.is_empty() or _crumbs[-1].distance_to(you.pos) > 0.25:
		_crumbs.append(you.pos)
	lost.doing = Doing.STANDING
	if lost.pos.distance_to(you.pos) > 0.9:
		lost.doing = Doing.WALKING
		lost.face = lost.pos.direction_to(_crumbs[0])
		lost.pos = lost.pos.move_toward(_crumbs[0], YOUR_SPEED * 1.5 * dt)
		if lost.pos.distance_to(_crumbs[0]) < 0.05 and _crumbs.size() > 1:
			_crumbs.remove_at(0)
	if you.pos.distance_to(stores.centre()) < HOMELY:
		var found := lost
		lost = null
		following = false
		found.met = true
		_settle_in(found)
		told.emit("%s is safe." % found.name)
		said.emit(found, "A fire. A real fire! Thank you.")


# ---- the dark ----

## The dark has caught you: you come round at home, and whatever you gathered is gone. What you made stays with you.
func fall() -> void:
	falls += 1
	you.pack.drop_gathered()
	you.rest = 0.0
	if following:
		following = false
		lost.pos = hideout
		lost.doing = Doing.SITTING
	_go_to_bed()
	told.emit("The dark caught you. You lost what you gathered.")


# ---- what stands in the valley ----

func add(kind: int, tile: Vector2i) -> Thing:
	var thing := Thing.new()
	thing.kind = kind
	thing.tile = tile
	thing.stock = YIELD.get(kind, 0)
	for t in thing.tiles():
		things[t] = thing
		if kind != Kind.DOOR:
			ways.close(t)
	if kind == Kind.FIRE:
		fires.append(thing)
	if kind in Evenings.DOES:
		evenings.spots.append(thing)
	if kind in [Kind.WALL, Kind.DOOR]:
		rooms.pieces.append(thing)
	if kind == Kind.BED:
		rooms.beds.append(thing)
	if SOURCE.has(kind):
		_sources.append(thing)
	added.emit(thing)
	return thing


# Doors open for whoever is about to walk through, and fall shut behind them.
func _swing_doors(dt: float) -> void:
	for piece in rooms.pieces:
		if piece.kind == Kind.DOOR:
			var used := (helpers + [you]).any(func(p: Person) -> bool: return p.doing != Doing.ASLEEP and p.pos.distance_to(piece.centre()) < 0.9)
			piece.ajar = move_toward(piece.ajar, 1.0 if used else 0.0, dt * 5.0)
