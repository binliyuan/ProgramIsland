extends Control

## 使用与判分相同的局部坐标绘制矢量样本。用户的框始终与画中物体同步缩放。
signal changed

const Training = preload("res://scripts/ai/training.gd")
const COLORS := [Color("f26950"), Color("409de8"), Color("1cbd94"), Color("a689f8"), Color("f8ac32"), Color("e95897")]
const INK := Color("1a3048")
const TIRE := Color("1b263c")
const GLASS := Color("97d7ed")
const MILK := Color("fff7d8")
const SAND := Color("df9362")

var config: Dictionary
var annotations: Array
var page := 0
var selected := 0
var editable := true
var guide := false
var _dragging := false
var _origin := Vector2.ZERO
var _tip := Vector2.ZERO

func setup(data: Dictionary, marks: Array) -> void:
	config = data
	annotations = marks
	size = Training.CANVAS
	clip_contents = true
	editable = config.annotate
	guide = config.guide
	mouse_default_cursor_shape = Control.CURSOR_CROSS if editable else Control.CURSOR_ARROW
	queue_redraw()

func show_page(index: int) -> void:
	page = clampi(index, 0, annotations.size() - 1)
	_dragging = false
	queue_redraw()

func undo() -> void:
	if editable and not annotations[page].is_empty():
		annotations[page].pop_back()
		changed.emit()
		queue_redraw()

func reset_page() -> void:
	if editable:
		annotations[page] = config.initial[page].duplicate(true)
		changed.emit()
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_origin = event.position.clamp(Vector2.ZERO, size)
			_tip = _origin
		elif _dragging:
			_dragging = false
			_tip = event.position.clamp(Vector2.ZERO, size)
			var rect := Rect2(_origin, _tip - _origin).abs()
			if rect.size.x >= 8 and rect.size.y >= 8:
				if annotations[page].size() < 32:
					annotations[page].append({"kind": config.labels[selected], "rect": rect})
					changed.emit()
			else:
				_remove_at(_origin)
		accept_event()
		queue_redraw()
	elif event is InputEventMouseMotion and _dragging:
		_tip = event.position.clamp(Vector2.ZERO, size)
		accept_event()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_remove_at(event.position)
		accept_event()

func _remove_at(point: Vector2) -> void:
	for i in range(annotations[page].size() - 1, -1, -1):
		if annotations[page][i].rect.has_point(point):
			annotations[page].remove_at(i)
			changed.emit()
			queue_redraw()
			return

func _draw() -> void:
	if config.is_empty():
		return
	var scene: String = config.scene
	_background(scene)
	for target: Dictionary in config.frames[page]:
		var rect: Rect2 = target.rect
		draw_rect(Rect2(rect.position + Vector2(2, rect.size.y - 4), Vector2(rect.size.x, 7)), Color("0f294327"))
		draw_set_transform(rect.position, 0, rect.size / 100.0)
		_object(target.kind, int(target.style))
		draw_set_transform(Vector2.ZERO)
	if scene == "雨夜" or scene == "雪地":
		var rng := RandomNumberGenerator.new()
		rng.seed = config.key * 13 + page
		for i in 170:
			var p := Vector2(rng.randf_range(0, size.x), rng.randf_range(0, size.y))
			if scene == "雪地":
				draw_circle(p, 1.7, Color("ffffffa0"))
			else:
				draw_line(p, p + Vector2(-2, 7), Color("d0eeff66"), 1.1, true)
	if guide:
		for target: Dictionary in config.frames[page]:
			var rect: Rect2 = target.rect
			for edge in 4:
				draw_dashed_line(rect.get_support(Vector2(-1, -1).rotated(edge * PI / 2)),
					rect.get_support(Vector2(-1, -1).rotated((edge + 1) * PI / 2)), Color.WHITE, 1.7, 5)
	for box: Dictionary in annotations[page]:
		_box(box.rect, config.labels.find(box.kind))
	if _dragging:
		_box(Rect2(_origin, _tip - _origin).abs(), selected)

func _box(rect: Rect2, index: int) -> void:
	var hue: Color = COLORS[index]
	draw_rect(rect, Color(hue, 0.09))
	draw_rect(rect, Color("10182ccd"), false, 4.2)
	draw_rect(rect, hue, false, 2.4)
	# 数字在深浅背景中都能辨认，和右侧的类别编号对应。
	var pos := Vector2(rect.position.x + 9, maxf(10, rect.position.y - 9))
	draw_circle(pos, 9, INK)
	draw_circle(pos, 9, hue, false, 1.5, true)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-4, 5), str(index + 1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func _background(scene: String) -> void:
	var night := scene == "雨夜"
	var sunset := scene == "黄昏"
	var sky := Color("21395e") if night else (Color("ffc57e") if sunset else Color("b9e6f1"))
	var road := Color("355678") if night else Color("808fa3")
	var horizon := Color("4b748c") if night else Color("8bbeca")
	draw_rect(Rect2(Vector2.ZERO, size), sky)
	draw_circle(Vector2(468 - page * 150, 38), 22, MILK)
	var field := scene in ["牧场", "雪地", "海湾"]
	if field:
		for i in 7:
			var x := 99 * i - 30
			var y := 18 + (i * 43 + int(config.key)) % 32
			_polygon([x - 90, 95, x, y, x + 90, 95], Color("93beab") if i % 2 else horizon)
			_polygon([x - 14, y + 12, x, y, x + 14, y + 12], Color("e4f3f2"))
		var land := Color("97c983") if scene == "牧场" else Color("dbeef8")
		draw_rect(Rect2(0, 83, 576, 241), land)
		if scene == "海湾":
			var full_sea: bool = config.labels.size() == 1 and config.labels[0] == "船"
			draw_rect(Rect2(0, 76, 576, 248 if full_sea else 44), Color("40a2c9"))
			for i in (76 if full_sea else 14):
				var y := 88 + i % 4 * 8 + floori(i / 12.0) * 36
				var x := i % 12 * 49 - 10 + i % 7 * 3
				draw_line(Vector2(x, y), Vector2(x + 23, y), Color("ade2ed"), 2)
			if full_sea:
				return
			draw_rect(Rect2(0, 116, 576, 9), Color("c59968"))
	else:
		for i in 11:
			var x := 55 * i - 5
			var top := 12 + (i * 37 + page * 16 + int(config.key)) % 47
			if scene == "机场":
				top = 51 if i != 9 else 12
			draw_rect(Rect2(x, top, 56, 116 - top), horizon.darkened(0.09 * (i % 3)))
			for j in 3:
				for k in 3:
					if (i + k + j) % 4:
						draw_rect(Rect2(x + 8 + j * 14, top + 7 + k * 13, 8, 7), Color("ffdb91") if night else Color("ccedf3"))
		draw_rect(Rect2(0, 101, 576, 223), Color("607e99") if night else Color("d1c7b9"))
		draw_rect(Rect2(0, 237, 576, 87), Color("233955") if night else Color("bcc6cf"))
	if not field or scene == "海湾":
		draw_rect(Rect2(0, 125, 576, 104), road)
		if scene == "路口":
			draw_rect(Rect2(200, 81, 178, 250), road)
			for i in 7:
				draw_rect(Rect2(206 + 25 * i, 232, 16, 42), Color("e6edf2"))
		for row in [125, 221]:
			draw_dashed_line(Vector2(0, row), Vector2(576, row), Color("ffe2b8"), 3, 24)
	else:
		for i in 16:
			draw_line(Vector2(30 * i, 134 + i * 11), Vector2(30 * i + 16, 134 + i * 11), Color("ffffff77"), 3)
	if sunset:
		draw_rect(Rect2(0, 0, 576, 324), Color("e8864422"))

# 所有形状采用 100×100 物体坐标。每个类别带轮廓、材质色块和识别细节。
func _polygon(coords: Array, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(points, fill)

func _line(x: float, y: float, x2: float, y2: float, hue: Color, width := 4.0) -> void:
	draw_line(Vector2(x, y), Vector2(x2, y2), hue, width, true)

func _object(kind: String, variant: int) -> void:
	var paint: Color = [Color("fa7555"), Color("439fe9"), Color("ffc443"), Color("20b8a8"), Color("ea7baa"), Color("fff1dd")][variant % 6]
	var coat: Color = [Color("ed9e50"), Color("7f6555"), Color("edc482"), Color("7a90aa")][variant % 4]
	match kind:
		"汽车", "货车", "公交车":
			_vehicle(kind, paint)
		"自行车", "摩托车":
			_two_wheels(kind == "摩托车", paint)
		"行人":
			var lean := 8 if variant % 2 else 0
			_line(40, 54, 34 - lean, 92, INK, 16)
			_line(58, 55, 62 + lean, 92, INK, 16)
			_line(32 - lean, 96, 47 - lean, 96, TIRE, 7)
			_line(60 + lean, 96, 75 + lean, 96, TIRE, 7)
			_line(29, 32, 9, 61, SAND, 13)
			_line(68, 34, 91, 62, SAND, 13)
			_polygon([13, 38, 28, 25, 69, 25, 84, 39, 70, 45, 72, 61, 26, 61, 27, 45], paint)
			_polygon([29, 2, 63, 3, 70, 14, 62, 23, 42, 24, 30, 18], SAND)
			_polygon([27, 15, 27, 5, 46, 0, 63, 2, 74, 9, 42, 8], INK)
		"船":
			_polygon([0, 60, 100, 60, 82, 96, 17, 96], INK)
			_polygon([2, 64, 97, 64, 90, 80, 9, 80], paint)
			draw_rect(Rect2(19, 34, 56, 27), MILK)
			draw_rect(Rect2(33, 17, 26, 18), MILK)
			draw_rect(Rect2(41, 0, 7, 18), paint)
			for i in 5:
				draw_rect(Rect2(23 + 10 * i, 42, 7, 10), INK)
			_line(4, 98, 91, 98, GLASS)
		"飞机":
			_polygon([37, 51, 16, 0, 28, 0, 61, 51], paint.darkened(0.25))
			_polygon([2, 50, 0, 16, 10, 16, 23, 43, 80, 43, 94, 47, 100, 58, 80, 66, 15, 64], INK)
			_polygon([3, 48, 3, 20, 8, 20, 21, 45, 83, 45, 97, 57, 79, 62, 16, 61], MILK)
			_polygon([43, 54, 69, 54, 27, 99, 13, 99], paint)
			for i in 10:
				draw_rect(Rect2(22 + i * 7, 47, 4, 5), INK)
		"长椅":
			for i in [12, 82]:
				draw_rect(Rect2(i, 3, 6, 97), INK)
			for i in 3:
				draw_rect(Rect2(4, 1 + i * 17, 92, 15), Color("b15e36"))
				draw_rect(Rect2(4, 1 + i * 17, 92, 4), SAND)
			draw_rect(Rect2(0, 57, 100, 15), Color("814d35"))
			draw_rect(Rect2(0, 57, 100, 6), SAND)
		"信号灯", "路灯":
			_line(51, 4, 51, 98, INK, 10)
			_line(28, 98, 72, 98, INK, 4)
			if kind == "信号灯":
				draw_rect(Rect2(14, 0, 72, 66), INK)
				for i in 3:
					var light: Color = [Color("ff684c"), Color("ffce52"), Color("55e7a2")][i]
					draw_rect(Rect2(29, i * 21 + 5, 42, 15), light if i == variant % 3 else light.darkened(0.58))
			else:
				_polygon([4, 9, 48, 0, 96, 9, 80, 40, 20, 40], INK)
				_polygon([14, 11, 87, 11, 72, 35, 28, 35], Color("ffe48e"))
		"雨伞":
			_line(50, 1, 50, 91, INK, 5)
			draw_arc(Vector2(41, 89), 9, 0, PI, 10, INK, 5, true)
			_polygon([0, 52, 10, 24, 31, 10, 50, 6, 72, 10, 90, 24, 100, 52, 77, 47, 50, 52, 25, 47], paint)
			_polygon([25, 47, 33, 22, 50, 6, 68, 24, 77, 47, 50, 52], paint.darkened(0.20))
		"猫", "狗":
			_pet(kind == "狗", coat)
		"松树":
			draw_rect(Rect2(43, 63, 14, 37), Color("995636"))
			for i in 3:
				var edge := 17 - 8 * i
				_polygon([edge, 40 + 22 * i, 50, 22 * i, 100 - edge, 40 + 22 * i], Color("24835c").darkened(0.13 * i))
		"盆栽":
			for point in [Vector2(50, 18), Vector2(24, 35), Vector2(76, 35)]:
				_line(50, 72, point.x, point.y, Color("19634d"), 8)
				draw_circle(point, 19, Color("328f61"))
				draw_circle(point - Vector2(2, 5), 12, Color("86c963"))
			_polygon([19, 66, 81, 66, 72, 99, 28, 99], Color("c75c36"))
			draw_rect(Rect2(14, 62, 72, 12), SAND)

func _vehicle(kind: String, paint: Color) -> void:
	if kind == "汽车":
		_polygon([0, 78, 2, 38, 14, 33, 23, 4, 56, 4, 75, 33, 96, 40, 100, 58, 99, 78], paint)
		_polygon([18, 33, 26, 9, 39, 9, 39, 33], INK)
		_polygon([43, 9, 55, 9, 70, 33, 43, 33], INK)
		_line(40, 41, 47, 41, MILK, 2)
	elif kind == "公交车":
		draw_rect(Rect2(1, 2, 98, 78), paint)
		draw_rect(Rect2(1, 48, 98, 13), MILK)
		for i in 6:
			draw_rect(Rect2(4 + 14 * i, 12, 12, 31), INK)
		draw_rect(Rect2(88, 11, 11, 34), GLASS)
		draw_rect(Rect2(58, 14, 12, 66), INK)
		draw_rect(Rect2(60, 18, 8, 33), GLASS)
	else:
		draw_rect(Rect2(0, 0, 64, 70), Color("f3ebd7"))
		for i in 6:
			_line(7 + i * 10, 5, 7 + i * 10, 63, Color("cdc7bc"), 1.6)
		_polygon([66, 79, 66, 22, 90, 22, 99, 49, 99, 79], paint)
		_polygon([71, 29, 86, 29, 94, 49, 71, 49], INK)
		draw_rect(Rect2(0, 69, 81, 11), INK)
	draw_rect(Rect2(92, 57, 7, 10), MILK)
	for x in [20, 80]:
		_wheel(x, 81, 17, 0.51, false)

func _wheel(x: float, y: float, radius: float, aspect: float, open: bool) -> void:
	var points := PackedVector2Array()
	for i in 25:
		var angle := TAU * i / 24.0
		points.append(Vector2(x + cos(angle) * radius * aspect, y + sin(angle) * radius))
	if not open:
		draw_colored_polygon(points, TIRE)
	draw_polyline(points, TIRE, 3.8, true)
	draw_circle(Vector2(x, y), 4, GLASS)

func _two_wheels(motor: bool, paint: Color) -> void:
	for x in [17, 83]:
		_wheel(x, 73, 24, 0.6, not motor)
	_line(17, 73, 31, 35, paint, 5)
	_line(17, 73, 47, 73, paint, 5)
	_line(47, 73, 31, 28, paint, 5)
	_line(31, 35, 69, 35, paint, 5)
	_line(47, 73, 69, 35, paint, 5)
	_line(83, 73, 65, 10, INK, 4)
	_line(63, 10, 78, 3, INK, 5)
	_line(19, 26, 37, 26, TIRE, 7)
	if motor:
		_polygon([34, 30, 52, 17, 69, 22, 74, 43, 60, 69, 39, 69, 14, 27], paint)
		draw_rect(Rect2(37, 47, 23, 21), INK)
		draw_circle(Vector2(75, 28), 7, MILK)

func _pet(dog: bool, coat: Color) -> void:
	_line(25, 48, 6, 26, coat, 9)
	_line(6, 26, 8, 8 if not dog else 23, coat, 9)
	for x in [22, 33, 59, 70]:
		_line(x, 57, x, 96, coat.darkened(0.15 if x in [33, 70] else 0), 10)
	draw_rect(Rect2(16, 36, 58, 40), coat)
	draw_circle(Vector2(63, 63), 13, MILK)
	if not dog:
		_polygon([52, 21, 51, 1, 72, 17, 94, 0, 94, 32], coat)
	draw_circle(Vector2(73, 31), 23, coat)
	if dog:
		draw_circle(Vector2(60, 18), 14, coat.darkened(0.4))
		draw_rect(Rect2(72, 31, 27, 16), MILK)
		_line(54, 50, 79, 52, Color("d24935"), 7)
	else:
		draw_circle(Vector2(66, 29), 3.4, INK)
		_line(74, 41, 55, 46, MILK, 1.8)
		_line(74, 38, 53, 35, MILK, 1.8)
	draw_circle(Vector2(82, 29), 3.4, INK)
	draw_circle(Vector2(96 if dog else 75, 36), 3.7, TIRE)
