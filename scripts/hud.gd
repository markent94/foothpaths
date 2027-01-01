class_name Hud
extends Control
## What you keep an eye on: the time of day, what to do next, how you are, what you carry and what you can make.

signal make_chosen(make: int)

const NEWS_SECONDS := 4.5
const WHAT_FOR := {
	World.Make.FIRE: "Keeps murks away at night, and strangers can find you by it.",
	World.Make.LANTERN: "Lights the dark around you for a while. It fills up again beside a fire.",
	World.Make.AXE: "Give it to someone and they chop wood from then on.",
	World.Make.BASKET: "Give it to someone and they pick berries from then on.",
	World.Make.BUCKET: "Give it to someone and they draw water from then on.",
	World.Make.PICK: "Give it to someone and they break stone from then on.",
	World.Make.HOUSE: "A room and a bed for one of your people.",
}


## One button of the row along the bottom.
class Slot:
	extends Control

	signal chosen

	const SIZE := Vector2(78, 84)

	var make: int
	var world: World
	var held := false  # being placed right now

	func _init(which: int, of: World) -> void:
		make = which
		world = of
		custom_minimum_size = SIZE
		tooltip_text = "%s. %s" % [World.MAKE_NAMES[which], WHAT_FOR[which]]
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit()

	func _draw() -> void:
		var possible := world.can_make(make)
		var owned := make == World.Make.LANTERN and world.lantern
		draw_style_box(Look.flat(Color(Look.SIGN_RAISED if possible else Look.SIGN, 0.96), Look.BLAZE if held or possible else Look.SIGN_DEEP, 8), Rect2(Vector2.ZERO, SIZE))
		draw_string(Look.bold(), Vector2(7, 17), str(make + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.CREAM_DIM)
		Icons.make(self, make, Vector2(25, 6), 30.0)
		draw_string(Look.bold(), Vector2(0, 52), World.MAKE_NAMES[make], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 13, Look.CREAM)
		if owned:
			draw_string(Look.regular(), Vector2(0, 73), "You have it", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 12, Look.CREAM_DIM)
			return
		var cost: Dictionary = World.COSTS[make]
		var x := SIZE.x * 0.5 - cost.size() * 17.0
		for item: int in cost:
			Icons.item(self, item, Vector2(x, 60), 15.0)
			draw_string(Look.bold(), Vector2(x + 16.0, 73), str(cost[item]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.CREAM if world.have(item) >= cost[item] else Look.ALERT)
			x += 34.0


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


## The tools in your pack, the one you would hand over first in a frame.
class Toolbelt:
	extends Control

	var world: World

	func _init(of: World) -> void:
		world = of
		custom_minimum_size = Vector2(184, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in world.tools.size():
			if i == world.offered % world.tools.size():
				draw_style_box(Look.flat(Look.SIGN_RAISED, Look.BLAZE, 5), Rect2(i * 34.0, 0.0, 30.0, 30.0))
			Icons.tool(self, world.tools[i], Vector2(i * 34.0 + 4.0, 4.0), 22.0)


var _world: World
var _clock := _label("", 20, true)
var _dark_in := _label("", 14, false)
var _sun := _bar(Look.BLAZE)
var _next_title := _label("", 18, true)
var _next_text := _label("", 15, false)
var _bars := {}  # name -> ProgressBar
var _lantern_row: Control
var _pack_title := _label("", 14, true)
var _pack := Tally.new()
var _store := Tally.new()
var _belt: Toolbelt
var _belt_hint := _label("", 13, false)
var _slots: Array[Slot] = []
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
	for row: Array in [["Food", Look.ITEM_COLORS[World.Item.FOOD]], ["Water", Look.ITEM_COLORS[World.Item.WATER]], ["Rest", Color("9a86d8")], ["Lantern", Look.BLAZE]]:
		var both := HBoxContainer.new()
		var title := _label(row[0], 14, true)
		title.custom_minimum_size.x = 62.0
		both.add_child(title)
		_bars[row[0]] = _bar(row[1])
		both.add_child(_bars[row[0]])
		you.add_child(both)
		_lantern_row = both

	var things := _card(_corner(Control.PRESET_BOTTOM_RIGHT), 204.0)
	_belt = Toolbelt.new(world)
	for part: Control in [_belt_hint, _belt, _pack_title, _pack, _label("Stores at home", 14, true), _store]:
		things.add_child(part)

	var middle := _corner(Control.PRESET_CENTER_BOTTOM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	middle.add_child(row)
	for make: int in World.Make.values():
		var slot := Slot.new(make, world)
		slot.chosen.connect(func() -> void: make_chosen.emit(make))
		_slots.append(slot)
		row.add_child(slot)

	_news_box.add_child(_news)
	_news_box.visible = false
	_corner(Control.PRESET_CENTER_TOP).add_child(_news_box)


func show_state(placing: int, paused: bool, delta: float) -> void:
	var dark := _world.phase() == World.Phase.NIGHT
	_clock.text = "Paused" if paused else "Day %d" % _world.day()
	_dark_in.text = "%s in %s" % ["Morning" if dark else "Dark", Look.clock(_world.phase_left())]
	_sun.value = _world.phase_left() / (World.NIGHT_SECONDS if dark else World.DAY_SECONDS + World.DUSK_SECONDS)
	var hint := Hints.next(_world)
	_next_title.text = hint[0]
	_next_text.text = hint[1]
	_bars["Food"].value = _world.you.needs[World.Item.FOOD]
	_bars["Water"].value = _world.you.needs[World.Item.WATER]
	_bars["Rest"].value = _world.you.rest
	_bars["Lantern"].value = _world.oil
	_lantern_row.visible = _world.lantern
	_pack_title.text = "Your pack, %d of %d" % [_world.you.carried(), _world.you.room]
	_pack.counts = _world.you.pack
	_store.counts = _world.store
	_belt.visible = not _world.tools.is_empty()
	_belt_hint.visible = _belt.visible
	_belt_hint.text = "To give away" if _world.tools.size() < 2 else "To give away, Q switches"
	for part: Control in [_pack, _store, _belt]:
		part.queue_redraw()
	for slot in _slots:
		slot.held = placing == slot.make
		slot.queue_redraw()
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
