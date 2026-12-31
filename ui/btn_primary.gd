extends Button
class_name BtnPrimary
## Пилюля из кита. Стиль в ui/theme.tres; код задаёт текст/иконки/вариант/размер.
## Настраивать можно ДО add_child: значения запоминаются и применяются в _ready.

const VAR := {
	"orange": ["", "LblWhite"],
	"green": ["BtnGreen", "LblWhite"],
	"yellow": ["BtnYellow", "LblDark"],
	"neutral": ["BtnNeutral", "LblNeutral"],
	"neutral_on": ["BtnNeutralOn", "LblNeutral"],
	"red": ["BtnRed", "LblWhite"],
}

var _pending_variant := "orange"
var _pending_label := ""
var _pending_label_size := 0
var _pending_icon: Texture2D = null
var _pending_icon_right: Texture2D = null
var _pending_icon_size := 0
var _pending_icon_right_size := 0

@onready var _icon: TextureRect = $Box/Icon
@onready var _label: Label = $Box/Label
var _icon_right: TextureRect = null

func _ready() -> void:
	text = ""
	_icon_right = TextureRect.new()
	_icon_right.name = "IconRight"
	_icon_right.visible = false
	_icon_right.custom_minimum_size = Vector2(40, 40)
	_icon_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Box.add_child(_icon_right)
	_apply_variant(_pending_variant)
	if _pending_label != "":
		_label.text = _pending_label
	if _pending_label_size > 0:
		_label.add_theme_font_size_override("font_size", _pending_label_size)
	if _pending_icon != null:
		_icon.texture = _pending_icon
		_icon.visible = true
	if _pending_icon_right != null:
		_icon_right.texture = _pending_icon_right
		_icon_right.visible = true
	if _pending_icon_size > 0:
		_icon.custom_minimum_size = Vector2(_pending_icon_size, _pending_icon_size)
	if _pending_icon_right_size > 0:
		_icon_right.custom_minimum_size = Vector2(_pending_icon_right_size, _pending_icon_right_size)
	elif _pending_icon_size > 0:
		_icon_right.custom_minimum_size = Vector2(_pending_icon_size, _pending_icon_size)

func set_variant(v: String) -> void:
	_pending_variant = v
	if is_node_ready():
		_apply_variant(v)

func _apply_variant(v: String) -> void:
	var p: Array = VAR.get(v, VAR["orange"])
	theme_type_variation = p[0]
	_label.theme_type_variation = p[1]

func set_label(t: String) -> void:
	_pending_label = t
	if is_node_ready():
		_label.text = t

func set_label_size(px: int) -> void:
	_pending_label_size = px
	if is_node_ready():
		_label.add_theme_font_size_override("font_size", px)

func set_icon(tex: Texture2D) -> void:
	_pending_icon = tex
	if is_node_ready():
		_icon.texture = tex
		_icon.visible = tex != null

func set_icon_file(path: String) -> void:
	set_icon(load(path) if ResourceLoader.exists(path) else null)

func set_icon_right(tex: Texture2D) -> void:
	_pending_icon_right = tex
	if is_node_ready():
		_icon_right.texture = tex
		_icon_right.visible = tex != null

func set_icon_right_file(path: String) -> void:
	set_icon_right(load(path) if ResourceLoader.exists(path) else null)

func set_icon_size(px: int) -> void:
	_pending_icon_size = px
	if is_node_ready():
		_icon.custom_minimum_size = Vector2(px, px)
		if _pending_icon_right_size <= 0:
			_icon_right.custom_minimum_size = Vector2(px, px)

func set_icon_right_size(px: int) -> void:
	_pending_icon_right_size = px
	if is_node_ready():
		_icon_right.custom_minimum_size = Vector2(px, px)

func set_enabled(on: bool) -> void:
	disabled = not on
	var m := Color.WHITE if on else Color(0.62, 0.60, 0.57, 1)
	if is_node_ready():
		_label.modulate = m
		_icon.modulate = m
		_icon_right.modulate = m

func set_min_size(w: float, h: float) -> void:
	custom_minimum_size = Vector2(w, h)
	
func set_fixed_size(w: float, h: float) -> void:
	custom_minimum_size = Vector2(0, 0)
	size = Vector2(w, h)
	custom_minimum_size = Vector2(w, h)
