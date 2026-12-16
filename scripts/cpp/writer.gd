extends RefCounted

## 从课程语法树生成 C++ 课堂片段。保留原算法、分支、循环与函数，不展开动作轨迹。
const Parser = preload("res://scripts/lesson_parser.gd")
const CPP_NAMES := {"short": "shortSide", "long": "longSide", "switch": "signals"}
const HELPER_NOTES := {
	"contains": "contains(v, x) 判断 v 中是否有 x。",
	"concat": "concat(a, b) 合并两组元素，保留原数据。",
	"pop_front": "pop_front(v) 取出并删除首项。",
	"pop_back": "pop_back(v) 取出并删除末项。",
}
var _solution := PackedStringArray()
var _exercise := PackedStringArray()
var _blank_lines := {}
var _comments := {}
var _helpers := {}
var _indent := 0
var _default_blank := -1
var _functions := {}
var _original := PackedStringArray()
var _error := ""

func generate(level: Dictionary) -> Dictionary:
	var parser := Parser.new()
	var source := String(level.get("source", ""))
	var tree := parser.parse(source)
	if not parser.error.is_empty():
		return {"error": parser.error}
	_original = source.split("\n")
	var request := String(level.get("starter", "")).split("\n")
	# 题干有独立的说明行。以源代码行定位填空，避免在 for 头中误删分号或括号。
	var shift := request.size() - _original.size()
	for i in _original.size():
		if _original[i].strip_edges().begins_with("#"):
			_comments[i + 2] = "//" + _original[i].strip_edges().trim_prefix("#")
		if shift >= 0 and "___" in request[i + shift].get_slice("#", 0):
			var question := request[i + shift]
			_blank_lines[i + 1] = question.get_slice("#", 1).strip_edges() if "#" in question else ""
	for command: Dictionary in tree:
		if command.kind == "def":
			_functions[command.name] = _result_type(command.body)
	_block(tree, {})
	if not _error.is_empty():
		return {"error": _error}
	if _blank_lines.is_empty() and _default_blank >= 0:
		_exercise[_default_blank] = _question(_solution[_default_blank])
	if not "\n".join(_exercise).contains("___"):
		return {"error": "此题没有可练习的指令。"}
	var notes := PackedStringArray()
	for helper: String in _helpers:
		notes.append("// " + HELPER_NOTES[helper])
	var header := "// " + String(level.get("name", "")) + "　补全空白后运行。"
	if level.has("model_name"):
		header = "// " + String(level.get("name", "")) + "　先训练模型，再补齐路线并在终点调用模型。"
	notes.append_array(_solution)
	var task := PackedStringArray([header])
	task.append_array(notes.slice(0, _helpers.size()))
	task.append_array(_exercise)
	return {"source": "\n".join(notes), "starter": "\n".join(task), "hint": _hint(level.get("hint", ""))}

func _add(statement: String, line := 0, preferred := false) -> void:
	if _comments.has(line):
		_add(_comments[line])
		_comments.erase(line)
	var code := "    ".repeat(_indent) + statement
	_solution.append(code)
	if _blank_lines.has(line):
		var hint: String = _blank_lines[line]
		var blank := _question(code)
		if hint.begins_with("补写"):
			blank = "    ".repeat(_indent) + "___;"
		_exercise.append(blank + ("" if hint.is_empty() else "  // " + hint))
	else:
		_exercise.append(code)
	if preferred and _default_blank < 0:
		_default_blank = _solution.size() - 1

static func _question(code: String) -> String:
	var trimmed := code.strip_edges()
	var start := code.length() - trimmed.length()
	if trimmed.begins_with("for ("):
		if trimmed.contains(";"):
			var mid := code.get_slice(";", 1).strip_edges()
			var cmp := mid.get_slice(" ", 1)
			return code.get_slice(";", 0) + "; " + mid.get_slice(" ", 0) + " " + cmp + " ___;" + code.get_slice(";", 2)
		return code.get_slice(" : ", 0) + " : ___) {"
	if trimmed.ends_with(") {") and not trimmed.begins_with("void "):
		return code.left(code.find("(") + 1) + "___) {"
	for op in [" = ", " += ", " -= ", " *= "]:
		if op in trimmed:
			return code.get_slice(op, 0) + op + "___;"
	if trimmed.begins_with("return "):
		return code.left(start) + "return ___;"
	if "(" in trimmed and not trimmed.ends_with("();"):
		return code.left(code.find("(") + 1) + "___);"
	return code.left(start) + "___;"

static func _name(value: String) -> String:
	return CPP_NAMES.get(value, value)

func _block(commands: Array, visible: Dictionary) -> void:
	for node: Dictionary in commands:
		var line: int = node.line
		match node.kind:
			"def":
				var params := PackedStringArray()
				var local := {}
				for arg: String in node.params:
					var kind := "vector<int>" if arg in ["data", "route"] else "int"
					params.append(kind + " " + _name(arg))
					local[arg] = kind
				_add("%s %s(%s) {" % [_functions[node.name], _name(node.name), ", ".join(params)], line)
				_inner(node.body, local)
				_add("}")
			"for":
				var name := _name(node.name)
				var expr: Dictionary = node.expr
				var env := visible.duplicate()
				env[node.name] = "int"
				if expr.kind == "call" and expr.name == "range":
					var args := _values(expr.args)
					var start := "0" if args.size() == 1 else args[0]
					var stop := args[0] if args.size() == 1 else args[1]
					var step := args[2] if args.size() > 2 else "1"
					var negative := step.begins_with("-")
					var sign := ">" if negative else "<"
					var update := "--" + name if negative else "++" + name
					if step not in ["1", "-1"]:
						update = name + (" -= " if negative else " += ") + step.trim_prefix("-")
					_add("for (int %s = %s; %s %s %s; %s) {" % [name, start, name, sign, stop, update], line, true)
				else:
					_add("for (auto %s : %s) {" % [name, _expr(expr)], line, true)
				_inner(node.body, env)
				_add("}")
			"while":
				_add("while (%s) {" % _expr(node.expr), line)
				_inner(node.body, visible.duplicate())
				_add("}")
			"if":
				# 跨分支使用的局部变量必须在花括号外声明。
				_shared_names(node, visible)
				for index in node.branches.size():
					var branch: Dictionary = node.branches[index]
					_add(("if (" if index == 0 else "} else if (") + _expr(branch.expr) + ") {", branch.line)
					_inner(branch.body, visible.duplicate())
				if node.has("otherwise"):
					_add("} else {")
					_inner(node.otherwise, visible.duplicate())
				_add("}")
			"assign":
				var declaration := ""
				if node.target.kind == "var" and not visible.has(node.target.name):
					var kind := _type_of(node.expr)
					visible[node.target.name] = kind
					declaration = kind + " "
				var lhs := _expr(node.target)
				var rhs := _expr(node.expr)
				var op := String(node.op).replace("//=", "/=")
				if op == "+=" and node.target.kind == "var" and String(visible.get(node.target.name, "")).begins_with("vector"):
					op = "="
					rhs = _helper("concat", [lhs, rhs])
				_add("%s%s %s %s;" % [declaration, lhs, op, rhs], line)
			"return":
				_add("return " + _expr(node.expr) + ";" if node.has("expr") else "return;", line)
			"break", "continue": _add(node.kind + ";", line)
			"pass": _add(";", line)
			"expr":
				var statement := _expr(node.expr)
				if String(node.expr.name).ends_with(".pop") and node.expr.args.is_empty():
					statement = _name(node.expr.name.get_slice(".", 0)) + ".pop_back()"
				_add(statement + ";", line, not "callModel" in statement)
			_: _error = "未识别的课程语句。"

func _inner(commands: Array, visible: Dictionary) -> void:
	_indent += 1
	_block(commands, visible)
	_indent -= 1

func _shared_names(node: Dictionary, visible: Dictionary) -> void:
	if not node.has("otherwise"):
		return
	for item: Dictionary in node.branches[0].body:
		if item.kind != "assign" or item.target.kind != "var" or visible.has(item.target.name):
			continue
		var name: String = item.target.name
		for other: Dictionary in node.otherwise:
			if other.kind == "assign" and other.target.kind == "var" and other.target.name == name:
				visible[name] = _type_of(item.expr)
				_add("%s %s = 0;" % [visible[name], _name(name)])
				break

func _result_type(body: Array) -> String:
	for stmt: Dictionary in body:
		if stmt.kind == "return" and stmt.has("expr"):
			if stmt.expr.kind == "var" and stmt.expr.name == "options":
				return "vector<int>"
			if stmt.expr.kind == "index" and stmt.expr.base.get("name") == "routes":
				return "vector<int>"
			return _type_of(stmt.expr)
		if stmt.has("body"):
			var kind := _result_type(stmt.body)
			if kind != "void":
				return kind
	return "void"

func _type_of(expr: Dictionary) -> String:
	match expr.kind:
		"list":
			if not expr.items.is_empty() and (expr.items[0].kind == "list" or _is_null(expr.items[0])):
				return "vector<vector<int>>"
			if not expr.items.is_empty() and _type_of(expr.items[0]) == "bool":
				return "vector<bool>"
			return "vector<int>"
		"literal":
			if expr.value is String: return "string"
			if expr.value is bool: return "bool"
		"compare": return "bool"
		"unary":
			if expr.op == "not": return "bool"
		"binary":
			if expr.lhs.kind == "list": return _type_of(expr.lhs)
			if expr.op in ["and", "or"]: return "bool"
		"call":
			if expr.name in _functions: return _functions[expr.name]
			if expr.name in ["can_move", "at_goal", "on_crystal"]: return "bool"
		"index":
			if expr.base.get("name") in ["best", "routes"]: return "auto"
	return "int"

static func _is_null(node: Dictionary) -> bool:
	return node.kind == "literal" and node.value == null

func _helper(name: String, args: Array) -> String:
	_helpers[name] = true
	return "%s(%s)" % [name, ", ".join(args)]

func _values(arguments: Array) -> Array[String]:
	var values: Array[String] = []
	for arg: Dictionary in arguments:
		values.append(_expr(arg))
	return values

func _expr(expr: Dictionary, parent := 0) -> String:
	match expr.kind:
		"var": return _name(expr.name)
		"literal":
			if expr.value is String:
				return "'.'" if expr.value == "." else '"' + expr.value + '"'
			if expr.value == null: return "{}"
			return str(expr.value)
		"list": return "{" + ", ".join(_values(expr.items)) + "}"
		"call":
			var args := _values(expr.args)
			var name: String = expr.name
			if name == "len":
				return args[0] + ".size()"
			if name.ends_with(".pop"):
				return _helper("pop_back" if args.is_empty() else "pop_front", [_name(name.get_slice(".", 0))])
			if name.ends_with(".append"):
				name = _name(name.get_slice(".", 0)) + ".push_back"
			return _name(name) + "(" + ", ".join(args) + ")"
		"index":
			var index := _expr(expr.index)
			return _expr(expr.base) + (".back()" if index == "-1" else "[" + index + "]")
		"unary":
			var op: String = "!" if expr.op == "not" else expr.op
			return op + _expr(expr.expr, 7)
		"compare":
			var first := _expr(expr.first, 4)
			var tests := PackedStringArray()
			for pair: Dictionary in expr.pairs:
				var second := _expr(pair.rhs, 4)
				if pair.op in ["in", "not in"]:
					tests.append(("!" if pair.op == "not in" else "") + _helper("contains", [second, first]))
				elif _is_null(pair.rhs):
					tests.append(("!" if pair.op == "!=" else "") + first + ".empty()")
				else:
					tests.append("%s %s %s" % [first, pair.op, second])
				first = second
			var comparison := " && ".join(tests)
			return "(" + comparison + ")" if parent > 3 else comparison
		"binary":
			var op: String = {"//": "/", "and": "&&", "or": "||"}.get(expr.op, expr.op)
			if op == "*" and expr.lhs.kind == "list":
				var fill: Dictionary = expr.lhs.items[0]
				var count := _expr(expr.rhs)
				return "%s(%s, %s)" % [_type_of(expr), count, _expr(fill)]
			if op == "+" and (expr.lhs.kind == "list" or expr.rhs.kind == "list"):
				return _helper("concat", [_expr(expr.lhs), _expr(expr.rhs)])
			var rank := 6
			match op:
				"||": rank = 1
				"&&": rank = 2
				"+", "-": rank = 5
			var left := _expr(expr.lhs, rank)
			var right := _expr(expr.rhs, rank + 1)
			if op == "%" and expr.lhs.kind == "binary" and expr.lhs.op == "-":
				# 将方向差规范到 [0, 4)。C++ 的负数余数和 Python 不同。
				left = "(%s %% %s + %s)" % [left, right, right]
			var result := "%s %s %s" % [left, op, right]
			return "(" + result + ")" if parent > rank else result
	_error = "未识别的课程表达式。"
	return ""

# 保留原关的路线提示，仅改变涉及具体语言语法的讲解。
static func _hint(text: String) -> String:
	var edits := {
		"同一层缩进里": "同一组花括号里", "整除用 //": "两个整数相除用 /", "用 //": "用 /",
		"range(len(lengths)) 遍历的是下标": "让 i 从 0 遍历到 lengths.size() - 1",
		"用步长为负一的 range": "用 --length 每次减一",
		"结束值不会被 range 包含": "用 < 排除结束值",
		"range 的终值取负一": "循环条件写 i > -1",
		"第一个参数放进 range": "第一个参数用作循环上限",
		"not can_move()": "!can_move()", "not at_goal()": "!at_goal()", "not right": "!right",
		" not ": " ! ", " and ": " && ", " or ": " || ", "elif": "else if",
		"def 定义函数": "用 void 定义不返回数值的函数", "同一缩进层": "同一组花括号里",
		"append 把": "push_back 把", "len(list)": "slots.size()", "len(roads)": "roads.size()",
		"len(route)": "route.size()", "queue.pop(0)": "pop_front(queue)", "pop(0)": "pop_front(choices)",
		"path.pop()": "path.pop_back()", "pop()": "pop_back(v)", "用 pop_back(v) 逐个": "用 pop_back(back) 逐个",
		"pop_back(v) 取出并移除末尾元素": "pop_back(stack) 取出并移除末尾元素",
		"下标 -1": "方法 .back()", "route + [d]": "concat(route, {d})", "True": "true", "False": "false",
		"pass 表示不做额外动作": "单独的分号表示不做额外动作",
		"将两段有序的方向列表相加": "用 concat 合并两段有序的方向列表",
		"再与已有的 routes[p] 相加": "再用 concat 与已有的 routes[p] 合并",
	}
	for term: String in edits:
		text = text.replace(term, edits[term])
	if "range(" in text:
		var pattern := RegEx.create_from_string("range\\((\\d+)\\)")
		text = pattern.sub(text, "for 循环（i < $1）", true)
	return text
