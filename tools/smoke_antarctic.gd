extends SceneTree

const CHAPTER := preload("res://scripts/antarctic_chapter.gd")
var failures := 0

func _initialize() -> void:
	var main = load("res://Main.tscn").instantiate()
	main.save_path = OS.get_temp_dir().path_join("island-legacy-%d.cfg" % OS.get_process_id())
	root.add_child(main)
	await process_frame

	# 1) 首页 → 地图 → 冰原章节
	main.show_map()
	await process_frame
	main.switch_course(1)
	await process_frame
	main.show_ice_chapter()
	await process_frame
	await process_frame
	print("✓ 章节总览渲染，章节关卡数 = ", CHAPTER.LEVEL_COUNT)

	# 2) 逐关进入并实际执行参考解
	for number in range(1, CHAPTER.LEVEL_COUNT + 1):
		var id: int = load("res://scripts/ice_chapter.gd").level_id(number)
		main.open_level(id)
		await process_frame
		await process_frame
		if not is_instance_valid(main.board):
			fail("第 %d 关 board 未创建" % number)
			continue
		var level: Dictionary = CHAPTER.build(number)
		# 直接写入参考解并运行
		main.editor.text = String(level.source)
		main.playback_speed.select(2)   # 4x，加快冒烟
		await main.run_program()
		var won: bool = main.completed_by_mode[1].has(id)
		if won:
			print("✓ 第 %02d 关《%s》实机通关" % [number, level.name])
		else:
			fail("第 %02d 关《%s》实机未通关" % [number, level.name])

	print("\n==== 实机冒烟：%d 关，失败 %d ====" % [CHAPTER.LEVEL_COUNT, failures])
	if FileAccess.file_exists(main.save_path):
		DirAccess.remove_absolute(main.save_path)
	quit(1 if failures else 0)

func fail(message: String) -> void:
	failures += 1
	print("✗ " + message)
