extends RefCounted

static func tapered_curve(points: Array[Vector3], width: float, depth: float) -> ArrayMesh:
	var curve := Curve3D.new()
	curve.bake_interval = 0.018
	for index in points.size():
		var before := points[maxi(index - 1, 0)]
		var after := points[mini(index + 1, points.size() - 1)]
		var handle := (after - before) * 0.20
		curve.add_point(points[index], -handle, handle)
	var length := curve.get_baked_length()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SECTIONS := 30
	const SIDES := 16
	for row in range(SECTIONS + 1):
		var fraction := float(row) / SECTIONS
		var distance := length * fraction
		var center := curve.sample_baked(distance)
		var beginning := curve.sample_baked(maxf(0.0, distance - 0.008))
		var ending := curve.sample_baked(minf(length, distance + 0.008))
		var tangent := (ending - beginning).normalized()
		var axis := tangent.cross(Vector3.BACK).normalized()
		if axis.length_squared() < 0.01:
			axis = tangent.cross(Vector3.UP).normalized()
		var other_axis := tangent.cross(axis).normalized()
		var taper := maxf(0.045, pow(sin(fraction * PI), 0.48) * (1.12 - fraction * 0.32))
		for side in range(SIDES + 1):
			var along := float(side) / SIDES
			var angle := along * TAU
			surface.set_uv(Vector2(along, fraction))
			surface.add_vertex(center + taper * (
				axis * cos(angle) * width + other_axis * sin(angle) * depth))
	for row in SECTIONS:
		for side in SIDES:
			var current := row * (SIDES + 1) + side
			var above := current + SIDES + 1
			for index in [current, above, above + 1, current, above + 1, current + 1]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()

static func skirt(bottom: float, top: float, bottom_radius: float, top_radius: float,
		wave: float, start := 0.0, sweep := TAU) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 64
	const SECTIONS := 7
	for row in range(SECTIONS + 1):
		var fraction := float(row) / SECTIONS
		var base_radius := lerpf(bottom_radius, top_radius, pow(fraction, 0.82))
		for side in range(SIDES + 1):
			var theta := start + sweep * float(side) / SIDES
			var pleat := cos(theta * 13.0) * wave * (1.0 - fraction)
			var radius := base_radius + pleat
			surface.set_uv(Vector2(float(side) / SIDES, fraction))
			surface.add_vertex(Vector3(cos(theta) * radius, lerpf(bottom, top, fraction), sin(theta) * radius))
	for row in SECTIONS:
		for side in SIDES:
			var current := row * (SIDES + 1) + side
			var above := current + SIDES + 1
			for index in [current, current + 1, above + 1, current, above + 1, above]:
				surface.add_index(index)
	surface.generate_normals()
	return surface.commit()
