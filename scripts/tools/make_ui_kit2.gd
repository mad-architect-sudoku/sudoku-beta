extends Node
## Пересоздаёт ui/btn_icon.* и ui/btn_level.* и дописывает вариации в тему.
## Добавлено: круглая вариация BtnIconRound и центровка звёзд в btn_level.

const ICON_GD := '''extends Button
class_name BtnIcon
const VARIANTS := {"cream": "BtnIconCream", "plain": "BtnIconPlain", "round": "BtnIconRound"}
var _pending_variant := "cream"
var _pending_icon: Texture2D = null
@onready var _icon: TextureRect = $Icon
func _ready() -> void:
	text = ""
	_apply(_pending_variant)
	if _pending_icon != null:
		_icon.texture = _pending_icon
func set_variant(v: String) -> void:
	_pending_variant = v
	if is_node_ready():
		_apply(v)
func _apply(v: String) -> void:
	theme_type_variation = VARIANTS.get(v, VARIANTS["cream"])
func set_icon(tex: Texture2D) -> void:
	_pending_icon = tex
	if is_node_ready():
		_icon.texture = tex
func set_icon_file(p: String) -> void:
	set_icon(load(p) if ResourceLoader.exists(p) else null)
func set_enabled(on: bool) -> void:
	disabled = not on
	if is_node_ready():
		_icon.modulate = Color.WHITE if on else Color(0.62, 0.60, 0.57, 1)
func set_min_size(w: float, h: float) -> void:
	custom_minimum_size = Vector2(w, h)
'''

const LEVEL_GD := '''extends Button
class_name BtnLevel
const STAR_GOLD := "res://assets/ui/star_gold.png"
const STAR_GRAY := "res://assets/ui/star_gray.png"
const LOCK := "res://assets/ui/lock.png"
var _pending_label := ""
var _pending_size := 32
var _pending_stars := -1
var _pending_locked := false
@onready var _label: Label = $Box/Label
@onready var _stars_box: HBoxContainer = $Box/Stars
@onready var _s: Array = [$Box/Stars/S1, $Box/Stars/S2, $Box/Stars/S3]
@onready var _lock: TextureRect = $Box/Lock
func _ready() -> void:
	text = ""
	theme_type_variation = "BtnLevel"
	_label.theme_type_variation = "LblNeutral"
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stars_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _pending_label != "":
		_label.text = _pending_label
	_label.add_theme_font_size_override("font_size", _pending_size)
	if _pending_locked:
		_set_locked(true)
	elif _pending_stars >= 0:
		_set_stars(_pending_stars)
func set_label(t: String) -> void:
	_pending_label = t
	if is_node_ready():
		_label.text = t
func set_label_size(px: int) -> void:
	_pending_size = px
	if is_node_ready():
		_label.add_theme_font_size_override("font_size", px)
func set_stars(n: int) -> void:
	_pending_stars = n
	if is_node_ready():
		_set_stars(n)
func _set_stars(n: int) -> void:
	_pending_locked = false
	_lock.visible = false
	_label.visible = true
	_stars_box.visible = true
	for i in 3:
		_s[i].texture = load(STAR_GOLD if i < n else STAR_GRAY)
func set_locked(on: bool) -> void:
	_pending_locked = on
	if is_node_ready():
		_set_locked(on)
func _set_locked(on: bool) -> void:
	disabled = on
	_lock.visible = on
	_label.visible = not on
	_stars_box.visible = not on
	if on:
		_lock.texture = load(LOCK)
func set_enabled(on: bool) -> void:
	disabled = not on
	if is_node_ready():
		$Box.modulate = Color.WHITE if on else Color(0.62, 0.60, 0.57, 1)
func set_min_size(w: float, h: float) -> void:
	custom_minimum_size = Vector2(w, h)
'''

func _ready() -> void:
	var th: Theme = load("res://ui/theme.tres")
	_box_var(th, "BtnIconCream", "#FFF9EC", "#FFF3D9", "#F3E2B8", "#8B5A2B", 24, 4)
	_box_var(th, "BtnIconRound", "#FFF9EC", "#FFF3D9", "#F3E2B8", "#8B5A2B", 56, 4)	
	_plain_var(th, "BtnIconPlain")
	_box_var(th, "BtnLevel", "#FFF9EC", "#FFFFFF", "#F3E9D2", "#8B5A2B", 18, 4)
	ResourceSaver.save(th, "res://ui/theme.tres")
	var f := FileAccess.open("res://ui/btn_icon.gd", FileAccess.WRITE)
	f.store_string(ICON_GD)
	f.close()
	var f2 := FileAccess.open("res://ui/btn_level.gd", FileAccess.WRITE)
	f2.store_string(LEVEL_GD)
	f2.close()
	_save_icon_scene(th)
	_save_level_scene(th)
	print("UI KIT 2 ПЕРЕСОЗДАН: round-вариант + центровка звёзд")

func _sb(bg: Color, border: Color, rad: int, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	return s

func _box_var(th: Theme, name: String, n: String, h: String, p: String, border: String, rad: int, bw: int) -> void:
	th.set_type_variation(name, "Button")
	th.set_stylebox("normal", name, _sb(Color(n), Color(border), rad, bw))
	th.set_stylebox("hover", name, _sb(Color(h), Color(border), rad, bw))
	th.set_stylebox("pressed", name, _sb(Color(p), Color(border), rad, bw))
	th.set_stylebox("disabled", name, _sb(Color("#D9D4C8"), Color("#C9C2B4"), rad, 2))

func _plain_var(th: Theme, name: String) -> void:
	th.set_type_variation(name, "Button")
	th.set_stylebox("normal", name, _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 20, 0))
	th.set_stylebox("hover", name, _sb(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 20, 0))
	th.set_stylebox("pressed", name, _sb(Color(1, 1, 1, 0.2), Color(0, 0, 0, 0), 20, 0))
	th.set_stylebox("disabled", name, _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 20, 0))

func _save_icon_scene(th: Theme) -> void:
	var root := Button.new()
	root.name = "BtnIcon"
	root.theme = th
	root.custom_minimum_size = Vector2(90, 90)
	root.set_script(ResourceLoader.load("res://ui/btn_icon.gd", "Script", ResourceLoader.CACHE_MODE_IGNORE))
	var ic := TextureRect.new()
	ic.name = "Icon"
	root.add_child(ic)
	ic.owner = root
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 18
	ic.offset_top = 18
	ic.offset_right = -18
	ic.offset_bottom = -18
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://ui/btn_icon.tscn")

func _save_level_scene(th: Theme) -> void:
	var root := Button.new()
	root.name = "BtnLevel"
	root.theme = th
	root.custom_minimum_size = Vector2(240, 96)
	root.set_script(ResourceLoader.load("res://ui/btn_level.gd", "Script", ResourceLoader.CACHE_MODE_IGNORE))
	var box := VBoxContainer.new()
	box.name = "Box"
	root.add_child(box)
	box.owner = root
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var lb := Label.new()
	lb.name = "Label"
	box.add_child(lb)
	lb.owner = root
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stars := HBoxContainer.new()
	stars.name = "Stars"
	box.add_child(stars)
	stars.owner = root
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stars.add_theme_constant_override("separation", 8)
	for i in 3:
		var s := TextureRect.new()
		s.name = "S%d" % (i + 1)
		stars.add_child(s)
		s.owner = root
		s.custom_minimum_size = Vector2(40, 40)
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lock := TextureRect.new()
	lock.name = "Lock"
	box.add_child(lock)
	lock.owner = root
	lock.visible = false
	lock.custom_minimum_size = Vector2(48, 48)
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://ui/btn_level.tscn")
