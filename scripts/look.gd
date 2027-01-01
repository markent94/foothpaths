class_name Look
extends Object
## Shared colours, fonts and the UI theme: carved trail signs over a sunlit meadow.

const SIGN := Color("4a3324")
const SIGN_DEEP := Color("2f2018")
const SIGN_RAISED := Color("5d4332")
const CREAM := Color("f6edd9")
const CREAM_DIM := Color("d1c1a2")
const BLAZE := Color("f4c542")
const ALERT := Color("ff9b6b")
const INK := Color("2a2920")

const MEADOW := Color("a9c77a")
const MEADOW_LIGHT := Color("bad58b")
const MEADOW_DARK := Color("93b565")
const FOREST_FLOOR := Color("58704a")
const PATH := Color("e2cf9d")
const CANOPY: Array[Color] = [Color("4f9255"), Color("5d9d4f"), Color("458a5e")]
const CANOPY_EDGE := Color("2c5a39")
const PINE := Color("2f5b45")
const PINE_DEEP := Color("1f4234")
const BARK := Color("7a5a3a")
const BARK_DARK := Color("573d26")
const CUT := Color("d9b27a")
const BUSH := Color("5e9c57")
const ROCK := Color("9093a0")
const ROCK_LIGHT := Color("c3c6cf")
const BANK := Color("cdbd86")
const WATER := Color("5fb0d6")
const WATER_LIGHT := Color("8fd0e8")
const TIMBER := Color("b98a4e")
const LOG := Color("a87843")
const LOG_DARK := Color("75502a")
const WALL_TOP := Color("8b5d35")
const PLASTER := Color("efe2c4")
const FLOOR := Color("d6b27c")
const RUG := Color("b5482f")
const STEEL := Color("dfe3e8")
const FLAME := Color("ff9a2a")
const REST := Color("9a86d8")
const WARNING := Color("ff5a3c")
const TROUSERS := Color("54463c")
const NIGHT := Color(0.04, 0.06, 0.17, 0.86)
const FIRELIGHT := Color(1.0, 0.56, 0.2, 0.2)
const MURK := Color("06070f")
const MURK_EYE := Color("eaf5a6")

## What people can look like. The first of each is how you look.
const COATS: Array[Color] = [Color("f0b93a"), Color("d9573c"), Color("3f8fd0"), Color("2f9c94"), Color("8d6cc4"), Color("dd7ba3"), Color("e9ddc3")]
const HAIR: Array[Color] = [Color("5b3a22"), Color("c9682c"), Color("2b2633"), Color("e3b95c"), Color("8a5a33"), Color("a9a5a0")]
const SKIN: Array[Color] = [Color("f2d2ad"), Color("fae0c8"), Color("d9a877"), Color("b87f52"), Color("8c5a3a")]
## Indexed by World.Item.
const ITEM_COLORS: Array[Color] = [Color("c9324c"), Color("4a9fd8"), Color("9a6a38"), Color("9093a0")]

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
	@warning_ignore("integer_division")
	return "%d:%02d" % [whole / 60, whole % 60]


static func flat(fill: Color, border := Color.TRANSPARENT, radius := 6, margin := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2 if border.a > 0.0 else 0)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = regular()
	t.default_font_size = 15
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("background", "ProgressBar", flat(SIGN_DEEP, Color.TRANSPARENT, 4, 0))
	t.set_stylebox("fill", "ProgressBar", flat(BLAZE, Color.TRANSPARENT, 4, 0))
	t.set_stylebox("panel", "PanelContainer", flat(Color(SIGN, 0.94), SIGN_DEEP, 8, 10))
	return t


static func _system_font(weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Overpass", "Trebuchet MS", "Segoe UI", "Verdana"])
	font.font_weight = weight
	return font
