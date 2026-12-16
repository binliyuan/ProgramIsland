extends RefCounted

## 本地课程的一道习题。path 记录独立设计的行程，Python 没有生成地图的权限。
## 正整数表示前进格数，L/R 表示转弯。只有迷宫课另给包含岔道的地图。
const LevelBuilder = preload("res://scripts/level_builder.gd")
const SITE := [
	[],
	[],
	["晨露", "藤桥", "绿谷", "树冠", "飞瀑", "岩兰", "蕨丛", "溪口", "荧林", "雾泽"],
	["灰烬", "红岩", "热泉", "晶洞", "地脉", "石壁", "风孔", "岩浆"],
	["苔原", "羊群", "麦浪", "牧场", "草甸", "白鹭", "春涧", "驿路"],
	["蓝湾", "潜礁", "海星", "潮汐", "鲸歌", "浅滩", "涡流", "灯塔"],
	["街角", "花圃", "水渠", "屋顶", "天台", "公园", "风廊", "温室"],
	["风轮", "电网", "水坝", "熔盐", "氢能", "光伏", "热能", "磁环"],
	["晨星", "中枢", "光屏", "信标", "长波", "云端", "飞梭", "月台"],
	["沙漏", "刻度", "回声", "钟摆", "年轮", "时隙", "日晷", "星轨"],
	["织女", "天琴", "北斗", "天鹅", "金牛", "天秤", "猎户", "南鱼"],
]

# 逐题选择较紧凑的距离和循环次数，让长直道在窄屏中也容易数格。
# 三个参数分别对应下面的 a、b、n。数字键为章号和章内题号。
const DIMENSIONS := {
	2: {
		47: [4, 2, 4], 57: [4, 2, 4], 62: [4, 2, 3], 64: [4, 2, 3],
		74: [3, 3, 3], 76: [2, 2, 4],
	},
	3: {
		27: [4, 2, 4], 36: [5, 3, 3], 43: [3, 2, 3], 55: [6, 2, 3],
		56: [3, 2, 3], 86: [5, 2, 3], 87: [4, 2, 3], 88: [3, 2, 3],
	},
	4: {10: [4, 2, 3], 37: [2, 2, 4], 39: [3, 2, 4], 62: [3, 3, 4]},
	5: {55: [3, 3, 3]},
	6: {
		25: [5, 2, 3], 27: [4, 3, 4], 28: [2, 3, 3], 40: [4, 1, 3],
		68: [4, 4, 3], 100: [4, 2, 4],
	},
	7: {68: [4, 2, 4]},
	8: {65: [4, 2, 4]},
	9: {6: [3, 4, 3], 10: [4, 2, 4], 40: [3, 3, 3], 54: [3, 2, 4], 75: [4, 2, 4], 78: [5, 3, 4]},
}

var chapter: int
var section: int
var number: int
var local: int
var topic: String
var title := ""
var objective := ""
var tip := ""
var text := ""
var path: Array = []
var vehicle_ops: Array = []
var extra_cells: Array[Vector2i] = []
var auto_collect := true
var stamps: Array[Vector2i] = []
var a: int
var b: int
var n: int
var turn: String
var other: String
var tier: int
var variety: int
var fields: Dictionary

func _init(ch: int, part: int, ordinal: int, ordinal_in_section: int, skill: String) -> void:
	chapter = ch
	section = part
	number = ordinal
	local = ordinal_in_section
	topic = skill
	# 复习时保持同一张图。每四题一组，后续各组会改变起步距离、方向和组合规模。
	tier = floori((local - 1) / 4.0)
	variety = (local - 1) % 4
	var seed_value := ch * 101 + part * 17 + variety * 7
	a = 2 + (seed_value + tier) % 5
	b = 1 + (seed_value * 2 + tier * 3 + floori(tier / 5.0)) % 4
	n = 2 + (part + tier) % 3
	if DIMENSIONS.has(ch) and DIMENSIONS[ch].has(number):
		var sizes: Array = DIMENSIONS[ch][number]
		a = sizes[0]
		b = sizes[1]
		n = sizes[2]
	turn = "R" if (seed_value + tier) % 2 == 0 else "L"
	other = reverse(turn)
	fields = {
		"a": a, "b": b, "n": n,
		"turn": command(turn), "other": command(other), "side": side(turn), "back": side(other)
	}

static func reverse(direction: String) -> String:
	return "R" if direction == "L" else "L"

static func command(direction: String) -> String:
	return "coder.left()" if direction == "L" else "coder.right()"

static func side(direction: String) -> String:
	return "左" if direction == "L" else "右"

func explain(caption: String, problem: String, advice: String, code: String) -> void:
	title = caption
	objective = problem.format(fields)
	tip = advice.format(fields)
	text = code.format(fields).strip_edges()

func repeat_path(times: int, sequence: Array) -> void:
	for iteration in times:
		path.append_array(sequence)

func build() -> Dictionary:
	var ops: Array = []
	var end := path.size() - 1
	while end >= 0 and path[end] is String:
		end -= 1
	for i in path.size():
		if path[i] is String:
			ops.append(path[i])
		else:
			ops.append("F:%d" % path[i])
			if i < end:
				ops.append("C")
	if not vehicle_ops.is_empty():
		ops = vehicle_ops
	# 地图与课程名由编号和题型确定，不依赖随机全局状态和构建顺序。
	var name := String(SITE[chapter][tier]) + "·" + title
	var built := LevelBuilder.compose({"name":name, "skill":topic, "task":objective, "hint":tip, "ops":ops})
	if not extra_cells.is_empty():
		_extend_map(built)
	if not stamps.is_empty():
		_mark(built)
	var source := text.replace("«", "").replace("»", "")
	var skeleton := text
	while skeleton.contains("«"):
		var begin := skeleton.find("«")
		var finish := skeleton.find("»", begin + 1)
		assert(finish != -1, "未闭合的练习空白：" + name)
		skeleton = skeleton.left(begin) + "___" + skeleton.substr(finish + 1)
	var num_lines := 0
	for line in source.split("\n"):
		if not line.get_slice("#", 0).strip_edges().is_empty():
			num_lines += 1
	# 绕行时可能经过起点或终点，二者不会显示晶体。
	built.gem_cells = built.gem_cells.filter(func(cell): return built.map[cell[1]][cell[0]] == "*")
	built.section = section
	built.local_number = local
	built.auto_collect = auto_collect
	built.code_target = num_lines
	var target := " 沿途自动拾取 %d 枚晶体，集齐后到终点。" if auto_collect else " 用 collect() 拾取 %d 枚晶体后到终点。"
	built.task = objective + target % built.gem_cells.size()
	if chapter < 10 and vehicle_ops.is_empty():
		built.hint = tip + _checkpoint()
		skeleton = _practice(skeleton)
	built.answer = source
	built.source = source
	built.starter = "# " + name + "　补全 ___ 后运行\n" + skeleton
	return built

# 首组保留指定填空。之后练习输入整条命令并复原缺失的方向。
# 只新增明确的动作题，不覆盖作者标出的重点，也不改动 Python 的缩进。
func _practice(skeleton: String) -> String:
	if tier < 2:
		return skeleton
	var lines := skeleton.split("\n")
	var corners: Array[int] = []
	var moves: Array[int] = []
	for i in lines.size():
		var command_text := lines[i].strip_edges()
		if command_text in ["coder.right()", "coder.left()"]:
			corners.append(i)
		elif command_text.begins_with("coder.forward(") and not "___" in command_text:
			moves.append(i)
	if not corners.is_empty():
		var corner := corners[(tier + variety) % corners.size()]
		lines[corner] = lines[corner].replace(lines[corner].strip_edges(), "___  # 补写转向")
	if tier >= 3 and not moves.is_empty():
		var move := moves[(chapter + tier + section) % moves.size()]
		lines[move] = lines[move].replace(lines[move].strip_edges(), "___  # 补写前进指令")
	return "\n".join(lines)

func _checkpoint() -> String:
	var segments: Array[int] = []
	var bends: Array[String] = []
	for item in path:
		if item is String:
			bends.append(side(item))
		else:
			segments.append(item)
	if bends.is_empty() or segments.size() < 2:
		return ""
	if tier >= 5:
		return " 前两段走 %d 格和 %d 格，首次向%s转。" % [segments[0], segments[1], bends[0]]
	match tier:
		0: return " 首次转弯向%s。" % bends[0]
		1: return " 起步先走 %d 格。" % segments[0]
		2: return " 前两段依次走 %d、%d 格。" % [segments[0], segments[1]]
		3: return " 最后一段长 %d 格。" % segments.back()
		_: return " 首段 %d 格，末段 %d 格。" % [segments[0], segments.back()]

# 迷宫在参考路线以外还包含可达的岔路。补齐地图边界后保留绝对格号。
func _extend_map(built: Dictionary) -> void:
	var cells := {}
	var extent := Vector2i.ZERO
	for cell in extra_cells:
		cells[cell] = true
		extent = extent.max(cell)
	var rows := PackedStringArray()
	var destination: Vector2i = built.goal + built.offset
	for y in extent.y + 1:
		var row := ""
		for x in extent.x + 1:
			var cell := Vector2i(x, y)
			if cell == Vector2i.ZERO:
				row += "S"
			elif cell == destination:
				row += "G"
			else:
				row += "-" if cells.has(cell) else "."
		rows.append(row)
	built.map = rows
	built.goal = destination
	built.offset = Vector2i.ZERO

# 侦测题只在指定位置放置样本。迷宫用此方法标记最短路上的中途站。
func _mark(built: Dictionary) -> void:
	var rows: PackedStringArray = built.map
	built.gem_cells = []
	for y in rows.size():
		rows[y] = rows[y].replace("*", "-")
	for position in stamps:
		var cell: Vector2i = position - built.offset
		if rows[cell.y][cell.x] != "-":
			continue
		var row := rows[cell.y]
		rows[cell.y] = row.left(cell.x) + "*" + row.substr(cell.x + 1)
		built.gem_cells.append([cell.x, cell.y])
	built.map = rows
