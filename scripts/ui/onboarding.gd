extends CanvasLayer
## Онбординг поверх любого экрана: вводные страницы, интро темы, фигурные комнаты.
## Все строки через Loc, диаграммы рисуются из data/onboarding.json (без запечённого текста).
const BTN := preload("res://ui/btn_primary.tscn")
## Портреты VN: assets/portraits/<id>.png, фолбэк — assets/art/common/ и art/<тема>/
const PORTRAIT_DIR := "res://assets/portraits/"
const ART_COMMON := "res://assets/art/common/"
const REGION_BG := [Color("#EFE0F5"), Color("#E8F5E9"), Color("#FFF9C4"), Color("#E3F2FD")]
const REGION_LN := [Color("#B98FC9"), Color("#4CAF50"), Color("#FBC02D"), Color("#42A5F5")]
## Та же палитра, что у трейла в игре: чипы интро выглядят как игровые карточки.
const TINTS := [
	["#DCEBFA", "#7FB3E0"],
	["#FADCE3", "#E08FA5"],
	["#E4F5DC", "#9CC98A"],
	["#FBEEDC", "#D9B380"],
	["#EFE0F5", "#B98FC9"],
	["#DCF3F0", "#82C4BC"],
]
var _root: Control = null
var _box: VBoxContainer = null
var _dots: HBoxContainer = null
var _pages: Array = []
var _pi := 0
var _cb: Callable
var _mode := ""
var _t_act := 0
var _t_ti := 0
var _onb: Dictionary = {}
## DEV: тема -> подводка B (визуальная новелла) вместо карточки.
## Позже: сюда попадают темы с VN-артом (vn_bg в onboarding.json).
const VN_THEMES := {
	"coffee": true, "souvenirs": true, "garden": true, "sea": true, "toys": true, "sweets": true,
	"japanese": true, "books": true, "hiking": true, "coins": true, "cattoys": true, "school": true,
	"boardgames": true, "tableware": true, "locker": true, "sketches": true, "dorm": true, "study": true, "sport": true,
	"suitcases": true, "consoles": true, "photos": true, "wardrobe": true, "plants": true, "stationery": true,
	"instruments": true, "library": true, "tools": true,
	"districts": true, "cityparks": true, "port": true, "hospital": true, "botanical": true, "construction": true,
	"museum": true, "warehouse": true, "festival": true, "openspace": true, "expo": true, "dreamhouse": true
}
## DEV-ВРЕМЕННО: показывать подводку каждый раз (не только первый запуск темы).
## Убрать (false), когда подводка B будет готова для прода.
const DEV_THEME_INTRO_ALWAYS := true
var _vn_root: Control = null
var _vn_left: TextureRect = null
var _vn_right: TextureRect = null
var _vn_bgimg: TextureRect = null
var _vn_name: Label = null
var _vn_text: Label = null
var _vn_btn: Button = null
var _vn_lines: Array = []
var _vn_i := 0
var _vn_panel: PanelContainer = null
var _vn_key := ""
## Учёт безопасной зоны: кнопка VN не должна заезжать под домашний индикатор снизу.
var _safe: RefCounted = null

func _ready() -> void:
	layer = 95
	_safe = load("res://scripts/ui/safe_area.gd").new(self)
	_safe.changed.connect(_on_safe_changed)
	SaveSystem.setting_changed.connect(_on_setting_changed)

func _on_safe_changed(_top: float, _bottom: float) -> void:
	if _vn_root != null and _vn_root.visible:
		_layout_vn()

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	var any_visible := (_root != null and _root.visible) or (_vn_root != null and _vn_root.visible)
	if not any_visible:
		return
	match _mode:
		"intro":
			_render_page()
		"theme":
			if _vn_root != null and _vn_root.visible:
				_render_vn()
			else:
				_render_theme()
		"jigsaw":
			_render_jigsaw()

## Публичный доступ к данным onboarding.json (board берёт оттуда vn_bg для фона доски).
func get_data() -> Dictionary:
	return _data()

func _data() -> Dictionary:
	if _onb.is_empty():
		var p := "res://data/onboarding.json"
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			if f != null:
				var t := f.get_as_text()
				f.close()
				var d: Variant = JSON.parse_string(t)
				if d is Dictionary:
					_onb = d
	return _onb

func show_intro(cb: Callable) -> void:
	_mode = "intro"; _cb = cb; _pi = 0
	_pages = _data().get("pages", []) as Array
	_open(); _render_page()
	Campaign.prepare_theme(0, 0)

func show_theme_intro(act: int, ti: int, cb: Callable) -> void:
	var key := Levels.get_theme_id(act, ti)
	if not (_data().get("themes", {}) as Dictionary).has(key):
		SaveSystem.set_setting("theme_intro_%d_%d" % [act, ti], true)
		cb.call_deferred()
		return
	_mode = "theme"; _cb = cb; _t_act = act; _t_ti = ti
	if VN_THEMES.has(key):
		# Уже показываем эту же тему — не перезапускаем диалог (защита от двойного запуска карта→доска).
		if _vn_root != null and _vn_root.visible and _vn_key == key:
			return
		_vn_i = 0
		_open_vn()
		_render_vn()
	else:
		_open(); _render_theme()
	Campaign.prepare_theme(act, ti)

## Показывать ли подводку темы перед уровнем (вызывается из карты и доски).
func theme_intro_needed(act: int, ti: int) -> bool:
	if DEV_THEME_INTRO_ALWAYS and VN_THEMES.has(Levels.get_theme_id(act, ti)):
		return true
	return not SaveSystem.get_setting("theme_intro_%d_%d" % [act, ti], false)

func show_jigsaw(cb: Callable) -> void:
	_mode = "jigsaw"; _cb = cb
	_open(); _render_jigsaw()

func _open() -> void:
	if _root == null:
		_shell()
	_root.visible = true

func _close() -> void:
	if _root != null:
		_root.visible = false
	if _vn_root != null:
		_vn_root.visible = false
	set_process_unhandled_input(false)

func _shell() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.10, 0.20, 0.55)
	_root.add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(920, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFFDF6")
	bg.border_color = Color("#2B2B2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(36)
	bg.set_content_margin_all(48)
	card.add_theme_stylebox_override("panel", bg)
	center.add_child(card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 24)
	card.add_child(_box)

func _clear() -> void:
	for ch in _box.get_children():
		ch.queue_free()

func _badge(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color("#5B4632"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#F5C542")
	sb.border_color = Color("#2B2B2B")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 24; sb.content_margin_right = 24
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	l.add_theme_stylebox_override("normal", sb)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func _text(key: String, size: int = 34) -> Label:
	var l := Label.new()
	l.text = Loc.t(key)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("#3A2E25"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _btn(key: String, cb: Callable) -> Button:
	var b: Button = BTN.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.set_variant("orange")
	b.set_label(Loc.t(key))
	b.set_label_size(36)
	b.set_min_size(820, 110)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	return b

func _render_page() -> void:
	_clear()
	var p: Dictionary = _pages[_pi]
	_box.add_child(_badge(Loc.t(str(p.get("badge", "")))))
	if p.has("art"):
		var tr := TextureRect.new()
		var path := ART_COMMON + "akane.png" if str(p["art"]) == "akane_adult" else str(p["art"])
		if ResourceLoader.exists(path):
			tr.texture = load(path)
		tr.custom_minimum_size = Vector2(0, 420)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_box.add_child(tr)
	if p.has("diagram"):
		var d: Dictionary = (_data().get("diagrams", {}) as Dictionary).get(str(p["diagram"]), {})
		_box.add_child(_diagram(d))
	_box.add_child(_text(str(p.get("text", ""))))
	_box.add_child(_btn(str(p.get("btn", "onb.next")), _next))
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 12)
	_box.add_child(_dots)
	for i in _pages.size():
		var dot := Panel.new()
		var on := i == _pi
		dot.custom_minimum_size = Vector2(44 if on else 20, 20)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#F58220") if on else Color("#D8D2C6")
		sb.set_corner_radius_all(10)
		dot.add_theme_stylebox_override("panel", sb)
		_dots.add_child(dot)

func _next() -> void:
	if _pi < _pages.size() - 1:
		_pi += 1
		_render_page()
	else:
		SaveSystem.set_setting("onboarding_done", true)
		_close()
		if _cb.is_valid():
			_cb.call()

func _render_theme() -> void:
	_clear()
	var tid := Levels.get_theme_name(_t_act, _t_ti)
	var key := Levels.get_theme_id(_t_act, _t_ti)
	if _t_act == 0:
		_box.add_child(_badge(Loc.tf("onb.prologue_badge", [tid])))
	else:
		_box.add_child(_badge(Loc.tf("onb.act_badge", [_t_act, tid])))
	_box.add_child(_text("theme." + key + ".narr", 32))
	var th: Dictionary = (_data().get("themes", {}) as Dictionary).get(key, {})
	for d in (th.get("dialogue", []) as Array):
		_box.add_child(_dialogue_row(d))
	_box.add_child(_chips(Levels.get_theme_items(_t_act, _t_ti)))
	_box.add_child(_btn("onb.play", _finish_theme))

func _finish_theme() -> void:
	SaveSystem.set_setting("theme_intro_%d_%d" % [_t_act, _t_ti], true)
	_close()
	if _cb.is_valid():
		_cb.call()

## --- Подводка B: визуальная новелла (фон + персонажи по краям + диалог) ---

func _open_vn() -> void:
	if _vn_root == null:
		_shell_vn()
	if not _vn_root.visible:
		_vn_i = 0
	_vn_root.visible = true
	# Страховочный слой: пока VN виден, ловим клик/тап на уровне _unhandled_input ДО того,
	# как он дойдёт до доски под оверлеем — и помечаем обработанным, чтобы доска его не получила.
	# gui_input и кнопка при этом работают как раньше; двойного листания нет, т.к. после
	# set_input_as_handled() событие дальше не идёт, а сам gui_input листает только по «своему» клику.
	set_process_unhandled_input(true)
	_layout_vn()

func _unhandled_input(event: InputEvent) -> void:
	if _vn_root == null or not _vn_root.visible:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_vn_next()
		get_viewport().set_input_as_handled()
		return
	var scr := event as InputEventScreenTouch
	if scr != null and scr.pressed:
		_vn_next()
		get_viewport().set_input_as_handled()

func _shell_vn() -> void:
	_vn_root = Control.new()
	_vn_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vn_root.mouse_filter = Control.MOUSE_FILTER_STOP
	# Классика визуальных новелл: клик в любом месте листает реплику, не только по кнопке.
	_vn_root.gui_input.connect(_on_vn_gui_input)
	add_child(_vn_root)
	# Адаптивная компоновка: пересчитываем пропорции при смене размера вьюпорта (aspect=expand).
	if not get_viewport().size_changed.is_connected(_layout_vn):
		get_viewport().size_changed.connect(_layout_vn)
	_vn_bgimg = TextureRect.new()
	_vn_bgimg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vn_bgimg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vn_bgimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vn_bgimg.stretch_mode = TextureRect.STRETCH_SCALE
	_vn_root.add_child(_vn_bgimg)
	# Затемнение между фоном и персонажами: без vn_bg темы фоном остаётся карта
	# под оверлеем — дим убирает блики кнопок из-под спрайтов, сцена читается.
	var dim := ColorRect.new()
	dim.name = "VnDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.05, 0.03, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vn_root.add_child(dim)
	_vn_left = _vn_char()
	_vn_left.anchor_left = 0.0
	_vn_left.anchor_right = 0.0
	_vn_left.anchor_top = 1.0
	_vn_left.anchor_bottom = 1.0
	_vn_left.offset_left = 8
	_vn_left.offset_right = 560
	_vn_left.offset_top = -1280
	_vn_left.offset_bottom = -380
	_vn_root.add_child(_vn_left)
	_vn_right = _vn_char()
	_vn_right.anchor_left = 1.0
	_vn_right.anchor_right = 1.0
	_vn_right.anchor_top = 1.0
	_vn_right.anchor_bottom = 1.0
	_vn_right.offset_left = -560
	_vn_right.offset_right = -8
	_vn_right.offset_top = -1280
	_vn_right.offset_bottom = -380
	_vn_root.add_child(_vn_right)
	var panel := PanelContainer.new()
	_vn_panel = panel
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -470
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.20, 0.14, 0.09, 0.94)
	# Без скругления: подложка идёт от верха диалога до самого низа экрана,
	# кнопка рисуется поверх неё (см. _layout_vn: низ панели = край экрана).
	psb.content_margin_left = 48
	psb.content_margin_right = 48
	psb.content_margin_top = 30
	psb.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", psb)
	_vn_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	_vn_name = Label.new()
	_vn_name.add_theme_font_size_override("font_size", 34)
	_vn_name.add_theme_color_override("font_color", Color("#F58220"))
	vb.add_child(_vn_name)
	_vn_text = Label.new()
	_vn_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vn_text.add_theme_font_size_override("font_size", 38)
	_vn_text.add_theme_color_override("font_color", Color("#FFF3E2"))
	vb.add_child(_vn_text)
	# VN-кнопка — обычный Button (не BtnPrimary): её слой Box (HBoxContainer, mouse_filter=STOP)
	# перехватывает клики по центру, где Label не горит. Обычный Button гарантированно ловит клик.
	_vn_btn = Button.new()
	_vn_btn.text = Loc.t("onb.next")
	_vn_btn.add_theme_font_size_override("font_size", 40)
	_vn_btn.custom_minimum_size = Vector2(820, 110)
	_vn_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var nbs := StyleBoxFlat.new()
	nbs.bg_color = Color("#F58220")
	nbs.set_corner_radius_all(26)
	nbs.set_border_width_all(4)
	nbs.border_color = Color(0.09, 0.07, 0.06, 1)
	nbs.shadow_color = Color(0.09, 0.07, 0.06, 1)
	nbs.shadow_size = 7
	nbs.shadow_offset = Vector2(0, 7)
	nbs.content_margin_top = 18
	nbs.content_margin_bottom = 24
	nbs.content_margin_left = 36
	nbs.content_margin_right = 36
	_vn_btn.add_theme_stylebox_override("normal", nbs)
	var hbs := nbs.duplicate() as StyleBoxFlat
	hbs.bg_color = Color("#FF9A3D")
	_vn_btn.add_theme_stylebox_override("hover", hbs)
	var pbs := nbs.duplicate() as StyleBoxFlat
	pbs.bg_color = Color("#D96E12")
	pbs.shadow_size = 2
	pbs.shadow_offset = Vector2(0, 2)
	_vn_btn.add_theme_stylebox_override("pressed", pbs)
	_vn_btn.add_theme_color_override("font_color", Color.WHITE)
	_vn_btn.pressed.connect(_vn_next)
	# Кнопка живёт ОТДЕЛЬНО от панели текста и всегда на одном расстоянии от низа
	# экрана; панель растёт вверх от неё (длинный текст расширяет подложку только вверх).
	_vn_root.add_child(_vn_btn)
	_layout_vn()

## Адаптивная компоновка VN под текущий viewport (aspect=expand даёт разную высоту на устройствах).
## Панель диалога — доля высоты экрана. Персонажи крупно (высота ~62% экрана) и ближе
## к центру: макушки ~30% сверху, низ — за панелью диалога. Ширина — из ПРОПОРЦИЙ спрайта
## (w/h текстуры), чтобы не было «сдавленности» (STRETCH_SCALE в чужой rect растягивает фигуру).
## Внутренние края на 1080: бариста ~480, Аканэ от ~600 — лёгкое касание плечами допустимо.
func _layout_vn() -> void:
	if _vn_root == null or _vn_left == null or _vn_right == null or not _vn_root.is_inside_tree():
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	var w: float = vp.x
	var h: float = vp.y
	# Кнопка — всегда на одном расстоянии от низа (фиксированный отступ 36px),
	# текст с подложкой расширяется ТОЛЬКО вверх от кнопки: низ панели приклеен
	# к верху кнопки, верх панели двигается по высоте текста (с потолком).
	var btn_bottom_gap: float = 36.0
	var btn_h: float = 110.0
	var btn_top: float = h - btn_bottom_gap - btn_h
	# Отступ снизу: домашний индикатор/скругления. Подложка всё равно идёт
	# до самого низа экрана (offset_bottom=0) — поднимаем только кнопку.
	var bottom_inset: float = _safe.bottom() if _safe != null else 0.0
	if _vn_btn != null:
		_vn_btn.anchor_left = 0.5
		_vn_btn.anchor_right = 0.5
		_vn_btn.anchor_top = 1.0
		_vn_btn.anchor_bottom = 1.0
		_vn_btn.offset_left = -410.0
		_vn_btn.offset_right = 410.0
		_vn_btn.offset_top = btn_top - h
		_vn_btn.offset_bottom = -(btn_bottom_gap + bottom_inset)
	if _vn_panel != null:
		# Подложка — от верха диалога до САМОГО низа экрана сплошняком (кнопка
		# поверх неё): offset_bottom = 0. Высота текста считается по реальной
		# высоте имени+текста (combined minimum size после layout).
		var need_h: float = 470.0
		if _vn_text != null and _vn_name != null and _vn_text.size.x > 10.0:
			var text_min: Vector2 = _vn_text.get_combined_minimum_size()
			var name_min: Vector2 = _vn_name.get_combined_minimum_size()
			need_h = 60.0 + name_min.y + 12.0 + text_min.y + 24.0
		var max_text_h: float = h * 0.55
		var text_h: float = clampf(need_h, 300.0, max_text_h)
		_vn_panel.offset_bottom = 0.0
		_vn_panel.offset_top = -(text_h + btn_bottom_gap + btn_h + 6.0)
	var rect_h: float = h * 0.55
	var top_y: float = h * 0.34
	_place_vn_char(_vn_left, rect_h, top_y, h, w, true)
	# Правый персонаж обычно кот в коробке: его спрайт шире/ниже — ставим ниже и меньше,
	# чтобы не выглядел размером с торс человека и не перекрывал левого.
	# Нормируем по ширине: у кота aspect >1 — высоту rect выбираем так, чтобы
	# ширина кота составляла ~60% ширины левого спрайта (а не полную высоту).
	var right_rect_h: float = rect_h * 0.72
	if _vn_left != null and _vn_left.texture != null and _vn_right != null and _vn_right.texture != null:
		var lt: Vector2 = _vn_left.texture.get_size()
		var rt: Vector2 = _vn_right.texture.get_size()
		if lt.y > 0.0 and rt.y > 0.0 and rt.x > 0.0:
			var left_w: float = rect_h * (lt.x / lt.y)
			var right_w_target: float = left_w * 0.52
			right_rect_h = right_w_target / (rt.x / rt.y)
	right_rect_h = clampf(right_rect_h, rect_h * 0.30, rect_h * 0.72)
	_place_vn_char(_vn_right, right_rect_h, top_y + (h - top_y) * 0.22, h, w, false)

func _place_vn_char(tr: TextureRect, rect_h: float, top_y: float, vh: float, vw: float, is_left: bool) -> void:
	var aspect: float = 0.45
	if tr.texture != null:
		var ts: Vector2 = tr.texture.get_size()
		if ts.y > 0.0:
			aspect = ts.x / ts.y
	var char_w: float = rect_h * aspect
	tr.anchor_left = 0.0
	tr.anchor_right = 0.0
	tr.anchor_top = 1.0
	tr.anchor_bottom = 1.0
	# Внутренний край — на 52% ширины экрана от левого края: лёгкое перекрытие спрайтов
	# (правый рисуется поверх левого), персонажи почти вплотную.
	# Якоря левые у обоих: спрайты видны только внутри viewport-дома, за краями экрана не рисуются.
	var inner: float = vw * 0.52
	if is_left:
		tr.offset_right = inner
		tr.offset_left = inner - char_w
	else:
		tr.offset_left = vw - inner
		tr.offset_right = vw - inner + char_w
	tr.offset_top = top_y - vh
	tr.offset_bottom = top_y - vh + rect_h

func _vn_char() -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# SCALE: спрайт растягивается точно под свой прямоугольник (552x900, пропорции ~0.61,
	# у спрайтов 466x512 ~0.91 — лёгкое вертикальное сжатие непринципиально).
	# COVERED обрезал спрайт по бокам внутри прямоугольника и оставлял видимой границу
	# полупрозрачного блока (контур персонажа на фоне стены). KEEP_ASPECT_CENTERED
	# оставлял голову на 40%+ экрана — SCALE-подгон высоты это чинит.
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _vn_portrait_tex(pid: String) -> Texture2D:
	var paths: Array[String] = []
	# Все сюжетные реплики сейчас используют только Аканэ и Микана.
	if pid == "akane" or pid.begins_with("akane_"):
		return load(ART_COMMON + "akane_full_cheerful.png") as Texture2D
	if pid == "mikan":
		return load(ART_COMMON + "mikan_vn.png") as Texture2D
	# Старый путь: assets/portraits/<id>.png (папки может не быть).
	paths.append(PORTRAIT_DIR + pid + ".png")
	# Портрет темы: assets/art/<тема>/<id>.png
	var theme_id: String = Levels.get_theme_id(_t_act, _t_ti)
	if theme_id != "":
		paths.append("res://assets/art/" + theme_id + "/" + pid + ".png")
	# Тематичный фолбэк баристы (тема может быть неизвестна при раннем вызове).
	if pid == "barista":
		paths.append("res://assets/art/coffee/barista.png")
	# Микан в VN: новый Borderlands-спрайт mikan_vn.png идёт ПЕРВЫМ
	# (старый mikan.png в common — аниме-версия для главного меню).
	if pid == "mikan":
		paths.insert(0, ART_COMMON + "mikan_vn.png")
	# Общие персонажи: assets/art/common/<id>.png (akane_adult -> akane_vn.png).
	paths.append(ART_COMMON + pid + ".png")
	if pid == "akane_adult":
		paths.append(ART_COMMON + "akane_vn.png")
	# Варианты взрослой Аканэ (сетка по актам): akane_adult_2/3/4 -> akane_vn2/3/4.png.
	elif pid.begins_with("akane_adult_"):
		var suffix: String = pid.trim_prefix("akane_adult_")
		paths.append(ART_COMMON + "akane_vn" + suffix + ".png")
	for p in paths:
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null

func _render_vn() -> void:
	var key := Levels.get_theme_id(_t_act, _t_ti)
	var th: Dictionary = (_data().get("themes", {}) as Dictionary).get(key, {})
	var bg_path := str(th.get("vn_bg", ""))
	if bg_path != "" and ResourceLoader.exists(bg_path):
		_vn_bgimg.texture = load(bg_path)
	if key != _vn_key:
		# Смена темы — всегда с первой реплики.
		_vn_key = key
		_vn_i = 0
	_vn_lines = (th.get("dialogue", []) as Array).duplicate()
	_vn_i = clampi(_vn_i, 0, maxi(_vn_lines.size() - 1, 0))
	if _vn_lines.is_empty():
		_vn_name.text = Loc.t("theme." + key + ".name")
		_vn_text.text = Loc.t(str(th.get("narr", "")))
	else:
		var d: Dictionary = _vn_lines[_vn_i]
		_vn_name.text = Loc.t(str(d.get("speaker", "")))
		_vn_text.text = Loc.t(str(d.get("text", "")))
	var left_id := ""
	var right_id := ""
	for i in _vn_lines.size():
		var dd: Dictionary = _vn_lines[i]
		var pid := str(dd.get("portrait", ""))
		if i == 0:
			left_id = pid
		elif pid != left_id and right_id == "":
			right_id = pid
	if right_id == "" and _vn_lines.size() > 1:
		right_id = str((_vn_lines[1] as Dictionary).get("portrait", ""))
	_vn_left.texture = _vn_portrait_tex(left_id) if left_id != "" else null
	_vn_right.texture = _vn_portrait_tex(right_id) if right_id != "" else null
	var cur_id := ""
	if not _vn_lines.is_empty():
		cur_id = str((_vn_lines[_vn_i] as Dictionary).get("portrait", ""))
	_vn_left.modulate = Color.WHITE if cur_id == left_id else Color(0.55, 0.55, 0.55, 0.9)
	_vn_right.modulate = Color.WHITE if cur_id == right_id else Color(0.55, 0.55, 0.55, 0.9)
	_vn_btn.text = Loc.t("onb.play") if _vn_i >= _vn_lines.size() - 1 else Loc.t("onb.next")
	_layout_vn()
	# Перенос текста считается после layout — пересчитываем высоту панели след. кадром.
	await get_tree().process_frame
	_layout_vn()

func _vn_next() -> void:
	if _vn_i < _vn_lines.size() - 1:
		_vn_i += 1
		_render_vn()
	else:
		_finish_theme()

func _on_vn_gui_input(event: InputEvent) -> void:
	# Клик/тап по фону и персонажам тоже листает (кнопка ловит свой клик раньше и сама вызывает _vn_next).
	# На телефоне единственный реальный ивент — ScreenTouch; мышь приходит только эмуляцией,
	# но gui_input может её не увидеть, если эмулированный клик уже ушёл в _unhandled_input доски.
	# Поэтому событие обязательно помечаем обработанным — иначе тап протекает в доску под оверлеем
	# и запускает уровень вместо следующей реплики.
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_vn_next()
		get_viewport().set_input_as_handled()
		return
	var scr := event as InputEventScreenTouch
	if scr != null and scr.pressed:
		_vn_next()
		get_viewport().set_input_as_handled()

func _render_jigsaw() -> void:
	_clear()
	_box.add_child(_badge(Loc.t("onb.badge.jigsaw")))
	var d: Dictionary = (_data().get("diagrams", {}) as Dictionary).get("jigsaw", {})
	_box.add_child(_diagram(d))
	_box.add_child(_text("onb.jigsaw"))
	_box.add_child(_btn("onb.ok", _finish_jigsaw))

func _finish_jigsaw() -> void:
	SaveSystem.set_setting("jigsaw_intro_seen", true)
	_close()
	if _cb.is_valid():
		_cb.call()

func _dialogue_row(d: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(_portrait(str(d.get("portrait", "")), Loc.t(str(d.get("speaker", "")))))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sp := Label.new()
	sp.text = Loc.t(str(d.get("speaker", "")))
	sp.add_theme_font_size_override("font_size", 28)
	sp.add_theme_color_override("font_color", Color("#8B5A2B"))
	vb.add_child(sp)
	var tx := Label.new()
	tx.text = Loc.t(str(d.get("text", "")))
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_theme_font_size_override("font_size", 30)
	tx.add_theme_color_override("font_color", Color("#3A2E25"))
	vb.add_child(tx)
	row.add_child(vb)
	return row

func _portrait(id: String, speaker: String) -> Control:
	var path := PORTRAIT_DIR + id + ".png"
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(120, 120)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return tr
	var p := Panel.new()
	p.custom_minimum_size = Vector2(120, 120)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#F5C542")
	sb.set_corner_radius_all(60)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = speaker.substr(0, 1)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 48)
	l.add_theme_color_override("font_color", Color("#5B4632"))
	p.add_child(l)
	return p

## Чипы предметов как в игровом трейле: цветные, одного размера,
## с переносом на два ряда, если предметов больше шести.
func _chips(items: Array) -> Control:
	var wrap := VBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 12)
	var m := items.size()
	var rows := 1 if m <= 6 else 2
	var per := int(ceil(float(m) / float(rows)))
	var idx := 0
	for r in rows:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		for j in per:
			if idx >= m:
				break
			row.add_child(_chip(items[idx], idx))
			idx += 1
		wrap.add_child(row)
	return wrap

func _chip(it, i: int) -> Control:
	var tint: Array = TINTS[i % TINTS.size()]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(124, 140)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tint[0])
	sb.border_color = Color(tint[1])
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 8; sb.content_margin_right = 8
	sb.content_margin_top = 10; sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	var ic := TextureRect.new()
	var p := Levels.item_path(str(it))
	if ResourceLoader.exists(p):
		ic.texture = load(p)
	ic.custom_minimum_size = Vector2(72, 72)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(ic)
	var lb := Label.new()
	lb.text = Cfg.item_name(str(it))
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.clip_text = true
	lb.add_theme_font_size_override("font_size", 20)
	lb.add_theme_color_override("font_color", Color("#5B4632"))
	vb.add_child(lb)
	card.add_child(vb)
	return card

func _diagram(spec: Dictionary) -> Control:
	if spec.has("stars"):
		return _stars_diagram()
	var grid: Array = spec.get("grid", []) as Array
	var n := grid.size()
	if n == 0:
		return Control.new()
	var cs := 150
	var root := Control.new()
	root.custom_minimum_size = Vector2(n * cs, n * cs)
	root.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var items: Array = spec.get("items", []) as Array
	var regions: Array = spec.get("regions", []) as Array
	var hl_rows: Array = spec.get("hl_rows", []) as Array
	var hl_cols: Array = spec.get("hl_cols", []) as Array
	var hl_block: Array = spec.get("hl_block", []) as Array
	var conflict: Array = spec.get("conflict", []) as Array
	var notes: Dictionary = spec.get("notes", {}) as Dictionary
	for r in n:
		for c in n:
			var cell := Panel.new()
			cell.position = Vector2(c * cs, r * cs)
			cell.size = Vector2(cs - 6, cs - 6)
			var bg := Color("#FFFFFF")
			var ln := Color("#C9C2B4")
			if not regions.is_empty():
				var rid: int = int(regions[r][c])
				bg = REGION_BG[rid % REGION_BG.size()]
				ln = REGION_LN[rid % REGION_LN.size()]
			if hl_rows.has(r) or hl_cols.has(c):
				bg = Color("#FBEEDC"); ln = Color("#F58220")
			if hl_block.size() == 4 and r >= hl_block[0] and r <= hl_block[2] and c >= hl_block[1] and c <= hl_block[3]:
				bg = Color("#FBEEDC"); ln = Color("#F58220")
			for cf in conflict:
				if int(cf[0]) == r and int(cf[1]) == c:
					bg = Color("#FADCE3"); ln = Color("#E05263")
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.border_color = ln
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(8)
			cell.add_theme_stylebox_override("panel", sb)
			root.add_child(cell)
			var v: int = int(grid[r][c])
			if v > 0 and v <= items.size():
				var ic := TextureRect.new()
				var p := Levels.item_path(str(items[v - 1]))
				if ResourceLoader.exists(p):
					ic.texture = load(p)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_SCALE
				ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ic.set_anchors_preset(Control.PRESET_FULL_RECT)
				ic.offset_left = 18
				ic.offset_top = 18
				ic.offset_right = -18
				ic.offset_bottom = -18
				cell.add_child(ic)
			var nk := "%d,%d" % [r, c]
			if notes.has(nk):
				var ids: Array = notes[nk] as Array
				for k in ids.size():
					var nid: int = int(ids[k])
					if nid <= 0 or nid > items.size():
						continue
					var nt := TextureRect.new()
					var np := Levels.item_path(str(items[nid - 1]))
					if ResourceLoader.exists(np):
						nt.texture = load(np)
					nt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					nt.stretch_mode = TextureRect.STRETCH_SCALE
					nt.modulate = Color(1, 1, 1, 0.65)
					nt.mouse_filter = Control.MOUSE_FILTER_IGNORE
					nt.position = Vector2(6 + (k % 2) * 69, 6 + int(k / 2) * 69)
					nt.size = Vector2(63, 63)
					cell.add_child(nt)
	return root

func _stars_diagram() -> Control:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	for i in 3:
		var s := TextureRect.new()
		var p := "res://assets/ui/star_gold.png"
		if ResourceLoader.exists(p):
			s.texture = load(p)
		s.custom_minimum_size = Vector2(96, 96)
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(s)
	vb.add_child(row)
	for entry in [["hint_pay.png", "−1"], ["", "−1"]]:
		var r2 := HBoxContainer.new()
		r2.alignment = BoxContainer.ALIGNMENT_CENTER
		r2.add_theme_constant_override("separation", 12)
		if str(entry[0]) != "":
			var ic := TextureRect.new()
			var p := "res://assets/ui/" + str(entry[0])
			if ResourceLoader.exists(p):
				ic.texture = load(p)
			ic.custom_minimum_size = Vector2(48, 48)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r2.add_child(ic)
		else:
			var bad := Panel.new()
			bad.custom_minimum_size = Vector2(48, 48)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#E05263")
			sb.set_corner_radius_all(24)
			bad.add_theme_stylebox_override("panel", sb)
			var el := Label.new()
			el.text = "!"
			el.set_anchors_preset(Control.PRESET_FULL_RECT)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			el.add_theme_font_size_override("font_size", 32)
			el.add_theme_color_override("font_color", Color.WHITE)
			bad.add_child(el)
			r2.add_child(bad)
		var ml := Label.new()
		ml.text = str(entry[1])
		ml.add_theme_font_size_override("font_size", 40)
		ml.add_theme_color_override("font_color", Color("#E05263"))
		r2.add_child(ml)
		vb.add_child(r2)
	return vb
