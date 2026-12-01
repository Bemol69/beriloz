extends Node3D
## Robot obrero: IA avanzada que ayuda a los humanos en la faena. Mira al jugador o a sus paneles.
## Opcional (MULA-7): tarea de ordenar cajas. Camina, se inclina, toma la caja con ambas manos, la lleva y la
## deja apilada. Si el jugador le habla se queda quieto donde estaba, se gira hacia el y despues sigue.

var title := ""
var pitch := 1.0
var paint := Color(1.0, 0.74, 0.25)
var head: Node3D
var visor: StandardMaterial3D
var talking := false
var t := 0.0
var head_y := 1.38


func setup(level, name_: String, paint_col: Color, voice_pitch: float, model := "robot") -> void:
	## Modelo de Blender (tools/build_props.py -> robot): bipedo blindado con casco-domo y nucleo en el pecho.
	## Brazos y piernas son piezas moviles (pivote en hombro y cadera).
	## model = "robot_guardia": CENTINELA del acceso (esqueleto a la vista, placas grises, visor celeste).
	title = name_
	paint = paint_col
	pitch = voice_pitch
	var P = level.props
	if model == "robot_guardia":
		_setup_guard(P)
		return
	visor = P.flat(Color(1.0, 0.68, 0.25), 0.3, 2.5)
	# historia material: pintura con hollin y rayones, blindaje gastado, pies embarrados
	# (23-11) rework zona 1: pintura industrial gastada con desconchados y oxido (coordenadas del objeto)
	var acc := _worn(P, paint_col * 0.8, false, 2.4, 1.8, 0.7)
	var armor := _worn(P, Color(0.42, 0.41, 0.38), false, 2.4, 1.5, 0.8)
	var dark := _worn(P, Color(0.26, 0.26, 0.27), true, 2.6, 0.0, 0.9)
	# luces del cuerpo fijas; la lampara del casco con material propio (el compartido M_light_warm lo hacen
	# parpadear las ampolletas de la mina); ojos y boca (M_robot_face) son los unicos que se mueven al hablar
	var leds: StandardMaterial3D = P.flat(Color(1.0, 0.68, 0.25), 0.3, 2.2)
	var helmet_lamp: StandardMaterial3D = P.flat(Color(1.0, 0.85, 0.6), 0.3, 3.0)
	var body: Node3D = P.spawn("robot", self, Vector3.ZERO, 0.0, {"M_sodio": acc, "M_led": leds, "M_robot_face": visor, "M_light_warm": helmet_lamp,
			"M_robot_armor": armor, "M_steel_dark": dark, "M_hazard_dome": _worn(P, Color(0.72, 0.5, 0.12), false, 3.0, 1.4, 0.3)})
	body_node = body
	arm_l = P.part(body, "brazo_i")
	arm_r = P.part(body, "brazo_d")
	leg_l = P.part(body, "pierna_i")
	leg_r = P.part(body, "pierna_d")
	# etiqueta de inventario y mantenimiento en el pecho (va con el torso)
	P.chest_tag(body, "%s\nINV-0%d · MANT. 08/71" % [name_, 400 + name_.length() * 7], Vector3(0.12, 1.08, 0.287))
	# barro en los pies
	for sx in [-0.2, 0.2]:
		var dc := Decal.new()
		dc.texture_albedo = load("res://textures/env/decal_aceite.png")
		dc.modulate = Color(0.45, 0.32, 0.2)
		dc.size = Vector3(0.4, 0.4, 0.5)
		dc.position = Vector3(sx, 0.1, 0)
		add_child(dc)
	head = P.part(body, "cabeza")
	head.scale = Vector3.ONE * 1.12
	head_y = head.position.y
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.3)
	lamp.light_energy = 0.6
	lamp.omni_range = 2.5
	lamp.position = Vector3(0, 0.25, 0.35)
	head.add_child(lamp)
	var core := OmniLight3D.new()                 # nucleo del pecho
	core.light_color = Color(1.0, 0.65, 0.25)
	core.light_energy = 0.4
	core.omni_range = 1.6
	core.position = Vector3(0, 1.27, 0.45)
	body.add_child(core)
	t = randf() * 10.0


var look_points: Array = []      # paneles u objetos de su sector que revisa
var base = null
var look_yaw := 0.0
var want_yaw := 0.0
var next_look := 1.0
var body_node: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var talk_body: StaticBody3D      # colision e interaccion: acompana al robot cuando camina

# ---- tarea de ordenar cajas. Cada paso: [caja, lado de llegada (Vector3), destino (Transform3D), lado de llegada]
var job: Array = []
var job_state := ""              # ir, girar_tomar, tomar, llevar, girar_dejar, dejar, volver, listo
var done_n := 0
var job_i := 0
var path: Array = []             # puntos por recorrer (en el piso)
var carry: Node3D = null
var act_t := 0.0
var walk_ph := 0.0
var walking := false
var idle_spot := Vector3.ZERO
var idle_yaw := 0.0
var waypoints: Array = []        # pasillo libre entre el origen y la esquina (en orden de ida)
# pose (se interpola): x = inclinacion del torso, y = angulo de brazos, z = extension del brazo, w = cierre de brazos
var pose := Vector4(0, 0, 1, 0)
var pose_to := Vector4(0, 0, 1, 0)
var bob := 0.0
var swing := 0.0
const HIP := 0.8
const HOLD_Z := 0.62
const ARM_L := 0.67
const CARRY_H := 1.0


func _yaw_to(p: Vector3) -> float:
	var lp := to_local(p)
	return clampf(atan2(lp.x, lp.z), -1.3, 1.3)


## Pose para alcanzar una caja cuyo centro esta a la altura h y HOLD_Z por delante.
## Mientras mas baja la caja, mas se inclina el torso y mas se estiran los brazos telescopicos.
func _reach(h: float, grip := 0.36) -> Vector4:
	var b := clampf((CARRY_H - h) * 1.3, 0.0, 0.95)
	var ys := HIP + 0.5 * cos(b)
	var zs := 0.5 * sin(b)
	var dz := HOLD_Z - zs
	var dy := h - ys
	var T := atan2(-dz, -dy)
	var s := sqrt(dz * dz + dy * dy) / ARM_L
	return Vector4(b, T - b, s, grip)


func _apply_pose() -> void:
	if body_node == null or arm_l == null or leg_l == null:
		return
	var b := pose.x
	var rb := Basis(Vector3.RIGHT, b)
	# el torso se inclina en la cadera; las piernas giran al reves y quedan plantadas
	rb = Basis(Vector3.BACK, rt_sway) * rb
	body_node.transform = Transform3D(rb, Vector3(0, HIP + bob - rt_dip, 0) - rb * Vector3(0, HIP, 0))
	leg_l.rotation = Vector3(-b + swing - lift_l, 0, 0)
	leg_r.rotation = Vector3(-b - swing - lift_r, 0, 0)
	var free_arms := 1.0 - clampf(pose.w * 3.0, 0.0, 1.0)
	arm_l.rotation = Vector3(pose.y - swing * 0.6 * free_arms, 0, pose.w)
	arm_r.rotation = Vector3(pose.y + swing * 0.6 * free_arms, 0, -pose.w)
	arm_l.scale = Vector3(1, pose.z, 1)
	arm_r.scale = Vector3(1, pose.z, 1)


# ---- giro robotico en el sitio: tramos de ~25 grados con arranque y frenado secos, una pausa entre tramos,
# levantando un pie por tramo (como un bipedo pesado que reacomoda las piernas). Siempre por el lado corto.
var lift_l := 0.0
var lift_r := 0.0
var rt_active := false
var rt_t := 0.0
var rt_from := 0.0
var rt_to := 0.0
var rt_pause := 0.0
var rt_left := true
var home_yaw := 0.0
var home_set := false
var home_wait := 0.0
const RT_STEP := 0.5
const RT_TIME := 0.46
const RT_PAUSE := 0.05
var rt_sway := 0.0               # meneo lateral del cuerpo mientras gira
var rt_dip := 0.0                # flexion de rodillas (el cuerpo baja un poco)
var rt_steps := 0


func _robo_turn(d: float, yaw: float) -> bool:
	## true cuando ya mira hacia 'yaw'
	if not rt_active:
		if rt_pause > 0.0:
			rt_pause -= d
			return false
		var diff := wrapf(yaw - rotation.y, -PI, PI)
		if absf(diff) < 0.07:
			return true
		rt_active = true
		rt_t = 0.0
		rt_from = rotation.y
		rt_to = rotation.y + clampf(diff, -RT_STEP, RT_STEP)
		rt_left = diff > 0.0
		_snd("robot_motor", Vector3(0, 0.7, 0), -18.0, randf_range(0.85, 0.95))
	rt_t = minf(1.0, rt_t + d / RT_TIME)
	# (Cambios.docx) giro natural de robot: el cuerpo gira parejo mientras se mece a un lado y al otro,
	# los dos pies se despegan un poco por turno (primero el del lado del giro) y las rodillas ceden.
	var k := rt_t * rt_t * (3.0 - 2.0 * rt_t)
	rotation.y = lerp_angle(rt_from, rt_to, k)
	var ph := rt_t * TAU
	var lead := maxf(0.0, sin(ph)) * 0.13
	var trail := maxf(0.0, -sin(ph)) * 0.13
	lift_l = lead if rt_left else trail
	lift_r = trail if rt_left else lead
	rt_sway = sin(ph) * 0.04 * (1.0 if rt_left else -1.0)
	rt_dip = absf(sin(ph)) * 0.02
	if rt_steps == 0 and rt_t >= 0.5:
		rt_steps = 1
		_snd("robot_paso", Vector3(0.2 if rt_left else -0.2, 0.05, 0), -17.0, randf_range(0.95, 1.05))
	if rt_t >= 1.0:
		rt_active = false
		rt_pause = RT_PAUSE
		rt_steps = 0
		lift_l = 0.0
		lift_r = 0.0
		rt_sway = 0.0
		rt_dip = 0.0
		_snd("robot_paso", Vector3(-0.2 if rt_left else 0.2, 0.05, 0), -17.0, randf_range(0.9, 1.0))
	if job.is_empty() and leg_l != null:
		leg_l.rotation.x = -lift_l
		leg_r.rotation.x = -lift_r
		if body_node != null and march_state == "":
			body_node.position.y = -rt_dip
			body_node.rotation.z = rt_sway
	return false


func _walk_to(d: float, target: Vector3) -> bool:
	## gira hacia el punto y camina; true al llegar. Espera si el jugador esta justo delante.
	var to := target - global_position
	to.y = 0
	if to.length() < 0.05:
		return true
	var dy := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	# (Cambios y Mejoras) al cambiar de direccion se detiene y gira por tramos, igual que cuando le hablan;
	# las correcciones chicas de rumbo las hace caminando
	if rt_active or rt_pause > 0.0 or absf(dy) > 0.3:
		_robo_turn(d, atan2(to.x, to.z))
		return false
	rotation.y += clampf(dy, -2.2 * d, 2.2 * d)
	var w = base.level.world if base != null else null
	if w != null and w.player != null:
		var pp: Vector3 = w.player.global_position - global_position
		pp.y = 0
		if pp.length() < 1.0 and pp.normalized().dot(to.normalized()) > 0.3:
			return false
	walking = true
	global_position += to.normalized() * minf(to.length(), 0.55 * d)
	return false


func _turn_to(d: float, yaw: float) -> bool:
	return _robo_turn(d, yaw)


func _stand_for(xf: Transform3D, side: Vector3) -> Vector3:
	var p := xf.origin + side * HOLD_Z
	return Vector3(p.x, 0, p.z)


func _follow(d: float) -> bool:
	## recorre 'path'; true al terminar
	if path.is_empty():
		return true
	if _walk_to(d, path[0]):
		path.pop_front()
	return path.is_empty()


func _job_step(d: float) -> void:
	if job_i >= job.size():
		if job_state != "listo":
			if job_state != "volver":
				job_state = "volver"
				path = [idle_spot]
			if _follow(d) and _turn_to(d, idle_yaw):
				job_state = "listo"
		return
	var step: Array = job[job_i]
	var bx: Node3D = step[0]
	var src_side: Vector3 = step[1]
	var dst: Transform3D = step[2]
	var dst_side: Vector3 = step[3]
	match job_state:
		"", "ir":
			if job_state == "":
				path = [_stand_for(bx.global_transform, src_side)]
			job_state = "ir"
			if _follow(d):
				job_state = "girar_tomar"
		"girar_tomar":
			if _turn_to(d, atan2(-src_side.x, -src_side.z)):
				job_state = "tomar"
				act_t = 0.0
				_snd("robot_manip", Vector3(0, 0.9, 0.3), -14.0, 0.95)
		"tomar":
			act_t += d
			var h := bx.global_position.y + 0.14 if carry == null else 0.0
			if carry == null:
				pose_to = _reach(h, 0.1 if act_t < 0.9 else 0.36)
				if act_t > 1.5:
					carry = bx
					var g := bx.global_transform
					bx.get_parent().remove_child(bx)
					add_child(bx)
					bx.global_transform = g
					set_meta("lift_h", h)
					_snd("robot_manip", Vector3(0, 0.9, 0.3), -12.0, 0.85)
					if base != null and base.level.world != null:
						base.level.world.play3d("caja_baja", g.origin, -12.0, 0.8)
			else:
				var h0: float = get_meta("lift_h", 0.3)
				var k := clampf((act_t - 1.5) / 1.1, 0.0, 1.0)
				var hh := lerpf(h0, CARRY_H, k)
				pose_to = _reach(hh, 0.36)
				carry.position = carry.position.lerp(Vector3(0, hh - 0.14, HOLD_Z), clampf(d * 8.0, 0.0, 1.0))
				carry.basis = carry.basis.orthonormalized().slerp(Basis.IDENTITY, clampf(d * 5.0, 0.0, 1.0)).orthonormalized()
				if act_t > 2.8:
					job_state = "llevar"
					path = waypoints.duplicate()
					path.append(_stand_for(dst, dst_side))
		"llevar":
			pose_to = _reach(CARRY_H, 0.36)
			if _follow(d):
				job_state = "girar_dejar"
		"girar_dejar":
			if _turn_to(d, atan2(-dst_side.x, -dst_side.z)):
				job_state = "dejar"
				act_t = 0.0
				_snd("robot_manip", Vector3(0, 0.9, 0.3), -13.0, 0.9)
		"dejar":
			act_t += d
			var h2 := dst.origin.y + 0.14
			var k2 := clampf(act_t / 1.3, 0.0, 1.0)
			if carry != null:
				pose_to = _reach(lerpf(CARRY_H, h2, k2), 0.36)
				var lp := to_local(dst.origin)
				carry.position = carry.position.lerp(Vector3(lp.x, lerpf(CARRY_H, h2, k2) - 0.14, lp.z), clampf(d * 8.0, 0.0, 1.0))
				carry.basis = carry.basis.orthonormalized().slerp((basis.inverse() * dst.basis).orthonormalized(), clampf(d * 5.0, 0.0, 1.0)).orthonormalized()
				if act_t > 1.6:
					remove_child(carry)
					base.add_child(carry)
					carry.global_transform = dst
					# mientras la cargaba era parte del robot: si el jugador lo miraba quedo con el contorno de foco
					for mi in carry.find_children("*", "MeshInstance3D", true, false):
						(mi as MeshInstance3D).set_layer_mask_value(20, false)
					if carry is MeshInstance3D:
						(carry as MeshInstance3D).set_layer_mask_value(20, false)
					if base.level.world != null:
						base.level.world.play3d("caja_baja", dst.origin, -10.0, 0.9)
					carry = null
			else:
				pose_to = _reach(h2, 0.08)
			if act_t > 2.5:
				done_n += 1
				job_i += 1
				job_state = "ir"
				path = waypoints.duplicate()
				path.reverse()
				if job_i < job.size():
					path.append(_stand_for((job[job_i][0] as Node3D).global_transform, job[job_i][1]))


func _snd(name: String, local: Vector3, vol: float, pit: float) -> void:
	var w = base.level.world if base != null else null
	if w != null and w.mode == "play":
		w.play3d(name, to_global(local), vol, pit)


func _process(d: float) -> void:
	t += d
	next_look -= d
	var w = base.level.world if base != null else null
	if not job.is_empty() and w != null:
		walking = false
		if talking:
			# quieto donde estaba: solo gira el cuerpo hacia quien le habla
			var pp: Vector3 = w.player.global_position - global_position
			_robo_turn(d, atan2(pp.x, pp.z))
		elif rt_active:
			_robo_turn(d, rt_to)          # termina el tramo empezado antes de volver al trabajo
		elif w.mode == "play" and (job.is_empty() or w.gstep >= 6):   # MULA-7 empieza con las cajas recien cuando el CENTINELA abre el pasillo
			_job_step(d)
		if walking:
			var ph0 := walk_ph
			walk_ph += d * 7.0
			# media zancada (pierna arriba): zumbido del actuador; fin de zancada: el pie apoya con golpe metalico
			if floor((ph0 + PI * 0.5) / PI) != floor((walk_ph + PI * 0.5) / PI):
				_snd("robot_motor", Vector3(0, 0.6, 0), -20.0, randf_range(0.9, 1.05))
			if floor(ph0 / PI) != floor(walk_ph / PI):
				var foot := 0.2 if int(floor(walk_ph / PI)) % 2 == 0 else -0.2
				_snd("robot_paso", Vector3(foot, 0.05, 0.05), -9.0, randf_range(0.88, 1.0) * (0.92 if carry != null else 1.0))
		swing = lerpf(swing, sin(walk_ph) * 0.36 if walking else 0.0, clampf(d * 8.0, 0.0, 1.0))
		bob = absf(sin(walk_ph)) * 0.022 if walking else lerpf(bob, 0.0, clampf(d * 6.0, 0.0, 1.0))
		if carry == null and job_state in ["ir", "volver", "listo", "girar_tomar"]:
			pose_to = Vector4(0, 0, 1, 0)
		pose = pose.lerp(pose_to, clampf(d * 3.5, 0.0, 1.0))
		_apply_pose()
		if talk_body != null:
			talk_body.global_position = global_position
		# trabajando mira lo que hace (la caja o el destino); hablando mira al jugador
		if talking:
			want_yaw = _yaw_to(w.player.cam.global_position)
		elif job_state != "listo":
			want_yaw = 0.0
			next_look = 1.5
	elif w != null and march_state != "":
		_march(d)
		want_yaw = 0.0
		next_look = 1.0
		if talk_body != null:
			talk_body.global_position = global_position
	elif w != null:
		if not home_set:
			home_set = true
			home_yaw = rotation.y
		if talking:
			home_wait = 1.5
			var pp2: Vector3 = w.player.global_position - global_position
			_robo_turn(d, atan2(pp2.x, pp2.z))
		elif rt_active:
			_robo_turn(d, rt_to)
		elif home_wait > 0.0:
			home_wait -= d
		elif absf(wrapf(home_yaw - rotation.y, -PI, PI)) > 0.07 or rt_pause > 0.0:
			_robo_turn(d, home_yaw)
	if next_look <= 0.0:
		next_look = randf_range(2.5, 6.0)
		var target = null
		if w != null and w.player != null and w.player.global_position.distance_to(global_position) < 5.0 and randf() < 0.6:
			target = w.player.cam.global_position
		elif not look_points.is_empty() and randf() < 0.8:
			target = look_points[randi() % look_points.size()]
		want_yaw = _yaw_to(target) if target != null else randf_range(-0.5, 0.5)   # mirar es silencioso
	if talking and base != null:
		want_yaw = _yaw_to(base.level.world.player.cam.global_position)
	look_yaw = move_toward(look_yaw, want_yaw, d * 1.6)
	head.rotation.y = look_yaw + sin(t * 0.7) * 0.04
	head.position.y = head_y + sin(t * 1.9) * 0.008
	var vl: float = base.level.world.voice_level() if talking and base != null and base.level.world != null else -1.0
	if vl >= 0.0:
		visor.emission_energy_multiplier = 1.2 + 3.6 * vl          # ojos y boca siguen la voz grabada
	else:
		# sin voz grabada: parpadeo de habla mientras habla; callado: ojos y boca fijos
		visor.emission_energy_multiplier = (1.4 + 2.6 * absf(sin(t * 14.0) * sin(t * 5.3))) if talking else 2.2


# ---- marcha de guardia (CENTINELA): pasos de servo pesados, uno a la vez. Gira por tramos hacia el punto,
# carga el peso, levanta la pierna, avanza 42 cm, apoya con golpe (sacudida y sonido grave), pausa y repite.
var march_pts: Array = []
var march_yaw := 0.0
var march_cb: Callable
var march_state := ""             # turn, step, pause, face
var m_from := Vector3.ZERO
var m_to := Vector3.ZERO
var m_t := 0.0
var m_left := false
var m_pause := 0.0
var m_dip := 0.0
const STEP_LEN := 0.42
const STEP_TIME := 0.62


func march_to(pts: Array, yaw_end: float, cb: Callable) -> void:
	march_pts = pts.duplicate()
	march_yaw = yaw_end
	march_cb = cb
	march_state = "turn"
	rt_active = false
	rt_pause = 0.45                # un instante de "proceso" antes de moverse
	_snd("robot_manip", Vector3(0, 1.4, 0), -12.0, 0.7)


func _begin_step() -> void:
	m_from = global_position
	var to: Vector3 = march_pts[0] - global_position
	to.y = 0.0
	m_to = m_from + to.normalized() * minf(STEP_LEN, to.length())
	m_t = 0.0
	m_left = not m_left
	_snd("robot_motor", Vector3(0.2 if m_left else -0.2, 0.6, 0), -13.0, randf_range(0.72, 0.8))


func _march(d: float) -> void:
	m_dip = move_toward(m_dip, 0.0, d * 0.12)
	match march_state:
		"turn":
			var to: Vector3 = march_pts[0] - global_position
			to.y = 0.0
			if to.length() < 0.03:
				march_pts.pop_front()
				march_state = "face" if march_pts.is_empty() else "turn"
				return
			if _robo_turn(d, atan2(to.x, to.z)):
				march_state = "step"
				_begin_step()
		"step":
			m_t = minf(1.0, m_t + d / STEP_TIME)
			# el peso se carga antes de mover y el pie se asienta despues (sin flotar)
			var k := clampf((m_t - 0.12) / 0.74, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			global_position = m_from.lerp(m_to, k)
			var lift := sin(m_t * PI)
			var lead: Node3D = leg_l if m_left else leg_r
			var back: Node3D = leg_r if m_left else leg_l
			if lead != null:
				lead.rotation.x = -lift * 0.5
				back.rotation.x = lift * 0.16
			if arm_l != null:
				arm_l.rotation.x = lift * (0.16 if not m_left else -0.16)
				arm_r.rotation.x = lift * (0.16 if m_left else -0.16)
			if body_node != null:
				body_node.position.y = lift * 0.03 - m_dip
				body_node.rotation.z = lift * (0.025 if m_left else -0.025)
			if m_t >= 1.0:
				_snd("robot_paso", Vector3(0.2 if m_left else -0.2, 0.05, 0.1), -2.0, randf_range(0.66, 0.74))
				_snd("robot_paso", Vector3(0.2 if m_left else -0.2, 0.05, 0.1), -9.0, 0.5)
				var w = base.level.world if base != null else null
				if w != null and w.player != null and w.player.global_position.distance_to(global_position) < 6.0:
					w.player.shake(0.35)
				m_dip = 0.035
				m_pause = 0.3
				march_state = "pause"
		"pause":
			m_pause -= d
			if body_node != null:
				body_node.position.y = -m_dip
				body_node.rotation.z = 0.0
			# si el jugador esta parado justo donde va a pisar, espera (no lo atraviesa ni lo empuja)
			var wq = base.level.world if base != null else null
			if m_pause <= 0.0 and wq != null and wq.player != null and not march_pts.is_empty():
				var ahead: Vector3 = march_pts[0] - global_position
				ahead.y = 0.0
				var tp: Vector3 = wq.player.global_position - global_position
				tp.y = 0.0
				if ahead.length() > 0.03 and tp.length() < 1.1 and tp.dot(ahead.normalized()) > 0.1:
					m_pause = 0.25
					if not has_meta("blocked_said"):
						set_meta("blocked_said", true)
						wq.ui.toast("El CENTINELA espera a que le despejes el paso.", 2.5)
			if m_pause <= 0.0:
				var to2: Vector3 = march_pts[0] - global_position
				to2.y = 0.0
				if to2.length() < 0.03:
					march_pts.pop_front()
				if march_pts.is_empty():
					march_state = "face"
				else:
					var to3: Vector3 = march_pts[0] - global_position
					to3.y = 0.0
					if absf(wrapf(atan2(to3.x, to3.z) - rotation.y, -PI, PI)) > 0.12:
						march_state = "turn"          # cambio de direccion: gira por tramos antes de seguir
					else:
						march_state = "step"
						_begin_step()
		"face":
			if body_node != null:
				body_node.position.y = -m_dip
			if _robo_turn(d, march_yaw):
				march_state = ""
				home_yaw = march_yaw
				home_set = true
				if leg_l != null:
					leg_l.rotation.x = 0.0
					leg_r.rotation.x = 0.0
					arm_l.rotation.x = 0.0
					arm_r.rotation.x = 0.0
				_snd("robot_manip", Vector3(0, 1.4, 0), -14.0, 0.8)
				if march_cb.is_valid():
					march_cb.call()


func _setup_guard(P) -> void:
	## Unidad de seguridad: placas gris claro gastadas, bastidor grafito, franjas ambar, visor celeste
	## (lo anima la voz igual que los ojos de los obreros), luces rojas de estado y un haz frio desde el visor.
	visor = P.flat(Color(0.5, 0.78, 1.0), 0.2, 3.0)
	# (23-11) rework: pintura industrial gastada (pipe_paint.gdshader en coordenadas del objeto, asi no "nada"
	# al caminar): desconchados con acero y oxido, polvo en lo que mira arriba, mugre por debajo
	var armor := _worn(P, Color(0.5, 0.52, 0.53), false, 2.4, 1.6, 0.6)
	# bastidor negro: acero pavonado metalico, con algo de oxido en las juntas
	var frame := _worn(P, Color(0.3, 0.3, 0.31), true, 2.6, 0.0, 0.45)
	var acc := _worn(P, Color(0.78, 0.45, 0.1), false, 2.4, 2.2, 0.5)
	var rust := _worn(P, Color(0.34, 0.3, 0.27), true, 2.2, 0.0, 2.6)
	var primer := _worn(P, Color(0.36, 0.38, 0.33), false, 2.4, 0.4, 0.3)
	var groove: StandardMaterial3D = P.flat(Color(0.015, 0.016, 0.018), 0.7, 0.0, 0.6)
	var led: StandardMaterial3D = P.flat(Color(0.95, 0.2, 0.12), 0.3, 2.5)
	var body: Node3D = P.spawn("robot_guardia", self, Vector3.ZERO, 0.0, {"M_guard_armor": armor, "M_guard_frame": frame,
			"M_guard_acc": acc, "M_guard_visor": visor, "M_guard_led": led, "M_guard_rust": rust,
			"M_guard_primer": primer, "M_guard_groove": groove})
	body_node = body
	arm_l = P.part(body, "brazo_i")
	arm_r = P.part(body, "brazo_d")
	leg_l = P.part(body, "pierna_i")
	leg_r = P.part(body, "pierna_d")
	head = P.part(body, "cabeza")
	head_y = head.position.y
	var beam := SpotLight3D.new()                 # haz del visor: luz fria, angosta, mirando al frente y abajo
	beam.light_color = Color(0.75, 0.88, 1.0)
	beam.light_energy = 1.2
	beam.spot_range = 7.0
	beam.spot_angle = 22.0
	beam.position = Vector3(0, 2.02, 0.16)
	beam.rotation = Vector3(-0.35, PI, 0)
	head.add_child(beam)
	beam.position = Vector3(0, 0.14, 0.16)
	var core := OmniLight3D.new()
	core.light_color = Color(0.55, 0.75, 1.0)
	core.light_energy = 0.35
	core.omni_range = 1.4
	core.position = Vector3(0, 1.6, 0.35)
	body.add_child(core)
	t = randf() * 10.0


func _worn(P, col: Color, bare: bool, scale: float, chips: float, rust: float) -> ShaderMaterial:
	var m: ShaderMaterial = P.pipe_paint(col, bare, scale)
	m.set_shader_parameter("local_space", true)
	m.set_shader_parameter("chip_amt", chips)
	m.set_shader_parameter("rust_amt", rust)
	m.set_shader_parameter("low_rust", 0.35 if rust > 1.0 else 0.0)
	m.set_shader_parameter("streaks", 0.5)
	m.set_shader_parameter("dust", 0.5)
	return m


## Metal real (ambientCG CC0, ver tools/make_real_textures.guard_textures): color, normal, rugosidad y
## metalico por mapa; proyeccion triplanar local para que pernos y placas chicas tengan la misma densidad.
func _metal_mat(tex: String, tint: Color, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/%s.png" % tex)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://textures/env/%s_n.png" % tex)
	m.normal_scale = 0.8
	m.roughness_texture = load("res://textures/env/%s_r.png" % tex)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_texture = load("res://textures/env/%s_m.png" % tex)
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic = 1.0
	m.metallic_specular = 0.5
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m
