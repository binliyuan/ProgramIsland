extends RefCounted

## 课程 C++ 语法读取器。先识别标识符和字面量，然后按语句、表达式的语法转换。
## 不把任何整行用户文本直接放入解释器。除课程 API 外，只允许调用学生自己的函数。
const Parser = preload("res://scripts/lesson_parser.gd")
const OPS := {
	"||": 1, "&&": 2, "==": 3, "!=": 3, "<": 4, "<=": 4, ">": 4, ">=": 4,
	"+": 5, "-": 5, "*": 6, "/": 6, "%": 6,
}
const FREE_CALLS := [
	"move", "left", "right", "collect", "jump", "feed", "snap", "board", "disembark",
	"vehicle_left", "vehicle_right", "vehicle_forward", "can_move", "can_move_left",
	"can_move_right", "can_move_back", "on_crystal", "at_goal", "near_animal", "aboard",
	"min", "max", "abs", "print", "can_pass", "can_pass_coordinate", "can_pass_direction",
	"check_location", "get_orientation", "predict_forward_coordinates", "get_coordinates",
]
const ACTORS := ["car", "car0", "coder"]
const TYPES := ["int", "bool", "auto", "void", "string", "vector"]
const RESERVED := [
	"if", "else", "for", "while", "do", "return", "break", "continue", "true", "false",
	"switch", "case", "const", "class", "new", "delete", "long", "short", "unsigned",
	"include", "namespace", "using", "struct", "float", "double", "char", "static",
]
# 负整数的除法、取余与 Python 不同。只在遇到该运算时添加对应的辅助函数。
const DIVISION := "def _cpp_div(a, b):\n    if (a < 0) != (b < 0):\n        return -(abs(a) // abs(b))\n    return a // b"
const REMAINDER := "def _cpp_rem(a, b):\n    if a < 0:\n        return -(abs(a) % abs(b))\n    return a % abs(b)"
static var lexer := RegEx.create_from_string(
	"[A-Za-z_]\\w*|[0-9]+|\"[^\"\\\\]*\"|'[^'\\\\]'|\\+\\+|--|&&|\\|\\||::|[<>!+*/%=-]=|[-+*/%(),.:=!<>\\[\\]{};]")
var _tokens: Array[String] = []
var _lines: Array[int] = []
var _index := 0
var _output := PackedStringArray()
var _line_map: Array[int] = []
var _current_line := 0
var _depth := 0
var _error := ""
var _functions := {}
var _calls := {}
var _scopes: Array[Dictionary] = [{}]
var _division := false
var _remainder := false
var _in_main := false
var _has_main := false
var _in_function := false

func translate(source: String) -> Dictionary:
	if source.length() > 65536:
		return {"error": "程序过长，请拆成小段练习。"}
	var line_number := 0
	for row in source.split("\n"):
		line_number += 1
		if line_number > Parser.MAX_LINES or row.length() > Parser.MAX_LINE_LENGTH:
			return {"error": "最多支持 512 行，每行最多 1024 个字符。"}
		var offset := 0
		while offset < row.length():
			if row[offset] in [" ", "\t", "\r"]:
				offset += 1
				continue
			if row.substr(offset, 2) == "//":
				break
			var found := lexer.search(row, offset)
			if not found or found.get_start() != offset:
				return {"error": "第 %d 行有不支持的符号，或引号未配对。" % line_number}
			var token := found.get_string()
			if token == "___":
				return {"error": "第 %d 行还有空白，请先补全。" % line_number}
			if token.begins_with("_cpp_"):
				return {"error": "第 %d 行的名称由课程系统保留。" % line_number}
			_tokens.append(token)
			_lines.append(line_number)
			offset = found.get_end()
	while _index < _tokens.size() and _error.is_empty():
		_statement()
	if not _error.is_empty():
		return {"error": _error}
	for name: String in _calls:
		if not _functions.has(name) and name not in FREE_CALLS:
			return {"error": "第 %d 行的函数 %s 未定义。" % [_calls[name], name]}
	if _division:
		_prepend_helper(DIVISION)
	if _remainder:
		_prepend_helper(REMAINDER)
	var translated := "\n".join(_output)
	var parser := Parser.new()
	parser.parse(translated)
	if not parser.error.is_empty():
		return {"error": parser.error}
	return {"source": translated, "line_map": _line_map}

func _prepend_helper(helper: String) -> void:
	_output.insert(0, helper)
	for i in helper.count("\n") + 1:
		_line_map.push_front(0)

func _peek(ahead := 0) -> String:
	return _tokens[_index + ahead] if _index + ahead < _tokens.size() else ""

func _take() -> String:
	var token := _peek()
	if token.is_empty():
		_fail("指令未完成，请检查括号和分号。")
	else:
		_index += 1
	return token

func _accept(token: String) -> bool:
	if _peek() != token:
		return false
	_index += 1
	return true

func _need(token: String) -> void:
	if not _accept(token):
		_fail("这里需要 %s。" % token)

func _line() -> int:
	return _lines[mini(_index, _lines.size() - 1)] if not _lines.is_empty() else 1

func _fail(detail: String) -> void:
	if _error.is_empty():
		_error = "第 %d 行，%s" % [_line(), detail]

func _name() -> String:
	var token := _take()
	if not token.is_valid_identifier() or token in RESERVED or token in TYPES:
		_fail("请检查名称 %s。" % token)
	return token

func _emit(text: String) -> void:
	_output.append("    ".repeat(_depth) + text)
	_line_map.append(_current_line)

func _symbol(name: String) -> String:
	for depth in range(_scopes.size() - 1, -1, -1):
		if _scopes[depth].has(name):
			return _scopes[depth][name]
	return name

func _declare(name: String) -> String:
	if _scopes[-1].has(name):
		_fail("变量 %s 已声明过。" % name)
	var symbol := name if _scopes.size() == 1 else "_cpp_v%d_%s" % [_index, name]
	_scopes[-1][name] = symbol
	return symbol

func _type(nesting := 0) -> String:
	_accept("const")
	if _accept("std"):
		_need("::")
	var kind := _take()
	if kind not in TYPES or nesting > 2:
		_fail("请使用 int、bool、string 或 vector 等课程类型。")
	elif kind == "vector":
		_need("<")
		kind += "<" + _type(nesting + 1) + ">"
		_need(">")
	return kind

func _statement() -> void:
	_current_line = _line()
	if _accept("if"):
		_condition("if")
		while _peek() == "else" and _error.is_empty():
			_current_line = _line()
			_take()
			if _accept("if"):
				_condition("elif")
			else:
				_body("else:")
				break
	elif _accept("while"):
		_condition("while")
	elif _accept("for"):
		_for_loop()
	elif _accept("return"):
		var value := "" if _peek() == ";" else _expression()
		if _in_main:
			if value != "0" or _peek(1) != "}" or _depth != 0:
				_fail("main 末尾可写 return 0;")
		else:
			_emit("return" if value.is_empty() else "return " + value)
		_need(";")
	elif _peek() in ["continue", "break"]:
		_emit(_take())
		_need(";")
	elif _peek() in TYPES or _peek() in ["const", "std"]:
		var kind := _type()
		var name := _name()
		if _peek() == "(" and not (kind.begins_with("vector") and _peek(1) not in TYPES and _peek(1) != ")"):
			_function(kind, name)
		else:
			if kind == "void":
				_fail("变量不能使用 void。")
			var id := _declare(name)
			var initial := ""
			if _accept("="):
				initial = _expression()
			elif kind.begins_with("vector") and _accept("("):
				initial = _vector(_arguments(")", 1), kind)
			elif kind.begins_with("vector"):
				initial = _expression() if _peek() == "{" else "[]"
			else:
				_fail("声明变量时请给出初始值。")
			_emit(id + " = " + initial)
			_need(";")
	elif _accept(";"):
		_emit("pass")
	elif _peek() == "coder" and _peek(1) == "." and _peek(2) == "forward" and _peek(3) == ";":
		_index += 4
		_emit("move()")
	else:
		var inc := _take() if _peek() in ["++", "--"] else ""
		var lhs := _expression()
		if _peek() in ["++", "--"]:
			inc = _take()
		if not inc.is_empty():
			_emit(lhs + (" += 1" if inc == "++" else " -= 1"))
		elif _peek() in ["=", "+=", "-=", "*=", "/=", "%="]:
			var op := _take()
			var rhs := _expression()
			if op in ["/=", "%="]:
				_emit(lhs + " = " + _binary(lhs, op[0], rhs))
			else:
				_emit(lhs + " " + op + " " + rhs)
		else:
			_emit(lhs)
		_need(";")

func _condition(kind: String) -> void:
	_need("(")
	var expr := _expression()
	_need(")")
	_body(kind + " " + expr + ":")

func _body(header: String, locals := {}) -> void:
	if _depth >= Parser.MAX_DEPTH:
		_fail("语句嵌套层数过多。")
		return
	_need("{")
	_emit(header)
	_depth += 1
	_scopes.append(locals)
	var size := _output.size()
	while _peek() != "}" and not _peek().is_empty() and _error.is_empty():
		_statement()
	if _output.size() == size:
		_emit("pass")
	_need("}")
	_scopes.pop_back()
	_depth -= 1

func _function(kind: String, name: String) -> void:
	if _in_function or _depth > 0 or _functions.has(name):
		_fail("函数须在最外层单独定义。")
		return
	_need("(")
	var params := {}
	if not _accept(")"):
		while _error.is_empty():
			_type()
			var arg := _name()
			if params.has(arg):
				_fail("函数参数不能重名。")
			params[arg] = arg
			if not _accept(","):
				break
		_need(")")
	_functions[name] = true
	if name == "main":
		if _has_main or kind != "int" or not params.is_empty():
			_fail("入口应写成 int main()。")
			return
		_has_main = true
		_in_main = true
		_need("{")
		while _peek() != "}" and not _peek().is_empty() and _error.is_empty():
			_statement()
		_need("}")
		_in_main = false
	else:
		_in_function = true
		_body("def %s(%s):" % [name, ", ".join(params.keys())], params)
		_in_function = false

func _for_loop() -> void:
	_need("(")
	var kind := _type()
	if kind not in ["int", "auto"]:
		_fail("循环变量请使用 int 或 auto。")
	var name := _name()
	var loop_name := "_cpp_i%d_%s" % [_index, name]
	var iterable := ""
	if _accept(":"):
		iterable = _expression()
	else:
		_need("=")
		var first := _expression()
		_need(";")
		_need(name)
		var cmp := _take()
		if cmp not in ["<", "<=", ">", ">="]:
			_fail("请用 <、<=、> 或 >= 指定循环终点。")
		var stop := _expression()
		if cmp in ["<=", ">="]:
			stop = "(%s %s 1)" % [stop, "+" if cmp == "<=" else "-"]
		_need(";")
		var step := "1"
		var update := ""
		if _peek() in ["++", "--"]:
			update = _take()
			_need(name)
		else:
			_need(name)
			update = _take()
			if update in ["+=", "-="]:
				step = _expression()
		if update not in ["++", "--", "+=", "-="] or step == "0" or (update[0] == "+") != cmp.begins_with("<"):
			_fail("循环条件和步长不一致。")
		if update.begins_with("-"):
			step = "-(" + step + ")"
		iterable = "range(%s, %s, %s)" % [first, stop, step]
	_need(")")
	var scope := {}
	scope[name] = loop_name
	_body("for %s in %s:" % [loop_name, iterable], scope)


func _expression(rank := 1, depth := 0) -> String:
	if depth > Parser.MAX_DEPTH:
		_fail("表达式嵌套太深。")
		return ""
	var lhs := _atom(depth)
	while _error.is_empty():
		var power: int = OPS.get(_peek(), 0)
		if power < rank:
			break
		var op := _take()
		var rhs := _expression(power + 1, depth + 1)
		lhs = _binary(lhs, op, rhs)
	return lhs

func _binary(lhs: String, op: String, rhs: String) -> String:
	if op == "/":
		_division = true
		return "_cpp_div(%s, %s)" % [lhs, rhs]
	if op == "%":
		_remainder = true
		return "_cpp_rem(%s, %s)" % [lhs, rhs]
	var target: String = {"&&": "and", "||": "or"}.get(op, op)
	return "(%s %s %s)" % [lhs, target, rhs]

func _arguments(end: String, depth: int) -> Array[String]:
	var parts: Array[String] = []
	if not _accept(end):
		while _error.is_empty():
			parts.append(_expression(1, depth + 1))
			if not _accept(","):
				break
		_need(end)
	return parts

func _atom(depth: int) -> String:
	var result := ""
	if _peek() in ["!", "-", "+"]:
		var operator := _take()
		return "(" + ("not " if operator == "!" else operator) + _expression(7, depth + 1) + ")"
	if _accept("("):
		result = _expression(1, depth + 1)
		_need(")")
	elif _accept("{"):
		result = "[" + ", ".join(_arguments("}", depth)) + "]"
	elif _peek().is_valid_int() or _peek().begins_with('"') or _peek().begins_with("'"):
		result = _take()
	elif _accept("true"):
		result = "True"
	elif _accept("false"):
		result = "False"
	elif _peek() in ["vector", "std"]:
		var kind := _type()
		if not kind.begins_with("vector"):
			_fail("这里只能构造 vector。")
		_need("(")
		result = _vector(_arguments(")", depth), kind)
	else:
		var name := _name()
		if _accept("("):
			var args := _arguments(")", depth)
			result = _call(name, args)
		else:
			result = _symbol(name)
	while _error.is_empty():
		if _accept("["):
			var which := _expression(1, depth + 1)
			_need("]")
			result += "[" + which + "]"
		elif _accept("."):
			var method := _name()
			_need("(")
			result = _method(result, method, _arguments(")", depth))
		else:
			break
	return result

func _vector(args: Array[String], kind: String) -> String:
	if args.is_empty():
		return "[]"
	if args.size() > 2:
		_fail("vector 构造时只需长度和初始值。")
	var value := "[]" if kind.contains("<vector") else ("False" if kind == "vector<bool>" else "0")
	if args.size() == 2:
		value = args[1]
	return "([%s] * (%s))" % [value, args[0]]

func _call(name: String, args: Array[String]) -> String:
	match name:
		"contains", "concat":
			if args.size() == 2:
				if name == "contains":
					return "(%s in %s)" % [args[1], args[0]]
				return "(%s + %s)" % args
			_fail("%s 需要两个参数。" % name)
		"pop_front", "pop_back":
			if args.size() == 1 and args[0].is_valid_identifier():
				return args[0] + (".pop(0)" if name == "pop_front" else ".pop()")
			_fail("请提供要取出元素的列表名。")
		_:
			_calls[name] = _line()
	return name + "(" + ", ".join(args) + ")"

func _method(base: String, method: String, args: Array[String]) -> String:
	if base in ACTORS:
		if method == "callModel" and base == "car0":
			if args.size() != 1:
				_fail("调用模型需要传入一个名称。")
		elif method in ["forward", "backward"]:
			if args.size() != 1:
				_fail("请填写一个移动距离。")
		elif method not in FREE_CALLS or method in ["min", "max", "abs"]:
			_fail("不支持这一角色方法。")
		return base + "." + method + "(" + ", ".join(args) + ")"
	if method == "size" and args.is_empty():
		return "len(%s)" % base
	if method == "empty" and args.is_empty():
		return "(len(%s) == 0)" % base
	if method == "back" and args.is_empty():
		return base + "[-1]"
	if method == "front" and args.is_empty():
		return base + "[0]"
	if method == "push_back" and args.size() == 1:
		return base + ".append(" + args[0] + ")"
	if method == "pop_back" and args.is_empty():
		return base + ".pop()"
	_fail("检查 %s 的方法名和参数。" % base)
	return ""
