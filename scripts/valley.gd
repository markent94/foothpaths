class_name Valley
extends Node2D
## The valley as you see it: layers from the ground up, the dark over them, and the camera on you.

const DAWN_SECONDS := 8.0  # how long the dark takes to lift in the morning
const MAX_LIGHTS := 32  # the size of the shader's list
const VEILED := 0.45  # how solid a tree looks while you are behind it
const CHIPS := {
	World.Kind.TREE: Look.CUT, World.Kind.ROCK: Look.ROCK_LIGHT, World.Kind.BUSH: Look.BUSH,
	World.Kind.POND: Look.WATER_LIGHT, World.Kind.FIRE: Look.BLAZE, World.Kind.STORES: Look.CREAM_DIM,
	World.Kind.BENCH: Look.CUT, World.Kind.BEACON: Look.BLAZE, World.Kind.GLOWCAP: Look.GLOW,
}  # everything you set down gives chips of wood

var overlay: Overlay

var _world: World
var _standing := Node2D.new()
var _night := ColorRect.new()
var _camera := Camera2D.new()
var _props := {}  # Thing -> Prop
var _veiled: Array[Prop] = []
var _figures := {}  # Person -> Figure
var _time := 0.0


func _init(world: World) -> void:
	_world = world
	overlay = Overlay.new(world)
	_standing.y_sort_enabled = true
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://shaders/night.gdshader")
	sheet.set_shader_parameter("sheet", Vector2(World.W, World.H))
	sheet.set_shader_parameter("gloom", Vector2(World.GLOOM_FROM, World.GLOOM_TO))
	sheet.set_shader_parameter("dark", Look.NIGHT)
	sheet.set_shader_parameter("warm", Look.FIRELIGHT)
	_night.material = sheet
	_night.size = Vector2(World.W, World.H) * Sketch.T
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(World.W * Sketch.T)
	_camera.limit_bottom = int(World.H * Sketch.T)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 6.0
	_camera.position = world.you.pos * Sketch.T
	for layer: Node in [Ground.new(world), Trails.new(world), Floors.new(world), Beds.new(world), _standing, _night, overlay, _camera]:
		add_child(layer)
	for tile: Vector2i in world.things:
		_stand(world.things[tile])
	world.added.connect(_stand)
	world.removed.connect(_clear_away)
	world.rebuilt.connect(_redraw_walls)
	world.struck.connect(_on_struck)
	world.regrown.connect(func(thing: Thing) -> void: _props[thing].queue_redraw())


func _process(delta: float) -> void:
	_time += delta
	_camera.position = _world.you.pos * Sketch.T
	var people := _world.helpers + [_world.you]
	if _world.lost != null:
		people.append(_world.lost)
	for p: Person in people:
		if not _figures.has(p):
			_figures[p] = Figure.new(p, _world)
			_standing.add_child(_figures[p])
	_veil_what_hides_you()
	_fall_dark()


func _stand(thing: Thing) -> void:
	if thing.kind in [World.Kind.POND, World.Kind.BED]:
		return  # these lie on the ground
	_props[thing] = Prop.new(thing)
	_standing.add_child(_props[thing])


func _clear_away(thing: Thing) -> void:
	if _props.has(thing):
		_props[thing].queue_free()
		_props.erase(thing)


# A wall looks different once there is another one beside it, or a room behind it.
func _redraw_walls() -> void:
	for piece in _world.rooms.pieces:
		_props[piece].queue_redraw()


# Trees just south of you would cover you, so they turn see-through.
func _veil_what_hides_you() -> void:
	for prop in _veiled:
		prop.modulate.a = 1.0
	_veiled.clear()
	var here := Vector2i(_world.you.pos.floor())
	for y in range(here.y, here.y + 3):
		for x in range(here.x - 1, here.x + 2):
			var thing: Thing = _world.things.get(Vector2i(x, y))
			if thing == null or not thing.kind in [World.Kind.TREE, World.Kind.THICKET]:
				continue
			var apart := thing.centre() - _world.you.pos
			if absf(apart.x) < 0.75 and apart.y > 0.1:
				_props[thing].modulate.a = VEILED
				_veiled.append(_props[thing])


func _on_struck(thing: Thing) -> void:
	if _props.has(thing):
		_props[thing].jolt()
	var chips := CPUParticles2D.new()
	chips.position = (thing.centre() + Vector2(0.0, -0.2)) * Sketch.T
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.amount = 7
	chips.lifetime = 0.5
	chips.direction = Vector2.UP
	chips.spread = 70.0
	chips.gravity = Vector2(0.0, 420.0)
	chips.initial_velocity_min = 70.0
	chips.initial_velocity_max = 150.0
	chips.scale_amount_min = 3.0
	chips.scale_amount_max = 6.0
	chips.color = CHIPS.get(thing.kind, Look.CUT)
	chips.finished.connect(chips.queue_free)
	add_child(chips)
	move_child(chips, _night.get_index())
	chips.emitting = true


# How dark it is out in the meadow: 0 by day, rising through dusk to 1, and lifting again in the morning.
func _darkness() -> float:
	match _world.phase():
		World.Phase.NIGHT:
			return 1.0
		World.Phase.DUSK:
			return 1.0 - _world.phase_left() / World.DUSK_SECONDS
	if _world.day() == 1:
		return 0.0
	var morning := World.DAY_SECONDS + World.DUSK_SECONDS - _world.phase_left()
	return maxf(0.0, 1.0 - morning / DAWN_SECONDS)


func _fall_dark() -> void:
	var pools := PackedVector4Array()
	var closest := _world.lights.duplicate()
	if closest.size() > MAX_LIGHTS:
		var you := _world.you.pos
		closest.sort_custom(func(a: Vector3, b: Vector3) -> bool: return you.distance_to(Vector2(a.x, a.y)) - a.z < you.distance_to(Vector2(b.x, b.y)) - b.z)
		closest.resize(MAX_LIGHTS)
	for l: Vector3 in closest:
		pools.append(Vector4(l.x, l.y, l.z + (sin(_time * 7.0 + l.x) + sin(_time * 11.3)) * 0.05, 1.0))
	var sheet: ShaderMaterial = _night.material
	sheet.set_shader_parameter("light_count", pools.size())
	pools.resize(MAX_LIGHTS)
	sheet.set_shader_parameter("lights", pools)
	sheet.set_shader_parameter("depth", _darkness())
