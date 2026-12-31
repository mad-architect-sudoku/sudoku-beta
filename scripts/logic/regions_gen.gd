class_name RegionsGen
extends RefCounted
## Генерация карт регионов для судоку любых размеров.
## Регион = метка id в клетке, форма не важна, поэтому эти карты
## одинаково хорошо работают и в Rules, и в Solver, и в визуале.

## Прямоугольная разбивка n×n на блоки bw×bh (bw — ширина, bh — высота).
## Примеры: 4×4 → (2,2); 6×6 → (2,3) или (3,2); 9×9 → (3,3).
static func make_blocks(n: int, bw: int, bh: int) -> Array:
	var regions := []
	var bpr: int = n / bw  # сколько блоков по горизонтали
	for r in n:
		var row := []
		for c in n:
			var br: int = r / bh
			var bc: int = c / bw
			row.append(br * bpr + bc)
		regions.append(row)
	return regions

## Jigsaw: извиваем границы прямоугольной разбивки, сохраняя размеры регионов.
## Механизм — перенос с компенсацией из двух шагов + компактные повороты:
##   шаг 1: регион A отдаёт одну свою клетку соседнему региону B;
##   шаг 2: регион B отдаёт одну свою клетку региону A в другом месте.
## После обоих шагов размеры восстановлены (по n клеток), формы изменились.
## Дополнительно (compact=true): серия «поворотов» 2x2 — меняем местами две
## диагональные клетки ([A B; B A] -> [B A; A B]) с проверкой связности обоих
## регионов. Повороты дают более компактные, «жирные» формы вместо змеек.
## Каждый шаг принимается только если ОБА региона остались связными,
## иначе делается откат. k — число попыток пар шагов, sweeps — число поворотов.
static func make_jigsaw(regions: Array, n: int, k: int, seed: int = 0, compact: bool = true) -> Array:
	var rng := RandomNumberGenerator.new()
	if seed != 0:
		rng.seed = seed
	else:
		rng.randomize()
	var res := _copy(regions)
	for _attempt in k:
		# --- шаг 1: A отдаёт клетку соседу B ---
		var r1: int = rng.randi_range(0, n - 1)
		var c1: int = rng.randi_range(0, n - 1)
		var id_a: int = res[r1][c1]
		var q1: Vector2i = _random_other_neighbor_pos(res, n, r1, c1, rng)
		if q1.x < 0:
			continue
		var id_b: int = res[q1.x][q1.y]
		res[r1][c1] = id_b
		if not (_connected(res, n, id_a) and _connected(res, n, id_b)):
			res[r1][c1] = id_a
			continue
		# --- шаг 2: B отдаёт клетку соседу A (компенсация размера) ---
		var cells_b := _cells_of(res, n, id_b)
		var done := false
		for _t in 8:
			if cells_b.is_empty():
				break
			var pick: Vector2i = cells_b[rng.randi_range(0, cells_b.size() - 1)]
			var q2: Vector2i = _neighbor_with_id(res, n, pick.x, pick.y, id_a)
			if q2.x < 0:
				continue
			res[pick.x][pick.y] = id_a
			if _connected(res, n, id_a) and _connected(res, n, id_b):
				done = true
				break
			res[pick.x][pick.y] = id_b
		if not done:
			res[r1][c1] = id_a  # откат шага 1
	if compact:
		var sweeps: int = k / 2
		for _s in sweeps:
			_turn(res, n, rng)
	return res

## Компактный поворот 2x2: [A B; B A] -> [B A; A B] (и наоборот).
## Меняет форму границ без изменения размеров; откат, если регион распадается.
static func _turn(res: Array, n: int, rng: RandomNumberGenerator) -> void:
	if n < 2:
		return
	var r: int = rng.randi_range(0, n - 2)
	var c: int = rng.randi_range(0, n - 2)
	var a: int = int(res[r][c])
	var b: int = int(res[r][c + 1])
	var cc: int = int(res[r + 1][c])
	var d: int = int(res[r + 1][c + 1])
	# Нужная конфигурация: две диагонали одного региона и две другого (a==d, b==cc, a!=b).
	if not (a == d and b == cc and a != b):
		return
	res[r][c] = b
	res[r][c + 1] = a
	res[r + 1][c] = d
	res[r + 1][c + 1] = cc
	if not (_connected(res, n, a) and _connected(res, n, b)):
		res[r][c] = a
		res[r][c + 1] = b
		res[r + 1][c] = cc
		res[r + 1][c + 1] = d

## Случайный сосед клетки (r,c) с другим id региона; (-1,-1) если такого нет.
static func _random_other_neighbor_pos(regions: Array, n: int, r: int, c: int, rng: RandomNumberGenerator) -> Vector2i:
	var mine: int = regions[r][c]
	var opts := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = Vector2i(r, c) + d
		if q.x >= 0 and q.x < n and q.y >= 0 and q.y < n and regions[q.x][q.y] != mine:
			opts.append(q)
	if opts.is_empty():
		return Vector2i(-1, -1)
	return opts[rng.randi_range(0, opts.size() - 1)]

## Случайный сосед клетки (r,c) с заданным id; (-1,-1) если такого нет.
static func _neighbor_with_id(regions: Array, n: int, r: int, c: int, want: int) -> Vector2i:
	var opts := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = Vector2i(r, c) + d
		if q.x >= 0 and q.x < n and q.y >= 0 and q.y < n and regions[q.x][q.y] == want:
			opts.append(q)
	if opts.is_empty():
		return Vector2i(-1, -1)
	return opts[0]

## Список координат всех клеток региона rid.
static func _cells_of(regions: Array, n: int, rid: int) -> Array:
	var out := []
	for r in n:
		for c in n:
			if regions[r][c] == rid:
				out.append(Vector2i(r, c))
	return out

## Проверка связности региона rid: BFS по его клеткам.
static func _connected(regions: Array, n: int, rid: int) -> bool:
	var total := 0
	var start := Vector2i(-1, -1)
	for r in n:
		for c in n:
			if regions[r][c] == rid:
				total += 1
				if start.x == -1:
					start = Vector2i(r, c)
	if total == 0:
		return true
	var seen := {}
	var stack := [start]
	seen[start] = true
	var count := 0
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		count += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.x < n and q.y >= 0 and q.y < n \
				and not seen.has(q) and regions[q.x][q.y] == rid:
				seen[q] = true
				stack.append(q)
	return count == total

## Глубокая копия карты регионов.
static func _copy(regions: Array) -> Array:
	var res := []
	for row in regions:
		res.append(row.duplicate())
	return res
