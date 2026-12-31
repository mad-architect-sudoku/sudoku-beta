extends MarginContainer
class_name SafeAreaContainer
## Обёртка контента, которая автоматически отступает от вырезов камеры/скруглений,
## используя общий SafeArea (scripts/ui/safe_area.gd).
##
## Фон НЕ должен лежать внутри этого узла: помещайте в него только интерактивный UI,
## чтобы картинка оставалась на весь экран, а кнопки/сетка опускались ниже выреза.
##
## Использование:
##   var sac := SafeAreaContainer.new()
##   sac.set_anchors_preset(Control.PRESET_FULL_RECT)
##   host.add_child(sac)
##   sac.add_child(content)
##
## На десктопе отступы остаются нулевыми — вёрстка не меняется.

## Дополнительный отступ сверху/снизу поверх safe area (например, чтобы заголовок
## не прилипал к кромке на устройствах без выреза).
@export var extra_top: float = 0.0
@export var extra_bottom: float = 0.0
## Отступы слева/справа: у нас портретная ориентация, боковых вырезов нет — по умолчанию 0.
@export var extra_left: float = 0.0
@export var extra_right: float = 0.0

var _safe: RefCounted = null

func _ready() -> void:
	_safe = load("res://scripts/ui/safe_area.gd").new(self)
	_safe.changed.connect(_on_safe_changed)
	_apply_insets()

func _on_safe_changed(_top: float, _bottom: float) -> void:
	_apply_insets()

func _apply_insets() -> void:
	var t: float = extra_top
	var b: float = extra_bottom
	if _safe != null:
		t += _safe.top()
		b += _safe.bottom()
	add_theme_constant_override("margin_top", int(round(t)))
	add_theme_constant_override("margin_bottom", int(round(b)))
	add_theme_constant_override("margin_left", int(round(extra_left)))
	add_theme_constant_override("margin_right", int(round(extra_right)))
