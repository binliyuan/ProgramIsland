extends RefCounted

## 只生成课程语法树。脚本内容始终是数据，绝不作为 Godot 表达式执行。
const MAX_LINES := 512
const MAX_LINE_LENGTH := 1024
const MAX_DEPTH := 24
const MAX_INTEGER := 1000000000
const RESERVED := ["for", "in", "if", "elif", "else", "while", "def", "return",
	"break", "continue", "pass", "True", "False", "None", "and", "or", "not"]
const PRECEDENCE := {
	"or": 1, "and": 2,
	"==": 4, "!=": 4, "<": 4, ">": 4, "<=": 4, ">=": 4, "in": 4, "not in": 4,
	"+": 5, "-": 5, "*": 6, "/": 6, "//": 6, "%": 6,
}
# 从当前字符开始匹配，因此不支持的字符不会被跳过。
static var token_pattern := RegEx.create_from_string(
	"[a-zA-Z_\\x{4e00}-\\x{9fff}][a-zA-Z_0-9\\x{4e00}-\\x{9fff}]*|[0-9]+"
	+ "|'[^'\\\\]*'|\"[^\"\\\\]*\"|//=?|[<>!+*/%=-]=|[-+*/%(),.:=<>\\[\\]]")
var rows: Array[Dictionary] = []
var error := ""
var line_number := 0
var _row := 0
var _tokens: Array[String] = []
var _index := 0

func parse(source: String) -> Array:
	if source.length() > 65536:
		_fail("程序超过了 65536 个字符，请分段练习。")
		return []
	for raw in source.split("\n"):
		line_number += 1
		if line_number > MAX_LINES or raw.length() > MAX_LINE_LENGTH:
			_fail("最多支持 512 行，每行最多 1024 个字符。")
			break
		_tokenize(raw.replace("\t", "    ").strip_edges(false))
		if not error.is_empty():
			break
	if rows.is_empty():
		_fail("先添加指令，再运行程序。")
	if not error.is_empty():
		return []
	return _block(0, 0, false, false)

func _tokenize(raw: String) -> void:
	var parts: Array[String] = []
	var offset := 0
	while offset < raw.length():
		if raw[offset] == "#":
			break
		if raw[offset] == " ":
			offset += 1
			continue
		var found := token_pattern.search(raw, offset)
		if found == null or found.get_start() != offset:
			_fail("无效字符或没有配对的引号：%s" % raw[offset])
			return
		parts.append(found.get_string())
		offset = found.get_end()
	if not parts.is_empty():
		rows.append({"code": raw.left(offset).strip_edges(), "line": line_number,
			"indent": raw.length() - raw.strip_edges().length(), "tokens": parts})

func _fail(message: String) -> void:
	if error.is_empty():
		error = "第 %d 行：%s" % [line_number, message] if line_number > 0 else message

func _peek(skip := 0) -> String:
	return _tokens[_index + skip] if _index + skip < _tokens.size() else ""

func _accept(token: String) -> bool:
	if _peek() != token:
		return false
	_index += 1
	return true

func _expect(token: String) -> void:
	if not _accept(token):
		_fail("这里需要 %s。" % token)

func _name() -> String:
	var token := _peek()
	if token.is_empty() or token in RESERVED or not token[0].is_valid_identifier() and token.unicode_at(0) < 0x4e00:
		_fail("请检查变量名或函数名。")
		return ""
	_index += 1
	return token

func _block(indent: int, depth: int, in_function: bool, in_loop: bool) -> Array:
	var body: Array = []
	if depth > MAX_DEPTH:
		_fail("语句嵌套太深。")
	while _row < rows.size() and error.is_empty():
		var row := rows[_row]
		if row.indent < indent:
			break
		line_number = row.line
		if row.indent != indent:
			_fail("缩进和上一条同级语句不一致。")
			break
		_tokens = row.tokens
		_index = 0
		_row += 1
		var kind := _peek()
		var command := {"kind": kind, "line": line_number}
		var compound := kind in ["if", "elif", "else", "for", "while", "def"]
		if compound:
			_index += 1
			match kind:
				"def":
					if depth != 0:
						_fail("请在程序顶层定义函数。")
					command.name = _name()
					command.params = _parameters()
				"for":
					command.name = _name()
					_expect("in")
					command.expr = _expression()
				"if", "elif", "while":
					command.expr = _expression()
			_expect(":")
		elif kind in ["break", "continue", "return", "pass"]:
			_index += 1
			if kind == "return":
				if not in_function:
					_fail("return 只能写在函数内。")
				if not _peek().is_empty():
					command.expr = _expression()
			elif kind != "pass" and not in_loop:
				_fail("%s 只能写在循环内。" % kind)
		else:
			command.kind = "expr"
			command.expr = _expression()
			if _peek() in ["=", "+=", "-=", "*=", "/=", "//=", "%="]:
				if command.expr.get("kind") not in ["var", "index"]:
					_fail("等号左侧需要变量名或列表下标。")
				command.kind = "assign"
				command.op = _peek()
				command.target = command.expr
				_index += 1
				command.expr = _expression()
			elif command.expr.get("kind") != "call":
				_fail("请写出一条完整的指令。")
		if not _peek().is_empty():
			_fail("请检查 %s 附近的语法。" % _peek())
		if not error.is_empty():
			break
		if compound:
			if _row >= rows.size() or rows[_row].indent <= indent:
				_fail("冒号下方需要至少一条缩进的指令。")
				break
			command.body = _block(rows[_row].indent, depth + 1, in_function or kind == "def",
				in_loop or kind in ["while", "for"])
		if kind in ["elif", "else"]:
			if body.is_empty() or body[-1].kind != "if" or body[-1].has("otherwise"):
				line_number = row.line
				_fail("该分支前缺少同级 if。")
			elif kind == "elif":
				body[-1].branches.append(command)
			else:
				body[-1].otherwise = command.body
		else:
			if kind == "if":
				command.branches = [{"expr": command.expr, "body": command.body, "line": row.line}]
			body.append(command)
	return body

func _parameters() -> Array:
	var names := []
	_expect("(")
	if not _accept(")"):
		while error.is_empty():
			var param := _name()
			if param in names:
				_fail("函数参数不能重名。")
			names.append(param)
			if not _accept(","):
				break
		_expect(")")
	return names

func _arguments(end: String, depth: int) -> Array:
	var args := []
	if not _accept(end):
		while error.is_empty():
			args.append(_expression(1, depth + 1))
			if not _accept(",") or _peek() == end:
				break
		_expect(end)
	return args

# 按 Python 运算优先级构建表达式，比较链中的中间项只求值一次。
func _expression(min_rank := 1, depth := 0) -> Dictionary:
	if depth > MAX_DEPTH:
		_fail("表达式嵌套太深，请用变量保存中间结果。")
		return {}
	var left := _atom(depth)
	while error.is_empty():
		var op := _peek()
		if op == "not" and _peek(1) == "in":
			op = "not in"
		var rank: int = PRECEDENCE.get(op, 0)
		if rank < min_rank:
			break
		_index += 2 if op == "not in" else 1
		var right := _expression(rank + 1, depth + 1)
		if rank == 4:
			if left.get("kind") != "compare" or left.get("grouped", false):
				left = {"kind": "compare", "first": left, "pairs": []}
			left.pairs.append({"op": op, "rhs": right})
		else:
			left = {"kind": "binary", "op": op, "lhs": left, "rhs": right}
	return left

func _atom(depth: int) -> Dictionary:
	var token := _peek()
	var node: Dictionary
	if token.is_empty():
		_fail("缺少数值或表达式。")
		return {}
	if token in ["not", "+", "-"]:
		_index += 1
		return {"kind": "unary", "op": token, "expr": _expression(3 if token == "not" else 7, depth + 1)}
	if _accept("("):
		node = _expression(1, depth + 1)
		_expect(")")
		# (a < b) == True 比较的是括号里的布尔结果，不能合并为比较链。
		if node.get("kind") == "compare":
			node.grouped = true
	elif _accept("["):
		node = {"kind": "list", "items": _arguments("]", depth)}
	elif token[0] in ["'", "\""]:
		_index += 1
		node = {"kind": "literal", "value": token.substr(1, token.length() - 2)}
	elif token.is_valid_int():
		_index += 1
		if token.length() > 10 or int(token) > MAX_INTEGER:
			_fail("整数超出本课程范围。")
		node = {"kind": "literal", "value": int(token)}
	elif token in ["True", "False", "None"]:
		_index += 1
		node = {"kind": "literal", "value": null if token == "None" else token == "True"}
	else:
		var name := _name()
		if _accept("."):
			name += "." + _name()
			if _peek() != "(":
				_fail("方法名后需要加括号。")
		if _accept("("):
			node = {"kind": "call", "name": name, "args": _arguments(")", depth)}
		else:
			node = {"kind": "var", "name": name}
	while error.is_empty() and _accept("["):
		node = {"kind": "index", "base": node, "index": _expression(1, depth + 1)}
		_expect("]")
	return node
