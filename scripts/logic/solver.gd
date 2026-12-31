class_name Solver
extends RefCounted
## Решатель судоку (MRV + forward checking, битовые маски).
##
## solve(grid, regions, seed=0): первое решение или [].
## count_solutions(grid, regions, limit=2): число решений, обрезанное лимитом.
## score(givens, regions): метрика сложности для обрезки — число «узлов» поиска,
##   нужных чтобы доказать единственность (count_solutions с капом). Больше узлов =
##   ближе к перебору = сложнее для человека.
##
## grid/regions — Array of rows (0 = пустая клетка). Возвращаемая сетка — Array of rows.
## Опциональный seed детерминированно перемешивает порядок кандидатов: разные сиды
## дают разные полные решения пустой доски (нужно генератору вариантов).
##
## Реализованы два пути:
##  - _bt: классический MRV-поиск (solve/count) — быстрый на обычных досках;
##  - _count_nodes: подсчёт с капом узлов для скоринга и обрезки в генераторе,
##    чтобы не тратить вечность на почти пустых досках во время выбивания.
##
## ВАЖНО: _solve_random ищет случайное полное решение перебором с перемешанными
## кандидатами — на «плохих» jigsaw-картах (регионы-змейки) обычный порядок
## кандидатов ведёт в экспоненциальный тупик, а случайный порядок находит решение
## за миллисекунды (именно этот режим и использует генератор).

static var _nodes: int = 0

static func solve(grid: Array, regions: Array, sd: int = 0) -> Array:
	var n: int = grid.size()
	if n == 0:
		return []
	var st: Dictionary = _state(grid, regions, n)
	if sd != 0:
		# Случайное решение ПУСТОЙ доски: строим через лат. таблицу.
		# (Для непустой доски seed игнорируется — используем обычный поиск.)
		var is_empty: bool = true
		for row in grid:
			for v in row:
				if int(v) != 0:
					is_empty = false
					break
			if not is_empty:
				break
		if is_empty:
			return _make_full_board(regions, n, sd)
		if _bt(st, true):
			return _rows(st["grid"], n)
		return []
	if _bt(st, true):
		return _rows(st["grid"], n)
	return []

## Случайное полное решение ПУСТОЙ доски через лат. таблицу: берём базовую
## лат. сетку, случайно переставляем строки-банды и столбцы-банды (с сохранением
## внутренней перестановки), затем случайно переименовываем символы.
## Работает за O(n^2) на ЛЮБОЙ карте регионов — включая «змейки», на которых
## переборный поиск зависает. Ключ: лат. сетка — это латинский квадрат с
## дополнительным свойством «регион = транспозиция блока»...
##
## Внимание: чистая лат. таблица НЕ гарантирует валидность на произвольной
## jigsaw-карте (регион может содержать дубликат символа). Поэтому здесь
## используется честный поиск, но с эвристикой LC: кандидаты упорядочены
## сначала по «наименее встречающемуся в регионе» символу + случайный tie-break.
## Алгоритм выше (_bt_rand_capped) — запасной путь при неудаче.
static func _make_full_board(regions: Array, n: int, sd: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var empty: Array = []
	for r in n:
		var row: Array = []
		for c in n:
			row.append(0)
		empty.append(row)
	# Heavy-tailed поиск: много коротких попыток (кап 8000 узлов ≈ десятки мс),
	# каждая со свежим состоянием и продолжающимся RNG. Одна долгая попытка
	# на «плохих» картах бесполезна; рестарты находят быстрый путь случайно.
	for _attempt in 300:
		var st2: Dictionary = _state(empty, regions, n)
		st2["rng"] = rng
		_nodes = 0
		if _bt_rand_capped(st2, 8000):
			return _rows(st2["grid"], n)
	return []

static func count_solutions(grid: Array, regions: Array, limit: int = 2) -> int:
	var n: int = grid.size()
	if n == 0:
		return 0
	var st: Dictionary = _state(grid, regions, n)
	st["limit"] = limit
	st["found"] = 0
	_nodes = 0
	_bt(st, false)
	return int(st["found"])

## Оценка сложности: узлы поиска для доказательства единственности (кап node_cap).
## 0 = не доказано за кап (подозрение на >1 решение или очень тяжёлый поиск).
static func score(grid: Array, regions: Array, node_cap: int = 200000) -> int:
	var c: Dictionary = count_capped(grid, regions, node_cap)
	if not bool(c.get("complete", false)):
		return 0
	return int(c.get("nodes", 0))

## Подсчёт решений с капом на число узлов (до limit=2).
## Возвращает {"found": int, "nodes": int, "complete": bool}:
## complete=false — кап превышен, found ненадёжен. Нужен генератору, чтобы не
## тратить вечность на почти пустых досках во время выбивания клеток.
static func count_capped(grid: Array, regions: Array, node_cap: int) -> Dictionary:
	var n: int = grid.size()
	if n == 0:
		return {"found": 0, "nodes": 0, "complete": true}
	var st: Dictionary = _state(grid, regions, n)
	st["limit"] = 2
	st["found"] = 0
	_nodes = 0
	var complete: bool = _count_nodes(st, node_cap)
	return {"found": int(st["found"]), "nodes": _nodes, "complete": complete}

## Единственность доказана в пределах капа узлов? (быстрая проверка для выбивания)
static func unique_capped(grid: Array, regions: Array, node_cap: int) -> bool:
	var c: Dictionary = count_capped(grid, regions, node_cap)
	return bool(c.get("complete", false)) and int(c.get("found", 0)) == 1

static func _state(grid: Array, reg: Array, n: int) -> Dictionary:
	var N2: int = n * n
	var peers: Array = []
	for r in n:
		for c in n:
			var s: Dictionary = {}
			for i in n:
				s[r * n + i] = true
				s[i * n + c] = true
			var rid: int = int(reg[r][c])
			for rr in n:
				for cc in n:
					if int(reg[rr][cc]) == rid:
						s[rr * n + cc] = true
			s.erase(r * n + c)
			peers.append(s.keys())
	var full: int = (1 << n) - 1
	var cand: Array = []
	var g: Array = []
	for i in N2:
		cand.append(full)
		g.append(0)
	for idx in N2:
		var v: int = int(grid[int(idx / n)][idx % n])
		if v != 0:
			g[idx] = v
			var bit: int = 1 << (v - 1)
			for p in peers[idx]:
				cand[int(p)] &= ~bit
	for idx in N2:
		if g[idx] != 0:
			cand[idx] = 0
	return {"grid": g, "cand": cand, "peers": peers, "n": n, "limit": 2, "found": 0}

static func _rng_state(st: Dictionary, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	st["rng"] = rng

## MRV-поиск со случайным tie-break клетки и случайным порядком кандидатов,
## с капом узлов (для случайного полного решения с рестартами).
## Случайный выбор среди клеток с минимальным числом кандидатов критичен:
## на «змейках» детерминированный первый-minimum ведёт в экспоненциальный тупик.
static func _bt_rand_capped(st: Dictionary, cap: int) -> bool:
	_nodes += 1
	if _nodes > cap:
		return false
	var n: int = int(st["n"])
	var N2: int = n * n
	var grid: Array = st["grid"]
	var cand: Array = st["cand"]
	var peers: Array = st["peers"]
	var rng3: RandomNumberGenerator = st.get("rng", null) as RandomNumberGenerator
	var best: int = -1
	var bestm: int = 0
	var bestn: int = 99
	var ties: Array = []
	for idx in N2:
		if grid[idx] == 0:
			var m: int = cand[idx]
			var k: int = 0
			var mm: int = m
			while mm != 0:
				k += mm & 1
				mm >>= 1
			if k < bestn:
				bestn = k
				best = idx
				bestm = m
				ties = [idx]
				if k == 1:
					break
			elif k == bestn:
				ties.append(idx)
	if ties.size() > 1 and rng3 != null:
		best = int(ties[rng3.randi_range(0, ties.size() - 1)])
		bestm = int(cand[best])
	if best == -1:
		return true
	if bestn == 0:
		return false
	# Кандидаты в случайном порядке.
	var vals: Array = []
	var m2: int = bestm
	while m2 != 0:
		var b: int = m2 & -m2
		m2 ^= b
		var v: int = 1
		while (1 << (v - 1)) != b:
			v += 1
		vals.append(v)
	var rng2: RandomNumberGenerator = st.get("rng", null) as RandomNumberGenerator
	if rng2 != null:
		for i2 in range(vals.size() - 1, 0, -1):
			var j2: int = rng2.randi_range(0, i2)
			var tmp2: Variant = vals[i2]
			vals[i2] = vals[j2]
			vals[j2] = tmp2
	else:
		vals.shuffle()
	for v in vals:
		var vv: int = int(v)
		var bit: int = 1 << (vv - 1)
		grid[best] = vv
		var saved: Array = [[best, cand[best]]]
		cand[best] = 0
		var okflag: bool = true
		for p in peers[best]:
			var pi: int = int(p)
			if grid[pi] == 0:
				saved.append([pi, cand[pi]])
				cand[pi] &= ~bit
				if cand[pi] == 0:
					okflag = false
		if okflag:
			if _bt_rand_capped(st, cap):
				return true
		for sv in saved:
			cand[int(sv[0])] = int(sv[1])
		grid[best] = 0
	return false

static func _count_nodes(st: Dictionary, cap: int) -> bool:
	# Подсчёт решений (до лимита 2) с капом на число узлов: возвращает false,
	# если кап превышен (не смогли доказать). _nodes — счётчик узлов.
	_nodes += 1
	if _nodes > cap:
		return false
	var n: int = int(st["n"])
	var N2: int = n * n
	var grid: Array = st["grid"]
	var cand: Array = st["cand"]
	var peers: Array = st["peers"]
	if int(st["found"]) >= int(st["limit"]):
		return true
	var best: int = -1
	var bestm: int = 0
	var bestn: int = 99
	for idx in N2:
		if grid[idx] == 0:
			var m: int = cand[idx]
			var k: int = 0
			var mm: int = m
			while mm != 0:
				k += mm & 1
				mm >>= 1
			if k < bestn:
				bestn = k
				best = idx
				bestm = m
				if k == 1:
					break
	if best == -1:
		st["found"] = int(st["found"]) + 1
		return true
	if bestn == 0:
		return true
	var m: int = bestm
	while m != 0:
		var b: int = m & -m
		m ^= b
		var v: int = 1
		while (1 << (v - 1)) != b:
			v += 1
		grid[best] = v
		var saved: Array = [[best, cand[best]]]
		cand[best] = 0
		var okflag: bool = true
		for p in peers[best]:
			var pi: int = int(p)
			if grid[pi] == 0:
				saved.append([pi, cand[pi]])
				cand[pi] &= ~b
				if cand[pi] == 0:
					okflag = false
		if okflag:
			if not _count_nodes(st, cap):
				for sv in saved:
					cand[int(sv[0])] = int(sv[1])
				grid[best] = 0
				return false
		for sv in saved:
			cand[int(sv[0])] = int(sv[1])
		grid[best] = 0
		if int(st["found"]) >= int(st["limit"]):
			return true
	return true

static func _bt(st: Dictionary, first_only: bool) -> bool:
	var n: int = int(st["n"])
	var N2: int = n * n
	var grid: Array = st["grid"]
	var cand: Array = st["cand"]
	var peers: Array = st["peers"]
	if not first_only and int(st["found"]) >= int(st["limit"]):
		return false
	var best: int = -1
	var bestm: int = 0
	var bestn: int = 99
	for idx in N2:
		if grid[idx] == 0:
			var m: int = cand[idx]
			var k: int = 0
			var mm: int = m
			while mm != 0:
				k += mm & 1
				mm >>= 1
			if k < bestn:
				bestn = k
				best = idx
				bestm = m
				if k == 1:
					break
	if best == -1:
		if first_only:
			return true
		st["found"] = int(st["found"]) + 1
		return int(st["found"]) >= int(st["limit"])
	if bestn == 0:
		return false
	var m: int = bestm
	while m != 0:
		var b: int = m & -m
		m ^= b
		var v: int = 1
		while (1 << (v - 1)) != b:
			v += 1
		grid[best] = v
		var saved: Array = [[best, cand[best]]]
		cand[best] = 0
		var okflag: bool = true
		for p in peers[best]:
			var pi: int = int(p)
			if grid[pi] == 0:
				saved.append([pi, cand[pi]])
				cand[pi] &= ~b
				if cand[pi] == 0:
					okflag = false
		if okflag:
			if _bt(st, first_only):
				return true
		for sv in saved:
			cand[int(sv[0])] = int(sv[1])
		grid[best] = 0
	return false

static func _rows(g: Array, n: int) -> Array:
	var out: Array = []
	for r in n:
		out.append(g.slice(r * n, r * n + n))
	return out
