extends RefCounted

## 章节调度器：统一管理「南极科考」与「南极危机」两章的关卡 id 空间。
##
## id 分配：
##   0            第一章 第 1 关（沿用旧存档里的 id）
##   7 .. 45      第一章 第 2..40 关（沿用旧编号）
##   101 .. 140   第二章 第 1..40 关
##
## 对外的旧接口（SECTIONS / COUNTS / LOCATION_NAMES / build / level_id ...）
## 仍然可用，但要通过 chapter 参数或 id 自动判定属于哪一章。

const AntarcticChapter = preload("res://scripts/antarctic_chapter.gd")
const AntarcticCrisis = preload("res://scripts/antarctic_crisis.gd")

const CHAPTERS := [AntarcticChapter, AntarcticCrisis]
const CHAPTER_COUNT := 2
const FIRST_NEW_ID := 7
const CRISIS_BASE_ID := 100

## 第一章（南极科考），供旧代码引用
const SECTIONS := AntarcticChapter.SECTIONS
const COUNTS := AntarcticChapter.COUNTS
const LEVEL_COUNT := AntarcticChapter.LEVEL_COUNT
const LOCATION_NAMES := []   # 已废弃，改用 location_name()

# ── id ↔ 章节/关号 ───────────────────────────────────────────
static func chapter_of_id(id: int) -> int:
	return 1 if id >= CRISIS_BASE_ID else 0

## number 为章内关号（1 起）。chapter 缺省为 0，保持旧调用兼容。
static func level_id(number: int, chapter := 0) -> int:
	if chapter == 1:
		return CRISIS_BASE_ID + number
	return 0 if number == 1 else FIRST_NEW_ID + number - 2

## 章内关号；无法识别时返回 0
static func level_number(id: int) -> int:
	if id >= CRISIS_BASE_ID:
		return id - CRISIS_BASE_ID
	return 1 if id == 0 else (id - FIRST_NEW_ID + 2 if id >= FIRST_NEW_ID else 0)

static func chapter_title(chapter: int) -> String:
	return CHAPTERS[chapter].CHAPTER_TITLE

static func chapter_subtitle(chapter: int) -> String:
	return CHAPTERS[chapter].CHAPTER_SUBTITLE

static func chapter_sections(chapter: int) -> Array:
	return CHAPTERS[chapter].SECTIONS

static func chapter_counts(chapter: int) -> Array:
	return CHAPTERS[chapter].COUNTS

static func chapter_level_count(chapter: int) -> int:
	return CHAPTERS[chapter].LEVEL_COUNT

# ── 按 id 取关卡数据 ────────────────────────────────────────
static func build_id(id: int) -> Dictionary:
	var chapter := chapter_of_id(id)
	var number := level_number(id)
	if number < 1:
		return {}
	return CHAPTERS[chapter].build(number)

static func location_name_id(id: int) -> String:
	var built := build_id(id)
	return String(built.get("name", "未知关卡"))

## 旧接口：按「第一章」章内关号取关卡
static func build(number: int) -> Dictionary:
	return AntarcticChapter.build(number)

## 旧接口：按「第一章」章内关号取地名
static func location_name(number: int) -> String:
	var built := AntarcticChapter.build(number)
	return String(built.get("name", "未知关卡"))

static func section_for(number: int) -> Vector2i:
	return AntarcticChapter.section_for(number)

static func locations() -> Array[String]:
	var names: Array[String] = []
	for number in range(1, LEVEL_COUNT + 1):
		names.append(location_name(number))
	return names