extends Node3D

## 体心在局部原点，正脸朝 +Z。飞行轨迹和朝向交给外层航线。
const IVORY := Color("#fff8df")
const GOLD := Color("#ffaf14")
const HONEY := Color("#ffe05a")
const LEAF := Color("#58c52c")
const STEM := Color("#84c524")
const EYE := Color("#4e2416")
const FEATHER_COUNT := 5

static var _parts: Dictionary[String, ArrayMesh] = {}
var _tool: SurfaceTool
var _body: MeshInstance3D
var _eyes: MeshInstance3D
var _leaves: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _time := 0.0

func _ready() -> void:
	_body = _part(self, "Seed", Vector3.ZERO, _make_body)
	_eyes = _part(_body, "Smile", Vector3(0, 0.039, 0), _make_eyes)
	_leaves = _part(_body, "Sprout", Vector3.UP * 0.107, _make_leaves)
	for side in [-1, 1]:
		var anchor := Vector3(0.097 * side, 0.005, 0.017)
		var wing := _part(_body, "FeathersLeft" if side < 0 else "FeathersRight",
				anchor, _make_wing.bind(side))
		_wings.append(wing)
	_pose()

func _process(delta: float) -> void:
	_time += delta
	_pose()

func _pose() -> void:
	var beat := _time * TAU * 3.4
	var sway := _time * 2.7
	_body.rotation.z = sin(sway) * 0.054
	_body.rotation.x = -0.072 + 0.033 * sin(beat - 0.8)
	_leaves.rotation.z = sin(sway - 0.73) * 0.095
	_leaves.rotation.x = 0.056 * cos(beat - 0.57)
	# 弯眼偶尔眯起，整个翅膀围绕各自的肩点扑动。
	var blink := absf(fposmod(_time, 3.7) - 2.8)
	_eyes.scale.y = 0.24 + 0.76 * smoothstep(0.0, 0.115, blink)
	for i in 2:
		var side := i * 2 - 1
		_wings[i].rotation.z = side * (0.14 + 0.56 * sin(beat))
		_wings[i].rotation.y = side * (0.18 + 0.17 * sin(beat - 0.73))

func _part(parent: Node3D, id: String, pivot: Vector3, create: Callable) -> MeshInstance3D:
	if not _parts.has(id):
		_tool = SurfaceTool.new()
		_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		create.call()
		_tool.generate_normals()
		_tool.index()
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.83
		paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		_tool.set_material(paint)
		_parts[id] = _tool.commit()
		_tool = null
	var part := MeshInstance3D.new()
	part.name = id
	part.position = pivot
	part.mesh = _parts[id]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _vertex(point: Vector3, tint: Color) -> void:
	_tool.set_color(tint)
	_tool.add_vertex(point)

func _strip(prev: PackedVector3Array, current: PackedVector3Array, start: Color, end: Color) -> void:
	if prev.is_empty():
		return
	for i in prev.size():
		var j := (i + 1) % prev.size()
		if prev[i] != prev[j]:
			_vertex(prev[i], start)
			_vertex(current[j], end)
			_vertex(prev[j], start)
		if current[i] != current[j]:
			_vertex(prev[i], start)
			_vertex(current[i], end)
			_vertex(current[j], end)

func _oval(p: Vector3, radii: Vector3, color: Color, orientation := Basis.IDENTITY, n := 10) -> void:
	var last := PackedVector3Array()
	var previous_color := color
	var rows := n >> 1
	for i in rows + 1:
		var a := PI * (float(i) / rows - 0.5)
		var r := 0.0 if i == 0 or i == rows else cos(a)
		var ring := PackedVector3Array()
		for j in n:
			var t := TAU * j / n
			var point := Vector3(r * cos(t), sin(a), -r * sin(t))
			ring.append(p + orientation * (point * radii))
		var tint := color.lerp(Color("#ffc676"), maxf(0, -sin(a)) * 0.44) if color == IVORY else color
		_strip(last, ring, previous_color, tint)
		previous_color = tint
		last = ring

# 在弯曲中轴上生成扁椭圆截面。芽叶与羽毛有厚度，侧看也保留完整的体积。
func _blade(a: Vector3, b: Vector3, c: Vector3, width: float, depth: float,
		base: Color, tip: Color, divisions := 9) -> void:
	var prev := PackedVector3Array()
	var previous_color := base
	for i in divisions + 1:
		var t := float(i) / divisions
		var start := a.lerp(b, t)
		var end := b.lerp(c, t)
		var center := start.lerp(end, t)
		var along := (end - start).normalized()
		var across := Vector3.BACK.cross(along).normalized()
		var out := along.cross(across)
		var size := 0.0 if i == 0 or i == divisions else pow(sin(PI * t), 0.68)
		var ring := PackedVector3Array()
		for j in 8:
			var angle := TAU * j / 8
			ring.append(center + size * (across * cos(angle) * width + out * sin(angle) * depth))
		var tint := base.lerp(tip, smoothstep(0.22, 0.99, t))
		_strip(prev, ring, previous_color, tint)
		previous_color = tint
		prev = ring

func _make_body() -> void:
	_oval(Vector3.ZERO, Vector3(0.118, 0.114, 0.109), IVORY, Basis.IDENTITY, 32)
	_blade(Vector3(-0.003, 0.094, 0), Vector3(-0.029, 0.111, 0),
			Vector3(-0.068, 0.126, 0), 0.015, 0.017, IVORY, IVORY)
	for side in [-1, 1]:
		var p := Vector3(0.068 * side, 0.007, 0.089)
		_oval(p, Vector3(0.021, 0.014, 0.004), Color("#ffa478"), Basis(Vector3.UP, side * 0.64))
		for toe in 3:
			var root := Vector3(0.04 * side, -0.103, -0.012)
			var end := root + Vector3((toe - 1) * 0.011, -0.017, 0.027 - absf(toe - 1) * 0.006)
			_blade(root, root + Vector3.DOWN * 0.016, end, 0.007, 0.007, Color("#da6319"), GOLD, 5)
	# 喙、口腔和舌头在正面有独立的层次。
	_oval(Vector3(0, 0.011, 0.108), Vector3(0.021, 0.022, 0.009), Color("#80210f"), Basis.IDENTITY, 14)
	_oval(Vector3(0, 0.001, 0.114), Vector3(0.014, 0.010, 0.006), Color("#ff7541"))
	_oval(Vector3(0, 0.026, 0.115), Vector3(0.025, 0.009, 0.016), Color("#ff8e10"))
	_oval(Vector3(0, 0.029, 0.116), Vector3(0.017, 0.008, 0.017), GOLD)

func _make_eyes() -> void:
	for side in [-1, 1]:
		_blade(Vector3(0.028 * side, -0.005, 0.104), Vector3(0.046 * side, 0.023, 0.097),
				Vector3(0.070 * side, -0.006, 0.088), 0.0065, 0.0061, EYE, EYE)

func _make_leaves() -> void:
	_oval(Vector3(0, 0.017, 0), Vector3(0.006, 0.031, 0.006), STEM)
	for side in [-1, 1]:
		var base := Vector3(0, 0.021, 0)
		var arch := Vector3(side * 0.063, 0.130 + side * 0.017, 0)
		var tip := Vector3(side * 0.155, 0.081 + side * 0.023, -0.018)
		_blade(base, arch, tip, 0.035, 0.023, Color("#1b9f38"), Color("#d4f338"), 13)
		_blade(base, arch + Vector3(0, 0, 0.051), tip, 0.0034, 0.0031, STEM, Color("#f8ff8b"), 13)

func _make_wing(side: int) -> void:
	for i in FEATHER_COUNT:
		var root := Vector3(0, -0.006, 0)
		var middle := Vector3((0.119 - i * 0.012) * side, -0.022 - i * 0.018, 0.018 - i * 0.003)
		var end := Vector3((0.176 - i * 0.022) * side, 0.076 - i * 0.039, -0.010 - i * 0.009)
		_blade(root, middle, end, 0.025 - i * 0.0018, 0.015, GOLD, Color("#fff384"))
	for i in 3:
		var root := Vector3(-0.016 * side, -0.003, 0.018)
		var middle := Vector3(0.050 * side, i * -0.032, 0.045)
		var end := Vector3((0.093 - i * 0.014) * side, 0.038 - i * 0.046, 0.020)
		_blade(root, middle, end, 0.015, 0.012, Color("#f48611"), HONEY)
