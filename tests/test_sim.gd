extends SceneTree
## Headless checks of the simulation rules.
## Run from the project folder: godot --headless --path . -s tests/test_sim.gd
## To run only some parts, name them at the end: -- nights murks

var _failed := 0


func _init() -> void:
	_run()
	print("\n%d check(s) FAILED" % _failed if _failed > 0 else "\nall checks passed")
	quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		_failed += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", what, "  [%s]" % detail if detail != "" else ""])


# Runs the game for some seconds of daylight, jumping the clock over dusk and night as if all had slept.
func _advance(sim: Sim, seconds: float) -> void:
	for i in int(seconds / Sim.STEP):
		if sim.phase() == Sim.Phase.DAY and sim.phase_left() <= Sim.KINDLE_BEFORE:
			sim.time += sim.phase_left() + Sim.DUSK_SECONDS + Sim.NIGHT_SECONDS
			for s in sim.settlers:
				s.rest = 1.0
		sim.step(Sim.STEP)


# Runs the game with its nights.
func _live(sim: Sim, seconds: float) -> void:
	for i in int(seconds / Sim.STEP):
		sim.step(Sim.STEP)


func _live_until(sim: Sim, phase: int) -> void:
	while sim.phase() != phase:
		sim.step(Sim.STEP)


func _of_kind(sim: Sim, kind: int, near: Sim.Place) -> Array[Sim.Place]:
	var found: Array[Sim.Place] = []
	for p in sim.nodes:
		if p.kind == kind:
			found.append(p)
	found.sort_custom(func(a: Sim.Place, b: Sim.Place) -> bool: return a.centre().distance_to(near.centre()) < b.centre().distance_to(near.centre()))
	return found


func _loop(sim: Sim, s: Sim.Settler, places: Array[Sim.Place]) -> void:
	sim.clear_routine(s)
	for p in places:
		sim.add_stop(s, p)


# A game under way: the first settler has the food and water loop, and a fire stands by the stockpile.
# Strangers keep away unless asked for, so that a check knows who is there.
func _settled(map_seed: int, strangers := false) -> Sim:
	var sim := Sim.new(map_seed)
	_loop(sim, sim.settlers[0], [_of_kind(sim, Sim.Kind.BERRY, sim.stockpile)[0], sim.stockpile, _of_kind(sim, Sim.Kind.SPRING, sim.stockpile)[0], sim.stockpile])
	sim.store[Sim.Item.WOOD] = 5
	sim.build(Sim.Kind.FIRE, 10, 13)
	if not strangers:
		sim._welcomed_on = 1000000
	return sim


# Puts up a house with a settler already in it, whose knack is of no use to the checks.
func _housed(sim: Sim, x: int, y: int) -> Sim.Settler:
	sim.store[Sim.Item.PLANKS] += 8
	var house := sim.build(Sim.Kind.HOUSE, x, y)
	var s := sim._add_settler(Sim.Knack.GREEN_THUMB)
	s.home = house
	s.pos = house.doorstep()
	return s


func _fed(sim: Sim) -> void:
	for item in sim.store.size():
		sim.store[item] = 50


func _print_map(sim: Sim) -> void:
	var glyphs := {Sim.Kind.TREE: "T", Sim.Kind.BERRY: "b", Sim.Kind.ROCK: "R", Sim.Kind.SPRING: "~", Sim.Kind.STOCKPILE: "S", Sim.Kind.BEACON: "B", Sim.Kind.FIRE: "f", Sim.Kind.HOUSE: "H"}
	for y in Sim.H:
		var row := ""
		for x in Sim.W:
			var p := sim.place_at(x, y)
			row += glyphs[p.kind] if p != null else "."
		print(row)


func _run() -> void:
	var parts := {
		"opening": _check_opening, "days": _check_days, "nights": _check_nights, "rooms": _check_rooms,
		"murks": _check_murks, "newcomers": _check_newcomers, "strangers": _check_strangers, "knacks": _check_knacks,
	}
	var only := OS.get_cmdline_user_args()
	for part: String in parts:
		if only.is_empty() or only.has(part):
			parts[part].call()


func _check_opening() -> void:
	var sim := Sim.new(7)
	_print_map(sim)
	var ada := sim.settlers[0]
	var home := sim.stockpile
	_check("one settler at start, with a house", sim.settlers.size() == 1 and ada.home != null and ada.home.kind == Sim.Kind.HOUSE)
	_check("nothing is automated yet", ada.routine.is_empty() and sim.time == 0.0 and sim.wear.count(0.0) == sim.wear.size())
	_check("there is no fire yet", not sim.buildings.any(func(b: Sim.Place) -> bool: return b.kind == Sim.Kind.FIRE))
	sim.step(Sim.STEP)
	_check("Ada stands idle", ada.status == Sim.Status.IDLE, ada.note)
	_check("a fire costs wood", not sim.can_afford(Sim.Kind.FIRE) and sim.build(Sim.Kind.FIRE, 10, 13) == null)

	# left alone, the starting supplies run out but the first night is still safe
	_live(sim, 100)
	_check("the starting supplies last most of the first day", ada.lacking.is_empty(), "food %d water %d" % [sim.store[Sim.Item.FOOD], sim.store[Sim.Item.WATER]])
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 5)
	_check("with no fire, Ada is still safe at home", ada.status == Sim.Status.ASLEEP and sim.is_lit(ada.pos) and sim.frights == 0, ada.note)
	_check("only the house gives light", sim.lights.size() == 1)

	# a player who starts slowly: food and water after 20 s, then wood, then a fire before dusk
	sim = Sim.new(7)
	ada = sim.settlers[0]
	_live(sim, 20)
	_loop(sim, ada, [_of_kind(sim, Sim.Kind.BERRY, home)[0], sim.stockpile, _of_kind(sim, Sim.Kind.SPRING, home)[0], sim.stockpile, _of_kind(sim, Sim.Kind.TREE, home)[0], sim.stockpile])
	while not sim.can_afford(Sim.Kind.FIRE) and sim.time < 600.0:
		sim.step(Sim.STEP)
	var fire := sim.build(Sim.Kind.FIRE, 10, 13)
	_check("a first fire is up well before dusk", fire != null and sim.phase() == Sim.Phase.DAY and sim.phase_left() > 30.0, "at %s" % Look.clock(sim.time))
	_check("the fire was paid for", sim.store[Sim.Item.WOOD] < 3)
	_live_until(sim, Sim.Phase.NIGHT)
	_check("and has wood to burn that night", sim.light_radius(fire) == Sim.LIGHT_RADIUS[Sim.Kind.FIRE], "wood %d" % sim.store[Sim.Item.WOOD])

	# every fire burns its own wood
	sim = _settled(7)
	sim.store[Sim.Item.WOOD] = 5
	sim.build(Sim.Kind.FIRE, 14, 8)
	sim.clear_routine(sim.settlers[0])
	sim.store[Sim.Item.WOOD] = 20
	_live_until(sim, Sim.Phase.NIGHT)
	_live_until(sim, Sim.Phase.DAY)
	_check("two fires burn twice the wood", sim.store[Sim.Item.WOOD] == 10, "%d burned" % (20 - sim.store[Sim.Item.WOOD]))


func _check_days() -> void:
	var sim := _settled(7)
	var home := sim.stockpile
	var beacon := sim.beacon
	var ada := sim.settlers[0]
	var trees := _of_kind(sim, Sim.Kind.TREE, home)
	var rocks := _of_kind(sim, Sim.Kind.ROCK, beacon)
	var springs := _of_kind(sim, Sim.Kind.SPRING, home)
	_check("map has trees, berries, rocks and springs", trees.size() >= 12 and _of_kind(sim, Sim.Kind.BERRY, home).size() >= 4 and rocks.size() >= 5 and springs.size() >= 2,
		"trees %d berries %d rocks %d springs %d" % [trees.size(), _of_kind(sim, Sim.Kind.BERRY, home).size(), rocks.size(), springs.size()])

	_check("a food and water loop has no warnings", range(4).all(func(i: int) -> bool: return sim.stop_plan(ada, i)[1] == ""))

	# two more settlers
	var bram := _housed(sim, 16, 11)
	_check("house built and paid for", bram.home != null and sim.store[Sim.Item.PLANKS] == 0)
	_check("house is not a stop", not sim.can_stop(bram.home) and not sim.add_stop(ada, bram.home))
	var cleo := _housed(sim, 7, 10)
	_advance(sim, 4)
	_check("a house alone brings nobody", sim.settlers.size() == 3)
	_check("Bram is idle", bram.status == Sim.Status.IDLE)

	# gather loop
	sim.add_stop(bram, trees[0])
	_check("one-stop routine warns", sim.stop_plan(bram, 0)[1] != "", sim.stop_plan(bram, 0)[1])
	sim.add_stop(bram, home)
	_check("duplicate consecutive stop refused", not sim.add_stop(bram, home))
	_check("two-stop routine has no warning", sim.stop_plan(bram, 0)[1] == "")
	_advance(sim, 60)
	_check("tree, stockpile brings wood", sim.store[Sim.Item.WOOD] >= 8, "wood %d after 60s" % sim.store[Sim.Item.WOOD])

	# sawmill chain
	_check("can afford sawmill", sim.can_afford(Sim.Kind.SAWMILL))
	_check("cannot build on an occupied tile", sim.build(Sim.Kind.SAWMILL, home.x, home.y) == null)
	var mill := sim.build(Sim.Kind.SAWMILL, 9, 9)
	_check("sawmill built", mill != null)
	sim.clear_routine(bram)
	sim.add_stop(bram, trees[0])
	sim.add_stop(bram, mill)
	sim.add_stop(bram, home)
	_check("mill stop says it picks up planks", sim.stop_plan(bram, 1)[0].contains("pick up planks"))
	_advance(sim, 120)
	_check("tree, sawmill, stockpile brings planks", sim.store[Sim.Item.PLANKS] >= 10, "planks %d after 120s" % sim.store[Sim.Item.PLANKS])
	_check("Bram not flagged aimless", bram.status != Sim.Status.AIMLESS, bram.note)

	# feeders with no collector: back-pressure
	sim.clear_routine(bram)
	sim.add_stop(bram, trees[0])
	sim.add_stop(bram, mill)
	sim.add_stop(cleo, trees[1])
	sim.add_stop(cleo, mill)
	_check("feeder mill stop only hands over", sim.stop_plan(bram, 1)[0] == "Hand over wood")
	_advance(sim, 240)
	_check("mill jams when nobody collects", mill.made == 6 and mill.raw == 6, "raw %d made %d" % [mill.raw, mill.made])
	_check("feeders wait at the jam", bram.status == Sim.Status.WAITING and cleo.status == Sim.Status.WAITING, "%s | %s" % [bram.note, cleo.note])
	_check("feeders hold wood, not planks", bram.carry[Sim.Item.PLANKS] == 0 and bram.carry[Sim.Item.WOOD] > 0)

	# a collector clears the jam
	sim.clear_routine(cleo)
	sim.add_stop(cleo, mill)
	sim.add_stop(cleo, home)
	var before := sim.store[Sim.Item.PLANKS]
	_advance(sim, 120)
	_check("collector drains the mill", sim.store[Sim.Item.PLANKS] > before + 10, "planks %d to %d" % [before, sim.store[Sim.Item.PLANKS]])
	_check("feeder moves again", bram.status != Sim.Status.WAITING or mill.made < 6, bram.note)

	# stockpile take, then beacon
	sim.store[Sim.Item.PLANKS] = 60
	sim.clear_routine(cleo)
	sim.add_stop(cleo, home)
	sim.add_stop(cleo, beacon)
	_check("plain stockpile stop takes nothing", sim.stop_plan(cleo, 0)[0] == "Unload everything")
	sim.set_take(cleo, 0, Sim.Item.PLANKS)
	_check("take stop described", sim.stop_plan(cleo, 0)[0] == "Unload, then take planks" and sim.stop_plan(cleo, 0)[1] == "")
	_advance(sim, 400)
	_check("planks hauled to the beacon", beacon.got[Sim.Item.PLANKS] == 40, "beacon planks %d" % beacon.got[Sim.Item.PLANKS])
	_advance(sim, 40)
	_check("hauler flagged once planks are met", cleo.status == Sim.Status.AIMLESS, cleo.note)
	_check("hauler carries nothing pointless", cleo.carried() == 0)
	_check("take stop now warns", sim.stop_plan(cleo, 0)[1] != "", sim.stop_plan(cleo, 0)[1])

	# rocks straight to the beacon, win
	sim.clear_routine(cleo)
	sim.add_stop(cleo, rocks[0])
	sim.add_stop(cleo, beacon)
	sim.clear_routine(bram)
	sim.add_stop(bram, rocks[1])
	sim.add_stop(bram, beacon)
	_check("not won yet", sim.won_at < 0.0 and not beacon.done)
	_advance(sim, 400)
	_check("stone delivered and beacon lit", beacon.done and beacon.got[Sim.Item.STONE] == 25 and sim.won_at > 0.0, "stone %d" % beacon.got[Sim.Item.STONE])
	_check("beacon stop reports nothing left", sim.stop_plan(cleo, 1)[1] != "")

	_check("a place cannot follow itself", not bram.routine.is_empty() and not sim.can_add_stop(bram, bram.routine[-1].place) and not sim.add_stop(bram, bram.routine[-1].place))
	_check("nobody went short along the way", sim.settlers.all(func(s: Sim.Settler) -> bool: return s.lacking.is_empty()),
		"food %d water %d" % [sim.store[Sim.Item.FOOD], sim.store[Sim.Item.WATER]])

	# hunger and thirst
	sim.clear_routine(ada)
	_advance(sim, 10)  # time for Ada to put down what is still in hand
	sim.store[Sim.Item.FOOD] = 0
	sim.store[Sim.Item.WATER] = 50
	_advance(sim, 30)
	_check("everyone hungry without food", sim.settlers.all(func(s: Sim.Settler) -> bool: return s.lacking == [Sim.Item.FOOD]), ada.describe())
	sim.store[Sim.Item.FOOD] = 50
	sim.store[Sim.Item.WATER] = 0
	_advance(sim, 30)
	_check("fed again, and thirsty without water", sim.settlers.all(func(s: Sim.Settler) -> bool: return s.lacking == [Sim.Item.WATER]), ada.describe())
	_check("status names the need", ada.describe().ends_with(", thirsty"), ada.describe())
	# Ada sets off on the long walk to the beacon, so each second measured is spent walking.
	sim.add_stop(ada, beacon)
	_advance(sim, 1)
	var from := ada.pos
	_advance(sim, 1)
	var needy_pace := ada.pos.distance_to(from)
	sim.store[Sim.Item.WATER] = 50
	_advance(sim, 2)
	_check("nobody thirsty once water returns", sim.settlers.all(func(s: Sim.Settler) -> bool: return s.lacking.is_empty()))
	from = ada.pos
	_advance(sim, 1)
	_check("a thirsty settler walks at half pace", needy_pace > 0.0 and absf(needy_pace / ada.pos.distance_to(from) - Sim.NEEDY_PACE) < 0.1,
		"%.2f against %.2f tiles a second" % [needy_pace, ada.pos.distance_to(from)])

	# a settler who reaches an idle mill empty-handed is not stuck there
	sim = Sim.new(7)
	var late := sim.settlers[0]
	sim.store[Sim.Item.WOOD] = 20
	var idle_mill := sim.build(Sim.Kind.SAWMILL, 9, 9)
	sim.add_stop(late, sim.stockpile)
	sim.add_stop(late, idle_mill)
	_advance(sim, 10)
	sim.set_take(late, 0, Sim.Item.WOOD)
	_advance(sim, 60)
	_check("late 'take wood' still feeds the mill", sim.store[Sim.Item.PLANKS] > 0, "planks %d" % sim.store[Sim.Item.PLANKS])

	# a food and water loop left alone fills the stockpile
	sim = _settled(7)
	var first := sim.settlers[0]
	var food := sim.store[Sim.Item.FOOD]
	var water := sim.store[Sim.Item.WATER]
	_advance(sim, 300)
	_check("one food and water loop more than covers one settler", sim.store[Sim.Item.FOOD] > food + 20 and sim.store[Sim.Item.WATER] > water + 20,
		"food %d to %d, water %d to %d over 5 min" % [food, sim.store[Sim.Item.FOOD], water, sim.store[Sim.Item.WATER]])

	# the next moves a player makes: the same settler also fetches wood, then feeds a sawmill
	sim = _settled(7)
	first = sim.settlers[0]
	var stand := _of_kind(sim, Sim.Kind.TREE, sim.stockpile)[0]
	sim.add_stop(first, stand)
	sim.add_stop(first, sim.stockpile)
	while not sim.can_afford(Sim.Kind.SAWMILL) and sim.time < 600.0:
		sim.step(Sim.STEP)
	_check("one settler can add wood to the loop", sim.can_afford(Sim.Kind.SAWMILL) and first.lacking.is_empty(), "sawmill at %s, day %d" % [Look.clock(sim.time), Sim.day_of(sim.time)])
	var first_mill := sim.build(Sim.Kind.SAWMILL, 8, 14)
	sim.remove_stop(first, 5)
	sim.add_stop(first, first_mill)
	sim.add_stop(first, sim.stockpile)
	while not sim.can_afford(Sim.Kind.HOUSE) and sim.time < 900.0:
		sim.step(Sim.STEP)
	_check("and then planks for a house, without going short", sim.can_afford(Sim.Kind.HOUSE) and first.lacking.is_empty() and sim.store[Sim.Item.FOOD] > 0 and sim.store[Sim.Item.WATER] > 0,
		"house at %s, day %d, food %d, water %d" % [Look.clock(sim.time), Sim.day_of(sim.time), sim.store[Sim.Item.FOOD], sim.store[Sim.Item.WATER]])

	# other seeds give playable maps
	for map_seed: int in [1, 42, 99999]:
		var other := Sim.new(map_seed)
		_check("seed %d map" % map_seed, _of_kind(other, Sim.Kind.TREE, other.stockpile).size() >= 12 and other.place_at(12, 11) == other.settlers[0].home and other.can_place(Sim.Kind.FIRE, 10, 13)
			and _of_kind(other, Sim.Kind.BERRY, other.stockpile)[0].centre().distance_to(other.stockpile.centre()) < 8.0
			and _of_kind(other, Sim.Kind.SPRING, other.stockpile)[0].centre().distance_to(other.stockpile.centre()) < 8.0)


func _check_nights() -> void:
	var sim := _settled(7)
	var fire := sim.buildings[-1]
	var ada := sim.settlers[0]
	var home := sim.stockpile
	var far_trees := _of_kind(sim, Sim.Kind.TREE, sim.beacon)[0]
	_check("the game opens in the morning", sim.phase() == Sim.Phase.DAY and Sim.day_of(sim.time) == 1)

	# no wood: embers, and everyone sleeps
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 5)
	_check("without wood the fire is only embers", sim.light_radius(fire) == Sim.EMBER_RADIUS)
	_check("Ada sleeps at home from the first night", ada.status == Sim.Status.ASLEEP and ada.pos.distance_to(ada.home.bed()) < 0.1 and sim.is_lit(ada.pos), ada.note)
	_check("Ada's last load was put away", ada.carried() == 0)
	var food := sim.store[Sim.Item.FOOD]
	_live(sim, 30)
	_check("sleeping settlers do not eat", sim.store[Sim.Item.FOOD] == food)
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 5)
	_check("Ada is back at work in the morning", ada.status != Sim.Status.ASLEEP and Sim.day_of(sim.time) == 2, ada.note)
	_check("the murks are gone in the morning", sim.murks.is_empty())

	# wood in store: a wide circle, and work inside it goes on
	sim.store[Sim.Item.WOOD] = 20
	_check("the food and water loop is inside a fed fire's light", sim.route_lit(ada))
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 5)
	_check("a fed fire lights a wide circle", sim.light_radius(fire) == Sim.LIGHT_RADIUS[Sim.Kind.FIRE])
	_check("Ada works on inside the light after dark", not ada.homebound and ada.rest > 0.0, "%s, rest %d%%" % [ada.note, roundi(ada.rest * 100.0)])
	_live(sim, 20)
	_check("but not all night: worn out, Ada goes to bed", ada.status == Sim.Status.ASLEEP and sim.frights == 0, "%s, rest %d%%" % [ada.note, roundi(ada.rest * 100.0)])
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 5)
	_check("and is up rested in the morning", not ada.homebound and ada.rest > 0.9, "%s, rest %d%%" % [ada.note, roundi(ada.rest * 100.0)])
	_check("a night costs a few wood", sim.store[Sim.Item.WOOD] in [15, 16], "%d burned" % (20 - sim.store[Sim.Item.WOOD]))

	# a dark route waits for morning; lanterns make it a night route
	_loop(sim, ada, [far_trees, home])
	_check("a far route is dark at night", not sim.route_lit(ada))
	_live_until(sim, Sim.Phase.NIGHT)
	_check("a fed settler gets home from afar before dark", sim.is_lit(ada.pos) and ada.homebound, ada.note)
	_live_until(sim, Sim.Phase.DAY)
	var from := home.centre()
	var to := far_trees.centre()
	var steps := ceili(from.distance_to(to) / 5.0)
	for k in range(1, steps + 1):
		var at := from.lerp(to, (k - 0.3) / steps)
		sim.store[Sim.Item.PLANKS] = 2
		if sim.build(Sim.Kind.LANTERN, floori(at.x), floori(at.y)) == null:
			sim.build(Sim.Kind.LANTERN, floori(at.x), floori(at.y) + 1)
	_check("lanterns light the whole way", sim.route_lit(ada), "%d lanterns" % steps)
	_check("a lantern is not a stop", not sim.can_stop(sim.buildings[-1]) and not sim.can_stop(fire))
	_live_until(sim, Sim.Phase.NIGHT)
	_check("a lantern-lit route is still busy at nightfall", not ada.homebound, ada.note)
	_live(sim, 38)
	_check("and gets its settler home to sleep", ada.status == Sim.Status.ASLEEP and sim.frights == 0, ada.note)

	# a month on a lit route: always asleep at some point of the night, never by day
	var skipped := 0
	var day_naps := 0
	for night in 30:
		sim.store[Sim.Item.WOOD] = 20
		_live_until(sim, Sim.Phase.DAY)
		_live(sim, 10)
		while sim.phase() != Sim.Phase.NIGHT:
			sim.step(Sim.STEP)
			if ada.status == Sim.Status.ASLEEP:
				day_naps += 1
		_live(sim, 38)
		if ada.status != Sim.Status.ASLEEP:
			skipped += 1
	_check("sleep stays at night for a month", skipped == 0 and day_naps == 0, "%d nights skipped, %.0f s slept by day" % [skipped, day_naps * Sim.STEP])

	# worn out in broad daylight: straight to bed, and up again once rested
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 10)
	ada.rest = 0.0
	_live(sim, 12)
	_check("a worn-out settler sleeps even by day", ada.homebound, ada.note)
	_live(sim, 26)
	_check("and gets up when rested, without waiting for morning", not ada.homebound and sim.phase() == Sim.Phase.DAY, ada.note)

	# everyone sleeps in their own house
	_live_until(sim, Sim.Phase.DAY)
	var bram := _housed(sim, 7, 10)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 2)
	_check("the next settler sleeps in the new house", bram.status == Sim.Status.ASLEEP and bram.pos.distance_to(bram.home.bed()) < 0.1 and bram.home != ada.home, bram.note)


func _check_murks() -> void:
	# many nights with settlers all over the map: murks lurk, but never act inside the light
	var sim := _settled(7)
	for at: Vector2i in [Vector2i(7, 10), Vector2i(16, 11), Vector2i(11, 17)]:
		_housed(sim, at.x, at.y)
	var trees := _of_kind(sim, Sim.Kind.TREE, sim.beacon)
	for i in range(1, sim.settlers.size()):
		_loop(sim, sim.settlers[i], [trees[i], sim.stockpile])
	var most := 0
	var deepest := 0.0  # how far a fully gathered murk ever got inside a light
	var caught_in_light := 0
	for i in int(Sim.CYCLE * 6 / Sim.STEP):
		var before := sim.frights
		sim.step(Sim.STEP)
		most = maxi(most, sim.murks.size())
		for m in sim.murks:
			if m.presence == 1.0:
				deepest = maxf(deepest, -sim._light_gap(m.pos, sim._nearest_light(m.pos)))
		if sim.frights > before:
			for s in sim.settlers:
				if s.spooked and sim.is_lit(s.pos) and s.status != Sim.Status.WALKING:
					caught_in_light += 1
	_check("murks come out at night", most >= 3, "up to %d" % most)
	_check("murks stay out of the light", deepest < 0.15, "%.2f tiles at most" % deepest)
	_check("nobody is caught in the light", caught_in_light == 0)
	_check("fed settlers all get home in time", sim.frights == 0, "%d frights in 6 nights" % sim.frights)

	# thirsty settlers working far out are slow enough to be caught
	var rocks := _of_kind(sim, Sim.Kind.ROCK, sim.beacon)
	for i in range(1, sim.settlers.size()):
		_loop(sim, sim.settlers[i], [rocks[i], sim.beacon])
	for night in 8:
		_live_until(sim, Sim.Phase.DAY)
		while sim.phase() == Sim.Phase.DAY:
			sim.store[Sim.Item.WATER] = 0
			sim.beacon.got.fill(0)
			sim.step(Sim.STEP)
		_live_until(sim, Sim.Phase.NIGHT)
		_live(sim, 1)
	_check("thirsty settlers can be caught", sim.frights > 0, "%d frights in 8 nights" % sim.frights)
	_live(sim, 25)
	_check("a caught settler still gets home", sim.settlers.all(func(s: Sim.Settler) -> bool: return s.status == Sim.Status.ASLEEP or not s.homebound))

	# the finished beacon ends the murks for good
	sim.beacon.done = true
	_live_until(sim, Sim.Phase.DAY)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 5)
	_check("the beacon keeps murks away and lights every route", sim.murks.is_empty() and sim.settlers.all(func(s: Sim.Settler) -> bool: return not s.homebound))


func _check_rooms() -> void:
	var sim := _settled(7)
	var spots: Array[Vector2i] = [Vector2i(7, 10), Vector2i(16, 11), Vector2i(11, 17)]
	for at in spots:
		_check("a house fits at %s" % at, _housed(sim, at.x, at.y).home != null)
	var first: Sim.Place = sim.settlers[0].home
	sim.store[Sim.Item.PLANKS] = 100
	sim.store[Sim.Item.WOOD] = 100
	_check("nothing can be built inside a house or on its doorstep", not sim.can_place(Sim.Kind.LANTERN, first.x + 1, first.y - 1) and not sim.can_place(Sim.Kind.LANTERN, first.x, first.y + 2))
	_check("a house needs its whole room and doorstep free", not sim.can_place(Sim.Kind.HOUSE, first.x + 2, first.y) and not sim.can_place(Sim.Kind.HOUSE, sim.stockpile.x, sim.stockpile.y - 3) and not sim.can_place(Sim.Kind.HOUSE, 0, 5))
	_check("a click inside a house finds it", sim.place_near(first.centre() + Vector2(-1.2, 1.1), 0.75) == first)

	# a few days with routines on every side of the houses: nobody walks through a wall
	_live(sim, 4)
	var trees := _of_kind(sim, Sim.Kind.TREE, sim.beacon)
	var bushes := _of_kind(sim, Sim.Kind.BERRY, sim.stockpile)
	_loop(sim, sim.settlers[1], [trees[-1], sim.stockpile])
	_loop(sim, sim.settlers[2], [trees[2], sim.stockpile])
	_loop(sim, sim.settlers[3], [bushes[-1], sim.stockpile])
	var through_walls := 0
	var slept := {}
	var got_up := {}
	var still := {}  # settler -> seconds spent walking without getting anywhere
	var longest := 0.0
	for i in int(Sim.CYCLE * 3 / Sim.STEP):
		var was := {}
		for s in sim.settlers:
			was[s] = s.pos
		sim.step(Sim.STEP)
		for s in sim.settlers:
			for b in sim.buildings:
				if b.kind != Sim.Kind.HOUSE or not b.box().has_point(s.pos):
					continue
				var in_doorway := absf(s.pos.x - b.x - 0.5) < 0.1
				var inner := b.box().grow(-0.4).has_point(s.pos)
				if b != s.home or not (inner or in_doorway):
					through_walls += 1
			if s.status == Sim.Status.ASLEEP:
				slept[s] = true
			elif slept.has(s) and not s.indoors:
				got_up[s] = true
			still[s] = still.get(s, 0.0) + Sim.STEP if s.status == Sim.Status.WALKING and s.pos == was[s] else 0.0
			longest = maxf(longest, still[s])
	_check("nobody walks through a wall", through_walls == 0, "%d steps" % through_walls)
	_check("everyone goes in to bed and comes out again", slept.size() == 4 and got_up.size() == 4)
	_check("nobody gets stuck on the way", longest < 0.2, "%.2f s at most" % longest)

	# straight across the room is 5 tiles; round two of its corners is a little under 8
	var a := first.centre() + Vector2(-3.0, 0.0)
	var b := first.centre() + Vector2(2.0, 0.0)
	var length := 0.0
	var here := a
	for turn in sim.way(a, b):
		length += here.distance_to(turn)
		here = turn
	_check("the way round a house is short", here == b and length > a.distance_to(b) and length < 8.0, "%.1f tiles instead of %.1f" % [length, a.distance_to(b)])


func _check_newcomers() -> void:
	# no fire, no strangers
	var sim := Sim.new(7)
	_live(sim, Sim.CYCLE * 2)
	_check("without a fire nobody comes", sim.settlers.size() == 1)

	# the first evening by a burning fire
	sim = _settled(7, true)
	_fed(sim)
	_live(sim, Sim.DAY_SECONDS - 1.0)
	_check("nobody comes before dusk", sim.settlers.size() == 1)
	_live(sim, 1.5)
	var bram := sim.settlers[-1]
	_check("a stranger sets out at dusk", sim.settlers.size() == 2 and bram.arriving and bram.home == null, bram.note)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 4)
	var fire := sim.buildings[-1]
	_check("and sleeps by the fire, in the light even of embers", bram.status == Sim.Status.ASLEEP and bram.pos.distance_to(bram.camp) < 0.1 and bram.camp.distance_to(fire.centre()) < Sim.EMBER_RADIUS, "%s, %.1f tiles from it" % [bram.note, bram.camp.distance_to(fire.centre())])
	_check("nothing can be built on a bedroll", not sim.can_place(Sim.Kind.LANTERN, floori(bram.camp.x), floori(bram.camp.y)))
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 5)
	_check("in the morning the newcomer waits for a routine", bram.status == Sim.Status.IDLE, bram.note)
	var trees := _of_kind(sim, Sim.Kind.TREE, sim.stockpile)
	_loop(sim, bram, [trees[0], sim.stockpile])
	_live(sim, 30)
	_check("and works without having a house", bram.status in [Sim.Status.WALKING, Sim.Status.WORKING] and not bram.homebound, bram.note)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 5)
	_check("nobody new comes while someone has no house", sim.settlers.size() == 2)

	# a house for the camper, and room for the next
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 5)
	var house := sim.build(Sim.Kind.HOUSE, 16, 11)
	_live(sim, 1)
	_check("a camper moves into the new house", bram.home == house)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 25)
	_check("and sleeps there", bram.status == Sim.Status.ASLEEP and bram.pos.distance_to(house.bed()) < 0.1, bram.note)
	var cleo := sim.settlers[-1]
	_check("which lets the next stranger come", sim.settlers.size() == 3 and cleo.home == null and cleo.status == Sim.Status.ASLEEP, cleo.note)

	# a house that stands ready
	_live_until(sim, Sim.Phase.DAY)
	_live(sim, 5)
	sim.build(Sim.Kind.HOUSE, 7, 10)
	_fed(sim)
	var ready := sim.build(Sim.Kind.HOUSE, 11, 17)
	_live_until(sim, Sim.Phase.NIGHT)
	_live(sim, 6)
	var dov := sim.settlers[-1]
	_check("a stranger goes straight to an empty house", sim.settlers.size() == 4 and dov.home == ready and dov.status == Sim.Status.ASLEEP, dov.note)

	# under the finished beacon strangers still come
	sim.beacon.done = true
	_fed(sim)
	_live_until(sim, Sim.Phase.DAY)
	_live_until(sim, Sim.Phase.NIGHT)
	_check("the finished beacon draws them too", sim.settlers.size() == 5)


# Many maps, two weeks each, and a house for every camper: all arrive unharmed.
func _check_strangers() -> void:
	var came := 0
	var caught := 0
	var latest := 0.0
	for map_seed in range(1, 6):
		var sim := _settled(map_seed, true)
		for day in 14:
			_fed(sim)
			_live_until(sim, Sim.Phase.DUSK)
			var before := sim.frights
			while sim.phase() != Sim.Phase.DAY:
				sim.step(Sim.STEP)
				if sim.settlers[-1].arriving:
					latest = maxf(latest, Sim.CYCLE - sim.phase_left() - Sim.DAY_SECONDS)
			caught += sim.frights - before
			_fed(sim)
			for x in range(2, 34, 4):
				if sim._empty_house() == null and sim.settlers[-1].home == null:
					for y in [2, 7, 19]:
						if sim.build(Sim.Kind.HOUSE, x, y) != null:
							break
			_live(sim, 1)
		came += sim.settlers.size() - 1
	_check("one stranger comes every evening", came == 5 * 14, "%d in 70 evenings" % came)
	_check("nobody is caught on the way in", caught == 0, "%d caught, the slowest took %.0f s" % [caught, latest])


func _check_knacks() -> void:
	var sim := _settled(7)
	var ada := sim.settlers[0]
	var seen := {ada.knack: true}
	for k in 5:
		sim.buildings[-1].glow = 1.0
		seen[sim._welcome().knack] = true
	_check("the first six settlers all have different knacks", seen.size() == Sim.KNACKS.size())

	# what five minutes of digging bring in, at the closest rock and at the farthest
	var near := {}
	var far := {}
	var full_hands := {}
	for knack: int in Sim.KNACKS:
		for brought: Dictionary in [near, far]:
			sim = _settled(7)
			_fed(sim)
			ada = sim.settlers[0]
			ada.knack = knack
			_loop(sim, ada, [_of_kind(sim, Sim.Kind.ROCK, sim.stockpile)[0 if brought == near else -1], sim.stockpile])
			while sim.time < 300.0:
				_advance(sim, 1.0)
				full_hands[knack] = maxi(full_hands.get(knack, 0), ada.carried())
			brought[knack] = sim.tally[Sim.Item.STONE]
	var plain := Sim.Knack.GREEN_THUMB
	_check("a stonecutter gets much more from a rock close by", near[Sim.Knack.STONECUTTER] > near[plain] * 1.4, _by_knack(near))
	_check("a strong back and quick feet bring more from afar", far[Sim.Knack.STRONG_BACK] > far[plain] * 1.15 and far[Sim.Knack.QUICK_FEET] > far[plain] * 1.08, _by_knack(far))
	_check("only a strong back carries four", full_hands.keys().all(func(k: int) -> bool: return full_hands[k] == (4 if k == Sim.Knack.STRONG_BACK else 3)))

	# a night owl on a dark route works past nightfall among the murks, and still sleeps
	sim = _settled(7)
	ada = sim.settlers[0]
	ada.knack = Sim.Knack.NIGHT_OWL
	_loop(sim, ada, [_of_kind(sim, Sim.Kind.TREE, sim.beacon)[0], sim.stockpile])
	var nights_worked := 0
	var slept := 0
	for night in 6:
		_fed(sim)
		_live_until(sim, Sim.Phase.NIGHT)
		_live(sim, 3)
		nights_worked += int(not ada.homebound and not sim.route_lit(ada))
		while sim.phase() != Sim.Phase.DAY:
			sim.step(Sim.STEP)
		_live(sim, 5)
		slept += int(ada.rest > 0.4)
		_live_until(sim, Sim.Phase.DAY)
	_check("a night owl works on in the dark", nights_worked >= 5 and sim.frights == 0, "%d of 6 nights, %d frights" % [nights_worked, sim.frights])
	_check("and still gets some sleep", slept == 6, "%d of 6 mornings" % slept)


func _by_knack(brought: Dictionary) -> String:
	return ", ".join(brought.keys().map(func(k: int) -> String: return "%s %d" % [Sim.KNACKS[k][0], brought[k]]))
