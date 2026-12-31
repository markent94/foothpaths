class_name MapView
extends Control
## Draws the settlement as a trail map and turns mouse input into map clicks.
##
## Shapes are described in tiles and converted to pixels by the small helpers at the bottom,
## so line widths and antialiasing stay crisp at any map size.
##
## Three layers: the map itself, the night sheet that darkens it, and a top layer for whatever has
## to stay readable in the dark (murks' eyes, stop numbers, cards).
##
## Houses have no roof: you look straight down into the room.

signal clicked(at: Vector2)  # a left click, in tiles
signal cancelled  # a right click

const DAWN_SECONDS := 6.0  # how long the dark takes to lift in the morning
const MAX_LIGHTS := 64  # the size of the shader's list
const BEACON_HILL := 9.0  # how far around the lit beacon the night is as bright as by a fire
const WALL := 0.2  # how thick a house's walls are
const DOORWAY := 0.42  # half the width of its doorway
const DASH := 0.3
const GAP := 0.22
const TREE_SPOTS: Array[Vector2] = [Vector2(-0.2, 0.18), Vector2(0.22, 0.22), Vector2(0.02, -0.1), Vector2(-0.3, -0.2), Vector2(0.32, -0.14), Vector2(0.04, -0.4)]
const BERRY_SPOTS: Array[Vector2] = [Vector2(-0.16, -0.1), Vector2(0.14, -0.14), Vector2(0.0, 0.12), Vector2(-0.2, 0.16), Vector2(0.2, 0.1)]
const BOULDERS := [
	[Vector2(-0.38, 0.22), Vector2(-0.3, -0.1), Vector2(-0.06, -0.24), Vector2(0.12, -0.02), Vector2(0.06, 0.26)],
	[Vector2(0.02, 0.28), Vector2(0.1, -0.04), Vector2(0.32, -0.12), Vector2(0.44, 0.1), Vector2(0.32, 0.3)],
	[Vector2(-0.14, -0.12), Vector2(-0.02, -0.42), Vector2(0.22, -0.38), Vector2(0.28, -0.16), Vector2(0.1, -0.04)],
]
# Marching squares: which cell edges a contour crosses, by corner pattern.
const CONTOUR_EDGES := {1: "LT", 2: "TR", 3: "LR", 4: "RB", 5: "LTRB", 6: "TB", 7: "LB", 8: "LB", 9: "TB", 10: "TRLB", 11: "RB", 12: "LR", 13: "TR", 14: "LT"}

var sim: Sim
var selected: Sim.Settler
var placing := -1  # the Sim.Kind being placed, or -1
var banner := ""  # one line about the current mode, shown over the map

var _ts := 20.0  # pixels per tile
var _origin := Vector2.ZERO  # pixel position of the map's top-left corner
var _alpha := 1.0  # multiplies every colour while a placement ghost is drawn
var _pen: CanvasItem = self  # the layer the drawing helpers draw on
var _night := ColorRect.new()
var _top := Control.new()
var _time := 0.0
var _mouse := Vector2.ZERO  # in tiles
var _mouse_inside := false
var _hover: Variant = null  # the Sim.Settler or Sim.Place under the mouse
var _contours := PackedVector2Array()
var _bold_contours := PackedVector2Array()
var _woodland := _radial(Color(Look.WOODLAND, 0.8))
var _glow := _radial(Color(1.0, 0.77, 0.33, 0.7))
var _tip_box := Look.flat(Look.CREAM)
var _banner_box := Look.flat(Look.SIGN, Look.BLAZE)


func _init() -> void:
	clip_contents = true
	mouse_entered.connect(func() -> void: _mouse_inside = true)
	mouse_exited.connect(func() -> void: _mouse_inside = false)
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://shaders/night.gdshader")
	sheet.set_shader_parameter("sheet", Vector2(Sim.W, Sim.H))
	sheet.set_shader_parameter("dark", Look.NIGHT)
	sheet.set_shader_parameter("warm", Look.FIRELIGHT)
	_night.material = sheet
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.draw.connect(_draw_top)
	add_child(_top)


## Switches to a new game and traces its contour lines.
func show_sim(new_sim: Sim) -> void:
	sim = new_sim
	selected = null
	placing = -1
	_contours.clear()
	_bold_contours.clear()
	var res := 2
	var nx := Sim.W * res
	var ny := Sim.H * res
	var height := PackedFloat32Array()
	height.resize((nx + 1) * (ny + 1))
	for j in ny + 1:
		for i in nx + 1:
			var at := Vector2(i, j) / res
			var h := 0.0
			for hill in sim.hills:
				h += hill.z * exp(-at.distance_squared_to(Vector2(hill.x, hill.y)) / (2.0 * hill.w * hill.w))
			height[j * (nx + 1) + i] = h
	for lv in range(1, 17):
		var level := lv * 0.08
		for j in ny:
			for i in nx:
				var a := height[j * (nx + 1) + i]
				var b := height[j * (nx + 1) + i + 1]
				var c := height[(j + 1) * (nx + 1) + i + 1]
				var d := height[(j + 1) * (nx + 1) + i]
				var code := int(a > level) | (int(b > level) << 1) | (int(c > level) << 2) | (int(d > level) << 3)
				if not CONTOUR_EDGES.has(code):
					continue
				var edges: String = CONTOUR_EDGES[code]
				for e in edges.length():
					var point := _crossing(edges[e], i, j, a, b, c, d, level) / res
					if lv % 4 == 0:
						_bold_contours.append(point)
					else:
						_contours.append(point)


func _process(delta: float) -> void:
	_time += delta
	_hover = null
	if sim == null:
		return
	_ts = maxf(1.0, minf(size.x / Sim.W, size.y / Sim.H))
	_origin = (size - Vector2(Sim.W, Sim.H) * _ts) * 0.5
	_fall_dark()
	if _mouse_inside and placing < 0:
		var who := sim.settler_near(_mouse, 0.45)
		var where := sim.place_near(_mouse, 0.75)
		# While a routine is being set, places win over the settlers standing around them.
		if selected != null:
			_hover = where if where != null else who
		else:
			_hover = who if who != null else where
	if placing >= 0:
		mouse_default_cursor_shape = Control.CURSOR_CROSS
	else:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != null else Control.CURSOR_ARROW
	queue_redraw()
	_top.queue_redraw()


# How dark it is: 0 by day, rising through dusk to 1, and lifting again in the first seconds of a morning.
func _darkness() -> float:
	match sim.phase():
		Sim.Phase.NIGHT:
			return 1.0
		Sim.Phase.DUSK:
			return 1.0 - (sim.phase_left() - Sim.NIGHT_SECONDS) / Sim.DUSK_SECONDS
	var morning := Sim.DAY_SECONDS - sim.phase_left()
	return 0.0 if Sim.day_of(sim.time) == 1 else maxf(0.0, 1.0 - morning / DAWN_SECONDS)


# Fits the night sheet over the map and hands it the current lights.
func _fall_dark() -> void:
	_night.position = _origin
	_night.size = Vector2(Sim.W, Sim.H) * _ts
	_night.visible = _darkness() > 0.0
	var pools := PackedVector4Array()
	for b in sim.buildings:
		var radius := sim.light_radius(b)
		if radius <= 0.0 or pools.size() > MAX_LIGHTS - 2:
			continue
		if b.kind == Sim.Kind.FIRE:
			radius += (sin(_time * 7.0) + sin(_time * 11.3)) * 0.05
		if b.kind == Sim.Kind.BEACON:
			# It reaches the whole valley, so beyond its own hill it softens the night instead of ending it.
			pools.append(Vector4(b.x + 0.5, b.y + 0.5, radius, 0.55))
			radius = BEACON_HILL
		pools.append(Vector4(b.x + 0.5, b.y + 0.5, radius, 1.0))
	var sheet: ShaderMaterial = _night.material
	sheet.set_shader_parameter("light_count", pools.size())
	pools.resize(MAX_LIGHTS)
	sheet.set_shader_parameter("lights", pools)
	sheet.set_shader_parameter("depth", _darkness())


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	var button := event as InputEventMouseButton
	if motion != null:
		_mouse = (motion.position - _origin) / _ts
	elif button != null and button.pressed:
		_mouse = (button.position - _origin) / _ts
		if button.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(_mouse)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			cancelled.emit()


func _draw() -> void:
	if sim == null:
		return
	var sheet := Rect2(_origin, Vector2(Sim.W, Sim.H) * _ts)
	draw_rect(sheet, Look.MEADOW)
	for n in sim.nodes:
		if n.kind == Sim.Kind.TREE:
			_texture(_woodland, n.centre(), 2.8)
	# The tint of a stand near the edge spills past the sheet; the frame around the sheet covers it.
	for band: Rect2 in [
		Rect2(0.0, 0.0, size.x, sheet.position.y), Rect2(0.0, sheet.end.y, size.x, size.y - sheet.end.y),
		Rect2(0.0, 0.0, sheet.position.x, size.y), Rect2(sheet.end.x, 0.0, size.x - sheet.end.x, size.y),
	]:
		draw_rect(band, Look.SIGN_DEEP)
	# Contours are thousands of short segments, so they are drawn in tile units under a transform.
	draw_set_transform(_origin, 0.0, Vector2(_ts, _ts))
	if not _contours.is_empty():
		draw_multiline(_contours, Color(Look.CONTOUR, 0.3))
	if not _bold_contours.is_empty():
		draw_multiline(_bold_contours, Color(Look.CONTOUR, 0.5), 0.07)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(sheet, Look.INK, false, 2.0)

	_draw_wear()
	if selected != null:
		_draw_routine(selected)
	for n in sim.nodes:
		_draw_node(n)
	for b in sim.buildings:
		_draw_building(b)
	if _click_adds_stop():
		_disc(_hover.centre(), 0.74, Color.TRANSPARENT, Look.INK, 0.06)
	for s in sim.settlers:
		if s.home == null and not s.arriving:
			_draw_bedroll(s)
	for s in sim.settlers:
		if s.status != Sim.Status.ASLEEP:
			_draw_settler(s)


# Everything above the night sheet.
func _draw_top() -> void:
	if sim == null:
		return
	_pen = _top
	for m in sim.murks:
		_draw_murk(m)
	for s in sim.settlers:
		if s.status == Sim.Status.ASLEEP:
			_draw_snore(s)
	if selected != null:
		_draw_stop_numbers(selected)
	if placing >= 0:
		if Sim.LIGHT_RADIUS.has(placing):
			_draw_light_rings()
		if _mouse_inside:
			_draw_ghost()
	if banner != "":
		_draw_card(Vector2(12, 12), [[banner, Look.regular(), 14, Look.CREAM]], _banner_box, -1.0)
	if _hover != null:
		_draw_tooltip()
	_pen = self


# A shape a little darker than the night around it, with eyes on whoever is nearest.
func _draw_murk(m: Sim.Murk) -> void:
	var at := m.pos + Vector2(sin(_time * 1.3 + m.id) * 0.06, sin(_time * 1.9 + m.id * 2.0) * 0.05)
	var body := Color(Look.MURK, 0.85 * m.presence)
	_disc(at + Vector2(0.0, 0.1), 0.34, body)
	_disc(at + Vector2(-0.16, 0.32), 0.17, body)
	_disc(at + Vector2(0.17, 0.33), 0.16, body)
	_disc(at + Vector2(0.0, -0.14), 0.25, body)
	if fposmod(_time * 0.27 + m.id * 0.37, 1.0) < 0.04:
		return  # a blink
	var look := Vector2.ZERO
	var watched := sim.settler_near(m.pos, INF)
	if watched != null:
		look = m.pos.direction_to(watched.pos) * 0.06
	for side: float in [-0.1, 0.1]:
		_disc(at + Vector2(side, -0.1) + look, 0.055, Color(Look.MURK_EYE, m.presence))


func _draw_snore(s: Sim.Settler) -> void:
	var from := s.bed() + Vector2(0.2, -0.5)
	for k in 2:
		var rise := fposmod(_time * 0.35 + k * 0.5 + s.id * 0.23, 1.0)
		_text(from + Vector2(rise * 0.3, -rise * 0.7), "z", 0.34 + rise * 0.12, Color(Look.CREAM, sin(rise * PI)))


# While a light is being placed: how far every light reaches at night, counting fires as fed.
func _draw_light_rings() -> void:
	for b in sim.buildings:
		if Sim.LIGHT_RADIUS.has(b.kind) and (b.kind != Sim.Kind.BEACON or b.done):
			_disc(b.centre(), Sim.LIGHT_RADIUS[b.kind], Color(Look.BLAZE, 0.14), Color(Look.BLAZE, 0.7), 0.06)


func _draw_wear() -> void:
	for i in sim.wear.size():
		var w := sim.wear[i]
		if w < 0.04:
			continue
		@warning_ignore("integer_division")
		var cell := Vector2(i % Sim.WN + 0.5, i / Sim.WN + 0.5) / Sim.SUB
		draw_circle(_px(cell), (0.28 + 0.1 * w) * _ts, Color(Look.PATH, minf(1.0, w * 1.2)), true, -1.0, true)


# The selected settler's loop, as marching dashes in that settler's blaze colour.
func _draw_routine(s: Sim.Settler) -> void:
	var n := s.routine.size()
	if n < 2:
		return
	var legs := n if n > 2 else 1  # two stops are one there-and-back line
	for width: float in [0.2, 0.1]:
		var color := Color(Look.INK, 0.65) if width > 0.15 else Look.BLAZES[s.color]
		var walked := 0.0
		for i in legs:
			var here := s.routine[i].place.centre()
			for turn in sim.way(here, s.routine[(i + 1) % n].place.centre()):
				_dashed(here, turn, color, width, walked - _time * 1.1)
				walked += here.distance_to(turn)
				here = turn


func _draw_stop_numbers(s: Sim.Settler) -> void:
	var seen := {}
	for i in s.routine.size():
		var p := s.routine[i].place
		var nth: int = seen.get(p.id, 0) + 1
		seen[p.id] = nth
		var at := p.centre() + Vector2(0.1 + 0.48 * nth, -0.56)
		_disc(at, 0.24, Look.BLAZES[s.color], Look.INK)
		_text(at, str(i + 1), 0.3, Look.INK)


func _draw_node(n: Sim.Place) -> void:
	var c := n.centre()
	var have := floori(n.stock + 0.000001)
	match n.kind:
		Sim.Kind.TREE:
			for i in TREE_SPOTS.size():
				if i >= have:
					_disc(c + TREE_SPOTS[i], 0.07, Look.STUMP)
			for i in mini(have, TREE_SPOTS.size()):
				_disc(c + TREE_SPOTS[i], 0.21, Look.CANOPY, Look.CANOPY_EDGE)
				_disc(c + TREE_SPOTS[i] - Vector2(0.06, 0.06), 0.07, Color(1.0, 1.0, 1.0, 0.16))
		Sim.Kind.BERRY:
			_disc(c, 0.38, Look.BUSH, Look.CANOPY_EDGE)
			for i in mini(have, BERRY_SPOTS.size()):
				_disc(c + BERRY_SPOTS[i], 0.085, Look.ITEM_COLORS[Sim.Item.FOOD], Look.INK, 0.03)
		Sim.Kind.SPRING:
			# The pool shrinks on its bank as water is drawn and widens again as it refills.
			var full: float = n.stock / Sim.NODE_MAX[n.kind]
			var pool := lerpf(0.1, 0.36, full)
			_disc(c, 0.46, Look.BANK, Look.CANOPY_EDGE)
			_disc(c, pool, Look.ITEM_COLORS[Sim.Item.WATER], Look.WATER_EDGE, 0.04)
			_disc(c - Vector2(pool, pool) * 0.3, pool * 0.25, Color(1.0, 1.0, 1.0, 0.4))
			_line(c + Vector2(0.3, 0.34), c + Vector2(0.35, 0.04), Look.CANOPY_EDGE, 0.045)
			_line(c + Vector2(0.39, 0.34), c + Vector2(0.5, 0.12), Look.CANOPY_EDGE, 0.045)
		Sim.Kind.ROCK:
			_disc(c + Vector2(-0.3, 0.32), 0.06, Look.ROCK)
			_disc(c + Vector2(0.36, 0.34), 0.05, Look.ROCK)
			_disc(c + Vector2(-0.02, 0.3), 0.045, Look.ROCK)
			for k in mini(ceili(have / 2.0), BOULDERS.size()):
				var shape := PackedVector2Array()
				for corner: Vector2 in BOULDERS[k]:
					shape.append(c + corner)
				_poly(shape, Look.ROCK, Look.INK)
				_line(shape[1], shape[3], Look.ROCK_LIGHT, 0.04)


func _draw_building(b: Sim.Place) -> void:
	var c := b.centre()
	match b.kind:
		Sim.Kind.STOCKPILE:
			_box(c.x - 0.62, c.y - 0.18, 1.24, 0.62, Look.TIMBER, Look.INK)
			for dx: float in [-0.31, 0.0, 0.31]:
				_line(Vector2(c.x + dx, c.y - 0.18), Vector2(c.x + dx, c.y + 0.44), Look.DARK_WOOD, 0.03)
			_box(c.x - 0.5, c.y - 0.46, 0.34, 0.34, Look.ITEM_COLORS[Sim.Item.WOOD], Look.INK)
			_box(c.x - 0.12, c.y - 0.36, 0.3, 0.26, Look.ITEM_COLORS[Sim.Item.PLANKS], Look.INK)
			_line(c + Vector2(0.44, 0.12), c + Vector2(0.44, -0.86), Look.INK, 0.06)
			_poly(PackedVector2Array([c + Vector2(0.44, -0.86), c + Vector2(0.88, -0.72), c + Vector2(0.44, -0.58)]), Look.BLAZE, Look.INK)
		Sim.Kind.SAWMILL:
			var sawing := b.raw >= 1 and b.made < Sim.MILL_CAP
			var hub := c + Vector2(0.08, 0.16)
			var spin := _time * 6.0 if sawing else 0.4
			_box(c.x - 0.5, c.y - 0.1, 1.0, 0.5, Look.MILL, Look.INK)
			_poly(PackedVector2Array([c + Vector2(-0.58, -0.08), c + Vector2(-0.34, -0.46), c + Vector2(0.58, -0.3), c + Vector2(0.58, -0.08)]), Look.DARK_WOOD, Look.INK)
			_disc(hub, 0.19, Look.STEEL, Look.INK)
			for k in 4:
				_line(hub, hub + Vector2.from_angle(spin + k * TAU / 4.0) * 0.19, Look.INK, 0.03)
			_gauge(c.x - 0.5, c.y + 0.5, 0.46, float(b.raw) / Sim.MILL_CAP, Look.ITEM_COLORS[Sim.Item.WOOD])
			_gauge(c.x + 0.04, c.y + 0.5, 0.46, float(b.made) / Sim.MILL_CAP, Look.ITEM_COLORS[Sim.Item.PLANKS], b.made >= Sim.MILL_CAP)
		Sim.Kind.HOUSE:
			_draw_room(b)
		Sim.Kind.FIRE:
			var flick := sin(_time * 9.0) * 0.04
			var tall := 0.16 + 0.5 * b.glow
			for k in 7:
				_disc(c + Vector2.from_angle(k * TAU / 7.0) * Vector2(0.36, 0.24) + Vector2(0.0, 0.16), 0.1, Look.ROCK, Look.INK, 0.03)
			_line(c + Vector2(-0.22, 0.24), c + Vector2(0.2, 0.06), Look.DARK_WOOD, 0.1)
			_line(c + Vector2(0.22, 0.24), c + Vector2(-0.2, 0.06), Look.MILL, 0.1)
			_poly(PackedVector2Array([c + Vector2(-0.17, 0.14), c + Vector2(-0.02, 0.14 - tall - flick), c + Vector2(0.17, 0.14)]), Look.FLAME)
			_poly(PackedVector2Array([c + Vector2(-0.08, 0.14), c + Vector2(0.03, 0.14 - tall * 0.6 + flick), c + Vector2(0.09, 0.14)]), Look.BLAZE)
		Sim.Kind.LANTERN:
			_line(c + Vector2(0.0, 0.42), c + Vector2(0.0, -0.3), Look.DARK_WOOD, 0.09)
			_line(c + Vector2(0.0, -0.3), c + Vector2(0.26, -0.3), Look.DARK_WOOD, 0.07)
			_box(c.x + 0.15, c.y - 0.24, 0.2, 0.24, Look.WALL.lerp(Look.BLAZE, _darkness()), Look.INK, 0.04)
		Sim.Kind.BEACON:
			var planks_needed: int = Sim.BEACON_NEEDS[Sim.Item.PLANKS]
			var stone_needed: int = Sim.BEACON_NEEDS[Sim.Item.STONE]
			var built := float(b.got[Sim.Item.PLANKS] + b.got[Sim.Item.STONE]) / (planks_needed + stone_needed)
			if b.done:
				_texture(_glow, c + Vector2(0.0, -0.6), 2.3 + sin(_time * 2.2) * 0.25)
			# The planned tower as a faint outline, filled with masonry from the ground up as supplies arrive.
			_poly(PackedVector2Array([c + Vector2(-0.34, 0.46), c + Vector2(-0.2, -0.4), c + Vector2(0.2, -0.4), c + Vector2(0.34, 0.46)]), Color(1.0, 1.0, 1.0, 0.28), Color(Look.INK, 0.5), 0.03)
			if built > 0.0:
				var half := lerpf(0.34, 0.2, built)
				var top := 0.46 - 0.86 * built
				_poly(PackedVector2Array([c + Vector2(-0.34, 0.46), c + Vector2(-half, top), c + Vector2(half, top), c + Vector2(0.34, 0.46)]), Look.MASONRY, Look.INK)
			if b.done:
				var flick := sin(_time * 9.0) * 0.04
				_box(c.x - 0.3, c.y - 0.5, 0.6, 0.1, Look.DARK_WOOD, Look.INK)
				_poly(PackedVector2Array([c + Vector2(-0.16, -0.5), c + Vector2(-0.04, -0.98 - flick), c + Vector2(0.16, -0.5)]), Look.FLAME, Look.INK)
				_poly(PackedVector2Array([c + Vector2(-0.07, -0.5), c + Vector2(0.02, -0.76 + flick), c + Vector2(0.08, -0.5)]), Look.BLAZE)
			else:
				_gauge(c.x - 0.5, c.y + 0.56, 0.46, float(b.got[Sim.Item.PLANKS]) / planks_needed, Look.ITEM_COLORS[Sim.Item.PLANKS])
				_gauge(c.x + 0.04, c.y + 0.56, 0.46, float(b.got[Sim.Item.STONE]) / stone_needed, Look.ITEM_COLORS[Sim.Item.STONE])


# A house from above: floor, furniture, walls and a door that stands open while its settler passes.
func _draw_room(house: Sim.Place) -> void:
	var c := house.centre()
	var out := house.box().size.x * 0.5
	var inside := out - WALL
	var side := house.bed_side()
	var owner: Sim.Settler = null
	for s in sim.settlers:
		if s.home == house:
			owner = s
	_box(c.x - out + 0.1, c.y - out + 0.14, out * 2.0, out * 2.0, Color(Look.INK, 0.2))
	_box(c.x - out, c.y - out, out * 2.0, out * 2.0, Look.FLOOR)
	for k in range(1, 6):
		var board := c.y - out + k * out / 3.0
		_line(Vector2(c.x - inside, board), Vector2(c.x + inside, board), Color(Look.DARK_WOOD, 0.3), 0.03)
	_box(c.x - 0.55, c.y + 0.12, 1.1, 0.66, Look.RUG, Look.INK, 0.03)
	_box(c.x - 0.45, c.y + 0.22, 0.9, 0.46, Color.TRANSPARENT, Look.CREAM, 0.03)

	# a table with a candle that is lit in the dark
	var table := c + Vector2(-0.88 * side, -0.88)
	_box(table.x - 0.32, table.y - 0.28, 0.64, 0.56, Look.MILL, Look.INK, 0.04)
	_disc(table, 0.13, Look.CREAM, Look.INK, 0.03)
	_disc(table, 0.07, Look.STEEL.lerp(Look.FLAME, _darkness()))

	# the bed, its blanket in the settler's colour and folded back while nobody lies in it
	var bed := house.bed()
	var asleep := owner != null and owner.status == Sim.Status.ASLEEP
	_box(bed.x - 0.38, bed.y - 0.66, 0.76, 1.3, Look.DARK_WOOD, Look.INK, 0.04)
	_box(bed.x - 0.31, bed.y - 0.58, 0.62, 1.15, Look.CREAM)
	_box(bed.x - 0.24, bed.y - 0.53, 0.48, 0.28, Color.WHITE, Look.CREAM_DIM, 0.03)
	if asleep:
		_disc(bed + Vector2(0.0, -0.34), 0.16, Look.SKIN, Look.INK, 0.04)
	var fold := bed.y + (-0.2 + sin(_time * 1.8 + owner.id) * 0.015 if asleep else 0.1)
	var blanket := Look.CREAM_DIM if owner == null else Look.BLAZES[owner.color]
	_box(bed.x - 0.33, fold, 0.66, bed.y + 0.58 - fold, blanket, Look.INK, 0.04)
	_box(bed.x - 0.33, fold, 0.66, 0.12, blanket.lerp(Color.WHITE, 0.55), Look.INK, 0.03)

	for wall: Rect2 in [
		Rect2(-out, -out, out * 2.0, WALL), Rect2(-out, -inside, WALL, inside * 2.0), Rect2(inside, -inside, WALL, inside * 2.0),
		Rect2(-out, inside, out - DOORWAY, WALL), Rect2(DOORWAY, inside, out - DOORWAY, WALL),
	]:
		_box(c.x + wall.position.x, c.y + wall.position.y, wall.size.x, wall.size.y, Look.DARK_WOOD)
	var frame := PackedVector2Array([
		Vector2(-DOORWAY, out), Vector2(-out, out), Vector2(-out, -out), Vector2(out, -out), Vector2(out, out), Vector2(DOORWAY, out),
		Vector2(DOORWAY, inside), Vector2(inside, inside), Vector2(inside, -inside), Vector2(-inside, -inside), Vector2(-inside, inside), Vector2(-DOORWAY, inside), Vector2(-DOORWAY, out),
	])
	for k in frame.size() - 1:
		_line(c + frame[k], c + frame[k + 1], Look.INK, 0.05)
	for x: float in [-out, inside]:
		_box(c.x + x + 0.04, c.y - 0.1, WALL - 0.08, 0.5, Look.STEEL.lerp(Look.BLAZE, _darkness()))

	var hinge := c + Vector2(-DOORWAY, out - WALL * 0.5)
	var passing := owner != null and owner.status != Sim.Status.ASLEEP and owner.pos.distance_to(c + Vector2(0.0, out)) < 0.8
	var leaf := Vector2(0.0, DOORWAY * 2.0) if passing else Vector2(DOORWAY * 2.0, 0.0)
	_line(hinge, hinge + leaf, Look.INK, 0.2)
	_line(hinge, hinge + leaf, Look.MILL, 0.12)


# Where a settler without a house sleeps: a mat, a pillow and a blanket on the ground beside the fire.
func _draw_bedroll(s: Sim.Settler) -> void:
	var at := s.camp
	var asleep := s.status == Sim.Status.ASLEEP
	_box(at.x - 0.3, at.y - 0.48, 0.6, 0.96, Look.TIMBER, Look.INK, 0.04)
	_box(at.x - 0.21, at.y - 0.42, 0.42, 0.24, Color.WHITE, Look.CREAM_DIM, 0.03)
	if asleep:
		_disc(at + Vector2(0.0, -0.27), 0.14, Look.SKIN, Look.INK, 0.04)
	var fold := at.y + (-0.14 + sin(_time * 1.8 + s.id) * 0.012 if asleep else 0.12)
	_box(at.x - 0.27, fold, 0.54, at.y + 0.44 - fold, Look.BLAZES[s.color], Look.INK, 0.04)


func _draw_settler(s: Sim.Settler) -> void:
	var turn := s.id * 2.399  # golden-angle offsets keep settlers who share a trail from stacking up
	var walking := s.status == Sim.Status.WALKING or s.status == Sim.Status.AIMLESS
	var bob := sin(_time * 11.0 + turn) * 0.035 if walking else 0.0
	var at := s.pos + Vector2.from_angle(turn) * 0.13 + Vector2(0.0, bob)
	var blaze := Look.BLAZES[s.color]
	if s == selected:
		_disc(at + Vector2(0.0, -0.02), 0.44, Color.TRANSPARENT, Look.INK, 0.13)
		_disc(at + Vector2(0.0, -0.02), 0.44, Color.TRANSPARENT, blaze, 0.07)
	if s.arriving:  # with a bedroll on the back
		_line(at + Vector2(-0.3, -0.04), at + Vector2(0.3, -0.04), Look.INK, 0.24)
		_line(at + Vector2(-0.27, -0.04), at + Vector2(0.27, -0.04), Look.TIMBER, 0.17)
	_disc(at + Vector2(0.0, 0.05), 0.22, blaze, Look.INK if s.lacking.is_empty() else Color(Look.INK, 0.4))
	_disc(at + Vector2(0.0, -0.15), 0.12, Look.SKIN, Look.INK)
	var held := 0
	for item in s.carry.size():
		for n in s.carry[item]:
			_box(at.x - 0.21 + held * 0.15, at.y - 0.5, 0.12, 0.12, Look.ITEM_COLORS[item], Look.INK, 0.03)
			held += 1
	if s.status == Sim.Status.WAITING:
		_box(at.x + 0.22, at.y - 0.34, 0.38, 0.2, Look.CREAM, Look.INK, 0.04)
		for dx: float in [0.31, 0.41, 0.51]:
			_disc(at + Vector2(dx, -0.24), 0.03, Look.INK)
	elif s.status == Sim.Status.IDLE or s.status == Sim.Status.AIMLESS:
		var r := 0.17 + sin(_time * 5.0) * 0.02
		var badge := at + Vector2(0.36, -0.3)
		_poly(PackedVector2Array([badge + Vector2(0.0, -r), badge + Vector2(r, 0.0), badge + Vector2(0.0, r), badge + Vector2(-r, 0.0)]), Look.BLAZE, Look.INK, 0.04)
		_text(badge, "!", 0.24, Look.INK)


func _draw_ghost() -> void:
	var ghost := Sim.Place.new()
	ghost.kind = placing
	ghost.x = floori(_mouse.x)
	ghost.y = floori(_mouse.y)
	var fits := sim.can_place(placing, ghost.x, ghost.y)
	for tile in ghost.ground():
		_box(tile.x, tile.y, 1.0, 1.0, Color(Color.WHITE if fits else Look.WARNING, 0.3))
	if Sim.LIGHT_RADIUS.has(placing):
		_disc(ghost.centre(), Sim.LIGHT_RADIUS[placing], Color(Look.BLAZE, 0.2), Look.BLAZE, 0.08)
	_alpha = 0.85 if fits else 0.4
	_draw_building(ghost)
	_alpha = 1.0


func _draw_tooltip() -> void:
	var about := _about(_hover)
	var lines := [[about[0], Look.bold(), 15, Look.INK], [about[1], Look.regular(), 13, Look.INK]]
	if _click_adds_stop():
		lines.append(["Click to add as stop %d" % (selected.routine.size() + 1), Look.bold(), 13, Look.INK])
	var anchor: Vector2 = _hover.pos if _hover is Sim.Settler else _hover.centre() + Vector2.ONE * _hover.half()
	_draw_card(_px(anchor + Vector2(0.9, 0.7)), lines, _tip_box, 240.0)


# Whether a click on the hovered thing would add a stop to the selected settler's routine.
func _click_adds_stop() -> bool:
	return selected != null and _hover is Sim.Place and sim.can_add_stop(selected, _hover)


# A small text card kept inside the view. `lines` holds [text, font, font size, colour] each.
func _draw_card(corner: Vector2, lines: Array, box: StyleBox, wrap: float) -> void:
	var pad := Vector2(10, 7)
	var heights: Array[float] = []
	var inner := Vector2.ZERO
	for l: Array in lines:
		var font: Font = l[1]
		var extent := font.get_multiline_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, wrap, l[2])
		heights.append(extent.y)
		inner = Vector2(maxf(inner.x, extent.x), inner.y + extent.y)
	var card := Rect2(corner, inner + pad * 2.0)
	var room := (size - card.size - Vector2(8, 8)).max(Vector2(8, 8))
	card.position = card.position.clamp(Vector2(8, 8), room)
	_pen.draw_style_box(box, card)
	var y := card.position.y + pad.y
	for k in lines.size():
		var l: Array = lines[k]
		var font: Font = l[1]
		_pen.draw_multiline_string(font, Vector2(card.position.x + pad.x, y + font.get_ascent(l[2])), l[0], HORIZONTAL_ALIGNMENT_LEFT, wrap, l[2], -1, l[3])
		y += heights[k]


# What the tooltip says about a settler or a place, as [title, text].
func _about(thing: Variant) -> PackedStringArray:
	if thing is Sim.Settler:
		var s: Sim.Settler = thing
		var load := PackedStringArray()
		for item in s.carry.size():
			if s.carry[item] > 0:
				load.append("%d %s" % [s.carry[item], Sim.ITEM_NAMES[item]])
		var text := "%s\n%s. Rest %d%%." % [s.knack_text(), s.describe(), roundi(s.rest * 100.0)]
		if not load.is_empty():
			text += " Carrying %s." % ", ".join(load)
		return PackedStringArray([s.name, text])
	var p: Sim.Place = thing
	var title := sim.place_name(p)
	if p.is_node():
		return PackedStringArray([title, "%d of %d %s ready. %ss one every %ds." % [floori(p.stock), Sim.NODE_MAX[p.kind], Sim.ITEM_NAMES[Sim.NODE_ITEM[p.kind]], sim.renew_verb(p).capitalize(), Sim.NODE_REGROW[p.kind]]])
	match p.kind:
		Sim.Kind.STOCKPILE:
			return PackedStringArray([title, "Settlers unload here, and buildings are paid for from it."])
		Sim.Kind.SAWMILL:
			var state := "Plank pile full, nobody is collecting." if p.made >= Sim.MILL_CAP else "Sawing." if p.raw >= 1 else "Out of wood."
			return PackedStringArray([title, "Wood %d/%d, planks %d/%d. %s" % [p.raw, Sim.MILL_CAP, p.made, Sim.MILL_CAP, state]])
		Sim.Kind.HOUSE:
			return PackedStringArray([title, _household(p)])
		Sim.Kind.FIRE:
			return PackedStringArray([title, "Burns wood from the stockpile from dusk to dawn. With none to burn, its light shrinks to the embers, and no strangers find it."])
		Sim.Kind.LANTERN:
			return PackedStringArray([title, "Keeps murks away at night. A routine lit all the way round, and home, carries on after dark."])
	if p.done:
		return PackedStringArray([title, "Lit. Murks no longer come to the valley."])
	return PackedStringArray([title, "Planks %d/%d, stone %d/%d." % [p.got[Sim.Item.PLANKS], Sim.BEACON_NEEDS[Sim.Item.PLANKS], p.got[Sim.Item.STONE], Sim.BEACON_NEEDS[Sim.Item.STONE]]])


func _household(house: Sim.Place) -> String:
	for s in sim.settlers:
		if s.home == house:
			return "%s is asleep inside." % s.name if s.status == Sim.Status.ASLEEP else "%s sleeps here at night." % s.name
	return "Empty. The next newcomer moves in."


static func _crossing(edge: String, i: int, j: int, a: float, b: float, c: float, d: float, level: float) -> Vector2:
	match edge:
		"T":
			return Vector2(i + (level - a) / (b - a), j)
		"R":
			return Vector2(i + 1, j + (level - b) / (c - b))
		"B":
			return Vector2(i + (level - d) / (c - d), j + 1)
	return Vector2(i, j + (level - a) / (d - a))


static func _radial(color: Color) -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


# ---- drawing helpers: positions and sizes in tiles ----

func _px(at: Vector2) -> Vector2:
	return _origin + at * _ts


func _faded(color: Color) -> Color:
	return Color(color, color.a * _alpha)


func _disc(at: Vector2, radius: float, fill: Color, edge := Color.TRANSPARENT, width := 0.05) -> void:
	if fill.a > 0.0:
		_pen.draw_circle(_px(at), radius * _ts, _faded(fill), true, -1.0, true)
	if edge.a > 0.0:
		_pen.draw_arc(_px(at), radius * _ts, 0.0, TAU, 24, _faded(edge), maxf(1.0, width * _ts), true)


func _poly(points: PackedVector2Array, fill: Color, edge := Color.TRANSPARENT, width := 0.05) -> void:
	var outline := PackedVector2Array()
	for point in points:
		outline.append(_px(point))
	if fill.a > 0.0:
		_pen.draw_colored_polygon(outline, _faded(fill))
	if edge.a > 0.0:
		outline.append(outline[0])
		_pen.draw_polyline(outline, _faded(edge), maxf(1.0, width * _ts), true)


func _box(x: float, y: float, w: float, h: float, fill: Color, edge := Color.TRANSPARENT, width := 0.05) -> void:
	_poly(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), fill, edge, width)


func _line(from: Vector2, to: Vector2, color: Color, width := 0.05) -> void:
	_pen.draw_line(_px(from), _px(to), _faded(color), maxf(1.0, width * _ts), true)


func _dashed(from: Vector2, to: Vector2, color: Color, width: float, phase: float) -> void:
	var length := from.distance_to(to)
	if length <= 0.0:
		return
	var along := (to - from) / length
	var t := -fposmod(phase, DASH + GAP)
	while t < length:
		var start := maxf(t, 0.0)
		var end := minf(t + DASH, length)
		if end > start:
			_line(from + along * start, from + along * end, color, width)
		t += DASH + GAP


func _gauge(x: float, y: float, w: float, fraction: float, color: Color, alarm := false) -> void:
	_box(x, y, w, 0.1, Color(Look.INK, 0.6))
	if fraction > 0.0:
		_box(x, y, w * minf(1.0, fraction), 0.1, color)
	_box(x, y, w, 0.1, Color.TRANSPARENT, Look.WARNING if alarm else Look.INK, 0.04)


func _texture(texture: Texture2D, at: Vector2, radius: float) -> void:
	_pen.draw_texture_rect(texture, Rect2(_px(at - Vector2(radius, radius)), Vector2(radius, radius) * 2.0 * _ts), false)


func _text(at: Vector2, text: String, height: float, color: Color) -> void:
	var font := Look.bold()
	var font_size := maxi(8, roundi(height * _ts))
	var centre := _px(at)
	var baseline := centre.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	_pen.draw_string(font, Vector2(centre.x - 50.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, font_size, _faded(color))
