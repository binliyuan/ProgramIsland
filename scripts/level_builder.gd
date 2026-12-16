extends RefCounted

## 关卡构建器：由「参考解法」反推地图。
##
## 关卡只声明解法（ops），地图 / 晶体 / 企鹅 / 雪橇 / 裂缝全部由解法
## 轨迹生成，从结构上排除「地图与答案对不上」的可能。
##
## ops 指令：
##   "F:N"   前进 N 步          "L"/"R"  左转/右转     "C"  收集
##   "J"     跳跃越过裂缝       "B"  登乘雪橇         "U"  下橇
##   "VF:N"  驾驶雪橇前进 N 步  "VL"/"VR" 雪橇左转/右转
##   "FD"    喂食前方企鹅       "SN" 拍摄前方企鹅
##   "COLONY:dx,dy"  在该位置偏移处放企鹅栖息地（五米原则禁行）
##   {"count": N, "ops": [...]}  循环 N 次

const DIRECTIONS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

static func compose(spec: Dictionary) -> Dictionary:
	var state := {
		"tiles": {}, "gaps": {}, "gems": {}, "vehicles": {}, "animals": {},
		"position": Vector2i.ZERO, "heading": 0,
		"moves": 0, "turns": 0, "feed": 0, "snaps": 0, "drive": 0, "stops": 0,
	}
	var start := Vector2i.ZERO
	state.tiles[start] = "S"
	_flatten(spec.ops, state)

	var goal: Vector2i = state.position
	var tiles: Dictionary = state.tiles
	var animals: Dictionary = state.animals
	if goal != Vector2i.ZERO:
		tiles[goal] = "G"

	# 地图边界由所有被引用的格子决定
	var minimum := goal
	var maximum := goal
	var all_cells: Array[Vector2i] = []
	for cell: Vector2i in tiles:
		all_cells.append(cell)
	for cell: Vector2i in animals:
		all_cells.append(cell)
	for cell: Vector2i in state.gaps:
		all_cells.append(cell)
	for cell: Vector2i in all_cells:
		minimum.x = mini(minimum.x, cell.x)
		minimum.y = mini(minimum.y, cell.y)
		maximum.x = maxi(maximum.x, cell.x)
		maximum.y = maxi(maximum.y, cell.y)

	var grid := PackedStringArray()
	for y in range(minimum.y, maximum.y + 1):
		var line := ""
		for x in range(minimum.x, maximum.x + 1):
			var cell := Vector2i(x, y)
			var tile: String = String(tiles.get(cell, ""))
			# 起点/终点/雪橇优先于晶体渲染，否则 S 会被 * 覆盖
			if tile in ["S", "G", "V"]:
				line += tile
			elif state.gems.has(cell):
				line += "*"
			elif state.gaps.has(cell):
				line += "^"
			elif not tile.is_empty():
				line += tile
			else:
				line += "."
		grid.append(line)

	var animal_cells: Array = []
	var local_animals := {}
	for cell: Vector2i in animals:
		var local := cell - minimum
		local_animals[local] = String(animals[cell])
		animal_cells.append([local.x, local.y, String(animals[cell])])

	var gem_cells: Array = []
	for cell: Vector2i in state.gems:
		var local: Vector2i = cell - minimum
		gem_cells.append([local.x, local.y])

	var source_text := _source(spec.ops)
	var code_lines := 0
	for line in source_text.split("\n"):
		if not line.strip_edges().is_empty():
			code_lines += 1

	var step_target := int(state.moves) + int(state.turns)
	if step_target <= 0:
		# 全部由驾驶完成，步数为 0；三星门槛至少给出参考解的动作条数
		step_target = maxi(1, int(state.drive))

	return {
		"name": spec.name,
		"skill": spec.skill,
		"task": spec.task,
		"hint": spec.hint,
		"answer": _answer(spec.ops),
		"map": grid,
		"goal": goal - minimum,
		"animal_cells": animal_cells,
		"gem_cells": gem_cells,
		"animals": local_animals,
		"vehicle_target": state.vehicles.size(),
		"stop_target": int(state.stops),
		"feed_target": int(state.feed),
		"snap_target": int(state.snaps),
		"code_target": code_lines,
		"step_target": step_target,
		"source": source_text,
		"offset": minimum,
	}

static func _flatten(ops: Array, state: Dictionary) -> void:
	for raw in ops:
		if raw is Dictionary:
			for _iteration in int(raw.count):
				_flatten(raw.ops, state)
			continue
		_apply(String(raw), state)

static func _apply(op: String, state: Dictionary) -> void:
	var position: Vector2i = state.position
	var heading: int = int(state.heading)
	var direction: Vector2i = DIRECTIONS[heading]
	if op.begins_with("F:"):
		for _step in int(op.get_slice(":", 1)):
			position += direction
			if not state.tiles.has(position):
				state.tiles[position] = "-"
			state.moves = int(state.moves) + 1
		state.position = position
	elif op == "L":
		state.heading = posmod(heading - 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "R":
		state.heading = posmod(heading + 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "C":
		state.gems[position] = true
	elif op == "J":
		state.gaps[position + direction] = "^"
		position += direction * 2
		if not state.tiles.has(position):
			state.tiles[position] = "-"
		state.moves = int(state.moves) + 1
		state.position = position
	elif op == "B":
		# 登乘：站上雪橇格，与 program.gd 的 board() 一致，不计步
		position += direction
		state.tiles[position] = "V"
		state.vehicles[position] = true
		state.position = position
	elif op == "U":
		state.stops = int(state.stops) + 1
	elif op.begins_with("VF:"):
		for _step in int(op.get_slice(":", 1)):
			position += direction
			if not state.tiles.has(position):
				state.tiles[position] = "-"
			state.drive = int(state.drive) + 1
		state.position = position
	elif op == "VL":
		state.heading = posmod(heading - 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "VR":
		state.heading = posmod(heading + 1, 4)
		state.turns = int(state.turns) + 1
	elif op == "FD":
		state.animals[position + direction] = "hungry"
		state.feed = int(state.feed) + 1
	elif op == "SN":
		# 同一只企鹅先喂后拍：保持 hungry 标记，避免拍照把它覆盖掉
		var target: Vector2i = position + direction
		if not state.animals.has(target):
			state.animals[target] = "normal"
		state.snaps = int(state.snaps) + 1
	elif op.begins_with("COLONY:"):
		var parts: PackedStringArray = op.get_slice(":", 1).split(",")
		state.animals[position + Vector2i(int(parts[0]), int(parts[1]))] = "colony"
	else:
		push_error("未知指令 " + op)

static func _source(ops: Array, depth := 0) -> String:
	var lines := PackedStringArray()
	var indentation := "    ".repeat(depth)
	for raw in ops:
		if raw is Dictionary:
			var variable := "i" if depth == 0 else "j"
			lines.append(indentation + "for %s in range(%d):" % [variable, int(raw.count)])
			var inner := _source(raw.ops, depth + 1)
			for line in inner.split("\n"):
				if not line.is_empty():
					lines.append(line)
			continue
		var op := String(raw)
		var statement := ""
		if op.begins_with("F:"):
			statement = "coder.forward(%s)" % op.get_slice(":", 1)
		elif op == "L":
			statement = "left()"
		elif op == "R":
			statement = "right()"
		elif op == "C":
			statement = "collect()"
		elif op == "J":
			statement = "jump()"
		elif op == "B":
			statement = "board()"
		elif op == "U":
			statement = "disembark()"
		elif op.begins_with("VF:"):
			statement = "vehicle_forward(%s)" % op.get_slice(":", 1)
		elif op == "VL":
			statement = "vehicle_left()"
		elif op == "VR":
			statement = "vehicle_right()"
		elif op == "FD":
			statement = "feed()"
		elif op == "SN":
			statement = "snap()"
		if not statement.is_empty():
			lines.append(indentation + statement)
	return "\n".join(lines)

static func _answer(ops: Array) -> String:
	var parts := PackedStringArray()
	for raw in ops:
		if raw is Dictionary:
			parts.append("循环 %d 次：%s" % [int(raw.count), _answer(raw.ops).trim_suffix("。")])
			continue
		var op := String(raw)
		if op.begins_with("F:"):
			parts.append("前进 %s 步" % op.get_slice(":", 1))
		elif op == "L":
			parts.append("左转")
		elif op == "R":
			parts.append("右转")
		elif op == "C":
			parts.append("收集")
		elif op == "J":
			parts.append("跳跃")
		elif op == "B":
			parts.append("登乘雪橇")
		elif op == "U":
			parts.append("下橇")
		elif op.begins_with("VF:"):
			parts.append("驾驶雪橇前进 %s 步" % op.get_slice(":", 1))
		elif op == "VL":
			parts.append("雪橇左转")
		elif op == "VR":
			parts.append("雪橇右转")
		elif op == "FD":
			parts.append("喂食")
		elif op == "SN":
			parts.append("拍照")
	return "，".join(parts) + "。"
