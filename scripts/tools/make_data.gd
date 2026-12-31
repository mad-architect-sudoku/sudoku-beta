extends Node
## Перезаписывает data/config.json и data/catalog.json валидным UTF-8 (без BOM).
## Запусти один раз: пустая сцена + Node с этим скриптом + F6.

func _ready() -> void:
	DirAccess.open("res://").make_dir_recursive("data")
	var config := {
		"economy": {
			"start_coins": 100,
			"hint_cost": 25,
			"daily_reward": 50,
			"star_gate": 36,
			"rewards": {"easy": 15, "medium": 25, "hard": 40},
			"star_bonus": {"2": 5, "3": 15},
		}
	}
	var catalog := {
		"items": {
			"car": {"ru": "Машинка"}, "cube": {"ru": "Кубик"},
			"ball": {"ru": "Мячик"}, "bear": {"ru": "Мишка"},
			"caramel": {"ru": "Карамель"}, "marmalade": {"ru": "Мармелад"},
			"chocolate": {"ru": "Шоколад"}, "lollipop": {"ru": "Леденец"},
			"shell": {"ru": "Ракушка"}, "star": {"ru": "Звезда"},
			"pebble": {"ru": "Галька"}, "glass": {"ru": "Стекло"},
			"onigiri": {"ru": "Онигири"}, "maki": {"ru": "Маки"},
			"tamago": {"ru": "Тамаго"}, "edamame": {"ru": "Эдамаме"},
			"ginger": {"ru": "Имбирь"}, "sauce": {"ru": "Соус"},
			"book_fairy": {"ru": "Сказки"}, "book_detective": {"ru": "Детектив"},
			"book_textbook": {"ru": "Учебник"}, "book_comic": {"ru": "Комикс"},
			"book_dictionary": {"ru": "Словарь"}, "book_atlas": {"ru": "Атлас"},
			"tomato": {"ru": "Томат"}, "carrot": {"ru": "Морковь"},
			"cucumber": {"ru": "Огурец"}, "beet": {"ru": "Свёкла"},
			"cabbage": {"ru": "Капуста"}, "onion": {"ru": "Лук"},
		}
	}
	_write("res://data/config.json", config)
	_write("res://data/catalog.json", catalog)
	print("DATA СОЗДАНА: config.json + catalog.json")

func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось записать: " + path)
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()
