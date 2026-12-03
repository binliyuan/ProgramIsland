extends Node3D

const DOLL_SCENE = preload("res://assets/characters/blue-fin-tripo-rigged.glb")
const FACE_ART = preload("res://assets/characters/blue-fin-reference-face.webp")
const COAT_FABRIC = preload("res://assets/characters/blue-fin-twill.webp")
const WHALE_EMBLEM = preload("res://assets/characters/blue-fin-whale-emblem.png")
const FACE_SHADER = preload("res://scripts/doll_face.gdshader")
const HAIR_SHADER = preload("res://scripts/doll_hair.gdshader")
const SKIRT_SHADER = preload("res://scripts/doll_skirt.gdshader")
const DollMeshes = preload("res://scripts/doll_meshes.gd")
const SNOW = preload("res://assets/maps/snow.webp")
const ICE = preload("res://assets/maps/ice.webp")
const GOAL = preload("res://assets/maps/goal.webp")
const MOSS = preload("res://assets/maps/moss.webp")
const SANDSTONE = preload("res://assets/maps/sandstone.webp")
const ROCK = preload("res://assets/maps/rock.webp")
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
var robot: Node3D
var doll: Node3D
var skeleton: Skeleton3D
var joints: Dictionary[String, Node3D] = {}
var walk_side := 1.0

const MOVE_SECONDS := 0.25
const CELEBRATION_SECONDS := 0.72

var is_acting := false
var idle_time := 0.0
var step_tint := Color.WHITE
var camera_pivot: Node3D
var gems := {}
var tiles := {}
var robot_position := Vector2i.ZERO
var heading := 0

func solid(parent: Node3D, shape: Mesh, color: Color, where: Vector3, texture: Texture2D = null) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.roughness = 0.84
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.material_override = material
	parent.add_child(item)
	item.position = where
	return item

func box(parent: Node3D, size: Vector3, color: Color, where: Vector3, texture: Texture2D = null) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return solid(parent, shape, color, where, texture)

func rounded(parent: Node3D, dimensions: Vector3, color: Color, where: Vector3) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 24
	shape.rings = 12
	var item := solid(parent, shape, color, where)
	item.scale = dimensions
	return item

func ground_surface(where: Vector3, texture: Texture2D) -> void:
	var surface := PlaneMesh.new()
	surface.size = Vector2(0.98, 0.98)
	solid(self, surface, Color("#c7cbd3"), where + Vector3.UP * 0.003, texture)

func outcrop(where: Vector3, height: float, texture: Texture2D, tint: Color, angle: float) -> void:
	var stone := CylinderMesh.new()
	stone.radial_segments = 6
	stone.top_radius = 0.35
	stone.bottom_radius = 0.58
	stone.height = height
	solid(self, stone, tint, where + Vector3.UP * height * 0.5, texture).rotation.y = angle

func build(level: Dictionary, index := 0) -> void:
	var biome := [0, 0, 1, 2, 1, 1, 2][index % 7] as int
	var palettes := [Color("#bfdbea"), Color("#a4bfa5"), Color("#dfb693")]
	var ground_textures := [ICE, MOSS, SANDSTONE]
	step_tint = [Color("#a8edff"), Color("#beed9c"), Color("#ffcb82")][biome]
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_CLEAR_COLOR
	sky.environment.background_color = palettes[biome]
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color.WHITE
	sky.environment.ambient_light_energy = 0.44
	add_child(sky)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-53, -34, 0)
	light.light_energy = 0.62
	light.shadow_enabled = true
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-26, 135, 0)
	fill.light_color = Color("#8fd9ff")
	fill.light_energy = 0.22
	add_child(fill)
	var rect := Rect2i(Vector2i.ZERO, Vector2i.ONE)
	for y in range(level.map.size()):
		for x in range(level.map[y].length()):
			var symbol: String = level.map[y][x]
			if symbol == ".":
				continue
			var point := Vector2i(x, y)
			tiles[point] = true
			rect = rect.expand(point + Vector2i.ONE)
			var spot := at(point)
			box(self, Vector3(0.98, 0.86, 0.98), palettes[biome], spot + Vector3.DOWN * 0.43, ROCK)
			var surface: Texture2D = ground_textures[biome]
			if symbol == "G":
				surface = GOAL
			elif biome == 0 and (x + y) % 2 == 0:
				surface = SNOW
			ground_surface(spot, surface)
			if symbol == "G":
				var beacon := TorusMesh.new()
				beacon.inner_radius = 0.30
				beacon.outer_radius = 0.34
				var ring := solid(self, beacon, Color("#f9bd51"), spot + Vector3.UP * 0.025)
				var glow := ring.material_override as StandardMaterial3D
				glow.emission_enabled = true
				glow.emission = Color("#d58219")
			if symbol == "*":
				var crystal := box(self, Vector3(0.27, 0.34, 0.27), Color("#7359d1"), spot + Vector3.UP * 0.29)
				crystal.rotation_degrees = Vector3(28, 36, 28)
				gems[point] = crystal
	for x in range(rect.size.x):
		if x > 0 and x < rect.size.x - 1 and x % 2 == 0:
			continue
		var height := 0.55 + 0.28 * ((x * 7 + index) % 4)
		var edge := Vector3(float(x), -1.27, -1.28 - 0.24 * (x % 2))
		outcrop(edge, height, ROCK, palettes[biome], x * 0.7)
		var cap: Texture2D = SNOW if biome == 0 else ground_textures[biome]
		outcrop(edge + Vector3.UP * height, 0.15, cap, Color("#c7cbd3"), x * 0.7)
	robot = Node3D.new()
	add_child(robot)
	load_doll()
	var center := Vector3((rect.size.x - 1) * 0.5, 0, (rect.size.y - 1) * 0.5)
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera_pivot.position = center
	var camera := Camera3D.new()
	camera_pivot.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(5.4, float(rect.size.x + rect.size.y) * 0.9)
	camera.position = Vector3(6, 6.5, 8)
	camera.look_at(center)

func load_doll() -> void:
	doll = DOLL_SCENE.instantiate()
	robot.add_child(doll)
	skeleton = doll.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for bone in skeleton.get_bone_count():
		var joint := Node3D.new()
		var joint_name := skeleton.get_bone_name(bone)
		joint.name = joint_name
		doll.add_child(joint)
		joints[joint_name] = joint

func sync_skeleton() -> void:
	for bone in skeleton.get_bone_count():
		var joint := joints[skeleton.get_bone_name(bone)]
		skeleton.set_bone_pose_rotation(bone, joint.quaternion)
		skeleton.set_bone_pose_scale(bone, joint.scale)

func build_doll_geometry() -> void:
	doll = Node3D.new()
	robot.add_child(doll)
	var hair := Color("#293d8b")
	var hair_light := Color("#4f80d5")
	var navy := Color("#283564")
	var cuff := Color("#f2e5d8")
	var peach := Color("#ffc3a2")
	var gold := Color("#e2b066")

	var skirt_start := doll.get_child_count()
	var outer_skirt := solid(doll, DollMeshes.skirt(0.230, 0.479, 0.339, 0.154, 0.019), navy, Vector3.ZERO)
	var cloth := ShaderMaterial.new()
	cloth.shader = SKIRT_SHADER
	cloth.set_shader_parameter("whale_emblem", WHALE_EMBLEM)
	cloth.set_shader_parameter("twill", COAT_FABRIC)
	outer_skirt.material_override = cloth
	solid(doll, DollMeshes.skirt(0.205, 0.232, 0.329, 0.311, 0.014), cuff, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var pocket := rounded(doll, Vector3(0.056, 0.102, 0.097), navy.lightened(0.15), Vector3(0.224, 0.337, 0.18 * side))
		pocket.rotation.y = -0.45 * side
		var flap := rounded(doll, Vector3(0.040, 0.047, 0.113), navy.lightened(0.21),
			Vector3(0.245, 0.365, 0.176 * side))
		flap.rotation.y = -0.45 * side
		var buckle := box(doll, Vector3(0.024, 0.035, 0.040), gold, Vector3(0.263, 0.337, 0.177 * side))
		buckle.rotation.y = -0.45 * side
		var inset := box(doll, Vector3(0.025, 0.019, 0.026), navy, Vector3(0.270, 0.337, 0.173 * side))
		inset.rotation.y = -0.45 * side
	group_doll_parts(skirt_start, "Hem", Vector3(0, 0.45, 0))

	var torso_start := doll.get_child_count()
	var bodice := rounded(doll, Vector3(0.35, 0.30, 0.37), navy, Vector3(0, 0.518, 0))
	apply_twill(bodice)
	rounded(doll, Vector3(0.073, 0.197, 0.146), cuff, Vector3(0.157, 0.508, 0))
	for side: float in [-1.0, 1.0]:
		var collar_tip := rounded(doll, Vector3(0.078, 0.111, 0.071), cuff, Vector3(0.155, 0.561, side * 0.103))
		collar_tip.rotation.x = side * 0.5
	for fold in range(-3, 4):
		rounded(doll, Vector3(0.084, 0.064, 0.062), cuff,
			Vector3(0.143 + 0.013 * (3 - absi(fold)), 0.585 - 0.009 * (3 - absi(fold)), fold * 0.037))
	for button_index in 2:
		rounded(doll, Vector3(0.019, 0.020, 0.022), navy, Vector3(0.196, 0.510 - button_index * 0.035, 0))
	var bow_start := doll.get_child_count()
	for side: float in [-1.0, 1.0]:
		var ribbon := rounded(doll, Vector3(0.047, 0.080, 0.115), navy, Vector3(0.224, 0.572, side * 0.050))
		ribbon.rotation.x = side * 0.28
		var ribbon_tail := rounded(doll, Vector3(0.042, 0.097, 0.038), navy, Vector3(0.225, 0.536, side * 0.035))
		ribbon_tail.rotation.x = side * 0.34
	rounded(doll, Vector3(0.041, 0.048, 0.052), gold, Vector3(0.251, 0.565, 0))
	rounded(doll, Vector3(0.019, 0.029, 0.030), Color("#387fc2"), Vector3(0.272, 0.569, 0))
	group_doll_parts(bow_start, "Bow", Vector3(0.221, 0.562, 0))
	rounded(doll, Vector3(0.39, 0.057, 0.42), navy.darkened(0.20), Vector3(0, 0.445, 0))
	box(doll, Vector3(0.027, 0.052, 0.079), gold, Vector3(0.193, 0.444, 0))
	box(doll, Vector3(0.031, 0.028, 0.051), navy, Vector3(0.201, 0.444, 0))
	group_doll_parts(torso_start, "Torso", Vector3(0, 0.415, 0))

	var tail_start := doll.get_child_count()
	sculpt([Vector3(-0.111, 0.32, 0), Vector3(-0.29, 0.26, 0.09), Vector3(-0.48, 0.29, 0.20),
		Vector3(-0.59, 0.46, 0.25)], 0.082, 0.092, hair)
	for side: float in [-1.0, 1.0]:
		sculpt([Vector3(-0.51, 0.34, 0.24), Vector3(-0.59, 0.46, 0.25 + side * 0.085),
			Vector3(-0.69, 0.57, 0.25 + side * 0.19)], 0.069, 0.050, hair)
	group_doll_parts(tail_start, "Tail", Vector3(-0.16, 0.32, 0))

	for side: float in [-1.0, 1.0]:
		var suffix := "Left" if side < 0.0 else "Right"
		var leg_start := doll.get_child_count()
		rounded(doll, Vector3(0.135, 0.237, 0.137), cuff, Vector3(0, 0.165, side * 0.119))
		var ankle_start := doll.get_child_count()
		rounded(doll, Vector3(0.241, 0.057, 0.158), cuff, Vector3(0.042, 0.035, side * 0.119))
		rounded(doll, Vector3(0.235, 0.125, 0.15), navy, Vector3(0.038, 0.088, side * 0.119))
		for lace in 2:
			rounded(doll, Vector3(0.020, 0.014, 0.068), cuff, Vector3(0.069 + lace * 0.032, 0.148 - lace * 0.013, side * 0.119))
		for loop_side: float in [-1.0, 1.0]:
			var shoe_bow := rounded(doll, Vector3(0.058, 0.031, 0.067), hair_light,
				Vector3(0.028, 0.153, side * 0.119 + loop_side * 0.030))
			shoe_bow.rotation.y = loop_side * 0.39
		group_doll_parts(ankle_start, "Ankle" + suffix, Vector3(0, 0.097, side * 0.119))
		group_doll_parts(leg_start, "Leg" + suffix, Vector3(0, 0.25, side * 0.119))
		var arm_start := doll.get_child_count()
		var sleeve := rounded(doll, Vector3(0.148, 0.267, 0.147), navy, Vector3(0.018, 0.483, side * 0.217))
		sleeve.rotation.x = -side * 0.44
		apply_twill(sleeve)
		var wrist_start := doll.get_child_count()
		var wrist := Vector3(0.030, 0.371, side * 0.276)
		var cuff_axis := Vector3(0, 0.86, -side * 0.51).normalized()
		add_cuff(wrist + cuff_axis * 0.020, cuff_axis, 0.071, 0.087, navy, true)
		add_cuff(wrist + cuff_axis * 0.024, cuff_axis, 0.073, 0.011, gold)
		for fold in 10:
			var angle := TAU * float(fold) / 10.0
			var outward := Vector3.RIGHT * cos(angle) + Vector3.RIGHT.cross(cuff_axis) * sin(angle)
			rounded(doll, Vector3(0.042, 0.032, 0.041), cuff, wrist - cuff_axis * 0.029 + outward * 0.054)
		var stud := rounded(doll, Vector3(0.026, 0.028, 0.030), gold, wrist + Vector3.RIGHT * 0.072)
		var metal := stud.material_override as StandardMaterial3D
		metal.metallic = 0.60
		metal.roughness = 0.29
		build_hand(wrist - cuff_axis * 0.031, side, peach)
		group_doll_parts(wrist_start, "Wrist" + suffix, wrist)
		group_doll_parts(arm_start, "Arm" + suffix, Vector3(0, 0.563, side * 0.175))

	var head_start := doll.get_child_count()
	rounded(doll, Vector3(0.64, 0.61, 0.69), hair, Vector3(-0.065, 0.84, 0))
	var face := rounded(doll, Vector3(0.46, 0.475, 0.626), peach, Vector3(0.115, 0.793, 0))
	var face_material := ShaderMaterial.new()
	face_material.shader = FACE_SHADER
	face_material.set_shader_parameter("face_art", FACE_ART)
	face.material_override = face_material
	for side: float in [-1.0, 1.0]:
		var strand_start := doll.get_child_count()
		for strand in range(3):
			var layer := float(strand)
			sculpt([Vector3(-0.03 + layer * 0.031, 1.014 - layer * 0.063, side * (0.195 + layer * 0.047)),
				Vector3(-0.084 + layer * 0.056, 0.763, side * (0.282 + layer * 0.060)),
				Vector3(-0.222 + layer * 0.054, 0.493 - layer * 0.032, side * (0.316 + layer * 0.046)),
				Vector3(-0.18 + layer * 0.065, 0.395 + layer * 0.053, side * (0.415 + layer * 0.029)),
				Vector3(-0.096 + layer * 0.066, 0.452 + layer * 0.056, side * (0.442 + layer * 0.018))],
				0.081 - layer * 0.014, 0.083 - layer * 0.017, hair.lerp(hair_light, layer * 0.30))
		for strand in range(3):
			var row := float(strand)
			var length_offset := absf(row - 1.0) * 0.04
			sculpt([Vector3(-0.207, 1.038 - row * 0.025, side * (0.06 + row * 0.092)),
				Vector3(-0.341 - row * 0.007, 0.863, side * (0.071 + row * 0.098)),
				Vector3(-0.365 + row * 0.016, 0.620 - length_offset, side * (0.095 + row * 0.096)),
				Vector3(-0.348 + row * 0.022, 0.451 + length_offset, side * (0.14 + row * 0.096)),
				Vector3(-0.270 + row * 0.035, 0.442 + length_offset, side * (0.18 + row * 0.090)),
				Vector3(-0.236 + row * 0.044, 0.514 + length_offset, side * (0.191 + row * 0.089))],
				0.080 - row * 0.007, 0.088 - row * 0.008, hair.lerp(hair_light, 0.13 + row * 0.14))
		group_doll_parts(strand_start, "HairLeft" if side < 0.0 else "HairRight",
			Vector3(-0.12, 0.90, side * 0.27))
		for wing: float in [-1.0, 1.0]:
			var ribbon := rounded(doll, Vector3(0.079, 0.066, 0.088), hair_light,
				Vector3(0.021 + wing * 0.041, 0.920 - wing * 0.015, side * 0.326))
			ribbon.rotation.z = wing * 0.33
		rounded(doll, Vector3(0.047, 0.044, 0.049), hair_light.lightened(0.22), Vector3(0.022, 0.916, side * 0.359))

	var fringe_paths: Array[Array] = [
		[Vector3(0.054, 1.103, -0.109), Vector3(0.200, 1.043, -0.170),
			Vector3(0.267, 0.957, -0.226), Vector3(0.245, 0.858, -0.263), Vector3(0.263, 0.829, -0.223)],
		[Vector3(0.062, 1.108, 0.023), Vector3(0.225, 1.054, -0.033),
			Vector3(0.313, 0.974, -0.021), Vector3(0.332, 0.912, 0.040), Vector3(0.329, 0.900, 0.084)],
		[Vector3(0.063, 1.099, 0.112), Vector3(0.191, 1.059, 0.143),
			Vector3(0.276, 0.989, 0.212), Vector3(0.276, 0.923, 0.259), Vector3(0.259, 0.899, 0.269)],
		[Vector3(-0.007, 1.044, 0.223), Vector3(0.109, 0.963, 0.315),
			Vector3(0.205, 0.865, 0.327), Vector3(0.218, 0.771, 0.290), Vector3(0.272, 0.743, 0.247)]
	]
	for index in fringe_paths.size():
		var strand: Array[Vector3] = []
		strand.assign(fringe_paths[index])
		var lock := sculpt(strand, 0.070 - 0.007 * index, 0.084 - 0.007 * index, hair.lightened(0.016 * index))
		lock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for fold in range(-5, 6):
		var angle := float(fold) * 0.169
		var ruffle := rounded(doll, Vector3(0.113, 0.076, 0.097), cuff,
			Vector3(0.013, 0.855 + 0.299 * cos(angle), 0.343 * sin(angle)))
		ruffle.rotation.x = angle * 0.67
	var tuft_start := doll.get_child_count()
	sculpt([Vector3(-0.059, 1.113, 0.079), Vector3(-0.077, 1.261, 0.052),
		Vector3(-0.066, 1.289, -0.053), Vector3(-0.026, 1.225, -0.112)], 0.043, 0.053, hair_light)
	group_doll_parts(tuft_start, "Tuft", Vector3(-0.058, 1.113, 0.078))

	group_doll_parts(head_start, "Head", Vector3(0, 0.63, 0))

func apply_twill(item: MeshInstance3D) -> void:
	var fabric := item.material_override as StandardMaterial3D
	fabric.albedo_color = Color("#f5f0ff")
	fabric.albedo_texture = COAT_FABRIC
	fabric.uv1_scale = Vector3(1.5, 1.5, 1.0)
	fabric.roughness = 0.87

func add_cuff(center: Vector3, axis: Vector3, radius: float, height: float, color: Color,
		use_twill := false) -> void:
	var band := CylinderMesh.new()
	band.top_radius = radius * 0.94
	band.bottom_radius = radius
	band.height = height
	band.radial_segments = 24
	var mesh := solid(doll, band, color, center)
	mesh.basis = Basis(Vector3.RIGHT, axis, Vector3.RIGHT.cross(axis))
	if use_twill:
		apply_twill(mesh)
	else:
		var metal := mesh.material_override as StandardMaterial3D
		metal.metallic = 0.42
		metal.roughness = 0.33

func build_hand(wrist: Vector3, side: float, skin: Color) -> void:
	var palm_center := wrist + Vector3(0.017, -0.040, 0.016 * side)
	var palm := rounded(doll, Vector3(0.051, 0.072, 0.072), skin, palm_center)
	palm.rotation.x = -0.30 * side
	var lengths := [0.044, 0.050, 0.046, 0.034]
	for index in lengths.size():
		var finger_length: float = lengths[index]
		var base := palm_center + Vector3(0.003, -0.023, side * (-0.026 + 0.016 * index))
		var tip := base + Vector3(0.010, -finger_length, side * (-0.015 + index * 0.009))
		var middle := base.lerp(tip, 0.58) + Vector3(-0.006, 0, 0)
		solid(doll, DollMeshes.tapered_curve([base, middle, tip], 0.010, 0.009), skin, Vector3.ZERO)
	var thumb := palm_center + Vector3(0.021, 0.005, -side * 0.022)
	solid(doll, DollMeshes.tapered_curve([thumb, thumb + Vector3(0.010, -0.013, -side * 0.022),
		thumb + Vector3(0.017, -0.033, -side * 0.032)], 0.012, 0.011), skin, Vector3.ZERO)

func sculpt(points: Array[Vector3], width: float, depth: float, color: Color) -> MeshInstance3D:
	var lock := solid(doll, DollMeshes.tapered_curve(points, width, depth), color, Vector3.ZERO)
	var finish := ShaderMaterial.new()
	finish.shader = HAIR_SHADER
	finish.set_shader_parameter("pigment", color)
	lock.material_override = finish
	return lock

func group_doll_parts(start: int, joint_name: String, pivot: Vector3) -> void:
	var parts := doll.get_children().slice(start)
	var joint := Node3D.new()
	joint.name = joint_name
	doll.add_child(joint)
	joint.position = pivot
	for part in parts:
		part.reparent(joint, true)
	joints[joint_name] = joint

func _process(delta: float) -> void:
	if not is_instance_valid(skeleton):
		return
	if is_acting:
		sync_skeleton()
		return
	idle_time += delta
	var blend := minf(idle_time * 5.0, 1.0)
	var breath := sin(idle_time * 3.0) * blend
	joints["Torso"].scale.y = 1.0 + breath * 0.028
	joints["Head"].rotation.z = 0.035 * breath
	joints["Hem"].rotation.x = -0.028 * breath
	joints["HairLeft"].rotation.x = 0.05 * breath
	joints["HairRight"].rotation.x = -0.05 * breath
	joints["Tuft"].rotation.z = 0.055 * sin(idle_time * 3.0 - 0.4) * blend
	joints["Tail"].rotation.y = 0.13 * sin(idle_time * 1.9) * blend
	sync_skeleton()

func clear_pose() -> void:
	doll.position = Vector3.ZERO
	for joint in joints.values():
		joint.rotation = Vector3.ZERO
		joint.scale = Vector3.ONE
	if is_instance_valid(skeleton):
		sync_skeleton()

func begin_action() -> void:
	is_acting = true
	clear_pose()

func finish_action() -> void:
	clear_pose()
	idle_time = 0.0
	is_acting = false

func pose_walk(progress: float, side: float) -> void:
	var stride := sin(progress * PI) * side
	var transfer := sin(progress * TAU) * side
	var lift := sin(progress * PI)
	var anticipation := smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.14, 0.32, progress))
	var landing := smoothstep(0.68, 0.90, progress) * (1.0 - smoothstep(0.90, 1.0, progress))
	doll.position.y = 0.068 * lift - 0.026 * anticipation - 0.031 * landing
	doll.position.z = 0.035 * stride
	for leg_side: float in [-1.0, 1.0]:
		var suffix := "Left" if leg_side < 0.0 else "Right"
		var swing := stride * leg_side
		joints["Leg" + suffix].rotation.z = 0.58 * swing
		joints["Ankle" + suffix].rotation.z = -0.31 * swing + 0.24 * landing * leg_side * side
		joints["Arm" + suffix].rotation.z = -0.40 * swing
		joints["Wrist" + suffix].rotation.z = 0.19 * swing + 0.08 * transfer
	joints["Torso"].rotation = Vector3(0.08 * stride, 0.12 * transfer, -0.12 * lift + 0.20 * landing)
	joints["Torso"].scale.y = 1.0 - 0.08 * anticipation - 0.12 * landing
	joints["Head"].rotation = Vector3(-0.07 * stride, -0.08 * transfer, 0.09 * lift)
	joints["Hem"].rotation = Vector3(0.13 * transfer, -0.21 * stride, 0.12 * landing)
	joints["HairLeft"].rotation.x = 0.11 * stride - 0.18 * transfer
	joints["HairRight"].rotation.x = 0.11 * stride + 0.18 * transfer
	joints["Tuft"].rotation.z = -0.31 * transfer - 0.12 * landing
	joints["Bow"].rotation.z = 0.15 * transfer + 0.15 * landing
	joints["Tail"].rotation = Vector3(0, 0.34 * transfer, 0.17 * lift)

func pose_turn(progress: float, side: float) -> void:
	var lean := sin(progress * PI) * side
	joints["Head"].rotation.y = -0.29 * lean
	joints["Torso"].rotation.x = 0.17 * lean
	joints["LegLeft"].rotation.y = -0.14 * lean
	joints["LegRight"].rotation.y = 0.14 * lean
	joints["ArmLeft"].rotation.x = -0.22 * absf(lean)
	joints["ArmRight"].rotation.x = 0.22 * absf(lean)
	joints["Tail"].rotation.y = 0.45 * lean
	joints["HairLeft"].rotation.x = 0.20 * lean
	joints["HairRight"].rotation.x = 0.20 * lean
	joints["Hem"].rotation.y = 0.18 * lean
	joints["Bow"].rotation.x = 0.17 * lean

func pose_collect(progress: float) -> void:
	var reach := sin(progress * PI)
	doll.position.y = -0.07 * reach
	joints["Torso"].rotation.z = -0.39 * reach
	joints["Head"].rotation.z = 0.22 * reach
	joints["ArmRight"].rotation.z = 1.15 * reach
	joints["ArmLeft"].rotation.z = -0.31 * reach
	joints["WristRight"].rotation.z = 0.25 * reach
	joints["Tail"].rotation.z = 0.23 * reach
	joints["Hem"].rotation.z = -0.16 * reach
	joints["HairRight"].rotation.z = 0.19 * reach
	joints["HairLeft"].rotation.z = 0.18 * reach

func pose_recoil(progress: float, blocked: bool) -> void:
	var recoil := sin(progress * PI)
	doll.position.x = -0.10 * recoil if blocked else 0.0
	doll.position.y = -0.035 * recoil
	joints["Torso"].rotation.z = 0.24 * recoil if blocked else 0.08 * recoil
	joints["Head"].rotation.y = 0.19 * recoil
	joints["ArmLeft"].rotation.x = -0.32 * recoil
	joints["ArmRight"].rotation.x = 0.32 * recoil
	joints["Tail"].rotation.z = -0.24 * recoil
	joints["Tuft"].rotation.z = 0.28 * recoil

func pose_celebration(progress: float) -> void:
	var jump := maxf(0.0, sin((progress - 0.13) / 0.72 * PI)) if progress > 0.13 and progress < 0.85 else 0.0
	var cheer := sin(progress * PI)
	doll.position.y = 0.31 * jump
	joints["LegLeft"].rotation.z = -0.35 * jump
	joints["LegRight"].rotation.z = 0.31 * jump
	joints["ArmRight"].rotation.z = 1.8 * cheer
	joints["ArmLeft"].rotation.x = -0.78 * cheer
	joints["WristRight"].rotation.z = 0.26 * cheer
	joints["Head"].rotation.z = 0.16 * cheer
	joints["Tuft"].rotation.z = -0.28 * jump
	joints["Tail"].rotation.z = 0.34 * jump
	joints["Hem"].rotation.x = 0.21 * jump
	joints["HairLeft"].rotation.x = -0.28 * jump
	joints["HairRight"].rotation.x = 0.28 * jump

func emit_motion_effect(where: Vector3, color: Color, fragments: int, radius: float, speed: float, airborne := false) -> void:
	var effect := Node3D.new()
	effect.name = "MotionEffect"
	add_child(effect)
	effect.position = where
	var tween := effect.create_tween().set_parallel()
	tween.set_speed_scale(speed)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.26
	ring_mesh.outer_radius = 0.30
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	var ring := solid(effect, ring_mesh, color, Vector3.ZERO)
	ring.scale = Vector3.ONE * radius
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ring.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tween.tween_property(ring, "scale", ring.scale * 2.5, 0.30).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.30)
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3.ONE * (0.065 if airborne else 0.036)
	for index in fragments:
		var angle := float(index) / fragments * TAU
		var offset := Vector3(cos(angle), 0, sin(angle))
		var shard := solid(effect, shard_mesh, color, offset * radius * 0.15)
		shard.material_override = material
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.rotation_degrees = Vector3(35.0, index * 44.0, 35.0)
		var end := offset * radius + Vector3.UP * (0.50 if airborne else 0.13)
		tween.tween_property(shard, "position", end, 0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard, "rotation:z", shard.rotation.z + PI, 0.29)
		tween.tween_property(shard, "scale", Vector3.ZERO, 0.30)
	tween.chain().tween_callback(effect.queue_free)

func celebrate(speed: float) -> void:
	begin_action()
	var tween := create_tween().set_parallel()
	tween.set_speed_scale(speed)
	tween.tween_method(pose_celebration, 0.0, 1.0, CELEBRATION_SECONDS)
	tween.tween_callback(emit_motion_effect.bind(at(robot_position) + Vector3.UP * 0.20,
		Color("#ffe493"), 14, 0.78, speed, true)).set_delay(0.22)
	tween.chain().tween_callback(finish_action)

func orbit(horizontal_pixels: float) -> void:
	camera_pivot.rotate_y(-horizontal_pixels * 0.009)

func at(point: Vector2i) -> Vector3:
	return Vector3(point.x, 0, point.y)

func animate(code: String, speed: float) -> void:
	begin_action()
	var tween := create_tween().set_parallel()
	tween.set_speed_scale(speed)
	match code:
		"move()":
			var ahead: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)]
			if tiles.has(ahead):
				robot_position = ahead
				tween.tween_property(robot, "position", at(robot_position), MOVE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tween.tween_method(pose_walk.bind(walk_side), 0.0, 1.0, MOVE_SECONDS)
				var footfall := at(robot_position) + Vector3.UP * 0.022 + robot.basis.z * walk_side * 0.12
				tween.tween_callback(emit_motion_effect.bind(footfall, step_tint, 5, 0.23, speed)).set_delay(0.20)
				walk_side *= -1.0
			else:
				tween.tween_method(pose_recoil.bind(true), 0.0, 1.0, MOVE_SECONDS)
				var edge := at(robot_position).lerp(at(ahead), 0.41) + Vector3.UP * 0.06
				tween.tween_callback(emit_motion_effect.bind(edge, Color("#ffbd83"), 5, 0.22, speed)).set_delay(0.06)
		"left()", "right()":
			var side := 1 if code == "right()" else -1
			heading += side
			tween.tween_property(robot, "rotation:y", -heading * PI / 2.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_method(pose_turn.bind(float(side)), 0.0, 1.0, 0.18)
			tween.tween_callback(emit_motion_effect.bind(at(robot_position) + Vector3.UP * 0.019,
				step_tint, 3, 0.31, speed)).set_delay(0.10)
		"collect()":
			if gems.has(robot_position):
				var gem: MeshInstance3D = gems[robot_position]
				gems.erase(robot_position)
				tween.tween_property(gem, "scale", Vector3.ZERO, 0.22)
				tween.tween_property(gem, "position:y", gem.position.y + 0.38, 0.22)
				tween.tween_method(pose_collect, 0.0, 1.0, 0.22)
				tween.tween_callback(emit_motion_effect.bind(at(robot_position) + Vector3.UP * 0.30,
					Color("#dbb7ff"), 9, 0.43, speed, true)).set_delay(0.12)
				tween.chain().tween_callback(gem.queue_free)
			else:
				tween.tween_method(pose_recoil.bind(false), 0.0, 1.0, 0.22)
	tween.chain().tween_callback(finish_action)
	await tween.finished
