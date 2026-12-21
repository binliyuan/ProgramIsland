extends RefCounted

## 同一套规则用于实际闯关与批量验证。能量使用百分之一单位的整数，避免累加误差。
static func features(level: Dictionary, start: Vector2i, vehicles: Dictionary, accuracy: int) -> Dictionary:
	var gaps := {}
	for y in level.map.size():
		var row := String(level.map[y])
		for x in row.length():
			if row[x] == "^":
				gaps[Vector2i(x, y)] = true
	return {
		"gaps": gaps, "start": start, "goal": level.goal, "vehicle_tiles": vehicles,
		"auto_collect": level.get("auto_collect", false),
		"model_name": level.get("model_name", ""), "model_ready": accuracy >= 60,
	}

static func failure(level: Dictionary, program) -> String:
	if not program.error.is_empty():
		return program.error
	if not program.gems.is_empty():
		return "还有 %d 枚晶体未收集。" % program.gems.size()
	if program.fed < int(level.get("feed_target", 0)):
		return "还有企鹅没喂饱。"
	if program.photographed < int(level.get("snap_target", 0)):
		return "还有科考照片没拍。"
	for cell: Vector2i in level.get("checkpoints", []):
		if not program.visited.has(cell):
			return "还有蓝色路标没有经过，请沿环线完成巡查。"
	if program.vehicles_used.size() < int(level.get("vehicle_target", 0)):
		return "还有载具未使用，请检查登乘、驾驶和换乘。"
	if program.stops < int(level.get("stop_target", 0)):
		return "抵达换乘点后，请用 disembark() 下车。"
	if program.position != level.goal:
		return "还没有到达金色信标。"
	if level.has("model_name") and not program.model_called:
		return "到达信标后，调用本关训练的模型。"
	return ""

static func stars(level: Dictionary, lines: int, moves: int) -> int:
	# 仍须通过全部任务检查。奖励关的参考程序只用于教学。
	if level.get("reward", false):
		return 3
	return 1 + int(lines <= level.code_target) + int(moves <= level.step_target)

static func energy(level: Dictionary, lines: int, moves: int, accuracy: int) -> int:
	var base := 5 * clampi(accuracy, 0, 100) if level.has("model_name") else 100
	return base + (stars(level, lines, moves) - 1) * 100

static func units(hundredths: int) -> String:
	return str(roundi(hundredths / 100.0)) if hundredths % 100 == 0 else String.num(hundredths / 100.0, 2)
