@tool
extends Node
## Одноразовый инструмент: jigsaw-карта 9x9 + 3 уровня темы souvenirs.
## Прогрессия givens ранней темы по шкале пользователя: easy 42, medium 35, hard 33.
## Каждый уровень: единственное решение (Solver), карта — связные регионы по 9 клеток.
## Пишет data/levels_souvenir_tmp.json; в levels_act2.json тема вписывается вручную.

const SEED_MAP := 20261213
const TARGETS := {"easy": 42, "medium": 35, "hard": 33}
const SEEDS := {"easy": 101, "medium": 202, "hard": 303}

func _ready() -> void:
	var blocks: Array = RegionsGen.make_blocks(9, 3, 3)
	var regions: Array = RegionsGen.make_jigsaw(blocks, 9, 54, SEED_MAP)
	var sizes := {}
	for r in 9:
		for c in 9:
			var id: int = int(regions[r][c])
			sizes[id] = int(sizes.get(id, 0)) + 1
	print("region sizes: ", sizes.values())
	var levels: Array = []
	for diff in ["easy", "medium", "hard"]:
		var best: Dictionary = {}
		var best_givens: Array = []
		var best_dist: int = 999999
		for attempt in 3:
			var sd: int = int(SEEDS[diff]) * 1000 + attempt * 7919 + TARGETS[diff]
			var cand: Dictionary = Generator.generate_scored(9, regions, diff, sd)
			var giv: Array = cand.get("givens", []) as Array
			if giv.is_empty():
				continue
			giv = _trim_to(giv, regions, int(TARGETS[diff]), sd)
			var dist: int = absi(_count(giv) - int(TARGETS[diff]))
			if dist < best_dist and Solver.count_solutions(giv, regions, 2) == 1:
				best = cand
				best_givens = giv
				best_dist = dist
			if best_dist == 0:
				break
		if best_givens.is_empty():
			push_error("FAILED to generate " + diff)
			continue
		print(diff, ": givens=", _count(best_givens), " target=", TARGETS[diff], " nodes=", best.get("nodes", -1), " unique=", Solver.count_solutions(best_givens, regions, 2) == 1)
		levels.append({
			"difficulty": diff,
			"region_map": regions,
			"givens": best_givens,
		})
	var data := {"region_map": regions, "levels": levels}
	var f := FileAccess.open("res://data/levels_souvenir_tmp.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
		print("WROTE res://data/levels_souvenir_tmp.json")
	else:
		push_error("cannot write tmp json")

## Доводка числа givens точно до цели: если генератор выбил меньше цели,
## цель недостижима этим проходом (вернём как есть); если больше — добиваем
## выбиванием с сохранением единственности.
func _trim_to(givens_in: Array, regions: Array, target: int, sd: int) -> Array:
	var givens: Array = givens_in.duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31 + 7
	while _count(givens) > target:
		var positions: Array = []
		for r in 9:
			for c in 9:
				if int(givens[r][c]) != 0:
					positions.append(Vector2i(r, c))
		if positions.is_empty():
			break
		for i in range(positions.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: Vector2i = positions[i] as Vector2i
			positions[i] = positions[j]
			positions[j] = tmp
		var progressed: bool = false
		for p in positions:
			if _count(givens) <= target:
				break
			var pos: Vector2i = p as Vector2i
			var backup: int = int(givens[pos.x][pos.y])
			if backup == 0:
				continue
			givens[pos.x][pos.y] = 0
			if Solver.unique_capped(givens, regions, Generator.NODE_CAP):
				progressed = true
			else:
				givens[pos.x][pos.y] = backup
		if not progressed:
			break
	return givens

func _count(g: Array) -> int:
	var n: int = 0
	for row in g:
		for v in row:
			if int(v) != 0:
				n += 1
	return n
