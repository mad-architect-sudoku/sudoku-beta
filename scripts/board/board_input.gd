extends RefCounted
## Ввод: клики по клеткам и слотам. Читает состояние напрямую из board.
## После каждого действия сообщает board, что произошло, чтобы тот
## дал звук и анимацию (постановка / ошибка / стирание / заметка).

var board: Control

func _init(p_board: Control) -> void:
	board = p_board

## Клик по клетке i.
func on_cell(i: int) -> void:
	if board.is_won:
		return
	var n: int = int(board.level["size"])
	var r: int = floori(float(i) / n)
	var c: int = i % n
	# Режим выбора клетки для подсказки перехватывает клик до обычной игры.
	if board.call("_try_hint_pick", r, c):
		return
	if board.given[r][c]:
		return
	if board.notes_mode:
		_toggle_note(r, c)
	else:
		_place_item(r, c)
	board._refresh_cell(r, c)

## Клик по слоту i: выбрать / снять выбор.
func on_slot(i: int) -> void:
	# Пока ждём клетку для подсказки, выбор предмета не нужен и не работает.
	if board.get("_hint_pending") != "":
		return
	board.selected = 0 if board.selected == i else i
	board.play_sfx("click")
	board._refresh_slots()

## Поставить выбранный предмет или убрать уже стоящий.
func _place_item(r: int, c: int) -> void:
	if board.values[r][c] != 0:
		board.values[r][c] = 0
		board.notes[r][c].clear()
		board.play_sfx("erase")
	elif board.selected > 0:
		board.values[r][c] = board.selected
		board.notes[r][c].clear()
		board._clear_conflicting_notes(r, c, board.selected)
		if Rules.conflicts(board.values, board.regions, r, c).size() > 0:
			board.register_mistake(r, c)
		else:
			board.register_place(r, c)

## Добавить / убрать кандидата в заметках.
func _toggle_note(r: int, c: int) -> void:
	if board.values[r][c] != 0:
		return
	if board.selected == 0:
		return
	var id: int = board.selected
	if board.notes[r][c].has(id):
		board.notes[r][c].erase(id)
	else:
		board.notes[r][c][id] = true
	board.play_sfx("click")

## Убрать кандидата id из клетки, её строки, столбца и региона.
func _clear_conflicting_notes(r: int, c: int, id: int) -> void:
	var n: int = board.values.size()
	board.notes[r][c].clear()
	for i in n:
		board.notes[r][i].erase(id)
		board.notes[i][c].erase(id)
	var rid: int = board.regions[r][c]
	for rr in n:
		for cc in n:
			if board.regions[rr][cc] == rid:
				board.notes[rr][cc].erase(id)
