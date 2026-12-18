extends RefCounted

const Trail := preload("res://scripts/trail_islands.gd")
static var _meshes: Dictionary[String, ArrayMesh] = {}

static func make(kind: String) -> MeshInstance3D:
	if not _meshes.has(kind):
		_meshes[kind] = Builder.new().compose(kind)
	var prop := MeshInstance3D.new()
	prop.mesh = _meshes[kind]
	prop.name = kind.capitalize().replace(" ", "")
	return prop

class Builder extends Trail.Builder:
	func compose(kind: String) -> ArrayMesh:
		match kind:
			"goal":
				_post(Vector3.ZERO, 0.036, 0.42, Color("#cf7620"), 0.39, 24)
				_arc(Vector3.UP * 0.042, Vector3.RIGHT * 0.344, Vector3.BACK * 0.344, 0.036, LIGHT)
				_post(Vector3.UP * 0.036, 0.015, 0.31, GOLD, 0.31, 24)
				for i in 8:
					_bud(Vector3(0.41, 0.056, 0).rotated(Vector3.UP, i * PI / 4), 0.038, GOLD)
			"beacon":
				var p := Vector3.ZERO
				_star(p, 0.24, Color("#ffb217"))
				_arc(p, Vector3.RIGHT * 0.29, Vector3.UP * 0.29, 0.016, GOLD)
				_bud(Vector3.UP * 0.30, 0.038, LIGHT)
				_tube(Vector3.DOWN * 0.41, Vector3.DOWN * 0.30, 0, 0.055, CREAM)
			"crystal":
				_tube(Vector3.DOWN * 0.235, Vector3.UP * 0.045, 0, 0.18, Color("#8227cd"), 6)
				_tube(Vector3.UP * 0.045, Vector3.UP * 0.155, 0.18, 0.097, Color("#da7aff"), 6)
				_tube(Vector3.UP * 0.155, Vector3.UP * 0.19, 0.097, 0.0, Color("#fbd0ff"), 6)
				_bud(Vector3(0.13, 0.12, 0.055), 0.038, LIGHT)
			"checkpoint":
				_post(Vector3.ZERO, 0.03, 0.2, Color("#1340cc"), 0.18)
				_arc(Vector3.UP * 0.032, Vector3.RIGHT * 0.125, Vector3.BACK * 0.125, 0.026, ICE)
			"car":
				_oval(Vector3.UP * 0.17, Vector3(0.48, 0.14, 0.30), Color("#1365ae"), 0.0, 12)
				_oval(Vector3.UP * 0.22, Vector3(0.4, 0.09, 0.268), LIGHT, 0.0, 12)
				for side in [-1,1]:
					for wheel in [-1,1]:
						var center := Vector3(0.24 * wheel, 0.14, 0.236 * side)
						_tube(center, center + Vector3.BACK * 0.105 * side, 0.14, 0.14, NIGHT, 12)
						_tube(center, center + Vector3.BACK * 0.116 * side, 0.076, 0.076, GOLD)
					_bud(Vector3(0.39,0.21,side*0.115),0.058,GOLD)
			"gate":
				for side in [-1,1]:
					var p := Vector3(0.41 * side, 0.0, -0.38)
					_post(p, 0.66, 0.048, WOOD)
					_post(p, 0.15, 0.085, GOLD)
					_bud(p + Vector3.UP * 0.66, 0.105, SEA)
			"penguin", "hungry", "colony":
				_penguin(Vector3.ZERO, 0.69)
				if kind == "hungry":
					_oval(Vector3.UP * 0.36, Vector3(0.213, 0.062, 0.208), CORAL)
					_star(Vector3.UP * 0.845, 0.117, GOLD)
				elif kind == "colony":
					_arc(Vector3.UP * 0.033, Vector3.RIGHT * 0.67, Vector3.BACK * 0.67, 0.04, Color("#9160d8"))
		return _bake()
