extends RefCounted
## Трейл: карточки шириной с игровое поле.
## 4 предмета — один ряд, остальные — по 3 в ряд (6×6: 2 ряда, 9×9: 3 ряда).
## Имена предметов берутся из каталога (Cfg), палитры — визуал трея.

const COL_GAP := 12
const ROW_GAP := 10
const TINTS := [
	["#DCEBFA", "#7FB3E0"],
	["#FADCE3", "#E08FA5"],
	["#E4F5DC", "#9CC98A"],
	["#FBEEDC", "#D9B380"],
	["#EFE0F5", "#B98FC9"],
	["#DCF3F0", "#82C4BC"],
	["#FDEDC8", "#E0A83C"],
	["#E2E8FB", "#7E96E0"],
	["#FFE3D6", "#E88A63"],
	["#E6F5E0", "#7FB069"],
]

var board: Control
var tray_node: Control
var row_node: Control = null
var slots := []
var badges := []
var name_labels := []
var icon_rects := []
var _slot := 96.0
var _slot_h := 96.0
var _rows := 1
var _cols := 4

func _init(p_board: Control, p_tray: Control) -> void:
	board = p_board
	tray_node = p_tray

func plan(m: int, avail_w: float) -> Dictionary:
	return plan_sized(m, avail_w, avail_w)

func plan_sized(m: int, width_w: float, height_from_w: float) -> Dictionary:
	var cols := m if m <= 4 else 3
	var rows := int(ceil(float(m) / float(maxi(cols, 1))))
	var slot_w := clampf((width_w - (cols - 1) * COL_GAP) / float(cols), 40.0, 400.0)
	# Высота карточки — прежняя (по исходной квадратной ячейке от ширины экрана),
	# ширину только растягиваем под рамку поля. Так 6×6/9×9 не разбухают по высоте.
	var slot_h := clampf((height_from_w - (maxi(cols, 1) - 1) * COL_GAP) / float(cols), 40.0, 130.0)
	var tray_h := rows * slot_h + (rows - 1) * ROW_GAP
	return {"rows": rows, "cols": cols, "slot": slot_w, "slot_w": slot_w, "slot_h": slot_h, "tray_h": tray_h}

func build(n: int) -> void:
	for ch in tray_node.get_children():
		ch.visible = false
	if row_node == null:
		row_node = Control.new()
		row_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.add_child(row_node)
	slots.clear()
	badges.clear()
	name_labels.clear()
	icon_rects.clear()
	for i in n:
		var tint: Array = TINTS[i % TINTS.size()]
		var b := Button.new()
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(16)
			match st:
				"disabled":
					sb.bg_color = Color("#E3E0D8")
					sb.border_color = Color("#C9C2B4")
				"hover":
					sb.bg_color = Color(tint[0]).lightened(0.35)
					sb.border_color = Color(tint[1])
				"pressed":
					sb.bg_color = Color(tint[0]).darkened(0.12)
					sb.border_color = Color(tint[1])
				_:
					sb.bg_color = Color(tint[0])
					sb.border_color = Color(tint[1])
			b.add_theme_stylebox_override(st, sb)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_top = 8
		box.offset_bottom = -6
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(box)
		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = board._tex(i + 1)
		box.add_child(ic)
		var lb := Label.new()
		lb.text = Cfg.item_name(str(board.items[i]))
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_color_override("font_color", Color("#5B4632"))
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lb)
		var badge := Label.new()
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_color_override("font_color", Color("#FFFFFF"))
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#8B5A2B")
		bs.set_corner_radius_all(14)
		badge.add_theme_stylebox_override("normal", bs)
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		var idx := i
		b.pressed.connect(func(): board._on_slot(idx + 1))
		row_node.add_child(b)
		slots.append(b)
		badges.append(badge)
		name_labels.append(lb)
		icon_rects.append(ic)

func relayout(a = null, b = null, c = null, d_h = null) -> void:
	var m2 := slots.size()
	if m2 == 0:
		return
	var d := plan(m2, maxf(tray_node.size.x, 320.0))
	_slot = float(a) if (a is int or a is float) else d["slot"]
	_slot_h = float(d_h) if (d_h is int or d_h is float) else float(d["slot_h"])
	_rows = int(b) if (b is int or b is float) else d["rows"]
	_cols = int(c) if (c is int or c is float) else d["cols"]
	_rows = maxi(_rows, 1)
	_cols = maxi(_cols, 1)
	for i in m2:
		_size_slot(i, _slot, _slot_h)
	_place()

func sync_rect() -> void:
	_place()

func _place() -> void:
	if row_node == null:
		return
	row_node.position = tray_node.position
	row_node.size = tray_node.size
	var m := slots.size()
	if m == 0:
		return
	var base := int(ceil(float(m) / float(_rows)))
	var y := 0.0
	var idx := 0
	for r in _rows:
		var count := mini(base, m - idx)
		if count <= 0:
			break
		var row_w := count * _slot + (count - 1) * COL_GAP
		var x0 := (tray_node.size.x - row_w) / 2.0
		for j in count:
			slots[idx].position = Vector2(x0 + j * (_slot + COL_GAP), y)
			slots[idx].size = Vector2(_slot, _slot_h)
			idx += 1
		y += _slot_h + ROW_GAP

func _size_slot(i: int, slot_w: float, slot_h: float) -> void:
	# Иконка/шрифты/бейдж — от прежней высоты карточки, ширина только тянет поле.
	var s: float = clampf(slot_h * 0.52, 30.0, 70.0)
	icon_rects[i].custom_minimum_size = Vector2(s, s)
	name_labels[i].add_theme_font_size_override("font_size", int(clampf(slot_h * 0.15, 13.0, 20.0)))
	badges[i].add_theme_font_size_override("font_size", int(clampf(slot_h * 0.16, 13.0, 22.0)))
	badges[i].offset_left = -clampf(slot_w * 0.30, 24.0, 40.0)
	badges[i].offset_right = -4
	badges[i].offset_top = -6
	badges[i].offset_bottom = clampf(slot_h * 0.22, 20.0, 32.0)

func update_counts(_solution: Array, values: Array, _selected: int) -> void:
	var n: int = values.size()
	for i in slots.size():
		var cid := i + 1
		var placed := 0
		for r in n:
			for c in n:
				if int(values[r][c]) == cid:
					placed += 1
		var left: int = n - placed
		badges[i].text = str(left)
		name_labels[i].text = Cfg.item_name(str(board.items[i]))
		var off := left <= 0
		slots[i].disabled = off
		if off:
			icon_rects[i].modulate = Color(1, 1, 1, 0.35)
			name_labels[i].add_theme_color_override("font_color", Color("#9A938A"))
			badges[i].add_theme_color_override("font_color", Color("#BDB8AE"))
			(badges[i].get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#C9C2B4")
		else:
			icon_rects[i].modulate = Color.WHITE
			name_labels[i].add_theme_color_override("font_color", Color("#5B4632"))
			badges[i].add_theme_color_override("font_color", Color("#FFFFFF"))
			(badges[i].get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#8B5A2B")

func refresh_selected(selected: int) -> void:
	for i in slots.size():
		var tint: Array = TINTS[i % TINTS.size()]
		var is_sel := i + 1 == selected
		for st in ["normal", "hover", "pressed"]:
			var sb := slots[i].get_theme_stylebox(st) as StyleBoxFlat
			if sb == null:
				continue
			if is_sel:
				sb.border_color = Color("#F58220")
				sb.set_border_width_all(5)
			else:
				sb.border_color = Color(tint[1])
				sb.set_border_width_all(3)
