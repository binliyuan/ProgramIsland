extends SceneTree

## 逐关验证：用每关自带的参考解 source 实际执行，
## 检查 (1) 无报错 (2) 到达终点 (3) 晶体收全 (4) 喂食/拍照达标

const CHAPTER := preload("res://scripts/antarctic_chapter.gd")
const Program := preload("res://scripts/program.gd")
const Rules := preload("res://scripts/campaign_rules.gd")

var failures := 0

func _initialize() -> void:
	for number in range(1, CHAPTER.LEVEL_COUNT + 1):
		verify(number)
	print("\n==== %d 关，失败 %d 关 ====" % [CHAPTER.LEVEL_COUNT, failures])
	quit(1 if failures else 0)

func parse_map(level: Dictionary) -> Dictionary:
	var tiles := {}
	var gems := {}
	var vehicles := {}
	var start := Vector2i(-1, -1)
	var rows: Array = level.map
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			var symbol := line[x]
			var cell := Vector2i(x, y)
			match symbol:
				".", "^":
					continue
				"*":
					tiles[cell] = true
					gems[cell] = true
				"V":
					tiles[cell] = true
					vehicles[cell] = true
				"S":
					tiles[cell] = true
					start = cell
				_:
					tiles[cell] = true
	return {"tiles": tiles, "gems": gems, "vehicles": vehicles, "start": start}

func verify(number: int) -> void:
	var level: Dictionary = CHAPTER.build(number)
	if level.is_empty():
		fail("第 %d 关数据为空" % number)
		return
	var world := parse_map(level)
	if world.start == Vector2i(-1, -1):
		fail("第 %d 关缺少起点 S" % number)
		return

	var program := Program.new()
	program.run(String(level.source), world.tiles, world.gems, level.animals,
		Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 0))

	var problems: Array[String] = []
	if not program.error.is_empty():
		problems.append("执行报错：" + program.error)
	if program.position != level.goal:
		problems.append("停在 %s，目标 %s" % [program.position, level.goal])
	if not program.gems.is_empty():
		problems.append("剩 %d 枚晶体未收" % program.gems.size())
	if program.fed < int(level.feed_target):
		problems.append("喂食 %d/%d" % [program.fed, level.feed_target])
	if program.photographed < int(level.snap_target):
		problems.append("拍照 %d/%d" % [program.photographed, level.snap_target])

	var code_lines: int = level.code_target
	var steps := program.metric_moves()
	# 驾驶不计入步数（与官方「载人状态下被动移动不计步」一致），
	# 所以只校验门槛值本身有效，不要求参考解的步数大于 0
	if code_lines <= 0:
		problems.append("代码行数目标为 0")
	if int(level.step_target) <= 0:
		problems.append("步数目标为 0")
	if steps > int(level.step_target):
		problems.append("步数 %d 超出上限 %d" % [steps, int(level.step_target)])
	if number == 5:
		var compact := Program.new()
		compact.run("coder.forward(2)\ncollect()\ncoder.forward(2)\ncollect()\ncoder.forward(2)", world.tiles,
			world.gems, level.animals, Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 0))
		if code_lines != 7 or program.rows.size() != 7 or program.steps != compact.steps or steps != 6:
			problems.append("逐格走到两枚晶体与每次走两格应走过同一条六格路线")
		for run in [program, compact]:
			if not Rules.failure(level, run).is_empty() or Rules.stars(level, run.rows.size(), run.metric_moves()) != 3:
				problems.append("逐格走和合并前进都应能采齐两枚晶体并获得三星")
	if number == 7:
		var corner := Program.new()
		corner.run("coder.forward(2)\nleft()\ncoder.forward(2)\nleft()", world.tiles, world.gems,
			level.animals, Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 0))
		if not corner.error.is_empty() or corner.position + Vector2i.LEFT * 2 != level.goal \
				or Rules.failure(level, corner).is_empty():
			problems.append("第二次左转后应距信标两格，尚未通关")
		if program.steps != corner.steps + ["move()", "move()"]:
			problems.append("两次左转后还应直走两步到信标")
	if number == 23:
		var feed_index := program.steps.find("feed()")
		if level.feed_target != 1 or level.snap_target != 1 or feed_index < 0 or program.steps.find("snap()") != feed_index + 1:
			problems.append("应给同一只企鹅喂食一次，紧接着原地拍照一次")
		var early_photo := Program.new()
		early_photo.run("coder.forward(3)\nsnap()\nfeed()", world.tiles, world.gems, level.animals,
			Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 0))
		if early_photo.error.is_empty() or early_photo.photographed != 0:
			problems.append("企鹅还没吃到鱼时不能拍照")
	if number == 30:
		var jumps := Program.new()
		jumps.run("for i in range(3):\n    move()\n    jump()", world.tiles, world.gems, level.animals,
			Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 0))
		if not jumps.error.is_empty() or jumps.position + Vector2i.RIGHT != level.goal \
				or Rules.failure(level, jumps).is_empty():
			problems.append("跳过第三条裂缝后应距信标一格，尚未通关")
		if program.steps != jumps.steps + ["move()"] or Rules.stars(level, program.rows.size(), steps) != 3:
			problems.append("循环结束后再前进一步应取得三星")
	if number == 34:
		var filled := String(level.get("starter", "")).replace("if ___:", "if can_move():").replace("___", "right()")
		if filled != level.source or level.answer != filled:
			problems.append("补全探路判断和右转后应与参考程序一致")
		if program.move_count != 7 or program.turn_count != 1 or Rules.stars(level, program.rows.size(), steps) != 3:
			problems.append("按提示探路应前进七步、转向一次并取得三星")
		# 把转角提前，排除记住固定步数、未实际探路的答案。
		var short_path := {Vector2i.ZERO: true, Vector2i.RIGHT: true, Vector2i.ONE: true}
		var probe := Program.new()
		probe.run(filled, short_path, {}, {}, Program.INVALID_CELL, {"goal": Vector2i.ONE})
		if not probe.error.is_empty() or probe.position != Vector2i.ONE or probe.metric_moves() != 3:
			problems.append("提前遇到转角时应自动右转并在信标处停止")

	# 独立求解器校验：从起点做 BFS，确认终点可达（保证关卡不是死局）
	if not reachable_world(world, level):
		problems.append("终点在图论上不可达")

	if problems.is_empty():
		print("✓ %02d %-8s 行%d/步%d  %s" % [number, level.name, code_lines, steps, str(level.map)])
	else:
		failures += 1
		print("✗ %02d %-8s %s" % [number, level.name, "；".join(problems)])
		print("      source: %s" % String(level.source).replace("\n", " | "))
		print("      map: %s  goal=%s" % [str(level.map), level.goal])

# 可达性：普通格子可走，栖息地及其八邻禁行，裂缝需跳跃跨过
func reachable_world(world: Dictionary, level: Dictionary) -> bool:
	var tiles: Dictionary = world.tiles
	var blocked := {}
	for cell: Vector2i in level.animals:
		if String(level.animals[cell]) != "colony":
			continue
		for offset in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
				Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			blocked[cell + offset] = true
	var seen := {world.start: true}
	var queue: Array[Vector2i] = [world.start]
	var goal: Vector2i = level.goal
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if current == goal:
			return true
		for direction in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var next: Vector2i = current + direction
			# 普通移动
			if tiles.has(next) and not blocked.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
			# 跳跃：隔一格
			var leap: Vector2i = current + direction * 2
			if tiles.has(leap) and not blocked.has(leap) and not seen.has(leap):
				seen[leap] = true
				queue.append(leap)
	return false

func fail(message: String) -> void:
	failures += 1
	print("✗ " + message)
