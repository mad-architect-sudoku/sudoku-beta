class_name Loc
extends RefCounted
## Локализация: строки из data/lang/<lang>.json, текущий язык — из
## SaveSystem (ключ "lang", по умолчанию "ru").
## Имя t, а не tr: tr — встроенный метод Object, статику с таким именем
## Godot не резолвит из других скриптов.
## При смене языка SaveSystem эмитит setting_changed("lang", ...) —
## экраны слушают его и перерисовывают подписи (см. SettingsUi._on_setting_changed).

const VALID: Array[String] = ["ru", "en"]
const DEFAULT_LANG := "ru"

static var _cache: Dictionary = {}
static var _current: String = ""

static func lang() -> String:
	if _current == "":
		var saved: String = SaveSystem.get_setting_str("lang", DEFAULT_LANG)
		_current = saved if saved in VALID else DEFAULT_LANG
	return _current

static func set_lang(code: String) -> void:
	if code not in VALID:
		code = DEFAULT_LANG
	if code == lang():
		return
	_current = code
	_cache = {}
	SaveSystem.set_setting_str("lang", code)

static func next_lang() -> String:
	var idx: int = VALID.find(lang())
	if idx < 0:
		idx = 0
	return VALID[(idx + 1) % VALID.size()]

static func available_langs() -> Array:
	return VALID.duplicate()

static func _read_lang(code: String) -> Dictionary:
	var p := "res://data/lang/%s.json" % code
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var d: Variant = JSON.parse_string(txt.trim_prefix("﻿").strip_edges())
	return d if d is Dictionary else {}

static func _load() -> void:
	if not _cache.is_empty():
		return
	_cache = _read_lang(lang())
	if _cache.is_empty() and lang() != DEFAULT_LANG:
		_cache = _read_lang(DEFAULT_LANG)

static func t(key: String) -> String:
	_load()
	if _cache.has(key):
		return str(_cache[key])
	if lang() != DEFAULT_LANG:
		var fb: Dictionary = _read_lang(DEFAULT_LANG)
		if fb.has(key):
			return str(fb[key])
	return key

static func tf(key: String, args: Array) -> String:
	return t(key) % args
