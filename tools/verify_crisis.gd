extends SceneTree

## 逐关验证：用每关自带的参考解 source 实际执行，
## 检查 (1) 无报错 (2) 到达终点 (3) 晶体收全 (4) 喂食/拍照达标

const CHAPTER := preload("res://scripts/antarctic_crisis.gd")
const Program := preload("res://scripts/program.gd")
const Rules := preload("res://scripts/campaign_rules.gd")
const EXIT_DISTANCES := {3: 1, 4: 3, 5: 2}
const ROUTE_HINTS := {
	47: {"detail": "先走 1 格再跳", "wrong": "coder.forward(3)\nright()\njump()", "error": "裂缝"},
	48: {"detail": "先拍照再右转", "wrong": "coder.forward(2)\nright()\nsnap()", "error": "没有可拍照的企鹅"},
	58: {"detail": "到信标再收集", "wrong": "coder.forward(2)\njump()\ncollect()\nright()\nmove()\ncollect()",
		"error": "脚下没有晶体"},
	59: {"detail": "先循环 2 次", "wrong": "coder.forward(2)\nright()\ncoder.forward(3)\nright()\ncoder.forward(4)",
		"error": "没有道路"},
}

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
	for entry in level.get("gem_cells", []):
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		tiles[cell] = true
		gems[cell] = true
	return {"tiles": tiles, "gems": gems, "vehicles": vehicles, "start": start}

func try_route(level: Dictionary, world: Dictionary, code: String) -> Program:
	var attempt := Program.new()
	attempt.run(code, world.tiles, world.gems, level.animals, Program.INVALID_CELL,
		Rules.features(level, world.start, world.vehicles, 100))
	return attempt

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
		Vector2i(-9999, -9999), {"start": world.start, "vehicle_tiles": world.vehicles})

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
	if EXIT_DISTANCES.has(number):
		var remaining: int = EXIT_DISTANCES[number]
		var loop_only := try_route(level, world, String(level.source).rsplit("\n", true, 1)[0])
		if not loop_only.error.is_empty() or Rules.failure(level, loop_only).is_empty() \
				or level.goal != loop_only.position + Vector2i.RIGHT * remaining:
			problems.append("只执行循环应停在信标前 %d 格" % remaining)
		if not ("循环外再前进 %d 格" % remaining) in level.hint:
			problems.append("提示应说明循环后的直行距离")
		if not Rules.failure(level, program).is_empty() or Rules.stars(level, program.rows.size(), steps) != 3:
			problems.append("完成循环并走到信标应获三星")
	if number == 13:
		var lap := Program.new()
		lap.run("for i in range(4):\n    coder.forward(3)\n    right()", world.tiles, world.gems,
			level.animals, Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 100))
		if not lap.error.is_empty() or lap.position != world.start or lap.visited.size() != 12:
			problems.append("方环四边各走三格后应回到起点")
		if Rules.failure(level, lap).is_empty() or program.steps != lap.steps + ["move()"]:
			problems.append("方环出口距起点还差一格")
	if number == 14:
		var lap := Program.new()
		var route := Rules.features(level, world.start, world.vehicles, 100)
		lap.run("for i in range(4):\n    move()\n    jump()\n    right()", world.tiles, world.gems,
			level.animals, Program.INVALID_CELL, route)
		if route.gaps.size() != 4 or not lap.error.is_empty() or lap.position != world.start:
			problems.append("方形环线每条边应有一条裂缝，跳过四条后回到起点")
		if Rules.failure(level, lap).is_empty() or program.steps != lap.steps + ["move()"]:
			problems.append("绕完一圈后还应前进一格到信标")
		if not "每条边" in level.task or not "循环外再前进一格" in level.hint:
			problems.append("题面和提示应说明每条边的裂缝和循环后的最后一步")
	if number == 19:
		var entrance: Vector2i = world.start + Vector2i.RIGHT
		for offset in [Vector2i(2, 0), Vector2i(2, 2), Vector2i(0, 2)]:
			if not program.visited.has(entrance + offset):
				problems.append("接驳路线没有经过环线转角 %s" % offset)
		if program.metric_ride() != 4 or program.move_count != 5 or program.turn_count != 4:
			problems.append("参考程序应驾驶四格、步行五格，合计右转四次")
		if not Rules.failure(level, program).is_empty():
			problems.append("接驳路线未完成巡查")
		var skip := Program.new()
		skip.run("board()\ndisembark()\nmove()", world.tiles, world.gems, level.animals,
			Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 100))
		if not skip.error.is_empty() or skip.position != level.goal:
			problems.append("测试路线应能在入口下车后一步到达信标")
		elif Rules.failure(level, skip).is_empty():
			problems.append("原地下车直接走到信标不应通过环线巡查")
	if number == 44:
		var direct := Program.new()
		direct.run("right()\nmove()\nright()\nmove()", world.tiles, world.gems, level.animals,
			Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 100))
		if not direct.error.is_empty() or direct.position != level.goal:
			problems.append("测试路线应能从中间横穿冰原到达信标")
		elif Rules.failure(level, direct).is_empty():
			var energy := Rules.energy(level, direct.rows.size(), direct.metric_moves(), 100)
			problems.append("横穿冰原绕过两端仍可通关，获得 %s 能量" % Rules.units(energy))
		for end in [Vector2i(2, 0), Vector2i(-2, 1)]:
			if not level.get("checkpoints", []).has(world.start + end):
				problems.append("冰原折返点 %s 缺少路标" % end)
		if not Rules.failure(level, program).is_empty():
			problems.append("参考程序未能经过全部折返点并抵达信标")
	if number == 45:
		var shortcut := Program.new()
		shortcut.run("coder.backward(1)", world.tiles, world.gems, level.animals,
			Program.INVALID_CELL, Rules.features(level, world.start, world.vehicles, 100))
		if not shortcut.error.is_empty() or shortcut.position != level.goal:
			problems.append("测试捷径应恰好后退一格到达信标")
		elif Rules.failure(level, shortcut).is_empty():
			var energy := Rules.energy(level, shortcut.rows.size(), shortcut.metric_moves(), 100)
			problems.append("后退一步绕过折返点仍可通关，获得 %s 能量" % Rules.units(energy))
		if not Rules.failure(level, program).is_empty():
			problems.append("参考程序未完成蛇形折返")
		for corner in [Vector2i(3, 0), Vector2i(0, 4), Vector2i(-4, 1)]:
			if not level.get("checkpoints", []).has(world.start + corner):
				problems.append("雪道折返点 %s 缺少路标" % corner)
	if ROUTE_HINTS.has(number):
		var route: Dictionary = ROUTE_HINTS[number]
		var wrong := try_route(level, world, route.wrong)
		if not route.error in wrong.error:
			problems.append("错误操作未按预期被拦截：" + route.wrong)
		if not route.detail in level.hint:
			problems.append("路线提示缺少关键步骤：" + route.detail)
		var correct := try_route(level, world, level.source)
		if not Rules.failure(level, correct).is_empty() or Rules.stars(level, correct.rows.size(), correct.metric_moves()) != 3:
			problems.append("按正确顺序行动应获三星")
	if number == 60:
		var sample_lines := {}
		for i in program.steps.size():
			if program.steps[i] == "collect()":
				sample_lines[program.step_lines[i]] = true
		if sample_lines.size() != 1 or program.steps.count("collect()") != 3:
			problems.append("应在同一条循环指令中完成三次采样")
		if code_lines != 10 or steps != 16 or program.photographed != 2:
			problems.append("终关应以 10 行、16 步完成两次拍照并返回信标")
	# 驾驶不计入步数（与官方「载人状态下被动移动不计步」一致），
	# 所以只校验门槛值本身有效，不要求参考解的步数大于 0
	if code_lines <= 0:
		problems.append("代码行数目标为 0")
	if int(level.step_target) <= 0:
		problems.append("步数目标为 0")
	if steps > int(level.step_target):
		problems.append("步数 %d 超出上限 %d" % [steps, int(level.step_target)])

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
