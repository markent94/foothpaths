class_name Prop
extends Sketch
## One thing standing in the valley, drawn around the middle of its tile. It is only redrawn when it
## changes, except for fires and lit beacons, which flicker, and doors, which swing.

const BERRY_SPOTS: Array[Vector2] = [Vector2(-0.2, -0.26), Vector2(0.16, -0.34), Vector2(0.24, -0.04), Vector2(-0.08, 0.0)]
const BOULDERS := [
	[Vector2(-0.46, 0.2), Vector2(-0.36, -0.2), Vector2(-0.08, -0.34), Vector2(0.14, -0.04), Vector2(0.08, 0.26)],
	[Vector2(0.02, 0.28), Vector2(0.1, -0.08), Vector2(0.34, -0.18), Vector2(0.48, 0.08), Vector2(0.38, 0.28)],
	[Vector2(-0.16, -0.16), Vector2(-0.02, -0.56), Vector2(0.24, -0.5), Vector2(0.32, -0.2), Vector2(0.1, -0.04)],
]

const PINES := 12  # how many different ones there are

const TALL := 0.45  # how high a wall stands
const HALF := 0.1  # how thick it is, to either side of its middle line

static var _pines := {}  # which one -> its triangles

var thing: Thing
var _vary: float  # 0..1, different for every tile
var _jolt := 0.0
var _time := 0.0


func _init(of: Thing) -> void:
	thing = of
	position = thing.centre() * T
	_vary = fposmod(sin(thing.tile.x * 12.9898 + thing.tile.y * 78.233) * 43758.5453, 1.0)
	set_process(_is_lively())


func _is_lively() -> bool:
	return thing.kind in [World.Kind.FIRE, World.Kind.DOOR] or thing.is_lit


## Shakes it, as a blow lands.
func jolt() -> void:
	_jolt = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	rotation = sin(_jolt * 20.0) * 0.07 * _jolt
	if _is_lively():
		queue_redraw()
	elif _jolt == 0.0:
		set_process(false)


func _draw() -> void:
	match thing.kind:
		World.Kind.TREE:
			_draw_tree()
		World.Kind.BUSH:
			_shadow(0.5)
			for spot: Array in [[Vector2(-0.22, -0.06), 0.28], [Vector2(0.22, -0.06), 0.28], [Vector2(0.0, -0.24), 0.3]]:
				disc(spot[0], spot[1] + 0.04, Look.CANOPY_EDGE)
			for spot: Array in [[Vector2(-0.22, -0.06), 0.28], [Vector2(0.22, -0.06), 0.28], [Vector2(0.0, -0.24), 0.3]]:
				disc(spot[0], spot[1], Look.BUSH)
			for i in thing.stock:
				disc(BERRY_SPOTS[i], 0.085, Items.tint[World.Item.FOOD], Look.INK, 0.025)
		World.Kind.ROCK:
			_shadow(0.5)
			for k in ceili(thing.stock * 0.75):
				poly(PackedVector2Array(BOULDERS[k]), Look.ROCK, Look.INK)
				line(BOULDERS[k][1], BOULDERS[k][3], Look.ROCK_LIGHT, 0.04)
			for pebble: Vector2 in [Vector2(-0.3, 0.3), Vector2(0.34, 0.32), Vector2(0.02, 0.3)]:
				disc(pebble, 0.07, Look.ROCK, Look.INK, 0.02)
		World.Kind.THICKET:
			_draw_pine()
		World.Kind.STORES:
			_draw_stores()
		World.Kind.BENCH:
			_draw_bench()
		World.Kind.FIRE:
			_draw_fire()
		World.Kind.WALL:
			_draw_wall()
		World.Kind.DOOR:
			_draw_door()
		World.Kind.GAMES:
			_draw_games()
		World.Kind.DRUM:
			_draw_drum()
		World.Kind.FLOWERS:
			_draw_flowers()
		World.Kind.BEACON:
			_draw_beacon()
		World.Kind.TRUNK:
			_draw_trunk()
		World.Kind.GLOWCAP:
			_shadow(0.3)
			Icons.item(self, thing.item, Vector2(-0.34, -0.5) * T, 0.68 * T)
		_:
			if thing.item in Items.keepsakes:
				_shadow(0.5)
				Icons.item(self, thing.item, Vector2(-0.6, -0.92) * T, 1.2 * T)


func _shadow(radius: float) -> void:
	oval(Vector2(0.04, 0.16), Vector2(radius, radius * 0.42), Color(Look.INK, 0.22))


func _draw_tree() -> void:
	if thing.stock == 0:
		_shadow(0.3)
		box(-0.17, -0.1, 0.34, 0.24, Look.BARK, Look.BARK_DARK)
		oval(Vector2(0.0, -0.1), Vector2(0.2, 0.11), Look.BARK_DARK)
		oval(Vector2(0.0, -0.11), Vector2(0.16, 0.08), Look.CUT)
		return
	var tall := 0.92 + 0.25 * _vary
	var green := Look.CANOPY[int(_vary * 97.0) % Look.CANOPY.size()]
	_shadow(0.62)
	poly(PackedVector2Array([Vector2(-0.16, 0.14), Vector2(-0.1, -0.8 * tall), Vector2(0.1, -0.8 * tall), Vector2(0.16, 0.14)]), Look.BARK, Look.BARK_DARK)
	# A deeper notch for every piece taken.
	for cut in World.YIELD[World.Kind.TREE] - thing.stock:
		poly(PackedVector2Array([Vector2(0.15, -0.06), Vector2(0.02 - cut * 0.08, -0.12), Vector2(0.15, -0.2)]), Look.CUT)
	var leaves := [[Vector2(-0.38, -0.92), 0.4], [Vector2(0.38, -0.9), 0.4], [Vector2(0.0, -1.38), 0.46], [Vector2(0.0, -0.86), 0.42]]
	for clump: Array in leaves:
		disc(clump[0] * tall, clump[1] * tall + 0.05, Look.CANOPY_EDGE)
	for clump: Array in leaves:
		disc(clump[0] * tall, clump[1] * tall, green)
	for shine: Array in [[Vector2(-0.14, -1.52), 0.17], [Vector2(-0.48, -1.02), 0.13], [Vector2(0.3, -1.0), 0.12]]:
		disc(shine[0] * tall, shine[1], green.lightened(0.16))


# The woods show hundreds of pines at once. So each is one single shape, and they all share a few ready-made ones.
func _draw_pine() -> void:
	var which := int(_vary * PINES)
	if not _pines.has(which):
		_pines[which] = _grow_pine((which + 0.5) / PINES)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _pines[which][0], _pines[which][1], _pines[which][2])


# The triangles of a pine, as [indices, points, colors].
static func _grow_pine(vary: float) -> Array:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var tall := 1.5 + 0.7 * vary
	var lean := (vary - 0.5) * 0.24
	var green := Look.PINE.lerp(Look.PINE_DEEP, vary)
	var edge := Look.PINE_DEEP.darkened(0.3)
	for k in 20:  # its shadow
		for reach: Vector2 in [Vector2.ZERO, Vector2.from_angle(k * TAU / 20.0), Vector2.from_angle((k + 1) * TAU / 20.0)]:
			points.append((Vector2(0.04, 0.16) + reach * Vector2(0.55, 0.231)) * T)
			colors.append(Color(Look.INK, 0.22))
	for corner: Vector2 in [Vector2(-0.08, -0.25), Vector2(0.08, -0.25), Vector2(0.08, 0.1), Vector2(-0.08, -0.25), Vector2(0.08, 0.1), Vector2(-0.08, 0.1)]:
		points.append(corner * T)
		colors.append(Look.BARK_DARK)
	for tier in 3:
		var foot := -0.12 - tier * tall * 0.26
		var half := 0.62 - tier * 0.14
		_add_bough(points, colors, [Vector2(-half, foot) * T, Vector2(lean * (tier + 1) * 0.5, foot - tall * 0.5) * T, Vector2(half, foot) * T], green, edge)
	return [PackedInt32Array(range(points.size())), points, colors]


# A green triangle with a dark outline that fades out over a pixel, so that it looks smooth.
static func _add_bough(points: PackedVector2Array, colors: PackedColorArray, corners: Array[Vector2], green: Color, edge: Color) -> void:
	var a := corners[1].distance_to(corners[2])
	var b := corners[2].distance_to(corners[0])
	var c := corners[0].distance_to(corners[1])
	var middle := (corners[0] * a + corners[1] * b + corners[2] * c) / (a + b + c)
	var deep := absf((corners[1] - corners[0]).cross(corners[2] - corners[0])) / (a + b + c)  # from there to every side
	var rings := [[1.2, Color(edge, 0.0)], [0.2, edge], [-0.2, edge], [-1.2, green]]  # how many pixels further out each one is
	var outer: Array = []
	var shade := edge
	for ring: Array in rings:
		var inner := corners.map(func(corner: Vector2) -> Vector2: return middle + (corner - middle) * (1.0 + ring[0] / deep))
		for k in 3 if not outer.is_empty() else 0:
			var next := (k + 1) % 3
			points.append_array(PackedVector2Array([outer[k], outer[next], inner[k], inner[k], outer[next], inner[next]]))
			colors.append_array(PackedColorArray([shade, shade, ring[1], ring[1], shade, ring[1]]))
		outer = inner
		shade = ring[1]
	points.append_array(PackedVector2Array(outer))
	colors.append_array(PackedColorArray([green, green, green]))


func _draw_stores() -> void:
	_shadow(0.8)
	line(Vector2(0.5, 0.2), Vector2(0.5, -1.35), Look.BARK_DARK, 0.08)
	poly(PackedVector2Array([Vector2(0.5, -1.35), Vector2(1.02, -1.18), Vector2(0.5, -1.0)]), Look.BLAZE, Look.INK, 0.03)
	box(-0.58, -0.62, 0.56, 0.5, Look.TIMBER, Look.INK)
	line(Vector2(-0.58, -0.62), Vector2(-0.02, -0.12), Look.LOG_DARK, 0.04)
	box(-0.5, -0.24, 0.98, 0.58, Look.LOG, Look.INK)
	for x: float in [-0.18, 0.16]:
		line(Vector2(x, -0.24), Vector2(x, 0.34), Look.LOG_DARK, 0.04)
	box(0.08, -0.56, 0.36, 0.34, Look.TIMBER, Look.INK)
	disc(Vector2(0.26, -0.56), 0.11, Items.tint[World.Item.FOOD], Look.INK, 0.025)


# A bench with a hammer and a saw on it, and shavings underneath.
func _draw_bench() -> void:
	_shadow(0.66)
	for x: float in [-0.52, 0.38]:
		box(x, 0.0, 0.14, 0.32, Look.LOG_DARK, Look.INK, 0.03)
	for shaving: Vector2 in [Vector2(-0.16, 0.24), Vector2(0.06, 0.3), Vector2(0.2, 0.2)]:
		disc(shaving, 0.05, Look.CUT)
	box(-0.6, -0.46, 1.2, 0.4, Look.TIMBER, Look.INK)
	box(-0.6, -0.06, 1.2, 0.14, Look.LOG, Look.INK)
	line(Vector2(-0.46, -0.14), Vector2(-0.26, -0.32), Look.BARK_DARK, 0.06)
	poly(PackedVector2Array([Vector2(-0.38, -0.34), Vector2(-0.28, -0.42), Vector2(-0.12, -0.28), Vector2(-0.2, -0.2)]), Look.STEEL, Look.INK, 0.025)
	poly(PackedVector2Array([Vector2(0.0, -0.18), Vector2(0.36, -0.38), Vector2(0.42, -0.24), Vector2(0.04, -0.12)]), Look.STEEL, Look.INK, 0.025)
	box(0.36, -0.4, 0.14, 0.2, Look.BARK, Look.INK, 0.025)


# A piece of thin wall, seen from above and a little from the south: its top, and below that the side facing you. It
# reaches to the edge of its tile wherever the wall goes on.
func _draw_wall() -> void:
	var goes_on := func(side: int) -> bool: return thing.joins & (1 << side) != 0
	var left := -0.5 if goes_on.call(0) else -HALF
	var right := 0.5 if goes_on.call(1) else HALF
	var back := -HALF - TALL
	var front := HALF - TALL
	box(left, front, right - left, TALL, Look.PLASTER if thing.is_indoors else Look.LOG)
	if not thing.is_indoors:
		for k in [1, 2]:
			line(Vector2(left, front + TALL * k / 3.0), Vector2(right, front + TALL * k / 3.0), Look.LOG_DARK, 0.03)
	if thing.is_festive:
		_draw_bunting(left, right)
	line(Vector2(left, HALF), Vector2(right, HALF), Look.INK)
	box(left, back, right - left, HALF * 2.0, Look.WALL_TOP)
	for end: Array in [[goes_on.call(2), back, -0.5 - TALL], [goes_on.call(3), front, 0.5 - TALL]]:
		if end[0]:
			box(-HALF, minf(end[1], end[2]), HALF * 2.0, absf(end[2] - end[1]), Look.WALL_TOP)
			for x: float in [-HALF, HALF]:
				line(Vector2(x, end[1]), Vector2(x, end[2]), Look.INK)
			line(Vector2(left, end[1]), Vector2(-HALF, end[1]), Look.INK)
			line(Vector2(HALF, end[1]), Vector2(right, end[1]), Look.INK)
		else:
			line(Vector2(left, end[1]), Vector2(right, end[1]), Look.INK)
	for end: Array in [[goes_on.call(0), left], [goes_on.call(1), right]]:
		if not end[0]:
			line(Vector2(end[1], back), Vector2(end[1], front if goes_on.call(3) else HALF), Look.INK)
	if thing.lamp:
		box(-0.035, -0.33, 0.07, 0.1, Look.BARK_DARK)
		box(-0.09, -0.25, 0.18, 0.22, Look.BLAZE, Look.INK, 0.03)
		disc(Vector2(0.0, -0.14), 0.045, Color.WHITE)


# Little flags on a string, all along the far wall of a rec room.
func _draw_bunting(left: float, right: float) -> void:
	var top := HALF - TALL + 0.07
	for k in 4:
		var x := -0.5 + k * 0.25
		if x >= left and x + 0.25 <= right:
			poly(PackedVector2Array([Vector2(x + 0.03, top), Vector2(x + 0.22, top), Vector2(x + 0.125, top + 0.2)]), Look.COATS[[1, 0, 3, 5][k]], Look.INK, 0.02)
	line(Vector2(left, top), Vector2(right, top), Look.INK, 0.025)


# A door that swings open on its left side, or on its far side in a wall that runs away from you.
func _draw_door() -> void:
	var long := lerpf(1.0, 0.14, thing.ajar)
	if thing.joins & 3 != 0 or thing.joins == 0:
		box(-0.5, HALF - TALL, long, TALL, Look.TIMBER, Look.INK)
		for k in [1, 2, 3]:
			line(Vector2(-0.5 + long * k / 4.0, HALF - TALL), Vector2(-0.5 + long * k / 4.0, HALF), Look.LOG_DARK, 0.025)
		if thing.ajar < 0.5:
			disc(Vector2(-0.5 + long * 0.86, HALF - TALL * 0.45), 0.045, Look.BLAZE, Look.INK, 0.02)
		box(-0.5, -HALF - TALL, long, HALF * 2.0, Look.WALL_TOP.lightened(0.15), Look.INK)
	else:
		box(-HALF, -0.5 - TALL, HALF * 2.0, long, Look.WALL_TOP.lightened(0.15), Look.INK)
		box(-HALF, -0.5 - TALL + long, HALF * 2.0, TALL, Look.TIMBER, Look.INK)


# A low table with a checkerboard, a game half played, and a log to sit on at every side.
func _draw_games() -> void:
	_draw_stools()
	_shadow(0.56)
	for x: float in [-0.36, 0.26]:
		box(x, -0.04, 0.1, 0.24, Look.LOG_DARK, Look.INK, 0.025)
	box(-0.44, -0.46, 0.88, 0.44, Look.TIMBER, Look.INK)
	box(-0.44, -0.02, 0.88, 0.1, Look.LOG, Look.INK)
	box(-0.25, -0.43, 0.5, 0.38, Look.CREAM, Look.INK, 0.03)
	for k in 20:
		@warning_ignore("integer_division")
		var row := k / 5
		if (k % 5 + row) % 2 == 0:
			box(-0.25 + k % 5 * 0.1, -0.43 + row * 0.095, 0.1, 0.095, Look.BARK)
	for piece: Array in [[Vector2(-0.2, -0.38), Look.RUG], [Vector2(0.0, -0.29), Look.RUG], [Vector2(0.2, -0.19), Look.INK], [Vector2(-0.1, -0.1), Look.INK]]:
		disc(piece[0], 0.045, piece[1])


func _draw_drum() -> void:
	_draw_stools()
	_shadow(0.42)
	poly(PackedVector2Array([Vector2(-0.32, -0.4), Vector2(-0.26, 0.14), Vector2(0.0, 0.2), Vector2(0.26, 0.14), Vector2(0.32, -0.4)]), Look.RUG, Look.INK)
	for k in 4:
		var x := -0.3 + k * 0.15
		line(Vector2(x, -0.3), Vector2(x + 0.075, 0.12), Look.CREAM, 0.03)
		line(Vector2(x + 0.075, 0.12), Vector2(x + 0.15, -0.3), Look.CREAM, 0.03)
	oval(Vector2(0.0, -0.4), Vector2(0.36, 0.18), Look.INK)
	oval(Vector2(0.0, -0.4), Vector2(0.32, 0.145), Look.CREAM)


func _draw_flowers() -> void:
	_shadow(0.58)
	box(-0.48, -0.2, 0.96, 0.42, Look.BARK_DARK, Look.INK)
	box(-0.48, 0.14, 0.96, 0.14, Look.LOG, Look.INK)
	for k in 8:
		var foot := Vector2(-0.38 + k * 0.108, -0.06 + (k % 2) * 0.14)
		var head := foot + Vector2(0.0, -0.26 - 0.08 * sin(k * 2.3 + _vary * 6.0))
		line(foot, head, Look.CANOPY_EDGE, 0.035)
		disc(foot + Vector2(0.04, -0.07), 0.05, Look.BUSH)
		for petal in 5:
			disc(head + Vector2.from_angle(petal * TAU / 5.0) * 0.055, 0.045, Look.COATS[[1, 5, 4, 6][k % 4]])
		disc(head, 0.035, Look.BLAZE)


func _draw_stools() -> void:
	for at in Evenings.SEATS:
		box(at.x - 0.15, at.y - 0.1, 0.3, 0.16, Look.BARK, Look.BARK_DARK, 0.03)
		oval(at + Vector2(0.0, -0.1), Vector2(0.16, 0.08), Look.CUT)


func _draw_fire() -> void:
	oval(Vector2(0.0, 0.1), Vector2(0.48, 0.28), Color(Look.INK, 0.3))
	for k in 9:
		disc(Vector2.from_angle(k * TAU / 9.0) * Vector2(0.42, 0.26) + Vector2(0.0, 0.1), 0.1, Look.ROCK, Look.INK, 0.025)
	line(Vector2(-0.24, 0.18), Vector2(0.22, -0.02), Look.BARK_DARK, 0.12)
	line(Vector2(0.24, 0.18), Vector2(-0.22, -0.02), Look.BARK, 0.12)
	for k in thing.stock:
		line(Vector2(-0.2 + k * 0.08, 0.14), Vector2(-0.16 + k * 0.08, 0.0), Look.LOG, 0.07)
	_draw_flames(Vector2.ZERO, 1.0)


func _draw_trunk() -> void:
	_shadow(0.6)
	box(-0.46, -0.3, 0.92, 0.52, Look.LOG, Look.INK)
	if thing.stock > 0:
		poly(PackedVector2Array([Vector2(-0.48, -0.28), Vector2(-0.42, -0.56), Vector2(0.42, -0.56), Vector2(0.48, -0.28)]), Look.TIMBER, Look.INK)
	else:  # the lid is thrown back
		box(-0.48, -0.78, 0.96, 0.34, Look.LOG_DARK, Look.INK)
		box(-0.42, -0.44, 0.84, 0.18, Look.INK)
	for x: float in [-0.28, 0.2]:
		box(x, -0.28, 0.08, 0.48, Look.STEEL.darkened(0.4))
	box(-0.07, -0.34, 0.14, 0.16, Look.BLAZE, Look.INK, 0.03)


# A tower of old stones with an iron basket on top.
func _draw_beacon() -> void:
	oval(Vector2(0.06, 0.34), Vector2(0.78, 0.3), Color(Look.INK, 0.26))
	poly(PackedVector2Array([Vector2(-0.52, 0.42), Vector2(-0.34, -1.1), Vector2(0.34, -1.1), Vector2(0.52, 0.42)]), Look.ROCK, Look.INK)
	for row in 5:
		var y := 0.14 - row * 0.28
		var half := 0.49 - row * 0.035
		line(Vector2(-half, y), Vector2(half, y), Look.ROCK.darkened(0.35), 0.03)
		for k in 2:
			var x := -half + half * (0.55 + k * 0.8 + 0.3 * (row % 2))
			line(Vector2(x, y), Vector2(x, y + 0.28), Look.ROCK.darkened(0.35), 0.03)
	poly(PackedVector2Array([Vector2(-0.44, -1.1), Vector2(-0.44, -1.24), Vector2(0.44, -1.24), Vector2(0.44, -1.1)]), Look.ROCK_LIGHT, Look.INK)
	for moss: Vector2 in [Vector2(-0.42, 0.3), Vector2(-0.26, 0.38), Vector2(0.4, 0.34), Vector2(0.3, -0.2)]:
		disc(moss, 0.09, Look.PINE)
	line(Vector2(-0.26, -1.36), Vector2(0.24, -1.5), Look.BARK_DARK if not thing.is_lit else Look.LOG, 0.1)
	line(Vector2(0.26, -1.36), Vector2(-0.24, -1.5), Look.BARK_DARK if not thing.is_lit else Look.LOG, 0.1)
	_draw_flames(Vector2(0.0, -1.42), 1.5)
	for bar: Array in [[-0.34, -0.44], [0.0, 0.0], [0.34, 0.44]]:
		line(Vector2(bar[0], -1.24), Vector2(bar[1], -1.58), Look.INK, 0.05)
	line(Vector2(-0.44, -1.56), Vector2(0.44, -1.56), Look.INK, 0.06)


# Flames that stand on a point, as high as it glows.
func _draw_flames(foot: Vector2, size: float) -> void:
	if thing.glow <= 0.0:
		return
	var sway := sin(_time * 9.0) * 0.05
	var tall := 0.9 * thing.glow
	draw_set_transform(foot * T, 0.0, Vector2(size, size))
	poly(PackedVector2Array([Vector2(-0.24, 0.08), Vector2(-0.2, -tall * 0.5), Vector2(-0.1, -tall * 0.34), Vector2(sway, -tall), Vector2(0.12, -tall * 0.4), Vector2(0.2, -tall * 0.55 + sway), Vector2(0.25, 0.08)]), Look.FLAME)
	poly(PackedVector2Array([Vector2(-0.13, 0.08), Vector2(-sway, -tall * 0.55), Vector2(0.14, 0.08)]), Look.BLAZE)
	for k in 4:
		var rise := fposmod(_time * 0.7 + k * 0.25, 1.0)
		disc(Vector2(sin(_time * 2.0 + k * 2.0) * 0.2, -0.3 - rise * 1.3), 0.03, Color(Look.BLAZE, (1.0 - rise) * thing.glow))
	draw_set_transform(Vector2.ZERO)
