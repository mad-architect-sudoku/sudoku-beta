extends Node
## Синглтон: хранит текущий режим и параметры уровня для доски.
enum Mode { STORY, FREE, DAILY, TEST }

var mode: int = Mode.STORY
var act: int = 0
var level_idx: int = 0
var difficulty: String = "easy"
var coins: int = 135  # стартовое значение, потом заменим на сохранённое
var test_cfg: Dictionary = {}  # конфиг тестового уровня {n, bw, bh, jig}
var came_from_map: bool = false
var map_tab: int = 0  # вкладка карты жизни (отдельно от act текущего уровня)

func start_story(a: int, idx: int) -> void:
	mode = Mode.STORY
	act = a
	map_tab = a
	level_idx = idx

func start_free(diff: String = "easy") -> void:
	mode = Mode.FREE
	difficulty = diff

func start_daily() -> void:
	mode = Mode.DAILY
	difficulty = "hard"  # дейлик всегда сложный

## Акт открыт, если он нулевой или набрано достаточно звёзд Акта 0 —
## то же правило, что карта использует для блокировки вкладок.
func act_unlocked(a: int) -> bool:
	if a <= 0:
		return true
	if a >= Levels.act_count():
		return false
	# DEV-ВРЕМЕННО: все загруженные акты открыты (карта тоже в dev-режиме).
	# Убрать вместе с DEV_UNLOCK_ALL в scenes/map.gd перед релизом.
	return true
