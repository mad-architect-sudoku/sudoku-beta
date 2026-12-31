extends Control
## Главный контроллер доски: данные уровня, координация модулей, делегаты.
## Верхняя полоса и HUD — из кита ui/; стили в ui/theme.tres.

const BTN_SCENE := preload("res://ui/btn_primary.tscn")
const BTN_ICON_SCENE := preload("res://ui/btn_icon.tscn")

var grid: RefCounted
var tray: RefCounted
var input: RefCounted
var hud: RefCounted
var audio: RefCounted
var win: RefCounted
var layout: RefCounted
var test: RefCounted
var badges: RefCounted

var level: Dictionary = {}
var items: Array = []
var regions: Array = []
var solution: Array = []
var values: Array = []
var given: Array = []
var notes: Array = []

var selected: int = 0
# Режим двухшаговой подсказки: "paid" / "free" / "ad" — ждём клика по пустой клетке.
var _hint_pending: String = ""
var _hint_banner: Control = null
var _hint_banner_label: Label = null
var _hint_cancel_btn: BtnPrimary = null
var _hint_marks: Array = []
var notes_mode: bool = false
var is_won: bool = false
var hints_used: int = 0
var free_hints: int = 0
var mistakes: int = 0
var _earned: int = 0
var _mode: int = 0
var _gear: Button = null
var _mistakes_label: Label = null
var _hints_label: Label = null
var _mistakes_dot: TextureRect = null
var _hints_icon: TextureRect = null
## Единая верхняя полоса на всю ширину экрана: один HBoxContainer,
## в котором по порядку стоят back, монеты, ошибки, сброс, подсказки, шестерёнка.
var _top_bar: HBoxContainer = null
const TOP_BAR_H := 112.0
const TOP_BAR_MARGIN_X := 20.0
const TOP_BAR_SEP := 12
var _mistakes_pill: PanelContainer = null
var _hints_pill: PanelContainer = null
var _restart_btn: BtnPrimary = null
## Защита от случайного сброса: первый тап переводит кнопку в режим
## подтверждения на RESTART_CONFIRM_MS, повторный тап в этом окне сбрасывает уровень.
var _restart_armed: bool = false
var _restart_timer: SceneTreeTimer = null
const RESTART_CONFIRM_MS := 3000
## Стиль плашек ошибок/подсказок в верхней полосе.
const PILL_SIZE := Vector2(116, 112)
const PILL_RADIUS := 24
const PILL_BORDER := 4
const PILL_BG := Color("#FFF9EC")
const PILL_BORDER_COLOR := Color("#8B5A2B")
var _level_title_label: Label = null
var _level_subtitle_label: Label = null
var _level_backplate_title: Label = null
var _level_backplate_subtitle: Label = null
var _btn_hint: BtnPrimary = null
var _btn_buy: BtnPrimary = null
var _btn_notes: BtnPrimary = null
var _coins_btn: BtnPrimary = null
var _back_btn: BtnIcon = null
## Общий учёт безопасной зоны (вырез камеры). Верхняя полоса и раскладка
## доски сдвигаются на нижнюю границу выреза, чтобы кнопки/сетка не уезжали под него.
var _safe: RefCounted = null
var _safe_top: float = 0.0

func _ready() -> void:
	SaveSystem.setting_changed.connect(_on_setting_changed)
	resized.connect(_on_resized)
	AdService.rewarded_finished.connect(_on_ad_rewarded)
	_safe = load("res://scripts/ui/safe_area.gd").new(self)
	_safe.changed.connect(_on_safe_changed)
	_safe_top = _safe.top()
	_init_level()

func _on_safe_changed(_top: float, _bottom: float) -> void:
	_safe_top = _safe.top()
	_sync_safe_area()

## Переносит отступ выреза в верхнюю полосу и в раскладку доски.
## Вызывается при старте и повторно, когда safe area поменялась (поворот окна).
func _sync_safe_area() -> void:
	if layout != null:
		layout.top_inset = _safe_top
		layout.arrange()
	_fix_top_bar()

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	if _btn_hint != null:
		_btn_hint.set_label(Loc.t("board.hint"))
	if _btn_buy != null:
		_btn_buy.set_label(Loc.tf("board.hint_cost", [Cfg.hint_cost()]))
	_sync_hint_buttons()
	if key == "premium" or key == "autonotes":
		_apply_autonotes()
	_refresh_level_caption()
	_refresh_status_texts()
	if _hint_pending != "" and _hint_banner_label != null:
		_hint_banner_label.text = _hint_pick_text(_hint_pending)
	if _hint_cancel_btn != null:
		_hint_cancel_btn.set_label(Loc.t("board.hint_cancel"))
	if tray != null:
		_refresh_slots()

func _init_level() -> void:
	match GameState.mode:
		GameState.Mode.STORY:
			level = Levels.get_level_flat(GameState.act, GameState.level_idx)
			_mode = 1
		GameState.Mode.FREE:
			level = Levels.generate_level(0, GameState.difficulty)
			_mode = 2
		GameState.Mode.DAILY:
			seed(SaveSystem.daily_seed())
			level = Levels.generate_level(0, GameState.difficulty)
			_mode = 3
		GameState.Mode.TEST:
			test = load("res://scripts/board/board_test.gd").new(self)
			level = test.get_level(GameState.test_cfg)
			_mode = 0
	if level.is_empty():
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	var n: int = int(level["size"])
	items = (level.get("items", ["car", "cube", "ball", "bear"]) as Array).duplicate()
	while items.size() < n:
		items.append("num" + str(items.size() + 1))
	_sanitize_givens()
	regions = _ints(level["region_map"])
	solution = Solver.solve(_ints(level["givens"]), regions)
	_ensure_solution()
	grid = load("res://scripts/board/board_grid.gd").new(self, $Grid, items, regions)
	tray = load("res://scripts/board/board_tray.gd").new(self, $Tray)
	input = load("res://scripts/board/board_input.gd").new(self)
	hud = load("res://scripts/board/board_hud.gd").new(self)
	audio = load("res://scripts/board/board_audio.gd").new(self)
	win = load("res://scripts/board/board_win.gd").new(self)
	layout = load("res://scripts/board/board_layout.gd").new(self)
	badges = load("res://scripts/board/board_badges.gd").new()
	_reset_state(n)
	_try_resume()
	tray.build(items.size())
	audio.build()
	win.build()
	layout.build()
	layout.top_inset = _safe_top
	layout.arrange()
	_fix_top_bar()
	_fix_top_bar()
	_build_info_labels()
	# place_captions() — СТРОГО после создания лейблов: внутри неё ранний выход,
	# если _level_title_label ещё null. Если вызов поставить раньше,
	# заголовок не позиционируется и пропадает с экрана.
	place_captions(get_node("Grid").position.y - 16.0, top_bar_bottom())
	_refresh()
	if _autonotes_on():
		_apply_autonotes()
	_refresh_slots()
	_refresh_coins()
	_build_hint_buttons()
	_sync_hint_buttons()
	_build_top_center_box()
	var n2: int = int(level["size"])
	for r in n2:
		for c in n2:
			grid.set_given_marker(r * n2 + c, given[r][c])
	
	var ti := _theme_of_flat(GameState.level_idx)
	_apply_theme_bg(ti)
	# came_from_map: подводку уже показала карта перед переходом — второй раз не запускаем
	# (иначе диалог идёт дважды подряд: карта → доска).
	if GameState.mode == GameState.Mode.STORY and not GameState.came_from_map and str(level.get("difficulty", "easy")) == "easy" and Onboarding.theme_intro_needed(GameState.act, ti):
		Onboarding.show_theme_intro(GameState.act, ti, _maybe_jigsaw_intro)
	else:
		_maybe_jigsaw_intro()
			
func _maybe_jigsaw_intro() -> void:
	if str(level.get("region_type", "classic")) == "jigsaw" and not SaveSystem.get_setting("jigsaw_intro_seen", false):
		Onboarding.show_jigsaw(func(): pass)

## Фон доски: если у темы есть vn_bg в onboarding.json (та же картинка, что в подводке),
## ставим её на узел Bg; иначе остаётся общий bg_title из сцены.
func _apply_theme_bg(ti: int) -> void:
	if GameState.mode != GameState.Mode.STORY:
		return
	var bg_node: TextureRect = get_node_or_null("Bg") as TextureRect
	if bg_node == null:
		return
	var theme_id: String = Levels.get_theme_id(GameState.act, ti)
	if theme_id == "":
		return
	var onb_data: Dictionary = Onboarding.get_data()
	var th: Dictionary = (onb_data.get("themes", {}) as Dictionary).get(theme_id, {})
	var bg_path: String = str(th.get("vn_bg", ""))
	if bg_path != "" and ResourceLoader.exists(bg_path):
		bg_node.texture = load(bg_path) as Texture2D
		bg_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_node.stretch_mode = TextureRect.STRETCH_SCALE
		bg_node.modulate = Color(0.82, 0.82, 0.82, 1.0)

func _theme_of_flat(idx: int) -> int:
	var acc := 0
	for ti in Levels.theme_count(GameState.act):
		acc += Levels.theme_level_count(GameState.act, ti)
		if idx < acc:
			return ti
	return 0

func _reset_state(n: int) -> void:
	values = []
	given = []
	notes = []
	for r in n:
		var vr := []
		var gr := []
		var nr := []
		for c in n:
			var v: int = int(level["givens"][r][c])
			vr.append(v)
			gr.append(v != 0)
			nr.append({})
		values.append(vr)
		given.append(gr)
		notes.append(nr)
	is_won = false
	hints_used = 0
	free_hints = 0
	mistakes = 0
	_earned = 0

func _sanitize_givens() -> void:
	var g: Array = _ints(level["givens"])
	var reg: Array = _ints(level["region_map"])
	var n: int = g.size()
	var clean := []
	for r in n:
		var row := []
		for c in n:
			row.append(0)
		clean.append(row)
	for r in n:
		for c in n:
			var v: int = g[r][c]
			if v == 0:
				continue
			clean[r][c] = v
			if Rules.conflicts(clean, reg, r, c).size() > 0:
				clean[r][c] = 0
	level["givens"] = clean

func register_place(r: int, c: int) -> void:
	audio.play("pop")
	var b: Button = grid.cell_at[r][c]
	b.pivot_offset = b.size / 2.0
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_BACK)
	tw.tween_property(b, "scale", Vector2.ONE, 0.12)

func register_mistake(r: int, c: int) -> void:
	mistakes += 1
	audio.play("error")
	var b: Button = grid.cell_at[r][c]
	var base: Vector2 = b.position
	var tw := create_tween()
	tw.tween_property(b, "position", base + Vector2(7, 0), 0.05)
	tw.tween_property(b, "position", base - Vector2(7, 0), 0.05)
	tw.tween_property(b, "position", base + Vector2(4, 0), 0.05)
	tw.tween_property(b, "position", base, 0.05)
	_refresh_mistakes()

func _on_resized() -> void:
	layout.arrange()
	_fix_top_bar()

## Базовая Y-координата верхней полосы (без safe area). К ней добавляется _safe_top.
const BASE_TOP_Y := 12.0

func _fix_top_bar() -> void:
	if _back_btn == null:
		var old_back := get_node_or_null("BtnBack")
		if old_back != null:
			old_back.name = "BtnBack_legacy"
			old_back.queue_free()
		var b: BtnIcon = BTN_ICON_SCENE.instantiate()
		if b.get_script() == null:
			b.set_script(preload("res://ui/btn_icon.gd"))
		b.name = "BtnBack"
		add_child(b)
		b.set_min_size(112, 112)
		b.size = Vector2(112, 112)
		b.set_variant("round")
		b.set_icon_file("res://assets/ui/arrow_back.png")
		b.pressed.connect(_on_btn_back_pressed)
		_back_btn = b
	if _coins_btn == null:
		var old_coin := get_node_or_null("BtnCoins")
		if old_coin != null:
			old_coin.name = "BtnCoins_legacy"
			old_coin.queue_free()
		var c: BtnPrimary = BTN_SCENE.instantiate()
		if c.get_script() == null:
			c.set_script(preload("res://ui/btn_primary.gd"))
		c.name = "BtnCoins"
		add_child(c)
		c.set_variant("orange")
		c.set_icon_file("res://assets/ui/coin.png")
		c.set_icon_right_file("res://assets/ui/plus.png")
		c.set_icon_size(64)
		c.set_icon_right_size(46)
		c.set_label(str(SaveSystem.get_coins()))
		c.set_label_size(48)
		c.pressed.connect(ShopUi.open)
		_coins_btn = c
		# Ширина считается по числу монет: $Box — PRESET_FULL_RECT, поэтому
		# нулевой custom_minimum_size схлопнул бы пилюлю.
		_resize_coins_pill()
	if _gear == null:
		_gear = SettingsUi.make_gear()
		add_child(_gear)
	# Вся полоса — один HBoxContainer на всю ширину, поэтому по X ничего
	# вручную не позиционируем: пересчитываем только Y/ширину контейнера.
	_apply_top_bar_rect()
	_apply_coins_padding()

func _build_hint_buttons() -> void:
	var hud_box := get_node("Hud") as Control
	for nm in ["BtnHint", "BtnHintBuy", "BtnNotes"]:
		var old := get_node_or_null("Hud/" + nm)
		if old != null:
			old.name = nm + "_legacy"
			old.queue_free()
	_btn_hint = _mk_hint("BtnHint", "green", "hint_ad.png", Loc.t("board.hint"), _on_btn_hint_pressed, 30)
	_btn_notes = _mk_hint("BtnNotes", "neutral", "notes.png", Loc.t("board.notes"), _on_btn_notes_pressed, 30)
	_btn_buy = _mk_hint("BtnHintBuy", "orange", "hint_pay.png", Loc.tf("board.hint_cost", [Cfg.hint_cost()]), _on_btn_hint_buy_pressed, 28, "res://assets/ui/coin.png")
	for b in [_btn_hint, _btn_notes, _btn_buy]:
		hud_box.add_child(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _mk_hint(nm: String, variant: String, icon: String, label: String, cb: Callable, label_size: int = 30, right_icon: String = "") -> BtnPrimary:
	var b: BtnPrimary = BTN_SCENE.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.name = nm
	b.set_variant(variant)
	b.set_icon_file("res://assets/ui/" + icon)
	b.set_label(label)
	b.set_label_size(label_size)
	if right_icon != "":
		b.set_icon_right_file(right_icon)
	b.set_min_size(312, 100)
	b.pressed.connect(cb)
	return b

func _sync_hint_buttons() -> void:
	if _btn_hint == null:
		return
	_btn_hint.set_enabled(not is_won)
	_btn_buy.set_enabled(not is_won)
	_btn_notes.set_enabled(not is_won)
	_btn_notes.set_variant("neutral_on" if notes_mode else "neutral")
	_btn_notes.set_label(Loc.t("board.notes_on") if notes_mode else Loc.t("board.notes"))

## Текстура предмета. Если PNG ещё не сгенерирован, возвращаем номерной значок
## (board_badges) — клетка и лоток не остаются пустыми, а текстовое название
## берётся из catalog.json через Cfg.item_name (см. board_tray).
func _tex(id: int) -> Texture2D:
	if id <= 0:
		return null
	if id <= items.size() and not str(items[id - 1]).begins_with("num"):
		var art: Texture2D = Levels.item_texture(str(items[id - 1]))
		if art != null:
			return art
		return badges.badge(id)
	return badges.badge(id)

func play_sfx(key: String) -> void:
	audio.play(key)

func _on_cell(i: int) -> void:
	input.on_cell(i)

func _on_slot(i: int) -> void: input.on_slot(i)

func _on_btn_back_pressed() -> void:
	_snapshot_now()
	hud.on_back()

func _on_btn_hint_pressed() -> void:
	# Рекламная подсказка: повторный клик во время выбора убирает режим,
	# но уже показанную рекламу не отыгрываем назад.
	if _hint_pending == "ad":
		_cancel_hint_pick()
		return
	if _hint_pending != "":
		_cancel_hint_pick()
	AdService.show_rewarded()

func _on_btn_hint_buy_pressed() -> void:
	hud.on_hint_paid()

func _on_btn_notes_pressed() -> void: hud.on_notes()

func _on_ad_rewarded() -> void:
	if win != null and win.is_pending_double():
		win.on_double_rewarded()
		return
	if ShopUi.is_pending_ad():
		return  ## магазин сам начислит 25 монет
	_begin_hint_pick("ad")

## Вход в режим выбора клетки. kind: "paid" (монеты), "free" (бесплатная), "ad" (реклама).
func _begin_hint_pick(kind: String) -> void:
	if is_won:
		return
	_hint_pending = kind
	_show_hint_banner()
	_show_hint_marks()

func _cancel_hint_pick() -> void:
	_hint_pending = ""
	_hide_hint_banner()
	_hide_hint_marks()

func _hint_pick_text(kind: String) -> String:
	match kind:
		"paid":
			return Loc.tf("board.hint_pick_paid", [Cfg.hint_cost()])
		"free", "ad":
			return Loc.t("board.hint_pick_free")
	return Loc.t("board.hint_pick")

func _show_hint_banner() -> void:
	if _hint_banner == null:
		_hint_banner = PanelContainer.new()
		_hint_banner.name = "HintBanner"
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#FFF3D6")
		st.border_color = Color("#F58220")
		st.set_border_width_all(5)
		st.set_corner_radius_all(22)
		st.set_content_margin_all(12)
		_hint_banner.add_theme_stylebox_override("panel", st)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_hint_banner.add_child(row)
		_hint_banner_label = Label.new()
		_hint_banner_label.add_theme_font_size_override("font_size", 30)
		_hint_banner_label.add_theme_color_override("font_color", Color("#5B4632"))
		_hint_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_hint_banner_label)
		_hint_cancel_btn = BTN_SCENE.instantiate()
		if _hint_cancel_btn.get_script() == null:
			_hint_cancel_btn.set_script(preload("res://ui/btn_primary.gd"))
		_hint_cancel_btn.name = "HintCancel"
		_hint_cancel_btn.set_variant("neutral")
		_hint_cancel_btn.set_label(Loc.t("board.hint_cancel"))
		_hint_cancel_btn.set_label_size(28)
		_hint_cancel_btn.set_min_size(150, 72)
		_hint_cancel_btn.pressed.connect(_cancel_hint_pick)
		row.add_child(_hint_cancel_btn)
		add_child(_hint_banner)
		_hint_banner.visible = false
	_hint_banner_label.text = _hint_pick_text(_hint_pending)
	# Баннер — под нижним рядом кнопок (Подсказка/Заметки/Подсказка·N):
	# верх = фактический низ кнопок + тот же зазор, что между кнопками и предметами,
	# низ = отступ от края экрана; боковые отступы одинаковые.
	var hud := get_node_or_null("Hud") as Control
	var hud_bottom: float = 0.0
	if hud != null:
		var kb := hud.get_child(0) as Control
		if kb != null:
			hud_bottom = hud.position.y + kb.size.y
		else:
			hud_bottom = hud.position.y + hud.size.y
	_hint_banner.anchor_left = 0.0
	_hint_banner.anchor_right = 1.0
	_hint_banner.anchor_top = 0.0
	_hint_banner.anchor_bottom = 0.0
	_hint_banner.offset_left = 24
	_hint_banner.offset_right = -24
	_hint_banner.offset_top = hud_bottom + 12
	_hint_banner.offset_bottom = size.y - 16
	_hint_banner.visible = true
	_hint_banner.move_to_front()

func _hide_hint_banner() -> void:
	if _hint_banner != null:
		_hint_banner.visible = false

func _show_hint_marks() -> void:
	_hide_hint_marks()
	var n: int = values.size()
	for r in n:
		for c in n:
			if given[r][c] or values[r][c] != 0:
				continue
			var cell: Control = grid.cell_at[r][c] as Control
			if cell == null:
				continue
			# Подсказка — рамка поверх реальной клетки: позиция берётся из
			# get_global_rect() самой клетки (в classic клетки лежат внутри
			# блочных панелей, формулой c*(cell_px+sep) их положение не описать).
			# Панель НЕ кладём в GridContainer и не в клетку: контейнер сортирует
			# детей сам (сдвигал подсказки), Node2D под Control не рендерится.
			var rect: Rect2 = cell.get_global_rect()
			var inset: float = clampf(rect.size.x * 0.045, 2.0, 10.0)
			var m := Panel.new()
			m.name = "HintMark"
			m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			m.global_position = rect.position + Vector2(inset, inset)
			m.size = rect.size - Vector2(inset * 2.0, inset * 2.0)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0, 0, 0, 0)
			st.border_color = Color("#F58220")
			st.set_border_width_all(7)
			st.set_corner_radius_all(16)
			m.add_theme_stylebox_override("panel", st)
			add_child(m)
			m.move_to_front()
			m.set_meta("cell_r", r)
			m.set_meta("cell_c", c)
			_hint_marks.append(m)
	_refresh_hint_marks()
	await get_tree().process_frame
	_refresh_hint_marks()

## Ставит рамки подсказок ровно по клеткам (пересчёт после layout доски).
func _refresh_hint_marks() -> void:
	if grid == null:
		return
	for m in _hint_marks:
		if not is_instance_valid(m):
			continue
		var p: Panel = m as Panel
		var r: int = int(p.get_meta("cell_r"))
		var c: int = int(p.get_meta("cell_c"))
		var cell: Control = grid.cell_at[r][c] as Control
		if cell == null:
			continue
		var rect: Rect2 = cell.get_global_rect()
		var inset: float = clampf(rect.size.x * 0.045, 2.0, 10.0)
		p.global_position = rect.position + Vector2(inset, inset)
		p.size = rect.size - Vector2(inset * 2.0, inset * 2.0)

func _hide_hint_marks() -> void:
	for m in _hint_marks:
		if is_instance_valid(m):
			(m as Node).queue_free()
	_hint_marks.clear()

## Клик по клетке во время выбора подсказки. Возвращает true, если обработан.
func _try_hint_pick(r: int, c: int) -> bool:
	if _hint_pending == "":
		return false
	if given[r][c] or values[r][c] != 0:
		play_sfx("error")
		if _hint_banner_label != null:
			_hint_banner_label.text = Loc.t("board.hint_filled")
		return true
	_place_hint_at(r, c)
	return true

## Ставит подсказку в конкретную клетку и списывает ресурс по режиму.
func _place_hint_at(r: int, c: int) -> bool:
	var kind := _hint_pending
	var n: int = values.size()
	var sol: Array = Solver.solve(values, regions)
	if sol.is_empty():
		sol = solution
	if sol.is_empty() or sol.size() != n:
		play_sfx("error")
		_cancel_hint_pick()
		return false
	values[r][c] = sol[r][c]
	notes[r][c] = {}
	_clear_conflicting_notes(r, c, int(sol[r][c]))
	hints_used += 1
	if kind == "free":
		free_hints -= 1
	if kind == "paid":
		SaveSystem.set_coins(SaveSystem.get_coins() - Cfg.hint_cost())
	play_sfx("pop")
	register_place(r, c)
	_cancel_hint_pick()
	_refresh_cell(r, c)
	# Счётчик подсказок в панели статуса: hints_used уже увеличен выше.
	_refresh_status_texts()
	if kind == "paid":
		_refresh_coins()
	return true

func _refresh() -> void:
	var n: int = int(level["size"])
	for r in n:
		for c in n:
			grid.update_cell_icon(r, c, _tex(values[r][c]))
			var bad: bool = not given[r][c] and values[r][c] != 0 \
				and Rules.conflicts(values, regions, r, c).size() > 0
			grid.set_cell_conflict(r, c, bad)
			_refresh_one_notes(r, c)
	_check_win()
	_update_counts()
	hud.refresh_buttons()
	_refresh_status_texts()
	_sync_hint_buttons()

func _refresh_cell(r: int, c: int) -> void:
	var n: int = values.size()
	var rid: int = regions[r][c]
	grid.update_cell_icon(r, c, _tex(values[r][c]))
	var affected := {}
	for i in n:
		affected[r * n + i] = true
		affected[i * n + c] = true
	for rr in n:
		for cc in n:
			if regions[rr][cc] == rid:
				affected[rr * n + cc] = true
	for k in affected:
		var rr: int = k / n
		var cc: int = k % n
		var bad: bool = not given[rr][cc] and values[rr][cc] != 0 \
			and Rules.conflicts(values, regions, rr, cc).size() > 0
		grid.set_cell_conflict(rr, cc, bad)
		_refresh_one_notes(rr, cc)
	if _autonotes_on():
		_apply_autonotes()
		return
	_check_win()
	_update_counts()
	hud.refresh_buttons()
	_refresh_status_texts()
	_sync_hint_buttons()

## Автозаметки (премиум): кандидаты = все предметы, ещё не стоящие в строке/
## столбце/регионе. Пересобираются при каждом изменении доски, если включены.
func _autonotes_on() -> bool:
	return SaveSystem.is_premium() and SaveSystem.get_setting("autonotes", false)

func _apply_autonotes() -> void:
	if not _autonotes_on() or values.is_empty():
		return
	var n: int = values.size()
	var m: int = items.size()
	for r in n:
		for c in n:
			if values[r][c] != 0:
				notes[r][c] = {}
				continue
			var used := {}
			for i in n:
				if int(values[r][i]) != 0:
					used[int(values[r][i])] = true
				if int(values[i][c]) != 0:
					used[int(values[i][c])] = true
			var rid: int = int(regions[r][c])
			for rr in n:
				for cc in n:
					if int(regions[rr][cc]) == rid and int(values[rr][cc]) != 0:
						used[int(values[rr][cc])] = true
			var nd: Dictionary = {}
			for id in m:
				if not used.has(id + 1):
					nd[id + 1] = true
			notes[r][c] = nd
			grid.update_notes(r, c, nd.keys())
	_refresh()

func _refresh_one_notes(r: int, c: int) -> void:
	var m: int = items.size()
	var active := []
	for k in m:
		var cid: int = k + 1
		if values[r][c] == 0 and notes[r][c].has(cid):
			active.append(cid)
	active.sort()
	grid.update_notes(r, c, active)

func _check_win() -> void:
	if is_won:
		return
	if not Rules.is_complete(values) or not Rules.is_valid(values, regions):
		return
	is_won = true
	_earned = 0
	var stars_n := 3
	var star_limit: int = 5 if SaveSystem.is_premium() else 1
	if hints_used >= star_limit: stars_n -= 1
	if mistakes >= star_limit: stars_n -= 1
	if GameState.mode == GameState.Mode.STORY:
		var diff: String = level.get("difficulty", "easy")
		var old_stars: int = SaveSystem.get_stars(GameState.act, GameState.level_idx)
		var is_first_time: bool = not SaveSystem.is_level_completed(GameState.act, GameState.level_idx)
		if is_first_time:
			_earned += Cfg.reward(diff)
			SaveSystem.mark_level_completed(GameState.act, GameState.level_idx)
		if stars_n > old_stars:
			_earned += Cfg.star_bonus(stars_n) - Cfg.star_bonus(old_stars)
			SaveSystem.set_stars(GameState.act, GameState.level_idx, stars_n)
		if _earned > 0:
			SaveSystem.set_coins(SaveSystem.get_coins() + _earned)
			_refresh_coins()
		SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
	elif GameState.mode == GameState.Mode.DAILY:
		if not SaveSystem.is_daily_done():
			SaveSystem.mark_daily_done()
			_earned = Cfg.daily_reward()
			SaveSystem.set_coins(SaveSystem.get_coins() + _earned)
			_refresh_coins()
	audio.play("win")
	win.show(stars_n, _earned, _mode)

func _update_counts() -> void:
	tray.update_counts(solution, values, selected)

func _refresh_slots() -> void:
	tray.refresh_selected(selected)
	tray.update_counts(solution, values, selected)

func _refresh_coins() -> void:
	hud.refresh_coins()
	# Текст монет обновился (hud) — подгоняем ширину пилюли под новое число.
	_resize_coins_pill()

## Ширина пилюли монет под текущее число: 164 + digits*28 на высоте 112.
## $Box внутри BtnPrimary — PRESET_FULL_RECT, т.е. не задаёт минимальный размер,
## поэтому ширину задаём явно через set_fixed_size (иначе пилюля схлопывается).
func _resize_coins_pill() -> void:
	if _coins_btn == null:
		return
	var digits_count: int = str(SaveSystem.get_coins()).length()
	var pill_w: float = 164.0 + float(digits_count) * 28.0
	_coins_btn.set_fixed_size(pill_w, 112)
	_apply_coins_padding()

func _clear_conflicting_notes(r: int, c: int, id: int) -> void:
	input._clear_conflicting_notes(r, c, id)

func _advance_story() -> void:
	GameState.level_idx += 1
	if GameState.level_idx >= Levels.level_count(GameState.act):
		var next_act := GameState.act + 1
		if GameState.act_unlocked(next_act):
			GameState.act = next_act
			GameState.level_idx = 0

func _ints(a: Array) -> Array:
	return a.map(func(row): return row.map(func(x): return int(x)))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_snapshot_now()

func _snapshot_now() -> void:
	if GameState.mode != GameState.Mode.STORY:
		return
	if is_won:
		return
	var sn := []
	for r in values.size():
		var row := []
		for c in values.size():
			var ids := []
			for k in notes[r][c]:
				ids.append(int(k))
			ids.sort()
			row.append(ids)
		sn.append(row)
	SaveSystem.save_snapshot(GameState.act, GameState.level_idx, {
		"values": values.duplicate(true),
		"notes": sn,
		"mistakes": mistakes,
		"hints_used": hints_used,
		"campaign_seed": SaveSystem.get_campaign_seed(),
		"variant_idx": int(level.get("variant_idx", -1)),
	})

func _try_resume() -> void:
	if GameState.mode != GameState.Mode.STORY:
		return
	if not SaveSystem.has_snapshot(GameState.act, GameState.level_idx):
		return
	var snap: Dictionary = SaveSystem.load_snapshot(GameState.act, GameState.level_idx)
	# Снимок другой кампании (после сброса/обновления пулов) не применяем:
	# у нового варианта другие givens, и старая партия врала бы.
	if int(snap.get("campaign_seed", -1)) != SaveSystem.get_campaign_seed():
		SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
		return
	if int(snap.get("variant_idx", -1)) != int(level.get("variant_idx", -1)):
		SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
		return
	var sv: Array = snap.get("values", []) as Array
	var n: int = values.size()
	if sv.size() != n:
		SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
		return
	var givens_orig: Array = _ints(level["givens"])
	for r in n:
		var row: Array = sv[r] as Array
		if row.size() != n:
			SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
			return
		for c in n:
			if int(givens_orig[r][c]) != 0 and int(row[c]) != int(givens_orig[r][c]):
				SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)
				return
	values = sv.duplicate(true)
	mistakes = int(snap.get("mistakes", 0))
	hints_used = int(snap.get("hints_used", 0))
	var sn: Array = snap.get("notes", []) as Array
	if sn.size() == n:
		var new_notes := []
		for r in n:
			var row := []
			var srow: Array = (sn[r] as Array) if sn[r] is Array else []
			for c in n:
				var d := {}
				if c < srow.size() and srow[c] is Array:
					for id in (srow[c] as Array):
						d[int(id)] = true
				row.append(d)
			new_notes.append(row)
		notes = new_notes
	print("ВОЗОБНОВЛЕНО: уровень %d/%d" % [GameState.act, GameState.level_idx])

## Подложка заголовка: тот же шрифт и кегль, белый текст с большей обводкой —
## видна тонкой каймой вокруг чёрной обводки основного текста (концентрично, без сдвига).
func _make_caption_backplate(font_size: int) -> Label:
	var lab := Label.new()
	lab.add_theme_font_size_override("font_size", font_size)
	lab.add_theme_color_override("font_color", Color(1, 1, 1, 1.0))
	lab.add_theme_color_override("font_outline_color", Color(1, 1, 1, 1.0))
	lab.add_theme_constant_override("outline_size", 34)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.anchor_left = 0.0
	lab.anchor_right = 1.0
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lab

## Ставит заголовок уровня и подпись темы над игровым полем.
## board_top — фактическая верхняя кромка рамки поля (board_layout.arrange()),
## bar_bottom — фактический низ кнопок верхней полосы.
## Обе границы живые: заголовок встаёт между полосой и полем на любом экране,
## при любом соотношении сторон и при любом вырезе камеры.
func place_captions(board_top: float, bar_bottom: float) -> void:
	if _level_title_label == null or _level_backplate_title == null:
		return
	# Высота строк — из фактических минимальных размеров шрифтов, не из чисел.
	var title_h: float = maxf(_level_title_label.get_combined_minimum_size().y, 46.0)
	var sub_h: float = maxf(_level_subtitle_label.get_combined_minimum_size().y, 36.0)
	var gap: float = 2.0
	# Подъём всего блока (заголовок + подпись) над кромкой поля.
	const LIFT: float = 15.0
	var block_h: float = title_h + sub_h
	# Низ блока прижат к кромке поля (с подъёмом LIFT), верх — не выше низа
	# верхней полосы; если места впритык, блок прижимается к полосе и не
	# налезает на кнопки.
	var title_top: float = clampf(
		board_top - block_h - gap - LIFT,
		bar_bottom + gap,
		maxf(board_top - block_h - LIFT, bar_bottom + gap))
	var title_bottom: float = title_top + title_h
	var sub_top: float = title_bottom
	var sub_bottom: float = sub_top + sub_h
	_place_caption_pair(_level_title_label, _level_backplate_title, title_top, title_bottom)
	_place_caption_pair(_level_subtitle_label, _level_backplate_subtitle, sub_top, sub_bottom)

## Текст и его белая подложка получают РОВНО одну и ту же рамку
## на ВСЮ ширину экрана; центрирование делает horizontal_alignment = CENTER.
## Никаких боковых констант вроде 430 / -140 — они были подогнаны под одну
## конкретную ширину и на других экранах уводили текст от центра.
## Рамка одинаковая у обоих слоёв, иначе белая кайма съезжает.
func _place_caption_pair(label: Label, backplate: Label, top: float, bottom: float) -> void:
	for lab in [label, backplate]:
		if lab == null:
			continue
		lab.anchor_left = 0.0
		lab.anchor_right = 1.0
		lab.anchor_top = 0.0
		lab.anchor_bottom = 0.0
		lab.offset_left = 0.0
		lab.offset_right = 0.0
		lab.offset_top = top
		lab.offset_bottom = bottom

## Низ верхней полосы — фактическая нижняя граница общего HBoxContainer.
## Это BASE_TOP_Y + _safe_top + 112 при штатной высоте полосы.
func top_bar_bottom() -> float:
	if _top_bar != null:
		return _top_bar.position.y + _top_bar.size.y
	return BASE_TOP_Y + _safe_top + TOP_BAR_H

func _build_info_labels() -> void:
	_level_title_label = Label.new()
	# Заголовки: оранжевый текст + чёрная обводка вплотную + белая подложка-«стикер» под ними.
	# Подложка — тот же текст белым с большей обводкой: видна только каймой снаружи чёрной.
	# Геометрия — по центру свободного промежутка между монетной плашкой (справа, до ~424)
	# и шестерёнкой (справа экрана): left 430, right -140. Текст обоих слоёв идентичен,
	# иначе кайма съезжает (разный кегль/ширина глифов между слоями — главный источник артефактов).
	_level_backplate_title = _make_caption_backplate(38)
	add_child(_level_backplate_title)
	_level_title_label = Label.new()
	_level_title_label.add_theme_font_size_override("font_size", 38)
	_level_title_label.add_theme_color_override("font_color", Color("#F58220"))
	_level_title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_level_title_label.add_theme_constant_override("outline_size", 14)
	_level_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_title_label.anchor_left = 0.0
	_level_title_label.anchor_right = 1.0
	_level_title_label.offset_left = 0
	_level_title_label.offset_right = 0
	_level_title_label.offset_top = 0
	_level_title_label.offset_bottom = 54
	_level_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_level_title_label)
	_level_backplate_subtitle = _make_caption_backplate(28)
	add_child(_level_backplate_subtitle)
	_level_subtitle_label = Label.new()
	_level_subtitle_label.add_theme_font_size_override("font_size", 28)
	_level_subtitle_label.add_theme_color_override("font_color", Color("#F58220"))
	_level_subtitle_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_level_subtitle_label.add_theme_constant_override("outline_size", 14)
	_level_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_subtitle_label.anchor_left = 0.0
	_level_subtitle_label.anchor_right = 1.0
	_level_subtitle_label.offset_left = 0
	_level_subtitle_label.offset_right = 0
	_level_subtitle_label.offset_top = 54
	_level_subtitle_label.offset_bottom = 100
	_level_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_level_subtitle_label)
	_refresh_level_caption()
	# _mistakes_label и _hints_label создаёт _build_top_center_box(): в центральном ряду
	# верхней полосы они стоят внутри плашек, с шрифтом 42.

func _difficulty_loc_key(diff: String) -> String:
	match diff:
		"medium":
			return "map.diff_medium"
		"hard":
			return "map.diff_hard"
		_:
			return "map.diff_easy"

func _refresh_level_caption() -> void:
	if _level_title_label == null or _level_subtitle_label == null:
		return
	var title := ""
	var subtitle := ""
	match GameState.mode:
		GameState.Mode.STORY:
			var ti := _theme_of_flat(GameState.level_idx)
			var theme_name := Levels.get_theme_name(GameState.act, ti)
			if theme_name == "":
				theme_name = str(level.get("theme_name", ""))
			var diff := str(level.get("difficulty", "easy"))
			if GameState.act == 0:
				title = Loc.tf("board.prologue_level", [GameState.level_idx + 1])
			else:
				title = Loc.tf("board.act_level", [GameState.act, GameState.level_idx + 1])
			subtitle = Loc.tf("board.theme_difficulty", [theme_name, Loc.t(_difficulty_loc_key(diff))])
		GameState.Mode.FREE:
			var theme_name := Levels.get_theme_name(0, 0)
			title = Loc.t("board.free")
			subtitle = Loc.tf("board.theme_difficulty", [theme_name, Loc.t(_difficulty_loc_key(GameState.difficulty))])
		GameState.Mode.DAILY:
			var theme_name := Levels.get_theme_name(0, 0)
			title = Loc.t("board.daily")
			subtitle = Loc.tf("board.theme_difficulty", [theme_name, Loc.t(_difficulty_loc_key(GameState.difficulty))])
		GameState.Mode.TEST:
			title = Loc.t("board.test")
			var n := int(level.get("size", 0))
			subtitle = "%d×%d" % [n, n] if n > 0 else ""
		_:
			title = Loc.t("board.free")
	_level_title_label.text = title
	_level_subtitle_label.text = subtitle
	if _level_backplate_title != null:
		_level_backplate_title.text = title
	if _level_backplate_subtitle != null:
		_level_backplate_subtitle.text = subtitle

func _refresh_mistakes() -> void:
	if _mistakes_label == null:
		return
	# Счётчик ошибок всегда виден; цвет — спокойный коричневый при 0, красный при
	# любой ошибке. Иконка error_ui.png при 0 ошибок приглушается, при ошибке —
	# горит в полную силу вместе с числом.
	_mistakes_label.visible = true
	_mistakes_label.add_theme_color_override(
		"font_color", Color("#C62828") if mistakes > 0 else Color("#5B4632"))
	_mistakes_label.text = str(mistakes)
	if _mistakes_dot != null:
		_mistakes_dot.modulate = Color(1, 1, 1, 1) if mistakes > 0 else Color(1, 1, 1, 0.55)

## Значок внутри пилюли ошибок: картинка error_ui.png.
func _make_mistakes_dot() -> TextureRect:
	var ex := TextureRect.new()
	ex.name = "MistakesIcon"
	ex.custom_minimum_size = Vector2(38, 38)
	ex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ex.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/error_ui.png"):
		ex.texture = load("res://assets/ui/error_ui.png")
	return ex
	if _mistakes_label == null:
		return
	# Счётчик ошибок всегда виден; цвет — спокойный коричневый при 0, красный при
	# любой ошибке. Кружок «!» тускнеет/наливается красным вместе с числом.
	_mistakes_label.visible = true
	_mistakes_label.add_theme_color_override(
		"font_color", Color("#C62828") if mistakes > 0 else Color("#5B4632"))
	_mistakes_label.text = str(mistakes)
	if _mistakes_dot != null:
		var dot := StyleBoxFlat.new()
		dot.bg_color = Color("#E05263") if mistakes > 0 else Color("#D8CDBB")
		dot.set_corner_radius_all(19)
		_mistakes_dot.add_theme_stylebox_override("panel", dot)


## Кремовая плашка с коричневой обводкой — общий вид ошибок и подсказок.
func _make_pill(node_name: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = node_name
	pill.custom_minimum_size = PILL_SIZE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = PILL_BG
	sb.border_color = PILL_BORDER_COLOR
	sb.set_border_width_all(PILL_BORDER)
	sb.set_corner_radius_all(PILL_RADIUS)
	pill.add_theme_stylebox_override("panel", sb)
	return pill

## Тексты верхней полосы (ошибки / подсказки / кнопка сброса) — отдельно от
## пересчёта доски: зовётся из _refresh(), _refresh_cell() и при смене языка.
## В режиме подтверждения кнопку не перезаписываем, иначе таймер 3 секунд
## визуально сбрасывался бы на каждом пересчёте доски.
func _refresh_status_texts() -> void:
	_refresh_mistakes()
	if _hints_label != null:
		_hints_label.text = str(hints_used)
	if _restart_btn != null and not _restart_armed:
		_restart_btn.set_icon_file("res://assets/ui/arrow_reset.png")
		_restart_btn.set_label("")

## Единая верхняя полоса: один HBoxContainer на всю ширину экрана.
## Порядок детей: back, монеты, ошибки, сброс, подсказки, шестерёнка.
## Ширина монет — по содержимому (SHRINK_BEGIN), сброс — EXPAND_FILL,
## поэтому он сам сжимается, когда число монет становится длиннее.
func _build_top_bar() -> void:
	if _top_bar == null:
		_top_bar = HBoxContainer.new()
		_top_bar.name = "TopBar"
		_top_bar.add_theme_constant_override("separation", TOP_BAR_SEP)
		_top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		_top_bar.anchor_left = 0.0
		_top_bar.anchor_right = 1.0
		_top_bar.anchor_top = 0.0
		_top_bar.anchor_bottom = 0.0
		add_child(_top_bar)

	# 1. Кнопка «назад» — фиксированные 112x112 у левого края.
	if _back_btn != null and _back_btn.get_parent() != _top_bar:
		_attach_to_top_bar(_back_btn)
	if _back_btn != null:
		_back_btn.custom_minimum_size = Vector2(112, 112)
		_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# 2. Пилюля монет — растягивается по числу, без фиксированной ширины.
	if _coins_btn != null and _coins_btn.get_parent() != _top_bar:
		_attach_to_top_bar(_coins_btn)
	if _coins_btn != null:
		_coins_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_coins_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_resize_coins_pill()

	# 3. Плашка ошибок.
	if _mistakes_pill == null:
		_mistakes_pill = _make_pill("MistakesPill")
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 8)
		mrow.alignment = BoxContainer.ALIGNMENT_CENTER
		mrow.mouse_filter = Control.MOUSE_FILTER_PASS
		_mistakes_pill.add_child(mrow)
		_mistakes_dot = _make_mistakes_dot()
		mrow.add_child(_mistakes_dot)
		_mistakes_label = Label.new()
		_mistakes_label.name = "MistakesLabel"
		_mistakes_label.add_theme_font_size_override("font_size", 42)
		_mistakes_label.add_theme_color_override("font_color", Color("#5B4632"))
		_mistakes_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_mistakes_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mistakes_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mistakes_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mrow.add_child(_mistakes_label)
	_attach_to_top_bar(_mistakes_pill)
	_mistakes_pill.custom_minimum_size = Vector2(112, 112)
	_mistakes_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mistakes_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# 4. Кнопка сброса — тянется по остатку и плавно сжимается.
	if _restart_btn == null:
		_restart_btn = BTN_SCENE.instantiate()
		if _restart_btn.get_script() == null:
			_restart_btn.set_script(preload("res://ui/btn_primary.gd"))
		_restart_btn.name = "BtnRestart"
		_restart_btn.set_variant("neutral")
		# Иконка — картинка круговой стрелки; текст появляется только при подтверждении.
		_restart_btn.set_icon_file("res://assets/ui/arrow_reset.png")
		_restart_btn.set_icon_size(84)
		_restart_btn.set_label("")
		_restart_btn.pressed.connect(_on_restart_pressed)
	_attach_to_top_bar(_restart_btn)
	_restart_btn.custom_minimum_size = Vector2(112, 112)
	_restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_restart_icon_padding()

	# 5. Плашка подсказок.
	if _hints_pill == null:
		_hints_pill = _make_pill("HintsPill")
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 8)
		hrow.alignment = BoxContainer.ALIGNMENT_CENTER
		hrow.mouse_filter = Control.MOUSE_FILTER_PASS
		_hints_pill.add_child(hrow)
		_hints_icon = TextureRect.new()
		_hints_icon.name = "HintsIcon"
		_hints_icon.custom_minimum_size = Vector2(42, 42)
		_hints_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hints_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# Лампочка: центрируем по вертикали, но сдвигаем вверх на ~3 px.
		# position.y в HBoxContainer бесполезен (контейнер его перезаписывает),
		# поэтому подъём делаем через нижний отступ в margin-контейнере.
		_hints_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var icon_lift := MarginContainer.new()
		icon_lift.add_theme_constant_override("margin_bottom", 6)
		icon_lift.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hints_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists("res://assets/ui/hint_pay.png"):
			_hints_icon.texture = load("res://assets/ui/hint_pay.png")
		icon_lift.add_child(_hints_icon)
		hrow.add_child(icon_lift)
		_hints_label = Label.new()
		_hints_label.name = "HintsLabel"
		_hints_label.add_theme_font_size_override("font_size", 42)
		_hints_label.add_theme_color_override("font_color", Color("#5B4632"))
		_hints_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_hints_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hints_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hints_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hrow.add_child(_hints_label)
	_attach_to_top_bar(_hints_pill)
	_hints_pill.custom_minimum_size = Vector2(112, 112)
	_hints_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hints_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# 6. Шестерёнка — фиксированные 112x112 у правого края.
	if _gear != null and _gear.get_parent() != _top_bar:
		_attach_to_top_bar(_gear)
	if _gear != null:
		_gear.custom_minimum_size = Vector2(112, 112)
		_gear.size_flags_horizontal = Control.SIZE_SHRINK_END
		_gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	_order_top_bar()
	_apply_top_bar_rect()
	_refresh_status_texts()

## Порядок детей в полосе: back, монеты, ошибки, сброс, подсказки, шестерёнка.
## move_child безопасен при повторных вызовах и не пересоздаёт узлы.
func _order_top_bar() -> void:
	if _top_bar == null:
		return
	var order: Array = [_back_btn, _coins_btn, _mistakes_pill, _restart_btn, _hints_pill, _gear]
	var idx := 0
	for n in order:
		if n != null and n.get_parent() == _top_bar:
			_top_bar.move_child(n, idx)
			idx += 1
## Переносит элемент в _top_bar. Кнопки сначала создаются детьми board
## (_fix_top_bar), поэтому add_child без remove_child дал бы «already has a parent».
func _attach_to_top_bar(n: Control) -> void:
	if n == null or _top_bar == null or n.get_parent() == _top_bar:
		return
	var p := n.get_parent()
	if p != null:
		p.remove_child(n)
	n.position = Vector2.ZERO
	_top_bar.add_child(n)
## Геометрия полосы: во всю ширину (20 / -20), высота 112, на Y = BASE_TOP_Y + _safe_top.
func _apply_top_bar_rect() -> void:
	if _top_bar == null:
		return
	_top_bar.offset_left = TOP_BAR_MARGIN_X
	_top_bar.offset_right = -TOP_BAR_MARGIN_X
	_top_bar.offset_top = BASE_TOP_Y + _safe_top
	_top_bar.offset_bottom = _top_bar.offset_top + TOP_BAR_H

## Боковые отступы в пилюле монет: контент не липнет к оранжевой рамке
## при любом числе монет (100 / 1330 / 10000) и симметричен слева и справа.
## $Box — HBoxContainer с PRESET_FULL_RECT: стягиваем его на 18 px с обеих сторон,
## а тем же отступом дублируем content_margin у стилей (страховка от пресета).
func _apply_coins_padding() -> void:
	if _coins_btn == null:
		return
	const SIDE_PAD := 18.0
	var box := _coins_btn.get_node_or_null("Box")
	if box is Control:
		var bx := box as Control
		bx.offset_left = SIDE_PAD
		bx.offset_right = -SIDE_PAD
	if box is BoxContainer:
		(box as BoxContainer).add_theme_constant_override("separation", 10)
	for st_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := _coins_btn.get_theme_stylebox(st_name)
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			flat.content_margin_left = 18
			flat.content_margin_right = 18

## Вертикальный «воздух» вокруг крупной иконки сброса: 12 px сверху и снизу,
## поэтому стрелка 84x84 занимает почти всю высоту кнопки (112).
func _apply_restart_icon_padding() -> void:
	if _restart_btn == null:
		return
	for st_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := _restart_btn.get_theme_stylebox(st_name)
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			flat.content_margin_top = 12
			flat.content_margin_bottom = 12

## Старое имя для обратной совместимости: строит ту же единую полосу.
func _build_top_center_box() -> void:
	_build_top_bar()

## Первый тап — режим подтверждения на 3 секунды; повторный тап — сброс уровня.
func _on_restart_pressed() -> void:
	if is_won:
		return
	if not _restart_armed:
		_restart_armed = true
		if _restart_btn != null:
			_restart_btn.set_icon(null)
			_restart_btn.set_label(Loc.t("board.restart_confirm"))
			_restart_btn.set_label_size(32)
		_restart_timer = get_tree().create_timer(RESTART_CONFIRM_MS / 1000.0)
		_restart_timer.timeout.connect(_disarm_restart)
		return
	_restart_level()

func _disarm_restart() -> void:
	_restart_armed = false
	if _restart_btn != null:
		_restart_btn.set_icon_file("res://assets/ui/arrow_reset.png")
		_restart_btn.set_label("")

## Сброс текущего уровня: снимаем режим подсказки, сбрасываем состояние,
## перерисовываем доску/лоток/монеты и чистим сохранённый снимок партии (STORY).
func _restart_level() -> void:
	_restart_armed = false
	_restart_timer = null
	if _restart_btn != null:
		_restart_btn.set_icon_file("res://assets/ui/arrow_reset.png")
		_restart_btn.set_label("")
	_cancel_hint_pick()
	_reset_state(int(level["size"]))
	var n2: int = int(level["size"])
	for r in n2:
		for c in n2:
			grid.set_given_marker(r * n2 + c, given[r][c])
	_refresh()
	_refresh_slots()
	_refresh_coins()
	_sync_hint_buttons()
	if GameState.mode == GameState.Mode.STORY:
		SaveSystem.clear_snapshot(GameState.act, GameState.level_idx)

func _ensure_solution() -> void:
	if not solution.is_empty():
		return
	solution = Solver.solve(_ints(level["givens"]), regions)
