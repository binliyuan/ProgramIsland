extends SceneTree

## 在真实的 3D 投影位置测试鼠标点按、拖动和触屏滑动。
enum Pointer { MOUSE, TOUCH, TOUCH_WITH_MOUSE }
enum Swipe { NORMAL, TITLE, CANCEL, RETURN_TO_START, SECOND_FINGER }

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

func touch_at(point: Vector2, down: bool, index := 0, canceled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.canceled = canceled
	touch.position = point
	root.push_input(touch, true)

func press_at(point: Vector2, down: bool, pointer: Pointer) -> void:
	if pointer != Pointer.MOUSE:
		touch_at(point, down)
	if pointer != Pointer.TOUCH:
		var mouse := InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION if pointer == Pointer.TOUCH_WITH_MOUSE else 0
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed = down
		mouse.position = point
		mouse.global_position = point
		root.push_input(mouse, true)

func click_at(point: Vector2, pointer := Pointer.MOUSE) -> void:
	press_at(point, true, pointer)
	press_at(point, false, pointer)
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
	# 等翻页缓动结束后再检查浮岛上的入口。
	await create_timer(0.5).timeout
	check_page(expected)

func swipe(pointer: Pointer, offset: Vector2, expected: int, variant := Swipe.NORMAL) -> void:
	var view := route()
	if view == null:
		return
	var before := view.first
	var index := before + 1
	var origin := island_point(view, index)
	if variant == Swipe.TITLE:
		var tag := view.markers[index].get_node("Tag") as Control
		origin = tag.get_global_rect().get_center()
	var description := "%s %s %s" % [Pointer.keys()[pointer], Swipe.keys()[variant], offset]
	press_at(origin, true, pointer)
	var step := offset / 5
	for i in range(1, 6):
		var point := origin + step * i
		if pointer != Pointer.MOUSE:
			var drag := InputEventScreenDrag.new()
			drag.position = point
			drag.relative = step
			root.push_input(drag, true)
		if pointer != Pointer.TOUCH:
			var motion := InputEventMouseMotion.new()
			motion.device = InputEvent.DEVICE_ID_EMULATION if pointer == Pointer.TOUCH_WITH_MOUSE else 0
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			motion.position = point
			motion.global_position = point
			motion.relative = step
			root.push_input(motion, true)
		await process_frame
	var should_follow := expected != before or variant in [Swipe.CANCEL, Swipe.RETURN_TO_START]
	if should_follow and is_instance_valid(view) and view.first == before:
		var travel := island_point(view, index).x - origin.x
		check(travel * signf(offset.x) > 20.0, description + " 松开前浮岛跟随拖动")
	if variant == Swipe.SECOND_FINGER:
		touch_at(origin, true, 1)
		touch_at(origin, false, 1)
	if variant == Swipe.CANCEL:
		touch_at(origin + offset, false, 0, true)
	else:
		press_at(origin if variant == Swipe.RETURN_TO_START else origin + offset, false, pointer)
	await create_timer(0.55).timeout
	if not check(route() != null, description + " 从浮岛起拖不进入关卡"):
		return
	if not check(route().first == expected,
			"%s 应停在第 %d 章，实际为第 %d 章" % [description, expected + 1, route().first + 1]):
		return
	check_page(expected)
	if expected == before:
		var travel := island_point(route(), index).x - origin.x
		check(absf(travel) < 18.0, description + " 回到原位")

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

func reverse_keys() -> void:
	# 同一帧内反向时，上一段缓动不能让画面落在下一站。
	for key in [KEY_RIGHT, KEY_LEFT]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		root.push_input(event, true)
		check(route().first == (1 if key == KEY_RIGHT else 0), "方向键翻页")
	await create_timer(0.5).timeout
	check_page(0)

func visit(index: int, pointer := Pointer.MOUSE) -> void:
	var view := route()
	var name := Catalog.chapter_title(index)
	if not check(view != null and view.world.islands.has(index), name + " 不在当前航线上"):
		return
	await click_at(island_point(view, index), pointer)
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
	await swipe(Pointer.MOUSE, Vector2(-150, 5), 1)
	await swipe(Pointer.MOUSE, Vector2(145, 0), 0, Swipe.TITLE)
	await swipe(Pointer.MOUSE, Vector2(150, 0), 0)
	await swipe(Pointer.MOUSE, Vector2(-28, 0), 0)
	await swipe(Pointer.MOUSE, Vector2(-150, 0), 0, Swipe.RETURN_TO_START)
	await swipe(Pointer.TOUCH, Vector2(-150, 0), 0, Swipe.CANCEL)
	await swipe(Pointer.TOUCH, Vector2(-150, 0), 1, Swipe.SECOND_FINGER)
	await swipe(Pointer.TOUCH, Vector2(-80, 140), 1)
	await swipe(Pointer.TOUCH, Vector2(150, 0), 0)
	# 同一手势附带系统模拟鼠标事件也只能翻一站。
	await swipe(Pointer.TOUCH_WITH_MOUSE, Vector2(-26, 2), 0)
	await swipe(Pointer.TOUCH_WITH_MOUSE, Vector2(-150, 0), 1, Swipe.TITLE)
	await swipe(Pointer.TOUCH_WITH_MOUSE, Vector2(150, 0), 0)
	if not check_page(0):
		return
	await reverse_keys()
	# 先尝试越过首尾，再逐页返回起点。
	await move_page(-1, 0)
	for page in range(1, LAST_DAY + 1):
		await move_page(1, page)
	await move_page(1, LAST_DAY)
	await swipe(Pointer.TOUCH, Vector2(-150, 0), LAST_DAY)
	for page in range(LAST_DAY - 1, -1, -1):
		await move_page(-1, page)
	for index in Catalog.FIRST_AI:
		if failures:
			return
		await visit(index, Pointer.TOUCH_WITH_MOUSE if index == 0 else Pointer.MOUSE)
	await click("CourseToggle")
	if not check_page(Catalog.FIRST_AI):
		return
	# 在不同的视口比例下验证缩放、留白偏移和 AI 航线。
	root.size = Vector2i(900, 620)
	await settle()
	await swipe(Pointer.MOUSE, Vector2(-130, 0), Catalog.FIRST_AI)
	await swipe(Pointer.TOUCH, Vector2(130, 0), Catalog.FIRST_AI)
	if not check_page(Catalog.FIRST_AI):
		return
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
		await swipe(Pointer.TOUCH, Vector2(-130, 4), 1)
		await swipe(Pointer.MOUSE, Vector2(130, 0), 0)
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
	print("3D 航线、模型、鼠标拖动、触屏滑动和投影点选检查结束，访问 %d 章，失败 %d" % [visited, failures])
	quit(1 if failures else 0)
