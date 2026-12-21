extends RefCounted

const Lesson = preload("res://scripts/content/route_lesson.gd")

static func design(r: Lesson) -> void:
	match r.chapter:
		4:
			if r.section == 2:
				_cart(r)
			else:
				_nested(r)
		5: _series(r)
		7: _lists(r)

# 先分解行与列，再区分首尾列、奇偶行，最后让内层次数依赖外层序号。
static func _nested(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	var group: int = [0, 2, -1, 1][r.section]
	match 4 * group + r.variety:
		0:
			r.repeat_path(n, [a, t, b + 1, u])
			r.path.append(2)
			r.explain("分行播种", "外层控制 {n} 行，内层沿着每行逐格播种。", "内层循环每次只走一格。行间横移和最后两格都在内层之外。",
				"for row in range({n}):\n    for col in range(«{a}»):\n        coder.forward(1)\n    {turn}\n    coder.forward({b} + 1)\n    {other}\ncoder.forward(2)")
		1:
			r.repeat_path(n, [a, u, a, u, b, t, b, t])
			r.explain("两种田埂", "长、短田埂各连续走两段，重复 {n} 组。", "同一个外层循环里可以有两个并列的内层循环。",
				"for field in range({n}):\n    for i in range(2):\n        coder.forward({a})\n        {other}\n    for j in range(«2»):\n        coder.forward(«{b}»)\n        {turn}")
		2:
			r.path = [a, t]
			r.repeat_path(3, [b, u, 1, t, b, u, 1, t, 2, t])
			r.explain("折线篱笆", "围出三排篱笆，每排两小折，末尾留两格门道。", "每一排的内层做两次小折。门道之后再{side}转，开始下一排。",
				"coder.forward({a})\n{turn}\nfor row in range(3):\n    for bend in range(«2»):\n        coder.forward({b})\n        {other}\n        coder.forward(1)\n        {turn}\n    coder.forward(2)\n    «{turn}»")
		3:
			r.repeat_path(n, [a, t, b, t, a, u, b + 1, u])
			r.path.append(b + 1)
			r.explain("双向收割", "每趟扫过一对平行麦垄，回程横移多一格。", "内层第一次同向转两次，第二次向相反方向转两次。",
				"for pair in range({n}):\n    for row in range(2):\n        coder.forward({a})\n        if row == 0:\n            {turn}\n            coder.forward({b})\n            «{turn}»\n        else:\n            {other}\n            coder.forward(«{b} + 1»)\n            {other}\ncoder.forward({b} + 1)")
		4:
			r.auto_collect = false
			for i in n:
				r.path.append_array([a + 1, t, b, u])
			r.path.append(1)
			r.explain("草籽普查", "逐格检查所有行，在横移末端也要收集一次。", "on_crystal() 在有晶体时才返回真，内层每次走一格后检查。",
				"for row in range({n}):\n    for col in range({a} + 1):\n        coder.forward(1)\n        if «on_crystal()»:\n            collect()\n    {turn}\n    coder.forward({b})\n    «collect()»\n    {other}\ncoder.forward(1)")
		5:
			for i in n:
				r.path.append_array([a, t if i % 2 == 0 else u, b + 1, t if i % 2 == 0 else u])
			r.path.append(a + 2)
			r.explain("蛇行放牧", "每行走 {a} 格。轮流从两头换行，最后一行延长两格。", "双层循环的内层做两次相同的转向，只有第一次转完需要横移。",
				"for row in range({n}):\n    coder.forward({a})\n    for corner in range(2):\n        if «row % 2 == 0»:\n            {turn}\n        else:\n            {other}\n        if «corner == 0»:\n            coder.forward({b} + 1)\ncoder.forward({a} + 2)")
		6:
			for i in n:
				r.path.append_array([b, t, 1, u, 2, u, 1, t])
			r.path.append(a)
			r.explain("绕行水塘", "沿水塘的两岸各走一格，中间的桥长两格。", "同一对小弯中，第一个拐出主道，第二个回到主道。",
				"for pond in range({n}):\n    coder.forward({b})\n    for bank in range(2):\n        if bank == 0:\n            {turn}\n            coder.forward(1)\n            {other}\n            coder.forward(2)\n        else:\n            {other}\n            coder.forward(«1»)\n            «{turn}»\ncoder.forward({a})")
		7:
			for i in n:
				r.path.append_array([a, u, b, t])
			r.path.append(n + 3)
			r.explain("长短草场", "逐格巡查前 {n} 排，末排使用独立长度，不再换排。", "总排数比换排行为多一，最后一排的序号正好是 {n}。",
				"for row in range({n} + 1):\n    width = {a}\n    if row == {n}:\n        width = {n} + 3\n    for col in range(«width»):\n        coder.forward(1)\n    if «row < {n}»:\n        {other}\n        coder.forward({b})\n        {turn}")
		8:
			r.path = [a, t]
			for i in range(1,n+1):
				r.repeat_path(i, [1, u, 1, t])
				r.path.append(b)
			r.explain("斜排栽植", "第几排就走几个小台阶，排末再沿边走 {b} 格。", "外层序号从一开始，把它作为内层的次数。",
				"coder.forward({a})\n{turn}\nfor row in range(1, {n} + 1):\n    for i in range(«row»):\n        coder.forward(1)\n        {other}\n        coder.forward(1)\n        {turn}\n    coder.forward({b})")
		9:
			for i in n:
				r.repeat_path(2, [b + 2 * i, u])
			r.path.append(a + n)
			r.explain("扩建牧栏", "每两边扩大一圈，下一圈边长加二。最后一边单独走。", "外层的圈号乘二再加上 {b} 就是这一圈的边长。",
				"for ring in range({n}):\n    width = {b} + «2 * ring»\n    for edge in range(«2»):\n        coder.forward(width)\n        {other}\ncoder.forward({a} + {n})")
		10:
			for i in n:
				r.path.append_array([a + n - i, t, i + 1, u])
			r.path.append(1)
			r.explain("梯形水渠", "横向每排少走一格，纵向多走一格，最后接入一格水渠。", "在内层用 n - row 控制剩余的加长段，纵向长度从一增加。",
				"for row in range({n}):\n    coder.forward({a})\n    for more in range(«{n} - row»):\n        coder.forward(1)\n    {turn}\n    for col in range(«row + 1»):\n        coder.forward(1)\n    {other}\ncoder.forward(1)")
		11:
			for i in n:
				r.path.append_array([b + i, t, a, t, b + i + 1, u, 1, u])
			r.path.append(b + 1)
			r.explain("错位垄沟", "每趟的回程比去程远一格，下一趟的去程和本趟回程等长。", "把组号和往返序号相加，两个序号都从零开始。",
				"for pair in range({n}):\n    for leg in range(2):\n        coder.forward(«{b} + pair + leg»)\n        if leg == 0:\n            {turn}\n            coder.forward({a})\n            {turn}\n        else:\n            {other}\n            coder.forward(1)\n            {other}\ncoder.forward({b} + 1)")

static func _series(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n + 1
	var t := r.turn
	var u := r.other
	r.fields["runs"] = n
	var group: int = [0, 3, 1, 2][r.section]
	match 4 * group + r.variety:
		0:
			for i in n:
				r.path.append_array([b + 2 * i, t])
			r.path.append(a)
			r.explain("潮位刻度", "连续 {runs} 段深度刻度构成公差为二的等差数列。", "首项是 {b}。每走完一段，把当前数值增加二。",
				"depth = {b}\nfor i in range({runs}):\n    coder.forward(depth)\n    {turn}\n    depth = «depth + 2»\ncoder.forward({a})")
		1:
			for i in n:
				r.path.append_array([a + n - 1 - i, u])
			r.path.append(b)
			r.explain("退潮海螺", "从外向内游，前 {runs} 段每段比上一段短一格。", "首段长度是 {a} + {runs} - 1。可用步长为负一的 range。",
				"start = {a} + {runs} - 1\nfor length in range(start, {a} - 1, «-1»):\n    coder.forward(length)\n    {other}\ncoder.forward({b})")
		2:
			for i in n:
				r.path.append_array([1 + i, u, b, t])
			r.path.append(a + 1)
			r.explain("等距声呐", "用通项公式求各站的水平间隔，首段一格，公差一格。", "第 i 项为首项加上 i - 1 倍的公差。这里 i 从一开始。",
				"first = 1\ndiff = 1\nfor i in range(1, {runs} + 1):\n    coder.forward(«first + (i - 1) * diff»)\n    {other}\n    coder.forward({b})\n    {turn}\ncoder.forward({a} + 1)")
		3:
			for i in n:
				r.path.append_array([i + 1, t, n - i, u])
			r.path.append_array([b, u, a])
			r.explain("逆流交汇", "两股海流长度一增一减，每对的和固定为 {runs} 加一。", "知道其中一项后，用总和减去它就能求出另一项。",
				"total = {runs} + 1\nfor i in range(1, total):\n    coder.forward(i)\n    {turn}\n    coder.forward(«total - i»)\n    {other}\ncoder.forward({b})\n{other}\ncoder.forward({a})")
		4:
			r.path = [a, t]
			for width in [b, b * 2, b * 4]:
				r.path.append_array([width, u])
			r.explain("倍增海藻", "越过入口后连续三段，长度逐次翻倍。", "首项为 {b}，每步乘以公比二。",
				"coder.forward({a})\n{turn}\nwidth = {b}\nfor i in range(3):\n    coder.forward(width)\n    {other}\n    width = «width * 2»")
		5:
			r.path = [4 * b, t, 2 * b, t, b, t, a + 1]
			r.explain("减半潜航", "每次下潜的距离减半，到第三段为止，最后驶出水面。", "第一段为 {b} 的四倍，用 // 2 让结果为整数。",
				"span = {b} * 4\nfor i in range(3):\n    coder.forward(span)\n    {turn}\n    span = «span // 2»\ncoder.forward({a} + 1)")
		6:
			for width in [1, 2, 4, 8]:
				r.path.append_array([width, u, b, t])
			r.path.append(a)
			r.explain("翻倍航标", "各航标间距构成首项一、公比二的数列，驶过第四个后靠岸。", "用 while 控制最大间距为八，距离每次翻倍。",
				"gap = 1\nwhile «gap <= 8»:\n    coder.forward(gap)\n    {other}\n    coder.forward({b})\n    {turn}\n    gap = «gap * 2»\ncoder.forward({a})")
		7:
			r.path = [b, u]
			for width in [1, 3, 9]:
				r.repeat_path(2, [width, t])
			r.path.append(a + 1)
			r.explain("三倍旋涡", "每两条边长相同，下一对边放大到原来的三倍。", "公比三的更新写在内层循环结束后。",
				"coder.forward({b})\n{other}\nsize = 1\nfor layer in range(3):\n    for edge in range(2):\n        coder.forward(size)\n        {turn}\n    size = «size * 3»\ncoder.forward({a} + 1)")
		8:
			for i in range(1,n+1):
				r.path.append_array([i * (i + 1) >> 1, t])
			r.path.append_array([a, u, b])
			r.explain("贝壳三角", "累加一、二、三……用每次得到的和决定边长。", "先把新的一行加入 total，再按 total 前进。",
				"total = 0\nfor row in range(1, {runs} + 1):\n    total = «total + row»\n    coder.forward(total)\n    {turn}\ncoder.forward({a})\n{other}\ncoder.forward({b})")
		9:
			for i in 3:
				r.path.append_array([b + i, u, 1 << i, t])
			r.path.append(a + 2)
			r.explain("珊瑚分枝", "横枝长度按等差递增，纵枝长度按等比递增。", "横枝首项为 {b}、公差一，纵枝首项一、公比二。",
				"x = {b}\ny = 1\nfor i in range(3):\n    coder.forward(x)\n    {other}\n    coder.forward(y)\n    {turn}\n    x = «x + 1»\n    y = «y * 2»\ncoder.forward({a} + 2)")
		10:
			for i in n:
				r.path.append_array([1 + 2 * i, u])
			r.path.append_array([a, t, b + 1])
			r.explain("奇数浮标", "从一开始只取正奇数，依次测量 {runs} 段。", "相邻两个正奇数相差二，结束值不会被 range 包含。",
				"for odd in range(1, «2 * {runs}», 2):\n    coder.forward(odd)\n    {other}\ncoder.forward({a})\n{turn}\ncoder.forward({b} + 1)")
		11:
			var x := 1
			var y := b
			for i in n:
				r.path.append_array([x, t])
				var z := x + y
				x = y
				y = z
			r.path.append_array([a + 1, t, 2])
			r.explain("潮汐接力", "首两项为一和 {b}，后面每一项等于前两项之和。", "先用临时变量保留和，再将第二项移到第一项的位置。",
				"x = 1\ny = {b}\nfor i in range({runs}):\n    coder.forward(x)\n    {turn}\n    z = «x + y»\n    x = y\n    y = «z»\ncoder.forward({a} + 1)\n{turn}\ncoder.forward(2)")


		12:
			r.path = [b,u]
			for i in range(1,n+1):
				r.path.append_array([2*i,t])
			r.path.append(a+1)
			r.explain("隔项读数", "离港后只访问偶数号航标，连续测量 {runs} 段。", "首项为二，公差也为二。用步长二直接列出所有读数。",
				"coder.forward({b})\n{other}\nfor gap in range(«2», 2 * {runs} + 1, «2»):\n    coder.forward(gap)\n    {turn}\ncoder.forward({a} + 1)")
		13:
			r.path = [n*(n+1)>>1,t,a+1,u,b+n,t,b+1]
			r.explain("航程求和", "第一段长度等于一到 {runs} 的整数之和。用首末项求和公式计算。", "首项加末项，乘项数再整除二。先乘再除，避免损失半格。",
				"count = {runs}\ntotal = «(1 + count) * count // 2»\ncoder.forward(total)\n{turn}\ncoder.forward({a} + 1)\n{other}\ncoder.forward({b} + count)\n{turn}\ncoder.forward({b} + 1)")
		14:
			for i in n:
				r.path.append_array([a + 2*i,u])
			r.path.append_array([b+1,t,n+1])
			r.fields["last"] = a + 2*(n-1)
			r.explain("回推首项", "等差数列共 {runs} 项，末项为 {last}，公差为二。倒推首项后依次航行。", "从第一项到最后一项总共增加了 {runs} 减一次公差。",
				"last = {last}\ncount = {runs}\nfirst = «last - (count - 1) * 2»\nfor i in range(count):\n    coder.forward(first + i * 2)\n    {other}\ncoder.forward({b} + 1)\n{turn}\ncoder.forward(count + 1)")
		15:
			for i in range(4):
				r.path.append_array([a + i*b, t])
			r.path.append_array([n,u,b+1])
			r.fields["last"] = a + 3*b
			r.explain("航标间隔", "首项为 {a}，末项为 {last}，四段长度构成等差数列。先求公差。", "四项之间有三个间隔，公差等于末项减首项再整除三。",
				"first = {a}\nlast = {last}\ndiff = «(last - first) // 3»\nfor i in range(4):\n    coder.forward(first + i * diff)\n    {turn}\ncoder.forward({runs})\n{other}\ncoder.forward(diff + 1)")

static func _lists(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	match 4 * r.section + r.variety:
		0:
			r.path = [a, u, b, t, n + a, t, b]
			r.explain("三段导线", "读出导线清单中的三种长度，最后再次用到第二种。", "列表下标从零开始，第二项下标是一。",
				"wire = [{a}, {b}, {n} + {a}]\ncoder.forward(wire[0])\n{other}\ncoder.forward(wire[«1»])\n{turn}\ncoder.forward(wire[«2»])\n{turn}\ncoder.forward(wire[1])")
		1:
			r.path = [b + 1, t, a, t, n, u, b + 1]
			r.explain("补齐配件", "将缺失的第三条线路补到列表末尾，再按顺序读取。", "append 把新元素放到最末尾。补完后共有三项。",
				"line = [{b} + 1, {a}]\nline.append(«{n}»)\ncoder.forward(line[0])\n{turn}\ncoder.forward(line[1])\n{turn}\ncoder.forward(line[«2»])\n{other}\ncoder.forward(line[0])")
		2:
			r.path = [a + 1, u, b + n, t, a + 1, u, n]
			r.explain("改接电缆", "第三段复制第一段，第二段接长 {n} 格。", "先在原有下标上重新赋值，之后每次读取就会得到新长度。",
				"w = [{a} + 1, {b}, 0]\nw[2] = «w[0]»\nw[1] = «w[1] + {n}»\ncoder.forward(w[0])\n{other}\ncoder.forward(w[1])\n{turn}\ncoder.forward(w[2])\n{other}\ncoder.forward({n})")
		3:
			r.path = [b, t, a + 2, u, n, t, 3]
			r.explain("储能仓位", "按清单的逆序接通三段，最后用仓位数量决定距离。", "最后一个下标是 len(list) - 1。长度和最后下标相差一。",
				"slots = [{n}, {a} + 2, {b}]\nlast = «len(slots) - 1»\ncoder.forward(slots[last])\n{turn}\ncoder.forward(slots[«last - 1»])\n{other}\ncoder.forward(slots[0])\n{turn}\ncoder.forward(len(slots))")
		4:
			for distance in [a, b + 1, n, a - 1]:
				r.path.append_array([distance, t, 1, u])
			r.path.append(b)
			r.explain("巡检清单", "依次取出清单里的四个长度，各站之间相隔一格。", "for 每次把一个元素赋给 size，可直接作为前进距离。",
				"lengths = [{a}, {b} + 1, {n}, {a} - 1]\nfor size in «lengths»:\n    coder.forward(«size»)\n    {turn}\n    coder.forward(1)\n    {other}\ncoder.forward({b})")
		5:
			for i in 4:
				r.path.append_array([[b + 2, a, n + 2, a + b][i], u if i % 2 == 0 else t])
			r.path.append(n)
			if r.number == 20:
				r.explain("错位连线", "按下标遍历五段路。前四段结束时交替{back}转和{side}转，走完最后一段就停。",
					"下标从 0 开始。奇数下标走完后{side}转，偶数下标走完后只在还有下一段时{back}转。",
					"lengths = [{b} + 2, {a}, {n} + 2, {a} + {b}, {n}]\nfor i in range(«len(lengths)»):\n    coder.forward(«lengths[i]»)\n    if i % 2 == 1:\n        {turn}\n    elif i < len(lengths) - 1:\n        {other}")
				return
			r.explain("错位连线", "从第零项开始读取，偶数下标和奇数下标走不同方向。", "range(len(lengths)) 遍历的是下标，用方括号取对应数值。",
				"lengths = [{b} + 2, {a}, {n} + 2, {a} + {b}]\nfor i in range(«len(lengths)»):\n    coder.forward(«lengths[i]»)\n    if i % 2 == 0:\n        {other}\n    else:\n        {turn}\ncoder.forward({n})")
		6:
			for distance in [a + 2, b + 1, n, b + n + 1]:
				r.path.append_array([distance, t])
			r.path.append(a)
			r.explain("逆向检修", "从最晚安装的线圈查起，按相反次序读取距离。", "从最后一个下标一直减到零，range 的终值取负一。",
				"coil = [{b} + {n} + 1, {n}, {b} + 1, {a} + 2]\nfor i in range(«len(coil) - 1», -1, «-1»):\n    coder.forward(coil[i])\n    {turn}\ncoder.forward({a})")
		7:
			r.path = [a, t, b, t, n, u, a + b, t, n + b]
			r.explain("带符号路标", "正数表示向前，负一左转，负二右转。解释整张指令表。", "只把正数交给 forward，另外两个值各对应一个方向。",
				"route = [{a}, %d, {b}, %d, {n}, %d, {a} + {b}, %d, {n} + {b}]\nfor op in route:\n    if «op > 0»:\n        coder.forward(op)\n    elif «op == -1»:\n        coder.left()\n    else:\n        coder.right()" % ([-1,-1,-2,-1] if t == "L" else [-2,-2,-1,-2]))
		8:
			r.path = [a, t, n + 1, u, b, t, a + 1, u, n + 2, t, b, u]
			r.explain("成对调度", "每对数据依次给出主路和支路距离，转回后取下一对。", "下标每次加二。相邻的两个长度分别用 i 和 i + 1 读取。",
				"data = [{a}, {n} + 1, {b}, {a} + 1, {n} + 2, {b}]\nfor i in range(0, len(data), «2»):\n    coder.forward(data[i])\n    {turn}\n    coder.forward(data[«i + 1»])\n    {other}")
		9:
			r.path = [b, u, a, u, n + 1, u, a + 1, u, b + 1, u]
			r.explain("后进先出", "从栈顶取出最后压入的通道长度，直至栈空。", "pop() 取出并移除末尾元素。栈长为零时结束。",
				"stack = [{b} + 1, {a} + 1, {n} + 1, {a}, {b}]\nwhile «len(stack) > 0»:\n    size = «stack.pop()»\n    coder.forward(size)\n    {other}")
		10:
			r.path = [a + 1, t, b, u, n, u, a, t, b + n]
			r.explain("并行记录", "使用两张表，一张给出距离，另一张记录每段之后的转向。", "同一个下标在两张表中对应同一个路口。零和一表示相反方向。",
				"dist = [{a} + 1, {b}, {n}, {a}]\nswitch = [0, 1, 1, 0]\nfor i in range(len(dist)):\n    coder.forward(«dist[i]»)\n    if «switch[i] == 0»:\n        {turn}\n    else:\n        {other}\ncoder.forward({b} + {n})")
		11:
			for pair in [[a,b+1], [n,b], [a+1,n]]:
				r.path.append_array([pair[0], u, pair[1], t])
			r.path.append(2)
			r.explain("二维布线", "每条记录含两个方向的长度，先取记录再取其中的值。", "遍历外层列表时得到的 pair 本身也是列表。",
				"grid = [[{a}, {b} + 1], [{n}, {b}], [{a} + 1, {n}]]\nfor pair in grid:\n    coder.forward(«pair[0]»)\n    {other}\n    coder.forward(«pair[1]»)\n    {turn}\ncoder.forward(2)")
		12:
			for i in n + 1:
				r.path.append_array([b + 2 * i, t])
			r.path.append_array([a, u, n])
			r.explain("电流递增", "保存首个电流值，后一个值总比前一个大二。先递推，再巡线。", "取上一个元素，加二后追加到列表末端。",
				"current = [{b}]\nfor i in range({n}):\n    current.append(«current[i] + 2»)\nfor size in current:\n    coder.forward(size)\n    {turn}\ncoder.forward({a})\n{other}\ncoder.forward({n})")
		13:
			var values := [1, b]
			for i in range(2,n + 2):
				values.append(values[i - 2] + values[i - 1])
			for width in values:
				r.path.append_array([width, u])
			r.path.append(a + 1)
			r.explain("储量推算", "第零、第一天储量已知，此后每天储量为前两天之和。", "从下标二开始递推，需要读取 i - 1 和 i - 2。",
				"stock = [1, {b}]\nfor i in range(2, {n} + 2):\n    stock.append(«stock[i-1] + stock[i-2]»)\nfor amount in stock:\n    coder.forward(amount)\n    {other}\ncoder.forward({a} + 1)")
		14:
			var total := 0
			for width in [b, n, 1, a]:
				total += width
				r.path.append_array([total, t])
			r.path.append_array([n + 1, u, 2])
			r.explain("累计供电", "每站读数等于上站读数加上本站新增电量。", "令初始累计值为零。加上新电量，先保存再移动。",
				"delta = [{b}, {n}, 1, {a}]\nprefix = [0]\nfor i in range(len(delta)):\n    prefix.append(«prefix[i] + delta[i]»)\n    coder.forward(«prefix[i+1]»)\n    {turn}\ncoder.forward({n} + 1)\n{other}\ncoder.forward(2)")
		15:
			var voltage := a
			for i in n + 1:
				r.path.append_array([voltage, u, 2, t])
				voltage = (voltage + b) % 5 + 1
			r.path.append(n + 1)
			r.explain("周期电压", "上次电压加 {b} 后取除以五的余数，再加一作为新的步长。", "每次只保留最新的值。括号保证先加后取余。",
				"voltage = {a}\nfor day in range({n} + 1):\n    coder.forward(voltage)\n    {other}\n    coder.forward(2)\n    {turn}\n    voltage = «(voltage + {b}) % 5 + 1»\ncoder.forward({n} + 1)")
		16:
			var best := 0
			for size in [b,a,n,a+1,n+b]:
				best = maxi(size,best)
				r.path.append_array([best,t])
			r.path.append_array([a+2,u,b+2])
			r.explain("峰值追踪", "本段长度取目前所有读数的最大值，逐项更新纪录。", "如果读数比 best 大才替换它。每次都按当前的纪录移动。",
				"energy = [{b}, {a}, {n}, {a} + 1, {n} + {b}]\nbest = 0\nfor value in energy:\n    if «value > best»:\n        best = «value»\n    coder.forward(best)\n    {turn}\ncoder.forward({a} + 2)\n{other}\ncoder.forward({b} + 2)")
		17:
			var prev := b
			var now := a
			for i in n:
				r.path.append_array([now,u,2,t])
				var next := (prev+now)%6 + 1
				prev = now
				now = next
			r.path.append(n+b)
			r.explain("滚动存储", "每次用相邻两项算出下一项，只保留最近两项。", "两数之和除以六取余再加一。先保存新值，再依次替换旧值。",
				"prev = {b}\nnow = {a}\nfor i in range({n}):\n    coder.forward(now)\n    {other}\n    coder.forward(2)\n    {turn}\n    future = «(prev + now) % 6 + 1»\n    prev = «now»\n    now = future\ncoder.forward({n} + {b})")
		18:
			var data := [b,a,1,n,b+1]
			var best := [0,b]
			for i in range(1,data.size()):
				best.append(mini(best[i],best[i-1]) + data[i])
			for i in range(1,best.size()):
				r.path.append_array([best[i],u])
			r.path.append(n+2)
			r.explain("低耗中继", "每站可以接入上站或上上站。从两条路线中取较低能耗，加上本站费用。", "比较 best[i] 和 best[i-1]，把更小的值加上 fee[i] 后记录。",
				"fee = [{b}, {a}, 1, {n}, {b} + 1]\nbest = [0, fee[0]]\nfor i in range(1, len(fee)):\n    cost = best[i]\n    if «best[i-1] < cost»:\n        cost = best[i-1]\n    best.append(«cost + fee[i]»)\nfor j in range(1, len(best)):\n    coder.forward(best[j])\n    {other}\ncoder.forward({n} + 2)")
		19:
			var heights := [a,b+1,n+1,b,a+2,n+2]
			var run := 1
			for i in range(1,heights.size()):
				run = run + 1 if heights[i] > heights[i-1] else 1
				r.path.append_array([run,t,b+1,u])
			r.path.append(a+1)
			r.explain("连续升温", "若当前温度高于前一次，连续升温天数加一，否则重新记为一天。", "先比较相邻元素，再按更新后的连续天数前进。",
				"temp = [{a}, {b} + 1, {n} + 1, {b}, {a} + 2, {n} + 2]\nrun = 1\nfor i in range(1, len(temp)):\n    if «temp[i] > temp[i-1]»:\n        run = «run + 1»\n    else:\n        run = 1\n    coder.forward(run)\n    {turn}\n    coder.forward({b} + 1)\n    {other}\ncoder.forward({a} + 1)")

# 板车在起点正前方。驾驶命令与步行命令分开，停稳下车后步行抵达出口。
static func _cart(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := "V" + r.turn
	var u := "V" + r.other
	r.fields["steer"] = "vehicle_right()" if t == "VR" else "vehicle_left()"
	r.fields["return_turn"] = "vehicle_left()" if t == "VR" else "vehicle_right()"
	var ops := ["B"]
	match r.variety:
		0:
			ops.append({"count": n, "ops": ["VF:%d" % a, "C", t, {"count": b, "ops":["VF:1"]}, "C", u]})
			ops.append_array(["U", "F:2"])
			r.explain("满载牧草", "登上板车，驾驶 {n} 个台阶，下车后步行两格。", "board() 登车，车辆横移时在内层逐格驾驶。下车用 disembark()。",
				"board()\nfor row in range({n}):\n    vehicle_forward({a})\n    {steer}\n    for col in range(«{b}»):\n        vehicle_forward(1)\n    «{return_turn}»\ndisembark()\ncoder.forward(2)")
		1:
			for i in n:
				ops.append({"count":2,"ops":["VF:%d" % (b+2*i),"C",u]})
			ops.append_array(["U","F:%d" % a])
			r.explain("螺旋运粮", "板车每走两条等长的边，下一对边长增加二。下车步行 {a} 格。", "外层更新长度，内层沿同一方向转两次弯。操纵板车要用 vehicle 指令。",
				"board()\nfor layer in range({n}):\n    for edge in range(«2»):\n        vehicle_forward(«{b} + 2 * layer»)\n        {return_turn}\ndisembark()\ncoder.forward({a})")
		2:
			ops.append({"count": n, "ops":[{"count": a, "ops":["VF:1"]},"C",u,"VF:%d" % b,"C",u,"VF:%d" % a,"C",t,"VF:2","C",t]})
			ops.append_array(["U","F:%d" % (b+1)])
			r.explain("田间运输", "每趟载货逐格行车，空车回程一口气驶完。", "装载时用内层循环，每次驾驶一格。两次同向转弯后能沿平行车道返回。",
				"board()\nfor row in range({n}):\n    for col in range(«{a}»):\n        vehicle_forward(1)\n    {return_turn}\n    vehicle_forward({b})\n    {return_turn}\n    vehicle_forward(«{a}»)\n    {steer}\n    vehicle_forward(2)\n    {steer}\ndisembark()\ncoder.forward({b} + 1)")
		3:
			for i in range(1,n+1):
				ops.append_array([{"count":i,"ops":["VF:1"]},"C",t,"VF:%d" % b,"C",u])
			ops.append_array(["U","F:%d" % (a+1)])
			r.explain("巡回补给", "板车第几轮就向前逐格行驶几次，每次都在路口横移 {b} 格。", "外层从一数到 {n}，内层次数取外层序号。",
				"board()\nfor row in range(1, {n} + 1):\n    for col in range(«row»):\n        vehicle_forward(1)\n    {steer}\n    vehicle_forward({b})\n    «{return_turn}»\ndisembark()\ncoder.forward({a} + 1)")
	r.vehicle_ops = ops
