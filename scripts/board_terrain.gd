extends RefCounted

## 关卡中的每个实格仍占一单位。岩壁只沿地图轮廓生成，整片步道一次绘制。
const Trail := preload("res://scripts/trail_islands.gd")

static func build(level: Dictionary, chapter: int) -> MeshInstance3D:
	var ground := MeshInstance3D.new()
	ground.name = "BoardTerrain"
	ground.mesh = Builder.new().terrain(level, chapter)
	return ground

class Builder extends Trail.Builder:
	const CORNERS := [Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1)]
	const SIDES := [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]
	const FROST := [0, 1, 12]
	const GARDENS := [2, 4, 6, 13]
	const TIDE := [5, 11]
	const START := Color("#1fc99b")
	const SUN := Color("#ffb329")

	var _chapter: int
	var _ground: Color
	var _rock: Color
	var _cells: Dictionary[Vector2i, String] = {}
	var _ledges: Dictionary[Vector2i, PackedVector3Array] = {}
	var _detailed := false

	func terrain(level: Dictionary, chapter: int) -> ArrayMesh:
		_chapter = chapter
		_ground = TERRAIN[chapter][0]
		_rock = TERRAIN[chapter][1]
		_rng.seed = 1601 * (chapter + 1) + 283 * int(level.get("number", 0))
		var gaps: Array[Vector2i] = []
		for y in level.map.size():
			var row: String = level.map[y]
			for x in row.length():
				if row[x] == "^":
					gaps.append(Vector2i(x, y))
				elif row[x] != ".":
					_cells[Vector2i(x, y)] = row[x]
		_detailed = _cells.size() <= 18
		for cell in _cells:
			var p := Vector3(cell.x, 0, cell.y)
			_surface(p, _cells[cell], cell == level.goal, (cell.x + cell.y) % 2 == 0)
			_cliffs(cell, p)
		for cell in gaps:
			_chasm(cell)
		return _bake()

	func _paving(even: bool) -> Color:
		match _chapter:
			0: return Color("#c0eaff") if even else Color("#64c9e9")
			1: return Color("#9ed1fc") if even else Color("#acb0f5")
			3: return Color("#d47c59") if even else Color("#bf624b")
			10: return Color("#5d90d4") if even else Color("#78b7e9")
			12: return Color("#93baee") if even else Color("#b4e3f4")
		return _ground.lightened(0.16 if even else 0.0)

	# 切角和浅色坡边勾勒格数。起点与终点重合时，保留金底上的起步方向。
	func _surface(p: Vector3, mark: String, goal: bool, even: bool) -> void:
		var color := _paving(even)
		if goal:
			color = SUN
		elif mark == "S":
			color = START
		var high := _slab(p, 0.44, 0.071)
		var bevel := _slab(p + Vector3.DOWN * 0.041, 0.484, 0.089)
		var base := _slab(p + Vector3.DOWN * 0.12, 0.48, 0.089)
		for i in high.size():
			_tri(p, high[i-1], high[i], color)
		_join(bevel, high, color.lightened(0.33))
		_join(base, bevel, color.darkened(0.12))
		if mark == "S":
			var c := p + Vector3.UP * 0.006
			var a := c + Vector3(0.33, 0, 0)
			var b := c + Vector3(-0.12, 0, -0.23)
			var d := c + Vector3(-0.12, 0, 0.23)
			_tri(a, b, c, Color("#cbfff0"))
			_tri(a, c, d, Color("#ecfff5"))
		elif _detailed and mark == "-" and _chapter in FROST:
			# 冰面的三角反光留在角落，不遮住路线上的收集品。
			var c := p + Vector3.UP * 0.004
			for s in [-1.0, 1.0]:
				_tri(c + Vector3(0.39, 0, -0.34) * s, c + Vector3(-0.18, 0, -0.42) * s,
					c + Vector3(0.15, 0, -0.26) * s, color.lightened(0.26))

	func _slab(p: Vector3, half: float, cut: float) -> PackedVector3Array:
		var ring := PackedVector3Array()
		for side in SIDES:
			var n := Vector3(side.x, 0, side.y)
			var v := n.cross(Vector3.UP) * (half - cut)
			ring.append(p + n * half + v)
			ring.append(p + n * half - v)
		return ring

	# 格点四周的实格共同决定岩层收缩方向。转角处两面使用完全相同的顶点。
	func _strata(vertex: Vector2i) -> PackedVector3Array:
		if _ledges.has(vertex):
			return _ledges[vertex]
		var edge := Vector3(vertex.x - 0.5, 0, vertex.y - 0.5)
		var inward := Vector3.ZERO
		for corner in CORNERS:
			if _cells.has(vertex - corner):
				inward += Vector3(0.5 - corner.x, 0, 0.5 - corner.y)
		inward = inward.normalized()
		var profile := PackedVector3Array([
			edge + Vector3.DOWN * 0.105,
			edge + Vector3.DOWN * _rng.randf_range(0.20, 0.27),
			edge + inward * 0.084 + Vector3.DOWN * _rng.randf_range(0.40, 0.54),
			edge + inward * 0.265 + Vector3.DOWN * _rng.randf_range(0.63, 0.89)
		])
		_ledges[vertex] = profile
		return profile

	func _cliffs(cell: Vector2i, p: Vector3) -> void:
		var tip := p + Vector3(_rng.randf_range(-0.13, 0.13), -_rng.randf_range(0.95, 1.34), _rng.randf_range(-0.13, 0.13))
		var trim := _ground.lerp(_rock, 0.31)
		var dark := _rock.lerp(NIGHT, 0.5)
		for i in 4:
			var a := _strata(cell + CORNERS[i])
			var b := _strata(cell + CORNERS[(i + 1) % 4])
			_tri(p + Vector3.DOWN * 0.105, a[0], b[0], _rock)
			_tri(tip, b[3], a[3], dark.darkened(_rng.randf_range(0, 0.25)))
			if _cells.has(cell + SIDES[i]):
				continue
			var normal := Vector3(SIDES[i].x, 0, SIDES[i].y)
			var center := (a[0] + b[0]) * 0.5
			_quad(a[1], b[1], b[0], a[0], trim)
			# 晶簇和岩石的中脊突出侧面，避免长步道形成笔直的方墙。
			var ridge := center + normal * 0.033 + Vector3.DOWN * _rng.randf_range(0.31, 0.52)
			var face := _rock.lightened(_rng.randf_range(0.10, 0.30))
			_tri(ridge, b[1], a[1], face)
			_tri(ridge, a[1], a[2], _rock)
			_tri(ridge, a[2], a[3], _rock.darkened(0.12))
			_tri(ridge, a[3], b[3], dark)
			_tri(ridge, b[3], b[2], _rock.darkened(0.24))
			_tri(ridge, b[2], b[1], face.darkened(0.12))
			if _detailed or _rng.randf() < 0.29:
				_dress(center, normal)

	func _dress(edge: Vector3, normal: Vector3) -> void:
		var along := normal.cross(Vector3.UP)
		var start := edge + normal * 0.045 + along * _rng.randf_range(-0.21, 0.21)
		var color: Color
		if _chapter in FROST:
			color = [Color("#80e6fc"), Color("#9584f7"), Color("#83c6ff")][FROST.find(_chapter)]
			var amount := _rng.randi_range(1, 4) if _detailed else 1
			for j in amount:
				var top := start + along * ((j - (amount - 1) * 0.5) * 0.122)
				var end := top + Vector3.DOWN * _rng.randf_range(0.17, 0.82)
				_tube(top, end, _rng.randf_range(0.054,0.086), 0.005, color.lightened(_rng.randf_range(0.0, 0.45)), 4)
				_oval(top + Vector3.UP * 0.029, Vector3(0.093, 0.078, 0.09), SNOW, 0, 5)
			if _detailed and _rng.randf() < 0.32:
				_stream(start - along * 0.19, along, SEA)
			elif _detailed and _rng.randf() < 0.48:
				_crystal(start + Vector3.UP * 0.04, 0.066, 0.23, color, 0.035)
		elif _chapter in GARDENS:
			_tube(start + Vector3.UP * 0.05, start + Vector3.DOWN * 0.19, 0.075, 0.024, LEAF, 4)
			color = [LIGHT, GOLD, Color("#ff93bb"), Color("#ffca3d")][GARDENS.find(_chapter)]
			for j in _rng.randi_range(1,3):
				var bud := start + along * ((j - 1) * 0.099)
				_bud(bud + Vector3.UP * 0.09, 0.068, LEAF)
				_bud(bud + Vector3.UP * _rng.randf_range(0.15,0.22), 0.047, color)
			if _rng.randf() < 0.48:
				var end := start + Vector3.DOWN * _rng.randf_range(0.55, 1.01)
				_tube(start, end, 0.028, 0.01, JADE, 4)
				for i in 4:
					var leaf := start.lerp(end, 0.22 * (i + 1))
					_bud(leaf + along * (0.041 if i % 2 else -0.041), 0.065, LEAF)
		elif _chapter in TIDE or _chapter == 3:
			color = Color("#ff590f") if _chapter == 3 else SEA
			if _rng.randf() < 0.45:
				_stream(start, along, color)
			elif _chapter == 3:
				var middle := start - Vector3.UP * 0.28 + along * 0.062
				_tube(start, middle, 0.039, 0.035, color, 4)
				_tube(middle, middle + Vector3.DOWN * 0.20 - along * 0.125, 0.035, 0.009, GOLD, 4)
			else:
				for j in 3:
					_bud(start + along * 0.09 * j, 0.054, LIGHT)
			_bud(start - along * 0.152, 0.065, GOLD if _chapter == 3 else CORAL)
		else:
			color = [GOLD, CORAL, Color("#ffd680"), Color("#87f7ff")][_chapter - 7]
			_tube(start, start + Vector3.DOWN * 0.39, 0.093, 0.049, _rock.darkened(0.17), 5)
			_tube(start, start + Vector3.DOWN * 0.059, 0.096, 0.094, color, 5)
			_bud(start + Vector3.DOWN * 0.42, 0.061, color)

	func _stream(p: Vector3, along: Vector3, color: Color) -> void:
		for i in 3:
			var top := p + along * ((i - 1) * 0.049)
			var bottom := top + Vector3.DOWN * _rng.randf_range(0.65, 1.06)
			_tube(top, bottom, 0.031, 0.017, color.lightened(i * 0.28), 4)
			_bud(bottom + Vector3.DOWN * 0.10, 0.021, color.lightened(0.39))

	# 跳跃目标之间的裂缝比步道低半格，中间留出锯齿状空隙。
	func _chasm(cell: Vector2i) -> void:
		var p := Vector3(cell.x, -0.49, cell.y)
		var axis := Vector3.RIGHT if _cells.has(cell + Vector2i.RIGHT) else Vector3.BACK
		var across := axis.cross(Vector3.UP)
		var edge: Array[float] = [-0.06, 0.12, -0.12, 0.06]
		for side: float in [-1.0, 1.0]:
			for i in 3:
				var a := p + across * (i - 1.5) * 0.28
				var b := a + across * 0.28
				var v := a + axis * (edge[i] + side * 0.10)
				var w := b + axis * (edge[i + 1] + side * 0.10)
				var outer := axis * side * 0.43
				_quad(v, w, b + outer, a + outer, Color("#24597c"))
				_quad(v, v + Vector3.DOWN * 0.13, w + Vector3.DOWN * 0.13, w, Color("#132c4c"))
				_tube(v, w, 0.021, 0.021, ICE, 4)
