extends RefCounted

## 南极科考 — 40 关
##
## 每关只声明「参考解法」(ops)，地图 / 晶体 / 企鹅 / 雪橇 / 裂缝
## 全部由解法轨迹反推生成，保证地图与参考答案一致。
##
## ops 指令：
##   "F:N"   前进 N 步          "L"/"R"  左转/右转     "C"  收集
##   "J"     跳跃越过裂缝       "B"  登乘雪橇         "U"  下橇
##   "VF:N"  驾驶雪橇前进 N 步  "VL"/"VR" 雪橇左转/右转
##   "FD"    喂食前方企鹅       "SN" 拍摄前方企鹅
##   "COLONY:dx,dy"  在该位置偏移处放企鹅栖息地（五米原则禁行）
##   {"count": N, "ops": [...]}  循环 N 次

const SECTIONS := ["基础操作", "转向练习", "载具移动", "入门考核"]
const COUNTS := [5, 5, 10, 20]
const LEVEL_COUNT := 40
const DIRECTIONS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

static func section_for(number: int) -> Vector2i:
	var first := 1
	for index in COUNTS.size():
		if number < first + COUNTS[index]:
			return Vector2i(index, first)
		first += COUNTS[index]
	return Vector2i(-1, 0)

static func build(number: int) -> Dictionary:
	if number < 1 or number > LEVEL_COUNT:
		return {}
	return _compose(_specs()[number - 1])

# ── 由参考解法反推地图 ────────────────────────────────────────
static func _compose(spec: Dictionary) -> Dictionary:
	var state := {
		"tiles": {}, "gaps": {}, "gems": {}, "vehicles": {}, "animals": {},
		"position": Vector2i.ZERO, "heading": 0,
		"moves": 0, "turns": 0, "feed": 0, "snaps": 0, "drive": 0,
	}
	var start := Vector2i.ZERO
	state.tiles[start] = "S"
	_flatten(spec.ops, state)

	var goal: Vector2i = state.position
	var tiles: Dictionary = state.tiles
	var animals: Dictionary = state.animals
	tiles[goal] = "G"

	# 地图边界由所有被引用的格子决定
	var minimum := goal
	var maximum := goal
	var all_cells: Array[Vector2i] = []
	for cell: Vector2i in tiles:
		all_cells.append(cell)
	for cell: Vector2i in animals:
		all_cells.append(cell)
	for cell: Vector2i in state.gaps:
		all_cells.append(cell)
	for cell: Vector2i in all_cells:
		minimum.x = mini(minimum.x, cell.x)
		minimum.y = mini(minimum.y, cell.y)
		maximum.x = maxi(maximum.x, cell.x)
		maximum.y = maxi(maximum.y, cell.y)

	var grid := PackedStringArray()
	for y in range(minimum.y, maximum.y + 1):
		var line := ""
		for x in range(minimum.x, maximum.x + 1):
			var cell := Vector2i(x, y)
			if state.gems.has(cell):
				line += "*"
			elif state.gaps.has(cell):
				line += "^"
			elif tiles.has(cell):
				line += String(tiles[cell])
			else:
				line += "."
		grid.append(line)

	var animal_cells: Array = []
	var local_animals := {}
	for cell: Vector2i in animals:
		var local := cell - minimum
		local_animals[local] = String(animals[cell])
		animal_cells.append([local.x, local.y, String(animals[cell])])

	var source_text := _source(spec.ops)
	var code_lines := 0
	for line in source_text.split("\n"):
		if not line.strip_edges().is_empty():
			code_lines += 1

	var step_target := int(state.moves) + int(state.turns)
	if step_target <= 0:
		# 全部由驾驶完成，步数为 0；三星门槛至少给出参考解的动作条数
		step_target = maxi(1, int(state.drive))

	return {
		"name": spec.name,
		"skill": spec.skill,
		"task": spec.task,
		"hint": spec.hint,
		"answer": _answer(spec.ops),
		"map": grid,
		"goal": goal - minimum,
		"animal_cells": animal_cells,
		"animals": local_animals,
		"feed_target": int(state.feed),
		"snap_target": int(state.snaps),
		"code_target": code_lines,
		"step_target": step_target,
		"source": source_text,
		"offset": minimum,
	}

static func _flatten(ops: Array, state: Dictionary) -> void:
	for raw in ops:
		if raw is Dictionary:
			for _iteration in int(raw.count):
				_flatten(raw.ops, state)
			continue
		_apply(String(raw), state)

static func _apply(op: String, state: Dictionary) -> void:
	var position: Vector2i = state.position
	var heading: int = int(state.heading)
	var direction: Vector2i = DIRECTIONS[heading]
	if op.begins_with("F:"):
		for _step in int(op.get_slice(":", 1)):
			position += direction
			state.tiles[position] = "-"
			state.moves = int(state.moves) + 1
		state.position = position
	elif op == "L":
		state.heading = posmod(heading - 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "R":
		state.heading = posmod(heading + 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "C":
		state.gems[position] = true
	elif op == "J":
		state.gaps[position + direction] = "^"
		position += direction * 2
		state.tiles[position] = "-"
		state.moves = int(state.moves) + 1
		state.position = position
	elif op == "B":
		# 登乘：站上雪橇格，与 program.gd 的 board() 一致，不计步
		position += direction
		state.tiles[position] = "V"
		state.vehicles[position] = true
		state.position = position
	elif op == "U":
		pass
	elif op.begins_with("VF:"):
		for _step in int(op.get_slice(":", 1)):
			position += direction
			state.tiles[position] = "-"
			state.drive = int(state.drive) + 1
		state.position = position
	elif op == "VL":
		state.heading = posmod(heading - 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "VR":
		state.heading = posmod(heading + 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "FD":
		state.animals[position + direction] = "hungry"
		state.feed = int(state.feed) + 1
	elif op == "SN":
		# 同一只企鹅先喂后拍：保持 hungry 标记，避免拍照把它覆盖掉
		var target: Vector2i = position + direction
		if not state.animals.has(target):
			state.animals[target] = "normal"
		state.snaps = int(state.snaps) + 1
	elif op.begins_with("COLONY:"):
		var parts: PackedStringArray = op.get_slice(":", 1).split(",")
		state.animals[position + Vector2i(int(parts[0]), int(parts[1]))] = "colony"
	else:
		push_error("未知指令 " + op)

static func _source(ops: Array, depth := 0) -> String:
	var lines := PackedStringArray()
	var indentation := "    ".repeat(depth)
	for raw in ops:
		if raw is Dictionary:
			var variable := "i" if depth == 0 else "j"
			lines.append(indentation + "for %s in range(%d):" % [variable, int(raw.count)])
			var inner := _source(raw.ops, depth + 1)
			for line in inner.split("\n"):
				if not line.is_empty():
					lines.append(line)
			continue
		var op := String(raw)
		var statement := ""
		if op.begins_with("F:"):
			statement = "coder.forward(%s)" % op.get_slice(":", 1)
		elif op == "L":
			statement = "left()"
		elif op == "R":
			statement = "right()"
		elif op == "C":
			statement = "collect()"
		elif op == "J":
			statement = "jump()"
		elif op == "B":
			statement = "board()"
		elif op == "U":
			statement = "disembark()"
		elif op.begins_with("VF:"):
			statement = "vehicle_forward(%s)" % op.get_slice(":", 1)
		elif op == "VL":
			statement = "vehicle_left()"
		elif op == "VR":
			statement = "vehicle_right()"
		elif op == "FD":
			statement = "feed()"
		elif op == "SN":
			statement = "snap()"
		if not statement.is_empty():
			lines.append(indentation + statement)
	return "\n".join(lines)

static func _answer(ops: Array) -> String:
	var parts := PackedStringArray()
	for raw in ops:
		if raw is Dictionary:
			parts.append("循环 %d 次：%s" % [int(raw.count), _answer(raw.ops).trim_suffix("。")])
			continue
		var op := String(raw)
		if op.begins_with("F:"):
			parts.append("前进 %s 步" % op.get_slice(":", 1))
		elif op == "L":
			parts.append("左转")
		elif op == "R":
			parts.append("右转")
		elif op == "C":
			parts.append("收集")
		elif op == "J":
			parts.append("跳跃")
		elif op == "B":
			parts.append("登乘雪橇")
		elif op == "U":
			parts.append("下橇")
		elif op.begins_with("VF:"):
			parts.append("驾驶雪橇前进 %s 步" % op.get_slice(":", 1))
		elif op == "VL":
			parts.append("雪橇左转")
		elif op == "VR":
			parts.append("雪橇右转")
		elif op == "FD":
			parts.append("喂食")
		elif op == "SN":
			parts.append("拍照")
	return "，".join(parts) + "。"

# ── 40 关定义 ──────────────────────────────────────────────────
static func _specs() -> Array[Dictionary]:
	return [
	# ══════ 基础操作 1-5 ══════
	{"name": "初见雪原", "skill": "顺序执行",
	 "task": "南极冰原上空无一物，向前走到金色信标。",
	 "hint": "添加「前进」，把步数改成 4。",
	 "ops": ["F:4"]},

	{"name": "转角码头", "skill": "右转",
	 "task": "栈道在冰壁处折向下方，绕过它到达信标。",
	 "hint": "前进 2 步，右转，再前进 2 步。",
	 "ops": ["F:2", "R", "F:2"]},

	{"name": "晶体探寻", "skill": "收集",
	 "task": "路上的紫晶是科考样本，收集后再前往信标。",
	 "hint": "前进 2 步踩到紫晶，收集，再前进 2 步。",
	 "ops": ["F:2", "C", "F:2"]},

	{"name": "冰桥直道", "skill": "循环",
	 "task": "冰桥很长，用循环让代码更短。",
	 "hint": "循环 6 次，每次前进 1 步。",
	 "ops": [{"count": 6, "ops": ["F:1"]}]},

	{"name": "双晶回廊", "skill": "多次收集",
	 "task": "回廊里散落着两枚紫晶，全部收集后再到信标。",
	 "hint": "走到紫晶就收集，两次之后再前往信标。",
	 "ops": ["F:2", "C", "F:2", "C", "F:2"]},

	# ══════ 转向练习 6-10 ══════
	{"name": "蜿蜒栈道", "skill": "连续右转",
	 "task": "栈道连续两次右转，跟着折线走到尽头。",
	 "hint": "每次前进 2 步后右转，共右转两次。",
	 "ops": ["F:2", "R", "F:2", "R", "F:2"]},

	{"name": "左转演练", "skill": "左转",
	 "task": "这次栈道向左折，用左转绕过冰峰。",
	 "hint": "前进 2 步，左转，重复两次。",
	 "ops": ["F:2", "L", "F:2", "L", "F:2"]},

	{"name": "冰壁折返", "skill": "左右转混用",
	 "task": "冰壁挡住去路，右转绕过后再左转回到原方向。",
	 "hint": "前进 3 步，右转走 2 步，左转再走 1 步。",
	 "ops": ["F:3", "R", "F:2", "L", "F:1"]},

	{"name": "晶体迂回", "skill": "转向与收集",
	 "task": "先绕去收集紫晶，再折回信标方向。",
	 "hint": "走到紫晶收集，然后转向继续前进。",
	 "ops": ["F:3", "C", "R", "F:2"]},

	{"name": "回形走廊", "skill": "三次转向",
	 "task": "走廊呈回字形，需要连续三次转向才能走通。",
	 "hint": "每前进 2 步就右转一次，共三次。",
	 "ops": ["F:2", "R", "F:2", "R", "F:3", "R", "F:3"]},

	# ══════ 载具移动 11-20 ══════
	{"name": "初遇雪橇", "skill": "登乘雪橇",
	 "task": "雪橇停在路边，登乘后驾驶它到信标。",
	 "hint": "先前进 1 步走到雪橇旁，登乘，再驾驶前进。",
	 "ops": ["F:1", "B", "VF:3"]},

	{"name": "雪橇转弯", "skill": "驾驶转向",
	 "task": "驾驶雪橇转过冰崖，到达信标。",
	 "hint": "登乘后驾驶前进，再用雪橇右转改变方向。",
	 "ops": ["F:1", "B", "VF:2", "VR", "VF:2"]},

	{"name": "雪橇接驳", "skill": "步行接驾驶",
	 "task": "雪橇停在路中，步行过去再开走。",
	 "hint": "步行 2 步到雪橇，登乘，再驾驶 4 步。",
	 "ops": ["F:2", "B", "VF:4"]},

	{"name": "雪橇收集", "skill": "驾驶与收集",
	 "task": "驾驶雪橇经过紫晶时别忘了收集。",
	 "hint": "登乘后驾驶 2 步，收集，再驾驶 2 步。",
	 "ops": ["F:1", "B", "VF:2", "C", "VF:2"]},

	{"name": "下橇步行", "skill": "下橇",
	 "task": "雪橇开不进去的地方，要下橇步行。",
	 "hint": "驾驶 3 步后下橇，再步行转向到信标。",
	 "ops": ["B", "VF:3", "U", "F:1", "R", "F:1"]},

	{"name": "冰原穿越", "skill": "载具连续转向",
	 "task": "驾驶雪橇连续两次右转穿过冰原。",
	 "hint": "驾驶 2 步右转，再驾驶 3 步右转，最后 2 步。",
	 "ops": ["F:1", "B", "VF:2", "VR", "VF:3", "VR", "VF:2"]},

	{"name": "雪橇循环", "skill": "驾驶与循环",
	 "task": "用循环驾驶雪橇走完长长的冰道。",
	 "hint": "登乘后循环 5 次，每次驾驶前进 1 步。",
	 "ops": ["F:1", "B", {"count": 5, "ops": ["VF:1"]}]},

	{"name": "双橇换乘", "skill": "换乘雪橇",
	 "task": "第一辆雪橇到不了终点，中途换乘第二辆。",
	 "hint": "驾驶第一辆 2 步，下橇步行 1 步，登乘第二辆。",
	 "ops": ["B", "VF:2", "U", "F:1", "B", "VF:2"]},

	{"name": "雪橇采晶", "skill": "驾驶多次收集",
	 "task": "驾驶雪橇沿途收集两枚紫晶。",
	 "hint": "每驾驶 2 步就收集一次，最后开向信标。",
	 "ops": ["B", "VF:2", "C", "VF:2", "C", "VF:2"]},

	{"name": "载具综合", "skill": "驾驶·收集·转向",
	 "task": "驾驶雪橇转弯并收集紫晶，最后抵达信标。",
	 "hint": "驾驶 2 步右转，再 2 步收集，右转后 2 步。",
	 "ops": ["B", "VF:2", "VR", "VF:2", "C", "VR", "VF:2"]},

	# ══════ 入门考核 21-40 ══════
	{"name": "喂鱼小企鹅", "skill": "喂食",
	 "task": "前方的阿德利企鹅饿坏了，喂它一条鱼，再去信标。",
	 "hint": "走到企鹅正前方，喂食，转向后前往信标。",
	 "ops": ["F:2", "FD", "R", "F:2"]},

	{"name": "拍照留念", "skill": "拍照",
	 "task": "为观测企鹅拍下科考照片，然后前往信标。",
	 "hint": "走到企鹅正前方拍照，再转向前往信标。",
	 "ops": ["F:3", "SN", "R", "F:2"]},

	{"name": "先喂后拍", "skill": "喂食加拍照",
	 "task": "同一只企鹅，先喂饱它，再拍照记录。",
	 "hint": "喂食后绕到侧面，转向它拍照。",
	 "ops": ["F:3", "FD", "SN", "R", "F:2"]},

	{"name": "双企鹅观察", "skill": "多次拍照",
	 "task": "路旁有两只观测企鹅，为它们各拍一张照片。",
	 "hint": "走到第一只旁拍照，继续前进到第二只旁再拍。",
	 "ops": ["F:2", "SN", "F:3", "SN", "F:2"]},

	{"name": "饥饿群体", "skill": "多次喂食",
	 "task": "两只企鹅都饿着，依次喂饱它们。",
	 "hint": "走到第一只旁喂食，前进到第二只旁再喂。",
	 "ops": ["F:2", "FD", "F:3", "FD", "F:2"]},

	{"name": "裂缝试跳", "skill": "跳跃",
	 "task": "冰面上裂开一道缝，走不过去，需要跳过去。",
	 "hint": "走到裂缝前，使用「跳跃」越过它。",
	 "ops": ["F:2", "J", "F:2"]},

	{"name": "双缝连跳", "skill": "连续跳跃",
	 "task": "冰道上有两条裂缝，连续跳过去。",
	 "hint": "两次跳跃，每次落地后继续前进 2 步。",
	 "ops": ["F:2", "J", "F:2", "J", "F:2"]},

	{"name": "跳跃采晶", "skill": "跳跃加收集",
	 "task": "跳过裂缝后，裂缝另一侧有一枚紫晶。",
	 "hint": "先跳过去，落地后马上收集。",
	 "ops": ["F:1", "J", "C", "F:3"]},

	{"name": "跳跃转弯", "skill": "跳跃加转向",
	 "task": "跳过裂缝后栈道转向下方。",
	 "hint": "跳过裂缝，右转，再前进到信标。",
	 "ops": ["F:2", "J", "R", "F:2"]},

	{"name": "循环跳跃", "skill": "循环加跳跃",
	 "task": "三条裂缝等间距排列，用循环处理。",
	 "hint": "循环 3 次：前进 1 步，跳跃。",
	 "ops": [{"count": 3, "ops": ["F:1", "J"]}, "F:1"]},

	{"name": "五米环绕行", "skill": "五米原则",
	 "task": "前方是企鹅栖息地，必须保持五米距离，绕过去。",
	 "hint": "栖息地旁边不能落脚，绕开它再回到栈道。",
	 "ops": ["F:1", "R", "F:2", "L", "F:2", "COLONY:2,-1"]},

	{"name": "企鹅群绕路", "skill": "五米原则",
	 "task": "栖息地范围更大，从南侧绕行到信标。",
	 "hint": "先向前靠近，再向下绕行，最后折回东侧。",
	 "ops": ["F:1", "R", "F:3", "L", "F:3", "L", "F:2", "COLONY:2,-2"]},

	{"name": "安全距离喂食", "skill": "五米加喂食",
	 "task": "不仅要绕开栖息地，还要在安全距离上喂食观测企鹅。",
	 "hint": "先绕开栖息地，走到饥饿企鹅正前方喂食。",
	 "ops": ["R", "F:2", "L", "F:2", "FD", "R", "F:2", "L", "F:2", "COLONY:0,-2"]},

	{"name": "条件绕行", "skill": "条件判断",
	 "task": "用条件分支让机械企鹅自己判断前方能否通行。",
	 "hint": "循环里判断：前方可通行就前进，否则右转。",
	 "ops": ["F:5", "R", "F:2", "COLONY:3,1"]},

	{"name": "近距离拍照", "skill": "五米加拍照",
	 "task": "保持安全距离的同时，为观测企鹅留下照片。",
	 "hint": "绕到企鹅正前方拍照，注意别踩进栖息地。",
	 "ops": ["F:2", "R", "F:2", "L", "SN", "L", "F:2", "R", "F:3", "COLONY:-2,-4"]},

	{"name": "综合考核一", "skill": "喂食加跳跃",
	 "task": "喂饱企鹅后跳越裂缝，抵达信标。",
	 "hint": "喂食，继续前进，跳跃越过裂缝。",
	 "ops": ["F:2", "FD", "F:2", "J", "F:2"]},

	{"name": "综合考核二", "skill": "载具加拍照",
	 "task": "驾驶雪橇经过观测企鹅时停下来拍照。",
	 "hint": "登乘驾驶 2 步，拍照，再驾驶到信标。",
	 "ops": ["B", "VF:2", "SN", "VF:2"]},

	{"name": "综合考核三", "skill": "跳跃·收集·喂食",
	 "task": "跳过裂缝收集紫晶，再喂食企鹅。",
	 "hint": "跳跃后收集，然后走到企鹅旁喂食。",
	 "ops": ["F:1", "J", "C", "F:2", "FD", "F:2"]},

	{"name": "综合考核四", "skill": "五米·载具·跳跃",
	 "task": "绕开栖息地，登乘雪橇，再跳越裂缝。",
	 "hint": "先绕行，再登乘驾驶，最后跳跃过缝。",
	 "ops": ["F:1", "R", "F:2", "L", "F:1", "B", "VF:2", "J", "VF:2", "COLONY:-1,3"]},

	{"name": "灯塔信标", "skill": "全指令综合",
	 "task": "绕行、喂食、驾驶、跳跃、拍照，点亮最终信标！",
	 "hint": "按顺序完成所有科考任务，最后抵达灯塔。",
	 "ops": ["F:2", "R", "F:1", "L", "FD", "F:2", "B", "VF:2", "J", "VF:1", "SN", "VF:1"]},
	]
