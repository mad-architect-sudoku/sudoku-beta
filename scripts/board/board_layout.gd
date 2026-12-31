extends RefCounted
## Раскладка: доска (бэнто-сетка) + рамка + трей (1–2 ряда) + кнопки = стек.
## Высоту трейла спрашиваем у tray.plan(), чтобы ряды не наезжали на доску и HUD.

const FRAME_T := 16
const TOP_H := 156
const BOTTOM_MARGIN := 16
const BOARD_GAP := 12
const TRAY_HUD_GAP := 12
const HUD_H := 64
const MARGIN := 12

var board: Control
var _frame_panel: Panel
## Отступ от вырезов камеры в canvas-единицах. Задаётся board.gd из SafeArea
## и увеличивает верхнюю зону: верхняя полоса и сетка опускаются ниже выреза.
var top_inset: float = 0.0
## Минимальный запас под блок заголовка (заголовок 38 + подпись 28 + зазор/обводка).
## Реальная высота считается из шрифтов в board.place_captions(); это только пол.
const CAPTION_H := 104

func _init(p_board: Control) -> void:
	board = p_board

func build() -> void:
	_frame_panel = Panel.new()
	_frame_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Подложка сетки — белая, но полупрозрачная (фон темы слегка просвечивает сквозь «стол»).
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.976, 0.925, 0.20)
	style.border_color = Color("#5B4632")
	style.set_border_width_all(4)
	style.set_corner_radius_all(24)
	_frame_panel.add_theme_stylebox_override("panel", style)
	board.add_child(_frame_panel)
	board.move_child(_frame_panel, board.get_node("Grid").get_index())

func arrange() -> void:
	var n: int = int(board.level["size"])
	var m: int = board.items.size()
	var avail_w: float = board.size.x - 2 * MARGIN

	var frame_extra: int = 2 * FRAME_T
	# Верхняя граница поля — от фактического низа кнопок верхней полосы, а не от
	# константы: на разных экранах полоса занимает разную высоту.
	# TOP_H — только минимальный зазор (кнопки, safe area, немного воздуха).
	var bar_bottom: float = board.top_bar_bottom()
	var zone_k: float = maxf(TOP_H + top_inset, bar_bottom + CAPTION_H + MARGIN)
	var zone_h: float = board.size.y - zone_k - BOTTOM_MARGIN
	# Сначала считаем доску по ширине и высоте (лоток может быть 2–3 ряда):
	# высота под лоток зависит от ширины поля, поэтому поле считаем по
	# доступному месту с временным лотком, затем уточняем по факту.
	var tm0: Dictionary = board.tray.plan(m, avail_w)
	var tray_h0: float = float(tm0["tray_h"])
	var avail_bw: float = avail_w - frame_extra
	var avail_bh: float = zone_h - BOARD_GAP - tray_h0 - TRAY_HUD_GAP - HUD_H - frame_extra
	var s0: Vector2 = board.grid.size_for(n, 0)
	var s1: Vector2 = board.grid.size_for(n, 1)
	var per: Vector2 = s1 - s0
	var cp: int = maxi(int(minf(
		(avail_bw - s0.x) / maxf(per.x, 1.0),
		(avail_bh - s0.y) / maxf(per.y, 1.0))), 30)
	if board.grid.cells.size() != n * n or board.grid.cell_px != cp:
		board.grid.build(n, cp)
	var bs: Vector2 = board.grid.size_for(n, cp)
	var board_w: int = int(bs.x)
	var board_h: int = int(bs.y)

	var fw: int = board_w + 2 * FRAME_T
	var fh: int = board_h + 2 * FRAME_T

	# Лоток — ровно по ширине рамки игрового поля (как прототип):
	# 4×4 — 4 карточки в ряд, 6×6/9×9 — по 3 в ряд.
	# Высота карточек прежняя (от ширины экрана), растягиваем только ширину.
	var tm: Dictionary = board.tray.plan_sized(m, float(fw), avail_w)
	var slot: float = tm["slot"]
	var slot_h: float = tm["slot_h"]
	var rows: int = tm["rows"]
	var cols: int = tm["cols"]
	var tray_h: float = tm["tray_h"]
	board.tray.relayout(slot, rows, cols, slot_h)

	var stack_h: float = fh + BOARD_GAP + tray_h + TRAY_HUD_GAP + HUD_H
	var start_y: float = zone_k + (zone_h - stack_h) / 2.0
	var board_y: float = start_y + FRAME_T
	board.get_node("Grid").size = Vector2(board_w, board_h)
	board.get_node("Grid").position = Vector2((board.size.x - board_w) / 2.0, board_y)

	_frame_panel.size = Vector2(fw, fh)
	_frame_panel.position = board.get_node("Grid").position - Vector2(FRAME_T, FRAME_T)
	# Заголовок привязываем к фактической верхней кромке рамки поля: при ресайзе
	# окна, смене выреза камеры и размере сетки текст встаёт над полем сам.
	board.place_captions(_frame_panel.position.y, bar_bottom)

	var tray_x: float = (board.size.x - float(fw)) / 2.0
	board.get_node("Tray").size = Vector2(fw, tray_h)
	board.get_node("Tray").position = Vector2(
		tray_x,
		board_y + board_h + FRAME_T + BOARD_GAP)
	board.get_node("Hud").size = Vector2(avail_w, HUD_H)
	board.get_node("Hud").position = Vector2(
		MARGIN,
		board.get_node("Tray").position.y + tray_h + TRAY_HUD_GAP)

	board.audio.position_button(board.size.x)
	board.win.position_card(board.size.x, board.size.y)
	board.tray.sync_rect()
