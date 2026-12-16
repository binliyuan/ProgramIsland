extends RefCounted

## 教学解释器。所有变量均为课程值，调用只允许语言内置、学生函数和子类的地图指令。
const LessonParser := preload("res://scripts/lesson_parser.gd")
const MAX_ITEMS := 1024
const MAX_LISTS := 1024
const MAX_CALLS := 48
const MAX_EVAL_DEPTH := 96
const MAX_BLOCK_DEPTH := 192
const MAX_BUDGET := 50000

var rows: Array[Dictionary] = []
var variables: Dictionary = {}
var error := ""
var budget := MAX_BUDGET
var _line := 0
var _functions := {}
var _calls := 0
var _eval_depth := 0
var _block_depth := 0
var _list_count := 0
var _flow := ""
var _returned: Variant

func interpret(source: String) -> void:
	var parser := LessonParser.new()
	var commands := parser.parse(source)
	rows = parser.rows
	error = parser.error
	budget = MAX_BUDGET
	variables = {}
	_functions.clear()
	_calls = 0
	_eval_depth = 0
	_block_depth = 0
	_list_count = 0
	_line = 0
	_flow = ""
	_returned = null
	if error.is_empty():
		_execute(commands, variables)

func fail(message: String) -> Variant:
	if error.is_empty():
		error = "第 %d 行：%s" % [_line, message]
	return null

func _spend(cost := 1) -> bool:
	if not error.is_empty():
		return false
	budget -= cost
	if budget < 0:
		fail("程序运行次数过多，请检查循环条件和递归终点。")
		return false
	return true

func _execute(commands: Array, scope: Dictionary) -> void:
	# 递归函数体中也可能嵌套多层循环或条件，单独限制同时活动的语句块数。
	if _block_depth >= MAX_BLOCK_DEPTH:
		fail("函数和循环的嵌套太深，请拆分程序。")
		return
	_block_depth += 1
	_execute_body(commands, scope)
	_block_depth -= 1

func _execute_body(commands: Array, scope: Dictionary) -> void:
	for cmd: Dictionary in commands:
		_line = cmd.line
		if not _flow.is_empty() or not _spend():
			return
		match cmd.kind:
			"def":
				_functions[cmd.name] = cmd
			"return":
				_returned = _eval(cmd.expr, scope) if cmd.has("expr") else null
				_flow = "return"
			"break", "continue":
				_flow = cmd.kind
			"pass":
				continue
			"if":
				var body: Array = cmd.get("otherwise", [])
				for branch: Dictionary in cmd.branches:
					_line = branch.line
					if _eval(branch.expr, scope):
						body = branch.body
						break
				_execute(body, scope)
			"for":
				var sequence: Variant = _eval(cmd.expr, scope)
				if not (sequence is Array or sequence is String):
					fail("for 需要 range、列表或字符串。")
					return
				for value: Variant in sequence:
					scope[cmd.name] = value
					_execute(cmd.body, scope)
					if _stop_loop():
						break
			"while":
				while _eval(cmd.expr, scope):
					_execute(cmd.body, scope)
					if _stop_loop():
						break
					_line = cmd.line
			"assign":
				_assign(cmd, scope)
			"expr":
				_eval(cmd.expr, scope)

func _stop_loop() -> bool:
	if _flow == "return" or not error.is_empty():
		return true
	var stop := _flow == "break"
	_flow = ""
	return stop

func _assign(cmd: Dictionary, scope: Dictionary) -> void:
	var value: Variant = _eval(cmd.expr, scope)
	if not error.is_empty():
		return
	var dest: Dictionary = cmd.target
	var op: String = cmd.op.trim_suffix("=")
	if dest.kind == "var":
		if not op.is_empty():
			value = _binary(op, _lookup(dest.name, scope), value)
		if error.is_empty():
			scope[dest.name] = value
		return
	var target: Variant = _eval(dest.base, scope)
	var index: Variant = _eval(dest.index, scope)
	if not target is Array:
		fail("只能修改列表内的元素。")
		return
	if not _valid_index(target, index):
		return
	if not op.is_empty():
		value = _binary(op, target[index], value)
	if error.is_empty() and _can_store(target, value):
		target[index] = value

func _lookup(name: String, scope: Dictionary) -> Variant:
	if scope.has(name):
		return scope[name]
	if variables.has(name):
		return variables[name]
	return fail("变量 %s 尚未赋值。" % name)

func _eval(node: Dictionary, scope: Dictionary) -> Variant:
	if not _spend():
		return null
	if _eval_depth >= MAX_EVAL_DEPTH:
		return fail("计算嵌套太深，请拆分表达式或减少递归次数。")
	_eval_depth += 1
	var result: Variant = _evaluate(node, scope)
	_eval_depth -= 1
	return result

func _evaluate(node: Dictionary, scope: Dictionary) -> Variant:
	match node.kind:
		"literal":
			return node.value
		"var":
			return _lookup(node.name, scope)
		"list", "call":
			var values := []
			var parts: Array = node.items if node.kind == "list" else node.args
			for item: Dictionary in parts:
				values.append(_eval(item, scope))
				if not error.is_empty():
					return null
			return _new_list(values) if node.kind == "list" else _call(node.name, values, scope)
		"index":
			var target: Variant = _eval(node.base, scope)
			var index: Variant = _eval(node.index, scope)
			if not (target is Array or target is String):
				return fail("只有列表或字符串能使用下标。")
			return target[index] if _valid_index(target, index) else null
		"unary":
			var value: Variant = _eval(node.expr, scope)
			if node.op == "not":
				return not value
			if not value is int:
				return fail("正负号只能用于整数。")
			return -value if node.op == "-" else value
		"binary":
			var lhs: Variant = _eval(node.lhs, scope)
			if node.op == "and":
				return _eval(node.rhs, scope) if lhs else lhs
			if node.op == "or":
				return lhs if lhs else _eval(node.rhs, scope)
			return _binary(node.op, lhs, _eval(node.rhs, scope))
		"compare":
			var prev: Variant = _eval(node.first, scope)
			for pair: Dictionary in node.pairs:
				var rhs: Variant = _eval(pair.rhs, scope)
				if not error.is_empty() or not _compare(pair.op, prev, rhs):
					return false
				prev = rhs
			return true
	return fail("表达式无法识别。")

func _valid_index(target: Variant, index: Variant) -> bool:
	if not index is int:
		fail("列表或字符串下标必须是整数。")
		return false
	var size: int = len(target)
	if index < -size or index >= size:
		fail("下标 %d 越界，当前长度为 %d。" % [index, size])
		return false
	return true

# 限制实际创建的容器总数，避免通过连续追加空列表构造过长的引用链。
func _new_list(values: Array) -> Variant:
	_list_count += 1
	if _list_count > MAX_LISTS:
		return fail("创建的列表过多，请检查循环次数。")
	for value: Variant in values:
		if value is Array and not _can_store(values, value):
			return null
	return values

# 引用语义允许 graph[i] = [1, 2]，但拒绝列表包含自身和过深的容器。
func _can_store(target: Array, value: Variant, depth := 0) -> bool:
	if not value is Array:
		return true
	if depth >= 16 or is_same(target, value):
		fail("列表嵌套太深，或列表包含了自身。")
		return false
	if not _spend(value.size()):
		return false
	for item: Variant in value:
		if not _can_store(target, item, depth + 1):
			return false
	return true

func _equal(a: Variant, b: Variant, depth := 0) -> bool:
	if typeof(a) != typeof(b):
		return false
	if not a is Array:
		return a == b
	if depth >= 24:
		fail("比较的列表嵌套太深。")
		return false
	if a.size() != b.size() or not _spend(a.size()):
		return false
	for i in a.size():
		if not _equal(a[i], b[i], depth + 1):
			return false
	return true

func _compare(op: String, a: Variant, b: Variant) -> bool:
	if op == "==" or op == "!=":
		return _equal(a, b) == (op == "==")
	if op == "in" or op == "not in":
		if b is Array:
			if not _spend(b.size()):
				return false
			for item: Variant in b:
				if _equal(a, item):
					return op == "in"
			return op == "not in"
		if a is String and b is String:
			return b.contains(a) == (op == "in")
		fail("in 右边需要列表或字符串。")
		return false
	if not ((a is int and b is int) or (a is String and b is String)):
		fail("大小比较需要两个整数或两个字符串。")
		return false
	match op:
		"<": return a < b
		">": return a > b
		"<=": return a <= b
		">=": return a >= b
	return false

func _allow_size(size: int) -> bool:
	if size > MAX_ITEMS:
		fail("单个列表或字符串不能超过 %d 项。" % MAX_ITEMS)
		return false
	return _spend(size)

func _binary(op: String, a: Variant, b: Variant) -> Variant:
	if not error.is_empty():
		return null
	if op == "+" and ((a is Array and b is Array) or (a is String and b is String)):
		if not _allow_size(len(a) + len(b)):
			return null
		return _new_list(a + b) if a is Array else a + b
	if op == "*" and a is int and (b is Array or b is String):
		return _binary(op, b, a)
	if op == "*" and (a is Array or a is String) and b is int:
		var count := maxi(b, 0) if len(a) > 0 else 0
		if not _allow_size(len(a) * count):
			return null
		if a is String:
			return a.repeat(count)
		var values := []
		for i in count:
			values.append_array(a)
		return _new_list(values)
	if not (a is int and b is int):
		return fail("请检查 %s 两侧的值是否为整数。" % op)
	var value: int
	match op:
		"+": value = a + b
		"-": value = a - b
		"*": value = a * b
		"/", "//", "%":
			if b == 0:
				return fail("除数不能为零。")
			if op == "/" and a % b != 0:
				return fail("本课程使用整数，请用 // 取整。")
			# Python 整除向下取整，取余的结果与除数同号。
			var quotient := floori(float(a) / float(b))
			value = a - quotient * b if op == "%" else quotient
		_: return fail("不支持的运算符 %s。" % op)
	if absi(value) > LessonParser.MAX_INTEGER:
		return fail("计算结果超出整数范围。")
	return value

func _range(args: Array) -> Variant:
	if args.is_empty() or args.size() > 3:
		return fail("range 需要 1 至 3 个整数参数。")
	for arg: Variant in args:
		if not arg is int:
			return fail("range 的参数必须是整数。")
	var start: int = 0 if args.size() == 1 else args[0]
	var stop: int = args[0] if args.size() == 1 else args[1]
	var step: int = 1 if args.size() < 3 else args[2]
	if step == 0:
		return fail("range 的步长不能为零。")
	var size := maxi(0, ceili(float(stop - start) / float(step)))
	if not _allow_size(size):
		return null
	return _new_list(range(start, stop, step))

func _call(name: String, args: Array, scope: Dictionary) -> Variant:
	match name:
		"range":
			return _range(args)
		"len":
			if args.size() != 1 or not (args[0] is Array or args[0] is String):
				return fail("len 需要一个列表或字符串。")
			return len(args[0])
		"abs":
			if args.size() != 1 or not args[0] is int:
				return fail("abs 需要一个整数。")
			return absi(args[0])
		"min", "max":
			var items: Array = args[0] if args.size() == 1 and args[0] is Array else args
			if items.is_empty() or not _spend(items.size()):
				return fail("min 和 max 至少需要一个整数。")
			for value: Variant in items:
				if not value is int:
					return fail("min 和 max 只支持整数。")
			return items.min() if name == "min" else items.max()
	if name.ends_with(".append") or name.ends_with(".pop"):
		var target: Variant = _lookup(name.get_slice(".", 0), scope)
		if not target is Array:
			return fail("append 和 pop 需要列表。")
		if name.ends_with(".append"):
			if args.size() != 1 or target.size() >= MAX_ITEMS:
				return fail("append 需要一个值，且列表不能超过 %d 项。" % MAX_ITEMS)
			if _can_store(target, args[0]):
				target.append(args[0])
			return null
		if args.size() > 1:
			return fail("pop 最多接受一个下标。")
		var index: Variant = -1 if args.is_empty() else args[0]
		if not _valid_index(target, index):
			return null
		return target.pop_at(index)
	if _functions.has(name):
		return _call_function(_functions[name], args)
	return lesson_command(name, args)

func _call_function(fn: Dictionary, args: Array) -> Variant:
	if _calls >= MAX_CALLS:
		return fail("函数调用超过 %d 层，请检查递归的结束条件。" % MAX_CALLS)
	if args.size() != fn.params.size():
		return fail("函数 %s 需要 %d 个参数。" % [fn.name, fn.params.size()])
	var local := {}
	for i in args.size():
		local[fn.params[i]] = args[i]
	var caller_line := _line
	_calls += 1
	_execute(fn.body, local)
	_calls -= 1
	_line = caller_line
	var value: Variant = _returned
	_returned = null
	_flow = ""
	return value

func lesson_command(name: String, _args: Array) -> Variant:
	return fail("暂不支持这条指令：%s" % name)
