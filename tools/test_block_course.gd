extends SceneTree

## godot --headless --path . --script tools/test_block_course.gd
## 只用积木工具栏提供的候选补全，最终交给和正式关卡相同的解释器与计分器。
const Catalog = preload("res://scripts/ice_chapter.gd")
const Blocks = preload("res://scripts/block_course.gd")
const Workspace = preload("res://scripts/block_workspace.gd")
const Program = preload("res://scripts/program.gd")
const Rules = preload("res://scripts/campaign_rules.gd")
const Training = preload("res://scripts/ai/training.gd")
var failures := 0
var played := 0
var energy := 0
var slots := 0
var max_choices := 0
var labels := {}
var covered := {}
var context := ""

func check(success: bool, detail: String) -> void:
	if not success:
		failures += 1
		if failures <= 20:
			printerr("FAIL ", context, "  ", detail)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await test_workspace()
	for chapter in Catalog.CHAPTER_COUNT:
		for number in range(1, Catalog.chapter_level_count(chapter) + 1):
			var level := Catalog.build_id(Catalog.level_id(number, chapter))
			context = "%d-%d %s" % [chapter + 1, number, level.name]
			test_lesson(level)
	context = "全部课程"
	check(played == 920, "关卡总数")
	check(energy == 300000, "最高能量")
	for tag: String in ["for ", "while ", "if ", "def ", "return ", ".append(", "vehicle_forward(", "car0.callModel("]:
		check(covered.has(tag), "未测试 %s" % tag)
	check(Blocks.lesson({}).starter.is_empty() and Blocks.choices({}).is_empty(), "独立练习无模板")
	print("积木课程 %d 关，%d 个填空，%d 种积木，最多 %d 个候选，总能量 %s，失败 %d" % [
		played, slots, labels.size(), max_choices, Rules.units(energy), failures])
	quit(1 if failures else 0)

func test_lesson(level: Dictionary) -> void:
	var lesson := Blocks.lesson(level)
	var options := Blocks.choices(level)
	check(options == Blocks.choices(level), "候选顺序不稳定")
	var reference: PackedStringArray = lesson.source.split("\n")
	var blocks: Array[String] = lesson.starter.duplicate()
	var shown := {}
	for option: String in options:
		var label := Blocks.caption(option)
		check(option == option.strip_edges() and "\n" not in option and "___" not in option, "候选必须是一条完整指令")
		check(not shown.has(label) and not label.is_empty(), "积木显示名称重复或缺失 " + label)
		shown[label] = true
	max_choices = maxi(max_choices, options.size())
	var initial := "\n".join(blocks)
	var used := {}
	if level.chapter == 0 and level.number == 1:
		check(blocks.is_empty(), "第一关应留出自由搭建的空间")
		var index := options.find(reference[0])
		check(index >= 0, "第一关缺少前进积木")
		if index >= 0:
			blocks.append(options[index])
			used[index] = true
	else:
		check(Blocks.first_slot(blocks) >= 0 and blocks.size() == reference.size(), "题面或行数错误")
		for i in range(blocks.size() - 1, -1, -1):
			if blocks[i].strip_edges() != Blocks.SLOT:
				continue
			slots += 1
			var target := Blocks.first_slot(blocks, i)
			check(target == i, "没有使用选中位置")
			var pick := options.find(reference[i].strip_edges())
			check(pick >= 0, "缺少候选 " + reference[i])
			if pick >= 0:
				blocks[target] = Blocks.at_depth(options[pick], blocks[target])
				used[pick] = true
	check(options.size() > used.size() and options.size() <= 8, "选项数量不合理")
	check(Blocks.first_slot(blocks) < 0 and "\n".join(blocks) == lesson.source, "积木拼装出的程序缩进或语句不符")
	check(initial == "\n".join(Blocks.lesson(level).starter), "修改影响原始模板")
	for line: String in blocks:
		var label := Blocks.caption(line)
		labels[line.strip_edges()] = label
		check(label != "" and label != line.strip_edges(), "没有解释 " + line)
		for tag: String in ["for ", "while ", "if ", "def ", "return ", ".append(", "vehicle_forward(", "car0.callModel("]:
			if tag in line:
				covered[tag] = true
	var tiles := {}
	var gems := {}
	var vehicles := {}
	var start := Program.INVALID_CELL
	for y in level.map.size():
		var line := String(level.map[y])
		for x in line.length():
			if line[x] in [".", "^"]:
				continue
			var cell := Vector2i(x, y)
			tiles[cell] = true
			match line[x]:
				"S": start = cell
				"*": gems[cell] = true
				"V": vehicles[cell] = true
	for cell in level.get("gem_cells", []):
		gems[Vector2i(cell[0], cell[1])] = true
	var accuracy := 0
	if level.has("model_name"):
		var config: Dictionary = level.ai_config
		var score := Training.evaluate(config, config.frames, config.best_rate, config.best_batch)
		accuracy = score.accuracy
	var features := Rules.features(level, start, vehicles, accuracy)
	var program := Program.new()
	program.run(initial, tiles, gems, level.animals, Program.INVALID_CELL, features)
	check(not Rules.failure(level, program).is_empty(), "未动过的题面直接过关")
	program.run("\n".join(blocks), tiles, gems, level.animals, Program.INVALID_CELL, features)
	check(Rules.failure(level, program).is_empty(), "解释器回放失败 " + program.error)
	check(program.rows.size() == lesson.code_target, "有效行数不符")
	check(program.metric_moves() <= level.step_target, "步数超标")
	energy += Rules.energy(level, program.rows.size(), program.metric_moves(), accuracy)
	played += 1
	if level.has("model_name"):
		var untrained := Rules.features(level, start, vehicles, 59)
		program.run("\n".join(blocks), tiles, gems, level.animals, Program.INVALID_CELL, untrained)
		check(not Rules.failure(level, program).is_empty() and not program.model_called, "未达标的模型通过")

func test_workspace() -> void:
	context = "积木操作区"
	var workspace := Workspace.new()
	root.add_child(workspace)
	workspace.size = Vector2(270, 280)
	var level := Catalog.build_id(Catalog.level_id(55, 10))
	var blocks: Array = Blocks.lesson(level).starter
	for line: String in blocks:
		var spaces := line.length() - line.strip_edges().length()
		workspace.add_item(Blocks.caption(line), spaces >> 2)
	await process_frame
	var index := Blocks.first_slot(blocks)
	workspace.select(index)
	await process_frame
	var point := workspace.block_rect(index).get_center()
	check(workspace.scroll_y > 0 and Rect2(Vector2.ZERO, workspace.size).has_point(point), "长程序填空不可见")
	check(workspace._get_tooltip(point) == Blocks.caption(Blocks.SLOT), "悬停提示未对应填空")
	var picks := []
	workspace.block_inserted.connect(func(command: String, where: int): picks.append([command, where]))
	workspace._drop_data(point, {"command": "前进"})
	check(picks == [["前进", index]], "滚动后拖入位置错误")
	workspace.set_zoom(1.4)
	check(workspace.item_at(workspace.block_rect(index).get_center()) == index, "缩放后无法选择")
	workspace.clear()
	workspace.add_item(Blocks.caption("coder.forward(4)"), 0)
	await process_frame
	check(workspace.scroll_y == 0, "清空后滚动位置残留")
	var activated := []
	workspace.item_activated.connect(func(i: int): activated.append(i))
	var rect := workspace.block_rect(0)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = rect.position + rect.size * Vector2(0.71, 0.5)
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	check(activated == [0], "缩放后数字区域不能点击")
	workspace.locked = true
	check(not workspace._can_drop_data(point, {"command": "前进"}), "运行中仍可拖入")
	workspace.queue_free()
	await process_frame
