extends RefCounted

const Lesson = preload("res://scripts/content/route_lesson.gd")

static func design(r: Lesson) -> void:
	match r.chapter:
		6: _definitions(r)
		8: _parameters(r)
		9: _recursion(r)

# 先把一串动作封装为无参数函数，再加入分支、循环和函数间的协作。
static func _definitions(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	var group: int = [0, 2, 1, 3, 4][r.section]
	match group * 4 + r.variety:
		0:
			r.repeat_path(2, [a, t, b, u])
			r.path.append(n + 1)
			r.explain("街区步道", "定义一个跨街区的函数，连续调用两次后进站。", "def 定义函数。把前进、转弯、横移和转回写在同一缩进层。",
				"def block():\n    coder.forward({a})\n    {turn}\n    coder.forward({b})\n    «{other}»\nblock()\n«block()»\ncoder.forward({n} + 1)")
		1:
			r.path = [a, u, b, u, n, u, b, u, a + 1, t, 1]
			r.explain("绕树回转", "把转弯、绕过花坛、再转弯封装为回转函数。", "两段主路的长度不同，但回转部分都包含两次{back}转。",
				"def bend():\n    {other}\n    coder.forward({b})\n    «{other}»\ncoder.forward({a})\nbend()\ncoder.forward({n})\n«bend()»\ncoder.forward({a} + 1)\n{turn}\ncoder.forward(1)")
		2:
			r.path = [b, t, a, u, n, u, a, t, b + 1]
			r.explain("引水出入", "为水渠的入口和出口分别定义动作。两处的转向相反。", "先定义 enter 和 leave，再在主程序中按路线调用。",
				"def enter():\n    {turn}\n    coder.forward({a})\n    {other}\ndef leave():\n    {other}\n    coder.forward({a})\n    «{turn}»\ncoder.forward({b})\nenter()\ncoder.forward({n})\n«leave()»\ncoder.forward({b} + 1)")
		3:
			r.path = [a, t, b + 1, u, a, t, n + 1, u, a]
			r.explain("三座屋顶", "三个屋顶的长度一致，连接它们的连廊长度分别记录。", "让 roof 只负责前进。不同的连廊放在函数外处理。",
				"def roof():\n    coder.forward(«{a}»)\nroof()\n{turn}\ncoder.forward({b} + 1)\n{other}\n«roof()»\n{turn}\ncoder.forward({n} + 1)\n{other}\nroof()")
		4:
			r.path = [a + 1, u, b, t, n, t, b + 1]
			r.auto_collect = false
			r.explain("雨水采集", "编写一个只在脚下有晶体时采集的函数。", "到达每个路口后调用 sample。最后一次在终点调用也要安全。",
				"def sample():\n    if «on_crystal()»:\n        collect()\ncoder.forward({a} + 1)\nsample()\n{other}\ncoder.forward({b})\n«sample()»\n{turn}\ncoder.forward({n})\nsample()\n{turn}\ncoder.forward({b} + 1)\nsample()")
		5:
			r.path = [a, t, b + 1, t, n + 2, t, b + 3]
			r.explain("边缘检测", "将前方无路时的{side}转动作写成函数。在三处拐角调用。", "用 not 和 can_move() 结合得到断路条件。",
				"def corner():\n    if «not can_move()»:\n        {turn}\ncoder.forward({a})\ncorner()\ncoder.forward({b} + 1)\ncorner()\ncoder.forward({n} + 2)\n«corner()»\ncoder.forward({b} + 3)")
		6:
			r.path = [n, u, b + 1, t, a + 1, u, b + 2]
			r.explain("转角信号", "正前方走到路口后，检测左右两侧并选择通道。", "先用 can_move_left() 看左侧，再用 can_move_right() 检查另一侧。",
				"def choose():\n    if «can_move_left()»:\n        coder.left()\n    elif «can_move_right()»:\n        coder.right()\ncoder.forward({n})\nchoose()\ncoder.forward({b} + 1)\nchoose()\ncoder.forward({a} + 1)\nchoose()\ncoder.forward({b} + 2)")
		7:
			r.path = [a, t, b + 1, u, n, t, a + 1]
			r.explain("校验信号", "让函数通过返回值报告是否到站。每次到站前才继续前进。", "return 可以把判断结果交给调用者，not at_goal() 表示还在路上。",
				"def waiting():\n    return «not at_goal()»\ncoder.forward({a})\nif waiting():\n    {turn}\n    coder.forward({b} + 1)\n    {other}\n    coder.forward({n})\nif «waiting()»:\n    {turn}\n    coder.forward({a} + 1)")
		8:
			r.repeat_path(n, [a, t, b + 1, u, 1, u, b + 1, t])
			r.path.append(1)
			r.explain("屋顶花箱", "每座花箱都要绕过其两侧，把绕行动作交给一个函数。", "绕行要回到原方向。循环中先走主路，再调用 detour。",
				"def detour():\n    {turn}\n    coder.forward({b} + 1)\n    {other}\n    coder.forward(1)\n    {other}\n    coder.forward(«{b} + 1»)\n    {turn}\nfor i in range({n}):\n    coder.forward({a})\n    «detour()»\ncoder.forward(1)")
		9:
			r.path = [b, t]
			r.repeat_path(3,[a + 1,u])
			r.path.append(n + 2)
			r.explain("庭院三边", "进入庭院后，用函数内的一次循环检查三条边。", "每条边相等，走完都向{back}转。入口和出口不放进循环。",
				"def courtyard():\n    for edge in range(«3»):\n        coder.forward({a} + 1)\n        {other}\ncoder.forward({b})\n{turn}\n«courtyard()»\ncoder.forward({n} + 2)")
		10:
			r.repeat_path(n,[b + 1, u, a, t])
			r.path.append(n)
			r.explain("逐站停靠", "用 while 让函数一直走到前方无路，循环穿过街区。", "一段是水平路，下一段是纵向路。两段都能用 walk_to_end。",
				"def walk_to_end():\n    while «can_move()»:\n        coder.forward(1)\nfor street in range({n}):\n    walk_to_end()\n    {other}\n    «walk_to_end()»\n    {turn}\nwalk_to_end()")
		11:
			for i in n:
				r.path.append_array([a + i,u,b + 1,t])
			r.path.append(b + 1)
			r.explain("分层绿化", "函数内逐层增加水平步数，完成 {n} 层后走出口。", "用循环内的层号修正长度，主程序只调用一次 grow。",
				"def grow():\n    for layer in range({n}):\n        coder.forward(«{a} + layer»)\n        {other}\n        coder.forward({b} + 1)\n        {turn}\n«grow()»\ncoder.forward({b} + 1)")
		12:
			r.repeat_path(n,[a,t,b,t,a,u,2,u])
			r.path.append(b + n)
			r.explain("往返浇灌", "先定义横跨花坛的辅助函数，再在往返函数中复用它。", "一趟里要调用两次 cross，最后靠另一侧的横道换行。",
				"def cross():\n    coder.forward({a})\ndef irrigate():\n    cross()\n    {turn}\n    coder.forward({b})\n    {turn}\n    «cross()»\n    {other}\n    coder.forward(2)\n    {other}\nfor i in range({n}):\n    «irrigate()»\ncoder.forward({b} + {n})")
		13:
			r.path = [b + 1, t]
			r.repeat_path(n,[a,u,1,t])
			r.path.append(n + 1)
			r.auto_collect = false
			r.explain("采样助手", "把收集动作和台阶动作拆开。每级两处路口都要检查。", "sample 只在有晶体时工作。把两个 sample 调用放在转向之前。",
				"def sample():\n    if on_crystal():\n        collect()\ndef step():\n    coder.forward({a})\n    sample()\n    {other}\n    coder.forward(1)\n    «sample()»\n    {turn}\ncoder.forward({b} + 1)\nsample()\n{turn}\nfor i in range({n}):\n    «step()»\ncoder.forward({n} + 1)")
		14:
			r.path = [a + 1, u, b + 1, t, n + 1, t, a + b, u, b + n]
			r.explain("自动巡线", "先行 {a} 格。让一个函数走直路，另一个函数在路口选方向，循环直到终点。", "先走到路口再判断左右。到达终点时不要再调用转弯函数。",
				"coder.forward({a})\ndef walk():\n    while can_move():\n        coder.forward(1)\ndef choose():\n    if can_move_left():\n        coder.left()\n    else:\n        coder.right()\nwhile «not at_goal()»:\n    walk()\n    if not at_goal():\n        «choose()»")
		15:
			r.path = [a, u]
			for i in n:
				r.path.append_array([b+i, t, 2, u])
			r.path.append(a + 1)
			r.explain("绿廊拼接", "把固定连接段写成函数，由另一个函数控制各段不断加长。", "connector 完成一次侧移。build 每轮只需要计算变化的长度。",
				"def connector():\n    {turn}\n    coder.forward(2)\n    {other}\ndef build():\n    for i in range({n}):\n        coder.forward(«{b} + i»)\n        «connector()»\ncoder.forward({a})\n{other}\nbuild()\ncoder.forward({a} + 1)")
		16:
			for i in n:
				r.path.append_array([b + 1,t if i % 2 == 0 else u, a, u if i % 2 == 0 else t])
			r.path.append(1)
			r.explain("双向立交", "给左右两条匝道分别写函数，在奇数和偶数次交替调用。", "第一个序号为零，先进入{side}侧。两个函数进入方向和退出方向相反。",
				"def first():\n    {turn}\n    coder.forward({a})\n    {other}\ndef second():\n    {other}\n    coder.forward({a})\n    {turn}\nfor i in range({n}):\n    coder.forward({b} + 1)\n    if «i % 2 == 0»:\n        first()\n    else:\n        «second()»\ncoder.forward(1)")
		17:
			r.path = [b + 1,t]
			for i in n:
				r.repeat_path(2,[a + i, u])
			r.path.append(b + n)
			r.explain("逐圈扩建", "每两条边同长。一次函数调用建成一圈，边长逐圈递增。", "外层更新边长，函数内部用两次循环读取当前边长。",
				"def ring():\n    for i in range(2):\n        coder.forward(width)\n        {other}\nwidth = {a}\ncoder.forward({b} + 1)\n{turn}\nfor layer in range({n}):\n    «ring()»\n    width = «width + 1»\ncoder.forward({b} + {n})")
		18:
			r.auto_collect = false
			r.path = [a, u, b+1, t, n+2, t, b+2, u, a+2]
			r.explain("夜班巡查", "沿每段直道逐格搜索，遇到晶体立即收集。", "函数把走一段路和拾取结合起来。路口优先检查左侧。",
				"def inspect():\n    while can_move():\n        coder.forward(1)\n        if «on_crystal()»:\n            collect()\ncoder.forward({a} - 1)\ninspect()\nwhile not at_goal():\n    if can_move_left():\n        coder.left()\n    else:\n        coder.right()\n    «inspect()»")
		19:
			r.path = [a, t]
			for i in n:
				r.path.append_array([1 << i,u,b,t])
			r.path.append(a+2)
			r.explain("信号塔连线", "从一格开始，每轮将塔间距离翻倍，并调用横移函数。", "让函数返回下一个距离。收到返回值后再更新 gap。",
				"def sidestep():\n    {other}\n    coder.forward({b})\n    {turn}\ndef double_gap():\n    return «gap * 2»\ncoder.forward({a})\n{turn}\ngap = 1\nfor tower in range({n}):\n    coder.forward(gap)\n    sidestep()\n    gap = «double_gap()»\ncoder.forward({a} + 2)")

static func _parameters(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	match r.section * 4 + r.variety:
		0:
			r.path = [a,t,b+1,t,n+2,t,a+1]
			r.explain("各段参数", "把距离作为函数的参数。前三段走完都{side}转。", "形参 length 在每次调用时得到新的值，调用顺序就是路线顺序。",
				"def leg(length):\n    coder.forward(«length»)\n    {turn}\nleg({a})\nleg(«{b} + 1»)\nleg({n} + 2)\ncoder.forward({a} + 1)")
		1:
			r.path = [b,u,a,t,n,u,a,t,b+2]
			r.explain("变速台阶", "用同一个 stair 函数通过两级不同宽度的台阶。", "只有主路长度发生变化。横移量固定为 {a}。",
				"def stair(width):\n    coder.forward(«width»)\n    {other}\n    coder.forward({a})\n    {turn}\nstair({b})\nstair(«{n}»)\ncoder.forward({b} + 2)")
		2:
			r.path = [a+1,t,b+1,u,n+1,u,a+b+1]
			r.explain("启动偏移", "每次都比输入距离再多走一格，封装这个偏移。", "把加一的逻辑放进函数体。最后一次传入两个数的和。",
				"def boost(x):\n    coder.forward(«x + 1»)\nboost({a})\n{turn}\nboost({b})\n{other}\nboost({n})\n{other}\nboost(«{a} + {b}»)")
		3:
			r.path = [n,t,b,t,a,u,n+1,u,a+1]
			r.explain("弯道半径", "两处 U 形弯道宽度不同。给两个转向函数传入不同半径。", "一个函数连续两次{side}转，另一个正好相反。半径就是中间走的距离。",
				"def near(x):\n    {turn}\n    coder.forward(x)\n    {turn}\ndef far(x):\n    {other}\n    coder.forward(«x»)\n    {other}\ncoder.forward({n})\nnear({b})\ncoder.forward({a})\nfar(«{n} + 1»)\ncoder.forward({a} + 1)")
		4:
			for i in range(1,n+1):
				r.path.append_array([b+i,t,i,u])
			r.path.append(a+1)
			r.explain("定位编号", "直接传入站点编号，函数根据它算出两段距离。", "站号从一开始。第一段加上基准值 {b}，第二段直接用站号。",
				"def station(index):\n    coder.forward(«index + {b}»)\n    {turn}\n    coder.forward(index)\n    {other}\nfor i in range(1, {n} + 1):\n    «station(i)»\ncoder.forward({a} + 1)")
		5:
			r.path = [a,u,b+1,u,n+1,t,b,t,n+2]
			r.explain("方向编码", "把方向编码成零和一，分别传入同一转向函数。", "零代表{back}转，一代表{side}转。不同参数进入不同分支。",
				"def steer(code):\n    if «code == 0»:\n        {other}\n    else:\n        {turn}\ncoder.forward({a})\nsteer(0)\ncoder.forward({b} + 1)\nsteer(0)\ncoder.forward({n} + 1)\nsteer(«1»)\ncoder.forward({b})\nsteer(1)\ncoder.forward({n} + 2)")
		6:
			r.path = [2*a,t,2*b,t,2*n,u,2*a+1]
			r.explain("双倍传送", "写一个返回双倍距离的函数，让三个站点共用它。", "return 把结果交给调用处，可直接作为前进指令的参数。",
				"def twice(x):\n    return «2 * x»\ncoder.forward(twice({a}))\n{turn}\ncoder.forward(«twice({b})»)\n{turn}\ncoder.forward(twice({n}))\n{other}\ncoder.forward(twice({a}) + 1)")
		7:
			r.path = [a,t,b+1,u,a+1,u,n,t,b+2]
			r.explain("轨迹解码", "正数直接前进，负一和负二对应两种转向。", "先按符号区分前进和转向，再区分不同方向。列表中按路线顺序存储动作。",
				"def decode(op):\n    if «op > 0»:\n        coder.forward(op)\n    elif op == -1:\n        {turn}\n    else:\n        {other}\nfor code in [{a}, -1, {b} + 1, -2, {a} + 1, -2, {n}, -1, {b} + 2]:\n    «decode(code)»")
		8:
			r.path = [a+b,t,a,u,n+b,t,n,u,b+1]
			r.explain("基准距离", "函数外保存公共偏移，函数内用局部变量计算实际距离。", "total 只在函数内部使用。x 是每次调用传入的长度。",
				"offset = {b}\ndef signal(x):\n    total = «x + offset»\n    coder.forward(total)\n    {turn}\n    coder.forward(x)\n    {other}\nsignal({a})\nsignal(«{n}»)\ncoder.forward(offset + 1)")
		9:
			r.path = [n+1,u,b,t,n,u,a,t,n+2]
			r.explain("局部修正", "在函数内部修改形参，观察外部同名变量的值保持不变。", "外部 x 是 {n}，内部 x 加一。第二段横路结束后仍用外部值。",
				"x = {n}\ndef corrected(x):\n    x = «x + 1»\n    coder.forward(x)\ncorrected(x)\n{other}\ncoder.forward({b})\n{turn}\ncoder.forward(«x»)\n{other}\ncoder.forward({a})\n{turn}\ncorrected(x + 1)")
		10:
			for i in n:
				r.path.append_array([a+i,u,1+i,t])
			r.path.append(b+2)
			r.explain("相对坐标", "把零起始的序号变成相对于基准的横、纵坐标。", "保留函数外的 base，用两个局部变量计算这一级的长和宽。",
				"base = {a}\ndef move(i):\n    x = «base + i»\n    y = i + 1\n    coder.forward(x)\n    {other}\n    coder.forward(y)\n    {turn}\nfor index in range({n}):\n    «move(index)»\ncoder.forward({b} + 2)")
		11:
			for i in 3:
				r.path.append_array([b + i*n,t])
			r.path.append(a+2)
			r.explain("函数接力", "将返回的距离保存回变量，由下一次调用继续使用。", "函数每次返回当前距离加 {n}。外层必须接收这个返回值。",
				"def advance(size):\n    coder.forward(size)\n    {turn}\n    return «size + {n}»\nx = {b}\nfor i in range(3):\n    x = «advance(x)»\ncoder.forward({a} + 2)")
		12:
			r.path = [a,t,b,u,n+1,t,a+1,u,b+n]
			r.explain("双轴推进", "传入主路和侧路的两个长度，每次调用走完一级。", "第一个实参对应 x，第二个实参对应 y。",
				"def drive(x, y):\n    coder.forward(x)\n    {turn}\n    coder.forward(«y»)\n    {other}\ndrive({a}, {b})\ndrive(«{n} + 1», {a} + 1)\ncoder.forward({b} + {n})")
		13:
			r.path = [b,u,a,u,n+1,t,a+2,t,b+2]
			r.explain("路长与方向", "每次把距离和转向信号放进同一次函数调用。", "按顺序先走再转。第二个参数为零时{back}转，否则{side}转。",
				"def route(distance, flag):\n    coder.forward(distance)\n    if «flag == 0»:\n        {other}\n    else:\n        {turn}\nroute({b}, 0)\nroute({a}, 0)\nroute({n} + 1, «1»)\nroute({a} + 2, 1)\ncoder.forward({b} + 2)")
		14:
			r.repeat_path(n,[b+1,u])
			r.path.append_array([a+2,t,b+n])
			r.explain("轨道多边形", "将边数、每边长度作为两个参数。出轨后走另外两段。", "第一个参数放进 range，第二个参数控制前进距离。",
				"def orbit(count, length):\n    for i in range(«count»):\n        coder.forward(«length»)\n        {other}\norbit({n}, {b} + 1)\ncoder.forward({a} + 2)\n{turn}\ncoder.forward({b} + {n})")
		15:
			r.path = [a+b,t,n+b,t,a+n,u,a+b+1]
			r.explain("合并信道", "将任意两段的长度相加，函数只计算并返回结果。", "给函数传两个数。返回值也可以用在更长的表达式里。",
				"def join(x, y):\n    return «x + y»\ncoder.forward(join({a}, {b}))\n{turn}\ncoder.forward(join({n}, {b}))\n{turn}\ncoder.forward(«join({a}, {n})»)\n{other}\ncoder.forward(join({a}, {b}) + 1)")
		16:
			for i in n:
				r.path.append_array([b+i, t, n-i, u])
			r.path.append(a+2)
			r.explain("参数联动", "给函数传入起始宽度和循环次数，让两边长度一增一减。", "第 i 次的宽度为初值加 i，高度为次数减 i。",
				"def ramp(first, count):\n    for i in range(count):\n        coder.forward(«first + i»)\n        {turn}\n        coder.forward(«count - i»)\n        {other}\nramp({b}, {n})\ncoder.forward({a} + 2)")
		17:
			r.path = [a,u,n,t,b+1,t,a+1,u,n+1,t,b]
			r.explain("交错引航", "函数接收两个长度和一个方向信号，根据信号选择支路方向。", "每次先走主路，再根据 flag 左右绕行并恢复方向。",
				"def guide(x, y, flag):\n    coder.forward(x)\n    if flag == 0:\n        {other}\n        coder.forward(y)\n        {turn}\n    else:\n        {turn}\n        coder.forward(«y»)\n        {other}\nguide({a}, {n}, 0)\nguide({b} + 1, {a} + 1, «1»)\ncoder.forward({n} + 1)\n{turn}\ncoder.forward({b})")
		18:
			r.path = [a+1,t,b+2,u,n+1,t,a+b,u,2]
			r.explain("读取航线", "把一组长度和起始下标传入函数，每次读取相邻两项。", "首对从下标零开始，下一对从下标二开始。第二项下标比第一项大一。",
				"def pair(data, start):\n    coder.forward(data[start])\n    {turn}\n    coder.forward(data[«start + 1»])\n    {other}\nroute = [{a} + 1, {b} + 2, {n} + 1, {a} + {b}]\npair(route, 0)\npair(route, «2»)\ncoder.forward(2)")
		19:
			for i in n:
				r.path.append_array([a+i,t if i%2==0 else u,b+1,t if i%2==0 else u])
			r.path.append(n+2)
			r.explain("往返扫描", "定义带方向参数的换行函数，交替完成一左一右的回转。", "两次转弯之间移动 gap 格。用行号除以二的余数控制方向。",
				"def bend(gap, way):\n    for k in range(2):\n        if way == 0:\n            {turn}\n        else:\n            {other}\n        if k == 0:\n            coder.forward(«gap»)\nfor i in range({n}):\n    coder.forward({a} + i)\n    bend({b} + 1, «i % 2»)\ncoder.forward({n} + 2)")
static func _recursion(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	match 4 * r.section + r.variety:
		0:
			r.path = [a+1,u,b+1,t,n+2]
			r.explain("逐格倒数", "写一个每次走一格的递归函数，走完三段不同长度的路。", "剩余格数为零时立刻返回。否则走一格，再调用自身处理余下路程。",
				"def walk(left):\n    if «left == 0»:\n        return\n    coder.forward(1)\n    walk(«left - 1»)\nwalk({a} + 1)\n{other}\nwalk({b} + 1)\n{turn}\nwalk({n} + 2)")
		1:
			r.repeat_path(n,[a,u,b+1,t])
			r.path.append(n+b)
			r.explain("楼梯回声", "定义递归函数，每次完整爬一级楼梯后才递减剩余级数。", "一次递归包括两段移动和两次转向。完成一级后，用 k - 1 继续。",
				"def climb(k):\n    if k == 0:\n        return\n    coder.forward({a})\n    {other}\n    coder.forward({b} + 1)\n    {turn}\n    «climb(k - 1)»\nclimb({n})\ncoder.forward({n} + {b})")
		2:
			for i in range(n,0,-1):
				r.path.append_array([a+i,t])
			r.path.append_array([b+1,u,2])
			r.explain("内圈刻度", "让当前递归参数同时决定剩余段数和本段的长度。", "每段比当前参数多 {a} 格。递归层数增加时参数减一。",
				"def spiral(k):\n    if k == 0:\n        return\n    coder.forward(«{a} + k»)\n    {turn}\n    spiral(«k - 1»)\nspiral({n})\ncoder.forward({b} + 1)\n{other}\ncoder.forward(2)")
		3:
			r.path = [b+1,t,a+2,u,n+1,u,a+1,t,n+b]
			r.explain("读完磁带", "用下标递归读取每一段距离，到列表结尾停下。", "下标等于列表长度时没有下一项。转向表中的零和一代表两个方向。",
				"dist = [{b} + 1, {a} + 2, {n} + 1, {a} + 1]\nturns = [0, 1, 1, 0]\ndef read(i):\n    if «i == len(dist)»:\n        return\n    coder.forward(dist[i])\n    if turns[i] == 0:\n        {turn}\n    else:\n        {other}\n    «read(i + 1)»\nread(0)\ncoder.forward({n} + {b})")
		4:
			for i in range(1,n+1):
				r.path.append_array([b+i,t])
			r.path.append_array([a+1,t,b+n])
			r.explain("返回时出发", "先递归到最小问题，在逐层返回时由短到长行走。", "把移动写在递归调用之后。第一个实际走的长度是 {b} 加一。",
				"def grow(k):\n    if k == 0:\n        return\n    «grow(k - 1)»\n    coder.forward({b} + k)\n    {turn}\ngrow({n})\ncoder.forward({a} + 1)\n{turn}\ncoder.forward({b} + {n})")
		5:
			for i in range(n,0,-1):
				r.path.append_array([i+1,u])
			r.path.append_array([a,t])
			for i in range(1,n+1):
				r.path.append_array([i+1,t])
			r.path.append(b+2)
			r.explain("双向钟摆", "去程每段缩短一格，经过中央横梁后，回程按相反顺序增长。", "在递归调用的前后各写一段移动。最深处只需要处理中央横梁。",
				"def swing(k):\n    if k == 0:\n        coder.forward({a})\n        {turn}\n        return\n    coder.forward(k + 1)\n    {other}\n    «swing(k - 1)»\n    coder.forward(«k + 1»)\n    {turn}\nswing({n})\ncoder.forward({b} + 2)")
		6:
			var total := n * (n + 1) >> 1
			r.path = [total,t,a+1,u,total-b+4,t,b+1]
			r.explain("递归求和", "先求一到 {n} 的和作为首段长度，再沿其余刻度前进。", "sum_to(k) 等于 k 加上前 k - 1 项之和。零项之和是零。",
				"def sum_to(k):\n    if k == 0:\n        return «0»\n    return «k + sum_to(k - 1)»\ns = sum_to({n})\ncoder.forward(s)\n{turn}\ncoder.forward({a} + 1)\n{other}\ncoder.forward(s - {b} + 4)\n{turn}\ncoder.forward({b} + 1)")
		7:
			for i in n:
				r.path.append_array([b+i,u,n+1-i,t])
			r.path.append_array([a,t,1])
			r.explain("双参时钟", "每次递归让横段加一格，纵段减一格，在纵段剩一格时停止。", "横向和纵向是两个参数，递归调用时分别传入变化后的值。",
				"def tick(x, y):\n    if «y == 1»:\n        return\n    coder.forward(x)\n    {other}\n    coder.forward(y)\n    {turn}\n    tick(«x + 1», «y - 1»)\ntick({b}, {n} + 1)\ncoder.forward({a})\n{turn}\ncoder.forward(1)")
		8:
			r.auto_collect = false
			r.path = [b + 1,t,a+1,u,n+2,u,b+1,t,a+2]
			r.explain("时隙采集", "递归走完每一段直路，在所有路口收集样本。", "每走一步先检查晶体，再递归。前方无路就直接返回。",
				"def sweep():\n    if «not can_move()»:\n        return\n    coder.forward(1)\n    if on_crystal():\n        collect()\n    «sweep()»\nsweep()\n{turn}\nsweep()\n{other}\nsweep()\n{other}\nsweep()\n{turn}\ncoder.forward({a} + 2)")
		9:
			for i in n:
				r.path.append_array([a+i,t if i%2==0 else u,b+2,u if i%2==0 else t])
			r.path.append(2)
			r.explain("镜像分支", "用递归层号判断左右，每一层都要走回原朝向。", "深度从零开始，偶数层向{side}，奇数层向{back}，到第 {n} 层停止。",
				"def mirror(i):\n    if i == {n}:\n        return\n    coder.forward({a} + i)\n    if «i % 2 == 0»:\n        {turn}\n        coder.forward({b} + 2)\n        {other}\n    else:\n        {other}\n        coder.forward({b} + 2)\n        {turn}\n    «mirror(i + 1)»\nmirror(0)\ncoder.forward(2)")
		10:
			r.path = [a+1,u,b+2,t,n+2,u,n+b+1,u,a+2]
			r.explain("切分指令", "把距离列表一分为二递归处理，遇到单个元素时执行对应动作。", "左闭右开区间只有一个元素时两端相差一。先处理左半段，再处理右半段。",
				"road = [{a} + 1, {b} + 2, {n} + 2, {n} + {b} + 1]\ndef play(lo, hi):\n    if hi - lo == 1:\n        coder.forward(road[lo])\n        if lo == 1:\n            {turn}\n        else:\n            {other}\n        return\n    mid = «(lo + hi) // 2»\n    play(lo, mid)\n    «play(mid, hi)»\nplay(0, len(road))\ncoder.forward({a} + 2)")
		11:
			r.path = [b+1,t]
			for i in range(3):
				r.path.append_array([1 << i,u,a,t])
			r.path.append(n+1)
			r.explain("时间倍速", "递归计算二的幂，从零次幂走到二次幂。", "二的零次幂等于一，把更小的幂乘二就得到下一项。",
				"def power(k):\n    if k == 0:\n        return «1»\n    return «2 * power(k - 1)»\ncoder.forward({b} + 1)\n{turn}\nfor i in range(3):\n    coder.forward(power(i))\n    {other}\n    coder.forward({a})\n    {turn}\ncoder.forward({n} + 1)")
		12:
			var fib := [0,1,1,2,3,5,8,13]
			r.path = [fib[n+2],u,a,t,fib[n+3],t,b+1]
			r.explain("记忆刻度", "用列表缓存已经算出的斐波那契数，前后两段共用这张表。", "用负一表示还没算过。先读缓存，计算后先写回再返回。",
				"memo = [0, 1] + [-1] * 6\ndef fib(k):\n    if «memo[k] == -1»:\n        memo[k] = fib(k - 1) + fib(k - 2)\n    return «memo[k]»\ncoder.forward(fib({n} + 2))\n{other}\ncoder.forward({a})\n{turn}\ncoder.forward(fib({n} + 3))\n{turn}\ncoder.forward({b} + 1)")
		13:
			r.path = [n*(n+1)>>1,t,a+b,t,n*(n-1)>>1,u,a+1]
			r.explain("累加器", "把已算出的和一起传给下一层，返回时无需再次相加。", "终止时返回 total，每次把当前 k 加入 total 并递减 k。",
				"def add(k, total):\n    if k == 0:\n        return «total»\n    return add(«k - 1», «total + k»)\ncoder.forward(add({n}, 0))\n{turn}\ncoder.forward({a} + {b})\n{turn}\ncoder.forward(add({n} - 1, 0))\n{other}\ncoder.forward({a} + 1)")
		14:
			r.path = [a+b,u,n+2,u,2*a+1,t,b+1]
			r.explain("对半拆分", "先递归走一半的距离，再一次前进余下步数，减少调用深度。", "长度减半后可能丢一格。第二次必须走 length - half 格。",
				"def jump_time(length):\n    if length <= 1:\n        coder.forward(length)\n        return\n    half = «length // 2»\n    jump_time(half)\n    coder.forward(«length - half»)\njump_time({a} + {b})\n{other}\njump_time({n} + 2)\n{other}\njump_time(2 * {a} + 1)\n{turn}\njump_time({b} + 1)")
		15:
			r.path = [a+2,t,n+b,t,a+3,u,n+3]
			r.explain("批量递减", "将逐格递归改成一次移动两格，剩零或一格时直接走完。", "每次消耗两格，参数也要相应减少二。",
				"def batch(k):\n    if «k < 2»:\n        coder.forward(k)\n        return\n    coder.forward(2)\n    batch(«k - 2»)\nbatch({a} + 2)\n{turn}\nbatch({n} + {b})\n{turn}\nbatch({a} + 3)\n{other}\nbatch({n} + 3)")
		16:
			r.repeat_path(n,[a,t,b+1,u])
			r.path.append_array([b+2,u,n+1])
			r.explain("昼夜轮换", "让白昼函数调用夜晚函数，再由夜晚开始下一天。", "每天包括一横一纵。只在夜晚结束时递减天数。",
				"def day(k):\n    if k == 0:\n        return\n    coder.forward({a})\n    {turn}\n    «night(k)»\ndef night(k):\n    coder.forward({b} + 1)\n    {other}\n    day(«k - 1»)\nday({n})\ncoder.forward({b} + 2)\n{other}\ncoder.forward({n} + 1)")
		17:
			for i in range(n,0,-1):
				r.path.append_array([a+i,u if (n-i)%2==0 else t])
			r.path.append_array([b+1,t,n+1])
			r.explain("双摆传递", "两个函数交替行走，分别向{back}和向{side}转弯，每次调用都减一。", "两个入口都要检查终止条件，否则奇数次和偶数次会有不同结果。",
				"def ping(k):\n    if k == 0:\n        return\n    coder.forward({a} + k)\n    {other}\n    «pong(k - 1)»\ndef pong(k):\n    if «k == 0»:\n        return\n    coder.forward({a} + k)\n    {turn}\n    ping(k - 1)\nping({n})\ncoder.forward({b} + 1)\n{turn}\ncoder.forward({n} + 1)")
		18:
			r.path = [a+1,t,b+1,u,n+2,t,a+b+1,u,n+1]
			r.explain("奇偶接棒", "用两个函数分别处理奇数和偶数下标。每处理一项，就把下标交给另一个函数。", "从下标零调用 even。到达列表长度时终止。",
				"dist = [{a} + 1, {b} + 1, {n} + 2, {a} + {b} + 1]\ndef even(i):\n    if «i == len(dist)»:\n        return\n    coder.forward(dist[i])\n    {turn}\n    odd(i + 1)\ndef odd(i):\n    if i == len(dist):\n        return\n    coder.forward(dist[i])\n    {other}\n    «even(i + 1)»\neven(0)\ncoder.forward({n} + 1)")
		19:
			for i in n:
				r.path.append_array([a+i,t,b+1,t,a+i+1,u,1,u])
			r.path.append(a)
			r.explain("往返时隙", "分别编写去程和回程，两者交替接力。每完成一组，主路长度增加一格。", "去程检查组号，回程在调用去程时把组号加一。",
				"def out(i):\n    if i == {n}:\n        return\n    coder.forward({a} + i)\n    {turn}\n    coder.forward({b} + 1)\n    {turn}\n    «back(i)»\ndef back(i):\n    coder.forward({a} + i + 1)\n    {other}\n    coder.forward(1)\n    {other}\n    out(«i + 1»)\nout(0)\ncoder.forward({a})")
