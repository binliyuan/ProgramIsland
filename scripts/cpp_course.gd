extends RefCounted

## 课程使用 C++ 教学子集。只向项目的受限解释器交付数据，不编译或执行原生代码。
const Reader = preload("res://scripts/cpp/reader.gd")
const Writer = preload("res://scripts/cpp/writer.gd")

static func translate(source: String) -> Dictionary:
	return Reader.new().translate(source)

## 辅助函数没有对应的学生代码，不能计入学生的行数。
static func statement_count(mapping: Array) -> int:
	return mapping.size() - mapping.count(0)

## source 是学生可以编辑的 C++ 示例。星级按学生自己的有效语句数计算。
static func lesson(level: Dictionary) -> Dictionary:
	var result := Writer.new().generate(level)
	if result.has("error"):
		return result
	var checked := translate(result.source)
	if checked.has("error"):
		return checked
	result.code_target = statement_count(checked.line_map)
	result.adapted_actions = false
	return result
