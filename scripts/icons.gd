class_name Icons
extends Object
## Small pictograms of everything you can carry, drawn onto any canvas. Each fills a square that is
## `u` pixels wide with its top-left corner at `at`.

const EDGE := Color("1d140e")


static func item(on: CanvasItem, which: int, at: Vector2, u: float) -> void:
	if which in Items.materials:
		_material(on, which, at, u)
	else:
		_made(on, which, at, u)


static func _material(on: CanvasItem, which: int, at: Vector2, u: float) -> void:
	var fill: Color = Items.tint[which]
	match which:
		World.Item.WATER:
			# A drop: a point on top of a round belly, joined where the sides touch the circle.
			var drop := PackedVector2Array([at + Vector2(0.5, 0.08) * u])
			for k in 17:
				drop.append(at + (Vector2(0.5, 0.62) + Vector2.from_angle(lerpf(-PI / 6.0, PI * 7.0 / 6.0, k / 16.0)) * 0.27) * u)
			_shape(on, drop, fill)
			on.draw_arc(at + Vector2(0.5, 0.62) * u, 0.15 * u, PI * 0.55, PI * 0.95, 6, Color(1.0, 1.0, 1.0, 0.7), 1.0, true)
		World.Item.WOOD:
			on.draw_circle(at + Vector2(0.22, 0.5) * u, 0.2 * u, fill)
			on.draw_rect(Rect2(at + Vector2(0.22, 0.3) * u, Vector2(0.56, 0.4) * u), fill)
			on.draw_circle(at + Vector2(0.78, 0.5) * u, 0.2 * u, Look.CUT)
			on.draw_arc(at + Vector2(0.78, 0.5) * u, 0.2 * u, 0.0, TAU, 20, EDGE, 1.0, true)
		World.Item.STONE:
			_shape(on, _points(at, u, [0.12, 0.72, 0.28, 0.3, 0.6, 0.18, 0.88, 0.5, 0.78, 0.82, 0.25, 0.82]), fill)
			on.draw_line(at + Vector2(0.28, 0.3) * u, at + Vector2(0.5, 0.52) * u, Look.ROCK_LIGHT, 1.0, true)
		World.Item.FOOD:
			on.draw_line(at + Vector2(0.5, 0.32) * u, at + Vector2(0.8, 0.14) * u, Color("7fbf6a"), 2.0, true)
			for berry: Vector2 in [Vector2(0.36, 0.64), Vector2(0.68, 0.54)]:
				on.draw_circle(at + berry * u, 0.2 * u, fill)
				on.draw_arc(at + berry * u, 0.2 * u, 0.0, TAU, 20, EDGE, 1.0, true)


static func _made(on: CanvasItem, which: int, at: Vector2, u: float) -> void:
	match which:
		World.Item.AXE:
			_handle(on, at, u)
			_shape(on, _points(at, u, [0.52, 0.16, 0.72, 0.08, 0.94, 0.36, 0.78, 0.56, 0.66, 0.34]), Look.STEEL)
		World.Item.PICK:
			_handle(on, at, u)
			_shape(on, _points(at, u, [0.3, 0.16, 0.6, 0.12, 0.84, 0.3, 0.92, 0.66, 0.72, 0.4, 0.54, 0.26]), Look.STEEL)
		World.Item.BASKET:
			on.draw_arc(at + Vector2(0.5, 0.5) * u, 0.32 * u, PI, TAU, 16, Look.BARK, 0.08 * u, true)
			_shape(on, _points(at, u, [0.1, 0.48, 0.9, 0.48, 0.78, 0.88, 0.22, 0.88]), Look.TIMBER)
			for y: float in [0.6, 0.74]:
				on.draw_line(at + Vector2(0.18, y) * u, at + Vector2(0.82, y) * u, Look.LOG_DARK, 1.0, true)
		World.Item.BUCKET:
			on.draw_arc(at + Vector2(0.5, 0.4) * u, 0.3 * u, PI, TAU, 16, Look.STEEL, 0.05 * u, true)
			_shape(on, _points(at, u, [0.16, 0.38, 0.84, 0.38, 0.74, 0.9, 0.26, 0.9]), Look.LOG)
			on.draw_line(at + Vector2(0.2, 0.56) * u, at + Vector2(0.8, 0.56) * u, Look.STEEL, 0.07 * u, true)
		World.Item.FIRE:
			on.draw_line(at + Vector2(0.16, 0.86) * u, at + Vector2(0.84, 0.72) * u, Look.BARK, 0.12 * u, true)
			on.draw_line(at + Vector2(0.84, 0.86) * u, at + Vector2(0.16, 0.72) * u, Look.LOG, 0.12 * u, true)
			on.draw_colored_polygon(_points(at, u, [0.24, 0.72, 0.3, 0.42, 0.42, 0.5, 0.52, 0.08, 0.7, 0.44, 0.78, 0.72]), Look.FLAME)
			on.draw_colored_polygon(_points(at, u, [0.38, 0.72, 0.5, 0.38, 0.64, 0.72]), Look.BLAZE)
		World.Item.LANTERN:
			on.draw_arc(at + Vector2(0.5, 0.26) * u, 0.16 * u, PI, TAU, 12, Look.STEEL, 0.06 * u, true)
			_shape(on, _points(at, u, [0.28, 0.3, 0.72, 0.3, 0.78, 0.84, 0.22, 0.84]), Look.BLAZE)
			on.draw_line(at + Vector2(0.24, 0.3) * u, at + Vector2(0.76, 0.3) * u, EDGE, 0.1 * u, true)
			on.draw_line(at + Vector2(0.18, 0.86) * u, at + Vector2(0.82, 0.86) * u, EDGE, 0.1 * u, true)
		World.Item.WALL:
			_shape(on, _points(at, u, [0.06, 0.36, 0.94, 0.36, 0.94, 0.84, 0.06, 0.84]), Look.LOG)
			for y: float in [0.52, 0.68]:
				on.draw_line(at + Vector2(0.06, y) * u, at + Vector2(0.94, y) * u, Look.LOG_DARK, 1.0, true)
			_shape(on, _points(at, u, [0.06, 0.18, 0.94, 0.18, 0.94, 0.36, 0.06, 0.36]), Look.WALL_TOP)
		World.Item.DOOR:
			_shape(on, _points(at, u, [0.22, 0.08, 0.78, 0.08, 0.78, 0.92, 0.22, 0.92]), Look.TIMBER)
			for x: float in [0.41, 0.59]:
				on.draw_line(at + Vector2(x, 0.08) * u, at + Vector2(x, 0.92) * u, Look.LOG_DARK, 1.0, true)
			on.draw_circle(at + Vector2(0.69, 0.52) * u, 0.06 * u, Look.BLAZE)
		World.Item.BED:
			_shape(on, _points(at, u, [0.2, 0.05, 0.8, 0.05, 0.8, 0.95, 0.2, 0.95]), Look.LOG_DARK)
			_shape(on, _points(at, u, [0.29, 0.12, 0.71, 0.12, 0.71, 0.36, 0.29, 0.36]), Color.WHITE)
			_shape(on, _points(at, u, [0.25, 0.42, 0.75, 0.42, 0.75, 0.9, 0.25, 0.9]), Look.RUG)
		World.Item.PLANKS:
			_shape(on, _points(at, u, [0.1, 0.16, 0.9, 0.16, 0.9, 0.84, 0.1, 0.84]), Look.TIMBER)
			on.draw_rect(Rect2(at + Vector2(0.5, 0.18) * u, Vector2(0.38, 0.32) * u), Look.CUT)
			on.draw_rect(Rect2(at + Vector2(0.12, 0.5) * u, Vector2(0.38, 0.32) * u), Look.CUT)
			for k: float in [0.1, 0.22]:
				for corner: Vector2 in [Vector2(0.5, 0.16), Vector2(0.1, 0.5)]:
					on.draw_line(at + (corner + Vector2(k, 0.0)) * u, at + (corner + Vector2(k, 0.34)) * u, Look.LOG_DARK, 1.0, true)
				for corner: Vector2 in [Vector2(0.1, 0.16), Vector2(0.5, 0.5)]:
					on.draw_line(at + (corner + Vector2(0.0, k)) * u, at + (corner + Vector2(0.4, k)) * u, Look.LOG_DARK, 1.0, true)
		World.Item.PAVING:
			_shape(on, _points(at, u, [0.08, 0.16, 0.92, 0.16, 0.92, 0.84, 0.08, 0.84]), Look.PATH)
			for stone: Array in [[0.15, 0.22, 0.48, 0.2, 0.5, 0.48, 0.14, 0.46], [0.56, 0.22, 0.86, 0.24, 0.85, 0.5, 0.57, 0.48], [0.14, 0.54, 0.4, 0.55, 0.42, 0.79, 0.16, 0.78], [0.49, 0.56, 0.86, 0.57, 0.84, 0.78, 0.5, 0.79]]:
				_shape(on, _points(at, u, stone), Look.ROCK_LIGHT)
		World.Item.LOGS:
			for log: Vector2 in [Vector2(0.3, 0.36), Vector2(0.18, 0.62), Vector2(0.42, 0.62)]:
				on.draw_line(at + log * u, at + (log + Vector2(0.42, -0.1)) * u, EDGE, 0.28 * u, true)
				on.draw_line(at + log * u, at + (log + Vector2(0.42, -0.1)) * u, Look.LOG, 0.22 * u, true)
				on.draw_circle(at + log * u, 0.14 * u, EDGE)
				on.draw_circle(at + log * u, 0.11 * u, Look.CUT)
			on.draw_line(at + Vector2(0.62, 0.12) * u, at + Vector2(0.7, 0.72) * u, Look.CREAM, 0.07 * u, true)
		World.Item.GAMES:
			_shape(on, _points(at, u, [0.1, 0.12, 0.9, 0.12, 0.9, 0.88, 0.1, 0.88]), Look.CREAM)
			for k in 9:
				if k % 2 == 0:
					@warning_ignore("integer_division")
					on.draw_rect(Rect2(at + Vector2(0.14 + k % 3 * 0.24, 0.16 + k / 3 * 0.23) * u, Vector2(0.24, 0.23) * u), Look.BARK)
			on.draw_circle(at + Vector2(0.5, 0.275) * u, 0.1 * u, Look.RUG)
			on.draw_circle(at + Vector2(0.74, 0.5) * u, 0.1 * u, EDGE)
		World.Item.DRUM:
			_shape(on, _points(at, u, [0.14, 0.28, 0.24, 0.84, 0.5, 0.92, 0.76, 0.84, 0.86, 0.28]), Look.RUG)
			for x: float in [0.2, 0.5]:
				on.draw_polyline(_points(at, u, [x, 0.4, x + 0.15, 0.8, x + 0.3, 0.4]), Look.CREAM, 1.0, true)
			_shape(on, _points(at, u, [0.1, 0.28, 0.26, 0.14, 0.5, 0.1, 0.74, 0.14, 0.9, 0.28, 0.74, 0.4, 0.5, 0.44, 0.26, 0.4]), Look.CREAM)
		World.Item.FLOWERS:
			on.draw_line(at + Vector2(0.5, 0.45) * u, at + Vector2(0.5, 0.95) * u, Color("7fbf6a"), 0.08 * u, true)
			on.draw_circle(at + Vector2(0.64, 0.74) * u, 0.1 * u, Color("7fbf6a"))
			for k in 5:
				on.draw_circle(at + (Vector2(0.5, 0.36) + Vector2.from_angle(k * TAU / 5.0 - PI * 0.5) * 0.2) * u, 0.15 * u, Look.COATS[5])
			on.draw_circle(at + Vector2(0.5, 0.36) * u, 0.12 * u, Look.BLAZE)


static func _handle(on: CanvasItem, at: Vector2, u: float) -> void:
	on.draw_line(at + Vector2(0.16, 0.92) * u, at + Vector2(0.7, 0.2) * u, Look.LOG, 0.1 * u, true)


static func _shape(on: CanvasItem, points: PackedVector2Array, fill: Color) -> void:
	on.draw_colored_polygon(points, fill)
	points.append(points[0])
	on.draw_polyline(points, EDGE, 1.0, true)


static func _points(at: Vector2, u: float, flat: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in range(0, flat.size(), 2):
		points.append(at + Vector2(flat[k], flat[k + 1]) * u)
	return points
