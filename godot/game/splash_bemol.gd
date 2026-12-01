## (copiada de REVERSO: presentacion del estudio BEMOL)
extends Control
## Presentación de BEMOL al abrir el juego, antes del título, calzada con su tema (u_logo_bemol, 8,6 s):
## el cerebro se arma de a pixeles mientras suenan los brillos del comienzo, a los 1,81 s entra el golpe grave y cae
## la antena, en cada golpe siguiente la antena manda una señal y en el más fuerte (3,04 s) aparece BEMOL. Después
## se sostiene mientras el tema se apaga. Todo se mueve de a pixel entero. Cualquier tecla o clic lo salta.
## Arte: assets/ui2/logo_bemol/ (arte_ia/logo_bemol.py).

signal finished

const REVEAL_SHADER := """
shader_type canvas_item;
uniform float reveal = 0.0;   // 0..1: cuántos pixeles del dibujo ya están
uniform float flash = 0.0;    // 0..1: hacia blanco
uniform float alpha = 1.0;
uniform vec2 px = vec2(84.0, 86.0);
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 cell = floor(UV * px);
	// de a pixeles, partiendo del medio
	float d = distance((cell + 0.5) / px, vec2(0.5)) * 1.2;
	float t = d * 0.6 + rnd(cell) * 0.4;
	if (t > reveal) { c.a = 0.0; }
	COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a * alpha);
}
"""
const BG := Color("07090e")
const GAIN_DB := 6.0     # el tema viene a -24 LUFS y la música del juego a -17
const LOGO_W := 84
const LOGO_H := 86
const WORD_W := 75
const WORD_H := 27
const GAP := 7
# los golpes del tema (segundos)
const T_SOFT := [0.23, 0.65, 0.88, 1.30, 1.51]    # brillos: chispas en el cerebro
const T_ANT := 1.81                                 # entra el grave: cae la antena
const T_SIGNAL := [2.18, 2.39, 2.60, 2.83, 3.34]    # la antena manda señal
const T_WORD := 3.04                                # el golpe más fuerte: BEMOL
const T_FADE := 6.9
const T_END := 7.9
const TIP := Vector2(80, 8)                         # la punta de la antena, en pixeles del logo
const RING_COLS := [Color("f6d828"), Color("fb9e9a"), Color("fa6c81")]

var _brain: TextureRect
var _ant: TextureRect
var _word: TextureRect
var _fx: Control
var _bm: ShaderMaterial
var _wm: ShaderMaterial
var _audio: AudioStreamPlayer
var _k := 4.0
var _origin := Vector2.ZERO
var _word_at := Vector2.ZERO
var _t := 0.0
var _done := false
var _started := false
var _next_soft := 0
var _next_sig := 0
var _ant_hit := false
var _word_hit := false
var _shake := 0.0
var _sparks: Array = []
var _rings: Array = []
var _dust: Array = []
var _cells: Array = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 333


func _mk(path: String, mat: Material) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = mat
	add_child(r)
	return r


func _ready() -> void:
	var sh := Shader.new()
	sh.code = REVEAL_SHADER
	_bm = ShaderMaterial.new()
	_bm.shader = sh
	_bm.set_shader_parameter("px", Vector2(LOGO_W, LOGO_H))
	_wm = ShaderMaterial.new()
	_wm.shader = sh
	_wm.set_shader_parameter("px", Vector2(WORD_W, WORD_H))
	_brain = _mk("res://bemol/cerebro.png", _bm)
	_ant = _mk("res://bemol/antena.png", null)
	_ant.visible = false
	_word = _mk("res://bemol/bemol.png", _wm)
	_word.visible = false
	_fx = Control.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	_collect_cells()
	_place()
	resized.connect(_place)


# dónde hay cerebro, para que las chispas caigan sobre él
func _collect_cells() -> void:
	var img: Image = _brain.texture.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				_cells.append(Vector2(x, y))


func _place() -> void:
	# escala entera: el pixel art se ve nítido
	_k = maxf(1.0, floor(minf(size.y * 0.8 / float(LOGO_H + GAP + WORD_H), size.x * 0.7 / float(LOGO_W))))
	var total := Vector2(LOGO_W, LOGO_H + GAP + WORD_H) * _k
	_origin = ((size - total) * 0.5).floor()
	_word_at = _origin + Vector2(floor((LOGO_W - WORD_W) * 0.5), LOGO_H + GAP) * _k
	_brain.size = Vector2(LOGO_W, LOGO_H) * _k
	_ant.size = _brain.size
	_word.size = Vector2(WORD_W, WORD_H) * _k


func run() -> void:
	# si se salta, este nodo se borra: quien espera aquí sigue con la señal
	if not _done:
		_start()
	if not _done:
		await finished


func _start() -> void:
	_started = true
	var st: AudioStream = load("res://bemol/u_logo_bemol.ogg")
	if st:
		_audio = AudioStreamPlayer.new()
		_audio.stream = st
		_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		_audio.volume_db = GAIN_DB
		add_child(_audio)
		_audio.play()


# el reloj corre solo y se corrige con la posición del audio si se separan (por ejemplo, una traba al abrir).
# No se usa el tiempo desde la última mezcla: puede dar un salto grande y la presentación se terminaba sola
func _clock(delta: float) -> float:
	var t := _t + delta
	if _audio and _audio.playing:
		var pos := _audio.get_playback_position()
		if absf(pos - t) > 0.08:
			t = pos
	return t


func _spark(n: int) -> void:
	if _cells.is_empty():
		return
	for i in n:
		_sparks.append({"c": _cells[_rng.randi() % _cells.size()], "t": 0.0, "life": _rng.randf_range(0.2, 0.42)})


func _ring(strong := false) -> void:
	_rings.append({"t": 0.0, "strong": strong})


func _process(delta: float) -> void:
	if not _started:
		return
	_t = _clock(delta)
	# el cerebro: se arma con los brillos del comienzo
	_bm.set_shader_parameter("reveal", clampf(_t / (T_ANT - 0.15), 0.0, 1.0) * 1.05)
	while _next_soft < T_SOFT.size() and _t >= float(T_SOFT[_next_soft]):
		_next_soft += 1
		_spark(7)
	# la antena cae con el grave
	if not _ant_hit and _t >= T_ANT - 0.12:
		_ant.visible = true
	if _ant_hit == false and _t >= T_ANT:
		_ant_hit = true
		_shake = 1.0
		_spark(16)
		for i in 10:
			_dust.append({"p": Vector2(52 + _rng.randf_range(-7, 7), 36), "v": Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-22, -6)), "t": 0.0})
	while _next_sig < T_SIGNAL.size() and _t >= float(T_SIGNAL[_next_sig]):
		_next_sig += 1
		_ring()
		_spark(4)
	# BEMOL con el golpe más fuerte
	if not _word_hit and _t >= T_WORD:
		_word_hit = true
		_word.visible = true
		_shake = 1.4
		_ring(true)
		_spark(14)
	if _word_hit:
		var dt := _t - T_WORD
		_wm.set_shader_parameter("reveal", clampf(dt / 0.09, 0.0, 1.0) * 1.05)
		_wm.set_shader_parameter("flash", clampf(1.0 - dt / 0.28, 0.0, 1.0))
		_bm.set_shader_parameter("flash", clampf(0.45 - dt / 0.3, 0.0, 0.45))
		# el tema queda sonando: la señal sigue, cada vez más tranquila
		if _t < T_FADE and fmod(dt, 1.15) < delta and dt > 0.6:
			_ring()
	elif _ant_hit:
		_bm.set_shader_parameter("flash", clampf(0.35 - (_t - T_ANT) / 0.25, 0.0, 0.35))
	# temblor a saltos de pixel
	_shake = maxf(0.0, _shake - delta * 4.0)
	var sh := Vector2.ZERO
	if _shake > 0.05:
		sh = Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1)) * round(_shake * 2.0) * _k
	_brain.position = _origin + sh
	_word.position = _word_at + sh
	# la antena baja desde arriba y se clava
	var drop := 0.0
	if _t < T_ANT:
		drop = pow(clampf((T_ANT - _t) / 0.12, 0.0, 1.0), 2.0) * 40.0
	_ant.position = _origin + sh + Vector2(drop * 0.55, -drop).round() * _k
	# chispas, señal y polvo
	for s in _sparks:
		s.t += delta
	_sparks = _sparks.filter(func(s): return s.t < s.life)
	for r in _rings:
		r.t += delta
	_rings = _rings.filter(func(r): return r.t < (0.9 if r.strong else 0.7))
	for d in _dust:
		d.t += delta
		d.v.y += 60.0 * delta
		d.p += d.v * delta
	_dust = _dust.filter(func(d): return d.t < 0.5)
	# se apaga con el tema
	if _t >= T_FADE:
		var a := clampf(1.0 - (_t - T_FADE) / (T_END - T_FADE - 0.2), 0.0, 1.0)
		_bm.set_shader_parameter("alpha", a)
		_wm.set_shader_parameter("alpha", a)
		_ant.modulate.a = a
	if _t >= T_END:
		_finish()
		return
	queue_redraw()
	_fx.queue_redraw()


func _draw() -> void:
	# en el casco el logo flota en la oscuridad (el fondo ya es negro): sin el rectangulo detras
	var p := get_parent()
	if p != null and p.get("vr") == true:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BG)


func _draw_fx() -> void:
	var fade := 1.0
	if _t >= T_FADE:
		fade = clampf(1.0 - (_t - T_FADE) / (T_END - T_FADE - 0.2), 0.0, 1.0)
	var k := _k
	for s in _sparks:
		var q: float = s.t / s.life
		var p: Vector2 = _brain.position + s.c * k
		var col := Color(1, 0.95, 0.9, (1.0 - q) * fade)
		_fx.draw_rect(Rect2(p, Vector2(k, k)), col)
		if q < 0.5:     # crucecita de un pixel
			var c2 := Color(1, 0.75, 0.75, (1.0 - q * 2.0) * 0.8 * fade)
			for o in [Vector2(k, 0), Vector2(-k, 0), Vector2(0, k), Vector2(0, -k)]:
				_fx.draw_rect(Rect2(p + o, Vector2(k, k)), c2)
	# señal: arcos en pixeles que salen de la punta hacia arriba a la derecha
	for r in _rings:
		var life := 0.9 if r.strong else 0.7
		var q: float = r.t / life
		var tip: Vector2 = _ant.position + TIP * k
		var steps := 3 if r.strong else 2
		for j in steps:
			var q2: float = q - j * 0.14
			if q2 < 0.0:
				continue
			var rad := 4.0 + q2 * (46.0 if r.strong else 30.0)
			var a := (1.0 - q2) * fade
			var col: Color = RING_COLS[j % RING_COLS.size()]
			col.a = 1.0 if a > 0.55 else (0.6 if a > 0.25 else 0.25)
			col.a *= fade
			var n := int(rad * 2.2) + 4
			for i in n + 1:
				var ang := deg_to_rad(lerpf(-100.0, 20.0, float(i) / n))
				var c := (Vector2(cos(ang), sin(ang)) * rad).round()
				if (int(c.x) + int(c.y)) % 2 == 0 or r.strong:
					_fx.draw_rect(Rect2(tip + c * k, Vector2(k, k)), col)
	for d in _dust:
		var p: Vector2 = _brain.position + d.p.round() * k
		_fx.draw_rect(Rect2(p, Vector2(k, k)), Color(0.98, 0.62, 0.6, (1.0 - d.t / 0.5) * fade))


func _finish() -> void:
	if _done:
		return
	_done = true
	if _audio:
		_audio.stop()
	finished.emit()
	queue_free()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		accept_event()
		_finish()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		get_viewport().set_input_as_handled()
		_finish()
