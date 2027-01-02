class_name Ground
extends Sketch
## The lie of the land: meadow, forest floor and pond. Nothing here changes, so it is drawn once.

var _world: World


func _init(world: World) -> void:
	_world = world


func _draw() -> void:
	draw_rect(Rect2(0, 0, World.W * T, World.H * T), Look.MEADOW)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var share := World.W * World.H / 2880.0  # so that it looks as lush on a map of any size
	for k in int(150 * share):
		var at := Vector2(rng.randf_range(0.0, World.W), rng.randf_range(0.0, World.H))
		oval(at, Vector2(rng.randf_range(0.9, 2.6), rng.randf_range(0.6, 1.5)), Color(Look.MEADOW_LIGHT if k % 2 == 0 else Look.MEADOW_DARK, 0.35))
	var edge := (World.GLOOM_FROM - 3.0) * T
	var deep_from := World.GLOOM_TO * T
	for x in range(int(edge), int(deep_from), 4):
		draw_rect(Rect2(x, 0, 4, World.H * T), Color(Look.FOREST_FLOOR, smoothstep(edge, deep_from, x)))
	draw_rect(Rect2(deep_from, 0, World.W * T - deep_from, World.H * T), Look.FOREST_FLOOR)
	var blades := {false: PackedVector2Array(), true: PackedVector2Array()}  # by whether they grow in the woods
	for k in int(1500 * share):
		var at := Vector2(rng.randf_range(0.0, World.W), rng.randf_range(0.0, World.H))
		var deep := at.x > World.GLOOM_FROM
		if k % 14 == 0 and not deep:
			_flower(at, [Color.WHITE, Look.BLAZE, Color("e79ac0")][rng.randi_range(0, 2)])
			continue
		for blade: float in [-0.07, 0.0, 0.07]:
			blades[deep].append_array([(at + Vector2(blade * 0.5, 0.0)) * T, (at + Vector2(blade, -0.14 + absf(blade) * 0.4)) * T])
	draw_multiline(blades[false], Color(Look.MEADOW_DARK.darkened(0.08), 0.8), 1.5)
	draw_multiline(blades[true], Color(Look.PINE, 0.7), 1.5)
	for layer: Array in [[0.88, Look.BANK], [0.73, Look.WATER]]:
		for tile: Vector2i in _world.things:
			if _world.things[tile].kind == World.Kind.POND:
				disc(Vector2(tile) + World.MIDDLE, layer[0], layer[1])
	for tile: Vector2i in _world.things:
		if _world.things[tile].kind == World.Kind.POND and (tile.x + tile.y * 3) % 5 == 0:
			line(Vector2(tile) + Vector2(0.2, 0.5), Vector2(tile) + Vector2(0.75, 0.5), Look.WATER_LIGHT, 0.05)


func _flower(at: Vector2, petals: Color) -> void:
	for k in 4:
		disc(at + Vector2.from_angle(k * TAU / 4.0) * 0.05, 0.045, petals)
	disc(at, 0.035, Look.FLAME)
