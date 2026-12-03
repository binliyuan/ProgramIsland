extends RefCounted

var rows: Array[Dictionary] = []
var error := ""
var steps: Array[String] = []
var position := Vector2i.ZERO
var heading := 0
var tiles: Dictionary
var gems: Dictionary
var budget := 300
var variables: Dictionary[String, int] = {}

const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

func run(source: String, level_tiles: Dictionary, level_gems: Dictionary) -> void:
	tiles = level_tiles
	gems = level_gems.duplicate()
	for raw in source.split("\n"):
		var line := raw.get_slice("#", 0).replace("\t", "    ").strip_edges(false)
		if line.strip_edges().is_empty():
			continue
		rows.append({"indent": line.length() - line.strip_edges().length(), "code": line.strip_edges()})
	if rows.is_empty():
		error = "先添加指令，再运行程序。"
		return
	var result := parse(0, 0)
	if error.is_empty() and result.next != rows.size():
		error = "请检查代码缩进。"
	if error.is_empty():
		execute(result.commands)

func parse(index: int, indent: int, depth := 0) -> Dictionary:
	var commands: Array[Dictionary] = []
	var argument := "([0-9]{1,2}|[a-zA-Z_][a-zA-Z_0-9]*)"
	var forward_pattern := RegEx.create_from_string("^coder[.]forward\\(\\s*" + argument + "\\s*\\)$")
	var loop_pattern := RegEx.create_from_string("^for [a-zA-Z_][a-zA-Z_0-9]* in range\\(\\s*" + argument + "\\s*\\):$")
	var assignment := RegEx.create_from_string("^([a-zA-Z_][a-zA-Z_0-9]*)\\s*=\\s*" + argument + "$")
	if depth > 12:
		error = "代码嵌套太深。"
	while index < rows.size() and error.is_empty():
		var row := rows[index]
		if row.indent < indent:
			break
		if row.indent != indent:
			error = "缩进有误，请检查指令所在的位置。"
			break
		var code: String = row.code
		var repeat := loop_pattern.search(code)
		var forward := forward_pattern.search(code)
		var assign := assignment.search(code)
		index += 1
		if code in ["move()", "left()", "right()", "collect()"]:
			commands.append({"code": code})
		elif forward != null:
			commands.append({"code": "repeat", "body": [{"code": "move()"}], "count": forward.get_string(1)})
		elif assign != null:
			commands.append({"code": "assign", "name": assign.get_string(1), "value": assign.get_string(2)})
		elif repeat != null or code == "if can_move():" or code == "if on_crystal():":
			if index >= rows.size() or rows[index].indent <= indent:
				error = "循环或条件下至少需要一条缩进指令。"
				break
			var body := parse(index, rows[index].indent, depth + 1)
			index = body.next
			var command := {"code": code, "body": body.commands, "count": 0}
			if repeat != null:
				command.code = "repeat"
				command.count = repeat.get_string(1)
			elif index < rows.size() and rows[index].indent == indent and rows[index].code == "else:":
				index += 1
				if index >= rows.size() or rows[index].indent <= indent:
					error = "else 下至少需要一条缩进指令。"
					break
				var alternative := parse(index, rows[index].indent, depth + 1)
				command["else"] = alternative.commands
				index = alternative.next
			commands.append(command)
		else:
			error = "暂不支持这条指令：%s" % code
	return {"commands": commands, "next": index}

func resolve_integer(token: String) -> int:
	if token.is_valid_int():
		return int(token)
	if variables.has(token):
		return variables[token]
	error = "变量 %s 尚未赋值。" % token
	return 0

func execute(commands: Array) -> void:
	for command: Dictionary in commands:
		if not error.is_empty():
			return
		budget -= 1
		if budget < 0:
			error = "程序运行步数过多，请缩短循环。"
			return
		var code: String = command.code
		var ahead: Vector2i = position + DIRECTIONS[heading]
		match code:
			"move()":
				steps.append(code)
				if not tiles.has(ahead):
					error = "前方没有道路。试试转向，或先检查前方能否通行。"
				else:
					position = ahead
			"left()", "right()":
				steps.append(code)
				heading = posmod(heading + (1 if code == "right()" else -1), 4)
			"collect()":
				steps.append(code)
				if not gems.erase(position):
					error = "机器人脚下没有晶体。"
			"if can_move():", "if on_crystal():":
				var passes := tiles.has(ahead) if code == "if can_move():" else gems.has(position)
				execute(command.body if passes else command.get("else", []))
			"assign":
				var value := resolve_integer(command.value)
				if error.is_empty():
					variables[command.name] = value
			"repeat":
				for iteration in range(resolve_integer(command.count)):
					execute(command.body)
					if not error.is_empty():
						break
