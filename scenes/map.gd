extends Control
## Карта жизни: вкладки актов, карточки тем, кнопки сложностей со звёздами
## и замками. Все кнопки — из кита ui/; иконки — картинки из assets/ui/.

## DEV-ВРЕМЕННО: все акты и уровни открыты (не нужно проходить всё подряд).
## Поставить false перед релизом — вернутся гейты: акт по звёздам Пролога, тема/уровень по цепочке.
const DEV_UNLOCK_ALL := true
var STAR_GATE := 36
const DIFF_KEYS := ["map.diff_easy", "map.diff_medium", "map.diff_hard"]
const BTN_SCENE := preload("res://ui/btn_primary.tscn")
const BTN_ICON_SCENE := preload("res://ui/btn_icon.tscn")
const BTN_LEVEL_SCENE := preload("res://ui/btn_level.tscn")
const PLANNED_ACTS := 4  # Пролог + Акт 1..3; будущие акты — серые вкладки с замком

var _badges: RefCounted
var _box: VBoxContainer
var _stars_label: Label
var _gate_label: Label
var _act := 0
var _tab_btns := {}

func _ready() -> void:
	STAR_GATE = Cfg.star_gate()
	SaveSystem.setting_changed.connect(_on_setting_changed)
	# Вкладка карты запоминается в GameState.map_tab (обновляется в _switch_tab):
	# после выхода из уровня карта открывается там, где был пользователь,
	# а не на последнем запущенном уровне (GameState.act).
	_act = clampi(GameState.map_tab, 0, Levels.act_count() - 1)
	_build()

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang" or _box == null:
		return
	var t := get_node_or_null("MapTitle") as Label
	if t != null:
		t.text = Loc.t("map.title")
	_rebuild()

func _build() -> void:
	_badges = load("res://scripts/board/board_badges.gd").new()
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = SkyBg.make(1080, 1920)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Интерактивный UI кладём внутрь SafeAreaContainer. ВАЖНО: MarginContainer
	# раскладывает детей сам и игнорирует их ручные offset'ы, поэтому внешние
	# поля (бывшие offset_* = 30) передаём через extra_* — они суммируются с
	# safe-area (на телефоне с вырезом отступ станет 30 + notch).
	var safe := SafeAreaContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.extra_left = 30
	safe.extra_top = 30
	safe.extra_right = 30
	safe.extra_bottom = 30
	add_child(safe)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 18)
	safe.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root.add_child(header)
	var back: BtnIcon = BTN_ICON_SCENE.instantiate()
	back.set_icon_file("res://assets/ui/arrow_back.png")
	back.set_variant("round")
	back.set_min_size(112, 112)
	back.pressed.connect(_on_back)
	header.add_child(back)
	var title := Label.new()
	title.text = Loc.t("map.title")
	title.name = "MapTitle"
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#5B4632"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var stars_box := HBoxContainer.new()
	stars_box.add_theme_constant_override("separation", 8)
	header.add_child(stars_box)
	var star_ic := TextureRect.new()
	star_ic.texture = load("res://assets/ui/star_gold.png")
	star_ic.custom_minimum_size = Vector2(44, 44)
	star_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars_box.add_child(star_ic)
	_stars_label = Label.new()
	_stars_label.add_theme_font_size_override("font_size", 40)
	_stars_label.add_theme_color_override("font_color", Color("#5B4632"))
	stars_box.add_child(_stars_label)
	header.add_child(SettingsUi.make_gear())
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	root.add_child(tabs)
	for a in maxi(Levels.act_count(), PLANNED_ACTS):
		var tb := _kit_btn("", _switch_tab.bind(a), 34, 0, 80)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tb)
		_tab_btns[a] = tb
	_gate_label = Label.new()
	_gate_label.add_theme_font_size_override("font_size", 30)
	_gate_label.add_theme_color_override("font_color", Color("#7A6A55"))
	root.add_child(_gate_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 22)
	scroll.add_child(_box)
	_rebuild()

func _theme_base(ti: int) -> int:
	var b := 0
	for p in ti:
		b += Levels.theme_level_count(_act, p)
	return b

func _rebuild() -> void:
	_refresh_tabs()
	for ch in _box.get_children():
		ch.queue_free()
	var total: int = Levels.level_count(_act)
	var stars: int = SaveSystem.get_total_stars(_act)
	_stars_label.text = "%d/%d" % [stars, total * 3]
	var stars0: int = SaveSystem.get_total_stars(0)
	if DEV_UNLOCK_ALL:
		_gate_label.text = Levels.act_name(_act)
	elif _act == 0:
		if Levels.act_count() > 1 and stars0 >= STAR_GATE:
			_gate_label.text = Loc.t("map.act_open")
		elif Levels.act_count() > 1:
			_gate_label.text = Loc.tf("map.act_gate", [STAR_GATE - stars0, STAR_GATE])
		else:
			_gate_label.text = Loc.t("map.act_soon")
	else:
		_gate_label.text = Levels.act_name(_act)
	for ti in Levels.theme_count(_act):
		_box.add_child(_make_theme_card(ti))

func _act_tab_label(a: int) -> String:
	if a == 0:
		return Loc.t("act.0.short")
	return Loc.tf("act.name", [a])

func _refresh_tabs() -> void:
	for a in _tab_btns:
		var b: BtnPrimary = _tab_btns[a]
		var locked: bool = not DEV_UNLOCK_ALL and int(a) > 0 and (Levels.act_count() <= int(a) or SaveSystem.get_total_stars(0) < STAR_GATE)
		var active: bool = int(a) == _act
		b.set_enabled(not locked)
		b.set_label(_act_tab_label(int(a)))
		# Активный акт — широкая оранжевая вкладка; пройденные и будущие — узкие.
		b.size_flags_stretch_ratio = 2.2 if active else 1.0
		b.set_variant("orange" if (active and not locked) else "neutral")
		if locked:
			b.set_icon_file("res://assets/ui/lock.png")
		else:
			b.set_icon(null)

func _switch_tab(a: int) -> void:
	if not DEV_UNLOCK_ALL and a > 0 and (Levels.act_count() <= a or SaveSystem.get_total_stars(0) < STAR_GATE):
		return
	if DEV_UNLOCK_ALL and Levels.act_count() <= a:
		return
	_act = a
	GameState.map_tab = a
	_rebuild()

func _make_theme_card(ti: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("#FFF9EC")
	cs.border_color = Color("#8B5A2B")
	cs.set_border_width_all(4)
	cs.set_corner_radius_all(20)
	cs.set_content_margin_all(20)
	card.add_theme_stylebox_override("panel", cs)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vbox.add_child(head)
	var emblem := TextureRect.new()
	emblem.custom_minimum_size = Vector2(88, 88)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.texture = _emblem_tex(ti)
	head.add_child(emblem)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	var name_l := Label.new()
	name_l.text = Levels.get_theme_name(_act, ti)
	name_l.add_theme_font_size_override("font_size", 40)
	name_l.add_theme_color_override("font_color", Color("#5B4632"))
	names.add_child(name_l)
	var base: Dictionary = Levels.get_level(_act, ti, 0)
	var sub_l := Label.new()
	sub_l.text = "%d×%d · %s" % [int(base.get("size", 4)), int(base.get("size", 4)),
		Loc.t("map.term.jigsaw") if str(base.get("region_type", "classic")) == "jigsaw" else Loc.t("map.term.classic")]
	sub_l.add_theme_font_size_override("font_size", 26)
	sub_l.add_theme_color_override("font_color", Color("#9AA0A6"))
	names.add_child(sub_l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)
	var theme_unlocked := _theme_unlocked(ti)
	var cnt := Levels.theme_level_count(_act, ti)
	var bidx := _theme_base(ti)
	for d in cnt:
		var idx: int = bidx + d
		var unlocked: bool = DEV_UNLOCK_ALL or (theme_unlocked and (d == 0 or SaveSystem.is_level_completed(_act, idx - 1)))
		var bl: BtnLevel = BTN_LEVEL_SCENE.instantiate()
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.pressed.connect(_on_level.bind(idx))
		if not unlocked:
			bl.set_locked(true)
		else:
			bl.set_label(Loc.t(DIFF_KEYS[d]) if d < DIFF_KEYS.size() else str(d))
			bl.set_stars(SaveSystem.get_stars(_act, idx))
		row.add_child(bl)
	return card

func _theme_unlocked(ti: int) -> bool:
	if ti == 0:
		return true
	var prev_cnt := Levels.theme_level_count(_act, ti - 1)
	var prev_base := _theme_base(ti - 1)
	for d in prev_cnt:
		if not SaveSystem.is_level_completed(_act, prev_base + d):
			return false
	return true

func _emblem_tex(ti: int) -> Texture2D:
	var items: Array = Levels.get_theme_items(_act, ti)
	if items.is_empty():
		return _badges.badge(ti + 1)
	var tex: Texture2D = Levels.item_texture(str(items[0]))
	if tex != null:
		return tex
	return _badges.badge(ti + 1)

func _on_level(idx: int) -> void:
	var ti := _theme_of_flat(idx)
	var theme_base: int = _theme_base(ti)
	var is_easy: bool = idx == theme_base
	if is_easy and Onboarding.theme_intro_needed(_act, ti):
		Onboarding.show_theme_intro(_act, ti, func(): _go_level(idx))
	else:
		_go_level(idx)

func _go_level(idx: int) -> void:
	GameState.came_from_map = true
	GameState.start_story(_act, idx)
	get_tree().change_scene_to_file("res://scenes/board.tscn")

func _theme_of_flat(idx: int) -> int:
	var acc := 0
	for ti in Levels.theme_count(_act):
		acc += Levels.theme_level_count(_act, ti)
		if idx < acc:
			return ti
	return 0

func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _kit_btn(label: String, cb: Callable, font_size: int, w: float, h: float) -> BtnPrimary:
	var b: BtnPrimary = BTN_SCENE.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.set_variant("neutral")
	b.set_label(label)
	b.set_label_size(font_size)
	b.set_min_size(w, h)
	b.pressed.connect(cb)
	return b
