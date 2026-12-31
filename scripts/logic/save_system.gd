extends Node
## Сохранение: монеты, пройденные уровни, звёзды, снимки партий,
## дейлик и настройки (sfx / music / master).

signal setting_changed(key: String, value: Variant)

const SAVE_PATH := "user://save.cfg"
var _cfg := ConfigFile.new()

func _ready() -> void:
	_cfg.load(SAVE_PATH)
	# миграция старого ключа sound в sfx
	if _cfg.has_section_key("settings", "sound") and not _cfg.has_section_key("settings", "sfx"):
		_cfg.set_value("settings", "sfx", _cfg.get_value("settings", "sound", true))
	# миграция старого mute-файла аудиомодуля в мастер-ключ
	if not _cfg.has_section_key("settings", "master") and FileAccess.file_exists("user://sudoku_mute.cfg"):
		var f := FileAccess.open("user://sudoku_mute.cfg", FileAccess.READ)
		if f != null:
			_cfg.set_value("settings", "master", f.get_as_text().strip_edges() != "1")

func _save() -> void:
	_cfg.save(SAVE_PATH)

func _key(act: int, idx: int) -> String:
	return "act_%d_level_%d" % [act, idx]

# --- Монеты ---
## Баланс показываем как есть; внутри разделяем остаток заработанных монет
## и остаток купленных. Сброс прогресса оставляет только купленный остаток
## (потраченные купленные монеты не возвращаются — как в настоящем магазине).
func get_coins() -> int:
	return int(_cfg.get_value("progress", "coins", _default_coins()))

func _default_coins() -> int:
	return maxi(100, get_purchased_coins())

## Остаток заработанных монет внутри баланса: баланс − купленный остаток.
func get_earned_carry() -> int:
	return maxi(0, get_coins() - get_purchased_coins())

func set_coins(value: int) -> void:
	## Покупная копилка — остаток, а не «куплено за всё время»: трата сначала
	## гасит заработанные монеты; купленный остаток уменьшается только сверх
	## них. Так копилка всегда совпадает с формулировкой «купленные
	## и не потраченные монеты» и сброс не возвращает потраченное.
	var carry: int = get_earned_carry()
	var purchased: int = get_purchased_coins()
	var delta: int = value - get_coins()
	if delta < 0 and -delta > carry:
		purchased = maxi(0, purchased - (-delta - carry))
	_cfg.set_value("premium", "purchased_coins", purchased)
	_cfg.set_value("progress", "coins", value)
	_save()

# --- Пройденные уровни ---
func is_level_completed(act: int, idx: int) -> bool:
	return _cfg.get_value("completed", _key(act, idx), false)

func mark_level_completed(act: int, idx: int) -> void:
	_cfg.set_value("completed", _key(act, idx), true)
	print("СОХРАНЕНО: уровень %d/%d пройден" % [act, idx])
	_save()

# --- Звёзды (хранится лучший результат) ---
func get_stars(act: int, idx: int) -> int:
	return _cfg.get_value("stars", _key(act, idx), 0)

func set_stars(act: int, idx: int, stars: int) -> void:
	if stars > get_stars(act, idx):
		_cfg.set_value("stars", _key(act, idx), stars)
		_save()

func get_total_stars(act: int = -1) -> int:
	if not _cfg.has_section("stars"):
		return 0
	var total := 0
	var prefix := "" if act < 0 else ("act_%d_" % act)
	for key in _cfg.get_section_keys("stars"):
		if prefix == "" or str(key).begins_with(prefix):
			total += int(_cfg.get_value("stars", key, 0))
	return total

# --- Снимки незакрытых партий ---
func has_snapshot(act: int, idx: int) -> bool:
	return _cfg.has_section_key("snapshots", _key(act, idx))

func save_snapshot(act: int, idx: int, data: Dictionary) -> void:
	_cfg.set_value("snapshots", _key(act, idx), data)
	_save()

func load_snapshot(act: int, idx: int) -> Dictionary:
	var v: Variant = _cfg.get_value("snapshots", _key(act, idx), {})
	return v.duplicate(true) if v is Dictionary else {}

func clear_snapshot(act: int, idx: int) -> void:
	if _cfg.has_section_key("snapshots", _key(act, idx)):
		_cfg.erase_section_key("snapshots", _key(act, idx))
		_save()

# --- Премиум ---
# Покупной статус: НЕ сбрасывается вместе с прогрессом (как на скриншоте прототипа).
# Флаг пишет стор при успешной покупке; здесь — только чтение/запись/восстановление.
func is_premium() -> bool:
	if bool(_cfg.get_value("premium", "dev_off", false)):
		return false
	return bool(_cfg.get_value("premium", "owned", false))

## DEV: ручное отключение премиума в настройках (рядом со звуками).
## Покупку не стирает: вернётся, когда флаг снимут.
func set_premium_dev_off(val: bool) -> void:
	_cfg.set_value("premium", "dev_off", val)
	_save()
	setting_changed.emit("premium", is_premium())

func is_premium_dev_off() -> bool:
	return bool(_cfg.get_value("premium", "dev_off", false))

func set_premium(val: bool) -> void:
	_cfg.set_value("premium", "owned", val)
	_save()
	setting_changed.emit("premium", val)

## Остаток купленных за реальные деньги монет: переживает сброс, а потраченные
## монеты не возвращаются (копилку ведёт set_coins: трата сначала гасит
## заработанные). Формулировка в диалоге: «купленные и не потраченные монеты».
func get_purchased_coins() -> int:
	return int(_cfg.get_value("premium", "purchased_coins", 0))

func add_purchased_coins(coins: int) -> void:
	_cfg.set_value("premium", "purchased_coins", get_purchased_coins() + coins)
	_save()

# --- Дейлик ---
func today_key() -> String:
	return Time.get_date_string_from_system()

func is_daily_done() -> bool:
	return _cfg.get_value("daily", "date", "") == today_key()

func mark_daily_done() -> void:
	_cfg.set_value("daily", "date", today_key())
	_save()

func daily_seed() -> int:
	return today_key().hash()

# --- Кампания: seed выбора варианта уровня из пулов ---
## seed пишется один раз и переживает перезапуски; вариант для пары
## (тема, сложность) считается из seed детерминированно (см. Levels), поэтому
## внутри одной кампании расстановка стабильна. Сброс прогресса кидает seed
## заново (и стирает снимки) — после сброса темы те же, расстановки другие.
## CONTENT_VERSION бампается, когда состав пулов меняется в обновлении игры.
const CONTENT_VERSION := 1

func get_campaign_seed() -> int:
	var v: int = int(_cfg.get_value("campaign", "seed", 0))
	if v == 0:
		v = randi()
		_cfg.set_value("campaign", "seed", v)
		_cfg.set_value("campaign", "content_version", CONTENT_VERSION)
		_save()
	return v

func get_content_version() -> int:
	return int(_cfg.get_value("campaign", "content_version", CONTENT_VERSION))

func set_campaign_seed(v: int) -> void:
	_cfg.set_value("campaign", "seed", v)
	_cfg.set_value("campaign", "content_version", CONTENT_VERSION)
	_save()

# --- Настройки ---
func get_setting(key: String, def: bool) -> bool:
	return _cfg.get_value("settings", key, def)

func set_setting(key: String, val: bool) -> void:
	_cfg.set_value("settings", key, val)
	_save()
	setting_changed.emit(key, val)

## Строковые настройки (напр. язык "lang"): тот же сигнал setting_changed.
func get_setting_str(key: String, def: String) -> String:
	return str(_cfg.get_value("settings", key, def))

func set_setting_str(key: String, val: String) -> void:
	_cfg.set_value("settings", key, val)
	_save()
	setting_changed.emit(key, val)

## Звуки слышны, только если мастер включён и звуки включены.
func sfx_on() -> bool:
	return get_setting("master", true) and get_setting("sfx", true)

## Задел под музыку: будущий плеер проверяет только это.
func music_on() -> bool:
	return get_setting("master", true) and get_setting("music", true)

func reset_progress() -> void:
	## Язык и настройки — не прогресс; премиум и купленные монеты — покупки:
## сброс их не трогает (как в диалоге сброса из прототипа).
	var lang: String = get_setting_str("lang", "")
	var settings_copy: Dictionary = {}
	if _cfg.has_section("settings"):
		for k in _cfg.get_section_keys("settings"):
			var ks := str(k)
			# Онбординг, подводки тем и объяснение фигурных комнат — часть
			# прохождения, а не настроек: после сброса показываются снова.
			if ks == "onboarding_done" or ks == "jigsaw_intro_seen" or ks.begins_with("theme_intro_"):
				continue
			settings_copy[ks] = _cfg.get_value("settings", k)
	var premium_owned: bool = is_premium()
	var purchased: int = get_purchased_coins()
	_cfg.clear()
	for k in settings_copy:
		_cfg.set_value("settings", str(k), settings_copy[k])
	if lang != "" and not settings_copy.has("lang"):
		_cfg.set_value("settings", "lang", lang)
	_cfg.set_value("premium", "owned", premium_owned)
	_cfg.set_value("premium", "purchased_coins", purchased)
	## Баланс после сброса: стартовые 100, но не меньше купленной копилки.
	_cfg.set_value("progress", "coins", maxi(100, purchased))
	## Новая кампания после сброса: другой seed — другие расстановки уровней
	## из пулов вариантов (снимки уже стёрты clear() выше).
	_cfg.set_value("campaign", "seed", randi())
	_cfg.set_value("campaign", "content_version", CONTENT_VERSION)
	_save()
