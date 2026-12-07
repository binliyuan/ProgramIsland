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
var fed := 0
var photographed := 0
var aboard := false
var animals: Dictionary
var riding_tiles: Dictionary
var move_count := 0
var turn_count := 0
var ride_moves := 0

const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

func run(source: String, level_tiles: Dictionary, level_gems: Dictionary,
		level_animals := {}, level_vehicle := Vector2i(-9999, -9999), level_features := {}) -> void:
	tiles = level_tiles
	gems = level_gems.duplicate()
	animals = level_animals
	riding_tiles = level_features.get("vehicle_tiles", {})
	position = level_features.get("start", Vector2i.ZERO)
	heading = 0
	var vehicle_start: Vector2i = level_vehicle
	if vehicle_start != Vector2i(-9999, -9999) and tiles.has(vehicle_start):
		riding_tiles[vehicle_start] = "V"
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
	var vehicle_pattern := RegEx.create_from_string("^vehicle_forward\\(\\s*" + argument + "\\s*\\)$")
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
		var vehicle := vehicle_pattern.search(code)
		var assign := assignment.search(code)
		index += 1
		if code in ["move()", "left()", "right()", "collect()", "jump()",
				"feed()", "snap()", "board()", "disembark()", "vehicle_forward()",
				"vehicle_left()", "vehicle_right()"]:
			commands.append({"code": code})
		elif forward != null:
			commands.append({"code": "repeat", "body": [{"code": "move()"}], "count": forward.get_string(1)})
		elif vehicle != null:
			commands.append({"code": "repeat", "body": [{"code": "vehicle_forward()"}], "count": vehicle.get_string(1)})
		elif assign != null:
			commands.append({"code": "assign", "name": assign.get_string(1), "value": assign.get_string(2)})
		elif repeat != null or code == "if can_move():" or code == "if on_crystal():" \
				or code == "if aboard():" or code == "if near_animal():":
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

func violate_five_meter(next: Vector2i) -> bool:
	# 五米原则只针对「企鹅栖息地」：栖息地本身及其周围八格都不能落脚。
	# 个体企鹅（hungry / normal / fed）是科考对象，站在旁边喂食、拍照是允许的。
	if animals.has(next) and animals[next] == "colony":
		return true
	for offset in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0),
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var neighbour: Vector2i = next + offset
		if animals.has(neighbour) and animals[neighbour] == "colony":
			return true
	return false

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
				elif violate_five_meter(ahead):
					error = "太靠近企鹅了！南极科考要遵守五米原则，绕开动物前进。"
				else:
					position = ahead
					move_count += 1
			"jump()":
				steps.append(code)
				var direction: Vector2i = DIRECTIONS[heading]
				var target: Vector2i = position + direction * 2
				if not tiles.has(target):
					error = "前方不是可跳跃的裂缝地形。"
				elif violate_five_meter(target):
					error = "跳跃落点太靠近企鹅，违反五米原则。"
				else:
					position = target
					move_count += 1
			"left()", "right()":
				steps.append(code)
				heading = posmod(heading + (1 if code == "right()" else -1), 4)
				turn_count += 1
			"collect()":
				steps.append(code)
				if not gems.erase(position):
					error = "机器人脚下没有晶体。"
			"feed()":
				steps.append(code)
				var target_feed: Vector2i = position + DIRECTIONS[heading]
				if not animals.has(target_feed) or animals[target_feed] != "hungry":
					error = "前方没有需要喂食的企鹅。"
				else:
					# 喂饱后企鹅留在原地（可以接着拍照），不再是饥饿状态
					animals[target_feed] = "fed"
					fed += 1
			"snap()":
				steps.append(code)
				if not animals.has(ahead) or animals[ahead] == "hungry":
					error = "前方没有可拍照的企鹅，或它还没吃到鱼。"
				else:
					photographed += 1
			"board()":
				steps.append(code)
				var vehicle_cell: Vector2i = position + DIRECTIONS[heading]
				if not riding_tiles.has(vehicle_cell):
					error = "前方没有雪橇。请先走到雪橇旁边再登乘。"
				else:
					aboard = true
					position = vehicle_cell
			"disembark()":
				steps.append(code)
				if not aboard:
					error = "现在不在雪橇上。"
				else:
					aboard = false
			"vehicle_forward()":
				steps.append(code)
				if not aboard:
					error = "先登乘雪橇，才能驾驶。"
				else:
					var target: Vector2i = position + DIRECTIONS[heading]
					if not tiles.has(target):
						error = "雪橇前方没有道路。"
					elif violate_five_meter(target):
						error = "雪橇也撞不上企鹅！五米原则要记牢。"
					else:
						position = target
						ride_moves += 1
			"vehicle_left()", "vehicle_right()":
				steps.append(code)
				if not aboard:
					error = "先登乘雪橇，才能驾驶。"
				else:
					heading = posmod(heading + (1 if code == "vehicle_right()" else -1), 4)
					turn_count += 1
			"if can_move():":
				var passes := tiles.has(ahead) and not violate_five_meter(ahead)
				execute(command.body if passes else command.get("else", []))
			"if on_crystal():":
				execute(command.body if gems.has(position) else command.get("else", []))
			"if aboard():":
				execute(command.body if aboard else command.get("else", []))
			"if near_animal():":
				var near := false
				for offset in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
					if animals.has(position + offset):
						near = true
				execute(command.body if near else command.get("else", []))
			"assign":
				var value := resolve_integer(command.value)
				if error.is_empty():
					variables[command.name] = value
			"repeat":
				for iteration in range(resolve_integer(command.count)):
					execute(command.body)
					if not error.is_empty():
						break

func metric_moves() -> int:
	return move_count + turn_count

func metric_ride() -> int:
	return ride_moves
