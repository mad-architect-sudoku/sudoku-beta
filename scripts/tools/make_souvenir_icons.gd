@tool
extends Node
## Конвертер сувенирных иконок по кофе-пайплайну:
## непрозрачные пиксели (a>=0.98) сохраняются как есть — чёрный контур не стирается;
## полупрозрачные распаковываются по яркости. Потом crop+pad, центр, resize 256.
const PAIRS := [
	["res://assets/generated/souvenir_globe_v4.png", "res://assets/items/souvenirs/souvenir_globe.png"],
	["res://assets/generated/souvenir_eiffel_v2.png", "res://assets/items/souvenirs/souvenir_eiffel.png"],
	["res://assets/generated/souvenir_postcard_v6.png", "res://assets/items/souvenirs/souvenir_postcard.png"],
	["res://assets/generated/souvenir_shell_v2.png", "res://assets/items/souvenirs/souvenir_shell.png"],
	["res://assets/generated/souvenir_bear_v2.png", "res://assets/items/souvenirs/souvenir_bear.png"],
	["res://assets/generated/souvenir_mug_v2.png", "res://assets/items/souvenirs/souvenir_mug.png"],
	["res://assets/generated/souvenir_nutcracker_v5.png", "res://assets/items/souvenirs/souvenir_nutcracker.png"],
	["res://assets/generated/souvenir_keychain_v3.png", "res://assets/items/souvenirs/souvenir_keychain.png"],
	["res://assets/generated/souvenir_matryoshka_v2.png", "res://assets/items/souvenirs/souvenir_matryoshka.png"],
]

func _ready() -> void:
	for pair in PAIRS:
		_convert(pair[0], pair[1])
	print("SOUVENIR_ICONS_DONE")

func _convert(src_path: String, dst_path: String) -> void:
	var img := Image.load_from_file(src_path)
	if img == null or img.is_empty():
		push_error("no image: " + src_path)
		return
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var px := img.get_data()
	for i in w * h:
		var o: int = i * 4
		var a: float = float(px[o + 3]) / 255.0
		if a >= 0.98:
			continue
		var lum: float = (0.299 * float(px[o]) + 0.587 * float(px[o + 1]) + 0.114 * float(px[o + 2])) / 255.0
		var na: float = clampf(lum * 6.0, 0.0, 1.0)
		var div: float = maxf(na, 0.08)
		px[o] = int(clampf(float(px[o]) / 255.0 / div, 0.0, 1.0) * 255.0)
		px[o + 1] = int(clampf(float(px[o + 1]) / 255.0 / div, 0.0, 1.0) * 255.0)
		px[o + 2] = int(clampf(float(px[o + 2]) / 255.0 / div, 0.0, 1.0) * 255.0)
		px[o + 3] = int(na * 255.0)
	var out := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px)
	out = _crop_pad(out, 14)
	out = _fit_bbox(out, 256, 200)
	out.save_png(dst_path)
	var ch: int = out.get_pixel(2, 2).a
	print("converted ", dst_path.get_file(), " corner_alpha=", ch)

func _crop_pad(img: Image, pad: int) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.04:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	if max_x < 0:
		return img
	min_x = maxi(0, min_x - pad)
	min_y = maxi(0, min_y - pad)
	max_x = mini(w - 1, max_x + pad)
	max_y = mini(h - 1, max_y + pad)
	return img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))

## Единый визуальный масштаб: bbox объекта вписывается в квадрат fit×fit
## по центру кадра size×size. Так кружка и тонкая башня занимают одинаковую
## площадь, а не «кто как сгенерился».
func _fit_bbox(img: Image, size: int, fit: int) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.04:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	var canvas := Image.create(size, size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	if max_x < 0:
		return canvas
	var bw: int = max_x - min_x + 1
	var bh: int = max_y - min_y + 1
	var obj: Image = img.get_region(Rect2i(min_x, min_y, bw, bh))
	var scale: float = minf(float(fit) / float(bw), float(fit) / float(bh))
	var nw: int = maxi(1, int(round(float(bw) * scale)))
	var nh: int = maxi(1, int(round(float(bh) * scale)))
	obj.resize(nw, nh, Image.INTERPOLATE_CUBIC)
	canvas.blit_rect(obj, Rect2i(0, 0, nw, nh), Vector2i((size - nw) / 2, (size - nh) / 2))
	return canvas

func _center_to_square(img: Image, size: int) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var side: int = mini(w, h)
	var x0: int = (w - side) / 2
	var y0: int = (h - side) / 2
	var sq: Image = img.get_region(Rect2i(x0, y0, side, side))
	sq.resize(size, size, Image.INTERPOLATE_CUBIC)
	return sq
