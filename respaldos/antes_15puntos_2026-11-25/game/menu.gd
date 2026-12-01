extends Node3D
## Menu principal diegetico: el TABLERO DE CONTROL DE FICHAS de la mina.
## Cada trabajador cuelga su ficha de bronce en "INTERIOR MINA" al bajar y la devuelve a "SUPERFICIE" al subir.
## Las fichas del turno C siguen en el interior. Las opciones del menu son fichas en superficie:
## para empezar, el jugador descuelga la suya (R-07) y la cuelga del lado de la mina.

const ORIGIN := Vector3(400, 0, 400)
var world
const Props = preload("res://game/props.gd")
var P: Props
var cam: Camera3D
var lamp: OmniLight3D
var lamp_node: Node3D
var tags: Array = []          # opciones: {node, label, action}
var sel := 0
var t := 0.0
var busy := false
var settings_open := false
var set_sel := 0
var clip_label: Label3D
var board_pos := Vector3.ZERO
var swing := []               # [nodo, fase, amplitud]
var amb: AudioStreamPlayer
var font_sten: Font
var font_cond: Font


func build(w) -> void:
	world = w
	P = w.level.props
	position = ORIGIN
	font_sten = w.ui.f_sten
	font_cond = w.ui.f_cond
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	# muro de hormigon proyectado con malla y una canaleta de cables
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(7, 4.5, 0.3)
	wall.mesh = bm
	wall.material_override = P.textured("shotcrete", Color(0.9, 0.88, 0.84), 0.92, 0.0, 0.6, true, true)
	wall.position = Vector3(0, 2.0, -0.15)
	add_child(wall)
	var floor_m := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(7, 0.1, 4)
	floor_m.mesh = fm
	floor_m.material_override = P.textured("concrete", Color(0.8, 0.8, 0.8), 0.9, 0.0, 0.6, true, true)
	floor_m.position = Vector3(0, -0.05, 1.8)
	add_child(floor_m)
	# BERILOZ pintado con plantilla (esténcil) sobre el hormigon, con chorreado
	var title := Label3D.new()
	title.text = "BERILOZ"
	title.font = font_sten
	title.font_size = 220
	title.pixel_size = 0.0028
	title.modulate = Color(0.43, 0.49, 0.51, 0.82)
	title.shaded = true
	title.position = Vector3(0, 2.3, 0.005)
	add_child(title)
	var sub := Label3D.new()
	sub.text = "YACIMIENTO SANTA BÁRBARA · NIVEL -640"
	sub.font = font_cond
	sub.font_size = 64
	sub.pixel_size = 0.0018
	sub.modulate = Color(0.62, 0.6, 0.55, 0.75)
	sub.shaded = true
	sub.position = Vector3(0, 2.02, 0.005)
	add_child(sub)
	# tablero de madera con marco, dos columnas pintadas y ganchos
	board_pos = Vector3(0, 1.3, 0.04)
	var board := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.9, 1.05, 0.04)
	board.mesh = bb
	board.material_override = P.mats["M_wood"]
	board.position = board_pos
	add_child(board)
	var frame := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(1.98, 1.13, 0.03)
	frame.mesh = fb
	frame.material_override = P.mats["M_carbon"]
	frame.position = board_pos + Vector3(0, 0, -0.012)
	add_child(frame)
	var div := MeshInstance3D.new()
	var db := BoxMesh.new()
	db.size = Vector3(0.025, 0.95, 0.01)
	div.mesh = db
	div.material_override = P.mats["M_hazard"]
	div.position = board_pos + Vector3(0, -0.02, 0.025)
	add_child(div)
	_paint("CONTROL DE FICHAS · TURNO C", board_pos + Vector3(0, 0.44, 0.022), 52, Color(0.92, 0.88, 0.78))
	_paint("SUPERFICIE", board_pos + Vector3(-0.48, 0.34, 0.022), 40, Color(0.92, 0.88, 0.78))
	_paint("INTERIOR MINA", board_pos + Vector3(0.48, 0.34, 0.022), 40, Color(0.85, 0.35, 0.25))
	var brass: StandardMaterial3D = P.flat(Color(0.86, 0.66, 0.34), 0.32, 0.0, 0.45)
	var brass_old: StandardMaterial3D = P.flat(Color(0.42, 0.49, 0.51), 0.55, 0.0, 0.4)
	# fichas del turno C, colgadas en el interior (nunca devueltas) + una que no deberia estar
	var crew := ["01\nGALEN", "02\nOPALINSKI", "03\nTALBOT", "04\nKOBEL", "05\nPAZ", "06\nLITVAK", "13\n—"]
	for i in crew.size():
		var c := i % 3
		var r := i / 3
		var hp := board_pos + Vector3(0.2 + c * 0.27, 0.2 - r * 0.27, 0.03)
		var tag := _tag(hp, String(crew[i]), brass_old if i < 6 else P.flat(Color(0.29, 0.32, 0.32), 0.7, 0.0, 0.6), 0.75)
		swing.append([tag, rng.randf() * TAU, 0.02])
	# opciones: fichas en superficie
	var opts := [["R-07\nBAJAR", "start"], ["AJUSTES", "settings"], ["SALIR", "quit"]]
	for i in opts.size():
		var hp := board_pos + Vector3(-0.48, 0.18 - i * 0.24, 0.03)
		var tag := _tag(hp, String(opts[i][0]), brass.duplicate(), 1.0)
		tags.append({"node": tag, "action": opts[i][1], "hook": hp})
		swing.append([tag, rng.randf() * TAU, 0.015])
	# portapapeles colgado al lado (ajustes)
	var clip := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.46, 0.64, 0.012)
	clip.mesh = cb
	clip.material_override = P.mats["M_cardboard"]
	clip.position = Vector3(1.45, 1.25, 0.03)
	add_child(clip)
	var paper := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.42, 0.57, 0.004)
	paper.mesh = pb
	paper.material_override = P.mats["M_paper"]
	paper.position = Vector3(1.45, 1.22, 0.04)
	add_child(paper)
	var clamp := MeshInstance3D.new()
	var clb := BoxMesh.new()
	clb.size = Vector3(0.14, 0.05, 0.025)
	clamp.mesh = clb
	clamp.material_override = P.mats["M_steel"]
	clamp.position = Vector3(1.45, 1.54, 0.045)
	add_child(clamp)
	clip_label = Label3D.new()
	clip_label.font = font_cond
	clip_label.font_size = 30
	clip_label.pixel_size = 0.00095
	clip_label.line_spacing = 4
	clip_label.modulate = Color(0.12, 0.14, 0.14)
	clip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	clip_label.shaded = true
	clip_label.position = Vector3(1.27, 1.47, 0.043)
	clip_label.width = 380
	clip_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(clip_label)
	# extintor, casco colgado y cable de la ampolleta
	P.spawn("extintor", self, Vector3(-1.6, 0, 0.15), 0.3)
	P.spawn("chaqueta", self, Vector3(-1.45, 1.75, 0.1), PI * 0.5)
	P.spawn("casco", self, Vector3(-1.45, 0.0, 0.35), 0.4)
	P.spawn("caja_conexion", self, Vector3(1.0, 2.1, 0.06), 0.0)
	# ampolleta enjaulada que se mece: sus sombras mueven las fichas
	lamp_node = Node3D.new()
	lamp_node.position = Vector3(0.15, 3.3, 0.7)
	add_child(lamp_node)
	var cable := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.9
	cable.mesh = cm
	cable.material_override = P.mats["M_rubber"]
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cable.position = Vector3(0, -0.45, 0)
	lamp_node.add_child(cable)
	var bulb: Node3D = P.spawn("luz_antigua", lamp_node, Vector3(0, -0.9, 0), 0.0)
	for mi in [bulb] + bulb.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 2.2
	lamp.omni_range = 6.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, -1.0, 0)
	lamp_node.add_child(lamp)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.5, 0.6, 0.7)
	fill.light_energy = 0.15
	fill.omni_range = 8.0
	fill.position = Vector3(-2, 1.5, 3)
	add_child(fill)
	# polvo en el aire
	var dust: GPUParticles3D = w.level.base.dust_node(Vector3(2.5, 1.5, 1.5), 120)
	add_child(dust)
	dust.position = Vector3(0, 1.5, 1.2)
	cam = Camera3D.new()
	cam.fov = 50
	cam.position = Vector3(0, 1.45, 2.6)
	add_child(cam)
	cam.look_at(global_position + Vector3(0, 1.45, 0))
	_anchors()
	_make_ui()
	_refresh()


func _paint(text: String, pos: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font_sten
	l.font_size = size
	l.pixel_size = 0.0012
	l.modulate = col
	l.shaded = true
	l.position = pos
	add_child(l)
	return l


func _tag(hook: Vector3, text: String, mat: Material, a: float) -> Node3D:
	## ficha de bronce troquelada colgando de su gancho
	var peg := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.006
	pm.bottom_radius = 0.006
	pm.height = 0.05
	peg.mesh = pm
	peg.material_override = P.mats["M_steel"]
	peg.rotation.x = PI * 0.5
	peg.position = hook + Vector3(0, 0, 0.01)
	add_child(peg)
	var pivot := Node3D.new()
	pivot.position = hook + Vector3(0, 0, 0.03)
	add_child(pivot)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.075
	dm.bottom_radius = 0.075
	dm.height = 0.006
	dm.radial_segments = 28
	disc.mesh = dm
	disc.material_override = mat
	disc.rotation.x = PI * 0.5
	disc.position = Vector3(0, -0.09, 0)
	pivot.add_child(disc)
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.009
	rm.outer_radius = 0.014
	ring.mesh = rm
	ring.material_override = P.mats["M_steel"]
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0, -0.006, 0)
	pivot.add_child(ring)
	var l := Label3D.new()
	l.text = text
	l.font = font_sten
	l.font_size = 40
	l.pixel_size = 0.0011
	l.modulate = Color(0.09, 0.11, 0.11, a)
	l.shaded = true
	l.position = Vector3(0, -0.095, 0.004)
	l.name = "Texto"
	pivot.add_child(l)
	return pivot


func _refresh() -> void:
	for i in tags.size():
		var n: Node3D = tags[i]["node"]
		var l: Label3D = n.get_node("Texto")
		l.modulate = Color(0.02, 0.03, 0.03) if i == sel else Color(0.12, 0.14, 0.15, 0.9)
		var disc: MeshInstance3D = n.get_child(0)
		var m: StandardMaterial3D = disc.material_override
		m.emission_enabled = true
		m.emission = Color(1.0, 0.75, 0.4)
		m.emission_energy_multiplier = 0.25 if i == sel else 0.0
	clip_label.text = "AJUSTES DEL EQUIPO\nRevisión de lámpara, radio y volumen"
	if ui_c != null:
		ui_c.queue_redraw()


func key(k: int) -> void:
	if busy:
		return
	if settings_open:
		if k in [KEY_W, KEY_UP]:
			set_sel = posmod(set_sel - 1, 4)
		elif k in [KEY_S, KEY_DOWN]:
			set_sel = posmod(set_sel + 1, 4)
		elif k in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
			var step := -0.1 if k in [KEY_A, KEY_LEFT] else 0.1
			if set_sel == 0:
				world.vol_music = clampf(snappedf(world.vol_music + step, 0.1), 0.0, 1.0)
			elif set_sel == 1:
				world.vol_sfx = clampf(snappedf(world.vol_sfx + step, 0.1), 0.0, 1.0)
			elif set_sel == 2:
				world.fullscreen = not world.fullscreen
			world._apply_settings()
		elif k in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
			if set_sel == 3 or k == KEY_ESCAPE:
				settings_open = false
				_cam_to(Vector3(0, 1.45, 2.6), Vector3(0, 1.45, 0))
			elif set_sel == 2:
				world.fullscreen = not world.fullscreen
				world._apply_settings()
		world.play("taza", -18.0, 2.2)
		_refresh()
		return
	if k in [KEY_W, KEY_UP]:
		sel = posmod(sel - 1, tags.size())
		_select_fx()
	elif k in [KEY_S, KEY_DOWN]:
		sel = posmod(sel + 1, tags.size())
		_select_fx()
	elif k in [KEY_E, KEY_ENTER, KEY_SPACE]:
		_activate()
	_refresh()


func pointer(pos: Vector2, click: bool) -> void:
	## el mouse elige la ficha mas cercana en pantalla
	if busy:
		return
	if settings_open:
		_settings_pointer(pos, click)
		return
	# primero la lista legible; si no, la ficha mas cercana en pantalla
	for i in OPT_LABELS.size():
		if _opt_rect(i).has_point(pos):
			if i != sel:
				sel = i
				_select_fx()
				_refresh()
			if click:
				_activate()
			return
	var best := -1
	var bd := 60.0
	for i in tags.size():
		var sp := cam.unproject_position((tags[i]["node"] as Node3D).global_position + Vector3(0, -0.09, 0))
		var dd := sp.distance_to(pos)
		if dd < bd:
			bd = dd
			best = i
	if best >= 0 and best != sel:
		sel = best
		_select_fx()
		_refresh()
	if click and best >= 0:
		_activate()


func _select_fx() -> void:
	world.play("taza", -14.0, 2.6 + randf() * 0.3)
	var n: Node3D = tags[sel]["node"]
	for s in swing:
		if s[0] == n:
			s[2] = 0.25


func _activate() -> void:
	var action: String = tags[sel]["action"]
	match action:
		"start":
			busy = true
			confirm_t = 0.0
			var n: Node3D = tags[sel]["node"]
			var target := board_pos + Vector3(0.2 + 1 * 0.27, 0.2 - 2 * 0.27, 0.06)
			world.play("taza", -8.0, 1.9)
			var tw := create_tween()
			tw.tween_property(n, "position", n.position + Vector3(0, 0.06, 0.12), 0.35).set_trans(Tween.TRANS_SINE)
			tw.tween_property(n, "position", target + Vector3(0, 0.06, 0.12), 0.9).set_trans(Tween.TRANS_SINE)
			tw.tween_property(n, "position", target, 0.3).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func():
				world.play("taza", -6.0, 1.7)
				for s in swing:
					if s[0] == n:
						s[2] = 0.35)
			tw.parallel().tween_property(cam, "fov", 38.0, 1.6)
			tw.tween_interval(0.8)
			tw.tween_callback(func(): lamp.light_energy = 0.0)
			tw.tween_interval(0.15)
			tw.tween_callback(func(): lamp.light_energy = 2.2)
			tw.tween_interval(0.1)
			tw.tween_callback(func():
				lamp.light_energy = 0.0
				world.play("interruptor", -6.0, 0.7))
			tw.tween_interval(0.9)
			tw.tween_callback(func(): world.menu_done())
		"settings":
			settings_open = true
			set_sel = 0
			world.play("papel", -8.0)
			_cam_to(Vector3(1.75, 1.25, 1.05), Vector3(1.78, 1.22, 0))
		"quit":
			busy = true
			world.play("taza", -8.0, 1.5)
			var tw2 := create_tween()
			tw2.tween_callback(func(): lamp.light_energy = 0.0).set_delay(0.3)
			tw2.tween_interval(0.5)
			tw2.tween_callback(func(): world.get_tree().quit())


func _cam_to(pos: Vector3, look: Vector3) -> void:
	var start := cam.transform
	var tmp := Node3D.new()
	add_child(tmp)
	tmp.position = pos
	tmp.look_at(global_position + look)
	var goal := tmp.transform
	tmp.queue_free()
	var tw := create_tween()
	tw.tween_method(func(f: float): cam.transform = start.interpolate_with(goal, f), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)


func _process(d: float) -> void:
	t += d
	if confirm_t >= 0.0:
		confirm_t += d
	if ui_c != null:
		ui_c.queue_redraw()
	# la ampolleta se mece y titila apenas
	lamp_node.rotation.z = sin(t * 0.9) * 0.05
	lamp_node.rotation.x = sin(t * 0.63) * 0.03
	if not busy:
		lamp.light_energy = 2.2 * (0.96 + 0.04 * sin(t * 13.0)) * (0.4 if fmod(t, 9.0) > 8.85 else 1.0)
	for s in swing:
		s[2] = move_toward(float(s[2]), 0.02, d * 0.12)
		(s[0] as Node3D).rotation.z = sin(t * 2.3 + float(s[1])) * float(s[2])
	# respiracion de camara (como sostenida a mano)
	if not settings_open:
		cam.h_offset = sin(t * 0.31) * 0.01
		cam.v_offset = sin(t * 0.47) * 0.008


# ------------------------------------------------------------------ fijaciones fisicas del tablero y del portapapeles
func _anchors() -> void:
	# cuatro pernos de expansion con golilla en las esquinas del marco y dos escuadras superiores
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p: Vector3 = board_pos + Vector3(sx * 0.95, sy * 0.52, 0.03)
			var wsh := MeshInstance3D.new()
			var wm := CylinderMesh.new()
			wm.top_radius = 0.024
			wm.bottom_radius = 0.024
			wm.height = 0.008
			wsh.mesh = wm
			wsh.material_override = P.mats["M_steel"]
			wsh.rotation.x = PI * 0.5
			wsh.position = p
			add_child(wsh)
			var nut := MeshInstance3D.new()
			var nm := CylinderMesh.new()
			nm.top_radius = 0.013
			nm.bottom_radius = 0.013
			nm.height = 0.018
			nm.radial_segments = 6
			nut.mesh = nm
			nut.material_override = P.mats["M_steel_dark"]
			nut.rotation.x = PI * 0.5
			nut.position = p + Vector3(0, 0, 0.01)
			add_child(nut)
		var br := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.05, 0.12, 0.06)
		br.mesh = bb
		br.material_override = P.mats["M_steel_dark"]
		br.position = board_pos + Vector3(sx * 0.75, 0.6, 0.0)
		add_child(br)
	# clavo en el muro del que cuelga el portapapeles por el ojal de su pinza
	var nail := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.005
	cm.bottom_radius = 0.005
	cm.height = 0.06
	nail.mesh = cm
	nail.material_override = P.mats["M_steel"]
	nail.rotation.x = PI * 0.5
	nail.position = Vector3(1.45, 1.6, 0.04)
	add_child(nail)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.01
	hm.bottom_radius = 0.01
	hm.height = 0.005
	head.mesh = hm
	head.material_override = P.mats["M_steel"]
	head.rotation.x = PI * 0.5
	head.position = Vector3(1.45, 1.6, 0.07)
	add_child(head)
	var eye := MeshInstance3D.new()
	var em := TorusMesh.new()
	em.inner_radius = 0.009
	em.outer_radius = 0.016
	eye.mesh = em
	eye.material_override = P.mats["M_steel"]
	eye.rotation.x = PI * 0.5
	eye.position = Vector3(1.45, 1.585, 0.05)
	add_child(eye)


# ------------------------------------------------------------------ interfaz 2D legible sobre la escena (opciones y ajustes)
const OPT_LABELS := ["Bajar a la mina", "Ajustes", "Salir"]
const OPT_HINTS := ["Descuelga tu ficha R-07 y cuelgala en el interior", "Volumen y pantalla", "Cerrar el juego"]
var ui_layer: CanvasLayer
var ui_c: Control
var confirm_t := -1.0


func _make_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 3
	add_child(ui_layer)
	ui_c = Control.new()
	ui_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_c.draw.connect(_draw_ui)
	ui_layer.add_child(ui_c)


func _opt_rect(i: int) -> Rect2:
	return Rect2(40, 318 + i * 34, 250, 30)


func _set_rect(i: int) -> Rect2:
	return Rect2(486, 150 + i * 46, 330, 40)


func _draw_ui() -> void:
	var u = world.ui
	var c := ui_c
	var W := 854.0
	var H := 480.0
	var amber := Color(0.68, 0.83, 0.87)
	# vineta inferior para que el texto se lea sobre el muro
	for k in 12:
		c.draw_rect(Rect2(0, H - 190 + k * 16, W, 16), Color(0, 0, 0, 0.04 * k))
	if not settings_open:
		u._txt(c, u.f_cond, Vector2(40, 304), "TURNO C · CONTROL DE FICHAS", 10, Color(0.85, 0.82, 0.75, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		for i in OPT_LABELS.size():
			var r := _opt_rect(i)
			var on := i == sel
			if on:
				c.draw_rect(r, Color(0.0, 0.0, 0.0, 0.45))
				c.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), amber)
				if confirm_t >= 0.0 and fmod(confirm_t, 0.2) < 0.1:
					c.draw_rect(r, Color(amber, 0.18))
			var col := Color(0.98, 0.96, 0.92) if on else Color(0.82, 0.8, 0.75, 0.8)
			u._txt(c, u.f_body, r.position + Vector2(14, 21), OPT_LABELS[i], 17, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		u._txt(c, u.f_body, Vector2(40, 428), OPT_HINTS[sel] if confirm_t < 0.0 else "Colgando la ficha R-07…", 12, Color(0.85, 0.82, 0.76, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		var x := 40.0
		for pair in [["W S", "ELEGIR"], ["E", "CONFIRMAR"], ["MOUSE", "SEÑALAR Y CLIC"]]:
			x += u._key(c, Vector2(x, 446), pair[0], 0.9) + 5
			u._txt(c, u.f_cond, Vector2(x, 458), pair[1], 10, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			x += u._tw(u.f_cond, pair[1], 10) + 16
	else:
		var panel := Rect2(470, 104, 362, 290)
		c.draw_rect(panel, Color(0.04, 0.04, 0.035, 0.82))
		c.draw_rect(Rect2(panel.position, Vector2(panel.size.x, 2)), amber)
		u._txt(c, u.f_body, panel.position + Vector2(16, 30), "Ajustes", 20, Color(0.97, 0.95, 0.9))
		var rows := ["Música", "Sonidos", "Pantalla completa", "Volver al tablero"]
		for i in rows.size():
			var r := _set_rect(i)
			var on := i == set_sel
			if on:
				c.draw_rect(r, Color(1, 1, 1, 0.06))
				c.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), amber)
			var col := Color(0.97, 0.95, 0.9) if on else Color(0.8, 0.78, 0.73, 0.85)
			u._txt(c, u.f_body, r.position + Vector2(14, 26), rows[i], 15, col)
			if i < 2:
				var v: float = world.vol_music if i == 0 else world.vol_sfx
				var bar := Rect2(r.position.x + 150, r.position.y + 18, 130, 6)
				c.draw_rect(bar, Color(1, 1, 1, 0.12))
				c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * v, bar.size.y)), Color(amber, 0.95 if on else 0.7))
				c.draw_circle(bar.position + Vector2(bar.size.x * v, 3), 6, Color(0.97, 0.95, 0.9) if on else Color(0.75, 0.73, 0.7))
				u._txt(c, u.f_mono, Vector2(bar.end.x + 12, r.position.y + 26), "%d" % roundi(v * 100.0), 13, col)
			elif i == 2:
				var sw := Rect2(r.position.x + 150, r.position.y + 10, 46, 22)
				c.draw_rect(sw, Color(1, 1, 1, 0.12))
				var on_fs: bool = world.fullscreen
				c.draw_rect(Rect2(sw.position + Vector2(24 if on_fs else 2, 2), Vector2(20, 18)), amber if on_fs else Color(0.6, 0.58, 0.55))
				u._txt(c, u.f_body, Vector2(sw.end.x + 12, r.position.y + 26), "Sí" if on_fs else "No", 14, col)
		var x2 := panel.position.x + 16
		for pair in [["W S", "ELEGIR"], ["A D", "AJUSTAR"], ["ESC", "VOLVER"]]:
			x2 += u._key(c, Vector2(x2, panel.end.y - 30), pair[0], 0.9) + 5
			u._txt(c, u.f_cond, Vector2(x2, panel.end.y - 18), pair[1], 10, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			x2 += u._tw(u.f_cond, pair[1], 10) + 16


## mouse en ajustes: pasar por encima elige la fila, clic en una barra fija el valor, clic en el interruptor lo cambia
func _settings_pointer(pos: Vector2, click: bool) -> void:
	for i in 4:
		var r := _set_rect(i)
		if r.has_point(pos):
			if set_sel != i:
				set_sel = i
				world.play("taza", -18.0, 2.4)
			if click:
				if i < 2:
					var bar := Rect2(r.position.x + 150, r.position.y + 10, 130, 22)
					if bar.grow(6).has_point(pos):
						var v := clampf(snappedf((pos.x - bar.position.x) / bar.size.x, 0.05), 0.0, 1.0)
						if i == 0:
							world.vol_music = v
						else:
							world.vol_sfx = v
						world._apply_settings()
				elif i == 2:
					world.fullscreen = not world.fullscreen
					world._apply_settings()
				else:
					key(KEY_ESCAPE)
			_refresh()
			return
