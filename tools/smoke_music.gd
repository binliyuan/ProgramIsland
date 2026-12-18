extends SceneTree

## 通过实际按钮切换音乐，存档和偏好均放入独立的临时目录。
const MAIN := preload("res://Main.tscn")
var game
var failures := 0
var folder := OS.get_temp_dir().path_join("sprout-music-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
var guest := folder.path_join("progress.cfg")

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", detail)

func start() -> void:
	game = MAIN.instantiate()
	game.save_path = guest
	game.music.mix_audio = true
	root.add_child(game)
	await create_timer(1.0).timeout

func click_music() -> void:
	for frame in 3:
		await process_frame
	var button := game.find_child("MusicToggle", true, false) as Button
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		check(false, "音乐开关不可见")
		return
	var before: bool = game.music.enabled
	check(button.button_pressed == before, "切页后开关和播放状态一致")
	var point := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await create_timer(0.3).timeout
	check(game.music.enabled != before and button.button_pressed != before, "点击能切换音乐")

func audible(player: AudioStreamPlayer) -> bool:
	return player.playing and not player.stream_paused and player.volume_linear > 0.001

func test() -> void:
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 800)
	await start()
	var route: AudioStreamPlayer = game.music.route
	var lesson: AudioStreamPlayer = game.music.lesson
	check(route != null and lesson != null, "导入两首背景音乐")
	if not failures:
		check(route.stream != lesson.stream and route.stream.loop and lesson.stream.loop, "两曲独立循环")
		check(route.stream.get_length() > 60 and lesson.stream.get_length() > 60, "排除截断的短片段")
		check(audible(route) and not audible(lesson), "首页播放航线曲")
		var playback := route.get_stream_playback()
		game.get_child(0).select_language(2)
		check(game.get_child(0).music_button.accessibility_name == "Turn music off", "首页语言切换")
		await click_music()
		check(not audible(route), "首页静音")
		game.show_map()
		await click_music()
		check(audible(route), "航线继续播放")
		game.open_chapter(0)
		check(route.get_stream_playback() == playback, "选关沿用同一播放实例")
		await click_music()
		game.open_level(0)
		await process_frame
		check(not audible(route) and not audible(lesson), "静音后进关保持静音")
		await click_music()
		check(audible(lesson) and not audible(route), "关卡恢复思考曲")
		playback = lesson.get_stream_playback()
		game.open_level(7)
		check(lesson.get_stream_playback() == playback, "换关不中断")
		game.show_map()
		await create_timer(0.35).timeout
		check(audible(route) and audible(lesson), "切曲时交叉淡化")
		game.show_ai_course()
		await create_timer(1.0).timeout
		check(audible(lesson) and route.stream_paused, "快速切换后仅保留练习曲")
		game.show_landing()
		await create_timer(1.0).timeout
		check(audible(route) and lesson.stream_paused, "返回首页暂停练习曲")
		check(lesson.get_stream_playback() == playback, "暂停后保留关卡播放位置")
		await click_music()
		# 固定帧率测试运行得比混音线程快。等待旧实例实际释放后再模拟重启。
		var previous: WeakRef = weakref(playback)
		playback = null
		game.queue_free()
		await process_frame
		var deadline := Time.get_ticks_msec() + 1000
		while previous.get_ref() and Time.get_ticks_msec() < deadline:
			OS.delay_msec(5)
			await process_frame
		check(previous.get_ref() == null, "退出主场景后释放播放实例")
		await start()
		check(not game.music.enabled and not audible(game.music.route), "重启记住静音")
		check(not FileAccess.file_exists(guest), "切换音乐不写入游客进度")
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("音乐播放、切页、静音和偏好检查结束，失败 %d" % failures)
	quit(1 if failures else 0)
