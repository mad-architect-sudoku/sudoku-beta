extends SceneTree
## Генератор пулов вариантов: для каждой темы и сложности создаёт файл
## data/variants/actN/<theme>_<difficulty>.json с 10 уникальными вариантами.
## Для jigsaw-тем КАЖДЫЙ вариант получает свою уникальную region_map
## (карта от integer-seed; givens и region_map дедуплицируются внутри пула).
##
## Метод варианта: полное решение случайной доски (Solver.solve с seed) ->
## выбивание клеток с проверкой единственности (Solver.unique_capped)
## ровно до target givens. Для jigsaw карта регионов берётся своя на вариант;
## если вариант не найден на карте — следующая карта из той же серии seed.

const THEMES := [
	{"id": "toys", "act": 0, "size": 4, "bw": 2, "bh": 2, "region_type": "classic", "targets": {"easy": 8, "medium": 6, "hard": 4}},
	{"id": "sweets", "act": 0, "size": 4, "bw": 2, "bh": 2, "region_type": "classic", "targets": {"easy": 8, "medium": 6, "hard": 4}},
	{"id": "sea", "act": 0, "size": 4, "bw": 2, "bh": 2, "region_type": "jigsaw", "targets": {"easy": 8, "medium": 6, "hard": 4}},
	{"id": "japanese", "act": 0, "size": 6, "bw": 2, "bh": 3, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 12}},
	{"id": "books", "act": 0, "size": 6, "bw": 3, "bh": 2, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "garden", "act": 0, "size": 6, "bw": 2, "bh": 3, "region_type": "jigsaw", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "souvenirs", "act": 2, "size": 9, "bw": 3, "bh": 3, "region_type": "jigsaw", "targets": {"easy": 42, "medium": 35, "hard": 33}},
	{"id": "sport", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "hiking", "act": 1, "size": 6, "bw": 2, "bh": 3, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "coins", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "cattoys", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "jigsaw", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "school", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "boardgames", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "jigsaw", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "tableware", "act": 1, "size": 6, "bw": 2, "bh": 3, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "locker", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "classic", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "sketches", "act": 1, "size": 6, "bw": 3, "bh": 2, "region_type": "jigsaw", "targets": {"easy": 18, "medium": 14, "hard": 10}},
	{"id": "dorm", "act": 1, "size": 9, "bw": 3, "bh": 3, "region_type": "classic", "targets": {"easy": 42, "medium": 35, "hard": 33}},
]

func _count(g: Array) -> int:
	var n: int = 0
	for row in g:
		for v in row:
			if int(v) != 0:
				n += 1
	return n

func _try_variant(size: int, regions: Array, target: int, sd: int) -> Array:
	var empty: Array = []
	for r in size:
		var row: Array = []
		for c in size:
			row.append(0)
		empty.append(row)
	var sol: Array = Solver.solve(empty, regions, sd)
	if sol.is_empty():
		return []
	var givens: Array = sol.duplicate(true)
	var positions: Array = []
	for r in size:
		for c in size:
			positions.append([r, c])
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in range(positions.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = positions[i]
		positions[i] = positions[j]
		positions[j] = tmp
	for p in positions:
		if _count(givens) <= target:
			break
		var r: int = p[0]
		var c: int = p[1]
		givens[r][c] = 0
		if not Solver.unique_capped(givens, regions, 300000):
			givens[r][c] = int(sol[r][c])
	if _count(givens) != target:
		return []
	return givens

## Один вариант для classic-темы: карта блоков, seed от (тема|сложность|v|attempt).
func _make_classic_variant(tid: String, diff: String, v: int, size: int, bw: int, bh: int, target: int) -> Dictionary:
	var sd_base: int = ("%s|%s" % [tid, diff]).hash() & 0x7fffffff
	var blocks: Array = RegionsGen.make_blocks(size, bw, bh)
	for a in range(40):
		var sd: int = (sd_base + v * 1000003 + a * 7919) & 0x7fffffff
		var g: Array = _try_variant(size, blocks, target, sd)
		if not g.is_empty():
			return {"givens": g}
	return {}

## Один вариант для jigsaw-темы: своя карта регионов на вариант.
## Seed карты — целочисленный (string-hash иногда попадал на очень тяжёлые карты).
func _make_jigsaw_variant(tid: String, diff: String, v: int, size: int, bw: int, bh: int, target: int, seen_g: Dictionary, seen_r: Dictionary) -> Dictionary:
	var blocks: Array = RegionsGen.make_blocks(size, bw, bh)
	for rm_try in range(10):
		var seed: int = (1234567 + v * 7919 + rm_try * 104729 + (tid.hash() & 0xffff) + (diff.hash() & 0xffff)) & 0x7fffffff
		var regions: Array = RegionsGen.make_jigsaw(blocks, size, size * 6, seed)
		var rk: String = JSON.stringify(regions)
		if seen_r.has(rk):
			continue
		for a in range(5):
			var sd: int = (seed + a * 31337) & 0x7fffffff
			var g: Array = _try_variant(size, regions, target, sd)
			if not g.is_empty():
				var key: String = JSON.stringify(g)
				if seen_g.has(key):
					break
				seen_g[key] = true
				seen_r[rk] = true
				return {"givens": g, "region_map": regions}
	return {}

func _init() -> void:
	for t in THEMES:
		var tid: String = str(t.get("id", ""))
		var act: int = int(t.get("act", 0))
		var size: int = int(t.get("size", 4))
		var bw: int = int(t.get("bw", 2))
		var bh: int = int(t.get("bh", 2))
		var rtype: String = str(t.get("region_type", "classic"))
		var targets: Dictionary = t.get("targets", {}) as Dictionary
		for diff in targets.keys():
			var target: int = int(targets[diff])
			var variants: Array = []
			var seen_g: Dictionary = {}
			var seen_r: Dictionary = {}
			for v in range(10):
				var vd: Dictionary = {}
				if rtype == "jigsaw":
					vd = _make_jigsaw_variant(tid, diff, v, size, bw, bh, target, seen_g, seen_r)
				else:
					vd = _make_classic_variant(tid, diff, v, size, bw, bh, target)
					if not vd.is_empty():
						var key: String = JSON.stringify(vd.get("givens", []))
						if seen_g.has(key):
							vd = {}
						else:
							seen_g[key] = true
				if vd.is_empty():
					push_error("POOL %s_%s: variant %d not found" % [tid, diff, v])
					continue
				variants.append(vd)
			if variants.size() < 10:
				push_error("POOL %s_%s: only %d variants" % [tid, diff, variants.size()])
			var path: String = "res://data/variants/act%d/%s_%s.json" % [act, tid, diff]
			var dir_path: String = "res://data/variants/act%d" % act
			if not DirAccess.dir_exists_absolute(dir_path):
				DirAccess.make_dir_recursive_absolute(dir_path)
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f == null:
				push_error("cannot write " + path)
				continue
			f.store_string(JSON.stringify({"variants": variants}, "  "))
			f.close()
			print("WROTE ", path, " variants=", variants.size())
	quit()
