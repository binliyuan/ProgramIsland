extends "res://scripts/lesson_runtime.gd"

## 运动与互动只操作本次运行的棋盘副本。steps 是渲染器使用的逐步回放记录。
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const INVALID_CELL := Vector2i(-9999, -9999)
const MAX_STEPS := 512
const MAX_OUTPUT_LINES := 64
const MAX_OUTPUT_LENGTH := 256
const RELATIVE := ["forward", "right", "backward", "left"]
const CARDINAL := ["east", "south", "west", "north"]
const SENSORS := ["can_pass", "can_pass_coordinate", "can_pass_direction",
	"check_location", "get_orientation", "predict_forward_coordinates", "get_coordinates"]

var steps: Array[String] = []
## 与 steps 一一对应的源代码行号，从 1 开始。同一行可生成多步动作。
var step_lines: Array[int] = []
var output: Array[String] = []
var _score_cells: Array[Vector2i] = []
var _vehicle_cells: Array[Vector2i] = []
var position := Vector2i.ZERO
var heading := 0
var tiles: Dictionary
var gems: Dictionary
var fed := 0
var photographed := 0
var aboard := false
var animals: Dictionary
var riding_tiles: Dictionary
var move_count := 0
var turn_count := 0
var ride_moves := 0
var model_called := false
var visited := {}
var photographed_cells := {}
var vehicles_used := {}
var vehicle_origin := INVALID_CELL
var stops := 0
var _features: Dictionary

func run(source: String, level_tiles: Dictionary, level_gems: Dictionary,
		level_animals := {}, level_vehicle := INVALID_CELL, level_features := {}) -> void:
	steps.clear()
	step_lines.clear()
	output.clear()
	tiles = level_tiles
	gems = level_gems.duplicate()
	animals = level_animals.duplicate()
	_features = level_features
	riding_tiles = level_features.get("vehicle_tiles", {}).duplicate()
	position = level_features.get("start", Vector2i.ZERO)
	visited = {position: true}
	heading = posmod(int(level_features.get("heading", 0)), 4)
	move_count = 0
	turn_count = 0
	ride_moves = 0
	photographed_cells.clear()
	vehicles_used.clear()
	vehicle_origin = INVALID_CELL
	stops = 0
	photographed = 0
	fed = 0
	aboard = false
	model_called = false
	if level_vehicle != INVALID_CELL and tiles.has(level_vehicle):
		riding_tiles[level_vehicle] = level_vehicle
	for cell: Vector2i in riding_tiles:
		riding_tiles[cell] = cell
	_score_cells.assign(gems.keys())
	_score_cells.sort_custom(_board_order)
	_vehicle_cells.assign(riding_tiles.keys())
	_vehicle_cells.sort_custom(_board_order)
	interpret(source)

func violate_five_meter(next: Vector2i) -> bool:
	for cell: Vector2i in animals:
		if animals[cell] == "colony":
			var distance := (cell - next).abs()
			if maxi(distance.x, distance.y) <= 1:
				return true
	return false

func _walkable(cell: Vector2i) -> bool:
	return tiles.has(cell) and not violate_five_meter(cell)

func _record(code: String) -> bool:
	if steps.size() >= MAX_STEPS:
		fail("动作超过 %d 步，请检查循环次数。" % MAX_STEPS)
		return false
	steps.append(code)
	step_lines.append(_line)
	return true

func _travel(kind: String, count: int) -> void:
	if count < 0 or count > MAX_STEPS:
		fail("移动距离应在 0 至 %d 之间。" % MAX_STEPS)
		return
	if kind == "vehicle_forward" and not aboard:
		fail("先登乘雪橇，才能驾驶。")
		return
	if aboard and kind in ["move", "backward"]:
		fail("请用驾驶指令移动，或先下车再步行。")
		return
	var delta: Vector2i = DIRECTIONS[heading]
	if kind == "backward":
		delta = -delta
	elif kind == "jump":
		if _features.has("gaps") and not _features.gaps.has(position + delta):
			fail("只能跳过前方标记的裂缝，请检查位置和方向。")
			return
		delta *= 2
	for i in count:
		var target := position + delta
		if not tiles.has(target):
			fail("前方不是可跳跃的裂缝地形。" if kind == "jump" else "没有道路，请检查移动距离和方向。")
			return
		if violate_five_meter(target):
			fail("太靠近企鹅栖息地了！请遵守五米原则，绕开动物前进。")
			return
		if not _record(kind + "()"):
			return
		position = target
		visited[target] = true
		if kind == "vehicle_forward":
			ride_moves += 1
			vehicles_used[vehicle_origin] = true
		else:
			move_count += 1
		if _features.get("auto_collect", false) and gems.has(position):
			if not _record("collect()"):
				return
			gems.erase(position)

func _call_model(args: Array) -> Variant:
	if args.size() != 1 or not args[0] is String:
		return fail("请用引号填写一个模型名。")
	if String(_features.get("model_name", "")).is_empty() or args[0] != _features.model_name:
		return fail("模型名不匹配，请检查本关的模型名称。")
	if not _features.get("model_ready", false):
		return fail("请先训练模型，使准确率达到本关要求。")
	if position != _features.get("goal", INVALID_CELL):
		return fail("请先移动到目标格，再调用模型。")
	if _record("model()"):
		model_called = true
	return null

# 按地图从上到下、同行从左到右编号。拿走晶体或移动载具不会让其他对象改号。
func _board_order(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y if a.y != b.y else a.x < b.x

func _coordinates(name: String) -> Variant:
	var cell: Variant
	if name == "car0":
		cell = position
	elif name == "goal":
		cell = _features.get("goal")
	else:
		var score := name.begins_with("score")
		var suffix := name.trim_prefix("score" if score else "vehicle")
		if not (score or name.begins_with("vehicle")) or not suffix.is_valid_int() \
				or suffix.length() > 8 or str(int(suffix)) != suffix or int(suffix) < 0:
			return fail("坐标对象请使用 car0、goal、score0 或 vehicle0 等名称。")
		var index := int(suffix)
		if score and index < _score_cells.size():
			if gems.has(_score_cells[index]):
				cell = _score_cells[index]
		elif not score and index < _vehicle_cells.size():
			var origin := _vehicle_cells[index]
			cell = position if aboard and origin == vehicle_origin else riding_tiles.find_key(origin)
	if cell == null or cell == INVALID_CELL:
		return null
	return [cell.x, cell.y]

func _location(cell: Vector2i) -> String:
	# 起点、终点和车上都可以有晶体，优先返回可拾取的物品。
	if gems.has(cell):
		return "score"
	if cell == position:
		return "car"
	if riding_tiles.has(cell):
		return "vehicle"
	if animals.has(cell):
		return "colony" if animals[cell] == "colony" else "animal"
	if _features.get("gaps", {}).has(cell):
		return "gap"
	if not tiles.has(cell):
		return "void"
	if violate_five_meter(cell):
		return "blocked"
	return "goal" if cell == _features.get("goal") else "road"

func _sense(cmd: String, args: Array) -> Variant:
	if cmd == "get_coordinates":
		if args.size() > 1 or (not args.is_empty() and not args[0] is String):
			return fail("get_coordinates 接受一个对象名，例如 'car0' 或 'score0'。")
		return _coordinates("car0" if args.is_empty() else args[0])
	# 所有机器人传感器都可以省略最后一个 'car0' 参数。
	if cmd != "check_location" and not args.is_empty() and args.back() is String and args.back() == "car0":
		args = args.slice(0, args.size() - 1)
	match cmd:
		"can_pass_coordinate", "check_location":
			if args.size() not in [2, 3] or not args[0] is int or not args[1] is int:
				return fail("%s 需要整数坐标 x、y，可再指定地图层 1。" % cmd)
			if args.size() == 3 and (not args[2] is int or args[2] != 1):
				return fail("当前棋盘只有第 1 层。")
			var cell := Vector2i(args[0], args[1])
			return _walkable(cell) if cmd == "can_pass_coordinate" else _location(cell)
		"can_pass_direction":
			if args.size() != 1 or not args[0] is String:
				return fail("请用引号填写方向，例如 can_pass_direction('left', 'car0')。")
			var i := RELATIVE.find(args[0])
			if i >= 0:
				i = (heading + i) % 4
			else:
				i = CARDINAL.find(args[0])
			if i < 0:
				return fail("相对方向为 forward、right、backward、left，绝对方向为 east、south、west、north。")
			return _walkable(position + DIRECTIONS[i])
		"get_orientation":
			if not args.is_empty():
				return fail("get_orientation 只接受可选的 'car0'。")
			return CARDINAL[heading]
		"can_pass", "predict_forward_coordinates":
			if args.size() > 1 or (not args.is_empty() and not args[0] is int):
				return fail("%s 接受可选的整数距离和 'car0'。" % cmd)
			var distance: int = 1 if args.is_empty() else args[0]
			if distance < 0 or distance > MAX_STEPS:
				return fail("探测距离应在 0 至 %d 之间。" % MAX_STEPS)
			var delta: Vector2i = DIRECTIONS[heading]
			if cmd == "predict_forward_coordinates":
				var target := position + delta * distance
				return [target.x, target.y]
			for i in range(1, distance + 1):
				if not _walkable(position + i * delta):
					return false
			return true
	return fail("未知传感器。")

# 只处理课程值。边遍历边裁剪，避免先把大型嵌套列表整体转换成字符串。
func _format_value(value: Variant, limit: int, depth := 0) -> String:
	if value == null:
		return "None".left(limit)
	if value is bool:
		return ("True" if value else "False").left(limit)
	if value is String:
		return ("'" + value.left(limit) + "'").left(limit) if depth > 0 else value.left(limit)
	if not value is Array:
		return str(value).left(limit)
	if depth >= 8:
		return "[…]".left(limit)
	var result := "["
	for item: Variant in value:
		if result.length() >= limit:
			break
		if result.length() > 1:
			result += ", "
		if result.length() < limit:
			result += _format_value(item, limit - result.length(), depth + 1)
	return (result + "]").left(limit)

func _print_line(args: Array) -> void:
	if output.size() >= MAX_OUTPUT_LINES:
		output[-1] = "……输出超过 %d 行，后续内容已省略。" % MAX_OUTPUT_LINES
		return
	var text := ""
	for i in args.size():
		if i > 0:
			text += " "
		if text.length() > MAX_OUTPUT_LENGTH:
			break
		text += _format_value(args[i], MAX_OUTPUT_LENGTH + 1 - text.length())
	if text.length() > MAX_OUTPUT_LENGTH:
		text = text.left(MAX_OUTPUT_LENGTH - 1) + "…"
	output.append(text)

func lesson_command(name: String, args: Array) -> Variant:
	if name == "print":
		_print_line(args)
		return null
	if name == "car0.callModel":
		return _call_model(args)
	var cmd := name
	if name.contains("."):
		if name.get_slice(".", 0) not in ["coder", "car", "car0"]:
			return fail("未知角色：%s。" % name)
		cmd = name.get_slice(".", 1)
	if cmd in SENSORS:
		return _sense(cmd, args)
	match cmd:
		"forward", "backward", "vehicle_forward":
			if args.size() > 1 or (not args.is_empty() and not args[0] is int):
				return fail("移动指令需要一个整数距离。")
			if args.is_empty() and cmd != "vehicle_forward":
				return fail("请在括号里填写移动距离。")
			_travel("move" if cmd == "forward" else cmd, 1 if args.is_empty() else args[0])
			return null
	if not args.is_empty():
		return fail("不支持带这些参数的指令：%s。" % name)
	var ahead: Vector2i = position + DIRECTIONS[heading]
	match cmd:
		"can_move": return _walkable(ahead)
		"can_move_left": return _walkable(position + DIRECTIONS[posmod(heading - 1, 4)])
		"can_move_right": return _walkable(position + DIRECTIONS[(heading + 1) % 4])
		"can_move_back": return _walkable(position - DIRECTIONS[heading])
		"on_crystal": return gems.has(position)
		"at_goal": return position == _features.get("goal", INVALID_CELL)
		"aboard": return aboard
		"near_animal":
			for direction: Vector2i in DIRECTIONS:
				if animals.has(position + direction):
					return true
			return false
		"move", "jump":
			_travel(cmd, 1)
		"left", "right", "vehicle_left", "vehicle_right":
			if cmd.begins_with("vehicle_") and not aboard:
				return fail("先登乘雪橇，才能驾驶。")
			if _record(cmd + "()"):
				heading = posmod(heading + (1 if cmd.ends_with("right") else -1), 4)
				turn_count += 1
		"collect":
			if _record("collect()") and not gems.erase(position):
				return fail("机器人脚下没有晶体。")
		"feed":
			if animals.get(ahead) != "hungry":
				return fail("前方没有需要喂食的企鹅。")
			if _record("feed()"):
				animals[ahead] = "fed"
				fed += 1
		"snap":
			if not animals.has(ahead) or animals[ahead] == "hungry":
				return fail("前方没有可拍照的企鹅，或它还没吃到鱼。")
			if photographed_cells.has(ahead):
				return fail("这只企鹅已经拍过了，请寻找下一个拍摄点。")
			if _record("snap()"):
				photographed_cells[ahead] = true
				photographed += 1
		"board":
			if aboard:
				return fail("已经在车上，请先下车再换乘。")
			if not riding_tiles.has(ahead):
				return fail("前方没有雪橇。请先走到雪橇旁边再登乘。")
			if _record("board()"):
				aboard = true
				vehicle_origin = riding_tiles[ahead]
				riding_tiles.erase(ahead)
				position = ahead
				visited[ahead] = true
		"disembark":
			if not aboard:
				return fail("现在不在雪橇上。")
			if riding_tiles.has(position):
				return fail("此处已有一辆车，请换个位置停车。")
			if _record("disembark()"):
				riding_tiles[position] = vehicle_origin
				stops += 1
				aboard = false
		_:
			return fail("暂不支持这条指令：%s。" % name)
	return null

func metric_moves() -> int:
	return move_count + turn_count

func metric_ride() -> int:
	return ride_moves
