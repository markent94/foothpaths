class_name Start
extends ColorRect
## The first thing you see: choose who you are, with your valley waiting behind it.

signal chosen(woman: bool)


## One of the two people you can be. The one you are about to pick walks on the spot.
class Card:
	extends Control

	signal picked

	const SIZE := Vector2(210, 250)
	const SCALE := 3.0

	var is_lit := false
	var _person := Person.new()

	func _init(woman: bool, world: World) -> void:
		_person.be_you(woman)
		_person.pos = Vector2(SIZE.x * 0.5, 188.0) / Sketch.T
		var figure := Figure.new(_person, world)
		figure.scale = Vector2.ONE * SCALE
		add_child(figure)
		custom_minimum_size = SIZE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _process(_delta: float) -> void:
		_person.doing = World.Doing.WALKING if is_lit else World.Doing.STANDING
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			picked.emit()

	func _draw() -> void:
		draw_style_box(Look.flat(Look.SIGN_RAISED if is_lit else Look.SIGN_DEEP, Look.BLAZE if is_lit else Look.SIGN_DEEP, 10), Rect2(Vector2.ZERO, SIZE))
		draw_string(Look.bold(), Vector2(0, 232), "Woman" if _person.is_woman else "Man", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 20, Look.CREAM if is_lit else Look.CREAM_DIM)


var _cards := {}  # whether it is the woman -> Card


func _init(world: World) -> void:
	color = Color(Look.SIGN_DEEP, 0.45)
	theme = Look.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", Look.flat(Look.SIGN, Look.SIGN_DEEP, 14, 28))
	middle.add_child(board)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 14)
	board.add_child(lines)
	_write(lines, "Footpaths", 52, Look.BLAZE)
	_write(lines, "Who will you be?", 24, Look.CREAM)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	lines.add_child(row)
	for woman: bool in [true, false]:
		var card := Card.new(woman, world)
		card.mouse_entered.connect(_light.bind(woman))
		card.picked.connect(func() -> void: chosen.emit(woman))
		_cards[woman] = card
		row.add_child(card)
	_write(lines, "A and D to choose, E to start. Or click.", 16, Look.CREAM_DIM)
	_light(true)


func press(key: Key) -> void:
	match key:
		KEY_A, KEY_LEFT:
			_light(true)
		KEY_D, KEY_RIGHT:
			_light(false)
		KEY_E, KEY_ENTER:
			chosen.emit(_cards[true].is_lit)


func _light(woman: bool) -> void:
	for which: bool in _cards:
		_cards[which].is_lit = which == woman


func _write(lines: VBoxContainer, text: String, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Look.bold())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	lines.add_child(label)
