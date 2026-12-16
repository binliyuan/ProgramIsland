extends SceneTree

## 离线测试，仅构建程序和内存棋盘，不加载玩家存档。
const Program := preload("res://scripts/program.gd")
var tested := 0
var failures := 0
var p := Program.new()
var tiles := {}
var gems := {Vector2i(1, 0): true, Vector2i(3, 0): true}

func check(ok: bool, label: String) -> void:
	tested += 1
	if not ok:
		failures += 1
		printerr("FAIL %s: %s, %s" % [label, p.error, p.position])

func run_text(source: String, features := {}) -> void:
	p.run(source, tiles, gems, {}, Program.INVALID_CELL, features)

func _initialize() -> void:
	for x in range(-2, 12):
		for y in range(-2, 5):
			tiles[Vector2i(x, y)] = true
	run_text("# 标签\na = 1 + 2 * 3\nb = (a + 1) // 2\ncoder.forward(b) # 4")
	check(p.error.is_empty() and p.position == Vector2i(4, 0) and p.rows.size() == 3, "四则运算与行数")
	run_text("a = -7 // 3\nb = -7 % 3\nc = 7 % -3\nd = 8 / 2")
	check(p.error.is_empty() and p.variables == {"a": -3, "b": 2, "c": -2, "d": 4}, "整除和取余")
	run_text("for n in range(4, -1, -2):\n    coder.forward(n)\ncoder.backward(3)")
	check(p.error.is_empty() and p.position == Vector2i(3, 0) and p.steps[-1] == "backward()" and p.metric_moves() == 9, "倒退与带步长的循环")
	run_text("for i in range(2):\n    for j in range(3):\n        coder.forward(i * j)")
	check(p.error.is_empty() and p.metric_moves() == 3 and p.variables.i == 1 and p.variables.j == 2, "嵌套循环变量")
	run_text("for i in range(8):\n    if i == 0:\n        continue\n    elif 1 <= i < 4:\n        move()\n    else:\n        break")
	check(p.error.is_empty() and p.metric_moves() == 3 and p.variables.i == 4, "比较链、elif、break、continue")
	run_text("while not at_goal() and coder.can_move():\n    coder.forward(1)\n    if on_crystal():\n        collect()", {"goal": Vector2i(3, 0)})
	check(p.error.is_empty() and p.gems.is_empty() and p.steps.size() == 5, "传感器与 while")
	run_text("if can_move_left() and can_move_right() and can_move_back():\n    coder.left()\n    coder.right()")
	check(p.error.is_empty() and p.heading == 0 and p.metric_moves() == 2, "方向判断与左右转")
	run_text("v = True or never_set\nx = False and (1 // 0)\ny = not False")
	check(p.error.is_empty() and p.variables.v and not p.variables.x and p.variables.y, "布尔短路")
	run_text("ok = (1 < 2 < 3) == True and True == (2 < 3)")
	check(p.error.is_empty() and p.variables.ok, "括号内的比较链独立求值")
	run_text("""n = 99
def sum_to(n):
    if n <= 0:
        return 0
    return n + sum_to(n - 1)
def walk(n, angle):
    if n > 0:
        coder.forward(angle)
        walk(n - 1, angle)
walk(sum_to(3), 1)
""")
	check(p.error.is_empty() and p.variables.n == 99 and p.metric_moves() == 6, "递归、参数、局部作用域、返回值")
	run_text("""data = [2, 1] * 2 + [4]
data[-1] -= 2
data.append(data.pop(0))
n = 0
for v in data:
    n += v
coder.forward(n)
""")
	check(p.error.is_empty() and p.variables.data == [1, 2, 1, 2, 2] and p.metric_moves() == 8, "列表操作和遍历")
	run_text("""graph = [[1, 2], [0, 3], [0], [1]]
seen = [0]
previous = [-1] * len(graph)
queue = [0]
while len(queue) > 0:
    i = queue.pop(0)
    for n in graph[i]:
        if n not in seen:
            previous[n] = i
            seen.append(n)
            queue.append(n)
if not 4 in seen:
    coder.forward(previous[3])
""")
	check(p.error.is_empty() and p.variables.previous == [-1, 0, 0, 1] and p.variables.seen == [0, 1, 2, 3] and p.metric_moves() == 1, "邻接表广度优先遍历")
	run_text("for turn in 'LR':\n    if turn == 'L':\n        left()\n    else:\n        right()")
	check(p.error.is_empty() and p.steps == ["left()", "right()"], "字符串遍历")
	run_text("coder.forward(3)", {"auto_collect": true})
	check(p.error.is_empty() and p.gems.is_empty() and gems.size() == 2 and p.steps == ["move()", "collect()", "move()", "move()", "collect()"], "自动收集及回放记录")
	var animals := {Vector2i.RIGHT: "hungry"}
	p.run("if near_animal():\n    feed()\n    snap()", tiles, {}, animals)
	check(p.error.is_empty() and animals[Vector2i.RIGHT] == "hungry" and p.fed == 1 and p.photographed == 1, "喂食和拍照不污染原关卡")
	p.run("board()\nif aboard():\n    vehicle_forward(2)\n    vehicle_right()\n    disembark()", tiles, {}, {}, Vector2i.RIGHT)
	check(p.error.is_empty() and p.position == Vector2i(3, 0) and p.metric_ride() == 2 and p.metric_moves() == 1 and not p.aboard, "载具移动和指标")
	p.run("move()", tiles, {}, {Vector2i(2, 1): "colony"})
	check(not p.error.is_empty() and p.position == Vector2i.ZERO, "栖息地保护范围")
	var mission := {"model_name": "样本#1", "goal": Vector2i(2, 0), "model_ready": true}
	run_text("car0.forward(3)\ncar0.backward(1)\ncar0.left()\ncar0.right()\ncar0.callModel('样本#1')", mission)
	check(p.error.is_empty() and p.model_called and p.steps[-1] == "model()" and p.metric_moves() == 6, "目标处调用指定模型")
	run_text("car0.callModel('样本#1')", mission)
	check(not p.error.is_empty() and not p.model_called, "未到目标格")
	run_text("car0.forward(2)\ncar0.callModel('别的模型')", mission)
	check(not p.error.is_empty() and not p.model_called, "错误模型")
	mission.model_ready = false
	run_text("car0.forward(2)\ncar0.callModel('样本#1')", mission)
	check(not p.error.is_empty() and not p.model_called, "未训练模型")
	run_text("move()")
	check(p.error.is_empty() and p.steps.size() == 1 and p.gems.size() == 2 and p.variables.is_empty() and not p.model_called and p.fed == 0, "复用实例时重置状态")
	var invalid := [
		" ", "if True:\nleft()", "else:\n    pass", "foo = 12 @ 3", "return 0", "break",
		"def test(a, a):\n    return a", "def step(n):\n    pass\nstep()", "import os",
		"for i in range(0, 5, 0):\n    pass", "x = 5 // 0", "x = 5 % 0", "x = 1000000000 * 20",
		"for i in range(1000000):\n    pass", "a = 1\nif a = 2:\n    pass",
		"coder.forward(-1)", "coder.forward('a')", "coder.forward()", "coder.forward(missing)",
		"load('res://Main.tscn')", "OS.execute('id')", "a = []\na.append(a)", "a = []\na.pop()",
		"a = [1]\nx = a[2]", "a = [1]\na[-2] = 3", "a = [1] * 100000000",
		"a = []\nb = [a]\na.append(b)", "a = [1]\na[0] = a", "a = [1]\na.pop(99)",
		"a = []\nfor i in range(64):\n    a = [a]",
		"a = []\nb = a\nwhile True:\n    item = []\n    b.append(item)\n    b = item",
		"def recur():\n    recur()\nrecur()", "while True:\n    pass",
		"for i in range(600):\n    left()", "n = " + "1+".repeat(120) + "1",
		"n = " + "(".repeat(32) + "1" + ")".repeat(32),
		"n = 1\n".repeat(513), "a = '" + "x".repeat(1024) + "'",
		"if True:\n    if True:\n        pass\n  else:\n    pass",
	]
	for source: String in invalid:
		run_text(source)
		check(not p.error.is_empty(), "应拒绝 " + source.left(40))
	print("课程解释器测试共 %d 项，失败 %d 项。" % [tested, failures])
	quit(1 if failures > 0 else 0)
