extends RefCounted

## 三条原创训练航线。竖线分隔连续路段，N* 表示重复一段转向与移动。
## 参考程序和棋盘各自从同一份路段说明生成。
const LevelBuilder = preload("res://scripts/level_builder.gd")
const Training = preload("res://scripts/ai/training.gd")
const SECTIONS := {
	11: ["基础操作", "数据标注", "标注分类", "标注分类进阶"],
	12: ["学习率调优", "批次大小调优", "参数调优", "AI综合练习"],
	13: ["雨夜道路", "十字路口", "城市道路", "综合跑分场"],
}
const COUNTS := {11: [4, 6, 5, 5], 12: [5, 5, 5, 5], 13: [5, 5, 5, 5]}
const MODELS := ["Reef", "Fjord", "Grove"]

# 名称、航线、目标种类、样本场景。难度从单类框选，逐步过渡至跨图分类和调参。
const MISSIONS := [
	[
		["初访观测站", "3", "船", "海湾"],
		["小艇归港", "2 R 3", "船", "海湾"],
		["沿岸灯塔", "L 2 R 4", "路灯", "街道"],
		["雪地车队", "3 R 2 L 1", "货车", "雪地"],
		["小树苗", "1 L 3 R 2", "松树", "雪地"],
		["蓝色浮标", "2 R 4 R 1", "船", "海湾"],
		["码头守望", "R 3 L 2 R 4", "行人", "海湾"],
		["转运中心", "3 L 2 L 1 R 3", "货车", "街道"],
		["二号泊位", "4 R 3 L 1 R 2", "船", "海湾"],
		["山谷巡逻", "L 2 R 3 L 4 R 1", "松树", "牧场"],
		["长短车厢", "4 L 2 L 3 R 2", "汽车 公交车", "街道"],
		["市集入口", "2*2 L 1 R|3", "行人 猫", "街道"],
		["双轮观察", "2*3 R 2 L|1", "自行车 摩托车", "街道"],
		["牧场伙伴", "4 R 4 R 2 R 2", "猫 狗", "牧场"],
		["塔台点名", "2*1 R 3 L|2", "飞机 货车 汽车", "机场"],
		["候车亭", "3 L 4 R 2 R 2 L 2", "长椅 公交车", "街道"],
		["雪夜寻人", "R 3 L 4 L 2 R 3", "松树 行人", "雪地"],
		["航行记录", "2*2 R 2 L 1 L 2 R|2", "船 货车 行人", "海湾"],
		["林场补给", "5 L 4 L 3 L 2 L 1", "货车 狗 松树", "牧场"],
		["首席观察员", "3*2 L 3 R|2", "汽车 行人 路灯 公交车", "街道"],
	],
	[
		["小步更新", "4 L 3", "汽车", "雪地"],
		["冰湾快线", "2 L 4 R 1", "船", "海湾"],
		["控制震荡", "R 2 L 5 L 4", "松树", "雪地"],
		["靠近谷底", "2*3 R 1 L|4", "自行车 行人", "街道"],
		["稳定航行", "6 L 5 L 4 L 3 L 2", "汽车 货车", "雪地"],
		["小组出发", "1 R 5 L 3", "行人", "雪地"],
		["分批巡检", "R 5 L 3 R 2", "货车", "街道"],
		["冰原接力", "2*2 L 4 R|1", "汽车", "雪地"],
		["野外采样", "1 L 2 R 3 R 4 L 2", "猫 狗", "牧场"],
		["有序进站", "3*2 R 2 L|3", "飞机 货车", "机场"],
		["参数搭档", "5 R 1 L 3 R 2", "船", "海湾"],
		["航道配速", "3*1 L 2 R|4", "行人 长椅", "海湾"],
		["穿过风雪", "R 4 L 4 L 2 L 2 R 3", "松树 货车", "雪地"],
		["场站作业", "2*2 R 3 L 2 L 3 R|1", "飞机 汽车 行人", "机场"],
		["校准中心", "7 R 6 R 5 R 4 R 3 R 2", "公交车 汽车 行人", "街道"],
		["留出边界", "2*3 L 2 R 2 R 2 L|3", "猫", "牧场"],
		["迎风跑道", "2*3 R 3 L 1 L 3 R|2", "飞机 货车", "机场"],
		["峡谷营地", "2 L 3 R 1 L 2 L 5 R 3", "狗 松树", "雪地"],
		["回港时分", "2*4 R 2 L 2 L 2 R|2 L 3", "船 货车 行人", "海湾"],
		["冰海测绘", "3*3 L 2 R 1 R 2 L|1", "松树 货车 行人 狗", "雪地"],
	],
	[
		["灯下长椅", "2 L 2 R 4 L 1", "长椅 路灯", "雨夜"],
		["雨中车站", "2*1 R 4 L|3 R 2", "公交车 雨伞 行人", "雨夜"],
		["晚归骑手", "3*2 L 2 R|3 L 1", "自行车 摩托车 汽车", "雨夜"],
		["积水倒影", "2*3 R 2 L 3 L 2 R|2", "狗 雨伞 长椅 路灯", "雨夜"],
		["雨巷搜寻", "3*2 R 3 L 2 L 3 R|1 L 1", "汽车 摩托车 行人 雨伞", "雨夜"],
		["路口信号", "2 L 4 L 6 L 8 L 5", "信号灯 汽车", "路口"],
		["行人优先", "1 R 3 R 5 R 7 R 8 R 4", "行人 货车 汽车", "路口"],
		["晨间调度", "3 R 5 R 7 R 9 R 11 R 8 R 2", "公交车 行人 自行车", "路口"],
		["汇入车流", "8 L 7 L 6 L 5 L 4 L 3 L 1", "汽车 货车 公交车 行人", "路口"],
		["多向通行", "10 R 9 R 8 R 7 R 6 R 5 R 4 R 2", "汽车 行人 信号灯 自行车 摩托车", "路口"],
		["街角花店", "4 R 6 R 3 L 1 L 5", "盆栽 汽车 行人", "街道"],
		["站台寻猫", "2*4 L 3 R 2 R 3 L|3", "猫 长椅 盆栽 公交车", "街道"],
		["远近车流", "3*2 R 4 L 1 L 4 R|3", "汽车 行人 自行车 货车", "街道"],
		["树影小径", "2*4 L 5 R 3 R 5 L|1 R 2", "自行车 行人 盆栽 松树 路灯", "街道"],
		["街区全景", "3*3 R 5 L 2 L 5 R|2 L 2", "货车 摩托车 汽车 公交车 行人", "街道"],
		["跨海货运", "3*2 L 4 R 2 R 4 L|2 R 3", "船 货车 自行车 行人", "海湾"],
		["起飞之前", "2*3 L 6 R 3 R 6 L|2 L 4", "飞机 货车 汽车 行人", "机场"],
		["晚高峰", "2*3 R 2 L 2 L 2 R|3 L 6 L 9 L 4 L 2", "公交车 汽车 自行车 摩托车 行人", "黄昏"],
		["白色城镇", "3*3 L 5 R 2 R 5 L|2 L 5 R 6 R 4 R 3", "汽车 行人 松树 公交车 狗", "雪地"],
		["群岛联测", "3*3 R 6 L 2 L 6 R|2 R 7 L 7 L 6 L 4 L 2", "公交车 货车 汽车 摩托车 自行车 行人", "黄昏"],
	],
]

static func build(chapter: int, number: int) -> Dictionary:
	var expedition := chapter - 11
	if expedition < 0 or expedition >= MISSIONS.size() or number < 1 or number > 20:
		return {}
	var entry: Array = MISSIONS[expedition][number - 1]
	var section := 0
	var local_number := number
	while local_number > COUNTS[chapter][section]:
		local_number -= COUNTS[chapter][section]
		section += 1
	var model := "%s_%02d" % [MODELS[expedition], number]
	var config := Training.create(expedition, number, section, local_number, entry[2], entry[3])
	var operations: Array = []
	for part in String(entry[1]).split("|"):
		var leg: Array = []
		for token in part.get_slice("*", part.count("*")).split(" "):
			leg.append("F:" + token if token.is_valid_int() else token)
		if part.contains("*"):
			operations.append({"count": int(part.get_slice("*", 0)), "ops": leg})
		else:
			operations.append_array(leg)
	var level := LevelBuilder.compose({
		"name": entry[0],
		"skill": SECTIONS[chapter][section],
		"task": "训练 %s，在终点调用模型。最低准确率 60%%。" % model,
		"hint": config.lesson,
		"ops": operations,
	})
	var call := "car0.callModel('%s')" % model
	# 移动语义保持与构图完全一致，终点增加一次模型验证。
	level.source = String(level.source).replace("coder.", "car0.").replace("left()", "car0.left()").replace("right()", "car0.right()") + "\n" + call
	level.code_target += 1
	level.answer += " 在终点执行 " + call
	level.starter = "# 先训练模型，再把移动指令写在调用之前。\n" + call
	level.section = section
	level.local_number = local_number
	level.model_name = model
	level.ai_config = config
	return level
