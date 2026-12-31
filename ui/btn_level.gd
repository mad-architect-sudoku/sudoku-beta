extends Button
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
