class_name Workbench
extends PanelContainer
## The list of what you can make, open while you stand at the workbench. Time waits while it is.

signal chosen(item: int)

const KEYS := {  # in the order of Items.cost, and what stands on them
	KEY_1: "1", KEY_2: "2", KEY_3: "3", KEY_4: "4", KEY_5: "5", KEY_6: "6",
	KEY_7: "7", KEY_8: "8", KEY_9: "9", KEY_0: "0", KEY_MINUS: "-", KEY_EQUAL: "=",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\",
}


## One thing on the list: its key, what it is for and what it takes.
class Recipe:
	extends Control

	signal picked

	const SIZE := Vector2(460, 44)

	var item: int
	var _key: String
	var _world: World
	var _hovered := false

	func _init(which: int, key: String, world: World) -> void:
		item = which
		_key = key
		_world = world
		custom_minimum_size = SIZE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hovered = true)
		mouse_exited.connect(func() -> void: _hovered = false)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			picked.emit()

	func _draw() -> void:
		var possible := _world.why_not(item) == ""
		var ink := Look.CREAM if possible else Look.CREAM_DIM
		draw_style_box(Look.flat(Look.SIGN_RAISED if possible else Look.SIGN, Look.BLAZE if _hovered else Look.SIGN_DEEP, 8), Rect2(Vector2.ZERO, SIZE))
		draw_style_box(Look.flat(Look.CREAM if possible else Look.CREAM_DIM, Color.TRANSPARENT, 4), Rect2(10, 11, 22, 22))
		draw_string(Look.bold(), Vector2(10, 27), _key, HORIZONTAL_ALIGNMENT_CENTER, 22, 15, Look.INK)
		Icons.item(self, item, Vector2(44, 6), 32.0)
		var many := " x%d" % _world.batch(item) if item in Items.batch else ""
		var title: String = Items.name[item].capitalize() + many
		draw_string(Look.bold(), Vector2(88, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		var carried := _world.you.pack.count(item)
		if carried > 0:
			var x_after := 98.0 + Look.bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(Look.bold(), Vector2(x_after, 19), "%d in your pack" % carried, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.BLAZE)
		draw_string(Look.regular(), Vector2(88, 36), Items.about[item], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Look.CREAM_DIM)
		if _world.kept.has(item):
			draw_string(Look.bold(), Vector2(0, 20), "Take out, %d put away" % _world.kept[item], HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 12.0, 14, Look.BLAZE)
			return
		var cost: Dictionary = Items.cost[item]
		var x := SIZE.x - cost.size() * 50.0
		for material: int in cost:
			Icons.item(self, material, Vector2(x, 5), 18.0)
			draw_string(Look.bold(), Vector2(x + 21.0, 20), str(cost[material]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Look.CREAM if _world.have(material) >= cost[material] else Look.ALERT)
			x += 50.0


func _init(world: World) -> void:
	visible = false
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 5)
	add_child(lines)
	var title := Label.new()
	title.text = "What will you make?"
	title.add_theme_font_override("font", Look.bold())
	title.add_theme_font_size_override("font_size", 20)
	lines.add_child(title)
	var columns := GridContainer.new()  # what you work with on the left, and what makes a home on the right
	columns.columns = 2
	columns.add_theme_constant_override("h_separation", 8)
	columns.add_theme_constant_override("v_separation", 3)
	lines.add_child(columns)
	var items := Items.cost.keys()
	@warning_ignore("integer_division")
	var half := (items.size() + 1) / 2
	for k in items.size():
		@warning_ignore("integer_division")
		var which := k / 2 + k % 2 * half
		var recipe := Recipe.new(items[which], KEYS.values()[which], world)
		recipe.picked.connect(chosen.emit.bind(items[which]))
		columns.add_child(recipe)
	var foot := Label.new()
	foot.text = "Make as much as you like, from your pack and your stores. What you put away in the stores comes out again here."
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", Look.CREAM_DIM)
	lines.add_child(foot)
