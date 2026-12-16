extends RefCounted

## 工具箱只提供可编辑的示例。判定始终以玩家当前的程序为准。
static func pages(level: Dictionary, cpp: bool) -> Dictionary:
	var chapter := int(level.get("chapter", -1))
	var ai := level.has("model_name")
	var end := ";" if cpp else ""
	var prefix := "car0." if ai else "coder."
	var movement := {
		"前进": prefix + "forward(1)" + end,
		"左转": prefix + "left()" + end,
		"右转": prefix + "right()" + end,
	}
	if chapter != 0 or level.get("number", 1) > 5:
		movement["后退"] = prefix + "backward(1)" + end
	if ai:
		var quote := "\"" if cpp else "'"
		movement["调用模型"] = "car0.callModel(" + quote + level.model_name + quote + ")" + end
	elif not level.get("auto_collect", false) and not level.get("gem_cells", []).is_empty():
		movement["收集"] = "collect()" + end
	var result := {"探索车" if ai else "Coder": movement}
	if level.get("vehicle_target", 0) > 0:
		result["载具"] = {"登乘": "board()" + end, "驾驶": "vehicle_forward(1)" + end,
			"左转": "vehicle_left()" + end, "右转": "vehicle_right()" + end, "下车": "disembark()" + end}
	if chapter < 2:
		result["科考"] = {"收集": "collect()" + end, "喂食": "feed()" + end,
			"拍照": "snap()" + end, "跳跃": "jump()" + end}
	if chapter >= 1 or chapter < 0:
		var flow := {}
		flow["重复"] = "for (int i = 0; i < 3; ++i) {\n    " + prefix + "forward(1);\n}" if cpp else "for i in range(3):\n    " + prefix + "forward(1)"
		if chapter >= 2 or chapter < 0:
			flow["变量"] = ("int steps = 2;\n" if cpp else "steps = 2\n") + prefix + "forward(steps)" + end
			flow["条件"] = "if (can_move()) {\n    move();\n} else {\n    right();\n}" if cpp else "if can_move():\n    move()\nelse:\n    right()"
			flow["当…时"] = "while (can_move()) {\n    move();\n}" if cpp else "while can_move():\n    move()"
		if chapter >= 4:
			flow["跳出"] = "break" + end
			flow["跳过"] = "continue" + end
		result["逻辑"] = flow
	if chapter >= 6 and not ai:
		var advanced := {"函数": "void walk(int n) {\n    coder.forward(n);\n}\nwalk(2);" if cpp else "def walk(n):\n    coder.forward(n)\nwalk(2)"}
		advanced["返回"] = "return" + end
		if chapter >= 7:
			advanced["列表"] = "vector<int> route = {1, 2, 3};" if cpp else "route = [1, 2, 3]"
			advanced["追加"] = "route.push_back(1);" if cpp else "route.append(1)"
		if chapter >= 9:
			advanced["递归"] = "void walk(int n) {\n    if (n > 0) {\n        move();\n        walk(n - 1);\n    }\n}\nwalk(3);" if cpp else "def walk(n):\n    if n > 0:\n        move()\n        walk(n - 1)\nwalk(3)"
		result["函数"] = advanced
	if not ai and chapter >= 3:
		result["感知"] = {"前方": "can_move()", "左侧": "can_move_left()", "右侧": "can_move_right()",
			"后方": "can_move_back()", "晶体": "on_crystal()", "终点": "at_goal()"}
	if chapter == 10:
		result["坐标"] = {
			"通行": "can_pass()", "查坐标": "can_pass_coordinate(1, 0, 1, \"car0\")",
			"查方向": "can_pass_direction(\"left\", \"car0\")", "查物品": "check_location(1, 0, 1)",
			"朝向": "get_orientation()", "下一格": "predict_forward_coordinates()",
			"当前位置": "get_coordinates(\"car0\")", "目标位置": "get_coordinates(\"goal\")",
		}
	result["调试"] = {"打印": "print(1)" + end, "位置": "print(get_coordinates(\"car0\"))" + end,
		"朝向": "print(get_orientation())" + end, "终点": "print(get_coordinates(\"goal\"))" + end}
	return result

static func count_lines(source: String, cpp: bool) -> int:
	var count := 0
	for raw in source.split("\n"):
		var statement := raw.get_slice("//" if cpp else "#", 0).strip_edges()
		if not statement.is_empty() and statement not in ["{", "}"]:
			count += 1
	return count
