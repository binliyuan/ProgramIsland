extends SceneTree

## 用独立的游客存档和本机档案走一遍首页、选章、登录和退出流程。
const MAIN := preload("res://Main.tscn")
const Catalog := preload("res://scripts/ice_chapter.gd")
const Landing := preload("res://scripts/landing.gd")
var game
var failures := 0

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", why)

func settle() -> void:
	for frame in 3:
		await process_frame

func find(id: String) -> Control:
	return game.find_child(id, true, false)

func click(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_visible_in_tree():
		check(false, "目标控件不可见")
		return
	var bounds := control.get_global_rect()
	check(root.get_visible_rect().encloses(bounds), "%s 超出窗口 %s" % [control.name, root.size])
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = bounds.get_center()
		event.global_position = event.position
		root.push_input(event, true)
	await settle()

func test() -> void:
	var folder := OS.get_temp_dir().path_join("sprout-ui-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	var guest := folder.path_join("progress.cfg")
	var legacy := ConfigFile.new()
	legacy.set_value("journey", "course", 2)
	legacy.set_value("journey", "cpp_completed", [0, 7])
	check(legacy.save(guest) == OK, "创建旧存档")
	var original := FileAccess.get_file_as_bytes(guest)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 620)
	game = MAIN.instantiate()
	game.save_path = guest
	root.add_child(game)
	await settle()
	await gallery_test(game.get_child(0))
	if not failures:
		await login_test(guest)
	check(FileAccess.get_file_as_bytes(guest) == original, "游客进度没有被其他档案重写")
	game.queue_free()
	await settle()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("首页、三语轮播与档案切换检查结束，失败 %d" % failures)
	quit(1 if failures else 0)

func gallery_test(home: Landing) -> void:
	var gallery := home.gallery
	var han := RegEx.create_from_string("\\p{Han}")
	check(home.pin.secret and home.nickname.text.is_empty(), "首次打开登录页")
	await click(find("Autoplay"))
	check(gallery.autoplay.paused, "暂停轮播")
	await click(gallery.card.get_node("Previous"))
	check(gallery.active_slide == Catalog.CHAPTER_COUNT - 1, "首页向前回到末章")
	await click(gallery.card.get_node("Next"))
	check(gallery.active_slide == 0, "末章向后回到首页")
	for language in 3:
		home.locale_menu.get_popup().id_pressed.emit(language)
		check(home.heading.text == ["本机登录", "本機登入", "Local login"][language], "切换登录语言")
		for index in Catalog.CHAPTER_COUNT:
			await click(find("Page%d" % index))
			var name := gallery.title.text
			check(gallery.active_slide == index and not name.is_empty(), "定位第 %d 章" % (index + 1))
			check(str(Catalog.chapter_level_count(index)) in gallery.caption.text, "章节关数")
			if language == 0:
				check(name == Catalog.chapter_title(index) and gallery.subject.text == Catalog.chapter_subtitle(index), "目录同步")
			elif language == 2:
				check(han.search(name + gallery.subject.text + gallery.detail_intro.text) == null, "英文介绍")
			check(gallery.detail_title.text == name and not gallery.detail_intro.text.is_empty(), "卡片与介绍一致")
	home.locale_menu.get_popup().id_pressed.emit(0)
	await click(find("Autoplay"))
	check(not gallery.autoplay.paused, "恢复轮播")
	await click(find("ChapterPreview"))
	check(gallery.preview.visible and gallery.autoplay.paused and not home.form.visible, "预览时暂停并隐藏表单")
	await click(gallery.preview.get_node("Next"))
	check(gallery.active_slide == 0 and gallery.detail_title.text == Catalog.chapter_title(0), "预览内翻页")
	await click(find("ClosePreview"))
	check(not gallery.autoplay.paused and home.form.visible, "关闭预览后恢复轮播")
	await click(find("ChapterPreview"))
	await click(find("ChooseChapter"))
	check(gallery.selected == 0 and home.selection.visible, "选中章节")
	await click(find("ClearChapter"))
	check(gallery.selected == -1 and not home.selection.visible, "清除选章")
	await click(find("Page13"))
	await click(find("ChapterPreview"))
	await click(find("ChooseChapter"))
	await click(find("Guest"))
	check(game.chapter == 13 and find("Level1301") != null, "小窗口游客直达末章")
	check(game.course == 2 and game.mode_wins(2) == 2, "游客沿用原课程进度")
	root.size = Vector2i(1280, 800)
	await settle()
	await click(find("BackToMap"))
	await click(find("ReturnHome"))

func login_test(guest: String) -> void:
	var home: Landing = game.get_child(0)
	await click(find("ChapterPreview"))
	await click(find("ChooseChapter"))
	await click(find("ChangeMode"))
	check(home.creating and home.gallery.selected == 0, "创建档案时保留选章")
	home.nickname.text = "青芽"
	home.pin.text = "0123"
	await click(find("RevealPin"))
	check(not home.pin.secret, "显示口令")
	await click(find("SignIn"))
	check(game.profiles.nickname == "青芽" and game.save_path != guest, "注册后切换存档")
	check(game.course == 1 and game.mode_wins(2) == 0 and find("Level0") != null, "新档案从所选章节开始")
	if failures:
		return
	var first: String = game.save_path
	await click(find("Level0"))
	if not is_instance_valid(game.editor):
		check(false, "进入编辑器")
		return
	game.editor.text = "coder.forward(4)"
	await game.run_program()
	check(game.has_node("SuccessOverlay") and game.mode_wins(1) == 1, "新档案独立通关")
	if failures:
		return
	game.get_node("SuccessOverlay").next_requested.emit()
	await settle()
	game.editor.text = "print(123)"
	await click(find("BackToChapter"))
	check(not game.drafts.is_empty(), "离开章节时记录草稿")
	await click(find("BackToMap"))
	await click(find("ReturnHome"))
	home = game.get_child(0)
	check(home.nickname.text == "青芽" and home.pin.secret and home.pin.text.is_empty(), "退出后只记住昵称")
	home.pin.text = "0987"
	await click(find("SignIn"))
	check(game.get_child(0) == home and not home.error.is_empty() and home.hint.visible and game.profiles.nickname.is_empty(), "错误口令停留在首页")
	await click(find("Guest"))
	check(game.save_path == guest and game.course == 2 and game.mode_wins(1) == 0 and game.drafts.is_empty(), "游客与登录档案隔离")
	await click(find("ReturnHome"))
	home = game.get_child(0)
	home.pin.text = "0123"
	await click(find("SignIn"))
	check(game.save_path == first and game.mode_wins(1) == 1 and game.mode_wins(2) == 0, "登录后恢复个人进度")
	check(find("Chapter0") != null and game.energy_by_mode[1].get(0) == 300, "未选章节时进入地图并恢复能量")
