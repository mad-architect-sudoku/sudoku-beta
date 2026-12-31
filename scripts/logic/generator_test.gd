extends Node

func _ready() -> void:
	print("=== Генератор: Акт 0, Легко ===")
	var lv := Levels.generate_level(0, "easy")
	print("givens:")
	for row in lv["givens"]:
		print("  ", row)
	var cnt := Solver.count_solutions(lv["givens"], lv["region_map"], 2)
	print("решений: %d" % cnt)
