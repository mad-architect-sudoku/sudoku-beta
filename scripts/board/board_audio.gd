extends RefCounted
## Звук: процедурные эффекты. Состоянием звука владеет SaveSystem
## (ключи sfx / music / master), тумблеры живут в меню и на доске.
## Здесь нет ни своего mute-файла, ни своей кнопки.

var board: Control
var _players := {}

func _init(p_board: Control) -> void:
	board = p_board

## Создать плееры.
func build() -> void:
	var streams := {
		"click": Sfx.click(), "pop": Sfx.pop(), "erase": Sfx.erase(),
		"error": Sfx.error(), "win": Sfx.fanfare(),
	}
	for key in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[key]
		board.add_child(p)
		_players[key] = p

## Воспроизвести звук по ключу, если звуки разрешены.
func play(key: String) -> void:
	if not SaveSystem.sfx_on():
		return
	if not _players.has(key):
		return
	_players[key].play()

## Мгновенно остановить всё (мастер-тишина).
func stop_all() -> void:
	for key in _players:
		_players[key].stop()

## Совместимость с board_layout: кнопкой звука теперь владеет board.gd.
func position_button(_w: float) -> void:
	pass

## Совместимость со старыми вызовами: делегируем в мастер-ключ.
func toggle() -> void:
	SaveSystem.set_setting("master", not SaveSystem.get_setting("master", true))
