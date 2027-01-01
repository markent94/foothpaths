class_name Sketch
extends Node2D
## Base for everything drawn in the valley. Shapes are described in tiles and drawn in pixels, so that
## outlines and antialiasing stay crisp.

const T := 48.0  # pixels per tile


func disc(at: Vector2, radius: float, fill: Color, edge := Color.TRANSPARENT, width := 0.04) -> void:
	if fill.a > 0.0:
		draw_circle(at * T, radius * T, fill, true, -1.0, true)
	if edge.a > 0.0:
		draw_arc(at * T, radius * T, 0.0, TAU, 28, edge, width * T, true)


func oval(at: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for k in 20:
		points.append((at + Vector2.from_angle(k * TAU / 20.0) * radii) * T)
	draw_colored_polygon(points, fill)


func poly(points: PackedVector2Array, fill: Color, edge := Color.TRANSPARENT, width := 0.04) -> void:
	var outline := PackedVector2Array()
	for point in points:
		outline.append(point * T)
	if fill.a > 0.0:
		draw_colored_polygon(outline, fill)
	if edge.a > 0.0:
		outline.append(outline[0])
		draw_polyline(outline, edge, width * T, true)


func box(x: float, y: float, w: float, h: float, fill: Color, edge := Color.TRANSPARENT, width := 0.04) -> void:
	poly(PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), fill, edge, width)


func line(from: Vector2, to: Vector2, color: Color, width := 0.04) -> void:
	draw_line(from * T, to * T, color, width * T, true)
