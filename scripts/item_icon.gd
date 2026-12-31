class_name ItemIcon
extends Control
## A small pictogram of one item: berries, a water drop, a log, a stack of planks or a stone.

var _item: int  # Sim.Item


func _init(item: int, side := 20.0) -> void:
	_item = item
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var u := minf(size.x, size.y)  # the icon is drawn on a unit square scaled by u
	var fill := Look.ITEM_COLORS[_item]
	var edge := Color("1d140e")
	match _item:
		Sim.Item.WATER:
			# A drop: a point on top of a round belly, joined where the sides touch the circle.
			var drop := PackedVector2Array([Vector2(0.5, 0.08) * u])
			for k in 17:
				drop.append((Vector2(0.5, 0.62) + Vector2.from_angle(lerpf(-PI / 6.0, PI * 7.0 / 6.0, k / 16.0)) * 0.27) * u)
			draw_colored_polygon(drop, fill)
			drop.append(drop[0])
			draw_polyline(drop, edge, 1.0, true)
			draw_arc(Vector2(0.5, 0.62) * u, 0.15 * u, PI * 0.55, PI * 0.95, 6, Color(1.0, 1.0, 1.0, 0.7), 1.0, true)
		Sim.Item.WOOD:
			draw_circle(Vector2(0.22, 0.5) * u, 0.2 * u, fill)
			draw_rect(Rect2(Vector2(0.22, 0.3) * u, Vector2(0.56, 0.4) * u), fill)
			draw_circle(Vector2(0.78, 0.5) * u, 0.2 * u, Color("d2a565"))
			draw_arc(Vector2(0.78, 0.5) * u, 0.2 * u, 0.0, TAU, 20, edge, 1.0, true)
		Sim.Item.PLANKS:
			for row in 3:
				var board := Rect2(Vector2(0.1, 0.16 + row * 0.24) * u, Vector2(0.8, 0.2) * u)
				draw_rect(board, fill)
				draw_rect(board, edge, false, 1.0)
		Sim.Item.STONE:
			var shape := PackedVector2Array([Vector2(0.12, 0.72) * u, Vector2(0.28, 0.3) * u, Vector2(0.6, 0.18) * u, Vector2(0.88, 0.5) * u, Vector2(0.78, 0.82) * u, Vector2(0.25, 0.82) * u])
			draw_colored_polygon(shape, fill)
			shape.append(shape[0])
			draw_polyline(shape, edge, 1.0, true)
			draw_line(Vector2(0.28, 0.3) * u, Vector2(0.5, 0.52) * u, Look.ROCK_LIGHT, 1.0, true)
		Sim.Item.FOOD:
			draw_line(Vector2(0.5, 0.32) * u, Vector2(0.8, 0.14) * u, Color("7fbf6a"), 2.0, true)
			for berry: Vector2 in [Vector2(0.36, 0.64), Vector2(0.68, 0.54)]:
				draw_circle(berry * u, 0.2 * u, fill)
				draw_arc(berry * u, 0.2 * u, 0.0, TAU, 20, edge, 1.0, true)
