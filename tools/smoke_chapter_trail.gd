extends SceneTree

## 在实际选关页点击所有站点，检查地图、输入、分页和关号映射。
const MAIN := preload("res://Main.tscn")
const Catalog := preload("res://scripts/ice_chapter.gd")
const PAGE_SIZE := 5
var game
var failures := 0
var visited: Dictionary[int, bool] = {}

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, why: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", why)
	return ok

func button(key: String) -> Button:
	return game.find_child(key, true, false) as Button

func center(key: String) -> Vector2:
	var item := button(key)
	if not check(item != null and item.is_visible_in_tree(), "找不到入口 " + key):
		return Vector2(-1, -1)
	var point := item.get_global_rect().get_center()
	check(root.get_visible_rect().has_point(point), "%s 位置超窗 %s" % [key, point])
	return point

func contact(point: Vector2, down: bool, touch := false) -> void:
	if touch:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = down
		root.push_input(event, true)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		root.push_input(event, true)

func click(key: String) -> void:
	var point := center(key)
	contact(point, true)
	contact(point, false)
	await process_frame

func swipe(origin: Vector2, distance: float, touch := false) -> void:
	var step := Vector2(distance / 4, 0)
	contact(origin, true, touch)
	for i in range(1, 5):
		if touch:
			var drag := InputEventScreenDrag.new()
			drag.position = origin + step * i
			drag.relative = step
			root.push_input(drag, true)
		else:
			var move := InputEventMouseMotion.new()
			move.position = origin + step * i
			move.global_position = move.position
			move.relative = step
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move, true)
		await process_frame
	contact(origin + step * 4, false, touch)
	await create_timer(0.55).timeout

func check_gestures() -> void:
	game.open_chapter(0)
	await process_frame
	if not check(game.has_node("ChapterTrail"), "进入 3D 选关页"):
		return
	check(button("Level7") != null and button("Level7").disabled, "新存档仅开放首关")
	await click("Level7")
	if not check(game.has_node("ChapterTrail"), "锁定关卡不能进入"):
		return
	await swipe(center("Level0"), 26)
	if not check(button("Level0") != null, "短拖不会选关或翻页"):
		return
	await swipe(root.get_visible_rect().get_center(), -260)
	check(button("Level11") != null and button("Level11").disabled, "鼠标跨小节且不解锁")
	await swipe(root.get_visible_rect().get_center(), 260, true)
	check(button("Level0") != null, "触摸向右回到首关")
	await click("Section2")
	await create_timer(0.55).timeout
	check(button("Level16") != null, "切到载具移动")
	await click("PreviousLevels")
	await create_timer(0.55).timeout
	check(button("Level11") != null, "上一页回到转向练习")
	await click("Continue")
	check(button("Level0") != null and not button("Level0").disabled, "从锁定路线返回首个未完成关卡")
	await click("BackToMap")
	check(game.has_node("SkyRoute"), "返回浮岛航线")

func visit_chapter(chapter: int) -> void:
	game.open_chapter(chapter)
	await create_timer(0.55).timeout
	var trail = game.get_node_or_null("ChapterTrail")
	if not check(trail != null, "缺少选关页"):
		return
	var view := trail.get_node("Stage/View") as SubViewportContainer
	var world := view.get_node("Viewport/World") as Node3D
	var camera := world.get_viewport().get_camera_3d()
	if not check(camera != null, "第 %d 章缺少三维相机" % (chapter + 1)):
		return
	# 只替换进入编辑器的接收端，保留按钮命中和关号分发。末关恢复完整跳转。
	var requests: Array[int] = []
	var record := func(id: int): requests.append(id)
	trail.level_requested.disconnect(game.open_level)
	trail.level_requested.connect(record)
	var number := 1
	var total := Catalog.chapter_level_count(chapter)
	for amount: int in Catalog.chapter_counts(chapter):
		var end := number + amount
		while number < end:
			if number > 1:
				await click("NextLevels")
				await create_timer(0.55).timeout
			var page_end := mini(number + PAGE_SIZE, end)
			var context := "第 %d 章第 %d 关" % [chapter + 1, number]
			var previous := button("PreviousLevels")
			var following := button("NextLevels")
			check(previous != null and previous.disabled == (number == 1), context + " 上一页状态")
			check(following != null and following.disabled == (page_end > total), context + " 下一页状态")
			while number < page_end:
				var id := Catalog.level_id(number, chapter)
				var key := "Level%d" % id
				var item := button(key)
				if not check(item != null and not item.disabled, "演示入口不可用 " + key):
					return
				var reward := Catalog.is_reward(number, chapter)
				check(item.has_node("Reward") == reward and ("奖励关" in item.accessibility_name) == reward,
					"奖励关标签与目录不一致 " + key)
				var island := world.find_child("TrailIsland%02d" % number, true, false) as MeshInstance3D
				if not check(island != null and island.is_visible_in_tree() and island.mesh != null
						and island.mesh.get_aabb().has_volume(), "缺少立体浮岛 " + key):
					return
				var point := view.get_global_transform() * camera.unproject_position(island.global_position)
				check(item.get_global_rect().has_point(point), "关卡入口与岛屿投影错位 " + key)
				requests.clear()
				await click(key)
				if not check(requests == [id] and not visited.has(id), "命中 %s 实际 %s" % [key, requests]):
					return
				visited[id] = true
				number += 1
	trail.level_requested.disconnect(record)
	trail.level_requested.connect(game.open_level)
	var last := Catalog.level_id(total, chapter)
	await click("Level%d" % last)
	if check(is_instance_valid(game.board) and game.level_index == last, "末关进入棋盘 %d" % last):
		await process_frame
		await click("BackToChapter")
		check(button("Level%d" % last) != null, "从第 %d 章末关返回原页" % (chapter + 1))

func test() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	var save := OS.get_temp_dir().path_join("chapter-trail-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	game = MAIN.instantiate()
	game.save_path = save
	root.add_child(game)
	await process_frame
	await check_gestures()
	game.demonstration = true
	for chapter in Catalog.CHAPTER_COUNT:
		if failures:
			break
		root.size = Vector2i(900, 620) if chapter % 2 else Vector2i(1366, 768)
		await visit_chapter(chapter)
	check(visited.size() == 920, "920 个关卡入口应各命中一次")
	check(game.mode_wins(game.course) == 0, "浏览和演示不写入通关进度")
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(save)
	print("3D 选关路线，命中 %d 个唯一关卡入口，失败 %d" % [visited.size(), failures])
	quit(1 if failures else 0)
