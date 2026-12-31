extends RefCounted
## Кнопки HUD и монеты: состояние ведёт board._sync_hint_buttons(),
## здесь только переходы (назад / подсказки / заметки) и обновление монет.

var board: Control

func _init(p_board: Control) -> void:
	board = p_board

func on_back() -> void:
	board.play_sfx("click")
	if GameState.mode == GameState.Mode.TEST:
		board.get_tree().change_scene_to_file("res://scenes/test/test_levels.tscn")
	elif GameState.came_from_map:
		board.get_tree().change_scene_to_file("res://scenes/map.tscn")
	else:
		board.get_tree().change_scene_to_file("res://scenes/menu.tscn")

func on_hint_free() -> void:
	_begin_pick("free")

func on_hint_paid() -> void:
	_begin_pick("paid")

## Двухшаговая подсказка: сначала проверяем ресурс, потом ждём клетку.
## Списание — только после выбора пустой клетки (см. board._place_hint_at).
func _begin_pick(kind: String) -> void:
	if board.is_won:
		return
	# Повторное нажатие активной кнопки подсказки отменяет выбор без списания.
	if board.get("_hint_pending") == kind:
		board.call("_cancel_hint_pick")
		return
	if kind == "free" and board.free_hints <= 0:
		board.play_sfx("error")
		return
	if kind == "paid" and SaveSystem.get_coins() < Cfg.hint_cost():
		ShopUi.open()
		return
	board.call("_begin_hint_pick", kind)

func on_notes() -> void:
	board.notes_mode = not board.notes_mode
	board.play_sfx("click")
	board._sync_hint_buttons()

func refresh_buttons() -> void:
	for nm in ["BtnHint", "BtnHintBuy", "BtnNotes"]:
		var b := board.get_node_or_null("Hud/" + nm) as Control
		if b != null:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func refresh_coins() -> void:
	# Пилюля монет живёт внутри _top_bar, поэтому поиск по старому пути
	# board.get_node_or_null("BtnCoins") больше не находит узел — берём ссылку напрямую.
	if board._coins_btn != null:
		board._coins_btn.set_label(str(SaveSystem.get_coins()))
