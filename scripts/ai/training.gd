extends RefCounted

## 本地教学模拟。目标框的形状、类别与参数分别判分，不上传图像、不调用外部模型。
const CANVAS := Vector2(576, 324)
const THRESHOLD := 60
const RATES := [0.0001, 0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1]
const BATCHES := [4, 8, 12, 16, 20, 24, 28, 32, 48]
const PROPORTIONS := {
	"船": 1.85, "路灯": 0.48, "货车": 1.64, "松树": 0.83, "行人": 0.51,
	"汽车": 1.9, "公交车": 2.25, "猫": 1.1, "自行车": 1.62, "摩托车": 1.5,
	"狗": 1.36, "飞机": 2.12, "长椅": 1.57, "雨伞": 0.93,
	"盆栽": 0.87, "信号灯": 0.41,
}
const ROAD := ["汽车", "公交车", "货车", "自行车", "摩托车"]

static func create(region: int, number: int, section: int, local: int, group: String, scene: String) -> Dictionary:
	var labels := group.split(" ")
	var key := 100 * (region + 1) + number
	var rng := RandomNumberGenerator.new()
	rng.seed = key * 7919
	var config := {
		"labels": labels, "scene": scene, "key": key,
		"annotate": not (region == 1 and section < 3) and key != 101,
		"rate_active": region > 0 and (region != 1 or section != 1),
		"batch_active": region > 0 and (region != 1 or section != 0),
		"best_rate": rng.randi_range(2, 6),
		"best_batch": rng.randi_range(1, 7),
		"guide": region == 0 and (number <= 6 or number == 11),
		"frames": [], "initial": [],
	}
	var frame_count := 1
	if region == 0 and (number in [9, 10] or number >= 16):
		frame_count = 2
	if region == 1 and number >= 19:
		frame_count = 2
	if region == 2:
		frame_count = 3 if number in [5, 10, 15, 20] else 2
	for frame in frame_count:
		var categories := labels.duplicate()
		# 小样本故意包含同类的多个实例，练习不要漏框。
		var repeats := 0
		if key >= 104 and key <= 110:
			repeats = mini(4, number - 3)
		elif key >= 111 and (region > 0 or local > 1):
			repeats = mini(7 - labels.size(), (key + frame) % 3)
		for i in repeats:
			categories.append(labels[(frame + i) % labels.size()])
		var truth := _compose_frame(categories, rng)
		var initial := []
		for i in truth.size():
			if not config.annotate or (key in [104, 111, 112, 216] and i % 2 == 0 and i + 1 < truth.size()):
				initial.append({"kind": truth[i].kind, "rect": truth[i].rect})
		config.frames.append(truth)
		config.initial.append(initial)
	var best_rate: int = config.best_rate
	var best_batch: int = config.best_batch
	config.rate = (0 if best_rate >= 4 else 8) if config.rate_active else best_rate
	config.batch = (0 if best_batch >= 4 else 8) if config.batch_active else best_batch
	if key == 101:
		config.lesson = "第一组已标好。完成训练，在终点用 callModel 调用。"
	elif not config.annotate:
		config.lesson = "样本已标好。调整开放的参数，观察模拟验证结果。"
	elif frame_count == 1:
		config.lesson = "选中类别，再拖出紧贴物体的矩形。每个目标只标一次。"
	else:
		config.lesson = "逐张标出指定类别，留意远处的目标和重复物体。"
	return config

static func _compose_frame(labels: PackedStringArray, rng: RandomNumberGenerator) -> Array:
	# 三个景深层，船只和飞机放在远处，车流位于路面，行人和小物体在前景。
	var bands := [[], [], []]
	for kind in labels:
		var lane := 0 if kind in ["飞机", "船", "松树"] else (1 if kind in ROAD else 2)
		var keep_distance := kind in ["船", "飞机"] and labels.count(kind) != labels.size()
		if not keep_distance and (bands[lane].size() >= 3 or (bands[lane].size() >= 1 and labels.size() < 4 and rng.randi_range(0, 1))):
			var alternate := rng.randi_range(0, 2)
			for offset in 3:
				var test := (alternate + offset) % 3
				if bands[test].size() < bands[lane].size():
					lane = test
		bands[lane].append(kind)
	var frame := []
	var only_one := labels.size() == 1
	for row in 3:
		var items: Array = bands[row]
		if items.is_empty():
			continue
		var slot := (CANVAS.x - 36.0) / items.size()
		for col in items.size():
			var kind: String = items[col]
			var height := rng.randf_range(102, 135) if only_one else rng.randf_range(61, 86)
			var aspect: float = PROPORTIONS[kind]
			var width := minf(height * aspect, slot - 14)
			height = width / aspect
			var x := 18 + col * slot + rng.randf_range(7, slot - width - 7)
			var bottom := 106 + row * 100 + rng.randf_range(-3, 4)
			if only_one:
				bottom = rng.randf_range(205, 265)
			frame.append({"kind": kind, "rect": Rect2(x, bottom - height, width, height), "style": rng.randi_range(0, 11)})
	return frame

static func overlap(a: Rect2, b: Rect2) -> float:
	if not a.has_area() or not b.has_area():
		return 0.0
	var intersection := a.intersection(b).get_area()
	return intersection / (a.get_area() + b.get_area() - intersection)

## 同一张图上的每个框只能匹配一次。标错、漏标和重复标注均会扣分。
## 不要求像素级重合，交并比达到 0.84 即记满分，给触摸操作保留合理容差。
static func evaluate(config: Dictionary, annotations: Array, rate: int, batch: int) -> Dictionary:
	var total := 0
	var submitted := 0
	var quality := 0.0
	var weakest := 1.0
	var note := ""
	for i in config.frames.size():
		var expected: Array = config.frames[i]
		var boxes: Array = annotations[i] if i < annotations.size() else []
		var used := {}
		total += expected.size()
		submitted += boxes.size()
		for target: Dictionary in expected:
			var best := 0.0
			var chosen := -1
			for j in boxes.size():
				if used.has(j) or boxes[j].kind != target.kind:
					continue
				var iou := overlap(boxes[j].rect, target.rect)
				if iou > best:
					best = iou
					chosen = j
			if chosen >= 0:
				used[chosen] = true
			var weight := minf(1, best / 0.84)
			quality += weight
			if weight < weakest:
				weakest = weight
				note = "检查样本 %d 里的%s，框选时尽量贴合物体轮廓。" % [i + 1, target.kind]
		if boxes.size() > expected.size() and weakest == 1.0:
			note = "样本 %d 的标注过多，检查同一个物体是否重复框选。" % (i + 1)
	var label_score := roundi(200.0 * quality / maxi(1, submitted + total))
	var dr := absi(rate - int(config.best_rate))
	var db := absi(batch - int(config.best_batch))
	var tuning := maxi(0, 100 - 4 * dr * dr - 3 * db * db)
	var score := roundi(float(label_score * tuning) / 100.0)
	if tuning < label_score and tuning < 100:
		if dr >= db:
			note = "学习率较高，尝试调低，减少更新震荡。" if rate > config.best_rate else "学习率较低，尝试调高，加快收敛。"
		else:
			note = "批次过大，尝试减少每批样本数。" if batch > config.best_batch else "批次较小，尝试增加每批样本数。"
	if score == 100:
		note = "目标与参数都匹配。现在可以把模型装到探索车上了。"
	return {"accuracy": score, "labels": label_score, "parameters": tuning,
		"passed": score >= THRESHOLD, "suggestion": note}
