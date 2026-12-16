extends Node3D

const DOLL_SCENE = preload("res://assets/characters/blue-fin-tripo-rigged.glb")
const SNOW = preload("res://assets/maps/snow.webp")
const ICE = preload("res://assets/maps/ice.webp")
const GOAL = preload("res://assets/maps/goal.webp")
const MOSS = preload("res://assets/maps/moss.webp")
const SANDSTONE = preload("res://assets/maps/sandstone.webp")
const ROCK = preload("res://assets/maps/rock.webp")
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
var robot: Node3D
var doll: Node3D
var mount: Node3D
var skeleton: Skeleton3D
var joints: Dictionary[String, Node3D] = {}
var walk_side := 1.0

const MOVE_SECONDS := 0.25
const CELEBRATION_SECONDS := 0.72

var is_acting := false
var idle_time := 0.0
var step_tint := Color.WHITE
var camera_pivot: Node3D
var camera: Camera3D
var span := Vector2.ONE
var zoom_factor := 1.0
var sleds := {}
var markers := {}
var current_sled: Node3D
var gems := {}
var tiles := {}
var animals := {}
var animal_nodes := {}
var vehicle_cell := Vector2i(-9999, -9999)
var vehicle_tiles := {}
var start_cell := Vector2i.ZERO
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

func ground_surface(where: Vector3, texture: Texture2D) -> void:
	var surface := PlaneMesh.new()
	surface.size = Vector2(0.98, 0.98)
	solid(self, surface, Color("#c7cbd3"), where + Vector3.UP * 0.003, texture)

func build(level: Dictionary, index := 0) -> void:
	tiles.clear()
	gems.clear()
	animals.assign(level.get("animals", {}))
	animal_nodes.clear()
	vehicle_tiles.clear()
	vehicle_cell = Vector2i(-9999, -9999)
	var biome := [0, 0, 1, 2, 1, 3, 4, 2, 5, 6, 5, 0, 0, 4][index % 14] as int
	var palettes := [Color("#bfdbea"), Color("#a4bfa5"), Color("#dfb693"), Color("#62bac2"), Color("#66af96"), Color("#7984ad"), Color("#b094cb")]
	var ground_textures := [ICE, MOSS, SANDSTONE, ICE, MOSS, ROCK, SANDSTONE]
	step_tint = [Color("#a8edff"), Color("#beed9c"), Color("#ffcb82"), Color("#68fbff"), Color("#9bffc6"), Color("#9fc9ff"), Color("#f8abff")][biome]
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
			if symbol == "^":
				# 冰裂缝：不可站立，需要跳跃越过，画出裂开的地表
				rect = rect.expand(point + Vector2i.ONE)
				var seam := at(point)
				box(self, Vector3(0.96, 0.16, 0.96), Color("#12324a"),
					seam + Vector3.DOWN * 0.62, ROCK)
				continue
			tiles[point] = true
			if symbol == "S":
				start_cell = point
				robot_position = point
			elif symbol == "V":
				vehicle_tiles[point] = true
				vehicle_cell = point
			rect = rect.expand(point + Vector2i.ONE)
			var spot := at(point)
			box(self, Vector3(0.98, 0.86, 0.98), palettes[biome], spot + Vector3.DOWN * 0.43, ROCK)
			var surface: Texture2D = ground_textures[biome]
			if point == level.goal:
				surface = GOAL
			elif biome == 0 and (x + y) % 2 == 0:
				surface = SNOW
			ground_surface(spot, surface)
			if point == level.goal:
				var beacon := TorusMesh.new()
				beacon.inner_radius = 0.30
				beacon.outer_radius = 0.34
				var ring := solid(self, beacon, Color("#f9bd51"), spot + Vector3.UP * 0.025)
				var glow := ring.material_override as StandardMaterial3D
				glow.emission_enabled = true
				glow.emission = Color("#d58219")
			if symbol == "*":
				spawn_crystal(point)
	# 被起点/终点/雪橇符号覆盖的晶体，按 gem_cells 补齐
	for entry in level.get("gem_cells", []):
		var gem_cell := Vector2i(int(entry[0]), int(entry[1]))
		if not gems.has(gem_cell):
			spawn_crystal(gem_cell)
	for cell: Vector2i in level.get("checkpoints", []):
		var marker := CylinderMesh.new()
		marker.top_radius = 0.15
		marker.bottom_radius = 0.15
		marker.height = 0.032
		markers[cell] = solid(self, marker, Color("#3475e8"), at(cell) + Vector3.UP * 0.02)
	# 企鹅与雪橇
	for cell: Vector2i in animals:
		spawn_penguin(cell, String(animals[cell]))
	for cell: Vector2i in vehicle_tiles:
		spawn_sled(cell)
	robot = Node3D.new()
	add_child(robot)
	load_doll()
	robot.position = at(robot_position)
	var center := Vector3((rect.size.x - 1) * 0.5, 0, (rect.size.y - 1) * 0.5)
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera_pivot.position = center
	camera = Camera3D.new()
	camera_pivot.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	span = Vector2(rect.size)
	camera.position = Vector3(6, 6.5, 8)
	camera.look_at(center)
	camera.position *= maxf(1.0, span.length() / 10.0)
	get_viewport().size_changed.connect(fit_camera)
	fit_camera()
	if level.has("model_name"):
		# 识别车和目标扫描门。
		box(robot, Vector3(0.82, 0.14, 0.53), Color("#497cc9"), Vector3(0, 0.14, 0))
		for side in [-1, 1]:
			for wheel in [-1, 1]:
				var tire := CylinderMesh.new()
				tire.height = 0.11
				tire.top_radius = 0.12
				tire.bottom_radius = 0.12
				solid(robot, tire, Color("#213657"), Vector3(0.24 * wheel, 0.12, 0.25 * side)).rotation.x = PI / 2
			box(self, Vector3(0.05, 0.7, 0.05), Color("#ff9e46"), at(level.goal) + Vector3(0.43 * side, 0.35, -0.4))
		mount.position.y = 0.19

func fit_camera() -> void:
	if not is_inside_tree() or not is_instance_valid(camera):
		return
	var pixels := get_viewport().get_visible_rect().size
	var aspect := maxf(0.3, pixels.x / maxf(pixels.y, 1))
	var axes := camera.global_basis
	var bounds := Vector3(span.x, 2.4, span.y)
	var width := axes.x.abs().dot(bounds)
	var height := axes.y.abs().dot(bounds)
	camera.size = maxf(4.0, maxf(width / aspect, height) * 1.12) * zoom_factor

func zoom(factor: float) -> void:
	zoom_factor = clampf(zoom_factor * factor, 0.45, 1.8)
	fit_camera()

## 紫晶样本
func spawn_crystal(cell: Vector2i) -> void:
	tiles[cell] = true
	var crystal := box(self, Vector3(0.27, 0.34, 0.27), Color("#7359d1"),
		at(cell) + Vector3.UP * 0.29)
	crystal.rotation_degrees = Vector3(28, 36, 28)
	gems[cell] = crystal

## 企鹅：阿德利企鹅造型（黑背、白腹、橙色喙与脚）
func spawn_penguin(cell: Vector2i, kind: String) -> void:
	var node := Node3D.new()
	node.name = "Penguin%02d%02d" % [cell.x, cell.y]
	add_child(node)
	node.position = at(cell)
	var happy := kind != "hungry"
	var body := box(node, Vector3(0.24, 0.40, 0.24), Color("#22293a"),
		Vector3(0, 0.22, 0))
	var belly := box(node, Vector3(0.19, 0.30, 0.10), Color("#f4f7ff"),
		Vector3(0, 0.19, 0.09))
	var head := box(node, Vector3(0.19, 0.17, 0.19), Color("#22293a"),
		Vector3(0, 0.48, 0))
	var face := box(node, Vector3(0.13, 0.10, 0.04), Color("#f4f7ff"),
		Vector3(0, 0.47, 0.10))
	var beak := box(node, Vector3(0.07, 0.05, 0.09), Color("#f2a13c"),
		Vector3(0, 0.45, 0.16))
	for side: float in [-1.0, 1.0]:
		box(node, Vector3(0.07, 0.045, 0.14), Color("#f2a13c"),
			Vector3(0.07 * side, 0.02, 0.04))
		box(node, Vector3(0.06, 0.24, 0.10), Color("#22293a"),
			Vector3(0.14 * side, 0.30, 0))
	if kind == "colony":
		body.material_override.albedo_color = Color("#3a2f4a")
		head.material_override.albedo_color = Color("#3a2f4a")
		# 栖息地：周围一圈保护区标记
		var ring := TorusMesh.new()
		ring.inner_radius = 0.62
		ring.outer_radius = 0.70
		var marker := solid(node, ring, Color("#7d6bc4"), Vector3(0, 0.012, 0))
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif kind == "hungry":
		# 饥饿企鹅：头顶一个提示牌
		var sign_board := box(node, Vector3(0.16, 0.10, 0.02), Color("#f6c76a"),
			Vector3(0, 0.66, 0))
		sign_board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animal_nodes[cell] = node
	# 轻微摇摆，让企鹅看起来是活的
	var sway := node.create_tween().set_loops()
	sway.tween_property(head, "rotation:z", 0.10, 1.1).set_trans(Tween.TRANS_SINE)
	sway.tween_property(head, "rotation:z", -0.10, 1.1).set_trans(Tween.TRANS_SINE)
	if happy:
		sway.tween_property(belly, "scale:y", 1.04, 0.8)

## 雪橇：木制滑板 + 金属滑刀 + 座舱
func spawn_sled(cell: Vector2i) -> void:
	var node := Node3D.new()
	sleds[cell] = node
	node.name = "Sled%02d%02d" % [cell.x, cell.y]
	add_child(node)
	node.position = at(cell)
	box(node, Vector3(0.68, 0.06, 0.34), Color("#8a5a34"), Vector3(0, 0.10, 0))
	box(node, Vector3(0.50, 0.04, 0.26), Color("#c9b18d"), Vector3(0, 0.15, 0))
	box(node, Vector3(0.16, 0.13, 0.28), Color("#3f6ea8"), Vector3(-0.16, 0.22, 0))
	for side: float in [-1.0, 1.0]:
		box(node, Vector3(0.70, 0.04, 0.04), Color("#cfd8e6"),
			Vector3(0, 0.03, 0.17 * side))
	# 立起的把手
	box(node, Vector3(0.04, 0.22, 0.04), Color("#8a5a34"), Vector3(0.30, 0.20, 0.13))
	box(node, Vector3(0.04, 0.22, 0.04), Color("#8a5a34"), Vector3(0.30, 0.20, -0.13))
	box(node, Vector3(0.04, 0.04, 0.30), Color("#c9b18d"), Vector3(0.30, 0.31, 0))

func load_doll() -> void:
	mount = Node3D.new()
	robot.add_child(mount)
	doll = DOLL_SCENE.instantiate()
	mount.add_child(doll)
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
	if markers.has(robot_position):
		markers[robot_position].queue_free()
		markers.erase(robot_position)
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

func pose_jump(progress: float) -> void:
	var air := sin(progress * PI)
	doll.position.y = 0.30 * air
	joints["LegLeft"].rotation.z = -0.55 * air
	joints["LegRight"].rotation.z = 0.55 * air
	joints["ArmLeft"].rotation.z = -1.10 * air
	joints["ArmRight"].rotation.z = 1.10 * air
	joints["Torso"].rotation.x = -0.16 * air
	joints["Tail"].rotation.z = 0.38 * air

func pose_feed(progress: float) -> void:
	var reach := sin(progress * PI)
	joints["Torso"].rotation.x = 0.30 * reach
	joints["ArmRight"].rotation.z = 1.35 * reach
	joints["WristRight"].rotation.z = 0.40 * reach
	joints["Head"].rotation.x = 0.22 * reach
	joints["Hem"].rotation.x = 0.14 * reach

func pose_snap(progress: float) -> void:
	var raise := sin(progress * PI)
	joints["ArmLeft"].rotation.z = -1.55 * raise
	joints["ArmRight"].rotation.z = -1.55 * raise
	joints["Head"].rotation.x = -0.18 * raise
	joints["Torso"].rotation.x = -0.10 * raise

## 拍照闪光：在目标格上闪一下白片
func flash(cell: Vector2i) -> void:
	var burst := box(self, Vector3(0.30, 0.30, 0.30), Color("#ffffff"),
		at(cell) + Vector3.UP * 0.36)
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := burst.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.scale = Vector3.ONE * 0.4
	var tween := burst.create_tween().set_parallel()
	tween.tween_property(burst, "scale", Vector3.ONE * 2.2, 0.26).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.30)
	tween.chain().tween_callback(burst.queue_free)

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
	fit_camera()

func at(point: Vector2i) -> Vector3:
	return Vector3(point.x, 0, point.y)

func animate(code: String, speed: float) -> void:
	begin_action()
	var tween := create_tween().set_parallel()
	tween.set_speed_scale(speed)
	match code:
		"model()":
			tween.tween_method(pose_snap, 0.0, 1.0, 0.46)
			tween.tween_callback(emit_motion_effect.bind(at(robot_position) + Vector3.UP * 0.48,
				Color("#63fecb"), 14, 0.55, speed, true)).set_delay(0.12)
		"move()", "backward()":
			var direction := 1 if code == "move()" else -1
			var ahead: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)] * direction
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
		"jump()":
			var leap: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)] * 2
			if tiles.has(leap):
				robot_position = leap
				var arc := at(leap)
				tween.tween_property(robot, "position", arc, MOVE_SECONDS * 1.5).set_trans(Tween.TRANS_SINE)
				tween.tween_property(robot, "position:y", 0.34, MOVE_SECONDS * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tween.chain().tween_property(robot, "position:y", 0.0, MOVE_SECONDS * 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.tween_method(pose_jump, 0.0, 1.0, MOVE_SECONDS * 1.5)
				tween.tween_callback(emit_motion_effect.bind(at(leap) + Vector3.UP * 0.06,
					Color("#bfe6ff"), 7, 0.40, speed, true)).set_delay(0.28)
			else:
				tween.tween_method(pose_recoil.bind(true), 0.0, 1.0, MOVE_SECONDS)
		"feed()":
			tween.tween_method(pose_feed, 0.0, 1.0, 0.34)
			var dinner: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)]
			if animal_nodes.has(dinner):
				var guest: Node3D = animal_nodes[dinner]
				tween.tween_property(guest, "scale", Vector3(1.12, 1.12, 1.12), 0.17)
				tween.chain().tween_property(guest, "scale", Vector3.ONE, 0.17)
				tween.tween_callback(emit_motion_effect.bind(at(dinner) + Vector3.UP * 0.22,
					Color("#ffd28a"), 6, 0.30, speed)).set_delay(0.14)
		"snap()":
			tween.tween_method(pose_snap, 0.0, 1.0, 0.42)
			tween.tween_callback(flash.bind(robot_position + DIRECTIONS[posmod(heading, 4)])).set_delay(0.18)
		"board()", "disembark()":
			tween.tween_method(pose_collect, 0.0, 1.0, 0.26)
			var step_cell: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)]
			if code == "board()" and sleds.has(step_cell):
				robot_position = step_cell
				tween.tween_property(robot, "position", at(step_cell), 0.24)
				current_sled = sleds[step_cell]
				sleds.erase(step_cell)
				current_sled.visible = false
				tween.tween_property(mount, "position:y", 0.17, 0.24)
				tween.chain().tween_callback(attach_sled)
			elif code == "disembark()" and is_instance_valid(current_sled):
				current_sled.reparent(self)
				current_sled.position = at(robot_position)
				sleds[robot_position] = current_sled
				current_sled = null
				tween.tween_property(mount, "position:y", 0.0, 0.24)
		"vehicle_left()", "vehicle_right()":
			var sled_side := 1 if code == "vehicle_right()" else -1
			heading += sled_side
			tween.tween_property(robot, "rotation:y", -heading * PI / 2.0, 0.20)
			tween.tween_method(pose_turn.bind(float(sled_side)), 0.0, 1.0, 0.20)
		"vehicle_forward()":
			var drive: Vector2i = robot_position + DIRECTIONS[posmod(heading, 4)]
			if tiles.has(drive):
				robot_position = drive
				tween.tween_property(robot, "position", at(drive), 0.19).set_trans(Tween.TRANS_SINE)
				tween.tween_callback(emit_motion_effect.bind(at(drive) + Vector3.UP * 0.02,
					Color("#cfe6ff"), 4, 0.20, speed)).set_delay(0.14)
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


func attach_sled() -> void:
	current_sled.reparent(robot, false)
	current_sled.position = Vector3.ZERO
	current_sled.rotation = Vector3.ZERO
	current_sled.visible = true
