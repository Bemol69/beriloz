extends RefCounted
## (30-11-2026) Obra de la zona 1 hecha como la haria un contratista, segun los planos de
## tools/make_planos_zona1.py (los datos quedan en res://data/obra_zona1.json y las laminas en renders/planos).
##
## - Excavacion: hastiales verticales y boveda (arco rebajado de perfil eliptico, tangente al muro, que se
##   redondea tambien en los frontones). El hormigon proyectado tiene relieve REAL: los vertices se
##   desplazan con el mapa de altura de la textura escaneada (Poly Haven plastered_stone_wall, CC0), con la
##   misma proyeccion triplanar que usa el material, asi el relieve y el color coinciden.
## - Malla electrosoldada y pernos de anclaje en patron de 1,2 x 1,2 m siguiendo la boveda.
## - Canalizacion electrica: tuberia EMT barrida a lo largo de su recorrido con curvas de radio real,
##   abrazaderas de una perforacion, coplas cada 3,05 m (largo de una tira) y conectores en las cajas.
##   Bajadas desde la escalerilla en coraza flexible negra; tramos aereos con colgadores al cielo.
## - Cordones de los equipos: cuelgan por su peso y se apoyan en el piso (no son rectas entre dos puntos).

var b                                # base.gd
var P
var disp: Image                      # mapa de altura del shotcrete (512 px = 2 m)
var disp_scale := 0.5                # 1 / tamano real de la textura (m)
var vaults: Array = []               # [{x0,x1,z0,z1,hs,rise,axis,er,ends}]
var M := {}
var _st := {}                        # material -> SurfaceTool (todo lo barrido se junta en pocas mallas)
var built: Array = []                # registro de lo construido (lo leen la prueba y los planos "as built")


func _init(base) -> void:
	b = base
	P = base.P
	var t: Texture2D = load("res://textures/env/shot2_disp.png")
	disp = t.get_image()
	if disp.is_compressed():
		disp.decompress()
	disp.convert(Image.FORMAT_L8)
	M["shot"] = _surface_mat("shot2", Color(1, 1, 1), 1.15)
	M["rock"] = _surface_mat("rock3", Color(0.92, 0.9, 0.88), 1.0, 0.4)
	M["emt"] = P.textured("metal", Color(0.7, 0.72, 0.72), 0.42, 0.85, 3.0)
	M["coraza"] = P.flat(Color(0.05, 0.05, 0.055), 0.55)
	M["cordon"] = P.flat(Color(0.06, 0.06, 0.065), 0.6)
	M["cordon_bl"] = P.textured("plastic", Color(0.78, 0.77, 0.74), 0.5, 0.0, 4.0)
	M["pvc_gris"] = P.textured("plastic", Color(0.47, 0.49, 0.5), 0.5, 0.0, 2.0)
	M["pvc_blanco"] = P.textured("plastic", Color(0.8, 0.8, 0.78), 0.45, 0.0, 2.0)
	M["cobre"] = P.textured("metal", Color(0.72, 0.45, 0.3), 0.35, 0.9, 3.0)
	M["varilla"] = P.mats["M_steel"]


## Material de muro escaneado: albedo + normal + AO/rugosidad (ORM) en triplanar de mundo
func _surface_mat(tex: String, col: Color, nscale := 1.0, scale := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/%s.png" % tex)
	m.albedo_color = col
	m.normal_enabled = true
	m.normal_texture = load("res://textures/env/%s_n.png" % tex)
	m.normal_scale = nscale
	var orm: Texture2D = load("res://textures/env/%s_orm.png" % tex)
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.4
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 2.0
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return P.dirty(m, 0.6)


# ------------------------------------------------------------------ relieve del hormigon proyectado
func _px(u: float, v: float) -> float:
	var w := disp.get_width()
	var h := disp.get_height()
	var fx := fposmod(u, 1.0) * w - 0.5
	var fy := fposmod(v, 1.0) * h - 0.5
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var ax := fx - x0
	var ay := fy - y0
	var a := disp.get_pixel(posmod(x0, w), posmod(y0, h)).r
	var c := disp.get_pixel(posmod(x0 + 1, w), posmod(y0, h)).r
	var d := disp.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).r
	var e := disp.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)).r
	return lerpf(lerpf(a, c, ax), lerpf(d, e, ax), ay)


## Altura del relieve (0..1) en p con la normal n: misma proyeccion que BaseMaterial3D triplanar (y invertida,
## caras X con zy * (-1, 1), nitidez 2)
func height_at(p: Vector3, n: Vector3) -> float:
	var tp := p * disp_scale
	tp.y = -tp.y
	var w := Vector3(absf(n.x), absf(n.y), absf(n.z))
	w = Vector3(w.x * w.x, w.y * w.y, w.z * w.z)
	var s := w.x + w.y + w.z
	if s < 1e-5:
		return 0.5
	w /= s
	var hgt := 0.0
	if w.z > 0.01:
		hgt += _px(tp.x, tp.y) * w.z
	if w.y > 0.01:
		hgt += _px(tp.x, tp.z) * w.y
	if w.x > 0.01:
		hgt += _px(-tp.z, tp.y) * w.x
	return hgt


## Desplazamiento del shotcrete: relieve de la textura (3,5 cm) + ondulacion grande de la proyeccion a mano
func shot_offset(p: Vector3, n: Vector3, amp := 0.025) -> float:
	# (30-11 b) relieve real de un proyectado: +-2,5 cm de grumos y +-2,5 cm de ondulacion (antes +-8 cm y las
	# tuberias quedaban enterradas)
	var big: float = b.noise.get_noise_3dv(p * 0.55) * 0.025
	return (height_at(p, n) - 0.5) * amp * 2.0 + big


# ------------------------------------------------------------------ excavacion: boveda
## axis = eje largo ("x" o "z"); el arco cruza el otro eje. er = radio con que la boveda baja en los frontones;
## ends = [frenton en el minimo, frenton en el maximo] del eje largo.
func vault(x0: float, x1: float, z0: float, z1: float, hs: float, rise: float, axis := "x", er := 1.2, ends := [true, true], bolts := true) -> void:
	var v := {"x0": x0, "x1": x1, "z0": z0, "z1": z1, "hs": hs, "rise": rise, "axis": axis, "er": er, "ends": ends}
	vaults.append(v)
	# grilla con mas densidad cerca de los muros (alli la curva es mas fuerte)
	var xs := _grid(x0, x1, 0.09, axis != "x" or ends[0], axis != "x" or ends[1])
	var zs := _grid(z0, z1, 0.09, axis != "z" or ends[0], axis != "z" or ends[1])
	var nx := xs.size()
	var nz := zs.size()
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	pts.resize(nx * nz)
	nrm.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x: float = xs[i]
			var z: float = zs[j]
			var p := Vector3(x, vault_h(v, x, z), z)
			var n := _vault_n(v, x, z)
			pts[j * nx + i] = p
			nrm[j * nx + i] = n
	# relieve: sobre la superficie analitica, hacia adentro de la excavacion (la normal mira a la sala)
	var disp_pts := PackedVector3Array()
	disp_pts.resize(pts.size())
	for k in pts.size():
		disp_pts[k] = pts[k] - nrm[k] * shot_offset(pts[k], nrm[k])
	var mesh := _grid_mesh(disp_pts, nx, nz, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = M["shot"]
	b.add_child(mi)
	# faldon: sigue 12 cm hacia abajo en los bordes que llegan a un muro (tapa la junta con el hastial)
	_skirt(v, xs, zs)
	# malla electrosoldada 3 cm por delante (solo donde el proyectado quedo delgado: lo decide el shader)
	var mpts := PackedVector3Array()
	mpts.resize(pts.size())
	for k in pts.size():
		mpts[k] = disp_pts[k] + nrm[k] * 0.03
	var mm := MeshInstance3D.new()
	mm.mesh = _grid_mesh(mpts, nx, nz, true, 3)
	mm.material_override = b.M["malla"]
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mm)
	if bolts:
		_vault_bolts(v)
	built.append({"tipo": "boveda", "x0": x0, "x1": x1, "z0": z0, "z1": z1, "hs": hs, "rise": rise, "axis": axis})


func _grid(a0: float, a1: float, step: float, dense0: bool, dense1: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var L := a1 - a0
	var n := maxi(8, int(L / step))
	for i in n + 1:
		var t := float(i) / n
		# coseno solo en los bordes que bajan a un muro (alli la boveda es casi vertical)
		var u := t
		if dense0 and dense1:
			u = 0.5 - 0.5 * cos(PI * t)
			u = lerpf(t, u, 0.75)
		elif dense0:
			u = 1.0 - cos(PI * 0.5 * t)
			u = lerpf(t, u, 0.75)
		elif dense1:
			u = sin(PI * 0.5 * t)
			u = lerpf(t, u, 0.75)
		out.append(a0 + L * u)
	return out


func _prof(t: float) -> float:
	## perfil del arco: elipse (tangente vertical en el muro)
	return sqrt(maxf(0.0, 1.0 - t * t))


func vault_h(v: Dictionary, x: float, z: float) -> float:
	var ax: String = v["axis"]
	var s0: float = v["z0"] if ax == "x" else v["x0"]
	var s1: float = v["z1"] if ax == "x" else v["x1"]
	var l0: float = v["x0"] if ax == "x" else v["z0"]
	var l1: float = v["x1"] if ax == "x" else v["z1"]
	var s := z if ax == "x" else x
	var l := x if ax == "x" else z
	var t := clampf((s - (s0 + s1) * 0.5) / ((s1 - s0) * 0.5), -1.0, 1.0)
	var f := _prof(t)
	var g := 1.0
	var er: float = v["er"]
	var ends: Array = v["ends"]
	if ends[0]:
		g = minf(g, _prof(clampf((l0 + er - l) / er, 0.0, 1.0)))
	if ends[1]:
		g = minf(g, _prof(clampf((l - (l1 - er)) / er, 0.0, 1.0)))
	return float(v["hs"]) + float(v["rise"]) * f * g


func _vault_n(v: Dictionary, x: float, z: float) -> Vector3:
	## normal hacia ADENTRO de la excavacion (hacia abajo / la sala), por diferencias finitas;
	## en los bordes donde la superficie es vertical, la normal del muro
	var e := 0.01
	var x0: float = v["x0"]
	var x1: float = v["x1"]
	var z0: float = v["z0"]
	var z1: float = v["z1"]
	var xa := clampf(x - e, x0, x1)
	var xb := clampf(x + e, x0, x1)
	var za := clampf(z - e, z0, z1)
	var zb := clampf(z + e, z0, z1)
	var dhx := (vault_h(v, xb, z) - vault_h(v, xa, z)) / maxf(xb - xa, 1e-4)
	var dhz := (vault_h(v, x, zb) - vault_h(v, x, za)) / maxf(zb - za, 1e-4)
	var n := Vector3(dhx, -1.0, dhz)
	if n.length() > 60.0 or is_inf(n.x) or is_inf(n.z):
		n = Vector3(signf(dhx) if absf(dhx) > 1.0 else 0.0, -0.02, signf(dhz) if absf(dhz) > 1.0 else 0.0)
	return n.normalized()


var ceil_fn: Array = []             # (30-11) otras bovedas (pasillo, nicho): Callable(x, z) -> altura o -1


## Altura del cielo de la excavacion en (x, z) (para colgadores y bajadas); -1 si no hay boveda
func ceil_at(x: float, z: float) -> float:
	for f: Callable in ceil_fn:
		var hh: float = f.call(x, z)
		if hh > 0.0:
			return hh
	for v: Dictionary in vaults:
		if x >= float(v["x0"]) - 0.01 and x <= float(v["x1"]) + 0.01 and z >= float(v["z0"]) - 0.01 and z <= float(v["z1"]) + 0.01:
			var n := _vault_n(v, x, z)
			var p := Vector3(x, vault_h(v, x, z), z)
			return p.y - shot_offset(p, n) * absf(n.y)
	return -1.0


func _grid_mesh(pts: PackedVector3Array, nx: int, nz: int, down: bool, stride := 1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var j := 0
	while j < nz - 1:
		var j2 := mini(j + stride, nz - 1)
		var i := 0
		while i < nx - 1:
			var i2 := mini(i + stride, nx - 1)
			var a := pts[j * nx + i]
			var c := pts[j * nx + i2]
			var d := pts[j2 * nx + i]
			var e := pts[j2 * nx + i2]
			# visto desde abajo (la sala): giro horario
			if down:
				for q in [a, e, c, a, d, e]:
					st.add_vertex(q)
			else:
				for q in [a, c, e, a, e, d]:
					st.add_vertex(q)
			i = i2
		j = j2
	st.generate_normals()
	return st.commit()


func _skirt(v: Dictionary, xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
	## franja vertical de 14 cm bajo el arranque de la boveda, con el mismo relieve que el muro
	var hs: float = v["hs"]
	var sides := []
	if v["axis"] == "x":
		sides = [["z", float(v["z0"]), Vector3.BACK, xs], ["z", float(v["z1"]), Vector3.FORWARD, xs]]
		var ends: Array = v["ends"]
		if ends[0]:
			sides.append(["x", float(v["x0"]), Vector3.RIGHT, zs])
		if ends[1]:
			sides.append(["x", float(v["x1"]), Vector3.LEFT, zs])
	else:
		sides = [["x", float(v["x0"]), Vector3.RIGHT, zs], ["x", float(v["x1"]), Vector3.LEFT, zs]]
		var ends2: Array = v["ends"]
		if ends2[0]:
			sides.append(["z", float(v["z0"]), Vector3.BACK, xs])
		if ends2[1]:
			sides.append(["z", float(v["z1"]), Vector3.FORWARD, xs])
	for sd in sides:
		var along: PackedFloat32Array = sd[3]
		var n: Vector3 = sd[2]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := [hs - 0.14, hs - 0.07, hs]
		var grid := []
		for y in rows:
			var row := []
			for a in along:
				var p := Vector3(a, y, sd[1]) if sd[0] == "z" else Vector3(sd[1], y, a)
				row.append(p - n * shot_offset(p, n))
			grid.append(row)
		for r in 2:
			for k in along.size() - 1:
				var q: Array = [grid[r][k], grid[r][k + 1], grid[r + 1][k + 1], grid[r + 1][k]]
				var fn: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
				if fn.dot(n) > 0.0:
					for idx in [0, 1, 2, 0, 2, 3]:
						st.add_vertex(q[idx])
				else:
					for idx in [0, 2, 1, 0, 3, 2]:
						st.add_vertex(q[idx])
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = M["shot"]
		b.add_child(mi)


func _vault_bolts(v: Dictionary) -> void:
	## pernos helicoidales con planchuela en patron de 1,2 x 1,2 m (desfasado una fila si y otra no)
	var x0: float = v["x0"]
	var x1: float = v["x1"]
	var z0: float = v["z0"]
	var z1: float = v["z1"]
	var row := 0
	var z := z0 + 0.35
	while z < z1 - 0.2:
		var x := x0 + 0.5 + (0.6 if row % 2 else 0.0)
		while x < x1 - 0.25:
			var n := _vault_n(v, x, z)
			var p := Vector3(x, vault_h(v, x, z), z)
			if p.y > float(v["hs"]) + 0.08:
				p -= n * (shot_offset(p, n) - 0.006)
				var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
				var bx := up.cross(n).normalized()
				var by := n.cross(bx).normalized()
				var bas := Basis(bx, by, n).rotated(n, randf_range(-0.25, 0.25))
				b._batch("gn_perno", Transform3D(bas, p), {}, "muro")
			x += 1.2
		z += 1.2
		row += 1


## Muro de shotcrete con relieve real (reemplaza el ruido de _quad_mesh en la zona 1). Devuelve la malla.
func shot_wall(origin: Vector3, u: Vector3, v: Vector3, inward: Vector3, mat: Material = null, step := 0.08) -> MeshInstance3D:
	var nu := maxi(2, int(u.length() / step))
	var nv := maxi(2, int(v.length() / step))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for j in nv + 1:
		for i in nu + 1:
			var p := origin + u * (float(i) / nu) + v * (float(j) / nv)
			# en los cantos laterales el relieve baja a cero (empalme con el muro vecino)
			var edge := minf(float(i), float(nu - i)) * step
			var k := clampf(edge / 0.12, 0.0, 1.0)
			pts.append(p + inward * shot_offset(p, inward) * k)
	var flip := v.cross(u).dot(inward) < 0.0
	for j in nv:
		for i in nu:
			var a: int = j * (nu + 1) + i
			var order := [a, a + nu + 2, a + 1, a, a + nu + 1, a + nu + 2] if flip else [a, a + 1, a + nu + 2, a, a + nu + 2, a + nu + 1]
			for idx in order:
				st.add_vertex(pts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat if mat != null else M["shot"]
	b.add_child(mi)
	return mi


# ------------------------------------------------------------------ barridos (tuberia, coraza, cordones)
func _fillet(pts: Array, rad: float, seg := 6) -> Array:
	## esquinas redondeadas con el radio de curvatura de la tuberia (curva de bender)
	if pts.size() < 3 or rad <= 0.0:
		return pts.duplicate()
	var out := [pts[0]]
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var a: Vector3 = pts[i - 1]
		var c: Vector3 = pts[i + 1]
		var d0 := (p - a).normalized()
		var d1 := (c - p).normalized()
		var ang := acos(clampf(d0.dot(d1), -1.0, 1.0))
		if ang < 0.02:
			out.append(p)
			continue
		var t := rad * tan(ang * 0.5)
		t = minf(t, minf((p - a).length(), (c - p).length()) * 0.48)
		var s0 := p - d0 * t
		var s1 := p + d1 * t
		for k in seg + 1:
			var f := float(k) / seg
			out.append(s0.lerp(p, f).lerp(p.lerp(s1, f), f))
	out.append(pts[-1])
	return out


## (30-11 b) optimizacion: las piezas barridas se juntan por material Y por zona de 8 x 8 m, asi cada malla
## tiene una caja chica y la camara descarta las que no ve (antes una sola malla por material para toda la zona
## 1 se dibujaba siempre, tambien en cada pasada de sombra)
var _chunk := Vector2i.ZERO
var SINOPT := "--sinopt" in OS.get_cmdline_user_args()        # banco: compara sin las optimizaciones


func _st_for(m: Material, shadow := true) -> SurfaceTool:
	var key := [m, shadow, _chunk]
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


func tube(path: Array, r: float, m: Material, sides := 8, caps := true, shadow := true) -> void:
	## tubo a lo largo de 'path' con marcos de transporte paralelo (sin torsiones)
	if path.size() < 2:
		return
	var p0: Vector3 = path[0]
	_chunk = Vector2i(int(floor(p0.x / 8.0)), int(floor(p0.z / 8.0)))
	if SINOPT:
		_chunk = Vector2i.ZERO
	# tuberia chica y cordones no proyectan sombra (en las luces con sombra se dibujarian seis veces)
	if SINOPT:
		pass
	elif m == M["emt"] or m == M["cordon"] or m == M["cordon_bl"] or m == M["coraza"] or m == M["varilla"] or r < 0.02:
		shadow = false
	var st := _st_for(m, shadow)
	var t0: Vector3 = ((path[1] as Vector3) - (path[0] as Vector3)).normalized()
	var ref := Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT
	var nrm := t0.cross(ref).normalized()
	var rings := []
	var acc := 0.0
	for i in path.size():
		var p: Vector3 = path[i]
		var tg: Vector3
		if i == 0:
			tg = t0
		elif i == path.size() - 1:
			tg = (p - (path[i - 1] as Vector3)).normalized()
		else:
			tg = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		if i > 0:
			acc += p.distance_to(path[i - 1])
			# transporte paralelo: se proyecta la normal anterior al plano del nuevo tangente
			nrm = (nrm - tg * nrm.dot(tg)).normalized()
		var bn := tg.cross(nrm)
		var ring := []
		for k in sides:
			var a := TAU * float(k) / sides
			var dir := nrm * cos(a) + bn * sin(a)
			ring.append([p + dir * r, dir, Vector2(float(k) / sides, acc)])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			var q := [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[idx][1])
				st.set_uv(q[idx][2])
				st.add_vertex(q[idx][0])
	if caps:
		for e in [0, rings.size() - 1]:
			var c: Vector3 = path[e]
			var tg2: Vector3 = ((path[1] as Vector3) - (path[0] as Vector3)).normalized() if e == 0 else ((path[e] as Vector3) - (path[e - 1] as Vector3)).normalized()
			var nn := -tg2 if e == 0 else tg2
			for k in sides:
				var k2 := (k + 1) % sides
				var tri := [c, rings[e][k][0], rings[e][k2][0]]
				if ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).dot(nn) > 0.0:
					tri = [c, rings[e][k2][0], rings[e][k][0]]
				for q in tri:
					st.set_normal(nn)
					st.set_uv(Vector2.ZERO)
					st.add_vertex(q)


func flush() -> void:
	for key in _st:
		var st: SurfaceTool = _st[key]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = key[0]
		if not key[1]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 40.0
		mi.visibility_range_end_margin = 3.0
		b.add_child(mi)
	_st.clear()


## Tuberia EMT sobrepuesta: pts = recorrido (ejes), d = diametro nominal (mm), wall = normal del muro hacia la
## sala (para orientar abrazaderas; Vector3.ZERO = tramo aereo con colgadores). ends = conectores en
## [inicio, fin] (entran a una caja o equipo).
func emt(pts: Array, d := 20, wall := Vector3.ZERO, ends := [true, true], circ := "", shadow := true) -> void:
	var r := {16: 0.0089, 20: 0.0117, 25: 0.0148, 32: 0.0176, 40: 0.0241, 50: 0.0302}.get(d, 0.0117) as float
	var bend := {16: 0.07, 20: 0.09, 25: 0.11, 32: 0.14, 40: 0.2, 50: 0.25}.get(d, 0.09) as float
	var path := _fillet(pts, bend, 8)
	tube(path, r, M["emt"], 10, true, shadow)
	var k := r / 0.0117
	# coplas cada 3,05 m de tubo recto y abrazaderas cada ~1 m (y a 20 cm de cada curva o caja)
	var run := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var seg := c - a
		var L := seg.length()
		var dir := seg / maxf(L, 1e-4)
		var trim0 := 0.0 if i == 0 else bend
		var trim1 := 0.0 if i == pts.size() - 2 else bend
		var wn := wall
		if wn != Vector3.ZERO and absf(dir.dot(wn)) > 0.5:
			wn = Vector3.ZERO                                  # el tramo sale del muro: sin abrazadera
		var s := trim0 + 0.2
		while s < L - trim1 - 0.12:
			var p := a + dir * s
			if wn != Vector3.ZERO:
				var zax := -wn
				var yax := zax.cross(dir).normalized()
				b._batch("abrazadera_emt", Transform3D(Basis(dir, yax, zax).scaled(Vector3(1, k, k)), p - wn * r), {}, "emt")
			elif wall == Vector3.ZERO and absf(dir.y) < 0.3:
				_hanger(p, r, dir)
			s += 1.0 if wn != Vector3.ZERO else 1.4
		var cs := 3.05 - fmod(run, 3.05)
		while cs < L - 0.05:
			var p2 := a + dir * cs
			if cs > trim0 + 0.05 and cs < L - trim1 - 0.05:
				var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.BACK
				var yy := (up - dir * up.dot(dir)).normalized()
				if wall != Vector3.ZERO:
					yy = -wall if absf(dir.dot(wall)) < 0.5 else yy
				var zz := dir.cross(yy).normalized()
				b._batch("copla_emt", Transform3D(Basis(dir, yy, zz).scaled(Vector3(1, k, k)), p2), {}, "emt")
			cs += 3.05
		run += L
	for e in 2:
		if not ends[e]:
			continue
		var pe: Vector3 = pts[0] if e == 0 else pts[-1]
		var pn: Vector3 = pts[1] if e == 0 else pts[-2]
		var into := (pe - pn).normalized()             # hacia la caja
		var zax2 := into                                # el conector crece hacia -Z del modelo (desde la caja)
		var up2 := Vector3.UP if absf(zax2.y) < 0.9 else Vector3.RIGHT
		var xax := up2.cross(zax2).normalized()
		var yax2 := zax2.cross(xax)
		b._batch("conector_emt", Transform3D(Basis(xax, yax2, zax2).scaled(Vector3(k, k, 1)), pe), {}, "emt")
	built.append({"tipo": "emt", "d": d, "circ": circ, "pts": _plain(pts)})


func _hanger(p: Vector3, r: float, dir: Vector3) -> void:
	## colgador de tramo aereo: varilla roscada hasta la boveda y abrazadera de perfil
	var top := ceil_at(p.x, p.z)
	if top < 0.0:
		top = b.CH
	var h := top - p.y - r
	if h < 0.03:
		return
	var rod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0048
	cm.bottom_radius = 0.0048
	cm.height = h + 0.04
	cm.radial_segments = 6
	rod.mesh = cm
	rod.material_override = M["varilla"]
	rod.position = p + Vector3(0, r + (h + 0.04) * 0.5, 0)
	b.add_child(rod)
	# abrazadera de perfil (U) que toma el tubo bajo la varilla
	b._batch("abrazadera_emt", Transform3D(Basis(dir, Vector3.UP.cross(dir).normalized(), Vector3.UP), p + Vector3(0, r, 0)), {}, "emt")


## Barrido de un perfil de seccion rectangular a lo largo de 'path' (vigas, perfiles). En cada punto el
## perfil se orienta con 'ups[i]' (eje u de la seccion) y el eje v = tangente x u. Caras planas (aristas vivas
## de acero laminado). u0..u1, v0..v1 = rectangulo de la seccion en metros.
func sweep_rect(path: Array, ups: Array, u0: float, u1: float, v0: float, v1: float, m: Material, shadow := true) -> void:
	var q0: Vector3 = path[0]
	_chunk = Vector2i(int(floor(q0.x / 8.0)), int(floor(q0.z / 8.0)))
	var st := _st_for(m, shadow)
	var n := path.size()
	var rings := []
	for i in n:
		var p: Vector3 = path[i]
		var tg: Vector3
		if i == 0:
			tg = ((path[1] as Vector3) - p).normalized()
		elif i == n - 1:
			tg = (p - (path[i - 1] as Vector3)).normalized()
		else:
			tg = ((path[i + 1] as Vector3) - (path[i - 1] as Vector3)).normalized()
		var u: Vector3 = (ups[i] as Vector3)
		u = (u - tg * u.dot(tg)).normalized()
		var v := tg.cross(u)
		rings.append([p + u * u0 + v * v0, p + u * u1 + v * v0, p + u * u1 + v * v1, p + u * u0 + v * v1])
	for i in n - 1:
		for k in 4:
			var k2 := (k + 1) % 4
			var q := [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]]
			var fn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0])
			var cen: Vector3 = ((path[i] as Vector3) + (path[i + 1] as Vector3)) * 0.5
			var mid: Vector3 = ((q[0] as Vector3) + q[2]) * 0.5
			var order := [0, 1, 2, 0, 2, 3] if fn.dot(mid - cen) < 0.0 else [0, 2, 1, 0, 3, 2]
			var nn := fn.normalized() * (1.0 if fn.dot(mid - cen) > 0.0 else -1.0)
			for idx in order:
				st.set_normal(nn)
				st.set_uv(Vector2(float(k), float(i)) * 0.1)
				st.add_vertex(q[idx])
	# tapas
	for e in [0, n - 1]:
		var r: Array = rings[e]
		var tg2: Vector3 = ((path[1] as Vector3) - (path[0] as Vector3)).normalized() * -1.0 if e == 0 else ((path[e] as Vector3) - (path[e - 1] as Vector3)).normalized()
		var fn2: Vector3 = ((r[1] as Vector3) - r[0]).cross((r[3] as Vector3) - r[0])
		var order2 := [0, 1, 2, 0, 2, 3] if fn2.dot(tg2) < 0.0 else [0, 2, 1, 0, 3, 2]
		for idx in order2:
			st.set_normal(tg2)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(r[idx])


## Viga doble T (alas de bf x tf, alma de tw) barrida por 'path'; el alma va segun 'ups' (canto h)
func ibeam(path: Array, ups: Array, h: float, bf: float, tw: float, tf: float, m: Material) -> void:
	sweep_rect(path, ups, h * 0.5 - tf, h * 0.5, -bf * 0.5, bf * 0.5, m)
	sweep_rect(path, ups, -h * 0.5, -h * 0.5 + tf, -bf * 0.5, bf * 0.5, m)
	sweep_rect(path, ups, -h * 0.5 + tf, h * 0.5 - tf, -tw * 0.5, tw * 0.5, m)


## (30-11 b) Cables continuos dentro de una escalerilla: 'line' = polilinea del piso de la bandeja (puede doblar,
## bajar por un tramo caido y subir con holgura); cada cable = [desplazamiento lateral, radio, material]. Apoyan
## en los peldanos y ondulan un poco; sin cortes entre tramos de 1 m (antes cada tramo traia sus cables).
func tray_cables(line: Array, lateral: Vector3, specs: Array, seed_k := 0.0) -> void:
	var dense := []
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var c: Vector3 = line[i + 1]
		var n := maxi(1, int(a.distance_to(c) / 0.25))
		for k in n:
			dense.append(a.lerp(c, float(k) / n))
	dense.append(line[-1])
	var lat := lateral.normalized()
	for sp in specs:
		var off: float = sp[0]
		var r: float = sp[1]
		var pts := []
		var acc := 0.0
		for i in dense.size():
			var q: Vector3 = dense[i]
			if i > 0:
				acc += q.distance_to(dense[i - 1])
			var edge := clampf(minf(float(i), float(dense.size() - 1 - i)) / 2.0, 0.0, 1.0)
			var wob := sin(acc * 2.1 + off * 40.0 + seed_k) * 0.004 * edge
			var lift := absf(sin(acc * 1.3 + off * 25.0 + seed_k)) * 0.004 * edge
			pts.append(q + lat * (off + wob) + Vector3.UP * (0.012 + r + lift))
		tube(_smooth(pts, 2), r, sp[2], 8, true, false)


## Coraza flexible (bajada desde la escalerilla a una caja): curva suave por los puntos dados
func coraza(pts: Array, d := 20, circ := "") -> void:
	var r := 0.0105 if d <= 20 else 0.0135
	tube(_smooth(pts, 10), r, M["coraza"], 10)
	# corrugado: anillos cada 4 cm (se ven a contraluz)
	built.append({"tipo": "coraza", "d": d, "circ": circ, "pts": _plain(pts)})


## Cordon de un equipo: de 'a' a 'c' con holgura; donde cae bajo el piso se apoya en el (y = r)
func cord(a: Vector3, c: Vector3, slack := 0.25, r := 0.0035, m: Material = null, a_dir := Vector3.ZERO, c_dir := Vector3.ZERO, floor_y := 0.0, via := []) -> void:
	var ctl := [a]
	if a_dir != Vector3.ZERO:
		ctl.append(a + a_dir * 0.05)
	for q in via:
		ctl.append(q)
	if c_dir != Vector3.ZERO:
		ctl.append(c + c_dir * 0.05)
	ctl.append(c)
	var path := _smooth(ctl, 8)
	# holgura: comba que crece hacia el medio del largo (curva de cadena aproximada)
	var L := 0.0
	for i in range(1, path.size()):
		L += (path[i] as Vector3).distance_to(path[i - 1])
	var acc := 0.0
	var out := []
	for i in path.size():
		if i > 0:
			acc += (path[i] as Vector3).distance_to(path[i - 1])
		var f := acc / maxf(L, 1e-4)
		var q: Vector3 = path[i]
		var sag := slack * 4.0 * f * (1.0 - f)
		if i > 1 and i < path.size() - 2:
			q.y -= sag
			if q.y < floor_y + r:
				q.y = floor_y + r
				q += Vector3(b.noise.get_noise_1d(acc * 9.0), 0, b.noise.get_noise_1d(acc * 9.0 + 40.0)) * 0.03
		out.append(q)
	tube(_smooth(out, 2), r, m if m != null else M["cordon"], 6, false)


func _smooth(pts: Array, n: int) -> Array:
	## Catmull-Rom por los puntos de control
	if pts.size() < 3:
		var o := []
		for k in n + 1:
			o.append((pts[0] as Vector3).lerp(pts[-1], float(k) / n))
		return o
	var out := []
	for i in pts.size() - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in n:
			var t := float(k) / n
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[-1])
	return out


## Cadena de eslabones (cuelga luminarias de la escalerilla)
var _link: Mesh


func chain(a: Vector3, c: Vector3) -> void:
	## eslabones de 21 mm alternando el plano 90 grados (TorusMesh de Godot: anillo en el plano XZ)
	if _link == null:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.0055
		tm.outer_radius = 0.0095
		tm.rings = 8
		tm.ring_segments = 6
		_link = tm
	var d := c - a
	var L := d.length()
	var n := int(L / 0.026)
	var dir := d / maxf(L, 1e-4)
	var side := Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.BACK
	var w0 := (side - dir * side.dot(dir)).normalized()
	var w1 := dir.cross(w0)
	for k in n:
		var p := a + dir * (0.013 + k * 0.026)
		var w := w0 if k % 2 == 0 else w1
		b._batch("_eslabon", Transform3D(Basis(dir * 1.45, w.cross(dir), w), p), {}, "")


func flush_links() -> void:
	if not b.bt.has("_eslabon|"):
		return
	var xfs: Array = b.bt["_eslabon|"][0]
	b.bt.erase("_eslabon|")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _link
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = P.mats["M_steel"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mmi)


## Equipo de muro: pivote en el muro, frente hacia 'n' (normal del muro hacia la sala)
func on_wall(name: String, p: Vector3, n: Vector3, over := {}) -> Node3D:
	var rot := atan2(-n.x, -n.z)                   # el frente del modelo (-Z) mira hacia n
	var nd: Node3D = P.spawn(name, b, p, rot, over)
	if n.y < -0.9:
		nd.rotation = Vector3(-PI * 0.5, 0, 0)       # colgado bajo una pieza (frente hacia abajo)
	built.append({"tipo": name, "pos": [p.x, p.y, p.z], "n": [n.x, n.y, n.z]})
	return nd


func _plain(pts: Array) -> Array:
	var o := []
	for q: Vector3 in pts:
		o.append([snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001)])
	return o
