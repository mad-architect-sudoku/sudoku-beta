extends RefCounted
## Номерные значки для ids > числа игрушек (тест 6×6 / 9×9).
## Цветной кружок с белой цифрой, кэшируется по id.

const BADGE_COLORS := [
	Color("#E74C3C"), Color("#F1C40F"), Color("#2ECC71"),
	Color("#3498DB"), Color("#9B59B6"), Color("#1ABC9C"),
	Color("#E67E22"), Color("#7F8C8D"), Color("#FD79A8"),
]
const DIGITS := {
	1: ["010", "110", "010", "010", "111"],
	2: ["111", "001", "111", "100", "111"],
	3: ["111", "001", "111", "001", "111"],
	4: ["101", "101", "111", "001", "001"],
	5: ["111", "100", "111", "001", "111"],
	6: ["111", "100", "111", "101", "111"],
	7: ["111", "001", "001", "001", "001"],
	8: ["111", "101", "111", "101", "111"],
	9: ["111", "101", "111", "001", "111"],
}

var _cache := {}

## Получить текстуру значка для id (1-based).
func badge(id: int) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col: Color = BADGE_COLORS[(id - 1) % BADGE_COLORS.size()]
	for y in s:
		for x in s:
			var dx := x - 64
			var dy := y - 64
			if dx * dx + dy * dy <= 56 * 56:
				img.set_pixel(x, y, col)
	var pattern: Array = DIGITS.get(id, DIGITS[1])
	var scale := 10
	var ox := 64 - 15
	var oy := 64 - 25
	for ry in 5:
		for rx in 3:
			if pattern[ry][rx] == "1":
				for py in scale:
					for px in scale:
						img.set_pixel(ox + rx * scale + px, oy + ry * scale + py, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex
