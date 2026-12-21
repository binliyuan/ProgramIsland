extends SceneTree

const Catalog = preload("res://scripts/ice_chapter.gd")
const Program = preload("res://scripts/program.gd")
const Rules = preload("res://scripts/campaign_rules.gd")
const Cpp = preload("res://scripts/cpp_course.gd")
const MAIN_SECTIONS := [
	[5, 5, 10, 20], [10, 10, 20, 20], [20, 20, 20, 20], [20, 20, 20, 20, 10],
	[20, 20, 10, 20], [20, 20, 20, 20], [20, 20, 20, 20, 20], [10, 20, 20, 10, 20],
	[20, 10, 10, 20, 20], [20, 20, 20, 10, 10], [20, 20, 10, 10, 20],
	[4, 6, 5, 5], [5, 5, 5, 5], [5, 5, 5, 5]
]
var failures := 0
var ids := {}
var fingerprints := {}
var advanced_routes := {}
var advanced_programs := {}
var total_energy := 0
var main_energy := 0
var main_count := 0
var rewards := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 50:
			print("FAIL ", message)

func _initialize() -> void:
	for invalid in [-1, 1, 6, 46, 99, 100, 161, 200, 391, 1321, 1400]:
		check(Catalog.build_id(invalid).is_empty(), "无效编号 %d" % invalid)
	for ch in Catalog.CHAPTER_COUNT:
		var count := Catalog.chapter_level_count(ch)
		var sections := Catalog.chapter_counts(ch)
		var expected: Array = MAIN_SECTIONS[ch]
		var expected_count: int = expected.reduce(func(a, b): return a + b)
		var reward_numbers := range(10, expected_count + 1, 10) if ch < 11 else []
		if ch == 7:
			reward_numbers[1] = 19
		check(sections.slice(0, expected.size()) == expected, "主线分节 %d" % (ch + 1))
		check(Catalog.main_level_count(ch) == expected_count, "主线总数 %d" % (ch + 1))
		check(sections.slice(expected.size()) == ([20] if ch == 2 else []), "加练分节 %d" % (ch + 1))
		check(Catalog.chapter_sections(ch).size() == Catalog.chapter_counts(ch).size(), "分节 %d" % ch)
		var before := failures
		for n in range(1, count + 1):
			verify(ch, n, reward_numbers.has(n))
		print("%02d %s  %d 关，失败 %d 项" % [ch + 1, Catalog.chapter_title(ch), count, failures - before])
	check(advanced_routes.size() == 760 and advanced_programs.size() == 760, "进阶题数量")
	check(ids.size() == 920, "ID 数量")
	check(rewards == 84, "常规主线应有 84 个奖励关")
	check(main_count == 900 and main_energy == 294000, "主线应为 900 关和 2940 能量")
	check(total_energy == 300000, "参考程序应能取得 3000 能量")
	print("主线 %d 关  能量 %s  加练 %d 关  能量 %s" % [
		main_count, Rules.units(main_energy), ids.size() - main_count, Rules.units(total_energy - main_energy)])
	print("关卡 %d  题面与程序组合 %d  合计能量 %s  失败 %d" % [
		ids.size(), fingerprints.size(), Rules.units(total_energy), failures])
	quit(1 if failures else 0)

func verify(ch: int, n: int, reward: bool) -> void:
	var id := Catalog.level_id(n, ch)
	var key := "%d.%d  " % [ch + 1, n]
	check(not ids.has(id) and Catalog.level_number(id) == n and Catalog.chapter_of_id(id) == ch, key + "编号")
	ids[id] = true
	var section := Catalog.section_for(n, ch)
	var level := Catalog.build_id(id)
	if level.is_empty():
		check(false, key + "空题")
		return
	check(level.get("section", section.x) == section.x, key + "分节")
	check(level.get("local_number", n - section.y + 1) == n - section.y + 1, key + "节内序号")
	for field in ["name", "skill", "task", "hint", "answer", "source"]:
		check(not String(level.get(field, "")).strip_edges().is_empty(), key + field)
	check((ch >= Catalog.FIRST_AI) == level.has("model_name"), key + "课程类型")
	var marked := Catalog.is_reward(n, ch)
	check(marked == reward, key + "奖励关位置")
	check(level.get("reward") is bool and level.reward == reward, key + "奖励关标记")
	rewards += int(marked)
	var lines: int = level.code_target + 1
	var moves: int = level.step_target + 1
	check(Rules.stars(level, lines, moves) == (3 if reward else 1), key + "超目标星级")
	var expected_energy := 500 if ch >= Catalog.FIRST_AI else (300 if reward else 100)
	check(Rules.energy(level, lines, moves, 100) == expected_energy, key + "超目标能量")
	var signature: String = str(level.map) + level.task + level.source
	check(not fingerprints.has(signature), key + "重复题 " + str(fingerprints.get(signature, "")))
	fingerprints[signature] = key
	var tiles := {}
	var gems := {}
	var vehicles := {}
	var start := Program.INVALID_CELL
	for y in level.map.size():
		var line := String(level.map[y])
		check(line.length() == level.map[0].length(), key + "地图非矩形")
		for x in line.length():
			var cell := Vector2i(x, y)
			if line[x] in [".", "^"]:
				continue
			tiles[cell] = true
			match line[x]:
				"S":
					check(start == Program.INVALID_CELL, key + "多个起点")
					start = cell
				"*": gems[cell] = true
				"V": vehicles[cell] = true
	for entry in level.get("gem_cells", []):
		var cell := Vector2i(entry[0], entry[1])
		check(tiles.has(cell), key + "晶体在道路外")
		gems[cell] = true
	check(tiles.has(start) and tiles.has(level.goal), key + "起终点")
	var program := Program.new()
	var options := Rules.features(level, start, vehicles, 100)
	program.run(level.source, tiles, gems, level.get("animals", {}), Program.INVALID_CELL, options)
	var failure := Rules.failure(level, program)
	check(failure.is_empty(), key + failure)
	check(not program.steps.is_empty(), key + "无动作")
	var score := Rules.energy(level, program.rows.size(), program.metric_moves(), 100)
	check(program.rows.size() <= level.code_target and program.metric_moves() <= level.step_target, key + "目标行数或步数超限")
	check(score == (700 if ch >= Catalog.FIRST_AI else 300), key + "参考程序能量")
	total_energy += score
	if ch >= 2 and ch < Catalog.FIRST_AI:
		var route := "\n".join(level.map).replace("*", "-")
		check(not advanced_routes.has(route) and not advanced_programs.has(level.source), key + "进阶地图或程序重复")
		advanced_routes[route] = id
		advanced_programs[level.source] = id
		var exercise := Program.new()
		exercise.run(level.starter, tiles, gems, level.animals, Program.INVALID_CELL, options)
		check(not Rules.failure(level, exercise).is_empty(), key + "初始填空程序直接通关")
	if Catalog.is_main_id(id):
		main_energy += score
		main_count += 1
	if ch == 2:
		var old_number := n if n <= 20 else (n + 20 if n <= 80 else n - 60)
		check(id == 200 + old_number and Catalog.is_main_id(id) == (n <= 80), key + "旧编号与主线归属")
		var old_level := Catalog.CourseContent.build(ch, old_number)
		for field in ["map", "source", "starter", "task", "name", "goal", "code_target", "step_target"]:
			check(level[field] == old_level[field], key + "旧存档题目应保持一致 " + field)
	if id == 222:
		check(level.source.count("coder.forward(step)") == 3 and level.source.count("step = ") == 3,
			key + "三段路均需读取更新后的变量")
	if ch == 7 and n == 20:
		check(level.code_target == 7 and program.rows.size() == 7, key + "列表遍历应在七行内完成")
		check(program.turn_count == 4 and program.steps[-1] == "move()" and program.metric_moves() == 24,
			key + "五段路线只在前四段末尾转向")
	if ch == 10 and n == 28:
		check(level.starter.contains("elif can_move():") and level.starter.ends_with("    ___"), key + "应补全单步前进")
	if ch == 10 and n == 32:
		check(level.starter.contains("elif not can_move():") and level.starter.ends_with("choose(___)\n    ___"), key + "节拍判断与移动空位")
	if ch == 1 and n == 2:
		check(level.goal - start == Vector2i(5, 3) and tiles.size() == 9, key + "台阶应当逐级前进且没有重叠")
	if ch == 0 and n in [6, 10, 15, 18, 24]:
		var invalid := {
			6: "right()\njump()",
			10: "coder.backward(1)\nleft()\nmove()",
			15: "board()\nvehicle_forward(3)\nmove()\nright()\nmove()",
			18: "board()\nvehicle_forward(6)",
			24: "coder.forward(2)\nsnap()\nsnap()\ncoder.forward(5)"
		}
		var rejected := Program.new()
		rejected.run(invalid[n], tiles, gems, level.animals, Program.INVALID_CELL, options)
		check(not Rules.failure(level, rejected).is_empty(), key + "错误操作误判通关")
	if ch >= Catalog.FIRST_AI:
		program.run(level.source, tiles, gems, {}, Program.INVALID_CELL, Rules.features(level, start, vehicles, 59))
		check(not Rules.failure(level, program).is_empty() and not program.model_called, key + "未训练模型不应过关")
	else:
		# 每一关的行动轨迹也应能够用基础积木和 C++ 课程指令表达。
		var actions := PackedStringArray()
		for code in program.steps:
			if code == "collect()" and level.get("auto_collect", false):
				continue
			match code:
				"backward()": code = "coder.backward(1)"
				"vehicle_forward()": code = "vehicle_forward(1)"
			actions.append(code + ";")
		var translated := Cpp.translate("\n".join(actions))
		check(not translated.has("error"), key + "C++ 转译")
		if not translated.has("error"):
			program.run(translated.source, tiles, gems, level.get("animals", {}), Program.INVALID_CELL, options)
			check(Rules.failure(level, program).is_empty(), key + "基础动作重放 " + program.error)
