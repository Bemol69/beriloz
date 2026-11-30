extends "res://game/base.gd"
## NIVEL -640 (rework 2026-11-16). Faena moderna de Berilios-Z: galerias de hormigon proyectado con malla y
## pernos, servicios que vienen de algun lado y van a otro (ventilacion, aire, agua, energia), y salas con
## funcion: estacion del pique, taller, comedor con la gruta de Santa Barbara, cruce 4, camara refugio,
## subestacion, ventilador principal, sumidero, container de geologia, polvorin y la galeria 7 hasta la frente.
## Detras de la frente, una grieta que solo se abre con la picota y se pasa agachado.
##
## El nivel llega SIN ENERGIA: solo luces de emergencia a bateria y la lampara del casco. Reponer el
## circuito auxiliar de emergencia de la subestacion (cizalla para la malla caida + fusible; el alimentador
## principal sigue con el candado de Litvak, guion L02 aprobado 18-11) prende el nivel por tramos,
## arranca el ventilador y abre la puerta de ventilacion de la galeria 7.
##
## Momentos de tension sin monstruo (pedido del usuario): la jaula cruje, golpes en la camara refugio que se
## callan cuando uno se acerca, una radio que habla sola, pasos que repiten los tuyos, un casco que se cae,
## algo que chapotea en el sumidero, las luces que se cortan un momento en el cruce y la lampara de un casco
## tirado que se apaga justo al llegar.

const CELL := 3.0
const PAPER_FONTS := {"mano": "res://fonts/Caveat.ttf", "apuro": "res://fonts/ReenieBeanie.ttf",
		"maquina": "res://fonts/SpecialElite.ttf", "impreso": "res://fonts/CourierPrime.ttf"}

var power := false
var plights: Array = []           # [luz, energia, z del tramo] que dependen del alimentador
var lamp_mat: StandardMaterial3D  # material emisivo compartido de las luminarias de red
var emerg_mat: StandardMaterial3D
var emerg: Array = []             # [luz, energia]
var g7_door: Node3D
var g7_col: CollisionShape3D
var fan_rotor: Node3D
var fan_snd: AudioStreamPlayer3D
var fan_speed := 0.0
var duct_pts: Array = []          # [centro, giro] de cada tramo de ducto (ambiente640: parches y rotura)
var amb                           # ambiente640.gd: polvo, goteras, sensores, crujidos
var cage_light: OmniLight3D
var cage_node: Node3D
var station_gate: Node3D
var phone_node: Node3D
var phone_ring: AudioStreamPlayer3D
var radio_node: Node3D
var refuge_door: Node3D
var lamps_floor: Array = []       # [nodo casco, luz, encendida]
var plug_rocks: Array = []
var plug_c := Vector3.ZERO
var plug_open := false
var crawl_fall := false
var crawl_body: StaticBody3D
var steam_cup: GPUParticles3D
var falling_helmet: RigidBody3D
var ev := {}                       # eventos ya disparados
var echo_t := 0.0
var echo_left := 0.0
var echo_last := Vector3.ZERO
var flick_t := 0.0
var crystal_mat: StandardMaterial3D
var crystal_lights: Array = []
var breath: GPUParticles3D
var t_acc := 0.0
var world_ref
var knock_snd: AudioStreamPlayer3D
var cav_led: SpotLight3D
var net_i := 0                    # contador de luminarias de red (una de cada tres con sombra)
var run_tap := {}                 # extremos de los tramos viejos que empalma la galeria norte (revision 04)
var GN                            # galeria_norte.gd


func cc(cx: float, cz: float) -> Vector3:
	return Vector3(cx * CELL, 0, cz * CELL)


func onf(p: Vector3) -> Vector3:
	return Vector3(p.x, level.floor_y(p.x, p.z), p.z)


## Techo real sobre (x, z): rayo hacia arriba contra la malla de roca (surf(x, z, 1) no coincide en planta con
## el punto deformado y en bovedas erraba decimetros: luces y vigas quedaban enterradas).
func ceil_at(x: float, z: float) -> float:
	var fy: float = level.floor_y(x, z)
	var hit = level.rock_hit(Vector3(x, fy + 1.0, z), Vector3(x, fy + 9.0, z))
	if hit == null:
		return level.surf(x, z, 1.0).y
	return (hit as Vector3).y


## Muro mas cercano desde p en la direccion dir: rayo contra la malla real de roca a la altura h sobre el piso
## (la ocupacion de la grilla no conoce el relieve y en salas anchas erraba hasta 1.5 m). Devuelve y = p.y.
func wall_at(p: Vector3, dir: Vector3, margin := 0.3, h := 1.4) -> Vector3:
	var fy: float = level.floor_y(p.x, p.z)
	var a := Vector3(p.x, fy + h, p.z)
	var hit = level.rock_hit(a, a + dir * 14.0)
	if hit == null:
		var q := p
		for i in 120:
			if level.occ_at(q.x, q.z) < 0.5:
				break
			q += dir * 0.05
		return q - dir * margin
	var hp: Vector3 = hit
	return Vector3(hp.x, p.y, hp.z) - dir * margin


## Modelos del rework con el frente en -Y de Blender (+Z en Godot): se giran media vuelta para que el giro
## pedido sea el mismo convenio que el resto de la utileria (frente -Z).
const FRONT_FLIP := ["scoop", "ventilador", "bomba", "refugio_cont", "container_geo", "gruta", "caja_negra", "caja_brlz", "caja_explosivos",
		"telefono_emergencia", "estante_autorrescatador", "gabinete_incendio", "camilla", "botiquin", "transformador", "pizarra", "sensor_gas", "autorrescatador"]


func _sp(name: String, pos: Vector3, rot_y := 0.0, solid := false, over := {}) -> Node3D:
	if name in FRONT_FLIP:
		rot_y += PI
	if P.has(name):
		return spawn(name, pos, rot_y, solid, over)
	push_warning("mine640: falta el prop " + name)
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	return n


# ------------------------------------------------------------------ CONSTRUCCION
func build(lv) -> void:
	level = lv
	P = lv.props
	rng.seed = 6402
	noise.seed = 64
	noise.frequency = 0.9
	body = StaticBody3D.new()
	add_child(body)
	M = {
		"shot": P.textured("shotcrete", Color(1, 1, 1), 0.92, 0.0, 0.5, true, true),
		"shot_new": P.textured("shotcrete", Color(1.12, 1.1, 1.06), 0.9, 0.0, 0.5, true, true),
		"rock": P.textured("rock", Color(1, 1, 1), 0.92, 0.0, 0.3, true, true),
		"trim": P.paint(Color("252C2C")),
		"beam": P.paint(Color("67848C"), 0.5, 1.4),
		"pipe_water": P.pipe_paint(Color(0.2, 0.32, 0.46)),
		"pipe_air": P.pipe_paint(Color("C99B50")),
		"amber": P.flat(Color(0.95, 0.6, 0.15), 0.3, 3.0),
		"paper": P.textured("cardboard", Color(1.35, 1.3, 1.2), 0.95, 0.0, 6.0, false),
	}
	lamp_mat = P.flat(Color(0.95, 0.96, 1.0), 0.3, 0.0)
	emerg_mat = P.flat(Color(1.0, 0.62, 0.25), 0.3, 2.2)
	crystal_mat = StandardMaterial3D.new()
	# berilo rojo: cristal oscuro, muy brillante, con un fulgor interno tenue (no pintura plana)
	crystal_mat.albedo_color = Color(0.2, 0.015, 0.03)
	crystal_mat.roughness = 0.04
	crystal_mat.metallic = 0.35
	crystal_mat.metallic_specular = 0.9
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.7, 0.04, 0.06)
	crystal_mat.emission_energy_multiplier = 0.3
	crystal_mat.rim_enabled = true
	crystal_mat.rim = 0.8
	crystal_mat.rim_tint = 0.8
	crystal_mat.clearcoat_enabled = true
	crystal_mat.clearcoat = 1.0
	_services()
	_station()
	_taller()
	_comedor()
	_cruce()
	_refugio()
	_subestacion()
	_ventilacion()
	_sumidero()
	_geologia()
	_polvorin()
	_galeria7()
	_caverna()
	_frente()
	_grieta()
	_sounds640()
	_extras()
	_polyhaven()
	amb = load("res://game/ambiente640.gd").new()
	add_child(amb)
	amb.build(self)
	for k in bt:
		var bn := String(k).split("|")[0]
		var small: bool = bn.begins_with("gn_") and not bn in ["gn_tubo", "gn_mensula3", "gn_ventilador_aux"]
		var mmi: MultiMeshInstance3D = P.multi(bn, self, bt[k][0], bt[k][1], not small)
		if small:
			mmi.visibility_range_end = 45.0
			mmi.visibility_range_end_margin = 4.0


# ------------------------------------------------------------------ SERVICIOS DE GALERIA
## Tramos rectos de galeria: [desde, hasta] en metros sobre el eje (x fijo o z fijo).
## Cada tramo lleva: ducto de ventilacion colgado al centro-oeste, canerias de aire (amarilla) y agua (azul)
## en mensulas del muro este, cable de poder en colgadores, luminarias LED de red cada 9 m (sin energia al
## llegar), luces de emergencia a bateria cada ~18 m, huellas de scoop y la cuneta de drenaje.
func _services() -> void:
	# galeria de transporte: eje x = 81, de la estacion (z 34.5) al fondo (z 112).
	# REVISION 04: el tramo norte (z 34.5 a 64.5, diez celdas) lo arma galeria_norte.gd con servicios nuevos;
	# el tramo viejo parte en el cruce 4 y deja sus extremos abiertos (run_tap) para empalmar.
	# El ducto de ventilacion parte recien al sur del cruce, en el ventilador auxiliar de la galeria 7.
	net_i = 3                                      # las tres luminarias viejas del tramo norte ya no se crean
	if rng.randf() >= 0.12:                        # la tortuga de emergencia vieja del tramo: misma secuencia al azar
		rng.randf()
	_run(Vector3(81.0, 0, 34.5), Vector3(0, 0, 1), 78.0, Vector3.RIGHT, true, {"from": 10, "duct_from": 13, "tap": "sur"})
	# estocadas y galerias secundarias (eje x)
	_run(Vector3(82.5, 0, 42.0), Vector3(1, 0, 0), 9.0, Vector3.BACK, false, {"tap": "taller", "open_start": ["air", "water"]})
	_run(Vector3(70.5, 0, 51.0), Vector3(1, 0, 0), 9.0, Vector3.BACK, false, {"tap": "comedor", "open_end": ["water"], "trim_end": ["water"]})
	_run_x(69.0, 67.5, 76.5, false)
	_run(Vector3(85.5, 0, 69.0), Vector3(1, 0, 0), 9.0, Vector3.BACK, false, {"tap": "sub"})
	_run_x(69.0, 106.5, 124.5, true)
	_run_x(87.0, 70.5, 79.5, false)
	_run_x(111.0, 67.5, 79.5, false)
	# ductos de ventilacion: del ventilador principal (x 117) por la galeria de ventilacion, la subestacion y
	# el cruce, y despues por toda la galeria de transporte (el aire fresco va hacia las frentes)
	# (18-11) solo el tramo del ventilador principal, que descarga en la entrada de la subestacion; el tramo de
	# la subestacion al cruce terminaba colgando en el aire sin conectar con nada y se quito
	for seg in [[Vector3(117, 0, 69.6), Vector3(107, 0, 69.6)]]:
		_duct(seg[0], seg[1])
	# el cable de la subestacion terminaba suelto en la boca del cruce: cruza la boveda y empalma con el cable de
	# la galeria de transporte, con una manga de empalme y una pendola al techo
	var tsub: Dictionary = run_tap.get("sub", {})
	if tsub.has("cable"):
		var e0: Vector3 = tsub["cable"]
		var cfy: float = level.floor_y(82.2, 69.0)
		var ch: float = minf(cfy + 3.3, ceil_at(82.2, 69.0) - 0.2)
		var jp := Vector3(82.2, ch - 0.18, 69.0)
		level._cable(e0, jp)
		var sleeve := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.022
		sm.bottom_radius = 0.022
		sm.height = 0.16
		sleeve.mesh = sm
		sleeve.material_override = P.mats["M_rubber"]
		sleeve.position = jp
		sleeve.rotation = Vector3(PI * 0.5, 0, 0)
		add_child(sleeve)
		var cyj: float = ceil_at(jp.x, jp.z)
		_flat_box(Vector3(0.008, cyj - jp.y, 0.008), Vector3(jp.x, (cyj + jp.y) * 0.5, jp.z), P.mats["M_galv"])
	GN = load("res://game/galeria_norte.gd").new()
	GN.build(self)


func _run_z(x: float, za: float, zb: float, main: bool) -> void:
	_run(Vector3(x, 0, za), Vector3(0, 0, 1), zb - za, Vector3.RIGHT, main)


func _run_x(z: float, xa: float, xb: float, main: bool) -> void:
	_run(Vector3(xa, 0, z), Vector3(1, 0, 0), xb - xa, Vector3.BACK, main)


## Tramo de servicios a lo largo de 'dir' desde a. Las canerias siguen el muro REAL (rayos contra la malla de
## roca cada 1.5 m): cada punto queda a 12 cm del shotcrete, justo el largo de la mensula, asi nunca atraviesan
## la roca ni quedan colgando lejos del muro. Donde el muro se abre (estocada, cruce) suben con una bajada
## vertical y cruzan colgadas del techo. El tubo es una polilinea continua (sin escalones entre celdas).
func _run(a: Vector3, dir: Vector3, length: float, side: Vector3, main: bool, opt := {}) -> void:
	var from_i := int(opt.get("from", 0))
	var tap := {}
	if opt.has("tap"):
		run_tap[opt["tap"]] = tap
	var yaw := 0.0 if dir.x != 0.0 else PI * 0.5
	var pipe_y := {"air": 1.45, "water": 1.05}
	var high_y := {"air": 3.0, "water": 2.76}
	# el agua cruza siempre 24 cm bajo el aire y sube 26 cm mas adentro del muro: antes, con techo bajo, las dos
	# lineas quedaban a la misma altura y las dos subidas en el mismo punto (se veian fundidas en un solo tubo)
	var roof_gap := {"air": 0.3, "water": 0.54}
	var riser_in := {"air": 0.0, "water": 0.26}
	var n := int(round(length / CELL))
	var op := []
	for i in n:
		var cc0 := a + dir * (i * CELL + CELL * 0.5)
		var cell: Vector2i = level.cell_of(cc0)
		op.append(level.is_open(cell.x + int(side.x), cell.y + int(side.z)))
	var brk_rot := atan2(side.x, side.z) + PI
	for key in ["air", "water"]:
		var over := {"M_steel": M["pipe_air"] if key == "air" else M["pipe_water"]}
		var pts := []                     # polilinea del tubo
		var off := 1.12
		for k in range(2 * from_i, 2 * n + 1):
			var ax := a + dir * (k * CELL * 0.5)
			var fy: float = level.floor_y(ax.x, ax.z)
			var o_here: bool
			var trans := false
			if k % 2 == 1:
				o_here = op[(k - 1) / 2]
			else:
				var l: bool = op[maxi(k / 2 - 1, 0)]
				var r: bool = op[mini(k / 2, n - 1)]
				o_here = l and r
				trans = l != r
			if not o_here:
				# punto en muro: a 12 cm del shotcrete (mensula), medido en el lado cerrado si es transicion
				var mp := ax
				if trans:
					var closed_fwd: bool = not op[mini(k / 2, n - 1)]
					mp = ax + dir * (0.35 if closed_fwd else -0.35)
				var lo := fy + float(pipe_y[key])
				var d_lo := _side_d(mp, lo, side)
				if d_lo < 2.4:
					off = clampf(d_lo - 0.12, 0.6, 2.2)
				if trans:
					var rg: float = roof_gap[key]
					var hi := minf(fy + float(high_y[key]), ceil_at(ax.x + side.x * off, ax.z + side.z * off) - rg)
					var d_hi := _side_d(mp, hi, side)
					if d_hi < 2.4:
						off = minf(off, clampf(d_hi - 0.14, 0.5, 2.2))
						hi = minf(hi, ceil_at(ax.x + side.x * off, ax.z + side.z * off) - rg)
					var closed_fwd2: bool = not op[mini(k / 2, n - 1)]
					var rax := ax + dir * (float(riser_in[key]) * (1.0 if closed_fwd2 else -1.0))
					var p_lo := rax + side * off + Vector3(0, lo, 0)
					var p_hi := rax + side * off + Vector3(0, hi, 0)
					var from_open: bool = op[maxi(k / 2 - 1, 0)]
					if from_i > 0 and k == 2 * from_i:
						pts.append(p_hi)                     # el tramo nuevo llega por arriba y empalma aqui
					elif from_open:
						pts.append(p_hi)
						pts.append(p_lo)
						_batch("mensula", Transform3D(Basis(Vector3.UP, brk_rot), p_lo + side * 0.115))
					else:
						pts.append(p_lo)
						pts.append(p_hi)
						_batch("mensula", Transform3D(Basis(Vector3.UP, brk_rot), p_lo + side * 0.115))
				else:
					var pp := ax + side * off + Vector3(0, lo, 0)
					pts.append(pp)
					if k > 2 * from_i and k < 2 * n:
						_batch("mensula", Transform3D(Basis(Vector3.UP, brk_rot), pp + side * 0.115))
			else:
				# cruce colgado del techo, con su tirante; recto en todo el cruce (la altura mas baja del tramo)
				var hp := ax + side * off
				var top := ceil_at(hp.x, hp.z)
				var y := minf(fy + float(high_y[key]), top - float(roof_gap[key]))
				var kk := k + 1
				while kk <= 2 * n:
					var ok: bool = op[(kk - 1) / 2] if kk % 2 == 1 else (op[maxi(kk / 2 - 1, 0)] and op[mini(kk / 2, n - 1)])
					var axk := a + dir * (kk * CELL * 0.5) + side * off
					var tk := ceil_at(axk.x, axk.z)
					y = minf(y, minf(level.floor_y(axk.x, axk.z) + float(high_y[key]), tk - float(roof_gap[key])))
					if not ok:
						break
					kk += 1
				if pts.size() > 0 and (pts[pts.size() - 1] as Vector3).y > fy + 2.0:
					y = minf(y, (pts[pts.size() - 1] as Vector3).y)
				var pp := Vector3(hp.x, y, hp.z)
				pts.append(pp)
				_flat_box(Vector3(0.012, maxf(0.05, top - y + 0.05), 0.012), pp + Vector3(0, (top - y) * 0.5, 0), P.mats["M_galv"])
		# extremos: la caneria dobla y entra a la roca por un pasamuro (sondaje) con su collarin; si el extremo
		# queda en el cruce alto, sube y entra al techo. Nunca termina cortada en el aire.
		if key in opt.get("trim_end", []):
			pts.pop_back()                             # termina un metro y medio antes: ahi baja el ramal nuevo
		for e in [0, 1]:
			var ep: Vector3 = pts[0] if e == 0 else pts[pts.size() - 1]
			if (e == 0 and (from_i > 0 or key in opt.get("open_start", []))) or (e == 1 and key in opt.get("open_end", [])):
				tap[key + str(e)] = ep                 # extremo abierto: lo empalma galeria_norte.gd
				continue
			var dd := _side_d(ep, ep.y, side)
			var into: Vector3
			var coll: Transform3D
			if dd < 2.5:
				into = ep + side * (dd + 0.25)
				coll = Transform3D(Basis(Vector3.UP, atan2(-side.z, side.x)), ep + side * (dd - 0.015))
			else:
				# entra al techo; el agua avanza 26 cm mas antes de subir, asi las dos subidas no se funden
				var ex := ep + dir * (float(riser_in[key]) * (-1.0 if e == 0 else 1.0))
				if ex.distance_to(ep) > 0.01:
					if e == 0:
						pts.push_front(ex)
					else:
						pts.append(ex)
				var top := ceil_at(ex.x, ex.z)
				into = Vector3(ex.x, top + 0.25, ex.z)
				coll = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(ex.x, top - 0.015, ex.z))
			if e == 0:
				pts.push_front(into)
			else:
				pts.append(into)
			_batch("tapon", coll)
		for j in pts.size() - 1:
			var pa: Vector3 = pts[j]
			var pb: Vector3 = pts[j + 1]
			if pa.distance_to(pb) < 0.02:
				continue
			_batch("tubo", _seg_xf(pa, pb, side), over, key)
	for i in range(from_i, n):
		var c := a + dir * (i * CELL + CELL * 0.5)
		var fy: float = level.floor_y(c.x, c.z)
		var cy := ceil_at(c.x, c.z)
		var cell: Vector2i = level.cell_of(c)
		var open_side: bool = op[i]
		# ducto flexible al otro lado, colgado de cadenas, sin tocar la boveda
		if (main or dir.z != 0.0) and i >= int(opt.get("duct_from", 0)):
			var dy := minf(cy - 0.75, fy + 3.25)
			var dl := _side_d(c, dy, -side)
			var lat := minf(0.75, dl - 0.34) if dl < 3.0 else 0.75
			var dp := c - side * lat
			dy = minf(dy, ceil_at(dp.x, dp.z) - 0.42)
			dp.y = dy
			if not tap.has("duct"):
				tap["duct"] = dp
			_batch("ducto_flex", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(CELL, 1, 1)), dp))
			duct_pts.append([dp, yaw])
			for k in [-0.75, 0.75]:
				_batch("fleje", Transform3D(Basis(Vector3.UP, yaw), dp + dir * k))
		# cable de poder: sigue al muro (6 cm del shotcrete) o cruza en catenaria alta
		var ends := []
		for e in [-0.5, 0.5]:
			var bp: Vector3 = c + dir * (CELL * float(e))
			var bfy: float = level.floor_y(bp.x, bp.z)
			var cyb := ceil_at(bp.x, bp.z)
			var ch := minf(bfy + (3.3 if open_side else 2.35), cyb - 0.2)
			var dc := _side_d(bp - dir * (0.3 * signf(float(e))), ch, side)
			var lat := clampf(dc - 0.06, 0.6, 2.2) if dc < 2.4 else 1.2
			ends.append(bp + side * lat + Vector3(0, ch, 0))
		if not tap.has("cable"):
			tap["cable"] = ends[0]
		if not open_side:
			# el cable apoya en el colgador del medio (antes colgaba en catenaria por debajo y el gancho quedaba
			# vacio en el muro)
			var mid: Vector3 = (ends[0] + ends[1]) * 0.5
			level._cable(ends[0], mid)
			level._cable(mid, ends[1])
			_batch("colgador", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, 0.5, 1)), mid + Vector3(0, 0.12, 0)))
		else:
			level._cable(ends[0], ends[1])
		# luminaria de red cada 9 m (al centro, colgada del techo) y de emergencia cada 18 m (muro opuesto)
		if i % 3 == 1:
			_net_light(Vector3(c.x, cy - 0.45, c.z) - side * 0.2, cy, dir.z != 0.0)
		if i % 6 == 4 and not level.is_open(cell.x - int(side.x), cell.y - int(side.z)):
			_emergency(wall_at(c, -side, 0.12, 2.15) + Vector3(0, fy + 2.15, 0), atan2(side.x, side.z))
		# huellas de scoop y cuneta de drenaje
		_decal("decal_huellas", Vector3(c.x, fy, c.z), Vector3(CELL + 0.2, 0.6, 1.1), Vector3(0, yaw, 0), 0.85 if main else 0.6)
		if main:
			var dw := wall_at(c, -side, 0.35, 0.3)
			_decal("decal_humedad", Vector3(dw.x, fy, dw.z), Vector3(0.45, 0.5, CELL + 0.2) if dir.z != 0.0 else Vector3(CELL + 0.2, 0.5, 0.45), Vector3.ZERO, 0.7, Color(0.6, 0.55, 0.5))


## Distancia horizontal desde el eje (p a la altura y) hasta la roca en direccion d; 9 si no hay roca cerca.
func _side_d(p: Vector3, y: float, d: Vector3) -> float:
	var a0 := Vector3(p.x, y, p.z)
	var hit = level.rock_hit(a0, a0 + d * 6.0)
	if hit == null:
		return 9.0
	return a0.distance_to(hit)


## Transformacion de un tramo de tubo (modelo de 1 m en X) que va de pa a pb.
func _seg_xf(pa: Vector3, pb: Vector3, side: Vector3) -> Transform3D:
	var v := pb - pa
	var L := v.length()
	var x := v / L
	var up := Vector3.UP if absf(x.y) < 0.9 else side
	var z := x.cross(up).normalized()
	var y := z.cross(x).normalized()
	return Transform3D(Basis(x * L, y, z), (pa + pb) * 0.5)


func _duct(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	var n := int(ceil(L / CELL))
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var cy := ceil_at(p.x, p.z)
		var fy: float = level.floor_y(p.x, p.z)
		var y := minf(cy - 0.75, fy + 3.25)
		_batch("ducto_flex", Transform3D(Basis.from_scale(Vector3(L / n, 1, 1)), Vector3(p.x, y, p.z)))
		# cadena de suspension hasta un perno del techo (antes el ducto no tenia de donde colgar)
		var hy: float = ceil_at(p.x, p.z)
		_flat_box(Vector3(0.012, hy - y - 0.25, 0.012), Vector3(p.x, (hy + y + 0.25) * 0.5, p.z), P.mats["M_galv"])
		_flat_box(Vector3(0.1, 0.012, 0.1), Vector3(p.x, hy - 0.006, p.z), P.mats["M_galv"])


## Luminaria LED de red: cuelga de dos cadenas a pernos del techo; sin energia queda apagada.
func _net_light(p: Vector3, cy: float, along_z: bool, shadow := -1) -> SpotLight3D:
	var n := _sp("luz_lineal", p, PI * 0.5 if along_z else 0.0, false, {"M_light_cool": lamp_mat})
	for s in [-0.45, 0.45]:
		var off := Vector3(0, 0, s) if along_z else Vector3(s, 0, 0)
		_flat_box(Vector3(0.012, cy - p.y, 0.012), p + off + Vector3(0, (cy - p.y) * 0.5, 0), P.mats["M_galv"])
	var sl := SpotLight3D.new()
	sl.light_color = Color(0.93, 0.95, 1.0)
	sl.light_energy = 2.6
	sl.spot_range = 11.0
	sl.spot_angle = 72.0
	sl.spot_attenuation = 0.85
	if shadow < 0:
		sl.shadow_enabled = net_i % 3 == 0
		net_i += 1
	else:
		sl.shadow_enabled = shadow == 1
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 26.0
	sl.distance_fade_shadow = 14.0
	sl.rotation.x = -PI * 0.5
	sl.position = p + Vector3(0, -0.08, 0)
	sl.visible = false
	add_child(sl)
	plights.append([sl, 2.6, p])
	var _u = n
	return sl


## Luz de emergencia a bateria: tortuga ambar en el muro, tenue; una de cada tantas parpadea o esta muerta.
## Herramienta parada y apoyada contra el muro este del cruce (+x): se inclina 'ang' hacia el muro, el pie queda
## en el piso y la punta de arriba toca la roca medida a esa altura.
func _lean_tool(name: String, z: float, ang: float, ph := false, cx := 81.0, stand := 0.0) -> Node3D:
	var fy: float = level.floor_y(cx, z)
	var n: Node3D = _ph(name, Vector3(cx - 1.0, fy, z), 0.0) if ph else P.spawn(name, self, Vector3(cx - 1.0, fy, z), PI * 0.5)
	if n == null:
		return null
	n.rotation.z = stand - ang
	n.set_meta("nofit", true)          # el ajuste automatico la pegaba al muro y la hundia en la roca
	n.set_meta("apoyado", true)
	if ph:
		n.rotation.y = PI * 0.5
	var ab := AABB()
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)              # en la biblioteca la malla suele ser el nodo raiz
	for mi in meshes:
		var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = wb if first else ab.merge(wb)
		first = false
	if first:
		return n
	var top_h: float = ab.end.y - fy
	# el muro sobresale abajo (zocalo): se toma el punto mas saliente entre el piso y la punta
	var wx: float = 99.0
	for hh in [0.1, top_h * 0.33, top_h * 0.66, top_h - 0.05]:
		wx = minf(wx, wall_at(Vector3(cx, 0, z), Vector3.RIGHT, 0.0, hh).x)
	n.global_position += Vector3(wx - 0.04 - ab.end.x, fy + 0.005 - ab.position.y, 0)
	return n


## AABB en coordenadas de mundo de todas las mallas de un nodo.
func _world_aabb(n: Node3D) -> AABB:
	var ab := AABB(n.global_position, Vector3.ZERO)
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for mi in meshes:
		var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = wb if first else ab.merge(wb)
		first = false
	return ab


## (19-11) Herramienta de mango apoyada contra el costado este de un tambor: el mango (eje Y del modelo) se
## inclina 'ang' hacia el tambor, la cabeza queda tangente al manto y el pie del mango toca el piso.
func _lean_on_drum(name: String, drum: Vector3, ang: float) -> Node3D:
	var fy: float = level.floor_y(drum.x + 0.5, drum.z)
	var n: Node3D = P.spawn(name, self, Vector3(drum.x + 0.6, fy, drum.z), 0.0)
	if n == null:
		return null
	var la: AABB = P.aabb_of(name)
	var yaw := PI * 0.5 if la.size.x > la.size.z else 0.0       # la cabeza a lo largo de z (tangente al tambor)
	n.basis = Basis(Vector3.BACK, ang) * Basis(Vector3.UP, yaw)
	n.set_meta("nofit", true)
	n.set_meta("apoyado", true)
	var da: AABB = P.aabb_of("tambor")
	var r := maxf(da.size.x, da.size.z) * 0.5
	var ab := _world_aabb(n)
	n.global_position += Vector3(drum.x + r + 0.005 - ab.position.x, fy + 0.005 - ab.position.y, drum.z - ab.get_center().z)
	return n


## (19-11) Objeto sobre una repisa: su lado largo a lo largo de la repisa, centrado y apoyado en la tabla
## (si no cabe en la repisa se achica un poco; la maleta salia por detras del estante y flotaba contra el muro).
func _on_shelf(name: String, center: Vector3, w: float, d: float, yaw: float, jitter := 0.0) -> Node3D:
	var n: Node3D = _sp(name, center, yaw)
	if n == null:
		return null
	n.set_meta("nofit", true)
	var ab := _world_aabb(n)
	if ab.size.z > ab.size.x:
		n.rotation.y += PI * 0.5
		ab = _world_aabb(n)
	var k := minf(1.0, minf(w / maxf(ab.size.x, 0.01), d / maxf(ab.size.z, 0.01)))
	if k < 1.0:
		n.scale *= k
		ab = _world_aabb(n)
	n.global_position += Vector3(center.x + jitter - ab.get_center().x, center.y + 0.004 - ab.position.y, center.z - ab.get_center().z)
	return n


func _emergency(p: Vector3, rot: float) -> void:
	# (18-11) se pega a la roca a SU altura: el muro se medía a 1,4 m y a 2,4 m la boveda ya se aleja, y la
	# tortuga quedaba flotando a 20-40 cm de la pared. La base de la luz esta 6 cm detras de su origen.
	var fwd := Vector3(-sin(rot), 0, -cos(rot))
	var hit = level.rock_hit(p + fwd * 0.6, p - fwd * 2.5)
	if hit == null:
		# sin muro detras (cayo en un vano o en la boca de una galeria): se corre a lo largo del muro hasta la roca
		var tan := Vector3(fwd.z, 0, -fwd.x)
		for k in range(1, 9):
			for sg in [1.0, -1.0]:
				var q: Vector3 = p + tan * (0.5 * k * float(sg))
				hit = level.rock_hit(q + fwd * 0.6, q - fwd * 2.5)
				if hit != null:
					break
			if hit != null:
				break
	if hit != null:
		p = (hit as Vector3) + fwd * 0.06
	_sp("luz_tortuga", p, rot, false, {"M_light_warm": emerg_mat})
	# (L06) rotulo: las luces de emergencia tienen bateria propia, por eso siguen encendidas sin la red
	var bd := Vector3(-sin(rot), 0, -cos(rot))
	var bl := Label3D.new()
	bl.text = "BATERÍA 3 h"
	bl.font = level.sign_font(true)
	bl.font_size = 24
	bl.pixel_size = 0.0005
	bl.modulate = Color(0.12, 0.12, 0.12)
	bl.position = p + bd * 0.075 + Vector3(0, -0.105, 0)
	bl.rotation.y = atan2(bd.x, bd.z)
	add_child(bl)
	var r := rng.randf()
	if r < 0.12:
		return                                  # bateria agotada
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 0.55
	l.omni_range = 7.0
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.position = p + Vector3(-sin(rot), -0.1, -cos(rot)) * 0.2
	add_child(l)
	emerg.append([l, 0.55, 1 if r > 0.85 else 0, rng.randf() * 10.0])


# ------------------------------------------------------------------ NOTAS
## Nota de papel apoyada o clavada: hoja con textura de papel y el texto en tinta (Label3D minusculo) +
## interaccion que abre la hoja en grande (ui.gd, ui_mode "note").
func note(pos: Vector3, rot: Vector3, title: String, text: String, style := "mano", paper := "papel_rayas", size := Vector2(0.21, 0.27)) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation = rot
	add_child(root)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/notes/%s.png" % paper)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# hoja apenas curvada (no es una lamina plana perfecta)
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	var st := SurfaceTool.new()
	st.create_from(pm, 0)
	var arr := st.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var v := vs[i]
		v.y += (v.x / size.x) * (v.x / size.x) * 0.012 + (1.0 + sin(v.z * 20.0)) * 0.0015     # nunca bajo la cubierta
		vs[i] = v
	arr[Mesh.ARRAY_VERTEX] = vs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# tinta: el comienzo del texto, chico (se lee de cerca)
	var ink := Label3D.new()
	ink.text = _wrap(text.substr(0, 260), 34)
	ink.font = load(PAPER_FONTS.get(style, PAPER_FONTS["mano"]))
	ink.font_size = 48
	ink.pixel_size = size.x / 1500.0
	ink.modulate = Color(0.12, 0.16, 0.32) if style in ["mano", "apuro"] else Color(0.1, 0.1, 0.1)
	ink.shaded = true
	ink.double_sided = false
	ink.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ink.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	ink.rotation = Vector3(-PI * 0.5, 0, 0)
	ink.position = Vector3(-size.x * 0.4, 0.003, -size.y * 0.32)
	ink.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	root.add_child(ink)
	var sb := _inter(root, Vector3(size.x + 0.06, 0.06, size.y + 0.06), Vector3.ZERO,
			{"kind": "note", "name": "Leer: " + title, "title": title, "text": text, "style": style, "paper": paper}, false)
	sb.set_meta("outline_node", mi)
	return root


func _wrap(s: String, w: int) -> String:
	var out := ""
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			if line.length() + word.length() + 1 > w:
				out += line + "\n"
				line = word
			else:
				line = word if line == "" else line + " " + word
		out += line + "\n"
	return out


## Hoja apoyada sobre un mueble (pedido del usuario: ninguna nota pegada al muro). Con board = true va en un
## portapapeles de carton prensado con su pinza, como los registros y formularios de faena.
func desk_note(pos: Vector3, yaw: float, title: String, text: String, style := "mano", paper := "papel_rayas", board := false) -> Node3D:
	var n := note(pos + Vector3(0, 0.008 if board else 0.002, 0), Vector3(0, yaw, 0), title, text, style, paper)
	n.set_meta("desknote", 0.009 if board else 0.003)
	if board:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.235, 0.005, 0.325)
		b.mesh = bm
		b.material_override = P.mats["M_kraft_dark"]
		b.position = Vector3(0, -0.0045, -0.012)
		n.add_child(b)
		var clip := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.1, 0.014, 0.03)
		clip.mesh = cm
		clip.material_override = P.mats["M_steel"]
		clip.position = Vector3(0, 0.006, -0.145)
		n.add_child(clip)
	return n


## Hoja clavada al muro con un clip o una chinche (rot_y = hacia donde mira la hoja).
func wall_note(pos: Vector3, rot_y: float, title: String, text: String, style := "mano", paper := "papel_rayas") -> Node3D:
	var n := note(pos, Vector3(PI * 0.5, rot_y, 0), title, text, style, paper)
	n.set_meta("wallnote", true)
	n.rotation = Vector3.ZERO
	n.rotation_order = EULER_ORDER_YXZ
	n.rotation = Vector3(PI * 0.5, rot_y, rng.randf_range(-0.05, 0.05))
	var pin := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.008
	sm.height = 0.012
	pin.mesh = sm
	pin.material_override = P.mats["M_plastic_red"]
	pin.position = Vector3(0, 0.006, -0.11)
	n.add_child(pin)
	return n


# ------------------------------------------------------------------ ESTACION DEL PIQUE
func _station() -> void:
	var c := Vector3(81, 0, 30)
	var fy: float = level.floor_y(c.x, c.z)
	# PIQUE Y JAULA 1: el jugador baja en la jaula desde la estacion de arriba (world._descend). El techo y el
	# piso de roca se abren en la boca del pique (level.ceil_holes): arriba el pique revestido con collar, abajo
	# el pozo con agua. Guias de acero, barandas y la reja de la estacion. La jaula (jaula.gd) queda en el nivel
	# hasta que uno se aleja: entonces se cierra y sube sola, y su luz se pierde arriba.
	_shaft(fy)
	level._sign("JAULA 1  ·  NIVEL -640", Vector3(81, 4.3, SHAFT_Z1 + 0.51), 0.0, Color(0.92, 0.8, 0.45), 64, 0.0016, true, "collar")
	level._sign("RETORNO AUTOMÁTICO: SIN CARGA POR 90 s\nLA JAULA VUELVE A SUPERFICIE.", Vector3(81, 3.78, SHAFT_Z1 + 0.51), 0.0, Color(0.9, 0.88, 0.82), 40, 0.0017, true, "collar")
	# puesto del senalero: telefono del pique, tablero de senales y el registro en el portapapeles
	var wx := wall_at(c + Vector3(0, 0, -2.0), Vector3.LEFT, 0.12).x
	phone_node = _sp("telefono_emergencia", Vector3(wx, fy + 1.15, 28.0), -PI * 0.5)
	_inter(phone_node, Vector3(0.6, 0.8, 0.4), Vector3(0, 0.3, 0), {"kind": "phone", "name": "Usar el teléfono del pique"}, false)
	level._poster("poster_telefono", Vector3(wx + 0.02, fy + 1.55, 29.1), PI * 0.5, Vector2(0.3, 0.4))
	_sp("tablero_ventilacion", Vector3(wx, fy + 1.3, 31.0), -PI * 0.5)
	# mesa del senalero: un cajon de madera con la silla al lado; el registro queda encima en su portapapeles
	var sen := onf(Vector3(wx + 0.62, 0, 32.0))
	_sp("caja_madera", sen, 0.08, true)
	_sp("silla_plegable", onf(Vector3(wx + 0.75, 0, 32.95)), PI + 0.3, true)
	desk_note(sen + Vector3(0.02, 0.54, 0.0), PI * 0.5 + 0.12, "Registro de la jaula 1", "REGISTRO DE LA JAULA 1 · NIVEL -640\n\n22:00  Baja el turno C completo: Galen, Opalinski, Talbot, Kobel, Paz, Litvak. Baja PERFO-2.\n22:40  Baja una caja sellada para geología, firmada por Cinabar.\n01:15  Sube vacía para el cambio de baterías.\n03:12  Se corta la señal del -640. La jaula estaba arriba, en la estación de acceso, y ahí se quedó.\n03:31  Baja el jefe de mina, solo.\n\nNadie anotó la subida del turno.", "impreso", "papel_form", true)
	# estante de autorrescatadores, extintor, gabinete de incendio, plano de evacuacion y senal del nivel
	var ex := wall_at(c, Vector3.RIGHT, 0.2).x
	_sp("estante_autorrescatador", Vector3(ex, fy, 28.2), PI * 0.5, true)
	_sp("extintor", Vector3(ex + 0.05, fy + 0.9, 30.5), PI * 0.5)
	_sp("gabinete_incendio", Vector3(ex, fy + 0.6, 32.0), PI * 0.5)
	level._poster("poster_evac640", Vector3(ex - 0.02, fy + 1.6, 30.1), -PI * 0.5, Vector2(0.88, 0.69))
	level._poster("poster_casco640", Vector3(wx + 0.02, fy + 1.6, 33.0), PI * 0.5, Vector2(0.3, 0.4))
	level._sign("NIVEL -640\nGALERÍA DE TRANSPORTE  ↓", Vector3(81, fy + 3.0, 34.0), PI, Color(0.92, 0.8, 0.45), 96, 0.0011, true, "wall")
	# carga en tarima a la espera de subir, tambores y una banca
	_sp("banca", onf(Vector3(84.2, 0, 32.8)), 0.0, true)
	# carga lista para subir: dos corridas de tres cajas y dos encima, apoyadas en la cara de la tarima (antes
	# cada caja tomaba la altura del piso bajo ella y quedaba hundida en la madera), amarradas con zuncho
	var pal := onf(Vector3(77.0, 0, 26.9))
	var ptop: float = pal.y + 0.14
	for row in [-0.19, 0.19]:
		for k in 3:
			_sp("caja_carton", Vector3(77.0 + (k - 1) * 0.5, ptop, 26.9 + row), rng.randf_range(-0.03, 0.03))
	for k in 2:
		_sp("caja_carton", Vector3(77.0 + (k - 0.5) * 0.5, ptop + 0.286, 26.9), PI * 0.5 + rng.randf_range(-0.03, 0.03))
	# zuncho alrededor de la corrida de abajo (pasa bajo las dos cajas de encima)
	for zx in [76.5, 77.5]:
		_flat_box(Vector3(0.016, 0.004, 0.71), Vector3(zx, ptop + 0.282, 26.9), P.mats["M_carbon"])
		for sz in [-1.0, 1.0]:
			_flat_box(Vector3(0.016, 0.282, 0.004), Vector3(zx, ptop + 0.141, 26.9 + sz * 0.352), P.mats["M_carbon"])
	_col_support(Vector3(1.6, 0.72, 0.8), pal + Vector3(0, 0.36, 0))
	level._barrel(Vector3(76.0, 0, 32.6))
	level._barrel(Vector3(76.6, 0, 33.2))
	_decal("decal_aceite", onf(Vector3(80.0, 0, 31.0)), Vector3(1.2, 0.5, 0.9), Vector3(0, 0.5, 0), 0.7)
	# luces de emergencia de la estacion
	_emergency(Vector3(wx + 0.1, fy + 2.6, 33.0), -PI * 0.5)
	_emergency(Vector3(ex - 0.1, fy + 2.6, 27.5), PI * 0.5)
	_net_light(Vector3(79.0, ceil_at(79, 30) - 0.5, 30.0), ceil_at(79, 30), true)
	_net_light(Vector3(84.0, ceil_at(84, 30) - 0.5, 30.0), ceil_at(84, 30), true)


const SHAFT_X0 := 79.4
const SHAFT_X1 := 82.6
const SHAFT_Z0 := 25.2
const SHAFT_Z1 := 28.3
const SHAFT_TOP := 17.0
const SHAFT_PIT := -4.2
const CAGE_Y := 6.3


## Barra cilindrica de a a b (cables, tirantes, cadenas).
func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	parent.add_child(mi)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return mi


func _shaft(fy: float) -> void:
	var root := Node3D.new()
	root.name = "Pique1"
	add_child(root)
	var conc: Material = level.mats["concrete"]
	var steel: Material = P.mats["M_steel_dark"]
	var galv: Material = P.mats["M_galv"]
	var paint: Material = P.paint(Color(0.62, 0.42, 0.1), 0.6, 1.4)
	var cx := (SHAFT_X0 + SHAFT_X1) * 0.5
	var cz := (SHAFT_Z0 + SHAFT_Z1) * 0.5
	var wx := SHAFT_X1 - SHAFT_X0
	var wz := SHAFT_Z1 - SHAFT_Z0
	var T := 0.25
	# revestimiento de hormigon: sobre el techo y bajo el piso (en la estacion el pique queda abierto, con
	# las guias a la vista y cercado por la reja y dos barandas)
	for seg in [[3.9, SHAFT_TOP], [SHAFT_PIT, -0.1]]:
		var hh: float = seg[1] - seg[0]
		var my: float = (seg[0] + seg[1]) * 0.5
		_sbox_c(root, Vector3(T, hh, wz + 2 * T), Vector3(SHAFT_X0 - T * 0.5, my, cz), conc)
		_sbox_c(root, Vector3(T, hh, wz + 2 * T), Vector3(SHAFT_X1 + T * 0.5, my, cz), conc)
		_sbox_c(root, Vector3(wx, hh, T), Vector3(cx, my, SHAFT_Z0 - T * 0.5), conc)
		_sbox_c(root, Vector3(wx, hh, T), Vector3(cx, my, SHAFT_Z1 + T * 0.5), conc)
	_sbox_c(root, Vector3(wx + 2 * T, 0.3, wz + 2 * T), Vector3(cx, SHAFT_TOP, cz), P.mats["M_steel_dark"])
	# collar del techo: anillo de hormigon que tapa el borde de la roca
	var C := 0.72
	# (25-11) 2 cm hacia afuera: su cara interior coincidia con la del revestimiento y parpadeaba
	for e in [[Vector3(wx + 2 * C, 0.9, C), Vector3(cx, 4.3, SHAFT_Z0 - C * 0.5 - 0.02)], [Vector3(wx + 2 * C, 0.9, C), Vector3(cx, 4.3, SHAFT_Z1 + C * 0.5 + 0.02)],
			[Vector3(C, 0.9, wz), Vector3(SHAFT_X0 - C * 0.5 - 0.02, 4.3, cz)], [Vector3(C, 0.9, wz), Vector3(SHAFT_X1 + C * 0.5 + 0.02, 4.3, cz)]]:
		_sbox_c(root, e[0], e[1], conc)
	# brocal del piso: solera de hormigon alrededor del pozo, con su borde pintado
	for e in [[Vector3(wx + 2 * C, 0.24, C), Vector3(cx, fy + 0.02, SHAFT_Z0 - C * 0.5)], [Vector3(wx + 2 * C, 0.24, C), Vector3(cx, fy + 0.02, SHAFT_Z1 + C * 0.5)],
			[Vector3(C, 0.24, wz), Vector3(SHAFT_X0 - C * 0.5, fy + 0.02, cz)], [Vector3(C, 0.24, wz), Vector3(SHAFT_X1 + C * 0.5, fy + 0.02, cz)]]:
		_sbox_c(root, e[0], e[1], conc)
	var yel: Material = P.paint(Color(0.85, 0.62, 0.08), 0.6, 1.0)
	_sbox_c(root, Vector3(wx, 0.03, 0.08), Vector3(cx, fy + 0.155, SHAFT_Z1 + 0.04), yel)
	# fondo del pozo: agua negra y quieta
	var agua := StandardMaterial3D.new()
	agua.albedo_color = Color(0.02, 0.025, 0.025)
	agua.roughness = 0.04
	agua.metallic = 0.2
	_sbox_c(root, Vector3(wx, 0.05, wz), Vector3(cx, SHAFT_PIT + 0.9, cz), agua)
	# guias de acero (en los costados este y oeste) y anillos de vigas cada 3 m
	var gx := 1.42
	for sx in [-1.0, 1.0]:
		_sbox_c(root, Vector3(0.1, SHAFT_TOP - SHAFT_PIT - 1.0, 0.14), Vector3(cx + sx * (gx + 0.05), (SHAFT_TOP + SHAFT_PIT + 1.0) * 0.5, cz), steel)
	var y := SHAFT_PIT + 1.6
	while y < SHAFT_TOP - 0.5:
		if y < -0.3 or y > 4.9:
			for e in [[Vector3(wx, 0.164, 0.1), Vector3(cx, y, SHAFT_Z0 + 0.05)], [Vector3(wx, 0.164, 0.1), Vector3(cx, y, SHAFT_Z1 - 0.05)],
					[Vector3(0.1, 0.16, wz), Vector3(SHAFT_X0 + 0.05, y, cz)], [Vector3(0.1, 0.16, wz), Vector3(SHAFT_X1 - 0.05, y, cz)]]:
				_sbox_c(root, e[0], e[1], steel)
			for sx in [-1.0, 1.0]:
				_sbox_c(root, Vector3(0.12, 0.12, 0.3), Vector3(cx + sx * (gx + 0.12), y, cz), steel)
		y += 3.0
	# en la estacion las guias se sujetan al hormigon con ménsulas a 1 y 3 m
	for yy in [fy + 1.0, fy + 3.0]:
		for sx in [-1.0, 1.0]:
			_sbox_c(root, Vector3(0.14, 0.1, 0.1), Vector3(cx + sx * (gx + 0.15), yy, cz), steel)
	# reja de la estacion (sube para abrir); queda abierta: el jugador llega en la jaula
	station_gate = Jaula.landing_gate(root, wx - 0.1, paint, galv, P.mats["M_plastic_red"])
	station_gate.position = Vector3(cx, fy, SHAFT_Z1 + 0.06)
	# barandas este y oeste: postes, pasamanos y malla hasta la roca del muro norte
	for sx in [-1.0, 1.0]:
		var fx: float = cx + sx * (wx * 0.5 + 0.05)
		for pz in [SHAFT_Z0 + 0.35, cz, SHAFT_Z1 + 0.06]:
			_sbox_c(root, Vector3(0.07, 2.2, 0.07), Vector3(fx, fy + 1.24, pz), paint)
		for yy in [fy + 0.2, fy + 1.1, fy + 2.3]:
			_sbox_c(root, Vector3(0.05, 0.06, wz - 0.2), Vector3(fx, yy, cz + 0.08), paint)
		var fm := _quad_mesh(Vector3(fx, fy + 0.2, SHAFT_Z0 + 0.35), Vector3(0, 0, wz - 0.3), Vector3(0, 2.1, 0), 1, 1, M_malla())
		fm.reparent(root, false)
		_col_box(Vector3(0.12, 3.0, wz + 0.2), Vector3(fx, fy + 1.5, cz))
	# el brocal se pisa: suelo firme donde la roca del piso quedo abierta (el pozo lo cierra la reja)
	_col_box(Vector3(wx + 2 * C, 0.6, wz + 2 * C), Vector3(cx, fy - 0.16, cz))
	# --- la jaula: llega con el jugador y queda en la estacion con la puerta sur abierta; cuando uno se va,
	# se cierra y sube sola (ver _update, evento "cage")
	var j = Jaula.new()
	root.add_child(j)
	j.position = Vector3(cx, fy + 0.06, cz)
	j.rope_top = SHAFT_TOP
	j.tail_y = SHAFT_PIT + 1.0
	j.build(P, paint, emerg_mat)
	j.door_now(1, true)
	cage_node = j
	cage_light = j.light
	Jaula.gate_move(station_gate, true, 0.01)
	# senal de la estacion bajo el collar: luz de emergencia
	_sp("luz_tortuga", Vector3(cx + 1.3, 4.05, SHAFT_Z1 + 0.5), PI, false, {"M_light_warm": emerg_mat}).set_meta("nofit", true)


const CAGE_RETURN_S := 90.0
var cage_idle := 0.0


func _cage_leaves(w) -> void:
	var j = cage_node
	var gp: Vector3 = station_gate.global_position + Vector3(0, 1.0, 0)

	w.play3d("puerta_corredera", gp, -6.0, 0.8)
	j.set_door(1, false, 1.2)
	await Jaula.gate_move(station_gate, false, 1.8).finished
	w.play3d("cerrojo", gp, -4.0, 0.75)
	await get_tree().create_timer(1.2).timeout
	w.play3d("jaula_llega", j.global_position + Vector3(0, 2.0, 0), -6.0, 0.9)
	var y0: float = j.global_position.y
	var tw := create_tween()
	tw.tween_method(func(v: float): j.set_y(v), y0, CAGE_Y, 9.0).set_trans(Tween.TRANS_SINE)
	await tw.finished
	w.play3d("metal_cruje", j.global_position + Vector3(0, 1.5, 0), -8.0, 0.9)
	await get_tree().create_timer(1.3).timeout
	cage_light.visible = false


func M_malla() -> StandardMaterial3D:
	if not M.has("malla"):
		var malla := StandardMaterial3D.new()
		malla.albedo_texture = load("res://textures/env/malla.png")
		malla.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		malla.alpha_scissor_threshold = 0.5
		malla.uv1_triplanar = true
		malla.uv1_world_triplanar = true
		malla.metallic = 0.6
		malla.roughness = 0.5
		malla.cull_mode = BaseMaterial3D.CULL_DISABLED
		M["malla"] = malla
	return M["malla"]


func _sbox_c(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ TALLER
func _taller() -> void:
	# sala x 91.5..106.5, z 34.5..49.5; entra por el oeste en z 42
	var c := Vector3(99, 0, 42)
	var fy: float = level.floor_y(c.x, c.z)
	# scoop LHD en mantencion, con el balde apoyado en el piso y un tambor de aceite al lado
	# (19-11) corrido al lado sur (a la derecha al entrar): con todo al norte la sala se veia amontonada
	# pintura gastada real (ambientCG PaintedMetal001) con barro abajo y polvo arriba
	var spm := ShaderMaterial.new()
	spm.shader = load("res://game/scoop_paint.gdshader")
	spm.set_shader_parameter("paint_tex", load("res://textures/env/scoop_paint.png"))
	spm.set_shader_parameter("paint_n", load("res://textures/env/scoop_paint_n.png"))
	spm.set_shader_parameter("paint_orm", load("res://textures/env/scoop_paint_orm.png"))
	spm.set_shader_parameter("mud_tex", load("res://textures/env/mud.png"))
	var scoop := _sp("scoop", onf(Vector3(99.8, 0, 44.2)), PI * 0.5 + 0.05, true, {"M_sodio": spm})
	_dirty(scoop, Vector3(2.8, 1.1, 9.8), 0.55)
	for sx in [-1.0, 1.0]:
		var lb := _stencil("LHD-06", 120, Color(0.1, 0.09, 0.08))
		scoop.add_child(lb)
		lb.position = Vector3(sx * 1.08, 1.25, -2.3)
		lb.rotation.y = sx * PI * 0.5
	_decal("decal_aceite", onf(Vector3(99.3, 0, 44.8)), Vector3(2.4, 0.5, 1.8), Vector3(0, 0.3, 0), 0.85)
	# (L07) el fluido hidraulico de la faena viene tenido de rojo para ver las fugas: mancha roja bajo el cilindro
	# del balde (la misma que se vera bajo PERFO-2); el tambor rojo esta en la batea antiderrame (_extras)
	_decal("decal_fluido", onf(Vector3(100.5, 0, 45.5)), Vector3(0.9, 0.5, 0.7), Vector3(0, 0.8, 0), 0.7)
	_decal("decal_huellas", onf(Vector3(95.5, 0, 44.4)), Vector3(6.0, 0.6, 1.3), Vector3.ZERO, 0.8)
	level._barrel(Vector3(96.3, 0, 36.4))
	# banco de trabajo contra el muro norte, panel de herramientas, la picota colgada y la cinta
	var nz := wall_at(Vector3(99, 0, 40), Vector3.FORWARD, 0.4).z
	var ws := onf(Vector3(97.0, 0, nz + 0.45))
	workbench_open(_sp("banco_trabajo", ws, PI, true), [["chocolate"], [], ["sardinas"]],
			["Llaves y dados sueltos.", "Repuestos del scoop: filtros y mangueras.", "Trapos con grasa."])     # (25-11 b)
	tool_board(_sp("panel_herramientas", ws + Vector3(0, 1.1, -0.35), PI))   # (25-11) herramientas escaneadas
	level._toolbox(ws + Vector3(0.55, 0.9, 0.0), PI + 0.2, ["cinta"])
	# (19-11) la picota apoyada contra el costado del tambor oxidado (lado este): el pie del mango en el piso
	# y la cabeza descansando en el manto del tambor, a la vista al entrar
	var pk: Node3D = _lean_on_drum("picota_moderna", Vector3(96.3, 0, 36.4), 0.33)
	var pab := _world_aabb(pk)
	var sb: StaticBody3D = level._inter(pab.get_center(), pab.size + Vector3(0.04, 0.04, 0.04), {"kind": "pick", "name": "picota"}, false)
	sb.set_meta("outline_node", pk)
	sb.set_meta("prop_node", pk)
	# (18-11) la cizalla ya no esta aqui: quedo en el polvorin, junto a la mesa de registro
	# casco que se cae del estante cuando uno entra (susto chico, nada mas)
	var sh := onf(Vector3(103.6, 0, nz + 0.4))
	for sx in [-0.45, 0.45]:
		for sz in [-0.2, 0.2]:
			_flat_box(Vector3(0.04, 1.8, 0.04), sh + Vector3(sx, 0.9, sz), P.mats["M_steel_dark"])
	for sy in [0.12, 0.7, 1.28, 1.76]:
		_flat_box(Vector3(0.94, 0.03, 0.48), sh + Vector3(0, sy, 0), P.mats["M_galv"])
	_col_support(Vector3(0.95, 1.8, 0.5), sh + Vector3(0, 0.9, 0))
	# (19-11) cada cosa centrada en su repisa (la maleta salia por detras del estante y flotaba contra el muro)
	_on_shelf("caja_carton", sh + Vector3(0, 0.135, 0), 0.86, 0.42, 0.0, -0.12)
	_on_shelf("bateria", sh + Vector3(0, 0.715, 0), 0.86, 0.42, 0.0, 0.18)
	_on_shelf("maleta", sh + Vector3(0, 1.295, 0), 0.86, 0.42, 0.0)
	# casco solo, en una repisa de esquina junto a la entrada del taller: se cae cuando uno lo mira (susto chico)
	_corner_helmet()
	# orden de trabajo del scoop sobre el banco, en su portapapeles
	desk_note(ws + Vector3(-0.45, 0.9, 0.08), PI + 0.18, "Orden de trabajo del scoop", "ORDEN DE TRABAJO N° 4471\nEquipo: scoop LHD-06\nFalla: freno de estacionamiento se suelta solo.\n\nObs. del mecánico (A. Kobel): cambié el sensor y el relé. El freno quedó bien, pero la radio del equipo se llena de estática cada vez que paso por la galería 7, y la brújula del tablero apunta para la frente. Lo anoto para que no digan que no avisé.", "maquina", "papel_form", true)
	level._poster("poster_brlz", Vector3(wall_at(c, Vector3.RIGHT, 0.08).x, fy + 1.7, 44.0), -PI * 0.5, Vector2(0.45, 0.6))
	level._poster("poster_ruido", Vector3(wall_at(c, Vector3.RIGHT, 0.08).x, fy + 1.7, 40.2), -PI * 0.5, Vector2(0.3, 0.4))
	# chaqueta del jefe de turno con el GPS en el bolsillo, colgada de un perno junto a la entrada
	# chaqueta colgada de un gancho apernado al muro (placa, perno y gancho), pegada al shotcrete
	var jw := wall_at(Vector3(95.0, 0, 46.6), Vector3.LEFT, 0.04)
	var jp := onf(Vector3(jw.x + 0.16, 0, 46.6))
	var jk: StaticBody3D = level._inter(jp + Vector3(0, 0.6, 0), Vector3(0.6, 1.0, 0.3), {"kind": "examine", "name": "Revisar la chaqueta colgada", "text": "Chaqueta del jefe de turno, con el nombre R. Galen bordado. En un bolsillo hay arena y una colilla; en el otro, el cargador de un GPS, sin el GPS.", "snd": "rebuscar"}, false, 0.0)
	P.spawn("chaqueta", jk, Vector3(0, 1.0, 0), PI * 0.5)
	_flat_box(Vector3(0.012, 0.12, 0.08), Vector3(jw.x + 0.006, jp.y + 1.66, 46.6), P.mats["M_galv"])
	_flat_box(Vector3(0.16, 0.022, 0.022), Vector3(jw.x + 0.08, jp.y + 1.66, 46.6), P.mats["M_steel"])
	_flat_box(Vector3(0.022, 0.05, 0.022), Vector3(jw.x + 0.155, jp.y + 1.68, 46.6), P.mats["M_steel"])
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.12).x, fy + 2.4, 37.0), -PI * 0.5)
	for p in [Vector3(96, 0, 38), Vector3(102, 0, 38), Vector3(96, 0, 45), Vector3(102, 0, 45)]:
		var cy := ceil_at(p.x, p.z)
		_net_light(Vector3(p.x, cy - 0.5, p.z), cy, true)
	var dust := dust_node(Vector3(6, 1.6, 6), 160)
	dust.position = c + Vector3(0, fy + 1.8, 0)
	add_child(dust)


## Colision de un soporte (estante, batea, tarima): el control de fusiones no la cuenta como muro.
## Repisa de esquina (rincon noroeste del taller, a la vista al entrar) con un casco solo encima, al borde.
## Cuando el jugador lo mira desde dentro del taller, el casco se resbala, cae y rebota: suena su golpe real.
func _corner_helmet() -> void:
	var probe := Vector3(95.0, 0, 38.5)
	var fy: float = level.floor_y(probe.x, probe.z)
	var y := fy + 1.62
	# el rincon es redondeado: se busca la roca en diagonal y la repisa se apoya ahi, de frente a la sala
	var nd := Vector3(1, 0, 1).normalized()
	var hd = level.rock_hit(Vector3(probe.x, y, probe.z), Vector3(probe.x, y, probe.z) - nd * 6.0)
	var wpt: Vector3 = hd if hd != null else Vector3(probe.x, y, probe.z) - nd * 1.5
	# la roca no es plana: se retrocede hasta que las esquinas traseras de la repisa queden fuera de la roca
	var right := Vector3(nd.z, 0, -nd.x)
	var back := 0.0
	for e in [-0.22, 0.22]:
		var q: Vector3 = wpt + nd * 0.6 + right * float(e)
		var he = level.rock_hit(q, q - nd * 1.5)
		if he != null:
			back = maxf(back, (he as Vector3).distance_to(q) * -1.0 + 0.6)
	var cn := wpt + nd * (maxf(back, 0.0) + 0.012)
	var steel: Material = P.mats["M_galv"]
	var yaw := atan2(nd.x, nd.z)
	# plancha doblada 0.46 x 0.26 con pestana, dos escuadras y placa de anclaje al muro
	var ctr := cn + nd * 0.13
	_flat_box(Vector3(0.46, 0.012, 0.26), ctr, steel, yaw)
	_flat_box(Vector3(0.46, 0.035, 0.01), ctr + nd * 0.13 + Vector3(0, -0.011, 0), steel, yaw)
	for e in [-0.17, 0.17]:
		_flat_box(Vector3(0.01, 0.16, 0.22), cn + nd * 0.11 + right * float(e) + Vector3(0, -0.085, 0), steel, yaw)
	_flat_box(Vector3(0.46, 0.2, 0.008), cn + Vector3(0, -0.06, 0) - nd * 0.004, P.mats["M_steel_dark"], yaw)
	_col_box(Vector3(0.46, 0.02, 0.26), ctr, yaw)
	cn = ctr + Vector3(0, 0.006, 0)
	# el casco, al borde de la repisa
	falling_helmet = RigidBody3D.new()
	falling_helmet.mass = 0.4
	falling_helmet.freeze = true
	falling_helmet.contact_monitor = true
	falling_helmet.max_contacts_reported = 3
	falling_helmet.physics_material_override = PhysicsMaterial.new()
	falling_helmet.physics_material_override.bounce = 0.35
	falling_helmet.physics_material_override.friction = 0.6
	var hcs := CollisionShape3D.new()
	var hs := CylinderShape3D.new()
	hs.radius = 0.14
	hs.height = 0.16
	hcs.shape = hs
	hcs.position.y = 0.08
	falling_helmet.add_child(hcs)
	add_child(falling_helmet)
	falling_helmet.position = cn + nd * 0.04
	falling_helmet.set_meta("nofit", true)
	P.spawn("casco", falling_helmet, Vector3.ZERO, 2.3)
	falling_helmet.body_entered.connect(_helmet_hit)
	helmet_spot = falling_helmet.position


var helmet_spot := Vector3.ZERO
var _helmet_hits := 0
var _helmet_last := 0.0


func _helmet_hit(_b: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _helmet_last < 0.12 or _helmet_hits >= 4 or world_ref == null:
		return
	var v := falling_helmet.linear_velocity.length()
	if v < 0.35:
		return
	_helmet_last = now
	_helmet_hits += 1
	var vol := linear_to_db(clampf(v / 4.5, 0.12, 1.0)) - 2.0
	world_ref.play3d("casco_cae" if _helmet_hits == 1 else "casco_cae2", falling_helmet.global_position, vol, randf_range(0.95, 1.08) + 0.06 * _helmet_hits, 4.0)




func _col_support(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.set_meta("solid_of", self)
	body.add_child(cs)


## Barro y polvo en la parte baja de un equipo (calcomania que envuelve la base: lo que salpica el piso).
func _dirty(n: Node3D, size: Vector3, alpha: float) -> void:
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/decal_humedad.png")
	dc.size = size
	dc.modulate = Color(0.32, 0.24, 0.17)
	dc.albedo_mix = alpha
	dc.upper_fade = 0.6
	dc.lower_fade = 0.05
	dc.position = Vector3(0, size.y * 0.5, 0)
	n.add_child(dc)


## Rotulo pintado con plantilla sobre una superficie (mira hacia +Z local del objeto).
func _stencil(text: String, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = level.sign_font(true)
	l.font_size = size
	l.pixel_size = 0.0011
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	return l


## Cable de un equipo al enchufe: baja por el muro, corre pegado al piso o al meson y sube al equipo.
func _appliance_cable(a: Vector3, b: Vector3) -> void:
	var mid := Vector3(a.x, b.y, a.z)
	level._cable(a, mid)
	level._cable(mid, b)


## Etiqueta impresa pegada en la cara frontal (-Z local) de un objeto.
func _label_quad(n: Node3D, tex: String, size: Vector2, pos: Vector3) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/%s.png" % tex)
	m.roughness = 0.7
	q.material_override = m
	q.position = Vector3(pos.x, pos.y, -pos.z)       # el frente de estos modelos queda en +Z local
	n.add_child(q)


# ------------------------------------------------------------------ COMEDOR Y GRUTA
func _comedor() -> void:
	# sala x 58.5..70.5, z 46.5..55.5; entra por el este en z 51
	var c := Vector3(64.5, 0, 51)
	var fy: float = level.floor_y(c.x, c.z)
	var tb := onf(Vector3(64.0, 0, 51.0))
	_sp("mesa_comedor", tb, PI * 0.5, true)
	for s in [-1.0, 1.0]:
		_sp("banca", onf(tb + Vector3(s * 0.85, 0, 0)), PI * 0.5, true)
	var top := tb + Vector3(0, 0.76, 0)
	_sp("termo", top + Vector3(0.1, 0, -0.7), 0.4)
	var cup := _sp("taza", top + Vector3(-0.2, 0, -0.25), 1.0)
	steam_cup = _steam(self, cup.position + Vector3(0, 0.1, 0), 0.5)    # el cafe todavia esta tibio
	steam_cup.amount = 6
	lid_box(_sp("lonchera", top + Vector3(0.2, 0, 0.45), 0.3), "lonchera", ["manzana", "pan"], 0.005, Vector2(0.06, 0.04))
	lid_box(_sp("lonchera", top + Vector3(-0.2, 0, 0.8), -0.2), "lonchera", ["sardinas"], 0.005, Vector2(0.0, 0.04))
	level.stock_item(self, "manzana", top + Vector3(-0.25, 0, -0.55), 0.3)
	_sp("envoltorio", top + Vector3(0.25, 0.005, -0.1), 1.2)
	_decal("decal_cafe", top, Vector3(0.4, 0.05, 0.4), Vector3(0, 0.8, 0), 0.8)
	_decal("decal_rayas", top, Vector3(0.7, 0.05, 1.8), Vector3.ZERO, 0.4)
	# radio de faena sobre la mesa: habla sola cuando uno entra (canal 4)
	radio_node = _sp("radio", top + Vector3(0.0, 0, 0.1), PI * 0.5 + 0.3)
	_inter(radio_node, Vector3(0.3, 0.3, 0.2), Vector3(0, 0.1, 0), {"kind": "radio", "name": "Usar la radio"}, false)
	# microondas y hervidor en un meson contra el muro sur
	var sz := wall_at(c, Vector3.BACK, 0.35).z
	var ms := onf(Vector3(62.5, 0, sz - 0.25))
	var mes2 := _sp("meson", ms, 0.0, true)
	# (25-11 b) puertas del meson del comedor con lo que guardaba la cuadrilla
	var ms_st := [[["porotos", Vector3(-0.95, 0.119, 0.0)], ["duraznos", Vector3(-0.82, 0.119, 0.04)]], [["leche", Vector3(-0.3, 0.119, 0.0)]], [], []]
	for i in 4:
		var mdd := _openable(mes2, "puerta_%d" % i, "mueble", Vector3(0, 1.75 if i % 2 == 0 else -1.75, 0), "casillero_abre", "casillero_cierra", {"text": ""})
		door_inter(mdd)
		for it in ms_st[i]:
			level.stock_item(mes2, it[0], it[1], randf_range(-0.6, 0.6))
	_sp("microondas", ms + Vector3(-0.4, 0.92, 0.05), 0.0)
	_sp("hervidor", ms + Vector3(0.35, 0.92, 0.05), 0.3)
	var fr2 := _sp("refrigerador", onf(Vector3(59.9, 0, sz - 0.42)), 0.0, true)
	# (25-11 b) el refrigerador del comedor se abre
	door_inter(_openable(fr2, "puerta_baja", "refrigerador", Vector3(0, -1.6, 0), "casillero_abre", "casillero_cierra", {"text": ""}))
	door_inter(_openable(fr2, "puerta_alta", "congelador", Vector3(0, -1.6, 0), "casillero_abre", "casillero_cierra", {"text": ""}))
	for it in [["leche", Vector3(-0.15, 0.525, -0.17)], ["jugo", Vector3(0.05, 0.525, -0.16)], ["manzana", Vector3(0.15, 0.805, -0.15)], ["medialuna", Vector3(-0.05, 1.025, -0.14)]]:
		level.stock_item(fr2, it[0], it[1], randf_range(-0.4, 0.4))
	# enchufe industrial en el muro, alimentado por una canalizacion que baja del techo; de ahi los cables
	var outlet := Vector3(61.2, fy + 1.15, sz + 0.02)
	_sp("caja_conexion", outlet, PI)
	var ctop := ceil_at(outlet.x, outlet.z - 0.3)
	_flat_box(Vector3(0.04, ctop - outlet.y - 0.1, 0.04), Vector3(outlet.x, (outlet.y + 0.1 + ctop) * 0.5, outlet.z - 0.04), P.mats["M_galv"])
	_appliance_cable(outlet + Vector3(-0.1, -0.1, -0.08), onf(Vector3(60.7, 0, sz - 0.25)) + Vector3(0, 0.25, 0))
	_appliance_cable(outlet + Vector3(0.05, -0.1, -0.08), ms + Vector3(-0.4, 0.95, 0.25))
	_appliance_cable(outlet + Vector3(0.12, -0.1, -0.08), ms + Vector3(0.35, 0.95, 0.25))
	# casilleros con nombres del turno C
	var nz := wall_at(c, Vector3.FORWARD, 0.3).z
	var names := ["GALEN", "OPALINSKI", "TALBOT", "KOBEL", "PAZ", "LITVAK"]
	# (25-11) lo que cada uno dejo en su casillero, a la vista al abrirlo: Litvak es el electrico, Paz el ayudante
	# nuevo que se trajo de todo, Opalinski la geologa
	var loot := [["barra", "duraznos"], ["jugo", "galletas"], ["agua", "mani"], ["cable", "bebida"], ["barra", "agua", "chocolate"], ["pila", "fusible_quemado", "jugo"]]
	for i in 6:
		var lp := Vector3(60.4 + i * 0.66, 0, nz + 0.28)
		# frente hacia la sala (antes rot PI: la puerta quedaba contra el muro, pedido 18-11)
		var lsb: StaticBody3D = level._locker(lp, 0.0, loot[i], "casillero de " + String(names[i]).capitalize())
		# (19-11) el nombre va en la plaquita blanca de la puerta, mirando a la sala (antes giraba PI: quedaba al
		# reves y metido en la lata) y es hijo de la puerta, asi se abre con ella
		var door: Node3D = lsb.get_meta("lid")
		var dab := _world_aabb(door)
		var tag := Label3D.new()
		tag.text = names[i]
		tag.font = level.sign_font(true)
		tag.font_size = 40
		tag.pixel_size = 0.0006
		tag.modulate = Color(0.08, 0.08, 0.08)
		tag.shaded = true
		door.add_child(tag)
		tag.global_transform = Transform3D(Basis.IDENTITY, Vector3(dab.get_center().x, dab.end.y - 0.105, dab.end.z + 0.004))
	# pizarra del turno y notas en la pared este
	var wx := wall_at(c, Vector3.LEFT, 0.12).x
	level._poster("poster_dias", Vector3(wx + 0.02, fy + 1.9, 49.0), PI * 0.5, Vector2(0.9, 0.52))
	# el ultimo numero estaba por cambiarse: la placa del "5" quedo apoyada en el piso
	var plate := Label3D.new()
	plate.text = "5"
	plate.font = level.sign_font(true)
	plate.font_size = 140
	plate.pixel_size = 0.0009
	plate.modulate = Color(0.6, 0.1, 0.08)
	plate.rotation = Vector3(-1.2, -PI * 0.5, 0)
	plate.position = onf(Vector3(wx + 0.25, 0, 49.4)) + Vector3(0, 0.08, 0)
	add_child(plate)
	_flat_box(Vector3(0.012, 0.16, 0.12), plate.position + Vector3(-0.005, 0.0, 0), P.mats["M_plastic_white"]).rotation.z = 0.35
	desk_note(top + Vector3(0.2, 0.0, -0.28), PI * 0.5 + 0.2, "Nota del supervisor", "A todo el turno C:\nNadie entra a la galería 7 sin firmar el permiso de trabajo. Ya van dos veces esta semana que encuentro el candado de la reja abierto y no fue nadie de mantención.\nSi alguien pregunta afuera, estamos siguiendo la veta de cobre y punto.\n\nR. Galen", "mano", "papel_rayas")
	desk_note(top + Vector3(-0.17, 0.0, 0.3), -PI * 0.5 - 0.35, "Nota de T. Paz", "Mamá, si llamas al casino diles que me guarden la once, que hoy salgo tarde.\n\n(no la mandé)\n\nTres semanas acá y no he visto una sola pinta de cobre. La geóloga guarda unas piedras rojas en una caja con candado y después se lava las manos dos veces. Galen dice que no pregunte.", "apuro", "papel_carton")
	# gruta de Santa Barbara en un nicho del muro oeste: imagen, velas encendidas, flores y cascos dejados
	var gx := wall_at(Vector3(62, 0, 51), Vector3.LEFT, 0.25).x
	var gp := onf(Vector3(gx, 0, 52.4))
	_sp("gruta", gp, -PI * 0.5, true)
	for k in 5:
		var vp := gp + Vector3(0.28 + (k % 3) * 0.09, 0.0, -0.3 + k * 0.15)
		_candle(vp + Vector3(0, 0.0, 0), 0.08 + 0.05 * (k % 2))
	_sp("casco", onf(gp + Vector3(0.6, 0, 0.5)), 1.2)
	_sp("casco", onf(gp + Vector3(0.55, 0, -0.55)), -0.6)
	_emergency(Vector3(wx + 0.1, fy + 2.5, 47.6), -PI * 0.5)
	for p in [Vector3(61, 0, 51), Vector3(67, 0, 51)]:
		var cy := ceil_at(p.x, p.z)
		_net_light(Vector3(p.x, cy - 0.5, p.z), cy, false)
	_emitter("amb_fridge", onf(Vector3(59.9, 0, sz - 0.4)) + Vector3(0, 0.4, 0), -18.0, 8.0)


## Vela de iglesia (cilindro de cera con llama y su luz que tiembla)
func _candle(p: Vector3, h: float) -> void:
	var wax := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.024
	cm.height = h
	cm.radial_segments = 10
	wax.mesh = cm
	wax.material_override = P.flat(Color(0.92, 0.88, 0.78), 0.6)
	wax.position = p + Vector3(0, h * 0.5, 0)
	add_child(wax)
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.008
	sm.height = 0.03
	fl.mesh = sm
	fl.material_override = P.flat(Color(1.0, 0.72, 0.3), 0.2, 6.0)
	fl.position = p + Vector3(0, h + 0.018, 0)
	add_child(fl)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.28)
	l.light_energy = 0.35
	l.omni_range = 2.2
	l.position = p + Vector3(0, h + 0.05, 0)
	add_child(l)
	emerg.append([l, 0.35, 2, rng.randf() * 10.0])


# ------------------------------------------------------------------ CRUCE 4
func _cruce() -> void:
	var c := Vector3(81, 0, 69)
	var fy: float = level.floor_y(c.x, c.z)
	level._sign("CRUCE 4", Vector3(81, ceil_at(81, 66) - 0.7, 66.0), PI, Color(0.92, 0.8, 0.45), 96, 0.0011, true, "wall")
	# letreros direccionales con flecha (ruta a cada sala)
	var nz := wall_at(c, Vector3.FORWARD, 0.06).z
	level._sign("←  REFUGIO   ·   SUBESTACIÓN  →", Vector3(81, fy + 2.3, nz), 0.0, Color(0.15, 0.15, 0.15), 64, 0.0012, true, "wall")
	var sz := wall_at(c + Vector3(-2.5, 0, 0), Vector3.BACK, 0.06).z
	level._sign("GALERÍA 7  ↓   ·   GEOLOGÍA   ·   POLVORÍN", Vector3(78.5, fy + 2.3, sz), PI, Color(0.15, 0.15, 0.15), 56, 0.0012, true, "wall")
	# spray de topografia en el shotcrete
	_wall_spray("spray_pk", Vector3(wall_at(c + Vector3(0, 0, 3), Vector3.RIGHT, 0.0).x, fy + 1.9, 72.0), Vector3.LEFT, 0.9)
	# (18-11) en vez de la camilla y el botiquin: herramientas viejas apoyadas en el muro este y tarros en el piso,
	# lo que deja una cuadrilla en un cruce donde se trabaja
	_lean_tool("pala", 65.4, 0.2)
	_lean_tool("picota", 66.1, 0.24)
	_lean_tool("sledgehammer_01", 66.8, 0.18, true)
	var ewx: float = wall_at(Vector3(81.0, 0, 67.8), Vector3.RIGHT, 0.3, 0.3).x
	_ph("metal_jerrycan", onf(Vector3(ewx, 0, 67.8)), PI * 0.5 + 0.15)
	_ph("oil_tin", onf(Vector3(ewx - 0.05, 0, 68.4)), 0.7)
	_ph_flat("pipe_wrench", onf(Vector3(ewx - 0.45, 0, 65.0)), 1.2)
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.1).x + 0.0, fy + 2.5, 67.0), -PI * 0.5)
	for p in [Vector3(78, 0, 69), Vector3(84, 0, 69)]:
		var cy := ceil_at(p.x, p.z)
		_net_light(Vector3(p.x, cy - 0.5, p.z), cy, false)


func _wall_spray(tex: String, pos: Vector3, into_room: Vector3, w: float) -> void:
	var along := Vector3(-into_room.z, 0, into_room.x)
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/%s.png" % tex)
	dc.size = Vector3(w, 0.6, w / 3.0)
	dc.albedo_mix = 0.95
	dc.upper_fade = 0.1
	dc.lower_fade = 0.1
	add_child(dc)
	dc.global_transform = Transform3D(Basis(along, into_room, along.cross(into_room)), pos)


# ------------------------------------------------------------------ CAMARA REFUGIO
func _refugio() -> void:
	# nicho x 55.5..67.5, z 64.5..73.5; el contenedor de acero ocupa el fondo (oeste), la puerta mira al este
	var c := Vector3(61.5, 0, 69)
	var fy: float = level.floor_y(c.x, c.z)
	var wx := wall_at(c, Vector3.LEFT, 0.2).x
	var rp := onf(Vector3(wx + 1.4, 0, 69.0))
	refuge_door = _sp("refugio_cont", rp, -PI * 0.5, true)
	_dirty(refuge_door, Vector3(6.2, 0.9, 2.6), 0.35)
	var rl := _stencil("CÁMARA REFUGIO  ·  20 PERSONAS  ·  36 h", 64, Color(0.95, 0.93, 0.88))
	refuge_door.add_child(rl)
	rl.position = Vector3(0, 2.2, 1.27)
	var dpos := rp + Vector3(1.32, 0, 0)
	var dsb := StaticBody3D.new()
	dsb.collision_layer = 16
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(0.3, 2.0, 1.2)
	dcs.shape = dbs
	dcs.position = Vector3(0, 1.0, 0)
	dsb.add_child(dcs)
	dsb.position = dpos
	dsb.set_meta("inter", {"kind": "refuge", "name": "Golpear la puerta del refugio"})
	dsb.set_meta("outline_node", refuge_door)
	add_child(dsb)
	# mano de barro en la puerta, a la altura de alguien que golpeaba desde afuera
	_decal("decal_mano", dpos + Vector3(0.05, 1.35, 0.25), Vector3(0.3, 0.3, 0.3), Vector3(0, 0, PI * 0.5), 0.85)
	level._poster("poster_refugio", dpos + Vector3(0.04, 1.85, -0.85), -PI * 0.5 + PI, Vector2(0.3, 0.4))
	# caja de inspeccion del refugio junto a la puerta: encima queda el control mensual en su portapapeles
	var rbox := onf(dpos + Vector3(0.42, 0, 1.15))
	level._toolbox(rbox, PI * 0.5 + 0.1, [])
	desk_note(rbox + Vector3(0, 0.3, 0), PI * 0.5 + 0.1, "Control de la cámara refugio", "CONTROL MENSUAL · CÁMARA REFUGIO -640\nOxígeno: 4 cilindros llenos\nAgua: 60 L · Raciones: 36\nPurificador de CO2: operativo\nPuerta: sello revisado\n\nÚltimo control: 01:00 (T. Paz).\nNovedad: \"se escucha algo raspando debajo del piso del contenedor, revisar si es la bomba\".", "maquina", "papel_form", true)
	# manguera de aire comprimido que entra al contenedor (respaldo de oxigeno) desde la galeria
	_pipe_run(Vector3(rp.x + 1.3, fy + 2.5, 66.0), Vector3(rp.x + 6.0, fy + 2.5, 66.0), M["pipe_air"])
	_emergency(Vector3(63.0, fy + 2.4, wall_at(c, Vector3.FORWARD, 0.1).z), PI)
	var cy := ceil_at(64, 69)
	_net_light(Vector3(64, cy - 0.5, 69), cy, false)


# ------------------------------------------------------------------ SUBESTACION
var aux_door: Node3D             # bisagra de la puerta del gabinete auxiliar
var aux_lever: Node3D            # eje de la palanca (abajo = cortado)
var aux_fuse: MeshInstance3D     # fusible dentro del portafusible (reventado al llegar)


func _cab_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cab_label(parent: Node3D, text: String, pos: Vector3, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = level.sign_font(true)
	l.font_size = size
	l.pixel_size = 0.0007
	l.modulate = col
	l.position = pos
	parent.add_child(l)


## (pedido 18-11, "que se vea realista") Gabinete del circuito auxiliar como uno real de faena: caja de acero
## pintada gris RAL 7035 de 60 x 80 x 25 cm sobre dos perfiles de montaje anclados a la roca, puerta con burlete,
## dos bisagras, dos cierres de cuarto de vuelta y bolsillo de planos. Adentro, sobre la placa de montaje
## galvanizada: canaletas ranuradas, interruptor seccionador de palanca (Q1), base portafusible NH con su
## fusible ceramico (F1), riel DIN con tres automaticos rotulados y cableado negro que entra por prensaestopas
## abajo y baja al piso. Origen: centro de la cara posterior; el frente mira a +z.
func _aux_cabinet(o: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "gabinete_aux"
	root.position = o
	add_child(root)
	var W := 0.6
	var H := 0.8
	var D := 0.25
	var t := 0.015
	var gray: Material = P.paint(Color(0.74, 0.74, 0.71), 0.55, 0.5)
	var galv: Material = P.mats["M_galv"]
	var dark: Material = P.mats["M_steel_dark"]
	var steel: Material = P.mats["M_steel"]
	var rubber: Material = P.mats["M_rubber"]
	var duct := StandardMaterial3D.new()
	duct.albedo_color = Color(0.46, 0.47, 0.47)
	duct.roughness = 0.6
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color(0.05, 0.05, 0.05)
	wire.roughness = 0.55
	var blue_w := StandardMaterial3D.new()
	blue_w.albedo_color = Color(0.1, 0.22, 0.5)
	blue_w.roughness = 0.55
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.88, 0.87, 0.83)
	white.roughness = 0.5
	# caja: fondo, costados, techo y piso
	_cab_box(root, Vector3(W, H, t), Vector3(0, 0, t * 0.5), gray)
	for sx in [-1.0, 1.0]:
		_cab_box(root, Vector3(t, H, D), Vector3(sx * (W - t) * 0.5, 0, D * 0.5), gray)
	for sy in [-1.0, 1.0]:
		_cab_box(root, Vector3(W, t, D), Vector3(0, sy * (H - t) * 0.5, D * 0.5), gray)
	# reborde del marco frontal (donde apoya el burlete)
	for sy in [-1.0, 1.0]:
		_cab_box(root, Vector3(W, 0.025, 0.004), Vector3(0, sy * (H * 0.5 - 0.0125), D - 0.002), gray)
	for sx in [-1.0, 1.0]:
		_cab_box(root, Vector3(0.025, H, 0.004), Vector3(sx * (W * 0.5 - 0.0125), 0, D - 0.002), gray)
	# placa de montaje galvanizada
	var pz := t + 0.02
	_cab_box(root, Vector3(W - 0.08, H - 0.08, 0.003), Vector3(0, 0, pz), galv)
	var fz := pz + 0.0015          # cara de la placa
	# canaletas ranuradas grises: arriba, abajo y vertical izquierda (con su tapa y ranuras)
	var dw := 0.04
	for dy in [0.3, -0.3]:
		_cab_box(root, Vector3(0.46, dw, dw), Vector3(0.02, dy, fz + dw * 0.5), duct)
		for k in 11:
			_cab_box(root, Vector3(0.006, 0.012, 0.002), Vector3(-0.19 + k * 0.042, dy + (0.014 if dy > 0 else -0.014), fz + dw + 0.0005), dark)
	_cab_box(root, Vector3(dw, 0.56, dw), Vector3(-0.235, 0, fz + dw * 0.5), duct)
	# interruptor seccionador Q1: cuerpo negro con la palanca al frente (abajo = 0, arriba = I)
	var qx := -0.1
	var qy := 0.1
	_cab_box(root, Vector3(0.11, 0.17, 0.07), Vector3(qx, qy, fz + 0.035), dark)
	_cab_box(root, Vector3(0.08, 0.13, 0.004), Vector3(qx, qy, fz + 0.072), P.mats["M_plastic_white"])
	_cab_box(root, Vector3(0.03, 0.03, 0.02), Vector3(qx, qy, fz + 0.083), dark)          # buje del eje
	aux_lever = Node3D.new()
	aux_lever.position = Vector3(qx, qy, fz + 0.09)
	root.add_child(aux_lever)
	_cab_box(aux_lever, Vector3(0.018, 0.12, 0.018), Vector3(0, 0.06, 0), steel)
	_cab_box(aux_lever, Vector3(0.06, 0.032, 0.032), Vector3(0, 0.125, 0), P.mats["M_plastic_red"])
	aux_lever.rotation.x = PI - 0.25              # palanca abajo (abierto)
	_cab_label(root, "I", Vector3(qx + 0.03, qy + 0.05, fz + 0.075), 34, Color(0.08, 0.08, 0.08))
	_cab_label(root, "O", Vector3(qx + 0.03, qy - 0.05, fz + 0.075), 34, Color(0.08, 0.08, 0.08))
	_cab_label(root, "Q1  AUX 380 V", Vector3(qx, qy + 0.105, fz + 0.002), 24, Color(0.1, 0.1, 0.1))
	# base portafusible NH F1: zocalo negro, dos pinzas de cobre y el fusible ceramico con sus cuchillas
	var fx := 0.11
	_cab_box(root, Vector3(0.07, 0.19, 0.03), Vector3(fx, qy, fz + 0.015), dark)
	for sy in [-1.0, 1.0]:
		_cab_box(root, Vector3(0.03, 0.025, 0.03), Vector3(fx, qy + sy * 0.07, fz + 0.045), P.mats["M_copper"])
	aux_fuse = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.03, 0.075, 0.045)
	aux_fuse.mesh = fm
	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = Color(0.36, 0.33, 0.3)
	burnt.roughness = 0.9
	aux_fuse.material_override = burnt
	aux_fuse.position = Vector3(fx, qy, fz + 0.055)
	root.add_child(aux_fuse)
	aux_fuse.visible = false              # (18-11) F1 vacio: Litvak se llevo el cartucho
	for sy in [-1.0, 1.0]:
		_cab_box(aux_fuse, Vector3(0.006, 0.03, 0.02), Vector3(0, sy * 0.05, 0), P.mats["M_copper"])
	var soot := MeshInstance3D.new()          # mancha del arco al reventar (se va con el fusible)
	var sm := BoxMesh.new()
	sm.size = Vector3(0.031, 0.025, 0.046)
	soot.mesh = sm
	soot.material_override = rubber
	aux_fuse.add_child(soot)
	aux_fuse.set_meta("soot", soot)
	_cab_label(root, "F1  NH00  63 A", Vector3(fx, qy - 0.115, fz + 0.002), 22, Color(0.1, 0.1, 0.1))
	# riel DIN con tres automaticos (alumbrado, puertas, ventilacion) y su rotulo
	var ry := -0.15
	_cab_box(root, Vector3(0.36, 0.035, 0.008), Vector3(0.02, ry, fz + 0.004), steel)
	for k in 3:
		var bx := -0.06 + k * 0.03
		_cab_box(root, Vector3(0.0175, 0.09, 0.065), Vector3(bx, ry, fz + 0.0405), white)
		_cab_box(root, Vector3(0.008, 0.014, 0.012), Vector3(bx, ry + 0.006, fz + 0.078), dark)
	_cab_label(root, "ALUM  PUER  VENT", Vector3(-0.03, ry + 0.06, fz + 0.002), 18, Color(0.1, 0.1, 0.1))
	# cableado: de la canaleta superior al seccionador, del seccionador al fusible y bajando a los automaticos
	var wz := fz + 0.012
	_cab_box(root, Vector3(0.009, 0.12, 0.009), Vector3(qx - 0.025, 0.215, wz), wire)
	_cab_box(root, Vector3(0.009, 0.12, 0.009), Vector3(qx + 0.025, 0.215, wz), blue_w)
	_cab_box(root, Vector3(0.16, 0.009, 0.009), Vector3(0.005, qy - 0.095, wz), wire)
	_cab_box(root, Vector3(0.009, 0.08, 0.009), Vector3(fx, -0.045, wz), wire)
	for k in 3:
		_cab_box(root, Vector3(0.007, 0.07, 0.007), Vector3(-0.06 + k * 0.03, -0.235, wz), wire)
	# prensaestopas en el piso de la caja y los cables que bajan por el muro al piso de la sala
	var drop: float = o.y - level.floor_y(o.x, o.z + 0.1)
	for k in 3:
		var gx := -0.12 + k * 0.08
		var gl := MeshInstance3D.new()
		var gc := CylinderMesh.new()
		gc.top_radius = 0.016
		gc.bottom_radius = 0.016
		gc.height = 0.03
		gc.radial_segments = 6
		gl.mesh = gc
		gl.material_override = dark
		gl.position = Vector3(gx, -H * 0.5 - 0.015, 0.12)
		root.add_child(gl)
		var cb := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.009
		cc.bottom_radius = 0.009
		cc.height = drop - H * 0.5
		cc.radial_segments = 8
		cb.mesh = cc
		cb.material_override = wire
		cb.position = Vector3(gx, -H * 0.5 - (drop - H * 0.5) * 0.5, 0.12)
		root.add_child(cb)
	# puerta: bisagras a la izquierda, abre hacia afuera
	aux_door = Node3D.new()
	aux_door.position = Vector3(-W * 0.5, 0, D + 0.008)
	root.add_child(aux_door)
	_cab_box(aux_door, Vector3(W, H, 0.015), Vector3(W * 0.5, 0, 0), gray)
	# burlete de goma por dentro y bolsillo de planos con el diagrama doblado
	_cab_box(aux_door, Vector3(W - 0.05, 0.012, 0.006), Vector3(W * 0.5, H * 0.5 - 0.03, -0.01), rubber)
	_cab_box(aux_door, Vector3(W - 0.05, 0.012, 0.006), Vector3(W * 0.5, -H * 0.5 + 0.03, -0.01), rubber)
	_cab_box(aux_door, Vector3(0.012, H - 0.05, 0.006), Vector3(0.025, 0, -0.01), rubber)
	_cab_box(aux_door, Vector3(0.012, H - 0.05, 0.006), Vector3(W - 0.025, 0, -0.01), rubber)
	_cab_box(aux_door, Vector3(0.26, 0.2, 0.012), Vector3(W * 0.5, -0.15, -0.014), P.mats["M_plastic_white"])
	_cab_box(aux_door, Vector3(0.22, 0.16, 0.004), Vector3(W * 0.5, -0.14, -0.022), white)
	for sy in [-0.28, 0.28]:
		var hg := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.009
		hc.bottom_radius = 0.009
		hc.height = 0.06
		hc.radial_segments = 10
		hg.mesh = hc
		hg.material_override = steel
		hg.position = Vector3(-0.004, sy, 0.0)
		aux_door.add_child(hg)
	for sy in [-0.25, 0.25]:
		var lk := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.012
		lc.bottom_radius = 0.012
		lc.height = 0.012
		lc.radial_segments = 12
		lk.mesh = lc
		lk.material_override = dark
		lk.rotation.x = PI * 0.5
		lk.position = Vector3(W - 0.04, sy, 0.012)
		aux_door.add_child(lk)
		_cab_box(aux_door, Vector3(0.004, 0.016, 0.003), Vector3(W - 0.04, sy, 0.019), steel)
	# rotulo de riesgo electrico: triangulo amarillo con borde negro y texto
	var tri := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.11, 0.095, 0.002)
	tri.mesh = pm
	var yel := StandardMaterial3D.new()
	yel.albedo_color = Color(0.95, 0.75, 0.1)
	yel.roughness = 0.5
	tri.material_override = yel
	tri.position = Vector3(W * 0.5, 0.22, 0.0085)
	aux_door.add_child(tri)
	_cab_label(aux_door, "!", Vector3(W * 0.5, 0.21, 0.0102), 60, Color(0.05, 0.05, 0.05))
	_cab_label(aux_door, "PELIGRO\nRIESGO ELÉCTRICO", Vector3(W * 0.5, 0.11, 0.0085), 48, Color(0.08, 0.08, 0.08))
	# dos perfiles de montaje galvanizados anclados a la roca: el gabinete no se apoya en el muro irregular
	for sy in [-1.0, 1.0]:
		_cab_box(root, Vector3(W + 0.03, 0.041, 0.4), Vector3(0, sy * 0.28, -0.2), galv)
	return root


func _subestacion() -> void:
	# sala x 94.5..106.5, z 64.5..73.5
	var c := Vector3(100.5, 0, 69)
	var fy: float = level.floor_y(c.x, c.z)
	var nz := wall_at(c, Vector3.FORWARD, 0.45).z
	_sp("transformador", onf(Vector3(103.5, 0, nz + 0.2)), PI, true)
	# (pedido 18-11) alimentador principal colgado del muro norte (antes quedaba parado en medio de la sala),
	# medido en varios puntos de la roca como el gabinete auxiliar
	var px := 98.5
	var pzs: float = -999.0
	for dx in [-0.3, 0.0, 0.3]:
		for hh in [0.8, 1.2, 1.6]:
			pzs = maxf(pzs, wall_at(Vector3(px + dx, 0, 69.0), Vector3.FORWARD, 0.0, hh).z)
	var tp := Vector3(px, fy + 0.75, pzs + 0.16)
	main_panel = _sp("tablero_energia", tp, PI, false)
	main_panel.set_meta("nofit", true)
	for sy in [0.2, 0.7]:
		_flat_box(Vector3(0.7, 0.04, 0.16), tp + Vector3(0, sy, -0.2), P.mats["M_galv"])     # perfiles de montaje
	_inter(main_panel, Vector3(0.8, 1.0, 0.45), Vector3(0, 0.45, 0.1), {"kind": "power", "name": "Alimentador principal"}, false)
	_main_lock(tp)
	_main_jumper()
	level._poster("poster_bloqueo", Vector3(97.0, fy + 1.6, nz + 0.0), 0.0, Vector2(0.4, 0.53))
	# (L02) circuito auxiliar de emergencia: alumbrado, puertas y ventilacion, separado del ramal G7. Esta dentro
	# de una jaula de malla con cadena y candado (pedido 18-11): hay que cortarla con la cizalla
	var ax := 95.7
	var awz: float = wall_at(Vector3(ax, 0, 69.0), Vector3.FORWARD, 0.0, 1.45).z
	var zs := awz
	for dx in [-0.45, -0.3, 0.0, 0.3, 0.45]:
		for dh in [-0.6, -0.4, 0.0, 0.4, 0.6]:
			zs = maxf(zs, wall_at(Vector3(ax + dx, 0, 69.0), Vector3.FORWARD, 0.0, 1.45 + dh).z)
	var aux := _aux_cabinet(Vector3(ax, fy + 1.45, zs + 0.04))
	level._sign("CIRCUITO AUXILIAR DE EMERGENCIA\nALUMBRADO · PUERTAS · VENTILACIÓN", Vector3(ax, fy + 2.3, awz + 0.02), 0.0, Color(0.12, 0.12, 0.12), 36, 0.0009, true, "wall")
	_inter(aux, Vector3(1.0, 1.3, 0.6), Vector3(0, 0, 0.3), {"kind": "aux", "name": "Revisar el circuito auxiliar"}, false)
	_aux_cage(Vector3(ax, fy + 1.45, zs))
	level._poster("poster_alta_tension", Vector3(102.0, fy + 1.9, nz + 0.0), 0.0, Vector2(0.3, 0.4))
	# mesa de trabajo de Litvak contra el muro sur, dentro de la sala (antes un meson de cocina que, medido por
	# la abertura sur, quedaba afuera en el tunel del desague con los pies en el agua)
	var sz := wall_at(Vector3(97.6, 0, 69.0), Vector3.BACK, 0.6).z
	var desk := onf(Vector3(97.6, 0, sz))
	workbench_open(_sp("banco_trabajo", desk, 0.0, true), [[], ["barra"], []],
			["Planillas de lectura del tablero.", "Una barra de cereal y un lápiz.", "Cinta de peligro y amarras."])    # (25-11 b)
	note(desk + Vector3(-0.2, 0.91, 0.05), Vector3(0, 0.2, 0), "Bitácora eléctrica", "Bitácora eléctrica, nivel -640 (Á. Litvak)\n\n02:55  Disparo del alimentador por falla a tierra en el ramal G7. Repuse.\n03:01  Disparó otra vez. Medí el aislamiento tres veces y está perfecto.\n03:04  El amperímetro marca corriente con el ramal abierto. No viene del transformador, algo la está induciendo en el cable cerca de la frente.\n03:05  Bloqueo el alimentador hasta revisar en terreno. Voy a la frente con Kobel.\n\nNadie lo reponga sin mí.", "mano", "papel_cuadro")
	_sp("radio", desk + Vector3(0.45, 0.9, 0.0), 0.2)
	# caja de repuestos de Litvak: carrete de alambre de cobre fino (el que se usa para rebobinar fusibles)
	level._toolbox(desk + Vector3(-0.62, 0.9, 0.02), 0.15, ["alambre_cobre"])
	_emitter("transformador", onf(Vector3(103.5, 0, nz + 0.2)) + Vector3(0, 1.0, 0), -30.0, 10.0)
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.1).x, fy + 2.4, 69.0), -PI * 0.5)
	for p in [Vector3(98, 0, 69), Vector3(103, 0, 69)]:
		var cy := ceil_at(p.x, p.z)
		_net_light(Vector3(p.x, cy - 0.5, p.z), cy, false)
	level._sign("SUBESTACIÓN -640  ·  6,6 kV", Vector3(c.x, fy + 2.9, nz), 0.0, Color(0.92, 0.8, 0.45), 72, 0.0012, true, "wall")


# ------------------------------------------------------------------ VENTILADOR PRINCIPAL
func _ventilacion() -> void:
	# galeria x 106.5..124.5 en z 69; el ventilador axial al fondo empuja aire hacia la subestacion
	var fp := onf(Vector3(119.5, 0, 69.0))
	var fan := _sp("ventilador", fp, -PI * 0.5, true)
	if fan != null and P.has("ventilador"):
		fan_rotor = P.part(fan, "rotor")
	level._poster("poster_ruido", Vector3(116.0, fp.y + 1.7, wall_at(fp, Vector3.FORWARD, 0.06).z), 0.0, Vector2(0.3, 0.4))
	_sp("tablero_ventilacion", Vector3(115.0, fp.y + 1.3, wall_at(fp + Vector3(-4.5, 0, 0), Vector3.BACK, 0.12).z), 0.0)
	fan_snd = _emitter("ventilador", fp + Vector3(0, 1.3, 0), -60.0, 30.0, 0.55)
	_emergency(Vector3(112.0, fp.y + 2.3, wall_at(fp, Vector3.BACK, 0.1).z), 0.0)


# ------------------------------------------------------------------ SUMIDERO
func _sumidero() -> void:
	# bajada x 102 (z 73.5..82.5) y sala x 97.5..109.5, z 82.5..91.5 con agua a la rodilla; pozo en (99, 90)
	var c := Vector3(103.5, 0, 87)
	var fy: float = level.WATER_Y
	# plataforma de rejilla con las bombas de achique paradas y su tablero
	var pl := Vector3(106.6, 0, 86.0)
	var top := fy + 0.22
	_flat_box(Vector3(2.2, 0.08, 1.8), Vector3(pl.x, top, pl.z), P.mats["M_galv"])
	for sx in [-1.0, 1.0]:
		for sz in [-0.8, 0.8]:
			# patas hasta el fondo real del sumidero, con su placa base
			var lx: float = pl.x + sx
			var lz: float = pl.z + sz
			var bot = level.rock_hit(Vector3(lx, top, lz), Vector3(lx, top - 6.0, lz))
			var by: float = (bot as Vector3).y if bot != null else top - 1.0
			_flat_box(Vector3(0.08, top - by, 0.08), Vector3(lx, (top + by) * 0.5, lz), P.mats["M_steel_dark"])
			_flat_box(Vector3(0.2, 0.02, 0.2), Vector3(lx, by + 0.01, lz), P.mats["M_steel_dark"])
	_col_box(Vector3(2.2, 0.3, 1.8), Vector3(pl.x, top - 0.11, pl.z))
	for k in 2:
		_sp("bomba", Vector3(pl.x - 0.5 + k * 1.0, top + 0.04, pl.z - 0.2), 0.3 * k)
	level._toolbox(Vector3(pl.x + 0.5, top + 0.04, pl.z + 0.5), 0.3, ["cable"])
	# tablero de las bombas sobre un pedestal de hormigon por encima del agua (antes quedaba con 20 cm de agua)
	var tbx: float = wall_at(c, Vector3.RIGHT, 0.4).x
	var tfl: float = level.floor_y(tbx, 88.5)
	var ped: float = maxf(0.0, level.WATER_Y + 0.12 - tfl)
	if ped > 0.0:
		_flat_box(Vector3(0.5, ped + 0.05, 0.9), Vector3(tbx, tfl + ped * 0.5 - 0.025, 88.5), level.mats["concrete"])
		_col_support(Vector3(0.5, ped, 0.9), Vector3(tbx, tfl + ped * 0.5, 88.5))
	_sp("tablero_energia", Vector3(tbx, tfl + ped, 88.5), PI * 0.5, true).set_meta("nofit", true)
	desk_note(Vector3(tbx, tfl + ped + 0.902, 88.5), 0.06, "Aviso de las bombas", "BOMBAS DE ACHIQUE · SUMIDERO -640\nCaudal normal: 4 L/s.\n\n14/11: el sumidero sube aunque las bombas estén en marcha. El agua sale tibia y con olor a hierro.\n15/11: ídem. Se pidió análisis.", "mano", "papel_rayas")
	# ondas en el agua y burbujeo debajo del pozo (agua que entra desde abajo)
	var bub := _steam(self, Vector3(99.0, fy + 0.02, 90.0), 0.4)
	bub.amount = 4
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.1).x, 2.3, 86.0), -PI * 0.5)


# ------------------------------------------------------------------ CONTAINER DE GEOLOGIA
func _geologia() -> void:
	# sala x 58.5..70.5, z 82.5..91.5; container de oficina contra el muro norte con la puerta abierta
	var c := Vector3(64.5, 0, 87)
	var fy: float = level.floor_y(c.x, c.z)
	var nz := wall_at(c, Vector3.FORWARD, 0.2).z
	var gp := onf(Vector3(64.0, 0, nz + 1.3))
	var cg := _sp("container_geo", gp, PI, true)
	_dirty(cg, Vector3(6.2, 0.7, 2.6), 0.4)
	# la lampara del escritorio sigue prendida (el container tiene su propio respaldo de baterias)
	var dl := OmniLight3D.new()
	dl.light_color = Color(1.0, 0.82, 0.55)
	dl.light_energy = 0.9
	dl.omni_range = 3.2
	dl.shadow_enabled = true
	dl.position = gp + Vector3(-0.78, 1.12, -0.7)
	add_child(dl)
	emerg.append([dl, 0.9, 0, 0.0])
	var gl := _stencil("GEOLOGÍA  ·  BERILIOS-Z", 72, Color(0.45, 0.1, 0.1))
	cg.add_child(gl)
	gl.position = Vector3(-1.0, 2.35, 1.24)
	# mesa de testigos frente al container: bandejas con berilo rojo y la caja sellada BRL-Z
	var mt := onf(Vector3(64.0, 0, 88.6))
	_sp("mesa_comedor", mt, 0.0, true)
	var tt := mt + Vector3(0, 0.76, 0)
	_sp("testigos", tt + Vector3(-0.45, 0, 0), 0.0)
	# (23-11) en lugar de la segunda bandeja de testigos: el GPS de mano del jefe de turno, apagado de pantalla
	# con el LED verde latiendo. Se acuesta con la pantalla hacia arriba.
	var gps := P.spawn("gps_mano", self, tt + Vector3(0.42, 0.0219, 0.08))   # (24-11) apoya en las mariposas del dorso
	gps.basis = Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5)
	gps_led(gps)
	var gb: StaticBody3D = _inter(gps, Vector3(0.1, 0.21, 0.07), Vector3(0, 0, 0), {"kind": "gps", "name": "GPS minero", "take": true}, false)
	gb.set_meta("prop_node", gps)
	var box := _sp("caja_brlz", tt + Vector3(0.0, 0, 0.75) - Vector3(0, 0.76, 0) + Vector3(0, 0, 0), 0.2)
	box.position = onf(Vector3(65.6, 0, 89.4))
	_label_quad(box, "label_brlz", Vector2(0.3, 0.15), Vector3(0, 0.11, -0.2065))
	_inter(box, Vector3(0.7, 0.5, 0.5), Vector3(0, 0.25, 0), {"kind": "examine", "name": "Revisar la caja sellada", "text": "Caja de acero con sello rojo de Berilios-Z: MUESTRAS BRL-Z, G7-11 a G7-13. El sello está intacto y la caja está tibia al tacto.", "snd": "papel"}, false)
	note(tt + Vector3(-0.1, 0.005, -0.5), Vector3(0, -0.3, 0), "Cuaderno de S. Opalinski", "14/11. Testigo G7-13: berilo rojo masivo. Los canales del cristal tienen inclusiones que no son agua ni CO2. A 18 °C ambiente el testigo marca 31 °C y no se enfría.\n\n15/11. Cinabar no quiere que lo anote. Dice que es \"un activo estratégico\".\n\n15/11, noche. Puse el oído contra la frente después del turno. Hay un golpe muy lento, cada cuatro segundos. No es la bomba del sumidero, la apagué para estar segura.\n\n16/11, 01:30. Las vetillas de la periferia que sacamos en octubre están a temperatura de bodega desde el primer día. El G7-13 no baja de 31 °C. No es la misma roca: lo que hay detrás de la frente es un solo cuerpo.", "mano", "papel_cuadro")
	note(tt + Vector3(-0.42, 0.005, 0.24), Vector3(0, 0.25, 0), "Registro del sondaje G7-13", "REGISTRO DE SONDAJE G7-13 · DIAMANTINA HQ\n\n0,0 – 38,6 m   Andesita maciza. RQD 92.\n38,6 – 41,3 m   Berilo rojo masivo (testigo G7-13).\n41,3 – 44,1 m   SIN RECUPERACIÓN. Caída de barras.\n44,1 – 52,0 m   Andesita maciza.\n\nCon otra letra, sobre «sin recuperación»: «roca maciza, error de registro».\n\nAl margen, con la letra de Opalinski: «Las barras cayeron 2,8 m. Eso no es un error de registro.»", "impreso", "papel_impreso")
	note(tt + Vector3(0.55, 0.005, -0.45), Vector3(0, 0.15, 0), "Correo impreso de E. Cinabar", "De: Elías Cinabar <ecinabar@berilios-z.com>\nPara: Silvia Opalinski\nAsunto: RE: G7-13\n\nSilvia, te pido que no sigas enviando estas observaciones por correo. El programa BRL-Z depende de que la galería 7 llegue a la cavidad este trimestre.\n\nLa tronadura se hace el 16 a las 03:10 como está programada. Las muestras me las entregas a mí, selladas.\n\nSaludos,\nE.", "impreso", "papel_impreso")
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.1).x, fy + 2.4, 87.0), -PI * 0.5)
	var cy := ceil_at(c.x, c.z + 1.5)
	_net_light(Vector3(c.x, cy - 0.5, c.z + 1.5), cy, false)



## (23-11) LED verde del GPS sobre la mesa: un destello corto cada 1,6 s (equipo encendido, en espera)
func gps_led(n: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.4, 0.12)
	m.emission_enabled = true
	m.emission = Color(0.3, 1.0, 0.4)
	m.emission_energy_multiplier = 0.2
	for mi: MeshInstance3D in GpsHand._meshes(n):
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm != null and sm.resource_name == "M_gps_led":
				mi.set_surface_override_material(i, m)
	var tw := create_tween().set_loops()
	tw.tween_property(m, "emission_energy_multiplier", 5.0, 0.05)
	tw.tween_interval(0.12)
	tw.tween_property(m, "emission_energy_multiplier", 0.2, 0.1)
	tw.tween_interval(1.35)


# ------------------------------------------------------------------ POLVORIN
func _polvorin() -> void:
	# sala x 85.5..94.5, z 97.5..106.5; reja con candado abierto y estantes con cajas de explosivo
	var c := Vector3(90, 0, 102)
	var fy: float = level.floor_y(c.x, c.z)
	_sp("reja", onf(Vector3(85.6, 0, 102.0)), -PI * 0.5)
	_polvorin_cierre(85.6, 102.0)
	level._poster("poster_polvorin", Vector3(84.4, fy + 1.7, wall_at(Vector3(84.4, 0, 102), Vector3.FORWARD, 0.06).z), 0.0, Vector2(0.4, 0.53))
	for k in 3:
		var sp := onf(Vector3(88.0 + k * 2.2, 0, wall_at(c, Vector3.BACK, 0.4).z - 0.0))
		for sx in [-0.5, 0.5]:
			for szz in [-0.22, 0.22]:
				_flat_box(Vector3(0.05, 1.7, 0.05), sp + Vector3(sx, 0.85, szz), P.mats["M_steel_dark"])
		for sy in [0.15, 0.75, 1.35]:
			_flat_box(Vector3(1.05, 0.03, 0.5), sp + Vector3(0, sy, 0), P.mats["M_wood"])
			for b in 3:
				if k == 1 and sy > 1.0:
					continue                       # repisa vacia: se llevaron una caja completa
				# (25-11) de costado (28 cm): a lo ancho (43 cm) cada caja se metia 11 cm en la de al lado
				_sp("caja_explosivos", sp + Vector3(-0.33 + b * 0.33, sy + 0.017, 0), PI * 0.5 + rng.randf_range(-0.04, 0.04))
		_col_support(Vector3(1.1, 1.7, 0.55), sp + Vector3(0, 0.85, 0))
	var desk := onf(Vector3(wall_at(c, Vector3.RIGHT, 0.65).x, 0, 100.0))
	workbench_open(_sp("banco_trabajo", desk, PI * 0.5, true), [[], ["galletas"], []],
			["El libro de registro de explosivos, al día hasta las 02:50.", "Guías de despacho firmadas.", "Detonadores vacíos: las cajas están en el estante."])  # mesa de registro
	note(desk + Vector3(0, 0.905, 0.1), Vector3(0, -PI * 0.5, 0), "Registro del polvorín", "REGISTRO DE RETIRO DE EXPLOSIVOS\n\n16/11  02:30  Frente G7: 48 cartuchos de emulsión, 48 detonadores. Firma R. Galen.\n16/11  02:41  Frente G7: 1 caja adicional. Firma: (ilegible)\n\nObs.: la segunda firma no corresponde a nadie del turno. La caja no aparece en la frente.", "maquina", "papel_form")
	_emergency(Vector3(wall_at(c, Vector3.LEFT, 0.1).x, fy + 2.3, 104.0), -PI * 0.5)
	# (19-11) la cizalla encima de la mesa de registro, acostada y a la vista desde el hoyo de la reja (antes
	# apoyada en el muro a un costado, no se veia)
	var czn := _lay_on_top("it_cizalla", desk + Vector3(0.02, 0.905, -0.5), 0.35)
	if czn != null:
		var bb: AABB = P.aabb_of("it_cizalla")
		_inter(czn, bb.size.max(Vector3(0.25, 0.12, 0.25)) + Vector3(0.1, 0.1, 0.1), bb.get_center(), {"kind": "take", "item": "cizalla", "name": "Tomar la cizalla"}, false)


## Objeto acostado sobre una superficie: el eje mas delgado del modelo queda vertical y la base toca 'top'.
func _lay_on_top(name: String, top: Vector3, yaw: float) -> Node3D:
	if not P.has(name):
		return null
	var bb: AABB = P.aabb_of(name)
	var n := Node3D.new()
	add_child(n)
	n.position = top
	n.rotation.y = yaw
	var m: Node3D = P.spawn(name, n, Vector3.ZERO, 0.0)
	var sz := bb.size
	if sz.z < sz.y and sz.z <= sz.x:
		m.rotation.x = -PI * 0.5
	elif sz.x < sz.y and sz.x < sz.z:
		m.rotation.z = PI * 0.5
	var lb: AABB = m.transform * bb
	m.position = Vector3(-lb.get_center().x, -lb.position.y + 0.003, -lb.get_center().z)
	n.set_meta("nofit", true)
	n.set_meta("apoyado", true)
	return n


## (pedido 18-11) Cierre del polvorin: la reja con candado ahora cierra toda la boca de la sala con paneles de
## malla de piso a techo. A un costado la malla esta rota y doblada hacia adentro: un hoyo de 1,3 m por donde
## solo se pasa agachado (de pie la capsula del jugador mide 1,75 m; agachado 1,1 m).
func _polvorin_cierre(gx: float, gz: float) -> void:
	var p := Vector3(gx, 0, gz)
	var za: float = wall_at(p, Vector3.FORWARD, 0.0, 1.0).z
	var zb: float = wall_at(p, Vector3.BACK, 0.0, 1.0).z
	var top: float = ceil_at(gx, gz) - 0.02
	var fy: float = level.floor_y(gx, gz)
	var g0 := gz - 0.88                        # la reja (1,72 m) ocupa g0..g1
	var g1 := gz + 0.88
	var malla := M_malla()
	var post: Material = P.textured("rust", Color(0.5, 0.42, 0.36), 0.75, 0.6, 3.0)
	# el hoyo va en el tramo de malla mas ancho a un lado de la reja (de 0,95 m), a 20 cm del poste de la reja
	var hole0 := g0 - 1.15
	var hole1 := g0 - 0.2
	if g0 - za < 1.3 and zb - g1 >= 1.3:
		hole0 = g1 + 0.2
		hole1 = g1 + 1.15
	polv_hole = Rect2(gx - 0.3, hole0, 0.9, hole1 - hole0)       # se cruza agachado: dispara el grito lejano
	var HH := 1.3
	# paneles de malla (piso a techo) a cada lado de la reja
	var segs: Array = [[za - 0.1, hole0], [hole1, g0], [g1, zb + 0.1]] if hole1 <= g0 else [[za - 0.1, g0], [g1, hole0], [hole1, zb + 0.1]]
	for seg in segs:
		var z0: float = seg[0]
		var z1: float = seg[1]
		if z1 - z0 < 0.02:
			continue
		_quad_mesh(Vector3(gx, fy, z0), Vector3(0, 0, z1 - z0), Vector3(0, top - fy, 0), 1, 1, malla)
		_col_support(Vector3(0.08, top - fy, z1 - z0), Vector3(gx, (fy + top) * 0.5, (z0 + z1) * 0.5))
	# sobre el hoyo: malla y colision solo arriba
	_quad_mesh(Vector3(gx, fy + HH, hole0), Vector3(0, 0, hole1 - hole0), Vector3(0, top - fy - HH, 0), 1, 1, malla)
	_col_support(Vector3(0.08, top - fy - HH, hole1 - hole0), Vector3(gx, (fy + HH + top) * 0.5, (hole0 + hole1) * 0.5))
	# el pedazo arrancado: malla doblada hacia adentro y alambres cortados en el borde del hoyo
	var flap := _quad_mesh(Vector3(0, 0, 0), Vector3(0, 0, hole1 - hole0 - 0.1), Vector3(0, HH - 0.15, 0), 1, 1, malla)
	flap.position = Vector3(gx + 0.02, fy + 0.02, hole0 + 0.05)
	flap.rotation = Vector3(0.0, -1.1, -0.25)
	for k in 6:
		var y := fy + HH - 0.02
		var z := hole0 + 0.08 + k * 0.15
		_rod(self, Vector3(gx, y, z), Vector3(gx + rng.randf_range(-0.12, 0.12), y - rng.randf_range(0.05, 0.14), z + rng.randf_range(-0.04, 0.04)), 0.0025, post, 4)
	# postes entre paneles
	for z in [za, hole0, hole1, g0, g1, zb]:
		_flat_box(Vector3(0.06, top - fy, 0.06), Vector3(gx, (fy + top) * 0.5, z), post)
	# la reja misma cerrada con candado (antes estaba abierta): no se pasa por ahi
	_col_support(Vector3(0.1, 2.46, g1 - g0), Vector3(gx, fy + 1.23, gz))
	if gz - 0.88 > 0:
		pass
	var lk := StaticBody3D.new()
	lk.collision_layer = 16
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.2, 1.2, g1 - g0)
	cs.shape = bs
	lk.add_child(cs)
	lk.position = Vector3(gx - 0.1, fy + 1.0, gz)
	lk.set_meta("inter", {"kind": "locked", "name": "Reja del polvorín", "msg": "La reja del polvorín tiene un candado nuevo y una cadena gruesa. Más allá, a un costado, la malla está rota cerca del piso."})
	add_child(lk)
	_cab_box(self, Vector3(0.05, 0.06, 0.025), Vector3(gx - 0.06, fy + 1.05, g1 - 0.1), P.mats["M_brass"])


# ------------------------------------------------------------------ GALERIA 7
func _galeria7() -> void:
	# x 49.5..79.5 en z 111; puerta de ventilacion en x 72 (cerrada mientras no haya energia)
	var dp := onf(Vector3(72.0, 0, 111.0))
	g7_door = _sp("compuerta", dp, PI * 0.5)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1 | 16
	g7_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.4, 3.6, 3.6)
	g7_col.shape = bs
	g7_col.position = Vector3(0, 1.8, 0)
	sb.add_child(g7_col)
	sb.position = dp
	sb.set_meta("inter", {"kind": "g7door", "name": "Puerta de ventilación G7"})
	sb.set_meta("outline_node", g7_door)
	add_child(sb)
	level._sign("GALERÍA 7  ·  PUERTA DE VENTILACIÓN\nMANTENER CERRADA", Vector3(72.6, dp.y + 3.0, 111.0), PI * 0.5, Color(0.92, 0.8, 0.45), 64, 0.0011, true, "none_plate")
	_wall_spray("spray_g7", Vector3(76.0, dp.y + 1.8, wall_at(Vector3(76, 0, 111), Vector3.FORWARD, 0.0).z), Vector3.BACK, 1.1)
	# tras la puerta: roca sin fortificar, lamparas de casco tiradas que marcan el camino a la frente
	for k in 2:
		var x := 66.0 - k * 3.6
		var p: Vector3 = level._on_floor(Vector3(x, 0, 111.0 + (0.3 if k % 2 == 0 else -0.25)), 0.85)
		_floor_lamp(p, rng.randf() * TAU, k)
	# huellas de bota en el barro que van todas hacia la frente
	for k in 6:
		var x := 68.0 - k * 1.25
		var p := onf(Vector3(x, 0, 111.0 + (0.25 if k % 2 == 0 else -0.25)))
		_decal("bootprint", p + Vector3(0, 0.02, 0), Vector3(0.12, 0.3, 0.3), Vector3(0, -PI * 0.5 + rng.randf_range(-0.2, 0.2), 0), 0.8)
	# chaqueta colgada de una caneria con un casco encima: de lejos parece una persona parada (no lo es)
	var jp := onf(Vector3(63.0, 0, wall_at(Vector3(63, 0, 111), Vector3.FORWARD, 0.25).z))
	_flat_box(Vector3(1.6, 0.06, 0.06), jp + Vector3(0, 1.85, -0.05), M["pipe_water"])
	var jk := _sp("chaqueta", jp + Vector3(0, 1.82, 0.08), PI)
	var _j = jk
	_sp("casco", jp + Vector3(0.0, 1.92, 0.1), PI)          # (25-11 d) sobre la chaqueta, ya no metido en la roca


func _floor_lamp(p: Vector3, yaw: float, k: int) -> void:
	var h := _sp("casco", p + Vector3(0, 0.0, 0), yaw)
	h.rotation = Vector3(rng.randf_range(-0.25, 0.25), yaw, PI * 0.5 + rng.randf_range(-0.15, 0.15))
	h.position.y += 0.17
	if k == 3:
		return                                  # esa lampara ya se agoto
	var sl := SpotLight3D.new()
	sl.light_color = Color(1.0, 0.92, 0.78)
	sl.light_energy = 1.4
	sl.spot_range = 5.0
	sl.spot_angle = 26.0
	sl.shadow_enabled = k % 2 == 0
	sl.position = p + Vector3(0, 0.12, 0)
	add_child(sl)
	sl.look_at(p + Vector3(cos(yaw) * 2.0, 0.05, sin(yaw) * 2.0))
	lamps_floor.append([h, sl, true])


# ------------------------------------------------------------------ CAVERNA NATURAL (antes de la frente)
## La galeria 7 rompio una cavidad natural: laguna oscura al norte, el paso con agua a la rodilla (y un hoyo al
## torso para el que se salga de la cuerda), barro al poniente y estalactitas (las pone level.gd en celdas C/W).
## La cuadrilla dejo una cuerda guia en postes, un foco a bateria y un cartel; en el barro quedo una bota.
func _caverna() -> void:
	var yel := Color(0.75, 0.55, 0.12)
	level._sign("PELIGRO  ·  CAVIDAD NATURAL
AGUA PROFUNDA  ·  SIGA LA CUERDA", onf(Vector3(62.2, 0, 109.0)) + Vector3(0, 1.45, 0), PI * 0.5, Color(0.62, 0.12, 0.08), 96, 0.0008, true, "posts")
	# cuerda guia por el borde sur del paso inundado (los postes van en lo seco o en el agua baja)
	var prev = null
	var x := 60.0
	while x > 40.0:
		var pp: Vector3 = onf(Vector3(x, 0, 113.6 + sin(x * 0.4) * 0.3))
		_sp("poste_guia", pp, 0.0)
		if prev != null:
			level._rope((prev as Vector3) + Vector3(0, 0.85, 0), pp + Vector3(0, 0.85, 0))
		prev = pp
		x -= 2.6
	# foco de faena a bateria sobre una roca seca, apuntando a la laguna
	var fp: Vector3 = level._on_floor(Vector3(59.5, 0, 103.0))
	var ft: Node3D = P.spawn("foco_tripode", self, fp, PI * 0.8)
	# (25-11 d) apoyado en el punto mas alto de la roca bajo sus patas (antes quedaba hundido 25 cm)
	var fab := _world_aabb(ft)
	var top_f: float = -99.0
	for ix in 3:
		for iz in 3:
			var qx: float = fab.position.x + fab.size.x * ix * 0.5
			var qz: float = fab.position.z + fab.size.z * iz * 0.5
			var hr = level.rock_hit(Vector3(qx, fp.y + 1.5, qz), Vector3(qx, fp.y - 1.0, qz))     # la grilla no calza con la roca real
			top_f = maxf(top_f, (hr as Vector3).y if hr != null else level.floor_y(qx, qz))
	ft.position.y += top_f - fab.position.y
	fp = ft.position
	cav_led = SpotLight3D.new()
	cav_led.light_color = Color(0.95, 0.97, 1.0)
	cav_led.light_energy = 4.4
	cav_led.spot_range = 16.0
	cav_led.spot_angle = 50.0
	cav_led.light_volumetric_fog_energy = 1.8
	cav_led.shadow_enabled = true
	add_child(cav_led)
	cav_led.position = fp + Vector3(0, 1.72, 0)
	cav_led.rotation = Vector3(-0.25, PI * 0.8, 0)
	# la laguna: un casco flotando de lado, cerca de la orilla
	var hh := _sp("casco", Vector3(52.0, level.WATER_Y - 0.06, 105.5), 1.3)
	hh.rotation = Vector3(0.5, 1.3, 2.4)
	# bota hundida en el barro, sola
	var bt := _sp("botas", onf(Vector3(43.6, 0, 118.2)) + Vector3(0, -0.12, 0), 0.7)
	bt.rotation.x = 0.25
	for k in 9:
		var pp2: Vector3 = onf(Vector3(44.5 - k * 0.7, 0, 112.6 + (0.22 if k % 2 == 0 else -0.22)))
		_decal("bootprint", pp2 + Vector3(0, 0.03, 0), Vector3(0.12, 0.3, 0.3), Vector3(0, -PI * 0.5 + rng.randf_range(-0.2, 0.2), 0), 0.9)
	# calcita bajo los goteos y polvo/vapor flotando sobre el agua tibia
	for gp in [Vector2(17, 37), Vector2(19, 38), Vector2(16, 34), Vector2(18, 40)]:
		var fp2: Vector3 = level.surf(gp.x * CELL + 0.4, gp.y * CELL - 0.3, 0.0)
		_decal("decal_calcita", fp2 + Vector3(0, 0.05, 0), Vector3(0.8, 0.4, 0.8), Vector3.ZERO, 0.8)
	var mist := dust_node(Vector3(8.0, 0.35, 6.0), 260)
	mist.position = Vector3(51.0, level.WATER_Y + 0.4, 108.0)
	add_child(mist)
	# marca de topografia en una roca a la salida
	_wall_spray("spray_ok", Vector3(41.0, 1.6, wall_at(Vector3(41, 0, 111), Vector3.FORWARD, 0.0).z), Vector3.BACK, 0.8)


# ------------------------------------------------------------------ FRENTE G7
func _frente() -> void:
	# x 37.5..49.5, z 106.5..115.5. Roca recien tronada, escombro, PERFO-2 bajo un planchon, la caja negra.
	var c := Vector3(31.5, 0, 111)
	level._rubble(c + Vector3(-2.0, 0, 2.5), 2.6, 36, 0.8)
	level._rubble(c + Vector3(2.5, 0, -2.6), 2.0, 22, 0.6)
	level._perfo_wreck(Vector3(33.6, 0, 113.4))
	# planchon: losa plana de roca que se solto del techo (el accidente mas comun bajo tierra)
	var slab := MeshInstance3D.new()
	slab.mesh = level.boulder_mesh(9071, 1.0)
	slab.material_override = level.mats["rock"]
	slab.scale = Vector3(2.4, 0.42, 1.6)
	slab.position = onf(Vector3(33.4, 0, 113.5)) + Vector3(0, 0.62, 0)
	slab.rotation = Vector3(0.08, 0.4, -0.12)
	add_child(slab)
	var ssb := StaticBody3D.new()
	var scs := CollisionShape3D.new()
	scs.shape = slab.mesh.create_convex_shape(true, true)
	ssb.add_child(scs)
	slab.add_child(ssb)
	# hueco del techo de donde cayo (mas oscuro) y polvo que todavia baja
	_decal("decal_grieta", Vector3(33.4, ceil_at(33.4, 113.5) - 0.2, 113.5), Vector3(2.6, 1.2, 1.8), Vector3(PI, 0.4, 0), 0.9)
	var dust := dust_node(Vector3(4, 1.6, 3.5), 140)
	dust.position = c + Vector3(0, 2.0, 0)
	add_child(dust)
	# caja negra de PERFO-2 tirada junto al robot
	var bb := _sp("caja_negra", onf(Vector3(32.0, 0, 112.2)) + Vector3(0, 0.02, 0), 0.7)
	_label_quad(bb, "label_cajanegra", Vector2(0.22, 0.11), Vector3(0, 0.09, -0.1055))
	_inter(bb, Vector3(0.5, 0.3, 0.4), Vector3(0, 0.12, 0), {"kind": "blackbox", "name": "Reproducir el registro de PERFO-2"}, false)
	# cuaderno de bolsillo de Paz, abierto en el piso
	note(onf(Vector3(29.0, 0, 109.4)) + Vector3(0, 0.03, 0), Vector3(0, 0.6, 0), "Libreta de T. Paz", "16/11, 03:11. El eco volvió hueco y la geóloga se puso blanca. Galen dice que nadie se acerca hasta que baje el polvo.\n\nSale aire frío por una grieta del lado izquierdo de la frente, y huele a moneda.\n\nTres golpes del otro lado. Kobel dice que es la roca asentándose, pero la roca no golpea tres veces.", "apuro", "papel_rayas", Vector2(0.15, 0.2))
	# muro oeste de la frente: la grieta tapada con roca suelta, con spray de NO PASAR encima
	_plug()
	_wall_spray("spray_nopasar", Vector3(wall_at(c, Vector3.LEFT, 0.0).x, 2.6, 109.6), Vector3.RIGHT, 1.3)
	_wall_spray("spray_x", Vector3(wall_at(c + Vector3(0, 0, 3), Vector3.LEFT, 0.0).x, 1.4, 113.4), Vector3.RIGHT, 0.7)
	level._barrier(Vector3(37.2, 0, 112.0), Vector3(37.2, 0, 110.0), "PELIGRO\nZONA DE TRONADURA")
	level._led(Vector3(35.5, 0, 108.4), PI * 0.65, 0.4, 2.2)


## Tapon de la grieta: rocas sueltas apiladas en la boca (x ~37, z 111). Se rompen con la picota.
func _plug() -> void:
	plug_c = Vector3(25.0, level.floor_y(25.0, 111.0), 111.0)
	var specs := [[Vector3(0.0, 0.45, -0.6), 1.15], [Vector3(0.1, 0.45, 0.6), 1.1], [Vector3(0.0, 1.15, 0.0), 0.95], [Vector3(0.25, 0.3, 0.0), 0.8]]
	for i in specs.size():
		var rb: RigidBody3D = level.make_rock(plug_c + specs[i][0], float(specs[i][1]), 300 + i * 17)
		plug_rocks.append(rb)
	# brillo rojo muy tenue entre las rocas (el berilo detras)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.15, 0.12)
	l.light_energy = 0.25
	l.omni_range = 2.5
	l.position = plug_c + Vector3(-0.8, 0.7, 0)
	add_child(l)
	crystal_lights.append([l, 0.25])
	# aire frio que sale entre las rocas: polvo que se mueve hacia adentro de la frente
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.2, 0.8, 1.2)
	pm.direction = Vector3(1, 0.05, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3.ZERO
	var dr := Gradient.new()
	dr.set_color(0, Color(1, 1, 1, 0))
	dr.add_point(0.3, Color(1, 1, 1, 0.5))
	dr.set_color(dr.get_point_count() - 1, Color(1, 1, 1, 0))
	var dt := GradientTexture1D.new()
	dt.gradient = dr
	pm.color_ramp = dt
	var wind := GPUParticles3D.new()
	wind.process_material = pm
	wind.draw_pass_1 = soft_particle_mat(Color(0.9, 0.9, 0.95, 0.25), 0.02)[1]
	wind.amount = 40
	wind.lifetime = 5.0
	wind.position = plug_c + Vector3(0.6, 0.6, 0)
	add_child(wind)


func plug_left() -> int:
	var n := 0
	for r in plug_rocks:
		if is_instance_valid(r) and not (r as Node).is_queued_for_deletion() and (r as CollisionObject3D).collision_layer != 0:
			n += 1
	# los trozos que cayeron tambien pueden tapar: se cuenta lo que quede en la boca
	for r in level._alive_rocks():
		var p: Vector3 = (r as Node3D).global_position
		var rr: float = (r as Node).get_meta("inter")["r"]
		if r in plug_rocks:
			continue
		if absf(p.x - plug_c.x) < 1.0 and absf(p.z - plug_c.z) < 1.4 and rr > 0.5:
			n += 1
	return n


# ------------------------------------------------------------------ GRIETA
func _grieta() -> void:
	# x 19.5..37.5 en z 111 y luego (7, 38..40) hasta la camara natural (6..8, 41..42)
	# cristales de berilo rojo asomando de las paredes, cada vez mas, con un brillo que late
	var pts := []
	for k in 26:
		var x := 24.0 - k * 0.6
		pts.append(Vector3(x, 0, 111.0 + rng.randf_range(-1.0, 1.0)))
	for k in 18:
		pts.append(Vector3(9.0 + rng.randf_range(-1.0, 1.0), 0, 112.5 + k * 0.55))
	for k in 30:
		pts.append(Vector3(9.0 + rng.randf_range(-4.0, 4.0), 0, 122.5 + rng.randf_range(0, 4.5)))
	var xs := []
	for i in pts.size():
		var p: Vector3 = pts[i]
		# (19-11) nada de cristales junto al hueco: medidos hacia la boca del pozo quedaban tirados en el piso
		# como laminas rojas
		if Vector2(p.x - 9.0, p.z - 125.4).length() < 2.6:
			continue
		var deep := float(i) / pts.size()
		var side := Vector3(0, 0, 1) if i < 26 else Vector3(1, 0, 0)
		var sgn := 1.0 if rng.randf() < 0.5 else -1.0
		# (18-11) la roca se mide A LA ALTURA del cristal: medida a 1,4 m y puesto a 0,05-0,9 m del piso, el muro
		# ahi abajo estaba en otro lado y los berilos quedaban flotando en el aire
		var hh := rng.randf_range(0.05, 0.9)
		var fy0: float = level.floor_y(p.x, p.z)
		var hit = level.rock_hit(Vector3(p.x, fy0 + hh, p.z), Vector3(p.x, fy0 + hh, p.z) + side * sgn * 6.0)
		if hit == null:
			continue
		var w: Vector3 = (hit as Vector3) - side * sgn * 0.02
		var y: float = w.y
		var n := rng.randi_range(2, 5)
		for j in n:
			var s := rng.randf_range(0.015, 0.045) * (0.6 + deep * 1.4)
			var ln := s * rng.randf_range(3.0, 7.0)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9)))
			b = Basis(b.x, b.y, b.z)
			var dir := (-side * sgn + Vector3(0, rng.randf_range(-0.3, 0.6), 0) + b.x * 0.3).normalized()
			var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(s, ln, s))
			xs.append(Transform3D(basis, w + Vector3(0, y - w.y, 0) + dir * ln * 0.35))
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 6                    # prisma hexagonal: el habito real del berilo
	cm.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = crystal_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	for p in [Vector3(16.0, 0.5, 111.0), Vector3(9.0, 0.6, 117.0), Vector3(9.0, 0.8, 124.5)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.16, 0.12)
		l.light_energy = 0.22
		l.omni_range = 4.0
		l.position = onf(p) + Vector3(0, p.y, 0)
		add_child(l)
		crystal_lights.append([l, 0.22])
	# final de la grieta: un hueco en el piso de la camara natural con una escalera de madera muy vieja
	var hp := onf(Vector3(9.0, 0, 125.4))
	_deep_scene(hp)              # (18-11) pozo real con escalera, sangre y la lampara tirada (antes un disco negro)
	var sb: StaticBody3D = level._inter(hp, Vector3(1.4, 0.6, 1.4), {"kind": "deep", "name": "escalera de madera"}, false)
	var _s = sb
	# viento frio que sube del hueco
	var bub := _steam(self, hp + Vector3(0, -0.2, 0), 0.7)
	bub.amount = 5
	# cuerpo invisible para el derrumbe que tapa la grieta detras del jugador (se activa en el evento)
	crawl_body = StaticBody3D.new()
	crawl_body.collision_layer = 0
	var ccs := CollisionShape3D.new()
	var cbs := BoxShape3D.new()
	cbs.size = Vector3(1.2, 2.0, 3.0)
	ccs.shape = cbs
	ccs.position = Vector3(0, 1.0, 0)
	crawl_body.add_child(ccs)
	crawl_body.position = onf(Vector3(22.0, 0, 111.0))
	add_child(crawl_body)


# ------------------------------------------------------------------ EQUIPAMIENTO EXTRA (que cada sala se sienta usada)
func _extras() -> void:

	# --- TALLER: viga con tecle sobre el scoop, neumatico de repuesto, bateas con tambores, lineas pintadas
	var beam_z := 38.6
	var cy := ceil_at(100.0, beam_z)
	_flat_box(Vector3(9.0, 0.3, 0.16), Vector3(99.5, cy - 0.35, beam_z), P.mats["M_sodio"])
	for x in [95.2, 103.8]:
		_flat_box(Vector3(0.2, 0.06, 0.4), Vector3(x, cy - 0.17, beam_z), P.mats["M_steel_dark"])
		_flat_box(Vector3(0.03, 0.2, 0.03), Vector3(x, cy - 0.05, beam_z), P.mats["M_galv"])
	if P.has("polea"):
		var hoist := _sp("polea", Vector3(101.0, cy - 0.75, beam_z), 0.0)
		var _h = hoist
	_flat_box(Vector3(0.02, 1.0, 0.02), Vector3(101.0, cy - 1.4, beam_z), P.mats["M_steel_dark"])
	level._sign("CARGA MÁX. 5 t", Vector3(97.0, cy - 0.35, beam_z + 0.085), 0.0, Color(0.1, 0.1, 0.1), 48, 0.0012, false)
	var tire := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.78
	tm.bottom_radius = 0.78
	tm.height = 0.58
	tm.radial_segments = 28
	tire.mesh = tm
	tire.material_override = P.mats["M_rubber"]
	var tw := wall_at(Vector3(99, 0, 44), Vector3.RIGHT, 0.32)
	tire.position = onf(Vector3(tw.x - 0.1, 0, 46.5)) + Vector3(0, 0.78, 0)
	tire.rotation = Vector3(0, 0, PI * 0.5 - 0.12)
	add_child(tire)
	_col_box(Vector3(0.6, 1.56, 1.56), tire.position)
	var sp := onf(Vector3(tw.x - 0.85, 0, 41.2))
	_flat_box(Vector3(1.65, 0.28, 1.65), sp + Vector3(0, 0.14, 0), P.mats["M_sodio"])
	_col_support(Vector3(1.65, 1.2, 1.65), sp + Vector3(0, 0.6, 0))
	for k in 4:
		var over := {}
		if k == 2:                      # (L07) el tambor de fluido hidraulico, tenido de rojo
			var red: StandardMaterial3D = P.paint(Color(0.42, 0.06, 0.05), 0.55, 0.5)
			over = {"M_drum": red, "M_tambor_print": red}
		var dr: Node3D = P.spawn("tambor", self, sp + Vector3(-0.4 + (k % 2) * 0.8, 0.28, -0.4 + (k / 2) * 0.8), (-PI * 0.5 if k == 2 else rng.randf() * TAU), over)
		if k == 2:
			var hl := _stencil("FLUIDO HIDRÁULICO
ISO VG 46 · TEÑIDO ROJO", 40, Color(0.92, 0.9, 0.84))
			dr.add_child(hl)
			hl.position = Vector3(0, 0.55, 0.3)
			_inter(dr, Vector3(0.7, 0.95, 0.7), Vector3(0, 0.45, 0), {"kind": "examine", "name": "Mirar el tambor rojo", "text": "Fluido hidráulico para el scoop y los perforadores. Viene teñido de rojo para que las fugas se vean en el barro. Tiene el mismo olor dulzón de la mancha que está bajo el balde del scoop.", "snd": "papel"}, false)
	level._sign("BATEA ANTIDERRAME", sp + Vector3(-0.63, 0.2, 0), -PI * 0.5, Color(0.1, 0.1, 0.1), 40, 0.0011, false)
	for z in [36.6, 40.8]:
		_decal("decal_rayas", onf(Vector3(100.5, 0, z)), Vector3(9.0, 0.5, 0.12), Vector3.ZERO, 0.8, Color(0.95, 0.75, 0.2))
	level._sign("TALLER DE MANTENCIÓN  ·  SCOOP Y EQUIPOS", Vector3(wall_at(Vector3(99, 0, 42), Vector3.LEFT, 0.06).x, level.floor_y(92, 42) + 3.0, 39.6), PI * 0.5, Color(0.92, 0.8, 0.45), 64, 0.0012, true, "wall")
	# --- COMEDOR: segunda mesa con sillas plegables, dispensador de agua, basurero, perchero con chaquetas
	var t2 := onf(Vector3(66.8, 0, 51.0))
	_sp("mesa_comedor", t2, PI * 0.5, true)
	for k in 4:
		var side := 1.0 if k < 2 else -1.0
		var ch := _sp("silla_plegable", onf(t2 + Vector3(side * 0.75, 0, -0.5 + (k % 2) * 1.0)), PI * 0.5 * side + rng.randf_range(-0.2, 0.2))
		var _c = ch
	_sp("taza", t2 + Vector3(0.1, 0.76, 0.3), 0.4)
	_sp("libreta", t2 + Vector3(-0.15, 0.76, -0.4), 0.2)
	var sz := wall_at(Vector3(64.5, 0, 51), Vector3.BACK, 0.35).z
	_sp("dispensador", onf(Vector3(67.6, 0, sz - 0.1)), 0.0, true)
	_sp("basurero", onf(Vector3(68.5, 0, sz - 0.15)), 0.3, true)
	var nzw := wall_at(Vector3(64.5, 0, 51), Vector3.FORWARD, 0.06).z
	var ry: float = level.floor_y(66, 48) + 1.75
	_flat_box(Vector3(1.6, 0.05, 0.05), Vector3(66.6, ry, nzw + 0.06), P.mats["M_steel_dark"])
	# perchero apernado: dos brazos del riel al muro real, con su placa
	for bx in [65.95, 67.25]:
		var wh = level.rock_hit(Vector3(bx, ry, nzw + 0.4), Vector3(bx, ry, nzw - 1.5))
		var wz: float = (wh as Vector3).z if wh != null else nzw
		var ln: float = maxf(0.04, nzw + 0.06 - wz)
		_flat_box(Vector3(0.03, 0.04, ln), Vector3(bx, ry, wz + ln * 0.5), P.mats["M_steel_dark"])
		_flat_box(Vector3(0.08, 0.14, 0.01), Vector3(bx, ry, wz + 0.005), P.mats["M_steel_dark"])
	for k in 3:
		var jk := _sp("chaqueta", Vector3(66.0 + k * 0.55, level.floor_y(66, 48) + 1.72, nzw + 0.2), PI)
		var _j = jk
	# --- SUBESTACION: bandejas de cables del transformador a los tableros, alfombra dielectrica, CO2
	var nz := wall_at(Vector3(100.5, 0, 69), Vector3.FORWARD, 0.45).z
	var ty: float = level.floor_y(100.5, 69) + 3.2
	var x := 98.0
	while x <= 104.0:
		_batch("bandeja", Transform3D(Basis.IDENTITY, Vector3(x, ty, nz + 0.6)))
		x += 1.0
	for xx in [98.5, 101.0, 103.5]:
		_flat_box(Vector3(0.012, ceil_at(xx, nz + 0.6) - ty, 0.012), Vector3(xx, (ty + ceil_at(xx, nz + 0.6)) * 0.5, nz + 0.6), P.mats["M_galv"])
	_flat_box(Vector3(0.06, ty - level.floor_y(98.5, nz) - 2.0, 0.06), Vector3(98.5, (ty + level.floor_y(98.5, nz) + 2.0) * 0.5, nz + 0.3), P.mats["M_steel_dark"])
	var mat_rb := MeshInstance3D.new()
	var mbm := BoxMesh.new()
	mbm.size = Vector3(3.2, 0.012, 1.0)
	mat_rb.mesh = mbm
	mat_rb.material_override = P.textured("fabric", Color(0.08, 0.08, 0.075), 0.95, 0.0, 3.0)
	mat_rb.position = onf(Vector3(100.0, 0, nz + 1.0)) + Vector3(0, 0.006, 0)
	add_child(mat_rb)
	_sp("tablero_energia", onf(Vector3(100.6, 0, nz + 0.05)), PI, true)
	_sp("extintor", onf(Vector3(105.0, 0, nz + 0.3)), PI)
	# --- GEOLOGIA: tarimas con cajas de muestras esperando subir, sacos de muestras
	for k in 3:
		var pp := onf(Vector3(60.3 + k * 1.15, 0, 90.4))
		_flat_box(Vector3(1.0, 0.14, 0.8), pp + Vector3(0, 0.07, 0), P.mats["M_wood_old"])
		for j in 2:
			_sp("caja_muestras", pp + Vector3(0, 0.14 + j * 0.102, 0), rng.randf_range(-0.05, 0.05))
		_col_support(Vector3(1.0, 0.4, 0.8), pp + Vector3(0, 0.2, 0))
	# --- ESTACION: tarima de madera bajo las cajas de carga
	_flat_box(Vector3(2.0, 0.14, 0.9), onf(Vector3(77.0, 0, 26.9)) + Vector3(0, 0.07, 0), P.mats["M_wood_old"])


# ------------------------------------------------------------------ MODELOS ESCANEADOS CC0 (Poly Haven)
## Objetos reales escaneados (licencia CC0, RECURSOS/polyhaven_modelos/LICENCIA.txt): herramientas, sacos de
## cemento para reparar el shotcrete, bidones, botas de goma, cajas plasticas, botiquin, escalera de madera...
var _ph_cache := {}


func _ph(id: String, pos: Vector3, rot_y := 0.0, k := 1.0, tilt := Vector3.ZERO) -> Node3D:
	var path := "res://models/polyhaven/%s/%s_1k.gltf" % [id, id]
	if not ResourceLoader.exists(path):
		return null
	if not _ph_cache.has(id):
		_ph_cache[id] = load(path)
	var n: Node3D = (_ph_cache[id] as PackedScene).instantiate()
	add_child(n)
	n.position = pos
	n.rotation = Vector3(tilt.x, rot_y, tilt.z)
	n.scale = Vector3.ONE * k
	n.set_meta("ph", id)
	return n


## (19-11) Modelo de Poly Haven acostado sobre su cara mas ancha (el eje mas delgado queda vertical) y apoyado
## por su punto mas bajo en 'pos.y' (cubierta de un banco o el piso).
func _ph_flat(id: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var n := _ph(id, pos, 0.0)
	if n == null:
		return null
	var ab := _world_aabb(n)
	var tilt := Basis.IDENTITY
	if ab.size.x < ab.size.y and ab.size.x <= ab.size.z:
		tilt = Basis(Vector3.BACK, PI * 0.5)
	elif ab.size.z < ab.size.y and ab.size.z < ab.size.x:
		tilt = Basis(Vector3.RIGHT, -PI * 0.5)
	n.basis = Basis(Vector3.UP, rot_y) * tilt
	ab = _world_aabb(n)
	n.global_position += Vector3(pos.x - ab.get_center().x, pos.y + 0.002 - ab.position.y, pos.z - ab.get_center().z)
	n.set_meta("nofit", true)
	n.set_meta("apoyado", true)
	return n


func _polyhaven() -> void:
	if "--sinph" in OS.get_cmdline_user_args():
		return
	# --- taller: carro de herramientas junto al banco, cajonera, llaves sobre el banco, combo y aceite
	var nz := wall_at(Vector3(99, 0, 40), Vector3.FORWARD, 0.4).z
	_ph("tool_cart", onf(Vector3(98.9, 0, nz + 0.75)), PI + 0.2)
	_ph("metal_tool_chest", onf(Vector3(101.3, 0, nz + 0.35)), 0.0)
	var ws := onf(Vector3(97.0, 0, nz + 0.45))
	# (19-11) la llave Stillson venia parada y con la mitad metida en la cubierta: ahora acostada sobre su cara
	_ph_flat("pipe_wrench", ws + Vector3(-0.68, 0.905, 0.12), 1.2)        # (25-11 b) separada de la caja de herramientas
	_ph_flat("screwdrivers_02", ws + Vector3(-0.15, 0.905, 0.18), 0.4)
	_ph("sledgehammer_01", onf(Vector3(102.5, 0, 40.4)) + Vector3(0, 0.02, 0), 0.7, 1.0, Vector3(0, 0, PI * 0.5))
	_ph("oil_tin", onf(Vector3(99.2, 0, 40.4)), 0.3)
	_ph("metal_jerrycan", onf(Vector3(103.6, 0, 39.4)), -0.6)
	# sacos de cemento para reparar el shotcrete, apilados en el rincon suroeste del taller
	var cb := onf(Vector3(93.4, 0, 48.2))
	for i in 7:
		var row := 0 if i < 4 else (1 if i < 6 else 2)
		var col := i if i < 4 else (i - 4 if i < 6 else 0)
		_ph("cement_bag", cb + Vector3(col * 0.48 + row * 0.24, row * 0.13, rng.randf_range(-0.03, 0.03)), PI * 0.5 + rng.randf_range(-0.12, 0.12))
	_col_support(Vector3(2.0, 0.45, 0.7), cb + Vector3(0.72, 0.22, 0))
	# --- estacion: cajas plasticas apiladas y una caja electrica al lado del telefono
	for k in 3:
		_ph("plastic_crate_01", onf(Vector3(84.6, 0, 26.9)) + Vector3(0, k * 0.27, 0), rng.randf_range(-0.08, 0.08))
	# --- comedor: termo, bidon de agua junto al dispensador, botas de goma bajo los casilleros, bolsa de basura
	var sz := wall_at(Vector3(64.5, 0, 51), Vector3.BACK, 0.35).z
	_ph("plastic_bottle_gallon", onf(Vector3(67.0, 0, sz - 0.25)), 0.4)
	_ph("trashbag", onf(Vector3(69.0, 0, sz - 0.3)), 1.1)
	# (25-11) el termo ya no pisa la libreta (quedaban fundidos): va mas al extremo de la mesa
	_ph("modified_thermos", onf(Vector3(66.8, 0, 51.0)) + Vector3(-0.24, 0.76, -0.84), 0.8)
	# (18-11) tarjeta de acceso de Litvak olvidada en la mesa, junto al termo: abre su candado electronico
	# (19-11) al otro lado del termo, lejos de la libreta (antes quedaba debajo de ella y no se veia)
	var cardp: Vector3 = onf(Vector3(66.8, 0, 51.0)) + Vector3(0.16, 0.7615, -0.68)
	var card := Node3D.new()
	card.position = cardp
	card.rotation.y = 0.5
	add_child(card)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.86, 0.87, 0.9)
	cm.roughness = 0.35
	_cab_box(card, Vector3(0.054, 0.0015, 0.086), Vector3.ZERO, cm)
	var cardb := StandardMaterial3D.new()
	cardb.albedo_color = Color(0.12, 0.3, 0.55)
	_cab_box(card, Vector3(0.054, 0.0016, 0.02), Vector3(0, 0.0001, -0.033), cardb)
	var cl := Label3D.new()
	cl.text = "Á. LITVAK\nELÉCTRICO\nN.° 0417"
	cl.font_size = 18
	cl.pixel_size = 0.0004
	cl.modulate = Color(0.1, 0.1, 0.1)
	cl.outline_size = 0
	cl.rotation.x = -PI * 0.5
	cl.position = Vector3(0, 0.0012, 0.01)
	card.add_child(cl)
	_inter(card, Vector3(0.2, 0.08, 0.2), Vector3.ZERO, {"kind": "take", "item": "tarjeta_litvak", "name": "Tomar la tarjeta de Litvak"}, false)
	# (19-11) que se note sobre la mesa: el plastico laminado devuelve un destello que recorre la tarjeta cada
	# par de segundos (como cuando le pega la lampara) y un brillo tenue, sin luz que ilumine la mesa entera
	cm.emission_enabled = true
	cm.emission = Color(0.75, 0.85, 1.0)
	cm.emission_energy_multiplier = 0.0
	cardb.emission_enabled = true
	cardb.emission = Color(0.25, 0.55, 1.0)
	cardb.emission_energy_multiplier = 0.0
	var glint := OmniLight3D.new()
	glint.light_color = Color(0.7, 0.82, 1.0)
	glint.omni_range = 0.35
	glint.light_energy = 0.0
	glint.shadow_enabled = false
	glint.position = Vector3(0, 0.05, 0)
	card.add_child(glint)
	var gt := card.create_tween().set_loops()
	gt.tween_interval(1.4)
	gt.tween_method(func(k: float):
		var e := sin(k * PI)
		cm.emission_energy_multiplier = 0.15 + 1.6 * e * e
		cardb.emission_energy_multiplier = 0.2 + 2.2 * e * e
		glint.light_energy = 0.08 + 0.35 * e * e, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	gt.tween_callback(func():
		cm.emission_energy_multiplier = 0.15
		cardb.emission_energy_multiplier = 0.2
		glint.light_energy = 0.08)
	var lz := wall_at(Vector3(64.5, 0, 51), Vector3.FORWARD, 0.3).z
	# botas al final de la fila, contra el muro y con la punta hacia la sala: frente a los casilleros chocaban
	# con las puertas al abrirlas (pedido 18-11)
	for k in 3:
		_ph("rubber_boots", onf(Vector3(64.45 + k * 0.42, 0, lz + 0.3)), PI + rng.randf_range(-0.2, 0.2))
	# --- frente: foco portatil apuntando a la frente, latas de spray de topografia y un combo
	_ph("portable_searchlight", onf(Vector3(35.0, 0, 110.2)), -PI * 0.5)
	_ph("spray_paint_bottles", onf(Vector3(28.4, 0, 108.9)), 0.6)
	_ph("sledgehammer_01", onf(Vector3(30.2, 0, 113.6)) + Vector3(0, 0.02, 0), 2.0, 1.0, Vector3(0, 0, PI * 0.5))
	# --- fondo de la grieta: la escalera de madera vieja del pozo la arma _deep_scene (una sola, de punta a punta)


# ------------------------------------------------------------------ SONIDOS DE AMBIENTE
func _sounds640() -> void:
	# goteo en el sumidero y el soplido del aire en la grieta; el resto lo pone level.gd
	_emitter("viento_grieta", Vector3(22.0, 0.8, 111.0), -14.0, 14.0, 1.0)
	_emitter("viento_grieta", Vector3(9.0, 0.8, 120.0), -12.0, 14.0, 0.85)
	if ResourceLoader.exists("res://audio/zumbido.wav"):
		_emitter("zumbido", Vector3(21.0, 0.8, 124.0), -24.0, 16.0, 0.7)


# ------------------------------------------------------------------ INTERACCION
func use(world, f: Node, data: Dictionary) -> bool:
	world_ref = world
	match String(data.get("kind", "")):
		"note":
			world.open_note(data)
			return true
		"take":
			var it := String(data["item"])
			world.give(it)
			world.play("nuevo_objeto", -4.0)
			world.ui.toast("Tomaste: " + String(world.ITEMS[it]["n"]), 3.0)
			var on: Node = f.get_meta("outline_node") if f.has_meta("outline_node") else null
			world.set_focus(f, null)
			world.player.focus = null
			if on != null:
				on.queue_free()
			f.queue_free()
			return true
		"phone":
			world.play3d("tecla", (f as Node3D).global_position, -8.0)
			if phone_ring != null:
				phone_ring.stop()
			if ev.get("phone_rang", false) and not ev.get("phone_answered", false):
				ev["phone_answered"] = true
				world.ui.toast("Levantas el auricular. La línea está abierta y se oye un eco grande, como de una sala vacía. Alguien respira muy despacio, y después cortan.", 7.0)
			else:
				world.ui.toast("Marcas la superficie, anexo 100. Suena ocupado. Marcas otra vez y lo mismo.", 4.5)
			return true
		"radio":
			world.play3d("estatica", (f as Node3D).global_position, -8.0, 1.1)
			if ev.get("radio_spoke", false):
				world.ui.toast("Aprietas el botón: «Aquí el jefe de mina, ¿me copian?». Solo vuelve estática del canal 4.", 5.0)
			else:
				_radio_voice()
			return true
		"refuge":
			world.play3d("golpes_metal", (f as Node3D).global_position + Vector3(0, 1.2, 0), -4.0, 1.1)
			world.ui.toast("Golpeas tres veces la puerta del refugio. Nadie responde. La manilla está trabada desde adentro y por el visor solo se ve el reflejo de tu lámpara.", 6.0)
			return true
		"power":
			_power_panel(world)
			return true
		"aux":
			_aux_panel(world)
			return true
		"g7door":
			if power:
				return true
			world.play3d("cerrojo", (f as Node3D).global_position + Vector3(0, 1.2, 0), -6.0, 0.8)
			world.ui.toast("La puerta de ventilación es neumática y sin energía no se mueve. El tablero de la puerta dice: ALIMENTADOR -640 BLOQUEADO.", 5.0)
			if world.objective == "" or world.objective.begins_with("Averigua") or world.objective.begins_with("Inspecciona"):
				world.objective = "Repón la energía del nivel en la subestación"
			return true
		"blackbox":
			_blackbox(world)
			return true
		"locked":
			world.play3d("golpes_metal", (f as Node3D).global_position, -10.0, 1.6)
			world.ui.toast(String(data["msg"]), 5.5)
			return true
		"deep":
			world.go_deep()
			return true
	if String(data.get("kind", "")) in ["screen", "terminal"]:
		return false                      # pantallas y terminal son de la estacion de arriba (base.gd)
	return super.use(world, f, data)


func prompt_for(data: Dictionary) -> String:
	match String(data.get("kind", "")):
		"note", "phone", "radio", "refuge", "blackbox", "take", "locked":
			return "[E] " + String(data["name"])
		"power":
			return "[E] Alimentador principal" + ("" if ev.has("lock_open") else " (bloqueado por Litvak)")
		"aux":
			return "[E] " + ("Circuito auxiliar repuesto" if power else String(data["name"]))
		"g7door":
			return "" if power else "[E] Puerta de ventilación G7 (sin energía)"
		"deep":
			return "[E] Bajar por la escalera de madera"
	if String(data.get("kind", "")) in ["screen", "terminal"]:
		return ""
	return super.prompt_for(data)


func _radio_voice() -> void:
	var w = world_ref
	ev["radio_spoke"] = true
	w.play3d("estatica", radio_node.global_position, -2.0, 1.0)
	w.start_dialog(null, ["(estática)", "¿Jefe? ¿Jefe, me copia? Habla Paz...", "Estoy pasado la frente, en algo así como una mina vieja. Hay marcos de madera y rieles chicos.",
			"No encuentro a los demás. Se escucha agua por todos lados, y algo más...", "(estática)"], func():
		# (23-11) mientras no vuelva la luz, el objetivo sigue siendo la energia: la llamada de Paz queda como relato
		if power and (w.objective.begins_with("Inspecciona") or w.objective.begins_with("Averigua")):
			w.objective = "Paz pidió ayuda desde más allá de la frente de la galería 7"
		, "RADIO · CANAL 4")


func _blackbox(w) -> void:
	w.play3d("tecla", Vector3(44.0, 0.2, 112.2), -6.0, 0.9)
	w.start_dialog(null, [
		"[03:09:40] Carga de la frente G7 conectada. Cuadrilla en el refugio de tronadura.",
		"[03:10:02] Disparo. Vibración dentro de lo esperado.",
		"[03:10:51] Eco de retorno con 1,4 s de retraso. Hay una cavidad detrás de la frente que el georradar no marcó.",
		"[03:11:30] R. GALEN: «Nadie se acerca hasta que se asiente el polvo.»",
		"[03:11:58] T. PAZ: «Hay madera atrás, miren. Son marcos viejos.»",
		"[03:12:04] Golpes desde el otro lado de la roca, tres, separados por cuatro segundos.",
		"[03:12:09] S. OPALINSKI: «... ¿escucharon eso?»",
		"[03:12:11] Caída de roca sobre la unidad. Falla de alimentación. Fin del registro.",
	], func():
		if power and (w.objective.begins_with("Averigua") or w.objective.begins_with("Revisa") or w.objective.begins_with("Inspecciona") or w.objective.begins_with("Ve a la frente")):
			w.objective = "Busca por dónde siguió la cuadrilla"
		, "REGISTRO DE PERFO-2")


var polv_hole := Rect2()
var main_panel: Node3D           # alimentador principal (tablero_energia)
var main_lock: Node3D            # candado electronico de bloqueo de Litvak con su tarjeta de peligro
var main_lock_led: MeshInstance3D
var main_jumper: Node3D          # puente de cable con cinta entre los bornes del interruptor general
var cage_door: Node3D            # puerta de malla de la jaula del circuito auxiliar
var cage_chain: Node3D           # cadena y candado de esa puerta


## Candado electronico de bloqueo (LOTO) colgado de la manilla del alimentador, con lector de tarjeta y LED,
## y la tarjeta roja de peligro de Litvak colgando del arco.
func _main_lock(tp: Vector3) -> void:
	main_lock = Node3D.new()
	main_lock.name = "candado"
	main_lock.position = tp + Vector3(-0.24, 0.36, 0.16)
	add_child(main_lock)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.16, 0.17, 0.18)
	body.roughness = 0.4
	body.metallic = 0.3
	_cab_box(main_lock, Vector3(0.058, 0.07, 0.03), Vector3(0, 0, 0), body)
	_cab_box(main_lock, Vector3(0.04, 0.03, 0.002), Vector3(0, -0.008, 0.016), P.mats["M_rubber"])     # lector
	for sx in [-0.017, 0.017]:
		_rod(main_lock, Vector3(sx, 0.034, 0), Vector3(sx, 0.07, 0), 0.0045, P.mats["M_steel"], 8)
	_rod(main_lock, Vector3(-0.017, 0.07, 0), Vector3(0.017, 0.07, 0), 0.0045, P.mats["M_steel"], 8)
	main_lock_led = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.004
	lm.height = 0.008
	main_lock_led.mesh = lm
	var led := StandardMaterial3D.new()
	led.albedo_color = Color(1.0, 0.1, 0.05)
	led.emission_enabled = true
	led.emission = Color(1.0, 0.1, 0.05)
	led.emission_energy_multiplier = 3.0
	main_lock_led.material_override = led
	main_lock_led.position = Vector3(0.018, 0.022, 0.016)
	main_lock.add_child(main_lock_led)
	var tag := StandardMaterial3D.new()
	tag.albedo_color = Color(0.78, 0.14, 0.1)
	tag.roughness = 0.6
	_cab_box(main_lock, Vector3(0.075, 0.13, 0.002), Vector3(0, -0.11, 0.004), tag)
	var lb := Label3D.new()
	lb.text = "PELIGRO\nNO OPERAR\nÁ. LITVAK\n03:05"
	lb.font = level.sign_font(true)
	lb.font_size = 28
	lb.pixel_size = 0.0006
	lb.modulate = Color(0.98, 0.95, 0.9)
	lb.outline_size = 0
	lb.position = Vector3(0, -0.11, 0.006)
	main_lock.add_child(lb)


## Bornes del interruptor general con el puente retirado (Litvak lo saco al bloquear). El puente nuevo (cable con
## cinta aislante) queda oculto hasta que el jugador lo pone. Coordenadas locales del tablero.
func _main_jumper() -> void:
	var cu: Material = P.mats["M_copper"]
	for x in [0.15, 0.25]:
		_cab_box(main_panel, Vector3(0.026, 0.022, 0.02), Vector3(x, 0.74, 0.045), cu)
	main_jumper = Node3D.new()
	main_panel.add_child(main_jumper)
	var black: Material = P.mats["M_rubber"]
	var pts := [Vector3(0.15, 0.752, 0.035), Vector3(0.155, 0.8, 0.018), Vector3(0.2, 0.825, 0.012), Vector3(0.245, 0.8, 0.018), Vector3(0.25, 0.752, 0.035)]     # z local menor = hacia la puerta
	for i in pts.size() - 1:
		_rod(main_jumper, pts[i], pts[i + 1], 0.006, black, 8)
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.05, 0.05, 0.06)
	tape.roughness = 0.35
	for p in [pts[1], pts[3]]:
		_cab_box(main_jumper, Vector3(0.018, 0.022, 0.018), p, tape)
	for p in [pts[0], pts[4]]:
		_cab_box(main_jumper, Vector3(0.012, 0.012, 0.012), p, cu)
	main_jumper.visible = false


## Jaula de malla electrosoldada pegada al muro alrededor del gabinete auxiliar: marco de angulo, costados,
## techo y fondo de malla, y una puerta de malla al frente cerrada con cadena y candado.
func _aux_cage(c: Vector3) -> void:
	var W := 1.0
	var H := 1.3
	var front := c.z + 0.62
	var back := c.z - 0.06
	var D := front - back
	var malla := M_malla()
	var ang: Material = P.textured("rust", Color(0.5, 0.42, 0.36), 0.75, 0.6, 3.0)
	var x0 := c.x - W * 0.5
	var x1 := c.x + W * 0.5
	var y0 := c.y - H * 0.5
	var y1 := c.y + H * 0.5
	for x in [x0, x1]:
		_quad_mesh(Vector3(x, y0, back), Vector3(0, 0, D), Vector3(0, H, 0), 1, 1, malla)
	_quad_mesh(Vector3(x0, y1, back), Vector3(W, 0, 0), Vector3(0, 0, D), 1, 1, malla)
	_quad_mesh(Vector3(x0, y0, back), Vector3(W, 0, 0), Vector3(0, 0, D), 1, 1, malla)
	# marco de angulo en las aristas del frente y los costados
	for x in [x0, x1]:
		for y in [y0, y1]:
			_flat_box(Vector3(0.03, 0.03, D), Vector3(x, y, back + D * 0.5), ang)
		_flat_box(Vector3(0.03, H, 0.03), Vector3(x, c.y, front), ang)
	for y in [y0, y1]:
		_flat_box(Vector3(W, 0.03, 0.03), Vector3(c.x, y, front), ang)
	# puerta de malla con bisagra a la izquierda
	cage_door = Node3D.new()
	cage_door.position = Vector3(x0 + 0.02, c.y, front + 0.02)
	add_child(cage_door)
	var dw := W - 0.04
	var dq := _quad_mesh(Vector3(0, -H * 0.5 + 0.02, 0), Vector3(dw, 0, 0), Vector3(0, H - 0.04, 0), 1, 1, malla)
	dq.reparent(cage_door, false)
	for y in [-H * 0.5 + 0.03, H * 0.5 - 0.03]:
		_cab_box(cage_door, Vector3(dw, 0.025, 0.025), Vector3(dw * 0.5, y, 0), ang)
	for x in [0.0, dw]:
		_cab_box(cage_door, Vector3(0.025, H - 0.04, 0.025), Vector3(x, 0, 0), ang)
	# cadena enrollada entre la puerta y el marco, con candado de laton
	cage_chain = Node3D.new()
	cage_chain.position = Vector3(x1 - 0.03, c.y, front + 0.04)
	add_child(cage_chain)
	var steel: Material = P.mats["M_steel"]
	for k in 7:
		var lk := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.009
		tm.outer_radius = 0.016
		tm.rings = 10
		tm.ring_segments = 6
		lk.mesh = tm
		lk.material_override = steel
		lk.position = Vector3(-0.02 + (k % 2) * 0.012, 0.09 - k * 0.026, 0)
		lk.rotation = Vector3(PI * 0.5 if k % 2 == 0 else 0.0, 0, PI * 0.5)
		cage_chain.add_child(lk)
	_cab_box(cage_chain, Vector3(0.045, 0.05, 0.02), Vector3(-0.01, -0.11, 0.0), P.mats["M_brass"])
	_rod(cage_chain, Vector3(-0.024, -0.085, 0), Vector3(-0.024, -0.06, 0), 0.004, steel, 6)
	_rod(cage_chain, Vector3(0.004, -0.085, 0), Vector3(0.004, -0.06, 0), 0.004, steel, 6)


## Corte con la cizalla (pedido 18-11): la herramienta aparece en la cadena, cierra las mandibulas, la cadena
## cae al piso con el candado y la puerta de malla se abre chirriando.
func _cut_cage(w) -> void:
	var cp: Vector3 = cage_chain.global_position
	var cz: Node3D = P.spawn("it_cizalla", self, cp + Vector3(0.45, -0.2, 0.45), 0.0)
	cz.look_at_from_position(cp + Vector3(0.45, -0.2, 0.45), cp, Vector3.UP)
	cz.rotate_object_local(Vector3.UP, PI * 0.5)
	var tw := create_tween()
	tw.tween_property(cz, "global_position", cp + Vector3(0.12, -0.02, 0.12), 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		w.play3d("cerrojo", cp, -2.0, 1.6)
		w.play3d("golpes_metal", cp, -10.0, 1.8)
		w.player.shake(0.2))
	tw.tween_property(cz, "rotation:z", cz.rotation.z + 0.25, 0.08)
	tw.tween_property(cz, "rotation:z", cz.rotation.z, 0.15)
	tw.tween_callback(func():
		var floor_y: float = level.floor_y(cp.x, cp.z + 0.1)
		var fall := create_tween()
		fall.tween_property(cage_chain, "global_position", Vector3(cp.x - 0.1, floor_y + 0.03, cp.z + 0.15), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.parallel().tween_property(cage_chain, "rotation", Vector3(1.4, 0.6, 1.2), 0.55)
		fall.tween_callback(func(): w.play3d("golpes_metal", Vector3(cp.x, floor_y, cp.z), -8.0, 2.2))
		w.play3d("metal_cruje", cage_door.global_position + Vector3(0.5, 0, 0), -6.0, 1.3)
		create_tween().tween_property(cage_door, "rotation:y", -1.75, 1.4).set_trans(Tween.TRANS_SINE).set_delay(0.3))
	tw.tween_property(cz, "global_position", cp + Vector3(0.6, -0.5, 0.7), 0.5).set_delay(0.4)
	tw.tween_callback(cz.queue_free)


## Mirada guionada: con la camara fija, el jugador gira hacia un punto y despues recupera el control.
func _look_cinematic(w, target: Vector3, hold: float) -> void:
	w.mode = "cutscene"
	w.riding = true
	w.player.set_physics_process(false)
	w.player.velocity = Vector3.ZERO
	var eye: Vector3 = w.player.cam.global_position
	var d: Vector3 = target - eye
	var ty := atan2(-d.x, -d.z)
	var tpitch := atan2(d.y, Vector2(d.x, d.z).length())
	var y0: float = w.player.yaw
	var p0: float = w.player.pitch
	var tw := create_tween()
	tw.tween_method(func(k: float):
		w.player.yaw = lerp_angle(y0, ty, k)
		w.player.pitch = lerpf(p0, tpitch, k), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	await get_tree().create_timer(hold).timeout
	w.player.set_physics_process(true)
	w.riding = false
	w.mode = "play"


## (19-11) Que falta en el circuito auxiliar, segun lo que ya se hizo (los dos tableros se pueden resolver en
## cualquier orden: los avisos y el objetivo nunca piden algo que ya esta hecho).
func _aux_next(w) -> Array:
	if not ev.has("cage_cut"):
		if w.inventory.has("cizalla"):
			return ["el gabinete sigue encerrado en su jaula de malla, con cadena y candado. Con la cizalla corto la cadena.", "Corta la cadena de la jaula del circuito auxiliar"]
		return ["el gabinete sigue encerrado en su jaula de malla, con cadena y candado. Hace falta algo para cortarla.", "Busca algo para cortar la cadena de la jaula"]
	if not ev.has("aux_open"):
		return ["la jaula ya está abierta, falta abrir el gabinete y subir su palanca.", "Revisa el gabinete del circuito auxiliar"]
	if not ev.has("fuse_in"):
		if w.inventory.has("fusible"):
			return ["el portafusible F1 está vacío y ya tengo el fusible rebobinado para ponerlo.", "Pon el fusible en el circuito auxiliar"]
		if not ev.has("lever_tried"):
			return ["el gabinete está abierto, falta subir su palanca.", "Sube la palanca del circuito auxiliar"]
		return ["el portafusible F1 sigue vacío. Puedo armar un fusible con un cartucho quemado y alambre de cobre fino.", "Arma un fusible: cartucho quemado + alambre de cobre fino"]
	return ["el fusible ya está puesto, solo falta subir la palanca.", "Sube la palanca del circuito auxiliar"]


## Que falta en el alimentador principal (el de la derecha).
func _main_next(w) -> Array:
	if not ev.has("lock_open"):
		if w.inventory.has("tarjeta_litvak"):
			return ["el alimentador principal sigue con el candado de Litvak, y tengo su tarjeta para abrirlo.", "Abre el candado del alimentador con la tarjeta de Litvak"]
		return ["el alimentador principal sigue bloqueado con el candado electrónico de Litvak.", "Busca la tarjeta de acceso de Litvak"]
	if w.inventory.has("empalme"):
		return ["al alimentador principal le falta el puente del general, y ya tengo uno armado.", "Pon el puente en el alimentador principal"]
	return ["al alimentador principal le falta el puente entre los bornes del general.", "Arma un puente para el general: cable + cinta aislante"]


## (pedido 18-11) Alimentador principal: la tarjeta de Litvak abre su candado electronico; adentro falta el
## puente del interruptor general. Con el puente puesto la camara gira hacia el circuito auxiliar enjaulado
## (solo si todavia esta enjaulado: si ya se corto la malla, el aviso dice lo que de verdad falta).
func _power_panel(w) -> void:
	if power:
		w.ui.toast("El general tiene su puente y el auxiliar está repuesto. El tablero zumba parejo.", 4.0)
		return
	if ev.has("jumper"):
		var nx := _aux_next(w)
		w.ui.toast("El puente quedó firme entre los bornes del general. En el auxiliar, " + String(nx[0]), 5.5)
		w.objective = nx[1]
		return
	if not ev.has("lock_open"):
		if not w.inventory.has("tarjeta_litvak"):
			w.ui.toast("El alimentador tiene el candado electrónico de bloqueo de Litvak y su tarjeta: «No operar, 03:05». El candado solo se abre con la tarjeta personal de él.", 6.5)
			w.objective = "Busca la tarjeta de acceso de Litvak"
			return
		ev["lock_open"] = true
		w.play3d("acceso_ok", main_lock.global_position, -6.0, 1.0)
		(main_lock_led.material_override as StandardMaterial3D).albedo_color = Color(0.1, 1.0, 0.2)
		(main_lock_led.material_override as StandardMaterial3D).emission = Color(0.1, 1.0, 0.2)
		var lp: Vector3 = main_lock.global_position
		var tw := create_tween()
		tw.tween_interval(0.6)
		tw.tween_callback(func(): w.play3d("cerrojo", lp, -6.0, 1.3))
		tw.tween_property(main_lock, "global_position", Vector3(lp.x, level.floor_y(lp.x, lp.z + 0.2) + 0.02, lp.z + 0.25), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(main_lock, "rotation", Vector3(1.4, 0.4, 0.3), 0.5)
		tw.tween_callback(func(): w.play3d("golpes_metal", lp, -12.0, 2.0))
		var door: Node3D = P.part(main_panel, "puerta")
		if door != null:
			tw.tween_callback(func(): w.play3d("tablero_abre", door.global_position, -2.0, 1.0))
			tw.tween_property(door, "rotation:y", -1.8, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var tail := " Ya tengo un puente armado." if w.inventory.has("empalme") else " Puedo hacer uno combinando un cable con cinta aislante."
		w.ui.toast("Acercas la tarjeta de Litvak: el candado pita y se abre. Adentro, entre los bornes del interruptor general, falta el puente: Litvak lo sacó al bloquear." + tail, 7.0)
		w.objective = _main_next(w)[1]
		return
	if not w.inventory.has("empalme"):
		w.ui.toast("Faltan los centímetros de cable entre los dos bornes del general. Puedo hacer un puente combinando un cable con cinta aislante.", 5.5)
		w.objective = "Arma un puente para el general: cable + cinta aislante"
		return
	w.take("empalme")
	ev["jumper"] = true
	main_jumper.visible = true
	w.play3d("interruptor", main_jumper.global_position, -4.0, 0.8)
	if ev.has("fuse_in"):
		w.ui.toast("Aprietas el puente en los dos bornes y lo aseguras con cinta. El general ya tiene paso, y el auxiliar ya tiene su fusible.", 4.5)
		w.objective = "Sube la palanca del circuito auxiliar"
		return
	w.ui.toast("Aprietas el puente en los dos bornes y lo aseguras con cinta. El general ya tiene paso.", 4.5)
	await get_tree().create_timer(1.2).timeout
	var nx := _aux_next(w)
	if not ev.has("cage_cut"):
		# la primera vez que se ve: la camara gira hacia la jaula
		w.ui.toast("A la izquierda, el circuito auxiliar de emergencia: " + String(nx[0]), 6.0)
		_look_cinematic(w, cage_chain.global_position + Vector3(-0.4, 0.1, -0.2), 2.4)
	else:
		w.ui.toast("Ahora el circuito auxiliar, a la izquierda: " + String(nx[0]), 5.5)
	w.objective = nx[1]


func _aux_panel(w) -> void:
	if power:
		w.ui.toast("El circuito auxiliar está repuesto. El amperímetro tiembla un poco más de lo normal.", 4.0)
		return
	if not ev.has("cage_cut"):
		if not w.inventory.has("cizalla"):
			w.ui.toast("El gabinete del circuito auxiliar está dentro de una jaula de malla cerrada con cadena y candado. Hace falta algo para cortarla.", 6.0)
			w.objective = "Busca algo para cortar la cadena de la jaula"
			return
		ev["cage_cut"] = true
		_cut_cage(w)
		w.ui.toast("Cortas la cadena con la cizalla. La puerta de malla se abre sola, chirriando.", 4.5)
		w.objective = "Revisa el gabinete del circuito auxiliar"
		return
	if not ev.has("aux_open"):
		ev["aux_open"] = true
		w.play3d("tablero_abre", aux_door.global_position + Vector3(0.3, 0, 0), -2.0, 1.0)     # cierre + bisagra metalica
		create_tween().tween_property(aux_door, "rotation:y", -1.85, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		w.ui.toast("Abres la puerta del gabinete. Adentro está la palanca del circuito auxiliar, abajo, y al lado el portafusible.", 5.0)
		w.objective = _aux_next(w)[1]
		return
	if not w.inventory.has("fusible") and not ev.has("fuse_in"):
		ev["lever_tried"] = true
		var tw := create_tween()
		tw.tween_property(aux_lever, "rotation:x", 0.25, 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(0.5)
		tw.tween_property(aux_lever, "rotation:x", PI - 0.25, 0.4).set_trans(Tween.TRANS_SINE)
		w.play3d("breaker", aux_lever.global_position, -4.0, 0.7)
		var have_a: bool = w.inventory.has("fusible_quemado")
		var have_b: bool = w.inventory.has("alambre_cobre")
		var msg := "Subes la palanca y vuelve a caer: el portafusible F1 está vacío. "
		if have_a and have_b:
			msg += "Tengo el cartucho quemado y el alambre de cobre: combinándolos en la mochila armo un fusible."
		elif have_a:
			msg += "Tengo el cartucho quemado; le falta alambre de cobre fino para rebobinarlo. Seguramente quedó algo en algún banco de trabajo."
		elif have_b:
			msg += "Tengo alambre de cobre fino; me falta un cartucho de fusible quemado para rebobinarlo. El eléctrico tiene que haber guardado alguno."
		else:
			msg += "Puedo hacer un fusible combinando un cartucho quemado con alambre de cobre fino. Seguramente dejaron alguna de esas cosas por aquí."
		w.ui.toast(msg, 7.0)
		w.objective = "Arma un fusible: cartucho quemado + alambre de cobre fino"
		return
	var just_put := false
	if w.inventory.has("fusible") and not ev.has("fuse_in"):
		w.take("fusible")
		ev["fuse_in"] = true
		just_put = true
		aux_fuse.visible = true
		var nm := StandardMaterial3D.new()
		nm.albedo_color = Color(0.86, 0.84, 0.78)
		nm.roughness = 0.6
		aux_fuse.material_override = nm
		if aux_fuse.has_meta("soot"):
			(aux_fuse.get_meta("soot") as Node3D).visible = false
		w.play3d("interruptor", aux_fuse.global_position, -6.0, 1.1)
	if not ev.has("jumper"):
		var tw2 := create_tween()
		tw2.tween_property(aux_lever, "rotation:x", 0.25, 0.35).set_trans(Tween.TRANS_SINE)
		tw2.tween_interval(0.4)
		tw2.tween_property(aux_lever, "rotation:x", PI - 0.25, 0.4).set_trans(Tween.TRANS_SINE)
		w.play3d("breaker", aux_lever.global_position, -4.0, 0.7)
		var nx := _main_next(w)
		var head := "Pones el fusible rebobinado y subes la palanca, pero el amperímetro no se mueve: " if just_put else "Subes la palanca y vuelve a caer, el amperímetro ni se mueve: "
		w.ui.toast(head + String(nx[0]), 6.5)
		w.objective = nx[1]
		return
	_aux_power_up(w)


func _aux_power_up(w) -> void:
	create_tween().tween_property(aux_lever, "rotation:x", 0.25, 0.35).set_trans(Tween.TRANS_SINE)
	w.play3d("breaker", Vector3(95.7, 1.4, 66.0), 0.0, 0.9)
	w.ui.toast("Subes la palanca del circuito auxiliar y esta vez se queda arriba. Se oye el zumbido del transformador.", 5.5)
	power_on(w)


## Energia: las luces del nivel se prenden por tramos alejandose de la subestacion, arranca el ventilador
## y la puerta de la galeria 7 sube. El analizador registra el aire nuevo.
func power_on(w) -> void:
	power = true
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(0.95, 0.96, 1.0)
	lamp_mat.emission_energy_multiplier = 3.0
	var src := Vector3(98.5, 0, 66.0)
	var order := plights.duplicate()
	order.sort_custom(func(a, b): return (a[2] as Vector3).distance_to(src) < (b[2] as Vector3).distance_to(src))
	for i in order.size():
		var item: Array = order[i]
		get_tree().create_timer(0.25 + (item[2] as Vector3).distance_to(src) * 0.045).timeout.connect(func():
			(item[0] as Light3D).visible = true
			if i % 4 == 0:
				w.play3d("fluorescente", item[2], -14.0, randf_range(0.9, 1.1)))
	w.play3d("transformador", Vector3(103.5, 1.0, 65.0), -6.0)
	ev["fan_on"] = true
	if amb != null:
		amb.power(w)
	get_tree().create_timer(3.0).timeout.connect(func():
		w.play3d("puerta_corredera", Vector3(72.0, 1.5, 111.0), 0.0, 0.7)
		var tw := create_tween()
		tw.tween_property(g7_door, "position:y", g7_door.position.y + 3.2, 4.0).set_trans(Tween.TRANS_SINE)
		g7_col.disabled = true
		ev["g7_hint"] = true)
	w.objective = "Ve a la frente de la galeria 7"


# ------------------------------------------------------------------ EVENTOS
func _process(d: float) -> void:
	t_acc += d
	var w = level.world
	if w == null or w.player == null or not w.in_mine or w.zone != 1:
		return
	world_ref = w
	var pp: Vector3 = w.player.global_position
	if amb != null:
		amb.tick(d, w, pp)
	_deep_tick(w, pp)
	# (18-11) al cruzar agachado el hoyo de la reja del polvorin: un grito de mujer muy lejano, una sola vez
	if not ev.has("grito") and polv_hole.size.x > 0.0 and polv_hole.has_point(Vector2(pp.x, pp.z)):
		ev["grito"] = true
		get_tree().create_timer(1.4).timeout.connect(func(): w.play("grito_lejano", -13.0, 0.97))
	# luces de emergencia: tenues, alguna parpadea; velas que tiemblan
	for e in emerg:
		var l: Light3D = e[0]
		match int(e[2]):
			1:
				l.light_energy = float(e[1]) * (0.0 if fmod(t_acc + float(e[3]), 3.7) < 0.12 else 1.0)
			2:
				l.light_energy = float(e[1]) * (0.8 + 0.2 * sin(t_acc * 13.0 + float(e[3])) + 0.1 * sin(t_acc * 31.0))
	# cristales: el brillo late lento (como algo que respira)
	var pulse := 0.6 + 0.4 * sin(t_acc * 0.9)
	crystal_mat.emission_energy_multiplier = 0.06 + 0.22 * pulse
	for cl in crystal_lights:
		(cl[0] as Light3D).light_energy = float(cl[1]) * (0.6 + 0.6 * pulse)
	# ventilador
	if ev.get("fan_on", false):
		fan_speed = minf(1.0, fan_speed + d * 0.12)
		if fan_rotor != null:
			fan_rotor.rotate_object_local(Vector3.BACK, d * fan_speed * 28.0)
		if fan_snd != null:
			fan_snd.volume_db = lerpf(-60.0, -6.0, fan_speed)
			fan_snd.pitch_scale = 0.4 + fan_speed * 0.6
	# 1) (L05) regla del winche: sin carga durante 90 s la jaula vuelve a superficie (el letrero de la estacion
	# lo explica); arriba cruje y su luz se corta
	if not ev.has("cage"):
		cage_idle = cage_idle + d if pp.z > SHAFT_Z1 + 0.6 else 0.0
		if cage_idle >= CAGE_RETURN_S:
			ev["cage"] = true
			_cage_leaves(w)
	# la puerta de la galeria 7 abrio con el ramal bloqueado: el jugador lo nota al llegar a ella
	if ev.get("g7_hint", false) and not ev.has("g7_hint_seen") and pp.distance_to(Vector3(72.0, 1.0, 111.0)) < 6.0:
		ev["g7_hint_seen"] = true
		w.ui.toast("El tablero de la puerta de la galería 7 dice que se alimenta del ramal G7, el que Litvak dejó bloqueado. La puerta está abierta igual.", 6.5)
	# 2) radio del comedor: habla sola al entrar
	if not ev.has("radio_spoke") and pp.x < 69.5 and pp.z > 47.0 and pp.z < 55.0:
		_radio_voice()
	# 3) golpes en el refugio: suenan de lejos y se callan cuando uno llega
	if not ev.has("knock") and pp.distance_to(Vector3(63.0, 1.0, 69.0)) < 17.0:
		ev["knock"] = true
		knock_snd = AudioStreamPlayer3D.new()
		knock_snd.stream = load("res://audio/golpes_metal.wav")
		knock_snd.volume_db = 2.0
		knock_snd.unit_size = 5.0
		knock_snd.max_distance = 30.0
		knock_snd.bus = "Cueva"
		add_child(knock_snd)
		knock_snd.global_position = Vector3(58.0, 1.3, 69.0)
		knock_snd.play()
	# los golpes se callan en seco si uno llega a la puerta
	if knock_snd != null and knock_snd.playing and pp.distance_to(Vector3(60.0, 1.0, 69.0)) < 5.5:
		knock_snd.stop()
	# 4) el casco del estante del taller se cae
	# (solo cuando uno esta dentro del taller y lo mira; si se acerca mucho sin mirarlo, cae igual a su espalda)
	if not ev.has("helmet") and falling_helmet != null and pp.x > 93.5 and pp.z < 49.0 and pp.z > 35.0:
		world_ref = w
		var to_h: Vector3 = falling_helmet.global_position - w.player.cam.global_position
		var fwd: Vector3 = -w.player.cam.global_transform.basis.z
		var seen: bool = to_h.length() < 9.0 and fwd.dot(to_h.normalized()) > 0.9
		ev["helmet_t"] = float(ev.get("helmet_t", 0.0)) + d
		if seen or to_h.length() < 2.2 or float(ev["helmet_t"]) > 14.0:
			ev["helmet"] = true
			get_tree().create_timer(0.35 if seen else 0.9).timeout.connect(func():
				falling_helmet.freeze = false
				falling_helmet.sleeping = false
				# se resbala hacia el borde de la repisa y vuelca (como si algo lo hubiera rozado)
				var out := Vector3(1, 0, 1).normalized()
				falling_helmet.linear_velocity = out * 0.95 + Vector3(0, 0.2, 0)
				falling_helmet.angular_velocity = Vector3(out.z, 0, -out.x) * 3.0 + Vector3(0, 0.5, 0))
	# 5) algo chapotea en el sumidero, detras de uno
	if not ev.has("splash") and pp.z > 84.0 and pp.x > 97.0 and pp.x < 110.0:
		ev["splash"] = true
		get_tree().create_timer(2.2).timeout.connect(func():
			w.play3d("chapoteo", Vector3(99.0, -0.2, 90.0), -6.0, 0.8)
			w._ripple(Vector3(99.0, level.WATER_Y, 90.0), 1.0))
	# 6) pasos que repiten los tuyos en el tramo sur de la galeria (se callan si te detienes)
	if not ev.has("echo") and pp.z > 78.0 and pp.z < 100.0 and absf(pp.x - 81.0) < 2.0:
		ev["echo"] = true
		echo_left = 9.0
	if echo_left > 0.0:
		echo_left -= d
		echo_t -= d
		var moving: bool = Vector2(w.player.velocity.x, w.player.velocity.z).length() > 1.0
		if moving and echo_t <= 0.0:
			echo_t = 0.62
			var behind: Vector3 = pp + Vector3(0, 0, -7.0)
			get_tree().create_timer(0.3).timeout.connect(func(): w.play3d("step_conc_%d" % (randi() % 4), behind, -13.0, 0.92))
	# 7) con energia: el tramo del cruce se apaga dos segundos cuando uno pasa (y vuelve)
	if power and not ev.has("flicker") and pp.distance_to(Vector3(81, 1, 69)) < 3.0:
		ev["flicker"] = true
		flick_t = 2.2
		w.play3d("interruptor", Vector3(81, 3.0, 69), -12.0, 0.6)
	if flick_t > 0.0:
		flick_t -= d
		for pl in plights:
			if (pl[2] as Vector3).distance_to(Vector3(81, 3, 69)) < 22.0:
				(pl[0] as Light3D).visible = flick_t <= 0.0
		lamp_mat.emission_energy_multiplier = 0.0 if flick_t > 0.0 else 3.0
	# 8) la lampara del casco tirado mas cercana se apaga justo al llegar
	for lp in lamps_floor:
		if lp[2] and (lp[0] as Node3D).global_position.distance_to(pp) < 1.8 and not ev.has("lamp_off"):
			ev["lamp_off"] = true
			lp[2] = false
			var l2: SpotLight3D = lp[1]
			var tw := create_tween()
			tw.tween_property(l2, "light_energy", 0.2, 0.15)
			tw.tween_property(l2, "light_energy", 1.4, 0.08)
			tw.tween_property(l2, "light_energy", 0.0, 0.6)
	# 9) el telefono del pique suena una vez cuando vuelves a la estacion
	if not ev.has("phone_rang") and ev.has("radio_spoke") and pp.z < 36.0 and pp.distance_to(phone_node.global_position) > 4.0:
		ev["phone_rang"] = true
		phone_ring = AudioStreamPlayer3D.new()
		phone_ring.stream = load("res://audio/telefono.wav") if ResourceLoader.exists("res://audio/telefono.wav") else load("res://audio/alarma.wav")
		phone_ring.volume_db = -10.0
		phone_ring.pitch_scale = 1.6
		phone_ring.unit_size = 3.0
		add_child(phone_ring)
		phone_ring.global_position = phone_node.global_position
		phone_ring.play()
	if phone_ring != null and phone_ring.playing and pp.distance_to(phone_node.global_position) < 2.5:
		phone_ring.stop()
	# 10) la grieta: rocas que caen detras, a mitad de camino
	if plug_open and not crawl_fall and pp.x < 15.0 and pp.z < 113.0:
		crawl_fall = true
		_crawl_collapse(w)
	# el foco a bateria de la caverna se apaga cuando uno va por la mitad del agua, y vuelve tres segundos despues
	if not ev.has("led") and cav_led != null and pp.x < 54.0 and pp.x > 46.0 and pp.z > 108.0 and pp.z < 116.0:
		ev["led"] = true
		var tw2 := create_tween()
		tw2.tween_property(cav_led, "light_energy", 0.4, 0.08)
		tw2.tween_property(cav_led, "light_energy", 4.4, 0.06)
		tw2.tween_property(cav_led, "light_energy", 0.0, 0.25)
		tw2.tween_interval(3.2)
		tw2.tween_property(cav_led, "light_energy", 1.5, 0.1)
		tw2.tween_property(cav_led, "light_energy", 0.0, 0.1)
		tw2.tween_property(cav_led, "light_energy", 4.4, 0.4)
		w.play3d("breaker", cav_led.global_position, -16.0, 1.4)
	_breath(w, pp)
	# gotas del techo que caen sobre el casco cuando uno se para bajo una gotera
	if fmod(t_acc, 0.5) < d:
		for gp in level._drip_spots():
			var dp := Vector2(gp.x * CELL + 0.4, gp.y * CELL - 0.3)
			if Vector2(pp.x, pp.z).distance_to(dp) < 1.3 and randf() < 0.18:
				# golpe seco de la gota en la visera de plastico del casco (Pixabay, recortes en audio/gota_casco_*)
				w.play("gota_casco_%d" % (randi() % 4 + 1), -9.0, randf_range(0.92, 1.08))
				w.ui.droplet()
				break


func _crawl_collapse(w) -> void:
	w.play3d("rocas_caen", Vector3(21.0, 0.8, 111.0), 0.0, 0.85)
	w.play3d("grava_cae", Vector3(20.0, 0.8, 111.0), -2.0, 0.9)
	w.player.shake(0.5)
	crawl_body.collision_layer = 1
	for i in 7:
		var p := onf(Vector3(21.4 + rng.randf_range(-0.6, 0.6), 0, 111.0 + rng.randf_range(-1.1, 1.1)))
		var rk := MeshInstance3D.new()
		rk.mesh = level.boulder_mesh(800 + i, rng.randf_range(0.5, 0.8))
		rk.material_override = level.mats["rock"]
		add_child(rk)
		rk.position = p + Vector3(0, 1.6, 0)
		rk.rotation = Vector3(rng.randf() * 3, rng.randf() * 3, 0)
		var tw := create_tween()
		tw.tween_interval(i * 0.07)
		tw.tween_property(rk, "position:y", p.y + rng.randf_range(0.15, 0.7), 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var dust := dust_node(Vector3(1.5, 0.6, 1.4), 120)
	dust.position = Vector3(19.0, level.floor_y(19, 111) + 0.6, 111.0)
	add_child(dust)
	w.ui.toast("La grieta se derrumbó detrás de ti. Ya no hay vuelta por aquí.", 5.0)
	w.objective = "Sigue por la grieta"


## Aliento visible en el frio de la grieta (vaho que sale de la camara al respirar)
func _breath(w, pp: Vector3) -> void:
	var cold := pp.x < 26.0 and pp.z > 108.0
	if breath == null:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0.2, -1)
		pm.spread = 18.0
		pm.initial_velocity_min = 0.25
		pm.initial_velocity_max = 0.4
		pm.gravity = Vector3(0, 0.03, 0)
		pm.scale_min = 0.5
		pm.scale_max = 1.2
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.3))
		sc.add_point(Vector2(1, 1.0))
		var stx := CurveTexture.new()
		stx.curve = sc
		pm.scale_curve = stx
		var cr := Gradient.new()
		cr.set_color(0, Color(1, 1, 1, 0.0))
		cr.add_point(0.25, Color(1, 1, 1, 0.13))         # algo mas visible (pedido 18-11: vaho del aliento)
		cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
		var ct := GradientTexture1D.new()
		ct.gradient = cr
		pm.color_ramp = ct
		breath = GPUParticles3D.new()
		breath.process_material = pm
		breath.draw_pass_1 = soft_particle_mat(Color(0.9, 0.92, 0.95, 0.5), 0.06)[1]
		breath.amount = 10
		breath.lifetime = 1.6
		breath.explosiveness = 0.85
		breath.local_coords = false
		breath.emitting = false
		w.player.cam.add_child(breath)
		breath.position = Vector3(0, -0.16, -0.32)
	# una exhalacion cada ~3,2 s (mas seguido si se esta sin aliento)
	if cold and fmod(t_acc, 3.2) < 0.05 and not breath.emitting:
		breath.restart()
		breath.emitting = true
	# la lampara del casco titila cerca del berilo (la interferencia de la que hablaba Kobel)
	if cold and w.player.lamp != null and w.player.lamp.visible:
		var k := 1.0
		if fmod(t_acc * 1.3, 5.0) < 0.18:
			k = 0.35 + 0.4 * sin(t_acc * 70.0)
		w.player.lamp.light_energy = w.player.lamp.get_meta("e0", w.player.lamp.light_energy) * k if w.player.lamp.has_meta("e0") else w.player.lamp.light_energy
		if not w.player.lamp.has_meta("e0"):
			w.player.lamp.set_meta("e0", w.player.lamp.light_energy)
	elif w.player.lamp != null and w.player.lamp.has_meta("e0"):
		w.player.lamp.light_energy = w.player.lamp.get_meta("e0")


## Llamado por world cuando un trozo de roca termina de caer.
func on_rock_settled(w) -> void:
	if plug_open:
		return
	if plug_left() == 0:
		plug_open = true
		w.play3d("rocas_caen", plug_c + Vector3(-2.0, 0.4, 0), -6.0, 0.7)
		w.ui.toast("Detrás de las rocas hay una grieta baja que sigue hacia el poniente. Sale aire frío.\nTendrás que pasar agachado (CTRL).", 6.0)
		w.objective = "Pasa agachado por la grieta"


# ------------------------------------------------------------------ AJUSTE FINAL CONTRA LA ROCA REAL
## La roca tiene relieve (ruido y deformacion) que la grilla no conoce: los objetos puestos con floor_y/wall_at
## podian quedar flotando unos centimetros o metidos en el muro. Con la fisica ya lista, cada objeto se apoya
## con rayos en la roca de verdad: los de piso bajan/suben a su apoyo, los de muro se pegan al shotcrete,
## y lo que estaba encima de un objeto movido se mueve con el.
const NOFIT := ["luz_lineal", "scoop", "ventilador", "refugio_cont", "container_geo", "gruta", "polea", "chaqueta",
		"tecle", "roca_tapon", "casco_cae"]


func _ray_rock(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, any := false) -> Dictionary:
	## primer choque de cara frontal contra la roca (o contra cualquier solido si any)
	var dir := (b - a).normalized()
	var ex: Array[RID] = []
	var from := a
	for i in 10:
		var q := PhysicsRayQueryParameters3D.create(from, b)
		q.exclude = ex
		q.collision_mask = 1
		var r := space.intersect_ray(q)
		if r.is_empty():
			return {}
		var col: Object = r["collider"]
		if col != level.terrain_body and not any:
			ex.append((col as CollisionObject3D).get_rid())
			continue
		if (r["normal"] as Vector3).dot(dir) > 0.0:
			from = (r["position"] as Vector3) + dir * 0.01       # cara trasera: venia desde dentro de la roca
			continue
		return r
	return {}


func _vis_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = [n]
	list.append_array(n.find_children("*", "GeometryInstance3D", true, false))
	for m in list:
		if not (m is GeometryInstance3D) or m is Label3D or not (m as Node3D).visible:
			continue
		if m is MeshInstance3D and (m as MeshInstance3D).mesh == null:
			continue
		var b: AABB = (m as GeometryInstance3D).global_transform * (m as VisualInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func fit_pass() -> void:
	var space := get_world_3d().direct_space_state
	var cands := []
	for n in get_children():
		if not (n is Node3D) or n is Light3D or n is Decal or n is CollisionObject3D or n is MultiMeshInstance3D:
			continue
		if not (n.has_meta("prop") or n.has_meta("ph")) or n.has_meta("nofit"):
			continue
		if String(n.get_meta("prop", "")) in NOFIT:
			continue
		var bb := _vis_aabb(n)
		if bb.size == Vector3.ZERO or bb.size.x > 4.0 or bb.size.z > 4.0:
			continue
		cands.append({"n": n, "bb": bb, "dy": 0.0})
	var n_floor := 0
	var n_wall := 0
	for c in cands:
		var bb: AABB = c["bb"]
		var y0 := bb.position.y
		# apoyado en otro objeto (caja dentro de un estante, taza sobre la mesa): no se toca aqui
		var on_obj := false
		for o in cands:
			if o == c:
				continue
			var ob: AABB = o["bb"]
			var cx := bb.get_center()
			if cx.x > ob.position.x and cx.x < ob.end.x and cx.z > ob.position.z and cx.z < ob.end.z and y0 > ob.position.y + 0.04 and y0 < ob.end.y + 0.06:
				on_obj = true
				break
		if on_obj:
			continue
		# piso real bajo la huella: el punto mas alto (asi no se hunde ninguna esquina)
		var top := -999.0
		var hits := 0
		for i in 3:
			for j in 3:
				var x := bb.position.x + bb.size.x * (0.15 + 0.35 * i)
				var z := bb.position.z + bb.size.z * (0.15 + 0.35 * j)
				var r := _ray_rock(space, Vector3(x, y0 + 0.3, z), Vector3(x, y0 - 1.5, z))
				if not r.is_empty():
					top = maxf(top, (r["position"] as Vector3).y)
					hits += 1
		# apoyo solido que no es roca (tarima, meson con colision): si esta justo debajo, manda ese
		var below := _ray_rock(space, bb.get_center() * Vector3(1, 0, 1) + Vector3(0, y0 + 0.03, 0), bb.get_center() * Vector3(1, 0, 1) + Vector3(0, y0 - 0.4, 0), true)
		if not below.is_empty() and below["collider"] != level.terrain_body:
			var sy: float = (below["position"] as Vector3).y
			if absf(sy - y0) < 0.25:
				top = sy
		if hits >= 3 and y0 - top > -0.45 and y0 - top < 0.3:
			var dy := top - y0 + 0.002
			if absf(dy) > 0.012:
				(c["n"] as Node3D).global_position.y += dy
				c["dy"] = dy
				n_floor += 1
			continue
		if hits == 0:
			top = level.floor_y(bb.get_center().x, bb.get_center().z)
		if y0 - top < 0.3:
			continue
		# objeto de muro: se busca el muro mas cercano y se pega a su punto mas saliente
		var ctr := bb.get_center()
		var half := bb.size * 0.5
		var best_d := Vector3.ZERO
		var best_gap := 9.0
		for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var along: float = absf(d.dot(half))
			var u := Vector3(-d.z, 0, d.x)
			var lat: float = absf(u.dot(half))
			var gap := 9.0
			var nh := 0
			for fu in [-0.6, 0.0, 0.6]:
				for fy in [-0.6, 0.0, 0.6]:
					var o: Vector3 = ctr + u * lat * float(fu) + Vector3(0, half.y * float(fy), 0)
					var st: Vector3 = o - d * (along + 1.2)
					var r := _ray_rock(space, st, o + d * (along + 0.7))
					if not r.is_empty():
						gap = minf(gap, st.distance_to(r["position"]) - (along + 1.2) - along)
						nh += 1
			if nh >= 4 and gap < 0.55 and gap > -1.0 and absf(gap) < absf(best_gap):
				best_gap = gap
				best_d = d
		if best_d != Vector3.ZERO and absf(best_gap) > 0.008:
			(c["n"] as Node3D).global_position += best_d * (best_gap - 0.004)
			n_wall += 1
	# lo que estaba encima de un objeto movido baja/sube con el
	for it in 2:
		for c in cands:
			if absf(float(c["dy"])) < 0.001:
				continue
			var cb: AABB = c["bb"]
			for o in cands:
				if o == c or absf(float(o["dy"])) > 0.001:
					continue
				var ob: AABB = o["bb"]
				var oc := ob.get_center()
				if oc.x > cb.position.x and oc.x < cb.end.x and oc.z > cb.position.z and oc.z < cb.end.z and ob.position.y > cb.position.y + 0.04 and ob.position.y < cb.end.y + 0.06:
					(o["n"] as Node3D).global_position.y += float(c["dy"])
					o["dy"] = c["dy"]
	# (19-11) hojas sobre mesas: se apoyan en la cubierta real del mueble de abajo (la mesa del comedor es mas alta
	# que los 0,76 m supuestos y el ajuste puede mover el mueble: la hoja quedaba hundida, cortada en V)
	for n in get_children():
		if not n.has_meta("desknote"):
			continue
		var nd := n as Node3D
		var np := nd.global_position
		var best := -999.0
		for c in cands:
			var ob: AABB = _vis_aabb(c["n"])
			if np.x > ob.position.x and np.x < ob.end.x and np.z > ob.position.z and np.z < ob.end.z and absf(ob.end.y - np.y) < 0.12:
				# la cubierta: el punto mas alto del mueble bajo la hoja, no un objeto que este encima
				var r := _ray_rock(space, Vector3(np.x, ob.end.y + 0.05, np.z), Vector3(np.x, ob.position.y, np.z), true)
				var ty: float = ob.end.y       # la cubierta visible (la colision de la mesa queda 1,4 cm mas abajo)
				if not r.is_empty() and absf((r["position"] as Vector3).y - np.y) < 0.12:
					ty = maxf(ty, (r["position"] as Vector3).y)
				best = maxf(best, ty)
		if best > -900.0:
			nd.global_position.y = best + float(n.get_meta("desknote"))
	# notas de papel clavadas al muro: el dorso de la hoja toca el shotcrete
	var n_notes := 0
	for n in get_children():
		if not n.has_meta("wallnote"):
			continue
		var nd := n as Node3D
		var nrm: Vector3 = nd.global_transform.basis.y.normalized()
		var bx: Vector3 = nd.global_transform.basis.x.normalized()
		var bzz: Vector3 = nd.global_transform.basis.z.normalized()
		var dmin := 9.0
		var cnt := 0
		for fx in [-0.09, 0.0, 0.09]:
			for fz in [-0.12, 0.0, 0.12]:
				var o: Vector3 = nd.global_position + bx * float(fx) + bzz * float(fz)
				var r := _ray_rock(space, o + nrm * 0.6, o - nrm * 0.8, true)
				if not r.is_empty():
					dmin = minf(dmin, (o + nrm * 0.6).distance_to(r["position"]) - 0.6)
					cnt += 1
		if cnt >= 5 and absf(dmin - 0.004) > 0.004:
			nd.global_position -= nrm * (dmin - 0.004)
			n_notes += 1
	print("AJUSTE -640: objetos=%d al piso=%d al muro=%d notas=%d" % [cands.size(), n_floor, n_wall, n_notes])

# ------------------------------------------------------------------ EL AGUJERO (pedido 18-11: que impacte)
var deep_hole := Vector3.ZERO      # centro de la boca, a nivel del piso
var deep_ladders: Array = []       # tramos de escalera dentro del pozo (el de abajo cae con el jugador)
var deep_lamp: SpotLight3D         # lampara de casco tirada en el borde, que titila
var deep_seen := false
const DEEP_D := 18.0               # profundidad visible del pozo


## Pozo bajo la boca: paredes de roca hacia adentro con ruido, tramos de escalera vieja amarrados uno bajo otro,
## chorreos de sangre y un resplandor rojo al fondo. Arriba, en el borde: rastro de sangre arrastrada hacia el
## hueco, manos marcadas en la roca, un casco con la lampara todavia encendida y una bota.
func _deep_scene(hp: Vector3) -> void:
	deep_hole = hp
	var R := 0.85
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	var rows := 14
	var pts := []
	for j in rows + 1:
		var y := -DEEP_D * float(j) / rows
		var ring := []
		for i in segs:
			var a := TAU * i / segs
			var r := R + noise.get_noise_2d(i * 0.9, j * 0.7) * 0.22 + (0.15 if j > rows - 3 else 0.0)
			# lado de la escalera (-Z): la roca no puede meterse entre los peldanos
			if sin(a) < -0.7:
				r = maxf(r, 0.84)
			ring.append(hp + Vector3(cos(a) * r, y + 0.05, sin(a) * r))
		pts.append(ring)
	for j in rows:
		for i in segs:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][(i + 1) % segs]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][(i + 1) % segs]
			for tri in [[a, c, b], [b, c, d]]:
				var n: Vector3 = ((tri[1] as Vector3) - tri[0]).cross((tri[2] as Vector3) - tri[0]).normalized()
				for v in tri:
					st.set_normal(n)
					st.add_vertex(v)
	# fondo
	var bot: Array = pts[rows]
	for i in segs:
		st.set_normal(Vector3.UP)
		st.add_vertex(hp + Vector3(0, -DEEP_D + 0.05, 0))
		st.add_vertex(bot[(i + 1) % segs])
		st.add_vertex(bot[i])
	# brocal: anillo de roca desde la boca del pozo hasta 1,5 m, pegado al piso real. El piso de la mina se
	# abre en un radio de 1,2 m (level.floor_holes) en cuadros de 37 cm; el anillo tapa ese borde dentado
	var top: Array = pts[0]
	var collar_faces := PackedVector3Array()
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var o0 := hp + Vector3(cos(a0), 0, sin(a0)) * 1.55
		var o1 := hp + Vector3(cos(a1), 0, sin(a1)) * 1.55
		o0.y = level.floor_y(o0.x, o0.z) - 0.04
		o1.y = level.floor_y(o1.x, o1.z) - 0.04
		var m0 := hp + Vector3(cos(a0), 0, sin(a0)) * 1.15
		var m1 := hp + Vector3(cos(a1), 0, sin(a1)) * 1.15
		m0.y = level.floor_y(m0.x, m0.z) + 0.035
		m1.y = level.floor_y(m1.x, m1.z) + 0.035
		var t0: Vector3 = top[i]
		var t1: Vector3 = top[(i + 1) % segs]
		t0.y = maxf(t0.y, m0.y - 0.08)
		t1.y = maxf(t1.y, m1.y - 0.08)
		for tri in [[o0, m0, o1], [o1, m0, m1], [m0, t0, m1], [m1, t0, t1]]:
			# cara de frente hacia arriba (Godot: horario visto de frente); si sale al reves se invierte el orden,
			# no solo la normal: con la normal invertida a mano el motor la volvia a dar vuelta y quedaba negra
			var n: Vector3 = ((tri[2] as Vector3) - tri[0]).cross((tri[1] as Vector3) - tri[0]).normalized()
			if n.y < 0.0:
				tri = [tri[0], tri[2], tri[1]]
				n = -n
			for v in tri:
				st.set_normal(n)
				st.add_vertex(v)
				collar_faces.append(v)
	# (19-11) el brocal tambien se pisa: entre la tapa (1,05 m) y el piso abierto (~1,4 m) no habia suelo
	var cbody := StaticBody3D.new()
	var ccs := CollisionShape3D.new()
	var cshape := ConcavePolygonShape3D.new()
	cshape.set_faces(collar_faces)
	cshape.backface_collision = true
	ccs.shape = cshape
	cbody.add_child(ccs)
	cbody.name = "brocal_col"
	add_child(cbody)
	var shaft := MeshInstance3D.new()
	shaft.mesh = st.commit()
	# mismo material del terreno (triplanar en coordenadas de mundo, sin cull): la roca del pozo empata con la
	# del piso y las paredes se ven desde adentro
	shaft.material_override = level.mats["terrain"]
	shaft.name = "pozo"
	add_child(shaft)
	# tapa invisible: no se puede caer caminando, solo bajando por la escalera (E)
	var lid := StaticBody3D.new()
	var lcs := CollisionShape3D.new()
	var lsh := CylinderShape3D.new()
	lsh.radius = 1.05
	lsh.height = 0.4
	lcs.shape = lsh
	lid.add_child(lcs)
	add_child(lid)
	lid.position = hp + Vector3(0, -0.1, 0)
	# (19-11) UNA escalera de madera de punta a punta, clavada contra la pared del lado -Z: antes eran cinco
	# modelos de 3 m encimados con distinta inclinacion y se cruzaban. El tramo de arriba (hasta donde se
	# suelta el jugador) es un nodo aparte porque cae con el; el de abajo tiene peldanos rotos.
	var upper := make_ladder(9.3, [])
	upper.name = "escalera_pozo"
	add_child(upper)
	upper.position = hp + Vector3(0, 1.1 - 9.3, -0.62)
	var lower := make_ladder(DEEP_D - 8.3, [2, 3, 7, 11, 12, 13])
	lower.name = "escalera_pozo_abajo"
	add_child(lower)
	lower.position = hp + Vector3(0, -DEEP_D + 0.1, -0.62)
	deep_ladders = [upper, lower]
	# sangre en las paredes del pozo: chorreos que bajan, cada vez mas
	var blood := Color(0.14, 0.015, 0.01)       # sangre seca: casi negra, solo rojiza con luz directa
	for k in 6:
		var a := rng.randf() * TAU
		var y := -3.2 - k * 1.9          # arriba la roca limpia; la sangre aparece cuando ya no hay vuelta atras
		if sin(a) < -0.6:
			a += PI * 0.5             # la pared de la escalera queda limpia
		var dv := Vector3(cos(a), 0, sin(a))
		# proyectada de frente contra la roca (eje -Y del decal = hacia la pared), el chorreo corre hacia abajo
		var dc := _decal("decal_chorreo", hp + Vector3(0, y, 0) + dv * (R - 0.3), Vector3(0.5, 1.2, 1.4 + k * 0.1), Vector3.ZERO, 0.9, blood)
		dc.transform.basis = Basis(dv.cross(Vector3.UP).normalized(), -dv, Vector3.DOWN)
	# rastro arrastrado desde la camara hasta la boca (alguien fue llevado hacia el hueco)
	var from := hp + Vector3(2.6, 0, -1.4)
	for k in 7:
		var t := float(k) / 6.0
		var p := from.lerp(hp + Vector3(0.6, 0, -0.3), t)
		p = onf(p) + Vector3(0, 0.05, 0)
		var dir := (hp - from).normalized()
		_decal("decal_fluido", p, Vector3(0.55, 0.4, 0.75), Vector3(0, atan2(dir.x, dir.z) + rng.randf_range(-0.3, 0.3), 0), 0.95, blood)
	# manos ensangrentadas en la roca del borde y rasguños en el piso junto a la boca
	for k in 4:
		var a := -0.4 + k * 0.35
		var p := onf(hp + Vector3(cos(a) * 1.15, 0, sin(a) * 1.15)) + Vector3(0, 0.05, 0)
		_decal("decal_mano", p, Vector3(0.22, 0.3, 0.26), Vector3(0, a + PI * 0.5, 0), 0.95, blood)
	_decal("decal_rayas", onf(hp + Vector3(0.95, 0, 0.3)) + Vector3(0, 0.05, 0), Vector3(0.6, 0.3, 0.5), Vector3(0, 0.9, 0), 0.9, Color(0.25, 0.08, 0.05))
	# casco con la lampara encendida, tirado de lado en el borde; una bota sola
	var cp := onf(hp + Vector3(1.2, 0, 0.55))
	var helmet := _sp("casco", cp + Vector3(0, 0.08, 0), 2.2)
	if helmet != null:
		helmet.rotation.z = 1.4
		helmet.set_meta("nofit", true)
		# (19-11) apoyado sobre el brocal (la roca del borde sube 3,5 cm sobre el piso): antes quedaba hundido
		var hab := _world_aabb(helmet)
		var sup := -999.0
		for q in [hab.position, hab.end, Vector3(hab.position.x, 0, hab.end.z), Vector3(hab.end.x, 0, hab.position.z), hab.get_center()]:
			sup = maxf(sup, level.floor_y(q.x, q.z) + 0.035)
		helmet.global_position.y += sup + 0.005 - hab.position.y
	deep_lamp = SpotLight3D.new()
	deep_lamp.light_color = Color(1.0, 0.93, 0.82)
	deep_lamp.light_energy = 2.5
	deep_lamp.spot_range = 7.0
	deep_lamp.spot_angle = 30.0
	deep_lamp.shadow_enabled = false       # su sombra dibujaba al jugador como una pila de bolas negras en el piso
	deep_lamp.position = cp + Vector3(0, 0.12, 0)
	add_child(deep_lamp)
	deep_lamp.look_at(hp + Vector3(0, -1.5, 0), Vector3.UP)
	_sp("botas", onf(hp + Vector3(-1.0, 0, 0.9)) + Vector3(0, -0.05, 0), 0.8)
	# cuerda cortada amarrada a un perno, colgando hacia adentro
	var bolt := onf(hp + Vector3(-0.95, 0, -0.5)) + Vector3(0, 0.06, 0)
	_rod(self, bolt, hp + Vector3(-0.6, -0.2, -0.35), 0.012, P.mats["M_hivis"], 6)
	_rod(self, hp + Vector3(-0.6, -0.2, -0.35), hp + Vector3(-0.55, -2.4, -0.3), 0.012, P.mats["M_hivis"], 6)
	# resplandor rojo muy abajo y un quejido que sube del pozo cuando uno se asoma
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.12, 0.08)
	glow.light_energy = 1.4
	glow.omni_range = 5.0
	glow.position = hp + Vector3(0, -DEEP_D + 1.0, 0)
	add_child(glow)


## (19-11) Escalera de mano de madera vieja hecha en una sola malla: dos largueros de 7x4,5 cm, peldanos
## redondos cada 30 cm, eclisas clavadas donde se empalmaron los tramos de 3 m. 'missing' = peldanos que
## faltan (indice desde abajo). Origen = pie de la escalera, sube por +Y, peldanos a lo largo de X.
func make_ladder(length: float, missing: Array) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.07, length, 0.045)
	for sx in [-0.24, 0.24]:
		st.append_from(rail, 0, Transform3D(Basis.from_euler(Vector3(0, 0, sx * 0.012)), Vector3(sx, length * 0.5, 0)))
	var rung := CylinderMesh.new()
	rung.top_radius = 0.019
	rung.bottom_radius = 0.021
	rung.height = 0.5
	rung.radial_segments = 8
	rung.rings = 1
	var i := 0
	var y := 0.25
	while y < length - 0.1:
		if not (i in missing):
			var wob := sin(i * 7.3) * 0.04
			st.append_from(rung, 0, Transform3D(Basis.from_euler(Vector3(wob, 0, PI * 0.5 + wob * 0.3)), Vector3(0, y, 0.0)))
		i += 1
		y += 0.3
	var plate := BoxMesh.new()
	plate.size = Vector3(0.025, 0.5, 0.05)
	var j := 3.0
	while j < length - 0.3:
		for sx in [-0.285, 0.285]:
			st.append_from(plate, 0, Transform3D(Basis(), Vector3(sx, j, 0)))
		j += 3.0
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = P.mats["M_wood_old"]
	var n := Node3D.new()
	n.add_child(mi)
	return n


## Llamado desde _process: la lampara del casco tirado titila; la primera vez que uno entra a la camara,
## un acorde de piano y un quejido muy abajo.
func _deep_tick(w, pp: Vector3) -> void:
	if deep_lamp == null:
		return
	var f := randf()
	deep_lamp.light_energy = 2.5 * (0.15 if f < 0.06 else (0.7 if f < 0.2 else 1.0))
	if not deep_seen and Vector2(pp.x - deep_hole.x, pp.z - deep_hole.z).length() < 4.5:
		deep_seen = true
		w.play("piano_bajada", -10.0, 0.9)
		w.play3d("grunido", deep_hole + Vector3(0, -DEEP_D + 1.0, 0), -6.0, 0.7, 12.0)
		w.player.shake(0.15)
