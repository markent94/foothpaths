class_name World
extends RefCounted
## The valley and its rules: plain data with no scene nodes, so it runs headless and in tests.
##
## You are one person, and at first you do every chore by hand: pick berries, draw water, chop wood,
## break stone, feed the fire. At the workbench you make tools, which speed up your own chores. But give
## someone a tool and they take that chore over from then on, in their own way. The first of them is a
## stranger who sees your fire at dusk; another is lost in the woods to the east, where it is dark even
## by day. Old beacons stand in those woods. Every one that you light burns for good, and brings someone new. Off the way
## to them you find glowcaps, which shine wherever you put them, and trunks with keepsakes for your home.
##
## Everything you carry sits in the slots of your pack, and one of those slots is in your hand. That is
## what you give away or set down, or put away in the stores. The use key uses what is closest; the mouse
## uses what you point at, and it builds.
##
## Murks live in the dark and never step into the light. A lantern keeps them off for as long as it
## burns. Without light they catch you, and you come round at home without what you gathered.
##
## Items describes everything you can carry. Routine (how helpers spend their day), Murks, Evenings (what people do after
## work), Building (setting things down), Rooms (what walls close off, and who sleeps where), Folk (who turns up), Ways (getting
## around) and Planting (laying out the map) hold the rest of the rules.
##
## Distances are in tiles and times in seconds.

signal added(thing: Thing)  # something new stands in the valley
signal removed(thing: Thing)
signal rebuilt  # walls, doors or floors have changed
signal struck(thing: Thing)  # a blow landed, or a piece came off
signal regrown(thing: Thing)
signal gained(at: Vector2, item: int)
signal said(who: Person, line: String)
signal told(text: String)  # news worth a line across the screen
signal bench_used  # you want to make something

enum Item { FOOD, WATER, WOOD, STONE, AXE, BASKET, BUCKET, PICK, LANTERN, FIRE, WALL, DOOR, BED, GAMES, DRUM, FLOWERS, PLANKS, PAVING, LOGS, GLOWCAP, CHAIR, CLOCK, BOOKS, MUSIC, GLOBE, STOVE }
enum Kind { TREE, BUSH, ROCK, POND, THICKET, STORES, BENCH, FIRE, WALL, DOOR, BED, GAMES, DRUM, FLOWERS, BEACON, TRUNK, GLOWCAP, CHAIR, CLOCK, BOOKS, MUSIC, GLOBE, STOVE }
enum Phase { DAY, DUSK, NIGHT }
enum Doing { STANDING, WALKING, WORKING, SITTING, PLAYING, ASLEEP }

const W := 134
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
const SCARED_PACE := 1.5  # helpers who run from the dark
const WEAK_PACE := 0.6  # how fast you walk, and helpers walk and work, while weak
const REACH := 1.35  # how far you can use things from
const NEXT_TO := 1.6  # how far apart the middles of two tiles side by side are at most, and a little more
const PEOPLE_FIRST := 0.4  # how much closer people count as being, so that you can talk beside a fire
const STANDS := {Kind.TREE: 2, Kind.BEACON: 2, Kind.POND: 0, Kind.BED: 0, Kind.GLOWCAP: 0}  # how many tiles up something can be pointed at; 1 if not listed
const SLOTS := 8  # in your pack
const STACK := 8  # how many of the same piece fit in a slot
const THEIR_ROOM := 4  # how many pieces a helper carries
const HOMELY := 8.0  # how close to the stores counts as being at home

const NEED_SECONDS := 240.0  # from full to starving, and from full to parched
const MEAL_AT := 0.6  # people eat and drink once they are down to this
const MEAL := 0.4
const AWAKE_SECONDS := 300.0  # from fully rested to worn out
const SLEEP_SECONDS := 60.0
const HELPERS_LOW := 0.25  # helpers with this little left of something are weak, and you can see it

const SOURCE := {Kind.TREE: Item.WOOD, Kind.BUSH: Item.FOOD, Kind.ROCK: Item.STONE, Kind.POND: Item.WATER}
const YIELD := {Kind.TREE: 3, Kind.BUSH: 4, Kind.ROCK: 4}  # a pond never runs dry
const REGROW := {Kind.TREE: 150.0, Kind.BUSH: 110.0, Kind.ROCK: 200.0}  # since something was last taken
const BARE_HANDS := 2.2  # how much longer a chore takes you without the tool for it
const HELPER_SLOWER := 6.0  # how much longer a helper takes
const KNACK_SLOWER := 3.0  # and how much longer at what they are good at
const FEED_SECONDS := 0.35  # to put one wood on a fire

const FIRE_HOLDS := 6  # how much wood fits on a fire
const BURN_SECONDS := 28.0  # how long one wood burns
const FIRE_LIGHT := 6.5
const EMBER_LIGHT := 1.0  # a fire with nothing to burn: that keeps nobody safe
const BEACON_LIGHT := 9.0
const GLOWCAP_LIGHT := 2.0
const CANDLE_LIGHT := 1.7  # beside whoever is lost
const LANTERN_LIGHT := 3.8
const LANTERN_SECONDS := 60.0
const LANTERN_LOW := 15.0  # it shrinks over this many last seconds
const FAR_OUT := 10.0  # how far from the meadow or a lit beacon it starts to burn faster
const THIRST := 0.3  # and how much faster for every tile beyond that
const REFILL_SECONDS := 4.0
const REFILL_FROM := 3.0  # how close to a fire it fills up

const CALL_EVERY := 6.0  # how often the lost one calls out
const CALL_CARRIES := 32.0

const ONLY_ONE := {Item.LANTERN: "You have a lantern already.", Item.LOGS: "You can only carry one log bundle at a time."}

const WELL_SUITED := "This is what I do best. Leave it to me."
const ILL_SUITED := "I'll manage. I'd be quicker with a %s, mind."
const AT_WORK: Array[String] = ["Off you go. I've got this.", "It's good to have something to do again.", "I like it here, you know."]
const AT_THE_FIRE: Array[String] = ["Sit a while. They won't come into the light.", "It's been long since I slept this well.", "Nice fire."]
const LACKS: Array[String] = ["I'm hungry, and there is no food in the stores.", "My throat is dry. We are out of water.", "I'm worn out. It's been a long day."]  # by Person.Need
const BAD_SLEEP := "I'm so tired. I can't sleep well on the ground."
const CALLS: Array[String] = ["Hello? Is somebody there?", "Over here!", "Please, my candle is nearly out!"]

var time := 0.0
var things := {}  # Vector2i -> Thing
var floors := {}  # Vector2i -> the Item it is laid with
var ways := Ways.new(things, floors)
var fires: Array[Thing] = []
var beacons: Array[Thing] = []  # from the closest to the furthest
var trunks: Array[Thing] = []
var glowcaps: Array[Thing] = []  # the wild ones, and those that you have set down
var sources: Array[Thing] = []  # everything people gather from
var stores: Thing
var bench: Thing
var store := PackedInt32Array([3, 3, 0, 0])  # what is in the stores, by Item
var kept := {}  # what you made and put away in the stores: Item -> how many
var lights: Array[Vector3] = []  # x, y, radius
var murks: Murks
var evenings := Evenings.new()
var rooms := Rooms.new()
var building := Building.new()

var you: Person
var helpers: Array[Person] = []
var lost: Person  # whoever is still out in the woods, or null
var following := false  # the lost one is on your heels
var hideout: Vector2  # where the lost one waits
var heading := Vector2.ZERO  # which way you are trying to walk
var using := false  # the use key is held down, or the mouse button on something you use
var hand := 0  # which slot of your pack is in your hand
var oil := 1.0  # how full the lantern is
var falls := 0  # how often the dark has caught you
var shut_in := false  # there is no way from you to the stores

var _growing: Array[Thing] = []
var _busy_with: Thing  # what you are working on while the use key is down
var _call_in := 2.0
var _was_thirsty := false  # your lantern has just burned at twice its speed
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
	Planting.meadow(self, _rng)
	hideout = Planting.woods(self, _rng)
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
			p.is_scared = false
	for i in range(_growing.size() - 1, -1, -1):
		var thing := _growing[i]
		thing.grow_in -= dt
		if thing.grow_in <= 0.0:
			thing.stock = YIELD[thing.kind]
			_growing.remove_at(i)
			regrown.emit(thing)
	for fire in fires:
		_step_fire(fire, dt)
	for beacon in beacons:
		beacon.glow = move_toward(beacon.glow, 1.0 if beacon.is_lit else 0.0, dt * 0.4)
	_step_you(dt)
	_step_lantern(dt)
	_swing_doors(dt)
	lights = _find_lights()
	_folk.step(self)
	for p in helpers:
		Routine.step(self, p, dt)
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


## How much faster than usual a lantern burns somewhere: the further into the woods and from any lit beacon, the faster.
func lantern_thirst(at: Vector2) -> float:
	var away := at.x - GLOOM_FROM
	for beacon in beacons:
		if beacon.is_lit:
			away = minf(away, at.distance_to(beacon.centre()))
	return 1.0 + THIRST * maxf(0.0, away - FAR_OUT)


## How far your lantern reaches right now; 0 while it is not burning.
func lantern_light() -> float:
	if not has_lantern() or oil <= 0.0 or you.doing == Doing.ASLEEP or not (is_dark(you.pos) or phase() == Phase.DUSK):
		return 0.0
	return LANTERN_LIGHT * clampf(oil * lantern_lasts() / LANTERN_LOW, 0.4, 1.0)


func _find_lights() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for fire in fires:
		found.append(_light(fire.centre(), fire_light(fire)))
	for beacon in beacons:
		if beacon.is_lit:
			found.append(_light(beacon.centre(), BEACON_LIGHT * beacon.glow))
	for glowcap in glowcaps:
		found.append(_light(glowcap.centre(), GLOWCAP_LIGHT))
	for room in rooms.all:
		found.append(room.light())
	if lost != null:
		found.append(_light(hideout, CANDLE_LIGHT))
	if lantern_light() > 0.0:  # yours always comes last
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


# The lantern burns only where nothing else gives light, and fills up again beside a fire or a lit beacon, or in a room.
func _step_lantern(dt: float) -> void:
	if not has_lantern():
		return
	var before := oil * lantern_lasts()
	var flames := fires + beacons.filter(func(b: Thing) -> bool: return b.is_lit)
	if flames.any(func(f: Thing) -> bool: return f.centre().distance_to(you.pos) < REFILL_FROM) or rooms.at(Vector2i(you.pos.floor())) != null:
		oil = minf(1.0, oil + dt / REFILL_SECONDS)
	elif lantern_light() > 0.0 and is_dark(you.pos) and not lights.slice(0, -1).any(func(l: Vector3) -> bool: return you.pos.distance_to(Vector2(l.x, l.y)) < l.z):
		oil = maxf(0.0, oil - dt * lantern_thirst(you.pos) / lantern_lasts())
		var is_thirsty := lantern_thirst(you.pos) > 2.0
		if is_thirsty and not _was_thirsty:
			told.emit("Your lantern burns much faster this far out.")
		_was_thirsty = is_thirsty
		var after := oil * lantern_lasts()
		if before >= lantern_lasts() * 0.5 and after < lantern_lasts() * 0.5:
			told.emit("Your lantern is half empty.")
		elif before >= LANTERN_LOW and after < LANTERN_LOW:
			told.emit("Your lantern is going out. Get to a light!")


# ---- you ----

## What you could use from where you stand: a Thing, a Person, or null. What you point at comes before what is closest.
func target() -> Variant:
	if you.doing == Doing.ASLEEP:
		return null
	if using and _busy_with != null and usable(_busy_with) and _busy_with.centre().distance_to(you.pos) < REACH:
		return _busy_with
	if reaches(under_mouse()):
		return under_mouse()
	var best: Variant = null
	var closest := INF
	var here := Vector2i(you.pos.floor())
	for y in range(here.y - 2, here.y + 3):
		for x in range(here.x - 2, here.x + 3):
			var thing: Thing = things.get(Vector2i(x, y))
			if thing != null and usable(thing) and _nearness(thing.closest(you.pos)) < closest:
				closest = _nearness(thing.closest(you.pos))
				best = thing
	for p in _company():
		# A free seat beside someone comes before talking to them, until you sit down yourself. And whoever hides in your
		# house does not keep you from your bed.
		var sit_first := p.doing == Doing.PLAYING and you.spot != p.spot and chore_to_give(p) < 0 and evenings.free_chair(self, p.spot, you) >= 0
		if not sit_first and not is_hiding(p) and _nearness(p.pos) - PEOPLE_FIRST < closest:
			closest = _nearness(p.pos) - PEOPLE_FIRST
			best = p
	return best


# Everyone you could talk to.
func _company() -> Array[Person]:
	var people := helpers.filter(func(p: Person) -> bool: return p.doing != Doing.ASLEEP)
	if lost != null and not following:
		people.append(lost)
	return people


## What you point at with the mouse that you could use, while you mean what is under it: a Thing, a Person, or null.
func under_mouse() -> Variant:
	return pointed_at() if building.is_aiming else null


## What you could use where the mouse is, near or far: a Thing, a Person, or null.
func pointed_at() -> Variant:
	for p in _company():
		if absf(p.pos.x - building.aim.x) < 0.4 and building.aim.y > p.pos.y - 1.2 and building.aim.y < p.pos.y + 0.2:
			return p
	for up in 3:
		var thing: Thing = things.get(Vector2i(building.aim.floor()) + Vector2i(0, up))
		if thing != null and usable(thing) and up <= STANDS.get(thing.kind, 1):
			return thing
	return null


## Whether you are close enough to something to use it.
func reaches(what: Variant) -> bool:
	return what != null and you.pos.distance_to(what.pos if what is Person else what.closest(you.pos)) < REACH


## What using the target does, as [text, possible]. The text is empty if there is no target.
func prompt(what: Variant) -> Array:
	if what is Person:
		if what == lost:
			return ["Take %s home" % lost.name, true]
		if chore_to_give(what) >= 0 and what.chore >= 0:
			return ["Swap %s's %s for the %s" % [what.name, Items.name[Items.tool[what.chore]], Items.name[held()]], true]
		if chore_to_give(what) >= 0:
			return ["Give %s the %s" % [what.name, Items.name[held()]], true]
		return ["Talk to %s" % what.name, true]
	if what is Thing:
		if what.kind == Kind.STORES:
			if you.pack.gathered() > 0:
				return ["Put away what you gathered", true]
			var many := you.pack.slots[hand].y
			return ["Put %s away" % ("the " + Items.name[held()] if many == 1 else "%d %ss" % [many, Items.name[held()]]), true]
		if what.kind == Kind.BENCH:
			return ["Make something", true]
		if what.kind == Kind.FIRE:
			var level := "%d of %d wood on it" % [what.stock, FIRE_HOLDS]
			if what.stock >= FIRE_HOLDS:
				return ["Enough wood for the night", false]
			return ["Add wood, %s" % level, true] if have(Item.WOOD) > 0 else ["Needs wood, %s" % level, false]
		if what.kind == Kind.BEACON:
			return ["Light the beacon", true] if you.pack.count(Item.LOGS) > 0 else ["Needs a log bundle", false]
		if what.kind in [Kind.TRUNK, Kind.GLOWCAP]:
			if you.pack.room_for(what.holds if what.kind == Kind.TRUNK else what.item) < 0:
				return ["Your pack is full", false]
			return ["Open the trunk" if what.kind == Kind.TRUNK else "Pick the glowcap", true]
		if what.item in Items.does and phase() == Phase.DAY:
			return ["Wait until evening", false]
		if what.item in Items.does:
			return [Items.does[what.item], true] if evenings.free_chair(self, what, you) >= 0 else ["Every seat is taken", false]
		if what.kind == Kind.BED:
			var sleeper := rooms.sleeper(self, what)
			if not sleeper in [you, null]:
				return ["%s sleeps here" % sleeper.name, false]
			if may_sleep():
				return ["Sleep until morning", true]
			var problem := rooms.problem(self, what)
			return ["You are not tired yet" if sleeper == you else "Nobody sleeps here yet" if problem == "" else problem, false]
		if you.pack.room_for(SOURCE[what.kind]) < 0:
			return ["Your pack is full", false]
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


## The mouse was clicked. What is in your hand goes down where you point. If it can't, or there is nothing to set down, you
## use what you point at. Returns whether you did, so that a chore goes on while the button stays down.
func click() -> bool:
	if building.press(self) or not reaches(under_mouse()):
		return false
	use()
	return true


## The use key was pressed. Chores go on for as long as it stays down; everything else happens once.
func use() -> void:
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
	elif what is Thing and what.kind == Kind.STORES and you.pack.gathered() > 0:
		unload(you)
	elif what is Thing and what.kind == Kind.STORES:
		_put_away()
	elif what is Thing and what.kind == Kind.BENCH:
		bench_used.emit()
	elif what is Thing and what.kind == Kind.BEACON and prompt(what)[1]:
		_light_beacon(what)
	elif what is Thing and what.kind == Kind.TRUNK and prompt(what)[1]:
		_open_trunk(what)
	elif what is Thing and what.kind == Kind.GLOWCAP and prompt(what)[1]:
		_take_away(what)
		hand = you.pack.add(what.item)
		gained.emit(you.pos, what.item)
	elif what is Thing and what.kind == Kind.BED and prompt(what)[1]:
		you.bed = what
		rooms.share(self)
		_go_to_bed()
	elif what is Thing and what.item in Items.does and prompt(what)[1]:
		you.chair = evenings.free_chair(self, what, you)
		you.spot = what
		you.pos = evenings.seat(what, you.chair)
		you.face = you.pos.direction_to(what.centre())
		you.doing = Doing.PLAYING


func _light_beacon(beacon: Thing) -> void:
	you.pack.remove(Item.LOGS)
	beacon.is_lit = true
	struck.emit(beacon)
	told.emit("The old beacon burns again. Someone is bound to see it.")


func _open_trunk(trunk: Thing) -> void:
	trunk.stock = 0
	hand = you.pack.add(trunk.holds)
	struck.emit(trunk)
	told.emit("You found a %s! Now bring it home." % Items.name[trunk.holds])


func lit_beacons() -> int:
	return beacons.filter(func(b: Thing) -> bool: return b.is_lit).size()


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
	var chore: Variant = Items.tool.find_key(held())
	return -1 if chore == null or chore == p.chore else chore


## How many of something you get at once at the workbench. What you have put away comes out again before you make more.
func batch(item: int) -> int:
	var many: int = Items.batch.get(item, 1)
	return mini(many, kept[item]) if kept.has(item) else many


## What keeps you from making something, or from taking it out, or an empty text if nothing does.
func why_not(item: int) -> String:
	if item in ONLY_ONE and you.pack.count(item) > 0:
		return ONLY_ONE[item]
	var needs := PackedStringArray()
	for material: int in Items.cost[item] if not kept.has(item) else {}:
		if have(material) < Items.cost[item][material]:
			needs.append("%d more %s" % [Items.cost[item][material] - have(material), Items.name[material]])
	if not needs.is_empty():
		return "You need %s for that." % " and ".join(needs)
	return "Your pack is full. Put something away first." if not you.pack.can_take(item, batch(item)) else ""


## Makes something out of what is in your pack and the stores, or takes out what you have put away, and puts it in your hand.
func craft(item: int) -> void:
	if why_not(item) != "":
		return
	var many := batch(item)
	if kept.has(item):
		kept[item] -= many
		if kept[item] == 0:
			kept.erase(item)
	else:
		_pay(Items.cost[item])
		if item == Item.LANTERN:
			oil = 1.0
	for n in many:
		hand = you.pack.add(item)
	struck.emit(bench)


# Keeps what is in your hand in the stores.
func _put_away() -> void:
	keep(held(), you.pack.slots[hand].y)
	you.pack.slots[hand] = Pack.EMPTY
	struck.emit(stores)
	told.emit("You can take that out again at the workbench.")


func keep(item: int, many: int) -> void:
	kept[item] = kept.get(item, 0) + many


## What is in your hand to set down, as an Item, or -1.
func placing() -> int:
	return held() if (held() in Items.becomes or held() in Items.floors) and not you.doing in [Doing.ASLEEP, Doing.PLAYING] else -1


## Lays a floor on a tile, in place of any other.
func lay(item: int, tile: Vector2i) -> void:
	floors[tile] = item
	ways.notice_floor(tile)


func take_up(tile: Vector2i) -> void:
	floors.erase(tile)
	ways.notice_floor(tile)


func _take_away(thing: Thing) -> void:
	for tile in thing.tiles():
		things.erase(tile)
		ways.open(tile)
	fires.erase(thing)
	glowcaps.erase(thing)
	evenings.spots.erase(thing)
	rooms.pieces.erase(thing)
	rooms.beds.erase(thing)
	removed.emit(thing)


# Works out again which rooms there are, who sleeps where, and whether you have shut yourself in.
func _after_building() -> void:
	var closed := rooms.all.size()
	var finished := rooms.count_with_door()
	var festive := rooms.rec_rooms().size()
	var keepsakes := rooms.keepsakes_in_use()
	rooms.survey(things)
	if rooms.count_with_door() > finished:
		told.emit("That makes a room! Put as many beds in it as you like.")
	elif rooms.all.size() > closed:
		told.emit("The walls are closed. Now it needs a door.")
	rooms.share(self)
	if rooms.rec_rooms().size() > festive:
		told.emit("Now you have a rec room! Evenings are better in here.")
	elif rooms.keepsakes_in_use() > keepsakes:
		told.emit("Evenings in here are even better now.")
	_look_for_a_way_out()
	rebuilt.emit()


func _look_for_a_way_out() -> void:
	var way := ways.route(you.pos, stores.centre())
	shut_in = (you.pos if way.is_empty() else way[-1]).distance_to(stores.centre()) > NEXT_TO


func _pay(cost: Dictionary) -> void:
	for item: int in cost:
		for n in cost[item]:
			if you.pack.count(item) > 0:
				you.pack.remove(item)
			else:
				store[item] -= 1


## Whether there is anything to do at a thing right now.
func usable(thing: Thing) -> bool:
	if thing.kind == Kind.STORES:
		return you.pack.gathered() > 0 or held() in Items.cost  # what you found has its place in your home instead
	if thing.kind == Kind.BEACON:
		return not thing.is_lit
	if thing.kind == Kind.TRUNK:
		return thing.stock > 0
	if thing.kind == Kind.GLOWCAP:  # at home you take them back the way you take back everything else
		return thing.tile.x > GLOOM_FROM
	if thing.item in Items.does:
		return thing != you.spot
	return thing.stock > 0 if YIELD.has(thing.kind) else thing.kind in [Kind.POND, Kind.BENCH, Kind.FIRE, Kind.BED]


# How close something is, counting what you face as a little closer. INF when out of reach.
func _nearness(at: Vector2) -> float:
	var away := you.pos.distance_to(at)
	return away - 0.5 * you.face.dot(you.pos.direction_to(at)) if away < REACH else INF


func _step_you(dt: float) -> void:
	step_needs(you, dt)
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
	var what: Variant = target() if using else null
	_busy_with = what if what is Thing else null
	if heading != Vector2.ZERO:
		you.face = heading.normalized()
		you.doing = Doing.WALKING
		you.work = 0.0
		var stride := you.face * minf(1.0, heading.length()) * YOUR_SPEED * pace(you) * dt
		ways.tread(you.pos, stride.length())
		you.pos = ways.push_clear(you.pos + stride)
	elif _busy_with != null and work_on(you, _busy_with, dt):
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
	you.pack.slots[hand] = Pack.EMPTY if p.chore < 0 else Vector2i(Items.tool[p.chore], 1)
	p.chore = chore
	p.goal = null
	p.met = true
	said.emit(p, WELL_SUITED if chore == p.knack else ILL_SUITED % Items.name[Items.tool[p.knack]])


func _chat(p: Person) -> void:
	p.met = true
	p.face = p.pos.direction_to(you.pos)
	var lack := p.lack(HELPERS_LOW)
	if p.is_scared:
		_tell_of_fright(p)
	elif lack == Person.Need.REST and p.bed == null and not p.sleeps_out:
		said.emit(p, BAD_SLEEP)
	elif lack >= 0:
		said.emit(p, LACKS[lack])
	elif p.chore < 0:
		said.emit(p, Items.past[p.knack])
	elif not p.has_told or (not evenings.has(p.loves) and _rng.randf() < 0.4):
		p.has_told = true
		said.emit(p, Items.wish[p.loves])
	elif phase() == Phase.DAY:
		said.emit(p, Evenings.AFTERWARDS if p.joy > Evenings.LIKED and _rng.randf() < 0.5 else _pick(AT_WORK))
	else:
		var at_play := Evenings.IN_REC_ROOM if p.doing == Doing.PLAYING and evenings.comfort(self, p.spot) > 1.0 else Evenings.AT_PLAY
		said.emit(p, _pick(at_play if p.doing == Doing.PLAYING else AT_THE_FIRE))


func _pick(lines: Array[String]) -> String:
	return lines[_rng.randi_range(0, lines.size() - 1)]


# ---- chores, shared by you and your helpers ----

## One moment of work on a thing. Returns false if there is nothing to be done there.
func work_on(p: Person, thing: Thing, dt: float) -> bool:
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
	if not SOURCE.has(thing.kind) or not usable(thing) or p.pack.room_for(SOURCE[thing.kind]) < 0:
		return false
	var item: int = SOURCE[thing.kind]
	p.task = item
	p.work += dt / Items.seconds[item] / _slowness(p, item)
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
		return 1.0 if you.pack.count(Items.tool[item]) > 0 else BARE_HANDS
	return (KNACK_SLOWER if p.knack == item else HELPER_SLOWER) / _vigour(p)


## Puts what someone gathered in the stores.
func unload(p: Person) -> void:
	for item in Items.materials:
		store[item] += p.pack.count(item)
	p.pack.drop_gathered()
	struck.emit(stores)


## People eat and drink on their own: you from your pack, and everyone from the stores when at home.
func step_needs(p: Person, dt: float) -> void:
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


## How fast someone is where they walk right now, as a part of their usual speed.
func pace(p: Person) -> float:
	return _vigour(p) * ways.pace(p.pos)


# You keep going until something has run out. Helpers slow down once they are low on it, and a good evening makes
# them faster.
func _vigour(p: Person) -> float:
	if p == you:
		return WEAK_PACE if p.lack(0.0) >= 0 else 1.0
	if is_hiding(p):
		return SCARED_PACE
	return (WEAK_PACE if p.lack(HELPERS_LOW) >= 0 else 1.0) * (1.0 + Evenings.SPIRIT * minf(p.joy, Evenings.SNUG))


# ---- where people gather and sleep ----

## Someone joins you for good.
func settle_in(p: Person) -> void:
	helpers.append(p)
	p.camp = free_spot(p)
	rooms.share(self)


## Where someone stands before they lie down.
func bedside(p: Person) -> Vector2:
	var side := rooms.side_of(self, p.bed) if p.bed != null else p.camp
	return ways.push_clear(p.bed.centre()) if side == Vector2.INF else side


## Whether someone hides from the dark right now, or runs to where they will.
func is_hiding(p: Person) -> bool:
	return p.is_scared and phase() == Phase.NIGHT


## Where someone hides once the dark has got to them: in the room your bed is in, or by the fire if it is in none.
func refuge(p: Person) -> Vector2:
	var room := rooms.at(you.bed.tile) if you.bed != null else null
	var free := room.tiles.keys().filter(func(tile: Vector2i) -> bool: return not ways.is_solid(tile)) if room != null else []
	if not free.is_empty():  # away from where you get in and out of bed
		var yours := bedside(you) - MIDDLE
		free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return yours.distance_to(a) > yours.distance_to(b))
		return Vector2(free[helpers.find(p) % free.size()]) + MIDDLE
	return home_fire().centre() + Vector2(0.0, 1.3) if home_fire() != null else bedside(p)


## The fire people gather at: the one closest to the stores, if any is close enough.
func home_fire() -> Thing:
	var best: Thing = null
	var closest := 14.0
	for fire in fires:
		if fire.centre().distance_to(stores.centre()) < closest:
			closest = fire.centre().distance_to(stores.centre())
			best = fire
	return best


## Whether a bedroll can lie on a tile. It is longer than a tile, so the one below has to be free too.
func is_open_ground(tile: Vector2i) -> bool:
	return rooms.at(tile) == null and building.trouble(self, Item.FIRE, tile) == "" and building.trouble(self, Item.FIRE, tile + Vector2i.DOWN) == ""


## A place for a bedroll, close to the fire, or to the stores while there is none.
func free_spot(p: Person) -> Vector2:
	var fire := home_fire()
	var around := fire if fire != null else stores
	for ring: float in [1.6, 2.3, 3.2, 4.2]:
		for k in 8:
			var tile := Vector2i((around.centre() + Vector2.from_angle(PI * 0.75 + k * TAU / 8.0) * ring).floor())
			var taken := helpers.any(func(o: Person) -> bool: return o != p and o.bed == null and Vector2i(o.camp.floor()) == tile)
			if not taken and is_open_ground(tile):
				return Vector2(tile) + MIDDLE
	return around.centre() + Vector2(0.0, 1.2)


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
		lost.pos = lost.pos.move_toward(_crumbs[0], YOUR_SPEED * 1.5 * pace(you) * dt)
		if lost.pos.distance_to(_crumbs[0]) < 0.05 and _crumbs.size() > 1:
			_crumbs.remove_at(0)
	if you.pos.distance_to(stores.centre()) < HOMELY:
		var found := lost
		lost = null
		following = false
		found.met = true
		settle_in(found)
		told.emit("%s is safe." % found.name)
		said.emit(found, "A fire. A real fire! Thank you.")


# ---- the dark ----

## The dark has got to a helper: they drop what they gathered, and will not sleep tonight.
func scare(p: Person) -> void:
	if p.doing == Doing.ASLEEP:
		p.pos = bedside(p)
	p.doing = Doing.STANDING
	p.is_scared = true
	p.pack.drop_gathered()
	p.rest = 0.0
	p.joy = 0.0
	_tell_of_fright(p)
	var is_housed := rooms.at(Vector2i(refuge(p).floor())) != null
	told.emit("The dark scared %s%s." % [p.name, ", who ran to your house" if is_housed else ""])


func _tell_of_fright(p: Person) -> void:
	said.emit(p, Folk.FRIGHTS[helpers.find(p) % Folk.FRIGHTS.size()])


## The dark has caught you: you come round at home, and what you gathered is gone, and so is a log bundle. Keepsakes are
## back in their trunks. Everything else stays with you.
func fall() -> void:
	falls += 1
	var keepsakes := Items.keepsakes.filter(func(item: int) -> bool: return you.pack.count(item) > 0)
	var lost_too := " The %s is back in its trunk." % Items.name[keepsakes[0]] if not keepsakes.is_empty() else " You lost your log bundle." if you.pack.count(Item.LOGS) > 0 else " You lost what you gathered." if you.pack.gathered() > 0 else ""
	told.emit("The dark caught you.%s" % lost_too)
	you.pack.drop_gathered()
	you.pack.remove(Item.LOGS)
	for trunk in trunks:
		if you.pack.count(trunk.holds) > 0:
			you.pack.remove(trunk.holds)
			trunk.stock = 1
			regrown.emit(trunk)
	you.rest = 0.0
	if following:
		following = false
		lost.pos = hideout
		lost.doing = Doing.SITTING
	_go_to_bed()


# ---- what stands in the valley ----

func add(kind: int, tile: Vector2i) -> Thing:
	var thing := Thing.new()
	var item: Variant = Items.becomes.find_key(kind)
	thing.kind = kind
	thing.item = -1 if item == null else item
	thing.tile = tile
	thing.stock = YIELD.get(kind, 0)
	for t in thing.tiles():
		things[t] = thing
		if not kind in Ways.WALKED_OVER:
			ways.close(t)
	if kind == Kind.FIRE:
		fires.append(thing)
	if kind == Kind.BEACON:
		beacons.append(thing)
	if kind == Kind.TRUNK:
		thing.stock = 1
		trunks.append(thing)
	if kind == Kind.GLOWCAP:
		glowcaps.append(thing)
	if thing.item in Items.does:
		evenings.spots.append(thing)
	if kind in [Kind.WALL, Kind.DOOR]:
		rooms.pieces.append(thing)
	if kind == Kind.BED:
		rooms.beds.append(thing)
	if SOURCE.has(kind):
		sources.append(thing)
	added.emit(thing)
	return thing


# Doors open for whoever is about to walk through, and fall shut behind them.
func _swing_doors(dt: float) -> void:
	for piece in rooms.pieces:
		if piece.kind == Kind.DOOR:
			var used := (helpers + [you]).any(func(p: Person) -> bool: return p.doing != Doing.ASLEEP and p.pos.distance_to(piece.centre()) < 0.9)
			piece.ajar = move_toward(piece.ajar, 1.0 if used else 0.0, dt * 5.0)
