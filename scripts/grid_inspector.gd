extends Control

## 俯视图读取实时棋盘，旋转镜头不会改变地图坐标。
var level: Dictionary
var board
var selected := Vector2i(-1, -1)
var origin := Vector2.ZERO
var pitch := 1.0

func _init(data: Dictionary) -> void:
	level = data
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_CROSS
	resized.connect(queue_redraw)
	mouse_exited.connect(func():
		selected = Vector2i(-1, -1)
		queue_redraw()
	)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenTouch:
		selected = Vector2i(((event.position - origin) / pitch).floor())
		queue_redraw()

func _cell_name(point: Vector2i) -> String:
	if board.gems.has(point):
		return "晶体"
	if board.markers.has(point):
		return "路标"
	if board.sleds.has(point):
		return "载具"
	if board.animals.has(point):
		return {"colony": "栖息地", "hungry": "企鹅", "normal": "企鹅"}.get(board.animals[point], "企鹅")
	if level.goal == point:
		return "信标"
	if board.start_cell == point:
		return "起点"
	if board.tiles.has(point):
		return "道路"
	return "裂缝" if level.map[point.y][point.x] == "^" else "空地"

func _draw() -> void:
	if not is_instance_valid(board) or size.x < 80 or size.y < 100:
		return
	var font := get_theme_default_font()
	var extent := Vector2i(level.map[0].length(), level.map.size())
	pitch = minf(52.0, minf((size.x - 56.0) / extent.x, (size.y - 110.0) / extent.y))
	if pitch < 1.0:
		return
	origin = ((size - Vector2(extent) * pitch) / 2.0 + Vector2(8, 7)).round()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#142541"))
	var cursor := selected if Rect2i(Vector2i.ZERO, extent).has_point(selected) else board.robot_position as Vector2i
	var desc := "(%d, %d)   %s" % [cursor.x, cursor.y, _cell_name(cursor)]
	draw_string(font, Vector2(14, 23), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffe29d"))
	draw_string(font, Vector2(0, 23), "朝向 " + ["东", "南", "西", "北"][posmod(board.heading, 4)],
		HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14, 15, Color("#bbdfed"))
	var every := maxi(1, ceili(22.0 / pitch))
	for x in range(0, extent.x, every):
		draw_string(font, origin + Vector2((x + 0.5) * pitch - 15, -6), str(x),
			HORIZONTAL_ALIGNMENT_CENTER, 30, 13, Color("#a5bddc"))
	for y in extent.y:
		if y % every == 0:
			draw_string(font, origin + Vector2(-26, (y + 0.5) * pitch + 4), str(y),
				HORIZONTAL_ALIGNMENT_RIGHT, 21, 13, Color("#a5bddc"))
		for x in extent.x:
			var cell := Vector2i(x, y)
			var corner := origin + Vector2(cell) * pitch
			var middle := corner + Vector2.ONE * pitch * 0.5
			var area := Rect2(corner, Vector2.ONE * pitch).grow(-0.65)
			var tint := Color("#243954")
			if board.tiles.has(cell):
				tint = Color("#99bad5")
			if cell == board.start_cell:
				tint = Color("#4bc3ad")
			if cell == level.goal:
				tint = Color("#fbc459")
			if board.sleds.has(cell):
				tint = Color("#f58b66")
			draw_rect(area, tint)
			if board.gems.has(cell):
				draw_circle(middle, pitch * 0.26, Color("#8727ad"))
			elif board.markers.has(cell):
				draw_circle(middle, pitch * 0.23, Color("#1950c9"))
			elif board.animals.has(cell):
				draw_circle(middle, pitch * 0.32, Color("#1a213b"))
				draw_circle(middle + Vector2.DOWN * pitch * 0.08, pitch * 0.20, Color("#fff3d2"))
			elif level.map[y][x] == "^":
				draw_line(corner + Vector2(0.3, 0.1) * pitch, corner + Vector2(0.7, 0.9) * pitch, Color("#ff9467"), 2)
			if cell == board.robot_position:
				var heading: Vector2 = Vector2.RIGHT.rotated(board.heading * PI / 2.0)
				var flank := heading.orthogonal() * pitch * 0.26
				var rear := middle - heading * pitch * 0.26
				draw_colored_polygon(PackedVector2Array([middle + heading * pitch * 0.38, rear + flank,
					middle - heading * pitch * 0.10, rear - flank]), Color("#102445"))
			if cell == cursor:
				draw_rect(area, Color("#fff5d9"), false, 1.8)
	draw_string(font, Vector2(0, size.y - 13), "左上角为 (0, 0)    横向 x 向右增加    纵向 y 向下增加",
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color("#c0d5f4"))
