class_name Cfg
extends RefCounted
## Единая точка чтения данных: экономика из data/config.json,
## имена предметов из data/catalog.json. Код больше не хранит числа/имена.

static var _cfg: Dictionary = {}
static var _cat: Dictionary = {}

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var t := f.get_as_text()
	f.close()
	t = t.trim_prefix("﻿").strip_edges()
	if t.is_empty():
		return {}
	var p: Variant = JSON.parse_string(t)
	return p if p is Dictionary else {}

static func _load() -> void:
	if _cfg.is_empty():
		_cfg = _read("res://data/config.json")
	if _cat.is_empty():
		_cat = _read("res://data/catalog.json")

static func economy() -> Dictionary:
	_load()
	return _cfg.get("economy", {}) as Dictionary

static func hint_cost() -> int:
	return int(economy().get("hint_cost", 25))

static func daily_reward() -> int:
	return int(economy().get("daily_reward", 50))

static func star_gate() -> int:
	return int(economy().get("star_gate", 36))

static func reward(diff: String) -> int:
	return int((economy().get("rewards", {}) as Dictionary).get(diff, 15))

static func star_bonus(n: int) -> int:
	return int((economy().get("star_bonus", {}) as Dictionary).get(str(n), 0))

static func item_name(id: String) -> String:
	_load()
	var e: Variant = (_cat.get("items", {}) as Dictionary).get(id, {})
	if e is Dictionary:
		var d: Dictionary = e as Dictionary
		var code: String = Loc.lang()
		if d.has(code):
			return str(d[code])
		return str(d.get("ru", id))
	return id
