extends SceneTree

const Profiles := preload("res://scripts/player_profiles.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func _initialize() -> void:
	var folder := OS.get_temp_dir().path_join("island-profiles-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(folder) != OK:
		quit(1)
		return
	var guest := folder.path_join("progress.cfg")
	var original := ConfigFile.new()
	original.set_value("journey", "course", 2)
	check(original.save(guest) == OK, "创建游客进度")
	var snapshot := FileAccess.get_file_as_bytes(guest)
	var players := Profiles.new()
	players.setup(guest)
	check(players.last_nickname().is_empty() and players.save_path == guest, "首次启动保留游客路径")
	for invalid in ["", "    ", "../越界", "a/b", "a\\b", "1234567890123"]:
		check(not players.register(invalid, "0102").is_empty(), "拒绝非法昵称")
	for invalid in ["123", "12345", "+123", "12a4", "0102\n"]:
		check(not players.register("小芽", invalid).is_empty(), "口令限四位数字")
	check(not players.login("小芽", "0102").is_empty(), "不能自动注册")
	check(players.register(" 小芽A ", "0102").is_empty(), "创建中文昵称并保留口令前导零")
	var first := players.save_path
	check(first != guest and first.get_base_dir() == folder and players.nickname == "小芽A", "独立存档路径")
	check(not players.register("小芽a", "4321").is_empty(), "忽略英文大小写防止重名")
	original.set_value("journey", "course", 1)
	check(original.save(first) == OK, "写入第一个档案")
	check(players.register("星星2", "0102").is_empty(), "第二个孩子可用同一口令")
	var second := players.save_path
	check(second != first and second != guest and not FileAccess.file_exists(second), "第二个档案从空进度开始")
	check(not players.login("小芽A", "4321").is_empty() and players.save_path == second, "失败时不切换")
	var resumed := Profiles.new()
	resumed.setup(guest)
	check(resumed.last_nickname() == "星星2" and resumed.nickname.is_empty(), "记住昵称但不自动登录")
	check(resumed.login("小芽a", "0102").is_empty() and resumed.nickname == "小芽A", "登录保留昵称原样")
	check(resumed.save_path == first and players.last_nickname() == "小芽A", "重启后找回对应进度")
	resumed.setup(guest)
	check(resumed.save_path == guest and resumed.nickname.is_empty(), "切回游客")
	check(FileAccess.get_file_as_bytes(guest) == snapshot, "不覆盖旧存档")
	var index := ConfigFile.new()
	check(index.load(guest + ".profiles.cfg") == OK, "档案索引可读")
	var digests: Array[String] = []
	for section in index.get_sections():
		if index.has_section_key(section, "digest"):
			var digest := str(index.get_value(section, "digest"))
			check(digest.length() == 64 and digest not in digests, "同一口令各有独立摘要")
			digests.append(digest)
		for key in index.get_section_keys(section):
			check(index.get_value(section, key) != "0102", "不保存明文口令")
	check(digests.size() == 2, "只有两个有效档案")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("本机档案检查结束，失败 %d" % failures)
	quit(1 if failures else 0)
