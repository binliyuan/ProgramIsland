extends Control

## 只读的小地图与棋盘共用关卡数据，选关时不实例化 3D 模型。
var level: Dictionary

func _init(data: Dictionary) -> void:
	level = data
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(70, 48)
	resized.connect(queue_redraw)

func _draw() -> void:
	var rows = level.map
	var cells := Vector2(rows[0].length(), rows.size())
	var pitch := minf(32 if size.y > 96 else 12, minf(size.x / cells.x, size.y / cells.y))
	var origin := (size - cells * pitch) * 0.5
	for y in rows.size():
		for x in rows[y].length():
			var mark: String = rows[y][x]
			if mark == ".":
				continue
			var corner := origin + Vector2(x, y) * pitch
			var tint := Color("#a4c8e4")
			if mark == "V":
				tint = Color("#f19371")
			elif mark == "^":
				tint = Color("#152641")
			elif mark == "S":
				tint = Color("#55f3c1")
			draw_rect(Rect2(corner, Vector2.ONE * pitch * 0.88), tint)
			if mark == "*":
				draw_circle(corner + Vector2.ONE * pitch * 0.44, pitch * 0.33, Color("#993bc4"))
			if Vector2i(x, y) == level.goal:
				draw_circle(corner + Vector2.ONE * pitch * 0.44, pitch * 0.45, Color("#ffcb49"))
