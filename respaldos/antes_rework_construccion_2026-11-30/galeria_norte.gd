extends RefCounted
## REVISION ARTISTICA 04: galeria de transporte norte del nivel -640 (eje x = 81, z 34.5 a 64.5).
## Es la entrada de aire fresco desde el pique, por eso no lleva ducto de ventilacion.
##
## ESQUEMA DE SERVICIOS (origen -> destino):
##  Muro este, en mensulas triples cada 3 m (lineas rectas, coplas cada 6 m):
##   - AIRE COMPRIMIDO (acero, arriba): chimenea de servicios CH-1 junto al pique -> toma T-01 -> ramal al
##     taller -> sigue al sur por el cruce 4 (tramo viejo) hacia las frentes.
##   - AGUA INDUSTRIAL (HDPE azul, al medio): CH-1 -> toma T-01 -> ramal al taller -> ramal al comedor por el
##     techo -> sigue al sur.
##   - DRENAJE (HDPE negro grueso, abajo): viene del sumidero por el sondaje S-2 (extremo sur) y sube a la
##     superficie por CH-1 (extremo norte). Fluye al reves que las otras dos.
##   Las tres suben 60 cm para cruzar el portal del taller (galibo del scoop) colgadas de un tirante.
##  Muro oeste, en ganchos portacables cada 1,5 m:
##   - FUERZA 400 V, ALUMBRADO 230 V y CABLE RADIANTE: la acometida viene de la subestacion por el cable del
##     cruce 4, cruza el techo y entra a la caja CD-N-01; de ahi salen los tres circuitos hasta la caja
##     CD-EST-01 de la estacion del pique. Cada luminaria se deriva del alumbrado en su propia caja.
##  Luz: cuatro luminarias de red donde se trabaja o se cruza (salida de la estacion, portal del taller, portal
##  del comedor, llegada al cruce) y dos letreros de evacuacion a bateria.

const AX := 81.0
const Z0 := 34.5
const Z1 := 64.5
const BR_Y := 2.35                 # altura del origen de la mensula (linea del medio)
# linea: [separacion del plano de la mensula, altura respecto al origen, radio]
const LINES := {"air": [0.21, 0.27, 0.05], "water": [0.21, 0.0, 0.04], "dren": [0.24, -0.33, 0.075]}
const HOOK_Y := 2.75
# cable: [altura respecto al origen del gancho, radio]
const CABLES := {"com": [-0.121, 0.009], "luz": [-0.237, 0.013], "pow": [-0.35, 0.02]}

var m                              # mine640
var L                              # level
var P                              # props
var fy0 := 0.0
var O := {}
var e_open := Vector2.ZERO         # portal del taller (muro este): z desde, z hasta
var w_open := Vector2.ZERO         # portal del comedor (muro oeste)
var e_verts: Array = []            # [z, x del plano de mensulas, alza]
var brackets: Array = []           # z de cada mensula
var hooks: Array = []              # [z, x del plano, altura del origen]
var keep_out: Array = []           # [muro (1 este, -1 oeste), z, y, radio]: los pernos no se ponen ahi
var lamps: Array = []


func build(mine) -> void:
	m = mine
	L = mine.level
	P = mine.P
	fy0 = L.floor_y(AX, 50.0)
	O = {
		"air": {"M_steel": P.mats["M_pipe_steel"]}, "water": {"M_steel": P.mats["M_hdpe_blue"]}, "dren": {"M_steel": P.mats["M_hdpe"]},
		"pow": {"M_steel": P.mats["M_rubber"]}, "luz": {"M_steel": P.mats["M_rubber"]}, "com": {"M_steel": P.mats["M_an_yellow"]},
		"galv": {"M_steel": P.mats["M_galv"]},
		"perno": {"M_steel_dark": P.textured("metal", Color(0.4, 0.38, 0.36), 0.62, 0.55, 2.0)},
	}
	e_open = _opening(Vector3.RIGHT)
	w_open = _opening(Vector3.LEFT)
	_pipes()
	_cables()
	_lights()
	_signs()
	_story()
	_fan_south()
	_dirt()
	_bolts()
	print("GALERIA NORTE: portal taller z %.2f-%.2f, portal comedor z %.2f-%.2f, %d mensulas, %d ganchos" % [e_open.x, e_open.y, w_open.x, w_open.y, brackets.size(), hooks.size()])


# ------------------------------------------------------------------ medicion del muro real
func ed(z: float, y: float) -> float:
	return m._side_d(Vector3(AX, 0, z), fy0 + y, Vector3.RIGHT)


func wd(z: float, y: float) -> float:
	return m._side_d(Vector3(AX, 0, z), fy0 + y, Vector3.LEFT)


func _opening(side: Vector3) -> Vector2:
	var a := -1.0
	var b := -1.0
	var z := Z0 + 1.5
	while z < Z1 - 1.5:
		if m._side_d(Vector3(AX, 0, z), fy0 + 1.6, side) > 2.6:
			if a < 0.0:
				a = z
			b = z
		z += 0.05
	return Vector2(a, b)


## x del plano de apoyo en el muro este: el punto mas saliente del shotcrete entre za y zb, a las alturas
## que ocupa la mensula (con el alza del cruce del portal si corresponde).
func _plane_e(za: float, zb: float, lift := 0.0) -> float:
	var d := 9.0
	var z := za
	while z <= zb + 0.001:
		if z < e_open.x - 0.05 or z > e_open.y + 0.05:
			for y in [1.9, 2.1, 2.35, 2.55, 2.75]:
				var v := ed(z, y + lift)
				if v < 2.4:
					d = minf(d, v)
		z += 0.25
	return AX + d


func _plane_at(z: float) -> Vector2:          # (x del plano, alza) interpolados en la polilinea
	for i in e_verts.size() - 1:
		var a: Array = e_verts[i]
		var b: Array = e_verts[i + 1]
		if z >= a[0] - 0.001 and z <= b[0] + 0.001:
			var f := clampf((z - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0)
			return Vector2(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f))
	var last: Array = e_verts[e_verts.size() - 1]
	return Vector2(last[1], last[2])


func _line_pt(key: String, z: float) -> Vector3:
	var pl := _plane_at(z)
	var ln: Array = LINES[key]
	return Vector3(pl.x - float(ln[0]), fy0 + BR_Y + float(ln[1]) + pl.y, z)


# ------------------------------------------------------------------ piezas
func seg(a: Vector3, b: Vector3, r: float, key: String) -> void:
	if a.distance_to(b) < 0.008:
		return
	var xf: Transform3D = m._seg_xf(a, b, Vector3.RIGHT)
	var k := r / 0.05
	xf.basis = Basis(xf.basis.x, xf.basis.y * k, xf.basis.z * k)
	m._batch("gn_tubo", xf, O[key], key)


func ball(p: Vector3, r: float, key: String) -> void:
	m._batch("gn_codo", Transform3D(Basis.from_scale(Vector3.ONE * (r / 0.05)), p), O[key], key)


func poly(pts: Array, r: float, key: String) -> void:
	for i in pts.size() - 1:
		seg(pts[i], pts[i + 1], r, key)
		if i > 0:
			ball(pts[i], r, key)


## Pieza orientada a lo largo de a->b (copla, abrazadera), escalada al radio del tubo.
func along(name: String, a: Vector3, b: Vector3, at: Vector3, k: float, over := {}, key := "") -> void:
	var xf: Transform3D = m._seg_xf(a, b, Vector3.RIGHT)
	var bx := xf.basis.x.normalized()
	m._batch(name, Transform3D(Basis(bx * k, xf.basis.y * k, xf.basis.z * k), at), over, key)


func put(name: String, pos: Vector3, rot_y: float) -> Node3D:
	var n: Node3D = P.spawn(name, m, pos, rot_y)
	n.set_meta("nofit", true)
	return n


func quad(parent: Node3D, tex: String, size: Vector2, pos: Vector3, emit := 0.0) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://textures/env/%s.png" % tex)
	mat.roughness = 0.6
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = emit
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = mat
	q.position = pos
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)
	return q


## Collarin de pasamuro en el muro este, para un tubo de radio r que entra a la roca en p (y, z).
func collar_e(p: Vector3, r: float) -> Vector3:
	var d := ed(p.z, p.y - fy0)
	var wx := AX + minf(d, 2.6)
	m._batch("tapon", Transform3D(Basis.from_scale(Vector3(1, r / 0.05, r / 0.05)), Vector3(wx - 0.015, p.y, p.z)))
	return Vector3(wx + 0.3, p.y, p.z)


# ------------------------------------------------------------------ CANERIAS (muro este)
func _pipes() -> void:
	var lift := 0.6
	# el alza no puede tocar la boveda sobre el portal
	var top := 99.0
	var z := e_open.x - 0.6
	while z <= e_open.y + 0.6:
		top = minf(top, m.ceil_at(AX + 1.05, z) - fy0)
		z += 0.3
	lift = clampf(top - 0.14 - (BR_Y + 0.27 + 0.05), 0.25, 0.6)
	var za := e_open.x - 0.65          # empieza a subir
	var zb := e_open.x - 0.15
	var zc := e_open.y + 0.15
	var zd := e_open.y + 0.65          # termina de bajar
	# extremo norte: primer punto donde el muro ya es el de la galeria
	var zn := Z0 + 0.5
	while zn < Z0 + 2.0 and ed(zn, BR_Y) > 2.2:
		zn += 0.1
	zn += 0.35
	var xn := minf(_plane_e(zn - 0.2, za), _plane_e(zd, zd + 3.0))
	xn = minf(xn, minf(_plane_e(za, zb, lift), _plane_e(zc, zd, lift)))
	e_verts = [[zn, xn, 0.0], [za, xn, 0.0], [zb, xn, lift], [zc, xn, lift], [zd, xn, 0.0]]
	var zend := Z1 - 0.4
	var joints: Array = []
	var zj := zd + 6.0
	while zj < zend - 1.2:
		e_verts.append([zj, _plane_e(maxf(zd, zj - 6.0), minf(zend + 0.2, zj + 6.0)), 0.0])
		joints.append(zj)
		zj += 6.0
	e_verts.append([zend, _plane_e(zend - 6.0, zend + 0.2), 0.0])
	# el plano nunca se aleja del muro hacia el sur mas de lo que permite el tramo anterior
	e_verts[4][1] = minf(e_verts[4][1], _plane_e(zd, zd + 6.0))
	for k in [0, 1, 2, 3]:
		e_verts[k][1] = e_verts[4][1] if e_verts[4][1] < e_verts[k][1] else e_verts[k][1]
	var x0: float = e_verts[0][1]
	for k in [0, 1, 2, 3, 4]:
		x0 = minf(x0, e_verts[k][1])
	for k in [0, 1, 2, 3, 4]:
		e_verts[k][1] = x0
	var tap: Dictionary = m.run_tap.get("sur", {})
	var zdren := Z1 - 0.9
	for key in ["air", "water", "dren"]:
		var r: float = LINES[key][2]
		var pts: Array = []
		var first := _line_pt(key, zn)
		pts.append(collar_e(first, r))
		for v in e_verts:
			if key == "dren" and float(v[0]) > zdren:
				break
			pts.append(_line_pt(key, v[0]))
		if key == "dren":
			var last := _line_pt(key, zdren)
			pts.append(last)
			pts.append(collar_e(last, r))
		elif tap.has(key + "0"):
			pts.append(tap[key + "0"])
		poly(pts, r, key)
		# coplas en las uniones de tiras de 6 m y a la salida de cada codo del portal
		for zq in joints + [za - 0.35, zd + 0.35]:
			if key == "dren" and zq > zdren - 0.3:
				continue
			var a := _line_pt(key, zq - 0.2)
			var b := _line_pt(key, zq + 0.2)
			if key == "air":
				along("gn_copla", a, b, _line_pt(key, zq), 1.0)
			else:
				along("gn_copla_pe", a, b, _line_pt(key, zq), r / 0.05)
		# empalme con el tramo viejo (brida)
		if key != "dren" and tap.has(key + "0"):
			var t: Vector3 = tap[key + "0"]
			along("gn_copla", _line_pt(key, zend), t, t, 1.0)
		# marcas de linea con el sentido del flujo
		for zq in [zn + 1.6, zd + 3.3, zd + 10.6, zd + 16.4]:
			if zq < zend - 0.6 and (zq < za - 0.4 or zq > zd + 0.4):
				_marker(key, zq)
	# mensulas: nunca sobre una copla; separadores hasta el shotcrete real en las dos placas de anclaje
	var st: Array = []
	var s0 := zn + 0.75
	var n1 := maxi(1, int(ceil((za - 0.6 - s0) / 3.0)))
	for i in n1 + 1:
		st.append(lerpf(s0, za - 0.6, float(i) / n1))
	var zs := zd + 0.9
	while zs < zend - 0.5:
		st.append(zs)
		zs += 3.0
	for zq in st:
		var pl := _plane_at(zq)
		brackets.append(zq)
		m._batch("gn_mensula3", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(pl.x, fy0 + BR_Y, zq)))
		keep_out.append([1, zq, BR_Y, 0.14, 0.5])
		for dy in [0.34, -0.40]:
			for dz in [-0.055, 0.055]:
				var d := ed(zq + dz, BR_Y + dy)
				var wx := AX + d
				if d < 2.4 and wx - pl.x > 0.004:
					seg(Vector3(pl.x - 0.006, fy0 + BR_Y + dy, zq + dz), Vector3(wx + 0.03, fy0 + BR_Y + dy, zq + dz), 0.011, "galv")
	# tirante sobre el portal: una mensula colgada de un perfil apernado al techo
	var zm := (e_open.x + e_open.y) * 0.5
	var plm := _plane_at(zm)
	var org := Vector3(plm.x, fy0 + BR_Y + plm.y, zm)
	m._batch("gn_mensula3", Transform3D(Basis(Vector3.UP, -PI * 0.5), org))
	var cyt: float = m.ceil_at(org.x - 0.0175, zm)
	if cyt > org.y + 0.4:
		m._flat_box(Vector3(0.035, cyt - (org.y + 0.38) + 0.03, 0.06), Vector3(org.x - 0.0175, (cyt + org.y + 0.38) * 0.5, zm), P.mats["M_galv"])
		m._flat_box(Vector3(0.16, 0.012, 0.14), Vector3(org.x - 0.0175, cyt - 0.006, zm), P.mats["M_galv"])
	# riostra diagonal al techo del lado de la galeria (el tirante no se balancea)
	var br_top := Vector3(org.x - 0.75, m.ceil_at(org.x - 0.75, zm) - 0.01, zm)
	seg(Vector3(org.x - 0.03, org.y - 0.3, zm), br_top, 0.012, "galv")
	_toma(zd + 2.1)
	_ramal_taller(zd)
	_ramal_comedor()
	# rotulo del origen de las lineas, bajo el pasamuro norte
	var zs1 := _slot(1, zn + 0.9, 1.6, 0.62, 0.12)
	L._sign("CHIMENEA DE SERVICIOS CH-1\nAIRE  ·  AGUA  ·  DRENAJE A SUPERFICIE", Vector3(AX + ed(zs1, 1.6) - 0.03, fy0 + 1.6, zs1), -PI * 0.5, Color(0.15, 0.15, 0.15), 40, 0.0011, true, "wall")
	var zs2 := _slot(1, zdren - 0.8, 1.6, 0.45, 0.12)
	L._sign("DRENAJE DESDE SUMIDERO\nSONDAJE S-2", Vector3(AX + ed(zs2, 1.6) - 0.03, fy0 + 1.6, zs2), -PI * 0.5, Color(0.15, 0.15, 0.15), 40, 0.0011, true, "wall")


## Marca envolvente de linea (r04_linea_*.png): camisa impresa alrededor del tubo, el texto corre hacia el sur.
var _marker_mats := {}


func _marker(key: String, z: float) -> void:
	var r: float = LINES[key][2]
	var tex := {"air": "r04_linea_aire", "water": "r04_linea_agua", "dren": "r04_linea_dren"}
	if not _marker_mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://textures/env/%s.png" % tex[key])
		mat.roughness = 0.5
		mat.uv1_scale = Vector3(1, 2, 1)
		_marker_mats[key] = mat
	var cm := CylinderMesh.new()
	cm.top_radius = r + 0.0025
	cm.bottom_radius = r + 0.0025
	cm.height = minf(0.75, TAU * r * 2.0)
	cm.radial_segments = 16
	cm.rings = 0
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = _marker_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := _line_pt(key, z - 0.3)
	var b := _line_pt(key, z + 0.3)
	var y := (b - a).normalized()
	var x := Vector3.UP.cross(y).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), _line_pt(key, z))
	m.add_child(mi)


## Toma de servicio T-01: aire y agua para mangueras, junto al portal del taller. Cada bajada sale de su
## linea con una copla de derivacion, pasa por detras de las lineas y baja pegada al muro hasta la valvula.
func _toma(z0: float) -> void:
	var ty := 1.25
	var d := 9.0
	for dy in [-0.35, 0.0, 0.35]:
		for dz in [-0.2, 0.1, 0.4]:
			d = minf(d, ed(z0 + dz, ty + dy))
	var wx := AX + d
	var n := put("gn_toma", Vector3(wx, fy0 + ty, z0), -PI * 0.5)
	keep_out.append([1, z0 + 0.1, ty + 0.25, 0.42, 0.75])
	m._inter(n, Vector3(0.7, 0.9, 0.3), Vector3(0.1, 0, 0.1), {"kind": "examine", "name": "Revisar la toma de servicio",
			"text": "Toma T-01, con una bajada de aire comprimido y otra de agua industrial. El manómetro del aire marca 6,8 bar, así que el compresor de superficie sigue funcionando aunque aquí abajo no haya luz.", "snd": "papel"}, false)
	for it in [["air", -0.12], ["water", 0.06]]:
		var key: String = it[0]
		var zt: float = z0 + float(it[1])
		var mp := _line_pt(key, zt)
		var dx := wx - 0.06
		var top := fy0 + ty + 0.55
		poly([mp, Vector3(dx, mp.y, zt), Vector3(dx, top, zt)], 0.022, key)
		if key == "air":
			along("gn_copla", _line_pt(key, zt - 0.2), _line_pt(key, zt + 0.2), mp, 1.0)
		else:
			along("gn_copla_pe", _line_pt(key, zt - 0.2), _line_pt(key, zt + 0.2), mp, 0.8)
	# tarjeta de revision colgada del gancho de la manguera, con su hoja escrita a mano
	var tg := put("gn_tarjeta", Vector3(wx - 0.125, fy0 + ty + 0.2, z0 + 0.3), -PI * 0.5)
	quad(tg, "r04_tarjeta", Vector2(0.05, 0.06), Vector3(0, -0.1, 0.0068))
	_poster_e("r04_toma_t01", z0 + 0.95, 1.5, Vector2(0.44, 0.29))
	# la manguera dejo su mancha de agua en el piso
	m._decal("decal_humedad", Vector3(wx - 0.5, fy0, z0 + 0.2), Vector3(0.9, 0.5, 1.3), Vector3.ZERO, 0.75, Color(0.55, 0.5, 0.46))


## Camino a->b que no atraviesa la roca: si el tramo recto choca, se agrega un punto intermedio corrido
## hacia el eje de la galeria.
func _route(a: Vector3, b: Vector3) -> Array:
	var out: Array = [a]
	if L.rock_hit(a, b) != null:
		var mid := (a + b) * 0.5
		for i in 6:
			mid.x += signf(AX - mid.x) * 0.08
			if L.rock_hit(a, mid) == null and L.rock_hit(mid, b) == null:
				break
		out.append(mid)
	out.append(b)
	return out


## Ramal al taller: aire y agua bajan por detras de las lineas al sur del portal y doblan la esquina hasta
## empalmar con las canerias de la estocada (tramo viejo, a 1,45 y 1,05 m).
func _ramal_taller(zd: float) -> void:
	var tap: Dictionary = m.run_tap.get("taller", {})
	var k := 0
	for key in ["air", "water"]:
		if not tap.has(key + "0"):
			continue
		var t: Vector3 = tap[key + "0"]
		var r: float = LINES[key][2]
		var zt := zd + 0.3 + 0.22 * k
		var mp := _line_pt(key, zt)
		var pl := _plane_at(zt)
		var dx := pl.x - 0.065
		var pts: Array = [mp, Vector3(dx, mp.y, zt), Vector3(dx, t.y, zt)]
		var corner := Vector3(dx, t.y, zd - 0.25)
		for q in _route(Vector3(dx, t.y, zt), corner).slice(1):
			pts.append(q)
		for q in _route(corner, t).slice(1):
			pts.append(q)
		poly(pts, r, key)
		if key == "air":
			along("gn_copla", _line_pt(key, zt - 0.2), _line_pt(key, zt + 0.2), mp, 1.0)
		else:
			along("gn_copla_pe", _line_pt(key, zt - 0.2), _line_pt(key, zt + 0.2), mp, 0.8)
		along("gn_copla", pts[pts.size() - 2], t, t, 1.0)
		# abrazadera a media bajada
		var my := (mp.y + t.y) * 0.5
		var dw := ed(zt, my - fy0)
		if dw < 2.4:
			seg(Vector3(dx, my, zt), Vector3(AX + dw + 0.02, my, zt), 0.012, "galv")
			along("gn_pera", Vector3(dx, my - 0.1, zt), Vector3(dx, my + 0.1, zt), Vector3(dx, my, zt), r / 0.05)
		k += 1


## Ramal de agua al comedor: sale de la linea al frente del portal, sube, cruza la boveda colgado de
## abrazaderas, entra a la estocada pegado a su muro sur y baja hasta la caneria vieja del lavadero.
func _ramal_comedor() -> void:
	var tap: Dictionary = m.run_tap.get("comedor", {})
	if not tap.has("water1"):
		return
	var t: Vector3 = tap["water1"]
	var r := 0.04
	var zc := clampf(t.z - 0.05, w_open.x + 0.5, w_open.y - 0.15)
	var mp := _line_pt("water", zc)
	var x1 := mp.x - 0.16
	var pts: Array = [mp, Vector3(x1, mp.y, zc)]
	var hang: Array = []
	for x in [x1, AX + 0.45, AX - 0.45, AX - 1.2, t.x + 0.9, t.x]:
		var zz := lerpf(zc, t.z, clampf((x1 - x) / maxf(0.01, x1 - t.x), 0.0, 1.0))
		var cy: float = m.ceil_at(x, zz)
		var p := Vector3(x, cy - 0.13, zz)
		pts.append(p)
		hang.append([p, cy])
	pts.append(t)
	poly(pts, r, "water")
	along("gn_copla_pe", _line_pt("water", zc - 0.2), _line_pt("water", zc + 0.2), mp, 0.8)
	along("gn_copla", pts[pts.size() - 2], t, t, 1.0)
	for h in hang:
		var p: Vector3 = h[0]
		m._batch("gn_pera", Transform3D(Basis(Vector3.UP, 0.0) * Basis.from_scale(Vector3.ONE * 0.8), p))
		seg(p + Vector3(0, 0.07, 0), Vector3(p.x, float(h[1]) + 0.03, p.z), 0.006, "galv")
	_marker_free(pts[3], pts[4])


func _marker_free(a: Vector3, b: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://textures/env/r04_linea_agua.png")
	mat.roughness = 0.5
	mat.uv1_scale = Vector3(1, 2, 1)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0425
	cm.bottom_radius = 0.0425
	cm.height = 0.5
	cm.radial_segments = 16
	cm.rings = 0
	cm.cap_top = false
	cm.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y := (b - a).normalized()
	var x := Vector3.BACK.cross(y).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	m.add_child(mi)


# ------------------------------------------------------------------ CABLES (muro oeste)
func _wall_w(z: float, y: float) -> float:        # x del shotcrete del muro oeste
	return AX - wd(z, y)


## Distancia al muro mas saliente bajo una placa de hw x hh: se mide en el centro y en las cuatro esquinas
## para que una placa plana sobre roca curva no quede con una esquina metida.
func _flat_d(side: int, z: float, y: float, hw: float, hh: float) -> float:
	var d := 99.0
	for o in [Vector2.ZERO, Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(-hw, hh), Vector2(hw, hh)]:
		d = minf(d, ed(z + o.x, y + o.y) if side > 0 else wd(z + o.x, y + o.y))
	return d


func _hook(z: float, hy: float) -> void:
	var d := minf(wd(z, hy), minf(wd(z, hy - 0.2), wd(z, hy - 0.38)))
	var xp := AX - d
	hooks.append([z, xp, hy])
	m._batch("gn_gancho", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(xp, fy0 + hy, z)))
	var dp := wd(z, hy)
	if dp < 2.4 and dp - d > 0.004:
		seg(Vector3(xp + 0.004, fy0 + hy, z), Vector3(AX - dp - 0.03, fy0 + hy, z), 0.008, "galv")
	keep_out.append([-1, z, hy - 0.2, 0.07, 0.3])


func _cable_pt(h: Array, key: String) -> Vector3:
	return Vector3(float(h[1]) + 0.075, fy0 + float(h[2]) + float(CABLES[key][0]), h[0])


## Cable entre dos puntos, con flecha y sin meterse en el relieve del muro.
func _span(a: Vector3, b: Vector3, key: String, sag_k := 0.03) -> void:
	var r: float = CABLES[key][1]
	var n := 6
	var prev := a
	var sag := a.distance_to(b) * sag_k
	for i in range(1, n + 1):
		var f := float(i) / n
		var p := a.lerp(b, f)
		p.y -= sin(f * PI) * sag
		if i < n:
			var d := wd(p.z, p.y - fy0)
			if d < 2.4:
				p.x = maxf(p.x, AX - d + r + 0.006)
		seg(prev, p, r, key)
		if i < n:
			ball(p, r, key)
		prev = p


func _cables() -> void:
	# cajas en los extremos: donde el muro oeste ya es el de la galeria
	var zn := Z0 + 0.5
	while zn < Z0 + 2.0 and wd(zn, 2.2) > 2.2:
		zn += 0.1
	zn += 0.45
	var zs := Z1 - 0.5
	while zs > Z1 - 2.0 and wd(zs, 2.2) > 2.2:
		zs -= 0.1
	zs -= 0.6
	# ganchos: cada 1,5 m en muro corrido; en las jambas del portal del comedor van mas altos
	var ja := w_open.x - 0.3
	var jb := w_open.y + 0.3
	var hi := minf(3.02, m.ceil_at(_wall_w(ja, 2.9) + 0.1, ja) - fy0 - 0.12)
	var z := zn + 0.75
	var n1 := maxi(1, int(round((ja - 1.3 - z) / 1.5)))
	for i in n1 + 1:
		_hook(lerpf(z, ja - 1.3, float(i) / n1), HOOK_Y)
	_hook(ja, hi)
	_hook(jb, hi)
	var z2 := jb + 1.3
	var n2 := maxi(1, int(round((zs - 0.75 - z2) / 1.5)))
	for i in n2 + 1:
		_hook(lerpf(z2, zs - 0.75, float(i) / n2), HOOK_Y)
	for key in CABLES:
		for i in hooks.size() - 1:
			_span(_cable_pt(hooks[i], key), _cable_pt(hooks[i + 1], key), key, 0.045 if float(hooks[i + 1][0]) - float(hooks[i][0]) > 2.0 else 0.025)
	# marca de los tres circuitos cerca de cada caja
	var first: Array = hooks[0]
	var last: Array = hooks[hooks.size() - 1]
	_end_box(zn, first, 1.0, "r04_caja_est")
	_end_box(zs, last, -1.0, "r04_caja_sub")
	_poster_w("r04_cables", zs - 1.6, 1.6, Vector2(0.34, 0.18))
	# acometida: del cable viejo del cruce (muro este, alto) cruza la boveda y entra por arriba a la caja sur
	var tap: Dictionary = m.run_tap.get("sur", {})
	var bx := _box_x(zs, 2.2)
	var top := Vector3(bx + 0.045, fy0 + 2.2 + 0.16, zs)
	if tap.has("cable"):
		var e0: Vector3 = tap["cable"]
		var up_y := minf(e0.y, m.ceil_at(bx + 0.3, zs) - 0.1)
		var dtop := wd(zs, up_y - fy0)
		var up := Vector3(AX - minf(dtop, 2.4) + 0.05, up_y, zs)
		var midy := (top.y + up.y) * 0.5
		var midp := Vector3(AX - wd(zs, midy - fy0) + 0.045, midy, zs)
		poly([top, midp, up], 0.02, "pow")
		var prev := up
		for i in range(1, 9):
			var f := i / 8.0
			var p := up.lerp(e0, f)
			p.y -= sin(f * PI) * 0.1
			var cy: float = m.ceil_at(p.x, p.z)
			p.y = minf(p.y, cy - 0.05)
			seg(prev, p, 0.02, "pow")
			if i < 8:
				ball(p, 0.02, "pow")
			if i in [3, 6]:
				seg(p + Vector3(0, 0.015, 0), Vector3(p.x, cy + 0.03, p.z), 0.004, "galv")      # pendola al techo
			prev = p
	var gl := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.024
	gm.bottom_radius = 0.028
	gm.height = 0.04
	gm.radial_segments = 8
	gl.mesh = gm
	gl.material_override = P.mats["M_steel_dark"]
	gl.position = Vector3(bx + 0.045, fy0 + 2.2 + 0.145, zs)
	m.add_child(gl)


func _box_x(z: float, y: float) -> float:
	var d := 9.0
	for dy in [-0.12, 0.0, 0.12]:
		for dz in [-0.1, 0.1]:
			d = minf(d, wd(z + dz, y + dy))
	return AX - d


## Caja de derivacion en un extremo: los tres cables bajan del gancho vecino y entran por los prensacables.
## toward = +1 si el gancho queda al sur de la caja, -1 si queda al norte.
func _end_box(z: float, hook: Array, toward: float, label: String) -> void:
	var by := 2.2
	var bx := _box_x(z, by)
	var n := put("gn_caja", Vector3(bx, fy0 + by, z), PI * 0.5)
	quad(n, label, Vector2(0.1, 0.04), Vector3(0, 0.06, 0.1028))
	keep_out.append([-1, z + toward * 0.15, by - 0.1, 0.32, 0.36])
	var order := ["pow", "luz", "com"]
	for i in 3:
		var key: String = order[i]
		var r: float = CABLES[key][1]
		var gz := z + toward * (0.06 - 0.06 * i)
		var out := 0.045 + 0.012 * i
		var h := _cable_pt(hook, key)
		var pts: Array = [h, Vector3(bx + out + 0.03, fy0 + by - 0.36 + 0.02 * i, gz + toward * 0.2),
				Vector3(bx + out, fy0 + by - 0.28, gz), Vector3(bx + 0.045, fy0 + by - 0.16, gz)]
		poly(pts, r, key)
	if toward > 0.0:
		# caja norte: un tubo conduit sube de la caja al techo y alimenta la estacion del pique
		var cy: float = m.ceil_at(bx + 0.05, z)
		var pts2: Array = [Vector3(bx + 0.045, fy0 + by + 0.13, z)]
		var y := by + 0.5
		while fy0 + y < cy - 0.05:
			pts2.append(Vector3(AX - minf(wd(z, y), 2.4) + 0.03, fy0 + y, z))
			y += 0.45
		pts2.append(Vector3(pts2[pts2.size() - 1].x, cy + 0.1, z))
		poly(pts2, 0.012, "galv")


# ------------------------------------------------------------------ LUZ
func _lights() -> void:
	var za := (e_open.x + e_open.y) * 0.5
	var zb := (w_open.x + w_open.y) * 0.5
	# [z, sombra]: salida de la estacion, portal del taller, portal del comedor, llegada al cruce
	for it in [[Z0 + 2.0, 0], [za, 1], [zb, 1], [Z1 - 2.6, 0]]:
		var z: float = it[0]
		var cy: float = m.ceil_at(AX - 0.2, z)
		var p := Vector3(AX - 0.2, cy - 0.45, z)
		var sl: SpotLight3D = m._net_light(p, cy, true, it[1])
		sl.light_color = Color(0.96, 0.97, 1.0)
		sl.spot_range = 9.5
		sl.spot_angle = 66.0
		lamps.append(p)
		_lamp_feed(p, z)
	# letreros de evacuacion a bateria (siguen prendidos sin energia), en el muro oeste bajo los cables
	for it in [[za + 3.4, "r04_evac_jaula"], [Z1 - 6.0, "r04_evac_refugio"]]:
		var z: float = _slot(-1, it[0], 1.98, 0.34, 0.2)
		var d := 9.0
		for dz in [-0.25, 0.0, 0.25]:
			d = minf(d, minf(wd(z + dz, 1.9), wd(z + dz, 2.1)))
		var pos := Vector3(AX - d, fy0 + 2.0, z)
		var n := put("gn_letrero_evac", pos, PI * 0.5)
		quad(n, it[1], Vector2(0.58, 0.2), Vector3(0, 0, 0.0835), 0.9)       # (25-11) 3 mm delante de la caja
		var l := OmniLight3D.new()
		l.light_color = Color(0.72, 1.0, 0.8)
		l.light_energy = 0.07
		l.omni_range = 2.2
		l.omni_attenuation = 1.5
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 26.0
		l.position = pos + Vector3(0.35, -0.05, 0)
		m.add_child(l)
		m.emerg.append([l, 0.07, 0, 0.0])


## Derivacion de una luminaria: caja bajo los cables, un chicote desde el circuito de alumbrado y el cable
## que sube por el muro y sigue la boveda hasta la bornera de la luminaria.
func _lamp_feed(lamp: Vector3, z: float) -> void:
	var zb := z
	if z > w_open.x - 0.9 and z < w_open.y + 0.9:
		zb = w_open.x - 1.0
	var by := 2.02
	zb = _slot(-1, zb + 0.12, by - 0.08, 0.3, 0.34) - 0.12
	var bx := _box_x(zb, by)
	var n := put("gn_caja", Vector3(bx, fy0 + by, zb), PI * 0.5)
	quad(n, "r04_caja_al", Vector2(0.1, 0.04), Vector3(0, 0.06, 0.1028))
	# chicote: del cable de alumbrado (a la altura del gancho) al prensacable central
	var hy := HOOK_Y
	var trunk := Vector3(bx + 0.075, fy0 + hy + float(CABLES["luz"][0]) - 0.02, zb + 0.13)
	for h in hooks:
		if absf(float(h[0]) - (zb + 0.13)) < 1.6:
			trunk.x = float(h[1]) + 0.075
			trunk.y = fy0 + float(h[2]) + float(CABLES["luz"][0]) - 0.012
	poly([trunk, Vector3(bx + 0.1, fy0 + by + 0.16, zb + 0.13), Vector3(bx + 0.1, fy0 + by - 0.2, zb + 0.13), Vector3(bx + 0.07, fy0 + by - 0.25, zb + 0.06), Vector3(bx + 0.045, fy0 + by - 0.16, zb)], 0.008, "luz")
	# subida por el muro (detras de los cables) y recorrido por la boveda
	var pts: Array = [Vector3(bx + 0.045, fy0 + by + 0.13, zb)]
	var y := by + 0.4
	var cyw: float = m.ceil_at(bx + 0.15, zb) - fy0
	while y < cyw - 0.1:
		pts.append(Vector3(AX - minf(wd(zb, y), 2.4) + 0.016, fy0 + y, zb))
		y += 0.3
	var end := Vector3(lamp.x, lamp.y + 0.08, lamp.z - 0.62)
	# cruza la boveda en linea recta frente a la caja y despues corre por el eje del techo hasta la luminaria
	var start_x: float = pts[pts.size() - 1].x + 0.1
	for i in 5:
		var x := lerpf(start_x, end.x, (i + 1) / 5.0)
		pts.append(Vector3(x, m.ceil_at(x, zb) - 0.014, zb))
	var nz := maxi(1, int(ceil(absf(end.z - zb) / 0.8)))
	for i in nz:
		var zz := lerpf(zb, end.z, (i + 1.0) / nz)
		pts.append(Vector3(end.x, m.ceil_at(end.x, zz) - 0.014, zz))
	pts.append(end)
	poly(pts, 0.007, "luz")


# ------------------------------------------------------------------ SENALETICA
func _signs() -> void:
	var za := (e_open.x + e_open.y) * 0.5
	# transito: velocidad a la salida de la estacion, bocina y cruce de equipos antes del portal del taller
	_poster_e("r04_vel10", Z0 + 3.4, 1.42, Vector2(0.4, 0.52))
	_poster_w("r04_cruce_equipos", e_open.x - 1.9, 1.62, Vector2(0.42, 0.54))
	_poster_w("r04_bocina", e_open.y + 1.4, 1.62, Vector2(0.4, 0.52))
	# galibo: cuelga del techo delante de las canerias que cruzan el portal
	var pl := _plane_at(za)
	L._poster("r04_galibo", Vector3(pl.x - 0.42, fy0 + BR_Y + pl.y - 0.62, za), -PI * 0.5, Vector2(0.9, 0.2))
	# estacion de aforo de ventilacion y su linea pintada en el shotcrete
	_poster_w("r04_aforo_v03", Z0 + 4.6, 1.55, Vector2(0.5, 0.37))
	# placas de progresiva (el cruce 4 tiene pintado PK 1+240)
	for it in [[42.0, "210"], [52.0, "220"], [62.0, "230"]]:
		_poster_w("r04_pk_" + String(it[1]), it[0], 1.1, Vector2(0.24, 0.1))
	# pizarra de avisos del turno, junto al portal del comedor (se puede leer)
	var zp := _slot(-1, w_open.x - 2.2, 1.5, 0.5, 0.34)      # lejos del quiebre del portal: el muro ahi es plano
	var pz: Node3D = L._poster("r04_pizarra", Vector3(AX - _flat_d(-1, zp, 1.5, 0.45, 0.3) + 0.03, fy0 + 1.5, zp), PI * 0.5, Vector2(0.9, 0.6))
	m._inter(pz, Vector3(0.9, 0.6, 0.12), Vector3.ZERO, {"kind": "examine", "name": "Leer la pizarra de avisos",
			"text": "Avisos del turno C: la tronadura de la frente G7 era a las 03:10 y nadie debía pasar la puerta de ventilación sin avisar por radio. Más abajo, con plumón rojo, alguien anotó que el sumidero sigue subiendo y que el agua sale tibia.", "snd": "papel"}, false)


func _poster_e(tex: String, z: float, y: float, size: Vector2) -> void:
	z = _slot(1, z, y, size.x * 0.5 + 0.06, size.y * 0.5 + 0.06)
	L._poster(tex, Vector3(AX + _flat_d(1, z, y, size.x * 0.5, size.y * 0.5) - 0.03, fy0 + y, z), -PI * 0.5, size)


func _poster_w(tex: String, z: float, y: float, size: Vector2) -> void:
	z = _slot(-1, z, y, size.x * 0.5 + 0.06, size.y * 0.5 + 0.06)
	L._poster(tex, Vector3(AX - _flat_d(-1, z, y, size.x * 0.5, size.y * 0.5) + 0.03, fy0 + y, z), PI * 0.5, size)


# ------------------------------------------------------------------ PERNOS DE ANCLAJE
## Malla de pernos de 1,2 m al tresbolillo en muros y boveda: cada planchuela se orienta con la normal real
## del shotcrete (tres rayos) y no se pone donde hay una mensula, una caja o un letrero.
func _bolts() -> void:
	var n := 0
	var row := 0
	for y in [0.95, 2.15]:
		for side in [1, -1]:
			var dir: Vector3 = Vector3.RIGHT * float(side)
			var z := Z0 + 0.7 + (0.6 if row % 2 == 1 else 0.0)
			while z < Z1 - 0.3:
				if _free(side, z, y, 0.1, 0.1):
					n += _bolt(Vector3(AX, fy0 + y, z), dir, Vector3.UP)
				z += 1.2
			row += 1
	for xo in [-1.15, 0.0, 1.15]:
		var z := Z0 + 0.7 + (0.6 if row % 2 == 1 else 0.0)
		while z < Z1 - 0.3:
			var ok := true
			for lp in lamps:
				if absf((lp as Vector3).z - z) < 0.9 and absf(xo) < 0.6:
					ok = false
			if ok:
				n += _bolt(Vector3(AX + xo, fy0 + 1.5, z), Vector3.UP, Vector3.BACK)
			z += 1.2
		row += 1
	print("GALERIA NORTE: %d pernos" % n)


## Espacio libre en un muro (1 este, -1 oeste): cada cosa montada reserva un rectangulo (z, y, medio ancho,
## medio alto) y nada nuevo se pone encima de otra cosa ni dentro de un portal.
func _free(side: int, z: float, y: float, hw := 0.1, hh := 0.1) -> bool:
	var op := e_open if side == 1 else w_open
	if z + hw > op.x - 0.25 and z - hw < op.y + 0.25:
		return false
	for k in keep_out:
		if int(k[0]) != side:
			continue
		var khw: float = float(k[3]) * 0.75 if k.size() == 4 else float(k[3])
		var khh: float = float(k[3]) * 0.6 if k.size() == 4 else float(k[4])
		if absf(z - float(k[1])) < hw + khw and absf(y - float(k[2])) < hh + khh:
			return false
	return true


## Busca el lugar libre mas cercano a z (se corre de a 10 cm hacia ambos lados) y lo reserva.
func _slot(side: int, z: float, y: float, hw: float, hh: float) -> float:
	var best := z
	for i in 60:
		var off := 0.1 * ((i + 1) / 2) * (1.0 if i % 2 == 1 else -1.0)
		var zz := z + off
		if zz - hw < Z0 + 0.7 or zz + hw > Z1 - 0.6:
			continue
		if _free(side, zz, y, hw, hh):
			best = zz
			break
	keep_out.append([side, best, y, hw, hh])
	return best


func _bolt(from: Vector3, dir: Vector3, up: Vector3) -> int:
	var h0 = L.rock_hit(from, from + dir * 3.2)
	if h0 == null or from.distance_to(h0) > 2.6:
		return 0
	var t1 := up
	var t2 := dir.cross(up).normalized()
	var h1 = L.rock_hit(from + t1 * 0.07, from + t1 * 0.07 + dir * 3.2)
	var h2 = L.rock_hit(from + t2 * 0.07, from + t2 * 0.07 + dir * 3.2)
	var nrm := -dir
	if h1 != null and h2 != null:
		var c: Vector3 = ((h1 as Vector3) - (h0 as Vector3)).cross((h2 as Vector3) - (h0 as Vector3)).normalized()
		if c.dot(-dir) < 0.0:
			c = -c
		if c.dot(-dir) > 0.6:
			nrm = c
	var bx := up.cross(nrm).normalized()
	var by := nrm.cross(bx).normalized()
	m._batch("gn_perno", Transform3D(Basis(bx, by, nrm) * Basis.from_scale(Vector3(0.85, 0.85, 0.85)), (h0 as Vector3) - nrm * 0.004), O["perno"], "p")
	return 1


# ------------------------------------------------------------------ HISTORIA (solo hechos del guion)
func _story() -> void:
	var za := (e_open.x + e_open.y) * 0.5
	# huellas del scoop por el eje y la curva hacia el taller, donde el equipo quedo en mantencion
	for i in 10:
		var z := Z0 + 1.5 + i * 3.0
		m._decal("decal_huellas", Vector3(AX + 0.25, fy0, z), Vector3(3.2, 0.6, 1.1), Vector3(0, PI * 0.5, 0), 0.8)
	m._decal("decal_huellas", Vector3(AX + 1.3, fy0, za - 0.2), Vector3(2.6, 0.6, 1.1), Vector3(0, 0.5, 0), 0.75)
	m._decal("decal_aceite", Vector3(AX + 0.9, fy0, za + 0.3), Vector3(0.8, 0.5, 0.6), Vector3(0, 1.1, 0), 0.6)
	# seis pares de botas hacia el sur por el lado oeste (la pasada peatonal), y ninguna de vuelta
	var z := Z0 + 3.7
	while z < Z1 - 2.0:
		var dc: Decal = m._decal("r04_huellas_botas", Vector3(AX - 0.55, fy0, z), Vector3(2.0, 0.5, 5.33), Vector3(0, PI, 0), 0.6)
		dc.distance_fade_enabled = true
		dc.distance_fade_begin = 16.0
		dc.distance_fade_length = 6.0
		z += 5.33
	# retumbo de las 03:12: una grieta nueva en el muro oeste, shotcrete desprendido sobre las huellas y polvo
	var zc := _slot(-1, Z1 - 7.4, 1.45, 0.6, 0.45)
	var wx := _wall_w(zc, 1.5)
	var gd := Decal.new()
	gd.texture_albedo = load("res://textures/env/r04_grieta.png")
	gd.size = Vector3(1.5, 0.5, 0.75)
	gd.albedo_mix = 0.95
	gd.upper_fade = 0.3
	gd.lower_fade = 0.3
	m.add_child(gd)
	var ga := Vector3(0, 0.3, 1.0).normalized()
	gd.global_transform = Transform3D(Basis(ga, Vector3.RIGHT, ga.cross(Vector3.RIGHT)), Vector3(wx + 0.1, fy0 + 1.5, zc))
	# lajas de shotcrete: trozos irregulares y planos (misma textura del muro), en una sola MultiMesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 312
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = L.boulder_mesh(312, 1.0)
	mm.instance_count = 34
	for i in 34:
		var sc := rng.randf_range(0.018, 0.075) * (1.6 if i < 4 else 1.0)
		var px := wx + 0.1 + absf(rng.randfn(0.0, 0.3))
		var pz := zc + rng.randfn(0.0, 0.4)
		var bs := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.22, 0.4), sc * rng.randf_range(0.6, 1.0)))
		mm.set_instance_transform(i, Transform3D(bs, Vector3(px, L.floor_y(px, pz) + sc * 0.06, pz)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m.M["shot"]
	mmi.visibility_range_end = 32.0
	m.add_child(mmi)
	m._decal("decal_calcita", Vector3(wx + 0.45, fy0, zc), Vector3(1.3, 0.5, 1.7), Vector3(0, 0.3, 0), 0.4, Color(0.74, 0.72, 0.68))
	var sb := StaticBody3D.new()
	sb.position = Vector3(wx + 0.35, fy0 + 0.5, zc)
	m.add_child(sb)
	var holder := Node3D.new()
	sb.add_child(holder)
	m._inter(holder, Vector3(0.9, 1.4, 1.3), Vector3(0, 0.3, 0), {"kind": "examine", "name": "Mirar la grieta",
			"text": "Una grieta nueva cruza el hormigón proyectado, y las lajas que soltó cayeron encima de las huellas de botas. El polvo todavía no se asienta, así que esto se abrió después de que el turno pasara hacia el sur.", "snd": "papel"}, false)
	# marca de topografia en el piso, al pie de la placa de progresiva del medio
	var zk := _slot(1, Z1 - 9.0, 1.2, 0.35, 0.15)
	m._wall_spray("spray_ok", Vector3(AX + ed(zk, 1.2), fy0 + 1.2, zk), Vector3.LEFT, 0.6)


# ------------------------------------------------------------------ CUNETA, GRAVILLA Y PIEDRAS
## Cuneta al pie del muro oeste: el agua de las filtraciones corre hacia el sur (al sumidero) por una canaleta
## entre el muro y el borde de marina compactada que deja la pala al perfilar el piso. En el portal del comedor
## pasa bajo una plancha de acero. Gravilla y piedras chicas al pie de los muros y unas pocas sueltas en la
## huella del scoop (las que bota el balde); en la pasada peatonal casi nada.
const DITCH_W := 0.3
const WATER_SH := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec3 a = texture(nrm, UV * vec2(1.3, 0.9) + vec2(0.0, -TIME * 0.32)).rgb;
	vec3 b = texture(nrm, UV * vec2(2.1, 1.7) + vec2(0.31, -TIME * 0.19)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.7;
	// agua turbia poco profunda: se ve el fondo barroso y, de canto, el brillo de las luminarias
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.045, 0.04, 0.032), vec3(0.3, 0.28, 0.25), fr);
	ROUGHNESS = 0.02;
	SPECULAR = 0.8;
	ALPHA = mix(0.55, 0.9, fr);
}
"""


## Distancia del eje al muro a 8 cm del piso local (la galeria tiene pendiente: fy0 no sirve en los extremos).
func _foot_d(z: float, side: float) -> float:
	return m._side_d(Vector3(AX, 0, z), L.floor_y(AX, z) + 0.08, Vector3.RIGHT * side)


func _dirt() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	# 1) linea de la cuneta: x del muro oeste cada 20 cm; en el portal se interpola y se suaviza todo
	var zs: Array = []
	var xs: Array = []
	var z := Z0 + 0.1
	while z <= Z1 - 0.1:
		zs.append(z)
		var d := _foot_d(z, -1.0)
		var gap := z > w_open.x - 0.15 and z < w_open.y + 0.15
		xs.append(NAN if gap or d > 3.2 else AX - d)
		z += 0.2
	var n := zs.size()
	for i in n:
		if not is_nan(xs[i]):
			continue
		var a := i - 1
		while a >= 0 and is_nan(xs[a]):
			a -= 1
		var b := i + 1
		while b < n and is_nan(xs[b]):
			b += 1
		if a < 0 and b >= n:
			return
		xs[i] = xs[b] if a < 0 else (xs[a] if b >= n else lerpf(xs[a], xs[b], float(i - a) / float(b - a)))
	var sx: Array = []
	for i in n:
		var acc := 0.0
		var cnt := 0
		for k in range(maxi(0, i - 3), mini(n, i + 4)):
			acc += float(xs[k])
			cnt += 1
		sx.append(acc / cnt)
	# 2) agua: lamina que entra al pie curvo del muro (el borde oeste queda bajo la roca) hasta el borde
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bs := SurfaceTool.new()
	bs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var under := func(zz: float) -> bool: return zz > w_open.x - 0.05 and zz < w_open.y + 0.05
	for i in n - 1:
		var q: Array = []
		for j in [i, i + 1]:
			var xw: float = sx[j]
			var zz: float = zs[j]
			var gy: float = L.floor_y(xw + DITCH_W + 0.12, zz)
			var wy := gy + (0.028 if not under.call(zz) else -0.02)
			q.append([Vector3(xw - 0.1, wy, zz), Vector3(xw + DITCH_W + 0.02, wy, zz), zz])
		for t in [[q[0][0], q[0][1], q[1][1]], [q[0][0], q[1][1], q[1][0]]]:
			for v: Vector3 in t:
				ws.set_normal(Vector3.UP)
				ws.set_uv(Vector2((v.x - float(sx[i])) / DITCH_W, v.z))
				ws.add_vertex(v)
	# 3) borde de marina compactada: perfil redondeado de 22 cm de ancho y 4-7 cm de alto, se corta en el portal
	var prof := 6
	var rows: Array = []
	for i in n:
		var zz: float = zs[i]
		var hk := 1.0
		for e in [w_open.x - 0.15, w_open.y + 0.15]:
			hk = minf(hk, clampf(absf(zz - e) / 0.4, 0.0, 1.0))
		if under.call(zz) or (zz > w_open.x - 0.15 and zz < w_open.y + 0.15):
			hk = 0.0
		hk = minf(hk, clampf((zz - Z0) / 0.5, 0.0, 1.0))
		var hh := (0.07 + 0.025 * sin(zz * 1.7) * sin(zz * 0.53 + 1.0)) * hk
		var row: Array = []
		for k in prof + 1:
			var tt := float(k) / prof
			var x: float = float(sx[i]) + DITCH_W - 0.04 + tt * 0.26
			var y: float = L.floor_y(x, zz) - 0.012 + hh * pow(sin(PI * tt), 0.75)
			row.append(Vector3(x, y, zz))
		rows.append(row)
	for i in n - 1:
		for k in prof:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][k + 1]
			var c: Vector3 = rows[i + 1][k + 1]
			var d: Vector3 = rows[i + 1][k]
			for v in [a, c, b, a, d, c]:
				bs.set_uv(Vector2(v.x, v.z))
				bs.add_vertex(v)
	bs.index()
	bs.generate_normals()
	var wmat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SH
	wmat.shader = sh
	wmat.set_shader_parameter("nrm", load("res://textures/env/mud_n.png"))
	var marina: StandardMaterial3D = (L.mats["ground"] as StandardMaterial3D).duplicate()
	marina.albedo_color = Color(0.78, 0.74, 0.68)       # marina seca y compactada, mas gris que la huella
	for pr in [[ws.commit(), wmat], [bs.commit(), marina]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pr[0]
		mi.material_override = pr[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
	# plancha de paso sobre la cuneta en el portal del comedor (apoyada en el piso a ambos lados)
	var zp := (w_open.x + w_open.y) * 0.5
	var ip := clampi(int((zp - Z0 - 0.1) / 0.2), 0, n - 1)
	var xp: float = float(sx[ip]) + DITCH_W * 0.5 - 0.03
	var py: float = L.floor_y(xp + 0.3, zp)
	m._flat_box(Vector3(DITCH_W + 0.22, 0.012, w_open.y - w_open.x + 0.5), Vector3(xp, py + 0.006, zp), P.mats["M_galv"])
	# barro humedo al costado de la cuneta
	z = Z0 + 1.5
	while z < Z1 - 1.0:
		var ix := clampi(int((z - Z0 - 0.1) / 0.2), 0, n - 1)
		m._decal("decal_humedad", Vector3(float(sx[ix]) + 0.3, L.floor_y(AX, z), z), Vector3(0.9, 0.5, 3.2), Vector3(0, rng.randf_range(-0.1, 0.1), 0), 0.55, Color(0.55, 0.5, 0.45))
		z += 3.0
	# 4) gravilla y piedras: una sola MultiMesh de canto rodado deformado (no esferas de 7 lados)
	var tr: Array = []
	var put_stone := func(x: float, zz: float, s: float, sink: float) -> void:
		var bas := Basis.from_euler(Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)) * Basis.from_scale(Vector3(s, s * rng.randf_range(0.5, 0.75), s * rng.randf_range(0.75, 1.1)))
		tr.append(Transform3D(bas, Vector3(x, L.floor_y(x, zz) + s * sink, zz)))
	var size_of := func() -> float:
		var r := rng.randf()
		return rng.randf_range(0.01, 0.02) if r < 0.3 else (rng.randf_range(0.02, 0.05) if r < 0.82 else rng.randf_range(0.05, 0.11))
	for i in 520:                                     # pie del muro este (fuera del portal del taller)
		var zz := rng.randf_range(Z0 + 0.3, Z1 - 0.3)
		if zz > e_open.x - 0.1 and zz < e_open.y + 0.1:
			continue
		var d := _foot_d(zz, 1.0)
		if d > 3.2:
			continue
		put_stone.call(AX + d - 0.03 - absf(rng.randfn(0.0, 0.2)), zz, size_of.call(), 0.2)
	for i in 380:                                     # sobre y detras del borde de la cuneta
		var ix := rng.randi_range(0, n - 1)
		var zz: float = float(zs[ix]) + rng.randf_range(-0.1, 0.1)
		if zz > w_open.x - 0.2 and zz < w_open.y + 0.2:
			continue
		put_stone.call(float(sx[ix]) + DITCH_W + 0.26 + absf(rng.randfn(0.0, 0.22)), zz, size_of.call(), 0.25)
	for i in 40:                                      # en el fondo de la cuneta, medio tapadas por el agua
		var ix := rng.randi_range(0, n - 1)
		var zz: float = zs[ix]
		if zz > w_open.x - 0.3 and zz < w_open.y + 0.3:
			continue
		put_stone.call(float(sx[ix]) + rng.randf_range(0.06, DITCH_W - 0.04), zz, rng.randf_range(0.015, 0.04), 0.1)
	for i in 140:                                     # sueltas en la huella del scoop (gravilla y alguna mas grande)
		put_stone.call(AX + rng.randf_range(-0.1, 1.4), rng.randf_range(Z0 + 0.3, Z1 - 0.3), rng.randf_range(0.008, 0.03) if rng.randf() < 0.85 else rng.randf_range(0.04, 0.07), 0.25)
	for i in 14:                                      # bolones caidos antes del shotcrete, medio enterrados al pie
		var zz := rng.randf_range(Z0 + 1.0, Z1 - 1.0)
		var side := 1.0 if rng.randf() < 0.6 else -1.0
		if (zz > e_open.x - 0.5 and zz < e_open.y + 0.5) or (zz > w_open.x - 0.5 and zz < w_open.y + 0.5):
			continue
		var d := _foot_d(zz, side)
		if d > 3.2:
			continue
		var x := AX + side * (d - 0.12) if side > 0 else float(sx[clampi(int((zz - Z0 - 0.1) / 0.2), 0, n - 1)]) + DITCH_W + 0.45
		put_stone.call(x, zz, rng.randf_range(0.11, 0.2), -0.1)
	# la gravilla (menos de 3,5 cm) usa una malla de 36 triangulos y se deja de dibujar a 18 m; solo las piedras
	# que se ven de cerca llevan el canto rodado detallado (antes todo junto sumaba 240 mil triangulos)
	var lo := SphereMesh.new()
	lo.radius = 1.0
	lo.height = 2.0
	lo.radial_segments = 6
	lo.rings = 3
	var stone: StandardMaterial3D = (L.mats["rock"] as StandardMaterial3D).duplicate()
	stone.albedo_color = Color(0.95, 0.95, 0.93)
	for grp in [[lo, 18.0, true], [L.boulder_mesh(77, 1.0), 32.0, false]]:
		var sel: Array = []
		for t3: Transform3D in tr:
			if (t3.basis.get_scale().x < 0.035) == bool(grp[2]):
				sel.append(t3)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grp[0]
		mm.instance_count = sel.size()
		for i in sel.size():
			mm.set_instance_transform(i, sel[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = stone
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = float(grp[1])
		m.add_child(mmi)
	print("GALERIA NORTE: cuneta %.1f m, piedras %d" % [zs[n - 1] - zs[0], tr.size()])


# ------------------------------------------------------------------ VENTILADOR AUXILIAR (sur del cruce 4)
## El ducto de la galeria 7 ya no viene desde el pique: nace en un ventilador auxiliar colgado al entrar al
## tramo sur, que toma el aire fresco que baja por esta galeria y lo empuja por la manga hasta la frente.
func _fan_south() -> void:
	var tap: Dictionary = m.run_tap.get("sur", {})
	if not tap.has("duct"):
		return
	var dp: Vector3 = tap["duct"]
	var start := dp + Vector3(0, 0, -1.5)
	var org := start + Vector3(0, 0, -1.31)
	m._batch("gn_ventilador_aux", Transform3D(Basis(Vector3.UP, -PI * 0.5), org))
	for lx in [-0.4, 0.4]:
		var p := org + Vector3(0, 0.55, lx)
		var cy: float = m.ceil_at(p.x, p.z)
		seg(p, Vector3(p.x, cy + 0.03, p.z), 0.008, "galv")
		m._flat_box(Vector3(0.12, 0.012, 0.12), Vector3(p.x, cy - 0.006, p.z), P.mats["M_galv"])
	# alimentacion: de la caja de bornes sube al techo y va al cable del muro este
	if tap.has("cable"):
		var e0: Vector3 = tap["cable"]
		var b := org + Vector3(0.115, 0.5, 0.15)
		var cyb: float = m.ceil_at(b.x + 0.3, b.z)
		var tgt := Vector3(e0.x, minf(e0.y, m.ceil_at(e0.x, b.z) - 0.1), b.z)
		var pts: Array = [b, Vector3(b.x + 0.3, cyb - 0.03, b.z)]
		for q in _route(pts[1], tgt).slice(1):
			pts.append(q)
		poly(pts, 0.012, "pow")
	L._sign("VENTILADOR AUXILIAR VA-7\nMANGA A FRENTE G7", Vector3(AX + minf(m._side_d(Vector3(AX, 0, org.z + 2.6), fy0 + 1.7, Vector3.RIGHT), 2.4) - 0.03, fy0 + 1.7, org.z + 2.6), -PI * 0.5, Color(0.15, 0.15, 0.15), 40, 0.0011, true, "wall")
