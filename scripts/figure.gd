class_name Figure
extends Sketch
## One person, drawn around the spot between their feet.

const ICON := 11.0  # pixels, for what helpers carry

var _who: Person
var _world: World
var _time := randf() * 9.0  # so that people do not all blink at once


func _init(who: Person, world: World) -> void:
	_who = who
	_world = world


func _process(delta: float) -> void:
	_time += delta
	position = _who.pos * T + Vector2(sin(_time * 45.0) * 0.8 if _world.is_hiding(_who) else 0.0, 0.0)
	visible = _who.doing != World.Doing.ASLEEP
	queue_redraw()


func _draw() -> void:
	var walking := _who.doing == World.Doing.WALKING
	var playing := _who.doing == World.Doing.PLAYING
	var sitting := playing or _who.doing == World.Doing.SITTING
	var working := _who.doing == World.Doing.WORKING
	var swing := sin(_time * 12.0) if walking else 0.0
	var side := signf(_who.face.x) if absf(_who.face.x) > 0.35 else 0.0
	var from_behind := side == 0.0 and _who.face.y < 0.0
	var hip := Vector2(0.0, -0.3 + absf(swing) * -0.04 + (0.16 if sitting else 0.0))
	var coat := Look.COATS[_who.coat]

	oval(Vector2(0.0, 0.0), Vector2(0.28, 0.11), Color(Look.INK, 0.28))
	for foot: float in [-1.0, 1.0]:
		var toe := Vector2(foot * 0.18, 0.02) if sitting else Vector2(foot * 0.09 + side * swing * foot * 0.12, -0.04 - maxf(0.0, swing * foot) * 0.08)
		line(hip + Vector2(foot * 0.09, 0.0), toe, Look.INK, 0.17)
		line(hip + Vector2(foot * 0.09, 0.0), toe, Look.TROUSERS, 0.12)

	if from_behind and working:
		_draw_tool(hip, 1.0)
	var hem := Vector2(0.27, 0.14) if _who.is_woman else Vector2(0.19, 0.06)
	var shoulders := 0.15 if _who.is_woman else 0.18
	poly(PackedVector2Array([hip + Vector2(-hem.x, hem.y), hip + Vector2(-shoulders, -0.36), hip + Vector2(shoulders, -0.36), hip + hem]), coat, Look.INK, 0.035)
	line(hip + Vector2(-0.17, -0.06), hip + Vector2(0.17, -0.06), coat.darkened(0.35), 0.05)
	if _who == _world.you:
		_draw_pack(hip, side, from_behind)
	for arm: float in [-1.0, 1.0]:
		var shoulder := hip + Vector2(arm * 0.17, -0.28)
		var hand := shoulder + Vector2(arm * 0.06 - side * swing * arm * 0.1, 0.25)
		if working and arm == (side if side != 0.0 else 1.0):
			hand = shoulder + Vector2(arm * 0.16, 0.1 - sin(_who.work * PI) * 0.12)
		if playing:
			hand = shoulder + Vector2(arm * 0.04 + side * 0.14, 0.17 - maxf(0.0, sin(_time * 7.0 + arm * PI * 0.5)) * 0.14)
		line(shoulder, hand, Look.INK, 0.14)
		line(shoulder, hand, coat.darkened(0.12), 0.09)
		disc(hand, 0.05, Look.SKIN[_who.skin], Look.INK, 0.02)

	draw_head(self, _who, hip + Vector2(side * 0.02, -0.54), side, from_behind, fposmod(_time * 0.3, 1.0) < 0.03)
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
		return Items.tool.get(_who.chore, -1)
	return -1 if _world.held() == World.Item.LANTERN and _world.lantern_light() > 0.0 else _world.held()


## Draws someone's head on any canvas: awake or asleep, and seen from the front, the side or behind.
static func draw_head(on: Sketch, who: Person, at: Vector2, side: float, from_behind: bool, eyes_shut: bool) -> void:
	var hair := Look.HAIR[who.hair]
	var skin := Look.SKIN[who.skin]
	match who.cut:
		Person.Cut.BUN:
			on.disc(at + Vector2(-side * 0.14, -0.2), 0.1, hair, Look.INK, 0.03)
		Person.Cut.CURLS:
			for curl: Vector2 in [Vector2(-0.17, 0.02), Vector2(0.17, 0.02), Vector2(-0.13, -0.14), Vector2(0.13, -0.14), Vector2(0.0, -0.19)]:
				on.disc(at + curl, 0.1, hair, Look.INK, 0.03)
		Person.Cut.BRAIDS:
			for lock: float in [-1.0, 1.0]:
				for bead in 3:
					on.disc(at + Vector2(lock * (0.2 + bead * 0.015), 0.1 + bead * 0.085), 0.065 - bead * 0.008, hair, Look.INK, 0.025)
		Person.Cut.LONG:
			for lock: float in [-1.0, 1.0]:
				on.line(at + Vector2(lock * 0.15, 0.0), at + Vector2(lock * 0.17, 0.27), Look.INK, 0.17)
				on.line(at + Vector2(lock * 0.15, 0.0), at + Vector2(lock * 0.17, 0.25), hair, 0.11)
		Person.Cut.TUFT:
			for lock: Vector2 in [Vector2(-0.1, -0.16), Vector2(0.1, -0.17), Vector2(0.01, -0.2)]:
				on.disc(at + lock + Vector2(side * 0.05, 0.0), 0.09, hair, Look.INK, 0.03)
	if who.cut in [Person.Cut.SHORT, Person.Cut.TUFT, Person.Cut.BEARD]:
		for ear: float in [-1.0, 1.0]:
			on.disc(at + Vector2(ear * 0.21 - side * 0.04, 0.05), 0.05, skin, Look.INK, 0.025)
	on.disc(at, 0.22, hair, Look.INK, 0.035)
	if from_behind:
		if who.cut == Person.Cut.LONG:
			on.box(at.x - 0.22, at.y, 0.44, 0.3, hair, Look.INK, 0.035)
			on.disc(at, 0.2, hair)
		return
	var face := at + Vector2(side * 0.05, 0.045)
	if who.cut == Person.Cut.BEARD:
		on.disc(face + Vector2(0.0, 0.08), 0.165, hair, Look.INK, 0.03)
		on.disc(face + Vector2(0.0, -0.03), 0.17, hair)
		on.disc(face + Vector2(0.0, -0.015), 0.135, skin)
		on.line(face + Vector2(side * 0.05 - 0.055, 0.085), face + Vector2(side * 0.05 + 0.055, 0.085), hair, 0.05)
	else:
		on.disc(face, 0.16, skin)
	if who.cut in [Person.Cut.SHORT, Person.Cut.TUFT]:  # a fringe, combed to one side
		on.disc(at + Vector2(-0.06, -0.09), 0.1, hair)
		on.disc(at + Vector2(0.05, -0.11), 0.08, hair)
	for eye: float in [-0.06, 0.06]:
		var pupil := face + Vector2(eye + side * 0.05, 0.01)
		if eyes_shut:
			on.line(pupil + Vector2(-0.03, 0.0), pupil + Vector2(0.03, 0.0), Look.INK, 0.025)
		else:
			on.disc(pupil, 0.026, Look.INK)


func _draw_pack(hip: Vector2, side: float, from_behind: bool) -> void:
	var full := 0.16 + 0.14 * (1.0 - float(_who.pack.slots.count(Pack.EMPTY)) / World.SLOTS)
	if from_behind:
		box(hip.x - full * 0.65, hip.y - 0.1 - full, full * 1.3, full + 0.08, Look.LOG, Look.INK, 0.03)
	elif side != 0.0:
		box(hip.x - side * 0.2 - full * 0.4, hip.y - 0.12 - full, full * 0.8, full + 0.1, Look.LOG, Look.INK, 0.03)


# The tool is raised slowly and brought down fast, landing just as the piece comes off. Without one you use your hands.
func _draw_tool(hip: Vector2, side: float) -> void:
	if _who.task < 0 or (_who == _world.you and _who.pack.count(Items.tool[_who.task]) == 0):
		return
	var tool: int = Items.tool[_who.task]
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
		if slot != Pack.EMPTY:
			load.append(slot.x)
	for k in load.size():
		Icons.item(self, load[k], at * T + Vector2((k - load.size() * 0.5) * ICON, -ICON), ICON)
