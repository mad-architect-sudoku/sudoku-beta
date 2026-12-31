class_name Sfx
extends RefCounted
## Процедурный звук: короткие WAV-сэмплы генерируются в памяти при старте,
## внешние аудиофайлы не нужны. Каждый звук привязан к видимому действию.

const RATE := 22050

## Один тон с атакой/затуханием, чтобы не щёлкало на краях.
static func tone(freq: float, dur: float, vol: float, kind: String) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var env := clampf(minf(t / 0.008, 1.0) * minf((dur - t) / 0.06, 1.0), 0.0, 1.0)
		var v := 0.0
		match kind:
			"sine": v = sin(TAU * freq * t)
			"square": v = signf(sin(TAU * freq * t)) * 0.55
			"tri": v = asin(sin(TAU * freq * t)) / (PI / 2.0)
		data.encode_s16(i * 2, int(clampf(v * env * vol, -1.0, 1.0) * 32767))
	return _wav(data)

## Арпеджио победы: C-E-G-C восходящим секвенсором в одном буфере.
static func fanfare() -> AudioStreamWAV:
	var freqs := [523.25, 659.25, 783.99, 1046.5]
	var seg := 0.13
	var n := int(RATE * seg * freqs.size())
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var idx := mini(int(t / seg), freqs.size() - 1)
		var lt := t - idx * seg
		var env := clampf(minf(lt / 0.008, 1.0) * minf((seg - lt) / 0.05, 1.0), 0.0, 1.0)
		var v := sin(TAU * freqs[idx] * t) * 0.6 + sin(TAU * freqs[idx] * 2 * t) * 0.15
		data.encode_s16(i * 2, int(clampf(v * env * 0.5, -1.0, 1.0) * 32767))
	return _wav(data)

static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

static func click() -> AudioStreamWAV: return tone(880.0, 0.045, 0.22, "square")
static func pop() -> AudioStreamWAV: return tone(660.0, 0.09, 0.4, "sine")
static func erase() -> AudioStreamWAV: return tone(330.0, 0.08, 0.3, "tri")
static func error() -> AudioStreamWAV: return tone(150.0, 0.2, 0.35, "square")
