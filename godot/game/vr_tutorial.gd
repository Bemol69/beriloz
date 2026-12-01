extends Node3D
## (01-12) Tutorial del Quest 3. Una tarjeta de vidrio oscuro flota frente a la vista (un poco abajo, sigue la
## mirada con calma) y ensena cada control cuando hace falta: al empezar (bienvenida, caminar, girar, correr,
## apuntar, pausa) y en el momento justo despues (agarrar, mochila, lampara, agacharse bajo el andamio, picota,
## GPS, escondite). Cada tarjeta dibuja los mandos con el boton que toca encendido y una barra que se llena
## mientras uno lo hace de verdad (caminar 2 m, agacharse en la vida real, golpear con el brazo...). Al cumplirlo
## suena una campanita, aparece LISTO y la tarjeta se va. Los sonidos son ASMR sintetizados (sfx.gd, tut_*).
## Lo ya aprendido se guarda en user://vr_tutorial.cfg y no se repite en la siguiente partida.

const SAVE := "user://vr_tutorial.cfg"
const VPW := 1200
const VPH := 680
const QW := 0.72                          # ancho de la tarjeta en metros
const INK := Color(0.88, 0.9, 0.9)
const DIM := Color(0.6, 0.65, 0.67)
const ACC := Color(0.66, 0.8, 0.85)
const RED := Color(1.0, 0.3, 0.24)
const WELCOME := ["bienvenida", "caminar", "girar", "correr", "apuntar", "pausa"]

## id -> titulo, texto, dibujo, modos de interfaz donde se muestra, segundos maximos (despues se da por visto)
const STEPS := {
	"bienvenida": {"t": "BIENVENIDO A BERILOZ", "b": "Detectamos que estás jugando con un Meta Quest 3. Antes de bajar a la mina, aprende a moverte con los mandos.\nCada tarjeta se completa cuando haces lo que pide.", "i": "a", "max": 12.0, "k": "Aprieta A para comenzar"},
	"caminar": {"t": "CAMINAR", "b": "Empuja el stick izquierdo hacia donde quieras ir. Caminas hacia donde miras.\nTambién puedes caminar de verdad por tu pieza.", "i": "move", "max": 40.0, "k": "Camina un par de metros"},
	"girar": {"t": "GIRAR", "b": "Mueve el stick derecho a un lado para girar el cuerpo de a poco, sin marearte.\nO simplemente date vuelta en la vida real.", "i": "turn", "max": 30.0, "k": "Gira dos veces"},
	"correr": {"t": "CORRER", "b": "Mientras caminas, haz clic en el stick izquierdo (húndelo). Se deja de correr al soltar el stick.\nCorrer gasta aliento.", "i": "run", "max": 30.0, "k": "Corre un momento"},
	"apuntar": {"t": "APUNTAR Y USAR", "b": "De tu mano derecha sale un rayo. Apúntalo a una puerta, un panel o una persona: cuando se ilumine, aprieta el GATILLO para usarlo.", "i": "ray", "max": 25.0, "k": "Apunta el rayo a algo que se pueda usar"},
	"pausa": {"t": "PAUSA", "b": "El botón Menú del mando izquierdo pausa el juego (volumen y salir).\nEn los menús, B vuelve atrás y el stick derecho elige.", "i": "menu", "max": 7.0, "k": "Aprieta A para seguir"},
	"agarrar": {"t": "AGARRAR CON LA MANO", "b": "Cuando tu mano está encima de algo, cierra el puño con el GRIP (el botón del costado) para tomarlo.\nComo en la vida real.", "i": "grip", "max": 25.0, "k": "Toma el objeto con el GRIP"},
	"mochila": {"t": "LA MOCHILA", "b": "El botón Y abre y cierra la mochila.\nAdentro: stick derecho elige, A usa, X combina dos piezas y el stick izquierdo cambia de bolsillo.", "i": "inv", "max": 30.0, "k": "Abre la mochila con Y"},
	"lampara": {"t": "LÁMPARA DEL CASCO", "b": "El botón X prende y apaga la lámpara del casco.\nAbajo no hay otra luz: cuídala.", "i": "lamp", "max": 25.0, "k": "Prende la lámpara con X"},
	"agacharse": {"t": "AGÁCHATE", "b": "Por aquí no se pasa de pie. Agáchate de verdad, doblando las rodillas, y avanza.\nSi juegas sentado: stick derecho hacia abajo.", "i": "crouch", "max": 60.0, "k": "Agáchate en la vida real"},
	"picota": {"t": "LA PICOTA", "b": "La picota está en tu mano derecha. Golpea moviendo el brazo de verdad: mientras más fuerte, más daño.\nB la guarda o la saca.", "i": "arm", "max": 45.0, "k": "Dale un golpe a la roca o al muro"},
	"gps": {"t": "EL GPS", "b": "Va en tu mano izquierda. Acércalo a la cara para hacer zoom y gíralo para orientar el plano, como una brújula.\nGatillo izquierdo lo guarda.", "i": "gps", "max": 30.0, "k": "Acércalo a tu cara"},
	"escondite": {"t": "ESCONDIDO", "b": "Quédate quieto y en silencio. A levanta o baja la tapa para mirar.\nB sale del cajón.", "i": "hide", "max": 20.0, "k": "", "modes": ["hide"]},
}

## (01-12) Modo una mano: las tarjetas que hablan del mando izquierdo cambian de texto y de dibujo. El dibujo
## "1b:boton:anim" es el mando derecho solo, con B encendido (mantenerlo) mas el boton; "1:boton:anim" sin B.
const STEPS_ONE := {
	"una_mano": {"t": "MODO UNA MANO", "b": "Todo va en el mando derecho. Sin B: el stick camina, clic al stick corre, un toque de B saca la picota.\nMANTENIENDO B: stick a los lados gira, abajo agacha, arriba GPS · A lámpara · gatillo mochila · grip pausa.", "i": "1b::", "max": 40.0, "k": "Mantén B y prueba una combinación"},
	"caminar": {"b": "Empuja el stick del mando derecho hacia donde quieras ir. Caminas hacia donde miras.\nTambién puedes caminar de verdad por tu pieza.", "i": "1:stick:up"},
	"girar": {"b": "Mantén B y empuja el stick a un lado para girar de a poco, sin marearte.\nO date vuelta en la vida real.", "i": "1b:stick:side", "k": "Mantén B y gira dos veces"},
	"correr": {"b": "Mientras caminas, haz clic en el stick derecho (húndelo). Se deja de correr al soltar el stick.\nCorrer gasta aliento.", "i": "1:stick:click"},
	"pausa": {"b": "Mantén B y aprieta el GRIP para pausar (volumen, modo una mano y salir).\nEn los menús, un toque de B vuelve atrás.", "i": "1b:grip:"},
	"mochila": {"b": "Mantén B y aprieta el GATILLO para abrir y cerrar la mochila.\nAdentro: stick elige, A usa, gatillo combina, grip cambia de bolsillo.", "i": "1b:trigger:", "k": "Abre la mochila con B + gatillo"},
	"lampara": {"b": "Mantén B y aprieta A para prender y apagar la lámpara del casco.\nAbajo no hay otra luz: cuídala.", "i": "1b:a:", "k": "Prende la lámpara con B + A"},
	"agacharse": {"b": "Por aquí no se pasa de pie. Agáchate de verdad, doblando las rodillas, y avanza.\nSi juegas sentado: mantén B y empuja el stick hacia abajo."},
	"gps": {"b": "Va en tu mano derecha (la picota se guarda). Acércalo a la cara para hacer zoom y gíralo para orientar el plano.\nB + stick arriba lo guarda."},
}


## La tarjeta con los textos del modo en uso.
func _st(id: String) -> Dictionary:
	var st: Dictionary = STEPS.get(id, STEPS_ONE.get(id, {})).duplicate()
	if vr != null and vr.one_hand and STEPS_ONE.has(id):
		st.merge(STEPS_ONE[id], true)
	return st


## Al pasar a una mano: la tarjeta que lo explica va primero; las de botones ya vistas se repiten con los
## botones nuevos (caminar, girar, correr, pausa, mochila, lampara).
func on_one_hand(on: bool) -> void:
	if not on or not enabled:
		return
	if done.has("una_mano") or queue.has("una_mano") or cur == "una_mano":
		return                               # una sola vez: la tabla ya explica todo
	queue.erase("una_mano")
	if cur != "" and cur != "una_mano" and ok_t < 0.0:
		queue.push_front(cur)               # la que estaba se retoma despues
		cur = ""
		gap = 0.0
	queue.push_front("una_mano")

var vr
var world
var player
var enabled := true
var play_wait := 0.0
const START_DELAY := 4.0
var vp: SubViewport
var cv: Control
var quad: MeshInstance3D
var mat: StandardMaterial3D
var snd: AudioStreamPlayer
var s_in: AudioStreamWAV
var s_ok: AudioStreamWAV
var s_tick: AudioStreamWAV
var f_title: Font
var f_body: Font
var f_cond: Font

var done := {}
var queue: Array = []
var cur := ""
var prog := 0.0
var prog_shown := 0.0
var tick_at := 0.0
var t := 0.0
var show_k := 0.0
var ok_t := -1.0
var gap := 0.0
var dir := Vector3.ZERO
var started := false
# medidas de lo que hace el jugador
var walk := 0.0
var last_pos := Vector3.ZERO
var last_yaw := 0.0
var turns := 0
var run_t := 0.0
var aim_t := 0.0
var crouch_t := 0.0
var hide_seen := false
var a_prev := false
var done_log: Array = []                     # pruebas: pasos completados en orden


func setup(v) -> void:
	vr = v
	world = v.world
	player = v.player
	name = "TutorialVR"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	f_title = _font("res://fonts/Barlow-Bold.ttf")
	f_cond = _font("res://fonts/BarlowCondensed-SemiBold.ttf")
	f_body = _font("res://fonts/Barlow-Medium.ttf")
	vp = SubViewport.new()
	vp.size = Vector2i(VPW, VPH)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	cv = Control.new()
	cv.size = Vector2(VPW, VPH)
	cv.draw.connect(_draw_card)
	vp.add_child(cv)
	quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(QW, QW * VPH / VPW)
	quad.mesh = q
	mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = vp.get_texture()
	mat.no_depth_test = true
	mat.render_priority = 30
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.top_level = true
	quad.visible = false
	add_child(quad)
	snd = AudioStreamPlayer.new()
	snd.volume_db = -8.0
	snd.bus = "SFX"                     # respeta el volumen de Sonidos del menu
	add_child(snd)
	var Sfx = load("res://game/sfx.gd")
	s_in = Sfx.tut_in()
	s_ok = Sfx.tut_ok()
	s_tick = Sfx.tut_tick()


func _font(p: String) -> Font:
	var f: FontFile = load(p)
	return f


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE) == OK:
		for k in cf.get_section_keys("hecho") if cf.has_section("hecho") else []:
			done[k] = true


func _save() -> void:
	if not vr.live:
		return                            # la prueba sin casco no ensucia el progreso guardado
	var cf := ConfigFile.new()
	for k in done:
		cf.set_value("hecho", k, true)
	cf.save(SAVE)


## Vuelve a mostrar todo (pruebas, o si alguien quiere repasar).
func reset() -> void:
	play_wait = 0.0
	done.clear()
	queue.clear()
	cur = ""
	started = false
	done_log.clear()


func _want(id: String) -> void:
	if done.has(id) or queue.has(id) or cur == id:
		return
	queue.append(id)


# ------------------------------------------------------------------ cada cuadro
func _process(d: float) -> void:
	if not enabled or world == null:
		quad.visible = false
		return
	if get_tree().paused:
		return
	var playing: bool = world.mode == "play" and not world.dead
	if playing and not started:
		play_wait += d                       # (01-12 noche) no de golpe: primero se ve el lugar unos segundos
		if play_wait < START_DELAY:
			return
		started = true
		for id in WELCOME:
			_want(id)
		last_pos = player.global_position
		last_yaw = player.yaw
	if playing:
		_triggers()
	# siguiente tarjeta
	if cur == "":
		gap -= d
		if gap <= 0.0 and not queue.is_empty() and _can_show(queue[0]):
			_begin(queue.pop_front())
	if cur != "":
		_measure(d)
		var vis := _can_show(cur)
		if vis or ok_t >= 0.0:
			t += d
		if ok_t < 0.0:
			var p := _progress()
			prog = maxf(prog, p)
			if prog >= 1.0 or (t > float(_st(cur)["max"]) and vis):
				_complete()
		else:
			ok_t += d
			if ok_t > 1.5:
				done[cur] = true
				done_log.append(cur)
				_save()
				cur = ""
				gap = 0.7
		var target := 1.0 if (vis or ok_t >= 0.0) and ok_t < 1.15 else 0.0
		show_k = move_toward(show_k, target, d / (0.45 if target > 0.0 else 0.3))
	else:
		show_k = move_toward(show_k, 0.0, d / 0.3)
	# barra que sube con un roce suave cada 20 %
	prog_shown = lerpf(prog_shown, prog, 1.0 - exp(-d * 6.0))
	if prog_shown > tick_at + 0.2 and ok_t < 0.0:
		tick_at = floorf(prog_shown * 5.0) / 5.0
		_play(s_tick, -16.0, randf_range(0.95, 1.1))
	quad.visible = show_k > 0.01 and cur != ""
	if quad.visible:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		cv.queue_redraw()
		_place(d)
	else:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	a_prev = vr._b("r", "ax_button")


func _can_show(id: String) -> bool:
	if world.mode != "play" or world.dead:
		return false
	var modes: Array = _st(id).get("modes", [""])
	return String(world.ui_mode) in modes


## Tarjetas que aparecen en su momento (una sola vez).
func _triggers() -> void:
	if vr.focus_src == "mano":
		_want("agarrar")
	if world.has_pack:
		_want("mochila")
	if world.has_helmet:
		_want("lampara")
	if int(world.gstep) == 6:
		_want("agacharse")
		if not done.has("agacharse") and cur != "agacharse":
			# va primero: es lo que hay que hacer ahora mismo
			queue.erase("agacharse")
			queue.push_front("agacharse")
	if vr._pick_out():
		_want("picota")
	if vr._gps_out():
		_want("gps")
	if world.ui_mode == "hide":
		_want("escondite")
		if not done.has("escondite") and cur != "escondite":
			queue.erase("escondite")
			queue.push_front("escondite")


func _begin(id: String) -> void:
	cur = id
	t = 0.0
	prog = 0.0
	prog_shown = 0.0
	tick_at = 0.0
	ok_t = -1.0
	walk = 0.0
	turns = 0
	run_t = 0.0
	aim_t = 0.0
	crouch_t = 0.0
	hide_seen = false
	last_pos = player.global_position
	last_yaw = player.yaw
	dir = Vector3.ZERO
	a_prev = true                         # una A que ya venia apretada no cuenta
	_play(s_in, -6.0)
	vr._buzz(vr.ctl_l, 0.12, 0.05)
	vr._buzz(vr.ctl_r, 0.12, 0.05)


func _complete() -> void:
	ok_t = 0.0
	prog = 1.0
	_play(s_ok, -5.0)
	vr._buzz(vr.ctl_l, 0.3, 0.08)
	vr._buzz(vr.ctl_r, 0.3, 0.08)


func _play(s: AudioStream, db: float, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _measure(d: float) -> void:
	var pp: Vector3 = player.global_position
	var step := Vector2(pp.x - last_pos.x, pp.z - last_pos.z).length()
	if step < 1.0:                        # un salto (teletransporte de escena) no cuenta
		walk += step
	last_pos = pp
	var dy := absf(wrapf(player.yaw - last_yaw, -PI, PI))
	if dy > 0.3:
		turns += 1
	last_yaw = player.yaw
	if vr.run_on and player.real_hs > 2.5:
		run_t += d
	if player.focus != null and vr.focus_src == "rayo":
		aim_t += d
	if player.crouched:
		crouch_t += d
	if world.ui_mode == "hide":
		hide_seen = true


func _progress() -> float:
	var a_now: bool = vr._b("r", "ax_button") and not a_prev
	match cur:
		"bienvenida", "pausa":
			return 1.0 if a_now and t > 1.2 else 0.0
		"caminar":
			return walk / 2.0
		"girar":
			return turns / 2.0
		"correr":
			return run_t / 1.2
		"apuntar":
			return aim_t / 0.5
		"agarrar":
			return 1.0 if vr._b("r", "grip_click") or vr._b("l", "grip_click") or world.has_pack else 0.0
		"mochila":
			return 1.0 if world.ui_mode == "inv" else 0.0
		"lampara":
			return 1.0 if player.lamp.visible else 0.0
		"agacharse":
			return crouch_t / 0.5
		"picota":
			return 1.0 if world.pickaxe != null and world.pickaxe.hit_cd > 0.0 else 0.0
		"gps":
			var g = world.get("gps_hand")
			return 0.0 if g == null else clampf((float(g.vr_zoom) - 1.0) / 0.5, 0.0, 1.0)
		"escondite":
			return 1.0 if hide_seen and world.ui_mode != "hide" else 0.0
		"una_mano":
			return 1.0 if vr.b_combo and t > 1.5 else 0.0
	return 0.0


## Frente a la vista, 1,1 m, unos 17 grados bajo la mirada; sigue la cabeza con calma y se queda quieta si
## uno solo mira de reojo. Con la mochila o el escondite abiertos baja un poco mas para no tapar.
func _place(d: float) -> void:
	var h: Transform3D = vr.cam.global_transform
	var f := -h.basis.z
	f.y = 0.0
	if f.length() < 0.05:
		f = -player.global_basis.z
	f = f.normalized()
	if dir == Vector3.ZERO:
		dir = f
	elif dir.angle_to(f) > 0.35:
		dir = dir.slerp(f, 1.0 - exp(-d * 2.5)).normalized()
	var low := 0.5 if world.ui_mode != "" else 0.3
	var pos: Vector3 = h.origin + dir * 1.05 + Vector3(0, -low, 0)
	var e := 1.0 - pow(1.0 - show_k, 3.0)
	pos += Vector3(0, -0.04 * (1.0 - e), 0)       # sube un poco al aparecer
	var to_eye := (h.origin - pos).normalized()
	quad.global_transform = Transform3D(Basis.looking_at(-to_eye), pos)
	mat.albedo_color = Color(1, 1, 1, e)


# ------------------------------------------------------------------ dibujo de la tarjeta
func _draw_card() -> void:
	if cur == "":
		return
	var st: Dictionary = _st(cur)
	var c := cv
	var k := 1.0 - pow(1.0 - show_k, 3.0)
	var r := Rect2(14, 14, VPW - 28, VPH - 28)
	# vidrio oscuro con borde fino y brillo leve arriba
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.03, 0.035, 0.9)
	sb.set_corner_radius_all(30)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.13)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	c.draw_style_box(sb, r)
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(1, 1, 1, 0.035)
	hi.corner_radius_top_left = 30
	hi.corner_radius_top_right = 30
	c.draw_style_box(hi, Rect2(r.position, Vector2(r.size.x, 90)))
	# filete rojo berilo que se dibuja de izquierda a derecha al aparecer
	c.draw_rect(Rect2(r.position.x + 40, r.position.y + 2, (r.size.x - 80) * clampf(t * 1.6, 0.0, 1.0), 3), Color(RED, 0.85))
	var x := 62.0
	var y := 82.0
	# cabecera: punto que late + TUTORIAL VR + numero de paso
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	c.draw_circle(Vector2(x + 7, y - 9), 7, Color(RED, 0.55 + 0.45 * pulse))
	c.draw_string(f_cond, Vector2(x + 24, y), "TUTORIAL VR  ·  META QUEST 3", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(DIM, 0.95))
	var idx := WELCOME.find(cur)
	var tag := ("PASO %d DE %d" % [idx + 1, WELCOME.size()]) if idx >= 0 else "NUEVO"
	c.draw_string(f_cond, Vector2(360, y), tag, HORIZONTAL_ALIGNMENT_RIGHT, 300, 26, Color(ACC, 0.9))
	# titulo
	y += 78
	var title := String(st["t"])
	var tsize := 64
	while tsize > 40 and f_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x > 600:
		tsize -= 2
	c.draw_string(f_title, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, 600, tsize, INK)
	# texto que se escribe solo (rapido, sin hacer esperar)
	y += 44
	if cur == "una_mano":
		_combo_list(c, x, y - 6)
	else:
		var body := String(st["b"])
		var n := int(clampf(t * 90.0, 0.0, body.length()))
		c.draw_multiline_string(f_body, Vector2(x, y), body.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, 590, 31, 8, Color(INK, 0.86))
	# estado y barra de avance
	var by := float(VPH) - 86.0
	var ok := ok_t >= 0.0
	var lab := String(st.get("k", ""))
	if ok:
		lab = "¡LISTO!"
	if lab != "":
		c.draw_string(f_cond, Vector2(x, by - 18), lab.to_upper() if not ok else lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(INK, 0.95) if ok else Color(ACC, 0.95))
	var bw := 560.0
	var bar := StyleBoxFlat.new()
	bar.set_corner_radius_all(5)
	bar.bg_color = Color(1, 1, 1, 0.1)
	c.draw_style_box(bar, Rect2(x, by, bw, 10))
	if prog_shown > 0.01:
		bar.bg_color = Color(INK, 0.95) if ok else Color(ACC, 0.95)
		c.draw_style_box(bar, Rect2(x, by, maxf(10.0, bw * clampf(prog_shown, 0.0, 1.0)), 10))
	if ok:
		_check(c, Vector2(x + bw + 34, by + 4), clampf(ok_t * 3.0, 0.0, 1.0))
	# separador vertical y dibujo
	c.draw_line(Vector2(690, 60), Vector2(690, VPH - 60), Color(1, 1, 1, 0.08), 2.0)
	_draw_icon(c, String(st["i"]), Rect2(700, 40, VPW - 740, VPH - 80))


func _check(c: CanvasItem, p: Vector2, a: float) -> void:
	c.draw_circle(p, 22, Color(INK, 0.15 * a))
	c.draw_arc(p, 22, 0, TAU * a, 40, Color(INK, 0.9), 3.0)
	if a > 0.5:
		var u := (a - 0.5) * 2.0
		var p1 := p + Vector2(-10, 0)
		var p2 := p + Vector2(-3, 8)
		var p3 := p + Vector2(11, -9)
		c.draw_line(p1, p1.lerp(p2, minf(1.0, u * 2.0)), INK, 4.0)
		if u > 0.5:
			c.draw_line(p2, p2.lerp(p3, (u - 0.5) * 2.0), INK, 4.0)


## Tarjeta del modo una mano: las combinaciones como tabla (boton a la izquierda, que hace a la derecha); las
## filas entran una tras otra. Se lee de un vistazo en el casco, a diferencia de un parrafo largo.
const COMBOS := [["STICK", "Caminar  ·  clic: correr"], ["B  (un toque)", "Sacar o guardar la picota"],
		["B + STICK AL LADO", "Girar"], ["B + STICK ABAJO", "Agacharte o pararte"], ["B + STICK ARRIBA", "Sacar o guardar el GPS"],
		["B + A", "Lámpara del casco"], ["B + GATILLO", "Abrir la mochila"], ["B + GRIP", "Pausa"]]


func _combo_list(c: CanvasItem, x: float, y: float) -> void:
	for i in COMBOS.size():
		var k := clampf(t * 6.0 - i * 0.6, 0.0, 1.0)
		if k <= 0.0:
			break
		var ry := y + i * 40.0
		var key: String = COMBOS[i][0]
		var held: bool = key.begins_with("B +")
		var pill := StyleBoxFlat.new()
		pill.set_corner_radius_all(8)
		pill.bg_color = Color(RED, 0.18 * k) if held else Color(1, 1, 1, 0.07 * k)
		c.draw_style_box(pill, Rect2(x - 6 + (1.0 - k) * 20.0, ry - 4, 226, 34))
		c.draw_string(f_cond, Vector2(x + 6 + (1.0 - k) * 20.0, ry + 22), key, HORIZONTAL_ALIGNMENT_LEFT, 210, 25, Color(INK if held else ACC, k))
		c.draw_string(f_body, Vector2(x + 236, ry + 23), String(COMBOS[i][1]), HORIZONTAL_ALIGNMENT_LEFT, 360, 25, Color(INK, 0.86 * k))


## Que se dibuja a la derecha: los mandos con el boton encendido, o una figura para los gestos del cuerpo.
func _draw_icon(c: CanvasItem, ic: String, box: Rect2) -> void:
	var cl := box.get_center() + Vector2(-110, 10)
	var cr := box.get_center() + Vector2(110, 10)
	if ic.begins_with("1"):
		# modo una mano: solo el mando derecho, mas grande, con B encendido si hay que mantenerlo
		var parts := ic.split(":")
		_ctl(c, box.get_center() + Vector2(0, -10), false, parts[1] if parts.size() > 1 else "", parts[2] if parts.size() > 2 else "", 1.15, parts[0] == "1b")
		return
	match ic:
		"a":
			_ctl(c, cl, true, "", "")
			_ctl(c, cr, false, "a", "")
		"move":
			_ctl(c, cl, true, "stick", "up")
			_ctl(c, cr, false, "", "")
		"turn":
			_ctl(c, cl, true, "", "")
			_ctl(c, cr, false, "stick", "side")
		"run":
			_ctl(c, cl, true, "stick", "click")
			_ctl(c, cr, false, "", "")
		"ray":
			_ctl(c, cl, true, "", "")
			_ctl(c, cr, false, "trigger", "")
			_ray_fig(c, cr)
		"menu":
			_ctl(c, cl, true, "menu", "")
			_ctl(c, cr, false, "b", "")
		"grip":
			_ctl(c, cl, true, "", "")
			_ctl(c, cr, false, "grip", "")
		"inv":
			_ctl(c, cl, true, "y", "")
			_ctl(c, cr, false, "", "")
		"lamp":
			_ctl(c, cl, true, "x", "")
			_ctl(c, cr, false, "", "")
		"hide":
			_ctl(c, cl, true, "", "")
			_ctl(c, cr, false, "ab", "")
		"crouch":
			_crouch_fig(c, box.get_center() + Vector2(-60, 40))
			_ctl(c, box.get_center() + Vector2(150, 40), false, "stick", "down", 0.7)
		"arm":
			_arm_fig(c, box.get_center())
		"gps":
			_gps_fig(c, box.get_center())


## Mando Touch Plus del Quest 3 visto desde arriba (sin aro): cara con el stick por fuera y los botones por
## dentro, gatillo al frente, grip en el mango del lado de adentro. 'hl' = lo encendido.
func _ctl(c: CanvasItem, p: Vector2, left: bool, hl: String, anim: String, sc := 1.0, with_b := false) -> void:
	var sgn := 1.0 if left else -1.0      # +1: hacia adentro (hacia el otro mando)
	var line := Color(1, 1, 1, 0.55)
	var face := Color(0.09, 0.1, 0.11, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	var hot := Color(RED, 0.65 + 0.35 * pulse)
	# mango (hacia abajo) con el grip al costado interior
	var hp := PackedVector2Array([p + Vector2(-36, 40) * sc, p + Vector2(36, 40) * sc, p + Vector2(26, 170) * sc, p + Vector2(-26, 170) * sc])
	c.draw_colored_polygon(hp, face)
	c.draw_polyline(PackedVector2Array([hp[0], hp[3], hp[2], hp[1]]), line, 2.0)
	var gx := 28.0 * sgn                   # el grip va del lado de adentro (dedo medio)
	var grip := Rect2(p + Vector2(gx - 8, 70) * sc, Vector2(16, 70) * sc)
	c.draw_rect(grip, hot if hl == "grip" else Color(1, 1, 1, 0.18))
	# gatillo: lengueta al frente (arriba de la cara)
	var trig := Rect2(p + Vector2(-20, -92) * sc, Vector2(40, 18) * sc)
	c.draw_rect(trig, hot if hl == "trigger" else Color(1, 1, 1, 0.18))
	# cara
	c.draw_circle(p, 60 * sc, face)
	c.draw_arc(p, 60 * sc, 0, TAU, 48, line, 2.0)
	# stick
	var sp := p + Vector2(-16 * sgn, -14) * sc
	var on_s := hl == "stick"
	c.draw_circle(sp, 22 * sc, Color(0.16, 0.17, 0.18))
	c.draw_arc(sp, 22 * sc, 0, TAU, 32, hot if on_s else line, 3.0)
	var nub := Vector2.ZERO
	var nr := 12.0
	if on_s:
		var u := fmod(t, 1.4) / 1.4
		var push := sin(minf(u * 2.0, 1.0) * PI) * 10.0
		match anim:
			"up":
				nub = Vector2(0, -push)
			"down":
				nub = Vector2(0, push)
			"side":
				nub = Vector2(push * (1.0 if fmod(t, 2.8) < 1.4 else -1.0), 0)
			"click":
				nr = 12.0 - 4.0 * float(u < 0.25)
				nub = Vector2(0, -push * 0.6)
		_ring(c, sp, 22 * sc, u)
	c.draw_circle(sp + nub * sc, nr * sc, hot if on_s else Color(0.3, 0.32, 0.33))
	# botones: izquierdo X (abajo) e Y (arriba); derecho A y B
	var b1 := p + Vector2(20 * sgn, 22) * sc
	var b2 := p + Vector2(32 * sgn, -8) * sc
	var n1 := "X" if left else "A"
	var n2 := "Y" if left else "B"
	_btn(c, b1, n1, hl == n1.to_lower() or (hl == "ab" and n1 == "A"), sc, hot)
	_btn(c, b2, n2, hl == n2.to_lower() or (hl == "ab" and n2 == "B") or (with_b and n2 == "B"), sc, hot)
	if left:
		var mp := p + Vector2(-6, 38) * sc
		c.draw_circle(mp, 7 * sc, hot if hl == "menu" else Color(0.35, 0.37, 0.38))
		if hl == "menu":
			_ring(c, mp, 7 * sc, fmod(t, 1.4) / 1.4)
	# rotulos
	var lab := "IZQUIERDO" if left else ("UNA MANO" if with_b else "DERECHO")
	c.draw_string(f_cond, p + Vector2(-70, 210) * sc, lab, HORIZONTAL_ALIGNMENT_CENTER, 140 * sc, int(22 * sc), Color(DIM, 0.8))
	var what := ""
	match hl:
		"grip": what = "GRIP"
		"trigger": what = "GATILLO"
		"stick": what = "STICK" if anim != "click" else "CLIC AL STICK"
		"menu": what = "MENÚ"
		"ab": what = "A  ·  B"
		"a", "b", "x", "y": what = hl.to_upper()
	if with_b:
		what = "MANTÉN B" if what == "" else "B  +  " + what
	if what != "":
		var fs := int(30 * sc)
		while fs > 16 and f_title.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 205 * sc:
			fs -= 1
		c.draw_string(f_title, p + Vector2(-105, 246) * sc, what, HORIZONTAL_ALIGNMENT_CENTER, 210 * sc, fs, Color(RED, 0.95))
		if hl == "grip":
			c.draw_line(grip.get_center(), grip.get_center() + Vector2(40 * sgn, 20), Color(RED, 0.7), 2.0)
		elif hl == "trigger":
			c.draw_line(trig.get_center() + Vector2(24, 0), trig.get_center() + Vector2(60, -14), Color(RED, 0.7), 2.0)


func _btn(c: CanvasItem, p: Vector2, s: String, on: bool, sc: float, hot: Color) -> void:
	c.draw_circle(p, 15 * sc, hot if on else Color(0.2, 0.21, 0.22))
	c.draw_arc(p, 15 * sc, 0, TAU, 24, Color(1, 1, 1, 0.5), 1.5)
	c.draw_string(f_title, p + Vector2(-15, 8) * sc, s, HORIZONTAL_ALIGNMENT_CENTER, 30 * sc, int(20 * sc), Color(0.05, 0.05, 0.05) if on else INK)
	if on:
		_ring(c, p, 15 * sc, fmod(t, 1.4) / 1.4)


## Onda que se expande desde lo que hay que apretar.
func _ring(c: CanvasItem, p: Vector2, r0: float, u: float) -> void:
	c.draw_arc(p, r0 + u * 26.0, 0, TAU, 40, Color(RED, 0.6 * (1.0 - u)), 2.0)


func _ray_fig(c: CanvasItem, p: Vector2) -> void:
	var a := p + Vector2(0, -100)
	var b := p + Vector2(0, -230)
	var u := fmod(t, 1.6) / 1.6
	for i in 12:
		var f0 := float(i) / 12.0
		c.draw_line(a.lerp(b, f0), a.lerp(b, f0 + 0.045), Color(ACC, 0.25 + 0.5 * float(absf(f0 - u) < 0.15)), 3.0)
	c.draw_circle(b, 9, Color(INK, 0.9))
	c.draw_arc(b, 9 + u * 14, 0, TAU, 24, Color(INK, 0.5 * (1.0 - u)), 2.0)


## Figura agachandose de verdad (rodillas dobladas, la cabeza baja) en un ciclo calmo.
func _crouch_fig(c: CanvasItem, p: Vector2) -> void:
	var u := 0.5 - 0.5 * cos(t * 1.8)
	var floor_y := p.y + 150
	c.draw_line(Vector2(p.x - 120, floor_y), Vector2(p.x + 120, floor_y), Color(1, 1, 1, 0.25), 2.0)
	# techo bajo que obliga a agacharse
	c.draw_rect(Rect2(p.x - 120, p.y - 110, 240, 14), Color(1, 1, 1, 0.12))
	var hip := Vector2(p.x, floor_y - lerpf(118, 66, u))
	var knee := Vector2(p.x + lerpf(6, 40, u), floor_y - lerpf(60, 44, u))
	var foot := Vector2(p.x + 4, floor_y)
	var neck := hip + Vector2(lerpf(0, 22, u), -lerpf(110, 92, u))
	var head := neck + Vector2(lerpf(0, 8, u), -26)
	var col := Color(INK, 0.95)
	c.draw_line(foot, knee, col, 9.0)
	c.draw_line(knee, hip, col, 9.0)
	c.draw_line(hip, neck, col, 10.0)
	c.draw_line(neck, neck + Vector2(34, lerpf(40, 24, u)), col, 7.0)
	c.draw_circle(head, 20, col)
	# casco con la lampara
	c.draw_arc(head, 22, PI, TAU, 16, Color(RED, 0.9), 6.0)
	# flecha que indica bajar
	var ax := p.x - 95
	c.draw_line(Vector2(ax, p.y - 50), Vector2(ax, p.y + 30), Color(RED, 0.8), 4.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(ax - 12, p.y + 22), Vector2(ax + 12, p.y + 22), Vector2(ax, p.y + 42)]), Color(RED, 0.8))


## Brazo que golpea con la picota: arco de movimiento y destello en el impacto.
func _arm_fig(c: CanvasItem, p: Vector2) -> void:
	var u := fmod(t, 1.5) / 1.5
	var sw := smoothstep(0.0, 0.35, u) - smoothstep(0.55, 1.0, u) * 0.0
	var ang := lerpf(-2.3, -0.4, pow(sw, 1.6))
	var sh := p + Vector2(-90, -40)
	var hand := sh + Vector2(cos(ang), sin(ang)) * 150.0
	c.draw_arc(sh, 150, -2.3, -0.4, 40, Color(ACC, 0.25), 3.0)
	c.draw_line(sh, hand, Color(INK, 0.9), 12.0)
	c.draw_circle(sh, 14, Color(INK, 0.9))
	# picota: mango y cabeza perpendicular
	var hd := Vector2(cos(ang), sin(ang))
	var tip := hand + hd * 110.0
	c.draw_line(hand, tip, Color(0.85, 0.78, 0.25), 8.0)
	var perp := Vector2(-hd.y, hd.x)
	c.draw_line(tip - perp * 42, tip + perp * 46, Color(0.75, 0.78, 0.8), 9.0)
	# muro y destello
	var wx := p.x + 170
	c.draw_rect(Rect2(wx, p.y - 170, 22, 340), Color(1, 1, 1, 0.14))
	if u > 0.33 and u < 0.6:
		var f := 1.0 - (u - 0.33) / 0.27
		for i in 6:
			var a := float(i) / 6.0 * TAU
			c.draw_line(Vector2(wx - 6, p.y + 40), Vector2(wx - 6, p.y + 40) + Vector2(cos(a), sin(a)) * 34 * (1.0 - f * 0.5), Color(RED, f), 3.0)


## GPS que se acerca (crece) y gira como una brujula.
func _gps_fig(c: CanvasItem, p: Vector2) -> void:
	var u := 0.5 - 0.5 * cos(t * 1.2)
	var s := lerpf(0.75, 1.25, u)
	var rot := sin(t * 0.9) * 0.6
	var xf := Transform2D(rot, Vector2(s, s), 0.0, p)
	c.draw_set_transform_matrix(xf)
	var body := Rect2(-70, -110, 140, 220)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.15, 0.16)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color(1, 1, 1, 0.5)
	c.draw_style_box(sb, body)
	c.draw_rect(Rect2(-55, -92, 110, 110), Color(0.03, 0.04, 0.05))
	# plano y flecha del rumbo
	for i in 5:
		c.draw_rect(Rect2(-40 + i * 16, -70 + (i % 2) * 20, 14, 60), Color(ACC, 0.35))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, -60), Vector2(10, -38), Vector2(-10, -38)]), Color(RED, 0.95))
	c.draw_circle(Vector2(0, 62), 22, Color(0.25, 0.26, 0.27))
	c.draw_set_transform_matrix(Transform2D())
	# flechas: acercar y girar
	c.draw_arc(p, 175, -0.9, 0.9, 30, Color(RED, 0.6), 3.0)
	c.draw_arc(p, 175, PI - 0.9, PI + 0.9, 30, Color(RED, 0.6), 3.0)
	c.draw_string(f_cond, p + Vector2(-120, 215), "ACERCA  ·  GIRA", HORIZONTAL_ALIGNMENT_CENTER, 240, 26, Color(DIM, 0.9))
