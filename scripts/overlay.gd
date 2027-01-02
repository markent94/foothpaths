class_name Overlay
extends Sketch
## Everything that has to stay readable in the dark: murks' eyes, speech, prompts and building sites.

const SPEECH_SECONDS := 5.0
const SPEECH_WIDTH := 220.0
const RISE_SECONDS := 1.1
const PAD := Vector2(10, 6)

var _world: World
var _time := 0.0
var _speech := {}  # Person -> [line, seconds left]
var _gains: Array[Array] = []  # [at, item, age]
var _speech_box := Look.flat(Look.CREAM, Look.INK, 10)
var _prompt_box := Look.flat(Color(Look.SIGN_DEEP, 0.92), Color.TRANSPARENT, 8)
var _key_box := Look.flat(Look.CREAM, Color.TRANSPARENT, 4)


func _init(world: World) -> void:
	_world = world
	world.said.connect(func(who: Person, text: String) -> void: _speech[who] = [text, SPEECH_SECONDS])
	world.gained.connect(func(at: Vector2, item: int) -> void: _gains.append([at, item, 0.0]))


func _process(delta: float) -> void:
	_time += delta
	for who: Person in _speech.keys():
		_speech[who][1] -= delta
		if _speech[who][1] <= 0.0:
			_speech.erase(who)
	for gain in _gains:
		gain[2] += delta
	_gains = _gains.filter(func(gain: Array) -> bool: return gain[2] < RISE_SECONDS)
	queue_redraw()


func _draw() -> void:
	for m in _world.murks.all:
		_draw_murk(m)
	for p in _world.helpers:
		if p.doing == World.Doing.ASLEEP:
			_draw_snore(p)
		elif p.doing == World.Doing.PLAYING:
			_draw_fun(p)
		elif not _speech.has(p):
			_draw_state(p)
	if _world.you.doing == World.Doing.ASLEEP:
		_draw_snore(_world.you)
	elif _world.you.doing == World.Doing.PLAYING:
		_draw_fun(_world.you)
	for gain in _gains:
		var age: float = gain[2] / RISE_SECONDS
		var at: Vector2 = (gain[0] + Vector2(-0.3, -1.3 - age * 0.7)) * T
		draw_set_transform(at, 0.0, Vector2.ONE * (1.0 - age * age))
		draw_string(Look.bold(), Vector2(-12.0, 16.0), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Look.CREAM)
		Icons.item(self, gain[1], Vector2(10.0, 0.0), 22.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _world.placing() >= 0:
		_draw_site()
	for who: Person in _speech:
		_draw_speech(who, _speech[who][0])
	var beside_mouse := _draw_mouse_label()
	if _world.target() != null:
		_draw_prompt(beside_mouse)


# A shape a little darker than the night around it, its eyes on you.
func _draw_murk(m: Murks.Murk) -> void:
	var at := m.pos + Vector2(sin(_time * 1.3 + m.id) * 0.06, sin(_time * 1.9 + m.id * 2.0) * 0.05)
	var body := Color(Look.MURK, 0.8 * m.presence)
	disc(at + Vector2(0.0, -0.3), 0.42, body)
	disc(at + Vector2(-0.22, 0.0), 0.2, body)
	disc(at + Vector2(0.2, 0.02), 0.19, body)
	disc(at + Vector2(0.0, -0.62), 0.3, body)
	if fposmod(_time * 0.27 + m.id * 0.37, 1.0) < 0.04:
		return  # a blink
	var look := m.pos.direction_to(_world.you.pos) * 0.07
	for side: float in [-0.12, 0.12]:
		disc(at + Vector2(side, -0.58) + look, 0.065, Color(Look.MURK_EYE, m.presence))


func _draw_snore(p: Person) -> void:
	for k in 2:
		var rise := fposmod(_time * 0.35 + k * 0.5 + p.coat * 0.23, 1.0)
		var at := p.lies_at() + Vector2(0.2 + rise * 0.3, -0.7 - rise * 0.7)
		draw_string(Look.bold(), at * T, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 + rise * 6.0), Color(Look.CREAM, sin(rise * PI)))


# Music notes rising from whoever enjoys the evening, or hearts if this is what they love.
func _draw_fun(p: Person) -> void:
	for k in 2:
		var rise := fposmod(_time * 0.4 + k * 0.5 + p.coat * 0.17, 1.0)
		var at := p.pos + Vector2(0.18 + sin(rise * 5.0 + k * 2.0) * 0.14, -1.0 - rise * 0.8)
		var shown := sin(rise * PI)
		if p.spot.item == p.loves:
			for half: float in [-0.05, 0.05]:
				disc(at + Vector2(half, 0.0), 0.06, Color(Items.tint[World.Item.FOOD], shown))
			poly(PackedVector2Array([at + Vector2(-0.1, 0.03), at + Vector2(0.1, 0.03), at + Vector2(0.0, 0.14)]), Color(Items.tint[World.Item.FOOD], shown))
		else:
			disc(at + Vector2(-0.04, 0.1), 0.05, Color(Look.CREAM, shown))
			line(at + Vector2(0.0, 0.1), at + Vector2(0.0, -0.1), Color(Look.CREAM, shown), 0.03)
			line(at + Vector2(0.0, -0.1), at + Vector2(0.09, -0.05), Color(Look.CREAM, shown), 0.04)


# Over someone's head, from the bottom up: what they carry (drawn with them), that they have no chore yet, and
# what they lack.
func _draw_state(p: Person) -> void:
	var at := p.pos + Vector2(0.0, -1.5)
	if p.chore < 0 and p.met and _world.phase() == World.Phase.DAY:
		_draw_badge(at + Vector2(0.0, sin(_time * 4.0) * 0.04))
		at.y -= 0.5
	elif p.pack.gathered() > 0:
		at.y -= 0.25
	var lack := p.lack(World.HELPERS_LOW)
	if lack < 0:
		return
	disc(at, 0.24, Look.CREAM, Look.INK)
	if lack == Person.Need.REST:
		draw_string(Look.bold(), at * T + Vector2(-12.0, 5.0), "zz", HORIZONTAL_ALIGNMENT_CENTER, 24.0, 16, Look.REST.darkened(0.25))
	else:
		Icons.item(self, lack, at * T - Vector2(8.0, 8.0), 16.0)


func _draw_badge(at: Vector2) -> void:
	var r := 0.2
	poly(PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r, 0.0), at + Vector2(0.0, r), at + Vector2(-r, 0.0)]), Look.BLAZE, Look.INK)
	draw_string(Look.bold(), at * T + Vector2(-20.0, 6.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 16, Look.INK)


# Where what is in your hand would go.
func _draw_site() -> void:
	var building := _world.building
	if building.is_drawing(_world):
		_draw_plan()
		return
	if building.gives_way(_world):
		return
	var item := _world.placing()
	var tile := building.site(_world)
	var tiles := building.tiles_of(item, tile)
	if item in Items.does:
		tiles.append_array(_world.evenings.seat_tiles(tile))
	for t in tiles:
		_mark(t, building.can_set_down(_world) or _world.rooms.is_piece(_world.things, t))
	if item in [World.Item.FIRE, World.Item.GLOWCAP]:
		draw_arc((Vector2(tile) + World.MIDDLE) * T, (World.FIRE_LIGHT if item == World.Item.FIRE else World.GLOWCAP_LIGHT) * T, 0.0, TAU, 64, Color(Look.BLAZE, 0.8), 2.0, true)
	if item == World.Item.BED:
		Icons.item(self, item, (Vector2(tile) + Vector2(-0.5, 0.0)) * T, 2.0 * T)
	elif item == World.Item.WALL:
		_draw_wall_to_be(tile, {}, 0.6)
	elif item in Items.floors:
		Floors.lay(self, item, Rect2(tile, Vector2.ONE), 0.6)
	else:
		Icons.item(self, item, Vector2(tile) * T, T)


# What you are drawing: a floor, or the walls around a room. What you have too little for is faint.
func _draw_plan() -> void:
	var item := _world.placing()
	var inside := _world.building.drawn(_world).grow(-1)
	if item == World.Item.WALL and inside.size.x > 0 and inside.size.y > 0:
		box(inside.position.x - 0.5, inside.position.y - 0.5, inside.size.x + 1.0, inside.size.y + 1.0, Color(Look.FLOOR, 0.5))
	var left := _world.you.pack.count(item)
	var plan := _world.building.plan(_world)
	for tile: Vector2i in plan:
		var solid := 0.8 if left > 0 else 0.25
		if plan[tile] != "":
			_mark(tile, false)
			continue
		if item == World.Item.WALL:
			_draw_wall_to_be(tile, plan, solid)
		else:
			Floors.lay(self, item, Rect2(tile, Vector2.ONE), solid)
		left -= 1


func _mark(tile: Vector2i, possible: bool) -> void:
	box(tile.x + 0.04, tile.y + 0.04, 0.92, 0.92, Color(Color.WHITE if possible else Look.WARNING, 0.4))


# A wall as it will join up with those around it and the others you have drawn. It is see-through, as it is often right
# above your head.
func _draw_wall_to_be(tile: Vector2i, plan: Dictionary, solid: float) -> void:
	var goes_on := Rooms.SIDES.map(func(side: Vector2i) -> bool: return plan.has(tile + side) or _world.rooms.is_piece(_world.things, tile + side))
	var left := tile.x + (0.0 if goes_on[0] else 0.5 - Prop.HALF)
	var right := tile.x + (1.0 if goes_on[1] else 0.5 + Prop.HALF)
	var back := tile.y + 0.5 - Prop.HALF - Prop.TALL
	var front := back + Prop.HALF * 2.0
	var top := Color(Look.WALL_TOP, solid)
	box(left, back, right - left, front - back, top)
	if goes_on[2]:
		box(tile.x + 0.5 - Prop.HALF, tile.y - Prop.TALL, Prop.HALF * 2.0, back - tile.y + Prop.TALL, top)
	if goes_on[3]:
		box(tile.x + 0.5 - Prop.HALF, front, Prop.HALF * 2.0, tile.y + 1.0 - Prop.TALL - front, top)
		for face: Array in [[left, tile.x + 0.5 - Prop.HALF], [tile.x + 0.5 + Prop.HALF, right]]:
			box(face[0], front, face[1] - face[0], Prop.TALL, Color(Look.LOG, solid))
	else:
		box(left, front, right - left, Prop.TALL, Color(Look.LOG, solid))


# What the mouse buttons do, beside what you point at: over it if it is above you, and else below. Returns where that is.
func _draw_mouse_label() -> Rect2:
	var building := _world.building
	var does := building.prompts(_world)
	var item := _world.placing()
	var around := Rect2(building.aim.floor(), Vector2.ONE)
	if item >= 0:
		around = Rect2(building.site(_world), Vector2(1.0, building.tiles_of(item, Vector2i.ZERO).size()))
	elif not does.is_empty():
		around = Rect2(building.piece(_world).tile, Vector2(1.0, building.piece(_world).tiles().size()))
		box(around.position.x, around.position.y, around.size.x, around.size.y, Color.TRANSPARENT, Look.CREAM, 0.05)
	elif _world.under_mouse() != null and not _world.reaches(_world.under_mouse()) and _world.you.doing != World.Doing.ASLEEP:
		does.append(PackedStringArray(["", "Walk closer"]))
	if does.is_empty():
		return Rect2()
	var is_above := around.get_center().y < (building.corner.y + 0.5 if building.is_drawing(_world) else _world.you.pos.y)
	var at := Vector2(around.get_center().x, around.position.y - 0.25 if is_above else around.end.y + 0.15)
	return _draw_label(does, at * T, is_above)


# A ring around what you would use, and what that does. That is left out where it would cover the label at the mouse.
func _draw_prompt(beside_mouse: Rect2) -> void:
	var what: Variant = _world.target()
	if _world.you.doing == World.Doing.WORKING:
		return
	var at: Vector2 = what.pos if what is Person else what.centre()
	draw_set_transform(at * T, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 0.62 * T, 0.0, TAU, 32, Color(Look.CREAM, 0.9), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var does := _world.prompt(what)
	var key := "Click" if what == _world.under_mouse() else "E"
	var label: Array[PackedStringArray] = [PackedStringArray([("" if not does[1] else "Hold " + key if _world.is_held(what) else key), does[0]])]
	var lower := at.y - _world.you.pos.y
	var feet := _world.you.pos * T
	if what is Person:  # below both of you, clear of what they say
		_draw_label(label, feet + Vector2(0.0, 0.45 + maxf(0.0, lower)) * T, false, beside_mouse)
	elif lower > 0.3:
		_draw_label(label, feet + Vector2(0.0, -1.35) * T, true, beside_mouse)
	else:
		_draw_label(label, feet + Vector2(0.0, 0.45) * T, false, beside_mouse)


# Keys or buttons and what each of them does, in a row. A text without a key is something that can't be done. It hangs from
# a point or stands on it, and is not drawn at all where it would touch the area to avoid.
func _draw_label(parts: Array[PackedStringArray], at: Vector2, stands: bool, avoid := Rect2()) -> Rect2:
	var font := Look.bold()
	var size := Vector2(0.0, font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).y + 2.0)
	var widths: Array[Vector2] = []  # of the key and of the text, for each part
	for part in parts:
		var key := font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20.0 if part[0] != "" else 0.0
		widths.append(Vector2(key, font.get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x))
		size.x += widths[-1].x + widths[-1].y + (14.0 if widths.size() > 1 else 0.0)
	var place := Rect2(at - Vector2((size.x + PAD.x * 2.0) * 0.5, size.y + PAD.y * 2.0 if stands else 0.0), size + PAD * 2.0)
	if place.intersects(avoid):
		return Rect2()
	draw_style_box(_prompt_box, place)
	var pen := place.position + PAD
	for k in parts.size():
		if parts[k][0] != "":
			draw_style_box(_key_box, Rect2(pen, Vector2(widths[k].x - 8.0, size.y)))
			draw_string(font, pen + Vector2(6.0, 1.0 + font.get_ascent(15)), parts[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)
		draw_string(font, pen + Vector2(widths[k].x, 1.0 + font.get_ascent(15)), parts[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.CREAM if parts[k][0] != "" else Look.CREAM_DIM)
		pen.x += widths[k].x + widths[k].y + 14.0
	return place


# A speech bubble over whoever talks. If they are out of sight it sits at the edge of the view, on their side.
func _draw_speech(who: Person, text: String) -> void:
	var font := Look.regular()
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, SPEECH_WIDTH, 15) + PAD * 2.0
	var mouth := who.pos * T + Vector2(0.0, -1.3 * T)
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(-14.0)
	var bubble := Rect2(mouth + Vector2(-size.x * 0.5, -size.y - 12.0), size)
	bubble.position = bubble.position.clamp(view.position, view.end - size)
	var tail := mouth.clamp(view.position, view.end)
	var root := tail.clamp(bubble.position + Vector2(16, 0), bubble.end - Vector2(16, 0))
	if root.distance_to(tail) > 2.0:
		var wide := root.direction_to(tail).orthogonal() * 8.0
		draw_colored_polygon(PackedVector2Array([root - wide, tail, root + wide]), Look.CREAM)
	draw_style_box(_speech_box, bubble)
	draw_multiline_string(font, bubble.position + PAD + Vector2(0.0, font.get_ascent(15)), text, HORIZONTAL_ALIGNMENT_LEFT, SPEECH_WIDTH, 15, -1, Look.INK)
