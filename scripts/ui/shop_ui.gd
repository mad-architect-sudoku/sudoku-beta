extends CanvasLayer
## Магазин монет: оверлей поверх любой сцены.
## Тестовый режим: кнопки пакетов сразу начисляют монеты,
## кнопка «+25 за рекламу» вызывает AdService.
const BTN_SCENE := preload("res://ui/btn_primary.tscn")
const PACKS := [
	{"coins": 100, "price": "$0.99"},
	{"coins": 500, "price": "$3.99"},
	{"coins": 1500, "price": "$9.99"},
]
const AD_REWARD := 25
var _root: Control = null
var _balance_label: Label = null
var _title: Label = null
var _note: Label = null
var _pack_labels: Array = []
var _pending_ad := false

func _ready() -> void:
	layer = 101
	set_process(false)
	AdService.rewarded_finished.connect(_on_ad_rewarded)
	SaveSystem.setting_changed.connect(_on_setting_changed)

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	_refresh()

func open() -> void:
	if _root == null:
		_build()
	_refresh()
	_root.visible = true

func close() -> void:
	if _root != null:
		_root.visible = false
	_pending_ad = false

func is_pending_ad() -> bool:
	return _pending_ad and (_root != null and _root.visible)

func _build() -> void:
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
	card.custom_minimum_size = Vector2(820, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFF9EC")
	bg.border_color = Color("#2B2B2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(28)
	bg.set_content_margin_all(40)
	card.add_theme_stylebox_override("panel", bg)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	card.add_child(box)
	## Заголовок + крестик
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	box.add_child(header)
	var coin_ic := TextureRect.new()
	coin_ic.texture = load("res://assets/ui/coin.png")
	coin_ic.custom_minimum_size = Vector2(48, 48)
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(coin_ic)
	_title = Label.new()
	_title.text = ""
	_title.add_theme_font_size_override("font_size", 48)
	_title.add_theme_color_override("font_color", Color("#5B4632"))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_btn := _icon_btn("res://assets/ui/icon_close.png", 56, close)
	header.add_child(close_btn)
	## Баланс
	var bal_row := HBoxContainer.new()
	bal_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bal_row.add_theme_constant_override("separation", 12)
	box.add_child(bal_row)
	var bal_ic := TextureRect.new()
	bal_ic.texture = load("res://assets/ui/coin.png")
	bal_ic.custom_minimum_size = Vector2(36, 36)
	bal_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bal_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bal_row.add_child(bal_ic)
	_balance_label = Label.new()
	_balance_label.add_theme_font_size_override("font_size", 36)
	_balance_label.add_theme_color_override("font_color", Color("#5B4632"))
	bal_row.add_child(_balance_label)
	## Пакеты
	for pack in PACKS:
		box.add_child(_pack_btn(pack["coins"], pack["price"]))
	## Подпись
	_note = Label.new()
	_note.text = ""
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 24)
	_note.add_theme_color_override("font_color", Color("#9AA0A6"))
	box.add_child(_note)

func _pack_btn(coins: int, price: String) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFFFFF")
	bg.border_color = Color("#2B2B2B")
	bg.set_border_width_all(4)
	bg.set_corner_radius_all(20)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 88)
	panel.add_theme_stylebox_override("panel", bg)
	var inner := HBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 16)
	panel.add_child(inner)
	var ic := TextureRect.new()
	ic.texture = load("res://assets/ui/coin.png")
	ic.custom_minimum_size = Vector2(40, 40)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inner.add_child(ic)
	var lb := Label.new()
	lb.text = Loc.tf("shop.coins", [coins])
	lb.set_meta("coins", coins)
	_pack_labels.append(lb)
	lb.add_theme_font_size_override("font_size", 32)
	lb.add_theme_color_override("font_color", Color("#5B4632"))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(lb)
	var price_btn := BTN_SCENE.instantiate()
	if price_btn.get_script() == null:
		price_btn.set_script(preload("res://ui/btn_primary.gd"))
	price_btn.set_variant("orange")
	price_btn.set_label(price)
	price_btn.set_label_size(28)
	price_btn.set_min_size(160, 64)
	price_btn.pressed.connect(_on_pack_pressed.bind(coins))
	inner.add_child(price_btn)
	row.add_child(panel)
	return row

func _icon_btn(icon_path: String, size: int, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	var tex := load(icon_path) if ResourceLoader.exists(icon_path) else null
	if tex != null:
		b.icon = tex
		b.expand_icon = true
	b.text = ""
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		if st == "hover":
			sb.bg_color = Color(1, 1, 1, 0.12)
		sb.set_corner_radius_all(28)
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	return b

func _refresh() -> void:
	if _title != null:
		_title.text = Loc.t("shop.title")
	if _note != null:
		_note.text = Loc.t("shop.note")
	for lb in _pack_labels:
		var l: Label = lb as Label
		l.text = Loc.tf("shop.coins", [int(l.get_meta("coins"))])
	if _balance_label != null:
		_balance_label.text = Loc.tf("shop.balance", [SaveSystem.get_coins()])

func _on_pack_pressed(coins: int) -> void:
	## Тестовый режим: сразу начисляем как купленные (потраченные не вернёт сброс).
	SaveSystem.add_purchased_coins(coins)
	SaveSystem.set_coins(SaveSystem.get_coins() + coins)
	_refresh()
	## Обновить монеты на доске/меню, если они видны.
	_refresh_external()

func _on_ad_pressed() -> void:
	if _pending_ad:
		return
	_pending_ad = true
	AdService.show_rewarded()

func _on_ad_rewarded() -> void:
	if not is_pending_ad():
		return
	_pending_ad = false
	SaveSystem.set_coins(SaveSystem.get_coins() + AD_REWARD)
	_refresh()
	_refresh_external()

func _refresh_external() -> void:
	## Обновить пилюлю монет на доске, если она есть.
	var board := get_tree().current_scene
	if board != null and board.has_method("_refresh_coins"):
		board._refresh_coins()
	## Обновить пилюлю в меню, если оно активно.
	var menu := get_tree().root.get_node_or_null("Menu")
	if menu != null and menu.has_method("_build_coin_pill"):
		menu._build_coin_pill()
