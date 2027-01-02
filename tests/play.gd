extends SceneTree
## Plays the game in its real window, with the same keys and mouse buttons a person uses, and takes screenshots on the way.
## It prints what happens; what is right is up to tests/test_world.gd. Run from the project folder, one part at a time:
##   godot --path . --fixed-fps 30 --disable-vsync --resolution 1280x720 -s tests/play.gd -- first
## or all of them at once, with the checks, by way of tests/run_all.gd. The screenshots end up in tests/out.

const PARTS: Array[String] = ["first", "second", "extras", "state", "evening", "rooms", "rec", "held", "floors", "away", "beacons", "finds", "night"]
const OUT := "res://tests/out/"
const STEPS := {KEY_W: Vector2.UP, KEY_S: Vector2.DOWN, KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT}

var _main: Node
var _world: World
var _part := OS.get_cmdline_user_args()[0]
var _down := {}  # the keys that are held down


func _initialize() -> void:
	seed(4)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_world = _main._world
	_world.told.connect(func(text: String) -> void: _note("NEWS " + text))
	_world.said.connect(func(who: Person, line: String) -> void: _note("%s: %s" % [who.name, line]))
	await _choose()
	await call("_play_" + _part)
	quit()


func _note(text: String) -> void:
	print("%s d%d  %s" % [Look.clock(_world.time), _world.day(), text])


# ---- hands on the keys and the mouse ----

func _key(code: Key, pressed: bool) -> void:
	if _down.get(code, false) == pressed:
		return
	_down[code] = pressed
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await process_frame
	await process_frame
	_key(code, false)
	await process_frame


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT) + name + ".png")
	_note("shot " + name)


func _steer(dir: Vector2) -> void:
	for code: Key in STEPS:
		_key(code, dir.dot(STEPS[code]) > 0.38)


func _walk(to: Vector2, reach := 0.35, limit := 60.0) -> bool:
	var way := _world.ways.route(_world.you.pos, to)
	var until := _world.time + limit
	while _world.time < until and _world.you.doing != World.Doing.ASLEEP:
		if _world.you.pos.distance_to(to) <= reach or way.is_empty():
			break
		if _world.you.pos.distance_to(way[0]) < 0.25:
			way.remove_at(0)
			continue
		_steer(_world.you.pos.direction_to(way[0]))
		await process_frame
	_steer(Vector2.ZERO)
	await process_frame
	return _world.you.pos.distance_to(to) <= maxf(reach, 1.4)


func _nearest(kind: int) -> Thing:
	var best: Thing = null
	for tile in _world.things:
		var t: Thing = _world.things[tile]
		if t.kind == kind and (not World.YIELD.has(kind) or t.stock > 0) and tile.x < 40:
			if best == null or t.centre().distance_to(_world.you.pos) < best.centre().distance_to(_world.you.pos):
				best = t
	return best


func _gather(kind: int, count: int, snap := "") -> void:
	var item: int = World.SOURCE[kind]
	for tries in 10:
		if _world.you.pack.count(item) >= count or _world.you.pack.room_for(item) < 0:
			return
		var t := _nearest(kind)
		await _walk(t.centre(), 1.0)
		if snap != "":
			await _shot(snap + "_prompt")
		_key(KEY_E, true)
		var until := _world.time + 10.0
		while _world.time < until and _world.you.pack.count(item) < count and (not World.YIELD.has(kind) or t.stock > 0):
			await process_frame
			if snap != "" and _world.you.work > 0.85:
				await _shot(snap)
				snap = ""
		_key(KEY_E, false)
		await process_frame


func _put_away() -> void:
	await _walk(_world.stores.centre(), 1.0)
	await _tap(KEY_E)
	_note("stores %s" % [_world.store])


func _wait(until: Callable, limit := 200.0) -> void:
	var end := _world.time + limit
	while _world.time < end and not until.call():
		await process_frame


func _make(item: int, snap := "", many := 1) -> void:
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	if snap != "":
		await _shot(snap)
	_note("bench open: %s" % _main._hud.bench.visible)
	for n in many:
		await _tap(_bench_key(item))
	_note("made, in hand: %s, bench open: %s" % [_held(), _main._hud.bench.visible])
	await _tap(KEY_ESCAPE)


# The key that makes something while the workbench is open.
func _bench_key(item: int) -> Key:
	return Workbench.KEYS.keys()[Items.cost.keys().find(item)]


func _held() -> String:
	return Items.name[_world.held()] if _world.held() >= 0 else "nothing"


func _face(dir: Vector2) -> void:
	_steer(dir)
	await process_frame
	_steer(Vector2.ZERO)
	await process_frame


func _take(item: int) -> void:
	for i in World.SLOTS:
		if _world.you.pack.slots[i].x == item:
			await _tap(KEY_1 + i)
			_note("pressed %d, in hand: %s" % [i + 1, _held()])
			return


func _hold_e(done: Callable, limit: float) -> void:
	_key(KEY_E, true)
	await _wait(done, limit)
	_key(KEY_E, false)
	await process_frame


func _mouse(at: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _mouse_event(e: InputEventMouse, at: Vector2) -> void:
	e.position = root.get_final_transform() * (_main._valley.get_canvas_transform() * (at * 48.0))
	e.global_position = e.position
	Input.parse_input_event(e)
	await process_frame
	await process_frame


func _settle() -> void:
	var cam: Camera2D = _main._valley._camera
	for i in 90:
		await process_frame
		if cam.get_screen_center_position().distance_to(cam.get_target_position()) < 0.5 and i > 3:
			return


func _point(at: Vector2) -> void:
	await _settle()
	await _mouse_event(InputEventMouseMotion.new(), at)


func _button(which: MouseButton, pressed: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = pressed
	e.button_mask = (1 << (which - 1)) if pressed else 0
	await _mouse_event(e, at)


func _click(at: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	await _point(at)
	await _button(which, true, at)
	await _button(which, false, at)


# Draws walls: press, move over there, and let go.
func _draw(from: Vector2i, to: Vector2i, snap := "") -> void:
	await _point(Vector2(from) + World.MIDDLE)
	await _button(MOUSE_BUTTON_LEFT, true, Vector2(from) + World.MIDDLE)
	for k in range(1, 7):
		await _mouse_event(InputEventMouseMotion.new(), Vector2(from).lerp(Vector2(to), k / 6.0) + World.MIDDLE)
	if snap != "":
		await _shot(snap)
	_note("says: %s" % [_world.building.prompts(_world)])
	await _button(MOUSE_BUTTON_LEFT, false, Vector2(to) + World.MIDDLE)


func _rate(what: String) -> void:
	var from := Time.get_ticks_usec()
	for i in 150:
		await process_frame
	_note("%s: %.1f ms a frame" % [what, (Time.get_ticks_usec() - from) / 150000.0])


func _middle(of: Control) -> Vector2:
	return of.get_global_rect().get_center()


func _hint(name: String) -> void:
	_note("HINT %s: %s" % [_main._hud._next_title.text, _main._hud._next_text.text])
	await _shot(name)


func _put(item: int, at: Vector2) -> void:
	await _make(item)
	await _walk(at, 0.3)
	await _click(at + Vector2(0.0, 1.5))


func _open_ground(size: Vector2i, around := 1) -> Vector2i:
	var best := Vector2i.ZERO
	for y in range(4, 34):
		for x in range(4, 34):
			if best != Vector2i.ZERO and _world.stores.centre().distance_to(Vector2(x, y)) >= _world.stores.centre().distance_to(best):
				continue
			var open := true
			for ty in range(y - around, y + size.y + around):
				for tx in range(x - around, x + size.x + around):
					open = open and _world.building.trouble(_world, World.Item.FIRE, Vector2i(tx, ty)) == ""
			if open:
				best = Vector2i(x, y)
	return best


# What a room is built with: walls drawn from inside it, and a door in its south wall.
func _build_room(inside: Rect2i, snap := "") -> void:
	await _walk(Rect2(inside).get_center(), 0.2)
	await _take(World.Item.WALL)
	await _draw(inside.position - Vector2i.ONE, inside.end, snap)
	_note("rooms %d, walls and doors %d, shut in %s" % [_world.rooms.all.size(), _world.rooms.pieces.size(), _world.shut_in])


# The first morning with two others: a village with no beds for them.
func _two_others() -> void:
	await _put(World.Item.FIRE, Vector2(18.5, 21.0))
	_world.fires[0].stock = 6
	_world.time = World.DAY_SECONDS
	await _wait(func() -> bool: return not _world.helpers.is_empty())
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 400.0)
	var friend: Person = _world.lost
	_world.lost = null
	friend.pos = Vector2(20.5, 24.5)
	_world.settle_in(friend)
	for k in 2:
		_world.helpers[k].met = true
		_world.helpers[k].chore = [World.Item.WOOD, World.Item.FOOD][k]


# ---- the plays ----

# Gets through the start screen: with the keys as the man, by a click as the woman, or with arrow and Enter.
func _choose() -> void:
	for i in 20:
		await process_frame
	var start: Start = _main._start
	_note("start screen: %s, panels hidden: %s" % [start.visible, not _main._hud.visible])
	if _part == "first":
		await _shot("00_start_woman")
		await _tap(KEY_D)
		await _shot("00_start_man")
		await _tap(KEY_E)
	elif _part == "second":
		await _mouse(_middle(start._cards[true]), MOUSE_BUTTON_LEFT)
	else:
		await _tap(KEY_RIGHT)
		await _tap(KEY_LEFT)
		await _tap(KEY_RIGHT)
		await _tap(KEY_ENTER)
	_note("you are a %s, time %.2f, start screen: %s, panels: %s, bench: %s" % ["woman" if _world.you.is_woman else "man", _world.time, start.visible, _main._hud.visible, _main._hud.bench.visible])
	_note("lost: %s" % _world.lost.name)


func _play_first() -> void:
	for i in 20:
		await process_frame
	await _shot("01_start")
	await _gather(World.Kind.TREE, 8, "02_chop")
	_note("8 wood")
	await _make(World.Item.FIRE, "03_bench")
	await _shot("04_bundle")
	await _walk(Vector2(16.5, 22.5), 0.3)
	await _point(Vector2(18.5, 22.5))
	await _shot("05_site")
	await _click(Vector2(18.5, 22.5))
	_note("fire built: %d, in hand: %s" % [_world.fires.size(), _held()])
	await _hold_e(func() -> bool: return _world.have(World.Item.WOOD) == 0, 5.0)
	await _gather(World.Kind.TREE, 6)
	await _walk(_world.fires[0].centre(), 1.0)
	await _hold_e(func() -> bool: return _world.fires[0].stock >= 6 or _world.have(World.Item.WOOD) == 0, 6.0)
	_note("fire has %d wood" % _world.fires[0].stock)
	await _gather(World.Kind.BUSH, 5, "06_berries")
	await _gather(World.Kind.POND, 5, "07_water")
	await _shot("08_full_pack")
	await _put_away()
	await _gather(World.Kind.ROCK, 4)
	await _gather(World.Kind.TREE, 4)
	await _make(World.Item.AXE)
	await _shot("09_axe_in_hand")
	await _put_away()
	await _gather(World.Kind.TREE, 3, "10_chop_with_axe")
	_note("all chores done")
	await _walk(Vector2(16.2, 23.8), 0.3)
	_world.time = World.DAY_SECONDS - 3.0
	await _wait(func() -> bool: return not _world.helpers.is_empty())
	await _wait(func() -> bool: return _world.helpers[0].met, 30.0)
	await _shot("11_stranger")
	await _wait(func() -> bool: return _world.phase() == World.Phase.NIGHT)
	await _wait(func() -> bool: return _world.murks.all.size() > 4, 15.0)
	for i in 100:
		await process_frame
	await _shot("12_night_fire")
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 300.0)
	for i in 30:
		await process_frame
	await _shot("13_morning")


func _play_second() -> void:
	for i in 20:
		await process_frame
	_world.store = PackedInt32Array([7, 7, 20, 10])
	await _make(World.Item.FIRE)
	await _walk(Vector2(16.5, 22.5), 0.3)
	await _click(Vector2(17.5, 22.5))
	_world.fires[0].stock = 6
	_world.time = World.DAY_SECONDS
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 300.0)
	var bram: Person = _world.helpers[0]
	_note("knack of %s: %s" % [bram.name, Items.name[bram.knack]])
	await _walk(bram.pos, 1.0)
	await _tap(KEY_E)
	await _shot("14_talk")
	await _make(World.Item.AXE)
	await _make(World.Item.BUCKET)
	await _take(World.Item.AXE)
	await _walk(bram.pos, 1.0)
	await _shot("15_give")
	await _tap(KEY_E)
	await _shot("16_given")
	_note("%s's chore: %d, in hand: %s" % [bram.name, bram.chore, _held()])
	await _wait(func() -> bool: return bram.doing == World.Doing.WORKING, 30.0)
	await _walk(bram.pos + Vector2(-1.6, 1.4), 0.5)
	await _take(World.Item.BUCKET)
	await _walk(bram.pos, 1.0)
	await _shot("17_swap")
	await _make(World.Item.LANTERN)
	await _walk(Vector2(41.5, 20.5))
	await _walk(_world.ways.route(_world.you.pos, _world.hideout)[3], 0.5)
	await _walk(_world.hideout, 1.0)
	await _shot("18_found")
	await _tap(KEY_E)
	await _walk(Vector2(50, 20.5), 0.5, 6.0)
	await _take(World.Item.BUCKET)
	await _shot("19_following")
	await _walk(Vector2(19.5, 22.5), 0.5)
	await _shot("20_home")
	_note("helpers %d, oil %.2f, falls %d" % [_world.helpers.size(), _world.oil, _world.falls])


func _play_extras() -> void:
	for i in 20:
		await process_frame
	var hud: Hud = _main._hud
	await _mouse(Vector2(700, 300), MOUSE_BUTTON_WHEEL_DOWN)
	_note("wheel over the meadow: slot %d" % (_world.hand + 1))
	await _mouse(_middle(hud._slots[4]), MOUSE_BUTTON_WHEEL_UP)
	await _mouse(_middle(hud._slots[4]), MOUSE_BUTTON_WHEEL_UP)
	_note("wheel twice back over the bar: slot %d" % (_world.hand + 1))
	await _mouse(_middle(hud._slots[4]), MOUSE_BUTTON_LEFT)
	_note("click on slot 5: slot %d" % (_world.hand + 1))
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	var before := _world.time
	for i in 30:
		await process_frame
	_note("time stands still at the bench: %s" % (_world.time == before))
	var rows := hud.bench.find_children("*", "", true, false).filter(func(c: Node) -> bool: return c is Workbench.Recipe)
	_note("recipes %d, panel %s" % [rows.size(), hud.bench.get_global_rect()])
	await _mouse(_middle(rows[1]), MOUSE_BUTTON_LEFT)
	await _shot("30_cannot_afford")
	await _tap(KEY_E)
	_note("E closes it: %s" % not hud.bench.visible)
	await _tap(KEY_E)
	await _tap(KEY_D)
	_note("walking off closes it: %s" % not hud.bench.visible)
	await _rate("meadow")
	_world.store[World.Item.WOOD] = 40
	_world.store[World.Item.STONE] = 30
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	await _shot("31_can_afford")
	await _mouse(_middle(rows[1]), MOUSE_BUTTON_LEFT)
	_note("clicked the walls, in hand: %s, bench open %s" % [_held(), hud.bench.visible])
	await _mouse(Vector2(640, 40), MOUSE_BUTTON_LEFT)
	_note("a click beside it closes it: %s, and builds nothing: %s" % [not hud.bench.visible, _world.rooms.pieces.size() == 14])
	for item: int in [World.Item.AXE, World.Item.BASKET, World.Item.BUCKET, World.Item.PICK, World.Item.LANTERN]:
		await _make(item)
	await _shot("35_all_tools")
	await _walk(Vector2(40.5, 20.5), 0.5)
	await _walk(_world.hideout, 9.0)
	await _rate("woods")
	_world.oil = 0.02
	_world.you.pack.add(World.Item.WOOD)
	await _wait(func() -> bool: return _world.falls > 0, 25.0)
	for i in 10:
		await process_frame
	await _shot("36_caught")
	_note("kept: %s" % [_world.you.pack.slots])
	await _tap(KEY_ESCAPE)
	_note("paused %s" % _main._paused)


# What you see over the heads of people who lack something, and what they say about it.
func _play_state() -> void:
	_world.store = PackedInt32Array([9, 9, 30, 20])
	await _make(World.Item.FIRE)
	await _walk(Vector2(16.5, 22.5), 0.3)
	await _click(Vector2(17.5, 22.5))
	_world.fires[0].stock = 6
	_world.time = World.DAY_SECONDS
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 300.0)
	var p: Person = _world.helpers[0]
	await _walk(p.pos, 1.0)
	await _wait(func() -> bool: return false, 6.0)
	p.rest = 0.1
	await _shot("40_tired_no_chore")
	p.chore = World.Item.WOOD
	await _wait(func() -> bool: return p.pack.gathered() >= 2, 40.0)
	await _walk(p.pos, 1.5)
	await _shot("41_tired_at_work")
	await _walk(p.pos, 0.9)
	await _tap(KEY_E)
	await _shot("42_tired_says")
	_world.store[World.Item.FOOD] = 0
	_world.store[World.Item.WATER] = 0
	p.rest = 1.0
	p.needs[1] = 0.1
	await _wait(func() -> bool: return false, 6.0)
	await _walk(p.pos, 1.5)
	await _shot("43_thirsty")
	p.needs[0] = 0.02
	await _walk(p.pos, 0.9)
	await _tap(KEY_E)
	await _shot("44_hungry_says")
	_world.time = World.DAY_SECONDS + World.DUSK_SECONDS + 1.0
	await _shot("45_night")
	_note("%s lacks %d" % [p.name, p.lack(World.HELPERS_LOW)])


# The whole road to a good evening: a follower, a tool, a wish, three pastimes, an evening together, the morning after.
func _play_evening() -> void:
	_world.store = PackedInt32Array([20, 20, 60, 20])
	await _put(World.Item.FIRE, Vector2(18.5, 22.5))
	_world.fires[0].stock = 6
	_world.time = World.DAY_SECONDS
	await _wait(func() -> bool: return not _world.helpers.is_empty())
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 400.0)
	var p: Person = _world.helpers[0]
	await _walk(p.pos, 1.0)
	await _make(World.Item.AXE)
	await _walk(p.pos, 0.9)
	await _tap(KEY_E)
	await _wait(func() -> bool: return false, 5.0)
	await _hint("50_hint_talk")
	await _walk(p.pos, 0.9)
	await _tap(KEY_E)
	await _shot("51_wish")
	_note("%s loves %s" % [p.name, Items.name[p.loves]])
	await _wait(func() -> bool: return false, 1.0)
	await _hint("52_hint_make")
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	await _shot("53_bench")
	await _tap(_bench_key(World.Item.FLOWERS))
	_note("key ], in hand: %s" % _held())
	await _walk(Vector2(21.5, 21.5), 0.3)
	await _point(Vector2(21.5, 23.0))
	await _shot("54_site")
	await _click(Vector2(21.5, 23.0))
	await _put(World.Item.GAMES, Vector2(21.5, 25.0))
	await _put(World.Item.DRUM, Vector2(17.0, 25.0))
	_note("pastimes %d" % _world.evenings.spots.size())
	await _walk(_world.evenings.spots[0].centre(), 1.0)
	await _point(_world.evenings.spots[0].centre())
	await _shot("55_pick_up")
	_world.fires[0].stock = 6
	_world.helpers.append(_world.lost)
	_world.lost.pos = Vector2(20.5, 27.5)
	_world.lost.camp = Vector2(15.5, 23.5)
	_world.lost.chore = World.Item.FOOD
	_world.lost.met = true
	_world.lost = null
	_world.time += World.DAY_SECONDS - 4.0 - fposmod(_world.time, World.CYCLE)
	await _wait(func() -> bool: return p.doing == World.Doing.PLAYING and _world.helpers[1].doing == World.Doing.PLAYING, 40.0)
	await _hint("56_evening")
	await _walk(p.spot.centre(), 1.0)
	await _point(p.spot.centre())
	await _shot("57_sit_down")
	await _click(p.spot.centre())
	_note("you are doing %d beside %s" % [_world.you.doing, p.name])
	await _wait(func() -> bool: return p.settled, 20.0)
	await _shot("58_story")
	await _wait(func() -> bool: return _world.phase_left() < 6.0, 60.0)
	await _hint("59_late_evening")
	await _walk(_world.bedside(_world.you), 0.2)
	await _tap(KEY_E)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 400.0)
	await _shot("60_morning")
	_note("lantern lasts %.0f s, %s has %d slots, falls %d" % [_world.lantern_lasts(), p.name, p.pack.slots.size(), _world.falls])


# Two people and a room for both of them, drawn with the mouse.
func _play_rooms() -> void:
	_world.store = PackedInt32Array([20, 20, 60, 30])
	await _two_others()
	for p in _world.helpers:
		p.sleeps_out = false
	await _hint("71_morning")
	await _make(World.Item.WALL, "", 3)
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	await _shot("72_bench")
	await _tap(KEY_ESCAPE)
	var inside := Rect2i(_open_ground(Vector2i(6, 5)) + Vector2i.ONE, Vector2i(4, 3))
	_note("inside %s" % inside)
	await _walk(Rect2(inside).get_center(), 0.2)
	await _point(Vector2(inside.position) - World.MIDDLE)
	await _hint("73_first_corner")
	await _build_room(inside, "74_drawing")
	await _hint("75_closed")
	# The door is not made yet, so a wall has to come out first.
	await _point(Vector2(inside.position) + Vector2(1.5, 3.5))
	await _shot("76_take_back")
	await _click(Vector2(inside.position) + Vector2(1.5, 3.5), MOUSE_BUTTON_RIGHT)
	_note("shut in %s, in hand %s" % [_world.shut_in, _held()])
	await _make(World.Item.DOOR)
	await _walk(Vector2(inside.position) + Vector2(1.5, 5.0), 0.3)
	await _point(Vector2(inside.position) + Vector2(2.4, 4.0))
	await _hint("77_door_snaps")
	await _take(World.Item.WALL)
	await _click(Vector2(inside.position) + Vector2(1.5, 3.5))
	await _take(World.Item.DOOR)
	await _click(Vector2(inside.position) + Vector2(1.5, 3.5))
	_note("rooms with a door %d" % _world.rooms.count_with_door())
	await _hint("78_room")
	await _make(World.Item.BED, "", 2)
	await _walk(Vector2(inside.position) + Vector2(1.5, 2.3), 0.2)
	for k in [0, 3]:
		await _point(Vector2(inside.position) + Vector2(k + 0.5, 1.0))
		await _shot("79_bed_%d" % k)
		await _click(Vector2(inside.position) + Vector2(k + 0.5, 1.0))
	_note("beds %d, in theirs: %s" % [_world.rooms.beds.size(), _world.helpers.map(func(p: Person) -> bool: return p.bed != null)])
	await _hint("80_moved_in")
	await _click(Vector2(inside.position) + Vector2(3.5, 1.0), MOUSE_BUTTON_RIGHT)
	_note("bed taken back, in hand %s, in theirs: %s" % [_held(), _world.helpers.map(func(p: Person) -> bool: return p.bed != null)])
	await _click(Vector2(inside.position) + Vector2(2.5, 1.0))
	_note("and set down elsewhere, in theirs: %s" % [_world.helpers.map(func(p: Person) -> bool: return p.bed != null)])
	_world.time += World.DAY_SECONDS + 52.0 - fposmod(_world.time, World.CYCLE)
	await _walk(Vector2(inside.position) + Vector2(3.5, 2.5), 0.2)
	await _wait(func() -> bool: return _world.helpers.all(func(p: Person) -> bool: return p.doing == World.Doing.ASLEEP), 60.0)
	await _wait(func() -> bool: return false, 3.0)
	await _hint("82_night")
	_note("asleep in bed: %s, falls %d" % [_world.helpers.map(func(p: Person) -> bool: return p.pos == p.bed.centre()), _world.falls])


# A rec room, drawn with the mouse, and an evening in it with two others.
func _play_rec() -> void:
	_world.store = PackedInt32Array([20, 20, 90, 40])
	await _two_others()
	for k in 2:
		_world.helpers[k].has_told = true
		_world.helpers[k].settled = true
		_world.helpers[k].sleeps_out = true
		_world.helpers[k].loves = [World.Item.DRUM, World.Item.GAMES][k]
	_world.you.pack.add(World.Item.LANTERN)
	var inside := Rect2i(_open_ground(Vector2i(5, 6)) + Vector2i.ONE, Vector2i(3, 4))
	await _make(World.Item.WALL)
	await _build_room(inside, "90_too_few")
	await _walk(Vector2(inside.end) + Vector2(1.5, 1.5), 0.3)
	await _make(World.Item.WALL, "", 2)
	await _make(World.Item.DOOR)
	await _build_room(inside, "91_the_rest")
	await _take(World.Item.DOOR)
	await _click(Vector2(inside.position) + Vector2(1.5, 4.5))
	_note("rooms with a door %d, pack %s" % [_world.rooms.count_with_door(), _world.you.pack.slots])
	await _make(World.Item.GAMES)
	await _make(World.Item.DRUM)
	await _walk(Vector2(inside.position) + Vector2(0.5, 3.5), 0.2)
	await _take(World.Item.GAMES)
	await _point(Vector2(inside.position) + Vector2(1.5, 0.5))
	await _shot("92_table_site")
	await _click(Vector2(inside.position) + Vector2(1.5, 0.5))
	await _take(World.Item.DRUM)
	await _point(Vector2(inside.position) + Vector2(1.5, 3.5))
	await _shot("93_drum_slips_in")
	await _click(Vector2(inside.position) + Vector2(1.5, 3.5))
	_note("pastimes %d, rec rooms %d" % [_world.evenings.spots.size(), _world.rooms.rec_rooms().size()])
	_world.fires[0].stock = 6
	_world.time += World.DAY_SECONDS - 4.0 - fposmod(_world.time, World.CYCLE)
	await _walk(Vector2(inside.position) + Vector2(1.5, 6.0), 0.3)
	await _wait(func() -> bool: return _world.helpers.all(func(p: Person) -> bool: return p.doing == World.Doing.PLAYING), 60.0)
	await _hint("95_both_in")
	await _walk(Vector2(inside.position) + Vector2(1.5, 3.6), 0.2)
	await _click(_world.evenings.spots[1].centre())
	_note("you are doing %d" % _world.you.doing)
	await _wait(func() -> bool: return _world.phase_left() < 6.0, 60.0)
	await _hint("97_late")
	_note("joy: you %.2f, them %s, lantern lasts %.0f s, falls %d" % [_world.you.joy, _world.helpers.map(func(p: Person) -> float: return p.joy), _world.lantern_lasts(), _world.falls])


# Buttons that stay down: chopping, clearing a row of walls, and thinking better of a drawing.
func _play_held() -> void:
	await _rate("meadow, nothing in hand")
	var tree := _nearest(World.Kind.TREE)
	await _walk(tree.centre(), 1.0)
	var at := tree.centre() - Vector2(0.0, 0.8)
	await _point(at)
	await _shot("98_click_tree")
	await _button(MOUSE_BUTTON_LEFT, true, at)
	await _wait(func() -> bool: return _world.you.pack.count(World.Item.WOOD) >= 2, 10.0)
	_note("holding the button on a tree: %d wood" % _world.you.pack.count(World.Item.WOOD))
	await _button(MOUSE_BUTTON_LEFT, false, at)
	var wood := _world.you.pack.count(World.Item.WOOD)
	await _wait(func() -> bool: return false, 2.0)
	_note("after letting go: %d more" % (_world.you.pack.count(World.Item.WOOD) - wood))
	_world.store = PackedInt32Array([9, 9, 30, 20])
	await _make(World.Item.WALL, "", 2)
	var plot := _open_ground(Vector2i(8, 3))
	await _walk(Vector2(plot) + Vector2(4.0, 2.5), 0.3)
	await _draw(plot, plot + Vector2i(7, 0))
	_note("a row: %d pieces, %d in the pack" % [_world.rooms.pieces.size() - 14, _world.you.pack.count(World.Item.WALL)])
	await _point(Vector2(plot) + World.MIDDLE)
	await _button(MOUSE_BUTTON_RIGHT, true, Vector2(plot) + World.MIDDLE)
	for k in range(1, 8):
		await _mouse_event(InputEventMouseMotion.new(), Vector2(plot) + Vector2(k + 0.5, 0.5))
	await _button(MOUSE_BUTTON_RIGHT, false, Vector2(plot) + Vector2(7.5, 0.5))
	_note("right button dragged along it: %d pieces left, %d in the pack" % [_world.rooms.pieces.size() - 14, _world.you.pack.count(World.Item.WALL)])
	for way in ["Esc", "right button"]:
		await _point(Vector2(plot) + World.MIDDLE)
		await _button(MOUSE_BUTTON_LEFT, true, Vector2(plot) + World.MIDDLE)
		await _mouse_event(InputEventMouseMotion.new(), Vector2(plot) + Vector2(3.5, 2.5))
		if way == "Esc":
			await _tap(KEY_ESCAPE)
		else:
			await _button(MOUSE_BUTTON_RIGHT, true, Vector2(plot) + Vector2(3.5, 2.5))
			await _button(MOUSE_BUTTON_RIGHT, false, Vector2(plot) + Vector2(3.5, 2.5))
		await _button(MOUSE_BUTTON_LEFT, false, Vector2(plot) + Vector2(3.5, 2.5))
		_note("drawing cancelled with %s: %d pieces, paused %s" % [way, _world.rooms.pieces.size() - 14, _main._paused])
	await _walk(Vector2(40.5, 20.5), 0.5)
	await _rate("edge of the woods, walls in hand")


# A path to the pond and a floor in your house, and taking some of it up again.
func _play_floors() -> void:
	_world.store = PackedInt32Array([20, 20, 60, 40])
	await _two_others()
	_world.helpers[0].chore = World.Item.WATER
	await _make(World.Item.PLANKS, "", 1)
	await _make(World.Item.PAVING, "", 3)
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _face(Vector2.UP)
	await _tap(KEY_E)
	await _shot("100_bench")
	await _tap(KEY_ESCAPE)
	await _walk(Vector2(13.5, 21.5), 0.2)
	await _point(Vector2(13.5, 19.5))
	await _hint("101_site")
	await _draw(Vector2i(13, 19), Vector2i(13, 24), "102_drawing_path")
	await _draw(Vector2i(14, 20), Vector2i(17, 20))
	_note("laid %d" % _world.floors.size())
	await _walk(Vector2(14.5, 17.0), 0.3)
	await _take(World.Item.PLANKS)
	await _draw(Vector2i(11, 15), Vector2i(15, 18), "103_drawing_floor")
	_note("laid %d, %s" % [_world.floors.size(), _world.you.pack.slots])
	await _walk(Vector2(13.5, 21.5), 0.3)
	await _point(Vector2(21.0, 17.0))
	await _shot("104_done")
	await _take(World.Item.PAVING)
	await _point(Vector2(17.5, 20.5))
	await _shot("105_take_up")
	await _button(MOUSE_BUTTON_RIGHT, true, Vector2(17.5, 20.5))
	for x in [16.5, 15.5, 14.5]:
		await _mouse_event(InputEventMouseMotion.new(), Vector2(x, 20.5))
	await _button(MOUSE_BUTTON_RIGHT, false, Vector2(14.5, 20.5))
	_note("taken up, %d left, %s" % [_world.floors.size(), _world.you.pack.slots])
	for x in range(20, 40):
		for y in range(14, 29):
			if _world.building.trouble(_world, World.Item.PAVING, Vector2i(x, y)) == "":
				_world.lay(World.Item.PAVING if x < 30 else World.Item.PLANKS, Vector2i(x, y))
	_world.rebuilt.emit()
	await _walk(Vector2(29.5, 21.5), 0.5)
	await _settle()
	await _shot("106_plaza")
	await _rate("on %d tiles of floor" % _world.floors.size())
	for tile: Vector2i in _world.floors.keys():
		_world.take_up(tile)
	_world.rebuilt.emit()
	await _rate("the same place without")


# Putting things away in the stores, taking them out again, and clicking with something in your hand.
func _play_away() -> void:
	_world.store = PackedInt32Array([20, 20, 60, 40])
	await _two_others()
	_world.helpers[0].chore = World.Item.WATER
	await _make(World.Item.PAVING, "", 2)
	await _walk(Vector2(18.5, 22.0), 0.3)
	await _draw(Vector2i(18, 20), Vector2i(18, 26), "110_path_down")
	await _draw(Vector2i(17, 26), Vector2i(14, 26), "111_path_along")
	for item: int in [World.Item.AXE, World.Item.PICK, World.Item.LANTERN, World.Item.GAMES]:
		await _make(item)
	await _make(World.Item.WALL, "", 2)
	_note("pack %s" % [_world.you.pack.slots])
	await _walk(_world.stores.centre() + Vector2(-1.0, 0.0), 0.2)
	await _point(_world.stores.centre())
	await _shot("112_put_walls_away")
	for item: int in [World.Item.WALL, World.Item.WALL, World.Item.PICK]:
		await _take(item)
		await _click(_world.stores.centre())
	_note("pack %s, put away %s" % [_world.you.pack.slots, _world.kept])
	await _take(World.Item.GAMES)
	await _walk(_world.bench.centre() + Vector2(0.4, 1.0), 0.2)
	await _point(_world.bench.centre())
	await _shot("113_bench_with_table")
	await _click(_world.bench.centre())
	await _shot("114_take_out")
	_note("bench open: %s, in hand: %s" % [_main._hud.bench.visible, _held()])
	await _tap(_bench_key(World.Item.PICK))
	await _tap(_bench_key(World.Item.WALL))
	_note("taken out: %s, still put away %s" % [_world.you.pack.slots, _world.kept])
	await _tap(KEY_ESCAPE)
	var p := _world.helpers[0]
	await _wait(func() -> bool: return p.doing == World.Doing.WALKING and _world.floors.has(Vector2i(p.pos.floor())), 60.0)
	await _walk(Vector2(20.5, 23.5), 0.3)
	await _wait(func() -> bool: return p.doing == World.Doing.WALKING and _world.floors.has(Vector2i(p.pos.floor())), 60.0)
	await _shot("115_on_the_path")


# The old beacons in the woods: finding one, lighting it, and everyone that their light brings.
func _play_beacons() -> void:
	_world.store = PackedInt32Array([40, 40, 60, 20])
	await _two_others()
	_world.add(World.Kind.DRUM, Vector2i(21, 24))
	_world.add(World.Kind.GAMES, Vector2i(15, 23))
	await _make(World.Item.LANTERN)
	await _make(World.Item.LOGS, "120_bench")
	var beacon := _world.beacons[0]
	await _walk(beacon.centre() + Vector2(1.6, 2.2), 0.3)
	await _take(World.Item.LANTERN)
	await _hint("121_cold_beacon")
	await _walk(beacon.centre() + Vector2(0.6, 1.0), 0.2)
	await _point(beacon.centre() + Vector2(0.0, -0.8))
	await _shot("122_light_it")
	await _click(beacon.centre() + Vector2(0.0, -0.8))
	await _wait(func() -> bool: return beacon.glow > 0.3)
	await _shot("123_catches")
	await _wait(func() -> bool: return beacon.glow == 1.0)
	await _hint("124_burns")
	_note("lit %d, log bundles left %d" % [_world.lit_beacons(), _world.you.pack.count(World.Item.LOGS)])
	await _walk(_world.beacons[1].centre() + Vector2(1.6, 2.2), 0.3)
	await _hint("125_next_one")
	_note("oil at the second beacon %.2f, falls %d" % [_world.oil, _world.falls])
	_world.oil = 1.0
	await _rate("by the second beacon")
	_world.you.pos = Vector2(18.5, 24.0)
	for k in 3:
		_world.beacons[k].is_lit = true
		_world.fires[0].stock = 6
		_world.time = World.DAY_SECONDS + World.CYCLE * (_world.day() if _world.phase() == World.Phase.NIGHT or k > 0 else _world.day() - 1)
		await _wait(func() -> bool: return _world.helpers.size() == 3 + k, 30.0)
		_world.helpers[-1].chore = [World.Item.WATER, World.Item.STONE, World.Item.FOOD][k]
		_note("came: %s, knack %s" % [_world.helpers[-1].name, Items.name[_world.helpers[-1].knack]])
	await _wait(func() -> bool: return _world.phase_left() < 25.0, 60.0)
	await _hint("126_five_at_home")
	_note("people %d, needs %s" % [_world.helpers.size(), _world.you.needs])


# What people left in the woods, and glowcaps: finding them, and what they do for your home.
func _play_finds() -> void:
	_world.store = PackedInt32Array([40, 40, 90, 40])
	await _two_others()
	await _make(World.Item.LANTERN)
	await _make(World.Item.AXE)
	var trunk := _world.trunks[0]
	var glow := _world.glowcaps.filter(func(glowcap: Thing) -> bool: return glowcap.centre().distance_to(trunk.centre()) < 3.0)
	await _walk(trunk.centre() + (_world.ways.route(_world.you.pos, trunk.centre())[-2] - trunk.centre()).limit_length(3.0), 0.3)
	await _hint("130_trunk")
	await _walk(trunk.centre(), 1.2)
	await _point(trunk.centre())
	await _shot("131_open_it")
	await _click(trunk.centre())
	await _hint("132_found")
	for glowcap: Thing in glow:
		await _walk(glowcap.centre(), 0.8)
		await _click(glowcap.centre())
	_note("glowcaps %d, oil %.2f, falls %d" % [_world.you.pack.count(World.Item.GLOWCAP), _world.oil, _world.falls])
	await _walk(Vector2(20.5, 22.5), 0.4)
	var inside := Rect2i(_open_ground(Vector2i(7, 8), 0) + Vector2i.ONE, Vector2i(5, 5))
	await _walk(Rect2(inside).get_center(), 0.2)
	await _make(World.Item.WALL, "", 3)
	await _make(World.Item.DOOR)
	await _build_room(inside)
	await _take(World.Item.DOOR)
	await _click(Vector2(inside.position) + Vector2(1.5, 5.5))
	await _walk(Vector2(inside.position) + Vector2(1.5, 3.5), 0.2)
	_world.add(World.Kind.GAMES, inside.position + Vector2i(2, 0))
	_world.add(World.Kind.DRUM, inside.position + Vector2i(2, 2))
	_world._after_building()
	await _take(trunk.holds)
	await _point(Vector2(inside.position) + Vector2(0.5, 0.5))
	await _shot("133_keepsake_site")
	await _click(Vector2(inside.position) + Vector2(0.5, 0.5))
	_note("keepsakes in use %d" % _world.rooms.keepsakes_in_use())
	await _take(World.Item.GLOWCAP)
	await _point(Vector2(inside.position) + Vector2(4.5, 4.5))
	await _shot("134_glowcap_site")
	var others := Items.keepsakes.filter(func(item: int) -> bool: return item != trunk.holds)
	var spots: Array[Vector2i] = [Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 4), Vector2i(0, 2), Vector2i(0, 3)]
	for k in others.size():
		_world.add(Items.becomes[others[k]], inside.position + spots[k])
	_world._after_building()
	for k in 5:
		if not _world.things.has(Vector2i(inside.position.x - 1 + k * 3, inside.end.y + 2)):
			_world.add(World.Kind.GLOWCAP, Vector2i(inside.position.x - 1 + k * 3, inside.end.y + 2))
	_world.fires[0].stock = 6
	_world.time += World.DAY_SECONDS - 2.0 - fposmod(_world.time, World.CYCLE)
	await _walk(Vector2(inside.position) + Vector2(1.5, 3.6), 0.2)
	await _wait(func() -> bool: return _world.phase() == World.Phase.DUSK)
	await _click(_world.evenings.spots[1].centre())
	await _wait(func() -> bool: return _world.phase_left() < 4.0, 60.0)
	await _hint("135_all_six")
	_note("lantern lasts %.0f s, joy %.2f" % [_world.lantern_lasts(), _world.you.joy])
	await _wait(func() -> bool: return _world.phase() == World.Phase.NIGHT and _world.phase_left() < World.NIGHT_SECONDS - 4.0, 60.0)
	await _shot("136_glowcaps_at_night")


# A night in which the fire goes out: the dark gets to those who sleep outside, and they hide in your house.
func _play_night() -> void:
	_world.store = PackedInt32Array([40, 40, 10, 10])
	await _two_others()
	for p in _world.helpers:
		p.sleeps_out = true
		p.chore = World.Item.STONE
	_world.fires[0].stock = 0
	_world.fires[0].burn = 0.0
	_world.time += World.DAY_SECONDS + World.DUSK_SECONDS - 6.0 - fposmod(_world.time, World.CYCLE)
	await _walk(Vector2(15.5, 19.5), 0.3)
	await _hint("140_embers")
	await _walk(_world.bedside(_world.you), 0.2)
	await _wait(func() -> bool: return _world.helpers.all(func(p: Person) -> bool: return p.doing == World.Doing.ASLEEP), 20.0)
	await _shot("141_asleep_in_the_dark")
	await _wait(func() -> bool: return _world.helpers[0].is_scared or _world.helpers[1].is_scared, 40.0)
	await _shot("142_scared")
	await _wait(func() -> bool: return _world.helpers.all(func(p: Person) -> bool: return p.is_scared and p.doing == World.Doing.SITTING), 40.0)
	await _hint("143_they_hide")
	_note("scared %s, at %s" % [_world.helpers.map(func(p: Person) -> bool: return p.is_scared), _world.helpers.map(func(p: Person) -> Vector2: return p.pos)])
	await _tap(KEY_E)
	_note("you are doing %d" % _world.you.doing)
	await _wait(func() -> bool: return _world.you.doing != World.Doing.ASLEEP, 400.0)
	await _hint("144_morning_after")
	await _wait(func() -> bool: return _world.phase_left() < World.DAY_SECONDS - 12.0)
	await _shot("145_tired_at_work")
	_note("rest %s, paces %s" % [_world.helpers.map(func(p: Person) -> float: return p.rest), _world.helpers.map(func(p: Person) -> float: return _world.pace(p))])
