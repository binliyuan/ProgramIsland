extends SceneTree

## godot --headless --script res://tools/verify_walkthrough.gd -- --report /tmp/walkthrough.csv
## 不启动主场景，不读写进度。退出码 0 全部通过，1 关卡差异，2 参数或报告写入错误。
const Catalog = preload("res://scripts/ice_chapter.gd")
const Program = preload("res://scripts/program.gd")
const Rules = preload("res://scripts/campaign_rules.gd")
const EXPECTED := 920
const CSV_COLUMNS := [
	"章序", "章节", "节序", "小节", "章内序号", "节内序号", "ID", "知识点", "标题", "题面",
	"起点", "终点", "参考代码行", "填空数", "计分步数", "转向次数", "步行与跳跃", "跳跃次数", "驾驶格数",
	"晶体数", "已收集", "路标数", "已用载具", "下车次数", "已喂食", "已拍照", "模型", "是否成功", "差异"
]
var report: FileAccess
var signature_ids := {}
var checked := 0
var failed := 0
var exercises := 0
var blanks := 0
var actions := 0
var negative_checks := 0
var gem_count := RegEx.create_from_string("拾取 ([0-9]+) 枚晶体")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size() != 2 or args[0] != "--report" or args[1].is_empty() or args[1].begins_with("user://"):
			printerr("用法：-- --report 报告路径.csv")
			quit(2)
			return
		report = FileAccess.open(args[1], FileAccess.WRITE)
		if report == null:
			printerr("无法写入报告 %s，%s" % [args[1], error_string(FileAccess.get_open_error())])
			quit(2)
			return
		report.store_csv_line(PackedStringArray(CSV_COLUMNS))
	for chapter in Catalog.CHAPTER_COUNT:
		var first := checked
		var before := failed
		for ordinal in range(1, Catalog.chapter_level_count(chapter) + 1):
			_audit(chapter, ordinal)
		print("%02d %s　通过 %d/%d" % [chapter + 1, Catalog.chapter_title(chapter),
			checked - first - (failed - before), checked - first])
	if report:
		report.flush()
		var io_error := report.get_error()
		report.close()
		if io_error != OK:
			printerr("报告写入失败：", error_string(io_error))
			quit(2)
			return
		print("逐关报告 ", args[1])
	print("关卡 %d/%d，题面及解法组合 %d，填空题 %d 道共 %d 处，回放 %d 个动作，反向判定 %d 项。" %
		[checked - failed, checked, signature_ids.size(), exercises, blanks, actions, negative_checks])
	if checked != EXPECTED:
		printerr("期望 %d 关，实际 %d 关。" % [EXPECTED, checked])
	quit(1 if checked != EXPECTED or failed else 0)

# 删除注释、空行和行末空白，保留语句缩进及带引号的内容。
func _code(source: String) -> PackedStringArray:
	var lines := PackedStringArray()
	for raw in source.split("\n"):
		var line := raw.replace("\t", "    ")
		var quote := ""
		for i in line.length():
			if quote.is_empty() and line[i] == "#":
				line = line.left(i)
				break
			if line[i] in ["'", "\""]:
				if quote.is_empty():
					quote = line[i]
				elif quote == line[i]:
					quote = ""
		line = line.strip_edges(false)
		if not line.is_empty():
			lines.append(line)
	return lines

# 只允许替换 ___，固定文本、换行、缩进均须保留。独占一行的空可接收同级的多条
# 指令（例如连续两次右转），行内空则必须在这一行填入非空内容。
func _check_exercise(level: Dictionary, source: PackedStringArray, issues: Array[String]) -> int:
	var starter := _code(level.get("starter", ""))
	if level.has("model_name"):
		var call := "car0.callModel('%s')" % level.model_name
		if starter != PackedStringArray([call]) or source.is_empty() or source[-1] != call or not level.model_name in level.task:
			issues.append("模型名或终点调用与题面不符")
		return 0
	var holes := "\n".join(starter).count("___")
	if level.chapter < 2 and holes == 0:
		return 0
	exercises += 1
	blanks += holes
	if holes == 0 or _code(level.answer) != source or "___" in level.source:
		issues.append("缺少填空或参考答案与参考程序不同")
		return holes
	var pattern := PackedStringArray()
	for line in starter:
		if line.strip_edges() == "___":
			var indent := line.left(line.length() - 3)
			pattern.append(indent + "(\\S[^\\n]*(?:\\n" + indent + "\\S[^\\n]*)*?)")
		else:
			var literal := line.replace("\\E", "\\E\\\\E\\Q")
			pattern.append("\\Q" + literal.replace("___", "\\E(\\S(?:[^\\n]*?\\S)?)\\Q") + "\\E")
	var matcher := RegEx.new()
	if matcher.compile("\\A" + "\n".join(pattern) + "\\z") != OK:
		issues.append("无法解析填空位置")
		return holes
	var result := matcher.search("\n".join(source))
	if not result or result.get_group_count() != holes:
		issues.append("初始程序无法只通过填空还原参考程序")
	return holes

# 仅由最终地图和可见任务元素构建初始状态，不从关卡生成器或参考轨迹读取路径。
class Walk:
	var issues: Array[String] = []
	var start := Vector2i(-1, -1)
	var goal := Vector2i(-1, -1)
	var tiles := {}
	var gaps := {}
	var markers := {}
	var crystals := {}
	var animals := {}
	var parked := {}
	var position := Vector2i.ZERO
	var facing := Vector2i.RIGHT
	var vehicle: Variant = null
	var visited := {}
	var photos := {}
	var used := {}
	var turns := 0
	var moves := 0
	var jumps := 0
	var drive := 0
	var collected := 0
	var fed := 0
	var stops := 0
	var models := 0
	var step := 0

	func expect(ok: bool, message: String) -> void:
		if not ok:
			issues.append(("动作 %d " % step if step > 0 else "") + message)

	func read_map(level: Dictionary) -> void:
		var icons := {}
		for y in level.map.size():
			var row := String(level.map[y])
			for x in row.length():
				var p := Vector2i(x, y)
				match row[x]:
					".": continue
					"^":
						gaps[p] = true
						continue
					"S":
						expect(start.x < 0, "重复起点")
						start = p
					"G":
						expect(goal.x < 0, "重复终点")
						goal = p
					"V": parked[p] = p
					"*": icons[p] = true
					"-": pass
					_: expect(false, "未知地块 %s" % row[x])
				tiles[p] = true
		expect(start.x >= 0 and goal.x >= 0 and start != goal, "缺少独立起点或终点")
		expect(goal == level.goal, "地图 G 与目标坐标不符")
		for entry in level.gem_cells:
			var p := Vector2i(entry[0], entry[1])
			expect(tiles.has(p) and not crystals.has(p), "晶体坐标重复或不在路上 %s" % p)
			expect(icons.has(p) or p in [start, goal] or parked.has(p), "路上晶体标记缺失 %s" % p)
			crystals[p] = true
		expect(crystals.has_all(icons.keys()), "地图晶体未列入 gem_cells")
		for entry in level.animal_cells:
			var p := Vector2i(entry[0], entry[1])
			expect(not animals.has(p) and entry[2] in ["hungry", "normal", "colony"], "企鹅信息异常 %s" % p)
			animals[p] = entry[2]
		expect(animals == level.animals, "企鹅坐标或状态与地图数据不符")
		for point: Vector2i in level.get("checkpoints", []):
			expect(tiles.has(point) and not markers.has(point), "路标坐标异常 %s" % point)
			markers[point] = true
		expect(parked.size() == level.vehicle_target, "地图载具数与任务不符")
		position = start
		visited[start] = true

	# 不调用 Program 的方向、通行或计分方法。载具按首次停放位置识别，换乘不能重复计数。
	func replay(level: Dictionary, steps: Array[String]) -> void:
		var before := issues.size()
		var pickup_due := false
		for action in steps:
			step += 1
			var ahead := position + facing
			expect(not pickup_due or action == "collect()", "自动拾取动作缺失")
			pickup_due = false
			match action:
				"left()", "right()", "vehicle_left()", "vehicle_right()":
					expect(vehicle != null or not action.begins_with("vehicle_"), "未登车就转动车辆")
					var clockwise := Vector2i(-facing.y, facing.x)
					facing = clockwise if action.ends_with("right()") else -clockwise
					turns += 1
				"board()":
					expect(vehicle == null and parked.has(ahead), "登车位置错误 %s" % ahead)
					vehicle = parked.get(ahead)
					parked.erase(ahead)
					position = ahead
				"disembark()":
					expect(vehicle != null and not parked.has(position), "下车位置或状态错误")
					parked[position] = vehicle
					vehicle = null
					stops += 1
				"move()", "backward()", "vehicle_forward()", "jump()":
					if action == "vehicle_forward()":
						expect(vehicle != null, "未登车就驾驶")
						used[vehicle] = true
						drive += 1
					else:
						expect(vehicle == null or action == "jump()", "乘车时不能步行")
						moves += 1
					if action == "jump()":
						expect(gaps.has(ahead), "跳跃未经过裂缝")
						ahead += facing
						jumps += 1
					position = position - facing if action == "backward()" else ahead
					pickup_due = level.get("auto_collect", false) and crystals.has(position)
				"collect()":
					expect(crystals.erase(position), "晶体不存在或重复拾取 %s" % position)
					collected += 1
				"feed()":
					expect(animals.get(ahead) == "hungry", "前方没有饥饿企鹅")
					animals[ahead] = "fed"
					fed += 1
				"snap()":
					expect(animals.get(ahead) in ["normal", "fed"] and not photos.has(ahead), "拍摄目标不符或重复拍照")
					photos[ahead] = true
				"model()":
					expect(level.has("model_name") and position == goal, "未在指定终点调用模型")
					models += 1
				_: expect(false, "无法识别动作 " + action)
			expect(tiles.has(position), "驶离地图 %s" % position)
			for p: Vector2i in animals:
				if animals[p] == "colony":
					var delta := p - position
					expect(delta.length_squared() > 2, "进入栖息地保护范围")
			visited[position] = true
			if issues.size() > before:
				break
		step = 0
		expect(not pickup_due and crystals.is_empty(), "晶体未收齐")
		expect(position == goal, "回放未到终点")
		expect(visited.has_all(markers.keys()), "遗漏路标")
		expect(fed == level.feed_target and photos.size() == level.snap_target, "喂食或拍照任务未完成")
		expect(used.size() == level.vehicle_target and stops == level.stop_target, "驾驶或下车任务未完成")
		expect(models == int(level.has("model_name")), "模型调用次数不符")

	func compare(program: Program) -> void:
		var directions := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
		expect(program.position == position and program.heading == directions.find(facing), "回放位置或朝向与解释器不同")
		expect(program.visited == visited and program.gems == crystals, "经过的格子或剩余晶体与解释器不同")
		expect(program.animals == animals and program.photographed_cells == photos, "企鹅状态或拍照点与解释器不同")
		expect(program.fed == fed and program.photographed == photos.size(), "喂食或拍照次数与解释器不同")
		expect(program.aboard == (vehicle != null) and program.stops == stops, "乘车状态或下车次数与解释器不同")
		expect(program.vehicles_used == used and program.riding_tiles == parked, "载具身份或停车位置与解释器不同")
		expect(program.model_called == (models > 0), "模型调用标志与解释器不同")
		expect(program.turn_count == turns and program.move_count == moves and program.metric_ride() == drive, "动作分类计数不同")
		expect(program.metric_moves() == moves + turns, "计分步数不同")

# 对达标状态一次只去掉一个条件，防止某个任务条件从实际通关判定中悄悄消失。
func _test_failures(level: Dictionary, trace: Walk) -> void:
	var success := {
		"error": "", "gems": trace.crystals, "position": trace.position, "visited": trace.visited,
		"fed": trace.fed, "photographed": trace.photos.size(), "vehicles_used": trace.used,
		"stops": trace.stops, "model_called": trace.models > 0,
	}
	var changes := {"error": "程序中止", "position": trace.start}
	if trace.collected:
		var gem: Array = level.gem_cells[0]
		changes.gems = {Vector2i(gem[0], gem[1]): true}
	if trace.fed:
		changes.fed = trace.fed - 1
	if trace.photos:
		changes.photographed = trace.photos.size() - 1
	if trace.used:
		changes.vehicles_used = trace.used.duplicate()
		changes.vehicles_used.erase(trace.used.keys()[0])
	if trace.stops:
		changes.stops = trace.stops - 1
	if trace.markers:
		changes.visited = trace.visited.duplicate()
		changes.visited.erase(trace.markers.keys()[0])
	if trace.models:
		changes.model_called = false
	trace.expect(Rules.failure(level, success).is_empty(), "回放已完成但未获通关")
	for field: String in changes:
		var attempt := success.duplicate()
		attempt[field] = changes[field]
		trace.expect(not Rules.failure(level, attempt).is_empty(), "缺少 %s 仍获通关" % field)
		negative_checks += 1

func _audit(chapter: int, ordinal: int) -> void:
	checked += 1
	var id := Catalog.level_id(ordinal, chapter)
	var section := Catalog.section_for(ordinal, chapter)
	var level := Catalog.build_id(id)
	var trace := Walk.new()
	var lines := PackedStringArray()
	var holes := 0
	if level.is_empty():
		trace.issues.append("无法加载关卡")
	else:
		lines = _code(level.source)
		holes = _check_exercise(level, lines, trace.issues)
		# 忽略代码中的注释和空行，以及题干、程序里的空格。换标题或换地图不能掩盖重复练习。
		var signature: String = (level.task + "\n" + "\n".join(lines)).replace(" ", "").replace("　", "")
		if signature_ids.has(signature):
			trace.issues.append("题面和解法与 ID %d 相同" % signature_ids[signature])
		else:
			signature_ids[signature] = id
		trace.read_map(level)
		var amount := gem_count.search(level.task)
		if amount:
			trace.expect(amount.get_string(1).to_int() == trace.crystals.size(), "题面晶体数与地图不同")
			trace.expect(level.auto_collect == ("自动拾取" in level.task), "题面拾取方式不符")
	if not level.is_empty():
		var before := trace.issues.size()
		var program := Program.new()
		var features := Rules.features(level, trace.start, trace.parked.duplicate(), 60)
		program.run(level.source, trace.tiles.duplicate(), trace.crystals.duplicate(),
			trace.animals.duplicate(), Program.INVALID_CELL, features)
		var reason := Rules.failure(level, program)
		actions += program.steps.size()
		trace.replay(level, program.steps)
		trace.compare(program)
		trace.expect(reason.is_empty(), "游戏判定：" + reason)
		trace.expect(lines.size() == program.rows.size() and lines.size() <= level.code_target, "参考程序行数不符")
		trace.expect(trace.moves + trace.turns <= level.step_target, "参考程序步数超标")
		if trace.issues.size() == before:
			_test_failures(level, trace)
	var passed := trace.issues.is_empty()
	var diff := "；".join(trace.issues)
	if not passed:
		failed += 1
		printerr("FAIL %02d.%03d ID %d %s　%s" % [chapter + 1, ordinal, id, level.get("name", ""), diff])
	if report:
		var fields := [
			chapter + 1, Catalog.chapter_title(chapter), section.x + 1, Catalog.chapter_sections(chapter)[section.x],
			ordinal, ordinal - section.y + 1, id, level.get("skill", ""), level.get("name", ""), level.get("task", ""),
			trace.start, trace.goal, lines.size(), holes, trace.moves + trace.turns, trace.turns, trace.moves,
			trace.jumps, trace.drive, level.get("gem_cells", []).size(), trace.collected, trace.markers.size(),
			trace.used.size(), trace.stops, trace.fed, trace.photos.size(), level.get("model_name", ""),
			"是" if passed else "否", diff,
		]
		report.store_csv_line(PackedStringArray(fields))
