extends RefCounted

## 每个积木保存一行教学语言，修改、换序、执行都使用玩家当前的积木。
## 本模块仅负责生成题目与展示，不参与计算执行结果或判断是否通关。
const SLOT := "___"
const ACTIONS := {
	"move()": "Coder   前进 1 步", "left()": "Coder   左转", "right()": "Coder   右转",
	"coder.left()": "Coder   左转", "coder.right()": "Coder   右转",
	"car0.left()": "小车左转", "car0.right()": "小车右转",
	"jump()": "跳过裂缝", "collect()": "收集晶体", "feed()": "给企鹅喂食", "snap()": "拍摄企鹅",
	"board()": "登乘雪橇", "disembark()": "从雪橇下来",
	"vehicle_left()": "驾驶雪橇左转", "vehicle_right()": "驾驶雪橇右转",
	"break": "退出当前循环", "continue": "进入下一轮循环", "pass": "略过此分支", "else:": "否则",
	"return": "返回调用处", SLOT: "待填积木   ·   选择指令",
}
const PREDICATES := {
	"can_move()": "前方可走", "can_move_right()": "右侧可走", "can_move_left()": "左侧可走",
	"can_move_back()": "后方可走", "at_goal()": "到达终点", "on_crystal()": "脚下有晶体",
	"aboard()": "已登乘", "near_animal()": "附近有企鹅",
}
const MOVES := {
	"coder.forward(": "前进", "coder.backward(": "后退",
	"car0.forward(": "小车前进", "car0.backward(": "小车后退",
	"vehicle_forward(": "驾驶雪橇前进",
}
const PAIRS := [
	["left()", "right()"], ["can_move_left()", "can_move_right()"], ["feed()", "snap()"],
	["board()", "disembark()"], [" == ", " != "], [" >= ", " < "], [" <= ", " > "],
	[" + ", " - "], [" % ", " // "], [" and ", " or "], ["True", "False"],
]
static var _integer := RegEx.create_from_string("\\b[0-9]+\\b")

static func _lines(text: String) -> Array[String]:
	var result: Array[String] = []
	for raw in text.split("\n"):
		var line := raw.replace("\t", "    ").strip_edges(false, true)
		if not line.is_empty() and not line.strip_edges().begins_with("#"):
			result.append(line)
	return result

## Python 部分沿用各课挑选的关键知识点。一个多行填空在这里成为若干独立积木。
static func _lesson_slots(level: Dictionary, lines: Array[String]) -> Array[int]:
	var slots: Array[int] = []
	var given := _lines(level.get("starter", ""))
	for i in given.size():
		if SLOT in given[i]:
			slots.append(i)
	if slots.size() == 1 and given.size() < lines.size():
		for offset in range(1, lines.size() - given.size() + 1):
			slots.append(slots[0] + offset)
	if not slots.is_empty():
		return slots
	# 基础和车辆课突出实际操作，逐步从一个空格增加到多个空格。
	var chapter := int(level.get("chapter", 0))
	var number := int(level.get("number", 1))
	var seed_value := chapter * 101 + number
	var amount := 1 if lines.size() < 4 else (2 if lines.size() < 9 else 3)
	var priorities: Array[int] = []
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.begins_with("for ") or line.begins_with("car0.callModel") and number % 3 == 0:
			priorities.push_front(i)
		elif line in ["jump()", "feed()", "snap()", "collect()", "board()", "disembark()"]:
			priorities.append(i)
		elif line.begins_with("vehicle_") or line.ends_with("left()") or line.ends_with("right()"):
			priorities.append(i)
	# 训练章节保留模型引导，部分关卡让玩家自己放入调用指令。
	if level.has("model_name") and number % 3 != 0:
		amount = mini(amount, lines.size() - 1)
	for i in lines.size():
		var candidate := (seed_value + i) % lines.size()
		if not priorities.has(candidate) and not lines[candidate].strip_edges().begins_with("car0.callModel"):
			priorities.append(candidate)
	for i in mini(amount, priorities.size()):
		slots.append(priorities[i])
	return slots

static func lesson(level: Dictionary) -> Dictionary:
	var lines := _lines(level.get("source", ""))
	var starter: Array[String] = lines.duplicate()
	var free_build: bool = level.get("chapter", -1) == 0 and level.get("number", 0) == 1
	if free_build:
		starter.clear()
	elif not lines.is_empty():
		for index in _lesson_slots(level, lines):
			starter[index] = at_depth(SLOT, lines[index])
	return {"source": "\n".join(lines), "starter": starter,
		"code_target": int(level.get("code_target", lines.size()))}

static func first_slot(blocks: Array, preferred := -1) -> int:
	if preferred >= 0 and preferred < blocks.size() and blocks[preferred].strip_edges() == SLOT:
		return preferred
	for i in blocks.size():
		if blocks[i].strip_edges() == SLOT:
			return i
	return -1

static func at_depth(line: String, like: String) -> String:
	var prefix := like.left(like.length() - like.strip_edges(true, false).length())
	return prefix + line.strip_edges()

## 替代选项采用相同的语言形式，如调整步数、反转判断、改变递推式或改用另一侧。
static func _alternatives(line: String) -> Array[String]:
	var result: Array[String] = []
	for pair in PAIRS:
		for i in 2:
			if pair[i] in line:
				result.append(line.replace(pair[i], pair[1 - i]))
	if line.begins_with("if ") or line.begins_with("while ") or line.begins_with("elif "):
		var key := line.get_slice(" ", 0) + " "
		var test := line.trim_prefix(key).trim_suffix(":")
		var reverse := test.trim_prefix("not ") if test.begins_with("not ") else "not (" + test + ")"
		result.append(key + reverse + ":")
	var found := _integer.search(line)
	if found and not line.contains("'"):
		var value := int(found.get_string())
		for replacement in [value + 1, value - 1 if value > 1 else value + 2]:
			result.append(line.left(found.get_start()) + str(replacement) + line.substr(found.get_end()))
	if line.begins_with("return "):
		result.append("return False")
		result.append("return True")
	elif " = " in line:
		var variable := line.split(" = ")[0]
		result.append(variable + " = 0")
		result.append(variable + " = 1")
	return result

static func _add_option(options: Array[String], line: String) -> void:
	for option in options:
		if caption(option) == caption(line):
			return
	options.append(line)

static func choices(level: Dictionary) -> Array[String]:
	var task := lesson(level)
	var options: Array[String] = []
	var lines := _lines(task.source)
	if lines.is_empty():
		return options
	var needed: Array[String] = []
	if task.starter.is_empty():
		needed.append(lines[0].strip_edges())
	else:
		for i in task.starter.size():
			if task.starter[i].strip_edges() == SLOT:
				_add_option(needed, lines[i].strip_edges())
	options.assign(needed)
	var count := clampi(needed.size() * 2 + 1, 4, 8)
	var variants: Array[Array] = []
	for line in needed:
		var alternatives := _alternatives(line)
		variants.append(alternatives)
		if options.size() < count and not alternatives.is_empty():
			_add_option(options, alternatives[0])
	for alternatives in variants:
		for option: String in alternatives:
			if options.size() < count:
				_add_option(options, option)
	var extras := ["left()", "right()", "coder.forward(1)", "coder.forward(2)", "jump()", "collect()", "feed()", "snap()"]
	if level.has("model_name"):
		extras = ["car0.forward(1)", "car0.right()", "car0.left()", "car0.backward(1)", "car0.forward(2)", "car0.forward(3)", "car0.forward(4)", "car0.forward(5)"]
	for extra: String in extras:
		if options.size() < count:
			_add_option(options, extra)
	# 独立的固定种子让撤销和重开时的选项位置一致，不影响其他场景的随机数。
	var rng := RandomNumberGenerator.new()
	rng.seed = String(task.source).hash() * 7919 + int(level.get("number", 0))
	for i in range(options.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temporary := options[i]
		options[i] = options[j]
		options[j] = temporary
	return options

static func _expression(text: String) -> String:
	for test: String in PREDICATES:
		if test in text:
			text = text.replace(test, PREDICATES[test])
	return text.replace("not ", "非 ").replace(" and ", " 且 ").replace(" or ", " 或 ") \
			.replace("True", "真").replace("False", "假").replace("len(", "长度(") \
			.replace(".pop(", ".取出(").replace(" // ", " 整除 ").replace(" % ", " 取余 ")

static func caption(line: String) -> String:
	var code := line.strip_edges()
	if ACTIONS.has(code):
		return ACTIONS[code]
	if code.begins_with("#"):
		return "提示   " + code.trim_prefix("#").strip_edges()
	for prefix: String in MOVES:
		if code.begins_with(prefix):
			var length := code.trim_prefix(prefix).trim_suffix(")")
			if prefix == "coder.forward(" and length.is_valid_int():
				return "Coder   前进 %s 步" % length
			return "%s %s 步" % [MOVES[prefix], _expression(length)]
	if code.begins_with("car0.callModel("):
		return "调用模型  " + code.trim_prefix("car0.callModel(").trim_suffix(")").replace("'", "").replace('"', "")
	if code.begins_with("def "):
		return "定义函数  " + code.trim_prefix("def ").trim_suffix(":")
	if code.begins_with("for "):
		var pieces := code.trim_prefix("for ").trim_suffix(":").split(" in ", false, 1)
		if pieces.size() == 2:
			var items := pieces[1]
			if items.begins_with("range("):
				var bounds := items.trim_prefix("range(").trim_suffix(")").split(", ")
				if bounds.size() == 1:
					return "重复 %s 次   ·   %s" % [_expression(bounds[0]), pieces[0]]
				var stride := _expression(bounds[2]) if bounds.size() == 3 else "1"
				return "循环 %s 从 %s 到 %s 之前，步长 %s" % [pieces[0], _expression(bounds[0]), _expression(bounds[1]), stride]
			return "依次把 %s 中的值交给 %s" % [_expression(items), pieces[0]]
	for head: String in ["if ", "elif ", "while ", "return "]:
		if code.begins_with(head):
			var expression := _expression(code.trim_prefix(head).trim_suffix(":"))
			match head:
				"if ": return "如果  " + expression
				"elif ": return "否则如果  " + expression
				"while ": return "当 %s 时重复" % expression
				"return ": return "返回  " + expression
	for op: String in [" = ", " += ", " -= ", " *= ", " //= ", " %= "]:
		if op in code:
			var sides := code.split(op, true, 1)
			var word: String = {" = ": "设为", " += ": "加上", " -= ": "减去",
				" *= ": "乘以", " //= ": "整除", " %= ": "取余"}[op]
			if op == " += " and (sides[0] == "grid" or sides[0] == "path"):
				word = "拼接"
			return "将 %s %s %s" % [sides[0], word, _expression(sides[1])]
	if ".append(" in code:
		var pieces := code.trim_suffix(")").split(".append(", true, 1)
		return "向 %s 末尾添加 %s" % [pieces[0], _expression(pieces[1])]
	if ".pop(" in code:
		var pieces := code.trim_suffix(")").split(".pop(", true, 1)
		return "移除 %s 末项" % pieces[0] if pieces[1].is_empty() else "移除 %s 的第 %s 号元素" % [pieces[0], pieces[1]]
	return "调用  " + _expression(code)
