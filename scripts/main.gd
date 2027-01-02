extends Node
## Glue between the valley's rules and the screen: reads the keys and the mouse, and keeps time.

const STEP := 1.0 / 30.0
const AIM_SECONDS := 3.0  # how long the mouse means what it is on after you move it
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
var _mouse := Vector2.ZERO  # on the screen
var _aim_left := 0.0
var _clicking := false  # the left button went down on something you use, and is still down
var _clearing := -1  # what the right button goes on taking back while it is down, as an Item, or -1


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
	_point(delta)
	_world.using = Input.is_physical_key_pressed(KEY_E) or _clicking
	if _is_running():
		_run(delta)
	_hud.show_state(_paused, delta)


func _is_running() -> bool:
	return not _paused and not _hud.bench.visible and not _start.visible


# Keeps up with where the mouse is, and with the buttons that are held down.
func _point(delta: float) -> void:
	var building := _world.building
	_aim_left -= delta
	building.aim = _valley.get_canvas_transform().affine_inverse() * _mouse / Sketch.T
	building.is_aiming = _aim_left > 0.0
	_clicking = _clicking and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		building.let_go(_world)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_clearing = -1
	elif _clearing >= 0 and _is_running():
		building.take_back(_world, _clearing)


func _run(delta: float) -> void:
	if _world.you.doing != World.Doing.ASLEEP:
		_world.step(minf(delta, 0.05))
		return
	_backlog += minf(delta, 0.05) * SLEEP_RUSH
	while _backlog >= STEP:
		_backlog -= STEP
		if _world.you.doing == World.Doing.ASLEEP:
			_world.step(STEP)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
		_aim_left = AIM_SECONDS


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		_press_button(button.button_index)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _start.visible:
		_start.press(key.physical_keycode)
	elif _hud.bench.visible:
		_press_at_bench(key.physical_keycode)
	elif key.physical_keycode == KEY_E and not _paused:
		_world.use()
	elif key.physical_keycode == KEY_ESCAPE and _world.building.is_drawing(_world):
		_world.building.corner = Building.NOWHERE
	elif key.physical_keycode == KEY_ESCAPE:
		_paused = not _paused
	elif key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + World.SLOTS:
		_world.hand = key.physical_keycode - KEY_1


# The mouse, anywhere but on a panel.
func _press_button(button: MouseButton) -> void:
	if button == MOUSE_BUTTON_WHEEL_UP:
		_world.hand = posmod(_world.hand - 1, World.SLOTS)
	elif button == MOUSE_BUTTON_WHEEL_DOWN:
		_world.hand = posmod(_world.hand + 1, World.SLOTS)
	elif _hud.bench.visible:
		_hud.bench.hide()
	elif _is_running() and button == MOUSE_BUTTON_LEFT:
		_point(0.0)
		_clicking = _world.click()
	elif _is_running() and button == MOUSE_BUTTON_RIGHT and _world.building.is_drawing(_world):
		_world.building.corner = Building.NOWHERE
	elif _is_running() and button == MOUSE_BUTTON_RIGHT:
		_point(0.0)
		_clearing = _world.building.take_back(_world)


func _on_start(woman: bool) -> void:
	_world.you.be_you(woman)
	_start.hide()
	_hud.show()


# The keys along the top row pick something to make. Closing the list, or walking off, lets time go on.
func _press_at_bench(key: Key) -> void:
	if Workbench.KEYS.has(key):
		_on_chosen(World.COSTS.keys()[Workbench.KEYS.keys().find(key)])
	elif key in [KEY_E, KEY_ESCAPE] or MOVES.has(key):
		_hud.bench.hide()


func _on_chosen(item: int) -> void:
	var problem := _world.why_not(item)
	if problem != "":
		_world.told.emit(problem)
		return
	_world.craft(item)
