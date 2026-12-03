extends SceneTree

const Board = preload("res://scripts/board.gd")
const OUTPUT := "res://assets/characters/blue-fin-explorer.glb"
var hair_index := 0

func _initialize() -> void:
	call_deferred("export_model")

func export_model() -> void:
	var board := Board.new()
	root.add_child(board)
	board.robot = Node3D.new()
	board.add_child(board.robot)
	board.build_doll_geometry()
	board.doll.name = "BlueFinExplorer"
	make_portable(board.doll)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var result := document.append_from_scene(board.doll, state)
	if result == OK:
		result = document.write_to_filesystem(state, OUTPUT)
	if result != OK:
		push_error("GLB export failed: " + error_string(result))
	else:
		print("Exported " + OUTPUT)
	quit(int(result != OK))

func make_portable(node: Node) -> void:
	if node is MeshInstance3D and node.material_override is ShaderMaterial:
		var shader_material := node.material_override as ShaderMaterial
		var pbr := StandardMaterial3D.new()
		pbr.roughness = 0.76
		if shader_material.shader == Board.FACE_SHADER:
			node.name = "FaceSurface"
			pbr.albedo_texture = Board.FACE_ART
			node.mesh = face_mesh(node.mesh)
		elif shader_material.shader == Board.SKIRT_SHADER:
			node.name = "GoldTrimSkirt"
			pbr.albedo_texture = skirt_texture()
		elif shader_material.shader == Board.HAIR_SHADER:
			hair_index += 1
			node.name = "HairSurface%d" % hair_index
			pbr.albedo_color = shader_material.get_shader_parameter("pigment")
			pbr.roughness = 0.4
		node.material_override = pbr
	for child in node.get_children():
		make_portable(child)

func face_mesh(source: Mesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	for point in points:
		var coordinates := Vector2(0.5 + point.z / 0.89, 0.46 - point.y / 0.88)
		uv.append(coordinates.clamp(Vector2.ZERO, Vector2.ONE) if point.x >= 0.0 else Vector2(0.5, 0.02))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func skirt_texture() -> ImageTexture:
	var image := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	var emblem := Board.WHALE_EMBLEM.get_image()
	var cloth := Board.COAT_FABRIC.get_image()
	for y in image.get_height():
		var rise := float(y) / (image.get_height() - 1)
		var apron_width := lerpf(0.075, 0.051, rise)
		for x in image.get_width():
			var u := float(x) / (image.get_width() - 1)
			var distance := minf(u, 1.0 - u)
			var cloth_uv := Vector2(fposmod(u * 2.8, 1.0), fposmod(rise * 1.4, 1.0))
			var cloth_sample := cloth.get_pixelv(Vector2i(cloth_uv * Vector2(cloth.get_size())))
			var color := Color("#2e386b").lerp(cloth_sample, 0.48)
			if distance < apron_width and rise > 0.05:
				color = Color("#fae8d4")
			elif (rise > 0.032 and rise < 0.08) or (absf(distance - apron_width) < 0.006 and rise > 0.07):
				color = Color("#dba157")
			var emblem_uv := Vector2((fposmod(u + 0.5, 1.0) - 0.5) / 0.096 + 0.5, (0.52 - rise) / 0.31)
			if Rect2(0, 0, 1, 1).has_point(emblem_uv):
				var sample := emblem.get_pixelv(Vector2i(emblem_uv * Vector2(emblem.get_size())))
				color = color.lerp(sample, sample.a)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
