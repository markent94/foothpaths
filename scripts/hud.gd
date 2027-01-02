class_name Hud
extends Control
## What you keep an eye on: the time of day, what to do next, how you are, what is in your pack and your stores.

const NEWS_SECONDS := 4.5
const HELD_SECONDS := 4.0  # how long it says what you took in your hand


## One slot of your pack, in the row along the bottom. The one in your hand has a bright frame.
class Slot:
	extends Control

	const SIZE := Vector2(62, 62)

	var _index: int
	var _world: World

	func _init(index: int, world: World) -> void:
		_index = index
		_world = world
		custom_minimum_size = SIZE
		mouse_filter = Control.MOUSE_FILTER_PASS
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_world.hand = _index
			accept_event()

	func _draw() -> void:
		var held := _world.hand == _index
		var inside := _world.you.pack.slots[_index]
		draw_style_box(Look.flat(Color(Look.SIGN_RAISED if held else Look.SIGN, 0.96), Look.BLAZE if held else Look.SIGN_DEEP, 8), Rect2(Vector2.ZERO, SIZE))
		draw_string(Look.bold(), Vector2(7, 17), str(_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.CREAM if held else Look.CREAM_DIM)
		if inside == Pack.EMPTY:
			return
		Icons.item(self, inside.x, Vector2(15, 14), 34.0)
		if Items.stacks(inside.x):
			draw_string_outline(Look.bold(), Vector2(0, 55), str(inside.y), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 7.0, 16, 5, Look.SIGN_DEEP)
			draw_string(Look.bold(), Vector2(0, 55), str(inside.y), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 7.0, 16, Look.CREAM)


## A row of items with how many there are of each.
class Tally:
	extends Control

	var counts := PackedInt32Array([0, 0, 0, 0])

	func _init() -> void:
		custom_minimum_size = Vector2(184, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for item in counts.size():
			Icons.item(self, item, Vector2(item * 46.0, 1.0), 18.0)
			draw_string(Look.bold(), Vector2(item * 46.0 + 21.0, 16.0), str(counts[item]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.CREAM if counts[item] > 0 else Look.CREAM_DIM)


var bench: Workbench

var _world: World
var _clock := _label("", 20, true)
var _dark_in := _label("", 14, false)
var _sun := _bar(Look.BLAZE)
var _next_title := _label("", 18, true)
var _next_text := _label("", 15, false)
var _bars := {}  # name -> ProgressBar
var _lantern_row: Control
var _store := Tally.new()
var _slots: Array[Slot] = []
var _held := _label("", 15, false)
var _held_box := PanelContainer.new()
var _held_item := -1
var _held_left := 0.0
var _news := _label("", 22, true)
var _news_box := PanelContainer.new()
var _news_left := 0.0


func _init(world: World) -> void:
	_world = world
	theme = Look.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.told.connect(_on_told)

	var left := _corner(Control.PRESET_TOP_LEFT)
	var time := _card(left, 270.0)
	var line := HBoxContainer.new()
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_clock)
	line.add_child(_dark_in)
	time.add_child(line)
	time.add_child(_sun)
	var next := _card(left, 270.0)
	_next_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next.add_child(_next_title)
	next.add_child(_next_text)

	var you := _card(_corner(Control.PRESET_BOTTOM_LEFT), 200.0)
	for row: Array in [["Food", Items.tint[World.Item.FOOD]], ["Water", Items.tint[World.Item.WATER]], ["Rest", Look.REST], ["Lantern", Look.BLAZE]]:
		var both := HBoxContainer.new()
		var title := _label(row[0], 14, true)
		title.custom_minimum_size.x = 62.0
		both.add_child(title)
		_bars[row[0]] = _bar(row[1])
		both.add_child(_bars[row[0]])
		you.add_child(both)
		_lantern_row = both

	var things := _card(_corner(Control.PRESET_BOTTOM_RIGHT), 204.0)
	things.add_child(_label("Stores at home", 14, true))
	things.add_child(_store)

	var middle := _corner(Control.PRESET_CENTER_BOTTOM)
	_held_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_held_box.add_child(_held)
	middle.add_child(_held_box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	middle.add_child(row)
	for index in World.SLOTS:
		_slots.append(Slot.new(index, world))
		row.add_child(_slots[-1])

	bench = Workbench.new(world)
	var over := CenterContainer.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(bench)
	add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.offset_top = 120.0  # clear of what to do next

	_news_box.add_child(_news)
	_news_box.visible = false
	_corner(Control.PRESET_CENTER_TOP).add_child(_news_box)


func show_state(paused: bool, delta: float) -> void:
	var dark := _world.phase() == World.Phase.NIGHT
	_clock.text = "Paused" if paused else "Day %d%s" % [_world.day(), ", evening" if _world.phase() == World.Phase.DUSK else ""]
	_dark_in.text = "%s in %s" % ["Morning" if dark else "Dark", Look.clock(_world.phase_left())]
	_sun.value = _world.phase_left() / (World.NIGHT_SECONDS if dark else World.DAY_SECONDS + World.DUSK_SECONDS)
	var hint := Hints.next(_world)
	_next_title.text = hint[0]
	_next_text.text = hint[1]
	_bars["Food"].value = _world.you.needs[World.Item.FOOD]
	_bars["Water"].value = _world.you.needs[World.Item.WATER]
	_bars["Rest"].value = _world.you.rest
	_bars["Lantern"].value = _world.oil
	_lantern_row.visible = _world.has_lantern()
	_bars["Lantern"].self_modulate = Color.WHITE.lerp(Look.WARNING, clampf(_world.lantern_thirst(_world.you.pos) - 1.0, 0.0, 1.0))
	_store.counts = _world.store
	_store.queue_redraw()
	for slot in _slots:
		slot.queue_redraw()
	_held_left -= delta
	if _world.held() != _held_item:
		_held_item = _world.held()
		_held_left = HELD_SECONDS
		if _held_item >= 0:
			_held.text = "%s. %s" % [Items.name[_held_item].capitalize(), Items.about[_held_item]]
	_held_box.visible = _held_item >= 0 and _held_left > 0.0 and not bench.visible
	_news_left -= delta
	_news_box.visible = _news_left > 0.0


func _on_told(text: String) -> void:
	_news.text = text
	_news_left = NEWS_SECONDS
	_news_box.reset_size()


# A column that grows out of one corner or edge of the screen.
func _corner(where: Control.LayoutPreset) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.set_anchors_and_offsets_preset(where, Control.PRESET_MODE_MINSIZE, 14)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH if where in [Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER_TOP] else Control.GROW_DIRECTION_BEGIN if where == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	column.grow_vertical = Control.GROW_DIRECTION_END if where in [Control.PRESET_TOP_LEFT, Control.PRESET_CENTER_TOP] else Control.GROW_DIRECTION_BEGIN
	return column


func _card(column: VBoxContainer, width: float) -> VBoxContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = width
	column.add_child(card)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 5)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lines)
	return lines


func _bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.005
	bar.custom_minimum_size = Vector2(60, 9)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("fill", Look.flat(color, Color.TRANSPARENT, 4, 0))
	return bar


func _label(text: String, font_size: int, is_bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	if is_bold:
		label.add_theme_font_override("font", Look.bold())
	return label
