extends Node
## Временный тест: прогоняет 8 видов уровней и печатает результат в консоль.
## Как запустить: создай пустую сцену, добавь один Node, повесь этот скрипт, F6.
## После проверки сцену можно удалить.

const CONFIGS := [
	{"n": 4, "bw": 2, "bh": 2, "jig": false},
	{"n": 4, "bw": 2, "bh": 2, "jig": true},
	{"n": 6, "bw": 2, "bh": 3, "jig": false},
	{"n": 6, "bw": 2, "bh": 3, "jig": true},
	{"n": 6, "bw": 3, "bh": 2, "jig": false},
	{"n": 6, "bw": 3, "bh": 2, "jig": true},
	{"n": 9, "bw": 3, "bh": 3, "jig": false},
	{"n": 9, "bw": 3, "bh": 3, "jig": true},
]

func _ready() -> void:
	for cfg in CONFIGS:
		_run(cfg)

func _run(cfg: Dictionary) -> void:
	var n: int = cfg["n"]
	var t0 := Time.get_ticks_msec()
	var regions := RegionsGen.make_blocks(n, cfg["bw"], cfg["bh"])
	if cfg["jig"]:
		regions = RegionsGen.make_jigsaw(regions, n, n * n * 3, 12345)
	# Проверка: каждый регион ровно n клеток и связный
	var sizes := {}
	for r in n:
		for c in n:
			sizes[regions[r][c]] = int(sizes.get(regions[r][c], 0)) + 1
	var ok_sizes := true
	for id in sizes:
		if sizes[id] != n:
			ok_sizes = false
	var ok_conn := true
	for id in sizes:
		if not RegionsGen._connected(regions, n, id):
			ok_conn = false
	# Решаемость: пустые givens → любое решение, проверяем валидность
	var givens := []
	for r in n:
		var row := []
		for c in n:
			row.append(0)
		givens.append(row)
	var sol := Solver.solve(givens, regions)
	var ok_solve := (not sol.is_empty()) and Rules.is_valid(sol, regions)
	var ms := Time.get_ticks_msec() - t0
	print("=== %dx%d %s jigsaw=%s ===  размеры=%s связность=%s решение=%s  %d мс" % [
		n, n, str(cfg["bw"]) + "x" + str(cfg["bh"]), str(cfg["jig"]),
		str(ok_sizes), str(ok_conn), str(ok_solve), ms])
	_print_map(regions)

func _print_map(regions: Array) -> void:
	for row in regions:
		var line := ""
		for v in row:
			line += str(v) + " "
		print("  " + line)
