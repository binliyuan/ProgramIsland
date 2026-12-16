extends "res://scripts/lesson_runtime.gd"

## 运动与互动只操作本次运行的棋盘副本。steps 是渲染器使用的逐步回放记录。
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const INVALID_CELL := Vector2i(-9999, -9999)
const MAX_STEPS := 512

var steps: Array[String] = []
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

func lesson_command(name: String, args: Array) -> Variant:
	if name == "car0.callModel":
		return _call_model(args)
	var cmd := name
	if name.contains("."):
		if name.get_slice(".", 0) not in ["coder", "car", "car0"]:
			return fail("未知角色：%s。" % name)
		cmd = name.get_slice(".", 1)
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
