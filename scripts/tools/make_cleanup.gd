extends Node
## Удаляет подтверждённо мёртвые файлы: старый levels.json, прототип
## level_card, дубли иконок old/, скрипт паковки. Тесты и контекст-паки не трогает.

func _ready() -> void:
	var removed := 0
	removed += _rm("res://data/levels.json")
	removed += _rm("res://scripts/level_card.gd")
	removed += _rm("res://scripts/level_card.gd.uid")
	removed += _rm("res://scenes/level_card.tscn")
	removed += _rm("res://pack_for_ai_qwen_version.py")
	removed += _rmdir("res://assets/items/old")
	print("CLEANUP: удалено объектов %d" % removed)

func _rm(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var err := DirAccess.remove_absolute(path)
	if err != OK:
		push_warning("Не удалось: " + path)
		return 0
	return 1

func _rmdir(path: String) -> int:
	var d := DirAccess.open(path)
	if d == null:
		return 0
	var count := 0
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		var full := path + "/" + name
		if d.current_is_dir():
			count += _rmdir(full)
		else:
			count += _rm(full)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)
	return count + 1
