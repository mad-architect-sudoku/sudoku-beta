extends RefCounted
## Экран победы: затемнение, карточка со звёздами-картинками, монетами,
## конфетти, удвоение награды за рекламу, кнопки из кита ui/.
const BTN_SCENE := preload("res://ui/btn_primary.tscn")
var board: Control
var _layer: Control
var _card: Control
var _stars: Array = []
var _coin_icon: TextureRect
var _coins_label: Label
var _double_btn: BtnPrimary
var _next_btn: BtnPrimary
var _earned := 0
var _pending_double := false
var _doubled := false

var _title: Label
var _hint_label: Label
var _retry_btn: BtnPrimary
var _mode: int = 0
var _stars_n: int = 0

func _init(p_board: Control) -> void:
	board = p_board
	SaveSystem.setting_changed.connect(_on_setting_changed)

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	_refresh_texts()

func build() -> void:
	_layer = Control.new()
	_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.visible = false
	board.add_child(_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.10, 0.20, 0.45)
	_layer.add_child(scrim)
	_card = Control.new()
	_card.custom_minimum_size = Vector2(680, 820)
	_layer.add_child(_card)
	var card_bg := StyleBoxFlat.new()
	card_bg.bg_color = Color("#FFF9EC")
	card_bg.border_color = Color("#8B5A2B")
	card_bg.set_border_width_all(6)
	card_bg.set_corner_radius_all(28)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", card_bg)
	_card.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	_card.add_child(box)
	_title = Label.new()
	_title.text = ""
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 60)
	_title.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(_title)
	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 16)
	box.add_child(stars_row)
	for i in 3:
		var s := TextureRect.new()
		s.custom_minimum_size = Vector2(96, 96)
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stars_row.add_child(s)
		_stars.append(s)
	var coins_row := HBoxContainer.new()
	coins_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coins_row.add_theme_constant_override("separation", 12)
	box.add_child(coins_row)
	_coin_icon = TextureRect.new()
	_coin_icon.texture = load("res://assets/ui/coin.png")
	_coin_icon.custom_minimum_size = Vector2(48, 48)
	_coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins_row.add_child(_coin_icon)
	_coins_label = Label.new()
	_coins_label.add_theme_font_size_override("font_size", 44)
	_coins_label.add_theme_color_override("font_color", Color("#2E7D32"))
	coins_row.add_child(_coins_label)
	_hint_label = Label.new()
	_hint_label.text = ""
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 28)
	_hint_label.add_theme_color_override("font_color", Color("#9AA0A6"))
	box.add_child(_hint_label)
	## CenterContainer не растягивает содержимое по горизонтали
	var double_wrap := CenterContainer.new()
	double_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var double_row := HBoxContainer.new()
	double_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(double_row)
	_double_btn = BTN_SCENE.instantiate()
	if _double_btn.get_script() == null:
		_double_btn.set_script(preload("res://ui/btn_primary.gd"))
	_double_btn.set_variant("green")
	_double_btn.set_icon_file("res://assets/ui/hint_ad.png")
	_double_btn.set_label("")
	_double_btn.set_label_size(36)
	_double_btn.set_min_size(540, 96)
	_double_btn.visible = false
	_double_btn.pressed.connect(_on_double)
	double_row.add_child(_double_btn)
	_double_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	box.add_child(btns)
	_retry_btn = _kit_btn("neutral", "", _on_retry)
	btns.add_child(_retry_btn)
	_next_btn = _kit_btn("orange", "", _on_next)
	btns.add_child(_next_btn)

func _kit_btn(variant: String, label: String, cb: Callable) -> BtnPrimary:
	var b: BtnPrimary = BTN_SCENE.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.set_variant(variant)
	b.set_label(label)
	b.set_label_size(36)
	b.set_min_size(260, 96)
	b.pressed.connect(cb)
	return b

func _refresh_texts() -> void:
	## Смена языка может прийти до build(): окна ещё нет — просто выходим.
	if _layer == null:
		return
	_title.text = Loc.t("win.title")
	_hint_label.text = Loc.t("win.hint")
	_retry_btn.set_label(Loc.t("win.retry"))
	_coins_label.text = Loc.tf("win.coins", [_earned]) if _earned > 0 else Loc.t("win.coins_none")
	_coin_icon.visible = _earned > 0
	_double_btn.visible = _earned > 0 and not _doubled
	if _earned > 0:
		_double_btn.set_label(Loc.tf("win.double_amount", [_earned]) if _doubled else Loc.t("win.double"))
	match _mode:
		0: _next_btn.set_label(Loc.t("win.next_views"))
		1:
			if GameState.came_from_map:
				_next_btn.set_label(Loc.t("win.next_map"))
			else:
				var last: bool = GameState.level_idx >= Levels.level_count(GameState.act) - 1
				_next_btn.set_label(Loc.t("win.next_act_done") if last else Loc.t("win.next"))
		2: _next_btn.set_label(Loc.t("win.next_new"))
		_: _next_btn.set_label(Loc.t("win.next_menu"))

func show(stars_n: int, earned: int, mode: int) -> void:
	stars_n = maxi(stars_n, 1)
	_stars_n = stars_n
	_mode = mode
	_earned = earned
	_doubled = false
	_pending_double = false
	for i in 3:
		(_stars[i] as TextureRect).texture = load("res://assets/ui/star_gold.png" if i < _stars_n else "res://assets/ui/star_gray.png")
	_refresh_texts()
	_layer.visible = true
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.8, 0.8)
	var tw := board.create_tween()
	tw.tween_property(_card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	_confetti()

func is_pending_double() -> bool:
	return _pending_double and _layer.visible

func on_double_rewarded() -> void:
	_pending_double = false
	if _doubled or _earned <= 0:
		return
	_doubled = true
	SaveSystem.set_coins(SaveSystem.get_coins() + _earned)
	_earned *= 2
	_refresh_texts()
	board._refresh_coins()
	board.audio.play("pop")
	var tw := board.create_tween()
	_coin_icon.pivot_offset = _coin_icon.size / 2.0
	tw.tween_property(_coin_icon, "scale", Vector2(1.3, 1.3), 0.12)
	tw.tween_property(_coin_icon, "scale", Vector2.ONE, 0.15)

func _on_double() -> void:
	if _doubled or _pending_double or _earned <= 0:
		return
	_pending_double = true
	board.audio.play("click")
	AdService.show_rewarded()

func retry() -> void:
	_layer.visible = false
	_pending_double = false
	board._reset_state(int(board.level["size"]))
	board._refresh()
	board._refresh_slots()

func next() -> void:
	match board._mode:
		0: board.get_tree().change_scene_to_file("res://scenes/test/test_levels.tscn")
		1:
			if GameState.came_from_map:
				GameState.came_from_map = false
				board.get_tree().change_scene_to_file("res://scenes/map.tscn")
			else:
				board._advance_story()
				if GameState.level_idx >= Levels.level_count(GameState.act):
					board.get_tree().change_scene_to_file("res://scenes/menu.tscn")
				else:
					board.get_tree().change_scene_to_file("res://scenes/board.tscn")
		2: board.get_tree().change_scene_to_file("res://scenes/board.tscn")
		_: board.get_tree().change_scene_to_file("res://scenes/menu.tscn")

func position_card(w: float, h: float) -> void:
	if _card != null:
		_card.position = Vector2((w - 680) / 2.0, (h - 820) / 2.0)

func _confetti() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cols := [Color("#E74C3C"), Color("#F1C40F"), Color("#2ECC71"),
		Color("#3498DB"), Color("#9B59B6"), Color("#FD79A8")]
	for i in 44:
		var c := ColorRect.new()
		c.color = cols[i % cols.size()]
		c.size = Vector2(16, 16)
		c.pivot_offset = Vector2(8, 8)
		c.position = Vector2(rng.randf_range(0, board.size.x), rng.randf_range(-80, -16))
		c.rotation = rng.randf_range(0, TAU)
		_layer.add_child(c)
		var tw := board.create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position:y", board.size.y + 40, rng.randf_range(1.1, 1.9))
		tw.tween_property(c, "rotation", c.rotation + rng.randf_range(-6, 6), 1.6)
		tw.tween_property(c, "modulate:a", 0.0, 1.8)
		tw.chain().tween_callback(c.queue_free)

func _on_retry() -> void:
	board.audio.play("click")
	retry()

func _on_next() -> void:
	board.audio.play("click")
	next()
