extends RefCounted

## 每座浮岛合并为单个顶点色网格，地图和航线切换共用同一份资源。
## 原点位于地表，+Z 朝向镜头。岛体半径约 1.5，最高点约 2.0。
const CREAM := Color("#fff1cb")
const GOLD := Color("#ffb739")
const LIGHT := Color("#fff9dd")
const JADE := Color("#088891")
const WOOD := Color("#974e34")
const LEAF := Color("#79c543")
const SEA := Color("#39d8e8")
const SNOW := Color("#efffff")
const NIGHT := Color("#193b63")
const CORAL := Color("#ff5a54")
const GRASS := Color("#8dca4a")
const ICE := Color("#61b6dc")
const GREEN_ROCK := Color("#547374")
const BASALT := Color("#583849")

static var _meshes: Dictionary[int, ArrayMesh] = {}
var _rng := RandomNumberGenerator.new()
var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()

static func build(index: int) -> Node3D:
	assert(index >= 0 and index < 14)
	if not _meshes.has(index):
		_meshes[index] = new()._compose(index)
	var island := MeshInstance3D.new()
	island.name = "SkyIsland%02d" % (index + 1)
	island.mesh = _meshes[index]
	return island

func _compose(index: int) -> ArrayMesh:
	_rng.seed = 34061 + 631 * index
	match index:
		0: _snowbud()
		1: _aurora()
		2: _firefly()
		3: _phoenix()
		4: _windmill()
		5: _whale()
		6: _gardens()
		7: _workshop()
		8: _fort()
		9: _clock()
		10: _maze()
		11: _harbor()
		12: _stargazer()
		13: _sky_tree()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _positions
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.97
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, paint)
	return mesh

func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal == Vector3.ZERO:
		return
	# 烘进顶点的冷暖色差，保证在不启用实时阴影的浏览器中仍然看得清轮廓。
	var sunlight := normal.dot(Vector3(-0.59, 0.74, 0.32))
	var shade := maxf(0, 0.41 - sunlight)
	color = color.lerp(Color("#254774"), shade * 0.24)
	color = color.lightened(maxf(sunlight - 0.29, 0) * 0.19)
	_positions.append(a)
	_positions.append(c)
	_positions.append(b)
	for i in 3:
		_normals.append(normal)
		_colors.append(color)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)

func _tube(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, n := 8) -> void:
	if n >= 6 and maxf(ra, rb) < 0.085:
		n = 5
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.z) > 0.95 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	var radial := u
	for i in n:
		var angle := TAU * (i + 1) / n
		var next := cos(angle) * u + sin(angle) * v
		_quad(a + radial * ra, a + next * ra, b + next * rb, b + radial * rb, color)
		if ra > 0:
			_tri(a, a + next * ra, a + radial * ra, color)
		if rb > 0:
			_tri(b, b + radial * rb, b + next * rb, color)
		radial = next

func _post(p: Vector3, height: float, r: float, color: Color, top := -1.0, n := 10) -> void:
	_tube(p, p + Vector3.UP * height, r, top if top >= 0 else r, color, n)

func _line(points: PackedVector3Array, width: float, color: Color, sides := 5) -> void:
	for i in range(1, points.size()):
		_tube(points[i - 1], points[i], width, width, color, sides)

# 管状圆弧，用同一条连续轮廓生成钟框、星环和环廊的边线。
func _arc(p: Vector3, u: Vector3, v: Vector3, width: float, color: Color,
		start := 0.0, span := TAU, n := 24) -> void:
	var axis := u.cross(v).normalized()
	var prev := PackedVector3Array()
	for i in n + 1:
		var angle := start + span * i / n
		var r := cos(angle) * u + sin(angle) * v
		var normal := r.normalized()
		var ring := PackedVector3Array()
		for j in 5:
			var side := TAU * j / 5
			ring.append(p + r + width * (cos(side) * normal + sin(side) * axis))
		if i > 0:
			for j in 5:
				var k := (j + 1) % 5
				_quad(prev[j], ring[j], ring[k], prev[k], color)
		prev = ring

func _ellipse(r: float, y: float, n: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		ring.append(Vector3(r * cos(a), y, -r * sin(a)))
	return ring

func _join(lower: PackedVector3Array, upper: PackedVector3Array, color: Color, contrast := 0.0) -> void:
	for i in lower.size():
		var j := (i + 1) % lower.size()
		var tint := color.darkened(_rng.randf_range(0, contrast)) if contrast > 0 else color
		_quad(lower[i], lower[j], upper[j], upper[i], tint)

func _oval(p: Vector3, size: Vector3, color: Color, angle := 0.0, n := 8) -> void:
	var prev := PackedVector3Array()
	var rings := 5 if n >= 7 else 3
	for i in rings + 1:
		var a := PI * (float(i) / rings - 0.5)
		var ring := _ellipse(0.0 if i == 0 or i == rings else cos(a), sin(a), n)
		for j in n:
			ring[j] = p + (ring[j] * size).rotated(Vector3.BACK, angle)
		if i > 0:
			_join(prev, ring, color)
		prev = ring

func _bud(p: Vector3, radius: float, color: Color) -> void:
	if radius > 0.068:
		_oval(p, Vector3.ONE * radius, color, 0, 5)
		return
	# 微小花瓣和星芒在远景只占几个像素，用八面体即可。
	var right := Vector3.RIGHT * radius
	var up := Vector3.UP * radius
	for i in 4:
		var next := right.rotated(Vector3.UP, PI * 0.5)
		_tri(p + up, p + right, p + next, color)
		_tri(p - up, p + next, p + right, color)
		right = next

func _crystal(p: Vector3, radius: float, height: float, tint: Color, lean := 0.0) -> void:
	var mid := p + Vector3(lean * 0.70, height * 0.72, 0)
	_tube(p, mid, radius * 0.64, radius, tint, 6)
	_tube(mid, p + Vector3(lean, height, 0), radius, 0, tint.lightened(0.34), 6)
	_tube(p + Vector3(0, 0, radius * 0.64), mid + Vector3(0, 0, radius), 0.006, 0.016, LIGHT, 3)

func _base(surface: Color, stone: Color, plants := true) -> void:
	var n := 19
	var crown := _ellipse(1.45, 0, n)
	for i in n:
		crown[i] *= _rng.randf_range(0.91, 1.06)
		crown[i].z *= 0.86
		crown[i].y = _rng.randf_range(-0.05, 0.02)
	for i in n:
		_tri(Vector3(0, 0.045, 0), crown[i - 1], crown[i], surface)
	# 层理沿岩壁向下变暗，错开各层棱线。
	var last := crown
	var skew := _rng.randf_range(-0.059, 0.054)
	var heights := [-0.145, -0.28, -0.55, -0.85, -1.10, -1.26]
	var factors := [1.0, 0.94, 0.80, 0.49, 0.23, 0.0]
	var colors := [surface.darkened(0.12), surface.lerp(stone, 0.64),
			stone.lightened(0.12), stone, stone.lerp(NIGHT, 0.21), stone.lerp(NIGHT, 0.38)]
	for j in heights.size():
		var level := PackedVector3Array()
		for i in n:
			var variation := _rng.randf_range(0.86, 1.12) if j > 1 else 1.0
			var q: Vector3 = (crown[i] * factors[j] * variation).rotated(Vector3.UP, 0.045 * j)
			q.x += skew * j
			q.y = heights[j] + (_rng.randf_range(-0.09, 0.08) if j > 0 and j < 5 else 0.0)
			level.append(q)
		_join(level, last, colors[j], 0.19)
		last = level
	# 岛沿下方垂挂长短不一的冰棱、红石、矿晶与草根。
	for k in n:
		var cap := crown[k] * 0.976
		var size := _rng.randf_range(0.094, 0.216)
		var crest := cap * 0.96 - Vector3.UP * 0.11
		var toe := crest * _rng.randf_range(0.68, 0.92) + Vector3.DOWN * _rng.randf_range(0.23, 0.68)
		var basalt := stone.lerp(NIGHT, _rng.randf_range(0.0, 0.37))
		if surface == SNOW or stone == Color("#5855b7"):
			basalt = stone.lerp(ICE, _rng.randf_range(0.26, 0.75))
		_tube(toe, crest, 0.04, size, basalt, 5)
		_tube(crest, crest + Vector3.UP * 0.12, size, size * 0.74, surface, 5)
		if plants:
			var edge := cap * 1.05
			_oval(edge, Vector3(size * 0.67, 0.099, size * 0.72), surface.lightened(0.065), 0, 6)
			var flowers := Color("#ffc1c6") if k % 4 < 2 else Color("#ffed8c")
			for j in 4:
				var a := TAU * j / 4
				var tip := edge + Vector3(cos(a) * 0.092, 0.123, sin(a) * 0.092)
				_bud(tip, 0.036, flowers)
		elif surface == SEA:
			if k % 2 == 0:
				_bud(cap + Vector3.UP * 0.035, 0.063, SNOW)
		elif k % 2 == 0:
			var crystal := surface.lightened(0.12)
			var edge := cap * 1.041 - Vector3.UP * 0.09
			_tube(edge, edge - Vector3.UP * (_rng.randf_range(0.14, 0.29)), 0.063, 0.0, crystal, 5)
	for i in 12:
		var a := TAU * i / 12
		var p := Vector3(1.28 * cos(a), -0.045, 1.07 * sin(a))
		var s := _rng.randf_range(0.09, 0.23)
		_oval(p, Vector3(s, s * 0.69, s), surface.lerp(LIGHT, _rng.randf_range(0.08, 0.32)), 0, 5)
		if plants:
			_bud(p + Vector3(0.045, s * 0.59, 0), 0.042, GOLD if i % 2 == 0 else LIGHT)
			if i % 3 == 0 and surface == GRASS:
				var tip := p * 1.17 + Vector3.DOWN * _rng.randf_range(0.21, 0.43)
				_tube(p, tip, 0.077, 0.01, LEAF, 5)
				_bud(tip, 0.044, GOLD)
	for i in _rng.randi_range(3, 6):
		var x := (1 if i % 2 else -1) * (1.45 - 0.13 * i)
		var p := Vector3(x, -0.51 - i * 0.134, _rng.randf_range(0.0, 0.66))
		p += Vector3(_rng.randf_range(-0.14, 0.14), _rng.randf_range(-0.09, 0.08), 0)
		var r := _rng.randf_range(0.038, 0.103)
		_tube(p - Vector3.UP * r * 1.7, p, r * 0.1, r, stone, 5)
		_tube(p, p + Vector3.UP * r, r, r * 0.48, surface, 5)

func _fall(x: float, length: float, color := SEA, width := 0.13) -> void:
	var z := 1.355 * sqrt(1.0 - x * x / 2.2)
	for i in 4:
		var p := Vector3(x + width * (i - 1.5) * 0.56, 0.044, z)
		var tail := p + Vector3(0, -length * _rng.randf_range(0.72, 1.0), 0.085)
		var tint := color.lightened(0.57 if i == 1 else i * 0.08)
		if i % 2 == 0:
			_bud(p + Vector3(0, 0.01, 0.03), width * 0.50, tint.lightened(0.33))
		_tube(p - Vector3(0, 0, 0.50), p, width * 0.24, width * 0.42, tint, 5)
		_tube(p, tail, width * 0.44, 0.007, tint, 5)
		_bud(tail + Vector3(0, -0.061, 0), 0.021, tint)

func _pine(p: Vector3, h: float, snowy := false) -> void:
	_post(p, h * 0.42, h * 0.067, WOOD)
	for i in 3:
		var q := p + Vector3.UP * h * (0.12 + i * 0.22)
		var r := h * (0.32 - i * 0.066)
		_post(q, h * 0.46, r, Color("#128687").lightened(i * 0.06), 0, 7)
		if snowy:
			_post(q + Vector3.UP * h * 0.098, h * 0.37, r * 0.88, SNOW, 0, 7)

func _tree(p: Vector3, h: float, hue := LEAF) -> void:
	_post(p, h * 0.68, h * 0.074, WOOD, h * 0.035)
	for i in 4:
		var off := Vector3(cos(i * 2.1) * 0.19, 0.55 + 0.073 * i, sin(i * 2.1) * 0.18)
		_oval(p + off * h, Vector3(0.35, 0.29, 0.36) * h, hue.lightened(i * 0.065), 0, 7)

func _spire(p: Vector3, h: float, r: float, roof := JADE) -> void:
	_post(p, h * 0.64, r, CREAM, r * 0.92)
	_post(p + Vector3.UP * h * 0.54, h * 0.05, r * 1.12, GOLD)
	_post(p + Vector3.UP * h * 0.60, h * 0.36, r * 1.29, roof, 0.012)
	_bud(p + Vector3.UP * h * 0.96, r * 0.17, GOLD)
	for i in 6:
		var a := TAU * i / 6
		_post(p + Vector3(cos(a) * r, h * 0.32, sin(a) * r), h * 0.14, r * 0.145, NIGHT, r * 0.11, 4)

func _dome(p: Vector3, h: float, r: float, roof := JADE) -> void:
	_post(p, h * 0.62, r, CREAM)
	for i in 10:
		var a := TAU * i / 10
		var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
		_post(q + Vector3.UP * h * 0.22, h * 0.30, r * 0.093, NIGHT)
		_post(q + Vector3.UP * h * 0.215, h * 0.03, r * 0.121, GOLD, -1, 6)
	_post(p + Vector3.UP * h * 0.57, h * 0.072, r * 1.12, GOLD)
	_oval(p + Vector3.UP * h * 0.63, Vector3(r * 1.04, h * 0.30, r * 1.04), roof, 0, 12)
	for i in 6:
		var a := TAU * i / 6
		var outward := Vector3(cos(a), 0, sin(a))
		_arc(p + Vector3.UP * h * 0.63, outward * r * 1.05, Vector3.UP * h * 0.31, 0.012, GOLD, 0, PI / 2, 7)
	_bud(p + Vector3.UP * h * 0.93, r * 0.13, GOLD)

func _star(p: Vector3, r: float, color := GOLD) -> void:
	var front := p + Vector3.BACK * r * 0.31
	var back := p - Vector3.BACK * r * 0.31
	for i in 10:
		var a := p + Vector3.UP.rotated(Vector3.BACK, i * PI / 5) * r * (1.0 if i % 2 == 0 else 0.5)
		var b := p + Vector3.UP.rotated(Vector3.BACK, (i + 1) * PI / 5) * r * (1.0 if i % 2 != 0 else 0.5)
		_tri(front, a, b, color.lightened(0.27) if i % 2 == 0 else color)
		_tri(back, b, a, color)

## 航线地标。各章沿用同一组材质色，几何轮廓取自对应的章节插画。
func _snowbud() -> void:
	_base(SNOW, ICE, false)
	_fall(-0.62, 0.97)
	_pine(Vector3(-1.01, 0, 0.05), 0.94, true)
	_pine(Vector3(-0.68, 0, 0.48), 0.56, true)
	_dome(Vector3(-0.29, 0, -0.32), 1.39, 0.55)
	var p := Vector3(-0.29, 1.53, -0.32)
	_arc(p, Vector3.RIGHT * 0.33, Vector3.UP * 0.33, 0.035, GOLD)
	_arc(p, Vector3(0.34, 0.13, 0), Vector3.BACK * 0.24, 0.027, GOLD)
	_bud(p, 0.12, GOLD)
	_crystal(Vector3(-1.15, 0.04, 0.39), 0.095, 0.28, ICE, -0.061)
	_penguin(Vector3(0.62, 0.02, 0.43), 0.94)
	_penguin(Vector3(0.05, 0.02, 0.86), 0.61)
	var sprout := Vector3(1.01, 0.05, -0.21)
	_post(sprout, 0.50, 0.036, GOLD)
	for side in [-1, 1]:
		_oval(sprout + Vector3(0.13 * side, 0.55, 0), Vector3(0.21, 0.09, 0.07), LEAF, side * 0.57)

func _penguin(p: Vector3, h: float) -> void:
	_oval(p + Vector3.UP * 0.45 * h, Vector3(0.32, 0.46, 0.29) * h, NIGHT)
	_oval(p + Vector3(0, 0.41, 0.13) * h, Vector3(0.246, 0.36, 0.205) * h, SNOW)
	_oval(p + Vector3.UP * 0.74 * h, Vector3.ONE * 0.26 * h, NIGHT)
	for side in [-1, 1]:
		_oval(p + Vector3(side * 0.094, 0.735, 0.156) * h, Vector3(0.143, 0.158, 0.112) * h, SNOW)
		_oval(p + Vector3(side * 0.32, 0.48, 0) * h, Vector3(0.105, 0.235, 0.10) * h, NIGHT, side * 0.56)
		_oval(p + Vector3(side * 0.12, 0.055, 0.12) * h, Vector3(0.125, 0.06, 0.18) * h, GOLD)
		_bud(p + Vector3(side * 0.105, 0.787, 0.256) * h, 0.043 * h, NIGHT)
	_tube(p + Vector3(0, 0.716, 0.24) * h, p + Vector3(0, 0.69, 0.44) * h, 0.084 * h, 0.005, GOLD)

func _aurora() -> void:
	_base(Color("#b0f0ff"), Color("#5855b7"), false)
	_crystal(Vector3(-0.52, 0, -0.10), 0.33, 1.43, Color("#8358fa"), -0.22)
	_crystal(Vector3(0, 0, -0.25), 0.43, 2.01, Color("#bf5cff"), 0.05)
	_crystal(Vector3(0.44, 0, 0.05), 0.29, 1.30, Color("#6690ff"), 0.23)
	_arc(Vector3(0, 0.66, 0), Vector3(1.26, 0.16, 0), Vector3.BACK * 0.84, 0.105, CREAM)
	_arc(Vector3(0, 0.78, 0), Vector3(1.26, 0.16, 0), Vector3.BACK * 0.84, 0.031, GOLD)
	for i in 10:
		var a := TAU * i / 10
		var q := Vector3(1.26 * cos(a), 0, 0.84 * sin(a))
		_post(q, 0.69 + 0.16 * cos(a), 0.068, CREAM)
		_bud(q + Vector3.UP * (0.82 + 0.16 * cos(a)), 0.072, GOLD)
	_pine(Vector3(0.42, 0.025, 0.99), 0.47, true)
	_fall(-0.27, 1.06, Color("#50fff3"))
	_arc(Vector3(0, 0.24, -0.29), Vector3(1.16, 0.18, 0), Vector3.UP * 1.45, 0.031, Color("#4affca"), 0, PI, 24)
	for p in [Vector3(-0.96, 0.11, 0.65), Vector3(0.84, 0.11, 0.68)]:
		_crystal(p, 0.095, 0.35, Color("#74a7ff"), p.x * 0.078)

func _firefly() -> void:
	_base(GRASS, GREEN_ROCK)
	for side in [-1, 1]:
		var branch := PackedVector3Array()
		for i in 9:
			var a := PI * i / 16
			var p := Vector3(side * cos(a) * 0.88, 1.49 * sin(a), -0.25 + 0.06 * sin(2 * i))
			branch.append(p)
			if i % 2 == 0:
				_oval(p, Vector3(0.41, 0.31, 0.37), Color("#239059").lightened(i * 0.022))
			if i in [4, 6, 8]:
				var lantern := p + Vector3(0, -0.67 + 0.06 * cos(i), 0.16)
				_tube(p, lantern, 0.017, 0.017, WOOD, 4)
				_bud(lantern, 0.075, Color("#fff171"))
		_line(branch, 0.177, WOOD, 7)
		_tree(Vector3(side * 1.11, 0.02, 0.18), 0.76, LEAF)
		_tree(Vector3(side * 0.82, 0.02, 0.69), 0.44)
	_fall(0.0, 1.03)
	for side in [-1, 1]:
		for x in [-0.63, 0.63]:
			_post(Vector3(x, 0, 0.64 + 0.17 * side), 0.46, 0.04, WOOD)
		_line([Vector3(-0.63, 0.46, 0.64 + 0.17 * side), Vector3(0, 0.31, 0.64 + 0.17 * side),
				Vector3(0.63, 0.46, 0.64 + 0.17 * side)], 0.017, CREAM)
	for i in 11:
		var x := i * 0.115 - 0.575
		var plank := Vector3(x, 0.125 + x * x * 0.29, 0.43)
		_tube(plank, plank + Vector3.BACK * 0.42, 0.067, 0.067, WOOD.lightened(i % 2 * 0.1), 5)
	for i in 22:
		_bud(Vector3(_rng.randf_range(-1.1, 1.1), _rng.randf_range(0.36, 1.7), 0.37), 0.026, Color("#ffff84"))

func _phoenix() -> void:
	_base(Color("#8c4941"), BASALT, false)
	_post(Vector3(0.08, 0, -0.16), 1.10, 1.13, BASALT, 0.38)
	_post(Vector3(0.08, 1.06, -0.16), 0.09, 0.41, Color("#ff5c14"), 0.34)
	_post(Vector3(0.08, 1.155, -0.16), 0.016, 0.32, GOLD)
	for i in 7:
		var a := TAU * i / 7 + 0.25
		var r := Vector3(cos(a), 0, sin(a))
		var start := Vector3(0.08, 0, -0.16)
		var path := [start + r * 0.38 + Vector3.UP * 1.1, start + r * 0.67 + Vector3.UP * 0.70,
				start + r.rotated(Vector3.UP, 0.13) * 0.85 + Vector3.UP * 0.48, start + r * 1.18 + Vector3.UP * 0.04]
		_line(path, 0.085, Color("#ff4611"))
		_line(path, 0.044, GOLD)
	_line([Vector3(0.16, 1.09, 0.21), Vector3(0.28, 0.76, 0.47), Vector3(0.11, 0.32, 0.77),
			Vector3(0.19, 0.03, 1.06), Vector3(0.16, 0.04, 1.32)], 0.091, Color("#ff6516"))
	for i in 16:
		var off := _rng.randf_range(-0.802, 0.85)
		_bud(Vector3(off, 1.63 - absf(off) * 0.62 + _rng.randf_range(-0.35, 0.34), -0.32),
				_rng.randf_range(0.013, 0.043), GOLD)
	_fall(0.16, 1.03, Color("#ff5817"))
	_line([Vector3(-0.53, 0.22, 0.66), Vector3(-0.74, 0.034, 0.85),
			Vector3(-0.74, 0.04, 1.16)], 0.072, Color("#ff7819"))
	_fall(-0.74, 0.67, Color("#ff8614"), 0.095)
	var bird := Vector3(-0.13, 1.46, 0.15)
	for side in [-1, 1]:
		for j in 4:
			var tip := bird + Vector3(side * (0.63 + j * 0.12), 0.60 - 0.145 * j, -0.13 * j)
			var middle := (tip + bird) * 0.5 + Vector3(0, 0.104, 0)
			_tube(bird + Vector3(0, 0.088 - j * 0.032, 0), middle, 0.113, 0.096, GOLD.lerp(CORAL, j * 0.23), 5)
			_tube(middle, tip, 0.096, 0, GOLD.lerp(CORAL, j * 0.23), 5)
		_tube(bird, bird + Vector3(side * 0.39, -0.40, 0.18), 0.10, 0.0, CORAL)
	_oval(bird, Vector3(0.126, 0.23, 0.14), GOLD)
	_bud(bird + Vector3(0.04, 0.21, 0.04), 0.114, LIGHT)
	_tube(bird + Vector3(0.04, 0.2, 0.06), bird + Vector3(0.24, 0.17, 0.24), 0.08, 0, GOLD)

func _windmill() -> void:
	_base(Color("#bbdc4b"), Color("#9f7450"))
	_post(Vector3(0, 0, -0.15), 1.17, 0.49, CREAM, 0.31)
	_post(Vector3(0, 1.12, -0.15), 0.51, 0.49, JADE, 0.015)
	_post(Vector3(0, 1.086, -0.15), 0.048, 0.48, GOLD)
	_post(Vector3(0, 0, 0.285), 0.34, 0.125, WOOD)
	var hub := Vector3(0, 1.08, 0.33)
	for i in 4:
		var d := Vector3.UP.rotated(Vector3.BACK, i * PI * 0.5 - 0.53)
		var t := d.rotated(Vector3.BACK, PI * 0.5)
		_tube(hub, hub + d * 0.99, 0.037, 0.027, WOOD, 5)
		_quad(hub + d * 0.24, hub + d * 0.99, hub + d * 0.95 + t * 0.24, hub + d * 0.31 + t * 0.093, LIGHT)
		_tube(hub + d * 0.88, hub + d * 0.85 + t * 0.22, 0.027, 0.027, GOLD, 5)
	_bud(hub, 0.138, GOLD)
	for side in [-1, 1]:
		_tree(Vector3(side * 0.98, 0, 0.08), 0.78)
		_post(Vector3(side * 0.74, 0, 0.64), 0.68, 0.041, WOOD)
		_post(Vector3(side * 0.74, 0.48, 0.64), 0.218, 0.165, GOLD, 0.068)
	for i in 28:
		_bud(Vector3(_rng.randf_range(-1.03, 1.03), 0.11, _rng.randf_range(0.53, 0.91)), 0.062, LIGHT if i % 3==0 else GOLD)

func _whale() -> void:
	_base(SEA, Color("#288eb9"), false)
	var blue := Color("#106abb")
	var p := Vector3(0.16, 1.07, 0)
	_oval(p, Vector3(0.86, 0.49, 0.46), blue, 0.53, 12)
	_oval(p + Vector3(0.088, -0.15, 0.016), Vector3(0.75, 0.343, 0.44), SNOW, 0.53, 12)
	_tube(Vector3(-0.26, 0.83, 0), Vector3(-0.96, 0.47, 0), 0.32, 0.095, blue)
	for s in [-1, 1]:
		_oval(Vector3(-1.00, 0.59, 0.19 * s), Vector3(0.33, 0.079, 0.21), blue, float(-s) * 0.75)
		_oval(p + Vector3(-0.16, -0.20, 0.40 * s), Vector3(0.42, 0.093, 0.137), blue, 0.27)
		_bud(p + Vector3(0.34, 0.16, 0.416 * s), 0.08, NIGHT)
		for i in 3:
			_bud(p + Vector3(-0.094 - i * 0.129, 0.134 - 0.056 * i, s * (0.44 - 0.021 * i * i)), 0.043 - i * 0.006, SEA)
		_bud(p + Vector3(0.36, 0.184, 0.47 * s), 0.022, LIGHT)
	for i in 4:
		var d := float(i) - 1.5
		_line([p + Vector3(0, 0.34, 0), p + Vector3(d * 0.16, 0.78, 0),
				p + Vector3(d * 0.31, 0.86 - absf(d) * 0.06, 0)], 0.032, SEA)
	for i in 13:
		var a := TAU * i / 13
		_oval(Vector3(cos(a), 0.115, sin(a) * 0.84), Vector3(0.25, 0.106, 0.21), SNOW, 0, 6)
		if i % 2 == 0:
			_crystal(Vector3(cos(a), 0.12, sin(a) * 0.83), 0.09, 0.31, CORAL, 0.075)
	_fall(-0.46, 1.04)
	_fall(0.33, 0.78)

func _gardens() -> void:
	_base(Color("#93d975"), GREEN_ROCK)
	_post(Vector3(0, 0, -0.36), 0.44, 0.98, CREAM)
	_post(Vector3(0, 0.42, -0.36), 0.08, 1.04, LEAF)
	_dome(Vector3(0, 0.5, -0.38), 1.30, 0.46)
	_arc(Vector3(0, 1.78, -0.38), Vector3.RIGHT * 0.20, Vector3.UP * 0.20, 0.027, GOLD)
	for s in [-1, 1]:
		_spire(Vector3(0.69 * s, 0.48, -0.37), 1.02, 0.15)
		_spire(Vector3(0.39 * s, 0.02, 0.56), 0.77, 0.162)
		_tree(Vector3(0.97 * s, 0, 0.30), 0.85, Color("#ff74a9"))
		_tree(Vector3(1.15 * s, 0, -0.12), 0.55, Color("#ffbed7"))
		_arc(Vector3(0.36 * s, 0.08, 0.81), Vector3.RIGHT * 0.34, Vector3.UP * 0.40, 0.073, LIGHT, 0, PI, 12)
		_fall(s * 0.73, 0.68, SEA, 0.076)
	_tube(Vector3(0, 0.52, 0.44), Vector3(0, 0.033, 0.59), 0.147, 0.14, SEA, 7)
	_fall(0, 1.29, SEA, 0.144)

func _gear(p: Vector3, r: float, dark: Color) -> void:
	_tube(p - Vector3.BACK * 0.08, p, r, r, dark, 14)
	_arc(p, Vector3.RIGHT * r * 0.85, Vector3.UP * r * 0.85, r * 0.15, GOLD, 0, TAU, 14)
	for i in 10:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 10)
		_tube(p + d * r * 0.88, p + d * r * 1.20, r * 0.17, r * 0.16, GOLD, 4)
		if i % 2 == 0:
			_tube(p, p + d * r * 0.95, r * 0.09, r * 0.08, GOLD, 4)
	_bud(p, r * 0.28, GOLD)

func _workshop() -> void:
	_base(Color("#f2b459"), Color("#995445"))
	var center := Vector3(0, 1.03, 0)
	_post(Vector3.ZERO, 0.27, 0.63, WOOD, 0.53)
	_post(Vector3.UP * 0.26, 0.12, 0.56, GOLD, 0.40)
	_tube(center - Vector3.UP * 0.64, center + Vector3.UP * 0.14, 0.0, 0.39, Color("#16c9f3"), 6)
	_tube(center + Vector3.UP * 0.14, center + Vector3.UP * 0.75, 0.39, 0.0, Color("#94fffa"), 6)
	_arc(center, Vector3.RIGHT * 0.76, Vector3.UP * 0.81, 0.056, GOLD)
	_arc(center, Vector3(0.84, 0.38, 0), Vector3.BACK * 0.78, 0.043, CREAM)
	_bud(center + Vector3.UP * 0.82, 0.10, GOLD)
	_dome(Vector3(-0.81, 0, -0.16), 0.77, 0.38)
	_spire(Vector3(1.0, 0, -0.30), 1.20, 0.253)
	_gear(Vector3(0.78, 0.48, 0.51), 0.39, WOOD)
	_gear(Vector3(-0.73, 0.32, 0.59), 0.25, WOOD)
	_gear(Vector3(0.04, 0.27, 0.76), 0.23, NIGHT)

func _fort() -> void:
	_base(Color("#60a980"), Color("#425775"))
	var roof := Color("#245689")
	_post(Vector3(0, 0, -0.05), 0.60, 0.87, CREAM)
	_post(Vector3(0, 0.58, -0.05), 0.123, 0.91, roof)
	_spire(Vector3(0, 0.60, -0.24), 1.30, 0.32, roof)
	for s in [-1, 1]:
		_spire(Vector3(s * 0.48, 0.58, -0.04), 0.94, 0.205, roof)
		_spire(Vector3(s * 0.92, 0.01, 0.25), 1.15, 0.23, roof)
		_fall(s * 0.81, 0.72)
		_tri(Vector3(s * 0.93, 1.16, 0.23), Vector3(s * 1.22, 1.10, 0.23), Vector3(s * 0.93, 1.00, 0.23), CORAL)
	_arc(Vector3(0, 0.06, -0.27), Vector3.RIGHT * 1.425, Vector3.UP * 1.96, 0.028, SEA, 0, PI, 26)
	_arc(Vector3(0, 0.09, -0.27), Vector3(1.28, 0, 0.55), Vector3.UP * 1.97, 0.019, Color("#c4f4ff"), 0, PI, 26)
	_tube(Vector3(0, 0.58, 0.86), Vector3(0, 0.58, 0.95), 0.48, 0.42, roof, 6)
	_star(Vector3(0, 0.58, 0.96), 0.37)

func _clock() -> void:
	_base(Color("#9377c9"), Color("#59518d"))
	var center := Vector3(0, 1.185, 0)
	_tube(center + Vector3.FORWARD * 0.18, center, 0.79, 0.77, NIGHT, 24)
	_arc(center, Vector3.RIGHT * 0.76, Vector3.UP * 0.76, 0.083, GOLD)
	_arc(center, Vector3.RIGHT * 0.496, Vector3.UP * 0.496, 0.018, GOLD)
	for i in 12:
		var d := Vector3.UP.rotated(Vector3.BACK, i * TAU / 12)
		_tube(center + d * 0.55, center + d * 0.658, 0.041, 0.028, LIGHT, 5)
	_line([center + Vector3(-0.30, 0.18, 0.035), center + Vector3.BACK * 0.035,
			center + Vector3(0.20, 0.425, 0.035)], 0.041, CREAM)
	_bud(center + Vector3.BACK * 0.05, 0.089, GOLD)
	_tube(Vector3(0, 0.54, 0.17), Vector3(-0.11, 0.24, 0.39), 0.043, 0.043, WOOD)
	_star(Vector3(-0.11, 0.235, 0.41), 0.20)
	_gear(Vector3(-0.78, 0.52, 0.19), 0.39, WOOD)
	_gear(Vector3(0.76, 0.36, 0.21), 0.31, WOOD)
	_tree(Vector3(1.07, 0, -0.16), 0.75, Color("#bf5fdb"))
	_tree(Vector3(-1.02, 0, -0.24), 0.76, Color("#e883e4"))
	_fall(-0.37, 1.03, Color("#9ea6ff"))

func _maze() -> void:
	_base(Color("#2276a2"), Color("#443a83"), false)
	_post(Vector3(0, 0.02, 0), 0.13, 1.07, Color("#40599f"))
	for i in 3:
		var r := 1.13 - 0.31 * i
		var p := Vector3(0, 0.15 + i * 0.133, 0)
		for side in 3:
			var a := TAU * side / 3 + i * 0.85
			_arc(p, Vector3.RIGHT * r, Vector3.BACK * r * 0.91, 0.117, NIGHT, a, 1.76, 9)
			_arc(p + Vector3.UP * 0.097, Vector3.RIGHT * r, Vector3.BACK * r * 0.91, 0.046, SEA, a, 1.76, 9)
	for s in [-1, 1]:
		_spire(Vector3(s * 1.02, 0, -0.48), 0.82, 0.16, Color("#6672ae"))
		_fall(s * 0.53, 0.95, SEA, 0.09)
	var star := Vector3(0, 1.17, 0)
	_arc(star, Vector3(1.13, 0.515, 0), Vector3.BACK * 0.635, 0.031, Color("#a0c5ff"))
	_arc(star, Vector3(0.71, -0.36, 0), Vector3.BACK * 0.76, 0.023, Color("#cea4ff"))
	_star(star, 0.71)
	_bud(star + Vector3(0.94, 0.44, 0.33), 0.116, CORAL)
	_bud(star + Vector3(-0.71, 0.36, 0), 0.087, SEA)

func _harbor() -> void:
	_base(SEA, Color("#659399"), false)
	var foot := Vector3(0.22, 0, -0.27)
	_post(foot, 0.135, 0.95, Color("#e6c681"), 0.83)
	for i in 5:
		var bottom := 0.41 - i * 0.041
		_post(foot + Vector3.UP * (0.1 + i * 0.25), 0.252, bottom, CORAL if i % 2 == 0 else LIGHT, bottom - 0.041)
	_post(foot + Vector3.UP * 1.35, 0.094, 0.35, JADE)
	_post(foot + Vector3.UP * 1.44, 0.31, 0.21, GOLD)
	for i in 5:
		var a := TAU * i / 5
		_post(foot + Vector3(0.208 * cos(a), 1.43, 0.208 * sin(a)), 0.348, 0.024, WOOD)
	_post(foot + Vector3.UP * 1.757, 0.25, 0.36, JADE, 0.012)
	_tree(Vector3(0.95, 0.08, -0.35), 0.66)
	_spire(Vector3(0.69, 0.12, 0.02), 0.44, 0.184)
	for s in [-1, 1]:
		var p := Vector3(s * 0.73, 0.094, 0.62)
		var h := 0.89 if s < 0 else 0.58
		_oval(p, Vector3(0.42, 0.145, 0.18), WOOD)
		_post(p, h + 0.14, 0.025, WOOD)
		_tri(p + Vector3(0, 0.20, 0), p + Vector3(0.38, 0.21, 0), p + Vector3(0, h + 0.13, 0), CREAM)
		_tri(p + Vector3(-0.32, 0.22, 0), p + Vector3(0, 0.19, 0), p + Vector3(0, h, 0), GOLD if s > 0 else CORAL)
	_fall(0, 1.02)

func _stargazer() -> void:
	_base(SNOW, Color("#375385"), false)
	var dome := Vector3(-0.18, 0.015, -0.17)
	_dome(dome, 1.375, 0.70, Color("#244781"))
	var aim := Vector3(0.83, 0.52, 0.39).normalized()
	var start := Vector3(0.02, 1.07, 0.15)
	_tube(start, start + aim * 1.20, 0.193, 0.297, Color("#d98d3c"), 12)
	for i in [0.38, 0.80, 1.18]:
		var q: Vector3 = start + aim * i
		var r: float = 0.225 + i * 0.088
		_tube(q, q + aim * 0.096, r, r, GOLD, 12)
	_tube(start + aim * 1.28, start + aim * 1.298, 0.27, 0.23, NIGHT, 12)
	_tube(start + aim * 1.30, start + aim * 1.307, 0.192, 0.19, JADE, 10)
	_bud(start + aim * 1.31 + Vector3(0, 0.073, 0.04), 0.053, LIGHT)
	_pine(Vector3(-1.03, 0, 0.22), 1.16, true)
	_pine(Vector3(-0.72, 0, 0.68), 0.73, true)
	_pine(Vector3(0.91, 0, 0.19), 0.84, true)
	_pine(Vector3(0.69, 0, 0.62), 0.59, true)
	_star(Vector3(-0.76, 1.55, -0.17), 0.175)
	_fall(-0.22, 1.0, Color("#76befc"))

func _sky_tree() -> void:
	_base(GRASS, GREEN_ROCK)
	_tube(Vector3(0, 0, -0.31), Vector3(-0.18, 0.84, -0.30), 0.32, 0.18, WOOD)
	_tube(Vector3(-0.18, 0.84, -0.30), Vector3(0.13, 1.56, -0.28), 0.20, 0.121, WOOD)
	for i in 10:
		var a := TAU * i / 10
		var tip := Vector3(0.85 * cos(a), 1.24 + sin(a + 1.0) * 0.14, 0.52 * sin(a) - 0.29)
		_tube(Vector3(-0.12, 0.65, -0.31), tip, 0.109, 0.046, WOOD, 6)
		var hue := Color("#f5cd38") if i % 3 != 0 else Color("#9ac934")
		_oval(tip, Vector3(0.46, 0.31, 0.403), hue, 0, 7)
		_bud(tip + Vector3(0, 0.21, 0.27), 0.17, hue.lightened(0.18))
		_oval(tip * 0.67 + Vector3(0.08, 0.69, -0.16), Vector3(0.46, 0.379, 0.50), hue.lightened(0.17), 0, 7)
		if i % 2 == 0:
			var bead := tip - Vector3.UP * 0.51
			_tube(tip, bead, 0.012, 0.012, GOLD, 4)
			_bud(bead, 0.071, Color("#fff7a0"))
	_oval(Vector3(0.12, 1.72, -0.33), Vector3(0.67, 0.35, 0.49), Color("#ffdf63"))
	_dome(Vector3(0.83, 0.01, 0.26), 0.77, 0.32)
	_spire(Vector3(-0.87, 0.014, -0.01), 0.87, 0.184)
	_fall(0.51, 1.08)
	_fall(-0.79, 0.76, SEA, 0.085)
	var rover := Vector3(-0.195, 0.282, 0.69)
	_oval(rover, Vector3(0.347, 0.242, 0.26), CREAM)
	_oval(rover + Vector3(0, 0.021, 0.15), Vector3(0.288, 0.162, 0.14), NIGHT)
	for side in [-1, 1]:
		_bud(rover + Vector3(0.105 * side, 0.037, 0.279), 0.049, SEA)
		_bud(rover + Vector3(0.21 * side, -0.14, 0.09), 0.134, NIGHT)
		_oval(rover + Vector3(0.081 * side, 0.285, 0), Vector3(0.139, 0.064, 0.045), LEAF, 0.46 * side)
