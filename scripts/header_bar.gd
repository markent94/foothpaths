class_name HeaderBar
extends PanelContainer
## The sign across the top: the stockpile's contents, the time of day and the game speed.

signal speed_chosen(speed: int)
signal new_map_requested

const SPEEDS: Array[int] = [0, 1, 2, 4]
const CONFIRM_SECONDS := 3.0

var _counts: Array[Label] = []
var _rates: Array[Label] = []
var _day: Label
var _until: Label
var _speed_buttons := {}  # speed -> Button
var _restart: Button
var _armed_until := 0  # ticks (msec) until which a second press of "New map" restarts


func _init() -> void:
	add_theme_stylebox_override("panel", Look.flat(Look.SIGN, Color.TRANSPARENT, 0, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	brand.add_child(_label("FOOTPATHS", 26, Look.CREAM, Look.bold()))
	brand.add_child(_label("Settlers are the conveyor belts", 12, Look.CREAM_DIM))
	row.add_child(brand)

	for item in Sim.ITEM_NAMES.size():
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 7)
		cell.add_child(ItemIcon.new(item, 22.0))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.custom_minimum_size.x = 84  # room for the longest rate, so the sign never shifts
		var count := _label("0", 19, Look.CREAM, Look.bold())
		var rate := _label("", 12, Look.CREAM_DIM)
		text.add_child(count)
		text.add_child(rate)
		cell.add_child(text)
		row.add_child(cell)
		_counts.append(count)
		_rates.append(rate)

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)

	var time_of_day := VBoxContainer.new()
	time_of_day.add_theme_constant_override("separation", 0)
	time_of_day.custom_minimum_size.x = 92
	time_of_day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_day = _label("", 17, Look.CREAM, Look.bold())
	_until = _label("", 12, Look.CREAM_DIM)
	time_of_day.add_child(_day)
	time_of_day.add_child(_until)
	row.add_child(time_of_day)

	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 4)
	speeds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for speed in SPEEDS:
		var button := Button.new()
		button.text = "Pause" if speed == 0 else "%d×" % speed
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: speed_chosen.emit(speed))
		speeds.add_child(button)
		_speed_buttons[speed] = button
	row.add_child(speeds)

	_restart = Button.new()
	_restart.text = "New map"
	_restart.custom_minimum_size.x = 104  # room for the confirmation, so the sign does not shift
	_restart.focus_mode = Control.FOCUS_NONE
	_restart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_restart.pressed.connect(_on_restart_pressed)
	row.add_child(_restart)


## Shows the stockpile, time of day and speed. `rates` holds items per minute by Sim.Item, or null while unknown.
func show_state(sim: Sim, rates: Array, speed: int) -> void:
	for item in Sim.ITEM_NAMES.size():
		_counts[item].text = str(sim.store[item])
		var rate: Variant = rates[item]
		_rates[item].text = Sim.ITEM_NAMES[item] + ("" if rate == null else " %s%d/min" % ["+" if rate > 0 else "−" if rate < 0 else "", absi(rate)])
		_rates[item].add_theme_color_override("font_color", Look.ALERT if rate != null and rate < 0 else Look.CREAM_DIM)
	var by_day := sim.phase() == Sim.Phase.DAY
	_day.text = "%s %d" % ["Day" if by_day else "Dusk" if sim.phase() == Sim.Phase.DUSK else "Night", Sim.day_of(sim.time)]
	_until.text = "%s in %s" % ["dusk" if by_day else "morning", Look.clock(sim.phase_left())]
	for s: int in _speed_buttons:
		_speed_buttons[s].set_pressed_no_signal(s == speed)


func _label(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if font != null:
		label.add_theme_font_override("font", font)
	return label


# Starting over throws the settlement away, so it takes a second press within a few seconds.
func _on_restart_pressed() -> void:
	if Time.get_ticks_msec() < _armed_until:
		_disarm()
		new_map_requested.emit()
		return
	_armed_until = Time.get_ticks_msec() + int(CONFIRM_SECONDS * 1000.0)
	_restart.text = "Start over?"
	get_tree().create_timer(CONFIRM_SECONDS + 0.1).timeout.connect(_on_confirm_timeout)


# A timer left over from an earlier press must not cancel a newer one.
func _on_confirm_timeout() -> void:
	if Time.get_ticks_msec() >= _armed_until:
		_disarm()


func _disarm() -> void:
	_armed_until = 0
	_restart.text = "New map"
