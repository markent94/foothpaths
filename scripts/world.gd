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
## Distances are in tiles and times in seconds.

signal added(thing: Thing)  # something new stands in the valley
signal raised(house: House)
signal struck(thing: Thing)  # a blow landed, or a piece came off
signal regrown(thing: Thing)
signal gained(at: Vector2, item: int)
signal said(who: Person, line: String)
signal told(text: String)  # news worth a line across the screen
signal bench_used  # you want to make something

enum Item { FOOD, WATER, WOOD, STONE, AXE, BASKET, BUCKET, PICK, LANTERN, FIRE, HOUSE }
enum Kind { TREE, BUSH, ROCK, POND, THICKET, WALL, STORES, BENCH, FIRE }
enum Phase { DAY, DUSK, NIGHT }
enum Doing { STANDING, WALKING, WORKING, SITTING, ASLEEP }

const W := 72
const H := 40
const GLOOM_FROM := 42.0  # where the woods start to close in, as an x position
const GLOOM_TO := 46.0  # from here on it is dark even at noon
const HOUSE_SIZE := Vector2i(5, 4)  # outer walls included
const WALL_THICK := 0.18
const ROAD_Y := 21  # the row along which strangers walk in from the west
const SUB := 2  # trail cells per tile, each way
const MIDDLE := Vector2(0.5, 0.5)  # from a tile's corner to its centre

const DAY_SECONDS := 180.0
const DUSK_SECONDS := 20.0
const NIGHT_SECONDS := 80.0
const CYCLE := DAY_SECONDS + DUSK_SECONDS + NIGHT_SECONDS

const YOUR_SPEED := 4.0
const THEIR_SPEED := 2.7
const WEAK_PACE := 0.6  # while hungry, thirsty or worn out
const TRAIL_PACE := 0.3  # how much faster a fully worn trail is
const BODY := 0.28  # how wide a person is, as a radius
const REACH := 1.35  # how far you can use things from
const PEOPLE_FIRST := 0.4  # how much closer people count as being, so that you can talk beside a fire
const SLOTS := 8  # in your pack
const STACK := 8  # how many pieces of one material fit in a slot
const THEIR_ROOM := 4  # how many pieces a helper carries
const HOMELY := 8.0  # how close to the stores counts as being at home

const NEED_SECONDS := 240.0  # from full to starving, and from full to parched
const MEAL_AT := 0.6  # people eat and drink once they are down to this
const MEAL := 0.4
const AWAKE_SECONDS := 250.0  # from fully rested to worn out
const SLEEP_SECONDS := 60.0

const ITEM_NAMES: Array[String] = ["food", "water", "wood", "stone", "axe", "basket", "bucket", "pick", "lantern", "campfire", "house"]
const MATERIALS: Array[int] = [Item.FOOD, Item.WATER, Item.WOOD, Item.STONE]  # what you gather; the rest is made
const TOOL_OF := {Item.FOOD: Item.BASKET, Item.WATER: Item.BUCKET, Item.WOOD: Item.AXE, Item.STONE: Item.PICK}
const SOURCE := {Kind.TREE: Item.WOOD, Kind.BUSH: Item.FOOD, Kind.ROCK: Item.STONE, Kind.POND: Item.WATER}
const YIELD := {Kind.TREE: 3, Kind.BUSH: 4, Kind.ROCK: 4}  # a pond never runs dry
const REGROW := {Kind.TREE: 150.0, Kind.BUSH: 110.0, Kind.ROCK: 200.0}  # since something was last taken
const GATHER_SECONDS := {Item.FOOD: 0.45, Item.WATER: 0.45, Item.WOOD: 0.6, Item.STONE: 0.7}  # for you, with the right tool
const BARE_HANDS := 2.2  # how much longer you take without it
const HELPER_SLOWER := 6.0  # how much longer a helper takes
const KNACK_SLOWER := 3.0  # and how much longer at what they are good at
const FEED_SECONDS := 0.35  # to put one wood on a fire
# How far things reach from the middle of their tile. Anything not listed fills its tile.
const GIRTH := {Kind.TREE: 0.34, Kind.BUSH: 0.4, Kind.ROCK: 0.42, Kind.THICKET: 0.5, Kind.FIRE: 0.36}

const COSTS := {
	Item.FIRE: {Item.WOOD: 5},
	Item.LANTERN: {Item.WOOD: 3, Item.STONE: 2},
	Item.AXE: {Item.WOOD: 3, Item.STONE: 2},
	Item.BASKET: {Item.WOOD: 4},
	Item.BUCKET: {Item.WOOD: 4},
	Item.PICK: {Item.WOOD: 3, Item.STONE: 3},
	Item.HOUSE: {Item.WOOD: 12, Item.STONE: 6},
}

const FIRE_HOLDS := 6  # how much wood fits on a fire
const BURN_SECONDS := 20.0  # how long one wood burns
const FIRE_LIGHT := 6.5
const EMBER_LIGHT := 2.2  # a fire with nothing to burn
const HOUSE_LIGHT := 3.6
const CANDLE_LIGHT := 1.7  # beside whoever is lost
const LANTERN_LIGHT := 3.8
const LANTERN_SECONDS := 60.0
const LANTERN_LOW := 15.0  # it shrinks over this many last seconds
const REFILL_SECONDS := 4.0

const MURKS_MAX := 7
const MURK_EVERY := 1.1  # between one murk gathering and the next
const MURK_SPEED := 3.1
const MURK_SIGHT := 9.0
const MURK_REACH := 0.55
const CALL_EVERY := 6.0  # how often the lost one calls out
const CALL_CARRIES := 32.0

const NAMES: Array[String] = ["Ada", "Bram", "Cleo"]
# [kind, centre x, centre y, how many, spread]
const GROVES := [
	[Kind.TREE, 23, 15, 4, 2.5], [Kind.TREE, 9, 8, 9, 5.0], [Kind.TREE, 22, 7, 9, 5.0], [Kind.TREE, 33, 9, 8, 5.0],
	[Kind.TREE, 30, 31, 9, 5.0], [Kind.TREE, 18, 34, 6, 4.0],
	[Kind.BUSH, 24, 24, 4, 3.0], [Kind.BUSH, 33, 20, 4, 3.5], [Kind.BUSH, 18, 30, 3, 2.5],
	[Kind.ROCK, 30, 15, 4, 3.0], [Kind.ROCK, 36, 27, 4, 3.5], [Kind.ROCK, 8, 14, 2, 2.0],
]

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
const CALLS: Array[String] = ["Hello? Is somebody there?", "Over here!", "Please, my candle is nearly out!"]


## Something that stands on one tile.
class Thing:
	var kind: int  # Kind
	var tile: Vector2i
	var stock := 0  # pieces left to gather, or the wood on a fire
	var grow_in := 0.0  # until it is full again
	var burn := 0.0  # fire: seconds left in the wood that is burning
	var glow := 0.0  # fire: 0 for embers, 1 for a good blaze
	var blocks: Array[Rect2] = []  # wall: the parts of its tile that are in the way

	func centre() -> Vector2:
		return Vector2(tile) + MIDDLE


## A room with walls, one door in its south side and a bed. It has no roof, so you can look in.
class House:
	var tile: Vector2i  # its north-west corner
	var owner: Person

	func door() -> Vector2i:
		return tile + Vector2i(2, HOUSE_SIZE.y - 1)

	## Where you stand just outside the door.
	func doorstep() -> Vector2i:
		return door() + Vector2i(0, 1)

	func bed() -> Vector2:
		return Vector2(tile) + Vector2(0.66, 1.1)

	func beside_bed() -> Vector2:
		return Vector2(tile) + Vector2(1.55, 1.5)

	func table() -> Vector2:
		return Vector2(tile) + Vector2(4.4, 0.62)

	func middle() -> Vector2:
		return Vector2(tile) + Vector2(HOUSE_SIZE) * 0.5

	func walls() -> Array[Vector2i]:
		var found: Array[Vector2i] = []
		for y in HOUSE_SIZE.y:
			for x in HOUSE_SIZE.x:
				var edge := x == 0 or y == 0 or x == HOUSE_SIZE.x - 1 or y == HOUSE_SIZE.y - 1
				if edge and tile + Vector2i(x, y) != door():
					found.append(tile + Vector2i(x, y))
		return found

	## What is in the way on one tile along its edge: thin walls, and the corners taken up by the bed and the table.
	func blocks(at: Vector2i) -> Array[Rect2]:
		var size := Vector2(HOUSE_SIZE)
		var from := Vector2(tile)
		var found: Array[Rect2] = []
		for part: Rect2 in [
			Rect2(from, Vector2(size.x, WALL_THICK)), Rect2(from + Vector2(0.0, size.y - WALL_THICK), Vector2(size.x, WALL_THICK)),
			Rect2(from, Vector2(WALL_THICK, size.y)), Rect2(from + Vector2(size.x - WALL_THICK, 0.0), Vector2(WALL_THICK, size.y)),
			Rect2(from, bed() - from + Vector2(0.46, 0.86)), Rect2(table().x - 0.38, from.y, size.x - table().x + from.x + 0.38, table().y - from.y + 0.26),
		]:
			var here := part.intersection(Rect2(at, Vector2.ONE))
			if here.has_area():
				found.append(here)
		return found


## What someone carries, in slots. A slot holds some pieces of one material, or a single thing that was made.
class Pack:
	const EMPTY := Vector2i(-1, 0)

	var slots: Array[Vector2i] = []  # which Item, and how many of it
	var stack: int  # how many pieces of a material fit in a slot

	func _init(size: int, pieces: int) -> void:
		slots.resize(size)
		slots.fill(EMPTY)
		stack = pieces

	func count(item: int) -> int:
		var total := 0
		for slot in slots:
			if slot.x == item:
				total += slot.y
		return total

	## The slot that one more of an item would go into, or -1 if there is no room for it.
	func room_for(item: int) -> int:
		for i in slots.size():
			if item in MATERIALS and slots[i].x == item and slots[i].y < stack:
				return i
		return slots.find(EMPTY)

	## Adds one of an item, for which there has to be room. Returns the slot it went into.
	func add(item: int) -> int:
		var i := room_for(item)
		slots[i] = Vector2i(item, slots[i].y + 1)
		return i

	func remove(item: int) -> void:
		for i in range(slots.size() - 1, -1, -1):
			if slots[i].x == item:
				slots[i] = Vector2i(item, slots[i].y - 1) if slots[i].y > 1 else EMPTY
				return

	## How many pieces of material are in it.
	func gathered() -> int:
		var total := 0
		for item in MATERIALS:
			total += count(item)
		return total

	func drop_gathered() -> void:
		for i in slots.size():
			if slots[i].x in MATERIALS:
				slots[i] = EMPTY


class Person:
	var name: String
	var style: int  # which coat and hair they have
	var pos: Vector2
	var face := Vector2.DOWN
	var doing: int = Doing.STANDING
	var pack := Pack.new(THEIR_ROOM, 1)
	var needs := PackedFloat32Array([1.0, 1.0])  # food and water, by Item
	var rest := 1.0
	var work := 0.0  # 0..1 through the piece being worked on
	var task := -1  # the Item being worked on, or -1
	var knack := -1  # the Item they gather twice as fast as other helpers
	var chore := -1  # the Item they gather, since you gave them the tool for it, or -1
	var home: House
	var camp := Vector2.ZERO  # without a house: where their bedroll lies
	var goal: Thing  # what they are on their way to gather from
	var met := false  # have you two spoken yet
	var route := PackedVector2Array()  # the turns still ahead
	var route_to := Vector2.INF
	var route_layout := -1

	func bed() -> Vector2:
		return home.bed() if home != null else camp

	## Where they stand before they lie down.
	func bedside() -> Vector2:
		return home.beside_bed() if home != null else camp

	func weak() -> bool:
		return needs[Item.FOOD] == 0.0 or needs[Item.WATER] == 0.0 or rest == 0.0


## A shy thing that lives in the dark and never steps into the light.
class Murk:
	var id: int
	var pos: Vector2
	var presence := 0.0  # 0..1: how far it has gathered out of the dark
	var leaving := false


var time := 0.0
var things := {}  # Vector2i -> Thing
var fires: Array[Thing] = []
var houses: Array[House] = []
var stores: Thing
var bench: Thing
var store := PackedInt32Array([3, 3, 0, 0])  # what is in the stores, by Item
var trails := PackedFloat32Array()  # 0..1 per trail cell: how trodden the ground is
var lights: Array[Vector3] = []  # x, y, radius
var murks: Array[Murk] = []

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

var _grid := AStarGrid2D.new()
var _layout := 0  # changes whenever something new is built
var _growing: Array[Thing] = []
var _sources: Array[Thing] = []
var _busy_with: Thing  # what you are working on while the use key is down
var _welcomed := false
var _murk_in := 0.0
var _call_in := 2.0
var _fade_in := 1.0
var _crumbs := PackedVector2Array()  # your steps, for whoever follows you
var _knacks: Array[int] = []
var _rng := RandomNumberGenerator.new()


func _init(map_seed: int) -> void:
	_rng.seed = map_seed
	trails.resize(W * SUB * H * SUB)
	_grid.region = Rect2i(0, 0, W, H)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for item in MATERIALS:
		_knacks.insert(_rng.randi_range(0, _knacks.size()), item)

	var home := _raise_house(Vector2i(11, 15))
	stores = _add(Kind.STORES, Vector2i(18, 19))
	bench = _add(Kind.BENCH, Vector2i(15, 19))
	_plant_woods()
	_plant_meadow()
	_tread_road(home)

	you = _person(0, Vector2(13.5, 20.5))
	you.pack = Pack.new(SLOTS, STACK)
	you.home = home
	home.owner = you
	lost = _person(2, hideout)
	lost.knack = _knacks.pop_back()
	lost.doing = Doing.SITTING
	lights = _find_lights()


func step(dt: float) -> void:
	time += dt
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
	lights = _find_lights()
	_step_newcomer()
	for p in helpers:
		_step_helper(p, dt)
	if lost != null:
		_step_lost(dt)
	_step_murks(dt)
	_fade_in -= dt
	if _fade_in <= 0.0:
		_fade_in += 1.0
		for i in trails.size():
			if trails[i] > 0.0:
				trails[i] = maxf(0.0, trails[i] - 0.0006)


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
	for l in lights:
		if at.distance_squared_to(Vector2(l.x, l.y)) <= l.z * l.z:
			return true
	return false


func fire_light(fire: Thing) -> float:
	return lerpf(EMBER_LIGHT, FIRE_LIGHT, fire.glow)


func has_lantern() -> bool:
	return you.pack.count(Item.LANTERN) > 0


## How far your lantern reaches right now; 0 while it is not burning.
func lantern_light() -> float:
	if not has_lantern() or oil <= 0.0 or you.doing == Doing.ASLEEP or not (is_dark(you.pos) or phase() == Phase.DUSK):
		return 0.0
	return LANTERN_LIGHT * clampf(oil * LANTERN_SECONDS / LANTERN_LOW, 0.4, 1.0)


func _find_lights() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for fire in fires:
		found.append(_light(fire.centre(), fire_light(fire)))
	for house in houses:
		found.append(_light(house.middle(), HOUSE_LIGHT))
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


# The lantern burns only where nothing else gives light, and fills up again beside a fire or at home.
func _step_lantern(dt: float) -> void:
	if not has_lantern():
		return
	var before := oil * LANTERN_SECONDS
	if fires.any(func(f: Thing) -> bool: return f.centre().distance_to(you.pos) < 3.0) or you.home.middle().distance_to(you.pos) < 3.5:
		oil = minf(1.0, oil + dt / REFILL_SECONDS)
	elif lantern_light() > 0.0 and is_dark(you.pos):
		oil = maxf(0.0, oil - dt / LANTERN_SECONDS)
		var after := oil * LANTERN_SECONDS
		if before >= LANTERN_SECONDS * 0.5 and after < LANTERN_SECONDS * 0.5:
			told.emit("Your lantern is half empty.")
		elif before >= LANTERN_LOW and after < LANTERN_LOW:
			told.emit("Your lantern is going out. Get to a light!")


# ---- you ----

## What you could use from where you stand: a Thing, a Person, your own House for its bed, or null.
func target() -> Variant:
	if you.doing == Doing.ASLEEP:
		return null
	if using and _busy_with != null and _usable(_busy_with) and _busy_with.centre().distance_to(you.pos) < REACH:
		return _busy_with
	var best: Variant = null
	var closest := INF
	var here := Vector2i(you.pos.floor())
	for y in range(here.y - 2, here.y + 3):
		for x in range(here.x - 2, here.x + 3):
			var thing: Thing = things.get(Vector2i(x, y))
			if thing != null and _usable(thing) and _nearness(thing.centre()) < closest:
				closest = _nearness(thing.centre())
				best = thing
	var people := helpers.duplicate()
	if lost != null and not following:
		people.append(lost)
	for p: Person in people:
		if p.doing != Doing.ASLEEP and _nearness(p.pos) - PEOPLE_FIRST < closest:
			closest = _nearness(p.pos) - PEOPLE_FIRST
			best = p
	if _nearness(you.home.bed()) < closest:
		best = you.home
	return best


## What using the target does, as [text, possible]. The text is empty if there is no target.
func prompt(what: Variant) -> Array:
	if what is House:
		return ["Sleep until morning", true] if may_sleep() else ["You are not tired yet", false]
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
	return what is Thing and not what.kind in [Kind.STORES, Kind.BENCH]


## The use key was pressed. Chores go on for as long as it stays down; everything else happens once.
func use() -> void:
	if can_set_down():
		_set_down()
		return
	var what: Variant = target()
	if what is House:
		if may_sleep():
			_go_to_bed()
	elif what is Person:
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
	return "Your pack is full. Put something away first." if you.pack.room_for(item) < 0 else ""


## Makes something out of what is in your pack and the stores, and puts it in your hand.
func craft(item: int) -> void:
	if why_not(item) != "":
		return
	_pay(COSTS[item])
	hand = you.pack.add(item)
	if item == Item.LANTERN:
		oil = 1.0
	struck.emit(bench)


## The building in your hand, as an Item, or -1.
func placing() -> int:
	return held() if held() in [Item.FIRE, Item.HOUSE] and you.doing != Doing.ASLEEP else -1


## Whether the use key sets down the building in your hand. While something is in the way, you use that instead.
func can_set_down() -> bool:
	return placing() >= 0 and fits(placing(), site(placing()))


## Where a building would go: right in front of you. For a house this is its north-west corner.
func site(building: int) -> Vector2i:
	var here := Vector2i(you.pos.floor())
	var ahead := Vector2i(0, 1 if you.face.y > 0.0 else -1)
	if absf(you.face.x) > absf(you.face.y):
		ahead = Vector2i(1 if you.face.x > 0.0 else -1, 0)
	if building == Item.FIRE:
		return here + ahead
	match ahead:
		Vector2i.LEFT:
			return here + Vector2i(-HOUSE_SIZE.x, -2)
		Vector2i.RIGHT:
			return here + Vector2i(1, -2)
		Vector2i.DOWN:
			return here + Vector2i(-2, 1)
	return here + Vector2i(-2, -HOUSE_SIZE.y - 1)


## Every tile a building needs free: a house also needs its doorstep and the ground either side of it.
func footprint(building: int, tile: Vector2i) -> Array[Vector2i]:
	if building == Item.FIRE:
		return [tile]
	var tiles: Array[Vector2i] = []
	for y in HOUSE_SIZE.y:
		for x in HOUSE_SIZE.x:
			tiles.append(tile + Vector2i(x, y))
	for x in range(1, 4):
		tiles.append(tile + Vector2i(x, HOUSE_SIZE.y))
	return tiles


func fits(building: int, tile: Vector2i) -> bool:
	for t in footprint(building, tile):
		if is_solid(t) or t == Vector2i(you.pos.floor()):
			return false
		for house in houses:
			if Rect2i(house.tile, HOUSE_SIZE).has_point(t) or t == house.doorstep():
				return false
		for p in helpers:
			if t == Vector2i(p.pos.floor()) or (p.home == null and t == Vector2i(p.camp.floor())):
				return false
	return true


func _set_down() -> void:
	var building := placing()
	var tile := site(building)
	you.pack.slots[hand] = Pack.EMPTY
	if building == Item.FIRE:
		_add(Kind.FIRE, tile)
		return
	var house := _raise_house(tile)
	for p in helpers:
		if p.home == null:
			p.home = house
			house.owner = p
			told.emit("%s has a home now." % p.name)
			return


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
	return thing.stock > 0 if YIELD.has(thing.kind) else thing.kind in [Kind.POND, Kind.BENCH, Kind.FIRE]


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
			you.pos = you.home.beside_bed()
			you.face = Vector2.DOWN
			told.emit("Day %d" % day())
		return
	you.rest = maxf(0.0, you.rest - dt / AWAKE_SECONDS)
	var what: Variant = target() if using and (_busy_with != null or not can_set_down()) else null
	_busy_with = what if what is Thing else null
	if heading != Vector2.ZERO:
		you.face = heading.normalized()
		you.doing = Doing.WALKING
		you.work = 0.0
		var stride := you.face * minf(1.0, heading.length()) * YOUR_SPEED * _pace(you) * dt
		_tread(you.pos, stride.length())
		you.pos = _push_clear(you.pos + stride)
	elif _busy_with != null and _work_on(you, _busy_with, dt):
		you.doing = Doing.WORKING
		you.face = you.pos.direction_to(_busy_with.centre())
	else:
		you.doing = Doing.STANDING
		you.work = 0.0


func _go_to_bed() -> void:
	you.doing = Doing.ASLEEP
	you.pos = you.home.bed()
	you.work = 0.0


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
	if p.chore < 0:
		said.emit(p, PASTS[p.knack])
	else:
		said.emit(p, _pick(AT_WORK if phase() == Phase.DAY else AT_THE_FIRE))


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
	return KNACK_SLOWER if p.knack == item else HELPER_SLOWER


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
	return (WEAK_PACE if p.weak() else 1.0) * (1.0 + TRAIL_PACE * trails[_trail_cell(p.pos)])


# ---- helpers ----

# The first stranger finds you at the first dusk, or night, when a fire burns near your stores.
func _step_newcomer() -> void:
	if _welcomed or phase() == Phase.DAY:
		return
	var fire := _home_fire()
	if fire == null or fire.glow < 0.5:
		return
	_welcomed = true
	var p := _person(1, Vector2(0.5, ROAD_Y + 0.5))
	p.knack = _knacks.pop_back()
	_settle_in(p)
	told.emit("Someone has seen your fire.")


func _settle_in(p: Person) -> void:
	helpers.append(p)
	for house in houses:
		if house.owner == null:
			house.owner = p
			p.home = house
			return
	p.camp = _free_spot(p)


# The fire people gather at: the one closest to the stores, if any is close enough.
func _home_fire() -> Thing:
	var best: Thing = null
	var closest := 14.0
	for fire in fires:
		if fire.centre().distance_to(stores.centre()) < closest:
			closest = fire.centre().distance_to(stores.centre())
			best = fire
	return best


# A free tile for a bedroll, close to the fire, or to the stores while there is none.
func _free_spot(p: Person) -> Vector2:
	var fire := _home_fire()
	var around := fire if fire != null else stores
	for ring: float in [1.6, 2.3, 3.2]:
		for k in 8:
			var tile := Vector2i((around.centre() + Vector2.from_angle(PI * 0.75 + k * TAU / 8.0) * ring).floor())
			var taken := helpers.any(func(o: Person) -> bool: return o != p and o.home == null and Vector2i(o.camp.floor()) == tile)
			if not taken and fits(Item.FIRE, tile):
				return Vector2(tile) + MIDDLE
	return around.centre() + Vector2(0.0, 1.2)


# Where someone sits in the evening: around the fire, each on their own side of it.
func _seat(p: Person) -> Vector2:
	var fire := _home_fire()
	var around := fire if fire != null else stores
	for k in 8:
		var at := around.centre() + Vector2.from_angle(p.style * 2.1 + k * TAU / 8.0) * 1.3
		if not is_solid(Vector2i(at.floor())):
			return at
	return p.bedside()


func _step_helper(p: Person, dt: float) -> void:
	_step_needs(p, dt)
	if not p.met and you.doing != Doing.ASLEEP and p.pos.distance_to(you.pos) < 3.0:
		p.met = true
		said.emit(p, "I saw your fire from the road. May I stay?")
	if phase() == Phase.NIGHT:
		if p.doing == Doing.ASLEEP:
			return
		if p.pack.gathered() > 0:
			_deliver(p, dt)
		elif _go(p, p.bedside(), dt, 0.1):
			p.doing = Doing.ASLEEP
			p.pos = p.bed()
		return
	if p.doing == Doing.ASLEEP:
		p.doing = Doing.STANDING
		p.pos = p.bedside()
	if p.pack.gathered() >= THEIR_ROOM or (p.pack.gathered() > 0 and phase() == Phase.DUSK):
		_deliver(p, dt)
	elif p.chore < 0 or phase() == Phase.DUSK:
		_sit_down(p, dt)
	else:
		_gather(p, dt)


func _sit_down(p: Person, dt: float) -> void:
	if p.doing == Doing.SITTING and p.route_layout == _layout:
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


# The handiest source for their chore: close to them and to the stores, out of the woods, and not someone else's.
func _find_source(p: Person) -> Thing:
	var best: Thing = null
	var closest := INF
	for thing in _sources:
		if SOURCE[thing.kind] != p.chore or not _usable(thing) or thing.tile.x > GLOOM_FROM - 2.0:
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


# ---- murks ----

func _step_murks(dt: float) -> void:
	_murk_in = maxf(0.0, _murk_in - dt)
	if _murk_in == 0.0 and murks.size() < MURKS_MAX:
		_murk_in = MURK_EVERY
		_add_murk()
	for i in range(murks.size() - 1, -1, -1):
		var m := murks[i]
		var stays := is_dark(m.pos) and not m.leaving and not is_lit(m.pos) and m.pos.distance_to(you.pos) < 20.0
		m.presence = move_toward(m.presence, 1.0 if stays else 0.0, dt * (0.8 if stays else 1.5))
		if m.presence == 0.0 and not stays:
			murks.remove_at(i)
		else:
			_step_murk(m, dt)


# They gather around wherever you are, out of the light and never close by.
func _add_murk() -> void:
	for tries in 10:
		var at := you.pos + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(7.0, 12.0)
		if not Rect2(0, 0, W, H).has_point(at) or not is_dark(at) or is_lit(at):
			continue
		var m := Murk.new()
		m.id = _rng.randi_range(0, 999)
		m.pos = at
		murks.append(m)
		return


func _step_murk(m: Murk, dt: float) -> void:
	var light := _nearest_light(m.pos)
	var gap := _light_gap(m.pos, light)
	var away := Vector2(light.x, light.y).direction_to(m.pos)
	var going := Vector2.ZERO
	var apart := m.pos.distance_to(you.pos)
	if not m.leaving and you.doing != Doing.ASLEEP and apart < MURK_SIGHT and is_dark(you.pos) and not is_lit(you.pos):
		going = m.pos.direction_to(you.pos) * MURK_SPEED
		if gap < 0.3 and going.dot(away) < 0.0:
			going -= away * going.dot(away)  # slide along the edge of the light instead of entering it
		if m.presence == 1.0 and apart < MURK_REACH:
			for other in murks:
				other.leaving = true
			_fall()
	else:
		# Nobody to chase: circle the nearest light at arm's length, looking in.
		var margin := 0.6 + 0.5 * (m.id % 3)
		going = away.orthogonal() * (0.6 if m.id % 2 == 0 else -0.6)
		if gap > margin + 0.3:
			going -= away * 1.6
		elif gap < margin:
			going += away * 3.4
	m.pos += going * dt


# The dark has caught you: you come round at home, and whatever you gathered is gone. What you made stays with you.
func _fall() -> void:
	falls += 1
	you.pack.drop_gathered()
	you.rest = 0.0
	if following:
		following = false
		lost.pos = hideout
		lost.doing = Doing.SITTING
	_go_to_bed()
	told.emit("The dark caught you. You come round at home without what you gathered.")


func _nearest_light(at: Vector2) -> Vector3:
	var best := lights[0]
	for l in lights:
		if _light_gap(at, l) < _light_gap(at, best):
			best = l
	return best


func _light_gap(at: Vector2, light: Vector3) -> float:
	return at.distance_to(Vector2(light.x, light.y)) - light.z


# ---- getting around ----

func is_solid(tile: Vector2i) -> bool:
	return not _grid.is_in_boundsv(tile) or _grid.is_point_solid(tile)


## The points someone walks through from a to b. If b itself cannot be stood on, it ends right beside it.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var goes_all_the_way := not is_solid(Vector2i(b.floor()))
	if goes_all_the_way and _is_open(a, b):
		return PackedVector2Array([b])
	var points := PackedVector2Array()
	for id in _grid.get_id_path(Vector2i(a.floor()), Vector2i(b.floor()), true):
		points.append(Vector2(id) + MIDDLE)
	if goes_all_the_way and not points.is_empty():
		points[-1] = b
	# Cut every corner that can be cut.
	var way := PackedVector2Array()
	var here := a
	var i := 0
	while i < points.size():
		while i + 1 < points.size() and _is_open(here, points[i + 1]):
			i += 1
		here = points[i]
		way.append(here)
		i += 1
	return way


# Whether a person can walk from a to b in a straight line.
func _is_open(a: Vector2, b: Vector2) -> bool:
	var pieces := maxi(1, ceili(a.distance_to(b) / 0.25))
	for k in range(1, pieces + 1):
		var at := a.lerp(b, float(k) / pieces)
		for corner: Vector2 in [Vector2(-BODY, -BODY), Vector2(BODY, -BODY), Vector2(-BODY, BODY), Vector2(BODY, BODY)]:
			if is_solid(Vector2i((at + corner).floor())):
				return false
	return true


# Walks a helper toward a point. Returns true once within reach of it, or as near as they can get.
func _go(p: Person, at: Vector2, dt: float, reach: float) -> bool:
	if p.route_to != at or p.route_layout != _layout:
		p.route = route(p.pos, at)
		p.route_to = at
		p.route_layout = _layout
	if p.pos.distance_to(at) <= reach or p.route.is_empty():
		p.face = p.pos.direction_to(at) if p.pos.distance_to(at) > 0.2 else p.face
		return true
	p.doing = Doing.WALKING
	p.work = 0.0
	p.face = p.pos.direction_to(p.route[0])
	var stride := THEIR_SPEED * _pace(p) * dt
	_tread(p.pos, stride)
	p.pos = p.pos.move_toward(p.route[0], stride)
	if p.pos == p.route[0]:
		p.route.remove_at(0)
	return false


# Moves a point out of anything solid, so that you slide along things instead of getting stuck on them.
func _push_clear(at: Vector2) -> Vector2:
	for again in 2:
		var here := Vector2i(at.floor())
		for y in range(here.y - 1, here.y + 2):
			for x in range(here.x - 1, here.x + 2):
				if is_solid(Vector2i(x, y)):
					at += _push(at, Vector2i(x, y))
	return at.clamp(Vector2(BODY, BODY), Vector2(W - BODY, H - BODY))


func _push(at: Vector2, tile: Vector2i) -> Vector2:
	var thing: Thing = things.get(tile)
	var middle := Vector2(tile) + MIDDLE
	if thing != null and GIRTH.has(thing.kind):
		var gap: float = GIRTH[thing.kind] + BODY - at.distance_to(middle)
		return middle.direction_to(at) * gap if gap > 0.0 else Vector2.ZERO
	if thing != null and thing.kind == Kind.WALL:
		var clear := at
		for block in thing.blocks:
			clear += _push_out(clear, block)
		return clear - at
	return _push_out(at, Rect2(tile, Vector2.ONE))


func _push_out(at: Vector2, block: Rect2) -> Vector2:
	var edge := at.clamp(block.position, block.end)
	if edge == at:
		return block.get_center().direction_to(at) * BODY
	var overlap := BODY - at.distance_to(edge)
	return edge.direction_to(at) * overlap if overlap > 0.0 else Vector2.ZERO


func _trail_cell(at: Vector2) -> int:
	return clampi(floori(at.y * SUB), 0, H * SUB - 1) * W * SUB + clampi(floori(at.x * SUB), 0, W * SUB - 1)


# Wears the ground down around a point, spread over the four cells closest to it so that trails come out smooth.
func _tread(at: Vector2, stride: float) -> void:
	var corner := at * SUB - MIDDLE
	var part := corner - corner.floor()
	for y in 2:
		for x in 2:
			var share := (part.x if x == 1 else 1.0 - part.x) * (part.y if y == 1 else 1.0 - part.y)
			var cell := _trail_cell((corner.floor() + Vector2(x, y) + MIDDLE) / SUB)
			trails[cell] = minf(1.0, trails[cell] + stride * share * 0.1)


# ---- laying out the valley ----

func _add(kind: int, tile: Vector2i) -> Thing:
	var thing := Thing.new()
	thing.kind = kind
	thing.tile = tile
	thing.stock = YIELD.get(kind, 0)
	things[tile] = thing
	_grid.set_point_solid(tile)
	_layout += 1
	if kind == Kind.FIRE:
		fires.append(thing)
	if SOURCE.has(kind):
		_sources.append(thing)
	added.emit(thing)
	return thing


func _raise_house(tile: Vector2i) -> House:
	var house := House.new()
	house.tile = tile
	houses.append(house)
	for wall in house.walls():
		_add(Kind.WALL, wall).blocks = house.blocks(wall)
	raised.emit(house)
	return house


func _person(style: int, at: Vector2) -> Person:
	var p := Person.new()
	p.name = NAMES[style]
	p.style = style
	p.pos = at
	return p


# The woods: a winding way in, a few dead ends, a clearing at the far end, and thickets everywhere else.
func _plant_woods() -> void:
	var open := {}
	var turns: Array[Vector2] = [Vector2(GLOOM_FROM - 2.0, 20.0), Vector2(45.5, 20.0)]
	var north := _rng.randf() < 0.5
	for x: float in [49.0, 54.0, 59.0]:
		turns.append(Vector2(x, _rng.randf_range(6.0, 12.0) if north else _rng.randf_range(28.0, 34.0)))
		north = not north
	hideout = Vector2(65.5, floorf(_rng.randf_range(14.0, 27.0)) + 0.5)
	turns.append(hideout)
	for i in turns.size() - 1:
		_clear_way(open, turns[i], turns[i + 1], 1.3)
	for i in range(2, 5):
		var middle := turns[i].lerp(turns[i + 1], 0.45)
		_clear_way(open, middle, middle + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-5.0, 5.0)), 1.1)
	_clear_way(open, hideout, hideout, 2.6)
	for y in H:
		for x in W:
			var tile := Vector2i(x, y)
			var rim := x < 2 or y < 2 or x > W - 3 or y > H - 3
			if rim and not (x < 2 and absi(y - ROAD_Y) < 2):
				_add(Kind.THICKET, tile)
			elif x > GLOOM_FROM and not open.has(tile) and _rng.randf() < 0.3 + 0.2 * (x - GLOOM_FROM):
				_add(Kind.THICKET, tile)


func _clear_way(open: Dictionary, a: Vector2, b: Vector2, radius: float) -> void:
	var pieces := maxi(1, ceili(a.distance_to(b) * 2.0))
	for k in pieces + 1:
		var at := a.lerp(b, float(k) / pieces)
		for y in range(floori(at.y - radius), ceili(at.y + radius) + 1):
			for x in range(floori(at.x - radius), ceili(at.x + radius) + 1):
				if (Vector2(x, y) + MIDDLE).distance_to(at) <= radius:
					open[Vector2i(x, y)] = true


func _plant_meadow() -> void:
	var pond := Vector2(8.0, 28.0) + Vector2(_rng.randf_range(-1.0, 2.0), _rng.randf_range(-1.0, 1.0))
	for y in range(23, 34):
		for x in range(3, 16):
			if ((Vector2(x, y) + MIDDLE - pond) / Vector2(3.9, 2.6)).length() < 1.0:
				_add(Kind.POND, Vector2i(x, y))
	for grove: Array in GROVES:
		var planted := 0
		for tries in 200:
			if planted == grove[3]:
				break
			var at: Vector2 = Vector2(grove[1], grove[2]) + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * grove[4]
			if _has_room(Vector2i(at.round())):
				_add(grove[0], Vector2i(at.round()))
				planted += 1


# Whether something can grow on a tile: with a free tile all around it, and not in the yard or on the road.
func _has_room(tile: Vector2i) -> bool:
	if tile.x < 3 or tile.y < 3 or tile.x > GLOOM_FROM - 2 or tile.y > H - 4:
		return false
	if Rect2i(9, 13, 13, 11).has_point(tile) or (tile.y in range(ROAD_Y - 1, ROAD_Y + 2) and tile.x < 20):
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if things.has(tile + Vector2i(x, y)):
				return false
	return true


# A faint road runs from the western edge past your door to the edge of the woods.
func _tread_road(home: House) -> void:
	var x := 0.0
	while x < GLOOM_TO:
		_tread(Vector2(x, ROAD_Y + 0.4 - 0.5 * sin(x * 0.3)), 3.5)
		x += 0.25
	for k in 8:
		_tread(Vector2(home.doorstep()) + Vector2(0.5, 0.1 + k * 0.25), 3.5)
