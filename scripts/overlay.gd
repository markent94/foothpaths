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
	if _world.can_set_down():
		_draw_key("E", "Set it down here", true, _world.you.face.y > 0.5)
	elif _world.target() != null:
		_draw_prompt()
	elif _world.placing() >= 0:
		_draw_key("E", "There is no room here", false, _world.you.face.y > 0.5)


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
		if p.spot.kind == p.loves:
			for half: float in [-0.05, 0.05]:
				disc(at + Vector2(half, 0.0), 0.06, Color(Look.ITEM_COLORS[World.Item.FOOD], shown))
			poly(PackedVector2Array([at + Vector2(-0.1, 0.03), at + Vector2(0.1, 0.03), at + Vector2(0.0, 0.14)]), Color(Look.ITEM_COLORS[World.Item.FOOD], shown))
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
	var building := _world.placing()
	var tile := _world.site(building)
	for t in _world.footprint(building, tile):
		box(t.x + 0.04, t.y + 0.04, 0.92, 0.92, Color(Color.WHITE if _world.can_set_down() else Look.WARNING, 0.4))
	if building == World.Item.FIRE:
		Icons.item(self, building, Vector2(tile) * T, T)
		draw_arc((Vector2(tile) + World.MIDDLE) * T, World.FIRE_LIGHT * T, 0.0, TAU, 64, Color(Look.BLAZE, 0.8), 2.0, true)
	elif building == World.Item.BED:
		Icons.item(self, building, (Vector2(tile) + Vector2(-0.5, 0.0)) * T, 2.0 * T)
	elif building == World.Item.WALL:  # see-through, as it is often right above your head
		box(tile.x, tile.y + 0.5 - Prop.HALF - Prop.TALL, 1.0, Prop.HALF * 2.0, Color(Look.WALL_TOP, 0.6))
		box(tile.x, tile.y + 0.5 + Prop.HALF - Prop.TALL, 1.0, Prop.TALL, Color(Look.LOG, 0.6))
	else:
		Icons.item(self, building, Vector2(tile) * T, T)


func _draw_prompt() -> void:
	var what: Variant = _world.target()
	if _world.you.doing == World.Doing.WORKING:
		return
	var at: Vector2 = what.pos if what is Person else what.centre()
	draw_set_transform(at * T, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 0.62 * T, 0.0, TAU, 32, Color(Look.CREAM, 0.9), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var does := _world.prompt(what)
	var lower := at.y - _world.you.pos.y
	if what is Person:  # below both of you, clear of what they say
		_draw_key("E", does[0], does[1], false, maxf(0.0, lower))
	else:
		_draw_key("Hold E" if _world.is_held(what) else "E", does[0], does[1], lower > 0.3)


# A key and what it does: some tiles below your feet, or over your head while there is something to see below.
func _draw_key(key: String, text: String, possible: bool, overhead: bool, lower := 0.0) -> void:
	var font := Look.bold()
	var key_size := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15) + Vector2(12, 2) if possible else Vector2(-8, 20)
	var size := Vector2(key_size.x + 8.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, key_size.y) + PAD * 2.0
	var at := _world.you.pos * T + Vector2(-size.x * 0.5, -1.35 * T - size.y if overhead else (0.45 + lower) * T)
	draw_style_box(_prompt_box, Rect2(at, size))
	at += PAD
	if possible:
		draw_style_box(_key_box, Rect2(at, key_size))
		draw_string(font, at + Vector2(6.0, 1.0 + font.get_ascent(15)), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.INK)
	draw_string(font, at + Vector2(key_size.x + 8.0, 1.0 + font.get_ascent(15)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.CREAM if possible else Look.CREAM_DIM)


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
