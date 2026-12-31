extends Node
## Автолоад Levels: читает data/levels_act*.json и собирает их в единый список актов.

const PATH_PATTERN := "res://data/levels_act%d.json"
## Корень картинок предметов (legacy): res://assets/items/<тема>/<предмет>.png
## Новый единый формат (catalog.json): res://assets/art/<тема>/<тема>_<предмет>.png
const ITEM_ROOT := "res://assets/items/"
const ART_ROOT := "res://assets/art/"
## id предмета -> тема, из которой он пришёл (первая выигрывает).
var _item_theme: Dictionary = {}

var _data: Dictionary = {}
## Карта id предмета -> путь картинки. Строится при загрузке из тем актов,
## плюс авто-скан папок тем на случай новых тем без entries в acts.
var _item_paths: Dictionary = {}
## Кэш пулов вариантов: "actN/<theme_id>_<difficulty>" -> Array of variant dicts.
var _pool_cache: Dictionary = {}

func _ready() -> void:
	_data["acts"] = []
	var act_idx := 0
	
	while true:
		var path := PATH_PATTERN % act_idx
		if not FileAccess.file_exists(path):
			break
			
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			push_error("Не удалось открыть: " + path)
			break
			
		var json_text := f.get_as_text()
		f.close()
		
		var parsed: Variant = JSON.parse_string(json_text)
		if parsed is Dictionary:
			var act_data: Dictionary = parsed as Dictionary
			_data["acts"].append(act_data)
				
		act_idx += 1
		
	var total := 0
	for act in _data.get("acts", []):
		var act_dict: Dictionary = act as Dictionary
		var themes: Array = act_dict.get("themes", []) as Array
		for theme in themes:
			var theme_dict: Dictionary = theme as Dictionary
			var levels: Array = theme_dict.get("levels", []) as Array
			total += levels.size()
	print("Levels: загружено актов %d, уровней %d" % [_data.get("acts", []).size(), total])
	_build_item_paths()

## Карта id предмета -> путь картинки. Источник правды — сами папки тем
## (assets/items/<тема>/<предмет>.png) плюс список items каждой темы из актов.
## id может жить в нескольких темах — для каждого
## такого id хранятся все пути, резолвер берёт первый существующий.
func _build_item_paths() -> void:
	_item_paths.clear()
	# Скан папок тем.
	var root := DirAccess.open(ITEM_ROOT)
	if root != null:
		root.list_dir_begin()
		var tname: String = root.get_next()
		while tname != "":
			if root.current_is_dir() and not tname.begins_with("."):
				var sub := DirAccess.open(ITEM_ROOT + tname)
				if sub != null:
					sub.list_dir_begin()
					var fname: String = sub.get_next()
					while fname != "":
						if not sub.current_is_dir() and fname.ends_with(".png"):
							var iid: String = fname.trim_suffix(".png")
							_register_item(iid, ITEM_ROOT + tname + "/" + fname, tname)
						fname = sub.get_next()
					sub.list_dir_end()
			tname = root.get_next()
		root.list_dir_end()
	# Регистрация из тем актов (покрывает реюз предметов между темами).
	for act in _data.get("acts", []):
		var act_dict: Dictionary = act as Dictionary
		var themes: Array = act_dict.get("themes", []) as Array
		for theme in themes:
			var theme_dict: Dictionary = theme as Dictionary
			var tid: String = str(theme_dict.get("id", ""))
			if tid == "":
				continue
			for it in theme_dict.get("items", []) as Array:
				_item_theme[str(it)] = tid
				_register_item(str(it), ITEM_ROOT + tid + "/" + str(it) + ".png", tid)

func _register_item(item_id: String, path: String, theme_id: String = "") -> void:
	if theme_id != "" and not _item_theme.has(item_id):
		_item_theme[item_id] = theme_id
	if not _item_paths.has(item_id):
		_item_paths[item_id] = []
	(_item_paths[item_id] as Array).append(path)

## Путь картинки предмета по id. Приоритет:
## 1) новый единый формат res://assets/art/<тема>/<тема>_<предмет>.png;
## 2) зарегистрированные пути (скан assets/items/<тема>/);
## 3) плоский fallback assets/items/<id>.png.
func item_path(item_id: String) -> String:
	var art: String = art_path(item_id)
	if ResourceLoader.exists(art):
		return art
	var paths: Array = _item_paths.get(item_id, []) as Array
	for p in paths:
		if ResourceLoader.exists(str(p)):
			return str(p)
	if not paths.is_empty():
		return str(paths[0])
	return ITEM_ROOT + item_id + ".png"

## Единый формат пути иконки: res://assets/art/<тема>/<тема>_<предмет>.png.
## Файла может ещё не быть на диске — путь всё равно возвращается.
func art_path(item_id: String) -> String:
	var tid: String = theme_of(item_id)
	if tid == "":
		return ""
	return ART_ROOT + tid + "/" + tid + "_" + _stem(item_id) + ".png"

## Тема предмета: явная запись из тем актов/каталога, иначе префикс id до «_».
func theme_of(item_id: String) -> String:
	if _item_theme.has(item_id):
		return str(_item_theme[item_id])
	var cut: int = item_id.find("_")
	return item_id.substr(0, cut) if cut > 0 else "common"

## Имя файла без темы: id без ведущего «<тема>_».
func _stem(item_id: String) -> String:
	var tid: String = theme_of(item_id)
	if tid != "" and item_id.begins_with(tid + "_"):
		return item_id.substr(tid.length() + 1)
	return item_id

## Есть ли картинка предмета на диске (без load и без ошибок ресурса).
func item_has_texture(item_id: String) -> bool:
	return ResourceLoader.exists(item_path(item_id))

## Картинка предмета или null, если файла нет. Никогда не вызывает push_error:
## отсутствие PNG — легальное состояние во время поэтапной догенерации картинок.
func item_texture(item_id: String) -> Texture2D:
	var art: String = art_path(item_id)
	if art != "" and ResourceLoader.exists(art):
		return load(art) as Texture2D
	var p: String = item_path(item_id)
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null

func act_count() -> int:
	return _data.get("acts", []).size()

func theme_count(act: int) -> int:
	if act < 0 or act >= _data["acts"].size():
		return 0
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	return themes.size()

func get_level_flat(act: int, flat_idx: int) -> Dictionary:
	if act < 0 or act >= _data["acts"].size():
		return {}
	var themes: Array = (_data["acts"][act] as Dictionary).get("themes", []) as Array
	var ti := 0
	while ti < themes.size():
		var cnt: int = ((themes[ti] as Dictionary).get("levels", []) as Array).size()
		if flat_idx < cnt:
			return get_level(act, ti, flat_idx)
		flat_idx -= cnt
		ti += 1
	return {}

func get_level(act: int, theme_idx: int, difficulty_idx: int) -> Dictionary:
	if act < 0 or act >= _data["acts"].size():
		return {}
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	if theme_idx < 0 or theme_idx >= themes.size():
		return {}
	var theme_dict: Dictionary = themes[theme_idx] as Dictionary
	var levels: Array = theme_dict.get("levels", []) as Array
	if difficulty_idx < 0 or difficulty_idx >= levels.size():
		return {}
		
	var lvl: Dictionary = levels[difficulty_idx] as Dictionary
	var result: Dictionary = lvl.duplicate()
	# Пулы вариантов: если для темы/сложности есть пул в data/variants/,
	# выбираем вариант по seed кампании. Нет пула — уровень как зашит в JSON.
	var diff_name: String = str(lvl.get("difficulty", ""))
	var tid2: String = str(theme_dict.get("id", ""))
	if tid2 != "" and diff_name != "":
		var pool: Array = _variant_pool(act, tid2, diff_name)
		if not pool.is_empty():
			var vidx: int = Campaign.pick_variant(SaveSystem.get_campaign_seed(), tid2, diff_name, pool.size())
			var chosen: Dictionary = (pool[vidx] as Dictionary).duplicate(true)
			result["givens"] = chosen.get("givens", result.get("givens", []))
			if chosen.has("region_map"):
				result["region_map"] = chosen["region_map"]
			elif str(theme_dict.get("region_type", "classic")) == "classic":
				# Classic: карта блоков синтезируется из bw/bh темы (пул её не хранит).
				var sz: int = theme_dict.get("size", 4) as int
				var tbw: int = theme_dict.get("bw", 2) as int
				var tbh: int = theme_dict.get("bh", 2) as int
				result["region_map"] = RegionsGen.make_blocks(sz, tbw, tbh)
			result["variant_idx"] = vidx
	result["items"] = theme_dict.get("items", []) as Array
	result["size"] = theme_dict.get("size", 4) as int
	result["theme_name"] = theme_dict.get("name", "") as String
	result["region_type"] = theme_dict.get("region_type", "classic") as String
	result["bw"] = theme_dict.get("bw", 2) as int
	result["bh"] = theme_dict.get("bh", 2) as int
	return result

func get_theme_items(act: int, theme_idx: int) -> Array:
	if act < 0 or act >= _data["acts"].size():
		return []
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	if theme_idx < 0 or theme_idx >= themes.size():
		return []
	var theme_dict: Dictionary = themes[theme_idx] as Dictionary
	return theme_dict.get("items", []) as Array

func get_theme_name(act: int, theme_idx: int) -> String:
	if act < 0 or act >= _data["acts"].size():
		return ""
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	if theme_idx < 0 or theme_idx >= themes.size():
		return ""
	var theme_dict: Dictionary = themes[theme_idx] as Dictionary
	var tid: String = str(theme_dict.get("id", ""))
	if tid != "":
		var key := "theme." + tid + ".name"
		var translated: String = Loc.t(key)
		if translated != key:
			return translated
	return str(theme_dict.get("name", ""))
	
func get_theme_id(act: int, theme_idx: int) -> String:
	if act < 0 or act >= _data["acts"].size():
		return ""
	var themes: Array = (_data["acts"][act] as Dictionary).get("themes", []) as Array
	if theme_idx < 0 or theme_idx >= themes.size():
		return ""
	return str((themes[theme_idx] as Dictionary).get("id", ""))

func level_count(act: int) -> int:
	if act < 0 or act >= _data["acts"].size():
		return 0
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	var total := 0
	for theme in themes:
		var theme_dict: Dictionary = theme as Dictionary
		var levels: Array = theme_dict.get("levels", []) as Array
		total += levels.size()
	return total

func generate_level(act: int, difficulty: String = "easy") -> Dictionary:
	if act < 0 or act >= _data["acts"].size():
		return {}
	var act_dict: Dictionary = _data["acts"][act] as Dictionary
	var themes: Array = act_dict.get("themes", []) as Array
	if themes.is_empty():
		return {}
	var theme_dict: Dictionary = themes[0] as Dictionary
	var size: int = theme_dict.get("size", 4) as int
	var bw: int = theme_dict.get("bw", 2) as int
	var bh: int = theme_dict.get("bh", 2) as int
	var region_type: String = theme_dict.get("region_type", "classic") as String
	var regions := RegionsGen.make_blocks(size, bw, bh)
	if region_type == "jigsaw":
		regions = RegionsGen.make_jigsaw(regions, size, size * 2, randi())
	var givens := Generator.generate(size, regions, difficulty)
	return {
		"size": size,
		"region_map": regions,
		"givens": givens,
		"items": theme_dict.get("items", []) as Array,
		"theme_name": theme_dict.get("name", "") as String,
		"region_type": region_type,
		"bw": bw,
		"bh": bh,
		"difficulty": difficulty,
	}
	
func theme_level_count(act: int, theme_idx: int) -> int:
	if act < 0 or act >= _data["acts"].size():
		return 0
	var themes: Array = (_data["acts"][act] as Dictionary).get("themes", []) as Array
	if theme_idx < 0 or theme_idx >= themes.size():
		return 0
	return ((themes[theme_idx] as Dictionary).get("levels", []) as Array).size()

func act_name(act: int) -> String:
	if act < 0 or act >= _data["acts"].size():
		return ""
	var key := "act.%d.name" % act
	var translated: String = Loc.t(key)
	if translated != key:
		return translated
	return str((_data["acts"][act] as Dictionary).get("name", ""))

func _ints(a: Array) -> Array:
	return a.map(func(row): return row.map(func(x): return int(x)))

## Пул вариантов темы/сложности: data/variants/actN/<theme_id>_<difficulty>.json
## Формат файла: {"variants": [{"givens": [[...]], "region_map": [[...]]?}, ...]}.
## Для classic-темы region_map можно не хранить — синтезируется из size/bw/bh.
## Нет файла или файл битый — пустой массив, и уровень берётся из levels_actN.json.
func _variant_pool(act: int, theme_id: String, difficulty: String) -> Array:
	var key := "act%d/%s_%s" % [act, theme_id, difficulty]
	if _pool_cache.has(key):
		return _pool_cache[key] as Array
	var path := "res://data/variants/act%d/%s_%s.json" % [act, theme_id, difficulty]
	var out: Array = []
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				out = (parsed as Dictionary).get("variants", []) as Array
			else:
				push_warning("Пул вариантов не распарсился: " + path)
	_pool_cache[key] = out
	return out
