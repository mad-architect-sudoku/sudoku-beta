extends RefCounted
## Визуал сетки: регионы = «бэнто-коробки».
## Внешний GridContainer раскладывает панели регионов (зазор 8px),
## внутри панели свой GridContainer клеток (зазор 3px = фон панели),
## обводка насыщенная цветная, скругление 8. Цвет по индексу паттерна.
## Для jigsaw fallback: каждая клетка в своей коробке цвета региона.

const CELL := preload("res://scenes/parts/cell.tscn")
const STATES := ["normal", "hover", "pressed"]
const PATTERNS_DIR := "res://assets/patterns/"
const PATTERN_FILES := [
	"stripes_v", "stripes_h", "diag_br", "diag_bl", "dots",
	"grid", "waves", "zigzag", "crosses",
]
const REGION_COLORS := [
	Color("#FCE4EC"), Color("#E8F5E9"), Color("#FFF9C4"),
	Color("#E3F2FD"), Color("#F3E5F5"), Color("#E0F7FA"),
	Color("#FFF3E0"), Color("#ECEFF1"), Color("#F9FBE7"),
]
const REGION_LINE := [
	Color("#F4A7B9"), Color("#A5D6A7"), Color("#FFE082"),
	Color("#90CAF9"), Color("#CE93D8"), Color("#80DEEA"),
	Color("#FFCC80"), Color("#B0BEC5"), Color("#C5E1A5"),
]
const REGION_BORDER := [
	Color("#E75480"), Color("#4CAF50"), Color("#FBC02D"),
	Color("#42A5F5"), Color("#AB47BC"), Color("#26C6DA"),
	Color("#FFA726"), Color("#78909C"), Color("#9CCC65"),
]
const STATE_TINT := {
	"normal": Color(1, 1, 1),
	"hover": Color(1.05, 1.04, 1.00),
	"pressed": Color(0.94, 0.92, 0.88),
}
const CONF_TINT := Color(1.0, 0.72, 0.72)

const INNER_SEP := 3
const OUTER_SEP := 8

## Зазор между соседними клетками в текущем режиме (для позиционирования поверх сетки).
func cell_sep() -> int:
	return OUTER_SEP if _rect_mode else JIG_SEP
const BORDER_W := 4
const CORNER_R := 8
## Jigsaw: зазор между клетками и толщина линии по периметру региона.
## Линия рисуется слоем поверх сетки (см. _build_region_outlines).
## Толщины — ДОЛИ от размера клетки (_jig_frac), чтобы линии одинаково
## выглядели на 4×4, 6×6 и 9×9: при клетке 9×9 (~113px) это те же 3/5/2 px.
const JIG_SEP := 3
const JIG_BORDER_FRAC := 0.0265
## Горизонтальные линии (север/юг) визуально тоньше вертикальных той же
## толщины, поэтому им даём добавку в долях клетки.
const JIG_BORDER_FRAC_H := 0.0177
## Тонкий шов между соседними клетками одного региона (доля клетки).
const JIG_INNER_FRAC := 0.0177

var board: Control
var grid_node: GridContainer
var items: Array
var regions: Array
var cell_px: int = 190

var cells: Array = []
var cell_at: Array = []  # cell_at[r][c] = Button
var cell_styles: Array = []
var note_icons: Array = []
var region_textures: Array = []
var pattern_order: Array = []
var _pattern_size: String = "medium"
var given_markers: Array = []
var _rect_mode: bool = true
var _bw: int = 2
var _bh: int = 2

func _init(p_board: Control, p_grid: GridContainer, p_items: Array, p_regions: Array) -> void:
	board = p_board
	grid_node = p_grid
	items = p_items
	regions = p_regions

func _pidx(rid: int) -> int:
	return pattern_order[rid] if rid < pattern_order.size() else 0

func size_for(n: int, cp: int) -> Vector2:
	_detect_mode(n)
	if _rect_mode:
		var rcols: int = n / _bw
		var rrows: int = n / _bh
		var pw: int = _bw * cp + (_bw - 1) * INNER_SEP + 2 * BORDER_W
		var ph: int = _bh * cp + (_bh - 1) * INNER_SEP + 2 * BORDER_W
		return Vector2(
			rcols * pw + (rcols - 1) * OUTER_SEP,
			rrows * ph + (rrows - 1) * OUTER_SEP)
	# Jigsaw: клетки напрямую в GridContainer с зазором JIG_SEP между ними;
	# обособление областей даёт толстая линия по периметру региона
	# (см. _build_region_outlines), а не рамка вокруг каждой клетки.
	# Линии лежат внутри клеток, поэтому сетка не шире самих клеток.
	var side: int = n * cp + (n - 1) * JIG_SEP
	return Vector2(side, side)

func build(n: int, p_cell_px: int) -> void:
	cell_px = p_cell_px
	_pattern_size = "small" if n == 4 else ("medium" if n == 6 else "large")
	_detect_mode(n)
	for ch in grid_node.get_children():
		ch.free()
	cells.resize(n * n)
	cell_at.clear()
	for r in n:
		var row := []
		for c in n:
			row.append(null)
		cell_at.append(row)
	cell_styles.resize(n * n)
	note_icons.resize(n * n)
	given_markers.resize(n * n)
	region_textures.clear()
	_load_pattern_textures()
	_shuffle_patterns()
	grid_node.add_theme_constant_override("h_separation", OUTER_SEP)
	grid_node.add_theme_constant_override("v_separation", OUTER_SEP)
	var m: int = items.size()
	var cols: int = int(ceil(sqrt(float(m))))
	var rows: int = int(ceil(float(m) / cols))
	var sw: float = float(cell_px) / cols
	var sh: float = float(cell_px) / rows
	if _rect_mode:
		grid_node.columns = n / _bw
		var boxes := _region_boxes(n)
		for rid in boxes:
			_build_bento(rid, boxes[rid], n, sw, sh, m, cols)
	else:
		grid_node.columns = n
		grid_node.add_theme_constant_override("h_separation", JIG_SEP)
		grid_node.add_theme_constant_override("v_separation", JIG_SEP)
		for r in n:
			for c in n:
				_make_cell(r, c, n, sw, sh, m, cols, grid_node)
		_build_region_outlines(n)

func _detect_mode(n: int) -> void:
	_rect_mode = true
	var boxes := _region_boxes(n)
	if boxes.is_empty():
		_rect_mode = false
		return
	var first: Array = boxes[boxes.keys()[0]]
	_bw = first[3] - first[1] + 1
	_bh = first[2] - first[0] + 1
	for rid in boxes:
		var b: Array = boxes[rid]
		var w: int = b[3] - b[1] + 1
		var h: int = b[2] - b[0] + 1
		if w != _bw or h != _bh:
			_rect_mode = false
			return
		var count: int = 0
		for r in n:
			for c in n:
				if int(regions[r][c]) == rid:
					count += 1
		if count != w * h:
			_rect_mode = false
			return
	if n % _bw != 0 or n % _bh != 0:
		_rect_mode = false

func _region_boxes(n: int) -> Dictionary:
	var boxes := {}
	for r in n:
		for c in n:
			var rid: int = int(regions[r][c])
			if not boxes.has(rid):
				boxes[rid] = [r, c, r, c]
			else:
				var b: Array = boxes[rid]
				b[0] = mini(b[0], r)
				b[1] = mini(b[1], c)
				b[2] = maxi(b[2], r)
				b[3] = maxi(b[3], c)
	return boxes

func _build_bento(rid: int, box: Array, n: int, sw: float, sh: float, m: int, cols: int) -> void:
	var p: int = _pidx(rid)
	var panel := Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = REGION_LINE[p]
	ps.border_color = REGION_BORDER[p]
	ps.set_border_width_all(BORDER_W)
	ps.set_corner_radius_all(CORNER_R)
	panel.add_theme_stylebox_override("panel", ps)
	var inner := GridContainer.new()
	inner.columns = _bw
	inner.add_theme_constant_override("h_separation", INNER_SEP)
	inner.add_theme_constant_override("v_separation", INNER_SEP)
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = BORDER_W
	inner.offset_top = BORDER_W
	inner.offset_right = -BORDER_W
	inner.offset_bottom = -BORDER_W
	panel.add_child(inner)
	panel.custom_minimum_size = Vector2(
		_bw * cell_px + (_bw - 1) * INNER_SEP + 2 * BORDER_W,
		_bh * cell_px + (_bh - 1) * INNER_SEP + 2 * BORDER_W)
	grid_node.add_child(panel)
	for r in range(box[0], box[2] + 1):
		for c in range(box[1], box[3] + 1):
			_make_cell(r, c, n, sw, sh, m, cols, inner)

## Jigsaw: у общей границы двух регионов рисуются ДВЕ параллельные линии —
## по одной от каждого региона, каждая лежит ВНУТРИ своих клеток у их края
## (своим цветом REGION_BORDER), между ними остаётся зазор сетки. Толщины —
## доли от размера клетки (JIG_BORDER_FRAC и др.), чтобы стороны выглядели
## одинаково на 4x4, 6x6 и 9x9. Classic сюда не попадает (там бэнто-панели).
func _build_region_outlines(n: int) -> void:
	var step: int = cell_px + JIG_SEP
	var bw: float = float(cell_px) * JIG_BORDER_FRAC
	var bw_h: float = bw + float(cell_px) * JIG_BORDER_FRAC_H
	var inner_w: float = float(cell_px) * JIG_INNER_FRAC
	for r in n:
		for c in n:
			var p: int = _pidx(int(regions[r][c]))
			var col: Color = REGION_BORDER[p]
			var x0: float = float(c * step)
			var yr: float = float(r * step)
			var x1: float = x0 + float(cell_px)
			var y1: float = yr + float(cell_px)
			if r == 0 or int(regions[r - 1][c]) != int(regions[r][c]):
				_add_edge_rect(Vector2(x0, yr), Vector2(float(cell_px), bw_h), col)
			else:
				_add_inner_seam(Vector2(x0, yr - float(JIG_SEP) * 0.5), Vector2(float(cell_px), inner_w), col)
			if r == n - 1 or int(regions[r + 1][c]) != int(regions[r][c]):
				_add_edge_rect(Vector2(x0, y1 - bw_h), Vector2(float(cell_px), bw_h), col)
			if c == 0 or int(regions[r][c - 1]) != int(regions[r][c]):
				_add_edge_rect(Vector2(x0, yr), Vector2(bw, float(cell_px)), col)
			else:
				_add_inner_seam(Vector2(x0 - float(JIG_SEP) * 0.5 - inner_w * 0.5, yr), Vector2(inner_w, float(cell_px)), col)
			if c == n - 1 or int(regions[r][c + 1]) != int(regions[r][c]):
				_add_edge_rect(Vector2(x1 - bw, yr), Vector2(bw, float(cell_px)), col)

func _add_edge_rect(pos: Vector2, size: Vector2, col: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		pos,
		pos + Vector2(size.x, 0),
		pos + size,
		pos + Vector2(0, size.y),
	])
	poly.color = col
	grid_node.add_child(poly)

## Тонкий шов между двумя клетками одного региона: полупрозрачный цвет
## границы региона поверх зазора, чтобы сетка внутри области не терялась.
func _add_inner_seam(pos: Vector2, size: Vector2, col: Color) -> void:
	var seam_col: Color = col
	seam_col.a = 0.55
	_add_edge_rect(pos, size, seam_col)

func _build_single_box(r: int, c: int, n: int, sw: float, sh: float, m: int, cols: int) -> void:
	var p: int = _pidx(int(regions[r][c]))
	var panel := Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = REGION_LINE[p]
	ps.border_color = REGION_BORDER[p]
	ps.set_border_width_all(BORDER_W)
	ps.set_corner_radius_all(CORNER_R)
	panel.add_theme_stylebox_override("panel", ps)
	var inner := GridContainer.new()
	inner.columns = 1
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = BORDER_W
	inner.offset_top = BORDER_W
	inner.offset_right = -BORDER_W
	inner.offset_bottom = -BORDER_W
	panel.add_child(inner)
	panel.custom_minimum_size = Vector2(cell_px + 2 * BORDER_W, cell_px + 2 * BORDER_W)
	grid_node.add_child(panel)
	_make_cell(r, c, n, sw, sh, m, cols, inner)

func _make_cell(r: int, c: int, n: int, sw: float, sh: float, m: int, cols: int, parent: Control) -> void:
	var i: int = r * n + c
	var b: Button = CELL.instantiate()
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(cell_px * 0.92))
	b.custom_minimum_size = Vector2(cell_px, cell_px)
	var p: int = _pidx(int(regions[r][c]))
	var styles := {}
	for state in STATES:
		var st := StyleBoxTexture.new()
		if p < region_textures.size() and region_textures[p] != null:
			st.texture = region_textures[p]
		st.draw_center = true
		b.add_theme_stylebox_override(state, st)
		styles[state] = st
	_apply_tint(styles, false)
	b.pressed.connect(board._on_cell.bind(i))
	parent.add_child(b)
	cells[i] = b
	cell_at[r][c] = b
	cell_styles[i] = styles

	var nl := []
	for k in m:
		var col: int = k % cols
		var row: int = int(k / cols)
		var cell_w: float = sw * 0.7
		var cell_h: float = sh * 0.7
		var tex := TextureRect.new()
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.position = Vector2(col * sw + (sw - cell_w) / 2.0, row * sh + (sh - cell_h) / 2.0)
		tex.size = Vector2(cell_w, cell_h)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.modulate = Color(1, 1, 1, 0.6)
		tex.visible = false
		b.add_child(tex)
		nl.append(tex)
	note_icons[i] = nl

	# Маркер заданной клетки: треугольный уголок в правом нижнем углу цветом обводки региона.
	# Рисуем Polygon2D поверх иконки клетки: катет — доля стороны клетки по размеру сетки
	# (4x4 — 20%, 6x6 — 25%, 9x9 — 30%), гипотенуза — диагональ.
	var marker := Polygon2D.new()
	var leg_frac: float = 0.30
	if n == 4:
		leg_frac = 0.20
	elif n == 6:
		leg_frac = 0.25
	var leg: float = float(cell_px) * leg_frac
	var cx: float = float(cell_px)
	marker.polygon = PackedVector2Array([
		Vector2(cx - leg, cx),
		Vector2(cx, cx),
		Vector2(cx, cx - leg),
	])
	marker.color = REGION_BORDER[p]
	marker.visible = false
	b.add_child(marker)
	given_markers[i] = marker

func _load_pattern_textures() -> void:
	region_textures.clear()
	for i in PATTERN_FILES.size():
		var path: String = PATTERNS_DIR + PATTERN_FILES[i] + "_" + _pattern_size + ".png"
		if ResourceLoader.exists(path):
			region_textures.append(load(path))
		else:
			push_warning("Паттерн не найден: " + path)
			region_textures.append(null)

func _shuffle_patterns() -> void:
	pattern_order.clear()
	for i in PATTERN_FILES.size():
		pattern_order.append(i)
	pattern_order.shuffle()

func _apply_tint(styles: Dictionary, bad: bool) -> void:
	var conf: Color = CONF_TINT if bad else Color(1, 1, 1)
	for state in STATES:
		styles[state].modulate_color = STATE_TINT[state] * conf

func update_cell_icon(r: int, c: int, icon: Texture2D) -> void:
	var b: Button = cell_at[r][c]
	if b == null:
		return
	# В jigsaw-режиме толстые цветные полосы рисуются ПОВЕРХ клеток у их краёв,
	# поэтому иконку чуть ужимаем, чтобы предмет не заезжал под границу.
	# В classic полос поверх клеток нет — иконку держим крупнее (92% клетки):
	# спрайт внутри кадра 256 занимает bbox ~200, поэтому 0.92 кадра ≈ 0.72 клетки предмета.
	var max_w: int = int(float(cell_px) * 0.92)
	if not _rect_mode:
		max_w = int(float(cell_px) * 0.86)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", max_w)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st) as StyleBoxFlat
		if sb != null:
			sb.set_content_margin_all(4)
	b.icon = icon

func set_cell_conflict(r: int, c: int, bad: bool) -> void:
	var n: int = regions.size()
	var i: int = r * n + c
	if i >= cell_styles.size() or cell_styles[i] == null:
		return
	_apply_tint(cell_styles[i], bad)

func update_notes(r: int, c: int, active_ids: Array) -> void:
	var n: int = regions.size()
	var i: int = r * n + c
	if i >= note_icons.size() or note_icons[i] == null:
		return
	var m: int = items.size()
	for k in m:
		note_icons[i][k].visible = false
	for idx in active_ids.size():
		var cid: int = active_ids[idx]
		var tex: TextureRect = note_icons[i][idx]
		tex.texture = board._tex(cid)
		tex.visible = true

func set_given_marker(i: int, visible: bool) -> void:
	if i < given_markers.size() and given_markers[i] != null:
		given_markers[i].visible = visible
