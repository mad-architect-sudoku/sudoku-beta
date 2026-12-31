extends CanvasLayer
## Rewarded-реклама. Сейчас тестовый провайдер (оверлей с таймером),
## позже заменяется на SDK сети: эмитим rewarded_finished по callback'у.

signal rewarded_finished

const AD_SECONDS := 5
const BTN_SCENE := preload("res://ui/btn_primary.tscn")

var _root: Control = null
var _label: Label
var _bar: ColorRect
var _claim: BtnPrimary
var _left: float = 0.0
var _running: bool = false

func _ready() -> void:
	layer = 90
	set_process(false)
	SaveSystem.setting_changed.connect(_on_setting_changed)

func _on_setting_changed(key: String, _value: Variant) -> void:
	if key != "lang" or _root == null or not _root.visible:
		return
	_refresh_labels()

func _refresh_labels() -> void:
	if _running:
		_label.text = Loc.t("ad.test")
		_claim.set_label(Loc.tf("ad.watching", [int(ceil(_left))]))
	else:
		_label.text = Loc.t("ad.viewed")
		_claim.set_label(Loc.t("ad.claim"))

func show_rewarded() -> void:
	if _running:
		return
	# Премиум: награда сразу, без просмотра и без ожидания.
	if SaveSystem.is_premium():
		rewarded_finished.emit()
		return
	if _root == null:
		_build()
	_root.visible = true
	_left = AD_SECONDS
	_running = true
	_claim.set_enabled(false)
	_label.text = Loc.t("ad.test")
	set_process(true)

func _process(delta: float) -> void:
	if not _running:
		return
	_left -= delta
	_bar.anchor_right = clampf(1.0 - _left / AD_SECONDS, 0.0, 1.0)
	if _left <= 0.0:
		_running = false
		set_process(false)
		_claim.set_enabled(true)
		_claim.set_label(Loc.t("ad.claim"))
		_label.text = Loc.t("ad.viewed")
	else:
		_claim.set_label(Loc.tf("ad.watching", [int(ceil(_left))]))

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.05, 0.08, 0.15, 0.75)
	_root.add_child(scrim)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var card := Panel.new()
	card.custom_minimum_size = Vector2(820, 560)
	card.position = Vector2((vs.x - 820) / 2.0, (vs.y - 560) / 2.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#FFF9EC")
	bg.border_color = Color("#8B5A2B")
	bg.set_border_width_all(6)
	bg.set_corner_radius_all(28)
	card.add_theme_stylebox_override("panel", bg)
	_root.add_child(card)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 40
	box.offset_bottom = -40
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	card.add_child(box)
	_label = Label.new()
	_label.text = Loc.t("ad.test")
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 44)
	_label.add_theme_color_override("font_color", Color("#5B4632"))
	box.add_child(_label)
	var barbg := ColorRect.new()
	barbg.color = Color("#E8E2D4")
	barbg.custom_minimum_size = Vector2(0, 26)
	barbg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(barbg)
	_bar = ColorRect.new()
	_bar.color = Color("#F58220")
	_bar.anchor_right = 0.0
	_bar.anchor_bottom = 1.0
	barbg.add_child(_bar)
	_claim = BTN_SCENE.instantiate()
	if _claim.get_script() == null:
		_claim.set_script(preload("res://ui/btn_primary.gd"))
	_claim.set_variant("orange")
	_claim.set_label("")
	_claim.set_label_size(36)
	_claim.set_min_size(680, 96)
	_claim.set_enabled(false)
	_claim.pressed.connect(_on_claim)
	box.add_child(_claim)
	_root.visible = false

func _on_claim() -> void:
	_root.visible = false
	rewarded_finished.emit()
