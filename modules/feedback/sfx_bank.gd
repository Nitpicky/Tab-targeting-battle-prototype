class_name SfxBank
extends RefCounted
# PROTOTYPE: placeholder sounds synthesized in code (no asset licensing).
# Replace with real audio files later; SfxPlayer only needs AudioStreams.

const RATE := 22050


static func build_all() -> Dictionary:
	return {
		&"swing": _make(0.13, func(t: float, d: float) -> float: return _noise() * _env(t, d, 0.01) * 0.35 * (1.0 - t / d)),
		&"hit": _make(0.12, func(t: float, d: float) -> float: return (sin(TAU * lerpf(160.0, 55.0, t / d) * t) * 0.8 + _noise() * 0.35 * maxf(0.0, 1.0 - t * 40.0)) * _env(t, d, 0.002)),
		&"crit": _make(0.22, func(t: float, d: float) -> float: return (sin(TAU * lerpf(300.0, 90.0, t / d) * t) * 0.7 + sin(TAU * 1400.0 * t) * 0.25 * maxf(0.0, 1.0 - t * 8.0) + _noise() * 0.3 * maxf(0.0, 1.0 - t * 30.0)) * _env(t, d, 0.002)),
		&"cancel": _make(0.22, func(t: float, d: float) -> float: return sin(TAU * (880.0 if t < 0.08 else 1320.0) * t) * 0.45 * _env(t, d, 0.005)),
		&"bonus": _make(0.28, func(t: float, d: float) -> float: return sin(TAU * [660.0, 880.0, 1100.0][mini(2, int(t / 0.08))] * t) * 0.4 * _env(t, d, 0.005)),
		&"telegraph": _make(0.4, func(t: float, d: float) -> float: return signf(sin(TAU * 220.0 * t)) * 0.18 * (0.5 + 0.5 * signf(sin(TAU * 10.0 * t))) * _env(t, d, 0.01)),
		&"boom": _make(0.45, func(t: float, d: float) -> float: return (sin(TAU * lerpf(70.0, 35.0, t / d) * t) * 0.9 + _noise() * 0.4 * maxf(0.0, 1.0 - t * 6.0)) * _env(t, d, 0.003)),
		&"special": _make(0.6, func(t: float, d: float) -> float: return (sin(TAU * 523.0 * t) + sin(TAU * 659.0 * t) + sin(TAU * 784.0 * t)) * 0.18 * _env(t, d, 0.02)),
		&"swap": _make(0.1, func(t: float, d: float) -> float: return (_noise() * 0.3 + sin(TAU * 1800.0 * t) * 0.3) * _env(t, d, 0.001)),
		&"death": _make(0.6, func(t: float, d: float) -> float: return sin(TAU * lerpf(400.0, 90.0, t / d) * t) * 0.35 * _env(t, d, 0.01)),
		&"heal": _make(0.3, func(t: float, d: float) -> float: return sin(TAU * lerpf(500.0, 900.0, t / d) * t) * 0.25 * _env(t, d, 0.03)),
	}


static func _make(duration: float, gen: Callable) -> AudioStreamWAV:
	var n := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := clampf(gen.call(t, duration), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


static func _env(t: float, d: float, attack: float) -> float:
	return minf(1.0, t / maxf(attack, 0.0001)) * pow(maxf(0.0, 1.0 - t / d), 2.0)


static func _noise() -> float:
	return randf() * 2.0 - 1.0
