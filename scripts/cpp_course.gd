extends RefCounted

## Converts the C++ lesson syntax into commands for the existing simulator.
static func translate(source: String) -> Dictionary:
	var depth := 0
	var output := PackedStringArray()
	var forward := RegEx.create_from_string("^(?:coder\\.(?:forward|backward)|vehicle_forward)\\s*\\(\\s*([0-9]{1,2}|[a-zA-Z_]\\w*)\\s*\\);$")
	var loop := RegEx.create_from_string("^for\\s*\\(\\s*int\\s+([a-zA-Z_]\\w*)\\s*=\\s*0\\s*;\\s*\\1\\s*<\\s*([0-9]{1,2}|[a-zA-Z_]\\w*)\\s*;\\s*(?:\\1\\+\\+|\\+\\+\\1)\\s*\\)\\s*\\{$")
	var assignment := RegEx.create_from_string("^(?:int\\s+)?([a-zA-Z_]\\w*)\\s*=\\s*([0-9]{1,2}|[a-zA-Z_]\\w*)\\s*;$")
	var conditions := RegEx.create_from_string("^if\\s*\\(\\s*(can_move|on_crystal)\\(\\)\\s*\\)\\s*\\{$")
	for raw in source.split("\n"):
		var line := raw.get_slice("//", 0).strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("}"):
			depth -= 1
			if depth < 0:
				return {"error": "多余的右花括号。"}
			line = line.substr(1).strip_edges()
			if line.is_empty():
				continue
			if line != "else {":
				return {"error": "右花括号后只能接 else 开头的分支。"}
		var repeat := loop.search(line)
		var condition := conditions.search(line)
		var steps := forward.search(line)
		var variable := assignment.search(line)
		var instruction := ""
		if repeat != null:
			instruction = "for %s in range(%s):" % [repeat.get_string(1), repeat.get_string(2)]
		elif condition != null:
			instruction = "if %s():" % condition.get_string(1)
		elif steps != null:
			instruction = line.trim_suffix(";")
		elif variable != null:
			instruction = "%s = %s" % [variable.get_string(1), variable.get_string(2)]
		elif line == "else {":
			instruction = "else:"
		elif line in ["coder.forward;", "move();", "left();", "right();", "collect();",
				"jump();", "feed();", "snap();", "board();", "disembark();", "vehicle_left();", "vehicle_right();"]:
			instruction = "move()" if line == "coder.forward;" else line.trim_suffix(";")
		else:
			return {"error": "检查 C++ 关卡指令和行末分号：%s" % line}
		output.append("    ".repeat(depth) + instruction)
		if instruction.ends_with(":"):
			depth += 1
	if depth != 0:
		return {"error": "缺少右花括号。"}
	return {"source": "\n".join(output)}
