extends RefCounted

## 选关栈道。按章节复用六种微景，长小节滚动时只实例化可见部分。
## 岛顶的原点是关卡圆台中心，桥沿两座岛原点之间的方向延伸。
const VARIANTS := 6
static var _stations: Dictionary[int, ArrayMesh] = {}
static var _bridges: Dictionary[Vector3, ArrayMesh] = {}

static func build(chapter: int, number: int) -> Node3D:
	var variant := (number - 1) % VARIANTS
	var key := chapter * VARIANTS + variant
	if not _stations.has(key):
		_stations[key] = Builder.new().station(chapter, variant)
	var island := MeshInstance3D.new()
	island.name = "TrailIsland%02d" % number
	island.mesh = _stations[key]
	return island

static func bridge(delta: Vector3) -> Node3D:
	var span := delta.snapped(Vector3.ONE * 0.01)
	if not _bridges.has(span):
		if _bridges.size() >= 32:
			_bridges.erase(_bridges.keys().front())
		_bridges[span] = Builder.new().walkway(span)
	var crossing := MeshInstance3D.new()
	crossing.name = "RopeBridge"
	crossing.mesh = _bridges[span]
	return crossing

# 与大地图共用树木、企鹅、塔楼、晶体等造型和顶点明暗。
class Builder extends "res://scripts/sky_islands.gd":
	const TERRAIN := [
		[SNOW, Color("#3887bc")], [Color("#b2edff"), Color("#504ea9")],
		[GRASS, GREEN_ROCK], [Color("#aa5741"), BASALT],
		[Color("#b6d84c"), Color("#966c51")], [SEA, Color("#217fb5")],
		[Color("#95db6f"), GREEN_ROCK], [Color("#edb35a"), Color("#934e3b")],
		[Color("#5ab981"), Color("#435c7c")], [Color("#b287dd"), Color("#5b498b")],
		[Color("#5495cc"), Color("#4b3993")], [SEA, Color("#356684")],
		[SNOW, Color("#4767a5")], [Color("#cbe34c"), Color("#408576")]
	]

	func _bake() -> ArrayMesh:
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
		paint.roughness = 0.94
		paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, paint)
		return mesh

	func station(chapter: int, variant: int) -> ArrayMesh:
		_rng.seed = 6371 * chapter + 271 * variant + 19
		_cliff(chapter, TERRAIN[chapter][0], TERRAIN[chapter][1])
		var side := 1.0 if variant % 2 == 0 else -1.0
		# 靠后布景，留出桥口和站台之间的过道。
		var a := Vector3(side * 0.51, 0.0, -1.055)
		var b := Vector3(side * -0.52, 0.0, -1.03)
		var h := _rng.randf_range(0.73, 0.97)
		match chapter:
			0:
				if variant in [0, 2, 5]:
					_penguin(a, 0.71 if variant == 0 else 0.64)
					if variant != 0:
						_oval(a + Vector3.UP * 0.355, Vector3(0.212, 0.06, 0.203), CORAL)
						_tube(a + Vector3(0.088, 0.36, 0.158), a + Vector3(0.125, 0.2, 0.195), 0.045, 0.045, CORAL)
				elif variant == 3:
					_dome(a, 0.83, 0.26)
				else:
					_ice_cluster(a, h, Color("#42cbff"))
				_pine(b, h, true)
				_pine(b + Vector3(side * 0.28, 0.0, -0.08), 0.48, true)
				_crystal(Vector3(side * 0.41, -0.015, 0.92), 0.088, 0.24, ICE, side * 0.08)
			1:
				_ice_cluster(a, h, Color("#a763f4"))
				_ice_cluster(b, 0.58, Color("#6a8aff"))
				var arch := b + Vector3.UP * 0.47
				_arc(arch, Vector3.RIGHT * 0.32, Vector3.UP * 0.36, 0.024, GOLD)
				_star(arch + Vector3.UP * 0.36, 0.087)
			2:
				_tree(a, h, Color("#1e9e52"))
				_tree(b, 0.62, LEAF)
				_lanterns(a, h)
				for i in 10:
					_bud(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.15, 0.67), -0.61), 0.023, LIGHT)
			3:
				_post(a, h * 0.56, 0.38, BASALT, 0.15, 7)
				_post(a + Vector3.UP * h * 0.56, 0.038, 0.16, Color("#ff5314"), 0.12)
				_ice_cluster(b, 0.61, Color("#ff7c21"))
				for i in 8:
					_bud(a + Vector3(_rng.randf_range(-0.14, 0.14), h * 0.63 + i * 0.042, 0.0), 0.032, GOLD)
			4:
				_mill(a, h)
				_tree(b, 0.62)
			5:
				_palm(a, h)
				_boat(b)
				_crystal(Vector3(0.3, 0, 0.99), 0.098, 0.23, CORAL, 0.09)
			6:
				_tree(a, h, Color("#fa7394"))
				_dome(b, 0.7, 0.27)
				_spire(b + Vector3(side * 0.32, 0, -0.12), 0.89, 0.106)
			7:
				_gear(a + Vector3.UP * 0.32, 0.32, WOOD)
				_spire(b, h, 0.19)
				_ice_cluster(b + Vector3(side * 0.2, 0, 0), 0.48, SEA)
			8:
				_spire(a, h, 0.21, NIGHT)
				_spire(b, 0.61, 0.19, NIGHT)
				var top := a + Vector3.UP * h
				_tri(top, top + Vector3(0.29 * side, -0.06, 0), top + Vector3.DOWN * 0.14, CORAL)
				_star(a + Vector3(0, h * 0.36, 0.21), 0.118)
			9:
				_clockface(a, h)
				_gear(b + Vector3.UP * 0.24, 0.24, NIGHT)
				_tree(b + Vector3(side * 0.23, 0, -0.21), h * 0.84, Color("#db64c9"))
			10:
				var star := a + Vector3.UP * 0.53
				_star(star, 0.31)
				_arc(star, Vector3(0.4, 0.16, 0), Vector3.BACK * 0.28, 0.022, SEA)
				_bud(star + Vector3(0.4, 0.16, 0), 0.055, CORAL)
				_spire(b, h, 0.18, Color("#806ade"))
			11:
				_lighthouse(a, h)
				_boat(b)
			12:
				_dome(a, 0.56, 0.27, NIGHT)
				var aim := Vector3(side * 0.57, 0.74, 0.34).normalized()
				var pivot := a + Vector3.UP * 0.44
				for i in 3:
					_tube(pivot + aim * (i * 0.16), pivot + aim * ((i + 1) * 0.16), 0.09 + 0.02 * i, 0.11 + 0.02 * i, GOLD if i % 2 == 0 else WOOD)
				_bud(pivot + aim * 0.48, 0.117, SEA)
				_pine(b, 0.72, true)
				_star(b + Vector3.UP * 0.85, 0.113)
			13:
				_tree(a, 1.02, Color("#f6c725"))
				_lanterns(a, 1.02)
				_tree(b, 0.6, LEAF)
				_spire(b + Vector3(side * 0.29, 0, -0.13), 0.79, 0.14)
		return _bake()

	func _cliff(chapter: int, cap: Color, rock: Color) -> void:
		var ice := chapter in [0, 1, 12]
		var meadow := chapter in [2, 4, 6, 8, 9, 13]
		var n := 20
		var rim := _ellipse(1.246, 0.0, n)
		for i in n:
			rim[i] *= _rng.randf_range(0.95, 1.05)
		var surface := cap
		if ice:
			surface = cap.lerp(Color("#61b5f3"), 0.61)
		elif cap == SEA:
			surface = Color("#26b5ce")
		for i in n:
			_tri(Vector3.ZERO, rim[i - 1], rim[i], surface.darkened(_rng.randf_range(0, 0.054)))
		var upper := rim
		var strata := [cap, cap.lerp(rock, 0.43), rock.lightened(0.22), rock, rock.lerp(NIGHT, 0.32), rock.lerp(NIGHT, 0.58)]
		var profile := [Vector2(1.02,-0.09), Vector2(0.97,-0.23), Vector2(0.89,-0.42),
			Vector2(0.67,-0.76), Vector2(0.36,-1.07), Vector2(0,-1.33)]
		var slant := _rng.randf_range(-0.036, 0.036)
		for j in profile.size():
			var lower := PackedVector3Array()
			for i in n:
				var p: Vector3 = rim[i].rotated(Vector3.UP, j * 0.097) * profile[j].x
				p *= _rng.randf_range(0.9, 1.1) if j > 1 else 1.0
				p.x += slant * j
				p.y = profile[j].y + (_rng.randf_range(-0.083, 0.073) if j in [2, 3, 4] else 0.0)
				lower.append(p)
			_join(lower, upper, strata[j], 0.15 if j > 0 else 0.03)
			upper = lower
		for i in n:
			var p := rim[i]
			var h := _rng.randf_range(0.23, 0.72)
			var r := _rng.randf_range(0.075, 0.148)
			var vein := rock.lerp(ICE if ice else NIGHT, _rng.randf_range(0.08, 0.52))
			var crest := p * 0.96 - Vector3.UP * 0.13
			_tube(crest + Vector3.UP * 0.145, crest, r * 0.82, r, cap, 6)
			_tube(crest, crest * 0.88 - Vector3.UP * h, r, 0.014, vein, 6)
			if ice:
				_oval(p * 0.94, Vector3(1.28, 0.64, 1.23) * r, SNOW, 0.0, 6)
				_tube(p * 1.03, p * 1.04 - Vector3.UP * h * 0.67, 0.053, 0.0, Color("#bef3ff"))
			elif meadow:
				_oval(p * 0.96, Vector3(1, 0.83, 1) * r, LEAF.lightened(0.15), 0.0, 5)
				for j in 3:
					_bud(p * 0.95 + Vector3((j - 1) * 0.071, r * 0.84, sin(j) * 0.072), 0.043, [LIGHT, GOLD, CORAL][(i + j) % 3])
				if i % 3 == 0:
					_vine(p, h)
			elif chapter in [5, 11]:
				_bud(p * 0.94, r * 0.77, LIGHT)
		for i in 5:
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := Vector3(side * (1.25 - 0.081 * i), -0.56 - 0.132 * i, _rng.randf_range(-0.3, 0.61))
			var r := _rng.randf_range(0.036, 0.096)
			_post(p, -r * 1.76, r, rock, 0.01, 5)
			_post(p, r * 0.86, r, cap, 0.046, 5)
		var stream := _rng.randf_range(0.36, 0.6) * (-1 if _rng.randi() % 2 else 1)
		if chapter == 3:
			_fall(stream, 0.9, Color("#ff540f"), 0.11)
			_fall(-stream, 0.62, Color("#ff961a"), 0.085)
		elif chapter not in [4, 7, 9]:
			_fall(stream, _rng.randf_range(0.68, 1.1), SEA, 0.11)

	func _vine(p: Vector3, h: float) -> void:
		var end := p * 1.07 + Vector3.DOWN * h
		_tube(p, end, 0.024, 0.01, JADE, 4)
		for i in 4:
			var side := -1 if i % 2 == 0 else 1
			var q := p.lerp(end, (i + 1) * 0.21)
			_oval(q + Vector3(side * 0.038, 0, 0), Vector3(0.048, 0.088, 0.038), LEAF, side * 0.72, 5)
		_bud(end, 0.039, GOLD)

	func _ice_cluster(p: Vector3, h: float, tint: Color) -> void:
		for j in range(-1, 2):
			var off := Vector3(j * 0.16, 0, absf(j) * 0.065)
			_crystal(p + off, h * (0.212 - absf(j) * 0.072), h * (1 - absf(j) * 0.4), tint.lightened((j + 1) * 0.11), j * 0.164)

	func _lanterns(p: Vector3, h: float) -> void:
		for i in range(-1, 2):
			var anchor := p + Vector3(i * 0.206, h * 0.61, 0.155)
			var q := anchor + Vector3.DOWN * (0.32 + i * 0.055)
			_tube(anchor, q, 0.014, 0.014, WOOD, 4)
			_bud(q, 0.069, Color("#fff990"))

	func _mill(p: Vector3, h: float) -> void:
		_post(p, h * 0.66, 0.22, CREAM, 0.15)
		_post(p + Vector3.UP * h * 0.66, h * 0.32, 0.228, JADE, 0)
		var hub := p + Vector3(0, h * 0.62, 0.217)
		for i in 4:
			var dir := Vector3.UP.rotated(Vector3.BACK, PI * i / 2 - 0.54)
			var side := dir.rotated(Vector3.BACK, PI / 2)
			_tube(hub, hub + dir * 0.405, 0.019, 0.016, WOOD, 4)
			_quad(hub + dir * 0.085, hub + dir * 0.405, hub + dir * 0.405 + side * 0.102, hub + dir * 0.109 + side * 0.05, LIGHT)
		_bud(hub, 0.061, GOLD)

	func _palm(p: Vector3, h: float) -> void:
		var o := p + Vector3.UP * h * 0.81
		_tube(p, o, 0.072, 0.039, WOOD, 6)
		for i in 7:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7)
			var middle := o + axis * 0.223 + Vector3.UP * _rng.randf_range(0.06, 0.16)
			var tip := o + axis * 0.43 - Vector3.UP * 0.124
			_tube(o, middle, 0.04, 0.117, LEAF, 5)
			_tube(middle, tip, 0.117, 0.01, Color("#259e4c"), 5)

	func _boat(p: Vector3) -> void:
		_oval(p + Vector3.UP * 0.044, Vector3(0.33, 0.119, 0.132), WOOD)
		_post(p, 0.7, 0.02, WOOD)
		_tri(p + Vector3(0, 0.18, 0), p + Vector3(0.29, 0.18, 0), p + Vector3(0, 0.69, 0), LIGHT)
		_tri(p + Vector3(0, 0.18, 0), p + Vector3(-0.25, 0.18, 0), p + Vector3(0, 0.54, 0), CORAL)

	func _lighthouse(p: Vector3, h: float) -> void:
		for i in 5:
			_post(p + Vector3.UP * h * i * 0.13, h * 0.131, 0.221 - i * 0.018, CORAL if i % 2 == 0 else LIGHT, 0.203 - i * 0.018)
		_post(p + Vector3.UP * h * 0.65, 0.045, 0.18, JADE)
		_post(p + Vector3.UP * h * 0.68, h * 0.17, 0.113, GOLD)
		_post(p + Vector3.UP * h * 0.85, h * 0.175, 0.175, JADE, 0.012)

	func _clockface(p: Vector3, h: float) -> void:
		var center := p + Vector3.UP * h * 0.39
		_tube(center - Vector3.BACK * 0.15, center, 0.326, 0.326, NIGHT, 16)
		_arc(center, Vector3.UP * 0.33, Vector3.RIGHT * 0.33, 0.04, GOLD)
		_line([center + Vector3(-0.162, 0.091, 0.02), center + Vector3.BACK * 0.018, center + Vector3(0.126, 0.201, 0.02)], 0.027, CREAM)
		_bud(center + Vector3.BACK * 0.04, 0.042, GOLD)

	func walkway(delta: Vector3) -> ArrayMesh:
		var axis := delta.normalized()
		var side := axis.cross(Vector3.UP).normalized()
		var a := axis * 1.05
		var b := delta - a
		var count := maxi(4, roundi(a.distance_to(b) / 0.136))
		for i in count:
			var center := _bridge_point(a, b, (i + 0.5) / count)
			var width := side * (0.32 + 0.014 * sin(i * 3.78))
			var depth := (b - a) * (0.463 / count)
			var tint := [Color("#b96d3a"), Color("#e79849"), Color("#cd7d41")][i % 3] as Color
			var corners := [center - depth - width, center - depth + width, center + depth + width, center + depth - width]
			_quad(corners[0], corners[1], corners[2], corners[3], tint)
			for j in 4:
				_quad(corners[j-1], corners[j-1] + Vector3.DOWN * 0.06, corners[j] + Vector3.DOWN * 0.06, corners[j], tint.darkened(0.29))
			for s in [-1, 1]:
				_bud(center + side * s * 0.223, 0.019, WOOD)
		for s in [-1, 1]:
			var low := PackedVector3Array()
			var high := PackedVector3Array()
			var rail: Vector3 = side * s * 0.29
			for i in 13:
				var t := i / 12.0
				low.append(_bridge_point(a, b, t) + rail + Vector3.DOWN * 0.061)
				# 两头的木板嵌进岛面，扶手在岛沿外起落，以免挡住背侧微景。
				var pos := _bridge_point(a, b, lerpf(0.12, 0.88, t)) + rail
				high.append(pos + Vector3.UP * (0.278 - 0.052 * absf(sin(i * PI / 6))))
				if i % 6 == 0:
					_post(pos - Vector3.UP * 0.085, 0.417, 0.039, WOOD, 0.039, 6)
					_post(pos + Vector3.UP * 0.23, 0.075, 0.046, CREAM, -1, 5)
					_bud(pos + Vector3.UP * 0.339, 0.048, GOLD)
			_line(low, 0.029, WOOD)
			_line(high, 0.021, Color("#ffcf79"))
		return _bake()

	func _bridge_point(a: Vector3, b: Vector3, t: float) -> Vector3:
		return a.lerp(b, t) + Vector3.UP * (0.075 - 0.147 * sin(t * PI))
