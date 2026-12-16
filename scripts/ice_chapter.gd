extends RefCounted

## 保留最初两章与独立练习的存档编号。后续每章预留 100 个连续编号。
const AntarcticChapter = preload("res://scripts/antarctic_chapter.gd")
const AntarcticCrisis = preload("res://scripts/antarctic_crisis.gd")
const CourseContent = preload("res://scripts/course_content.gd")
const AIContent = preload("res://scripts/ai_content.gd")
const SECTIONS := AntarcticChapter.SECTIONS
const COUNTS := AntarcticChapter.COUNTS
const LEVEL_COUNT := AntarcticChapter.LEVEL_COUNT
const FIRST_NEW_ID := 7
const CRISIS_BASE_ID := 100
# 补充循环和折线练习后，老关卡依然对应原来的 id。
const CRISIS_IDS := [
	101, 102, 103, 104, 105, 141, 142, 143, 144, 145,
	111, 112, 113, 114, 115, 116, 117, 118, 119, 120,
	106, 107, 108, 109, 110, 146, 147, 148, 149, 150,
	151, 152, 153, 154, 155, 156, 157, 158, 159, 160,
	121, 122, 123, 124, 125, 126, 127, 128, 129, 130,
	131, 132, 133, 134, 135, 136, 137, 138, 139, 140
]
const FIRST_AI := 11
const CHAPTER_COUNT := 14
const SUBJECTS := [
	"运动与转向", "循环结构", "变量与运算", "分支结构", "循环嵌套", "数列", "函数",
	"列表与递推", "函数进阶", "递归函数", "迷宫算法", "数据标注", "参数调优", "数据调优"
]
const AI_TITLES := ["AI 南极科考", "AI 南极危机", "AI 雨林守护"]

static func chapter_title(chapter: int) -> String:
	match chapter:
		0: return AntarcticChapter.CHAPTER_TITLE
		1: return AntarcticCrisis.CHAPTER_TITLE
	if chapter >= FIRST_AI:
		return AI_TITLES[chapter - FIRST_AI]
	return CourseContent.TITLES[chapter]

static func chapter_subtitle(chapter: int) -> String:
	return SUBJECTS[chapter]

static func chapter_sections(chapter: int) -> Array:
	match chapter:
		0: return SECTIONS
		1: return AntarcticCrisis.SECTIONS
	if chapter >= FIRST_AI:
		return AIContent.SECTIONS[chapter]
	return CourseContent.SECTIONS[chapter]

static func chapter_counts(chapter: int) -> Array:
	match chapter:
		0: return COUNTS
		1: return AntarcticCrisis.COUNTS
	if chapter >= FIRST_AI:
		return AIContent.COUNTS[chapter]
	return CourseContent.COUNTS[chapter]

static func chapter_level_count(chapter: int) -> int:
	if chapter < 0 or chapter >= CHAPTER_COUNT:
		return 0
	var count := 0
	for n in chapter_counts(chapter):
		count += int(n)
	return count

static func level_id(number: int, chapter := 0) -> int:
	if number < 1 or number > chapter_level_count(chapter):
		return -1
	if chapter == 0:
		return 0 if number == 1 else FIRST_NEW_ID + number - 2
	if chapter == 1:
		return CRISIS_IDS[number - 1]
	return chapter * CRISIS_BASE_ID + number

static func chapter_of_id(id: int) -> int:
	if id == 0 or (id >= FIRST_NEW_ID and id < FIRST_NEW_ID + LEVEL_COUNT - 1):
		return 0
	if id <= CRISIS_BASE_ID:
		return -1
	@warning_ignore("integer_division")
	var chapter := (id - 1) / CRISIS_BASE_ID
	return chapter if id - chapter * CRISIS_BASE_ID <= chapter_level_count(chapter) else -1

static func level_number(id: int) -> int:
	var chapter := chapter_of_id(id)
	if chapter < 0:
		return 0
	if chapter == 0:
		return 1 if id == 0 else id - FIRST_NEW_ID + 2
	if chapter == 1:
		return CRISIS_IDS.find(id) + 1
	return id - chapter * CRISIS_BASE_ID

## 返回小节索引与该小节第一关在本章中的编号。
static func section_for(number: int, chapter := 0) -> Vector2i:
	if number > 0 and number <= chapter_level_count(chapter):
		var first := 1
		var counts := chapter_counts(chapter)
		for index in counts.size():
			if number < first + counts[index]:
				return Vector2i(index, first)
			first += counts[index]
	return Vector2i(-1, 0)

static func build_id(id: int) -> Dictionary:
	var chapter := chapter_of_id(id)
	var number := level_number(id)
	if number == 0:
		return {}
	var result: Dictionary
	if chapter == 0:
		result = AntarcticChapter.build(number)
	elif chapter == 1 and number <= AntarcticCrisis.LEVEL_COUNT:
		result = AntarcticCrisis.build(number)
	elif chapter < FIRST_AI:
		result = CourseContent.build(chapter, number)
	else:
		result = AIContent.build(chapter, number)
	if result.is_empty():
		return {}
	result["chapter"] = chapter
	result["number"] = number
	return result

static func location_name_id(id: int) -> String:
	return String(build_id(id).get("name", "未知关卡"))

static func build(number: int) -> Dictionary:
	return build_id(level_id(number))

static func location_name(number: int) -> String:
	return location_name_id(level_id(number))

static func locations() -> Array[String]:
	var names: Array[String] = []
	for number in range(1, LEVEL_COUNT + 1):
		names.append(location_name(number))
	return names
