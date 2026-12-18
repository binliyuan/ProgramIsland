extends SceneTree

## 用鼠标点击真实的 3D 投影位置。头像、浮岛和课程进度都从主场景创建。
const MAIN := preload("res://Main.tscn")
const SkyRoute := preload("res://scripts/sky_route.gd")
const World := preload("res://scripts/route_world.gd")
const Catalog := preload("res://scripts/ice_chapter.gd")
const LAST_DAY := Catalog.FIRST_AI - 4
var game
var failures := 0
var visited := 0

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, why: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", why)
	return ok

func settle() -> void:
	for frame in 3:
		await process_frame

func click_at(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await settle()

func click(id: String) -> void:
	var target := game.find_child(id, true, false) as Button
	if not check(target != null and target.is_visible_in_tree(), "找不到按钮 " + id):
		return
	var point := target.get_global_rect().get_center()
	if check(root.get_visible_rect().has_point(point), "按钮超出窗口 " + id):
		await click_at(point)

func has_geometry(node: Node3D) -> bool:
	if not is_instance_valid(node) or not node.is_visible_in_tree():
		return false
	if node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0:
		if node.mesh.get_aabb().has_volume():
			return true
	for child in node.get_children():
		if child is Node3D and has_geometry(child):
			return true
	return false

func route() -> SkyRoute:
	return game.get_node_or_null("SkyRoute") as SkyRoute

func island_point(view: SkyRoute, index: int) -> Vector2:
	var camera := view.world.camera
	var island := view.world.islands[index]
	check(not camera.is_position_behind(island.global_position), "浮岛位于镜头后方")
	var projected := camera.unproject_position(island.global_position)
	return view.get_node("Stage/View").get_global_transform() * projected

func check_page(first: int) -> bool:
	var view := route()
	if not check(view != null and view.world is World, "进入 3D 航线场景"):
		return false
	var world := view.world
	var night := first == Catalog.FIRST_AI
	var count := Catalog.CHAPTER_COUNT - first if night else 4
	check(view.first == first and game.chapter_slide == first, "首页章号与主场景同步")
	check(view.night == night and world.night == night, "昼夜场景同步")
	check(world.camera.is_current(), "浮岛相机已启用")
	check(world.islands.size() == count and view.markers.size() == count, "可见浮岛与入口数量")
	if not night:
		check(view.previous.disabled == (first == 0), "上一站的边界状态")
		check(view.following.disabled == (first == LAST_DAY), "下一站的边界状态")
	for index in range(first, first + count):
		var marker := game.find_child("Chapter%d" % index, true, false) as Button
		var name := Catalog.chapter_title(index)
		if not check(world.islands.has(index) and marker != null, name + " 缺少浮岛或入口"):
			continue
		check(has_geometry(world.islands[index]), name + " 网格未加载")
		check(marker.is_visible_in_tree() and not marker.disabled, name + " 入口不可用")
		var point := island_point(view, index)
		check(root.get_visible_rect().has_point(point), name + " 投影超出窗口")
		check(marker.get_global_rect().has_point(point), name + " 投影和入口错位")
	return failures == 0

func move_page(direction: int, expected: int) -> void:
	await click("NextIslands" if direction > 0 else "PreviousIslands")
	# 翻页缓动 0.42 秒，等待结束后再检查浮岛上的入口。
	await create_timer(0.5).timeout
	check_page(expected)

func check_guide(view: SkyRoute) -> void:
	var world := view.world
	var target := world.islands.keys().back() as int
	var point := island_point(view, target)
	var from := world.camera.unproject_position(world.spirit.global_position)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await create_timer(0.6).timeout
	var to := world.camera.unproject_position(world.spirit.global_position)
	var island := world.projected(target)
	check(world.focus == target and to.distance_to(island) < from.distance_to(island),
		"悬停在浮岛上时精灵飞向目标")

func visit(index: int) -> void:
	var view := route()
	var name := Catalog.chapter_title(index)
	if not check(view != null and view.world.islands.has(index), name + " 不在当前航线上"):
		return
	await click_at(island_point(view, index))
	var first_id := Catalog.level_id(1, index)
	var level := game.find_child("Level%d" % first_id, true, false) as Button
	if not check(game.chapter == index and level != null and level.is_visible_in_tree() and not level.disabled,
			name + " 未进入正确章节"):
		return
	visited += 1
	await click("BackToMap")
	var page := Catalog.FIRST_AI if index >= Catalog.FIRST_AI else clampi(index - 1, 0, LAST_DAY)
	check_page(page)

func walk() -> void:
	await click("Guest")
	if not check_page(0):
		return
	var world := route().world
	check(has_geometry(world.get_node_or_null("Xiaoya")), "小芽的 3D 模型")
	if not check(has_geometry(world.get_node_or_null("SeedSpirit")), "种子精灵的 3D 模型"):
		return
	await click("Greet")
	check(world.wave_time < 0.3, "点击小芽打招呼")
	await check_guide(route())
	# 先尝试越过首尾，再逐页返回起点。
	await move_page(-1, 0)
	for page in range(1, LAST_DAY + 1):
		await move_page(1, page)
	await move_page(1, LAST_DAY)
	for page in range(LAST_DAY - 1, -1, -1):
		await move_page(-1, page)
	for index in Catalog.FIRST_AI:
		if failures:
			return
		await visit(index)
	await click("CourseToggle")
	if not check_page(Catalog.FIRST_AI):
		return
	# 在不同的视口比例下验证缩放、留白偏移和 AI 航线。
	root.size = Vector2i(900, 620)
	await settle()
	for mode in [0, 2, 1]:
		await click("Course%d" % mode)
		check(game.course == mode, "切换课程 %d" % mode)
		if not check_page(Catalog.FIRST_AI):
			return
	for index in range(Catalog.FIRST_AI, Catalog.CHAPTER_COUNT):
		if failures:
			return
		await visit(index)
	await click("CourseToggle")
	if check_page(0):
		await click("ReturnHome")
		check(route() == null and game.find_child("Guest", true, false) != null, "从地图返回首页")

func test() -> void:
	var guest := OS.get_temp_dir().path_join("sky-route-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	game = MAIN.instantiate()
	game.save_path = guest
	root.add_child(game)
	await settle()
	await walk()
	check(visited == Catalog.CHAPTER_COUNT, "共打开 %d/%d 章" % [visited, Catalog.CHAPTER_COUNT])
	game.queue_free()
	await settle()
	if FileAccess.file_exists(guest):
		DirAccess.remove_absolute(guest)
	print("3D 航线、模型、翻页和投影点选检查结束，访问 %d 章，失败 %d" % [visited, failures])
	quit(1 if failures else 0)
