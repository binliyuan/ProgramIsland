extends SceneTree

## 用临时进度点击真实引导，单独启用无头音频混音。
const MAIN := preload("res://Main.tscn")
const Lines := preload("res://scripts/guide_lines.gd")
var game
var failures := 0
var folder := OS.get_temp_dir().path_join("island-guide-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
var guest := folder.path_join("progress.cfg")

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, reason: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL ", reason)
	return ok

func settle() -> void:
	for i in 4:
		await process_frame

func launch() -> void:
	game = MAIN.instantiate()
	game.save_path = guest
	game.guide_settings.mix_audio = true
	root.add_child(game)
	await settle()

func click(item: Control) -> void:
	if not check(is_instance_valid(item) and item.is_visible_in_tree(), "操作目标不可见"):
		return
	var at := item.get_global_rect().get_center()
	check(root.get_visible_rect().has_point(at), "%s 超出视口" % item.name)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await settle()

func expect(key: String) -> void:
	var card = game.companion
	check(card.visible and card.current == key, "预期讲解 " + key + "，实际 " + card.current)
	check(root.get_visible_rect().encloses(card.get_global_rect()), "讲解超出窗口 " + key)
	check(card.player.playing and card.player.stream.resource_path.ends_with("/" + key + ".mp3"), "旁白 " + key)

func find_button(caption: String) -> Button:
	for item: Button in game.find_children("*", "Button", true, false):
		if item.is_visible_in_tree() and caption in item.text:
			return item
	return null

func test() -> void:
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	for key: String in Lines.LINES:
		var audio := load("res://assets/voice/guide/%s.mp3" % key) as AudioStreamMP3
		check(audio and not audio.loop and audio.get_length() > 2.0, "缺失、过短或循环的配音 " + key)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 620)
	await launch()
	await tour()
	game.queue_free()
	await settle()
	# 固定帧率下给音频线程留出释放播放器的时间。
	OS.delay_msec(180)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("种子精灵引导和 %d 段配音，失败 %d" % [Lines.LINES.size(), failures])
	quit(1 if failures else 0)

func tour() -> void:
	expect("welcome")
	var home = game.get_child(0)
	await click(home.switch_mode)
	expect("profile")
	await click(home.switch_mode)
	await click(home.gallery.open)
	check(not game.companion.visible and not game.companion.player.playing, "章节预览停止引导")
	home.gallery.close_preview()
	await click(game.companion.get_node("GuideReplay"))
	expect("welcome")
	await click(home.adventure)
	expect("route")
	await click(game.companion.get_node("GuideVoice"))
	check(not game.companion.player.playing and game.music.enabled, "语音与音乐开关独立")
	await click(game.companion.get_node("GuideSkip"))
	check(not game.companion.visible and not FileAccess.file_exists(guest), "跳过不写课程")
	game.queue_free()
	await settle()
	await launch()
	check(not game.companion.visible and not game.guide_settings.voice, "重启记住跳过与静音")
	await click(game.companion.launcher)
	check(game.companion.visible and not game.companion.player.playing, "静音时照常显示字幕")
	await click(game.companion.get_node("GuideVoice"))
	expect("welcome")
	await click(game.get_child(0).adventure)
	await click(game.find_child("Chapter0", true, false))
	expect("trail")
	var panorama := game.find_child("Panorama", true, false) as Button
	if panorama:
		check(not panorama.get_global_rect().intersects(game.companion.launcher.get_global_rect()), "引导与全景地图入口错开")
	await click(game.companion.get_node("GuideReplay"))
	expect("trail")
	root.size = Vector2i(1280, 800)
	await settle()
	await click(game.find_child("Continue", true, false))
	expect("first")
	await click(game.companion.get_node("GuideNext"))
	expect("python")
	await click(game.companion.get_node("GuidePrevious"))
	expect("first")
	await click(find_button("前进"))
	expect("distance")
	check(game.editor.text == "coder.forward(1)", "指令卡插入前进")
	Engine.time_scale = 20
	await game.run_program()
	var failure = game.get_node_or_null("FailureOverlay")
	if not check(failure != null, "走一步时显示重试"):
		return
	check(failure.layout.get_node("SpiritGuide").current == "retry", "失败引导")
	await click(failure.primary_action)
	check(game.companion.visible and game.editor.text == "coder.forward(1)", "修改答案保留草稿")
	game.editor.select(0, 14, 0, 15)
	game.editor.insert_text_at_caret("4")
	await settle()
	expect("run")
	await game.run_program()
	var success = game.get_node_or_null("SuccessOverlay")
	if not check(success != null, "跟随引导可以到达信标"):
		return
	check(success.layout.get_node("SpiritGuide").current == "win", "通关配音")
	await click(success.primary_action)
	check(not game.companion.visible and game.level_index == 7, "通关后不重复引导")
	for mode in [0, 2]:
		game.switch_course(mode)
		game.open_level(0)
		await settle()
		if not game.companion.visible:
			await click(game.companion.launcher)
		await click(game.companion.get_node("GuideNext"))
		if mode == 0:
			expect("blocks")
			await click(find_button("前进"))
			expect("amount")
			game.restore_blocks(-1)
			expect("blocks")
			await click(find_button("前进"))
			game.edit_block_steps(0)
			var dialog := game.get_child(-1) as ConfirmationDialog
			await settle()
			var number := dialog.get_child(0) as SpinBox
			number.get_line_edit().text = "4"
			dialog.confirmed.emit()
		else:
			expect("cpp")
			game.editor.insert_text_at_caret("4")
		await settle()
		expect("run")
		await game.run_program()
		check(game.has_node("SuccessOverlay"), "首关通关 " + game.COURSES[mode])
	game.show_map()
	await click(game.companion.launcher)
	game.open_level(1101)
	await settle()
	expect("lab")
	await click(game.training_button)
	check(not game.companion.player.playing and not game.companion.visible, "实验室不被遮挡")
	game.get_node("TrainingLab").queue_free()
	await settle()
	check(game.companion.visible, "退出实验室恢复引导")
	game.toggle_demonstration()
	game.open_level(0)
	await settle()
	expect("demo")
