extends RefCounted
## Тестовые уровни: генерация + кэш в user://, чтобы повторные запуски были мгновенными.

const TEST_CACHE := "user://test_levels_cache.json"

var board: Control

func _init(p_board: Control) -> void:
	board = p_board

## Загрузить тестовый уровень из кэша или сгенерировать и закэшировать.
func get_level(cfg: Dictionary) -> Dictionary:
	var key: String = "%d_%d_%d_%s" % [cfg["n"], cfg["bw"], cfg["bh"], str(cfg["jig"])]
	var cache := {}
	if FileAccess.file_exists(TEST_CACHE):
		var f := FileAccess.open(TEST_CACHE, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				cache = parsed
	if cache.has(key):
		return cache[key]
	var lvl := _make(cfg)
	cache[key] = lvl
	var fw := FileAccess.open(TEST_CACHE, FileAccess.WRITE)
	if fw != null:
		fw.store_string(JSON.stringify(cache))
	return lvl

## Сгенерировать уровень: регионы + решение + ~40% givens.
func _make(cfg: Dictionary) -> Dictionary:
	var n: int = cfg["n"]
	var regs := RegionsGen.make_blocks(n, cfg["bw"], cfg["bh"])
	if cfg["jig"]:
		regs = RegionsGen.make_jigsaw(regs, n, n * n * 3, 12345)
	var zeros := []
	for r in n:
		var row := []
		for c in n:
			row.append(0)
		zeros.append(row)
	var sol := Solver.solve(zeros, regs)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var givens := []
	for r in n:
		var row := []
		for c in n:
			row.append(sol[r][c] if rng.randf() < 0.4 else 0)
		givens.append(row)
	return {"size": n, "region_map": regs, "givens": givens}
