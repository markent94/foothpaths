class_name Look
extends Object
## Shared colours, fonts and the UI theme: a routed trail sign framing a topographic map.

const SIGN := Color("4a3324")
const SIGN_DEEP := Color("2f2018")
const SIGN_RAISED := Color("5d4332")
const RULE := Color("80634c")
const CREAM := Color("f6edd9")
const CREAM_DIM := Color("d1c1a2")
const BLAZE := Color("f4c542")
const ALERT := Color("ff9b6b")
const INK := Color("2a2920")

const MEADOW := Color("c7d59d")
const WOODLAND := Color("92b86c")
const CONTOUR := Color("8a6f3f")
const PATH := Color("f5e8c0")
const CANOPY := Color("3f7f4f")
const CANOPY_EDGE := Color("2c5a39")
const STUMP := Color("7a5a3a")
const BUSH := Color("5e9c57")
const ROCK := Color("9093a0")
const ROCK_LIGHT := Color("c3c6cf")
const BANK := Color("b7ad7e")
const WATER_EDGE := Color("2c6c9c")
const TIMBER := Color("b98a4e")
const WALL := Color("f3e9d0")
const FLOOR := Color("d6b27c")
const RUG := Color("b5482f")
const MILL := Color("8a5a2b")
const DARK_WOOD := Color("5f3c20")
const STEEL := Color("e3e6ea")
const MASONRY := Color("a4a6ae")
const FLAME := Color("ff9a2a")
const WARNING := Color("ff5a3c")
const SKIN := Color("f7e6c9")
const NIGHT := Color(0.04, 0.06, 0.17, 0.84)
const FIRELIGHT := Color(1.0, 0.52, 0.16, 0.26)
const MURK := Color("06070f")
const MURK_EYE := Color("eaf5a6")

## One colour per settler, like paint blazes on a trail. Indexed by Sim.Settler.color.
const BLAZES: Array[Color] = [
	Color("f4c542"), Color("e8553a"), Color("3f8fd0"), Color("ffffff"),
	Color("a678e2"), Color("ff9ec0"), Color("35b8a6"), Color("f28c28"),
]
## Indexed by Sim.Item.
const ITEM_COLORS: Array[Color] = [Color("c9324c"), Color("4a9fd8"), Color("8a5a2b"), Color("e2b56b"), Color("9093a0")]

static var _regular: SystemFont
static var _bold: SystemFont


static func regular() -> Font:
	if _regular == null:
		_regular = _system_font(400)
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = _system_font(700)
	return _bold


static func clock(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


static func flat(fill: Color, border := Color.TRANSPARENT, radius := 6, margin := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1 if border.a > 0.0 else 0)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = regular()
	t.default_font_size = 15
	t.set_color("font_color", "Label", CREAM)
	for type: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, flat(SIGN_RAISED, RULE))
		t.set_stylebox("hover", type, flat(SIGN_RAISED, CREAM))
		t.set_stylebox("pressed", type, flat(BLAZE, BLAZE))
		t.set_stylebox("hover_pressed", type, flat(BLAZE, CREAM))
		t.set_stylebox("disabled", type, flat(SIGN, RULE))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, CREAM)
		t.set_color("font_hover_color", type, CREAM)
		t.set_color("font_focus_color", type, CREAM)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_disabled_color", type, CREAM_DIM)
	t.set_stylebox("background", "ProgressBar", flat(SIGN_DEEP, Color.TRANSPARENT, 4, 0))
	t.set_stylebox("fill", "ProgressBar", flat(BLAZE, Color.TRANSPARENT, 4, 0))
	t.set_stylebox("panel", "PanelContainer", flat(SIGN, Color.TRANSPARENT, 0, 0))
	return t


static func _system_font(weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Overpass", "Trebuchet MS", "Segoe UI", "Verdana"])
	font.font_weight = weight
	return font
