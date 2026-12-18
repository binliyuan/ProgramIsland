extends Control

## 首页使用矢量装饰，按钮的图案随控件缩放，不依赖系统符号字体。
const GOLD := Color("#c9a260")
const INK := Color("#427977")
var motif: String
var tint: Color
var elapsed := 0.0

func _init(kind: String, color := INK) -> void:
	motif = kind
	tint = color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(kind == "pollen")

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.UP.rotated(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.28))
	draw_colored_polygon(points, color)

func _draw() -> void:
	var mid := size * 0.5
	match motif:
		"pollen":
			for i in 28:
				var t := fposmod(elapsed * (0.035 + 0.004 * (i % 8)) + i * 0.37, 1.0)
				var at := Vector2(fposmod(i * 0.618 + 0.15 * t, 1.0), 1.04 - t * 0.91)
				at.x += sin(i + t * 4.0) * 0.023
				var alpha := sin(t * PI) * (0.63 + 0.34 * sin(t * 16 + i))
				var r := 1.1 + (i % 4) * 0.42
				draw_circle(at * size, 3.0 * r, Color(1, 0.85, 0.48, 0.16 * alpha), true, -1, true)
				draw_circle(at * size, r, Color(1, 0.99, 0.83, alpha), true, -1, true)
				if i % 4 == 0:
					_star(at * size, 3.2 * r, Color(1, 1, 0.92, alpha))
		"frame":
			for x in [19.0, size.x - 19]:
				for y in [19.0, size.y - 19]:
					_star(Vector2(x, y), 6, GOLD)
			for side in [-1, 1]:
				var start := Vector2(mid.x + side * 81, 42)
				_star(start, 6, GOLD)
				draw_line(start + Vector2(side * 9, 0), start + Vector2(side * 72, 0), GOLD, 1, true)
				draw_circle(start + Vector2(side * 72, 0), 2, GOLD)
			_star(Vector2(mid.x, size.y - 38), 5, GOLD)
		"flourish":
			for side in [-1, 1]:
				_star(mid + Vector2(side * (mid.x - 28), 0), 8, tint)
				_star(mid + Vector2(side * (mid.x - 41), 0), 3, tint)
		"person":
			draw_circle(mid + Vector2(0, -5), 4.5, tint, false, 2, true)
			draw_arc(mid + Vector2(0, 9), 8, PI, TAU, 20, tint, 2, true)
		"lock":
			draw_arc(mid + Vector2(0, -3), 5, PI, TAU, 20, tint, 2, true)
			draw_rect(Rect2(mid - Vector2(7.5, 2), Vector2(15, 11)), tint, false, 2, true)
			draw_line(mid + Vector2(0, 1), mid + Vector2(0, 6), tint, 2, true)
		"eye", "hidden":
			draw_polyline(PackedVector2Array([mid + Vector2(-10, 0), mid + Vector2(-6, -4),
				mid + Vector2(-2, -6), mid + Vector2(2, -6), mid + Vector2(6, -4),
				mid + Vector2(10, 0), mid + Vector2(6, 4), mid + Vector2(2, 6),
				mid + Vector2(-2, 6), mid + Vector2(-6, 4), mid + Vector2(-10, 0)]), tint, 1.7, true)
			draw_circle(mid, 3.0, tint, true, -1, true)
			if motif == "hidden":
				draw_line(mid - Vector2(8, 9), mid + Vector2(8, 9), tint, 2, true)
		"left", "right", "down":
			var dir := Vector2.LEFT if motif == "left" else (Vector2.RIGHT if motif == "right" else Vector2.DOWN)
			var tip := dir * 4
			var side := dir.orthogonal() * 7
			draw_polyline(PackedVector2Array([mid - tip + side, mid + tip, mid - tip - side]), tint, 2.8, true)
		"play":
			draw_colored_polygon(PackedVector2Array([mid + Vector2(-4, -7), mid + Vector2(7, 0), mid + Vector2(-4, 7)]), tint)
		"pause":
			for dx in [-3, 3]:
				draw_line(mid + Vector2(dx, -6), mid + Vector2(dx, 6), tint, 3, true)
		"close":
			for dx in [-7, 7]:
				draw_line(mid - Vector2(dx, 7), mid + Vector2(dx, 7), tint, 2.3, true)
		"globe":
			draw_circle(mid, 9, tint, false, 1.6, true)
			draw_line(mid - Vector2(9, 0), mid + Vector2(9, 0), tint, 1.6, true)
			draw_set_transform(mid, 0, Vector2(0.5, 1))
			draw_circle(Vector2.ZERO, 9, tint, false, 2, true)
		"dot":
			draw_set_transform(mid, PI / 4)
			draw_rect(Rect2(-3, -3, 6, 6), tint)
		"active":
			draw_set_transform(mid, PI / 4)
			draw_rect(Rect2(-5, -5, 10, 10), tint, false, 1.4, true)
			draw_rect(Rect2(-3, -3, 6, 6), tint)
