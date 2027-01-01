class_name Prop
extends Sketch
## One thing standing in the valley, drawn around the middle of its tile. It is only redrawn when it
## changes, except for fires, which flicker.

const BERRY_SPOTS: Array[Vector2] = [Vector2(-0.2, -0.26), Vector2(0.16, -0.34), Vector2(0.24, -0.04), Vector2(-0.08, 0.0)]
const BOULDERS := [
	[Vector2(-0.46, 0.2), Vector2(-0.36, -0.2), Vector2(-0.08, -0.34), Vector2(0.14, -0.04), Vector2(0.08, 0.26)],
	[Vector2(0.02, 0.28), Vector2(0.1, -0.08), Vector2(0.34, -0.18), Vector2(0.48, 0.08), Vector2(0.38, 0.28)],
	[Vector2(-0.16, -0.16), Vector2(-0.02, -0.56), Vector2(0.24, -0.5), Vector2(0.32, -0.2), Vector2(0.1, -0.04)],
]

var thing: World.Thing
var _world: World
var _vary: float  # 0..1, different for every tile
var _jolt := 0.0
var _time := 0.0


func _init(of: World.Thing, world: World) -> void:
	thing = of
	_world = world
	position = thing.centre() * T
	_vary = fposmod(sin(thing.tile.x * 12.9898 + thing.tile.y * 78.233) * 43758.5453, 1.0)
	set_process(thing.kind == World.Kind.FIRE)


## Shakes it, as a blow lands.
func jolt() -> void:
	_jolt = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	rotation = sin(_jolt * 20.0) * 0.07 * _jolt
	if thing.kind == World.Kind.FIRE:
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
				disc(BERRY_SPOTS[i], 0.085, Look.ITEM_COLORS[World.Item.FOOD], Look.INK, 0.025)
		World.Kind.ROCK:
			_shadow(0.5)
			for k in ceili(thing.stock * 0.75):
				poly(PackedVector2Array(BOULDERS[k]), Look.ROCK, Look.INK)
				line(BOULDERS[k][1], BOULDERS[k][3], Look.ROCK_LIGHT, 0.04)
			for pebble: Vector2 in [Vector2(-0.3, 0.3), Vector2(0.34, 0.32), Vector2(0.02, 0.3)]:
				disc(pebble, 0.07, Look.ROCK, Look.INK, 0.02)
		World.Kind.THICKET:
			_draw_pine()
		World.Kind.WALL:
			_draw_wall()
		World.Kind.STORES:
			_draw_stores()
		World.Kind.FIRE:
			_draw_fire()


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


func _draw_pine() -> void:
	var tall := 1.5 + 0.7 * _vary
	var lean := (_vary - 0.5) * 0.24
	_shadow(0.55)
	box(-0.08, -0.25, 0.16, 0.35, Look.BARK_DARK)
	for tier in 3:
		var foot := -0.12 - tier * tall * 0.26
		var half := 0.62 - tier * 0.14
		poly(PackedVector2Array([Vector2(-half, foot), Vector2(lean * (tier + 1) * 0.5, foot - tall * 0.5), Vector2(half, foot)]), Look.PINE.lerp(Look.PINE_DEEP, _vary), Look.PINE_DEEP.darkened(0.3), 0.03)


# One tile of a house's wall, seen from above and a little from the south, outlined where the wall ends.
func _draw_wall() -> void:
	box(-0.5, -0.9, 1.0, 1.0, Look.WALL_TOP)
	for y: float in [-0.65, -0.4, -0.15]:
		line(Vector2(-0.5, y), Vector2(0.5, y), Color(Look.LOG_DARK, 0.8), 0.03)
	var foot := 0.1
	if not _is_wall(Vector2i.DOWN):
		foot = 0.5
		var indoors := _world.houses.any(func(h: World.House) -> bool: return Rect2i(h.tile, World.HOUSE_SIZE).has_point(thing.tile + Vector2i.DOWN))
		box(-0.5, 0.1, 1.0, 0.4, Look.PLASTER if indoors else Look.LOG)
		if not indoors:
			line(Vector2(-0.5, 0.3), Vector2(0.5, 0.3), Look.LOG_DARK, 0.03)
		line(Vector2(-0.5, 0.1), Vector2(0.5, 0.1), Look.INK, 0.04)
		line(Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Look.INK, 0.05)
	if not _is_wall(Vector2i.UP):
		line(Vector2(-0.5, -0.9), Vector2(0.5, -0.9), Look.INK, 0.05)
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		if not _is_wall(side):
			line(Vector2(side.x * 0.5, -0.9), Vector2(side.x * 0.5, foot), Look.INK, 0.05)


func _is_wall(side: Vector2i) -> bool:
	var beside: World.Thing = _world.things.get(thing.tile + side)
	return beside != null and beside.kind == World.Kind.WALL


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
	disc(Vector2(0.26, -0.56), 0.11, Look.ITEM_COLORS[World.Item.FOOD], Look.INK, 0.025)


func _draw_fire() -> void:
	oval(Vector2(0.0, 0.1), Vector2(0.48, 0.28), Color(Look.INK, 0.3))
	for k in 9:
		disc(Vector2.from_angle(k * TAU / 9.0) * Vector2(0.42, 0.26) + Vector2(0.0, 0.1), 0.1, Look.ROCK, Look.INK, 0.025)
	line(Vector2(-0.24, 0.18), Vector2(0.22, -0.02), Look.BARK_DARK, 0.12)
	line(Vector2(0.24, 0.18), Vector2(-0.22, -0.02), Look.BARK, 0.12)
	for k in thing.stock:
		line(Vector2(-0.2 + k * 0.08, 0.14), Vector2(-0.16 + k * 0.08, 0.0), Look.LOG, 0.07)
	if thing.glow <= 0.0:
		return
	var sway := sin(_time * 9.0) * 0.05
	var tall := 0.9 * thing.glow
	poly(PackedVector2Array([Vector2(-0.24, 0.08), Vector2(-0.2, -tall * 0.5), Vector2(-0.1, -tall * 0.34), Vector2(sway, -tall), Vector2(0.12, -tall * 0.4), Vector2(0.2, -tall * 0.55 + sway), Vector2(0.25, 0.08)]), Look.FLAME)
	poly(PackedVector2Array([Vector2(-0.13, 0.08), Vector2(-sway, -tall * 0.55), Vector2(0.14, 0.08)]), Look.BLAZE)
	for k in 4:
		var rise := fposmod(_time * 0.7 + k * 0.25, 1.0)
		disc(Vector2(sin(_time * 2.0 + k * 2.0) * 0.2, -0.3 - rise * 1.3), 0.03, Color(Look.BLAZE, (1.0 - rise) * thing.glow))
