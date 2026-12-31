class_name Generator
extends RefCounted
## Генератор уровней: случайное полное решение + выбивание клеток с сохранением
## единственности решения. Дополнительно: диапазоны givens по размерам, сид-retry,
## скоринг сложности (узлы поиска солвера) и отбор лучшего варианта из пачки.
##
## generate(size, regions, difficulty, seed=0) -> givens
## generate_scored(size, regions, difficulty, seed) -> {"givens", "grade", "nodes", "seed"}
## generate_best(size, regions, difficulty, base_seed, tries=5) -> лучший по grade
##
## grade: число givens (меньше — сложнее); nodes: узлы поиска для доказательства
## единственности (больше — сложнее/ближе к перебору).

const DIFFICULTY := {
	"easy": 0.5,
	"medium": 0.4,
	"hard": 0.3,
}

## Диапазоны givens [min, max] по размеру и сложности (калибровка под casual-игру).
const TARGETS := {
	4: {"easy": [7, 9], "medium": [6, 7], "hard": [5, 6]},
	6: {"easy": [16, 19], "medium": [13, 15], "hard": [10, 12]},
	9: {"easy": [38, 44], "medium": [30, 35], "hard": [24, 28]},
}

## Кап узлов солвера на одну проверку при выбивании (9x9 jigsaw может быть тяжёлым).
const NODE_CAP := 300000

static func generate(size: int, regions: Array, difficulty: String = "easy", sd: int = 0) -> Array:
	var r: Dictionary = generate_scored(size, regions, difficulty, sd)
	return r.get("givens", []) as Array

static func generate_scored(size: int, regions: Array, difficulty: String = "easy", sd: int = 0) -> Dictionary:
	var use_seed: int = sd
	if use_seed == 0:
		use_seed = randi()
	var solution: Array = _solve_random(size, regions, _mix_seed(use_seed, 1))
	if solution.is_empty():
		push_error("Генератор: нет решения для пустой доски")
		return {"givens": [], "grade": -1, "nodes": 0, "seed": use_seed}
	var givens: Array = solution.duplicate(true)
	var target: int = _target_givens(size, difficulty)
	var filled: int = size * size
	var rng := RandomNumberGenerator.new()
	rng.seed = _mix_seed(use_seed, 2)
	# Два прохода: после первого прохода некоторые клетки, которые «нельзя было
	# убрать раньше», иногда становятся убираемыми после соседних удалений.
	for _pass in 2:
		if filled <= target:
			break
		var positions: Array = _shuffled_positions(size, rng)
		for pos in positions:
			if filled <= target:
				break
			var r: int = pos / size
			var c: int = pos % size
			var backup: int = int(givens[r][c])
			if backup == 0:
				continue
			givens[r][c] = 0
			if Solver.unique_capped(givens, regions, NODE_CAP):
				filled -= 1
			else:
				givens[r][c] = backup
	var nodes: int = Solver.score(givens, regions, NODE_CAP)
	return {"givens": givens, "grade": filled, "nodes": nodes, "seed": use_seed}

## Сгенерировать tries вариантов и вернуть лучший: сначала по попаданию в диапазон
## givens, затем по числу узлов (для hard — больше узлов = интереснее; но если
## nodes == 0 (не доказано за кап), такой вариант не годится).
static func generate_best(size: int, regions: Array, difficulty: String, base_seed: int, tries: int = 5) -> Dictionary:
	var best: Dictionary = {}
	var best_rank: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = base_seed
	for i in tries:
		var sd: int = rng.randi()
		var cand: Dictionary = generate_scored(size, regions, difficulty, sd)
		if (cand.get("givens", []) as Array).is_empty():
			continue
		var rank: Array = _rank(cand, size, difficulty)
		if best.is_empty() or _rank_better(rank, best_rank):
			best = cand
			best_rank = rank
		# Идеальный вариант: попал в диапазон и доказана единственность.
		if int(rank[0]) == 0 and int(cand.get("nodes", 0)) > 0:
			break
	return best

static func _rank(cand: Dictionary, size: int, difficulty: String) -> Array:
	var grade: int = int(cand.get("grade", -1))
	var nodes: int = int(cand.get("nodes", 0))
	var tgt: Array = (TARGETS.get(size, {}) as Dictionary).get(difficulty, [0, size * size]) as Array
	var lo: int = int(tgt[0])
	var hi: int = int(tgt[1])
	var in_range: int = 0 if grade >= lo and grade <= hi else 1
	var dist: int = 0
	if grade < lo:
		dist = lo - grade
	elif grade > hi:
		dist = grade - hi
	# Меньше = лучше. combined: в диапазоне важнее всего, потом доказанность,
	# потом близость к границе диапазона, потом узлы (hard предпочитает больше узлов).
	return [in_range, 0 if nodes > 0 else 1, dist, -nodes if difficulty == "hard" else nodes]

static func _rank_better(a: Array, b: Array) -> bool:
	if a.is_empty():
		return false
	if b.is_empty():
		return true
	for i in mini(a.size(), b.size()):
		if int(a[i]) != int(b[i]):
			return int(a[i]) < int(b[i])
	return a.size() < b.size()

## Стабильное перемешивание seed (не зависит от порядка вызовов и глобального RNG).
static func _mix_seed(sd: int, salt: int) -> int:
	var x: int = (sd * 2654435761 + salt * 40503) & 0x7fffffff
	x ^= x >> 16
	x = (x * 2246822519) & 0x7fffffff
	x ^= x >> 13
	return x + 1

static func _target_givens(size: int, difficulty: String) -> int:
	var tgt: Dictionary = TARGETS.get(size, {}) as Dictionary
	if tgt.has(difficulty):
		var arr: Array = tgt[difficulty] as Array
		var mid: int = int((int(arr[0]) + int(arr[1])) / 2)
		return mid
	return int(size * size * float(DIFFICULTY.get(difficulty, 0.5)))

static func _solve_random(size: int, regions: Array, sd: int) -> Array:
	var empty: Array = []
	for r in size:
		var row: Array = []
		for c in size:
			row.append(0)
		empty.append(row)
	return Solver.solve(empty, regions, sd)

static func _shuffled_positions(size: int, rng: RandomNumberGenerator) -> Array:
	var positions: Array = []
	for i in size * size:
		positions.append(i)
	# shuffle() использует глобальный RNG; для детерминизма при заданном seed
	# перемешиваем Fisher-Yates через наш rng.
	for i in range(positions.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = positions[i]
		positions[i] = positions[j]
		positions[j] = tmp
	return positions
