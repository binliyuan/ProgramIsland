extends SceneTree

## 无用户存档依赖。默认各章首尾，-- --all 可对 920 个实际 3D 场景逐关回放。
const Catalog = preload("res://scripts/ice_chapter.gd")
const MAIN := preload("res://Main.tscn")
var failures := 0
var played := 0
var path := OS.get_temp_dir().path_join("program-island-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", detail)

func launch():
	var game = MAIN.instantiate()
	game.save_path = path
	root.add_child(game)
	return game

func _initialize() -> void:
	call_deferred("play")

func play() -> void:
	Engine.time_scale = 40
	var game = launch()
	await process_frame
	game.show_map()
	await process_frame
	game.switch_course(1)
	var args := OS.get_cmdline_user_args()
	var all_levels := "--all" in args
	var chapters := Catalog.CHAPTER_COUNT
	var filter_chapter := -1
	var filter_number := 0
	if not args.is_empty() and not (args.size() == 1 and all_levels):
		if args.size() == 3 and args[0] == "--level" and args[1].is_valid_int() and args[2].is_valid_int():
			filter_chapter = int(args[1]) - 1
			filter_number = int(args[2])
		if Catalog.level_id(filter_number, filter_chapter) == -1:
			printerr("请使用 --all 或 --level 章号 关号，两个编号均从 1 开始。")
			quit(2)
			return
	for ch in chapters:
		if filter_chapter >= 0 and ch != filter_chapter:
			continue
		game.open_chapter(ch)
		await process_frame
		await process_frame
		var section := -1
		var count := Catalog.chapter_level_count(ch)
		for number in range(1, count + 1):
			if filter_chapter >= 0:
				if number != filter_number:
					continue
			elif number > 1 and number < count and not all_levels:
				continue
			var id := Catalog.level_id(number, ch)
			var group := Catalog.section_for(number, ch)
			if group.x != section:
				section = group.x
				game.show_ice_chapter(section)
				await process_frame
				await process_frame
			game.open_level(id)
			await process_frame
			var level: Dictionary = game.active_level
			if filter_chapter >= 0:
				print("单关验证  第 %d 章第 %d 关  %s" % [ch + 1, number, level.name])
			check(game.board != null and game.chapter == ch, "棋盘 %d" % id)
			if number == 1:
				game.show_ice_levels(group.x, group.y)
				await process_frame
				game.get_child(-1).queue_free()
				await process_frame
			if level.has("model_name"):
				var config: Dictionary = level.ai_config
				game.open_lab()
				await process_frame
				var lab = game.get_node("TrainingLab")
				# 完成课程模拟的三个阶段，使用控件提交准确率。
				for page in config.frames.size():
					lab.annotations[page] = config.frames[page].duplicate(true)
				lab._advance.pressed.emit()
				lab._stage_panel.get_node("LearningRate").value = config.best_rate
				lab._stage_panel.get_node("BatchSize").value = config.best_batch
				lab._advance.pressed.emit()
				for frame in 10:
					if not lab._training:
						break
					await process_frame
				check(lab.result.passed and not lab._training, "训练 %d" % id)
				lab._advance.pressed.emit()
				await process_frame
				check(game.model_accuracy.get(id, 0) == 100 and not game.has_node("TrainingLab"), "模型 %d" % id)
			game.editor.text = level.source
			game.playback_speed.select(4)
			await game.run_program()
			check(game.has_node("SuccessOverlay") and game.completed_by_mode[1].has(id), "结算 %d " % id + game.status.text)
			check(game.board.robot_position == level.goal and game.board.gems.is_empty(), "回放 %d" % id)
			var tasks: String = game.run_metrics.text.split(" ")[1]
			check(tasks.get_slice("/", 0) == tasks.get_slice("/", 1) and tasks != "0/0", "任务计数 %d %s" % [id, tasks])
			check(game.energy_by_mode[1].get(id, -1) == (700 if level.has("model_name") else 300), "能量 %d" % id)
			if all_levels and number == count and ch + 1 < chapters:
				game.next_button.pressed.emit()
				await process_frame
				check(game.chapter == ch + 1, "跨章 %d" % id)
			played += 1
		print("3D  第 %d 章  累计 %d 关  失败 %d" % [ch + 1, played, failures])
	var saved: String = game.progress_text()
	game.queue_free()
	await process_frame
	game = launch()
	await process_frame
	check(game.mode_wins(1) == played and game.progress_text() == saved, "重新载入 " + game.progress_text())
	check(game.mode_wins(0) == 0 and game.mode_wins(2) == 0, "语言隔离")
	if filter_chapter >= 0:
		check(played == 1, "单关验证应只运行指定关卡")
	if all_levels:
		check(played == 920 and "3000/3000" in saved, "总进度 " + saved)
	game.open_level(0)
	game.editor.text = "right()"
	await game.run_program()
	check(game.has_node("FailureOverlay") and not game.next_button.visible, "失败后不能跳关")
	game.show_map()
	game.toggle_ai()
	await process_frame
	game.toggle_ai()
	await process_frame
	for mode in [0, 2]:
		game.switch_course(mode)
		game.open_level(0)
		await process_frame
		if mode == 0:
			for i in 4:
				game.add_block("前进")
		else:
			game.editor.text = "coder.forward(4);"
		await game.run_program()
		check(game.completed_by_mode[mode].has(0), "语言 %d 首关" % mode)
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("实机场景 %d 关   %s   失败 %d" % [played, saved, failures])
	quit(1 if failures else 0)
