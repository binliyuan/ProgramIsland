extends SceneTree

## 两章实机冒烟：逐关进入并实际执行参考解，确认通关。

const CHAPTERS := [
	preload("res://scripts/antarctic_chapter.gd"),
	preload("res://scripts/antarctic_crisis.gd"),
]
const IceChapter := preload("res://scripts/ice_chapter.gd")

var failures := 0

func _initialize() -> void:
	var main = load("res://Main.tscn").instantiate()
	main.save_path = OS.get_temp_dir().path_join("island-legacy-%d.cfg" % OS.get_process_id())
	root.add_child(main)
	await process_frame

	main.show_map()
	await process_frame
	main.switch_course(1)
	await process_frame

	for chapter_index in CHAPTERS.size():
		var chapter = CHAPTERS[chapter_index]
		main.open_chapter(chapter_index)
		await process_frame
		await process_frame
		print("=== 第 %d 章 %s：关卡 %d ===" % [
			chapter_index + 1, chapter.CHAPTER_TITLE, chapter.LEVEL_COUNT])

		for number in range(1, chapter.LEVEL_COUNT + 1):
			var id: int = IceChapter.level_id(number, chapter_index)
			main.open_level(id)
			await process_frame
			await process_frame
			if not is_instance_valid(main.board):
				fail("第 %d 章第 %d 关 board 未创建" % [chapter_index + 1, number])
				continue
			var level: Dictionary = chapter.build(number)
			main.editor.text = String(level.source)
			main.playback_speed.select(2)
			await main.run_program()
			if main.completed_by_mode[1].has(id):
				print("✓ %02d %s" % [number, level.name])
			else:
				fail("第 %d 章第 %02d 关《%s》未通关" % [chapter_index + 1, number, level.name])

	print("\n==== 两章冒烟：失败 %d ====" % failures)
	if FileAccess.file_exists(main.save_path):
		DirAccess.remove_absolute(main.save_path)
	quit(1 if failures else 0)

func fail(message: String) -> void:
	failures += 1
	print("✗ " + message)
