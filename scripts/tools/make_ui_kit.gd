extends Node
## Запусти один раз: пустая сцена + Node с этим скриптом + F6.
## Перезаписывает res://ui/theme.tres, btn_primary.gd, btn_primary.tscn.

const GD_SRC := '''extends Button
class_name BtnPrimary
const VAR := {
	"orange": ["", "LblWhite"],
	"green": ["BtnGreen", "LblWhite"],
	"yellow": ["BtnYellow", "LblDark"],
	"neutral": ["BtnNeutral", "LblNeutral"],
	"neutral_on": ["BtnNeutralOn", "LblNeutral"],
}
@onready var _icon: TextureRect = $Box/Icon
@onready var _label: Label = $Box/Label
func _ready() -> void:
	text = ""
	set_variant("orange")
func set_variant(v: String) -> void:
	var p: Array = VAR.get(v, VAR["orange"])
	theme_type_variation = p[0]
	_label.theme_type_variation = p[1]
func set_label(t: String) -> void:
	_label.text = t
func set_icon(tex: Texture2D) -> void:
	_icon.texture = tex
	_icon.visible = tex != null
func set_icon_file(path: String) -> void:
	set_icon(load(path) if ResourceLoader.exists(path) else null)
func set_enabled(on: bool) -> void:
	disabled = not on
	var m := Color.WHITE if on else Color(0.62, 0.60, 0.57, 1)
	_label.modulate = m
	_icon.modulate = m
func set_min_size(w: float, h: float) -> void:
	custom_minimum_size = Vector2(w, h)
'''

func _ready() -> void:
	DirAccess.open("res://").make_dir_recursive("ui")
	var f := FileAccess.open("res://ui/btn_primary.gd", FileAccess.WRITE)
	f.store_string(GD_SRC)
	f.close()
	var th := Theme.new()
	th.set_stylebox("normal", "Button", _sb("#F58220", "#171310", 7))
	th.set_stylebox("hover", "Button", _sb("#FF9A3D", "#171310", 9))
	th.set_stylebox("pressed", "Button", _sb("#D96F1A", "#171310", 2))
	th.set_stylebox("disabled", "Button", _sb("#D9D4C8", "#C9C2B4", 0, 2))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color.WHITE)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("#9A938A"))
	th.set_font_size("font_size", "Button", 40)
	_var(th, "BtnGreen", "#4CAF50", "#66BB6A", "#388E3C", "#2E7D32")
	_var(th, "BtnYellow", "#F5C542", "#FFD966", "#D4A017", "#171310")
	_var(th, "BtnNeutral", "#FFFFFF", "#FFF3D9", "#F3E2B8", "#8B5A2B")
	_var(th, "BtnNeutralOn", "#FFF3E0", "#FFEFD5", "#FCE4C0", "#E67E22")
	_lbl(th, "LblWhite", Color.WHITE, 40)
	_lbl(th, "LblDark", Color("#3A2E25"), 40)
	_lbl(th, "LblNeutral", Color("#5B4632"), 30)
	ResourceSaver.save(th, "res://ui/theme.tres")
	var root := Button.new()
	root.name = "BtnPrimary"
	root.theme = th
	root.custom_minimum_size = Vector2(860, 116)
	root.set_script(ResourceLoader.load("res://ui/btn_primary.gd", "Script", ResourceLoader.CACHE_MODE_IGNORE))
	var box := HBoxContainer.new()
	box.name = "Box"
	root.add_child(box)
	box.owner = root
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	var icon := TextureRect.new()
	icon.name = "Icon"
	box.add_child(icon)
	icon.owner = root
	icon.visible = false
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb := Label.new()
	lb.name = "Label"
	box.add_child(lb)
	lb.owner = root
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://ui/btn_primary.tscn")
	print("UI KIT СОЗДАН: ui/theme.tres, ui/btn_primary.gd, ui/btn_primary.tscn")

func _sb(bg: String, border: String, shadow: int, bw: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.border_color = Color(border)
	s.set_border_width_all(bw)
	s.set_corner_radius_all(26)
	s.content_margin_left = 36
	s.content_margin_right = 36
	s.content_margin_top = 18
	s.content_margin_bottom = 24
	if shadow > 0:
		s.shadow_color = Color(border)
		s.shadow_offset = Vector2(0, shadow)
	return s

func _var(th: Theme, name: String, n: String, h: String, p: String, border: String) -> void:
	th.set_type_variation(name, "Button")
	th.set_stylebox("normal", name, _sb(n, border, 0))
	th.set_stylebox("hover", name, _sb(h, border, 0))
	th.set_stylebox("pressed", name, _sb(p, border, 0))

func _lbl(th: Theme, name: String, col: Color, size: int) -> void:
	th.set_type_variation(name, "Label")
	th.set_color("font_color", name, col)
	th.set_font_size("font_size", name, size)
