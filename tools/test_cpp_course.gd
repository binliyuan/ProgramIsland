extends SceneTree

## 在内存中分别执行原参考程序和 C++ 转换结果，比较完整动作序列、任务和计分。
## 本测试不加载用户数据，不修改通关记录。
const Catalog := preload("res://scripts/ice_chapter.gd")
const Program := preload("res://scripts/program.gd")
const Rules := preload("res://scripts/campaign_rules.gd")
const Cpp := preload("res://scripts/cpp_course.gd")

var checked := 0
var failures := 0

func check(ok: bool, detail: String) -> bool:
	if not ok:
		failures += 1
		if failures <= 30:
			printerr("FAIL ", detail)
	return ok

func _initialize() -> void:
	for chapter in Catalog.CHAPTER_COUNT:
		var before := failures
		for n in range(1, Catalog.chapter_level_count(chapter) + 1):
			_test_lesson(chapter, n)
		print("%02d  %s  失败 %d" % [chapter + 1, Catalog.chapter_title(chapter), failures - before])
	check(checked == 920, "应验证 920 关")
	_test_edits()
	print("C++ 关卡 %d，失败 %d。" % [checked, failures])
	quit(1 if failures else 0)

func _test_lesson(chapter: int, n: int) -> void:
	var level := Catalog.build_id(Catalog.level_id(n, chapter))
	var key := "%d.%d %s " % [chapter + 1, n, level.name]
	var cpp := Cpp.lesson(level)
	checked += 1
	if not check(not cpp.has("error"), key + str(cpp.get("error", ""))):
		return
	check(not cpp.adapted_actions, key + "未保留原算法")
	check("___" in cpp.starter and Cpp.translate(cpp.starter).has("error"), key + "未填空也能运行")
	check("___" not in cpp.source, key + "答案中残留空白")
	var translated := Cpp.translate(cpp.source)
	if not check(not translated.has("error"), key + "参考程序无法转换"):
		return
	var mapping: Array[int] = translated.line_map
	check(mapping.size() == String(translated.source).split("\n").size(), key + "高亮行数不符")
	var line_count := String(cpp.source).split("\n").size()
	for row in mapping:
		check(row >= 0 and row <= line_count, key + "高亮越界")
	_check_blanks(key, cpp)
	var start := Program.INVALID_CELL
	var tiles := {}
	var gems := {}
	var vehicles := {}
	for y in level.map.size():
		for x in level.map[y].length():
			var tile: String = level.map[y][x]
			if tile in [".", "^"]:
				continue
			var cell := Vector2i(x, y)
			tiles[cell] = true
			if tile == "S": start = cell
			if tile == "*": gems[cell] = true
			if tile == "V": vehicles[cell] = true
	for item in level.gem_cells:
		gems[Vector2i(item[0], item[1])] = true
	var features := Rules.features(level, start, vehicles, 100)
	var original := Program.new()
	var trial := Program.new()
	original.run(level.source, tiles, gems, level.animals, Program.INVALID_CELL, features)
	trial.run(translated.source, tiles, gems, level.animals, Program.INVALID_CELL, features)
	var failure := Rules.failure(level, trial)
	if not check(failure.is_empty(), key + failure):
		return
	check(trial.steps == original.steps, key + "实际行动与原课程不符")
	check(trial.rows.size() - mapping.count(0) == cpp.code_target and trial.metric_moves() <= level.step_target, key + "星级门槛不符")
	if level.has("model_name"):
		features.model_ready = false
		trial.run(translated.source, tiles, gems, level.animals, Program.INVALID_CELL, features)
		check(not trial.error.is_empty() and not trial.model_called, key + "不应跳过训练")

func _check_blanks(key: String, cpp: Dictionary) -> void:
	var original := String(cpp.source).split("\n")
	var questions := String(cpp.starter).split("\n")
	if not check(questions.size() == original.size() + 1, key + "题面与示例行数不同"):
		return
	for i in original.size():
		var stem := questions[i + 1].get_slice("//", 0).strip_edges()
		var answer := original[i].get_slice("//", 0).strip_edges()
		if "___" not in stem:
			check(stem == answer, key + "未标出的改动")
		else:
			var pieces := stem.split("___")
			check(pieces.size() == 2 and answer.begins_with(pieces[0]) and answer.ends_with(pieces[1]), key + "无法通过填空还原 " + stem + " / " + answer)

func _test_edits() -> void:
	var mapped := Cpp.translate("// test\nint n = 5 / 2;\nif (n > 0) {\n    move();\n} else {\n    right();\n}")
	check(mapped.get("line_map", []) == [0, 0, 0, 0, 2, 3, 4, 5, 6], "行高亮应跳过注释并补齐辅助函数")
	var probes := ["print", "can_pass", "can_pass_coordinate", "can_pass_direction", "check_location",
		"get_orientation", "predict_forward_coordinates", "get_coordinates"]
	for sensor: String in probes:
		check(not Cpp.translate(sensor + "();").has("error"), "课程命令 " + sensor)
	var tiles := {}
	for x in range(-5, 25):
		tiles[Vector2i(x, 0)] = true
	var samples := {
		"int n = 6; coder.forward(n - 2);": 4,
		"for (int i = 1; i <= 3; i++) { coder.forward(i); }": 6,
		"for (int k = 5; k > 0; k -= 2) { coder.forward(k); }": 9,
		"int i = 1; while (i < 4) { coder.forward(i); ++i; }": 6,
		"int size = -7 / 3; coder.forward(-size);": 2,
		"int delta = -7 % 3; coder.forward(-delta);": 1,
		"vector<int> v = {1, 2}; v.push_back(4); for (auto n : v) { coder.forward(n); }": 7,
		"int sum(int n) { if (n == 0) { return 0; } return sum(n - 1) + n; } coder.forward(sum(4));": 10,
		"int x = 1; if (true) { int x = 3; coder.forward(x); } coder.forward(x);": 4,
		"int main() { car0.forward(3); car0.backward(1); car0.left(); car0.right(); return 0; }": 2,
	}
	for source: String in samples:
		var result := Cpp.translate(source)
		if check(not result.has("error"), source + str(result.get("error", ""))):
			var p := Program.new()
			p.run(result.source, tiles, {})
			check(p.error.is_empty() and p.position == Vector2i(samples[source], 0), source + p.error)
	for invalid in ["coder.forward(1)", "int x = ;", "if (true) { move();", "move(); }", "if (___) {}",
			"for (int i = 0; i < 3; --i) { move(); }", "for (int i = 0; i < 3; ++j) { move(); }",
			"coder.forward();", "int x = ___;", "System.exit(1);", "#include <iostream>", "function();"]:
		check(Cpp.translate(invalid).has("error"), "应拒绝 " + invalid)
