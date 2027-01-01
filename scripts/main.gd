extends Node
## Glue between the valley's rules and the screen: reads the keys and the mouse wheel, and keeps time.

const STEP := 1.0 / 30.0
const SLEEP_RUSH := 24.0  # how much faster time goes by while you sleep
const MOVES := {
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
}

var _world := World.new(randi())
var _valley := Valley.new(_world)
var _hud := Hud.new(_world)
var _start := Start.new(_world)
var _paused := false
var _backlog := 0.0  # time still owed while you sleep


func _ready() -> void:
	add_child(_valley)
	var front := CanvasLayer.new()
	front.add_child(_hud)
	front.add_child(_start)
	add_child(front)
	_hud.hide()
	_start.chosen.connect(_on_start)
	_world.bench_used.connect(_hud.bench.show)
	_hud.bench.chosen.connect(_on_chosen)


func _process(delta: float) -> void:
	_world.heading = Vector2.ZERO
	for key: Key in MOVES:
		if Input.is_physical_key_pressed(key):
			_world.heading += MOVES[key]
	_world.heading = _world.heading.limit_length()
	_world.using = Input.is_physical_key_pressed(KEY_E)
	if not _paused and not _hud.bench.visible and not _start.visible:
		_run(delta)
	_hud.show_state(_paused, delta)


func _run(delta: float) -> void:
	if _world.you.doing != World.Doing.ASLEEP:
		_world.step(minf(delta, 0.05))
		return
	_backlog += minf(delta, 0.05) * SLEEP_RUSH
	while _backlog >= STEP:
		_backlog -= STEP
		if _world.you.doing == World.Doing.ASLEEP:
			_world.step(STEP)


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_world.hand = posmod(_world.hand - 1, World.SLOTS)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_world.hand = posmod(_world.hand + 1, World.SLOTS)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _start.visible:
		_start.press(key.physical_keycode)
	elif _hud.bench.visible:
		_press_at_bench(key.physical_keycode)
	elif key.physical_keycode == KEY_E and not _paused:
		_world.use()
	elif key.physical_keycode == KEY_ESCAPE:
		_paused = not _paused
	elif key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + World.SLOTS:
		_world.hand = key.physical_keycode - KEY_1


func _on_start(woman: bool) -> void:
	_world.you.be_you(woman)
	_start.hide()
	_hud.show()


# Number keys pick something to make. Closing the list, or walking off, lets time go on.
func _press_at_bench(key: Key) -> void:
	var number := 9 if key == KEY_0 else key - KEY_1
	if number >= 0 and number < World.COSTS.size():
		_on_chosen(World.COSTS.keys()[number])
	elif key in [KEY_E, KEY_ESCAPE] or MOVES.has(key):
		_hud.bench.hide()


func _on_chosen(item: int) -> void:
	var problem := _world.why_not(item)
	if problem != "":
		_world.told.emit(problem)
		return
	_world.craft(item)
	_hud.bench.hide()
