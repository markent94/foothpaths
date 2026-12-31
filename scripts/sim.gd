class_name Sim
extends RefCounted
## The settlement simulation: plain data and rules with no scene nodes, so it runs headless and in tests.
##
## Settlers walk a looping routine of stops. What happens at a stop follows from the place:
## gather at a resource, hand over and pick up at a sawmill or the beacon, unload at the stockpile.
## Every settler eats and drinks from the stockpile. The settlement starts with one settler, a house
## and a few supplies; every routine, and every fire, is the player's doing.
##
## Everybody else comes on their own: each dusk one stranger who sees a burning fire walks in to stay,
## as long as nobody is still without a house. Newcomers sleep on a bedroll by the fire until there is
## a house for them. Every settler has one knack that makes them better at some routines than others.
##
## At night murks roam the dark. They never step into the light, so light is what protects a
## settler: fires burn wood from the stockpile, houses and lanterns glow on their own, and the
## finished beacon covers the whole valley. After dark a settler keeps working only while the way
## to the next stop, and home from there, is lit from end to end, and otherwise goes home.
##
## Nobody works for ever: a settler who has been awake too long goes home to sleep, lit or not.
##
## A house is a room with walls, one door on its south side and a bed. Settlers walk straight lines,
## turning only at the corners of houses that stand in the way.

enum Item { FOOD, WATER, WOOD, PLANKS, STONE }
enum Kind { TREE, BERRY, ROCK, SPRING, STOCKPILE, SAWMILL, HOUSE, BEACON, FIRE, LANTERN }
enum Status { IDLE, WALKING, WORKING, WAITING, AIMLESS, ASLEEP }
enum Phase { DAY, DUSK, NIGHT }
enum Knack { GREEN_THUMB, WOODCUTTER, STONECUTTER, STRONG_BACK, QUICK_FEET, NIGHT_OWL }

const W := 36
const H := 22
const SUB := 2  # wear cells per tile, each way
const WN := W * SUB
const STEP := 1.0 / 30.0
const CARRY := 3
const SPEED := 3.2  # tiles per second on fresh ground
const REACH := 0.6
const NEED_EVERY := 20.0  # seconds between one settler's meals, and between drinks
const NEEDY_PACE := 0.5  # walking and working speed while hungry or thirsty
const PATH_BONUS := 0.6
const WEAR_PER_TILE := 0.05
const WEAR_DECAY := 0.0012
const BLAZE_COUNT := 8
const MILL_CRAFT := 3.0
const MILL_CAP := 6
const HOUSE_HALF := 1  # tiles a house reaches from its middle tile, each way
const WALL_ROOM := 0.2  # how close to a wall a settler may pass
const CORNER_ROOM := 0.4  # how far out from a corner settlers turn

const DAY_SECONDS := 110.0
const DUSK_SECONDS := 10.0
const NIGHT_SECONDS := 40.0
const CYCLE := DAY_SECONDS + DUSK_SECONDS + NIGHT_SECONDS
# A settler can be awake for a day and part of the evening. Together with a short walk home these
# stay just under one CYCLE, so that everybody keeps sleeping at night instead of drifting into the day.
const AWAKE_SECONDS := 135.0
const SLEEP_SECONDS := 20.0  # from worn out to fully rested

const STRONG_CARRY := 4
const QUICK_PACE := 1.25
const DEFT := 2.0  # with a knack for an item: gathered this much faster, and from this much less stock
const DEFT_ITEM := {Knack.GREEN_THUMB: Item.FOOD, Knack.WOODCUTTER: Item.WOOD, Knack.STONECUTTER: Item.STONE}
# Each knack's name, and what it does.
const KNACKS := {
	Knack.GREEN_THUMB: ["Green thumb", "gets twice the berries from a bush"],
	Knack.WOODCUTTER: ["Woodcutter", "gets twice the wood from a stand of trees"],
	Knack.STONECUTTER: ["Stonecutter", "gets twice the stone from a rock"],
	Knack.STRONG_BACK: ["Strong back", "carries 4 items instead of 3"],
	Knack.QUICK_FEET: ["Quick feet", "walks a quarter faster"],
	Knack.NIGHT_OWL: ["Night owl", "works on in the dark, where murks take no notice"],
}
const TREK_MIN := 12.0  # how far from their bed newcomers step onto the map, in tiles
const TREK_MAX := 24.0

const LIGHT_RADIUS := {Kind.FIRE: 6.0, Kind.HOUSE: 3.0, Kind.LANTERN: 3.6, Kind.BEACON: 60.0}
const EMBER_RADIUS := 2.4  # a fire's light with no wood to burn
const KINDLE_BEFORE := 5.0  # fires are fed from this many seconds before dusk
const BURN_EVERY := 12.0  # seconds one wood keeps a fire going
const MURKS_MAX := 8
const MURKS_STIR := 7.0  # murks start to gather this many seconds before nightfall
const MURK_EVERY := 1.5  # seconds between one murk gathering and the next
const MURK_SPEED := 2.6  # slower than a settler, unless that settler is hungry or thirsty
const MURK_SIGHT := 9.0
const MURK_REACH := 0.5
const SPOOKED_PACE := 1.25

const ITEM_NAMES: Array[String] = ["food", "water", "wood", "planks", "stone"]
# What every settler uses up from the stockpile, and the word for going without.
const NEEDS := {Item.FOOD: "hungry", Item.WATER: "thirsty"}
const LABELS := {
	Kind.TREE: "Trees", Kind.BERRY: "Berry bush", Kind.ROCK: "Rock outcrop", Kind.SPRING: "Spring",
	Kind.STOCKPILE: "Stockpile", Kind.SAWMILL: "Sawmill", Kind.HOUSE: "House", Kind.BEACON: "Beacon",
	Kind.FIRE: "Fire", Kind.LANTERN: "Lantern",
}
const NODE_ITEM := {Kind.TREE: Item.WOOD, Kind.BERRY: Item.FOOD, Kind.ROCK: Item.STONE, Kind.SPRING: Item.WATER}
const NODE_MAX := {Kind.TREE: 6, Kind.BERRY: 5, Kind.ROCK: 6, Kind.SPRING: 6}
const NODE_REGROW := {Kind.TREE: 4.0, Kind.BERRY: 3.0, Kind.ROCK: 5.0, Kind.SPRING: 2.0}
const NODE_HARVEST := {Kind.TREE: 1.1, Kind.BERRY: 0.8, Kind.ROCK: 1.6, Kind.SPRING: 0.5}
const COSTS := {Kind.FIRE: {Item.WOOD: 5}, Kind.SAWMILL: {Item.WOOD: 8}, Kind.HOUSE: {Item.PLANKS: 8}, Kind.LANTERN: {Item.PLANKS: 2}}
const BLURBS := {Kind.FIRE: "Keeps the dark back, draws newcomers", Kind.SAWMILL: "Saws wood into planks", Kind.HOUSE: "A room and a bed for one settler", Kind.LANTERN: "Lights a trail at night"}
const BEACON_NEEDS := {Item.PLANKS: 40, Item.STONE: 25}
# [kind, centre x, centre y, how many, spread in tiles]. Placed in order, so the spring beside the
# stockpile always finds room.
const LAYOUT := [
	[Kind.SPRING, 6, 14, 1, 1.0], [Kind.SPRING, 18, 13, 1, 1.5], [Kind.SPRING, 28, 9, 1, 1.5],
	[Kind.BERRY, 5, 9, 1, 1.0], [Kind.BERRY, 8, 16, 1, 1.0], [Kind.BERRY, 14, 14, 1, 1.0], [Kind.BERRY, 21, 17, 1, 1.0], [Kind.BERRY, 26, 12, 1, 1.0],
	[Kind.TREE, 14, 6, 4, 2.5], [Kind.TREE, 4, 18, 3, 2.0], [Kind.TREE, 21, 10, 4, 2.5], [Kind.TREE, 31, 16, 4, 2.5], [Kind.TREE, 15, 19, 2, 1.5],
	[Kind.ROCK, 24, 5, 3, 2.0], [Kind.ROCK, 33, 9, 2, 1.5], [Kind.ROCK, 19, 2, 1, 1.0],
]
const NAMES: Array[String] = [
	"Ada", "Bram", "Cleo", "Dov", "Edda", "Finn", "Greta", "Hale", "Ines", "Jory", "Kit", "Liv", "Milo",
	"Nell", "Odo", "Pia", "Quin", "Rhea", "Sol", "Tess", "Ugo", "Vera", "Wim", "Xan", "Yara", "Zeb",
]


## A resource node or a building, sitting on one tile.
class Place:
	var id: int
	var kind: int  # Kind
	var x: int
	var y: int
	var stock := 0.0  # resource nodes: items ready to gather
	var raw := 0  # sawmill: wood waiting
	var made := 0  # sawmill: planks ready
	var progress := 0.0  # sawmill: seconds into the current plank
	var fuel := 0.0  # fire: seconds until it needs its next wood
	var glow := 0.0  # fire: 0 for embers, 1 when fed
	var got := PackedInt32Array([0, 0, 0, 0, 0])  # beacon: items delivered, by Item
	var done := false  # beacon: lit

	func centre() -> Vector2:
		return Vector2(x + 0.5, y + 0.5)

	func is_node() -> bool:
		return NODE_ITEM.has(kind)

	## How many tiles this reaches from its middle tile, each way.
	func half() -> int:
		return HOUSE_HALF if kind == Kind.HOUSE else 0

	## The ground inside its outer edges, in tiles.
	func box() -> Rect2:
		return Rect2(x - half(), y - half(), half() * 2 + 1, half() * 2 + 1)

	## Every tile that must be free to build it: a house also needs the one in front of its door.
	func ground() -> Array[Vector2i]:
		var tiles: Array[Vector2i] = []
		for ty in range(y - half(), y + half() + 1):
			for tx in range(x - half(), x + half() + 1):
				tiles.append(Vector2i(tx, ty))
		if kind == Kind.HOUSE:
			tiles.append(Vector2i(x, y + half() + 1))
		return tiles

	## House: where a settler stands just outside the door.
	func doorstep() -> Vector2:
		return centre() + Vector2(0.0, half() + 0.9)

	## House: just inside the door.
	func doormat() -> Vector2:
		return centre() + Vector2(0.0, half() - 0.1)

	## House: 1 if the bed stands on the right, -1 if on the left, so that not all rooms look the same.
	func bed_side() -> int:
		return 1 if x % 2 == 0 else -1

	## House: where its settler lies.
	func bed() -> Vector2:
		return centre() + Vector2(0.78 * bed_side(), -0.6)


## One stop of a routine.
class Stop:
	var place: Place
	var take := -1  # Item to take along from the stockpile, or -1 for nothing

	func _init(at: Place) -> void:
		place = at


class Settler:
	var id: int
	var name: String
	var color: int  # index into the blaze colours
	var pos: Vector2
	var carry := PackedInt32Array([0, 0, 0, 0, 0])  # by Item
	var routine: Array[Stop] = []
	var idx := 0  # the stop being walked to or worked at
	var work := 0.0  # seconds into the current gather
	var did := false  # did anything useful at the current stop
	var fruitless := 0  # stops in a row where nothing useful happened
	var status: int = Status.IDLE
	var note := "No routine yet"
	var need_in := {Item.FOOD: NEED_EVERY, Item.WATER: NEED_EVERY}  # seconds until the next meal and drink
	var lacking: Array[int] = []  # the needs (Items) the stockpile could not meet
	var knack: int  # Knack
	var home: Place  # the house this settler lives in, or null until there is one
	var camp := Vector2.ZERO  # without a house: where the bedroll lies
	var arriving := false  # a newcomer still on the way in
	var rest := 1.0  # 1 fully rested, 0 worn out
	var homebound := false  # done for now: heading home or asleep there
	var indoors := false  # inside their own house, or on their bedroll
	var path := PackedVector2Array()  # the turns still ahead, ending at `path_to`
	var path_to := Vector2.INF
	var path_layout := -1  # the `_layout` the path was found for
	var spooked := false  # caught by a murk, and running home
	var judged := -1  # the routine index `leg_lit` was worked out for, or -1
	var leg_lit := false  # is the way to that stop, and home from there, lit from end to end

	func carried() -> int:
		var total := 0
		for count in carry:
			total += count
		return total

	## How many items fit in this settler's hands.
	func hands() -> int:
		return STRONG_CARRY if knack == Knack.STRONG_BACK else CARRY

	## "Strong back: carries 4 items instead of 3."
	func knack_text() -> String:
		return "%s: %s." % KNACKS[knack]

	## Where the settler sleeps. A camp has no walls, so its door is the bedroll itself.
	func bed() -> Vector2:
		return home.bed() if home != null else camp

	func doormat() -> Vector2:
		return home.doormat() if home != null else camp

	func doorstep() -> Vector2:
		return home.doorstep() if home != null else camp

	## What the settler is doing, with any unmet needs: "Gathering wood, hungry and thirsty".
	func describe() -> String:
		if lacking.is_empty():
			return note
		var words := PackedStringArray()
		for item in lacking:
			words.append(NEEDS[item])
		return "%s, %s" % [note, " and ".join(words)]


## A shy thing that roams the dark. It catches settlers outside the light and never steps into it.
class Murk:
	var id: int
	var pos: Vector2
	var presence := 0.0  # 0..1: how far it has gathered out of the dark
	var drift: float  # which way it circles a light, 1 or -1
	var leaving := false  # it caught someone and is slipping away


var seed_value: int
var time := 0.0
var won_at := -1.0  # time the beacon was lit, or -1
var store := PackedInt32Array([6, 6, 0, 0, 0])  # the stockpile's contents, by Item
var tally := PackedInt32Array([0, 0, 0, 0, 0])  # everything ever unloaded at the stockpile, by Item
var used := PackedInt32Array([0, 0, 0, 0, 0])  # everything eaten, drunk or burned on fires, by Item
var hills: Array[Vector4] = []  # x, y, height, spread: only shapes the contour lines
var nodes: Array[Place] = []
var buildings: Array[Place] = []
var settlers: Array[Settler] = []
var wear := PackedFloat32Array()  # 0..1 per wear cell: how trodden the ground is
var stockpile: Place
var beacon: Place
var lights: Array[Vector3] = []  # every light as x, y, radius
var murks: Array[Murk] = []
var frights := 0  # how often a murk has caught someone

var _next_id := 1
var _decay_in := 1.0
var _murk_in := 0.0
var _welcomed_on := 0  # the last day a stranger set out for the settlement
var _knacks: Array[int] = []  # the knacks still to come before any comes round again
var _houses: Array[Place] = []
var _corners := AStar2D.new()  # the points settlers turn at to get round houses, joined where the way is clear
var _layout := 0  # changes whenever a house is added
var _rng := RandomNumberGenerator.new()


func _init(map_seed: int) -> void:
	seed_value = map_seed
	_rng.seed = map_seed
	wear.resize(WN * H * SUB)
	stockpile = _add_place(buildings, Kind.STOCKPILE, 9, 12)
	beacon = _add_place(buildings, Kind.BEACON, 30, 4)
	var first_house := _add_place(buildings, Kind.HOUSE, 12, 11)
	hills.append(Vector4(30.5, 4.5, 1.0, 5.0))
	for i in 4:
		hills.append(Vector4(_rng.randf_range(3.0, W - 3.0), _rng.randf_range(3.0, H - 3.0), _rng.randf_range(0.3, 0.7), _rng.randf_range(3.5, 6.5)))
	for group: Array in LAYOUT:
		var placed := 0
		var tries := 0
		while placed < group[3] and tries < 80:
			tries += 1
			var x := roundi(group[1] + _rng.randf_range(-1.0, 1.0) * group[4])
			var y := roundi(group[2] + _rng.randf_range(-1.0, 1.0) * group[4])
			if x < 1 or y < 1 or x > W - 2 or y > H - 2 or place_at(x, y, 1) != null:
				continue
			var node := _add_place(nodes, group[0], x, y)
			node.stock = NODE_MAX[node.kind]
			placed += 1
	_knacks.assign(Knack.values())
	_knacks.erase(Knack.GREEN_THUMB)
	var first := _add_settler(Knack.GREEN_THUMB)
	first.home = first_house
	first.pos = first_house.doorstep()


func step(dt: float) -> void:
	time += dt
	for n in nodes:
		var cap: float = NODE_MAX[n.kind]
		if n.stock < cap:
			n.stock = minf(cap, n.stock + dt / NODE_REGROW[n.kind])
	for b in buildings:
		_step_building(b, dt)
	lights = _find_lights()
	_step_newcomers()
	for s in settlers:
		_step_settler(s, dt)
	_step_murks(dt)
	_decay_in -= dt
	if _decay_in <= 0.0:
		_decay_in += 1.0
		for i in wear.size():
			if wear[i] > 0.0:
				wear[i] = maxf(0.0, wear[i] - WEAR_DECAY)


func phase() -> int:
	var t := fposmod(time, CYCLE)
	if t < DAY_SECONDS:
		return Phase.DAY
	return Phase.DUSK if t < DAY_SECONDS + DUSK_SECONDS else Phase.NIGHT


## Seconds until dusk while it is day, and until morning after that.
func phase_left() -> float:
	var t := fposmod(time, CYCLE)
	return DAY_SECONDS - t if t < DAY_SECONDS else CYCLE - t


## Which day of the settlement a moment falls on, counting from 1.
static func day_of(moment: float) -> int:
	return floori(moment / CYCLE) + 1


## How far a place's light reaches right now, in tiles; 0 for anything that gives none.
func light_radius(p: Place) -> float:
	match p.kind:
		Kind.FIRE:
			return lerpf(EMBER_RADIUS, LIGHT_RADIUS[Kind.FIRE], p.glow)
		Kind.HOUSE:
			return LIGHT_RADIUS[Kind.HOUSE]
		Kind.LANTERN:
			return LIGHT_RADIUS[Kind.LANTERN]
		Kind.BEACON:
			return LIGHT_RADIUS[Kind.BEACON] if p.done else 0.0
	return 0.0


func is_lit(at: Vector2) -> bool:
	return _in_light(at, lights)


## Whether the whole routine, and the way home from each stop, would be lit with all fires fed.
## Such a routine carries on after dark until the settler is worn out.
func route_lit(s: Settler) -> bool:
	var fed := _find_lights(true)
	var n := s.routine.size()
	for i in n:
		var at := s.routine[i].place.centre()
		if not _way_lit(at, s.routine[(i + 1) % n].place.centre(), fed) or not _way_lit(at, s.doorstep(), fed):
			return false
	return n > 0


func place_name(p: Place) -> String:
	return LABELS[p.kind]


## The verb for how a resource's stock comes back.
func renew_verb(p: Place) -> String:
	return "refill" if p.kind == Kind.SPRING else "regrow"


## The node or building within `gap` tiles of a tile, if any.
func place_at(x: int, y: int, gap := 0) -> Place:
	for p in nodes:
		if absi(p.x - x) <= gap and absi(p.y - y) <= gap:
			return p
	for p in buildings:
		if absi(p.x - x) <= gap + p.half() and absi(p.y - y) <= gap + p.half():
			return p
	return null


## The closest node or building within `radius` tiles of a point, if any; failing that, the house around it.
func place_near(at: Vector2, radius: float) -> Place:
	var best: Place = null
	for p in nodes:
		if p.centre().distance_to(at) < radius:
			radius = p.centre().distance_to(at)
			best = p
	for p in buildings:
		if p.kind != Kind.HOUSE and p.centre().distance_to(at) < radius:
			radius = p.centre().distance_to(at)
			best = p
	if best == null:
		for h in _houses:
			if h.box().has_point(at):
				return h
	return best


## The closest settler within `radius` tiles of a point, if any.
func settler_near(at: Vector2, radius: float) -> Settler:
	var best: Settler = null
	for s in settlers:
		if s.pos.distance_to(at) < radius:
			radius = s.pos.distance_to(at)
			best = s
	return best


func can_stop(p: Place) -> bool:
	return p.kind != Kind.HOUSE and p.kind != Kind.FIRE and p.kind != Kind.LANTERN


## Whether `p` can be added to the end of the routine: a place cannot directly follow itself.
func can_add_stop(s: Settler, p: Place) -> bool:
	return can_stop(p) and (s.routine.is_empty() or s.routine[-1].place != p)


func add_stop(s: Settler, p: Place) -> bool:
	if not can_add_stop(s, p):
		return false
	s.routine.append(Stop.new(p))
	s.fruitless = 0
	return true


func remove_stop(s: Settler, i: int) -> void:
	s.routine.remove_at(i)
	if s.idx > i:
		s.idx -= 1
	if s.idx >= s.routine.size():
		s.idx = 0
	s.work = 0.0
	s.fruitless = 0
	s.judged = -1


func clear_routine(s: Settler) -> void:
	s.routine.clear()
	s.idx = 0
	s.work = 0.0
	s.fruitless = 0
	s.judged = -1


func set_take(s: Settler, i: int, item: int) -> void:
	s.routine[i].take = item
	s.fruitless = 0


## What a stop will do, as [text, warning]. The warning is empty unless the stop can do nothing useful.
func stop_plan(s: Settler, i: int) -> PackedStringArray:
	var stop := s.routine[i]
	var p := stop.place
	if p.is_node():
		var item: int = NODE_ITEM[p.kind]
		return PackedStringArray(["Gather %s" % ITEM_NAMES[item], _unwanted(s, item, i)])
	match p.kind:
		Kind.STOCKPILE:
			if stop.take < 0:
				return PackedStringArray(["Unload everything", ""])
			return PackedStringArray(["Unload, then take %s" % ITEM_NAMES[stop.take], _unwanted(s, stop.take, i)])
		Kind.SAWMILL:
			return PackedStringArray(["Hand over wood, pick up planks" if _wanted_later(s, Item.PLANKS, i) else "Hand over wood", ""])
	if p.done:
		return PackedStringArray(["Nothing left to deliver", "The beacon is already lit"])
	return PackedStringArray(["Deliver planks and stone", ""])


func can_afford(kind: int) -> bool:
	var cost: Dictionary = COSTS[kind]
	for item: int in cost:
		if store[item] < cost[item]:
			return false
	return true


func can_place(kind: int, x: int, y: int) -> bool:
	var trial := Place.new()
	trial.kind = kind
	trial.x = x
	trial.y = y
	for tile in trial.ground():
		if tile.x < 0 or tile.y < 0 or tile.x >= W or tile.y >= H or place_at(tile.x, tile.y) != null:
			return false
		for h in _houses:
			if tile == Vector2i(h.x, h.y + HOUSE_HALF + 1):
				return false  # someone's doorstep
		for s in settlers:
			if s.home == null and tile == Vector2i(s.camp):
				return false  # someone's bedroll
	return true


func build(kind: int, x: int, y: int) -> Place:
	if not can_afford(kind) or not can_place(kind, x, y):
		return null
	var cost: Dictionary = COSTS[kind]
	for item: int in cost:
		store[item] -= cost[item]
	return _add_place(buildings, kind, x, y)


func _add_place(list: Array[Place], kind: int, x: int, y: int) -> Place:
	var p := Place.new()
	p.id = _next_id
	_next_id += 1
	p.kind = kind
	p.x = x
	p.y = y
	list.append(p)
	if kind == Kind.HOUSE:
		_houses.append(p)
		_map_corners()
	return p


func _add_settler(knack: int) -> Settler:
	var n := settlers.size()
	var s := Settler.new()
	s.id = _next_id
	_next_id += 1
	s.name = NAMES[n] if n < NAMES.size() else "Settler %d" % (n + 1)
	s.color = n % BLAZE_COUNT
	s.knack = knack
	s.rest = maxf(0.0, 1.0 - fposmod(time, CYCLE) / AWAKE_SECONDS)  # up since this morning, like everyone else
	settlers.append(s)
	return s


# Campers move into empty houses, and at dusk a stranger may set out for the settlement.
func _step_newcomers() -> void:
	for s in settlers:
		if s.home == null and not s.homebound and not s.indoors:
			s.home = _empty_house()
			s.judged = -1
	if phase() != Phase.DUSK or _welcomed_on >= day_of(time) or _houses.size() < settlers.size():
		return
	if _campfire() != null or (beacon.done and _empty_house() != null):
		_welcomed_on = day_of(time)
		_welcome()


# A stranger steps onto the map and heads for an empty house, or else for a spot beside the fire.
func _welcome() -> Settler:
	if _knacks.is_empty():
		_knacks.assign(Knack.values())
	var house := _empty_house()
	var camp := Vector2.ZERO if house != null else _camp_by(_campfire())
	var s := _add_settler(_knacks.pop_at(_rng.randi_range(0, _knacks.size() - 1)))
	s.home = house
	s.camp = camp
	s.homebound = true
	s.arriving = true
	for tries in 60:
		s.pos = Vector2(_rng.randf_range(0.0, W), _rng.randf_range(0.0, H))
		if _rng.randf() < 0.5:
			s.pos.x = 0.0 if s.pos.x < W * 0.5 else float(W)
		else:
			s.pos.y = 0.0 if s.pos.y < H * 0.5 else float(H)
		var trek := s.pos.distance_to(s.doorstep())
		if trek > TREK_MIN and trek < TREK_MAX and _clear(s.pos, s.pos):
			break
	return s


func _empty_house() -> Place:
	for h in _houses:
		if not settlers.any(func(s: Settler) -> bool: return s.home == h):
			return h
	return null


# The fire strangers head for: the burning one closest to the stockpile. Under the finished beacon embers will do.
func _campfire() -> Place:
	var best: Place = null
	for b in buildings:
		if b.kind == Kind.FIRE and (b.glow > 0.5 or beacon.done):
			if best == null or b.centre().distance_to(stockpile.centre()) < best.centre().distance_to(stockpile.centre()):
				best = b
	return best


# The closest free tile to a fire, which even the light of embers reaches; the fire's own if it is hemmed in.
func _camp_by(fire: Place) -> Vector2:
	var best := fire.centre()
	var closest := EMBER_RADIUS
	for y in range(fire.y - 2, fire.y + 3):
		for x in range(fire.x - 2, fire.x + 3):
			var at := Vector2(x + 0.5, y + 0.5)
			if at.distance_to(fire.centre()) < closest and can_place(Kind.LANTERN, x, y):
				closest = at.distance_to(fire.centre())
				best = at
	return best


func _wear_cell(at: Vector2) -> int:
	var cx := clampi(floori(at.x * SUB), 0, WN - 1)
	var cy := clampi(floori(at.y * SUB), 0, H * SUB - 1)
	return cy * WN + cx


func _accepts(p: Place, item: int) -> bool:
	match p.kind:
		Kind.STOCKPILE:
			return true
		Kind.SAWMILL:
			return item == Item.WOOD
		Kind.BEACON:
			return not p.done and BEACON_NEEDS.get(item, 0) > p.got[item]
	return false


## True when some other stop of the routine, after stop `from`, will take this item.
func _wanted_later(s: Settler, item: int, from := -1) -> bool:
	var n := s.routine.size()
	var start := s.idx if from < 0 else from
	for k in range(1, n):
		if _accepts(s.routine[(start + k) % n].place, item):
			return true
	return false


func _unwanted(s: Settler, item: int, from: int) -> String:
	return "" if _wanted_later(s, item, from) else "No later stop takes %s" % ITEM_NAMES[item]


## True while the settler holds something no stop on the routine will take.
func _has_spare(s: Settler) -> bool:
	for item in ITEM_NAMES.size():
		if s.carry[item] == 0:
			continue
		var taken := false
		for stop in s.routine:
			if _accepts(stop.place, item):
				taken = true
				break
		if not taken:
			return true
	return false


func _set_status(s: Settler, status: int, note: String) -> void:
	s.status = status
	s.note = note


# Places the turning points around every house and joins those with a clear line between them.
func _map_corners() -> void:
	_layout += 1
	_corners.clear()
	for h in _houses:
		var around := h.box().grow(CORNER_ROOM)
		for corner: Vector2 in [around.position, Vector2(around.end.x, around.position.y), around.end, Vector2(around.position.x, around.end.y)]:
			if Rect2(0, 0, W, H).has_point(corner) and _clear(corner, corner):
				_corners.add_point(_corners.get_available_point_id(), corner)
	var ids := _corners.get_point_ids()
	for i in ids.size():
		for k in range(i + 1, ids.size()):
			if _clear(_corners.get_point_position(ids[i]), _corners.get_point_position(ids[k])):
				_corners.connect_points(ids[i], ids[k])


# Whether a straight walk from a to b keeps clear of every house.
func _clear(a: Vector2, b: Vector2) -> bool:
	for h in _houses:
		var wall := h.box().grow(WALL_ROOM)
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			var go := b[axis] - a[axis]
			if is_zero_approx(go):
				if a[axis] <= wall.position[axis] or a[axis] >= wall.end[axis]:
					leave = -1.0
			else:
				var t1 := (wall.position[axis] - a[axis]) / go
				var t2 := (wall.end[axis] - a[axis]) / go
				enter = maxf(enter, minf(t1, t2))
				leave = minf(leave, maxf(t1, t2))
		if enter <= leave:
			return false
	return true


## The points a settler walks through from a to b, both outdoors, ending with b itself.
func way(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _clear(a, b):
		return PackedVector2Array([b])
	var corners := _corners.get_point_ids()
	var start := _corners.get_available_point_id()
	_corners.add_point(start, a)
	var goal := _corners.get_available_point_id()
	_corners.add_point(goal, b)
	for id in corners:
		var corner := _corners.get_point_position(id)
		if _clear(a, corner):
			_corners.connect_points(start, id)
		if _clear(corner, b):
			_corners.connect_points(id, goal)
	var points := _corners.get_point_path(start, goal)
	_corners.remove_point(start)
	_corners.remove_point(goal)
	if points.is_empty():
		return PackedVector2Array([b])  # boxed in: better through a wall than stuck for good
	points.remove_at(0)
	return points


# Walks the settler to a point: round any houses outdoors, by way of the doormat indoors. Returns true
# once within reach.
func _travel(s: Settler, at: Vector2, dt: float, reach := REACH) -> bool:
	if s.path_to != at or s.path_layout != _layout:
		s.path = PackedVector2Array([s.doormat(), at]) if s.indoors else way(s.pos, at)
		s.path_to = at
		s.path_layout = _layout
	if s.path.size() > 1:
		if _walk_to(s, s.path[0], dt, 0.05):
			s.path.remove_at(0)
		return false
	if not _walk_to(s, at, dt, reach):
		return false
	s.path_to = Vector2.INF
	return true


## Moves the settler straight toward a point, wearing the ground on the way. Returns true once within reach.
func _walk_to(s: Settler, at: Vector2, dt: float, reach := REACH) -> bool:
	var to := at - s.pos
	var dist := to.length()
	if dist <= reach:
		return true
	var cell := _wear_cell(s.pos)
	var speed := SPEED * (QUICK_PACE if s.knack == Knack.QUICK_FEET else 1.0)
	var stride := minf(dist - reach + 0.01, speed * (1.0 + PATH_BONUS * wear[cell]) * dt)
	s.pos += to / dist * stride
	wear[cell] = minf(1.0, wear[cell] + stride * WEAR_PER_TILE)
	return false


func _unload(s: Settler) -> void:
	for item in ITEM_NAMES.size():
		if s.carry[item] > 0:
			store[item] += s.carry[item]
			tally[item] += s.carry[item]
			s.carry[item] = 0
			s.did = true


## Does this tick's work at the current stop. Returns true once the settler is finished here.
func _act_at(s: Settler, stop: Stop, dt: float) -> bool:
	var p := stop.place
	if p.is_node():
		var item: int = NODE_ITEM[p.kind]
		if s.carried() >= s.hands() or not _wanted_later(s, item):
			return true
		var skill := DEFT if DEFT_ITEM.get(s.knack, -1) == item else 1.0
		if p.stock >= 1.0 / skill:
			_set_status(s, Status.WORKING, "Gathering %s" % ITEM_NAMES[item])
			s.work += dt * skill
			if s.work >= NODE_HARVEST[p.kind]:
				s.work = 0.0
				p.stock -= 1.0 / skill
				s.carry[item] += 1
				s.did = true
			return false
		if s.carried() > 0:
			return true
		_set_status(s, Status.WAITING, "Waiting for the %s to %s" % [place_name(p).to_lower(), renew_verb(p)])
		return false
	match p.kind:
		Kind.STOCKPILE:
			_unload(s)
			if stop.take < 0 or not _wanted_later(s, stop.take):
				return true
			var n := mini(s.hands(), store[stop.take])
			if n >= 1:
				store[stop.take] -= n
				s.carry[stop.take] = n
				s.did = true
				return true
			_set_status(s, Status.WAITING, "Waiting for %s at the stockpile" % ITEM_NAMES[stop.take])
			return false
		Kind.SAWMILL:
			var give := mini(s.carry[Item.WOOD], MILL_CAP - p.raw)
			if give > 0:
				p.raw += give
				s.carry[Item.WOOD] -= give
				s.did = true
			var wants := _wanted_later(s, Item.PLANKS)
			var grab := mini(s.hands() - s.carried(), p.made) if wants else 0
			if grab > 0:
				p.made -= grab
				s.carry[Item.PLANKS] += grab
				s.did = true
			# Wood that does not fit is carried on if a later stop takes it; a pure feeder waits for room.
			if s.carry[Item.WOOD] > 0 and not _wanted_later(s, Item.WOOD):
				_set_status(s, Status.WAITING, "Waiting: the sawmill is full of wood")
				return false
			# An empty-handed collector waits only while the mill is sawing; at an idle mill the routine moves on.
			if not s.did and wants and s.carried() == 0 and p.raw >= 1:
				_set_status(s, Status.WAITING, "Waiting for planks at the sawmill")
				return false
			return true
		Kind.BEACON:
			if p.done:
				return true
			var complete := true
			for item: int in BEACON_NEEDS:
				var give := mini(s.carry[item], BEACON_NEEDS[item] - p.got[item])
				if give > 0:
					p.got[item] += give
					s.carry[item] -= give
					s.did = true
				if p.got[item] < BEACON_NEEDS[item]:
					complete = false
			if complete:
				p.done = true
				won_at = time
	return true


func _step_settler(s: Settler, dt: float) -> void:
	if s.status == Status.ASLEEP:
		s.rest = minf(1.0, s.rest + dt / SLEEP_SECONDS)
	else:
		s.rest = maxf(0.0, s.rest - dt / AWAKE_SECONDS)
		_step_needs(s, dt)
	var pace := 1.0 if s.lacking.is_empty() else NEEDY_PACE
	if s.homebound and _may_carry_on(s):
		s.homebound = false
		s.arriving = false
		s.spooked = false
		s.judged = -1
	elif not s.homebound and _must_go_home(s):
		s.homebound = true
		s.work = 0.0
	if s.homebound:
		_go_home(s, dt * (SPOOKED_PACE if s.spooked else pace))
		return
	if s.indoors:
		_set_status(s, Status.WALKING, "Up and on the way out")
		if _travel(s, s.doorstep(), dt * pace, 0.05):
			s.indoors = false
		return
	if _has_spare(s):
		# Cargo the routine cannot use goes back to the stockpile before anything else.
		_set_status(s, Status.WALKING, "Taking spare cargo to the stockpile")
		if _travel(s, stockpile.centre(), dt * pace):
			_unload(s)
		s.work = 0.0
		return
	if s.routine.is_empty():
		_set_status(s, Status.IDLE, "No routine yet")
		return
	var stop := s.routine[s.idx]
	if not _travel(s, stop.place.centre(), dt * pace):
		s.work = 0.0
		s.did = false
		_set_status(s, Status.WALKING, "Walking to the %s" % place_name(stop.place).to_lower())
	elif _act_at(s, stop, dt * pace):
		s.fruitless = 0 if s.did else s.fruitless + 1
		s.did = false
		s.work = 0.0
		s.idx = (s.idx + 1) % s.routine.size()
	if s.fruitless >= maxi(2, s.routine.size()):
		_set_status(s, Status.AIMLESS, "Nothing to do on this routine")


func _step_needs(s: Settler, dt: float) -> void:
	for item: int in NEEDS:
		s.need_in[item] -= dt
		if s.need_in[item] > 0.0:
			continue
		if store[item] >= 1:
			store[item] -= 1
			used[item] += 1
			s.lacking.erase(item)
			s.need_in[item] += NEED_EVERY
		else:
			if not s.lacking.has(item):
				s.lacking.append(item)
			s.need_in[item] = 1.0  # look again shortly


# By day only a worn-out settler goes home. After dark so does everyone whose way is not lit; a
# worn-out one on a lit routine waits for a spot from which the way home is lit too. Night owls do
# not mind the dark.
func _must_go_home(s: Settler) -> bool:
	if phase() == Phase.DAY:
		return s.rest == 0.0
	if s.routine.is_empty():
		return true
	if s.knack == Knack.NIGHT_OWL:
		return s.rest == 0.0
	if not is_lit(s.pos):
		return true
	if s.judged != s.idx:
		s.judged = s.idx
		var next := s.routine[s.idx].place.centre()
		s.leg_lit = _way_lit(s.pos, next, lights) and _way_lit(next, s.doorstep(), lights)
	return not s.leg_lit or (s.rest == 0.0 and _way_lit(s.pos, s.doorstep(), lights))


# Sleepers get up in the morning once fully rested. Someone still on the way home at daybreak turns
# back to work unless worn out.
func _may_carry_on(s: Settler) -> bool:
	return phase() == Phase.DAY and (s.rest == 1.0 if s.status == Status.ASLEEP else s.rest > 0.0)


func _go_home(s: Settler, dt: float) -> void:
	if s.status == Status.ASLEEP:
		return
	if s.indoors:
		if _travel(s, s.bed(), dt, 0.05):
			s.spooked = false
			_set_status(s, Status.ASLEEP, "Asleep at home" if s.home != null else "Asleep by the fire")
		else:
			_set_status(s, Status.WALKING, "Going to bed")
		return
	# A last load goes to the stockpile unless that is well out of the way.
	if s.carried() > 0 and s.pos.distance_to(stockpile.centre()) < s.pos.distance_to(s.doorstep()) + 3.0:
		_set_status(s, Status.WALKING, "Bringing the last load in")
		if _travel(s, stockpile.centre(), dt):
			_unload(s)
	elif _travel(s, s.doorstep(), dt, 0.05):
		s.indoors = true
		s.arriving = false
	else:
		var what := "Running %s from a murk" if s.spooked else "New here, walking %s" if s.arriving else "Worn out, going %s to sleep" if s.rest == 0.0 else "Heading %s for the night"
		_set_status(s, Status.WALKING, what % ("home" if s.home != null else "to the fire"))


# From shortly before dusk until morning a fire burns wood from the stockpile; with none it sinks to embers.
func _step_fire(f: Place, dt: float) -> void:
	if phase() == Phase.DAY and phase_left() > KINDLE_BEFORE:
		f.fuel = 0.0
	else:
		f.fuel = maxf(0.0, f.fuel - dt)
		if f.fuel == 0.0 and store[Item.WOOD] >= 1:
			store[Item.WOOD] -= 1
			used[Item.WOOD] += 1
			f.fuel = BURN_EVERY
	f.glow = move_toward(f.glow, 1.0 if f.fuel > 0.0 else 0.0, dt * 0.3)


# Every light as it is now, or as it would be with all fires fed.
func _find_lights(all_fed := false) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for b in buildings:
		var radius: float = LIGHT_RADIUS[Kind.FIRE] if all_fed and b.kind == Kind.FIRE else light_radius(b)
		if radius > 0.0:
			found.append(Vector3(b.x + 0.5, b.y + 0.5, radius))
	return found


func _in_light(at: Vector2, from: Array[Vector3]) -> bool:
	for l in from:
		if at.distance_squared_to(Vector2(l.x, l.y)) <= l.z * l.z:
			return true
	return false


func _way_lit(a: Vector2, b: Vector2, from: Array[Vector3]) -> bool:
	var here := a
	for turn in way(a, b):
		var pieces := maxi(1, ceili(here.distance_to(turn) / 0.4))
		for k in pieces + 1:
			if not _in_light(here.lerp(turn, float(k) / pieces), from):
				return false
		here = turn
	return true


func _step_murks(dt: float) -> void:
	var dark := phase() != Phase.DAY and phase_left() <= NIGHT_SECONDS + MURKS_STIR and not beacon.done
	_murk_in = maxf(0.0, _murk_in - dt)
	if dark and _murk_in == 0.0 and murks.size() < mini(MURKS_MAX, 2 + day_of(time)):
		_murk_in = MURK_EVERY
		_add_murk()
	for i in range(murks.size() - 1, -1, -1):
		var m := murks[i]
		var stays := dark and not m.leaving and not is_lit(m.pos)
		m.presence = move_toward(m.presence, 1.0 if stays else 0.0, dt * (0.8 if stays else 1.5))
		if m.presence == 0.0 and not stays:
			murks.remove_at(i)
		else:
			_step_murk(m, dt)


# Murks gather well away from both light and settlers, so nobody is caught without warning.
func _add_murk() -> void:
	for tries in 12:
		var at := Vector2(_rng.randf_range(0.5, W - 0.5), _rng.randf_range(0.5, H - 0.5))
		if _light_gap(at, _nearest_light(at)) < 3.0 or settler_near(at, 5.0) != null:
			continue
		var m := Murk.new()
		m.id = _next_id
		_next_id += 1
		m.pos = at
		m.drift = 1.0 if m.id % 2 == 0 else -1.0
		murks.append(m)
		return


func _step_murk(m: Murk, dt: float) -> void:
	var light := _nearest_light(m.pos)
	var gap := _light_gap(m.pos, light)
	var away := Vector2(light.x, light.y).direction_to(m.pos)
	var prey: Settler = null
	var sight := MURK_SIGHT
	for s in settlers:
		if s.spooked or s.knack == Knack.NIGHT_OWL or s.status == Status.ASLEEP or is_lit(s.pos):
			continue
		if m.pos.distance_to(s.pos) < sight:
			sight = m.pos.distance_to(s.pos)
			prey = s
	var going: Vector2
	if prey != null and not m.leaving:
		going = m.pos.direction_to(prey.pos) * MURK_SPEED
		if gap < 0.4 and going.dot(away) < 0.0:
			going -= away * going.dot(away)  # slide along the edge of the light instead of entering it
		if m.presence == 1.0 and sight < MURK_REACH:
			_spook(prey)
			m.leaving = true
	else:
		# Nobody to chase: circle the nearest light at arm's length, looking in.
		var margin := 0.8 + 0.5 * (m.id % 3)
		going = away.orthogonal() * m.drift * 0.6
		if gap > margin + 0.3:
			going -= away * 1.4
		elif gap < margin:
			going += away * 2.4
	m.pos = (m.pos + going * dt).clamp(Vector2.ZERO, Vector2(W, H))


# A caught settler comes to no harm, but drops everything and runs home.
func _spook(s: Settler) -> void:
	frights += 1
	s.spooked = true
	s.homebound = true
	s.carry.fill(0)


# The light whose edge is closest to a point.
func _nearest_light(at: Vector2) -> Vector3:
	var best := lights[0]
	for l in lights:
		if _light_gap(at, l) < _light_gap(at, best):
			best = l
	return best


func _light_gap(at: Vector2, light: Vector3) -> float:
	return at.distance_to(Vector2(light.x, light.y)) - light.z


func _step_building(b: Place, dt: float) -> void:
	if b.kind == Kind.SAWMILL:
		if b.raw < 1:
			b.progress = 0.0
		elif b.made < MILL_CAP:
			b.progress += dt
			if b.progress >= MILL_CRAFT:
				b.progress -= MILL_CRAFT
				b.raw -= 1
				b.made += 1
	elif b.kind == Kind.FIRE:
		_step_fire(b, dt)
