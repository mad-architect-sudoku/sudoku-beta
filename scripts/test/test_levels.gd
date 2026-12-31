extends Control
## Тестовое меню: 8 видов уровней на фирменном небе.
## Клик открывает доску в режиме TEST; "Назад" на доске возвращает сюда.

const CONFIGS := [
	{"n": 4, "bw": 2, "bh": 2, "jig": false, "title": "test.4x4_classic"},
	{"n": 4, "bw": 2, "bh": 2, "jig": true,  "title": "test.4x4_jigsaw"},
	{"n": 6, "bw": 2, "bh": 3, "jig": false, "title": "test.6x6_blocks_2x3"},
	{"n": 6, "bw": 2, "bh": 3, "jig": true,  "title": "test.6x6_jigsaw_2x3"},
	{"n": 6, "bw": 3, "bh": 2, "jig": false, "title": "test.6x6_blocks_3x2"},
	{"n": 6, "bw": 3, "bh": 2, "jig": true,  "title": "test.6x6_jigsaw_3x2"},
	{"n": 9, "bw": 3, "bh": 3, "jig": false, "title": "test.9x9_classic"},
	{"n": 9, "bw": 3, "bh": 3, "jig": true,  "title": "test.9x9_jigsaw"},
]

var _title: Label = null
var _menu_btn: Button = null
var _config_btns: Array[Button] = []

func _ready() -> void:
	SaveSystem.setting_changed.connect(_on_setting_changed)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = SkyBg.make(1080, 1920)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	add_child(box)

	_title = Label.new()
	_title.text = Loc.t("test.title")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 56)
	_title.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(_title)

	for i in CONFIGS.size():
		var cfg_btn: Button = _make_button(Loc.t(str(CONFIGS[i]["title"])), _on_pick.bind(i))
		_config_btns.append(cfg_btn)
		box.add_child(cfg_btn)
	_menu_btn = _make_button(Loc.t("test.menu"), _on_menu)
	box.add_child(_menu_btn)

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang":
		return
	if _title != null:
		_title.text = Loc.t("test.title")
	for i in _config_btns.size():
		_config_btns[i].text = Loc.t(str(CONFIGS[i]["title"]))
	if _menu_btn != null:
		_menu_btn.text = Loc.t("test.menu")

## Кремовая кнопка с коричневой рамкой в стиле доски.
func _make_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(560, 96)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", Color("#5B4632"))
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#FFF9EC") if state != "hover" else Color("#FFFFFF")
		st.border_color = Color("#8B5A2B")
		st.set_border_width_all(4)
		st.set_corner_radius_all(18)
		b.add_theme_stylebox_override(state, st)
	b.pressed.connect(cb)
	return b

func _on_pick(i: int) -> void:
	GameState.mode = GameState.Mode.TEST
	GameState.test_cfg = CONFIGS[i]
	get_tree().change_scene_to_file("res://scenes/board.tscn")

func _on_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
