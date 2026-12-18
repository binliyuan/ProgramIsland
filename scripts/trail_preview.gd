extends SubViewportContainer

## 任务栏里的微缩棋盘。一次绘制整张路线，只有关卡或可用空间变化时才重新渲染。
const SURFACES := [
	Color("#b6ebff"), Color("#c6ceff"), Color("#b3e695"), Color("#ffba8c"),
	Color("#c6ed9c"), Color("#94e9ec"), Color("#a1ebc8"), Color("#ffda98"),
	Color("#afc2ef"), Color("#dfb6ff"), Color("#adccf7"), Color("#abeaf5"),
	Color("#bddaff"), Color("#9cf0d5"),
]
const RIM := [
	Vector2(-0.39, -0.48), Vector2(0.39, -0.48), Vector2(0.48, -0.39), Vector2(0.48, 0.39),
	Vector2(0.39, 0.48), Vector2(-0.39, 0.48), Vector2(-0.48, 0.39), Vector2(-0.48, -0.39),
]
const GOLD := Color("#ffba31")
const START := Color("#26e5a9")
const CREAM := Color("#fffad3")

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _mesh := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()
var _bounds := Rect2()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	stretch = true
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation_degrees = Vector3(-43, -16, 0)
	_view.add_child(_camera)
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model := MeshInstance3D.new()
	model.name = "RouteModel"
	model.mesh = _mesh
	_view.add_child(model)
	_view.size_changed.connect(_frame_route)
	visibility_changed.connect(_frame_route)

func show_level(data: Dictionary, chapter: int) -> void:
	var gems := {}
	for cell in data.get("gem_cells", []):
		gems[Vector2i(cell[0], cell[1])] = true
	var rows = data.map
	var surface: Color = SURFACES[chapter]
	_bounds = Rect2()
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	for y in rows.size():
		for x in rows[y].length():
			var mark: String = rows[y][x]
			if mark == ".":
				continue
			var cell := Vector2i(x, y)
			var p := Vector3(x, 0, y)
			var tint := surface.lightened(0.16) if (x + y) % 2 else surface
			match mark:
				"S": tint = START
				"V": tint = Color("#ff8766")
				"^":
					_gap(p)
					continue
			if cell == data.goal:
				tint = GOLD
			_tile(p, tint)
			if mark == "S":
				_arrow(p)
			if mark == "V":
				_sled(p)
			if cell == data.goal:
				_beacon(p)
			if mark == "*" or gems.has(cell):
				_gem(p)
	for cell in data.get("checkpoints", []):
		_disk(Vector3(cell.x, 0.02, cell.y), 0.23, Color("#2677ec"))
	for cell: Vector2i in data.get("animals", {}):
		_penguin(Vector3(cell.x, 0.03, cell.y), data.animals[cell])
	_mesh.surface_end()
	_frame_route()

func _frame_route() -> void:
	if not _bounds.has_area() or _view.size.y <= 0:
		return
	var aspect := float(_view.size.x) / _view.size.y
	var center := _bounds.get_center()
	_camera.position = _camera.basis * Vector3(center.x, center.y, 64)
	_camera.size = maxf(_bounds.size.y, _bounds.size.x / aspect) * 1.09
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

# 以实际格子的相机投影取景，弯折或稀疏地图不会被四角空白挤小。
func _include(p: Vector3) -> void:
	var local := p * _camera.basis
	var point := Vector2(local.x, local.y)
	_bounds = Rect2(point, Vector2.ZERO) if _bounds == Rect2() else _bounds.expand(point)

func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_mesh.surface_set_color(tint)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(b)
	_mesh.surface_add_vertex(c)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(a, b, c, tint)
	_triangle(c, d, a, tint)

func _tile(p: Vector3, tint: Color) -> void:
	var bottom := p + Vector3.DOWN * 0.35
	var side := tint.lerp(Color("#144078"), 0.48)
	for i in RIM.size():
		var a := Vector3(RIM[i - 1].x, 0, RIM[i - 1].y)
		var b := Vector3(RIM[i].x, 0, RIM[i].y)
		var front := p + Vector3.DOWN * 0.065
		_triangle(p, p + a * 0.88, p + b * 0.88, tint)
		_quad(p + a * 0.88, p + b * 0.88, front + b, front + a, tint.lightened(0.52))
		_quad(front + a, front + b, bottom + b * 0.90, bottom + a * 0.90,
			side.lightened(0.22 if a.x + b.x < 0 else 0.0))
	_include(p + Vector3(-0.48, -0.35, -0.48))
	_include(p + Vector3(0.48, 0, 0.48))
	_include(p + Vector3(0.48, 0, -0.48))
	_include(p + Vector3(-0.48, -0.35, 0.48))

func _disk(p: Vector3, r: float, tint: Color) -> void:
	for i in 14:
		var angle := TAU * i / 14.0
		_triangle(p, p + Vector3.RIGHT.rotated(Vector3.UP, angle) * r,
			p + Vector3.RIGHT.rotated(Vector3.UP, angle + TAU / 14.0) * r, tint)

func _arrow(p: Vector3) -> void:
	p.y += 0.02
	_disk(p, 0.34, Color("#0b9c83"))
	p.y += 0.02
	_triangle(p + Vector3(-0.10, 0, -0.22), p + Vector3(0.23, 0, 0),
		p + Vector3(-0.10, 0, 0.22), Color.WHITE)

func _beacon(p: Vector3) -> void:
	_disk(p + Vector3.UP * 0.012, 0.34, CREAM)
	_disk(p + Vector3.UP * 0.024, 0.23, Color("#eb851d"))
	var mast := p + Vector3(-0.10, 0, -0.10)
	var top := mast + Vector3.UP * 1.06
	var offset := Vector3.RIGHT * 0.035
	_quad(mast - offset, mast + offset, top + offset, top - offset, CREAM)
	var tip := top + Vector3(0.64, -0.26, 0)
	_triangle(top + offset, tip, top + Vector3(0.03, -0.50, 0), GOLD)
	_triangle(top + offset, tip, top + Vector3(0.03, -0.15, 0), CREAM)
	_include(top)
	_include(tip)

func _gem(p: Vector3) -> void:
	_disk(p + Vector3.UP * 0.01, 0.26, Color("#8c79d9"))
	var top := p + Vector3.UP * 0.79
	for i in 6:
		var a := p + Vector3(0.31, 0.39, 0).rotated(Vector3.UP, TAU * i / 6)
		var b := p + Vector3(0.31, 0.39, 0).rotated(Vector3.UP, TAU * (i + 1) / 6)
		_triangle(top, a, b, Color("#da95ff") if i % 2 else Color("#a64cff"))
		_triangle(p, b, a, Color("#7828d4") if i % 2 else Color("#5123a6"))
	_include(top)

func _sled(p: Vector3) -> void:
	for z in [-0.24, 0.24]:
		var rail := p + Vector3(0, 0.05, z)
		_quad(rail + Vector3(-0.33, 0, -0.06), rail + Vector3(0.39, 0, -0.06),
			rail + Vector3(0.39, 0, 0.06), rail + Vector3(-0.33, 0, 0.06), CREAM)
	for x in [-0.19, 0.0, 0.19]:
		var seat := p + Vector3(x, 0.11, 0)
		_quad(seat + Vector3(-0.08, 0, -0.30), seat + Vector3(0.08, 0, -0.30),
			seat + Vector3(0.08, 0, 0.30), seat + Vector3(-0.08, 0, 0.30), Color("#994831"))

func _gap(p: Vector3) -> void:
	p.y -= 0.37
	_tile(p, Color("#25466b"))
	_triangle(p + Vector3(-0.15, 0.01, -0.41), p + Vector3(0.20, 0.01, 0.08),
		p + Vector3(-0.08, 0.01, 0.08), Color("#82c6f0"))
	_triangle(p + Vector3(0.07, 0.01, 0.41), p + Vector3(-0.08, 0.01, -0.08),
		p + Vector3(0.20, 0.01, -0.08), Color("#82c6f0"))

func _penguin(p: Vector3, kind: String) -> void:
	var ink := Color("#263453")
	var snow := Color("#f7fbff")
	_disk(p, 0.38, Color("#b69afa") if kind == "colony" else Color("#88cddd"))
	for i in RIM.size():
		var a := Vector3(RIM[i - 1].x, 0, RIM[i - 1].y) * 0.58
		var b := Vector3(RIM[i].x, 0, RIM[i].y) * 0.58
		var shoulder := p + Vector3.UP * 0.57
		_quad(p + a, p + b, shoulder + b, shoulder + a, snow if a.z + b.z > 0.50 else ink)
		_triangle(shoulder + a, shoulder + b, p + Vector3.UP * 0.83, ink.lightened(0.15))
	for side in [-1, 1]:
		var eye := p + Vector3(side * 0.10, 0.49, 0.29)
		_triangle(eye + Vector3(-0.05, 0.03, 0), eye + Vector3(0.05, 0.03, 0),
			eye + Vector3(0, -0.07, 0), ink)
		_disk(p + Vector3(side * 0.15, 0.04, 0.27), 0.11, GOLD)
	_triangle(p + Vector3(-0.10, 0.43, 0.30), p + Vector3(0.10, 0.43, 0.30),
		p + Vector3(0, 0.32, 0.50), GOLD)
	_include(p + Vector3(0.3, 0.83, -0.3))
	_include(p + Vector3(-0.4, 0.0, -0.4))
	_include(p + Vector3(0.4, 0.0, 0.4))
