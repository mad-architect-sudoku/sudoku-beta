extends CanvasLayer
## Общие настройки поверх любого экрана: звуки, музыка, сброс прогресса.
## Владеет оверлеем и единым стилем шестерёнки для всех экранов.
## Понимает и Button, и TextureButton (в меню именно TextureButton).

const GEAR_SIZE := 112
const BTN_SCENE := preload("res://ui/btn_primary.tscn")
const GEAR_CANDIDATES := [
	"res://assets/ui/gear.png",
	"res://assets/ui/settings.png",
	"res://assets/ui/icon_settings.png",
	"res://assets/gear.png",
]
const UI_DIR := "res://assets/ui/"

var _root: Control = null
var _sfx_btn: BtnPrimary
var _music_btn: BtnPrimary
var _lang_btn: BtnPrimary
var _autonotes_btn: BtnPrimary
var _premium_btn: BtnPrimary
var _premium_dev_btn: BtnPrimary
var _close_btn: BtnPrimary
var _reset_btn: BtnPrimary
var _title: Label
var _reset_armed: bool = false

func _ready() -> void:
	layer = 100
	SaveSystem.setting_changed.connect(_on_setting_changed)

## Единый стиль шестерёнки: размер, одна текстура, затемнение нажатия.
func style_gear(b: BaseButton) -> void:
	b.custom_minimum_size = Vector2(GEAR_SIZE, GEAR_SIZE)
	var tex: Texture2D = null
	for cand in GEAR_CANDIDATES:
		if ResourceLoader.exists(cand):
			tex = load(cand)
			break
	if b is TextureButton:
		var tb := b as TextureButton
		tb.texture_normal = tex
		tb.texture_pressed = null
		tb.texture_hover = null
		tb.texture_disabled = null
		tb.texture_focused = null
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	elif b is Button:
		var bb := b as Button
		if tex != null:
			bb.icon = tex
			bb.expand_icon = true
			bb.text = ""
		else:
			bb.text = "⚙"
			bb.add_theme_font_size_override("font_size", 44)
		for ic in ["pressed", "hover", "disabled", "focus"]:
			bb.remove_theme_icon_override(ic)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0)
			if st == "hover":
				sb.bg_color = Color(1, 1, 1, 0.12)
			sb.set_corner_radius_all(20)
			bb.add_theme_stylebox_override(st, sb)
	if not b.button_down.is_connected(_gear_down):
		b.button_down.connect(_gear_down.bind(b))
	if not b.button_up.is_connected(_gear_up):
		b.button_up.connect(_gear_up.bind(b))
	b.modulate = Color.WHITE

func _gear_down(b: BaseButton) -> void:
	b.modulate = Color(0.72, 0.72, 0.72)

func _gear_up(b: BaseButton) -> void:
	b.modulate = Color.WHITE

## Одинаковая шестерёнка для любого экрана; сама открывает настройки.
func make_gear() -> Button:
	var b := Button.new()
	style_gear(b)
	b.pressed.connect(open)
	return b

func open() -> void:
	if _root == null:
		_build()
	_root.visible = true
	_refresh()

func close() -> void:
	_reset_armed = false
	if _root != null:
		_root.visible = false

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.10, 0.20, 0.45)
	_root.add_child(scrim)
	# Карточка растёт по содержимому и центрируется: строк стало больше
	# (автозаметки + премиум), фиксированная высота их обрезала.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(880, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFF9EC")
	bg.border_color = Color("#8B5A2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(28)
	bg.set_content_margin_all(40)
	card.add_theme_stylebox_override("panel", bg)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(780, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	card.add_child(box)
	_title = Label.new()
	_title.text = ""
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 56)
	_title.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(_title)
	_sfx_btn = _button("", _on_toggle_sfx)
	box.add_child(_sfx_btn)
	_music_btn = _button("", _on_toggle_music)
	box.add_child(_music_btn)
	# DEV: ручное отключение премиума (не стирает покупку).
	_premium_dev_btn = _button("", _on_toggle_premium_dev)
	box.add_child(_premium_dev_btn)
	_lang_btn = _button("", _on_cycle_language)
	box.add_child(_lang_btn)
	# Длинные строки — шрифт меньше, иначе текст упирается в рамку.
	_autonotes_btn = _button("", _on_autonotes_pressed, 32)
	box.add_child(_autonotes_btn)
	_premium_btn = _button("", _on_premium_pressed, 30)
	_premium_btn.set_icon_file("res://assets/ui/icon_crown.png")
	_premium_btn.set_icon_size(44)
	box.add_child(_premium_btn)
	_reset_btn = _button("", _on_reset_progress)
	box.add_child(_reset_btn)
	_close_btn = _button("", close)
	box.add_child(_close_btn)

func _button(text: String, cb: Callable, label_size: int = 36) -> BtnPrimary:
	var b: BtnPrimary = BTN_SCENE.instantiate()
	if b.get_script() == null:
		b.set_script(preload("res://ui/btn_primary.gd"))
	b.set_variant("orange")
	b.set_label(text)
	b.set_label_size(label_size)
	b.set_min_size(680, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b

func _refresh() -> void:
	_title.text = Loc.t("settings.title")
	_sfx_btn.set_label(Loc.t("settings.sfx_on") if SaveSystem.get_setting("sfx", true) else Loc.t("settings.sfx_off"))
	_music_btn.set_label(Loc.t("settings.music_on") if SaveSystem.get_setting("music", true) else Loc.t("settings.music_off"))
	_premium_dev_btn.set_label(Loc.t("settings.premium_dev_on") if not SaveSystem.is_premium_dev_off() else Loc.t("settings.premium_dev_off"))
	_lang_btn.set_label(Loc.tf("settings.language", [Loc.t("lang." + Loc.lang())]))
	_close_btn.set_label(Loc.t("settings.close"))
	_reset_btn.set_label(Loc.t("settings.reset_confirm") if _reset_armed else Loc.t("settings.reset"))
	var prem: bool = SaveSystem.is_premium()
	if prem:
		_autonotes_btn.set_label(Loc.t("settings.autonotes_on") if SaveSystem.get_setting("autonotes", false) else Loc.t("settings.autonotes_off"))
		_autonotes_btn.set_variant("green")
		_premium_btn.set_label(Loc.t("settings.premium_active"))
		_premium_btn.set_variant("green")
	else:
		_autonotes_btn.set_label(Loc.t("settings.autonotes_locked"))
		_autonotes_btn.set_variant("neutral")
		_premium_btn.set_label(Loc.t("settings.premium_buy"))
		_premium_btn.set_variant("orange")

func _on_toggle_sfx() -> void:
	SaveSystem.set_setting("sfx", not SaveSystem.get_setting("sfx", true))
	_refresh()

func _on_toggle_music() -> void:
	SaveSystem.set_setting("music", not SaveSystem.get_setting("music", true))
	_refresh()

func _on_toggle_premium_dev() -> void:
	SaveSystem.set_premium_dev_off(not SaveSystem.is_premium_dev_off())
	_refresh()

func _on_cycle_language() -> void:
	Loc.set_lang(Loc.next_lang())

func _on_autonotes_pressed() -> void:
	if not SaveSystem.is_premium():
		return
	SaveSystem.set_setting("autonotes", not SaveSystem.get_setting("autonotes", false))
	_refresh()

func _on_premium_pressed() -> void:
	# Тестовый путь без реального платежа: премиум включается одним нажатием.
	# Позже сюда встанет стор (Google Play) с подтверждением покупки.
	if SaveSystem.is_premium():
		return
	SaveSystem.set_premium(true)
	_refresh()

func _on_setting_changed(_key: String, _value: Variant) -> void:
	if _root != null and _root.visible:
		_refresh()

func _on_reset_progress() -> void:
	_show_reset_dialog()

func _show_reset_dialog() -> void:
	if _root == null or not _root.visible:
		return
	var dlg := Control.new()
	dlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dlg)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.10, 0.20, 0.55)
	dlg.add_child(scrim)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFF9EC")
	bg.border_color = Color("#2B2B2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(28)
	bg.set_content_margin_all(44)
	card.add_theme_stylebox_override("panel", bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(center)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	card.add_child(box)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = Loc.t("settings.reset_title")
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(title)
	box.add_child(_reset_list(Loc.t("settings.reset_will"), Color("#C0392B"), [
		Loc.t("settings.reset_will_levels"),
		Loc.t("settings.reset_will_coins"),
		Loc.t("settings.reset_will_daily"),
	]))
	box.add_child(_reset_list(Loc.t("settings.reset_keep"), Color("#2E7D32"), [
		Loc.t("settings.reset_keep_coins"),
		Loc.t("settings.reset_keep_premium"),
		Loc.t("settings.reset_keep_settings"),
	]))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	box.add_child(btns)
	var cancel := _button(Loc.t("settings.reset_cancel"), func() -> void: dlg.queue_free())
	cancel.set_variant("neutral")
	cancel.set_label_size(28)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.set_min_size(300, 96)
	btns.add_child(cancel)
	var confirm := _button(Loc.t("settings.reset_confirm_btn"), func() -> void:
		dlg.queue_free()
		_reset_armed = false
		SaveSystem.reset_progress()
		close()
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	confirm.set_variant("red")
	confirm.set_label_size(28)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.set_min_size(300, 96)
	btns.add_child(confirm)

func _reset_list(head_text: String, head_color: Color, items: Array) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var head := Label.new()
	head.text = head_text
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", head_color)
	box.add_child(head)
	for it in items:
		var lb := Label.new()
		lb.text = "• " + str(it)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.add_theme_font_size_override("font_size", 30)
		lb.add_theme_color_override("font_color", Color("#5B4632"))
		box.add_child(lb)
	return box
	
func ui_icon(file: String) -> Texture2D:
	var p := UI_DIR + file
	if ResourceLoader.exists(p):
		return load(p)
	return null

## Пилюля-монетка в семействе оранжевых кнопок: крупная монета слева,
## белый текст справа, всегда активна; текст обновляют вызывающие сцены.
func style_coin(b: Button) -> void:
	b.disabled = false
	var coin := ui_icon("coin.png")
	if coin != null:
		b.icon = coin
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 64)
		b.add_theme_constant_override("h_separation", 12)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.border_color = Color("#8B5A2B")
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(28)
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		match st:
			"normal": sb.bg_color = Color("#F58220")
			"hover": sb.bg_color = Color("#FF9A3D")
			"pressed": sb.bg_color = Color("#D96F1A")
			"disabled":
				sb.bg_color = Color("#D9D4C8")
				sb.border_color = Color("#C9C2B4")
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color("#FFFFFF"))
	b.add_theme_color_override("font_disabled_color", Color("#9A938A"))
	b.add_theme_font_size_override("font_size", 40)

## Значок слева от текста в кнопке HUD (в стиле шестерёнки).
func set_button_icon(b: Button, file: String, size: int = 40) -> void:
	var tex := ui_icon(file)
	if tex == null:
		return
	b.icon = tex
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", size)
	b.add_theme_constant_override("h_separation", 10)
	
## Центрированный блок «иконка+текст» внутри кнопки: больше не съезжает.
func set_centered_content(b: Button, icon_file: String, text: String, font_color: Color, font_size: int = 30) -> void:
	b.text = ""
	for ch in b.get_children():
		if ch.name == "CenterBox":
			ch.free()
	var box := HBoxContainer.new()
	box.name = "CenterBox"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var tex := ui_icon(icon_file)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(34, 34)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tr)
	var lb := Label.new()
	lb.name = "Txt"
	lb.text = text
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", font_color)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lb)
	
## Сменить текст/цвет уже созданного центрированного блока, не трогая узлы.
func set_centered_text(b: Button, text: String, font_color: Color) -> void:
	var lb := b.get_node_or_null("CenterBox/Txt") as Label
	if lb != null:
		lb.text = text
		lb.add_theme_color_override("font_color", font_color)
