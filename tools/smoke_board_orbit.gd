extends SceneTree

## 在闯关页投递鼠标和触摸事件，-- --all 可扩展到全部 920 关的镜头取景。
const MAIN := preload("res://Main.tscn")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Islands := preload("res://scripts/sky_islands.gd")
const Xiaoya := preload("res://assets/characters/xiaoya/xiaoya.glb")
var game
var failures := 0
var visited := 0

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, detail: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", detail)
	return ok

func settle() -> void:
	for frame in 3:
		await process_frame

func mouse(point: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	event.position = point
	event.global_position = point
	root.push_input(event, true)

func finger(point: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = point
	root.push_input(event, true)

func slide(point: Vector2, delta: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = delta
	root.push_input(event, true)

func drag(start: Vector2, delta: Vector2, touch := false) -> void:
	if touch:
		finger(start, true)
	else:
		mouse(start, true)
	var step := delta / 5.0
	for i in range(1, 6):
		var point := start + step * i
		if touch:
			slide(point, step)
		else:
			var motion := InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			motion.position = point
			motion.global_position = point
			motion.relative = step
			root.push_input(motion, true)
		await process_frame
	if touch:
		finger(start + delta, false)
	else:
		mouse(start + delta, false)
	await settle()

func click(id: String) -> void:
	var item := game.find_child(id, true, false) as Button
	if not check(item != null and item.is_visible_in_tree() and not item.disabled, "找不到按钮 " + id):
		return
	var point := item.get_global_rect().get_center()
	check(root.get_visible_rect().has_point(point), "按钮超出窗口 " + id)
	mouse(point, true)
	mouse(point, false)
	await settle()

func yaw(camera: Camera3D) -> float:
	var axis := camera.global_basis.z
	return atan2(axis.x, axis.z)

func controls() -> void:
	game.open_level(0)
	await settle()
	var frame := game.find_child("BoardView", true, false) as SubViewportContainer
	if not check(frame != null and frame.is_visible_in_tree(), "显示 3D 闯关视图"):
		return
	var center := frame.get_global_rect().get_center()
	var board = game.board
	var camera: Camera3D = board.camera
	var initial := camera.global_basis
	var initial_yaw := yaw(camera)
	var width := frame.size.x
	await click("ExpandBoard")
	check(frame.size.x > width * 1.5 and not game.editor.is_visible_in_tree(), "展开闯关场景")
	in_frame(board, "展开后")
	await click("ExpandBoard")
	check(is_equal_approx(frame.size.x, width) and game.editor.is_visible_in_tree(), "收起后恢复编辑器")
	await drag(center, Vector2(95, 0))
	check(absf(angle_difference(initial_yaw, yaw(camera))) > 0.2, "鼠标水平环绕")
	var tilt := camera.global_basis.z.y
	await drag(center, Vector2(0, 52))
	check(absf(camera.global_basis.z.y - tilt) > 0.03, "鼠标上下俯仰")
	var before := yaw(camera)
	await drag(center, Vector2(-86, 0), true)
	check(absf(angle_difference(before, yaw(camera))) > 0.2, "单指环绕")
	mouse(center, true, MOUSE_BUTTON_WHEEL_UP)
	mouse(center, false, MOUSE_BUTTON_WHEEL_UP)
	await settle()
	check(board.zoom_factor < 1.0, "鼠标滚轮放大")
	var zoom: float = board.zoom_factor
	await click("ZoomOut")
	check(board.zoom_factor > zoom, "缩小按钮")
	zoom = board.zoom_factor
	await click("ZoomIn")
	check(board.zoom_factor < zoom, "放大按钮")
	mouse(center, true, MOUSE_BUTTON_RIGHT)
	var pan := InputEventMouseMotion.new()
	pan.position = center + Vector2(19, 15)
	pan.global_position = pan.position
	pan.relative = pan.position - center
	pan.button_mask = MOUSE_BUTTON_MASK_RIGHT
	root.push_input(pan, true)
	mouse(pan.position, false, MOUSE_BUTTON_RIGHT)
	check(not board.framing.is_zero_approx(), "右键拖动放大后的场景")
	await click("CameraReset")
	check(initial.is_equal_approx(camera.global_basis) and is_equal_approx(board.zoom_factor, 1)
			and board.framing.is_zero_approx(), "恢复初始镜头")
	await click("GridToggle")
	await drag(center, Vector2(70, 42))
	await drag(center, Vector2(-70, 0), true)
	check(game.inspector.visible and initial.is_equal_approx(camera.global_basis), "查看俯视坐标时不能旋转镜头")
	await click("GridToggle")
	finger(center - Vector2(38, 0), true)
	finger(center + Vector2(38, 0), true, 1)
	slide(center + Vector2(68, 0), Vector2(30, 0), 1)
	finger(center + Vector2(68, 0), false, 1)
	finger(center - Vector2(38, 0), false)
	await settle()
	check(board.zoom_factor < 1.0 and initial.is_equal_approx(camera.global_basis), "双指分开放大且不旋转")
	var framing: Vector2 = board.framing
	check(not framing.is_zero_approx(), "双指缩放保持手指下方的地图位置")
	await drag(center, Vector2(83, 38))
	var angle := camera.global_basis
	zoom = board.zoom_factor
	game.editor.text = "coder.forward(4)"
	await game.run_program()
	check(game.has_node("SuccessOverlay") and game.board.robot_position == game.active_level.goal,
			"改变镜头后仍能向东前进四步到达信标")
	check(game.board.camera.global_basis.is_equal_approx(angle) and is_equal_approx(game.board.zoom_factor, zoom)
			and game.board.framing.is_equal_approx(framing), "运行程序保留视角、平移和缩放")

func in_frame(board, context: String) -> bool:
	var camera: Camera3D = board.camera
	var bounds := camera.get_viewport().get_visible_rect()
	for cell: Vector2i in board.tiles:
		var point: Vector3 = board.at(cell)
		var depth := -camera.to_local(point).z
		if depth < camera.near or depth > camera.far or not bounds.has_point(camera.unproject_position(point)):
			return check(false, "%s 格子 %s 超出镜头范围" % [context, cell])
	return true

func matches_theme(board, chapter: int) -> bool:
	# 对照选章页的共享模型，避免线路正确但误用了其他章的地标。
	if not board.has_node("SeedSpirit") or not board.has_node("BoardTerrain"):
		return false
	var island := Islands.build(chapter) as MeshInstance3D
	var landmark := island.mesh
	island.free()
	for item: MeshInstance3D in board.find_children("*", "MeshInstance3D", true, false):
		if item.mesh == landmark and item.is_visible_in_tree():
			return board.doll.scene_file_path == Xiaoya.resource_path
	return false

func sweep(chapter: int, number: int) -> void:
	game.open_level(Catalog.level_id(number, chapter))
	await settle()
	var board = game.board
	var context := "第 %d 章第 %d 关" % [chapter + 1, number]
	var camera: Camera3D = board.camera
	check(matches_theme(board, chapter), context + " 复用选章小芽模型与本章地标")
	check(camera.is_current() and board.tiles.has(board.start_cell) and board.tiles.has(game.active_level.goal),
			context + " 镜头与起终点")
	var initial := camera.global_basis
	var start: Vector2i = board.robot_position
	var pose: Transform3D = board.robot.global_transform
	var heading: int = board.heading
	if not in_frame(board, context):
		return
	# 直接测量相机朝向的累计转角，避免欧拉角跨过 ±π 造成误判。
	var turned := 0.0
	for i in 40:
		var old := yaw(camera)
		board.orbit(40.0, 0.0)
		turned += angle_difference(old, yaw(camera))
		if not in_frame(board, context):
			return
	check(absf(turned) >= TAU * 2, context + " 可连续环绕两圈")
	for vertical in [1600.0, -1600.0]:
		board.orbit(0.0, vertical)
		var pitch := rad_to_deg(asin(camera.global_basis.z.y))
		var limit := 79.0 if vertical > 0 else 16.0
		check(absf(pitch - limit) < 0.1, context + " 俯仰限位，不能翻转或穿地")
		in_frame(board, context)
	board.reset_camera()
	check(initial.is_equal_approx(camera.global_basis), context + " 镜头归位")
	check(board.robot_position == start and board.heading == heading and board.robot.global_transform.is_equal_approx(pose),
			context + " 环绕不移动角色或改变朝向")
	visited += 1

func test() -> void:
	var save := OS.get_temp_dir().path_join("orbit-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	game = MAIN.instantiate()
	game.save_path = save
	root.add_child(game)
	await settle()
	game.demonstration = true
	var full := "--all" in OS.get_cmdline_user_args()
	for chapter in Catalog.CHAPTER_COUNT:
		if failures:
			break
		root.size = Vector2i(1366, 768) if chapter % 2 else Vector2i(1280, 800)
		var count := Catalog.chapter_level_count(chapter)
		for number in range(1, count + 1):
			if full or number == 1 or number == count:
				await sweep(chapter, number)
	check(visited == (920 if full else Catalog.CHAPTER_COUNT * 2), "完成全部镜头采样")
	root.size = Vector2i(1280, 800)
	await controls()
	game.queue_free()
	await settle()
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(save)
	print("闯关镜头、触摸与鼠标操作，验证 %d 关，失败 %d" % [visited, failures])
	quit(1 if failures else 0)
