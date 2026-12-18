extends Node3D

const DOLL_SCENE = preload("res://assets/characters/xiaoya/xiaoya.glb")
const Terrain := preload("res://scripts/board_terrain.gd")
const Horizon := preload("res://scripts/board_horizon.gd")
const Props := preload("res://scripts/board_props.gd")
const Spirit := preload("res://scripts/seed_spirit.gd")
const FOV := 30.0
const YAW_SPEED := 0.009
const PITCH_SPEED := 0.007
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
var robot: Node3D
var doll: Node3D
var mount: Node3D
var _hand_camera: Node3D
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
var yaw := 0.0
var pitch := 0.0
var framing := Vector2.ZERO
var horizon: Horizon
var _beacon: MeshInstance3D
var _spirit: Node3D
var _goal: Vector2i
var _time := 0.0
var _focus := Vector3.ZERO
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

func solid(parent: Node3D, shape: Mesh, color: Color, where: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.material_override = material
	parent.add_child(item)
	item.position = where
	return item

func box(parent: Node3D, size: Vector3, color: Color, where: Vector3) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return solid(parent, shape, color, where)

func build(level: Dictionary, index := 0) -> void:
	var chapter := clampi(index, 0, 13)
	_goal = level.goal
	animals.assign(level.get("animals", {}))
	var accents := ["#9defff", "#baa3ff", "#a0e69c", "#ff9c58", "#ffde80", "#6ff6ec", "#ffd5db",
		"#ffcd73", "#70f9bd", "#ca99ff", "#78d0ff", "#68fbff", "#a9dcff", "#e9e477"]
	step_tint = Color(accents[chapter])
	var rect := Rect2i(Vector2i.ZERO, Vector2i.ONE)
	for y in level.map.size():
		var row: String = level.map[y]
		for x in row.length():
			var symbol := row[x]
			if symbol == ".":
				continue
			var point := Vector2i(x, y)
			rect = rect.expand(point + Vector2i.ONE)
			if symbol == "^":
				continue
			tiles[point] = true
			if symbol == "S":
				start_cell = point
				robot_position = point
			elif symbol == "V":
				vehicle_tiles[point] = true
				vehicle_cell = point
			elif symbol == "*":
				spawn_crystal(point)
	add_child(Terrain.build(level, chapter))
	_place("goal", at(_goal))
	_beacon = _place("beacon", at(_goal) + Vector3.UP * 0.63)
	# 被起点/终点/雪橇符号覆盖的晶体，按 gem_cells 补齐
	for entry in level.get("gem_cells", []):
		var gem_cell := Vector2i(int(entry[0]), int(entry[1]))
		if not gems.has(gem_cell):
			spawn_crystal(gem_cell)
	for cell: Vector2i in level.get("checkpoints", []):
		markers[cell] = _place("checkpoint", at(cell))
	# 企鹅与雪橇
	for cell: Vector2i in animals:
		spawn_penguin(cell, String(animals[cell]))
	for cell: Vector2i in vehicle_tiles:
		spawn_sled(cell)
	robot = Node3D.new()
	add_child(robot)
	load_doll()
	robot.position = at(robot_position)
	if level.has("model_name"):
		robot.add_child(Props.make("car"))
		_place("gate", at(_goal))
		mount.position.y = 0.24
	span = Vector2(rect.size)
	_focus = Vector3((span.x - 1) * 0.5, 0.16, (span.y - 1) * 0.5)
	horizon = Horizon.new()
	horizon.name = "Horizon"
	add_child(horizon)
	horizon.position = _focus
	horizon.build(chapter, level.get("number", 1), span)
	camera_pivot = Node3D.new()
	camera_pivot.name = "Orbit"
	add_child(camera_pivot)
	camera_pivot.position = _focus
	camera = Camera3D.new()
	camera_pivot.add_child(camera)
	camera.current = true
	camera.near = 0.05
	camera.far = maxf(128.0, span.length() * 10)
	get_viewport().size_changed.connect(fit_camera)
	reset_camera()
	_spirit = Spirit.new()
	_spirit.name = "SeedSpirit"
	_spirit.scale = Vector3.ONE * 0.92
	add_child(_spirit)
	_spirit.position = _perch()

func _perch() -> Vector3:
	# 精灵跟在小芽肩旁，实际碰撞与寻路只读取棋盘上的角色坐标。
	return robot.position + Vector3.UP * (1.18 + mount.position.y + 0.06 * sin(3.0 * _time)) \
		- camera.global_basis.x * (0.52 + 0.03 * cos(2.4 * _time))

func _place(kind: String, where: Vector3) -> MeshInstance3D:
	var item := Props.make(kind)
	add_child(item)
	item.position = where
	return item

func reset_camera() -> void:
	yaw = deg_to_rad(49.0 if span.y > span.x * 1.4 else 31.0)
	pitch = deg_to_rad(30.0 if minf(span.x, span.y) < 3.0 else 43.0)
	zoom_factor = 1.0
	framing = Vector2.ZERO
	fit_camera()

func orbit(horizontal_pixels: float, vertical_pixels := 0.0) -> void:
	yaw = wrapf(yaw - horizontal_pixels * YAW_SPEED, -PI, PI)
	pitch = clampf(pitch + vertical_pixels * PITCH_SPEED, deg_to_rad(16), deg_to_rad(79))
	fit_camera()

func fit_camera() -> void:
	if not is_inside_tree() or not is_instance_valid(camera):
		return
	var pixels := get_viewport().get_visible_rect().size
	var aspect := maxf(0.25, pixels.x / maxf(pixels.y, 1.0))
	camera_pivot.rotation.y = yaw
	camera.rotation.x = -pitch
	# 在镜头坐标系求包围盒八个角需要的距离。缩放只改变视场角，不穿过角色。
	var slope := tan(deg_to_rad(FOV * 0.5))
	var half := Vector3(span.x + 0.16, 2.92, span.y + 0.16) * 0.5
	var axes := camera.global_basis
	var distance := 1.0
	for i in 8:
		var point := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
		var local := point * axes
		var required := maxf(absf(local.x) * 1.045 / aspect, absf(local.y) * 1.11) / slope
		distance = maxf(distance, local.z + required)
	camera.position = camera.basis.z * distance
	camera.fov = rad_to_deg(2 * atan(slope * zoom_factor))
	# 用镜头偏移平移取景，不改变环绕中心、棋盘坐标或天空的方位。
	var extent := 2.0 * distance * slope
	camera.h_offset = framing.x * extent * aspect
	camera.v_offset = -framing.y * extent
	horizon.face_camera(yaw, pitch)

func zoom(factor: float, anchor := Vector2(0.5, 0.5)) -> void:
	var old := zoom_factor
	zoom_factor = clampf(zoom_factor * factor, 0.36, 1.65)
	framing += (anchor - Vector2(0.5, 0.5)) * (old - zoom_factor)
	pan(Vector2.ZERO)

func pan(relative: Vector2) -> void:
	var limit := Vector2.ONE * maxf(0.0, (1.0 - zoom_factor) * 0.5)
	framing = (framing - relative * zoom_factor).clamp(-limit, limit)
	fit_camera()

func spawn_crystal(cell: Vector2i) -> void:
	tiles[cell] = true
	gems[cell] = _place("crystal", at(cell) + Vector3.UP * 0.39)

func spawn_penguin(cell: Vector2i, kind: String) -> void:
	var bird := _place(kind if kind in ["colony", "hungry"] else "penguin", at(cell))
	bird.name = "Penguin%02d%02d" % [cell.x, cell.y]
	animal_nodes[cell] = bird
	var sway := bird.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	sway.tween_property(bird, "rotation:z", 0.055, 1.1)
	sway.tween_property(bird, "rotation:z", -0.055, 1.1)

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
	# 小芽模型面向局部 +Z，棋盘初始朝向为 +X。转向和载具升降仍由外层节点控制。
	doll.rotation.y = PI * 0.5
	doll.scale = Vector3.ONE * 0.79
	for part in ["Body", "Head", "Sprout", "ScarfL", "ScarfR", "ArmL", "ArmR", "LegL", "LegR"]:
		joints[part] = doll.find_child(part, true, false) as Node3D
	clear_pose()

func _process(delta: float) -> void:
	_idle_pose(delta)
	if not is_instance_valid(_beacon):
		return
	_time += delta
	_spirit.position = _spirit.position.lerp(_perch(), 1.0 - exp(-8.0 * delta))
	_spirit.rotation = Vector3(-0.6 * pitch, yaw, 0.13 * sin(_time * 2.3))
	_beacon.rotation = Vector3(-pitch * 0.65, yaw, 0.1 * sin(_time * 2.5))
	_beacon.position.y = 0.64 + 0.052 * sin(_time * 2.8)
	_beacon.visible = robot.position.distance_squared_to(at(_goal)) > 0.14
	for key in gems:
		var crystal: MeshInstance3D = gems[key]
		crystal.rotation.y = _time * 1.62 + key.x
		crystal.position.y = 0.39 + 0.04 * sin(_time * 3.0 + key.y)

func _idle_pose(delta: float) -> void:
	if not is_instance_valid(doll) or is_acting:
		return
	idle_time += delta
	var blend := minf(idle_time * 5.0, 1.0)
	var breath := sin(idle_time * 2.55) * blend
	joints.Body.scale.y = 1.0 + breath * 0.016
	joints.Body.rotation.z = 0.015 * sin(idle_time * 1.35) * blend
	joints.Head.rotation.x = -0.14 - 0.024 * breath
	joints.Head.rotation.y = 0.11 * sin(idle_time * 1.18) * blend
	joints.ArmL.rotation.z = -0.21 + 0.024 * breath
	joints.ArmR.rotation.z = 0.21 - 0.024 * breath
	_flutter(0.07 * breath, sin(idle_time * 3.2) * 0.08 * blend)

# 围巾两端轻微错开，帽顶嫩芽沿反方向摆动。
func _flutter(lift: float, sway: float) -> void:
	joints.ScarfL.rotation = Vector3(0.12 + lift + 0.3 * sway, sway, 0.0)
	joints.ScarfR.rotation = Vector3(0.12 + lift - 0.3 * sway, sway, 0.0)
	joints.Sprout.rotation = Vector3(-0.38 * lift, 0.0, -sway)

func clear_pose() -> void:
	doll.position = Vector3.ZERO
	for joint in joints.values():
		joint.rotation = Vector3.ZERO
		joint.scale = Vector3.ONE
	joints.Head.rotation.x = -0.14
	joints.ArmL.rotation.z = -0.21
	joints.ArmR.rotation.z = 0.21
	_flutter(0.0, 0.0)
	if is_instance_valid(_hand_camera):
		_hand_camera.hide()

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
	var lift := sin(progress * PI)
	var stride := lift * side
	var transfer := sin(progress * TAU) * side
	# 小芽的双腿与躯干分别以髋部和腰带为轴，双臂随相反方向的腿摆动。
	doll.position.z = 0.025 * stride
	joints.LegL.rotation.x = -0.53 * stride
	joints.LegR.rotation.x = 0.53 * stride
	joints.ArmL.rotation.x = 0.50 * stride
	joints.ArmR.rotation.x = -0.50 * stride
	joints.Body.rotation = Vector3(0.105 * lift, 0.14 * stride, 0.055 * transfer)
	joints.Body.scale.y = 1.0 + 0.025 * lift
	joints.Head.rotation = Vector3(-0.14 - 0.07 * lift, -0.10 * stride, -0.05 * transfer)
	_flutter(0.34 * lift, 0.18 * transfer)

func pose_turn(progress: float, side: float) -> void:
	var lift := sin(progress * PI)
	var lean := lift * side
	joints.Head.rotation.y = -0.29 * lean
	joints.Body.rotation = Vector3(0.04 * lift, -0.12 * lean, 0.11 * lean)
	joints.LegL.rotation.y = -0.15 * lean
	joints.LegR.rotation.y = 0.15 * lean
	joints.ArmL.rotation.x = -0.27 * lean
	joints.ArmR.rotation.x = 0.27 * lean
	_flutter(0.16 * lift, 0.38 * lean)

func pose_collect(progress: float) -> void:
	var reach := sin(progress * PI)
	joints.Body.rotation = Vector3(0.46 * reach, 0.12 * reach, 0.13 * reach)
	joints.Body.scale.y = 1.0 - 0.11 * reach
	joints.Head.rotation.x = -0.14 + 0.24 * reach
	joints.ArmR.rotation = Vector3(-1.14 * reach, 0.0, 0.21 + 0.44 * reach)
	joints.ArmL.rotation.z = -0.21 + 0.32 * reach
	_flutter(0.12 * reach, 0.14 * reach)

func pose_recoil(progress: float, blocked: bool) -> void:
	var recoil := sin(progress * PI)
	doll.position.x = -0.10 * recoil if blocked else 0.0
	joints.Body.rotation.x = (-0.26 if blocked else -0.08) * recoil
	joints.Body.scale.y = 1.0 - 0.08 * recoil
	joints.Head.rotation.y = sin(progress * TAU) * 0.25
	joints.ArmL.rotation.z = -0.21 + 0.54 * recoil
	joints.ArmR.rotation.z = 0.21 - 0.54 * recoil
	_flutter(-0.08 * recoil, 0.25 * recoil)

func pose_celebration(progress: float) -> void:
	var t := clampf((progress - 0.13) / 0.72, 0.0, 1.0)
	var jump := 4.0 * t * (1.0 - t)
	var cheer := sin(progress * PI)
	doll.position.y = 0.31 * jump
	joints.LegL.rotation.x = -0.30 * jump
	joints.LegR.rotation.x = 0.42 * jump
	joints.Body.rotation.z = -0.12 * jump
	joints.Body.scale.y = 1.0 + 0.12 * (jump - cheer)
	joints.ArmL.rotation.z = -0.21 + 1.79 * cheer
	joints.ArmR.rotation.z = 0.21 - 1.92 * cheer
	joints.Head.rotation.x = -0.14 - 0.16 * cheer
	_flutter(0.32 * jump, 0.24 * sin(progress * TAU))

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
	doll.position.y = 0.23 * air
	joints.LegL.rotation.x = -0.58 * air
	joints.LegR.rotation.x = 0.62 * air
	joints.ArmL.rotation.z = -0.21 + 0.99 * air
	joints.ArmR.rotation.z = 0.21 - 0.99 * air
	joints.Body.rotation.x = 0.16 * air
	joints.Head.rotation.x = -0.14 - 0.08 * air
	_flutter(0.50 * air, 0.19 * sin(progress * TAU))

func pose_feed(progress: float) -> void:
	var reach := sin(progress * PI)
	joints.Body.rotation.x = 0.44 * reach
	joints.Head.rotation.x = -0.14 + 0.33 * reach
	joints.ArmR.rotation = Vector3(-1.32 * reach, 0.0, 0.21 + 0.57 * reach)
	joints.ArmL.rotation.z = -0.21 + 0.45 * reach
	_flutter(0.09 * reach, 0.11 * reach)

func pose_snap(progress: float) -> void:
	var raise := smoothstep(0.0, 0.38, progress) * (1.0 - smoothstep(0.62, 1.0, progress))
	joints.ArmL.rotation = Vector3(-1.64 * raise, 0.0, -0.21 - 0.41 * raise)
	joints.ArmR.rotation = Vector3(-1.64 * raise, 0.0, 0.21 + 0.41 * raise)
	joints.Head.rotation.x = -0.14 + 0.21 * raise
	joints.Body.rotation.x = 0.15 * raise
	if not is_instance_valid(_hand_camera):
		_build_camera_prop()
	# 随双手举起相机。镜头朝模型局部 +Z，随玩家转向，不跟随观察镜头。
	_hand_camera.visible = raise > 0.35
	_hand_camera.position = Vector3(0, 0.31, 0) + Vector3.DOWN.rotated(Vector3.RIGHT, -1.64 * raise) * 0.505
	_hand_camera.scale = Vector3.ONE * maxf(0.01, smoothstep(0.35, 0.65, raise))

func _build_camera_prop() -> void:
	_hand_camera = Node3D.new()
	_hand_camera.name = "SurveyCamera"
	joints.Body.add_child(_hand_camera)
	box(_hand_camera, Vector3(0.325, 0.175, 0.115), Color("#174356"), Vector3.ZERO)
	box(_hand_camera, Vector3(0.083, 0.04, 0.064), Color("#ffce70"), Vector3(-0.09, 0.094, 0.0))
	for i in 2:
		var lens := CylinderMesh.new()
		lens.radial_segments = 12
		lens.top_radius = 0.071 if i == 0 else 0.052
		lens.bottom_radius = lens.top_radius
		lens.height = 0.048
		var tint := Color("#ffce70") if i == 0 else Color("#65edff")
		solid(_hand_camera, lens, tint, Vector3(0, 0, 0.078 + i * 0.016)).rotation.x = PI * 0.5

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
				var origin := robot.position
				var land := at(leap)
				var arc := func(t: float):
					robot.position = origin.lerp(land, t) + Vector3.UP * (1.56 * t * (1.0 - t))
				tween.tween_method(arc, 0.0, 1.0, MOVE_SECONDS * 1.5)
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
