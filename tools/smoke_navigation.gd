extends SceneTree

## 走玩家可见路径，验证鼠标命中、未完成关限制、旧存档兼容和低分重试。
const Catalog := preload("res://scripts/ice_chapter.gd")
const MAIN := preload("res://Main.tscn")
var failures := 0
var game
var save_path := OS.get_temp_dir().path_join("island-nav-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", why)

func settle() -> void:
	for frame in 3:
		await process_frame

func click(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		check(false, "目标控件不可见")
		return
	var point := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await settle()

func find(target: String) -> Control:
	return game.find_child(target, true, false)

func test() -> void:
	Engine.time_scale = 40
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	game = MAIN.instantiate()
	game.save_path = save_path
	root.add_child(game)
	await settle()
	await click(game.get_child(0).adventure)
	await click(find("Chapter0"))
	check(find("Level0") != null and find("Level7").disabled, "旧编号与新手顺序")
	await click(find("Level0"))
	if not is_instance_valid(game.editor):
		check(false, "进入编辑器")
		quit(1)
		return
	await click(find("GridToggle"))
	check(game.inspector.visible and game.inspector.board == game.board, "俯视坐标视图")
	game.reset_run()
	check(game.inspector.board == game.board, "重置后更新地图")
	await click(find("GridToggle"))
	game.editor.text = "coder.forward(4)"
	await click(game.run_button)
	for i in 30:
		if game.has_node("SuccessOverlay"):
			break
		await process_frame
	check(game.has_node("SuccessOverlay"), "点击运行与结算")
	game.get_node("SuccessOverlay").next_requested.emit()
	await settle()
	check(game.level_index == 7 and game.completed_by_mode[1] == [0], "下一关跳转")
	await click(find("BackToChapter"))
	check(not find("Level7").disabled and find("Level8").disabled, "过关解锁")
	await click(find("Section1"))
	check(find("Level11").disabled, "小节浏览不提前解锁")
	await click(find("BackToMap"))
	await click(find("CourseToggle"))
	await click(find("Chapter11"))
	await click(find("Level1101"))
	check(game.active_level.has("model_name"), "AI 入口")
	game.insert_snippet("car0.forward(3)")
	check(game.editor.text.ends_with("car0.forward(3)\ncar0.callModel('Reef_01')"), "插入顺序")
	await game.run_program()
	await settle()
	check(game.has_node("TrainingLab") and not game.completed_by_mode[1].has(1101), "训练前拦截")
	game.open_level(0)
	game.editor.text = "left()\nright()\nmove()\nmove()\nmove()\nmove()"
	await game.run_program()
	check(game.energy_by_mode[1][0] == 300, "低分不覆盖历史最高")
	game.open_level(7)
	game.editor.text = "left()\nright()\ncoder.forward(2)\nright()\ncoder.forward(2)"
	await game.run_program()
	check(game.energy_by_mode[1].get(7, 0) == 100, "不继承上一关的三星")
	var reward := Catalog.level_id(10, 0)
	game.open_level(reward)
	check(game.run_metrics.text.count("/") == 1, "奖励关仅任务显示完成目标")
	game.editor.text = "coder.backward(1)\nleft()\nmove()"
	await game.run_program()
	check(game.has_node("FailureOverlay") and not game.completed_by_mode[1].has(reward)
		and not game.energy_by_mode[1].has(reward), "奖励关跳过路标不能得分")
	game.open_level(reward)
	game.editor.text = "left()\nright()\n" + game.active_level.source
	await game.run_program()
	check(game.has_node("SuccessOverlay") and game.task_progress.y > game.active_level.step_target
		and game.editor.get_line_count() > game.active_level.code_target, "奖励关超出两项目标仍可完成任务")
	game.load_progress()
	check(game.energy_by_mode[1].get(reward) == 300 and game.energy_by_mode[1].get(7) == 100,
		"读档后奖励关得满分，普通关按原规则计分")
	game.open_level(Catalog.level_id(11, 1))
	game.editor.text = "move()"
	await game.run_program()
	check(game.has_node("FailureOverlay"), "环线路标不能跳过")
	game.open_level(201)
	await settle()
	check(game.editor.get_selected_text() == "___", "自动定位填空")
	game.editor.text = "move()"
	game.show_ice_chapter()
	game.open_level(201)
	check(game.editor.text == "move()", "返回后保留草稿")
	game.editor.text = "for i in range(100):\n    right()"
	game.run_program()
	game.reset_run()
	await settle()
	check(not game.has_node("FailureOverlay") and game.editor.editable, "重置可中断回放")
	for id in [0, 201, 1080, 1320]:
		game.open_level(id)
		await settle()
		check(game.root_box.size.x <= 1234 and game.root_box.size.y <= 754, "窗口溢出 %d %s" % [id, game.root_box.size])
	# 三套课程都要能切到 AI，并且演示不能覆盖未完成的个人程序或进度。
	game.show_map()
	await settle()
	var previous := FileAccess.get_file_as_bytes(save_path)
	await click(find("Demonstration"))
	check(game.demonstration, "全关演示入口")
	for mode in [0, 1, 2]:
		game.switch_course(mode)
		if game.chapter_slide != Catalog.FIRST_AI:
			await settle()
			await click(find("CourseToggle"))
		check(game.course == mode and game.mode_total(mode) == 900, "切换 AI 不能改变模式")
		await settle()
		await click(find("Chapter13"))
		await click(find("Section3"))
		check(not find("Level1320").disabled, "演示允许选择末关")
		await click(find("Level1320"))
		check(game.course == mode and game.level_index == 1320, "AI 选关")
		await game.run_program()
		check(game.has_node("SuccessOverlay") and game.board.gems.is_empty(), "演示执行 %d" % mode)
		check(not game.completed_by_mode[mode].has(1320) and game.model_accuracy.is_empty(), "演示不修改个人数据")
		game.open_level(1079)
		await settle()
		check(game.root_box.size.x <= 1234 and game.root_box.size.y <= 754, "长程序溢出 %d %s" % [mode, game.root_box.size])
		game.run_program()
		game.toggle_pause()
		for frame in 5:
			await process_frame
		check(game.paused and not game.board.is_acting and game.execution_log.size() == 1, "暂停")
		await click(game.step_button)
		await settle()
		check(game.paused and game.execution_log.size() == 2, "单步只能执行一个动作")
		game.toggle_pause()
		for frame in 200:
			if game.has_node("SuccessOverlay") or game.has_node("FailureOverlay"):
				break
			await process_frame
		check(game.has_node("SuccessOverlay"), "继续回放")
		game.show_map()
		await settle()
	check(FileAccess.get_file_as_bytes(save_path) == previous, "演示不写存档")
	await click(find("Demonstration"))
	check(not game.demonstration, "退出演示")
	game.switch_course(1)
	game.open_level(0)
	game.editor.text = "print(get_orientation())\ncoder.forward(4)"
	await game.run_program()
	check("east" in game.terminal.text, "输出回显")
	game.queue_free()
	await settle()
	var legacy := ConfigFile.new()
	legacy.set_value("journey", "course", 1)
	legacy.set_value("journey", "python_completed", [0, 1, 106, 121, 140, 222])
	legacy.set_value("journey", "stars", {0: 3, 106: 2, 121: 1, 140: 1, 222: 3})
	legacy.save(save_path)
	game = MAIN.instantiate()
	game.save_path = save_path
	root.add_child(game)
	await settle()
	check(game.mode_wins(1) == 4 and "7/2940" in game.progress_text(), "旧存档迁移，独立练习不计入总数")
	check(game.energy_by_mode[1].get(140) == 100, "旧档已过的奖励关不自动补分")
	check(game.chapter_completed(2) == 0 and game.energy_by_mode[1].get(222) == 300, "加练保留旧成绩且不计入主线")
	game.open_chapter(2)
	await settle()
	check("1/20" in find("Section4").text, "加练单独统计")
	await click(find("Section4"))
	check(find("Level221") != null and not find("Level221").disabled, "加练可独立选择")
	await click(find("Level221"))
	check(game.level_index == 221 and game.active_level.local_number == 1, "加练首题")
	game.next_button.pressed.emit()
	await settle()
	check(game.level_index == 222 and "潮尺校准" in game.active_level.name, "加练沿用原题")
	game.open_level(240)
	game.next_button.pressed.emit()
	await settle()
	check(find("Level240") != null, "加练结束后回到原页")
	game.completed_by_mode[1].append_array(range(201, 220))
	game.open_level(220)
	game.editor.text = game.active_level.source
	await game.run_program()
	check(game.chapter_completed(2) == 20 and game.next_chapter_level(2) == 21, "主线不等待加练")
	game.next_button.pressed.emit()
	await settle()
	check(game.level_index == 241 and game.active_level.local_number == 1 and game.active_level.section == 1, "首节末关进入第二节")
	await click(find("BackToChapter"))
	check(find("Level241") != null and not find("Level241").disabled and find("Level242").disabled, "第二节按新顺序解锁")
	game.open_level(106)
	game.editor.text = game.active_level.source
	await game.run_program()
	game.next_button.pressed.emit()
	await settle()
	check(game.level_index == 101, "断档回到本章最早未完成关")
	check(Catalog.level_number(106) == 21 and Catalog.level_number(121) == 41 and Catalog.level_number(140) == 60, "老关编号")
	game.queue_free()
	await settle()
	DirAccess.remove_absolute(save_path)
	print("选关、编辑、通关、旧存档检查结束，失败 %d" % failures)
	quit(1 if failures else 0)
