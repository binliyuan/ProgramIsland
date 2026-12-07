extends RefCounted

## 南极科考章节：40 关
##
## 关卡内容与解法数据全部来自 antarctic_chapter.gd（由参考解法反推地图，
## 保证地图与答案一致）。本文件只负责把它们映射到原有的关卡 id 编号体系，
## 并提供旧的调用接口（SECTIONS / COUNTS / LOCATION_NAMES / build / level_id ...）。

const AntarcticChapter = preload("res://scripts/antarctic_chapter.gd")

const SECTIONS := AntarcticChapter.SECTIONS
const COUNTS := AntarcticChapter.COUNTS
const LEVEL_COUNT := AntarcticChapter.LEVEL_COUNT
const FIRST_NEW_ID := 7

static func level_id(number: int) -> int:
	return 0 if number == 1 else FIRST_NEW_ID + number - 2

static func level_number(id: int) -> int:
	return 1 if id == 0 else (id - FIRST_NEW_ID + 2 if id >= FIRST_NEW_ID else 0)

static func section_for(number: int) -> Vector2i:
	return AntarcticChapter.section_for(number)

static func location_name(number: int) -> String:
	var level := AntarcticChapter.build(number)
	return String(level.get("name", "未知关卡"))

static func build(number: int) -> Dictionary:
	var level := AntarcticChapter.build(number)
	if level.is_empty():
		return {}
	# 兼容旧接口：main.gd 用 level.code / level.steps 作为三星门槛
	level["code"] = int(level.code_target)
	level["steps"] = int(level.step_target)
	return level

## 旧代码里有一处 LOCATION_NAMES[index] 的用法，保留为动态生成的名字表。
static func locations() -> Array[String]:
	var names: Array[String] = []
	for number in range(1, LEVEL_COUNT + 1):
		names.append(location_name(number))
	return names
