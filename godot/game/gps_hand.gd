extends Node3D
class_name GpsHand
## (23-11) GPS de mano SB-NAV 4 en primera persona. M lo saca o lo guarda; se puede caminar con el en la mano.
## Clic derecho (mantenido) lo acerca a la cara para leerlo. La pantalla es una textura viva (SubViewport):
## plano del nivel que gira con el rumbo (rumbo arriba), rastro de migas, brujula, cota, hora, senal de la red
## mesh y bateria, y abajo SALUD / HAMBRE / SED. La pantalla tiene luz propia: en la oscuridad ilumina la mano
## y lo que esta a un metro. Cerca del monstruo o de la galeria 7 la senal se pierde y la imagen se ensucia.

var world
var cam: Camera3D
var model: Node3D
var out := false
var k := 0.0                         # 0 guardado .. 1 en la mano
var near_k := 0.0                    # 0 a la altura del pecho .. 1 frente a la cara
var vp: SubViewport
var scr: Control
var lcd: StandardMaterial3D
var glow: OmniLight3D
var led: StandardMaterial3D
var sway := Vector2.ZERO
var last_yaw := 0.0
var last_pitch := 0.0
var bob_t := 0.0
var step_rate := 0.0
var bob_amp := 0.0
var trail: Array[Vector2] = []       # migas (x, z) cada 1,5 m
var noise := 0.0                     # interferencia 0..1
var t := 0.0
var batt := 0.78
var force_near := false              # pruebas: como si mantuviera el clic derecho
var view_roll := 0.0                 # tomas grabadas con la camara acostada (clips.gd): el aparato queda derecho

const REST_P := Vector3(-0.125, -0.15, -0.33)
const NEAR_P := Vector3(-0.004, -0.052, -0.15)
const VP_SIZE := Vector2i(480, 580)  # 48 x 58 mm a 10 px/mm
# (01-12) Quest 3: el aparato va tomado en la mano izquierda (pose "grip": -Z sale por el puno, -Y hacia los
# nudillos, +Y hacia uno). Sale por arriba del puno con la pantalla hacia la cara; se lee acercando la mano, como uno real.
const VR_BASIS := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
var vr_hand: Node3D = null
var vr_right := false                  # modo una mano: el GPS va en el mando derecho
var vr_xf := Transform3D(VR_BASIS, Vector3(0, 0.0, -0.07))
var vr_yaw := 0.0                    # rumbo del aparato (no de la cabeza): girar el mando gira el plano
var vr_zoom := 1.0                   # acercarlo a la cara agranda el plano (1 .. 2,2)
var vr_dist := 0.5


func setup(w, c: Camera3D) -> void:
	world = w
	cam = c
	if w.vr != null:
		vr_hand = w.vr.ctl_l
		vr_hand.add_child(self)
	else:
		cam.add_child(self)
	model = world.level.props.spawn("gps_mano", self, Vector3.ZERO, 0.0)
	if vr_hand != null:
		# la base del aparato queda 2 cm dentro del puno, la cara un poco hacia el pulgar
		var low := 1e9
		for mi in _meshes(model):
			var box: AABB = (model.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
			low = minf(low, box.position.y)
		if low < 1e8:
			vr_xf = Transform3D(Basis(), Vector3(0, -low - 0.035, 0.0))
	for mi in _meshes(model):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).layers = 2
	# pantalla viva
	vp = SubViewport.new()
	vp.size = VP_SIZE
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	scr = Control.new()
	scr.size = Vector2(VP_SIZE)
	scr.draw.connect(_draw_screen)
	vp.add_child(scr)
	# LCD retroiluminado: sin sombreado (se ve exactamente lo dibujado; con PBR el reflejo del entorno lo
	# lavaba a gris). El brillo propio lo da la luz "glow" sobre el entorno.
	lcd = StandardMaterial3D.new()
	lcd.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lcd.albedo_texture = vp.get_texture()
	lcd.albedo_color = Color(0.92, 0.92, 0.92)
	lcd.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_slot("M_gps_lcd", lcd)
	led = StandardMaterial3D.new()
	led.albedo_color = Color(0.1, 0.5, 0.15)
	led.emission_enabled = true
	led.emission = Color(0.3, 1.0, 0.4)
	_mat_slot("M_gps_led", led)
	# luz propia de la pantalla (ambar suave): ilumina la mano, la ropa y lo que esta muy cerca
	glow = OmniLight3D.new()
	glow.light_color = Color(0.7, 0.86, 1.0)     # (24-11) retroiluminacion blanca fria
	glow.light_energy = 0.0
	glow.omni_range = 2.4
	glow.omni_attenuation = 1.6
	glow.shadow_enabled = false
	glow.light_cull_mask = 0xFFFFF & ~2        # ilumina el entorno, no el propio aparato (lo quemaba)
	glow.light_specular = 0.2
	glow.position = Vector3(0, 0.03, 0.06)
	if vr_hand != null:
		glow.light_cull_mask = 0xFFFFF & ~2 & ~4   # tampoco la mano con guante (capa 4, vr.gd): a 5 cm la dejaba celeste
	add_child(glow)
	# relleno suave solo para el aparato (la lampara del casco no lo ilumina, como a la picota)
	var fill := OmniLight3D.new()
	fill.light_cull_mask = 2
	fill.light_color = Color(1.0, 0.93, 0.82)
	fill.light_energy = 0.35
	fill.omni_range = 1.2
	fill.position = Vector3(0.15, 0.25, 0.25)
	add_child(fill)
	# (24-11) brillo de la lampara del casco sobre el metal: casi sin difuso, solo especular, desde arriba de
	# la cabeza. Sin esto el aluminio y los cantos diamantados se veian como plastico negro.
	var spec := OmniLight3D.new()
	spec.light_cull_mask = 2
	spec.light_color = Color(1.0, 0.95, 0.86)
	spec.light_energy = 0.14
	spec.light_specular = 4.5
	spec.omni_range = 1.0
	spec.position = Vector3(-0.06, 0.22, 0.32)
	add_child(spec)
	visible = false
	position = REST_P + Vector3(0, -0.45, 0.05)
	last_yaw = world.player.yaw
	last_pitch = world.player.pitch


static func _meshes(n: Node) -> Array:
	var l: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		l.append(n)                      # la pieza importada suele ser una sola malla (el nodo raiz)
	return l


func _mat_slot(key: String, m: Material) -> void:
	for mi: MeshInstance3D in _meshes(model):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm != null and sm.resource_name == key:
				mi.set_surface_override_material(i, m)


## Modo una mano: el aparato pasa al mando derecho (y vuelve al izquierdo al salir del modo).
func set_vr_side(right: bool) -> void:
	if vr_hand == null or right == vr_right:
		return
	vr_right = right
	var to: Node3D = world.vr.ctl_r if right else world.vr.ctl_l
	vr_hand = to
	reparent(to, false)


func toggle() -> void:
	out = not out
	if out:
		visible = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		world.play("gps", -10.0, 1.1)
	else:
		world.play("tecla", -16.0, 0.75)            # se apaga la pantalla y va al bolsillo (no la mochila)


func _process(d: float) -> void:
	if world == null:
		return
	t += d
	var p = world.player
	var shown: bool = out and world.ui_mode == "" and not world.dead and world.hiding == null
	k = move_toward(k, 1.0 if shown else 0.0, d / (0.42 if shown else 0.3))
	var want_near: bool = shown and (force_near or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	near_k = move_toward(near_k, 1.0 if want_near else 0.0, d / 0.28)
	if k <= 0.0 and not out:
		visible = false
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		glow.light_energy = 0.0
		return
	visible = true
	if vr_hand != null:
		# en el casco la mano real hace todo: solo aparece (crece desde el puno) y se esconde
		var kk := k * k * (3.0 - 2.0 * k)
		# la base del aparato dentro del puno (hueco medido en los huesos de la mano), la pantalla hacia la palma,
		# o sea hacia uno cuando se mira la mano
		transform = (world.vr.fist_frame(vr_right) * vr_xf).scaled_local(Vector3.ONE * maxf(0.01, kk))
		_vr_read(d)
		_tick_screen(d, p, kk)
		return
	# inercia: el aparato se atrasa un poco cuando uno gira la cabeza y se mece al caminar
	var dyaw := wrapf(p.yaw - last_yaw, -PI, PI)
	var dpit: float = p.pitch - last_pitch
	last_yaw = p.yaw
	last_pitch = p.pitch
	var ke := k * k * (3.0 - 2.0 * k)
	var ne := near_k * near_k * (3.0 - 2.0 * near_k)
	# (23-11) movimiento suave (pedido: al acercarlo y al correr se movia brusco): la inercia sigue al mouse con
	# retardo y casi no se nota de cerca; el balanceo usa un ritmo de pasos que cambia de a poco (sin saltos de
	# frecuencia) y curvas sin quiebres; de cerca el balanceo baja a un 30 %
	var sway_k := 1.0 - 0.65 * ne
	sway = sway.lerp(Vector2(clampf(dyaw * 1.6, -0.04, 0.04), clampf(dpit * 1.6, -0.035, 0.035)) * sway_k, 1.0 - exp(-d * 4.0))
	var hs: float = p.real_hs
	var fast: bool = hs > 3.0
	step_rate = lerpf(step_rate, (1.45 if fast else 0.95) if hs > 0.3 else 0.0, 1.0 - exp(-d * 2.5))
	bob_amp = lerpf(bob_amp, minf(1.0, hs / 2.0) * (1.0 - 0.7 * ne), 1.0 - exp(-d * 3.0))
	bob_t += d * TAU * maxf(step_rate, 0.25)
	var ax := 0.005 * (1.2 if fast else 1.0)
	var ay := 0.007 * (1.25 if fast else 1.0)
	var bob := Vector3(sin(bob_t) * ax * bob_amp, -(0.5 - 0.5 * cos(bob_t * 2.0)) * ay * bob_amp + sin(t * 1.3) * 0.0012 * (1.0 - 0.6 * ne), 0)
	var pos := REST_P.lerp(NEAR_P, ne) + bob + Vector3(sway.x, -sway.y, 0)
	pos.y -= (1.0 - ke) * 0.42
	pos.z += (1.0 - ke) * 0.05
	# orientacion: la pantalla mira al ojo (+Z del modelo hacia la camara), con un leve giro de muneca
	var aim := Basis.looking_at(pos.normalized(), Vector3.UP)
	var roll := lerpf(0.13, 0.03, ne) + sway.x * 1.2 + sin(bob_t) * 0.012 * bob_amp
	var want := aim * Basis(Vector3.FORWARD, roll) * Basis(Vector3.RIGHT, lerpf(-0.08, 0.0, ne) - (1.0 - ke) * 0.9)
	if view_roll != 0.0:
		var vr := Basis(Vector3.FORWARD, view_roll)
		pos = vr * pos
		want = vr * want
	# filtro final: la mano no da tirones aunque el cuadro venga con saltos
	var f := 1.0 - exp(-d * 14.0)
	position = position.lerp(pos, f)
	quaternion = quaternion.slerp(want.get_rotation_quaternion(), f)
	_tick_screen(d, p, ke)


## VR: el aparato es un objeto en la mano. Su rumbo sale de hacia donde apunta (sirve tenerlo parado frente a
## la cara o acostado con la pantalla hacia arriba): al girar el mando gira el plano, como una brujula de verdad.
## Mientras mas cerca de los ojos, mas zoom; la pantalla tambien sube un poco de brillo.
func _vr_read(d: float) -> void:
	var b := global_basis.orthonormalized()
	var f := b.y - b.z                              # parte de arriba + hacia afuera de la pantalla
	f.y = 0.0
	if f.length() > 0.05:
		var want := atan2(-f.x, -f.z)
		vr_yaw = lerp_angle(vr_yaw, want, 1.0 - exp(-d * 12.0))
	var eye: Vector3 = world.vr.cam.global_position
	vr_dist = global_position.distance_to(eye)
	var z := remap(clampf(vr_dist, 0.18, 0.45), 0.45, 0.18, 1.0, 2.2)
	vr_zoom = lerpf(vr_zoom, z, 1.0 - exp(-d * 6.0))
	near_k = clampf(remap(vr_dist, 0.45, 0.22, 0.0, 1.0), 0.0, 1.0)


## Pantalla viva, luz propia, bateria y migas (igual en el PC y en el casco).
func _tick_screen(d: float, p: Node3D, ke: float) -> void:
	# senal: interferencia cerca del monstruo
	var nz := 0.0
	var mon = world.get("monster")
	if mon != null and is_instance_valid(mon) and (mon as Node3D).is_inside_tree():
		var dm: float = (mon as Node3D).global_position.distance_to(p.global_position)
		nz = clampf((22.0 - dm) / 18.0, 0.0, 1.0)
	noise = move_toward(noise, nz, d * 0.8)
	# luz de la pantalla: sube con el aparato en la mano; parpadea con la interferencia
	var flick := 1.0 - noise * 0.5 * float(randf() < 0.25)
	glow.light_energy = ke * 0.42 * flick
	lcd.albedo_color = Color(0.92, 0.92, 0.92) * flick
	led.emission_energy_multiplier = 3.5 if fmod(t, 1.6) < 0.12 else 0.3
	batt = maxf(0.08, batt - d / 5400.0)
	# migas del recorrido
	var pp := Vector2(p.global_position.x, p.global_position.z)
	if trail.is_empty() or trail[trail.size() - 1].distance_to(pp) > 1.5:
		trail.append(pp)
		if trail.size() > 260:
			trail.pop_front()
	scr.queue_redraw()


# ------------------------------------------------------------------ PANTALLA
const AMB := Color(0.70, 0.87, 0.92)
const AMB_D := Color(0.38, 0.48, 0.51)
const BG := Color(0.03, 0.03, 0.03)
const CY := Color(0.35, 0.8, 1.0)
const RED := Color(1.0, 0.28, 0.2)


func _f(cond := true) -> Font:
	return world.ui.f_cond if cond else world.ui.f_mono


func _txt(pos: Vector2, s: String, size: int, col: Color, cond := true, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	scr.draw_string(_f(cond), pos, s, align, w, size, col)


func _draw_screen() -> void:
	var W := float(VP_SIZE.x)
	var H := float(VP_SIZE.y)
	var p = world.player
	var lv = world.level
	scr.draw_rect(Rect2(0, 0, W, H), BG)
	# ---- barra de estado: hora, red mesh, bateria
	var mins := 3 * 60 + 41 + int(world.time / 60.0)
	_txt(Vector2(14, 30), "%02d:%02d" % [(mins / 60) % 24, mins % 60], 26, AMB, false)
	var bars := 4 if noise < 0.15 else (2 if noise < 0.6 else 0)
	if world.zone == 2:
		bars = mini(bars, 1)
	for i in 4:
		var hb := 6.0 + i * 5.0
		var col := AMB if i < bars else AMB_D * Color(1, 1, 1, 0.5)
		scr.draw_rect(Rect2(150 + i * 9, 32 - hb, 6, hb), col)
	_txt(Vector2(192, 30), "MESH" if bars > 0 else "SIN RED", 20, AMB if bars > 0 else RED)
	# bateria
	var bx := W - 74.0
	scr.draw_rect(Rect2(bx, 12, 48, 22), AMB, false, 2.0)
	scr.draw_rect(Rect2(bx + 48, 18, 4, 10), AMB)
	scr.draw_rect(Rect2(bx + 4, 16, 40 * batt, 14), AMB if batt > 0.2 else RED)
	_txt(Vector2(bx - 54, 30), "%d%%" % int(batt * 100), 20, AMB, false)
	scr.draw_line(Vector2(10, 44), Vector2(W - 10, 44), AMB_D, 2.0)
	# ---- cabecera: rumbo y cota
	var yaw: float = p.yaw if vr_hand == null else vr_yaw
	var hdg := fposmod(rad_to_deg(-yaw), 360.0)          # 0 = norte (-Z), sentido horario
	var dirs := ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
	var card: String = dirs[int(round(hdg / 45.0)) % 8]
	_txt(Vector2(14, 78), "RUMBO", 18, AMB_D)
	_txt(Vector2(74, 80), "%03d° %s" % [int(hdg), card], 30, AMB, false)
	var cota := -640 + int(round(p.global_position.y)) if world.in_mine else int(round(p.global_position.y))
	_txt(Vector2(W - 200, 78), "COTA", 18, AMB_D)
	_txt(Vector2(W - 150, 80), "%d m" % cota, 30, AMB, false)
	# franja de brujula
	var strip := Rect2(10, 92, W - 20, 30)
	scr.draw_rect(strip, Color(0, 0, 0, 0.35))
	for dgr in range(0, 360, 15):
		var off := wrapf(float(dgr) - hdg, -180.0, 180.0)
		if absf(off) > 60.0:
			continue
		var x := W * 0.5 + off * (W - 40) / 120.0
		var big := dgr % 45 == 0
		scr.draw_line(Vector2(x, 92), Vector2(x, 92 + (14 if big else 7)), AMB if big else AMB_D, 2.0)
		if big:
			var lab: String = dirs[dgr / 45]
			_txt(Vector2(x - 20, 120), lab, 18, RED if lab == "N" else AMB, true, HORIZONTAL_ALIGNMENT_CENTER, 40)
	scr.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5, 100), Vector2(W * 0.5 - 7, 90), Vector2(W * 0.5 + 7, 90)]), Color(1, 1, 1))
	# ---- plano (rumbo arriba, centrado en el jugador)
	var mr := Rect2(10, 128, W - 20, 286)
	scr.draw_rect(mr, Color(0.02, 0.02, 0.02))
	var c := mr.get_center() + Vector2(0, 40)
	var s := 9.0 * (vr_zoom if vr_hand != null else 1.0)   # px por metro (en VR: zoom al acercarlo)
	var fw := Vector2(-sin(yaw), -cos(yaw))              # adelante en (x, z)
	var rt := Vector2(cos(yaw), -sin(yaw))
	var pp := Vector2(p.global_position.x, p.global_position.z)
	var to_scr := func(wp: Vector2) -> Vector2:
		var dd := wp - pp
		return c + Vector2(dd.dot(rt), -dd.dot(fw)) * s
	var CELL: float = lv.CELL
	var z2: bool = lv.zone == 2
	var reach := (mr.size.length() * 0.5) / s + CELL
	for cc in lv.open_cells:
		var wc := Vector2(cc.x * CELL, cc.y * CELL)
		if wc.distance_to(pp) > reach:
			continue
		var tt: String = lv.g[cc.y][cc.x]
		var seen: bool = world.explored.has(cc)
		var col: Color
		if seen:
			col = AMB * Color(1, 1, 1, 0.55)
			if tt in ["w", "W", "D"]:
				col = CY * Color(1, 1, 1, 0.6)
			elif tt == "m":
				col = Color(0.45, 0.54, 0.57, 0.6)
		elif not z2 and not tt in ["t", "O", "n"]:
			col = AMB * Color(1, 1, 1, 0.12)          # plano oficial sin recorrer
		else:
			continue
		var h := CELL * 0.5 + 0.05
		var poly := PackedVector2Array()
		for o in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
			poly.append(to_scr.call(wc + o))
		if _inside(poly, mr):
			scr.draw_colored_polygon(poly, col)
		else:
			_draw_clipped(poly, mr, col)
	# migas
	for i in trail.size():
		var q: Vector2 = to_scr.call(trail[i])
		if mr.grow(-3).has_point(q):
			scr.draw_rect(Rect2(q - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, 0.15 + 0.5 * float(i) / trail.size()))
	# (23-11) contenedores que todavia no se abren: estrellita roja muy chica; desaparece al abrirlos
	if t - _cont_t > 3.0 or _cont.is_empty():
		_cont_t = t
		_scan_containers()
	for cb in _cont:
		if not is_instance_valid(cb):
			continue
		var dd: Dictionary = (cb as Node).get_meta("inter")
		if _opened(dd):
			continue
		var cp3: Vector3 = (cb as Node3D).global_position
		var q2: Vector2 = to_scr.call(Vector2(cp3.x, cp3.z))
		if mr.grow(-6).has_point(q2):
			_star(q2, 5.5, Color(1.0, 0.22, 0.16))
	# norte del plano
	var nv: Vector2 = (to_scr.call(pp + Vector2(0, -1)) as Vector2) - c
	var np := c + nv.normalized() * 118.0
	if mr.grow(-14).has_point(np):
		scr.draw_circle(np, 13, Color(0, 0, 0, 0.6))
		_txt(np + Vector2(-10, 8), "N", 22, RED, true, HORIZONTAL_ALIGNMENT_CENTER, 20)
	# jugador: flecha fija hacia arriba con pulso
	var pulse := fmod(t, 1.4) / 1.4
	scr.draw_arc(c, 10.0 + pulse * 26.0, 0, TAU, 32, Color(1, 1, 1, 0.5 * (1.0 - pulse)), 2.0)
	scr.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(10, 11), c + Vector2(0, 5), c + Vector2(-10, 11)]), Color(1, 1, 1))
	# escala
	_txt(Vector2(mr.position.x + 10, mr.end.y - 12), "10 m", 18, AMB)
	if vr_hand != null and vr_zoom > 1.15:
		_txt(Vector2(mr.end.x - 90, mr.position.y + 24), "ZOOM x%.1f" % vr_zoom, 17, AMB_D, false)
	scr.draw_line(Vector2(mr.position.x + 54, mr.end.y - 17), Vector2(mr.position.x + 54 + 10 * s, mr.end.y - 17), AMB, 3.0)
	_txt(Vector2(mr.end.x - 160, mr.end.y - 12), "X %05.1f Z %05.1f" % [p.global_position.x, p.global_position.z], 17, AMB_D, false)
	if z2:
		_txt(Vector2(mr.position.x + 10, mr.position.y + 24), "SIN PLANO · SOLO LO RECORRIDO", 18, RED)
	scr.draw_rect(mr, AMB_D, false, 2.0)
	# ---- signos vitales
	var y0 := 428.0
	var vit := [["SALUD", float(p.health) / float(p.MAX_HEALTH), 0], ["HAMBRE", world.hunger, 1], ["SED", world.thirst, 2]]
	for i in vit.size():
		var y := y0 + i * 48.0
		var v: float = clampf(vit[i][1], 0.0, 1.0)
		var low := v < 0.3
		var blink := low and fmod(t, 0.8) < 0.4
		var col := RED if low else AMB
		_icon(int(vit[i][2]), Vector2(30, y + 16), col)
		_txt(Vector2(56, y + 24), String(vit[i][0]), 22, col)
		var segs := 12
		for sgi in segs:
			var on := float(sgi) < v * segs - 0.01
			var sc := col if on else AMB_D * Color(1, 1, 1, 0.35)
			if on and blink:
				sc = sc * Color(1, 1, 1, 0.35)
			scr.draw_rect(Rect2(168 + sgi * 20, y + 6, 16, 22), sc)
		_txt(Vector2(W - 70, y + 25), "%3d%%" % int(round(v * 100)), 22, col, false)
	# ---- textura de LCD: rejilla de pixeles, viñeta y, con interferencia, lineas rotas
	for yy in range(0, int(H), 3):
		scr.draw_line(Vector2(0, yy), Vector2(W, yy), Color(0, 0, 0, 0.16))
	for xx in range(0, int(W), 3):
		scr.draw_line(Vector2(xx, 0), Vector2(xx, H), Color(0, 0, 0, 0.07))
	if noise > 0.02:
		for i in int(3 + noise * 14):
			var ny := randf() * H
			scr.draw_rect(Rect2(0, ny, W, randf_range(2, 10 * noise + 3)), Color(AMB.r, AMB.g, AMB.b, randf() * 0.35 * noise))
	for i in 6:
		var a := 0.12 * (1.0 - i / 6.0)
		scr.draw_rect(Rect2(i * 3, i * 3, W - i * 6, H - i * 6), Color(0, 0, 0, a), false, 3.0)


var _cont: Array = []
var _cont_t := -10.0


## cajas, casilleros, cajones y gabinetes con algo adentro (los del nivel donde esta el jugador)
func _scan_containers() -> void:
	_cont.clear()
	var roots: Array = [world.level]          # el nivel contiene la mina, la superficie y sus muebles
	for r in roots:
		for n in (r as Node).find_children("*", "StaticBody3D", true, false):
			if not n.has_meta("inter"):
				continue
			var dd: Dictionary = n.get_meta("inter")
			var kd := String(dd.get("kind", ""))
			if kd == "search" or (kd == "open" and not dd.get("locked", false) and (dd.has("loot") or String(dd.get("text", "")) != "" or _has_stock(dd))):
				_cont.append(n)


## (25-11 d) el mueble tiene cosas adentro de verdad (objetos "grab" bajo el mueble de esa puerta o cajon)
static func _has_stock(dd: Dictionary) -> bool:
	var part = dd.get("part")
	if part == null or not is_instance_valid(part):
		return false
	var owner_n: Node = (part as Node).get_parent()
	for c in owner_n.find_children("*", "Node3D", true, false):
		if c.has_meta("grab"):
			return true
	return false


static func _opened(dd: Dictionary) -> bool:
	if String(dd.get("kind", "")) == "search":
		return dd.get("done", false)
	return dd.get("seen", false)


func _star(c: Vector2, r: float, col: Color) -> void:
	# contorno oscuro (estrella un poco mas grande debajo) para que se lea sobre el ambar del plano
	scr.draw_colored_polygon(_star_pts(c, r + 1.6), Color(0, 0, 0, 0.7))
	scr.draw_colored_polygon(_star_pts(c, r), col)


static func _star_pts(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * i / 5.0
		var rr := r if i % 2 == 0 else r * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


func _icon(kind: int, c: Vector2, col: Color) -> void:
	match kind:
		0:   # cruz
			scr.draw_rect(Rect2(c - Vector2(4, 11), Vector2(8, 22)), col)
			scr.draw_rect(Rect2(c - Vector2(11, 4), Vector2(22, 8)), col)
		1:   # cubiertos
			scr.draw_rect(Rect2(c + Vector2(-8, -11), Vector2(3, 22)), col)
			for i in 3:
				scr.draw_rect(Rect2(c + Vector2(-11 + i * 3, -11), Vector2(2, 8)), col)
			scr.draw_rect(Rect2(c + Vector2(4, -2), Vector2(3, 13)), col)
			scr.draw_colored_polygon(PackedVector2Array([c + Vector2(4, -11), c + Vector2(10, -6), c + Vector2(10, 0), c + Vector2(4, 0)]), col)
		2:   # gota
			var pts := PackedVector2Array([c + Vector2(0, -12)])
			for i in 13:
				var a := PI * i / 12.0
				pts.append(c + Vector2(cos(a) * 8.0, 3.0 + sin(a) * 8.0))
			scr.draw_colored_polygon(pts, col)


## los cuadros del plano que caen enteros dentro del recuadro se dibujan tal cual; los del borde se recortan
func _inside(poly: PackedVector2Array, r: Rect2) -> bool:
	for q in poly:
		if not r.has_point(q):
			return false
	return true


func _draw_clipped(poly: PackedVector2Array, r: Rect2, col: Color) -> void:
	var rp := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for part in Geometry2D.intersect_polygons(poly, rp):
		if part.size() >= 3:
			scr.draw_colored_polygon(part, col)
