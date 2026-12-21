extends SceneTree

## 桌面无头回归复用 Android 训练区布局与返回逻辑。软键盘像素高度由测试注入。
const MAIN := preload("res://Main.tscn")
const Catalog := preload("res://scripts/ice_chapter.gd")
var game
var failures := 0
var save_path := OS.get_temp_dir().path_join("sprout-android-%d.cfg" % OS.get_process_id())

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", root.size, " ", game.course, "/", game.level_index, " ", reason)

func settle() -> void:
	for frame in 4:
		await process_frame

func find(id: String) -> Control:
	return game.find_child(id, true, false)

func fits(control: Control) -> void:
	var bounds := control.get_global_rect()
	check(control.is_visible_in_tree() and bounds.has_area() and root.get_visible_rect().grow(1).encloses(bounds),
		"%s 超出屏幕 %s" % [control.name, bounds])

func back() -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func test() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1778, 800)
	game = MAIN.instantiate()
	game.save_path = save_path
	game.android = true
	root.add_child(game)
	await settle()
	var page = game.get_child(0)
	page.gallery.show_preview()
	await back()
	check(not page.gallery.preview.visible, "首页预览返回")
	page.adventure.pressed.emit()
	game.open_level(0)
	await settle()
	check(not quit_on_go_back and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND, "保持横屏展开")
	var code := game.editor as CodeEdit
	code.text = "coder.forward(4)"
	code.select(0, 14, 0, 15)
	find("ExpandEditor").pressed.emit()
	await settle()
	game.mobile_editor.fit_keyboard(410)
	await settle()
	check(code.get_global_rect().end.y <= 390 and code.size.x > 1200, "键盘遮挡代码")
	check(code.get_selected_text() == "4" and not game.run_button.is_visible_in_tree(), "展开后保留选区")
	code.insert_text_at_caret("5")
	await back()
	fits(game.run_button)
	code.undo()
	check(code.text == "coder.forward(4)" and not game.mobile_editor.expanded, "收起键盘并保留撤销")
	game.insert_snippet("left()")
	check(not code.has_focus() and code.text.ends_with("left()"), "点指令卡不打开键盘")
	find("GridToggle").pressed.emit()
	await back()
	check(not game.inspector.visible, "返回 3D 模式")
	find("ExpandBoard").pressed.emit()
	await settle()
	check(not game.tabs.is_visible_in_tree(), "展开棋盘")
	await back()
	fits(code)
	game.show_result_help("提示", "查看提示")
	await settle()
	var dialog := game.get_child(-1) as AcceptDialog
	await back()
	check(not is_instance_valid(dialog) or not dialog.visible, "关闭提示")
	await back()
	check(find("Level0") != null, "训练返回章节")
	await back()
	check(find("Chapter0") != null, "章节返回航线")
	await back()
	check(find("Guest") != null, "航线返回首页")
	var sample := [0, Catalog.level_id(10, 2), Catalog.level_id(1, 10), Catalog.level_id(1, 11)]
	var all_ids := []
	if "--all" in OS.get_cmdline_user_args():
		for ch in Catalog.CHAPTER_COUNT:
			for number in range(1, Catalog.chapter_level_count(ch) + 1):
				all_ids.append(Catalog.level_id(number, ch))
	for dimensions in [Vector2i(1280, 800), Vector2i(1422, 800), Vector2i(1778, 800), Vector2i(1280, 960)]:
		root.size = dimensions
		for mode in 3:
			game.course = mode
			var levels := all_ids if not all_ids.is_empty() and dimensions == Vector2i(1280, 800) else sample
			for id in levels:
				game.open_level(id)
				await settle()
				fits(game.run_button)
				fits(find("BackToChapter"))
				fits(find("ExpandBoard"))
				if mode == 0:
					fits(game.block_list)
				else:
					fits(game.editor)
					fits(find("ExpandEditor"))
					fits(game.terminal)
			print("Android 布局 ", dimensions, " 模式 ", mode, " 已检查 ", levels.size(), " 关")
	game.open_lab()
	await settle()
	await back()
	check(not game.has_node("TrainingLab") and game.editor != null, "退出 AI 实验室")
	game.queue_free()
	await settle()
	for suffix in ["", ".guide.cfg", ".profiles.cfg"]:
		DirAccess.remove_absolute(save_path + suffix)
	print("Android 横屏、输入法、返回和三种课程检查结束，失败 %d" % failures)
	quit(1 if failures else 0)
