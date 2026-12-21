extends RefCounted

## 章号从 0 开始，题号从 1 开始。这里负责第三至第十一章。
## 各节用不同的课程设计构造路线。每题用独立编写的 Python 示例验证路线。
const Lesson = preload("res://scripts/content/route_lesson.gd")
const Basics = preload("res://scripts/content/basics.gd")
const Patterns = preload("res://scripts/content/patterns.gd")
const Functions = preload("res://scripts/content/functions.gd")
const Mazes = preload("res://scripts/content/mazes.gd")

const TITLES := {
	2: "萤火藤林", 3: "火羽山口", 4: "风铃花原", 5: "鲸歌浅湾", 6: "云上花都",
	7: "风晶工坊", 8: "星盾要塞", 9: "钟摆秘境", 10: "星河迷宫",
}
const SECTIONS := {
	2: ["变量使用", "循环与变量", "综合应用", "变量进阶"],
	3: ["单分支结构", "关系运算", "多分支结构", "取余与循环", "综合应用"],
	4: ["循环嵌套基础", "循环嵌套进阶", "循环嵌套与载具", "循环与分支"],
	5: ["等差数列", "等差数列进阶", "等比数列", "数列综合"],
	6: ["函数基础", "函数与循环结构", "函数与分支结构", "函数综合应用", "阶段知识大综合"],
	7: ["列表的定义与访问", "列表的遍历", "列表综合应用", "递推算法", "递推算法进阶"],
	8: ["单参数函数", "单参数函数进阶", "函数参数与变量", "多参数函数", "带参函数进阶"],
	9: ["递归函数", "递归函数进阶", "递归函数综合", "递归优化", "间接递归"],
	10: ["侦测基础", "算法基础", "侦测进阶", "广度优先搜索", "深度优先搜索"],
}
# 构建题目用原始编号。第三章目录由 ice_chapter.gd 将原首节后 20 题移到加练。
const COUNTS := {
	2: [40, 20, 20, 20], 3: [20, 20, 20, 20, 10], 4: [20, 20, 10, 20], 5: [20, 20, 20, 20],
	6: [20, 20, 20, 20, 20], 7: [10, 20, 20, 10, 20], 8: [20, 10, 10, 20, 20],
	9: [20, 20, 20, 10, 10], 10: [20, 20, 10, 10, 20],
}

static func build(chapter: int, number: int) -> Dictionary:
	if not COUNTS.has(chapter) or number < 1:
		return {}
	var local := number
	for section in COUNTS[chapter].size():
		if local <= COUNTS[chapter][section]:
			return _lesson(chapter, section, number, local, SECTIONS[chapter][section])
		local -= int(COUNTS[chapter][section])
	return {}

static func _lesson(chapter: int, section: int, number: int, local: int, topic: String) -> Dictionary:
	var item := Lesson.new(chapter, section, number, local, topic)
	match chapter:
		2, 3: Basics.design(item)
		4, 5, 7: Patterns.design(item)
		6, 8, 9: Functions.design(item)
		10: Mazes.design(item)
	return item.build()
