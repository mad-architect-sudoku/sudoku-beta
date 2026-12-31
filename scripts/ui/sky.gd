class_name SkyBg
extends RefCounted
## Фирменный фон: градиент небо→крем, облака и редкие пастельные конфетти-точки.
## Имя SkyBg, а не Sky: Sky — встроенный 3D-класс Godot, его нельзя перекрывать.

static func make(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var top := Color("#BEE3F8")
	var bottom := Color("#FFF6E8")
	for y in h:
		var k := float(y) / h
		var c := top.lerp(bottom, clampf((k - 0.35) / 0.5, 0.0, 1.0))
		for x in w:
			img.set_pixel(x, y, c)
	# Облака: группы белых эллипсов; Vector4 = (dx, dy, rx, ry)
	var clouds := [
		Vector2(0.18, 0.10), Vector2(0.62, 0.07), Vector2(0.38, 0.16),
		Vector2(0.80, 0.14), Vector2(0.10, 0.22),
	]
	for cp in clouds:
		var cx := int(cp.x * w)
		var cy := int(cp.y * h)
		for blob in [Vector4(0, 0, 90, 34), Vector4(-70, 10, 60, 26), Vector4(70, 12, 66, 28)]:
			var bx := cx + int(blob.x)
			var by := cy + int(blob.y)
			var rx := int(blob.z)
			var ry := int(blob.w)
			for y in range(maxi(by - ry, 0), mini(by + ry, h)):
				for x in range(maxi(bx - rx, 0), mini(bx + rx, w)):
					var dx := float(x - bx) / rx
					var dy := float(y - by) / ry
					if dx * dx + dy * dy <= 1.0:
						img.set_pixel(x, y, Color(1, 1, 1, 0.92))
	# Пастельные конфетти-точки в нижней половине
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pastel := [Color("#F8BBD0"), Color("#C8E6C9"), Color("#FFF9C4"), Color("#BBDEFB")]
	for i in 26:
		var px := rng.randi_range(0, w - 1)
		var py := rng.randi_range(int(h * 0.55), h - 1)
		var col: Color = pastel[i % pastel.size()]
		col.a = 0.5
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				if dx * dx + dy * dy <= 25:
					var x := px + dx
					var y := py + dy
					if x >= 0 and x < w and y >= 0 and y < h:
						img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
