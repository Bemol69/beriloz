extends Node3D
## Estacion operativa subterranea (sala inicial) segun el plan de rediseno del 11-11-2026.
## 14 x 10 m en cuatro sectores: A casilleros (NO), B comedor (NE), C control (SO), D mantenimiento (SE).
## Acceso (reja, por donde llega el jugador) al sur entre C y D; salida a la galeria al SE por la compuerta.
## Cada luminaria cuelga de una bandeja, cada tuberia llega a un equipo y cada objeto tiene funcion.

const X0 := 2.0
const X1 := 16.0
const Z0 := 2.0
const Z1 := 12.0
const CH := 3.4                    # alto del techo
const EXIT_A := 13.2               # vano de salida (x)
const EXIT_B := 15.8
const GATE_Z := 13.7
const PIQUE := Vector3(15.0, 0.0, 18.8)

var level
const Props = preload("res://game/props.gd")
var P: Props                       # biblioteca de utileria (props.gd)
var body: StaticBody3D
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var M := {}
var gate_leaf: Node3D
var gate_body: StaticBody3D
var beacon_light: SpotLight3D
var beacon_node: Node3D
var beacon_on := false
var fridge_snd: AudioStreamPlayer3D
var fridge_t := 0.0
var fridge_led: StandardMaterial3D
var micro_t := 0.0
var panel_lights := []
var screens := []                   # [material, encendida]
var robots := {}
var bt := {}                       # nombre|clave -> [transforms, over]: copias estaticas en MultiMesh
var lights := []                   # [luz, energia] de las luminarias (eventos de baja de tension)
var ev_t := 22.0
var ev_i := 0
var dip_t := 0.0
var shake := 0.0
var ribbon: Node3D
var clock_h: Node3D
var clock_m: Node3D
var dust_fall: GPUParticles3D
var scan_light: SpotLight3D
var scan_t := 0.0
var points := {}                    # puntos de interes para que los robots miren
var bolt_block: Array = []          # (25-11) cajas donde no van pernos de muro (detras de pizarras, tableros...)
var corridor                       # corridor.gd: pasillo de acceso desde la jaula 1
var obra                           # (30-11) obra.gd: excavacion abovedada, relieve real e instalaciones
var fixtures: Array = []           # (30-11) [nombre, nodo, pos] de cada luminaria (obra las cuelga y conecta)
const VAULT_RISE := 1.25           # flecha de la boveda de la sala (arranca en CH)


func build(lv) -> void:
	level = lv
	P = lv.props
	rng.seed = 1107
	noise.seed = 77
	noise.frequency = 0.9
	body = StaticBody3D.new()
	add_child(body)
	M = {
		"shot": P.textured("shotcrete", Color(1, 1, 1), 0.92, 0.0, 0.5, true, true),
		"shot_new": P.textured("shotcrete", Color(1.12, 1.1, 1.06), 0.9, 0.0, 0.5, true, true),
		"rock": P.textured("rock", Color(1, 1, 1), 0.92, 0.0, 0.3, true, true),
		# (23-11) chapa trapezoidal pintada y gastada (geometria real en _panel_sheet): desconchados, oxido que
		# sube del piso humedo y chorreos; antes era una caja plana con un relieve estirado (parecia cortina)
		"panel_cream": P.pipe_paint(Color(0.6, 0.56, 0.47), false, 3.2),
		"panel_cold": P.pipe_paint(Color(0.3, 0.38, 0.4), false, 3.2),
		"panel_dark": P.pipe_paint(Color(0.17, 0.19, 0.19), false, 3.2),
		"trim": P.paint(Color("252C2C")),
		"beam": P.paint(Color("67848C"), 0.5, 1.4),
		"pipe_water": P.pipe_paint(Color(0.24, 0.36, 0.46)),
		"pipe_air": P.pipe_paint(Color("C99B50")),
		"locker_clean": P.paint(Color("67848C"), 0.45, 0.4),
		"locker_used": P.paint(Color(0.36, 0.45, 0.48), 0.6, 1.6),
		"locker_old": P.textured("worn", Color(0.38, 0.44, 0.46), 0.62, 0.25, 1.5),
		"amber": P.flat(Color(0.95, 0.6, 0.15), 0.3, 3.0),
	}
	# (23-11) malla en parches (malla_patch.gdshader), ya no una grilla perfecta en todo el muro
	var malla := ShaderMaterial.new()
	malla.shader = load("res://game/malla_patch.gdshader")
	malla.set_shader_parameter("mesh_tex", load("res://textures/env/malla.png"))
	malla.set_shader_parameter("mask_tex", load("res://textures/env/grime_mask.png"))
	malla.set_shader_parameter("scale", 1.0)
	M["malla"] = malla
	level.sign_standoff = 0.085        # chapa y malla van por delante del muro: los letreros se montan sobre ellas
	# (30-11) obra: shotcrete y roca escaneados (Poly Haven CC0) con relieve real en la geometria
	obra = load("res://game/obra.gd").new(self)
	M["shot"] = obra.M["shot"]
	M["rock"] = obra.M["rock"]
	var tb := Time.get_ticks_msec()
	var tq := tb
	for step in [_shell, _sector_a, _sector_b, _sector_c, _sector_d, _services, _exit_and_pique, _sounds, _robots, _details]:
		step.call()
		print("TIEMPO base.%s %d ms" % [step.get_method(), Time.get_ticks_msec() - tq])
		tq = Time.get_ticks_msec()
	print("TIEMPO base: sala (sectores, robots, detalles) %d ms" % (Time.get_ticks_msec() - tb)); tb = Time.get_ticks_msec()
	# pasillo de acceso (donde empieza el juego): se abre en el muro norte a la derecha de las chaquetas
	corridor = load("res://game/corridor.gd").new()
	add_child(corridor)
	corridor.build(self)
	print("TIEMPO base: pasillo de acceso %d ms" % (Time.get_ticks_msec() - tb)); tb = Time.get_ticks_msec()
	level.sign_standoff = 0.0
	# (30-11) instalaciones de la sala segun el proyecto (obra_zona1.gd) y cierre de las mallas barridas
	load("res://game/obra_zona1.gd").new().build(obra, self)
	_tray_cables_all()
	obra.flush()
	obra.flush_links()
	print("TIEMPO base: instalaciones (obra) %d ms" % (Time.get_ticks_msec() - tb)); tb = Time.get_ticks_msec()
	# (25-11) ningun perno detras de un cartel, la pizarra o un tablero: la punta de la barra los atravesaba y la
	# planchuela quedaba en el mismo plano que el respaldo (parpadeaba)
	var block: Array = bolt_block.duplicate()
	for sg in level.signs:
		var rt: Node3D = sg[0]
		if is_instance_valid(rt):
			var hb := AABB(Vector3(-float(sg[1]) * 0.5 - 0.1, -float(sg[2]) * 0.5 - 0.1, -0.25), Vector3(float(sg[1]) + 0.2, float(sg[2]) + 0.2, 0.5))
			block.append(rt.global_transform * hb)
	if bt.has("gn_perno|muro"):
		var keep := []
		for xf: Transform3D in bt["gn_perno|muro"][0]:
			var ok := true
			for bb: AABB in block:
				if bb.has_point(xf.origin):
					ok = false
					break
			if ok:
				keep.append(xf)
		bt["gn_perno|muro"][0] = keep
	# (30-11 b) optimizacion: cada multimalla se parte en zonas de 8 x 8 m (la camara descarta las que no ve) y
	# las piezas chicas (pernos, abrazaderas, coplas, conectores) no proyectan sombra
	var small := ["gn_perno", "abrazadera_emt", "copla_emt", "conector_emt", "abrazadera", "fleje", "colgador", "mensula"]
	for k in bt:
		var nm: String = String(k).split("|")[0]
		var groups := {}
		var sinopt := "--sinopt" in OS.get_cmdline_user_args()
		if sinopt and nm == "escalerilla_vacia":
			nm = "escalerilla"
		for xf: Transform3D in bt[k][0]:
			var ck := Vector2i(int(floor(xf.origin.x / 8.0)), int(floor(xf.origin.z / 8.0)))
			if sinopt:
				ck = Vector2i.ZERO
			if not groups.has(ck):
				groups[ck] = []
			groups[ck].append(xf)
		for ck in groups:
			var sm: bool = (nm in small) and not sinopt
			var mmi: MultiMeshInstance3D = P.multi(nm, self, groups[ck], bt[k][1], not sm)
			if sm:
				mmi.visibility_range_end = 30.0
				mmi.visibility_range_end_margin = 3.0
	if not ("--sinopt" in OS.get_cmdline_user_args() or "--sinocl" in OS.get_cmdline_user_args()):
		_add_occluders()


# ------------------------------------------------------------------ geometria
func _col_box(size: Vector3, pos: Vector3, rot_y := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, rot_y), pos)
	body.add_child(cs)


func _quad_mesh(origin: Vector3, u: Vector3, v: Vector3, nu: int, nv: int, mat: Material, amp := 0.0, nrm := Vector3.ZERO, push := 0.0, y_min := -1e9) -> MeshInstance3D:
	## Plano subdividido origin + u*s + v*t; amp desplaza por ruido a lo largo de nrm (roca, shotcrete irregular).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	# (30-11) hormigon proyectado de la zona 1: relieve de la textura escaneada (obra.shot_offset) en una
	# grilla de 8 cm, en vez del ruido suave de antes
	var shot_relief: bool = obra != null and (mat == M["shot"]) and nrm != Vector3.ZERO and amp > 0.0
	# la malla de un muro de shotcrete sigue el mismo relieve (antes flotaba y solo asomaban cruces sueltas)
	if obra != null and mat == M["malla"] and nrm != Vector3.ZERO and amp > 0.0 and amp < 0.1:
		shot_relief = true
	if shot_relief:
		nu = maxi(nu, int(u.length() / 0.08))
		nv = maxi(nv, int(v.length() / 0.08))
	for j in nv + 1:
		for i in nu + 1:
			var p := origin + u * (float(i) / nu) + v * (float(j) / nv)
			if shot_relief:
				var edge2 := minf(minf(i, nu - i) * u.length() / nu, minf(j, nv - j) * v.length() / nv)
				p += nrm * obra.shot_offset(p, nrm) * clampf(edge2 / 0.1, 0.0, 1.0)
			elif amp > 0.0:
				var edge := minf(minf(i, nu - i), minf(j, nv - j))
				var k := clampf(edge / 2.0, 0.0, 1.0)
				var nn := noise.get_noise_3dv(p) + 0.45 * noise.get_noise_3dv(p * 2.7)
				p += nrm * (nn * amp * k + amp * 0.3 * k)
			pts.append(p + nrm * push)
	# Godot toma como frente el giro horario: la normal de [p00, p10, p11] es v x u. Se invierte si no mira hacia nrm.
	var flip := nrm != Vector3.ZERO and v.cross(u).dot(nrm) < 0.0
	for j in nv:
		for i in nu:
			var a: int = j * (nu + 1) + i
			var order := [a, a + nu + 2, a + 1, a, a + nu + 1, a + nu + 2] if flip else [a, a + 1, a + nu + 2, a, a + nu + 2, a + nu + 1]
			if (pts[a] as Vector3).y < y_min - 0.01:
				continue
			for idx in order:
				st.add_vertex(pts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return mi


## Muro vertical entre a y b (xz), cara hacia 'inward'. kind: shot | rock | panel_* ; mesh: malla arriba.
func _wall(a: Vector2, b: Vector2, inward: Vector3, kind: String, h := CH, mesh_from := -1.0) -> void:
	var A := Vector3(a.x, 0, a.y)
	var B := Vector3(b.x, 0, b.y)
	var u := B - A
	var L := u.length()
	var nu := maxi(2, int(L * 4))
	var nv := maxi(2, int(h * 4))
	var thick := 0.3
	_col_box(Vector3(L if absf(u.x) > 0.01 else thick, h, L if absf(u.z) > 0.01 else thick), (A + B) * 0.5 - inward * thick * 0.5 + Vector3(0, h * 0.5, 0))
	if kind == "rock":
		_quad_mesh(A, u, Vector3(0, h, 0), nu * 2, nv * 2, M["rock"], 0.16, inward)
		# zocalo de hormigon que marca la transicion entre roca vista y piso terminado
		# (25-11) cada zocalo con su altura (2 a 6 mm de diferencia): en las esquinas las tapas de dos zocalos
		# quedaban en el mismo plano y parpadeaban
		var zh := 0.2 + 0.002 * float(posmod(int(absf(A.x * 7.0 + A.z * 13.0)), 4))
		_flat_box(Vector3(L if absf(u.x) > 0.01 else 0.18, zh, L if absf(u.z) > 0.01 else 0.18), (A + B) * 0.5 + inward * 0.12 + Vector3(0, zh * 0.5, 0), M["shot_new"])
	else:
		_quad_mesh(A, u, Vector3(0, h, 0), nu, nv, M["shot"], 0.03, inward)
	if kind.begins_with("panel"):
		# revestimiento de planchas de 1 m hasta 2.2 m, con perfil de remate
		# (Cambios.docx) las planchas se traslapan 2 cm y el traslape tapa la union: ya no se ve el
		# hormigon entre plancha y plancha. Ademas cada muro de chapa lleva chorreos, humedad y oxido.
		var n := int(ceil(L / 1.0))
		var un := u.normalized()
		for i in n:
			var w := minf(1.0, L - i * 1.0)
			var c := A + un * (i * 1.0 + w * 0.5) + inward * (0.04 + 0.004 * (i % 2))
			var ww := w + (0.02 if i < n - 1 else 0.0)
			var sz := Vector3(ww if absf(u.x) > 0.01 else 0.03, 2.2, ww if absf(u.z) > 0.01 else 0.03)
			var _unused = sz
			_panel_sheet(A + un * (i * 1.0) + inward * (0.03 + 0.006 * (i % 2)), un, inward, ww, M[kind])
			_panel_grime(A + un * (i * 1.0 + w * 0.5) + inward * 0.07, un, inward, w)
		_panel_flush()
		_flat_box(Vector3(L if absf(u.x) > 0.01 else 0.07, 0.06, L if absf(u.z) > 0.01 else 0.07), (A + B) * 0.5 + inward * 0.05 + Vector3(0, 2.23, 0), M["trim"])
		_flat_box(Vector3(L if absf(u.x) > 0.01 else 0.06, 0.1, L if absf(u.z) > 0.01 else 0.06), (A + B) * 0.5 + inward * 0.06 + Vector3(0, 0.05, 0), M["trim"])
	if mesh_from >= 0.0:
		# la malla va apernada sobre la roca: copia el mismo relieve del muro, 3 cm por delante
		var rk := kind == "rock"
		# (30-11) sobre shotcrete con relieve real la malla queda 1,5 cm por delante (apretada por las planchuelas)
		var mi := _quad_mesh(A, u, Vector3(0, h - 0.05, 0), nu * (2 if rk else 1), nv * (2 if rk else 1), M["malla"], 0.16 if rk else 0.03, inward, 0.035 if (rk or obra == null) else 0.015, mesh_from)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# pernos de anclaje con planchuela cada ~1.2 m
		var k := 0.6
		while k < L:
			for y in [mesh_from + 0.45, mesh_from + 1.4]:
				if y < h - 0.2:
					var p0 := A + u.normalized() * k + Vector3(0, y, 0)
					var amp := 0.16 if kind == "rock" else 0.03
					var nn := noise.get_noise_3dv(p0) + 0.45 * noise.get_noise_3dv(p0 * 2.7)
					# (25-11) perno de anclaje real (planchuela abovedada, golilla, tuerca y punta de barra): la
					# espalda de la planchuela apoya sobre la malla, girada un poco como queda al apretar a mano
					var pp := p0 + inward * (nn * amp + amp * 0.3 + 0.036)
					if obra != null and not rk:
						pp = p0 + inward * (float(obra.shot_offset(p0, inward)) + 0.019)       # asentada sobre el relieve
					var bxx := Vector3.UP.cross(inward).normalized()
					var bas := Basis(bxx, Vector3.UP, inward).rotated(inward, rng.randf_range(-0.2, 0.2))
					_batch("gn_perno", Transform3D(bas, pp), {}, "muro")
			k += 1.2


var _sheet_cache := {}


func _sheet_mesh(w: float) -> ArrayMesh:
	## plancha de acero trapezoidal (perfil PV-4: paso 20 cm, nervio 2,5 cm) de ancho w y 2,2 m de alto.
	## x a lo largo del muro, y arriba, z hacia la sala. Normales planas por faceta, UV en metros.
	var key := int(w * 100.0)
	if _sheet_cache.has(key):
		return _sheet_cache[key]
	var prof := []                     # (x, z)
	var x := 0.0
	var pitch := 0.2
	var hgt := 0.025
	while x < w - 0.001:
		for q in [[0.0, 0.0], [0.07, 0.0], [0.1, hgt], [0.17, hgt], [0.2, 0.0]]:
			var px := minf(x + float(q[0]), w)
			if prof.is_empty() or px > float(prof[-1][0]) + 0.0005:
				prof.append([px, float(q[1])])
		x += pitch
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var H := 2.2
	for k in range(prof.size() - 1):
		var a := Vector3(float(prof[k][0]), 0, float(prof[k][1]))
		var c := Vector3(float(prof[k + 1][0]), 0, float(prof[k + 1][1]))
		var n := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized()
		var v := [a, c, c + Vector3(0, H, 0), a + Vector3(0, H, 0)]
		for idx in [0, 2, 1, 0, 3, 2]:
			var p: Vector3 = v[idx]
			st.set_normal(n)
			st.set_uv(Vector2(p.x, H - p.y))
			st.add_vertex(p)
	st.generate_tangents()
	var m := st.commit()
	_sheet_cache[key] = m
	return m


var _screw_mesh: CylinderMesh


var _sheet_st: SurfaceTool
var _sheet_mat: Material
var _screw_xf: Array = []


func _panel_sheet(o: Vector3, un: Vector3, inward: Vector3, w: float, mat: Material) -> void:
	## acumula la plancha y sus tornillos; _panel_flush los deja en UNA malla y UNA multimalla por muro
	var bs := Basis(un, Vector3.UP, un.cross(Vector3.UP).normalized())
	var xf := Transform3D(bs, o)
	if bs.z.dot(inward) < 0.0:          # muro recorrido al reves: se refleja en x para que mire a la sala
		xf = Transform3D(Basis(-un, Vector3.UP, inward), o + un * w)
	if _sheet_st == null:
		_sheet_st = SurfaceTool.new()
		_sheet_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet_st.append_from(_sheet_mesh(w), 0, xf)
	_sheet_mat = mat
	# tornillos autoperforantes con golilla en cada valle, en las tres costaneras (abajo, medio, arriba)
	var x := 0.035
	while x < w - 0.02:
		for y in [0.12, 1.1, 2.08]:
			_screw_xf.append(xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, 0.004)))
		x += 0.2


func _panel_flush() -> void:
	if _sheet_st == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _sheet_st.commit()
	mi.material_override = _sheet_mat
	add_child(mi)
	_sheet_st = null
	if _screw_mesh == null:
		_screw_mesh = CylinderMesh.new()
		_screw_mesh.top_radius = 0.008
		_screw_mesh.bottom_radius = 0.011
		_screw_mesh.height = 0.008
		_screw_mesh.radial_segments = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _screw_mesh
	mm.instance_count = _screw_xf.size()
	for k in _screw_xf.size():
		mm.set_instance_transform(k, _screw_xf[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = P.mats["M_galv"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_screw_xf.clear()


var grime_rng := RandomNumberGenerator.new()
var puddles: Array = []            # (23-11) charcos puestos a mano: [centro, radio] (world.puddle_at)


func _panel_grime(c: Vector3, un: Vector3, inward: Vector3, w: float) -> void:
	## suciedad de faena sobre una plancha: chorreo desde el remate, humedad subiendo del zocalo, oxido
	grime_rng.seed = hash(Vector3i(int(c.x * 10.0), int(c.y * 10.0), int(c.z * 10.0)))
	var basis := Basis(inward.cross(Vector3.UP).normalized(), inward.normalized(), Vector3.UP)
	var picks := []
	# chorreo de oxido desde el remate (pernos y union con el perfil) y humedad que sube del zocalo
	if grime_rng.randf() < 0.5:
		picks.append(["decal_ocre", 1.75, Vector3(grime_rng.randf_range(0.12, 0.28), 0.12, grime_rng.randf_range(0.6, 1.1)), 0.32])
	if grime_rng.randf() < 0.65:
		picks.append(["decal_humedad", 0.32, Vector3(w * 0.95, 0.12, grime_rng.randf_range(0.4, 0.7)), 0.55])
	if grime_rng.randf() < 0.25:
		picks.append(["decal_humedad", 2.05, Vector3(grime_rng.randf_range(0.3, 0.6), 0.12, 0.35), 0.4])
	for pk in picks:
		var dc := Decal.new()
		dc.texture_albedo = load("res://textures/env/%s.png" % pk[0])
		dc.size = pk[2]
		dc.albedo_mix = pk[3]
		dc.modulate = Color(0.75, 0.68, 0.6)
		dc.upper_fade = 0.2
		dc.lower_fade = 0.2
		dc.cull_mask = 1
		add_child(dc)
		var off := un * grime_rng.randf_range(-w * 0.3, w * 0.3)
		dc.global_transform = Transform3D(basis, c + off + Vector3(0, float(pk[1]), 0))


func _flat_box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = Transform3D(Basis(Vector3.UP, rot_y), pos)
	add_child(mi)
	return mi


## (23-11) Esquina SALIENTE redondeada de shotcrete (el usuario: "las esquinas parecen un tajo de torta").
## El hormigon proyectado nunca deja una arista viva: se redondea con un radio irregular. c = la arista (a la
## altura y0), na / nb = normales de las dos caras que se juntan. Los muros que llegan a la arista deben
## recortarse r antes (asi el cuarto de cilindro queda tangente a ambas caras, sin escalon).
func shot_round(c: Vector3, na: Vector3, nb: Vector3, y0: float, y1: float, r := 0.14, mat: Material = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr := c - (na + nb) * r
	var na_ := 8
	var nv := maxi(2, int((y1 - y0) * 5.0))
	var pts := []
	for j in nv + 1:
		var y := lerpf(y0, y1, float(j) / nv)
		for i in na_ + 1:
			var t := PI * 0.5 * float(i) / na_
			var dir := na * cos(t) + nb * sin(t)
			var p := Vector3(ctr.x, y, ctr.z) + dir * r
			# relieve del proyectado: mas al medio del arco (en los bordes queda tangente al muro)
			var k := sin(t * 2.0)
			var nn := noise.get_noise_3dv(p * 3.0) + 0.5 * noise.get_noise_3dv(p * 9.0)
			p += dir * (nn * 0.025 + 0.008) * k
			pts.append(p)
	for j in nv:
		for i in na_:
			var a: int = j * (na_ + 1) + i
			var quad := [a, a + 1, a + na_ + 2, a, a + na_ + 2, a + na_ + 1]
			# orden de giro segun hacia donde mira (afuera = desde el centro)
			var p0: Vector3 = pts[a]
			var nrm: Vector3 = ((pts[a + 1] as Vector3) - p0).cross((pts[a + na_ + 1] as Vector3) - p0)
			if nrm.dot(p0 - Vector3(ctr.x, p0.y, ctr.z)) > 0.0:
				quad = [a, a + na_ + 2, a + 1, a, a + na_ + 1, a + na_ + 2]
			for idx in quad:
				st.add_vertex(pts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat if mat != null else M["shot"]
	add_child(mi)
	return mi


## (23-11) Media cana de shotcrete al pie del muro: el proyectado se acumula donde el muro toca el piso y la
## union deja de ser una linea recta. a -> b sobre el piso, al pie del muro; inward = normal del muro.
func shot_cove(a: Vector3, b2: Vector3, inward: Vector3, r := 0.13, mat: Material = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := b2 - a
	var L := u.length()
	var nu := maxi(2, int(L * 5.0))
	var nc := 6
	var pts := []
	for j in nu + 1:
		var base: Vector3 = a + u * (float(j) / nu)
		var rr := r * (0.75 + 0.5 * (noise.get_noise_3dv(base * 0.9) * 0.5 + 0.5))
		for i in nc + 1:
			var t := PI * 0.5 * float(i) / nc          # 0 en el muro (arriba) .. 90 en el piso
			var p := base + inward * (rr - rr * cos(t)) + Vector3.UP * (rr - rr * sin(t))
			p += (inward + Vector3.UP).normalized() * noise.get_noise_3dv(p * 7.0) * 0.008 * sin(t * 2.0)
			pts.append(p)
	for j in nu:
		for i in nc:
			var a0: int = j * (nc + 1) + i
			var quad := [a0, a0 + 1, a0 + nc + 2, a0, a0 + nc + 2, a0 + nc + 1]
			var p0: Vector3 = pts[a0]
			var nrm: Vector3 = ((pts[a0 + 1] as Vector3) - p0).cross((pts[a0 + nc + 1] as Vector3) - p0)
			if nrm.dot(inward + Vector3.UP) < 0.0:
				quad = [a0, a0 + nc + 2, a0 + 1, a0, a0 + nc + 1, a0 + nc + 2]
			for idx in quad:
				st.add_vertex(pts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat if mat != null else M["shot"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _patch(pos: Vector3, size: Vector2, inward: Vector3) -> void:
	## parche de mantenimiento: shotcrete nuevo, mas claro, apenas sobresaliente
	var u := Vector3(inward.z, 0, -inward.x) * size.x
	_quad_mesh(pos - u * 0.5 + inward * 0.05 - Vector3(0, size.y * 0.5, 0), u, Vector3(0, size.y, 0), 4, 4, M["shot_new"], 0.02, inward)


## (23-11) piso sucio de faena (floor_grime.gdshader): con la pintura del piso (UV) o solo hormigon
func grime_floor(painted: bool, darken := 0.72) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/floor_grime.gdshader")
	m.set_shader_parameter("use_base", painted)
	if painted:
		m.set_shader_parameter("base_tex", load("res://textures/env/floor_base.png"))
		m.set_shader_parameter("base_n", load("res://textures/env/floor_base_n.png"))
		m.set_shader_parameter("base_r", load("res://textures/env/floor_base_r.png"))
	m.set_shader_parameter("detail_tex", load("res://textures/env/concrete.png"))
	m.set_shader_parameter("detail_n", load("res://textures/env/concrete_n.png"))
	m.set_shader_parameter("dirt_tex", load("res://textures/env/grime_mask.png"))
	m.set_shader_parameter("darken", darken)
	return m


func _shell() -> void:
	# piso pintado (1 px = 1 cm) y su colision
	var fm := grime_floor(true)
	var pm := PlaneMesh.new()
	pm.size = Vector2(X1 - X0, Z1 - Z0)
	pm.subdivide_width = 14
	pm.subdivide_depth = 10
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = fm
	fl.position = Vector3((X0 + X1) * 0.5, 0, (Z0 + Z1) * 0.5)
	add_child(fl)
	_col_box(Vector3(X1 - X0 + 2, 0.4, Z1 - Z0 + 2), Vector3((X0 + X1) * 0.5, -0.2, (Z0 + Z1) * 0.5))
	# (30-11) cielo: boveda de la excavacion (arco rebajado de 10 m de luz y 1,25 m de flecha, tangente a los
	# hastiales y redondeada en los frontones), con malla y pernos siguiendo la curva. Antes era un plano a
	# 3,4 m con tres vigas (la sala se leia como una caja). La colision queda en el arranque.
	obra.vault(X0, X1, Z0, Z1, CH, VAULT_RISE, "x", 1.4, [true, true])
	_col_box(Vector3(X1 - X0 + 2, 0.4, Z1 - Z0 + 2), Vector3((X0 + X1) * 0.5, CH + 0.2, (Z0 + Z1) * 0.5))
	# muros: norte, este, sur (con vanos), oeste
	# boca del pasillo de acceso entre x 8,8 y 11,8 (corridor.gd pone el dintel y el canto redondeado; el muro
	# termina 14 cm antes para que el canto quede tangente)
	_wall(Vector2(X0, Z0), Vector2(8.66, Z0), Vector3.BACK, "shot", CH, 2.0)
	shot_cove(Vector3(X0 + 0.3, 0.0, Z0), Vector3(8.66, 0.0, Z0), Vector3.BACK, 0.12)
	_wall(Vector2(11.8, Z0), Vector2(X1, Z0), Vector3.BACK, "panel_cream")
	_wall(Vector2(X1, Z0), Vector2(X1, 6.4), Vector3.LEFT, "panel_cream")
	_wall(Vector2(X1, 6.4), Vector2(X1, Z1), Vector3.LEFT, "rock", CH, 0.4)
	_wall(Vector2(X0, Z1), Vector2(8.2, Z1), Vector3.FORWARD, "panel_dark")
	_wall(Vector2(9.8, Z1), Vector2(EXIT_A, Z1), Vector3.FORWARD, "shot", CH, 1.6)
	_wall(Vector2(EXIT_B, Z1), Vector2(X1, Z1), Vector3.FORWARD, "shot", CH, 1.6)
	_wall(Vector2(X0, 6.4), Vector2(X0, Z1), Vector3.RIGHT, "panel_cold")
	_wall(Vector2(X0, Z0), Vector2(X0, 4.2), Vector3.RIGHT, "rock", CH, 0.4)
	_wall(Vector2(X0, 4.2), Vector2(X0, 6.4), Vector3.RIGHT, "shot", CH, 2.0)
	# dinteles sobre los vanos (acceso y salida)
	for pair in [[8.2, 9.8, 2.5], [EXIT_A, EXIT_B, 3.0]]:
		var w: float = pair[1] - pair[0]
		var c := Vector3((pair[0] + pair[1]) * 0.5, (CH + pair[2]) * 0.5, Z1)
		_flat_box(Vector3(w, CH - pair[2], 0.3), c + Vector3(0, 0, 0.15), M["shot"])
		_col_box(Vector3(w, CH - pair[2], 0.3), c + Vector3(0, 0, 0.15))
	# parches de mantenimiento y transicion
	_patch(Vector3(X0, 2.6, 5.4), Vector2(1.1, 0.8), Vector3.RIGHT)
	_patch(Vector3(11.2, 2.9, Z1), Vector2(1.4, 0.6), Vector3.FORWARD)
	_patch(Vector3(4.0, 2.7, Z0), Vector2(0.9, 0.7), Vector3.BACK)
	# desague con rejilla en el cruce de pasillos
	_flat_box(Vector3(0.52, 0.02, 0.32), Vector3(9.0, 0.005, 6.6), P.mats["M_steel_dark"])
	for i in 7:
		_flat_box(Vector3(0.02, 0.025, 0.3), Vector3(8.79 + i * 0.07, 0.012, 6.6), P.mats["M_galv"])
	# acceso (llegada): reja cerrada con el ascensor detras
	P.spawn("reja", self, Vector3(9.0, 0, Z1 + 0.05), PI)
	_col_box(Vector3(1.8, 2.5, 0.2), Vector3(9.0, 1.25, Z1 + 0.05))
	_flat_box(Vector3(1.8, 2.5, 0.1), Vector3(9.0, 1.25, Z1 + 1.2), M["panel_dark"])
	# caja de la jaula: costados, techo y piso cerrados (por la reja ya no se ve la sala del pique)
	for sx in [8.12, 9.88]:
		_flat_box(Vector3(0.12, 2.62, 1.3), Vector3(sx, 1.25, Z1 + 0.66), M["panel_dark"])
		_flat_box(Vector3(0.06, 2.5, 0.06), Vector3(sx + (0.1 if sx < 9.0 else -0.1), 1.25, Z1 + 0.9), P.mats["M_steel_dark"])   # guia
	_flat_box(Vector3(1.9, 0.12, 1.3), Vector3(9.0, 2.575, Z1 + 0.66), M["panel_dark"])
	_flat_box(Vector3(1.9, 0.1, 1.3), Vector3(9.0, -0.045, Z1 + 0.62), P.mats["M_steel_dark"])
	level._sign("ACCESO  ·  JAULA 2", Vector3(9.0, 2.62, Z1 - 0.02), PI, Color(0.85, 0.85, 0.8), 60, 0.002)


# ------------------------------------------------------------------ interaccion
func _inter(node: Node3D, size: Vector3, center: Vector3, data: Dictionary, solid := true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = (1 if solid else 0) | 16
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	sb.add_child(cs)
	sb.set_meta("inter", data)
	sb.set_meta("outline_node", node)
	node.add_child(sb)
	return sb


## (25-11 c) muebles con cosas adentro: su caja de colision frena al jugador pero la mira la atraviesa (meta
## "pass_ray" en player.gd); antes tapaba el jugo del refrigerador y lo de los cajones
const HOLLOW := ["refrigerador", "casillero", "meson", "consola", "banco_trabajo"]


func pass_box(size: Vector3, xf: Transform3D) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.set_meta("pass_ray", true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	cs.set_meta("solid_of", sb)
	sb.add_child(cs)
	add_child(sb)
	return sb


func _solid(name: String, n: Node3D) -> void:
	var bb: AABB = P.aabb_of(name)
	if name in HOLLOW:
		var sb := pass_box(bb.size, Transform3D(Basis(Vector3.UP, n.rotation.y), n.transform * bb.get_center()))
		sb.set_meta("solid_of", n)
		for ch in sb.get_children():
			ch.set_meta("solid_of", n)          # qa.gd reconoce la caja propia del mueble por la forma
		return
	var cs := CollisionShape3D.new()
	cs.name = "solid_" + name
	cs.set_meta("solid_of", n)
	var bs := BoxShape3D.new()
	bs.size = bb.size
	cs.shape = bs
	cs.transform = n.transform * Transform3D(Basis.IDENTITY, bb.get_center())
	cs.transform.basis = Basis(Vector3.UP, n.rotation.y)
	body.add_child(cs)


func spawn(name: String, pos: Vector3, rot_y := 0.0, solid := false, over := {}) -> Node3D:
	var n: Node3D = P.spawn(name, self, pos, rot_y, over)
	if solid:
		_solid(name, n)
	if name in HOLLOW or name in ["maleta", "caja_metal", "lonchera"]:
		level.ray_mesh(n)
	return n


func examine(name: String, pos: Vector3, rot_y: float, prompt: String, text: String, snd := "papel", solid := false, over := {}) -> Node3D:
	var n := spawn(name, pos, rot_y, solid, over)
	var bb: AABB = P.aabb_of(name)
	_inter(n, bb.size + Vector3(0.06, 0.06, 0.06), bb.get_center(), {"kind": "examine", "name": prompt, "text": text, "snd": snd}, false)
	return n


## Uso de los objetos de la base (lo llama world.interact). Devuelve true si lo manejo.
func use(world, f: Node, data: Dictionary) -> bool:
	match String(data["kind"]):
		"examine":
			world.play3d(String(data.get("snd", "papel")), (f as Node3D).global_position, -6.0)
			world.ui.toast(String(data["text"]), 6.0)
			if data.has("loot") and not data.get("done", false):
				data["done"] = true
				world.give_loot(data["loot"])
			return true
		"open":
			var part: Node3D = data["part"]
			if data.get("locked", false):
				world.play3d("casillero_cierra", part.global_position, -10.0, 1.5)
				world.ui.toast(String(data["text"]), 5.0)
				return true
			var opening: bool = not data.get("is_open", false)
			data["is_open"] = opening
			var tw := create_tween()
			var target: Vector3 = data["open_to"] if opening else data["closed"]
			if data.get("slide", false):
				tw.tween_property(part, "position", target, 0.35).set_trans(Tween.TRANS_SINE)
			else:
				tw.tween_property(part, "rotation", target, 0.45).set_trans(Tween.TRANS_SINE)
			world.play3d(String(data["snd_open"] if opening else data["snd_close"]), part.global_position, -6.0)
			if opening and not data.get("seen", false):
				if data.has("loot") and not world.has_pack:
					# sin mochila no se puede guardar: el botin queda ahi para despues
					world.ui.toast(String(data.get("text", "")) + "
No tienes dónde guardarlo todavía.", 5.0)
					return true
				data["seen"] = true
				if String(data.get("text", "")) != "":
					world.ui.toast(String(data["text"]), 6.0)
				if data.has("loot"):
					world.give_loot(data["loot"])
			return true
		"terminal":
			world.open_terminal()
			return true
		"screen":
			var s: Array = screens[int(data["idx"])]
			s[1] = not s[1]
			_screen_set(s)
			world.play3d("monitor", (f as Node3D).global_position, -6.0)
			if s[1]:
				world.ui.toast(String(data["text"]), 6.0)
			return true
	return false


func prompt_for(data: Dictionary) -> String:
	match String(data["kind"]):
		"examine":
			return "[E] " + String(data["name"])
		"open":
			var nm := String(data["name"])
			return ("[E] Cerrar " + nm) if data.get("is_open", false) else ("[E] Abrir " + nm)
		"screen":
			return "[E] " + ("Apagar " if screens[int(data["idx"])][1] else "Encender ") + String(data["name"])
		"terminal":
			return "[E] " + String(data["name"])
	return ""


func _openable(n: Node3D, child: String, label: String, angle: Vector3, snd_open: String, snd_close: String, extra := {}, slide := Vector3.ZERO) -> Dictionary:
	var part: Node3D = P.part(n, child)
	var data := {"kind": "open", "name": label, "part": part, "snd_open": snd_open, "snd_close": snd_close}
	if slide != Vector3.ZERO:
		data["slide"] = true
		data["closed"] = part.position
		data["open_to"] = part.position + slide
	else:
		data["closed"] = part.rotation
		data["open_to"] = part.rotation + angle
	data.merge(extra, true)
	return data


## (25-11) La interaccion de una puerta va en la puerta misma (gira con ella): al abrir ya no tapa lo de adentro.
func door_inter(data: Dictionary) -> StaticBody3D:
	var part: Node3D = data["part"]
	var bb := AABB()
	var first := true
	var list: Array = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		list.append(part)
	for mi: MeshInstance3D in list:
		var xf: Transform3D = part.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else Transform3D.IDENTITY
		var b: AABB = xf * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return _inter(part, bb.size + Vector3(0.02, 0.02, 0.03), bb.get_center(), data, false)


## (25-11 b) Escoba escaneada apoyada contra un muro de shotcrete. El modelo ya viene inclinado (la cabeza en el
## origen y la punta del palo 53 cm hacia -Z), asi que se gira para que -Z mire al muro y se aleja hasta que la
## punta toque la superficie real: el relieve del hormigon (mismo ruido que _quad_mesh) y la malla si la hay.
func lean_broom(wall_pt: Vector3, inward: Vector3, amp := 0.03, malla := false, id := "plastic_broom") -> Node3D:
	var n := _phs(id, wall_pt, atan2(inward.x, inward.z))
	if n == null:
		return null
	var top := wall_pt + Vector3(0, 1.19, 0)
	var nn := noise.get_noise_3dv(top) + 0.45 * noise.get_noise_3dv(top * 2.7)
	var s := nn * amp + amp * 0.3 + (0.04 if malla else 0.0)
	n.position = Vector3(wall_pt.x, 0.0, wall_pt.z) + inward * (s + 0.015 + 0.528)
	return n


## (25-11 b) Caja, maletin o lonchera con tapa (pieza 'tapa', bisagra atras): se abre con [E] y lo de adentro
## se toma objeto por objeto. 'items' van repartidos en el fondo (en coordenadas del modelo, frente hacia -Z).
func lid_box(n: Node3D, label: String, items: Array, floor_y: float, half: Vector2) -> Dictionary:
	var data := _openable(n, "tapa", label, Vector3(1.95, 0, 0), "caja_abre", "caja_cierra", {"text": ""})
	door_inter(data)
	for k in items.size():
		var fx := -half.x + (2.0 * half.x) * (float(k) + 0.5) / float(items.size())
		level.stock_item(n, String(items[k]), Vector3(fx, floor_y, -half.y * 0.3 + 0.03 * float(k % 2)), 0.0)
		if k >= 0:
			break                                   # (30-11) una sola cosa por caja   # derecho: girado asomaba por las paredes
	return data


## (25-11 b) Cajones del banco de trabajo (build_props.workbench: cajon0..2) que se abren, con lo de adentro.
func workbench_open(wb: Node3D, stocks: Array, texts: Array) -> void:
	for i in 3:
		var dd := _openable(wb, "cajon%d" % i, "cajón", Vector3.ZERO, "cajon", "cajon_cierra", {"text": texts[i]}, Vector3(0, 0, -0.35))
		var part: Node3D = dd["part"]
		if part == null:
			continue
		_inter(part, Vector3(0.52, 0.18, 0.06), Vector3(0, 0, 0.0), dd, false)
		var st: Array = stocks[i]
		for k in st.size():
			level.stock_item(part, String(st[k]), Vector3(-0.12 + 0.24 * float(k), -0.071, 0.25 + 0.1 * float(k % 2)), randf_range(-0.5, 0.5))


## Cosas en el piso de un cajon de la consola (pivote del cajon en el piso, frente hacia -Z).
func drawer_stock(part: Node3D, items: Array, floor_y: float) -> void:
	for k in items.size():
		level.stock_item(part, String(items[k]), Vector3(-0.08 + 0.14 * k, floor_y, 0.3 + 0.06 * (k % 2)), randf_range(-0.4, 0.4))


## (25-11) Herramientas escaneadas (Poly Haven, CC0) colgadas del tablero perforado: cada una se gira para que
## su lado largo quede vertical (la sierra, horizontal), se apoya de espalda contra el tablero y cuelga de un
## gancho de alambre. Coordenadas del tablero: x a lo ancho (+-0,75), y hacia arriba (0..0,8), frente en -Z.
const TOOLS := [["cross_pein_hammer", -0.6, 0.76], ["wooden_hammer_01", -0.46, 0.76], ["adjustable_wrench", -0.33, 0.73],
		["combination_wrench", -0.22, 0.76], ["pliers", -0.11, 0.7], ["tongue_groove_pliers", 0.0, 0.74], ["screwdriver", 0.1, 0.68],
		["flathead_screwdriver", 0.17, 0.7], ["rusted_hacksaw", 0.46, 0.74, true], ["measuring_tape_01", 0.62, 0.42]]
var _tool_cache := {}


func tool_board(board: Node3D) -> void:
	var hook_m: Material = P.mats["M_galv"]
	for t in TOOLS:
		var id: String = t[0]
		var path := "res://models/polyhaven/%s/%s_1k.gltf" % [id, id]
		if not ResourceLoader.exists(path):
			continue
		if not _tool_cache.has(id):
			_tool_cache[id] = load(path)
		var n: Node3D = (_tool_cache[id] as PackedScene).instantiate()
		var holder := Node3D.new()
		board.add_child(holder)
		holder.add_child(n)
		# caja del modelo en su espacio propio
		var bb := AABB()
		var first := true
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D.IDENTITY
			var q: Node = mi
			while q != n and q != null:
				xf = (q as Node3D).transform * xf
				q = q.get_parent()
			var b: AABB = xf * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		var sz := bb.size
		var ax := [0, 1, 2]
		ax.sort_custom(func(a, c): return sz[a] > sz[c])
		var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		var horiz: bool = t.size() > 3
		cols[ax[0]] = Vector3.RIGHT if horiz else Vector3.UP        # lado largo
		cols[ax[1]] = Vector3.UP if horiz else Vector3.RIGHT
		cols[ax[2]] = Vector3.BACK                                   # lado delgado contra el tablero
		var bas := Basis(cols[0], cols[1], cols[2])
		if bas.determinant() < 0.0:
			cols[ax[1]] = -cols[ax[1]]
			bas = Basis(cols[0], cols[1], cols[2])
		n.transform = Transform3D(bas, Vector3.ZERO)
		var rb: AABB = n.transform * bb
		n.position = Vector3(-rb.get_center().x, -rb.end.y, -rb.end.z - 0.006)    # arriba = gancho, espalda al tablero
		holder.position = Vector3(float(t[1]), float(t[2]), -0.012)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# gancho: alambre que sale del tablero y sube en la punta (la herramienta cuelga de ahi)
		var hooks := [Vector3(-0.025, 0, 0), Vector3(0.025, 0, 0)] if horiz else [Vector3.ZERO]
		for hp: Vector3 in hooks:
			for seg in [[Vector3(0, 0.004, 0.0), Vector3(0, 0.004, -0.045)], [Vector3(0, 0.004, -0.045), Vector3(0, 0.022, -0.05)]]:
				var a: Vector3 = holder.position + hp + (seg[0] as Vector3)
				var c: Vector3 = holder.position + hp + (seg[1] as Vector3)
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0028
				cm.bottom_radius = 0.0028
				cm.height = a.distance_to(c)
				cm.radial_segments = 6
				cm.rings = 1
				var hm := MeshInstance3D.new()
				hm.mesh = cm
				hm.material_override = hook_m
				board.add_child(hm)
				hm.transform = Transform3D(Basis.looking_at((c - a).normalized(), Vector3.UP if absf((c - a).normalized().y) < 0.9 else Vector3.BACK) * Basis(Vector3.RIGHT, PI * 0.5), (a + c) * 0.5)


## (25-11) Mesa de geologia en la sala (escritorio de acero escaneado, CC0) con las muestras de la galeria 7
## bien rotuladas: drusa de cuarzo, pirita, calcopirita y bornita masivas, andesita alterada, la G7-13 lisa,
## una bandeja de testigos, bolsas de muestra, lupa y martillo de geologo. Los seis cajones se abren.
func sample_table(c: Vector3) -> void:
	var desk := _phs("metal_office_desk", c, PI)         # frente del escritorio hacia -Z de la sala
	if desk == null:
		return
	level.ray_mesh(desk)
	pass_box(Vector3(2.0, 0.79, 0.92), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.395, 0)))
	var top := c.y + 0.7875
	var at := func(x: float, z: float) -> Vector3:            # x a lo largo de la mesa (sala +x -> -x local), z hacia el frente
		return c + Vector3(-x, 0, -z) + Vector3(0, top, 0) - Vector3(0, c.y, 0)
	# bandeja de testigos al fondo, a lo largo
	spawn("bandeja_testigos", at.call(0.35, -0.18), PI + 0.02)
	# muestras de mano con su etiqueta debajo, en fila hacia el frente
	var rows := [["min_calcopirita", "G7_08", -0.78, 0.2], ["min_bornita", "G7_09", -0.58, 0.24], ["min_cuarzo", "G7_11", -0.36, 0.22],
			["min_pirita", "G7_12", -0.14, 0.25], ["min_g713", "G7_13", 0.12, 0.22], ["min_andesita", "G5_02", 0.36, 0.25]]
	for r in rows:
		var p: Vector3 = at.call(float(r[2]), float(r[3]))
		var tg := spawn("tag_" + String(r[1]), p + Vector3(0, 0.0025, -0.07), PI + randf_range(-0.12, 0.12))
		P.cleaned(tg)
		var m := spawn(String(r[0]), p + Vector3(0, 0.0012, 0.0), randf_range(0, TAU))
		m.scale = Vector3.ONE * 1.3                     # muestras de mano de 11 a 15 cm
		if String(r[0]) == "min_calcopirita":
			P.ore(m, "calcopirita")
		elif String(r[0]) == "min_bornita":
			P.ore(m, "bornita")
	# bolsas de muestra, lupa y martillo de geologo
	spawn("bolsa_muestra", at.call(0.6, 0.17), 0.4)
	spawn("bolsa_muestra", at.call(0.74, 0.11), -0.5)
	spawn("lupa", at.call(0.55, 0.32), 0.8)
	var mh := spawn("martillo_geologo", at.call(0.86, 0.36), 0.0)
	mh.rotation = Vector3(PI * 0.5, 0.35, 0)              # acostado: mango y cabeza sobre la cubierta
	mh.position.y = top + 0.016
	_inter(self, Vector3(1.9, 0.2, 0.8), c + Vector3(0, top + 0.1 - c.y, 0), {"kind": "examine", "name": "Mirar las muestras de roca",
			"text": "Muestras de la galería 7 con la letra de Opalinski: calcopirita, bornita, cuarzo con pirita. La G7-13 no se parece a ninguna: es negra, lisa y fría, casi pulida, y el rótulo dice «¿hueco?».\nEn la bandeja, el sondaje 13 tiene un tramo vacío a los 6,4 m.", "snd": "taza"}, false)
	# cajones del escritorio: se deslizan hacia el frente; en uno quedo el chocolate de Opalinski
	var k := 0
	for mi in desk.find_children("*drawer*", "MeshInstance3D", true, false):
		var dr: Node3D = mi
		var dd := {"kind": "open", "name": "cajón", "part": dr, "snd_open": "cajon", "snd_close": "cajon_cierra", "slide": true,
				"closed": dr.position, "open_to": dr.position + Vector3(0, 0, 0.32),
				"text": ["Formularios de muestreo en blanco.", "Bolsas de muestra nuevas y un plumón.", "Una brújula de geólogo y una libreta de terreno.", "Pilas y un cargador.", "Ácido clorhídrico al 10 % en un gotario.", "Vacío, con polvo de roca en el fondo."][k % 6]}
		var db: AABB = (dr as MeshInstance3D).get_aabb()
		_inter(dr, Vector3(db.size.x, db.size.y, 0.06), Vector3(db.get_center().x, db.get_center().y, db.end.z), dd, false)
		if k == 2:
			level.stock_item(dr, "chocolate", Vector3(db.get_center().x, db.position.y + 0.02, db.get_center().z + 0.15), 0.2)
		if k == 3:
			level.stock_item(dr, "pila", Vector3(db.get_center().x, db.position.y + 0.02, db.get_center().z + 0.1), 0.6)
		k += 1


func _screen_set(s: Array) -> void:
	var m: StandardMaterial3D = s[0]
	m.emission_enabled = s[1]
	m.albedo_color = s[2] if s[1] else Color(0.02, 0.03, 0.03)
	m.emission = s[2]
	m.emission_energy_multiplier = 1.4
	if s.size() > 3 and s[3] != null:
		m.emission_texture = s[3]
		m.albedo_texture = s[3]


# ------------------------------------------------------------------ A: casilleros y EPP
func _sector_a() -> void:
	var lockers := [
		["01 · SUPERVISOR", "locker_clean", false, "Lista de comprobación del turno C, firmada a las 02:40. Todos los ítems marcados.\nUna foto pegada en la puerta: una familia frente al mar.", ["agua"]],
		["02 · MECÁNICO", "locker_used", false, "Guantes gastados y un repuesto envuelto en trapo.", ["cinta"]],
		["03 · OPERADOR", "locker_used", false, "Una chaqueta reflectante y un par de botas. Su dueño bajó sin ellas.", []],
		["04 · GEÓLOGO", "locker_clean", false, "Planos doblados, etiquetas de muestras y una libreta:\n«G7 — eco hueco detrás de la frente? Repetir sondaje.»", ["pila"]],
		["05 · ???", "locker_old", true, "La placa dice 05, pegada encima de un 13 raspado. La cerradura es nueva y no abre.", []],
		["06", "locker_old", false, "Un casco viejo con la lámpara rota.", ["agua"]],
	]
	for i in 6:
		var info: Array = lockers[i]
		var pos := Vector3(2.75 + i * 0.47, 0, Z0 + 0.27)
		var n := spawn("casillero", pos, PI, true, {"M_frio": M[info[1]]})
		var data := _openable(n, "puerta", "casillero " + String(info[0]), Vector3(0, 1.75, 0), "casillero_abre", "casillero_cierra",
				{"text": info[3], "locked": info[2]})
		var num := Label3D.new()
		num.text = String(info[0]).split(" ")[0]
		num.font_size = 48
		num.pixel_size = 0.00062                        # cabe en la porta-etiqueta de 12 x 6 cm
		num.modulate = Color(0.12, 0.12, 0.12)
		num.outline_size = 0
		num.shaded = true
		num.double_sided = false
		(data["part"] as Node3D).add_child(num)
		num.global_position = pos + Vector3(0, 1.73, 0.2735)
		num.global_rotation = Vector3.ZERO
		# (25-11) lo de adentro esta puesto en la repisa y el piso del casillero (frente hacia -Z del modelo)
		var inner := Node3D.new()
		inner.rotation.y = PI
		n.add_child(inner)
		if i == 5:
			pass                                     # (30-11) solo el casco viejo en la repisa
		else:
			level.stock_locker(inner, (info[4] as Array).duplicate(), 1.0)
		if i == 2:                          # 03: puerta entreabierta
			var door: Node3D = data["part"]
			door.rotation.y += 0.45
			data["closed"] = door.rotation
			data["open_to"] = door.rotation + Vector3(0, 1.3, 0)
		door_inter(data)
		if i == 2:
			spawn("chaqueta", pos + Vector3(0, 1.36, 0.0), PI * 0.5)
			spawn("botas", pos + Vector3(0, 0.09, 0.0), PI)
		if i == 0:
			# apoyada sobre la repisa (1,505 m), no hundida en ella
			var lb := spawn("libreta", pos + Vector3(0.1, 1.6, -0.06), PI - 0.15)
			var wb: AABB = lb.transform * P.aabb_of("libreta")
			lb.position.y += 1.507 - wb.position.y
		if i == 5:
			spawn("casco", pos + Vector3(0, 1.52, 0), 2.6, false, {"M_plastic_white": P.paint(Color(0.78, 0.65, 0.3), 0.7, 2.0)})
	# banca, botas, guantes y senaletica de EPP
	spawn("banca", Vector3(4.15, 0, 3.55), 0.0, true)
	spawn("botas", Vector3(3.2, 0, 3.95), 0.3)
	examine("guantes", Vector3(4.6, 0.47, 3.5), 0.4, "Revisar los guantes", "Guantes de cuero con la palma rota. Tienen escrito con plumón: «R. Galen».", "papel")
	spawn("casco", Vector3(5.0, 0.47, 3.6), -0.5)
	# carteles de EPP con pictogramas ISO 7010 (antes: texto sobre un circulo azul liso)
	level._poster("poster_casco", Vector3(6.0, 1.53, Z0 + 0.03), 0.0)
	level._poster("poster_botas", Vector3(6.6, 1.53, Z0 + 0.03), 0.0)
	spawn("extintor", Vector3(7.6, 0.0, Z0 + 0.15), 0.0)
	# tablero de turnos en el muro oeste
	examine("mapa_papel", Vector3(X0 + 0.04, 1.0, 5.3), -PI * 0.5, "Leer el tablero de turnos",
			"TURNO C — NIVEL -640 — GALERÍA 7\nR. Galen · S. Opalinski · J. Talbot · A. Kobel · T. Paz · Á. Litvak\nIngreso 22:00. Tronadura programada 03:10. Salida: —", "papel", false, {"M_paper": P.mats["M_cork"]})
	points["casilleros"] = Vector3(4.0, 1.2, 2.5)
	# perchero a la derecha de los carteles de EPP (que ocupan x 5,8..6,8): chaquetas colgadas de ganchos
	for k in 3:
		var hx := 7.2 + k * 0.6
		var hook := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.03, 0.03, 0.09)
		hook.mesh = hb
		hook.material_override = P.mats["M_steel"]
		hook.position = Vector3(hx, 1.7, Z0 + 0.05)
		add_child(hook)
		if k < 2:
			spawn("chaqueta", Vector3(hx, 1.7, Z0 + 0.12), 0.0, false, {"M_hivis": P.cloth(Color(0.17, 0.22, 0.3) if k == 0 else Color(0.25, 0.28, 0.3))})
	# checklist de ingreso clavada en el corcho
	examine("letrero", Vector3(X0 + 0.09, 1.55, 6.05), -PI * 0.5, "Leer el procedimiento de ingreso",
			"PROCEDIMIENTO DE INGRESO · NIVEL -640
☐ Lámpara de casco cargada   ☐ Radio en canal 4
☐ Analizador calibrado   ☐ Agua y ración
☐ Compuerta verificada   ☐ Sectores restringidos: G7 frente, labores sin registro", "papel")


# ------------------------------------------------------------------ B: comedor
func _sector_b() -> void:
	var tc := Vector3(12.2, 0, 4.2)
	spawn("mesa_comedor", tc, 0.0, true)
	var chairs := [["silla_a", Vector3(-0.5, 0, -0.62), PI + 0.1], ["silla_plegable", Vector3(0.45, 0, -0.66), PI - 0.2],
			["silla_a", Vector3(-0.35, 0, 0.66), 0.35], ["silla_taller", Vector3(0.5, 0, 0.88), -0.4]]
	for c in chairs:
		var over := {}
		if String(c[0]) == "silla_a" and (c[1] as Vector3).z > 0:
			over = {"M_plastic_blue": P.flat(Color(0.55, 0.2, 0.14), 0.5)}
		spawn(String(c[0]), tc + c[1], float(c[2]), true, over)
	spawn("banca", tc + Vector3(0, 0, 1.35), 0.0, true)          # silla corrida
	var top := tc + Vector3(0, 0.75, 0)
	spawn("termo", top + Vector3(-0.6, 0, 0.1), 0.3)
	spawn("termo", top + Vector3(0.7, 0, -0.2), 1.2, false, {"M_alerta": P.paint(Color(0.2, 0.3, 0.38))})
	examine("taza", top + Vector3(-0.35, 0, -0.15), 0.8, "Examinar la taza", "Una taza de café frío a medio tomar, todavía con la cuchara adentro.", "taza")
	spawn("taza", top + Vector3(0.3, 0, 0.2), 2.4)
	spawn("taza", top + Vector3(0.45, 0, -0.25), -1.0)
	# (25-11 b) la lonchera se abre; y en la mesa quedaron fruta y una medialuna que nadie alcanzo a comer
	lid_box(spawn("lonchera", top + Vector3(0.05, 0, -0.18), 0.2), "lonchera", ["manzana"], 0.005, Vector2(0.06, 0.04))
	level.stock_item(self, "platano", top + Vector3(-0.35, 0, 0.15), 1.2)
	level.stock_item(self, "manzana", top + Vector3(-0.5, 0, -0.2), 0.0)
	spawn("envoltorio", top + Vector3(-0.1, 0, 0.22), 1.0)
	var libreta := examine("libreta", top + Vector3(0.65, 0, 0.18), 0.4, "Leer la libreta de turnos",
			"«Turno C bajó completo. Pidieron que guardáramos el pan.\nPróximo cambio 06:00.»", "papel", false, {"M_plastic_red": P.flat(Color(0.2, 0.25, 0.35), 0.6)})
	P.cleaned(libreta)            # (23-11) la libreta no lleva los rayones de la mesa
	# meson contra el muro este con lavaplatos, microondas, hervidor y basurero
	var mp := Vector3(X1 - 0.42, 0, 4.25)            # corrido 30 cm: la puerta del refrigerador abre libre
	var mes := spawn("meson", mp, PI * 0.5, true)
	# (25-11) muebles del meson: cuatro puertas que se abren, con lo que guarda la cuadrilla
	# (30-11) pocas cosas: una lata en un mueble y una bebida en el otro (antes ocho)
	var mstock := [[["duraznos", Vector3(-0.95, 0.119, 0.02)]], [["bebida", Vector3(-0.33, 0.119, 0.0)]], [], []]
	for i in 4:
		var md := _openable(mes, "puerta_%d" % i, "mueble", Vector3(0, 1.75 if i % 2 == 0 else -1.75, 0), "casillero_abre", "casillero_cierra", {"text": ""})       # (25-11 c) sin aviso: lo de adentro se ve
		door_inter(md)
		for it in mstock[i]:
			level.stock_item(mes, it[0], it[1], randf_range(-0.6, 0.6))
	var micro := examine("microondas", mp + Vector3(0.0, 0.9, 0.75), PI * 0.5, "Mirar el microondas",
			"El reloj del microondas parpadea 03:12. Se cortó la luz y volvió.", "micro_bip")
	var disp: MeshInstance3D = null
	for mi in micro.find_children("*", "MeshInstance3D", true, false):
		disp = mi
	_blink_label(micro, "03:12")
	spawn("hervidor", mp + Vector3(0.0, 0.9, 0.1), -2.0)
	spawn("taza", mp + Vector3(0.05, 0.9, 0.35), 0.0)
	spawn("basurero", Vector3(X1 - 0.3, 0, 5.72), 0.4, true)
	var fr := spawn("refrigerador", Vector3(X1 - 0.38, 0, Z0 + 0.62), PI * 0.5, true)     # (23-11) 22 cm mas hacia el meson
	var fd := _openable(fr, "puerta_baja", "refrigerador", Vector3(0, -1.6, 0), "casillero_abre", "casillero_cierra",
			{"text": ""})
	door_inter(fd)
	var fu := _openable(fr, "puerta_alta", "congelador", Vector3(0, -1.6, 0), "casillero_abre", "casillero_cierra", {"text": ""})
	door_inter(fu)
	# (25-11) adelante en las repisas: dos jugos, una botella y el pan con queso que Galen pidio guardar
	# (30-11) refrigerador casi vacio: un jugo, una botella y el pan que Galen pidio guardar
	for it in [["jugo", Vector3(-0.15, 0.525, -0.16), 0.2], ["agua", Vector3(0.14, 0.805, -0.15), 0.0], ["pan", Vector3(-0.02, 1.025, -0.13), 0.1]]:
		level.stock_item(fr, it[0], it[1], it[2])
	spawn("dispensador", Vector3(X1 - 0.3, 0, 6.12), PI * 0.5, true)
	# lavamanos: canilla del meson. Calendario y foto en el muro
	# foto impresa en blanco y negro (tools/make_foto_turno.py): un minero del turno y MULA-7 posando
	var foto: Node3D = level._poster("foto_turno", Vector3(13.0, 1.5, Z0 + 0.1), 0.0, Vector2(0.5, 0.42))
	_inter(foto, Vector3(0.52, 0.44, 0.08), Vector3(0, 0, 0.02), {"kind": "examine", "name": "Mirar la fotografía",
			"text": "Una foto en blanco y negro del turno C. Un minero posa muy serio junto a MULA-7, que levanta un brazo para saludar a la cámara.\nAbajo, a mano: «Santa Bárbara, 4 dic.»", "snd": "papel"}, false)
	points["comedor"] = Vector3(12.2, 1.0, 4.2)


func _blink_label(micro: Node3D, txt: String) -> void:
	## numeros del reloj dentro del visor (7 x 2,5 cm del modelo, en x 0,18 / alto 0,24 / frente del panel)
	var l := Label3D.new()
	l.text = txt
	l.font_size = 32
	l.pixel_size = 0.00062
	l.modulate = Color(0.4, 1.0, 0.75)
	l.outline_size = 0
	l.shaded = false
	l.name = "Reloj"
	micro.add_child(l)
	l.position = Vector3(0.18, 0.24, -0.1945)
	l.rotation.y = PI
	reloj = l


var reloj: Label3D


# ------------------------------------------------------------------ C: control y comunicaciones
func _sector_c() -> void:
	var dc := Vector3(X0 + 0.45, 0, 9.0)
	dc.x += 0.025                                     # (25-11) separada del zocalo (parpadeaba)
	var desk := spawn("consola", dc, -PI * 0.5, true)
	var dtx := ["Bitácoras de turno y un lápiz mordido.", "Una barra de cereal de emergencia, todavía sellada.", "Cables de red enrollados y un manual de radio."]
	var dst := [[], ["barra"], []]
	for i in 3:
		var dd := _openable(desk, "cajon_%d" % i, "cajón", Vector3.ZERO, "cajon", "cajon_cierra", {"text": dtx[i]}, Vector3(0, 0, -0.34))
		_inter(dd["part"], Vector3(0.48, 0.2, 0.1), Vector3(0, 0.175 + i * 0.215, -0.035), dd, false)
		drawer_stock(dd["part"], dst[i], 0.075 + i * 0.215 + 0.016)
	spawn("silla_taller", dc + Vector3(1.0, 0, -0.3), PI * 0.5 + 0.4, true)
	var top := dc + Vector3(0, 0.76, 0)
	var texts := ["CÁMARAS NIVEL -640: SIN SEÑAL.\nÚltima imagen 03:11 — galería 7, frente cargada.",
			"TELEMETRÍA: ventilación principal 100 %.\nRamal G7: sin lectura desde 03:12."]
	for k in 2:
		var mon := spawn("monitor", top + Vector3(-0.12, 0, -0.7 + k * 0.74), -PI * 0.5 + 0.12 - k * 0.24)
		var sm: StandardMaterial3D = P.flat(Color(0.02, 0.03, 0.03), 0.2)
		P.apply_mats(mon, {"M_screen": sm})
		var tex := _screen_texture(k)
		screens.append([sm, true, Color(0.55, 0.85, 0.9) if k == 0 else Color(0.95, 0.75, 0.4), tex])
		_screen_set(screens[-1])
		_inter(mon, Vector3(0.6, 0.45, 0.12), Vector3(0, 0.26, 0), {"kind": "screen", "idx": screens.size() - 1, "name": "el monitor", "text": texts[k]}, false)
	# terminal de control (lore): teclado frente a los monitores
	var term := StaticBody3D.new()
	term.collision_layer = 16
	term.collision_mask = 0
	var tcs := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(0.3, 0.12, 0.55)
	tcs.shape = tbs
	term.add_child(tcs)
	term.position = top + Vector3(0.2, 0.05, -0.2)
	term.set_meta("inter", {"kind": "terminal", "name": "Usar el terminal de control"})
	add_child(term)
	examine("radio", top + Vector3(0.05, 0, 0.55), -PI * 0.5, "Usar la radio",
			"«Nivel -640, aquí superficie, cambio.»\n...Solo estática. El canal 4 sigue abierto.", "monitor")
	# panel de energia y tablero de ventilacion en el muro oeste
	var pp := spawn("tablero_energia", Vector3(X0 + 0.13, 1.2, 10.9), -PI * 0.5, false)
	var pd := _openable(pp, "puerta", "tablero eléctrico", Vector3(0, 1.6, 0), "casillero_abre", "casillero_cierra", {"text": "Interruptores del nivel -640: todos arriba. Uno con cinta: «G7 — NO TOCAR»."})
	_inter(pp, Vector3(0.62, 0.92, 0.1), Vector3(0, 0.45, -0.13), pd, false)
	examine("tablero_ventilacion", Vector3(X0 + 0.135, 1.15, 6.8), -PI * 0.5, "Revisar el tablero de ventilación",
			"Ventiladores 1 y 2 en marcha. Ramal galería 7: alarma silenciada a las 03:14.", "monitor")
	# mapa fisico (con anotaciones a lapiz) y mapa digital (solo galerias oficiales)
	var mpap := examine("mapa_papel", Vector3(X0 + 0.08, 1.0, 8.1), -PI * 0.5, "Mirar el plano de papel",
			"Plano del nivel -640. Alguien dibujó a lápiz, al poniente de la galería 7, unas labores que no están en el plano oficial: «¿labores viejas?»", "papel")
	var paper: StandardMaterial3D = P.flat(Color(0.8, 0.77, 0.68), 0.95)
	paper.albedo_texture = _map_texture(true)
	P.apply_mats(mpap, {"M_paper": paper})
	var scr := spawn("pantalla_mapa", Vector3(X0 + 0.11, 1.45, 9.95), -PI * 0.5)
	var sm2: StandardMaterial3D = P.flat(Color(0.02, 0.03, 0.03), 0.2)
	P.apply_mats(scr, {"M_screen": sm2})
	screens.append([sm2, true, Color(0.75, 0.9, 1.0), _map_texture(false)])
	_screen_set(screens[-1])
	_inter(scr, Vector3(1.3, 0.8, 0.12), Vector3(0, 0.38, 0), {"kind": "screen", "idx": screens.size() - 1, "name": "el plano digital",
			"text": "Plano oficial del nivel -640. La galería 7 termina en la frente de tronadura. Al poniente no figura nada."}, false)
	level._sign("CONTROL DE FAENA\nYACIMIENTO SANTA BÁRBARA", Vector3(5.2, 2.55, Z1 - 0.06), PI, Color(0.85, 0.85, 0.8), 70, 0.0022)
	spawn("caja_metal", Vector3(6.6, 0, 11.6), 0.2, true)
	lid_box(spawn("maleta", Vector3(6.6, 0.32, 11.6), 0.1), "maletín", ["chatarra"], 0.009, Vector2(0.2, 0.12))
	points["paneles"] = Vector3(X0 + 0.2, 1.4, 9.0)


func _screen_texture(k: int) -> ImageTexture:
	var img := Image.create(96, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.04, 0.05))
	if k == 0:
		for i in 4:                           # cuatro camaras sin senal
			var r := Rect2i(4 + (i % 2) * 46, 4 + (i / 2) * 29, 42, 26)
			img.fill_rect(r, Color(0.12, 0.16, 0.17))
			for n in 120:
				img.set_pixel(r.position.x + randi() % r.size.x, r.position.y + randi() % r.size.y, Color(0.3, 0.38, 0.4))
	else:
		for x in 92:                          # curva de flujo de aire que cae a cero
			var v := 40.0 + sin(x * 0.4) * 2.0 if x < 60 else 58.0
			img.set_pixel(2 + x, int(v), Color(1, 0.8, 0.4))
		img.fill_rect(Rect2i(62, 4, 2, 56), Color(0.6, 0.15, 0.1))
	return ImageTexture.create_from_image(img)


## Plano del nivel -640 desde la grilla real. Papel: con las labores antiguas dibujadas a lapiz.
func _map_texture(paper: bool) -> ImageTexture:
	var S := 6
	var img := Image.create(level.GW * S, level.GH * S, false, Image.FORMAT_RGB8)
	img.fill(Color(0.8, 0.77, 0.68) if paper else Color(0.02, 0.05, 0.07))
	var official := [":", ".", "R", "C", "W", "w", "D", "m"]
	for z in range(7, level.GH):
		for x in level.GW:
			var tt: String = level.t(x, z)
			if tt == "#":
				continue
			var r := Rect2i(x * S, z * S, S, S)
			if tt in official:
				img.fill_rect(r, Color(0.25, 0.22, 0.2) if paper else Color(0.35, 0.75, 0.85))
			elif paper:
				for k in S:                   # trazo a lapiz, irregular
					if (x * 7 + z * 3 + k) % 3 != 0:
						img.set_pixel(x * S + k, z * S + (k * 5 + x) % S, Color(0.35, 0.33, 0.3))
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ (23-11) utileria escaneada CC0 con sentido
var _phs_cache := {}


func _phs(id: String, pos: Vector3, rot_y := 0.0, tilt := Vector3.ZERO) -> Node3D:
	var path := "res://models/polyhaven/%s/%s_1k.gltf" % [id, id]
	if not ResourceLoader.exists(path):
		return null
	if not _phs_cache.has(id):
		_phs_cache[id] = load(path)
	var n: Node3D = (_phs_cache[id] as PackedScene).instantiate()
	add_child(n)
	n.position = pos
	n.rotation = Vector3(tilt.x, rot_y, tilt.z)
	n.set_meta("ph", id)
	return n


func _dress_sala() -> void:
	## Rework zona 1: lo que deja una cuadrilla real en una sala de cambio y mantencion (Poly Haven, CC0)
	# comedor: bolsa de basura llena junto al basurero y bidon de agua de repuesto junto al dispensador
	_phs("trashbag", Vector3(X1 - 0.72, 0, 5.82), 0.8)           # delante del basurero, fuera del meson
	_phs("plastic_bottle_gallon", Vector3(X1 - 0.3, 0, 6.62), 0.3)
	# taller: pintura en spray para marcar (se usa en la frente), caja de herramientas y bidon de aceite
	_phs("spray_paint_bottles", Vector3(X1 - 0.7, 0.9, 7.7), 2.0)
	_phs("oil_tin", Vector3(X1 - 0.55, 0, 9.1), 0.4)
	# sacos de cemento bajo el parche de shotcrete del muro oeste (alguien lo reparo y sobraron)
	for k in 3:
		_phs("cement_bag", Vector3(X0 + 0.42, 0.13 * float(k == 2), 5.1 + float(k % 2) * 0.5 + (0.25 if k == 2 else 0.0)), PI * 0.5 + rng.randf_range(-0.15, 0.15))
	_col_box(Vector3(0.6, 0.35, 1.1), Vector3(X0 + 0.42, 0.17, 5.35))
	# escoba apoyada junto a los casilleros
	# (25-11) separada del muro: la cabeza en el piso a 33 cm y el palo apoyado en el shotcrete
	lean_broom(Vector3(5.6, 0, Z0), Vector3.BACK, 0.03, false)
	# botas de goma de alguien del turno C que bajo con las de seguridad
	# (25-11) en el piso junto a la banca, no arriba del zocalo de la roca
	_phs("rubber_boots", Vector3(2.62, 0, Z0 + 1.55), 1.45)


# ------------------------------------------------------------------ D: mantenimiento y logistica
func _sector_d() -> void:
	var bx := X1 - 0.64
	var wb := spawn("banco_trabajo", Vector3(bx, 0, 8.0), PI * 0.5, true)
	workbench_open(wb, [["cable"], ["fusible"], []],
			["Llaves de distintas medidas, ordenadas.", "Fusibles cerámicos y un par de pilas.", "Brocas gastadas y un guante suelto."])
	# panel perforado en un bastidor de perfiles apernado al banco: queda por delante del relieve de la roca
	var px := bx + 0.3
	tool_board(spawn("panel_herramientas", Vector3(px, 1.05, 8.0), PI * 0.5))
	for zz in [8.0 - 0.8, 8.0 + 0.8]:
		_flat_box(Vector3(0.05, 1.1, 0.05), Vector3(px + 0.03, 0.9 + 0.55, zz), P.mats["M_steel_dark"])
		_flat_box(Vector3(X1 - px - 0.03, 0.04, 0.04), Vector3((X1 + px + 0.03) * 0.5, 1.92, zz), P.mats["M_steel_dark"])      # tirante al muro
	_flat_box(Vector3(0.05, 0.05, 1.65), Vector3(px + 0.03, 1.92, 8.0), P.mats["M_steel_dark"])
	var bt := Vector3(bx - 0.06, 0.9, 8.0)
	# (25-11 b) el maletin de herramientas se abre: cinta y un rollo de cable
	lid_box(spawn("maleta", bt + Vector3(0, 0, 0.55), PI * 0.5 + 0.08), "maletín de herramientas", ["cinta"], 0.009, Vector2(0.2, 0.12))
	level.stock_item(self, "pila", bt + Vector3(0.12, 0, 0.18), 0.7)
	spawn("engranaje", bt + Vector3(0.05, 0, -0.1), 0.4)
	spawn("bateria", bt + Vector3(-0.1, 0, -0.45), 0.2)
	spawn("silla_taller", Vector3(X1 - 1.62, 0, 7.35), -PI * 0.5 + 0.6, true)
	# cargadores y baterias contra el muro sur, con su caja de conexion
	var chg := Vector3(10.9, 0, Z1 - 0.25)
	spawn("caja_metal", chg + Vector3(0, 0, 0), 0.0, true)
	examine("cargador", chg + Vector3(0, 0.32, 0), 0.0, "Revisar el cargador",
			"Cargador de lámparas: tres celdas cargadas, una con falla. Faltan seis lámparas de casco: las del turno C.", "monitor")
	spawn("caja_conexion", Vector3(10.9, 1.25, Z1 - 0.06), 0.0)
	spawn("bateria", chg + Vector3(0.55, 0, 0.0), 0.3)
	spawn("bateria", chg + Vector3(0.68, 0, -0.05), -0.2)
	# (25-11) las muestras de roca pasaron a la mesa de geologia nueva (sample_table)
	sample_table(Vector3(6.55, 0, 7.35))
	# zona de carga: contenedores rotulados, tambor y MULA-7
	var cz := Vector3(12.6, 0, 9.0)
	var labels := ["MINERAL", "BATERÍAS", "HERRAMIENTAS", "REPUESTOS"]
	# colores de plastico ya desteñidos por el uso (antes salian saturados y limpios, de juguete)
	var cols := [Color("8E744A"), Color(0.2, 0.27, 0.32), Color("6E3a32"), Color("56666A")]
	for i in 4:
		var p := cz + Vector3(-0.9 + (i % 2) * 0.45, 0.2 * (i / 2), 0.6)
		spawn("contenedor", p, 0.0, i < 2, {"M_plastic_blue": P.paint(cols[i], 0.5)})
		level._sign(labels[i], p + Vector3(0, 0.12, 0.158), 0.0, Color(0.1, 0.1, 0.1), 40, 0.0008, false)
	spawn("tambor", cz + Vector3(1.1, 0, 0.8), 0.0, true)
	spawn("caja_madera", cz + Vector3(1.2, 0, -0.4), 0.4, true)
	spawn("caja_carton", cz + Vector3(1.2, 0.53, -0.4), 0.2)
	spawn("caja_carton", cz + Vector3(-1.1, 0, -0.6), -0.3, true)
	_dress_sala()
	points["muestras"] = Vector3(6.55, 0.85, 7.35)
	points["carga"] = cz + Vector3(0, 0.5, 0)


# ------------------------------------------------------------------ servicios: bandejas, luces, ductos, canerias
func _batch(name: String, xf: Transform3D, over := {}, key := "") -> void:
	var k := name + "|" + key
	if not bt.has(k):
		bt[k] = [[], over]
	bt[k][0].append(xf)


var trays: Array = []               # (30-11 b) [inicio, fin] del piso de cada escalerilla (cables continuos)


func _tray_x(z: float, xa: float, xb: float, y := 3.08) -> void:
	trays.append([Vector3(xa, y, z), Vector3(xb, y, z)])
	var x := xa + 0.5
	while x <= xb - 0.5 + 0.01:
		_batch("escalerilla_vacia", Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
		x += 1.0
	x = xa + 0.6
	while x < xb:
		tray_hanger(Vector3(x, y, z), PI * 0.5)
		x += 1.5


func _tray_z(x: float, za: float, zb: float, y := 3.08) -> void:
	trays.append([Vector3(x, y, za), Vector3(x, y, zb)])
	var z := za + 0.5
	while z <= zb - 0.5 + 0.01:
		_batch("escalerilla_vacia", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, y, z)))
		z += 1.0
	z = za + 0.6
	while z < zb:
		tray_hanger(Vector3(x, y, z), 0.0)
		z += 1.5


const TRAY_CABLES := [[-0.1, 0.012, "n"], [-0.07, 0.011, "n"], [-0.04, 0.009, "g"], [-0.018, 0.009, "g"], [0.004, 0.006, "n"],
		[0.02, 0.007, "r"], [0.06, 0.013, "n"]]


## (30-11 b) cables continuos en cada escalerilla registrada. En un extremo que llega a otra escalerilla los
## cables siguen dentro de ella; en un extremo libre doblan hacia abajo y entran a una caja de derivacion
## colgada bajo la bandeja (antes terminaban cortados en el aire).
func _tray_cables_all() -> void:
	var mats := {"n": obra.M["cordon"], "g": P.mats.get("M_cable_gris", obra.M["cordon"]), "r": P.flat(Color(0.42, 0.08, 0.06), 0.55)}
	for t in trays:
		var a: Vector3 = t[0]
		var c: Vector3 = t[1]
		var dir := (c - a).normalized()
		var lat := Vector3.UP.cross(dir).normalized()
		var line := []
		for e in 2:
			var p: Vector3 = a if e == 0 else c
			var outw := -dir if e == 0 else dir
			var joined := false
			for t2 in trays:
				if t2 == t:
					continue
				var a2: Vector3 = t2[0]
				var c2: Vector3 = t2[1]
				var d2 := (c2 - a2)
				var f := clampf((p - a2).dot(d2) / d2.length_squared(), 0.0, 1.0)
				if (a2 + d2 * f).distance_to(p) < 0.3 and absf(a2.y - p.y) < 0.05:
					joined = true
			var pts := []
			if joined:
				pts = [p + outw * 0.12, p]
			else:
				# bajada: los cables pasan entre peldanos y entran por arriba a la caja
				var bp := p - outw * 0.16
				on_wall_box(bp + Vector3(0, -0.075, 0))
				pts = [bp + Vector3(0, -0.1, 0), bp + Vector3(0, -0.035, 0) - outw * 0.02, bp - outw * 0.12]
			if e == 0:
				line.append_array(pts)
			else:
				pts.reverse()
				line.append_array(pts)
		var ordered := line
		var specs := []
		for sp in TRAY_CABLES:
			specs.append([sp[0], sp[1], mats[sp[2]]])
		obra.tray_cables(ordered, lat, specs, a.x + a.z)


## (30-11 b) oclusores: cada muro (caja de colision vertical) y cada losa de piso de la zona 1 tapa lo que hay
## detras (otras salas, el nivel -640 abajo). Los cielos no: la boveda queda por encima de su caja.
func _add_occluders() -> void:
	var n := 0
	for cs in body.get_children():
		if not (cs is CollisionShape3D) or not ((cs as CollisionShape3D).shape is BoxShape3D):
			continue
		var sz: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
		var c: Vector3 = (cs as CollisionShape3D).position
		var thin := minf(sz.x, minf(sz.y, sz.z))
		var wall := sz.y >= 2.0 and thin <= 0.45 and maxf(sz.x, sz.z) >= 1.5
		var slab := sz.y <= 0.45 and c.y < 0.0 and sz.x >= 1.5 and sz.z >= 1.5
		if not (wall or slab):
			continue
		var oc := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = sz - Vector3.ONE * 0.04
		oc.occluder = bo
		oc.transform = (cs as CollisionShape3D).transform
		add_child(oc)
		n += 1
	print("PRUEBA oclusores zona 1: ", n)


func on_wall_box(p: Vector3) -> void:
	var bx: Node3D = obra.on_wall("caja_paso_grande", p, Vector3.DOWN)
	var _u = bx


## (30-11) trapecio bajo la escalerilla (perfil canal 41 x 41 y dos varillas roscadas) que sube hasta la roca:
## las varillas del modelo miden 0,5 m y se completan con un tramo hasta el cielo real (boveda)
func tray_hanger(p: Vector3, rot_y: float) -> void:
	var o := p - Vector3(0, 0.021, 0)
	_batch("colgador", Transform3D(Basis(Vector3.UP, rot_y), o))
	var top: float = obra.ceil_at(p.x, p.z) if obra != null else CH
	if top < 0.0:
		top = CH
	for s in [-0.19, 0.19]:
		var rp := o + Basis(Vector3.UP, rot_y) * Vector3(s, 0, 0)
		if top - rp.y > 0.5:
			obra.tube([rp + Vector3(0, 0.49, 0), Vector3(rp.x, top + 0.03, rp.z)], 0.0048, obra.M["varilla"], 6, false)


func _dead_fixture(kind: String, pos: Vector3) -> void:
	## luminaria quemada: el cuerpo esta, el tubo/ampolleta apagado y sucio
	var n := spawn(kind, pos, 0.0)
	fixtures.append([kind, n, pos])
	P.apply_mats(n, {"M_light_cool": P.flat(Color(0.2, 0.2, 0.19), 0.4), "M_light_warm": P.flat(Color(0.22, 0.2, 0.17), 0.4)})


func _fixture(kind: String, pos: Vector3, col: Color, energy: float, rng_m: float, shadow := false) -> void:
	## Luminaria completa colgando bajo la bandeja (y), con la fuente real de luz.
	var n := spawn(kind, pos, 0.0)
	fixtures.append([kind, n, pos])
	# (30-11) la fuente esta dentro del difusor: el cuerpo de la luminaria no proyecta su silueta en la boveda
	var gis: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		gis.append(n)                  # la raiz del modelo tambien es una malla
	for gi: GeometryInstance3D in gis:
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "luz_lineal":
		var sl := SpotLight3D.new()
		sl.light_color = col
		sl.light_energy = energy
		sl.spot_range = rng_m
		sl.spot_angle = 70.0
		sl.spot_attenuation = 0.9
		sl.shadow_enabled = shadow
		sl.rotation.x = -PI * 0.5
		sl.position = pos + Vector3(0, -0.06, 0)
		add_child(sl)
		lights.append([sl, energy])
		sl.distance_fade_enabled = true
		sl.distance_fade_begin = 22.0
		sl.distance_fade_shadow = 14.0
		var fill := OmniLight3D.new()
		fill.light_color = col
		fill.light_energy = energy * 0.11          # (30-11) el difusor opal tambien ilumina la boveda
		fill.omni_range = rng_m * 0.7
		fill.position = pos + Vector3(0, -0.3, 0)
		add_child(fill)
		lights.append([fill, energy * 0.05])
	else:
		var ol := OmniLight3D.new()
		ol.light_color = col
		ol.light_energy = energy
		ol.omni_range = rng_m
		ol.omni_attenuation = 1.3
		ol.shadow_enabled = shadow
		ol.position = pos + Vector3(0, -0.15, 0)
		add_child(ol)
		lights.append([ol, energy])
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 22.0
		ol.distance_fade_shadow = 14.0
	if kind == "luz_tortuga":
		P.apply_mats(n, {"M_light_warm": P.flat(col, 0.3, 3.0)})


func _pipe_run(a: Vector3, b: Vector3, mat: Material, clamps := true, clamp_rot := 0.0) -> void:
	## Tramo recto de caneria (eje x, z o y) armado con modulos de 1 m escalados, con abrazaderas.
	var d := b - a
	var L := d.length()
	var basis := Basis.IDENTITY
	if absf(d.z) > 0.01:
		basis = Basis(Vector3.UP, PI * 0.5 * signf(-d.z))
	elif absf(d.y) > 0.01:
		basis = Basis(Vector3.BACK, PI * 0.5 * signf(d.y))
	elif d.x < 0:
		basis = Basis(Vector3.UP, PI)
	var n: int = maxi(1, int(round(L / 1.5)))
	for i in n:
		var seg_len := L / n
		var c := a + d.normalized() * (seg_len * (i + 0.5))
		_batch("tubo", Transform3D(basis * Basis.from_scale(Vector3(seg_len, 1, 1)), c), {"M_steel": mat}, str(mat.get_instance_id()))
		if clamps and absf(d.y) < 0.01:
			_batch("abrazadera", Transform3D(Basis(Vector3.UP, clamp_rot), a + d.normalized() * (seg_len * i + 0.1)))


func _services() -> void:
	# dos bandejas longitudinales y una transversal; el tablero electrico las alimenta por el muro oeste
	_tray_x(4.0, X0 + 0.2, 14.6)
	_tray_x(9.6, X0 + 0.2, 14.6)
	_tray_z(9.0, 4.15, 9.45)
	# (30-11) el alimentador y los circuitos al TD-1 los arma obra_zona1.gd (paquete de EMT con curvas)
	# luminarias: comedor calido (~3000 K), control y taller neutro (~4000 K), casilleros suave
	var warm := Color(1.0, 0.78, 0.55)
	var neutral := Color(0.98, 0.95, 0.88)
	# (23-11) rework zona 1: luz dura y desigual (referencias Outlast). Dos luminarias quemadas dejan el centro
	# de la sala en penumbra; las encendidas proyectan sombra y el relleno ya no aplana todo.
	_fixture("luz_tortuga", Vector3(11.2, 2.9, 4.0), warm, 1.6, 6.0, true)
	_fixture("luz_tortuga", Vector3(13.9, 2.9, 4.0), warm, 1.1, 5.5, false)
	_fixture("luz_lineal", Vector3(4.2, 2.62, 4.0), neutral, 1.5, 6.0, true)
	_dead_fixture("luz_tortuga", Vector3(7.2, 2.9, 4.0))
	_fixture("luz_lineal", Vector3(3.9, 2.62, 9.6), neutral, 2.2, 7.0, true)
	_dead_fixture("luz_lineal", Vector3(6.9, 2.62, 9.6))
	_fixture("luz_lineal", Vector3(11.3, 2.62, 9.6), neutral, 2.2, 7.0, true)
	_fixture("luz_lineal", Vector3(14.1, 2.62, 9.6), neutral, 1.6, 6.5, false)
	# ducto de ventilacion: entra por el muro sur sobre la salida, recorre el muro este y luego el norte
	_duct_run(Vector3(15.3, 2.9, Z1), Vector3(15.3, 2.9, 2.6))
	_duct_run(Vector3(15.3, 2.9, 2.6), Vector3(3.0, 2.9, 2.6))
	for x in [12.5, 8.6, 4.4]:
		spawn("rejilla", Vector3(x, 2.67, 2.6), 0.0).rotation.x = -PI * 0.5
	# caneria de agua (azul) y aire comprimido (amarillo): vienen del pique por el corredor y llegan a equipos
	var wy := 2.45
	var ay := 2.7
	_pipe_run(Vector3(12.9, wy, Z1 - 0.12), Vector3(10.3, wy, Z1 - 0.12), M["pipe_water"])
	_pipe_run(Vector3(12.9, ay, Z1 - 0.24), Vector3(10.0, ay, Z1 - 0.24), M["pipe_air"])
	for pz in [Z1 - 0.12, Z1 - 0.24]:
		_wall_plate(Vector3(12.95, wy if pz > Z1 - 0.2 else ay, pz), Vector3.LEFT)
	_pipe_run(Vector3(10.3, wy, Z1 - 0.12), Vector3(10.3, 1.25, Z1 - 0.12), M["pipe_water"], false)
	_pipe_run(Vector3(10.0, ay, Z1 - 0.24), Vector3(10.0, 1.6, Z1 - 0.24), M["pipe_air"], false)
	spawn("valvula", Vector3(10.3, 1.15, Z1 - 0.12), 0.0).rotation = Vector3(0, 0, PI * 0.5)
	spawn("manometro", Vector3(10.0, 1.45, Z1 - 0.24), 0.0)
	spawn("valvula", Vector3(10.0, 1.35, Z1 - 0.24), 0.0)
	level._sign("AGUA  →", Vector3(12.15, wy, Z1 - 0.18), PI, Color(0.85, 0.9, 1.0), 40, 0.0016)
	level._sign("AIRE COMPRIMIDO  →", Vector3(12.15, ay, Z1 - 0.3), PI, Color(0.1, 0.1, 0.1), 40, 0.0016)
	# manguera enrollada de la toma de agua (sobre el desague de la pared)
	level._cable(Vector3(10.3, 0.95, Z1 - 0.2), Vector3(10.6, 0.1, Z1 - 0.5))


func _wall_plate(pos: Vector3, normal: Vector3) -> void:
	## pasamuro: plancha con pernos donde la caneria entra o sale del muro
	var sz := Vector3(0.04, 0.26, 0.26) if absf(normal.x) > 0.5 else Vector3(0.26, 0.26, 0.04)
	_flat_box(sz, pos, P.mats["M_steel_dark"])


func _conduit(pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.018
		cm.height = d.length()
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = P.mats["M_galv"]
		add_child(mi)
		mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) * 0.5)


func _duct_run(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	var rot := 0.0 if absf(d.x) > 0.01 else PI * 0.5
	var n := int(ceil(L))
	for i in n:
		var c := a + d.normalized() * (L / n * (i + 0.5))
		_batch("ducto", Transform3D(Basis(Vector3.UP, rot) * Basis.from_scale(Vector3(L / n, 1, 1)), c))
	# union en el extremo
	var u := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.21
	sm.height = 0.42
	u.mesh = sm
	u.material_override = P.mats["M_galv"]
	u.position = b
	add_child(u)


# ------------------------------------------------------------------ salida, compuerta y pique
func _exit_and_pique() -> void:
	var cx := (EXIT_A + EXIT_B) * 0.5
	# corredor de salida (hormigon proyectado con malla, roca vista hacia el pique)
	_wall(Vector2(EXIT_A, Z1), Vector2(EXIT_A, 15.6), Vector3.RIGHT, "shot", CH, 1.2)
	_wall(Vector2(EXIT_B, Z1), Vector2(EXIT_B, 15.6), Vector3.LEFT, "shot", CH, 1.2)
	_quad_mesh(Vector3(EXIT_A, CH, Z1), Vector3(EXIT_B - EXIT_A, 0, 0), Vector3(0, 0, 3.6), 6, 8, M["shot"], 0.05, Vector3.DOWN)
	_col_box(Vector3(3, 0.3, 4), Vector3(cx, CH + 0.15, 13.8))
	var cf := PlaneMesh.new()
	cf.size = Vector2(EXIT_B - EXIT_A, 3.6)
	var cfm := MeshInstance3D.new()
	cfm.mesh = cf
	cfm.material_override = level.mats["concrete"]
	cfm.position = Vector3(cx, 0.0, 13.8)
	add_child(cfm)
	_col_box(Vector3(3, 0.4, 4), Vector3(cx, -0.2, 13.8))
	# compuerta: marco fijo + hoja que sube; colision en la hoja
	var g := spawn("compuerta", Vector3(cx, 0, GATE_Z), 0.0)
	g.scale = Vector3((EXIT_B - EXIT_A) / 3.1, 1.0, 1.0)
	gate_leaf = P.part(g, "hoja")
	gate_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(EXIT_B - EXIT_A, 2.9, 0.14)
	cs.shape = bs
	cs.position = Vector3(0, 1.45, 0)
	gate_body.add_child(cs)
	add_child(gate_body)
	gate_body.position = Vector3(cx, 0, GATE_Z)
	level._sign("SALIDA A GALERÍAS  ·  PIQUE PRINCIPAL", Vector3(cx, 3.15, Z1 - 0.02), PI, Color("C99B50"), 60, 0.0022)
	# luz de transicion y baliza funcional sobre la salida (solo gira con la compuerta en movimiento o abierta)
	_fixture("luz_tortuga", Vector3(cx, 2.85, Z1 - 0.5), Color(0.98, 0.85, 0.65), 1.2, 5.0, false)
	beacon_node = spawn("baliza", Vector3(cx + 1.0, 2.95, Z1 - 0.16), 0.0, false, {"M_lamp_red": M["amber"]})
	beacon_light = SpotLight3D.new()
	beacon_light.light_color = Color(1.0, 0.6, 0.15)
	beacon_light.light_energy = 0.0
	beacon_light.spot_range = 8.0
	beacon_light.spot_angle = 25.0
	beacon_light.position = Vector3(0, 0.1, 0)
	beacon_node.add_child(beacon_light)
	# sala del pique: roca vista y hormigon, escotilla con escalera
	var z0 := 15.6
	var z1 := 21.0
	var xa := 11.6
	var xb := 18.4
	_wall(Vector2(xa, z0), Vector2(EXIT_A, z0), Vector3.BACK, "rock", 4.0)
	_wall(Vector2(EXIT_B, z0), Vector2(xb, z0), Vector3.BACK, "rock", 4.0)
	_wall(Vector2(xb, z0), Vector2(xb, z1), Vector3.LEFT, "rock", 4.0)
	_wall(Vector2(xa, z1), Vector2(xb, z1), Vector3.FORWARD, "rock", 4.0)
	_wall(Vector2(xa, z0), Vector2(xa, z1), Vector3.RIGHT, "rock", 4.0)
	_flat_box(Vector3(EXIT_B - EXIT_A, 0.6, 0.3), Vector3(cx, 3.7, z0), M["shot"])
	_quad_mesh(Vector3(xa, 4.0, z0), Vector3(xb - xa, 0, 0), Vector3(0, 0, z1 - z0), 14, 10, M["rock"], 0.2, Vector3.DOWN)
	_col_box(Vector3(xb - xa + 1, 0.3, z1 - z0 + 1), Vector3((xa + xb) * 0.5, 4.15, (z0 + z1) * 0.5))
	# piso de hormigon alrededor de la boca del pique (la jaula 1 espera en el nivel; pedido 16-11: se baja en
	# la jaula y no por escalera). Boca: x 13.4..16.6, z 18.1..21.0 (contra el muro sur)
	var sx0 := 13.4
	var sx1 := 16.6
	var sz0 := 18.1
	for r in [[xa, xb, z0, sz0], [xa, sx0, sz0, z1], [sx1, xb, sz0, z1]]:
		var pf := PlaneMesh.new()
		pf.size = Vector2(r[1] - r[0], r[3] - r[2])
		var pfm := MeshInstance3D.new()
		pfm.mesh = pf
		pfm.material_override = level.mats["concrete"]
		pfm.position = Vector3((r[0] + r[1]) * 0.5, 0.0, (r[2] + r[3]) * 0.5)
		add_child(pfm)
		_col_box(Vector3(r[1] - r[0], 0.4, r[3] - r[2]), Vector3((r[0] + r[1]) * 0.5, -0.2, (r[2] + r[3]) * 0.5))
	_top_shaft(sx0, sx1, sz0, z1)
	_fixture("luz_tortuga", Vector3(15.0, 3.6, 17.0), Color(1.0, 0.82, 0.6), 1.1, 6.0, true)
	_conduit([Vector3(15.0, 3.75, 17.0), Vector3(15.0, 3.95, 17.0), Vector3(15.0, 3.95, z0 + 0.1)])
	# las canerias suben desde el nivel -640 por un ducto de servicio junto al pique y cruzan el muro hacia la base
	for pr in [[11.85, 2.45, M["pipe_water"]], [12.1, 2.7, M["pipe_air"]]]:
		var px: float = pr[0]
		var py: float = pr[1]
		_flat_box(Vector3(0.3, 0.03, 0.3), Vector3(px, 0.015, 20.5), P.mats["M_steel_dark"])
		_pipe_run(Vector3(px, 0.02, 20.5), Vector3(px, py, 20.5), pr[2], false)
		_pipe_run(Vector3(px, py, 20.5), Vector3(px, py, z0 + 0.05), pr[2], true, -PI * 0.5)
		_wall_plate(Vector3(px, py, z0 + 0.02), Vector3.BACK)
	level._sign("JAULA 1  ·  BAJADA AL NIVEL -640", Vector3(15.0, 3.6, 20.97), PI, Color("C99B50"), 64, 0.0012, true, "none")
	spawn("tambor", Vector3(17.6, 0, 16.3), 0.0, true)
	spawn("caja_madera", Vector3(17.75, 0, 20.35), 0.3, true)
	spawn("tablon_a", Vector3(17.75, 0.0, 18.4), PI * 0.5 + 0.05)
	spawn("tablon_b", Vector3(17.5, 0.05, 18.5), PI * 0.5 - 0.06)


const Jaula = preload("res://game/jaula.gd")
var top_cage: Node3D
var top_gate: Node3D


## Pique de la estacion de arriba: revestimiento de hormigon hacia abajo con anillos de vigas, guias hasta el
## techo (donde entra el cable a la polea), barandas a los costados, reja al frente y la jaula esperando abierta.
func _top_shaft(x0: float, x1: float, z0: float, z1: float) -> void:
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var wx := x1 - x0
	var wz := z1 - z0
	var conc: Material = level.mats["concrete"]
	var steel: Material = P.mats["M_steel_dark"]
	var paint: Material = P.paint(Color(0.62, 0.42, 0.1), 0.6, 1.4)
	var T := 0.25
	var bot := -22.0
	var my := bot * 0.5
	# (25-11) el revestimiento termina 1 cm bajo el piso: su tapa quedaba en el mismo plano que el piso y parpadeaba
	Jaula.box(self, Vector3(T, -bot - 0.01, wz + 2 * T), Vector3(x0 - T * 0.5, my - 0.005, cz), conc)
	Jaula.box(self, Vector3(T, -bot - 0.01, wz + 2 * T), Vector3(x1 + T * 0.5, my - 0.005, cz), conc)
	Jaula.box(self, Vector3(wx, -bot - 0.01, T), Vector3(cx, my - 0.005, z0 - T * 0.5), conc)
	Jaula.box(self, Vector3(wx, -bot - 0.01, T), Vector3(cx, my - 0.005, z1 + T * 0.5), conc)
	Jaula.box(self, Vector3(wx, 0.2, wz), Vector3(cx, bot, cz), steel)
	# borde del pozo con franja amarilla
	Jaula.box(self, Vector3(wx, 0.012, 0.1), Vector3(cx, 0.006, z0 - 0.05), P.paint(Color(0.85, 0.62, 0.08), 0.6, 1.0))
	# anillos de vigas cada 3 m y guias
	var y := -1.6
	while y > bot + 0.5:
		for e in [[Vector3(wx, 0.164, 0.1), Vector3(cx, y, z0 + 0.05)], [Vector3(wx, 0.164, 0.1), Vector3(cx, y, z1 - 0.05)],
				[Vector3(0.1, 0.16, wz), Vector3(x0 + 0.05, y, cz)], [Vector3(0.1, 0.16, wz), Vector3(x1 - 0.05, y, cz)]]:
			Jaula.box(self, e[0], e[1], steel)
		for sx in [-1.0, 1.0]:
			Jaula.box(self, Vector3(0.12, 0.12, 0.3), Vector3(cx + sx * (Jaula.GX + 0.12), y, cz), steel)
		y -= 3.0
	for sx in [-1.0, 1.0]:
		Jaula.box(self, Vector3(0.1, 4.0 - bot, 0.14), Vector3(cx + sx * (Jaula.GX + 0.05), (4.0 + bot) * 0.5, cz), steel)
		for yy in [1.0, 3.0]:
			Jaula.box(self, Vector3(0.14, 0.1, 0.1), Vector3(cx + sx * (Jaula.GX + 0.15), yy, cz), steel)
	# vigas del techo y la caja de la polea por donde entra el cable
	for dz in [-0.5, 0.5]:
		Jaula.box(self, Vector3(wx + 0.6, 0.22, 0.14), Vector3(cx, 3.86, cz + dz), steel)
	Jaula.box(self, Vector3(0.7, 0.18, 0.7), Vector3(cx, 3.84, cz), P.mats["M_steel"])
	# barandas este y oeste
	var malla := Jaula.malla_mat()
	for sx in [-1.0, 1.0]:
		var fx: float = cx + sx * (wx * 0.5 + 0.05)
		for pz in [z0, cz, z1 - 0.1]:
			Jaula.box(self, Vector3(0.07, 2.2, 0.07), Vector3(fx, 1.1, pz), paint)
		for yy in [0.2, 1.1, 2.2]:
			Jaula.box(self, Vector3(0.05, 0.06, wz), Vector3(fx, yy, cz), paint)
		Jaula.mesh_panel(self, Vector3(fx, 0.2, z0), Vector3(0, 0, wz - 0.1), Vector3(0, 2.0, 0), malla)
		_col_box(Vector3(0.12, 3.0, wz), Vector3(fx, 1.5, cz))
	# reja del frente (mira al norte, por donde se llega) y la jaula esperando con la puerta norte abierta
	top_gate = Jaula.landing_gate(self, wx - 0.1, paint, P.mats["M_galv"], P.mats["M_plastic_red"])
	top_gate.position = Vector3(cx, 0.0, z0 - 0.06)
	top_gate.rotation.y = PI
	Jaula.gate_move(top_gate, true, 0.01)
	# planchas de acero del brocal: cubren el espacio entre el borde del pozo y la jaula (antes se veia un hueco
	# de medio metro hacia el pique); la jaula pasa justo por dentro, con 4 cm de holgura
	var plate: Material = P.pipe_paint(Color(0.42, 0.42, 0.4), true, 1.4)
	var gxw: float = wx * 0.5 - (Jaula.W2 + 0.04)
	var gzw: float = wz * 0.5 - (Jaula.D2 + 0.04)
	for sx in [-1.0, 1.0]:
		Jaula.box(self, Vector3(gxw, 0.02, wz), Vector3(cx + sx * (Jaula.W2 + 0.04 + gxw * 0.5), -0.006, cz), plate)
		_col_box(Vector3(gxw, 0.3, wz), Vector3(cx + sx * (Jaula.W2 + 0.04 + gxw * 0.5), -0.16, cz))
	for sz in [-1.0, 1.0]:
		Jaula.box(self, Vector3((Jaula.W2 + 0.04) * 2.0, 0.02, gzw), Vector3(cx, -0.006, cz + sz * (Jaula.D2 + 0.04 + gzw * 0.5)), plate)
		_col_box(Vector3((Jaula.W2 + 0.04) * 2.0, 0.3, gzw), Vector3(cx, -0.16, cz + sz * (Jaula.D2 + 0.04 + gzw * 0.5)))
	# borde amarillo donde termina la plancha y empieza la jaula (lado de entrada)
	Jaula.box(self, Vector3((Jaula.W2 + 0.04) * 2.0, 0.006, 0.06), Vector3(cx, 0.007, cz - Jaula.D2 - 0.07), P.paint(Color(0.85, 0.62, 0.08), 0.6, 1.0))
	var j = Jaula.new()
	add_child(j)
	j.position = Vector3(cx, -0.06, cz)
	j.rope_top = 3.9
	j.tail_y = bot + 1.0
	j.build(P, paint, P.flat(Color(1.0, 0.62, 0.25), 0.3, 2.2))
	j.door_now(-1, true)
	top_cage = j
	# botonera de la jaula: se toca el timbre y se baja
	level._inter(Vector3(cx - Jaula.W2 + 0.2, 0.9, cz - 0.35), Vector3(0.4, 0.7, 0.5), {"kind": "descend", "name": "jaula",
			"label": "Tocar el timbre y bajar al nivel -640"}, false)


func gate_open(world) -> void:
	world.play3d("puerta", gate_leaf.global_position + Vector3(0, 1.5, 0), 0.0)
	beacon_on = true
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(gate_leaf, "position:y", 2.75, 3.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(gate_body, "position:y", 2.75, 3.8).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------ sonido ambiente
func _emitter(stream_name: String, pos: Vector3, db: float, max_d: float, pitch := 1.0) -> AudioStreamPlayer3D:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % stream_name)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.max_distance = max_d
	p.unit_size = 2.5
	p.pitch_scale = pitch
	p.bus = "SFX"
	p.position = pos
	p.autoplay = true
	add_child(p)
	return p


func _sounds() -> void:
	for x in [12.5, 8.6, 4.4]:
		_emitter("amb_vent", Vector3(x, 2.8, 2.6), -20.0, 14.0, 0.9 + x * 0.01)
	# aire acondicionado viejo (sonido del usuario): sale por las rejillas del ducto, sutil
	_emitter("amb_ac", Vector3(8.6, 2.75, 2.6), -21.0, 16.0)
	_emitter("amb_ac", Vector3(4.4, 2.75, 2.6), -25.0, 12.0, 0.97)
	fridge_snd = _emitter("amb_fridge", Vector3(X1 - 0.4, 0.3, Z0 + 0.5), -12.0, 9.0)
	fridge_t = 6.0
	_emitter("amb_panel", Vector3(X0 + 0.3, 1.6, 10.9), -18.0, 6.0)
	# (18-11) sin microondas ni radio de fondo: eran zumbido y estatica sintetizados y sonaban "a radio" en toda
	# la sala; un microondas apagado no suena y la radio solo hace ruido cuando se usa
	_emitter("amb_vent", Vector3(15.0, 1.0, 19.5), -16.0, 10.0, 0.6)     # corriente que sube por el pique


func _process(d: float) -> void:
	# refrigerador: compresor que arranca y se detiene
	fridge_t -= d
	if fridge_t <= 0.0:
		fridge_snd.stream_paused = not fridge_snd.stream_paused
		fridge_t = rng.randf_range(14.0, 26.0) if not fridge_snd.stream_paused else rng.randf_range(8.0, 16.0)
	micro_t += d
	var clock: Label3D = reloj
	if clock != null:
		clock.visible = fmod(micro_t, 1.0) < 0.6
	if beacon_on and beacon_node != null:
		beacon_node.rotation.y += d * 6.0
		beacon_light.light_energy = 3.0
		beacon_light.rotation.x = -0.6
	if ribbon != null:                     # cinta atada a la rejilla: el aire la agita
		ribbon.rotation.x = 0.35 + sin(micro_t * 9.0) * 0.18 + sin(micro_t * 23.0) * 0.06
	if clock_m != null:                    # reloj de pared que sigue andando (05:40 + tiempo de juego)
		var mins := 211.0 + micro_t / 60.0      # el jefe llega 03:31
		clock_m.rotation.z = -TAU * fmod(mins, 60.0) / 60.0
		clock_h.rotation.z = -TAU * fmod(mins / 60.0, 12.0) / 12.0
	_events(d)


# ------------------------------------------------------------------ robots
func _robots() -> void:
	var Robot = load("res://game/robot.gd")
	for info in [["capataz", "CAPATAZ U-1", Vector3(4.4, 0, 8.6), -PI * 0.5 + 0.3, Color(0.85, 0.55, 0.1), 0.8, ["paneles"]],
			# TOPO-3 hace de guardia de la compuerta: dentro del corredor de salida, pegado a la pared (EXIT_A), a medio
			# metro de la hoja, de cara a la sala; deja ~1,5 m de paso libre hacia la compuerta (mas cerca del muro,
			# el brazo lo tocaba: lo detecta --colisiones)
			["topo", "TOPO-3", Vector3(EXIT_A + 0.8, 0, GATE_Z - 0.9), PI + 0.2, Color(0.75, 0.6, 0.12), 1.25, ["muestras"]],
			["mula", "MULA-7", Vector3(8.3, 0, 9.3), PI, Color(0.5, 0.52, 0.5), 0.6, ["carga"]]]:
		var r = Robot.new()
		add_child(r)
		r.position = info[2]
		r.rotation.y = info[3]
		r.setup(level, info[1], info[4], info[5])
		var look: Array = []
		for k in info[6]:
			look.append(points[k])
		r.look_points = look
		r.base = self
		var sb: StaticBody3D = level._inter(info[2], Vector3(0.9, 1.9, 0.9), {"kind": "talk", "who": info[0], "name": info[1]}, true)
		sb.set_meta("robot", r)
		r.talk_body = sb
		robots[info[0]] = r
	_box_job(robots["mula"])


## MULA-7 ordena cuatro cajas: de una tarima al medio de la sala a otra en la esquina bajo el cartel
## CONTROL DE FAENA (pedido de Bugs.docx 2026-11-13). Las dos filas de la esquina quedan apiladas.
func _box_job(r) -> void:
	var src := Vector3(8.3, 0, 7.7)
	var dst := Vector3(4.9, 0, 11.42)
	var top := _pallet(src) + 0.002
	var top2 := _pallet(dst) + 0.002
	for c in [src, dst]:            # tarima + pila: mueble (el control de fusiones no la cuenta como muro)
		_col_box(Vector3(1.2, 0.75, 0.8), c + Vector3(0, 0.375, 0))
		body.get_child(body.get_child_count() - 1).set_meta("solid_of", "tarima")
	# origen: dos filas algo desordenadas (la de adelante, +z, se toma primero)
	var start := [[Vector3(-0.23, top, 0.17), 0.06], [Vector3(0.235, top, 0.18), -0.08], [Vector3(-0.22, top, -0.17), -0.04], [Vector3(0.24, top, -0.16), 0.09]]
	var goal := [Vector3(-0.24, top2, 0), Vector3(0.24, top2, 0), Vector3(-0.24, top2 + 0.28, 0), Vector3(0.24, top2 + 0.28, 0)]
	for i in 4:
		var b := spawn("caja_carton", src + (start[i][0] as Vector3), float(start[i][1]))
		r.job.append([b, Vector3(0, 0, 1), Transform3D(Basis.IDENTITY, dst + (goal[i] as Vector3)), Vector3(0, 0, -1)])
	r.waypoints = [Vector3(6.7, 0, 9.75)]
	r.idle_spot = Vector3(6.1, 0, 10.55)
	r.idle_yaw = PI


func _pallet(c: Vector3) -> float:
	## tarima de madera 1,2 x 0,8: tres largueros con tacos y siete tablas; devuelve la altura de la cubierta
	var wood: Material = P.mats["M_wood_old"]
	for z in [-0.35, 0.0, 0.35]:
		_flat_box(Vector3(1.2, 0.1, 0.1), c + Vector3(0, 0.05, z), wood)
	for k in 7:
		_flat_box(Vector3(0.1, 0.022, 0.8), c + Vector3(-0.55 + k * (1.1 / 6.0), 0.111, 0), wood)
	return 0.122


# ------------------------------------------------------------------ detalles sutiles
func _decal(tex: String, pos: Vector3, size: Vector3, rot := Vector3.ZERO, alpha := 1.0, tint := Color(1, 1, 1)) -> Decal:
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/%s.png" % tex)
	dc.size = size
	dc.position = pos
	dc.rotation = rot
	dc.albedo_mix = alpha
	dc.modulate = tint
	dc.upper_fade = 0.1
	dc.lower_fade = 0.1
	add_child(dc)
	return dc


func _bits(mat: Material, center: Vector3, spread: Vector2, count: int, sz: float) -> void:
	## migas, virutas, polvo de roca: multimalla de piezas minusculas sobre una superficie
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = count
	for i in count:
		var p := center + Vector3(rng.randf_range(-spread.x, spread.x), 0, rng.randf_range(-spread.y, spread.y))
		var k := rng.randf_range(0.5, 1.4) * sz
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(k, k * 0.6, k * 1.2)), p + Vector3(0, k * 0.3, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## (23-11) esquirlas de roca de verdad (piedra_0..3 de props_r04: icosfera quebrada) en vez de cubitos.
## Una multimalla por forma; tamano y giro al azar. 'band' = franja (x0, x1, z0, z1) donde caen.
func rocks(band: Vector4, count: int, k := 1.0) -> void:
	for f in 4:
		var src = P.lib.get("piedra_%d" % f)
		if src == null:
			return
		var mesh: Mesh = null
		for mi in (src as Node).find_children("*", "MeshInstance3D", true, false) + ([src] if src is MeshInstance3D else []):
			mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var n := count / 4
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = n
		for i in n:
			var p := Vector3(rng.randf_range(band.x, band.y), 0.0, rng.randf_range(band.z, band.w))
			var s := rng.randf_range(0.35, 1.15) * k
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = P.mats["M_rock"]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## basura suelta con sentido (props_r04 basura()): papel, cordon, lata, amarras, tuerca
func litter(name: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	if not P.has(name):
		return null
	var n := spawn(name, pos + Vector3(0, 0.002, 0), rot_y)      # (25-11) 2 mm sobre el piso: plano con el piso parpadeaba
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## [material, malla] de particula suave (polvo, vapor) con textura circular difuminada
func soft_particle_mat(col: Color, size: float) -> Array:
	# perfil gaussiano (no lineal): la mota no tiene borde y de lejos no queda como un pixel cuadrado.
	# Las motas muy chicas se dibujan algo mas grandes y mas transparentes: misma cantidad de "polvo" en
	# pantalla, pero se leen como puntos suaves y no como cubitos (pedido 18-11)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	for k in [[0.25, 0.78], [0.5, 0.32], [0.75, 0.07]]:
		g.add_point(k[0], Color(1, 1, 1, k[1]))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var grow := 1.0
	if size < 0.03:
		# (19-11) sin agrandarlas: al doble de tamano, con la lampara encima, se leian como bolas blancas
		grow = 1.2
		col.a *= 0.6
	var m := StandardMaterial3D.new()
	m.albedo_texture = gt
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	# no se dibujan pegadas a la camara (una mota a 5 cm del ojo era un manchon) ni cortadas contra el muro
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.15
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.2      # a menos de ~2 m de la camara una mota se veia como una bola blanca
	m.distance_fade_max_distance = 2.6
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * grow
	q.material = m
	return [m, q]


func _steam(parent: Node3D, pos: Vector3, scale_k := 1.0) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.0))
	cr.add_point(0.15, Color(1, 1, 1, 0.22))
	cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	pm.color_ramp = ct
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = soft_particle_mat(Color(0.85, 0.83, 0.8, 0.22), 0.3 * scale_k)[1]     # vapor tenue (opaco parecia bolas fantasma)
	p.amount = 14
	p.lifetime = 2.6
	p.position = pos
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _details() -> void:
	var table := Vector3(12.2, 0.752, 4.2)
	# mesa del comedor: rayada, con anillos de cafe; migas; un chicle pegado por debajo
	_decal("decal_rayas", table, Vector3(1.75, 0.05, 0.75), Vector3.ZERO, 0.45)
	_decal("decal_cafe", table + Vector3(-0.3, 0, -0.1), Vector3(0.36, 0.05, 0.36), Vector3(0, 0.7, 0), 0.8)
	_decal("decal_cafe", table + Vector3(0.45, 0, 0.2), Vector3(0.3, 0.05, 0.3), Vector3(0, 2.1, 0), 0.6)
	var crumb := P.flat(Color(0.62, 0.45, 0.25), 0.9)
	_bits(crumb, table + Vector3(0.1, 0.0, -0.05), Vector2(0.25, 0.15), 26, 0.006)
	# (23-11) en el piso ya no hay "cereales": restos de verdad con su razon de estar
	litter("lata_aplastada", Vector3(12.9, 0.0, 5.05), 0.7)         # escondida bajo la banca del comedor
	litter("papel_bola", Vector3(X1 - 0.95, 0.0, 5.55), 1.0)       # no le apuntaron al basurero
	litter("papel_hoja", Vector3(11.6, 0.0, 3.6), 2.2)
	litter("cordon", Vector3(4.3, 0.0, 3.3), 0.4)                  # cordon de bota junto a la banca de casilleros
	litter("lata", Vector3(12.48, 0.752, 4.18), 0.0)                # una lata de cerveza en la mesa (prohibido en faena); (25-11 b) antes caia dentro del termo
	var gum := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.013
	gs.height = 0.012
	gum.mesh = gs
	gum.material_override = P.flat(Color(0.72, 0.42, 0.5), 0.35)
	gum.position = table + Vector3(0.62, -0.03, 0.27)
	add_child(gum)
	var gum2 := gum.duplicate() as MeshInstance3D
	gum2.position = Vector3(4.6, 0.425, 3.6)
	gum2.material_override = P.flat(Color(0.55, 0.56, 0.5), 0.5)
	add_child(gum2)
	# meson: anillo de cafe junto al hervidor; banco de trabajo: aceite y rayones; virutas en el piso
	_decal("decal_cafe", Vector3(X1 - 0.35, 0.902, 4.0), Vector3(0.25, 0.05, 0.25), Vector3.ZERO, 0.6)
	_decal("decal_aceite", Vector3(X1 - 0.45, 0.902, 8.3), Vector3(0.45, 0.05, 0.35), Vector3(0, 0.4, 0), 0.8)
	_decal("decal_rayas", Vector3(X1 - 0.64, 0.902, 8.0), Vector3(0.7, 0.05, 1.9), Vector3.ZERO, 0.5)
	litter("amarras", Vector3(15.0, 0.0, 8.4), 0.3)
	litter("tuerca", Vector3(15.25, 0.0, 7.85), 0.0)
	litter("tuerca", Vector3(14.9, 0.0, 7.6), 1.0)
	rocks(Vector4(7.65, 7.95, 7.0, 7.7), 8, 0.7)                     # se cayo de la mesa de muestras
	rocks(Vector4(10.4, 12.6, Z1 - 1.0, Z1 - 0.2), 20, 0.8)          # barro y roca que entra desde la salida a la mina
	# filtracion en la junta de la caneria: mancha de humedad, goteo y charco bajo el pasamuro
	_decal("decal_humedad", Vector3(12.9, 1.55, Z1 - 0.05), Vector3(0.45, 0.2, 1.9), Vector3(-PI * 0.5, 0, 0), 0.85)
	_decal("decal_aceite", Vector3(12.85, 0.0, Z1 - 0.35), Vector3(0.55, 0.05, 0.45), Vector3.ZERO, 0.55, Color(0.6, 0.7, 0.75))
	puddles.append([Vector3(12.85, 0.0, Z1 - 0.35), 0.32])
	_drip(Vector3(12.88, 2.36, Z1 - 0.13))
	_decal("decal_humedad", Vector3(X0 + 0.05, 1.8, 3.2), Vector3(0.5, 0.2, 1.6), Vector3(0, 0, PI * 0.5), 0.6)
	# huellas embarradas que entran desde la salida y van hasta el casillero 05 (nadie las menciona)
	var a := Vector2(14.3, 11.6)
	var b := Vector2(4.65, 2.75)
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	for k in 16:
		var f := float(k) / 15.0
		var p := a.lerp(b, f) + Vector2(sin(f * 7.0) * 0.25, 0)
		var pp := p + nrm * (0.1 if k % 2 == 0 else -0.1)
		_decal("bootprint", Vector3(pp.x, 0.0, pp.y), Vector3(0.18, 0.05, 0.38), Vector3(0, atan2(-dir.x, -dir.y), 0), 0.55 * (1.0 - f * 0.6))
	# cinta roja atada a la rejilla de ventilacion (el aire la mueve)
	ribbon = Node3D.new()
	ribbon.position = Vector3(8.6, 2.64, 2.75)
	add_child(ribbon)
	var rb := MeshInstance3D.new()
	var rq := BoxMesh.new()
	rq.size = Vector3(0.025, 0.003, 0.3)
	rb.mesh = rq
	rb.material_override = P.mats["M_alerta"]
	rb.position = Vector3(0, 0, 0.15)
	ribbon.add_child(rb)
	_clock(Vector3(7.45, 2.45, Z1 - 0.06))
	# papeles clavados en el tablero de corcho (turnos) con chinches
	for k in 5:
		var pq := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.004, 0.28, 0.21)
		pq.mesh = pb
		pq.material_override = P.mats["M_paper"]
		pq.position = Vector3(X0 + 0.088, 1.35 + (k % 2) * 0.32, 4.72 + k * 0.28)
		pq.rotation.x = rng.randf_range(-0.08, 0.08)
		add_child(pq)
		var pin := MeshInstance3D.new()
		var ps := SphereMesh.new()
		ps.radius = 0.008
		ps.height = 0.016
		pin.mesh = ps
		pin.material_override = P.mats["M_alerta"] if k % 2 == 0 else P.mats["M_sodio"]
		pin.position = pq.position + Vector3(0.008, 0.12, 0)
		add_child(pin)
	_room_dust()
	# vapor de las chimeneas de los robots (como en la referencia)
	for r in robots.values():
		for sx in [-0.34, 0.34]:
			_steam(r, Vector3(sx, 1.86, -0.24), 1.0)
	# polvo que cae del techo cuando retumba la mina (evento)
	var fm := ParticleProcessMaterial.new()
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(6.5, 0.05, 4.5)
	fm.gravity = Vector3(0, -1.2, 0)
	fm.initial_velocity_min = 0.0
	fm.initial_velocity_max = 0.1
	fm.scale_min = 0.5
	fm.scale_max = 1.5
	dust_fall = GPUParticles3D.new()
	dust_fall.process_material = fm
	dust_fall.draw_pass_1 = soft_particle_mat(Color(0.75, 0.7, 0.62, 0.5), 0.05)[1]
	dust_fall.amount = 260
	dust_fall.lifetime = 2.8
	dust_fall.one_shot = true
	dust_fall.explosiveness = 0.6
	dust_fall.emitting = false
	dust_fall.position = Vector3(9.0, CH - 0.15, 7.0)
	dust_fall.visibility_aabb = AABB(Vector3(-8, -4, -6), Vector3(16, 5, 12))
	add_child(dust_fall)
	# TOPO-3 escanea las muestras con un haz de su cabeza
	var topo = robots.get("topo")
	if topo != null:
		scan_light = SpotLight3D.new()
		scan_light.light_color = Color(1.0, 0.55, 0.15)
		scan_light.spot_angle = 6.0
		scan_light.spot_range = 3.5
		scan_light.light_energy = 0.0
		scan_light.position = Vector3(0, 0.3, 0.2)
		topo.head.add_child(scan_light)


func _clock(cp: Vector3) -> void:
	## reloj de pared en control: sigue andando
	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 0.04
	face.mesh = cm
	face.material_override = P.mats["M_plastic_white"]
	face.rotation.x = PI * 0.5
	face.position = cp
	add_child(face)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.155
	tm.outer_radius = 0.175
	rim.mesh = tm
	rim.material_override = P.mats["M_carbon"]
	rim.rotation.x = PI * 0.5
	rim.position = cp
	add_child(rim)
	var pivot := Node3D.new()
	pivot.position = cp + Vector3(0, 0, -0.025)
	pivot.rotation.y = PI
	add_child(pivot)
	for k in 12:
		var tick := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.008, 0.025 if k % 3 == 0 else 0.014, 0.004)
		tick.mesh = tb
		tick.material_override = P.mats["M_carbon"]
		var ang := TAU * k / 12.0
		tick.position = Vector3(sin(ang) * 0.13, cos(ang) * 0.13, 0)
		tick.rotation.z = -ang
		pivot.add_child(tick)
	clock_h = Node3D.new()
	clock_m = Node3D.new()
	pivot.add_child(clock_h)
	pivot.add_child(clock_m)
	for pair in [[clock_h, 0.075, 0.012], [clock_m, 0.115, 0.008]]:
		var hand := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(float(pair[2]), float(pair[1]), 0.004)
		hand.mesh = hb
		hand.material_override = P.mats["M_carbon"]
		hand.position = Vector3(0, float(pair[1]) * 0.45, -0.004)
		(pair[0] as Node3D).add_child(hand)


func _room_dust() -> void:
	var dust := dust_node(Vector3(7, 1.5, 5), 220)
	dust.position = Vector3(9.0, 1.7, 7.0)
	add_child(dust)


## polvo en suspension (solo se nota dentro de los conos de luz); el llamador lo agrega a la escena
func dust_node(ext: Vector3, amount: int) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.04
	pm.gravity = Vector3(0, -0.004, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	var dr := Gradient.new()
	dr.set_color(0, Color(1, 1, 1, 0))
	dr.add_point(0.3, Color(1, 1, 1, 0.5))
	dr.add_point(0.7, Color(1, 1, 1, 0.5))
	dr.set_color(dr.get_point_count() - 1, Color(1, 1, 1, 0))
	var dt := GradientTexture1D.new()
	dt.gradient = dr
	pm.color_ramp = dt
	var dust := GPUParticles3D.new()
	dust.process_material = pm
	dust.draw_pass_1 = soft_particle_mat(Color(1.0, 0.95, 0.85, 0.35), 0.012)[1]
	dust.amount = amount
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.visibility_aabb = AABB(-ext - Vector3.ONE, ext * 2.0 + Vector3.ONE * 2.0)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return dust


func _drip(pos: Vector3) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, -9.8, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.05
	var p := GPUParticles3D.new()
	p.process_material = pm
	var q := SphereMesh.new()
	q.radius = 0.006
	q.height = 0.016
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.6, 0.7, 0.75, 0.7)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	q.material = wm
	p.draw_pass_1 = q
	p.amount = 2
	p.lifetime = 2.6
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-0.5, -3, -0.5), Vector3(1, 3.5, 1))
	add_child(p)


# ------------------------------------------------------------------ eventos de la sala (la estacion esta viva)
func _events(d: float) -> void:
	var w = level.world
	if w == null or w.mode != "play" or w.in_mine:
		return
	# baja de tension: parpadeo breve de las luminarias
	if dip_t > 0.0:
		dip_t -= d
		var k := 1.0
		if dip_t > 0.0:
			k = 0.15 if fmod(dip_t, 0.23) < 0.1 else 0.7
		for l in lights:
			(l[0] as Light3D).light_energy = float(l[1]) * k
	if shake > 0.0:
		shake = maxf(0.0, shake - d)
		var amp := minf(shake, 1.2) * 0.014          # fuerte al principio y se apaga en el ultimo segundo
		if w.vr == null:                             # con casco el temblor se siente en el sonido y la vibracion
			w.player.cam.h_offset = randf_range(-1, 1) * amp
			w.player.cam.v_offset = randf_range(-1, 1) * amp
		elif fmod(shake, 0.25) < d:
			w.vr._buzz(w.vr.ctl_l, minf(shake, 1.0) * 0.4, 0.08)
			w.vr._buzz(w.vr.ctl_r, minf(shake, 1.0) * 0.4, 0.08)
	# escaneo de TOPO-3
	scan_t -= d
	if scan_light != null:
		scan_light.light_energy = 2.0 if scan_t > 0.0 else move_toward(scan_light.light_energy, 0.0, d * 4.0)
		if scan_t > 0.0:
			scan_light.rotation.y = sin(scan_t * 2.5) * 0.25
	ev_t -= d
	if ev_t > 0.0:
		return
	ev_t = rng.randf_range(35.0, 70.0)
	var kind: int = [0, 3, 1, 2, 3, 0, 4][ev_i % 7]
	ev_i += 1
	match kind:
		0:   # la radio del nivel -640 se abre un segundo
			w.play3d("monitor", Vector3(X0 + 0.5, 0.9, 9.55), 2.0, 0.6)
			var lines := ["«...-640... ¿me copian?...»", "«...nadie... la frente... está...»", "«...¿escucharon eso?...»"]
			w.ui.toast("RADIO · CANAL 4\n" + lines[ev_i % lines.size()], 5.0)
			var cap = robots.get("capataz")
			if cap != null:
				cap.want_yaw = cap._yaw_to(Vector3(X0 + 0.5, 1.0, 9.55))
				cap.next_look = 5.0
		1:   # baja de tension
			dip_t = 1.4
			w.play3d("interruptor", Vector3(X0 + 0.3, 1.6, 10.9), 0.0, 0.7)
			fridge_snd.stream_paused = true
			fridge_t = 6.0
		2:   # temblor: sonido TEMBLOR del usuario, polvo del techo, la camara tiembla mientras suena lo fuerte
			w.play("temblor", -3.0, 1.0)
			dust_fall.restart()
			shake = 5.0
			get_tree().create_timer(1.8).timeout.connect(func(): dust_fall.restart())
			for r in robots.values():
				r.want_yaw = r._yaw_to(Vector3(14.5, 1.5, 14.0))
				r.next_look = 4.0
		3:   # TOPO-3 escanea una muestra
			scan_t = 3.0
			var topo = robots.get("topo")
			if topo != null:
				w.play3d("blip", topo.head.global_position, -10.0, 1.6)
		4:   # el microondas termina un ciclo
			w.play3d("micro_bip", Vector3(X1 - 0.4, 1.0, 4.7), -4.0)
