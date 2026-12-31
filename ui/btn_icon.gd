extends Button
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
