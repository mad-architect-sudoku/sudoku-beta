extends Control
## Главное меню: кнопки из кита, прогресс-бар, финальный экран.
const BTN_SCENE := preload("res://ui/btn_primary.tscn")
const MAIN_RECTS := {
	# Главный путь — шире/выше и выше (иерархия: Сюжет >> остальные).
	# Низ стопа поднят: до панели прогресса (1700) остаётся явный зазор.
	"BtnStory": Rect2(80, 1140, 920, 140),
	"BtnMap": Rect2(110, 1296, 860, 116),
	"BtnFree": Rect2(110, 1428, 860, 116),
	"BtnDaily": Rect2(110, 1560, 860, 116),
}
const MAIN_VARIANT := {
	"BtnStory": "orange", "BtnMap": "neutral",
	"BtnFree": "neutral", "BtnDaily": "neutral",
}

var _finale: Control = null
var _finale_title: Label = null
var _finale_stats: Label = null
var _finale_teaser: Label = null
var _finale_free: BtnPrimary = null
var _finale_close: BtnPrimary = null
var _main := {}
var _safe: RefCounted = null
var _top_inset: float = 0.0

## Базовые Y-координаты верхних элементов сцены: к ним добавляется safe-area отступ.
const BASE_BTN_COINS_Y := 12.0
const BASE_GEAR_OFFSET_TOP := 12.0

const LOGO_RU := preload("res://assets/art/common/logo_ru.png")
const LOGO_EN := preload("res://assets/art/common/logo_en.png")

func _ready() -> void:
	_safe = load("res://scripts/ui/safe_area.gd").new(self)
	_safe.changed.connect(_on_safe_changed)
	_refresh_logo()
	_migrate_main_buttons()
	_build_coin_pill()
	var g: BaseButton = $BtnSettings
	SettingsUi.style_gear(g)
	$Tagline.text = Loc.t("menu.tagline")
	_refresh_map_free()
	_refresh_story()
	_refresh_daily()
	_refresh_progress()
	_apply_safe_area()

## Опускает верхний ряд (монеты, шестерёнка) ниже выреза камеры и заодно
## сдвигает статичные арт-элементы (Akane, Logo) — фон Bg не трогаем.
func _apply_safe_area() -> void:
	_top_inset = _safe.top() if _safe != null else 0.0
	var g: BaseButton = get_node_or_null("BtnSettings") as BaseButton
	if g != null:
		var gs: int = SettingsUi.GEAR_SIZE
		g.anchor_left = 1.0
		g.anchor_right = 1.0
		g.offset_left = -(gs + 20)
		g.offset_right = -20
		g.offset_top = BASE_GEAR_OFFSET_TOP + _top_inset
		g.offset_bottom = BASE_GEAR_OFFSET_TOP + gs + _top_inset
	var coins := get_node_or_null("BtnCoins") as Control
	if coins != null:
		coins.position = Vector2(20, BASE_BTN_COINS_Y + _top_inset)

func _on_safe_changed(_top: float, _bottom: float) -> void:
	_apply_safe_area()
	_refresh_logo()
	_migrate_main_buttons()
	_build_coin_pill()
	var g: BaseButton = $BtnSettings
	SettingsUi.style_gear(g)
	var gs: int = SettingsUi.GEAR_SIZE
	g.anchor_left = 1.0
	g.anchor_right = 1.0
	g.offset_left = -(gs + 20)
	g.offset_right = -20
	g.offset_top = 12
	g.offset_bottom = 12 + gs
	$Tagline.text = Loc.t("menu.tagline")
	_refresh_map_free()
	_refresh_story()
	_refresh_daily()
	_refresh_progress()

func _migrate_main_buttons() -> void:
	for nm in MAIN_RECTS:
		var old := get_node_or_null(nm)
		if old != null:
			old.name = nm + "_legacy"
			old.queue_free()
		var b: BtnPrimary = BTN_SCENE.instantiate()
		if b.get_script() == null:
			b.set_script(preload("res://ui/btn_primary.gd"))
		b.name = nm
		add_child(b)
		var r: Rect2 = MAIN_RECTS[nm]
		b.position = r.position
		b.set_min_size(r.size.x, r.size.y)
		b.set_variant(MAIN_VARIANT[nm])
		match nm:
			"BtnStory": b.pressed.connect(_on_btn_story_pressed)
			"BtnMap": b.pressed.connect(_on_btn_map_pressed)
			"BtnFree": b.pressed.connect(_on_btn_free_pressed)
			"BtnDaily": b.pressed.connect(_on_btn_daily_pressed)
		_main[nm] = b
	_main["BtnStory"].set_icon_file("res://assets/ui/icon_play.png")
	_main["BtnMap"].set_icon_file("res://assets/ui/icon_map.png")
	_main["BtnFree"].set_icon_file("res://assets/ui/icon_dice.png")
	_main["BtnDaily"].set_icon_file("res://assets/ui/icon_calendar.png")
	_main["BtnStory"].set_icon_size(80)
	_main["BtnStory"].set_label_size(48)
	_main["BtnMap"].set_icon_size(70)
	_main["BtnFree"].set_icon_size(62)
	_main["BtnDaily"].set_icon_size(62)
	SaveSystem.setting_changed.connect(_on_setting_changed)

func _refresh_logo() -> void:
	var logo := get_node_or_null("Logo") as TextureRect
	if logo != null:
		logo.texture = LOGO_EN if Loc.lang() == "en" else LOGO_RU

func _build_coin_pill() -> void:
	var old := get_node_or_null("BtnCoins")
	if old != null:
		old.name = "BtnCoins_legacy"
		old.queue_free()
	var c: BtnPrimary = BTN_SCENE.instantiate()
	if c.get_script() == null:
		c.set_script(preload("res://ui/btn_primary.gd"))
	c.name = "BtnCoins"
	add_child(c)
	c.position = Vector2(20, BASE_BTN_COINS_Y + _top_inset)
	c.set_fixed_size(280, 112)
	c.set_variant("orange")
	c.set_icon_file("res://assets/ui/coin.png")
	c.set_icon_right_file("res://assets/ui/plus.png")
	c.set_icon_size(64)
	c.set_icon_right_size(46)
	c.set_label(str(SaveSystem.get_coins()))
	c.set_label_size(48)
	c.pressed.connect(_on_btn_coins_pressed)

## Первая непройденная клетка сюжета по всем открытым актам: [act, idx] или [-1, -1].
func _first_incomplete_story() -> Array:
	for a in Levels.act_count():
		if not GameState.act_unlocked(a):
			break
		for i in Levels.level_count(a):
			if not SaveSystem.is_level_completed(a, i):
				return [a, i]
	return [-1, -1]

func _all_acts_done() -> bool:
	for a in Levels.act_count():
		for i in Levels.level_count(a):
			if not SaveSystem.is_level_completed(a, i):
				return false
	return true

func _refresh_map_free() -> void:
	_main["BtnMap"].set_label(Loc.t("menu.map"))
	_main["BtnFree"].set_label(Loc.t("menu.free"))

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	_refresh_map_free()
	_refresh_logo()
	$Tagline.text = Loc.t("menu.tagline")
	_refresh_story()
	_refresh_daily()
	_refresh_progress()
	if _finale != null and _finale.visible:
		_refresh_finale_texts()

func _refresh_finale_texts() -> void:
	var all_done := _all_acts_done()
	if _finale_title != null:
		_finale_title.text = Loc.t("menu.finale_all") if all_done else Loc.t("menu.finale_act0")
	if _finale_stats != null:
		var total_levels := 0
		for a in Levels.act_count():
			total_levels += Levels.level_count(a)
		_finale_stats.text = Loc.tf("menu.finale_stats", [SaveSystem.get_total_stars(), total_levels * 3, SaveSystem.get_coins()])
	if _finale_teaser != null:
		_finale_teaser.visible = not all_done
		_finale_teaser.text = Loc.tf("menu.finale_teaser", [Cfg.star_gate(), SaveSystem.get_total_stars(0)])
	if _finale_free != null:
		_finale_free.set_label(Loc.t("menu.free"))
	if _finale_close != null:
		_finale_close.set_label(Loc.t("menu.close"))

func _refresh_story() -> void:
	var fi := _first_incomplete_story()
	if fi[0] >= 0:
		if fi[0] == 0:
			_main["BtnStory"].set_label(Loc.tf("menu.story_prologue_level", [fi[1] + 1]))
		else:
			_main["BtnStory"].set_label(Loc.tf("menu.story_act_level", [fi[0], fi[1] + 1]))
		_main["BtnStory"].set_icon_right(null)
	else:
		_main["BtnStory"].set_label(Loc.t("menu.story_done"))
		_main["BtnStory"].set_icon_right_file("res://assets/ui/icon_check.png")

func _refresh_daily() -> void:
	var done := SaveSystem.is_daily_done()
	if done:
		_main["BtnDaily"].set_label(Loc.t("menu.daily_done"))
		_main["BtnDaily"].set_icon_right_file("res://assets/ui/icon_check.png")
	else:
		_main["BtnDaily"].set_label(Loc.tf("menu.daily_reward", [Cfg.daily_reward()]))
		_main["BtnDaily"].set_icon_right(null)
	_main["BtnDaily"].set_enabled(not done)

## План сюжета: Пролог + Акт 1..3. Когда появится файл levels_actN.json,
## акт перестанет быть серой заготовкой сам (сегментов станет max(act_count, план)).
const PLANNED_ACTS := 4
var _acts_bar: HBoxContainer = null

func _refresh_progress() -> void:
	# Старый BarFill из сцены больше не нужен: сегменты строятся сами.
	var fill := get_node_or_null("ProgressPanel/ProgressBox/BarBg/BarFill") as Control
	if fill != null:
		fill.visible = false
	var fi := _first_incomplete_story()
	var cur_act: int = int(fi[0])
	if cur_act >= 0:
		var total: int = Levels.level_count(cur_act)
		var done := 0
		for i in total:
			if SaveSystem.is_level_completed(cur_act, i):
				done += 1
		$ProgressPanel/ProgressBox/ActsLabel.text = Loc.tf("menu.progress", [
			Levels.act_name(cur_act), done, total, SaveSystem.get_total_stars(cur_act)])
	else:
		$ProgressPanel/ProgressBox/ActsLabel.text = Loc.tf("menu.progress_all", [SaveSystem.get_total_stars()])
	_rebuild_acts_bar(cur_act)

func _rebuild_acts_bar(cur_act: int) -> void:
	var bg := $ProgressPanel/ProgressBox/BarBg as Control
	var old_fill := bg.get_node_or_null("BarFill") as Control
	if old_fill != null:
		old_fill.visible = false
	if _acts_bar == null or not is_instance_valid(_acts_bar):
		_acts_bar = HBoxContainer.new()
		_acts_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		_acts_bar.add_theme_constant_override("separation", 6)
		_acts_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(_acts_bar)
	for ch in _acts_bar.get_children():
		ch.queue_free()
	var seg_count: int = maxi(Levels.act_count(), PLANNED_ACTS)
	# Веса видимых сегментов: активный шире остальных всегда одинаково.
	var weights := []
	for a in seg_count:
		weights.append(2.2 if a == cur_act else 1.0)
	# Если все акты пройдены, широкий сегмент не нужен.
	if cur_act < 0:
		weights.fill(1.0)
	for a in seg_count:
		var is_loaded: bool = a < Levels.act_count()
		var total: int = Levels.level_count(a) if is_loaded else 0
		var done := 0
		for i in total:
			if SaveSystem.is_level_completed(a, i):
				done += 1
		var is_done: bool = is_loaded and total > 0 and done >= total
		var is_current: bool = a == cur_act
		var frac: float = clampf(float(done) / maxf(float(total), 1.0), 0.0, 1.0) if is_loaded else 0.0
		_acts_bar.add_child(_make_act_segment(frac, is_done, is_current, is_loaded, float(weights[a])))

func _make_act_segment(frac: float, is_done: bool, is_current: bool, is_loaded: bool, stretch: float) -> Control:
	var seg := ColorRect.new()
	seg.color = Color("#CFC6B2") if not is_loaded else Color("#E9DCC0")
	# Пройденный акт — полностью золотая узкая плашка; текущий — оранжевый прогресс.
	if is_done:
		seg.color = Color("#F5C542")
	seg.custom_minimum_size = Vector2(0, 26)
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.size_flags_stretch_ratio = stretch
	seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frac > 0.0 and not is_done:
		var fill := ColorRect.new()
		fill.color = Color("#F5C542") if is_current else Color("#E8B84B")
		fill.anchor_left = 0.0
		fill.anchor_top = 0.0
		fill.anchor_right = frac
		fill.anchor_bottom = 1.0
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.add_child(fill)
	return seg

func _on_btn_story_pressed() -> void:
	GameState.came_from_map = false
	var fi := _first_incomplete_story()
	if fi[0] < 0:
		_show_finale()
		return
	if not SaveSystem.get_setting("onboarding_done", false):
		Onboarding.show_intro(func(): _start_story(fi[0], fi[1]))
	else:
		_start_story(fi[0], fi[1])

func _start_story(a: int, idx: int) -> void:
	GameState.start_story(a, idx)
	get_tree().change_scene_to_file("res://scenes/board.tscn")

func _on_btn_free_pressed() -> void:
	GameState.start_free("easy")
	get_tree().change_scene_to_file("res://scenes/board.tscn")

func _on_btn_daily_pressed() -> void:
	if SaveSystem.is_daily_done():
		return
	GameState.start_daily()
	get_tree().change_scene_to_file("res://scenes/board.tscn")

func _on_btn_settings_pressed() -> void:
	SettingsUi.open()

func _on_btn_coins_pressed() -> void:
	ShopUi.open()

func _on_btn_map_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/map.tscn")

func _show_finale() -> void:
	if _finale != null:
		_finale.visible = true
		return
	_finale = Control.new()
	_finale.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_finale)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.10, 0.20, 0.45)
	_finale.add_child(scrim)
	var card := Panel.new()
	card.custom_minimum_size = Vector2(860, 760)
	card.position = Vector2((size.x - 860) / 2.0, (size.y - 760) / 2.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFF9EC")
	bg.border_color = Color("#8B5A2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(28)
	card.add_theme_stylebox_override("panel", bg)
	_finale.add_child(card)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	card.add_child(box)
	var all_done := _all_acts_done()
	_finale_title = Label.new()
	_finale_title.text = Loc.t("menu.finale_all") if all_done else Loc.t("menu.finale_act0")
	_finale_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale_title.add_theme_font_size_override("font_size", 60)
	_finale_title.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(_finale_title)
	var total_levels := 0
	for a in Levels.act_count():
		total_levels += Levels.level_count(a)
	_finale_stats = Label.new()
	_finale_stats.text = Loc.tf("menu.finale_stats", [SaveSystem.get_total_stars(), total_levels * 3, SaveSystem.get_coins()])
	_finale_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale_stats.add_theme_font_size_override("font_size", 40)
	_finale_stats.add_theme_color_override("font_color", Color("#2E7D32"))
	box.add_child(_finale_stats)
	_finale_teaser = Label.new()
	_finale_teaser.visible = not all_done
	_finale_teaser.text = Loc.tf("menu.finale_teaser", [Cfg.star_gate(), SaveSystem.get_total_stars(0)])
	_finale_teaser.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale_teaser.add_theme_font_size_override("font_size", 30)
	_finale_teaser.add_theme_color_override("font_color", Color("#9AA0A6"))
	box.add_child(_finale_teaser)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	box.add_child(btns)
	_finale_free = _kit_fin("orange", Loc.t("menu.free"), 360)
	_finale_free.pressed.connect(_on_btn_free_pressed)
	btns.add_child(_finale_free)
	_finale_close = _kit_fin("neutral", Loc.t("menu.close"), 240)
	_finale_close.pressed.connect(_on_finale_close)
	btns.add_child(_finale_close)

func _kit_fin(variant: String, label: String, w: float) -> BtnPrimary:
	var b: BtnPrimary = BTN_SCENE.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.set_variant(variant)
	b.set_label(label)
	b.set_label_size(36)
	b.set_min_size(w, 96)
	return b

func _on_finale_close() -> void:
	if _finale != null:
		_finale.visible = false
