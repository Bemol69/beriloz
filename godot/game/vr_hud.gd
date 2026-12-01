extends Node3D
## (01-12) HUD de gases en la visera del casco (solo VR). En el PC el analizador es un equipo de metal dibujado
## en la esquina; con casco esa esquina queda fuera de la vista y la pantallita no se lee. Aqui el mismo
## analizador se proyecta como un HUD holografico transparente, a la izquierda y un poco bajo la mirada:
##  - anillo de O2 segmentado (16-22 %VOL) con la marca de alarma en 19,5 %, cifra grande y tendencia;
##  - CO, H2S y EX con su valor, una barra con el umbral A1 y la curva del ultimo medio minuto;
##  - franja de estado: AIRE RESPIRABLE o la alarma en rojo berilo, que parpadea.
## Sigue la cabeza con un leve retraso (no marea), se ve tenue en la periferia y se vuelve nitido cuando uno
## lo mira o cuando hay alarma. Cerca del monstruo la proyeccion falla (glitch), igual que el equipo real.

const VPW := 960
const VPH := 400
const QW := 0.38                       # ancho en metros (~24 grados a 0,9 m)
const DIST := 0.9
const YAW := 0.56                      # ~32 grados a la izquierda: no choca con la tarjeta del tutorial
const PITCH := 0.0                     # a la altura de los ojos (la tarjeta del tutorial va mas abajo)
const INK := Color(0.88, 0.92, 0.93)
const DIM := Color(0.58, 0.66, 0.69)
const ACC := Color(0.66, 0.8, 0.85)
const RED := Color(1.0, 0.3, 0.24)
const ALARM_TXT := {"O2": "OXÍGENO BAJO", "CO": "MONÓXIDO DE CARBONO", "H2S": "ÁCIDO SULFHÍDRICO", "EX": "GAS EXPLOSIVO"}
const SIDE_CH := [["co", "CO", "ppm", 60.0, 25.0], ["h2s", "H₂S", "ppm", 20.0, 10.0], ["ex", "EX", "%LIE", 25.0, 10.0]]

var vr
var world
var ui
var vp: SubViewport
var cv: Control
var quad: MeshInstance3D
var mat: StandardMaterial3D
var f_mono: Font
var f_cond: Font
var f_title: Font
var dir := Vector3.ZERO                # direccion del HUD desde la cabeza (mundo), con retraso
var show_k := 0.0                      # aparece / desaparece
var look_k := 0.0                      # 0 en la periferia, 1 cuando se lo mira
var t := 0.0
var boot_t := 0.0                      # animacion de encendido la primera vez
var redraw_t := 0.0
var o2_disp := 20.9                    # la cifra grande se acerca al valor real (sin saltos)
var shown_ever := false
var visible_now := false


func setup(v) -> void:
	vr = v
	world = v.world
	ui = world.ui
	name = "HudGasesVR"
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_mono = ui.f_mono
	f_cond = ui.f_cond
	f_title = load("res://fonts/Barlow-Bold.ttf")
	vp = SubViewport.new()
	vp.size = Vector2i(VPW, VPH)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	cv = Control.new()
	cv.size = Vector2(VPW, VPH)
	cv.draw.connect(_draw_hud)
	vp.add_child(cv)
	quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(QW, QW * VPH / VPW)
	quad.mesh = q
	mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_texture = vp.get_texture()
	mat.no_depth_test = true
	mat.render_priority = 25              # sobre el panel de avisos (20), bajo el tutorial (30)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.top_level = true
	quad.visible = false
	add_child(quad)


## Se ve con el analizador armado, jugando y sin un menu encima (las mismas reglas que en el PC).
func wanted() -> bool:
	return world.mode == "play" and not world.dead and ui.crosshair and ui.an_l.text != "" \
			and world.ui_mode in ["", "dialog", "search"]


func _process(d: float) -> void:
	if world == null or vr.hmd_paused:
		return
	t += d
	var want := wanted()
	show_k = move_toward(show_k, 1.0 if want else 0.0, d * (2.2 if want else 4.0))
	visible_now = show_k > 0.01
	quad.visible = visible_now
	if not visible_now:
		return
	if want and not shown_ever:
		shown_ever = true
		boot_t = 0.0
	boot_t += d
	o2_disp = lerpf(o2_disp, float(world.gas["o2"]), 1.0 - exp(-d * 6.0))
	_place(d)
	redraw_t -= d
	if redraw_t <= 0.0:
		redraw_t = 1.0 / 30.0             # 30 cuadros por segundo bastan para cifras y curvas
		cv.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Anclado al cuerpo, no a la cabeza: el HUD queda quieto mientras la cabeza se mueve dentro de una zona muerta
## (asi se puede girar la cabeza para mirarlo, como los menus del Quest) y la sigue con suavidad cuando uno se
## da vuelta. El giro con el stick mueve el cuerpo, y el HUD va con el. La altura sigue a medias la mirada.
var anchor_yaw := 0.0                  # hacia donde "mira" el HUD, relativo al cuerpo (rad)
var anchor_pitch := 0.0
var _anchored := false
const DEAD_YAW := 0.7                  # ~40 grados: girar la cabeza hacia el HUD (32) no lo mueve
const DEAD_PITCH := 0.4


func _place(d: float) -> void:
	var h: Transform3D = vr.cam.global_transform
	var f := (-h.basis.z).normalized()
	var body: Basis = vr.player.global_basis
	var lf: Vector3 = body.inverse() * f
	var head_yaw := atan2(-lf.x, -lf.z)
	var head_pitch := asin(clampf(lf.y, -1.0, 1.0))
	if not _anchored:
		_anchored = true
		anchor_yaw = head_yaw
		anchor_pitch = clampf(head_pitch, -0.5, 0.35)
	var dy := wrapf(head_yaw - anchor_yaw, -PI, PI)
	if absf(dy) > DEAD_YAW:
		anchor_yaw = wrapf(anchor_yaw + (dy - signf(dy) * DEAD_YAW) * (1.0 - exp(-d * 6.0)), -PI, PI)
	var dp := clampf(head_pitch, -0.7, 0.5) - anchor_pitch
	if absf(dp) > DEAD_PITCH:
		anchor_pitch += (dp - signf(dp) * DEAD_PITCH) * (1.0 - exp(-d * 5.0))
	var yaw := anchor_yaw + YAW
	var pitch := anchor_pitch + PITCH
	var ld := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	dir = (body * ld).normalized()
	var pos: Vector3 = h.origin + dir * DIST
	quad.global_transform = Transform3D(Basis.looking_at(dir), pos)
	var e := 1.0 - pow(1.0 - show_k, 3.0)
	quad.scale = Vector3(1.0, lerpf(0.04, 1.0, smoothstep(0.0, 0.35, boot_t)), 1.0)
	# tenue en la periferia, nitido al mirarlo o con alarma
	var look := f.angle_to(dir) < 0.32
	look_k = move_toward(look_k, 1.0 if look else 0.0, d * 3.0)
	var alarm: bool = world.gas_alarm != ""
	var a := lerpf(0.55, 1.0, maxf(look_k, 1.0 if alarm else 0.0))
	mat.albedo_color = Color(1, 1, 1, e * a)


# ------------------------------------------------------------------ dibujo
func _draw_hud() -> void:
	var c := cv
	var alarm: String = world.gas_alarm
	var glitch: float = world.gas_glitch
	var boot := smoothstep(0.0, 0.9, boot_t)
	var gx := 0.0
	if glitch > 0.1 and randf() < glitch * 0.4:
		gx = randf_range(-14.0, 14.0) * glitch          # la proyeccion se corre de a tirones
	c.draw_set_transform(Vector2(gx, 0))
	var r := Rect2(10, 10, VPW - 20, VPH - 20)
	# vidrio casi invisible con un degradado y esquinas de mira
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.035, 0.34)
	sb.set_corner_radius_all(22)
	sb.border_color = Color(ACC, 0.12)
	sb.set_border_width_all(1)
	c.draw_style_box(sb, r)
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(1, 1, 1, 0.025)
	hi.corner_radius_top_left = 22
	hi.corner_radius_top_right = 22
	c.draw_style_box(hi, Rect2(r.position, Vector2(r.size.x, 56)))
	var bc := Color(RED, 0.9) if alarm != "" and fmod(t, 0.5) < 0.25 else Color(INK, 0.75)
	for k in 4:
		var px := r.position.x if k % 2 == 0 else r.end.x
		var py := r.position.y if k < 2 else r.end.y
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sy := 1.0 if k < 2 else -1.0
		c.draw_line(Vector2(px, py + sy * 4), Vector2(px + sx * 46 * boot, py + sy * 4), bc, 3.0)
		c.draw_line(Vector2(px + sx * 4, py), Vector2(px + sx * 4, py + sy * 46 * boot), bc, 3.0)
	# cabecera
	var beat := fmod(t, 2.0) < 0.12
	c.draw_circle(Vector2(44, 44), 7.0, Color(ACC, 0.95) if beat and alarm == "" else Color(ACC, 0.3))
	if beat and alarm == "":
		c.draw_circle(Vector2(44, 44), 14.0, Color(ACC, 0.18))
	c.draw_string(f_cond, Vector2(62, 53), "ANALIZADOR 4 GASES", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(DIM, 0.95 * boot))
	c.draw_string(f_cond, Vector2(VPW - 320, 53), "VISOR  ·  MIDIENDO" if alarm == "" else "VISOR  ·  ALARMA", HORIZONTAL_ALIGNMENT_RIGHT, 220, 24, Color(DIM, 0.8 * boot) if alarm == "" else Color(RED, 0.95))
	_battery(c, Vector2(VPW - 86, 34))
	c.draw_line(Vector2(36, 70), Vector2(36 + (VPW - 72) * boot, 70), Color(INK, 0.12), 1.0)
	_draw_o2(c, Vector2(186, 196), boot)
	var x0 := 372.0
	for i in SIDE_CH.size():
		_draw_side(c, Rect2(x0, 84 + i * 76, VPW - x0 - 36, 70), SIDE_CH[i], glitch, boot)
	_draw_status(c, Rect2(36, VPH - 72, VPW - 72, 40), alarm)
	# lineas de barrido del holograma y un brillo que pasa cada tanto
	for yy in range(14, VPH - 14, 4):
		c.draw_line(Vector2(14, yy), Vector2(VPW - 14, yy), Color(0, 0, 0, 0.07))
	var sw := fmod(t, 7.0) / 1.2
	if sw < 1.0:
		var sx2 := lerpf(-120.0, VPW + 40.0, sw)
		c.draw_colored_polygon(PackedVector2Array([Vector2(sx2, 14), Vector2(sx2 + 60, 14), Vector2(sx2 - 20, VPH - 14), Vector2(sx2 - 80, VPH - 14)]), Color(1, 1, 1, 0.025))
	if glitch > 0.05:
		for k2 in int(glitch * 8):
			var gy := randf_range(14, VPH - 14)
			c.draw_rect(Rect2(14, gy, VPW - 28, randf_range(2, 7)), Color(INK if randf() < 0.6 else RED, randf() * 0.3 * glitch))
	c.draw_set_transform(Vector2.ZERO)


func _battery(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p, Vector2(42, 20)), Color(DIM, 0.8), false, 2.0)
	c.draw_rect(Rect2(p + Vector2(42, 6), Vector2(4, 8)), Color(DIM, 0.8))
	for k in 3:
		c.draw_rect(Rect2(p + Vector2(4 + k * 12.5, 4), Vector2(9.5, 12)), Color(DIM, 0.8))


func _draw_o2(c: CanvasItem, ctr: Vector2, boot: float) -> void:
	var v := o2_disp
	var bad: int = ui._gas_bad("o2", float(world.gas["o2"]))
	var lo := 16.0
	var hi := 22.0
	var a0 := deg_to_rad(135.0)
	var span := deg_to_rad(270.0)
	var segs := 44
	var rad := 104.0
	var fill := clampf((v - lo) / (hi - lo), 0.0, 1.0) * boot
	var blink := bad > 0 and fmod(t, 0.6) < 0.3
	var on_col := RED if bad > 0 else INK
	for k in segs:
		var f0 := float(k) / segs
		var aa := a0 + span * f0
		var ab := a0 + span * (f0 + 0.7 / segs)
		var lit := f0 < fill
		var col := Color(on_col, 0.92 if lit else 0.1)
		if lit and blink:
			col = Color(RED, 0.5)
		c.draw_arc(ctr, rad, aa, ab, 4, col, 13.0)
	# anillo fino interior y marcas de escala
	c.draw_arc(ctr, rad - 18, a0, a0 + span * boot, 64, Color(INK, 0.16), 1.5)
	for mk: float in [16.0, 18.0, 20.0, 22.0]:
		var am := a0 + span * (mk - lo) / (hi - lo)
		var dv := Vector2(cos(am), sin(am))
		c.draw_line(ctr + dv * (rad - 26), ctr + dv * (rad - 18), Color(INK, 0.4), 2.0)
		if mk == 16.0 or mk == 22.0:
			continue                       # los extremos sin cifra: chocarian con la unidad
		c.draw_string(f_cond, ctr + dv * (rad - 44) + Vector2(-12, 8), "%d" % int(mk), HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color(DIM, 0.75))
	# umbral de alarma A1 (19,5 %): muesca roja por fuera del anillo
	var at := a0 + span * (19.5 - lo) / (hi - lo)
	var dt := Vector2(cos(at), sin(at))
	c.draw_line(ctr + dt * (rad + 10), ctr + dt * (rad + 26), Color(RED, 0.9), 4.0)
	# cifra grande, unidad y tendencia
	var txt := "%4.1f" % v
	var tw := f_mono.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	c.draw_string(f_mono, ctr + Vector2(-tw * 0.5, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(on_col, 0.98 if not blink else 0.6))
	c.draw_string(f_cond, ctr + Vector2(-70, 50), "% VOL  O₂", HORIZONTAL_ALIGNMENT_CENTER, 140, 25, Color(DIM, 0.95))
	var h: Array = ui.gas_hist["o2"]
	if h.size() > 12:
		var dv2: float = float(h[h.size() - 1]) - float(h[h.size() - 12])
		var up := dv2 > 0.05
		var down := dv2 < -0.05
		if up or down:
			var p := ctr + Vector2(0, -52)
			var s := -1.0 if up else 1.0
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -s * 5), p + Vector2(9, -s * 5), p + Vector2(0, s * 8)]), Color(RED if down else ACC, 0.85))


func _draw_side(c: CanvasItem, r: Rect2, ch: Array, glitch: float, boot: float) -> void:
	var key: String = ch[0]
	var v: float = float(world.gas[key])
	var hi: float = ch[3]
	var a1: float = ch[4]
	var bad: int = ui._gas_bad(key, v)
	var blink := bad > 0 and fmod(t, 0.6) < 0.3
	var col := RED if bad > 0 else INK
	if blink:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(RED, 0.16)
		sb.set_corner_radius_all(8)
		c.draw_style_box(sb, r.grow(2))
	c.draw_string(f_cond, r.position + Vector2(10, 34), String(ch[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(col, 0.95))
	c.draw_string(f_cond, r.position + Vector2(10, 60), String(ch[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(DIM, 0.7))
	var txt := "%3d" % int(round(v))
	if key == "ex" and glitch > 0.2 and randf() < glitch * 0.5:
		txt = ["-.-", "8.8.", "ERR", "???"][randi() % 4]
	var tw := f_mono.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	c.draw_string(f_mono, Vector2(r.end.x - 12 - tw, r.position.y + 44), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(col, 0.98))
	# curva del ultimo medio minuto sobre una barra con el umbral A1
	var gx := r.position.x + 96
	var gw := r.size.x - 96 - 130
	var gy := r.position.y + 14
	var gh := 30.0
	var h: Array = ui.gas_hist[key]
	if h.size() > 1:
		var n := mini(h.size(), 120)
		var pts := PackedVector2Array()
		for k in n:
			var vv: float = h[h.size() - n + k]
			pts.append(Vector2(gx + gw * k / 119.0 * boot, gy + gh - gh * clampf(vv / hi, 0.0, 1.0)))
		if pts.size() > 1:
			c.draw_polyline(pts, Color(col, 0.6), 2.0, true)
	var ty := gy + gh - gh * clampf(a1 / hi, 0.0, 1.0)
	for xx in range(0, int(gw), 10):
		c.draw_line(Vector2(gx + xx, ty), Vector2(gx + xx + 4, ty), Color(RED, 0.4), 1.5)
	var by := gy + gh + 12
	c.draw_rect(Rect2(gx, by, gw, 4), Color(INK, 0.1))
	c.draw_rect(Rect2(gx, by, gw * clampf(v / hi, 0.0, 1.0) * boot, 4), Color(col, 0.85))
	c.draw_rect(Rect2(gx + gw * clampf(a1 / hi, 0.0, 1.0) - 1, by - 4, 2, 12), Color(RED, 0.8))
	c.draw_line(Vector2(r.position.x + 6, r.end.y + 2), Vector2(r.end.x - 6, r.end.y + 2), Color(INK, 0.06), 1.0)


func _draw_status(c: CanvasItem, r: Rect2, alarm: String) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	if alarm != "":
		var on := fmod(t, 0.5) < 0.3
		sb.bg_color = Color(RED, 0.32 if on else 0.14)
		c.draw_style_box(sb, r)
		var p := r.position + Vector2(26, r.size.y * 0.5)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -13), p + Vector2(13, 11), p + Vector2(-13, 11)]), Color(INK, 0.95))
		c.draw_rect(Rect2(p + Vector2(-1.5, -5), Vector2(3, 9)), Color(RED, 1.0))
		c.draw_string(f_title, r.position + Vector2(54, 30), "ALARMA %s  ·  %s" % [alarm.substr(0, 2), String(ALARM_TXT.get(alarm.substr(3), alarm.substr(3)))], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 70, 27, Color(INK, 1.0))
	else:
		sb.bg_color = Color(ACC, 0.07)
		c.draw_style_box(sb, r)
		c.draw_circle(r.position + Vector2(24, r.size.y * 0.5), 6.0, Color(ACC, 0.8))
		c.draw_string(f_cond, r.position + Vector2(44, 29), "AIRE RESPIRABLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(ACC, 0.9))
		c.draw_string(f_cond, Vector2(r.end.x - 260, r.position.y + 29), "BUMP 22/11  ·  OK", HORIZONTAL_ALIGNMENT_RIGHT, 244, 22, Color(DIM, 0.7))
