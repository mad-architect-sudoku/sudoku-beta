class_name Campaign
extends RefCounted
## Задел: пока игрок смотрит онбординг/интро, здесь позже запустится фоновая
## генерация пула темы в кэш user://campaign_cache.json. Сейчас — синхронный no-op,
## чтобы точка вызова и формат кэша были заложены и UI потом не трогать.
static func prepare_theme(_act: int, _theme: int) -> void:
	pass

## Индекс варианта из пула для пары (тема, сложность) при данном seed кампании.
## Детерминированно: один и тот же seed всегда даёт один и тот же вариант,
## другой seed — (почти всегда) другой. hash() стабилен между запусками.
static func pick_variant(sd: int, theme_id: String, difficulty: String, pool_size: int) -> int:
	if pool_size <= 0:
		return 0
	var key := "v%d|%s|%s" % [sd, theme_id, difficulty]
	return absi(key.hash()) % pool_size
