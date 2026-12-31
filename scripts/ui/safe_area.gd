extends RefCounted
## Единый источник истины для учёта «безопасной зоны» экрана (notch, вырезы камеры,
## скруглённые углы, домашний индикатор).
##
## Проблема: DisplayServer.get_display_safe_area() отдаёт РЕАЛЬНЫЕ экранные пиксели,
## а весь UI проекта верстается в canvas-единицах (проект 1080x1920, stretch=canvas_items,
## aspect=expand). Поэтому safe area нужно перевести в координаты вьюпорта и только потом
## использовать как отступ.
##
## Использование:
##   var sa := SafeArea.new(self)     # self — любой Control/Node во вьюпорте
##   sa.top()                         # отступ сверху в canvas-единицах
##   sa.bottom()                      # отступ снизу
##   sa.changed.connect(_relayout)    # пересчёт при повороте/смене размера окна
##
## На десктопе safe_area == весь экран, position.y == 0 → отступы 0, вёрстка не едет.

const MIN_INSET := 0.0
## Потолок отступа: даже на «странном» устройстве не отдаём вырезу больше трети высоты
## и не больше 240 canvas-единиц — иначе интерфейс уедет вниз и сломает раскладку.
const MAX_TOP_FRAC := 0.34
const MAX_TOP_PX := 240.0
const MAX_BOTTOM_FRAC := 0.20
const MAX_BOTTOM_PX := 160.0

signal changed(top: float, bottom: float)

var _host: Node = null
var _top: float = 0.0
var _bottom: float = 0.0

func _init(p_host: Node) -> void:
	_host = p_host
	if _host != null and _host.is_inside_tree():
		_connect_viewport()
	relayout()

## Отступ сверху в canvas-единицах (для верхней полосы, лого, заголовка).
func top() -> float:
	return _top

## Отступ снизу в canvas-единицах (для нижних кнопок, домашнего индикатора).
func bottom() -> float:
	return _bottom

## Полный пересчёт. Безопасно вызывать повторно и когда хост вне дерева.
func relayout() -> void:
	var vp_node := _viewport_node()
	if vp_node == null:
		_apply(0.0, 0.0)
		return
	var vp_size: Vector2 = vp_node.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		_apply(0.0, 0.0)
		return
	# Экранный прямоугольник, который занимает окно. На мобилках обычно == safe_area+position.
	var win := DisplayServer.window_get_size()
	# Нормируем по экранной высоте: canvas-высота / экранная высота = масштаб перевода px→canvas.
	var screen_h: float = float(safe.position.y + safe.size.y)
	var scale_y: float = vp_size.y / maxf(screen_h, 1.0)
	# Fallback, если safe_area совпала с окном целиком (десктоп/эмулятор):
	# тогда масштаб берём из окна, чтобы формула не «схлопнулась» в 1.
	if win.x > 0 and win.y > 0 and safe.size.y >= win.y and safe.position.y == 0:
		scale_y = vp_size.y / float(win.y)
	var t: float = float(safe.position.y) * scale_y
	var b: float = maxf(float(win.y) - float(safe.position.y + safe.size.y), 0.0) * scale_y
	# Клампим, чтобы не отдать вырезу неразумную долю экрана.
	t = clampf(t, MIN_INSET, minf(vp_size.y * MAX_TOP_FRAC, MAX_TOP_PX))
	b = clampf(b, MIN_INSET, minf(vp_size.y * MAX_BOTTOM_FRAC, MAX_BOTTOM_PX))
	_apply(t, b)

func _viewport_node() -> Viewport:
	if _host != null and _host.is_inside_tree():
		return _host.get_viewport()
	return null

func _apply(t: float, b: float) -> void:
	if is_equal_approx(t, _top) and is_equal_approx(b, _bottom):
		return
	_top = t
	_bottom = b
	changed.emit(_top, _bottom)

func _connect_viewport() -> void:
	var vp := _viewport_node()
	if vp == null:
		return
	if not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	relayout()
