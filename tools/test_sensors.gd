extends SceneTree

## godot --headless --script res://tools/test_sensors.gd
## 只在内存中创建棋盘，不访问存档。
const Program := preload("res://scripts/program.gd")
var p := Program.new()
var tested := 0
var failed := 0
var tiles := {}
var gems := {Vector2i(0, 2): true, Vector2i(1, 0): true}
var actors := {Vector2i(4, 1): "colony", Vector2i(2, 2): "normal"}
var features := {
	"goal": Vector2i(2, 3),
	"gaps": {Vector2i(2, 0): true},
	"vehicle_tiles": {Vector2i(1, 2): true, Vector2i(1, 1): true}
}

func check(condition: bool, description: String) -> void:
	tested += 1
	if not condition:
		failed += 1
		printerr("FAIL ", description, " ", p.error, " ", p.output.slice(0, 4))

func run_code(source: String) -> void:
	p.run(source, tiles, gems, actors, Program.INVALID_CELL, features)

func lines_equal(source: String, expected: Array, label: String) -> void:
	run_code(source)
	check(p.error.is_empty() and p.output == expected, label)

func _initialize() -> void:
	for y in 4:
		for x in 6:
			if Vector2i(x, y) != Vector2i(2, 0):
				tiles[Vector2i(x, y)] = true
	lines_equal("""print(get_coordinates('car0'), get_orientation())
print(predict_forward_coordinates(), get_coordinates('goal'))
print(can_pass(), can_pass('car0'), can_pass(2, 'car0'))
print(predict_forward_coordinates(4, 'car0'))
print(get_coordinates())""",
		["[0, 0] east", "[1, 0] [2, 3]", "True True False", "[4, 0]", "[0, 0]"], "前向探测与预测不改变位置")
	check(p.steps.is_empty() and p.step_lines.is_empty(), "感知和输出不生成动作")
	lines_equal("""print(can_pass_coordinate(0, 1, 1, 'car0'), can_pass_coordinate(-1, 0))
print(can_pass_coordinate(2, 0), can_pass_coordinate(3, 1), can_pass_coordinate(1, 1))
print(check_location(0, 0, 1), check_location(1, 0, 1), check_location(2, 0, 1))
print(check_location(0, 1), check_location(1, 1), check_location(2, 3))
print(check_location(4, 1), check_location(3, 2), check_location(2, 2), check_location(9, 9))""",
		["True False", "False False True", "car score gap", "road vehicle goal", "colony blocked animal void"], "通行性、保护范围及对象类型")
	lines_equal("""for i in range(4):
    print(get_orientation('car0'), predict_forward_coordinates('car0'))
    print(can_pass_direction('left', 'car0') == can_move_left())
    print(can_pass_direction('right') == can_move_right())
    print(can_pass_direction('forward') == can_move())
    print(can_pass_direction('backward') == can_move_back())
    right()""",
		["east [1, 0]", "True", "True", "True", "True", "south [0, 1]", "True", "True", "True", "True",
		 "west [-1, 0]", "True", "True", "True", "True", "north [0, -1]", "True", "True", "True", "True"], "四种朝向下的相对探测与原 API 一致")
	lines_equal("""left()
for d in ['east', 'south', 'west', 'north']:
    print(car0.can_pass_direction(d))
print(coder.get_orientation(), car0.get_coordinates())
print(can_pass(), predict_forward_coordinates())""",
		["True", "True", "False", "False", "north [0, 0]", "False [0, -1]"], "绝对方向独立于车头朝向")
	lines_equal("""print(get_coordinates('score0'), get_coordinates('score1'))
move()
print(check_location(1, 0), get_coordinates('score0'))
collect()
print(get_coordinates('score0'), get_coordinates('score1'), get_coordinates('score2'))
print(check_location(1, 0), can_pass())""",
		["[1, 0] [0, 2]", "score [1, 0]", "None [0, 2] None", "car False"], "按行编号并在拾取后保持其他编号不变")
	lines_equal("""print(get_coordinates('vehicle0'), get_coordinates('vehicle1'))
right()
move()
left()
board()
print(get_coordinates('vehicle0'), get_coordinates('car0'))
vehicle_forward(1)
print(get_coordinates('vehicle0'), check_location(1, 1))
disembark()
coder.backward(1)
print(check_location(2, 1), get_coordinates('vehicle0'))
print(get_coordinates('vehicle1'), get_coordinates('vehicle2'))""",
		["[1, 1] [1, 2]", "[1, 1] [1, 1]", "[2, 1] road", "vehicle [2, 1]", "[1, 2] None"], "载具停靠点随驾驶和下车更新")
	check(p.step_lines == [2, 3, 4, 5, 7, 9, 10], "载具及后退动作行号")
	p.run("# 说明\n\ndef walk(n):\n    coder.forward(n)\n    coder.left()\nwalk(2)\nprint('到站')\ncar0.callModel('Sky')",
		{Vector2i.ZERO: true, Vector2i.RIGHT: true, Vector2i(2, 0): true}, {Vector2i.RIGHT: true}, {},
		Program.INVALID_CELL, {"goal": Vector2i(2, 0), "auto_collect": true, "model_name": "Sky", "model_ready": true})
	check(p.error.is_empty() and p.steps == ["move()", "collect()", "move()", "left()", "model()"] and
		p.step_lines == [4, 4, 4, 5, 8] and p.output == ["到站"], "物理行号包含注释与空行，自动拾取使用实际调用行")
	run_code("for i in range(2):\n    if i == 0:\n        right()\n    else:\n        left()\nmove()\nmove()")
	check(not p.error.is_empty() and p.step_lines == [3, 5, 6] and p.steps.size() == 3, "失败的动作不污染行号")
	lines_equal("print()\nprint('点#1', None, True, False)\nprint([1, ['a', False], None])",
		["", "点#1 None True False", "[1, ['a', False], None]"], "布尔值、空值和嵌套列表")
	run_code("print('字' * 500)\nprint([1] * 900)")
	check(p.error.is_empty() and p.output.size() == 2 and p.output[0].length() == Program.MAX_OUTPUT_LENGTH and
		p.output[1].length() == Program.MAX_OUTPUT_LENGTH and p.output[1].ends_with("…"), "长字符串与列表限制")
	run_code("for i in range(200):\n    print(i)\nmove()")
	check(p.error.is_empty() and p.output.size() == Program.MAX_OUTPUT_LINES and p.output[-1].contains("省略") and
		p.step_lines == [3], "输出过多时截断，仍继续运行")
	run_code("bad = ")
	check(not p.error.is_empty() and p.output.is_empty() and p.step_lines.is_empty(), "重复运行即使解析失败也要清空旧记录")
	p.run("print(get_coordinates('goal'), get_coordinates('score0'), check_location(1, 0))", tiles, {})
	check(p.error.is_empty() and p.output == ["None None road"], "无目标或晶体时返回 None")
	for expression: String in [
		"get_coordinates(0)", "get_coordinates('unknown')", "get_coordinates('score-1')",
		"get_orientation('car1')", "predict_forward_coordinates(-1)", "predict_forward_coordinates(1000000)",
		"can_pass('car1')", "can_pass(True)", "can_pass_coordinate(1)", "can_pass_coordinate(0, 1, 1, 'car7')",
		"can_pass_direction('sideways')", "can_pass_direction(1)", "check_location([], 0)", "check_location(0, 0, 2)"
	]:
		run_code(expression)
		check(p.error.begins_with("第 1 行") and p.steps.is_empty(), "拒绝错误参数 " + expression)
	print("棋盘传感、输出及行号测试 %d 项，失败 %d 项。" % [tested, failed])
	quit(1 if failed else 0)
