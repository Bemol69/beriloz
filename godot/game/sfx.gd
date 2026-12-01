extends RefCounted
## Sonidos sintetizados por codigo (sin archivos de audio).

const RATE := 22050


static func wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(s.size() * 2)
	for i in s.size():
		b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = s.size()
	return w


static func _buf(sec: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(sec * RATE))
	return a


## Pisada sobre grava. heavy = pisada osea del monstruo.
static func step(rng: RandomNumberGenerator, heavy := false) -> AudioStreamWAV:
	var a := _buf(0.26 if heavy else 0.17)
	var lp := 0.0
	var k := 0.22 if heavy else 0.5
	var f := 52.0 if heavy else rng.randf_range(75.0, 95.0)
	for i in a.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		var v := lp * exp(-t * (16.0 if heavy else 30.0)) * 0.9 + sin(TAU * f * t) * exp(-t * 38.0) * 0.6
		if heavy:
			v += sin(TAU * 1900.0 * t) * exp(-t * 220.0) * 0.25
		a[i] = v
	return wav(a)


static func drone() -> AudioStreamWAV:
	var a := _buf(8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		var wind := lp * (0.6 + 0.4 * sin(TAU * t / 8.0)) * 1.6
		a[i] = (sin(TAU * 41.0 * t) * 0.30 + sin(TAU * 55.25 * t) * 0.22 + sin(TAU * 82.5 * t) * 0.10 * (0.5 + 0.5 * sin(TAU * t / 4.0)) + wind) * 0.55
	return wav(a, true)


static func growl() -> AudioStreamWAV:
	var a := _buf(4.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
		var breath := lp * pow(0.5 + 0.5 * sin(TAU * 0.5 * t), 2.0) * 1.3
		var saw := fmod(t * 47.0, 1.0) * 2.0 - 1.0
		a[i] = (breath + saw * 0.22 * (0.6 + 0.4 * sin(TAU * 0.25 * t)) + sin(TAU * 31.0 * t) * 0.3) * 0.7
	return wav(a, true)


static func screech() -> AudioStreamWAV:
	var a := _buf(1.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := lerpf(330.0, 1150.0, t / 1.4) + 70.0 * sin(TAU * 11.0 * t)
		ph += f / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var saw2 := fmod(ph * 1.51, 1.0) * 2.0 - 1.0
		var env := minf(1.0, t / 0.05) * exp(-maxf(0.0, t - 0.9) * 6.0)
		a[i] = (saw * 0.5 + saw2 * 0.3 + rng.randf_range(-1.0, 1.0) * 0.3) * env * 0.8
	return wav(a)


static func drip() -> AudioStreamWAV:
	var a := _buf(0.12)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		ph += lerpf(1400.0, 620.0, t / 0.12) / RATE
		a[i] = sin(TAU * ph) * exp(-t * 34.0) * 0.6
	return wav(a)


static func hit() -> AudioStreamWAV:
	var a := _buf(0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		a[i] = lp * exp(-t * 12.0) + sin(TAU * 60.0 * t) * exp(-t * 9.0) * 0.9
	return wav(a)


static func heart() -> AudioStreamWAV:
	var a := _buf(0.5)
	for i in a.size():
		var t := float(i) / RATE
		var t2 := t - 0.2
		var v := sin(TAU * 48.0 * t) * exp(-t * 26.0)
		if t2 > 0.0:
			v += sin(TAU * 42.0 * t2) * exp(-t2 * 24.0) * 0.8
		a[i] = v * 0.9
	return wav(a)


static func sniff() -> AudioStreamWAV:
	var a := _buf(0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var prev := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - prev
		prev = n
		var env := exp(-pow((t - 0.15) / 0.07, 2.0)) + exp(-pow((t - 0.42) / 0.07, 2.0)) + 0.7 * exp(-pow((t - 0.68) / 0.09, 2.0))
		a[i] = hp * env * 0.35
	return wav(a)


## Crujido de cuello al girar la cabeza.
static func crack() -> AudioStreamWAV:
	var a := _buf(1.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var times := []
	for i in 9:
		times.append(rng.randf_range(0.0, 1.4))
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for tc in times:
			var dt: float = t - tc
			if dt > 0.0 and dt < 0.05:
				v += rng.randf_range(-1.0, 1.0) * exp(-dt * 160.0) * 0.8 + sin(TAU * 900.0 * dt) * exp(-dt * 120.0) * 0.4
		a[i] = v
	return wav(a)


static func click() -> AudioStreamWAV:
	var a := _buf(0.05)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = sin(TAU * 2400.0 * t) * exp(-t * 180.0) * 0.5
	return wav(a)


## Voz de los robots: un "blip" corto por letra (version propia del habla por pitidos).
static func blip() -> AudioStreamWAV:
	var a := _buf(0.07)
	for i in a.size():
		var t := float(i) / RATE
		var sq := 1.0 if fmod(t * 210.0, 1.0) < 0.5 else -1.0
		var sq2 := 1.0 if fmod(t * 420.0, 1.0) < 0.3 else -1.0
		a[i] = (sq * 0.5 + sq2 * 0.25 + sin(TAU * 105.0 * t) * 0.3) * minf(1.0, t / 0.004) * exp(-t * 38.0) * 0.6
	return wav(a)


## Compuerta de acero abriendose.
static func rumble() -> AudioStreamWAV:
	var a := _buf(2.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		var env := minf(1.0, t / 0.2) * minf(1.0, (2.8 - t) / 0.3)
		var clank := exp(-fmod(t, 0.45) * 25.0) * sin(TAU * 320.0 * t) * 0.25
		a[i] = (lp * 3.0 + sin(TAU * 38.0 * t) * 0.4 + clank) * env * 0.6
	return wav(a)


## Alarma de emergencia de dos tonos (respaldo si no esta el archivo de Pixabay).
static func alarm() -> AudioStreamWAV:
	var a := _buf(1.6)
	for i in a.size():
		var t := float(i) / RATE
		var f := 880.0 if fmod(t, 0.4) < 0.2 else 660.0
		var sq := 1.0 if fmod(t * f, 1.0) < 0.5 else -1.0
		a[i] = (sq * 0.3 + sin(TAU * f * t) * 0.4) * minf(1.0, t / 0.01) * minf(1.0, (1.6 - t) / 0.1) * 0.5
	return wav(a)


## Soplido continuo de una fuga de aire comprimido (ruido filtrado, en bucle).
static func hiss() -> AudioStreamWAV:
	var a := _buf(2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var hp := 0.0
	var prev := 0.0
	for i in a.size():
		var n := rng.randf_range(-1.0, 1.0)
		hp = 0.92 * (hp + n - prev)
		prev = n
		var t := float(i) / RATE
		a[i] = hp * 0.35 * (0.85 + 0.15 * sin(TAU * 3.1 * t))
	# fundido entre extremos para que el bucle no haga clic
	var fade := int(0.05 * RATE)
	for i in fade:
		var k := float(i) / fade
		a[i] = a[i] * k + a[a.size() - fade + i] * (1.0 - k)
	a.resize(a.size() - fade)
	return wav(a, true)


## (01-12) Tutorial VR: aparece la tarjeta. Sonido ASMR: un soplo de aire que crece y se va (ruido filtrado
## muy suave) y una campanita de cristal con armonicos que se apaga lento, con un eco corto de sala.
static func tut_in() -> AudioStreamWAV:
	var a := _buf(1.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		# soplo: ruido rosado pasado por dos filtros, envolvente que sube 0,35 s y cae
		var nz := rng.randf_range(-1.0, 1.0)
		lp += (nz - lp) * 0.08
		lp2 += (lp - lp2) * 0.12
		var air := lp2 * 2.2 * smoothstep(0.0, 0.35, t) * exp(-maxf(0.0, t - 0.35) * 5.0)
		# campanita: fundamental + parciales inarmonicos de vidrio, ataque suave de 6 ms
		var bt := t - 0.18
		var bell := 0.0
		if bt > 0.0:
			var at := minf(1.0, bt / 0.006)
			bell = (sin(TAU * 1318.5 * bt) * 0.5 + sin(TAU * 1976.0 * bt * 1.002) * 0.22
					+ sin(TAU * 3520.0 * bt) * 0.07 * exp(-bt * 9.0)) * at * exp(-bt * 3.2)
		a[i] = air * 0.32 + bell * 0.3
	# eco corto (dos reflexiones) para que suene en un espacio
	for d in [[int(0.11 * RATE), 0.22], [int(0.23 * RATE), 0.1]]:
		for i in range(a.size() - 1, d[0], -1):
			a[i] += a[i - d[0]] * d[1]
	return wav(a)


## (01-12) Tutorial VR: paso cumplido. Dos notas de cristal ascendentes (quinta), muy suaves, con un "tic" tactil.
static func tut_ok() -> AudioStreamWAV:
	var a := _buf(1.4)
	for i in a.size():
		var t := float(i) / RATE
		var s := 0.0
		for nt in [[0.0, 987.8], [0.12, 1480.0]]:
			var bt: float = t - nt[0]
			if bt > 0.0:
				s += (sin(TAU * nt[1] * bt) + sin(TAU * nt[1] * 2.0 * bt) * 0.15) * minf(1.0, bt / 0.005) * exp(-bt * 3.6) * 0.42
		var tick := sin(TAU * 3200.0 * t) * exp(-t * 400.0) * 0.18
		a[i] = s * 0.6 + tick
	for d in [[int(0.13 * RATE), 0.2], [int(0.27 * RATE), 0.08]]:
		for i in range(a.size() - 1, d[0], -1):
			a[i] += a[i - d[0]] * d[1]
	return wav(a)


## (01-12) Tutorial VR: la barra de avance sube (un susurro muy corto y agudo, casi un roce de papel).
static func tut_tick() -> AudioStreamWAV:
	var a := _buf(0.09)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var hp := 0.0
	var prev := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var nz := rng.randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + nz - prev)
		prev = nz
		a[i] = hp * 0.25 * minf(1.0, t / 0.004) * exp(-t * 60.0)
	return wav(a)
