extends RefCounted

## 四邻接星图。每行用 | 分隔，点是空隙，横线是路。第二栏是校验行程的绝对
## 朝向（0 右、1 下、2 左、3 上），用于标记晶体与计步。搜索程序只读星图。
const Lesson = preload("res://scripts/content/route_lesson.gd")
const DIR := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const MAPS := [
	# 侦测基础
	["S---|.-.-|...G", "00011"],
	["S----|.-..-|.-..-|....G", "0000111"],
	["S-----|.-.-.-|.-.-.G", "0000011"],
	["S-----|.-.-.-|.-.---|.--..-|.....G", "000001111"],
	["S----|..-..|..-..|..G..", "00111"],
	["S...|-...|-...|---G|-...|---.", "111000"],
	["S------|....-.-|....G.-|....-..", "000011"],
	["S.....|-.....|-.....|-.....|----G-|-.....|---...", "11110000"],
	["S.---|-.-.-|---.-|-....|----G", "11110000"],
	["S.----G|-.-....|---.---|..-.-.-|-----.-", "1100330000"],
	["S.---|-.-..|-----|-.-..|-.---|-....|----G", "1111110000"],
	["S--.---|..-.-..|-.-----|-.-....|-.-----|-.-...-|----G.-", "0011111100"],
	["S--.-|-.-.-|-.---|-...-|-.G--", "0011001122"],
	["S.-----|-.-.-.-|---.-.G|....-..|-------", "110033000011"],
	["S----|..-.-|G.-.-|-...-|---.-|-.-.-|-.---", "000011111122332233"],
	["S.----G|-.-....|---.---|..-.-.-|---.-.-|..-...-|-------", "1100330000"],
	["S.---.-|-...-.-|-----.G|....-.-|-------", "11000011222200000033"],
	["S------|-......|-----.-|-.-.-.-|-.-.---|-.-.-..|G.-.---", "000000222222111111"],
	["S------|-.-.-..|-.-.-.-|-.-.-.-|G.-.---", "0000002222221111"],
	["S.-----|-.-....|-.----G|-.....-|-.-----|-...-.-|-----.-", "11111100003322000033"],
	# 算法基础
	["S------|-...-..|-.G.---|-.-.-.-|-.---.-", "11113333000011112233"],
	["S--.---|..-...-|-.-.---|-.-.-.-|---.-.-|-.-.-..|G.-----", "00111122331111"],
	["S------|-.-.-..|-.-.---|......-|------G", "113300113300110011"],
	["S----.-|..-.-.-|---.-.-|..-...-|-.-----|-.....-|------G", "0011220011000011"],
	["S--.---|-...-.-|-----.G|..-....|-------", "0022110000330011"],
	["S.-----|-.-....|------G|-.....-|-.-----|..-.-..|---.---", "11003300002222110000"],
	["S------|-.-.-.-|-.-.-.-|-...-..|-.----G", "000000113322111100"],
	["S------|-...-.-|-.-.G.-|-.-.-..|-.---.-|-.-.-.-|-.-.---", "00000011332211"],
	["S.--G--|-.-...-|-----.-|-.-...-|-.---.-", "11001100223300223300"],
	["S--.---|-...-..|---.---|-.-...-|-.-.---|-.....-|----G--", "110011332211110000"],
	["S------|..-.-..|--G.-.-|-.-...-|-.-----", "0000113300222211"],
	["S--.G.-|-.-.-.-|-.-----|....-..|-----.-|..-.-.-|---.---", "113300110033"],
	["S------|....-.-|-------|-...-.-|G.---.-", "000011222211"],
	["S----.-|-.-...-|-----.-|..-.-.-|G.-.---|-...-..|-------", "0011001111222233"],
	["S------|-.-.-.-|-.-.---|....-.-|G----.-", "000011112222"],
	["S.-----|-.-.-..|-.-.--G|-.-....|-----.-|-.-...-|-------", "1111003333001100"],
	["S------|-.-...-|---.---|..-...-|---.G--", "000000111122"],
	["S------|-.-.-.-|-.-.-.-|-.-.-.-|-.---.-|-.-....|-.----G", "001111110000"],
	["S.---.-|-...-.-|-------|..-.-.-|---.--G", "1100000011"],
	["S------|-...-..|-.-----|....-..|-------|-.-.-..|G--.---", "00001111221122"],
	# 侦测进阶
	["S------|..-.-..|-----.G|-.-.-.-|-.---.-|-.-...-|-------", "0011111100003333"],
	["S.-------|-.-.-....|-.--G.---|-.-.-.-..|---.-----|-.-.-.-..|-----.---", "1111003300"],
	["S.---.G|-.-...-|-------|-.-.-.-|-------", "1100000033"],
	["S--------|....-.-..|-------.G|-.-.-...-|---------", "00001111000033"],
	["S.-----|-.-.-.-|-------|-...-.-|-----.G|..-.-..|---.---", "1100000011"],
	["S--.-----|-.-.-.-.-|-.-.-----|..-.-...-|-------.-|-.-.-...-|---.---.G", "001111003300001111"],
	["S.----G|-.-.-.-|---.---|-.-.-..|-------", "1100330000"],
	["S------.G|....-...-|-.-------|-.-.-.-.-|---------", "000011000033"],
	["S.-----|-.-...-|-.-----|-.-.-.-|-------|-.-...-|-.-.G--", "11110000001122"],
	["S----.G--|..-.-...-|---.-----|..-.-.-..|-.-------|-.-.-...-|-----.---", "00001100003322"],
	# 广度优先搜索
	["S.G--|-...-|-----|-.-.-|-----", "1100003322"],
	["S.-----|-.-.-..|------G|-...-..|-------", "11000000"],
	["S--.-|-...-|-----|..-.-|-----|-.-..|----G", "1100111100"],
	["S------|..-.-.-|---.---|....-.-|-------|-.-...-|-.--G.-", "00001111221100"],
	["S----|..-.-|-----|-.-..|----G", "00111100"],
	["S------|-.-.-..|---.--G|-.....-|-------", "00001100"],
	["S.G--|-...-|-.---|-.-.-|---.-|-.-.-|-----", "11110033003322"],
	["S----.-|..-...-|---.---|-.-.-.-|-.----G|..-.-..|-------", "0011110000"],
	["S------|-.-.-.-|-----.G|..-.-..|-------", "00000011"],
	["S------.-|-...-.-.-|---.-.---|-.-.-.-.-|-------.G", "000000110011"],
	# 深度优先搜索
	["S.---.-|-...-.-|-------|..-.-.-|---.-.G", "1100000011"],
	["S------|..-....|-----.-|-...-.-|---.---|-.-...-|-.-.G--", "00110011001122"],
	["S--.---|..-.-..|-------|......-|G------", "0011000011222222"],
	["S.-.---|-.-.-.-|---.-.G|-.-.-..|-.---.-|..-.-.-|---.---", "1100110033330011"],
	["S--.G|..-.-|---.-|..-.-|-----", "001111003333"],
	["S.G--.-|-...-.-|---.---|-.-...-|-.-----", "110011000033223322"],
	["S--.-|-...-|-----|-.-..|-.---|-...-|---.G", "1100110011"],
	["S.-.-.G|-.-.-.-|-----.-|..-.-.-|---.---|....-..|-------", "11000011003333"],
	["S.---|-.-..|-----|..-.-|G----", "110000112222"],
	["S--.--G|..-.-..|---.---|-...-.-|-------", "0011221100000033223300"],
	["S----|-...-|-.G.-|-.-..|---.-|-.-.-|-----", "11110033"],
	["S----.-|-.....-|-------|....-.-|G----.-|-.-...-|-----.-", "1100001122112233"],
	["S.---|-.-.-|---.-|-.-.-|---.G", "110033001111"],
	["S----.-|-.-...-|-.-----|....-.-|G------", "001100112222"],
	["S----|....-|-----|....-|-----|-.-.-|--G.-", "000011112211"],
	["S------|......-|-.-----|-.-.-..|-------|....-.-|G----.-", "000000112211112222"],
	["S----|..-.-|-----|..-.-|G----", "00111122"],
	["S.-----|-.-.-.-|-----.-|..-...-|------G", "1100110000"],
	["S.--G|-.-..|---.-|-.-.-|-----|-.-.-|-.---", "11003300"],
	["S.-----|-...-.-|-------|-...-.-|-.-----|-...-..|---.--G", "110000111100"],
]

static func design(r: Lesson) -> void:
	var data: Array = MAPS[r.number - 1]
	var rows := String(data[0]).split("|")
	var route := String(data[1])
	var location := Vector2i.ZERO
	var heading := 0
	var sites: Array[Vector2i] = []
	var turns := []
	var lengths := []
	var distance := 0
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				r.extra_cells.append(Vector2i(x, y))
	for digit in route:
		var direction := int(digit)
		if direction != heading:
			if distance > 0:
				r.path.append(distance)
			lengths.append(distance)
			var change := posmod(direction - heading, 4)
			turns.append(change)
			r.path.append("L" if change == 3 else "R")
			if change == 2:
				r.path.append("R")
			distance = 0
			heading = direction
		distance += 1
		location += DIR[heading]
		assert(location in r.extra_cells)
		if location != Vector2i.ZERO and location not in sites:
			sites.append(location)
	assert(rows[location.y][location.x] == "G")
	lengths.append(distance)
	r.path.append(distance)
	sites.pop_back()
	var samples := 1 if r.number <= 8 or r.number in [59, 60] else 2 + int(r.number % 3 == 0)
	for i in samples:
		var index := floori(sites.size() * (i + 1.0) / (samples + 1.0))
		r.stamps.append(sites[index])
	r.fields.merge({
		"steps": route.length(), "last": distance, "first": lengths[0],
		"turns": str(turns), "lengths": str(lengths), "samples": samples,
	})
	if r.number <= 20:
		_sense(r)
	elif r.number <= 40:
		_steer(r)
	elif r.number <= 50:
		_junctions(r, route)
	else:
		var header := _grid(r, rows, location)
		if r.number <= 60:
			_breadth(r, header)
		else:
			_depth(r, header)

# 每次练习只挖去本题的关键表达式，参考代码保留完整上下文。
static func _exercise(r: Lesson, code: String, lessons: Array, offset: int) -> void:
	var lesson: Array = lessons[r.number - offset]
	var text := code.format(r.fields)
	for i in range(3, lesson.size()):
		var fragment := String(lesson[i]).format(r.fields)
		# move() 也会出现在 can_move() 中。要挖空的是循环末尾的独立动作。
		var start := text.rfind(fragment) if fragment == "move()" else text.find(fragment)
		assert(start >= 0, "检查填空 %d %s" % [r.number, fragment])
		text = text.left(start) + "«" + fragment + "»" + text.substr(start + fragment.length())
	r.explain(lesson[0], lesson[1], lesson[2], text)

static func _sense(r: Lesson) -> void:
	var code: String
	match r.number:
		1:
			code = "while can_move():\n    move()\ncoder.right()\ncoder.forward({last})"
		2:
			code = "coder.forward({first})\ncoder.right()\nwhile can_move():\n    move()"
		3:
			code = "while can_move():\n    coder.forward(1)\nif can_move_right():\n    coder.right()\n    coder.forward({last})"
		4:
			code = "while can_move():\n    move()\ncoder.right()\nwhile not at_goal():\n    move()"
		5, 7:
			code = "while not can_move_right():\n    move()\ncoder.right()\ncoder.forward({last})"
		6, 8:
			code = "coder.right()\nwhile not can_move_left():\n    move()\ncoder.left()\ncoder.forward({last})"
		_:
			var right_first := r.number % 2 == 1
			r.fields["primary"] = "right" if right_first else "left"
			r.fields["secondary"] = "left" if right_first else "right"
			r.fields["preferred"] = "右" if right_first else "左"
			code = """for i in range({steps}):
    if not can_move():
        if can_move_{primary}():
            coder.{primary}()
        elif can_move_{secondary}():
            coder.{secondary}()"""
			if r.number >= 17:
				code += """
        elif can_move_back():
            coder.right()
            coder.right()"""
			code += "\n    move()"
			if r.number == 12:
				code = code.replace("    move()", "    coder.forward(1)")
			if r.number in [13, 14, 15, 16]:
				r.auto_collect = false
				code += "\n    if on_crystal():\n        collect()"
	_exercise(r, code, [
		["探路灯", "先探测前方，走到尽头再右转。", "can_move() 检查相邻一格，循环内每次前进一步。", "can_move()"],
		["通道尽头", "避开起点附近的短支路，右转后一直走到底。", "第一段长 {first} 格。转弯后仍要在每次移动前检查前方。", "can_move()"],
		["侧向天线", "先走到主通道尽头，确认右侧有路再转弯。", "can_move_right() 只检查机器人右手边，不会改变朝向。", "can_move_right()"],
		["停止信号", "第一段直行到底，第二段收到终点信号就停下。", "at_goal() 到达时为真，循环应在尚未到达时继续。", "not at_goal()"],
		["右舷缺口", "前方仍有路时，找到第一个向右的出口。", "只要右侧不通就继续前进。发现出口后向右转。", "not can_move_right()"],
		["左舷缺口", "从起点向右转，沿长廊寻找左侧入口。", "传感器随机器人转动。现在要检测左手一侧。", "not can_move_left()"],
		["支线换轨", "在第一处右侧岔道换轨，别越过终点。", "向右转后只走 {last} 格。即使前方还有路，也应停在信标上。", "can_move_right()", "{last}"],
		["反向换轨", "航向改变后找第一个左岔口，从那里走到信标。", "can_move_left() 为真时结束直行，进入左边的通道后走 {last} 格。", "can_move_left()", "{last}"],
		["盲区启动", "起点前方断路。先找可走的侧面，再前进。", "当前方不通才转向，用 not 对前方传感器结果取反。", "not can_move()"],
		["折线避障", "直行优先。遇到障碍先试左边，再试右边。", "判断左边可走时，要使用相同方向的转弯指令。", "can_move_left()"],
		["直达航道", "穿过中途的岔口，直到正前方无法通行。", "把两个侧向判断放在前方受阻的条件内，岔路就不会打断直行。", "not can_move()", "coder.right()"],
		["双重判断", "穿过弯道，前方与左侧都不通时改走右侧。", "elif 只在上一个判断失败时运行，记得检查右面。", "can_move_right()"],
		["样本回收", "沿转弯航道前进，每走一步就检测脚下。", "on_crystal() 返回脚下是否有晶体。有样本才调用 collect()。", "on_crystal()"],
		["经过即取", "抵达每格后扫描，在晶体所在位置停一下并拾取。", "传感器只返回真假，拾取动作需要单独写在 if 里面。", "collect()"],
		["长距巡检", "优先直走，遇阻时先试右侧，沿途取回 {samples} 份样本。", "侦测脚下的判断应与移动同属循环，每次移动后都做一次。", "can_move_right()", "on_crystal()"],
		["弯道采集", "先查前方，再查左、右两侧，移动后回收晶体。", "受阻时才改变方向，移动后再通过 on_crystal() 判断是否拾取。", "not can_move()", "collect()"],
		["后方雷达", "走到死路后，确认身后有通道就原地掉头。", "can_move_back() 检查背后。连续两个右转可以原地掉头。", "can_move_back()"],
		["折返舱", "到走廊末端回收样本，再沿原路折返。", "左、右都不通时连转两次，随后统一前进一步。", "coder.right()\n            coder.right()"],
		["离开断桥", "走完两条支线。优先直行，死路处利用后方雷达。", "前、右、左依次检查，都不通再探测背后。", "not can_move()", "can_move_back()"],
		["失联探针", "保持直行优先。遇阻按左、右、后的顺序寻找出路。", "检查右侧的分支出现在左侧之后，背后是最后一个选项。", "can_move_right()", "can_move_back()"],
	], 1)

static func _steer(r: Lesson) -> void:
	var code: String
	if r.number <= 28:
		var right := r.number <= 24
		r.fields["primary"] = "right" if right else "left"
		r.fields["secondary"] = "left" if right else "right"
		code = """for i in range({steps}):
    if can_move_{primary}():
        coder.{primary}()
    elif can_move():
        pass
    elif can_move_{secondary}():
        coder.{secondary}()
    else:
        coder.right()
        coder.right()
    move()"""
		if r.number == 28:
			code = code.trim_suffix("move()") + "coder.forward(1)"
	elif r.number <= 32:
		code = """def choose(right):
    if right and can_move_right():
        coder.right()
    elif not right and can_move_left():
        coder.left()
    elif not can_move():
        if can_move_left():
            coder.left()
        elif can_move_right():
            coder.right()
        else:
            coder.right()
            coder.right()
for i in range({steps}):
    choose(i % 4 < 2)
    move()"""
	elif r.number <= 36:
		code = """# 1 右转，3 左转
turns = {turns}
legs = {lengths}
for i in range(len(turns)):
    coder.forward(legs[i])
    if turns[i] == 1:
        coder.right()
    else:
        coder.left()
coder.forward(legs[-1])"""
	else:
		code = """def steer(t):
    if t == 3:
        coder.left()
    else:
        for j in range(t):
            coder.right()
turns = [0] + {turns}
legs = {lengths}
for i in range(len(legs)):
    steer(turns[i])
    for j in range(legs[i]):
        if can_move():
            move()"""
	_exercise(r, code, [
		["靠右巡航", "在每一格先查右侧，保持右手贴墙。", "这次右转优先于直行。只有右边不通才检查前方。", "can_move_right()"],
		["向前滑行", "保持靠右巡航。右侧封闭且前方通畅时保持原方向。", "pass 表示不做额外动作。各个分支执行完毕后统一前进一步。", "can_move()"],
		["越过岔道", "按右、前、左、后的顺序检查每个出口。", "当右侧和前面都不通时，改查机器人左侧。", "can_move_left()"],
		["回头弯", "在右手扶墙法中补上走进死路时的动作。", "执行到 else 说明三面都被封住，要连续右转两次才能沿原路返回。", "coder.right()\n        coder.right()"],
		["左岸巡航", "换到左侧扶墙，优先选择左手方向的道路。", "把首个判断改为检查左侧。每轮循环只选择一个出口。", "can_move_left()"],
		["保持航向", "左边不通、前方有路时，沿当前航向通过岔口。", "检查前方的传感器是 can_move()。这个分支不需要额外转向。", "can_move()"],
		["末位出路", "先查左侧和前方，再查剩余侧面。", "第三个分支检测右侧，只有前三个方向均受阻才允许掉头。", "can_move_right()"],
		["单步推进", "左手扶墙，一轮只前进一格，途中遇死路就掉头。", "把移动留在分支外，调用 coder.forward，距离填写一格。", "coder.forward(1)"],
		["交替巡线", "偶数对步先靠右，接下来的两步改靠左，四步一轮。", "i 从零开始，i % 4 的结果为 0 或 1 时传入 True。", "i % 4 < 2"],
		["航向开关", "让参数 right 同时控制右侧优先与左侧优先。", "右侧优先且通道存在时才能右转。使用 and 同时要求两个条件成立。", "right and can_move_right()"],
		["反向阶段", "每四步中的后两步优先向左探测。", "右侧优先的开关为假时才去左边，试试 not right。", "not right and can_move_left()"],
		["回旋节拍", "按两步右优先、两步左优先的节拍通过折线通道。", "函数只负责选方向。循环传入 i 对 4 取余后是否小于 2 的结果。", "i % 4 < 2", "move()"],
		["分段飞行", "按航段表前进，在每段末尾读取一次转向指令。", "第 i 个转弯前应先走 legs 中下标为 i 的那段距离。", "legs[i]"],
		["末段留白", "最后一段没有转向指令，用负下标读出它的长度。", "长度列表比转向列表多一项，用下标 -1 读最后一项。", "legs[-1]"],
		["舵角译码", "把转向表中的数字 1 和 3 译为右转和左转。", "在条件中判断 turns[i] 是否等于 1。用两个等号表示比较。", "turns[i] == 1"],
		["零长航段", "起点需要立刻转弯。保留首段的零长度，逐段读取。", "每次先读路程再读转向，循环次数应当等于转向表长度。", "len(turns)", "legs[i]"],
		["封装驾驶", "让函数 steer 接收每段开始前的转向编号。", "两张表已对齐。传入 turns 的第 i 项，函数会处理 0、1、3。", "turns[i]"],
		["缩短旋转", "用一次左转替代三次右转，节省两次动作。", "当 t 等于 3 时直接调用 coder.left()，其余情况仍按次数右转。", "t == 3"],
		["逐格校验", "把一整段飞行分解为单格，并检查每格是否可通行。", "内层循环的次数取自 legs[i]，每次移动前先调用 can_move()。", "legs[i]", "can_move()"],
		["对齐航表", "逐段读取两张表，转向后沿当前航段逐格推进。", "用路程表的长度控制外层循环，再把相同下标的舵角传入函数。", "len(legs)", "turns[i]"],
	], 21)

# 路口日志记录局部决定，教学程序必须自己侦测直道、弯道及岔路。
static func _junctions(r: Lesson, route: String) -> void:
	var at := Vector2i.ZERO
	var face := 0
	var left_count := 0
	var right_count := 0
	var signals := []
	var choices := []
	for digit in route:
		var direction := int(digit)
		var exits := []
		if at + DIR[face] in r.extra_cells:
			exits.append(0)
		if at + DIR[(face + 1) % 4] in r.extra_cells:
			right_count += 1
			exits.append(1)
		if at + DIR[(face + 3) % 4] in r.extra_cells:
			left_count += 1
			exits.append(3)
		var change := posmod(direction - face, 4)
		if exits.size() > 1:
			choices.append(exits.find(change))
		if change != 0:
			signals.append(right_count if change == 1 else -left_count)
			right_count = 0
			left_count = 0
		at += DIR[direction]
		face = direction
	r.fields["signals"] = str(signals)
	r.fields["choices"] = str(choices)
	var code: String
	if r.number <= 44:
		code = """# 正数找右出口，负数找左出口
for signal in {signals}:
    n = abs(signal)
    while n > 0:
        if signal > 0 and can_move_right():
            n -= 1
        elif signal < 0 and can_move_left():
            n -= 1
        if n > 0:
            move()
    if signal > 0:
        coder.right()
    else:
        coder.left()
    move()
while not at_goal():
    move()"""
	else:
		code = """def exits():
    options = []
    if can_move():
        options.append(0)
    if can_move_right():
        options.append(1)
    if can_move_left():
        options.append(3)
    return options
choices = {choices}
while not at_goal():
    roads = exits()
    index = 0
    if len(roads) > 1:
        index = choices.pop(0)
    if roads[index] == 1:
        coder.right()
    elif roads[index] == 3:
        coder.left()
    move()"""
		if r.number >= 48:
			r.auto_collect = false
			code += "\n    if on_crystal():\n        collect()"
	_exercise(r, code, [
		["数路口", "把信号的符号当方向，绝对值当作需要数到的出口序号。", "abs(signal) 去掉正负号，得到还要经过多少个同侧出口。", "abs(signal)"],
		["选择性扫描", "只在信号指示的这一侧有出口时减少计数。", "右侧出口必须同时满足信号为正和右侧可通行。", "signal > 0 and can_move_right()"],
		["停在岔口", "侦测到指定出口后就地转向，避免多走一格。", "检测后如果 n 已经变成 0，机器人应停在当前格等待转向。", "if n > 0:"],
		["末端锁定", "逐一响应左右信号，最后一段根据目标传感器停车。", "正信号选择右边。所有信号用完后，要在尚未到达目标时继续走。", "abs(signal)", "not at_goal()"],
		["出口清单", "把当前能走的方向按前、右、左的顺序记录下来。", "每个方向都要单独检查，允许多个方向同时出现在 options 里。", "return options"],
		["唯一路径", "只有遇到多个出口时才消耗一条决策。", "用 len(roads) 统计可走的方向。若只有一条路，直接使用下标 0。", "len(roads) > 1"],
		["取出决策", "把路口选择按到达顺序放在列表中，每次取最早的一条。", "pop(0) 会返回并删除列表第一项，使下一条决策来到队首。", "choices.pop(0)"],
		["顺路采样", "在多出口路口读取决策，移动后扫描地面。", "移动后才检查脚下的 on_crystal()，检测到样本再收集。", "on_crystal()", "collect()"],
		["编号与方向", "先用选择表确定出口下标，再把该出口的方向编号译为动作。", "roads 保存方向，index 保存下标。方向编号 1 对应右转。", "roads[index] == 1"],
		["自主巡检", "自动通过单出口路段，在岔路取下一条决策并回收全部样本。", "条件为出口数超过 1。此时用 pop(0) 取下一项，前进后检查脚下。", "len(roads) > 1", "choices.pop(0)", "on_crystal()"],
	], 41)

# 星图加一圈边界，四个偏移都可以直接取下标，不会把上一行末格误认作左邻居。
static func _grid(r: Lesson, rows: PackedStringArray, goal: Vector2i) -> String:
	var width := rows[0].length() + 2
	var border := ".".repeat(width)
	var source := "# 点是空隙，S 起点，G 终点，* 晶体\n"
	source += "grid = '" + border + "'\n"
	for y in rows.size():
		var row := rows[y]
		for gem in r.stamps:
			if gem.y == y:
				row = row.left(gem.x) + "*" + row.substr(gem.x + 1)
		source += "grid += '." + row + ".'\n"
	source += "grid += '" + border + "'\n"
	source += "w = %d\nstart = w + 1\ngoal = %d\n" % [width, (goal.y + 1) * width + goal.x + 1]
	r.fields["stop"] = (r.stamps[0].y + 1) * width + r.stamps[0].x + 1
	return source + "# 从右向下顺时针的四个相邻格偏移\nstep = [1, w, -1, -w]\n"

const DRIVE := """
# 把绝对方向转换为相对转向
face = 0
for d in path:
    turn = (d - face) % 4
    if turn == 3:
        coder.left()
    else:
        for j in range(turn):
            coder.right()
    move()
    face = d"""

const RESTORE := """
# 沿进入方向回溯，再把方向序列倒过来
back = []
p = goal
while p != start:
    d = prev[p]
    back.append(d)
    p -= step[d]
path = []
while len(back) > 0:
    path.append(back.pop())"""

const DESCEND := """
# 每次走到距离恰好少一格的邻居
p = start
path = []
while p != goal:
    for d in range(4):
        n = p + step[d]
        if dist[n] == dist[p] - 1:
            path.append(d)
            p = n
            break"""

static func _breadth(r: Lesson, header: String) -> void:
	var code: String
	if r.number <= 54:
		code = """# prev 记录第一次进入该格的方向
prev = [-1] * len(grid)
prev[start] = 0
queue = [start]
while len(queue) > 0:
    p = queue.pop(0)
    if p == goal:
        break
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.' and prev[n] == -1:
            prev[n] = d
            queue.append(n)""" + RESTORE
	elif r.number <= 56:
		code = """# 从终点向外扩散，用下标标记队首
dist = [-1] * len(grid)
dist[goal] = 0
queue = [goal]
head = 0
while head < len(queue):
    p = queue[head]
    head += 1
    for delta in step:
        n = p + delta
        if grid[n] != '.' and dist[n] == -1:
            dist[n] = dist[p] + 1
            queue.append(n)""" + DESCEND
	elif r.number <= 58:
		code = """# 一层只处理到终点距离相同的格子
dist = [-1] * len(grid)
dist[goal] = 0
layer = [goal]
while dist[start] == -1:
    following = []
    for p in layer:
        for delta in step:
            n = p + delta
            if grid[n] != '.' and dist[n] == -1:
                dist[n] = dist[p] + 1
                following.append(n)
    layer = following""" + DESCEND
	else:
		code = """def shortest(a, b):
    queue = [a]
    seen = [a]
    routes = [None] * len(grid)
    routes[a] = []
    while len(queue) > 0:
        p = queue.pop(0)
        if p == b:
            return routes[p]
        for d in range(4):
            n = p + step[d]
            if grid[n] != '.' and n not in seen:
                seen.append(n)
                routes[n] = routes[p] + [d]
                queue.append(n)
stop = {stop}
path = shortest(start, stop)
path += shortest(stop, goal)"""
	_exercise(r, header + code + DRIVE, [
		["队首出发", "用队列向四邻扩散，找出移动格数最少的路线。", "先进先出保证先搜索距离近的格子。queue.pop(0) 取最先入队的一格。", "queue.pop(0)"],
		["入队标记", "让每个通行格只进入搜索队列一次，防止绕圈。", "prev 初值是 -1。邻格未被标记时才记录方向并排队，不能等到出队再标记。", "prev[n] == -1"],
		["四邻扩展", "在按行展开的星图上计算四个邻格的编号。", "水平相差一格，垂直相差整行宽度。把当前编号 p 加上 step 中第 d 项。", "p + step[d]", "queue.append(n)"],
		["逆向寻迹", "到达终点后，根据每一格初次进入的方向还原最短路。", "prev[p] 保存方向编号。若从上一格加 step[d] 能到这里，回退就要减去它。", "d = prev[p]", "p -= step[d]"],
		["反向波纹", "把终点设为零层，算出每格距终点的最少步数。", "从 p 第一次发现 n 时，n 比 p 离终点远一格。后面发现的路径不可能更短。", "dist[p] + 1"],
		["游标队列", "保留已处理的格子，用向前移动的队首下标读取队列。", "head 总指向下一个待处理格。每次读取 queue[head] 后让 head 增加一。", "queue[head]", "head += 1"],
		["波前交接", "同时处理一整层，再把新发现的格子交给下一轮。", "following 在本轮开始时清空。遍历完当前层才把它赋给 layer。", "following.append(n)", "layer = following"],
		["下降一步", "从起点出发，沿距离值逐格减小的路线接近信标。", "距离值越小，离目标越近。每次只选 dist[n] 比 dist[p] 少 1 的邻格。", "dist[n] == dist[p] - 1"],
		["中继坐标", "把晶体当成中继站。用两次广度搜索拼接最短航线。", "第一段从 start 到 stop，第二段从 stop 到 goal。将两段有序的方向列表相加。", "shortest(start, stop)", "shortest(stop, goal)"],
		["航线交付", "让广度搜索函数直接返回方向序列，途中必须经过晶体。", "从 p 走向 n 时，将单个方向 d 放入列表，再与已有的 routes[p] 相加。", "routes[p] + [d]", "return routes[p]"],
	], 51)

static func _depth(r: Lesson, header: String) -> void:
	var code: String
	if r.number <= 64:
		code = """# 栈顶是当前格。path 与栈中的每次前进一步对应
stack = [start]
seen = [start]
path = []
while stack[-1] != goal:
    p = stack[-1]
    found = False
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.' and n not in seen:
            seen.append(n)
            stack.append(n)
            path.append(d)
            found = True
            break
    if not found:
        stack.pop()
        path.pop()"""
	elif r.number <= 68:
		code = """seen = []
path = []
def visit(p):
    if p == goal:
        return True
    seen.append(p)
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.' and n not in seen:
            path.append(d)
            if visit(n):
                return True
            path.pop()
    return False
visit(start)"""
	elif r.number <= 72:
		code = """# 保留每个已访问格的第一次进入方向
prev = [-1] * len(grid)
prev[start] = 0
def search(p):
    if p == goal:
        return True
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.' and prev[n] == -1:
            prev[n] = d
            if search(n):
                return True
    return False
search(start)""" + RESTORE
	elif r.number <= 76:
		code = """# 只标记当前路线上的格子，回退时撤销标记
used = [False] * len(grid)
best = [None]
def explore(p, route):
    if best[0] != None and len(route) >= len(best[0]):
        return
    if p == goal:
        best[0] = route
        return
    used[p] = True
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.' and not used[n]:
            explore(n, route + [d])
    used[p] = False
explore(start, [])
path = best[0]"""
	else:
		code = """# 若已有更短或等长的前缀，不必重复搜索
cost = [len(grid)] * len(grid)
best = [None]
def explore(p, route):
    if len(route) >= cost[p]:
        return
    cost[p] = len(route)
    if p == goal:
        best[0] = route
        return
    dx = abs(p % w - goal % w)
    dy = abs(p // w - goal // w)
    if len(route) + dx + dy >= cost[goal]:
        return
    for d in range(4):
        n = p + step[d]
        if grid[n] != '.':
            explore(n, route + [d])
explore(start, [])
path = best[0]"""
	_exercise(r, header + code + DRIVE, [
		["栈顶坐标", "用栈模拟深度优先搜索，每轮先看最近压入的格子。", "栈是后进先出结构。下标 -1 可以查看列表最后一项，又不会移除它。", "p = stack[-1]"],
		["逐层深入", "找到未访问的邻格后，立即以它为新的搜索起点。", "把邻格追加到栈顶，并在记录完方向后用 break 停止检查同层其他出口。", "stack.append(n)", "break"],
		["保留足迹", "深搜遇到回头路时，跳过所有已访问的格子。", "判断 n 是否不在 seen 里，压栈前把 n 记入 seen，回退时保留访问记录。", "n not in seen", "seen.append(n)"],
		["死路撤销", "无法继续深入时，同步撤销栈顶格和最后一次转移。", "当前路径比栈少一个元素。死路返回时，两个列表都要移除末项。", "stack.pop()", "path.pop()"],
		["递归入口", "把当前格交给函数，进入终点时马上报告成功。", "如果 p 等于 goal，返回 True。上层函数会逐层收到这个结果。", "p == goal"],
		["传递成功", "每次选择一个邻格递归。子调用成功后保留整条路径。", "以 n 为参数调用 visit。它返回 True 时直接向上层返回 True。", "if visit(n):"],
		["撤销试探", "探索一条支路之前记下方向，失败时从路径中移除。", "递归调用前追加方向 d。只有调用失败才执行下面的 path.pop()。", "path.append(d)"],
		["无路返回", "若整个分支都找不到目标，把失败交还给上一个路口。", "return False 必须写在邻居循环结束后，否则第一个方向不通就会漏掉其他方向。", "return False"],
		["入边记录", "让递归搜索用进入方向代替访问列表，在环路中避免重复。", "每个格初值为 -1，第一步就给 start 留一个有效标记。", "prev[start] = 0", "prev[n] == -1"],
		["环路导航", "在有环的星图中先记方向再递归，避免重复进入同一个格子。", "把当前方向 d 存入 prev[n]，再让 search 从 n 继续向下。", "prev[n] = d", "if search(n):"],
		["反查来处", "从信标开始反向访问深搜的前驱格，一直退回起点。", "当前进入方向由 prev[p] 给出，用对应偏移量做减法即可找到前驱格。", "d = prev[p]", "p -= step[d]"],
		["恢复顺序", "反向追踪后，用栈恢复从起点出发的行驶顺序。", "back 最后放入的是第一步方向。用 pop() 逐个取末项并追加到 path。", "back.pop()"],
		["多路比较", "深度优先搜索先找到一条路，再寻找格数更少的路线。", "best[0] 暂存当前最短路线。到达目标且没有被剪枝时，用这次的 route 更新它。", "best[0] = route"],
		["分支隔离", "每次递归创建一条新的方向序列，避免修改同层其他分支。", "route + [d] 会生成新列表，原来的 route 在递归返回后仍然可用。", "route + [d]"],
		["清除标记", "在当前路径中拒绝绕圈，返回上层时允许别的分支重新经过。", "进入节点设 used[p] 为真。检查完所有邻格要恢复为 False。", "used[p] = True", "used[p] = False"],
		["长度剪枝", "已经走得不比最佳路线短时，提前停止当前分支。", "已有候选解后，比较当前长度和最佳长度。继续深入只会增加步数。", "len(route) >= len(best[0])"],
		["到达代价", "记录每个位置目前已知的最少到达步数，拒绝重复的长路线。", "cost[p] 是到达 p 的最少步数。若新长度大于或等于它，立即返回。", "len(route) >= cost[p]"],
		["刷新纪录", "同一个格子经不同路线到达时，只继续探索更短的前缀。", "通过筛选意味着新路线更短。将 len(route) 存入 cost[p]，再尝试相邻格。", "cost[p] = len(route)"],
		["距离下界", "忽略障碍，按横纵坐标差的绝对值估计至少还要走几格。", "一维编号对宽度取余得到列号，整除得到行号。两格行差取绝对值就是纵向距离。", "abs(p // w - goal // w)"],
		["最后一跃", "综合到达代价与剩余距离，在带环星图中剪枝并找到最短路线。", "若已走步数加横纵距离之和都不小于 cost[goal]，这条分支不会得到更短的答案。", "len(route) + dx + dy >= cost[goal]", "route + [d]"],
	], 61)
