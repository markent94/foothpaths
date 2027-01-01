extends Node
## Glue between the valley's rules and the screen: reads the keys, keeps time and owns what is being placed.

const STEP := 1.0 / 30.0
const SLEEP_RUSH := 24.0  # how much faster time goes by while you sleep
const MOVES := {
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
}

var _world := World.new(randi())
var _valley := Valley.new(_world)
var _hud := Hud.new(_world)
var _placing := -1  # the World.Make being placed, or -1
var _paused := false
var _backlog := 0.0  # time still owed while you sleep


func _ready() -> void:
	add_child(_valley)
	var front := CanvasLayer.new()
	front.add_child(_hud)
	add_child(front)
	_hud.make_chosen.connect(_on_make_chosen)


func _process(delta: float) -> void:
	_world.heading = Vector2.ZERO
	for key: Key in MOVES:
		if Input.is_physical_key_pressed(key):
			_world.heading += MOVES[key]
	_world.heading = _world.heading.limit_length()
	_world.using = _placing < 0 and Input.is_physical_key_pressed(KEY_E)
	if not _paused:
		_run(delta)
	_valley.overlay.placing = _placing
	_hud.show_state(_placing, _paused, delta)


func _run(delta: float) -> void:
	if _world.you.doing != World.Doing.ASLEEP:
		_world.step(minf(delta, 0.05))
		return
	_backlog += minf(delta, 0.05) * SLEEP_RUSH
	while _backlog >= STEP:
		_backlog -= STEP
		if _world.you.doing == World.Doing.ASLEEP:
			_world.step(STEP)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_E:
			if _placing < 0:
				_world.use()
			elif _world.build(_placing):
				_placing = -1
		KEY_Q:
			_world.offered += 1
		KEY_ESCAPE:
			if _placing >= 0:
				_placing = -1
			else:
				_paused = not _paused
		_:
			var slot := key.physical_keycode - KEY_1
			if World.Make.values().has(slot):
				_on_make_chosen(slot)


func _on_make_chosen(make: int) -> void:
	if _placing == make:
		_placing = -1
	elif _world.you.doing == World.Doing.ASLEEP:
		return
	elif not _world.can_make(make):
		_world.told.emit(_why_not(make))
	elif World.is_building(make):
		_placing = make
	else:
		_placing = -1
		_world.craft(make)


func _why_not(make: int) -> String:
	if make == World.Make.LANTERN and _world.lantern:
		return "You have a lantern already."
	var needs := PackedStringArray()
	for item: int in World.COSTS[make]:
		needs.append("%d %s" % [World.COSTS[make][item], World.ITEM_NAMES[item]])
	return "%s: you need %s." % [World.MAKE_NAMES[make], " and ".join(needs)]
