extends Control
## Glue between the simulation and the screen: owns the game, the player's current mode and the tick loop.

const REFRESH_EVERY := 0.25
const RATE_WINDOW := 30.0
const FIRST_MAP_SEED := 7

var _sim: Sim
var _selected: Sim.Settler  # the settler whose routine is being set, if any
var _placing := -1  # the Sim.Kind being placed, or -1
var _speed := 1
var _resume_speed := 1
var _backlog := 0.0  # simulation time still owed
var _refresh_in := 0.0
var _samples: Array[Dictionary] = []  # recent {t, tally, used} readings, for per-minute rates
var _crew_shown := ""  # what the settler list was last built from
var _header := HeaderBar.new()
var _map := MapView.new()
var _panel := SidePanel.new()


func _ready() -> void:
	theme = Look.theme()
	var rows := VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.add_theme_constant_override("separation", 0)
	add_child(rows)
	rows.add_child(_header)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(body)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_map)
	body.add_child(_panel)

	_header.speed_chosen.connect(_on_speed_chosen)
	_header.new_map_requested.connect(func() -> void: _start(randi()))
	_map.clicked.connect(_on_map_clicked)
	_map.cancelled.connect(_cancel)
	_panel.build_chosen.connect(_on_build_chosen)
	_panel.settler_chosen.connect(_on_settler_chosen)
	_panel.stop_removed.connect(_on_stop_removed)
	_panel.routine_cleared.connect(_on_routine_cleared)
	_panel.take_chosen.connect(_on_take_chosen)
	_start(FIRST_MAP_SEED)


func _process(delta: float) -> void:
	_backlog += minf(delta, 0.1) * _speed
	var steps := 0
	while _backlog >= Sim.STEP and steps < 30:
		_sim.step(Sim.STEP)
		_backlog -= Sim.STEP
		steps += 1
	if _backlog > Sim.STEP:
		_backlog = 0.0  # too far behind to catch up; drop the debt rather than spiral
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		_cancel()
	elif key.keycode == KEY_SPACE:
		_on_speed_chosen(0 if _speed > 0 else _resume_speed)


func _start(map_seed: int) -> void:
	_sim = Sim.new(map_seed)
	_selected = null
	_placing = -1
	_samples.clear()
	_crew_shown = ""
	_map.show_sim(_sim)
	_refresh()


# Brings the header, panel and map in step with the simulation and the player's mode.
func _refresh() -> void:
	_refresh_in = REFRESH_EVERY
	if _samples.is_empty() or _sim.time - _samples[-1]["t"] >= 1.0:
		_samples.append({"t": _sim.time, "tally": _sim.tally.duplicate(), "used": _sim.used.duplicate()})
	while _samples.size() > 1 and _sim.time - _samples[0]["t"] > RATE_WINDOW:
		_samples.pop_front()
	if _placing >= 0 and not _sim.can_afford(_placing):
		_placing = -1
	var crew := _crew_signature()
	if crew != _crew_shown:
		_crew_shown = crew
		_panel.rebuild_crew(_sim, _selected)
	_header.show_state(_sim, _rates(), _speed)
	_panel.show_state(_sim, _placing)
	_map.selected = _selected
	_map.placing = _placing
	if _placing >= 0:
		var label: String = Sim.LABELS[_placing]
		var spot := "clear ground for the room and the step at its door" if _map.placing == Sim.Kind.HOUSE else "an empty spot"
		_map.banner = "Placing a %s. Click %s, or press Esc to cancel." % [label.to_lower(), spot]
	elif _selected != null:
		_map.banner = "Setting %s's routine. Click places in visiting order, then press Esc." % _selected.name
	elif _sim.settlers[-1].arriving:
		_map.banner = "%s has seen your light and is coming to stay. %s" % [_sim.settlers[-1].name, _sim.settlers[-1].knack_text()]
	elif _sim.phase() == Sim.Phase.DUSK and not _sim.beacon.done:
		_map.banner = "Dusk. Everyone whose way is not lit is heading home."
	else:
		_map.banner = ""


# Everything the settler list is built from; when this changes the list is rebuilt.
func _crew_signature() -> String:
	var parts := PackedStringArray([str(_sim.settlers.size())])
	if _selected != null:
		parts.append("%d:%s" % [_selected.id, _sim.route_lit(_selected)])
		for i in _selected.routine.size():
			parts.append("%d:%d:%s" % [_selected.routine[i].place.id, _selected.routine[i].take, "|".join(_sim.stop_plan(_selected, i))])
	return ",".join(parts)


# Items per minute into the stockpile over the last half minute, by Sim.Item, net of what settlers ate and drank.
func _rates() -> Array:
	var then: Dictionary = _samples[0]
	var span: float = _sim.time - then["t"]
	var rates := []
	for item in Sim.ITEM_NAMES.size():
		if span < 5.0:
			rates.append(null)
			continue
		var net: int = _sim.tally[item] - then["tally"][item] - (_sim.used[item] - then["used"][item])
		rates.append(roundi(net / span * 60.0))
	return rates


func _cancel() -> void:
	if _placing >= 0:
		_placing = -1
	else:
		_selected = null
	_refresh()


func _on_speed_chosen(speed: int) -> void:
	if speed > 0:
		_resume_speed = speed
	_speed = speed
	_refresh()


func _on_map_clicked(at: Vector2) -> void:
	if _placing >= 0:
		if _sim.build(_placing, floori(at.x), floori(at.y)) != null:
			_placing = -1
	else:
		# While a routine is being set, places win over the settlers standing around them.
		var place := _sim.place_near(at, 0.75)
		var who := _sim.settler_near(at, 0.9)
		if _selected == null:
			_selected = who
		elif place != null and _sim.can_stop(place):
			_sim.add_stop(_selected, place)
		elif who != null and who != _selected:
			_selected = who
		elif place == null and who == null:
			_selected = null
	_refresh()


func _on_build_chosen(kind: int) -> void:
	_placing = -1 if _placing == kind else kind
	_selected = null
	_refresh()


func _on_settler_chosen(settler: Sim.Settler) -> void:
	_selected = null if _selected == settler else settler
	_placing = -1
	_refresh()


# The routine controls belong to the selected settler. A press can still arrive just after the
# selection was cleared (Esc with the take-along menu open), so each handler checks for one.
func _on_stop_removed(index: int) -> void:
	if _selected != null:
		_sim.remove_stop(_selected, index)
		_refresh()


func _on_routine_cleared() -> void:
	if _selected != null:
		_sim.clear_routine(_selected)
		_refresh()


func _on_take_chosen(index: int, item: int) -> void:
	if _selected != null:
		_sim.set_take(_selected, index, item)
		_refresh()
