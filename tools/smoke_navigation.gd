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
	game.queue_free()
	await settle()
	var legacy := ConfigFile.new()
	legacy.set_value("journey", "course", 1)
	legacy.set_value("journey", "python_completed", [0, 1, 106, 121, 140])
	legacy.set_value("journey", "stars", {0: 3, 106: 2, 121: 1, 140: 1})
	legacy.save(save_path)
	game = MAIN.instantiate()
	game.save_path = save_path
	root.add_child(game)
	await settle()
	check(game.mode_wins(1) == 4 and "7/3000" in game.progress_text(), "旧存档迁移，独立练习不计入总数")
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
