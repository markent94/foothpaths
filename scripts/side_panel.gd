class_name SidePanel
extends PanelContainer
## The sign beside the map: what to do next, the beacon goal, the build buttons and each settler's routine.

signal build_chosen(kind: int)
signal settler_chosen(settler: Sim.Settler)
signal stop_removed(index: int)
signal routine_cleared
signal take_chosen(index: int, item: int)

const WIDTH := 340.0
const BUILDABLE: Array[int] = [Sim.Kind.FIRE, Sim.Kind.SAWMILL, Sim.Kind.HOUSE, Sim.Kind.LANTERN]
const RULES := [
	["Trees, bushes, springs, rocks.", "The settler gathers until both hands are full (3 items)."],
	["Sawmill or beacon.", "The settler hands over what it needs and picks up what it has made."],
	["Stockpile.", "The settler unloads everything. You can also set the stop to take something along."],
]
const NIGHT_RULES := [
	["Murks.", "They come out at dusk and roam the dark, but never step into the light. A settler they catch drops everything and runs home."],
	["Light.", "A fire burns wood from the stockpile all night and shrinks to embers without it. Houses and lanterns glow on their own."],
	["Work.", "It goes on where the way to the next stop, and home from there, is lit from end to end. Everyone else heads home at dusk."],
	["Newcomers.", "Each dusk, one stranger who sees your fire burning comes to stay. They sleep beside it until there is a house for them, and nobody new comes while anyone is without one."],
	["Rest.", "Nobody works for ever. Being awake wears a settler out, and a worn-out settler goes home to sleep, however well lit the routine is."],
]
const FINE_PRINT := "A settler only picks up what a later stop will accept, and carries anything the routine cannot use back to the stockpile. Every settler eats and drinks from the stockpile, and one who goes without moves at half pace. Trails wear in where settlers walk, and a worn trail is faster."

var _next_title: Label
var _next_text: Label
var _goal_bars := {}  # Sim.Item -> ProgressBar
var _goal_counts := {}  # Sim.Item -> Label
var _build_buttons := {}  # Sim.Kind -> Button
var _crew: VBoxContainer
var _statuses := {}  # settler id -> Label
var _rests := {}  # settler id -> ProgressBar
var _pips := {}  # settler id -> HBoxContainer
var _cargo := {}  # settler id -> the cargo its pips currently show


func _init() -> void:
	custom_minimum_size.x = WIDTH
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	margin.add_child(column)

	var next := _section(column, "Next")
	_next_title = _label("", 19, Look.CREAM, Look.bold(), true)
	_next_text = _label("", 15, Look.CREAM, null, true)
	next.add_child(_next_title)
	next.add_child(_next_text)

	var goal := _section(column, "Beacon")
	for item: int in Sim.BEACON_NEEDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(ItemIcon.new(item, 16.0))
		var title := _label(Sim.ITEM_NAMES[item].capitalize(), 15, Look.CREAM)
		title.custom_minimum_size.x = 50
		row.add_child(title)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = Sim.BEACON_NEEDS[item]
		bar.custom_minimum_size.y = 8
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var count := _label("", 13, Look.CREAM)
		count.custom_minimum_size.x = 56
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(count)
		goal.add_child(row)
		_goal_bars[item] = bar
		_goal_counts[item] = count

	var build := _section(column, "Build")
	var buttons := GridContainer.new()
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 8)
	buttons.add_theme_constant_override("v_separation", 8)
	build.add_child(buttons)
	for kind in BUILDABLE:
		var button := Button.new()
		button.text = "%s\n%s\n%s" % [Sim.LABELS[kind], _cost_text(kind), Sim.BLURBS[kind]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.x = 90
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(func() -> void: build_chosen.emit(kind))
		buttons.add_child(button)
		_build_buttons[kind] = button

	_crew = _section(column, "Settlers")
	_crew.add_theme_constant_override("separation", 4)

	var rules := _section(column, "How a stop works")
	for rule: Array in RULES:
		rules.add_child(_label(rule[0], 14, Look.CREAM, Look.bold(), true))
		rules.add_child(_label(rule[1], 14, Look.CREAM, null, true))
	rules.add_child(_label(FINE_PRINT, 13, Look.CREAM_DIM, null, true))

	var night := _section(column, "After dark")
	for rule: Array in NIGHT_RULES:
		night.add_child(_label(rule[0], 14, Look.CREAM, Look.bold(), true))
		night.add_child(_label(rule[1], 14, Look.CREAM, null, true))


## Rebuilds the settler list. Needed when settlers arrive, the selection changes or a routine is edited.
func rebuild_crew(sim: Sim, selected: Sim.Settler) -> void:
	for child in _crew.get_children():
		if child.get_index() > 0:  # the first child is the section heading
			_crew.remove_child(child)
			child.queue_free()
	_statuses.clear()
	_rests.clear()
	_pips.clear()
	_cargo.clear()
	for s in sim.settlers:
		var on := s == selected
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", Look.flat(Look.SIGN_RAISED, Look.BLAZE) if on else Look.flat(Color.TRANSPARENT))
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(_on_row_input.bind(s))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 9)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 3)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(line)
		var rest_line := HBoxContainer.new()
		rest_line.add_theme_constant_override("separation", 7)
		rest_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var indent := Control.new()
		indent.custom_minimum_size.x = 14
		indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rest_line.add_child(indent)
		rest_line.add_child(_label("Rest", 12, Look.CREAM_DIM))
		var rest := ProgressBar.new()
		rest.show_percentage = false
		rest.max_value = 1.0
		rest.step = 0.01
		rest.custom_minimum_size = Vector2(90, 5)
		rest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rest_line.add_child(rest)
		rest_line.add_child(_label(Sim.KNACKS[s.knack][0], 12, Look.CREAM))
		lines.add_child(rest_line)
		row.add_child(lines)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", Look.flat(Look.BLAZES[s.color], Color("1d140e"), 6, 0))
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(dot)
		line.add_child(_label(s.name, 15, Look.CREAM, Look.bold()))
		var status := _label("", 14, Look.CREAM_DIM, null, true)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(status)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 3)
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(pips)
		_crew.add_child(row)
		_statuses[s.id] = status
		_rests[s.id] = rest
		_pips[s.id] = pips
		if on:
			_crew.add_child(_routine_editor(sim, s))


## Brings the hint, goal, build buttons and settler statuses in step with the simulation.
func show_state(sim: Sim, placing: int) -> void:
	var hint := _hint(sim)
	_next_title.text = hint[0]
	_next_text.text = hint[1]
	for item: int in Sim.BEACON_NEEDS:
		_goal_bars[item].value = sim.beacon.got[item]
		_goal_counts[item].text = "%d / %d" % [sim.beacon.got[item], Sim.BEACON_NEEDS[item]]
	for kind: int in _build_buttons:
		var button: Button = _build_buttons[kind]
		button.disabled = not sim.can_afford(kind)
		button.set_pressed_no_signal(placing == kind)
	for s in sim.settlers:
		if not _statuses.has(s.id):
			continue  # a newcomer; the next rebuild adds the row
		var status: Label = _statuses[s.id]
		var needs_you := not s.lacking.is_empty() or s.status == Sim.Status.IDLE or s.status == Sim.Status.AIMLESS or s.status == Sim.Status.WAITING
		status.text = s.describe()
		_rests[s.id].value = s.rest
		status.add_theme_color_override("font_color", Look.ALERT if needs_you else Look.CREAM_DIM)
		if _cargo.get(s.id) != s.carry:
			_cargo[s.id] = s.carry.duplicate()
			_show_cargo(_pips[s.id], s.carry)


func _show_cargo(pips: HBoxContainer, carry: PackedInt32Array) -> void:
	for child in pips.get_children():
		pips.remove_child(child)
		child.queue_free()
	for item in carry.size():
		for n in carry[item]:
			var pip := ColorRect.new()
			pip.color = Look.ITEM_COLORS[item]
			pip.custom_minimum_size = Vector2(9, 9)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(pip)


func _routine_editor(sim: Sim, s: Sim.Settler) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_bottom", 10)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	for i in s.routine.size():
		var stop := s.routine[i]
		var plan := sim.stop_plan(s, i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		column.add_child(row)

		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", Look.flat(Look.BLAZES[s.color], Color("1d140e"), 12, 0))
		badge.custom_minimum_size = Vector2(24, 24)
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var number := _label(str(i + 1), 13, Look.INK, Look.bold())
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(number)
		row.add_child(badge)

		var what := VBoxContainer.new()
		what.add_theme_constant_override("separation", 1)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.add_child(_label(sim.place_name(stop.place), 15, Look.CREAM, Look.bold()))
		what.add_child(_label(plan[0], 13, Look.CREAM_DIM, null, true))
		if plan[1] != "":
			what.add_child(_label(plan[1], 13, Look.ALERT, null, true))
		if stop.place.kind == Sim.Kind.STOCKPILE:
			var pick := OptionButton.new()
			pick.focus_mode = Control.FOCUS_NONE
			pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			pick.add_theme_font_size_override("font_size", 13)
			pick.add_item("Take nothing along")
			for item_name in Sim.ITEM_NAMES:
				pick.add_item("Take %s along" % item_name)
			pick.select(stop.take + 1)
			pick.item_selected.connect(func(index: int) -> void: take_chosen.emit(i, index - 1))
			what.add_child(pick)
		row.add_child(what)

		var remove := Button.new()
		remove.text = "×"
		remove.tooltip_text = "Remove stop %d" % (i + 1)
		remove.custom_minimum_size = Vector2(28, 28)
		remove.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		remove.focus_mode = Control.FOCUS_NONE
		remove.pressed.connect(func() -> void: stop_removed.emit(i))
		row.add_child(remove)

	column.add_child(_label(s.knack_text(), 13, Look.CREAM, null, true))
	if s.routine.is_empty():
		column.add_child(_label("Click a place on the map to set the first stop.", 13, Look.CREAM_DIM, null, true))
	else:
		column.add_child(_label("Click another place on the map to add a stop. After the last stop the routine starts again from 1.", 13, Look.CREAM_DIM, null, true))
		var works_on := s.knack == Sim.Knack.NIGHT_OWL or sim.route_lit(s)
		var after_dark := "Partly dark at night: %s goes home at dusk." % s.name
		if s.knack == Sim.Knack.NIGHT_OWL:
			after_dark = "Carries on after dark, lit or not, until %s is worn out." % s.name
		elif works_on:
			after_dark = "Lit all the way round, and home: carries on after dark until %s is worn out." % s.name
		column.add_child(_label(after_dark, 13, Look.BLAZE if works_on else Look.CREAM_DIM, null, true))
		var clear := Button.new()
		clear.text = "Clear routine"
		clear.focus_mode = Control.FOCUS_NONE
		clear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		clear.add_theme_font_size_override("font_size", 13)
		clear.pressed.connect(func() -> void: routine_cleared.emit())
		column.add_child(clear)
	return margin


func _on_row_input(event: InputEvent, s: Sim.Settler) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		settler_chosen.emit(s)


func _section(column: VBoxContainer, title: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 8)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	heading.add_child(_label(title.to_upper(), 12, Look.CREAM_DIM, Look.bold()))
	var rule := ColorRect.new()
	rule.color = Look.RULE
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(rule)
	section.add_child(heading)
	column.add_child(section)
	return section


func _label(text: String, font_size: int, color: Color, font: Font = null, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if font != null:
		label.add_theme_font_override("font", font)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _cost_text(kind: int) -> String:
	var cost: Dictionary = Sim.COSTS[kind]
	var parts := PackedStringArray()
	for item: int in cost:
		parts.append("%d %s" % [cost[item], Sim.ITEM_NAMES[item]])
	return ", ".join(parts)


# The next thing worth doing, as [title, text]: a tutorial that follows the state of the settlement.
func _hint(sim: Sim) -> PackedStringArray:
	var mills: Array[Sim.Place] = []
	var fires: Array[Sim.Place] = []
	for b in sim.buildings:
		if b.kind == Sim.Kind.SAWMILL:
			mills.append(b)
		elif b.kind == Sim.Kind.FIRE:
			fires.append(b)
	var idle: Sim.Settler = null
	var camper: Sim.Settler = null
	var lacking := -1  # a need (Sim.Item) somebody is going without, or -1
	for s in sim.settlers:
		if idle == null and s.routine.is_empty():
			idle = s
		if camper == null and s.home == null:
			camper = s
		if lacking < 0 and not s.lacking.is_empty():
			lacking = s.lacking[0]
	if sim.beacon.done:
		return PackedStringArray(["The beacon is lit", "You lit it on day %d. Its light covers the whole valley, and the murks have gone for good." % Sim.day_of(sim.won_at)])
	if lacking >= 0:
		var word: String = Sim.NEEDS[lacking]
		return PackedStringArray(["Settlers are going %s" % word, "A %s settler moves at half pace, and may not make it home before the murks are out. Get more %s to the stockpile: a shorter routine, or more hands on it." % [word, Sim.ITEM_NAMES[lacking]]])
	if sim.phase() == Sim.Phase.NIGHT and fires.is_empty():
		return PackedStringArray(["A night without a fire", "Settlers are safe at home, but the working day ended at dusk. A fire costs %s, and inside its light work goes on into the evening. Strangers who see it come to stay." % _cost_text(Sim.Kind.FIRE)])
	if sim.phase() == Sim.Phase.NIGHT and fires.all(func(f: Sim.Place) -> bool: return f.glow < 0.5):
		return PackedStringArray(["The fire is down to embers", "There is no wood to burn, so the murks come close. Keep some wood in the stockpile and the light reaches much further."])
	if sim.phase() != Sim.Phase.DAY and camper != null and camper.routine.is_empty():
		return PackedStringArray(["%s has joined you" % camper.name, "%s saw your fire and sleeps beside it tonight. Murks roam the dark, but they never step into the light. In the morning, give %s a routine." % [camper.name, camper.name]])
	if sim.phase() != Sim.Phase.DAY and Sim.day_of(sim.time) == 1:
		return PackedStringArray(["Safe for the night", "Murks roam the dark, but they never step into the light. Settlers work on into the evening where their way is lit, and then go home to sleep like everyone else."])
	if idle != null and not _on_a_routine(sim, Sim.Kind.BERRY):
		return PackedStringArray(["Give %s a routine" % idle.name, "Select %s, then click a berry bush, the stockpile, a spring and the stockpile again. %s will walk that loop until you change it, and keep food and water coming in." % [idle.name, idle.name]])
	if idle != null and mills.is_empty():
		return PackedStringArray(["%s has no routine" % idle.name, "%s Select %s, then click a stand of trees and the stockpile to have wood brought home." % [idle.knack_text(), idle.name]])
	if idle != null:
		return PackedStringArray(["%s has no routine" % idle.name, "%s Select %s, then click the places to visit, in order." % [idle.knack_text(), idle.name]])
	for need: Array in [[Sim.Kind.BERRY, "food", "a berry bush"], [Sim.Kind.SPRING, "water", "a spring"]]:
		if not _on_a_routine(sim, need[0]):
			return PackedStringArray(["Bring %s home" % need[1], "Every settler eats and drinks from the stockpile. Add %s to a routine, with the stockpile as the stop after it." % need[2]])
	if fires.is_empty() and sim.can_afford(Sim.Kind.FIRE):
		return PackedStringArray(["Build a fire", "You have the wood. Set it down in the middle of things: murks stay out of its light, and strangers who see it burning at dusk come to stay. It burns a few wood every night."])
	if mills.is_empty() and sim.can_afford(Sim.Kind.SAWMILL):
		return PackedStringArray(["Build a sawmill", "You have the wood. Set it down somewhere between the trees and the stockpile."])
	if mills.is_empty() and not _on_a_routine(sim, Sim.Kind.TREE):
		return PackedStringArray(["Bring wood home", "Select %s, then click a stand of trees and the stockpile to add them to the end of the routine. A fire costs %s, and will keep the dark back tonight." % [sim.settlers[0].name, _cost_text(Sim.Kind.FIRE)]])
	if fires.is_empty():
		return PackedStringArray(["Gather wood for a fire", "It costs %s, and burns a few more each night. Try to have one standing before dusk." % _cost_text(Sim.Kind.FIRE)])
	if mills.is_empty():
		return PackedStringArray(["Stock up on wood", "A sawmill costs %s. Each stand of trees regrows slowly, so send gatherers to different stands." % _cost_text(Sim.Kind.SAWMILL)])
	if mills.any(func(m: Sim.Place) -> bool: return m.made >= Sim.MILL_CAP):
		return PackedStringArray(["A sawmill is backed up", "Its plank pile is full, so it has stopped sawing. Give someone a routine that stops there and then at the stockpile or the beacon."])
	if not _on_a_routine(sim, Sim.Kind.SAWMILL):
		return PackedStringArray(["Put the sawmill on a routine", "Select a wood gatherer and change the end of the routine to trees, sawmill, stockpile. Wood goes in and planks come out."])
	if camper != null:
		if sim.can_afford(Sim.Kind.HOUSE):
			return PackedStringArray(["Build %s a house" % camper.name, "You have the planks. %s moves in, and there is room by the fire for the next newcomer." % camper.name])
		return PackedStringArray(["Save up for a house", "%s sleeps by the fire until there is one, and nobody new comes before that. A house costs %s." % [camper.name, _cost_text(Sim.Kind.HOUSE)]])
	if sim.settlers.size() == 1:
		return PackedStringArray(["Keep the fire burning", "One pair of hands cannot do everything. A stranger who sees your fire at dusk will come to stay. A house costs %s, and one built in time means a bed on the first night." % _cost_text(Sim.Kind.HOUSE)])
	if not _on_a_routine(sim, Sim.Kind.BEACON):
		return PackedStringArray(["Supply the beacon", "The beacon on the hill needs %d planks and %d stone. Any routine that stops there delivers. Try rocks then beacon, or a stockpile stop set to take planks, then the beacon." % [Sim.BEACON_NEEDS[Sim.Item.PLANKS], Sim.BEACON_NEEDS[Sim.Item.STONE]]])
	return PackedStringArray(["Grow the settlement", "Each dusk your fire brings one newcomer, as long as everyone has a house. Every settler eats and drinks. Lanterns light a trail, and a routine lit all the way round carries on after dark."])


# Whether any settler's routine stops at a place of this kind.
func _on_a_routine(sim: Sim, kind: int) -> bool:
	for s in sim.settlers:
		for stop in s.routine:
			if stop.place.kind == kind:
				return true
	return false
