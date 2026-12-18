extends RefCounted

## 小芽的观景崖。原点是人物双脚之间，+Z 为镜头方向；所有尺寸单位为米。
## 每次翻页仅创建实例节点。岩壁、罗盘和植物原型只在第一次进入时生成。
static var _ground: ArrayMesh
static var _plants: Array[MultiMesh] = []
var _rng := RandomNumberGenerator.new()
var _tool := SurfaceTool.new()

static func build() -> Node3D:
	if _ground == null:
		var maker = new()
		maker._bake()
	var ridge := Node3D.new()
	ridge.name = "SproutLookout"
	var rock := MeshInstance3D.new()
	rock.name = "CompassRidge"
	rock.mesh = _ground
	ridge.add_child(rock)
	for patch in _plants:
		var field := MultiMeshInstance3D.new()
		field.name = patch.resource_name
		field.multimesh = patch
		field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ridge.add_child(field)
	return ridge

func _bake() -> void:
	_rng.seed = 61731
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_terrain()
	_compass()
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.albedo_color = Color("#d8d8dc")
	stone.roughness = 0.96
	_tool.set_material(stone)
	_ground = _tool.commit()
	_meadow()

func _rand(a: float, b: float) -> float:
	return _rng.randf_range(a, b)

func _vertex(p: Vector3, normal: Vector3, color: Color) -> void:
	_tool.set_normal(normal)
	_tool.set_color(color)
	_tool.add_vertex(p)

func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color, outward := Vector3.UP) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0:
		normal = -normal
		var swap := b
		b = c
		c = swap
	_vertex(a, normal, tint)
	_vertex(b, normal, tint)
	_vertex(c, normal, tint)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, outward := Vector3.UP) -> void:
	_face(a, b, c, tint, outward)
	_face(a, c, d, tint, outward)

func _edge(z: float) -> float:
	return 1.24 + 0.11 * sin(5.0 * z) + 0.072 * sin(10.2 * z) + 0.56 * maxf(0, z - 0.38)

func _back(x: float) -> float:
	return -1.21 + 0.12 * sin(2.2 * x) + 0.11 * sin(5.3 * x)

func _height(x: float, z: float) -> float:
	var ripple := 0.052 * sin(5.0 * x + z) + 0.051 * cos(6.2 * z - x * 2.1)
	return -0.032 + smoothstep(0.74, 1.4, Vector2(x, z).length()) * (ripple - 0.117 * x - 0.06 * z)

func _track(x: float, z: float) -> float:
	return absf(z + 0.52 * x + 0.07 * sin(x * 4.0)) if x < 0 else Vector2(x, z).length()

func _terrain() -> void:
	var previous: Array[Vector3] = []
	for row in 26:
		var current: Array[Vector3] = []
		for column in 36:
			var x := lerpf(-5.0, _edge(-1.2 + row * 0.17), column / 35.0)
			var z := lerpf(_back(x), 3.1, row / 25.0)
			if column == 35:
				x = _edge(z)
			else:
				x += _rand(-0.047, 0.047)
			z += _rand(-0.035, 0.035)
			var p := Vector3(x, _height(x, z), z)
			current.append(p)
			if row > 0 and column > 0:
				var t := _rand(0, 1)
				var tint := Color("#58872e").lerp(Color("#b0bb45"), t)
				if _track(x - 0.08, z - 0.08) < _rand(0.21, 0.30):
					tint = Color("#bc904a").lerp(Color("#eed199"), t)
				_quad(previous[column - 1], previous[column], p, current[column - 1], tint)
			if row == 0 and column > 0:
				_wall(current[column - 1], p, Vector3.FORWARD)
			elif row > 0 and column == 35:
				_wall(previous[column], p, Vector3.RIGHT)
		previous = current

	# 崖沿叠出大小不一的花岗岩与草间的碎石。
	for i in 18:
		var z := -1.06 + i * 0.24
		var x := _edge(z) - 0.053
		_stone(Vector3(x, _height(x, z), z), Vector3(_rand(0.15, 0.32), _rand(0.8, 1.7), 0.29))
	for i in 140:
		var x := _rand(-3.1, 1.67)
		var z := _rand(_back(x), 2.3)
		if x > _edge(z) or Vector2(x, z).length() < 0.84:
			continue
		var radius := _rand(0.028, 0.13)
		if z < -0.9 or x > _edge(z) - 0.23:
			radius *= 1.7
		_stone(Vector3(x, _height(x, z) + radius * 0.37, z), Vector3(radius, radius, radius * 0.86))
	_stone(Vector3(1.23, 0.045, 0.22), Vector3(0.32, 0.78, 0.35))
	_stone(Vector3(1.12, 0.081, 0.13), Vector3(0.17, 0.25, 0.22))
	_stone(Vector3(1.72, -0.074, 1.21), Vector3(0.43, 0.84, 0.36))
	_stone(Vector3(-1.33, 0.235, -0.75), Vector3(0.33, 0.51, 0.35))

func _wall(a: Vector3, b: Vector3, outward: Vector3) -> void:
	var down := Vector3.DOWN * 2.9
	_quad(a, b, b + down, a + down, Color("#615646"), outward)

func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))

func _stone(at: Vector3, extent: Vector3) -> void:
	var tint := Color("#928775").lerp(Color("#e9cfa6"), _rand(0, 1))
	var phase := _rand(0, TAU)
	var previous: Array[Vector3] = []
	for i in 8:
		var direction := _radial(phase + (i % 7) * TAU / 7.0)
		var edge := direction * extent * (0.9 + 0.13 * sin((i % 7) * 14.0 + phase))
		var side: Array[Vector3] = [at + edge * 0.76, at + edge - Vector3.UP * extent.y * 0.16,
			at + edge * 0.81 - Vector3.UP * extent.y]
		if i > 0:
			_face(at, previous[0], side[0], tint)
			_quad(previous[0], side[0], side[1], previous[1], tint.darkened(0.12), direction)
			_quad(previous[1], side[1], side[2], previous[2], tint.darkened(0.31), direction)
		previous = side

func _compass() -> void:
	var brass := Color("#9b5e27")
	var veil := Color("#ffcb53")
	# 中央石刻嵌入草坡，石板上表面恰好是角色的站立平面。
	for i in 64:
		var a := _radial(i * TAU / 64.0)
		var b := _radial((i + 1) * TAU / 64.0)
		_face(Vector3.ZERO, a * 0.565, b * 0.565, Color("#e8d4ac"))
		_quad(a * 0.565, a * 0.59, b * 0.59, b * 0.565, brass)
		_quad(a * 0.59, a * 0.607, b * 0.607, b * 0.59, veil)
		_quad(a * 0.607, a * 0.84, b * 0.84, b * 0.607, Color("#a18e6d"))
		_quad(a * 0.84, b * 0.84, b * 0.84 + Vector3.DOWN * 0.14,
			a * 0.84 + Vector3.DOWN * 0.14, Color("#b49877"), a)
	for i in 16:
		var angle := i * TAU / 16.0
		var height := Vector3.UP * _rand(0.004, 0.013)
		var tone := Color("#c7aa82").lerp(Color("#f6e6be"), _rand(0, 1))
		for s in 4:
			var a := _radial(angle + PI / 8.0 * (s / 4.0 - 0.49))
			var b := _radial(angle + PI / 8.0 * ((s + 1) / 4.0 - 0.5))
			_quad(height + a * 0.617, height + a * 0.82, height + b * 0.82, height + b * 0.617, tone)
		if i % 2 == 0:
			var direction := _radial(angle)
			var crosswise := direction.cross(Vector3.UP) * 0.037
			var mid := height + direction * 0.717 + Vector3.UP * 0.002
			_quad(mid - direction * 0.073, mid + crosswise, mid + direction * 0.073,
				mid - crosswise, Color("#24796e"))
	for i in 8:
		var center := Vector3.UP * 0.002
		var direction := _radial(i * PI / 4)
		var tip := center + direction * (0.543 if i % 2 == 0 else 0.356)
		_face(center, center + _radial(i * PI / 4 + PI / 8) * 0.13, tip, brass)
		_face(center, center + _radial(i * PI / 4 - PI / 8) * 0.13, tip, veil)

func _meadow() -> void:
	# 本地高度决定振幅，根部不动。每棵植物用世界位置决定风的相位。
	var wind := ShaderMaterial.new()
	wind.shader = Shader.new()
	wind.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float wave = sin(2.8 * root.x + 3.1 * root.z + TIME * 2.3);
	float flutter = sin(root.z * 6.1 + TIME * 4.0);
	VERTEX.x += VERTEX.y * VERTEX.y * (wave + flutter * 0.37) * 0.74;
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 pigment = COLOR.rgb * 0.915;
	ALBEDO = OUTPUT_IS_SRGB ? pigment : pow(pigment, vec3(2.2));
	ROUGHNESS = 1.0;
}
"""
	var kinds := ["Grass", "SunlitGrass", "Daisies", "Poppies", "Cornflowers"]
	for kind in kinds.size():
		_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var grass := kind < 2
		if grass:
			_tuft(kind == 1)
		else:
			_flower([Color("#fff9eb"), Color("#ff7013"), Color("#91b2ff")][kind - 2], kind)
		_tool.set_material(wind)
		var patch := MultiMesh.new()
		patch.resource_name = kinds[kind]
		patch.mesh = _tool.commit()
		patch.transform_format = MultiMesh.TRANSFORM_3D
		var spots: Array[Transform3D] = []
		for i in [1100, 880, 153, 81, 57][kind]:
			var x := _rand(-2.7, 1.85)
			var z := _rand(_back(x), 2.1)
			var r := Vector2(x, z).length()
			if x > _edge(z) or r < 0.83 or _track(x, z) < 0.22:
				continue
			if not grass and absf(x) < 0.47 and z > 0.0:
				continue
			var scale := _rand(0.52, 1.24) * smoothstep(0.58, 1.14, r)
			var rot := _rand(-PI, PI) if grass else _rand(-0.97, 0.97)
			var where := Vector3(x, _height(x, z) - 0.013, z)
			spots.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * scale), where))
		patch.instance_count = spots.size()
		for i in spots.size():
			patch.set_instance_transform(i, spots[i])
		_plants.append(patch)

func _leaf(at: Vector3, tip: Vector3, width: float, tint: Color) -> void:
	var across := (tip - at).cross(Vector3.UP).normalized() * width
	var middle := at.lerp(tip, 0.49) + Vector3.UP * (tip.y - at.y) * 0.16
	_vertex(at, Vector3.UP, Color("#255228"))
	_vertex(middle - across, Vector3.UP, tint)
	_vertex(middle + across, Vector3.UP, tint)
	_vertex(middle + across, Vector3.UP, tint)
	_vertex(middle - across, Vector3.UP, tint)
	_vertex(tip, Vector3.UP, tint.lightened(0.27))

func _tuft(sunny: bool) -> void:
	var tint := Color("#aed33b") if sunny else Color("#52953c")
	for i in 6:
		var d := _radial(i * PI / 3)
		var at := d * _rand(0.01, 0.049)
		var tip := at + d * _rand(0.026, 0.11) + Vector3.UP * _rand(0.08, 0.225)
		_leaf(at, tip, _rand(0.008, 0.022), tint.darkened(_rand(0, 0.18)))

func _flower(color: Color, kind: int) -> void:
	var poppy := kind == 3
	var center := Vector3(0.03, 0.306 if poppy else 0.25, 0)
	var stem := Vector3.RIGHT * 0.005
	var leaf_color := Color("#73a333")
	_quad(-stem, stem, center + stem, center - stem, leaf_color, Vector3.BACK)
	_leaf(center * 0.21, Vector3(0.1, 0.163, -0.04), 0.023, leaf_color)
	_leaf(center * 0.24, Vector3(-0.08, 0.148, 0.05), 0.019, leaf_color)
	var up := Vector3(0, 0.68, -0.73).normalized()
	var normal := Vector3.RIGHT.cross(up)
	var petals := 5 if poppy else 8
	var radius := 0.083 if poppy else 0.061
	for i in petals:
		var angle := TAU * i / petals
		var axis := Vector3.RIGHT * cos(angle) + up * sin(angle)
		var side := normal.cross(axis) * (0.049 if poppy else 0.014)
		var tip := center + axis * radius + normal * (0.035 if poppy else 0.007)
		var middle := center.lerp(tip, 0.64)
		_quad(center, middle + side, tip + side * 0.43, tip - side * 0.43, color, normal)
		_face(center, middle - side, tip - side * 0.43, color.darkened(0.07), normal)
		var hub := center + normal * 0.012
		_face(hub + normal * 0.009, hub + axis * 0.018, hub + axis.rotated(normal, TAU / petals) * 0.018,
			Color("#ffb20d") if not poppy else Color("#9d4408"), normal)
