extends RefCounted

const Lesson = preload("res://scripts/content/route_lesson.gd")

static func design(r: Lesson) -> void:
	match r.chapter:
		2: _variables(r)
		3: _branch(r)

static func _variables(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n
	var t := r.turn
	var u := r.other
	if r.number == 22:
		# 三段巡查复用同一距离。过桥时更新变量，再恢复去程的读数。
		r.path = [a, t, b, t, a + 1]
		r.explain("潮尺校准", "沿 U 形水渠带回两枚样本。用同一个步长变量记录去程、横渡和回程，回程比去程多一格。",
			"先保存去程长度，横渡时把步长改为 {b}，返程时用保存的长度加一。注意每次移动前 step 的值。",
			"step = «{a}»\nsaved = step\ncoder.forward(step)\n{turn}\nstep = «{b}»\ncoder.forward(step)\n{turn}\nstep = «saved + 1»\ncoder.forward(step)")
		return
	match r.section:
		0:
			match r.variety:
				0:
					r.path = [a, t, b, u, a]
					r.explain("双岸测距", "两岸的步数相同，试着复用一个变量。", "先数起点到第一枚晶体的格数，以后用 bank 取回这个值。",
						"bank = «{a}»\ncoder.forward(bank)\n{turn}\ncoder.forward({b})\n{other}\ncoder.forward(«bank»)")
				1:
					r.path = [a, t, b, t, a + 1]
					r.explain("回程加一", "测量 U 形通道。回程比去程多走一格。", "跨过 {b} 格连接道，第二次仍向{side}转。最后将去程长度加一。",
						"out = {a}\ncoder.forward(out)\n{turn}\ncoder.forward(«{b}»)\n{turn}\ncoder.forward(«out + 1»)")
				2:
					r.path = [b, t, a, u, a + b]
					r.explain("合流点", "最后一段等于前两段长度之和。", "用两个变量记住两段路，再把它们相加。",
						"x = {b}\ny = «{a}»\ncoder.forward(x)\n{turn}\ncoder.forward(y)\n{other}\ncoder.forward(«x + y»)")
				3:
					r.path = [b, u, a + 2, t, b + 2, u, a]
					r.explain("标尺换位", "让 x 和 y 分别记录横向和纵向的基础长度。", "中间两段都延伸两格，最后一段恢复原长度。",
						"x = «{b}»\ny = {a}\ncoder.forward(x)\n{other}\ncoder.forward(y + 2)\n{turn}\ncoder.forward(«x + 2»)\n{other}\ncoder.forward(y)")
		1:
			match r.variety:
				0:
					for i in n:
						r.path.append_array([a + i, t, b, u])
					r.explain("抽芽", "一共 {n} 级，新长出的枝条每级多一格。", "每走过一级就把 length 增加一，侧边始终走 {b} 格。",
						"length = {a}\nfor i in range(«{n}»):\n    coder.forward(length)\n    {turn}\n    coder.forward({b})\n    {other}\n    length = «length + 1»")
				1:
					r.path = [a, t]
					for i in n:
						r.path.append_array([b + n - i, u])
					r.explain("收紧绳圈", "走到第一枚晶体后{side}转。绳圈的每条边缩短一格。", "第一条内边为 {b} 加 {n}，每次{back}转后更新边长。",
						"edge = {b} + {n}\ncoder.forward({a})\n{turn}\nfor i in range({n}):\n    coder.forward(edge)\n    {other}\n    edge = «edge - 1»")
				2:
					for i in n:
						r.path.append_array([i + 1, u, a, t])
					r.path.append(b)
					r.explain("逐级攀升", "让第一、第二级分别走一格和两格，依此类推。", "range({n}) 的首个序号是零，横移步数要比序号大一。",
						"for i in range({n}):\n    coder.forward(«i + 1»)\n    {other}\n    coder.forward({a})\n    {turn}\ncoder.forward(«{b}»)")
				3:
					r.repeat_path(n, [b, t, 1, u])
					r.path.append(a)
					r.explain("逆向计数", "用剩余次数控制 {n} 组落差一格的阶梯。", "while 每次结束前都要让剩余次数减少，走完台阶还要前进 {a} 格。",
						"left_steps = {n}\nwhile «left_steps > 0»:\n    coder.forward({b})\n    {turn}\n    coder.forward(1)\n    {other}\n    left_steps = «left_steps - 1»\ncoder.forward({a})")
		2:
			match r.variety:
				0:
					r.path = [a, t, a + b, t, b, u, a]
					r.explain("两次借用", "用两个变量重建长边和短边，最后一段与首段等长。", "记住第一段，第二段多走 {b} 格。第三段是两者的差。",
						"short = {a}\nlong = «short + {b}»\ncoder.forward(short)\n{turn}\ncoder.forward(long)\n{turn}\ncoder.forward(«long - short»)\n{other}\ncoder.forward(short)")
				1:
					r.repeat_path(n, [a, u, b, t])
					r.path.append(b * n)
					r.explain("雨量记录", "累计每级的侧移距离，让最后一段等于累计值。", "在循环外把 total 设为零，循环内每次加 {b}。",
						"total = 0\nfor i in range({n}):\n    coder.forward({a})\n    {other}\n    coder.forward({b})\n    {turn}\n    total = «total + {b}»\ncoder.forward(«total»)")
				2:
					r.path = [a + b, t, b, t, a, u, b + n, u, a + b]
					r.explain("连通湿地", "按长、短、差的顺序走入湿地，越过较宽的浅滩再返回。", "两段外岸同长。第二次跨越要比第一次多走 {n} 格。",
						"bank = {a} + {b}\ngap = {b}\ncoder.forward(bank)\n{turn}\ncoder.forward(gap)\n{turn}\ncoder.forward(«bank - gap»)\n{other}\ncoder.forward(«gap + {n}»)\n{other}\ncoder.forward(bank)")
				3:
					for i in n:
						r.path.append_array([a + i, t, b + n - i, u])
					r.explain("一长一短", "每一级横段加一格、纵段减一格。", "用两个变量记录同时变化的长度。初始纵段比 {b} 多 {n}。",
						"x = {a}\ny = {b} + {n}\nfor i in range({n}):\n    coder.forward(x)\n    {turn}\n    coder.forward(y)\n    {other}\n    x = «x + 1»\n    y = «y - 1»")
		3:
			match r.variety:
				0:
					r.path = [a, t, b, u, b, t, a, t, b + 1]
					r.explain("交换刻度", "使第二组的两段长度与第一组顺序相反。", "用临时变量保存第一个数，避免赋新值时把旧值冲掉。",
						"x = {a}\ny = {b}\ncoder.forward(x)\n{turn}\ncoder.forward(y)\n{other}\nsaved = «x»\nx = y\ny = «saved»\ncoder.forward(x)\n{turn}\ncoder.forward(y)\n{turn}\ncoder.forward(x + 1)")
				1:
					r.path = [a, u, b, t, 2 * a + 1, t, a + b]
					r.fields["length"] = 2 * a + 1
					r.explain("奇数分段", "原木长 {length} 格，第一段只能取其中的整半。", "整除用 //。两倍半长还要补上一格才能还原原长。",
						"log = {length}\nhalf = «log // 2»\ncoder.forward(half)\n{other}\ncoder.forward({b})\n{turn}\ncoder.forward(«log»)\n{turn}\ncoder.forward(half + {b})")
				2:
					r.path = [a, t, b, u, n + 1, u, b + 1]
					r.fields["amount"] = a * 5 + b
					r.explain("分装种子", "把 {amount} 颗种子按每包五颗分装，包数和余数是前两段路长。", "用 // 得到整包数，用 % 得到余下的数量。",
						"seeds = {amount}\nfull = «seeds // 5»\nextra = «seeds % 5»\ncoder.forward(full)\n{turn}\ncoder.forward(extra)\n{other}\ncoder.forward({n} + 1)\n{other}\ncoder.forward(extra + 1)")
				3:
					for i in n:
						r.path.append_array([a, t, b + i, t, a, u, 1, u])
					r.path.append(n)
					r.explain("宽度校准", "在 {n} 组平行带中校准逐渐加宽的出口。", "去程和回程都走 {a} 格，每组第一次横移距离比上组多一格。",
						"gap = {b}\nfor i in range({n}):\n    coder.forward({a})\n    {turn}\n    coder.forward(«gap + i»)\n    {turn}\n    coder.forward({a})\n    {other}\n    coder.forward(1)\n    {other}\ncoder.forward({n})")

static func _branch(r: Lesson) -> void:
	var a := r.a
	var b := r.b
	var n := r.n + 2
	var t := r.turn
	var u := r.other
	r.fields["runs"] = n
	match r.section:
		0:
			match r.variety:
				0:
					r.path = [a, t, a + b, t, b + 1]
					r.explain("崖前减速", "直道尽头才{side}转，全程用两次边缘侦测。", "not can_move() 在正前方没有路时成立。",
						"coder.forward({a})\nif «not can_move()»:\n    {turn}\ncoder.forward({a} + {b})\nif not can_move():\n    {turn}\ncoder.forward({b} + 1)")
				1:
					r.path = [a, u, b, t, n]
					r.auto_collect = false
					r.explain("熔岩样本", "拐角处有样本，检查脚下再收集。", "on_crystal() 表示当前格有晶体，每次成功收集会清空该格。",
						"coder.forward({a})\nif «on_crystal()»:\n    collect()\n{other}\ncoder.forward({b})\nif on_crystal():\n    «collect()»\n{turn}\ncoder.forward({runs})")
				2:
					r.path = [b + 1, t, a, t, b + 2, u, 2]
					r.explain("勘探开关", "信号为 1 时进入山坳。检查信号，沿内侧折返。", "用 == 比较信号值，不能把判断写成赋值。",
						"signal = 1\ncoder.forward({b} + 1)\nif «signal == 1»:\n    {turn}\n    coder.forward({a})\n    {turn}\ncoder.forward({b} + 2)\n{other}\ncoder.forward(2)")
				3:
					for i in 3:
						r.path.append_array([a + n - i, u])
					r.path.append(a)
					r.explain("回音峡口", "每段尽头判断能否继续，遇到断路就{back}转。", "三段依次缩短。用 if 让转向只发生在前方无路时。",
						"for i in range(3):\n    coder.forward({a} + {runs} - i)\n    if «not can_move()»:\n        {other}\ncoder.forward({a})")
		1:
			match r.variety:
				0:
					for i in n:
						r.path.append_array([a if i < 2 else b + 1, t, 1, u])
					r.explain("风速阈值", "前两级按低速步长，后面的台阶换用高速步长。", "序号从零开始。用小于号找出前两个序号。",
						"for i in range({runs}):\n    if «i < 2»:\n        coder.forward({a})\n    else:\n        coder.forward({b} + 1)\n    {turn}\n    coder.forward(1)\n    {other}")
				1:
					for i in n:
						r.path.append_array([b, u, a if i == n - 1 else 1, t])
					r.explain("尾段变道", "最后一个路口深入支道，其余路口只走一格。", "最后一个序号是总次数减一，判断相等用 ==。",
						"total = {runs}\nfor i in range(total):\n    coder.forward({b})\n    {other}\n    if «i == total - 1»:\n        coder.forward({a})\n    else:\n        coder.forward(1)\n    {turn}")
				2:
					for i in n:
						r.path.append_array([i + 1, t if i >= 2 else u, b, u if i >= 2 else t])
					r.explain("逆风偏航", "前两次向{back}侧避风，从第三次开始改向{side}侧。", "一级走完时恢复原朝向，两处分支的方向要相反。",
						"for i in range({runs}):\n    coder.forward(i + 1)\n    if «i >= 2»:\n        {turn}\n        coder.forward({b})\n        {other}\n    else:\n        {other}\n        coder.forward({b})\n        {turn}")
				3:
					for i in n:
						r.path.append_array([b + 1, u, 1 if i != 1 else a, t])
					r.path.append(a)
					r.explain("唯一长桥", "除第二座桥外，其余桥都只跨一格。", "第二次循环时 i 为 1，用 != 选出其余轮次。",
						"for i in range({runs}):\n    coder.forward({b} + 1)\n    {other}\n    if «i != 1»:\n        coder.forward(1)\n    else:\n        coder.forward({a})\n    {turn}\ncoder.forward({a})")
		2:
			match r.variety:
				0:
					for i in n:
						r.path.append_array([a if i == 0 else (b if i == n - 1 else 2), t, 1, u])
					r.explain("三色路牌", "依次识别入口、普通路段、出口三类长度。", "入口是序号零，出口是最后一个序号，其他都只走两格。",
						"for i in range({runs}):\n    if i == 0:\n        coder.forward({a})\n    elif «i == {runs} - 1»:\n        coder.forward({b})\n    else:\n        coder.forward(2)\n    {turn}\n    coder.forward(1)\n    {other}")
				1:
					for i in n:
						r.path.append_array([b, t, 1 + mini(i, 2), u])
					r.path.append(a)
					r.explain("分级排水", "排水沟逐级加深，从第三段起固定三格。", "用 if、elif、else 依次分出第一段、第二段和后续段。",
						"for i in range({runs}):\n    coder.forward({b})\n    {turn}\n    if i == 0:\n        coder.forward(1)\n    elif «i == 1»:\n        coder.forward(2)\n    else:\n        coder.forward(3)\n    {other}\ncoder.forward({a})")
				2:
					for i in n:
						r.path.append_array([b + i, u if i < 2 else t, a if i == 2 else 1, t if i < 2 else u])
					r.explain("峡谷岔口", "循序选择近岸、转折点和远岸三条支路。", "序号小于 2 时向{back}绕，等于 2 时向{side}深入 {a} 格。",
						"for i in range({runs}):\n    coder.forward({b} + i)\n    if i < 2:\n        {other}\n        coder.forward(1)\n        {turn}\n    elif «i == 2»:\n        {turn}\n        coder.forward({a})\n        {other}\n    else:\n        {turn}\n        coder.forward(1)\n        {other}")
				3:
					for i in n:
						r.path.append_array([2 if i < 2 else (a if i == 2 else b), u, 1 + i, t])
					r.explain("测温档位", "用三档距离通过逐渐变宽的测温区。", "前两段取两格，第三段取 {a} 格，其余取 {b} 格，分支中给同一变量赋值。",
						"for i in range({runs}):\n    if i < 2:\n        length = 2\n    elif i == 2:\n        length = «{a}»\n    else:\n        length = {b}\n    coder.forward(«length»)\n    {other}\n    coder.forward(i + 1)\n    {turn}")
		3:
			match r.variety:
				0:
					for i in n:
						r.path.append_array([a, t if i % 2 == 0 else u, 2, u if i % 2 == 0 else t])
					r.explain("交替采样", "侧道左右交替，每次深入两格。", "i % 2 等于零时向{side}移动，其余轮次反向移动。",
						"for i in range({runs}):\n    coder.forward({a})\n    if «i % 2 == 0»:\n        {turn}\n        coder.forward(2)\n        {other}\n    else:\n        {other}\n        coder.forward(2)\n        {turn}")
				1:
					for i in n:
						r.path.append_array([1 + i % 3, t, b, u])
					r.path.append(a)
					r.explain("三拍信号", "横向长度按一、二、三格循环，最后再走 {a} 格。", "除以三的余数是 0、1、2，各加一得到三种长度。",
						"for i in range({runs}):\n    coder.forward(«1 + i % 3»)\n    {turn}\n    coder.forward({b})\n    {other}\ncoder.forward({a})")
				2:
					for i in n:
						r.path.append_array([a if (i + 1) % 3 == 0 else b, u, 2, t])
					r.explain("第三道闸", "每逢第三道闸走长路，其余走常规路段。", "让序号从一开始，整除三时余数为零。",
						"for i in range(1, {runs} + 1):\n    if «i % 3 == 0»:\n        coder.forward({a})\n    else:\n        coder.forward({b})\n    {other}\n    coder.forward(2)\n    {turn}")
				3:
					for i in n:
						r.path.append_array([b + 1, t, 1 + (i + a) % 4, u])
					r.explain("轮值火炬", "四个火炬依次轮值，依据初始偏移计算每段横移。", "先加上偏移 {a}，再对四取余，最后加一。",
						"offset = {a}\nfor i in range({runs}):\n    coder.forward({b} + 1)\n    {turn}\n    coder.forward(«(i + offset) % 4 + 1»)\n    {other}")
		4:
			match r.variety:
				0:
					r.path = [a+1,t,b+1,u,n+1,t,b+2,u,a]
					r.auto_collect = false
					r.explain("断层搜寻", "先走到首个路口，在每个拐角收集后检查左右两侧。", "每段先走到尽头，有晶体时再拾取。到达终点就停止探测。",
						"coder.forward({a})\nwhile not at_goal():\n    if can_move():\n        coder.forward(1)\n        if «on_crystal()»:\n            collect()\n    elif «can_move_left()»:\n        coder.left()\n    else:\n        coder.right()")
				1:
					for i in n:
						r.path.append_array([a if i%3==0 else b+i%2, u, 1+i%2, t])
					r.path.append(n)
					r.explain("混合矿层", "编号为三的倍数时横穿主矿层，其余按编号奇偶切换长度。", "先检查除以三的余数，再检查除以二的余数。纵段长度为一或二。",
						"for i in range({runs}):\n    if «i % 3 == 0»:\n        coder.forward({a})\n    elif i % 2 == 0:\n        coder.forward({b})\n    else:\n        coder.forward({b} + 1)\n    {other}\n    coder.forward(«1 + i % 2»)\n    {turn}\ncoder.forward({runs})")
				2:
					for i in n:
						r.path.append_array([i+1, t, b if i>0 and i<n-1 else a, u])
					r.explain("首尾标记", "第一和最后一个测点距主路较远，中间点保持固定间距。", "起点编号为零，末点编号是总数减一，用 or 合并两个条件。",
						"count = {runs}\nfor i in range(count):\n    coder.forward(i + 1)\n    {turn}\n    if «i == 0 or i == count - 1»:\n        coder.forward({a})\n    else:\n        coder.forward({b})\n    {other}")
				3:
					for i in n:
						r.path.append_array([b+1,u if i<2 or i==n-1 else t, a, t if i<2 or i==n-1 else u])
					r.path.append(n+1)
					r.explain("熔流变道", "前两处和最后一处向{back}，其余向{side}。离开支路时转回原方向。", "把前两处的范围判断和最后一处的位置判断用 or 连接。",
						"for i in range({runs}):\n    coder.forward({b} + 1)\n    if «i < 2 or i == {runs} - 1»:\n        {other}\n        coder.forward({a})\n        {turn}\n    else:\n        {turn}\n        coder.forward({a})\n        {other}\ncoder.forward({runs} + 1)")
