extends Node
## Временный автолоад-тест: прогоняет решатель по всем уровням всех актов.

func _ready() -> void:
	print("=== LOGIC TEST START ===")
	var errors := 0
	for act in Levels.act_count():
		var tc := Levels.theme_count(act)
		print("--- Акт %d: %d тем ---" % [act, tc])
		for ti in tc:
			var tname := Levels.get_theme_name(act, ti)
			for di in 3:
				var lv := Levels.get_level(act, ti, di)
				if lv.is_empty():
					errors += 1
					continue
				var diff_names := ["easy", "medium", "hard"]
				var dname: String = diff_names[di]
				var givens := _ints(lv["givens"])
				var regions := _ints(lv["region_map"])
				var cnt := Solver.count_solutions(givens, regions, 2)
				var status := "OK" if cnt == 1 else "FAIL(%d)" % cnt
				if cnt != 1:
					errors += 1
				print("  Тема '%s' [%s]: решений=%d %s" % [tname, dname, cnt, status])
	print("=== LOGIC TEST END: ошибок %d ===" % errors)

func _ints(a: Array) -> Array:
	return a.map(func(row): return row.map(func(x): return int(x)))
