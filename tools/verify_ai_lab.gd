extends SceneTree

const AIContent = preload("res://scripts/ai_content.gd")
const Training = preload("res://scripts/ai/training.gd")
const Program = preload("res://scripts/program.gd")

var failures := 0
var routes := {}
var samples := 0
var goals := 0

func _initialize() -> void:
	for chapter in range(11, 14):
		for number in range(1, 21):
			verify_level(chapter, number)
	print("AI 教学验证：%d 条航线、%d 张样本、%d 个目标，失败 %d" % [routes.size(), samples, goals, failures])
	quit(1 if failures > 0 else 0)

func check(condition: bool, context: String) -> void:
	if not condition:
		printerr("失败了 ", context)
		failures += 1

func verify_level(chapter: int, number: int) -> void:
	var level: Dictionary = AIContent.build(chapter, number)
	var config: Dictionary = level.ai_config
	var context: String = "%s %s" % [level.model_name, level.name]
	var route: String = "\n".join(level.map)
	check(not routes.has(route), context + " 重复航线")
	routes[route] = true
	var tiles := {}
	var start := Vector2i(-1, -1)
	for y in level.map.size():
		var row: String = level.map[y]
		for x in row.length():
			if row[x] != ".":
				tiles[Vector2i(x, y)] = true
			if row[x] == "S":
				start = Vector2i(x, y)
	var program := Program.new()
	var features := {"start": start, "model_name": level.model_name, "goal": level.goal, "model_ready": true}
	program.run(level.source, tiles, {}, {}, Vector2i(-9999, -9999), features)
	check(program.error.is_empty() and program.position == level.goal and program.model_called, context + " " + program.error)
	check(program.metric_moves() == level.step_target and program.move_count + 1 == tiles.size(), context + " 步数或自交")
	check(level.code_target == level.source.split("\n").size(), context + " 行数")
	features.model_ready = false
	program.run(level.source, tiles, {}, {}, Vector2i(-9999, -9999), features)
	check(not program.model_called and not program.error.is_empty(), context + " 不应允许未训练模型通关")
	var truth: Array = config.frames
	for frame: Array in truth:
		samples += 1
		var seen := {}
		for target: Dictionary in frame:
			var rect: Rect2 = target.rect
			check(rect.has_area() and Rect2(Vector2.ZERO, Training.CANVAS).encloses(rect), context + " 标注越界")
			check(config.labels.has(target.kind), context + " 类别丢失")
			seen[target.kind] = true
			goals += 1
		check(seen.size() == config.labels.size(), context + " 样本缺少某类目标")
	var valid := Training.evaluate(config, truth, config.best_rate, config.best_batch)
	check(valid.passed and valid.accuracy == 100, context + " 最优样例未达满分")
	var empty := Training.evaluate(config, [], config.best_rate, config.best_batch)
	check(not empty.passed and empty.accuracy == 0, context + " 空标注通过")
	var repeated: Array = truth.duplicate(true)
	repeated[0].append(repeated[0][0])
	check(Training.evaluate(config, repeated, config.best_rate, config.best_batch).accuracy < 100, context + " 重复框未扣分")
	var bad: Array = truth.duplicate(true)
	for frame: Array in bad:
		for box: Dictionary in frame:
			box.kind = "错误类别"
	check(not Training.evaluate(config, bad, config.best_rate, config.best_batch).passed, context + " 类别错误通过")
	if config.rate_active or config.batch_active:
		check(not Training.evaluate(config, truth, config.rate, config.batch).passed, context + " 不调参已达标")
	if not config.annotate:
		check(Training.evaluate(config, config.initial, config.best_rate, config.best_batch).passed, context + " 预标注未达标")
