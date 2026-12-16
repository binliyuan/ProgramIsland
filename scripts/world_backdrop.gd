extends Control

## 棋盘下的静态风景。高度固定为 600 个绘图单位，宽度跟随预览窗。
## 只在换关或改变尺寸时生成 CanvasItem 绘制命令，不在逐帧逻辑中生成纹理。
const SKY := {
	2: ["276581", "86c8b5", "71ad9e", "174656"],
	3: ["2c294c", "af4d5f", "dc805a", "422a40"],
	4: ["4394ae", "ead69b", "e4b366", "7e6948"],
	5: ["1d6f9e", "7ecedf", "a8dfdd", "095176"],
	6: ["337ba7", "8acbc8", "a1d1bc", "346875"],
	7: ["403f75", "b67797", "f7ae76", "434771"],
	8: ["122443", "344781", "965e96", "23335d"],
	9: ["201942", "6a458f", "ab73b1", "3c2e63"],
	10: ["070f28", "182954", "26396a", "101c41"],
	13: ["0b2039", "205372", "327880", "11334f"],
}
const HEIGHT := 600.0
static var _skies := {}
static var _light: GradientTexture2D
static var _shade: GradientTexture2D

var _chapter := 2
var _number := 1
var _width := 720.0
var _random := RandomNumberGenerator.new()

func setup(chapter: int, number: int) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_chapter = chapter if SKY.has(chapter) else 2
	_number = maxi(1, number)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

static func _gradient(colors: PackedColorArray, positions: PackedFloat32Array, radial := false) -> GradientTexture2D:
	var stops := Gradient.new()
	stops.colors = colors
	stops.offsets = positions
	var texture := GradientTexture2D.new()
	texture.gradient = stops
	texture.width = 160 if radial else 2
	texture.height = 160 if radial else 320
	texture.fill = GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.5) if radial else Vector2.ZERO
	texture.fill_to = Vector2(1, 0.5) if radial else Vector2.DOWN
	return texture

func _draw() -> void:
	if size.x < 2 or size.y < 2:
		return
	_random.seed = 17291 * _chapter + 997 * _number
	var scale_factor := size.y / HEIGHT
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	_width = size.x / scale_factor
	var frame := Rect2(0, 0, _width, HEIGHT)
	if not _skies.has(_chapter):
		var palette: Array = SKY[_chapter]
		_skies[_chapter] = _gradient([Color(palette[0]), Color(palette[1]), Color(palette[2]), Color(palette[3])],
			[0.0, 0.32, 0.53, 1.0])
	if _light == null:
		_light = _gradient([Color.WHITE, Color("ffffff93"), Color("ffffff2e"), Color("ffffff00")],
			[0.0, 0.23, 0.60, 1.0], true)
		_shade = _gradient([Color("00142b1a"), Color("00142b04"), Color("00142b36"), Color("00142b6c")],
			[0.0, 0.20, 0.69, 1.0])
	draw_texture_rect(_skies[_chapter], frame, false)
	match _chapter:
		2: _forest(false)
		3: _caldera()
		4: _savanna()
		5: _lagoon()
		6: _garden_city()
		7: _wind_farm()
		8: _night_city()
		9: _clockwork()
		10: _cosmos()
		13: _forest(true)
	# 下方降低亮度，避免画面边缘的细节和晶体、路标抢占注意力。
	draw_texture_rect(_shade, frame, false)

func _rand(low: float, high: float) -> float:
	return _random.randf_range(low, high)

func _halo(center: Vector2, radii: Vector2, tint: Color) -> void:
	draw_texture_rect(_light, Rect2(center - radii, radii * 2), false, tint)

func _disc(center: Vector2, radius: float, tint: Color) -> void:
	_halo(center, Vector2.ONE * radius * 4.2, Color(tint, 0.45))
	draw_circle(center, radius, tint, true, -1, true)

func _stroke(a: Vector2, b: Vector2, hue: Color, thickness := 1.6) -> void:
	draw_line(a, b, hue, thickness, true)

func _poly(points: PackedVector2Array, tint: Color) -> void:
	draw_colored_polygon(points, tint)

func _clouds(count: int, tint: Color, lower := 205.0) -> void:
	for i in count:
		var center := Vector2(_rand(0, _width), _rand(27, lower))
		var span := _rand(65, 155)
		_halo(center, Vector2(span, _rand(8, 22)), tint)
		_stroke(center - Vector2(span * 0.39, 0), center + Vector2(span * 0.36, 0), Color(tint, tint.a * 0.44), 2)

func _birds(center: Vector2, tint: Color) -> void:
	for i in 5:
		var p := center + Vector2(i * 17, sin(1.3 * i) * 8 - i * 4)
		var reach := _rand(4.0, 8.0)
		draw_polyline([p + Vector2(-reach, -2), p, p + Vector2(0.6 * reach, -4)], tint, 1.6, true)

func _ridge(y: float, amplitude: float, spacing: float, tint: Color) -> void:
	var base := maxf(HEIGHT, y + amplitude) + 5
	var points := PackedVector2Array([Vector2(-2, base)])
	var phase := _rand(0, TAU)
	var x := -2.0
	while x < _width + spacing:
		var wave := sin(x / 124.0 + phase) * 0.45 + cos(x / 47.0 + phase) * 0.22
		points.append(Vector2(x, y + amplitude * (wave + _rand(-0.27, 0.27))))
		x += spacing
	points.append(Vector2(_width + spacing, base))
	_poly(points, tint)

func _leaf(root: Vector2, tip: Vector2, radius: float, tint: Color) -> void:
	var axis := tip - root
	var normal := axis.normalized().orthogonal() * radius
	var mid := root + axis * 0.52
	_poly([root, mid + normal, tip, mid - normal], tint)
	_poly([root, mid + normal, tip], tint.lightened(0.075))

func _palm(root: Vector2, length: float, facing: float, tint: Color) -> void:
	var end := root + Vector2(0.6 * length * facing, -length)
	_stroke(root, end, tint, 3)
	for j in 8:
		var axis := root.lerp(end, 0.12 + j * 0.105)
		var scale_leaf := length * (0.55 - j * 0.038)
		_leaf(axis, axis + Vector2(scale_leaf * facing, -scale_leaf * 0.29), scale_leaf * 0.13, tint)
		_leaf(axis, axis + Vector2(-scale_leaf * 0.4 * facing, -scale_leaf), scale_leaf * 0.13, tint)

func _woods(y: float, tint: Color) -> void:
	var x := -13.0
	var phase := _rand(0, PI)
	while x < _width + 40:
		var radius := _rand(18, 43)
		var p := Vector2(x, y + 17 * sin(phase + x * 0.033))
		draw_circle(p, radius, tint)
		x += radius * 0.84
	draw_rect(Rect2(0, y + 13, _width, HEIGHT - y), tint)

func _forest(night: bool) -> void:
	var moon := Vector2(_width * _rand(0.63, 0.85), _rand(80, 132))
	_disc(moon, 32 if night else 41, Color("bdedf0") if night else Color("fff0b7"))
	_clouds(11, Color("8ed2ed42") if night else Color("e2ffff9c"))
	_ridge(218, 94, 42, Color("285875") if night else Color("65a4a1"))
	_ridge(276, 100, 28, Color("1a475f") if night else Color("3d827e"))
	var cliff := Color("18384c") if night else Color("2c6466")
	_poly([Vector2(-5, 104), Vector2(0.09 * _width, 118), Vector2(0.16 * _width, 157),
		Vector2(0.20 * _width, 166), Vector2(0.23 * _width, 417), Vector2(-5, 478)], cliff)
	for i in 8:
		draw_circle(Vector2(i * _width * 0.025, 108 + i * 9), _rand(15, 30), cliff)
	var fall := 0.146 * _width
	for i in 6:
		var shift := 4 * i
		var color := Color("71bccc6c") if night else Color("bde7dcbb")
		_stroke(Vector2(fall + shift, 179), Vector2(fall + shift - 7, 398), color, 3)
	_stroke(Vector2(fall - 1, 178), Vector2(fall + 23, 178), Color("d3ffffad"), 2)
	_woods(358, Color("15505a") if night else Color("2c7166"))
	_woods(418, Color("0c3847") if night else Color("245555"))
	_ridge(500, 78, 15, Color("0c2e3c") if night else Color("173e49"))
	for side in [1, -1]:
		var x := 0.0 if side > 0 else _width
		for i in 4:
			_palm(Vector2(x + side * (i * 37 - 22), 615), _rand(68, 157), side, Color("0b2839") if night else Color("103b40"))
		for i in 3:
			var top := Vector2(x + side * (i * 25 + 14), -3)
			var end := top + Vector2(side * _rand(2, 13), _rand(36, 134))
			var vine := Color("123446") if night else Color("184548")
			_stroke(top, end, vine, 2)
			for j in 4:
				var base := top.lerp(end, 0.15 + j * 0.23)
				_leaf(base, base + Vector2(side * (16 if j % 2 else -17), 20), 6, vine)
	if not night:
		_birds(Vector2(0.37 * _width, 92), Color("184450aa"))
		return
	# 雨林夜巡的雨丝和近处的微光。
	for i in 125:
		var drop := Vector2(_rand(0, _width), _rand(0, HEIGHT))
		_stroke(drop, drop + Vector2(-3, _rand(7, 20)), Color("9bcddd32"), 1)
	for i in 28:
		var p := Vector2(_rand(0, _width), _rand(330, 615))
		_halo(p, Vector2.ONE * 13, Color("36d8b15c"))
		draw_circle(p, _rand(0.8, 2.1), Color("97edb2bd"))

func _caldera() -> void:
	var p := Vector2(_width * _rand(0.17, 0.27), _rand(127, 164))
	_halo(p, Vector2(284, 170), Color("fa7447cf"))
	_clouds(10, Color("512e506b"))
	_ridge(250, 97, 32, Color("884453"))
	_ridge(300, 113, 23, Color("62394e"))
	for i in 11:
		var smoke := p + Vector2(i * 9 - sin(i * 0.45) * 16, -17 - i * 14)
		_halo(smoke, Vector2(37 + i * 5, 42), Color("392945ab"))
	_poly([p + Vector2(-265, 214), p + Vector2(-90, 85), p + Vector2(-28, 0),
		p + Vector2(32, 0), p + Vector2(77, 64), p + Vector2(303, 219)], Color("553349"))
	_poly([p + Vector2(-265, 214), p + Vector2(-90, 85), p + Vector2(-28, 0),
		p + Vector2(-30, 79), p + Vector2(4, 210)], Color("372b47"))
	_poly([p + Vector2(19, 0), p + Vector2(147, 127), p + Vector2(47, 94)], Color("874050"))
	_halo(p, Vector2(94, 47), Color("fe7b3bef"))
	_stroke(p + Vector2(-28, 1), p + Vector2(33, 1), Color("ffce85"), 5)
	for i in 3:
		var point := p + Vector2(i * 22 - 21, 1)
		for j in 6:
			var end := point + Vector2(_rand(-16, 14) + (i - 1) * 12, _rand(13, 27))
			_stroke(point, end, Color("e96543"), 4.4)
			_stroke(point, end, Color("ffb965"), 1.4)
			point = end
	for i in 38:
		var ember := p + Vector2(_rand(-60, 75), _rand(-102, -4))
		draw_circle(ember, _rand(0.8, 2), Color("ffb96dba"))
	_ridge(353, 55, 22, Color("472d44"))
	_ridge(398, 61, 21, Color("322b44"))
	_halo(Vector2(_width * 0.85, 512), Vector2(269, 78), Color("ef593cc2"))
	_ridge(523, 60, 16, Color("221f39"))

func _acacia(p: Vector2, height: float, tint: Color) -> void:
	var top := p - Vector2(0, height * 0.70)
	_stroke(p, top, tint, height * 0.068)
	for i in 5:
		var arm := Vector2(i * 0.37 - 0.74, -0.20 + absf(i - 2) * 0.06) * height
		var branch := top + arm
		_stroke(top + Vector2(0, height * 0.31), branch, tint, height * 0.04)
		for j in 4:
			var bud := branch + Vector2(_rand(-0.16, 0.16), _rand(-0.07, 0.04)) * height
			draw_circle(bud, height * _rand(0.13, 0.21), tint)

func _savanna() -> void:
	_disc(Vector2(_width * _rand(0.18, 0.27), 140), 56, Color("fff0be"))
	_clouds(9, Color("fff4cdc7"))
	_birds(Vector2(_width * 0.62, 96), Color("594e51c5"))
	_ridge(244, 55, 54, Color("ad8e6c"))
	_ridge(298, 62, 64, Color("96845b"))
	_acacia(Vector2(_width * 0.85, 350), 176, Color("534e42"))
	_acacia(Vector2(_width * 0.08, 343), 75, Color("666047"))
	_ridge(334, 23, 63, Color("b28c54"))
	_ridge(390, 56, 76, Color("957644"))
	_ridge(463, 68, 69, Color("716034"))
	for i in 82:
		var p := Vector2(_rand(-24, _width), _rand(510, 607))
		var end := p + Vector2(_rand(-20, 30), -_rand(24, 68))
		_stroke(p, end, Color("534e32"), 1.5)
		_leaf(end, end + Vector2(6, -17), 2.5, Color("b39654"))
	_ridge(568, 44, 17, Color("4f4f37"))

func _lagoon() -> void:
	var p := Vector2(_width * _rand(0.16, 0.26), 127)
	_disc(p, 36, Color("fff7d5"))
	_clouds(12, Color("e0f9ffaf"), 170)
	_birds(Vector2(_width * 0.69, 128), Color("1c5874b9"))
	_ridge(245, 69, 26, Color("558ea2"))
	_ridge(275, 37, 34, Color("387c91"))
	draw_rect(Rect2(0, 279, _width, 322), Color("15738f"))
	_halo(Vector2(_width * 0.52, 291), Vector2(_width, 172), Color("5dc1bee0"))
	_stroke(Vector2(0, 280), Vector2(_width, 280), Color("cceae1a0"), 2)
	for i in 112:
		var pos := Vector2(_rand(-32, _width), _rand(284, 598))
		var length := _rand(6, 40) * (pos.y / HEIGHT)
		_stroke(pos, pos + Vector2(length, 0), Color("b1eae945"), 1.4)
	for i in 35:
		var pos := Vector2(p.x + _rand(-49, 49), _rand(284, 427))
		_stroke(pos, pos + Vector2(_rand(4, 16), 0), Color("fff2d376"), 1.8)
	var cape := Vector2(_width * 0.89, 271)
	_poly([cape + Vector2(-98, 24), cape + Vector2(-27, -19), cape + Vector2(33, -21),
		cape + Vector2(128, 3), cape + Vector2(140, 24)], Color("1f566b"))
	_poly([cape + Vector2(-13, -18), cape + Vector2(-7, -79), cape + Vector2(7, -79),
		cape + Vector2(13, -18)], Color("d4e4db"))
	for stripe in [42, 65]:
		draw_rect(Rect2(cape + Vector2(-9, -stripe), Vector2(18, 9)), Color("c25f54"))
	draw_rect(Rect2(cape + Vector2(-11, -84), Vector2(22, 5)), Color("2b556b"))
	draw_rect(Rect2(cape + Vector2(-7, -96), Vector2(14, 12)), Color("ffe7a2"))
	_poly([cape + Vector2(-12, -96), cape + Vector2(0, -108), cape + Vector2(12, -96)], Color("ac5249"))
	_halo(cape + Vector2(0, -89), Vector2.ONE * 31, Color("ffebb168"))
	_ridge(573, 70, 24, Color("164863"))

func _skyline(floor_y: float, height: float, color: Color, windows: Color, gardens := false) -> void:
	var x := -7.0
	while x < _width:
		var span := _rand(25, 57)
		var tower := _rand(0.31, 0.91) * height
		var top := floor_y - tower
		var fill := color.lightened(_rand(0, 0.065))
		draw_rect(Rect2(x, top, span + 1, tower + 2), fill)
		draw_rect(Rect2(x, top, 0.22 * span, tower), fill.darkened(0.11))
		if _random.randf() < 0.52:
			draw_rect(Rect2(x + span * 0.16, top - 10, span * 0.46, 11), fill)
		if windows.a > 0:
			for i in range(10, int(tower) - 6, 15):
				var pos := Vector2(x + span * 0.34, top + i)
				var wide := _rand(0.19, 0.56)
				if _random.randf() > 0.4:
					draw_rect(Rect2(pos, Vector2(span * wide, 2.3)), windows)
		if gardens:
			for j in 3:
				draw_circle(Vector2(x + span * _rand(0.24, 0.72), top - 3), _rand(6, 15), Color("438d76"))
		x += span

func _garden_city() -> void:
	_disc(Vector2(_width * _rand(0.59, 0.85), 104), 40, Color("ffedbd"))
	_clouds(10, Color("f4ffe99e"))
	_birds(Vector2(_width * 0.33, 89), Color("29566fb2"))
	_skyline(350, 230, Color("659fab"), Color.TRANSPARENT)
	_skyline(395, 230, Color("397785"), Color("a0ddd489"), true)
	for x in range(33, int(_width), 115):
		draw_rect(Rect2(x, 349, 12, 145), Color("38667b"))
		_stroke(Vector2(x + 6, 391), Vector2(x + 40, 348), Color("38667b"), 6)
	draw_rect(Rect2(0, 342, _width, 14), Color("32606f"))
	draw_rect(Rect2(0, 338, _width, 5), Color("b1cfc4"))
	for i in 4:
		var car := Vector2(0.62 * _width + i * 43, 325)
		draw_rect(Rect2(car, Vector2(40, 12)), Color("dee5bb"))
		draw_rect(Rect2(car + Vector2(3, 3), Vector2(34, 5)), Color("427f8e"))
	_woods(425, Color("357c70"))
	_woods(489, Color("2d6461"))
	_ridge(530, 47, 53, Color("234f56"))
	for side in [1, -1]:
		var base := Vector2(0 if side > 0 else _width, 612)
		_palm(base, 105, side, Color("173e49"))

func _turbine(p: Vector2, height: float, tint: Color) -> void:
	var hub := p - Vector2(0, height)
	var radius := 0.53 * height
	_poly([hub + Vector2(-2, 0), hub + Vector2(2, 0),
		p + Vector2(4, 0), p - Vector2(4, 0)], tint)
	var turn := _rand(0, TAU)
	for blade in 3:
		var d := Vector2.from_angle(turn + TAU * blade / 3.0) * radius
		var side := d.orthogonal() * 0.065
		_poly([hub, hub + d * 0.22 + side, hub + d, hub + d * 0.20 - side * 0.27], tint)
	draw_circle(hub, 4, tint)

func _wind_farm() -> void:
	_disc(Vector2(_width * _rand(0.62, 0.79), 161), 49, Color("ffda98"))
	_clouds(10, Color("efad9a9e"))
	_ridge(258, 69, 56, Color("91678a"))
	_ridge(330, 52, 80, Color("685783"))
	_turbine(Vector2(_width * 0.15, 372), 217, Color("353a61"))
	_turbine(Vector2(_width * 0.80, 360), 116, Color("45436b"))
	_turbine(Vector2(_width * 0.93, 348), 164, Color("3e4264"))
	_ridge(342, 31, 65, Color("414166"))
	_ridge(420, 48, 72, Color("34365b"))
	for row in 3:
		for col in range(-1, ceili(_width / 103.0) + 1):
			var p := Vector2(col * 103 + row * 37, 447 + 63 * row)
			var d := Vector2(-19, 43)
			var beam := Vector2(98, 0)
			_poly([p, p + beam, p + beam + d, p + d], Color("252f57"))
			_stroke(p, p + beam, Color("997fa1"), 2)
			for cell in 5:
				var a := p + beam * 0.25 * cell
				_stroke(a, a + d, Color("656a96a1"), 1.2)
			_stroke(p + d * 0.5, p + beam + d * 0.5, Color("616e9596"), 1.2)

func _stars(count: int, lower: float, hue: Color) -> void:
	for i in count:
		var p := Vector2(_rand(0, _width), _rand(0, lower))
		var r := _rand(0.65, 1.75)
		draw_circle(p, r, Color(hue, _rand(0.32, 0.89)))
		if i % 17 == 0:
			_halo(p, Vector2.ONE * r * 9, Color(hue, 0.58))
			_stroke(p - Vector2(0, 4 * r), p + Vector2(0, 4 * r), hue, 1)
			_stroke(p - Vector2(3 * r, 0), p + Vector2(3 * r, 0), hue, 1)

func _night_city() -> void:
	_stars(52, 197, Color("94c3f3"))
	_halo(Vector2(_width * 0.28, 130), Vector2(245, 145), Color("7978ff81"))
	_skyline(387, 270, Color("544a81"), Color("c6a8ff76"))
	_skyline(465, 268, Color("283964"), Color("72cded81"))
	_ridge(428, 33, 71, Color("192e52"))
	for side in [1, -1]:
		var x := _width * (0.115 if side > 0 else 0.87)
		var y := _rand(102, 167)
		var neon := Color("64d3f4") if side > 0 else Color("de92d7")
		_stroke(Vector2(x, y - 42), Vector2(x, y), Color("2c365b"), 4)
		_halo(Vector2(x, y - 42), Vector2.ONE * 27, Color(neon, 0.68))
		draw_circle(Vector2(x, y - 42), 2.5, neon)
		draw_rect(Rect2(x - 14, y, 28, 425 - y), Color("213459"))
		draw_rect(Rect2(x - 21, y + 67, 42, 400 - y), Color("1a2b50"))
		draw_rect(Rect2(x + 6, y + 12, 2, 242), Color(neon, 0.55))
		for i in 4:
			var base := Vector2(x, y + 30 + i * 6)
			_stroke(base - Vector2(25, 0), base + Vector2(25, 0), Color(neon, 0.84), 2.6)
	for i in 2:
		var a := Vector2(-10, 542 + i * 26)
		var b := Vector2(_width + 10, 437 + i * 26)
		_stroke(a, b, Color("142344"), 18)
		_stroke(a, b, Color("42bfd674") if i == 0 else Color("a792ff7c"), 2.4)
		for t in [0.12, 0.71, 0.90]:
			var p := a.lerp(b, t)
			_stroke(p - Vector2(16, -2), p + Vector2(16, -2), Color("a7e2ee"), 2.2)
	_skyline(611, 96, Color("101d3e"), Color("75a1c05d"))

func _clock(p: Vector2, radius: float, tint: Color) -> void:
	draw_arc(p, radius, 0, TAU, 120, tint, 2, true)
	draw_arc(p, radius * 0.94, 0, TAU, 120, tint, 1, true)
	draw_arc(p, radius * 0.62, 0, TAU, 92, Color(tint, tint.a * 0.59), 1.4, true)
	for i in 60:
		var long_tick := i % 5 == 0
		var mark := Vector2.from_angle(i * TAU / 60.0) * radius
		_stroke(p + mark * (0.75 if long_tick else 0.86), p + mark * 0.91, tint, 2.6 if long_tick else 1.2)
	var angle := float(_number % 12) * TAU / 12.0
	_stroke(p, p + Vector2.from_angle(angle) * radius * 0.72, tint, 2.8)
	_stroke(p, p + Vector2.from_angle(angle + 2.2) * radius * 0.40, tint, 4)
	draw_circle(p, 5, tint)

func _clockwork() -> void:
	_stars(107, HEIGHT, Color("e1c3ff"))
	var center := Vector2(_width * 0.85, 123)
	_halo(center, Vector2.ONE * 210, Color("de82eb6e"))
	_clock(center, 126, Color("ffe1b68c"))
	_clock(Vector2(_width * 0.05, 284), 67, Color("d9b8ff63"))
	_clouds(12, Color("dbbcff68"), 436)
	_ridge(446, 95, 41, Color("4c376f"))
	_ridge(506, 53, 23, Color("322955"))
	for i in 12:
		var x := _rand(0, _width) if i < 6 else _width * _rand(0.01, 0.18)
		var p := Vector2(x, _rand(494, 607) if i < 6 else _rand(34, 178))
		var r := _rand(7, 22)
		var top := p + Vector2(r * 0.24, -r)
		var bottom := p + Vector2(-r * 0.24, r)
		_poly([top, p - Vector2(r * 0.49, 0), bottom], Color("a084d3"))
		_poly([top, p + Vector2(r * 0.49, 0), bottom], Color("5c4e9a"))

func _ring(center: Vector2, radius: float, tilt: float, front: bool, hue: Color, thickness: float) -> void:
	var points := PackedVector2Array()
	for i in 57:
		var angle := PI * i / 56.0 + (0.0 if front else PI)
		points.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.22).rotated(tilt))
	draw_polyline(points, hue, thickness, true)

func _planet(center: Vector2, radius: float, tint: Color, rim: Color) -> void:
	_halo(center, Vector2.ONE * radius * 2, Color(rim, 0.5))
	draw_circle(center, radius, tint, true, -1, true)
	var visible := PackedVector2Array()
	for i in 45:
		var angle := PI * i / 44.0 - PI / 2.0
		visible.append(center + Vector2(-cos(angle), sin(angle)).rotated(0.53) * radius)
	for i in range(43, 0, -1):
		var angle := PI * i / 44.0 - PI / 2.0
		visible.append(center + Vector2(-cos(angle) * 0.52, sin(angle)).rotated(0.53) * radius)
	_poly(visible, rim)
	draw_arc(center, radius, PI * 0.97, PI * 1.6, 48, rim.lightened(0.23), 2.2, true)

func _cosmos() -> void:
	for i in 12:
		var center := Vector2(_width * i / 11.0, HEIGHT * (0.83 - i * 0.046) + _rand(-54, 54))
		_halo(center, Vector2(180, _rand(83, 196)), Color("8858d43b") if i % 3 else Color("2ac5eb44"))
	_stars(152, HEIGHT, Color("bcd9ff"))
	var center := Vector2(0.19 * _width, _rand(95, 153))
	var ring := Color("9cc5ebb2")
	var tilt := _rand(-0.47, -0.17)
	_ring(center, 145, tilt, false, ring, 10)
	_ring(center, 160, tilt, false, ring, 1.4)
	_planet(center, 74, Color("364680"), Color("638fd0"))
	_ring(center, 145, tilt, true, ring, 10)
	_ring(center, 160, tilt, true, ring, 1.4)
	_planet(Vector2(_width * 0.82, 475), 31, Color("3f376c"), Color("bb81b3"))
	for i in 3:
		var p := Vector2(_width * _rand(0.62, 0.97), _rand(26, 163))
		_stroke(p, p + Vector2(27, -15), Color("bdcaff90"), 1.4)
		draw_circle(p, 1.9, Color("d5d8ff"))
