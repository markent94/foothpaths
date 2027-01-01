class_name Figure
extends Sketch
## One person, drawn around the spot between their feet.

const ICON := 11.0  # pixels, for what helpers carry

var _who: World.Person
var _world: World
var _time := 0.0


func _init(who: World.Person, world: World) -> void:
	_who = who
	_world = world


func _process(delta: float) -> void:
	_time += delta
	position = _who.pos * T
	visible = _who.doing != World.Doing.ASLEEP
	queue_redraw()


func _draw() -> void:
	var walking := _who.doing == World.Doing.WALKING
	var sitting := _who.doing == World.Doing.SITTING
	var working := _who.doing == World.Doing.WORKING
	var swing := sin(_time * 12.0) if walking else 0.0
	var side := signf(_who.face.x) if absf(_who.face.x) > 0.35 else 0.0
	var from_behind := side == 0.0 and _who.face.y < 0.0
	var hip := Vector2(0.0, -0.3 + absf(swing) * -0.04 + (0.16 if sitting else 0.0))
	var coat := Look.COATS[_who.style]

	oval(Vector2(0.0, 0.0), Vector2(0.28, 0.11), Color(Look.INK, 0.28))
	for foot: float in [-1.0, 1.0]:
		var toe := Vector2(foot * 0.18, 0.02) if sitting else Vector2(foot * 0.09 + side * swing * foot * 0.12, -0.04 - maxf(0.0, swing * foot) * 0.08)
		line(hip + Vector2(foot * 0.09, 0.0), toe, Look.INK, 0.17)
		line(hip + Vector2(foot * 0.09, 0.0), toe, Look.TROUSERS, 0.12)

	if from_behind and working:
		_draw_tool(hip, 1.0)
	poly(PackedVector2Array([hip + Vector2(-0.21, 0.08), hip + Vector2(-0.16, -0.36), hip + Vector2(0.16, -0.36), hip + Vector2(0.21, 0.08)]), coat, Look.INK, 0.035)
	if _who == _world.you:
		_draw_pack(hip, side, from_behind)
	for arm: float in [-1.0, 1.0]:
		var shoulder := hip + Vector2(arm * 0.17, -0.28)
		var hand := shoulder + Vector2(arm * 0.06 - side * swing * arm * 0.1, 0.25)
		if working and arm == (side if side != 0.0 else 1.0):
			hand = shoulder + Vector2(arm * 0.16, 0.1 - sin(_who.work * PI) * 0.12)
		line(shoulder, hand, Look.INK, 0.14)
		line(shoulder, hand, coat.darkened(0.12), 0.09)
		disc(hand, 0.05, Look.SKIN, Look.INK, 0.02)

	_draw_head(hip + Vector2(side * 0.02, -0.54), side, from_behind)
	if working and not from_behind:
		_draw_tool(hip, side if side != 0.0 else 1.0)
	elif _in_hand() >= 0 and not sitting and not working:
		Icons.item(self, _in_hand(), (hip + Vector2(0.1, -0.3)) * T, 0.42 * T)
	if _who != _world.you:
		_draw_load(hip + Vector2(0.0, -0.98))
	elif _world.lantern_light() > 0.0:
		Icons.item(self, World.Item.LANTERN, (hip + Vector2(-0.44, -0.12)) * T, 0.34 * T)


# What they hold while they are not at work, as an Item, or -1. A lantern that is lit goes in your other hand.
func _in_hand() -> int:
	if _who != _world.you:
		return World.TOOL_OF.get(_who.chore, -1)
	return -1 if _world.held() == World.Item.LANTERN and _world.lantern_light() > 0.0 else _world.held()


func _draw_head(at: Vector2, side: float, from_behind: bool) -> void:
	var hair := Look.HAIR[_who.style]
	match _who.style:
		0:
			disc(at + Vector2(-side * 0.14, -0.2), 0.1, hair, Look.INK, 0.03)
		2:
			for curl: Vector2 in [Vector2(-0.17, 0.02), Vector2(0.17, 0.02), Vector2(-0.13, -0.14), Vector2(0.13, -0.14)]:
				disc(at + curl, 0.1, hair, Look.INK, 0.03)
	disc(at, 0.22, hair, Look.INK, 0.035)
	if from_behind:
		return
	var face := at + Vector2(side * 0.05, 0.045)
	disc(face, 0.16, Look.SKIN)
	if fposmod(_time * 0.3 + _who.style * 0.37, 1.0) < 0.03:
		return  # a blink
	for eye: float in [-0.06, 0.06]:
		disc(face + Vector2(eye + side * 0.05, 0.01), 0.026, Look.INK)


func _draw_pack(hip: Vector2, side: float, from_behind: bool) -> void:
	var full := 0.16 + 0.14 * (1.0 - float(_who.pack.slots.count(World.Pack.EMPTY)) / World.SLOTS)
	if from_behind:
		box(hip.x - full * 0.65, hip.y - 0.1 - full, full * 1.3, full + 0.08, Look.LOG, Look.INK, 0.03)
	elif side != 0.0:
		box(hip.x - side * 0.2 - full * 0.4, hip.y - 0.12 - full, full * 0.8, full + 0.1, Look.LOG, Look.INK, 0.03)


# The tool is raised slowly and brought down fast, landing just as the piece comes off. Without one you use your hands.
func _draw_tool(hip: Vector2, side: float) -> void:
	if _who.task < 0 or (_who == _world.you and _who.pack.count(World.TOOL_OF[_who.task]) == 0):
		return
	var tool: int = World.TOOL_OF[_who.task]
	var hand := hip + Vector2(side * 0.3, -0.16)
	if tool == World.Item.BASKET or tool == World.Item.BUCKET:
		Icons.item(self, tool, (hand + Vector2(-0.17, -0.05 + sin(_who.work * PI) * 0.1)) * T, 0.36 * T)
		return
	var w := _who.work
	var angle := lerpf(0.9, -1.1, minf(1.0, w / 0.45)) if w < 0.78 else lerpf(-1.1, 0.9, (w - 0.78) / 0.22)
	draw_set_transform(hand * T, angle * side, Vector2(side, 1.0))
	Icons.item(self, tool, Vector2(-0.16, -0.92) * 0.6 * T, 0.6 * T)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_load(at: Vector2) -> void:
	var load: Array[int] = []
	for slot in _who.pack.slots:
		if slot != World.Pack.EMPTY:
			load.append(slot.x)
	for k in load.size():
		Icons.item(self, load[k], at * T + Vector2((k - load.size() * 0.5) * ICON, -ICON), ICON)
