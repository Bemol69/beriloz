extends Node3D
## Nivel fijo (disenado a mano con una lista de galerias y salas): instalaciones + nivel -640.
## La roca es una malla continua deformada por ruido; la colision usa esa misma malla.

const CELL := 3.0
var GW := 52
var GH := 52
const SUB := 8                 # divisiones por celda (antes 5: las esquinas redondeadas se veian facetadas)
# tipo de celda -> [alto del techo, irregularidad de la roca, desnivel del piso]
const INFO := {
	"k": [3.4, 0.0, 0.0],      # instalaciones de concreto
	":": [3.5, 0.45, 0.0],     # galeria de transporte (rieles, ampolletas)
	".": [3.1, 0.5, 0.0],      # galeria secundaria
	"t": [3.0, 0.4, 0.0],      # labor antigua entibada con madera
	"n": [2.9, 0.7, 0.0],      # abertura natural estrecha
	"R": [4.2, 0.45, 0.0],     # sala trabajada (iluminada)
	"O": [5.2, 0.65, 0.0],     # caseron antiguo (sin luz)
	"C": [8.5, 0.85, 0.0],     # caverna natural
	"W": [8.5, 0.85, -0.85],   # laguna dentro de la caverna
	"w": [3.3, 0.6, -0.75],    # galeria inundada (agua a la rodilla)
	"D": [3.4, 0.3, -1.45],    # pozo inundado: agua hasta el torso
	"m": [3.2, 0.5, -0.12],    # barro
	# --- nivel -640 moderno (rework 2026-11-16): hormigon proyectado con malla y pernos
	"E": [4.6, 0.16, 0.0],     # estacion del pique
	"G": [4.1, 0.16, 0.0],     # galeria principal de transporte
	"S": [3.7, 0.18, 0.0],     # estocada / galeria secundaria con shotcrete
	"T": [4.6, 0.16, 0.0],     # sala trabajada con shotcrete (taller, comedor, subestacion...)
	"x": [3.7, 0.18, -0.7],    # sumidero: agua a la rodilla entre muros de shotcrete
	"X": [3.9, 0.18, -1.4],    # pozo del sumidero: agua al torso
	"F": [4.3, 0.55, 0.0],     # frente de la galeria 7 (roca recien tronada)
	"g": [1.4, 0.32, 0.0],     # grieta: solo se pasa agachado
}
const SHOT := ["E", "G", "S", "T", "x", "X"]
## altura libre minima por tipo (la grieta se pasa agachado: capsula de 1,1 m)
const CLEAR_OF := {"g": 1.24}
## bovedas: cuanto baja el techo junto a los muros (galerias modernas con perfil de arco)
const ARCH_OF := {"E": 0.0, "G": 0.14, "S": 0.14, "T": 0.0, "x": 0.1, "X": 0.1, "F": 0.08, ".": 0.1, ":": 0.1, "g": 0.06}

var world
var zone := 1                  # 1 = nivel -640 (instalaciones + mina), 2 = galerias antiguas bajo el pique ciego
var g := []
var ceilg := []
var occ2 := []                 # ocupacion suavizada por celda (1 abierto, 0 roca) para redondear la planta
const CLEAR := 2.45            # altura libre minima sobre el piso (capsula 1.75 m + margen)
var ampg := []
var clearg := []               # altura libre minima por celda (CLEAR, o menos en la grieta)
var archg := []                # cuanto se cierra la boveda junto a los muros
var flog := []
var open_cells: Array[Vector2i] = []
var mm := {}
var mats := {}
var bulbs := []                # [luz, energia, fase, modo(0 normal,1 parpadea), material]
var rng := RandomNumberGenerator.new()
var na := FastNoiseLite.new()
var nb := FastNoiseLite.new()
var nc := FastNoiseLite.new()
var nd := FastNoiseLite.new()
var door: StaticBody3D
var water_mat: ShaderMaterial
var water_mats: Array = []
var robots := {}
const Props = preload("res://game/props.gd")
var props: Props
var base
var timber_i := 0
var floor_holes: Array = []   # [Vector2 centro, radio]: el piso se abre (pozo de la escalera en la camara natural)
var ceil_holes: Array = []    # Rect2 en planta (x, z) donde el techo de roca se abre (pique de la jaula)
var batch := {}               # nombre|variante -> [transforms]; se vuelcan como MultiMesh al final


func _bt(name: String, xf: Transform3D, over_key := "") -> void:
	var k := name + "|" + over_key
	if not batch.has(k):
		batch[k] = []
	batch[k].append(xf)


func _flush_batches() -> void:
	var overs := {"": {}, "rust": {"M_steel": mats["rust"], "M_steel_dark": mats["rust"]}, "pipe": {"M_steel": mats["rust"]},
			"air": {"M_steel": props.paint(Color("C99B50"), 0.5, 1.2)}, "old": {"M_steel": old_paint}}
	for k in batch:
		var parts: PackedStringArray = String(k).split("|")
		var small: bool = parts[0] in ["fleje", "mensula", "tapon"]
		for xs in _by_chunk(batch[k]):
			var mmi := props.multi(parts[0], self, xs, overs.get(parts[1], {}), not small)
			# detalle chico: no se dibuja lejos (no se distingue a esa distancia)
			mmi.visibility_range_end = 40.0 if small else 80.0
			mmi.visibility_range_end_margin = 4.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
var old_paint: StandardMaterial3D
const WATER_Y := -0.32
const WET := ["w", "W", "D", "x", "X"]


# ------------------------------------------------------------------ MAPA
func carve(x0: int, z0: int, x1: int, z1: int, t: String) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			g[z][x] = t


func _layout() -> void:
	for z in GH:
		var row := []
		for x in GW:
			row.append("#")
		g.append(row)
	# --- instalaciones
	# la estacion operativa (base.gd) se construye a mano; estas celdas solo marcan su piso de concreto
	carve(1, 1, 5, 4, "k")          # sala de cuatro sectores (14 x 10 m)
	carve(4, 5, 6, 7, "k")          # corredor, compuerta y sala del pique
	# --- nivel -640 (rework 2026-11-16): faena moderna con shotcrete; ver mine640.gd
	carve(25, 9, 29, 11, "E")       # estacion del pique (llega la jaula)
	ceil_holes.append(Rect2(79.05, 24.85, 3.9, 3.8))   # boca del pique sobre la estacion (ver mine640._station)
	floor_holes.append([Vector2(9.0, 125.4), 1.2])     # (19-11) pozo de la escalera de madera (mine640._deep_scene)
	carve(27, 12, 27, 21, "G")      # galeria de transporte, tramo norte
	carve(28, 14, 30, 14, "S")      # estocada al taller
	carve(31, 12, 35, 16, "T")      # taller de mantencion (scoop, banco, picota)
	carve(24, 17, 26, 17, "S")      # estocada al comedor
	carve(20, 16, 23, 18, "T")      # comedor subterraneo y gruta de Santa Barbara
	carve(26, 22, 28, 24, "T")      # cruce 4
	carve(23, 23, 25, 23, "S")      # estocada a la camara refugio
	carve(19, 22, 22, 24, "T")      # nicho de la camara refugio
	carve(29, 23, 31, 23, "S")      # estocada a la subestacion
	carve(32, 22, 35, 24, "T")      # subestacion electrica
	carve(36, 23, 41, 23, "S")      # galeria de ventilacion (ventilador principal)
	carve(34, 25, 34, 27, "x")      # bajada al sumidero
	carve(33, 28, 36, 30, "x")      # sumidero con las bombas de achique
	carve(33, 30, 33, 30, "X")
	carve(27, 25, 27, 37, "G")      # galeria de transporte, tramo sur
	carve(24, 29, 26, 29, "S")      # estocada al container de geologia
	carve(20, 28, 23, 30, "T")      # container de geologia
	carve(28, 34, 28, 34, "S")      # estocada al polvorin
	carve(29, 33, 31, 35, "T")      # polvorin
	carve(23, 37, 26, 37, "S")      # galeria 7 (puerta de ventilacion en x 24)
	carve(21, 37, 22, 37, ".")      # galeria 7: roca sin fortificar
	# la galeria 7 corto una caverna natural: laguna, agua a la rodilla, barro y espeleotemas
	carve(14, 33, 20, 41, "C")
	carve(15, 33, 19, 35, "W")      # laguna (oscura y quieta)
	carve(16, 34, 18, 34, "D")
	carve(15, 37, 20, 38, "w")      # el paso: agua a la rodilla
	carve(17, 38, 17, 38, "D")      # un hoyo: el piso cede, agua al torso
	carve(14, 39, 15, 40, "m")      # barro
	carve(13, 37, 13, 38, "m")      # barro a la salida, hacia la frente
	carve(9, 36, 12, 38, "F")       # frente de la galeria 7
	carve(3, 37, 8, 37, "g")        # grieta abierta a picota detras de la frente
	carve(3, 38, 3, 40, "g")
	carve(2, 41, 4, 42, "n")        # camara natural donde termina la grieta
	for z in GH:
		for x in GW:
			if g[z][x] != "#":
				open_cells.append(Vector2i(x, z))


func t(x: int, z: int) -> String:
	if x < 0 or z < 0 or x >= GW or z >= GH:
		return "#"
	return g[z][x]


func is_open(x: int, z: int) -> bool:
	return t(x, z) != "#"


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / CELL), 0, GW - 1), clampi(roundi(p.z / CELL), 0, GH - 1))


func type_at(p: Vector3) -> String:
	if zone == 1 and p.z < 2.2 and p.z > -56.0 and p.x > 7.6 and p.x < 14.0:
		return "k"                 # pasillo de acceso (base/corridor.gd): fuera de la grilla de la mina
	var c := cell_of(p)
	return g[c.y][c.x]


## Profundidad del agua bajo el punto (0 si esta seco). Considera las orillas de la lamina de agua.
func water_depth(p: Vector3) -> float:
	var c := cell_of(p)
	var near := false
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if t(c.x + dx, c.y + dz) in WET:
				near = true
	if not near:
		return 0.0
	return maxf(0.0, WATER_Y - floor_y(p.x, p.z))


func center(cx: int, cz: int) -> Vector3:
	return Vector3(cx * CELL, flog[cz][cx], cz * CELL)


## Amplitud del espacio alrededor (0 angosto .. 1 sala enorme): controla el eco.
func openness(p: Vector3) -> float:
	var c := cell_of(p)
	var n := 0
	var hs := 0.0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var tt := t(c.x + dx, c.y + dz)
			if tt != "#":
				n += 1
				hs += float(INFO[tt][0])
	if n == 0:
		return 0.0
	var k := clampf((float(n) / 49.0) * 1.5 * (hs / n) / 5.0, 0.0, 1.0)
	return 0.05 if type_at(p) == "k" else k


func _fields() -> void:
	for z in GH:
		var rc := []
		var ra := []
		var rf := []
		for x in GW:
			var tt: String = g[z][x]
			if tt != "#":
				rc.append(float(INFO[tt][0]))
				ra.append(float(INFO[tt][1]))
				rf.append(float(INFO[tt][2]))
			else:
				var mn := 99.0
				var am := 0.0
				var fs := 0.0
				var n := 0
				for dz in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nt := t(x + dx, z + dz)
						if nt != "#":
							mn = minf(mn, float(INFO[nt][0]))
							am = maxf(am, float(INFO[nt][1]))
							fs += float(INFO[nt][2])
							n += 1
				rc.append(mn * 0.7 if n > 0 else 3.0)
				ra.append(am)
				rf.append(fs / n * 0.3 if n > 0 else 0.0)
		ceilg.append(rc)
		ampg.append(ra)
		flog.append(rf)
		var rcl := []
		var rar := []
		for x in GW:
			var tt2: String = g[z][x]
			if tt2 != "#":
				rcl.append(float(CLEAR_OF.get(tt2, CLEAR)))
				rar.append(float(ARCH_OF.get(tt2, 0.12)))
			else:
				var mc := 99.0
				var ma := 0.0
				for dz in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var nt2 := t(x + dx, z + dz)
						if nt2 != "#":
							mc = minf(mc, float(CLEAR_OF.get(nt2, CLEAR)))
							ma = maxf(ma, float(ARCH_OF.get(nt2, 0.12)))
				rcl.append(mc if mc < 90.0 else CLEAR)
				rar.append(ma)
		clearg.append(rcl)
		archg.append(rar)
	# ocupacion suavizada: 0.6 propia + 0.1 por vecino (simetrica: los muros rectos no se mueven)
	for z in GH:
		var row := []
		for x in GW:
			var o := 1.0 if is_open(x, z) else 0.0
			var nb := 0.0
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				nb += 1.0 if is_open(x + d[0], z + d[1]) else 0.0
			row.append(0.6 * o + 0.1 * nb)
		occ2.append(row)
	_occ_field()


## Campo de ocupacion fino (8 muestras por celda) con interpolacion cubica: el contorno 0.5 es una curva
## continua, asi las esquinas de la roca salen redondeadas de verdad. Antes se interpolaba linealmente entre
## celdas y cada esquina era un chaflan con dos quiebres duros.
const OCC_R := 8
var occf := PackedFloat32Array()
var occ_w := 0
var occ_h := 0


func _occ_field() -> void:
	var img := Image.create(GW, GH, false, Image.FORMAT_RF)
	for z in GH:
		for x in GW:
			img.set_pixel(x, z, Color(1.0 if is_open(x, z) else 0.0, 0, 0))
	occ_w = GW * OCC_R
	occ_h = GH * OCC_R
	img.resize(occ_w, occ_h, Image.INTERPOLATE_CUBIC)
	occf = img.get_data().to_float32_array()


func bil(grid: Array, x: float, z: float) -> float:
	var fx := clampf(x / CELL, 0.0, GW - 1.001)
	var fz := clampf(z / CELL, 0.0, GH - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var a: float = lerpf(grid[z0][x0], grid[z0][x0 + 1], tx)
	var b: float = lerpf(grid[z0 + 1][x0], grid[z0 + 1][x0 + 1], tx)
	return lerpf(a, b, tz)


## Primer punto de roca en el segmento a->b (la malla real con su relieve), o null.
func rock_hit(a: Vector3, b: Vector3):
	var best = null
	var bd := 1e9
	for tm in rock_tm:
		var r: Dictionary = (tm as TriangleMesh).intersect_segment(a, b)
		if r.is_empty():
			continue
		var d := a.distance_squared_to(r["position"])
		if d < bd:
			bd = d
			best = r["position"]
	return best


func floor_y(x: float, z: float) -> float:
	return surf(x, z, 0.0).y


func ceil_y(x: float, z: float) -> float:
	return bil(ceilg, x, z)


## Punto de la superficie de roca. Depende solo de la posicion -> la malla queda sin grietas.
## 1) la planta se deforma hacia el contorno suave de la ocupacion: esquinas y finales redondeados;
## 2) el techo nunca queda a menos de CLEAR sobre el piso del mismo punto.
func surf(x: float, z: float, frac: float) -> Vector3:
	var wp := _warp(x, z)
	var p0 := _raw(wp.x, wp.y, 0.0)
	if frac <= 0.0:
		return p0
	var p := _raw(wp.x, wp.y, frac)
	p.y = maxf(p.y, p0.y + bil(clearg, wp.x, wp.y) * frac)
	return p


func occ_at(x: float, z: float) -> float:
	var fx := clampf((x / CELL + 0.5) * OCC_R - 0.5, 0.0, occ_w - 1.001)
	var fz := clampf((z / CELL + 0.5) * OCC_R - 0.5, 0.0, occ_h - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var tx := fx - x0
	var tz := fz - z0
	var i := z0 * occ_w + x0
	return clampf(lerpf(lerpf(occf[i], occf[i + 1], tx), lerpf(occf[i + occ_w], occf[i + occ_w + 1], tx), tz), 0.0, 1.0)


func _warp(x: float, z: float) -> Vector2:
	# Los puntos del borde entre una celda abierta y una de roca son el MURO: se proyectan completos sobre el
	# contorno 0.5 (dos pasos). Antes dependia del valor del campo y el vertice de cada esquina se quedaba en
	# su lugar mientras sus vecinos se movian: salia una aleta o un tajo vertical en cada esquina.
	if _wall_pt(x, z):
		var p := Vector2(x, z)
		for it in 2:
			var bb := occ_at(p.x, p.y)
			var e2 := 0.06
			var g2 := Vector2(occ_at(p.x + e2, p.y) - occ_at(p.x - e2, p.y), occ_at(p.x, p.y + e2) - occ_at(p.x, p.y - e2)) / (2.0 * e2)
			var l2 := g2.length()
			if l2 < 0.02:
				break
			p += g2 / l2 * clampf((0.5 - bb) / l2, -0.9, 0.9)
		return p
	var b := occ_at(x, z)
	if b >= 0.75:
		return Vector2(x, z)
	var e := 0.08
	var gr := Vector2(occ_at(x + e, z) - occ_at(x - e, z), occ_at(x, z + e) - occ_at(x, z - e)) / (2.0 * e)
	var gl := gr.length()
	if gl < 0.0005:
		return Vector2(x, z)
	var tt := clampf((0.5 - b) / gl, -1.2, 1.2)
	var wgt := 1.0 - smoothstep(0.55, 0.75, b)
	return Vector2(x, z) + gr / gl * tt * wgt


## El punto (x, z) cae sobre una arista de la grilla que separa roca de espacio abierto?
func _wall_pt(x: float, z: float) -> bool:
	var fx := x / CELL + 0.5
	var fz := z / CELL + 0.5
	var on_x := absf(fx - roundf(fx)) < 0.002
	var on_z := absf(fz - roundf(fz)) < 0.002
	if not on_x and not on_z:
		return false
	var xs: Array = [int(roundf(fx)) - 1, int(roundf(fx))] if on_x else [int(floorf(fx))]
	var zs: Array = [int(roundf(fz)) - 1, int(roundf(fz))] if on_z else [int(floorf(fz))]
	var n_open := 0
	var n := 0
	for cz in zs:
		for cx in xs:
			n += 1
			if is_open(cx, cz):
				n_open += 1
	return n_open > 0 and n_open < n


func _raw(x: float, z: float, frac: float) -> Vector3:
	var fy := bil(flog, x, z)
	var cy := bil(ceilg, x, z)
	var a := bil(ampg, x, z)
	var p := Vector3(x, lerpf(fy, cy, frac), z)
	if frac > 0.0:
		# boveda: junto a los muros el techo baja en curva (perfil de arco de las galerias reales)
		var ak := 1.0 - smoothstep(0.4, 1.0, occ_at(x, z))
		p.y -= (cy - fy) * bil(archg, x, z) * ak * frac
	var s := 0.2 + 0.8 * smoothstep(0.0, 0.35, frac)
	var dsp := Vector3(na.get_noise_3dv(p), nb.get_noise_3dv(p) * 0.6, nc.get_noise_3dv(p))
	dsp += Vector3(nc.get_noise_3dv(p * 3.3), na.get_noise_3dv(p * 3.3), nb.get_noise_3dv(p * 3.3)) * 0.3
	p += dsp * a * s
	p.y += nd.get_noise_2d(x, z) * a * 0.3
	return p


# ------------------------------------------------------------------ MALLA
func _grid(st: SurfaceTool, pts: Array, cols: int, roof := false, flip := false) -> void:
	var rows := pts.size() / cols
	for j in rows - 1:
		for i in cols - 1:
			var i0 := j * cols + i
			if roof and not ceil_holes.is_empty():
				# boca de un pique: el techo y el piso de roca quedan abiertos (collar y brocal de hormigon tapan el borde)
				var qc: Vector3 = (pts[i0] + pts[i0 + 1] + pts[i0 + cols] + pts[i0 + cols + 1]) * 0.25
				var skip := false
				for hr in ceil_holes:
					if (hr as Rect2).has_point(Vector2(qc.x, qc.z)):
						skip = true
				if skip:
					continue
			if roof and not flip and not floor_holes.is_empty():
				var fc: Vector3 = (pts[i0] + pts[i0 + 1] + pts[i0 + cols] + pts[i0 + cols + 1]) * 0.25
				var cut := false
				for fh in floor_holes:
					if Vector2(fc.x, fc.z).distance_to(fh[0]) < float(fh[1]):
						cut = true
				if cut:
					continue
			# flip: el techo mira hacia abajo, igual que el muro mira hacia la galeria. Antes miraba hacia arriba y,
			# al fundir vertices con el muro, las normales de la union salian al reves (franja oscura chorreada)
			for idx in ([i0, i0 + cols + 1, i0 + 1, i0, i0 + cols, i0 + cols + 1] if flip else [i0, i0 + 1, i0 + cols + 1, i0, i0 + cols + 1, i0 + cols]):
				st.add_vertex(pts[idx])


func _mat(name: String, scale: float, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/%s.png" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/env/%s_n.png" % name)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _terrain_mat() -> ShaderMaterial:
	## roca/tierra/barro mezclados por mascaras suaves y humedad pegada al nivel del agua (terrain.gdshader)
	var img := Image.create(GW, GH, false, Image.FORMAT_RGBA8)
	for z in GH:
		for x in GW:
			var tt := t(x, z)
			var mud := 1.0 if tt == "m" else 0.0
			var wet := 0.0
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if t(x + dx, z + dz) in WET:
						wet = maxf(wet, 1.0 if dx == 0 and dz == 0 else 0.7)
			var nat := 1.0 if tt in ["n", "C", "W"] else 0.0
			# A = hormigon proyectado; las celdas de roca vecinas toman el de la galeria (los muros son suyos)
			var shot := 1.0 if tt in SHOT else 0.0
			if tt == "#":
				for dz in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if t(x + dx, z + dz) in SHOT:
							shot = 1.0
			img.set_pixel(x, z, Color(mud, wet, nat, shot))
	img.resize(GW * 8, GH * 8, Image.INTERPOLATE_CUBIC)
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.03
	nz.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = nz
	nt.generate_mipmaps = true
	var m := ShaderMaterial.new()
	m.shader = load("res://game/terrain.gdshader")
	for pair in [["rock_alb", "rock"], ["rock_nrm", "rock_n"], ["rock2_alb", "rock2"], ["rock2_nrm", "rock2_n"], ["ground_alb", "ground"], ["ground_nrm", "ground_n"],
			["mud_alb", "mud"], ["mud_nrm", "mud_n"], ["mud_rgh", "mud_r"], ["shot_alb", "shotcrete"], ["shot_nrm", "shotcrete_n"]]:
		m.set_shader_parameter(pair[0], load("res://textures/env/%s.png" % pair[1]))
	m.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	m.set_shader_parameter("noise_tex", nt)
	m.set_shader_parameter("mask_origin", Vector2(-CELL * 0.5, -CELL * 0.5))
	m.set_shader_parameter("mask_size", Vector2(GW * CELL, GH * CELL))
	m.set_shader_parameter("water_y", WATER_Y)
	return m


func _flat(col: Color, rough := 0.8, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


func build(w) -> void:
	world = w
	var tt0 := Time.get_ticks_msec()
	rng.seed = 640
	for n in [na, nb, nc, nd]:
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.frequency = 0.33
		n.seed = rng.randi()
	nd.frequency = 0.07
	if zone == 2:
		rng.seed = 2207
		GW = 74
		GH = 62
		_layout2()
	else:
		_layout()
	_fields()
	print("TIEMPO nivel: trazado %d ms" % (Time.get_ticks_msec() - tt0)); tt0 = Time.get_ticks_msec()
	mats = {
		"rock": _mat("rock", 0.28, 0.92), "ground": _mat("ground", 0.33, 0.95), "concrete": _mat("concrete", 0.33, 0.85), "mud": _mat("mud", 0.4, 0.35),
		"rust": _mat("rust", 0.8, 0.6, 0.5), "wood": _mat("wood", 0.9, 0.85),
		"steel": _flat(Color(0.32, 0.33, 0.35), 0.45), "dark": _flat(Color(0.03, 0.03, 0.03), 0.9),
		"yellow": _flat(Color(0.75, 0.55, 0.08), 0.6), "orange": _flat(Color(0.85, 0.32, 0.05), 0.8),
		"white": _flat(Color(0.8, 0.8, 0.78), 0.5),
	}
	mats["steel"].metallic = 0.8
	mats["mud"].roughness = 1.0
	mats["mud"].roughness_texture = load("res://textures/env/mud_r.png")
	mats["mud"].roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mats["mud"].normal_scale = 1.6
	var st := {"terrain": SurfaceTool.new()}
	for k in st:
		st[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := CELL * 0.5
	var n := SUB + 1
	# (03-12) version VR por etapas: parte en la sala y el pasillo; la roca y los objetos del -640 (10 de los 18 s
	# de carga en el PC, mucho mas en el Quest) no se construyen hasta que el juego VR llegue a la mina
	var slice: bool = world != null and world.get("vr_slice") == true
	for c: Vector2i in ([] if slice else open_cells):
		var tt: String = g[c.y][c.x]
		if tt == "k":
			continue
		var X := c.x * CELL
		var Z := c.y * CELL
		var wall_st: SurfaceTool = st["terrain"]
		var floor_st: SurfaceTool = st["terrain"]
		var fl := []
		var ce := []
		for j in n:
			for i in n:
				var px := X - h + CELL * i / SUB
				var pz := Z - h + CELL * j / SUB
				fl.append(surf(px, pz, 0.0))
				ce.append(surf(px, pz, 1.0))
		_grid(floor_st, fl, n, true)
		_grid(wall_st, ce, n, true, true)
		for side in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			if is_open(c.x + side[0], c.y + side[1]) and t(c.x + side[0], c.y + side[1]) != "k":
				continue
			var wl := []
			for j in 6:
				for i in n:
					var u := -h + CELL * i / SUB
					var px: float = X + side[0] * h + (u if side[0] == 0 else 0.0)
					var pz: float = Z + side[1] * h + (u if side[1] == 0 else 0.0)
					wl.append(surf(px, pz, j / 5.0))
			# todas las caras de muro miran hacia la galeria. Antes dos de los cuatro lados miraban hacia la roca y,
			# en cada esquina donde se juntaban, las normales suavizadas se anulaban: quedaba un pliegue oscuro
			# vertical que parecia un tajo en el muro
			_grid(wall_st, wl, n, false, side == [1, 0] or side == [0, -1])
	var body := StaticBody3D.new()
	add_child(body)
	terrain_body = body
	mats["terrain"] = _terrain_mat()
	_make_seeps(mats["terrain"])
	for k in st:
		st[k].index()                  # funde vertices iguales: normales suaves entre celdas, sin costuras
		st[k].generate_normals()
		var mesh: ArrayMesh = st[k].commit()
		if mesh.get_surface_count() == 0:
			continue
		# la malla visible se parte en trozos de CHUNK m: la camara y cada sombra solo dibujan los cercanos
		# (antes era una sola malla de todo el nivel y cada luz con sombra la redibujaba completa)
		_add_chunked(mesh, mats[k])
		_add_occluder(mesh)
		rock_tm.append(mesh.generate_triangle_mesh())
		var cs := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
	print("TIEMPO nivel: roca de la mina %d ms" % (Time.get_ticks_msec() - tt0)); tt0 = Time.get_ticks_msec()
	props = load("res://game/props.gd").new()
	print("TIEMPO nivel: props (modelos) %d ms" % (Time.get_ticks_msec() - tt0)); tt0 = Time.get_ticks_msec()
	mats["steel"] = props.mats["M_steel"]
	mats["dark"] = props.mats["M_steel_dark"]
	mats["yellow"] = props.mats["M_sodio"]
	mats["orange"] = props.mats["M_hivis"]
	mats["white"] = props.mats["M_plastic_white"]
	mats["wood_old"] = props.mats["M_wood_old"]
	old_paint = props.textured("rust", Color(0.75, 0.82, 0.85), 0.7, 0.4, 1.4)
	if not slice:
		_props_mine()
	_flush_batches()
	print("TIEMPO nivel: objetos de la mina %d ms" % (Time.get_ticks_msec() - tt0)); tt0 = Time.get_ticks_msec()
	if zone == 1:
		base = load("res://game/base.gd").new()
		add_child(base)
		base.build(self)
		robots = base.robots
	print("TIEMPO nivel: base (sala, pasillo, -640) %d ms" % (Time.get_ticks_msec() - tt0)); tt0 = Time.get_ticks_msec()
	# gotas que caen del techo en las zonas humedas (coinciden con el sonido de goteo)
	for gp in _drip_spots():
		var top := surf(gp.x * CELL + 0.4, gp.y * CELL - 0.3, 1.0)
		_drip(top - Vector3(0, 0.15, 0))
	var bm := BoxMesh.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 7
	sm.rings = 4
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 7
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 10
	_flush("wood", bm, mats["wood"])
	_flush("steel", bm, mats["steel"])
	_flush("rust", bm, mats["rust"])
	_flush("dark", bm, mats["dark"])
	_flush("yellow", bm, mats["yellow"])
	_flush("rock", sm, mats["rock"])
	var calc := props.textured("rock2", Color(1.25, 1.22, 1.12), 0.45, 0.0, 2.5)
	_flush("stal", cone, calc)
	for v in STAL_KINDS:
		_flush("stal%d" % v, _stal_mesh(v), calc)
	for nd in get_children():          # espeleotemas: detalle chico, no se dibujan lejos
		if nd is MultiMeshInstance3D and nd.material_override == calc:
			nd.visibility_range_end = 45.0
	_flush("pipe", cyl, mats["rust"])


const CHUNK := 12.0


func _chunk_key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))


func _add_chunked(mesh: ArrayMesh, mat: Material) -> void:
	## Reparte los triangulos (ya con normales suaves globales) en trozos por posicion; no cambia el aspecto.
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var parts := {}
	for i in range(0, ids.size(), 3):
		var a := ids[i]
		var b := ids[i + 1]
		var c := ids[i + 2]
		var key := _chunk_key((vs[a] + vs[b] + vs[c]) / 3.0)
		if not parts.has(key):
			parts[key] = [PackedVector3Array(), PackedVector3Array()]
		var pr: Array = parts[key]
		var pv: PackedVector3Array = pr[0]
		var pn: PackedVector3Array = pr[1]
		pv.append(vs[a]); pv.append(vs[b]); pv.append(vs[c])
		pn.append(ns[a]); pn.append(ns[b]); pn.append(ns[c])
		pr[0] = pv
		pr[1] = pn
	for key in parts:
		var na2 := []
		na2.resize(Mesh.ARRAY_MAX)
		na2[Mesh.ARRAY_VERTEX] = parts[key][0]
		na2[Mesh.ARRAY_NORMAL] = parts[key][1]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na2)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		add_child(mi)


## Oclusion (pedido 18-11, rendimiento): la roca misma tapa lo que hay detras. En galerias de mina casi todo
## lo que queda a la vuelta de una esquina o en otra labor no se ve, pero sin esto la GPU lo dibujaba igual
## (y cada luz con sombra tambien). El oclusor es la misma malla de roca; Godot la rasteriza en CPU a baja
## resolucion y descarta los objetos cuya caja queda entera detras. Se parte por trozos como la malla visible.
func _add_occluder(mesh: ArrayMesh) -> void:
	if "--sin-oclusion" in OS.get_cmdline_user_args():
		return
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var parts := {}
	for i in range(0, ids.size(), 3):
		var key := _chunk_key((vs[ids[i]] + vs[ids[i + 1]] + vs[ids[i + 2]]) / 3.0)
		if not parts.has(key):
			parts[key] = PackedInt32Array()
		var pi: PackedInt32Array = parts[key]
		pi.append(ids[i]); pi.append(ids[i + 1]); pi.append(ids[i + 2])
		parts[key] = pi
	for key in parts:
		# indices locales: cada trozo lleva solo sus vertices
		var remap := {}
		var lv := PackedVector3Array()
		var li := PackedInt32Array()
		for gi in parts[key]:
			if not remap.has(gi):
				remap[gi] = lv.size()
				lv.append(vs[gi])
			li.append(remap[gi])
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(lv, li)
		var oi := OccluderInstance3D.new()
		oi.occluder = occ
		add_child(oi)


## Agrupa transforms por trozo del nivel (para que los MultiMesh tambien se descarten por distancia/vista).
func _by_chunk(xfs: Array) -> Array:
	var parts := {}
	for x in xfs:
		var key := _chunk_key((x as Transform3D).origin)
		if not parts.has(key):
			parts[key] = []
		parts[key].append(x)
	return parts.values()


var seeps: Array[Vector3] = []


## Filtraciones de agua en algunos muros: elige celdas de labores antiguas / zonas humedas junto a la roca,
## las separa entre si y se las pasa al shader del terreno; cada una tiene su goteo suave.
func _make_seeps(tm: ShaderMaterial) -> void:
	var r2 := RandomNumberGenerator.new()
	r2.seed = 4417
	var cands := []
	for c in open_cells:
		var tt := t(c.x, c.y)
		if not tt in ["t", "n", "O", "C", "w", ":", ".", "m"]:
			continue
		for sd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if t(c.x + sd.x, c.y + sd.y) == "#":
				cands.append([c, sd, (3.0 if tt in ["w", "C", "n"] else 1.0) * r2.randf()])
	cands.sort_custom(func(a, b): return a[2] > b[2])
	var arr := []
	for cd in cands:
		if arr.size() >= 16:
			break
		var c: Vector2i = cd[0]
		var sd: Vector2i = cd[1]
		var X := c.x * CELL + r2.randf_range(-0.8, 0.8) * absf(sd.y)
		var Z := c.y * CELL + r2.randf_range(-0.8, 0.8) * absf(sd.x)
		# punto real del muro: avanzar hacia la roca hasta salir de la galeria
		var wp := surf(X + sd.x * 1.5, Z + sd.y * 1.5, 0.45)
		var ok := true
		for o in seeps:
			if Vector2(o.x, o.z).distance_to(Vector2(wp.x, wp.z)) < 14.0:
				ok = false
				break
		if not ok:
			continue
		var fy := floor_y(wp.x, wp.z)
		seeps.append(Vector3(wp.x, fy, wp.z))
		arr.append(Vector4(wp.x, wp.z, r2.randf_range(0.7, 1.15), fy + r2.randf_range(1.6, 2.6)))
	while arr.size() < 16:
		arr.append(Vector4(0, 0, 0, 0))
	tm.set_shader_parameter("seeps", arr)
	tm.set_shader_parameter("seep_n", seeps.size())


func _seep_sounds() -> void:
	var gs: AudioStreamWAV = load("res://audio/amb_goteo.wav")
	for sp in seeps:
		var ap := AudioStreamPlayer3D.new()
		ap.stream = gs
		ap.volume_db = -17.0
		ap.unit_size = 2.0
		ap.max_distance = 10.0
		ap.bus = "Cueva"
		ap.autoplay = true
		ap.pitch_scale = 1.1 + fmod(sp.x * 0.29, 0.25)
		ap.position = sp + Vector3(0, 0.4, 0)
		add_child(ap)


const STAL_KINDS := [0, 1, 2, 3, 4]


## Estalagmita en el piso: cada una distinta (forma, proporcion, inclinacion, giro) y a veces en grupo,
## como crecen bajo un mismo goteo. La base queda hundida en el piso para no flotar en las pendientes.
func _stalagmite(at: Vector3, ln: float, r: float) -> void:
	var kind := rng.randi_range(0, 4)
	var h := ln * rng.randf_range(0.35, 0.8)
	var rr := r * rng.randf_range(1.1, 1.8)
	if kind == 1:                       # monticulo bajo y ancho
		h *= 0.45
		rr *= 1.6
	var n := 1 + (rng.randi_range(1, 3) if rng.randf() < 0.35 else 0)
	for i in n:
		var off := Vector3.ZERO
		var k := kind
		var hh := h
		var r2 := rr
		if i > 0:                       # satelites mas chicos alrededor del principal
			var a := rng.randf() * TAU
			off = Vector3(cos(a), 0, sin(a)) * rr * rng.randf_range(1.4, 2.6)
			k = rng.randi_range(0, 4)
			hh = h * rng.randf_range(0.25, 0.6)
			r2 = rr * rng.randf_range(0.45, 0.8)
		var p := at + off
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), rng.randf_range(0.0, 0.14))
		var sc := Basis.from_scale(Vector3(r2 * rng.randf_range(0.8, 1.2), hh, r2 * rng.randf_range(0.8, 1.2)))
		_add("stal%d" % k, Transform3D(b * sc, Vector3(p.x, floor_y(p.x, p.z) - 0.06, p.z)))


## Malla de espeleotema: base en y=0 (radio 1), crece hacia +y (alto 1). Perfil por variante + relieve irregular.
func _stal_mesh(kind: int) -> ArrayMesh:
	var segs := 8
	var rings := 7
	var nz := FastNoiseLite.new()
	nz.seed = 77 + kind * 13
	nz.frequency = 1.6
	var prof := func(t: float) -> float:
		match kind:
			0: return pow(1.0 - t, 1.35)                                        # cono irregular
			1: return sqrt(maxf(0.0, 1.0 - t * t)) * (1.0 - 0.35 * t)            # monticulo
			2: return 0.6 * pow(1.0 - t, 0.6) + 0.12 * sin(t * PI * 5.0) * (1.0 - t) + 0.25 * (1.0 - t) * (1.0 - t)  # vela con anillos de crecimiento
			3: return 1.0 - 0.62 * t                                           # punta quebrada (tope plano)
			_: return pow(1.0 - t, 1.1) * (1.0 + 0.25 * sin(t * PI))             # gruesa y abombada
	var tip := kind != 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for j in rings + 1:
		var t := float(j) / rings
		var row := []
		for i in segs:
			var a := TAU * i / segs
			var rad: float = prof.call(t)
			if tip and j == rings:
				rad = 0.0
			rad *= 1.0 + 0.22 * nz.get_noise_3d(cos(a), sin(a), t * 2.0)
			var lean := Vector2(0.08, 0.03) * t * t * (1.0 if kind == 0 else 0.4)
			row.append(Vector3(cos(a) * rad + lean.x, t, sin(a) * rad + lean.y))
		pts.append(row)
	for j in rings:
		for i in segs:
			var i2 := (i + 1) % segs
			for v in [pts[j][i], pts[j + 1][i2], pts[j + 1][i], pts[j][i], pts[j][i2], pts[j + 1][i2]]:
				st.add_vertex(v)
	if not tip:                          # tope de la quebrada: superficie rugosa casi plana
		var c := Vector3(0, 1.02, 0)
		for i in segs:
			st.add_vertex(pts[rings][i])
			st.add_vertex(pts[rings][(i + 1) % segs])
			st.add_vertex(c)
	st.generate_normals()
	return st.commit()


# ------------------------------------------------------------------ UTILIDADES DE OBJETOS
func _xf(pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)


func _add(key: String, tr: Transform3D) -> void:
	if not mm.has(key):
		mm[key] = []
	mm[key].append(tr)


func _flush(key: String, mesh: Mesh, mat: Material) -> void:
	var all: Array = mm.get(key, [])
	for arr in _by_chunk(all):
		_flush_one(arr, mesh, mat)


func _flush_one(arr: Array, mesh: Mesh, mat: Material) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = arr.size()
	for i in arr.size():
		m.set_instance_transform(i, arr[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	add_child(mi)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Objeto con el que se puede interactuar (capa 16) y que ademas bloquea el paso si solid.
func _inter(pos: Vector3, size: Vector3, data: Dictionary, solid := true, rot_y := 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = (1 if solid else 0) | 16
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	sb.add_child(cs)
	sb.set_meta("inter", data)
	add_child(sb)
	sb.position = pos
	sb.rotation.y = rot_y
	return sb


func _bulb(pos: Vector3, energy: float, mode: int, col := Color(1.0, 0.72, 0.42), rng_m := 9.0) -> void:
	## Luminaria minera antigua: pantalla esmaltada, ampolleta visible y rejilla; colgada de su cable.
	var m := _flat(col, 0.25, 5.0 if energy > 0.0 else 0.0)
	if energy <= 0.0:
		m.albedo_color = Color(0.16, 0.14, 0.12)
		m.roughness = 0.1
	var n: Node3D = props.spawn("luz_antigua", self, pos + Vector3(0, 0.09, 0), rng.randf() * TAU, {"M_light_warm": m})
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add("dark", _xf(pos + Vector3(0, 0.3, 0), Vector3(0.01, 0.42, 0.01)))
	if energy <= 0.0:
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_m
	l.omni_attenuation = 1.5
	l.light_volumetric_fog_energy = 0.8
	l.shadow_enabled = energy > 1.7
	l.distance_fade_enabled = true
	l.distance_fade_begin = 28.0
	l.distance_fade_shadow = 14.0
	l.distance_fade_length = 6.0
	l.position = pos - Vector3(0, 0.05, 0)
	add_child(l)
	bulbs.append([l, energy, rng.randf() * 100.0, mode, m])
	var _u = n


func _cable(a: Vector3, b: Vector3) -> void:
	var prev := a
	var sag := a.distance_to(b) * 0.06
	for k in range(1, 7):
		var f := float(k) / 6.0
		var p := a.lerp(b, f) + Vector3(0, -sin(f * PI) * sag, 0)
		var d: Vector3 = p - prev
		if d.length() > 0.001:
			var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT) * Basis.from_scale(Vector3(0.018, 0.018, d.length()))
			_add("dark", Transform3D(basis, (p + prev) * 0.5))
		prev = p


## Letreros (Cambios.docx 15-11-2026): placa de chapa esmaltada con textura real, marco de inox cepillado,
## franja de color de la compania abajo, pernos de inox y texto en Barlow Condensed (SIL OFL, la fuente de los
## rotulos industriales). mount = "wall" (al muro; si queda separado, mount_signs() le pone escuadras hasta el
## muro o tirantes al techo), "posts" (dos postes hasta el piso), "none"/"none_plate" (impreso sobre otra pieza).
var signs: Array = []            # [raiz, ancho, alto, mount]
var sign_standoff := 0.0         # separacion al muro para los letreros que se crean (malla apernada: 0.1)
var _fonts := {}


func sign_font(bold := true) -> Font:
	var k := "b" if bold else "s"
	if not _fonts.has(k):
		_fonts[k] = load("res://fonts/BarlowCondensed-%s.ttf" % ("Bold" if bold else "SemiBold"))
	return _fonts[k]


func sign_font_mono() -> Font:
	if not _fonts.has("m"):
		_fonts["m"] = load("res://fonts/ShareTechMono.ttf")      # (24-11) mono propia (OFL), no Consolas
	return _fonts["m"]


var _sign_mats := {}


func _sign_mat(key: String, col: Color, tex: String, rough: float, metal: float, scale: float) -> StandardMaterial3D:
	var k := "%s|%s" % [key, col.to_html()]
	if not _sign_mats.has(k):
		var m: StandardMaterial3D = props.textured(tex, col, rough, metal, scale)
		_sign_mats[k] = m
	return _sign_mats[k]


func _sign(text: String, pos: Vector3, rot_y: float, col := Color(0.95, 0.8, 0.2), size := 48, px := 0.006, plate := true, mount := "wall") -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	var l := Label3D.new()
	l.text = text
	l.font = sign_font(true)
	l.font_size = size
	l.pixel_size = px * 1.08
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.line_spacing = -size * 0.08
	l.position = Vector3(0, 0, 0.0135)
	root.add_child(l)
	if not plate:
		return root
	var lines := text.split("
")
	var em := size * px * 1.08
	var maxw := 0.0
	for ln in lines:
		maxw = maxf(maxw, l.font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * px * 1.08)
	var w := maxw + em * 1.3
	var h := lines.size() * em * 1.1 + em * 1.0
	var dark_text := col.get_luminance() < 0.45
	# placa esmaltada: crema con texto oscuro, grafito azulado con texto claro
	var pm := _sign_mat("plate", Color(0.86, 0.85, 0.8) if dark_text else Color(0.1, 0.115, 0.135), "enamel", 0.6, 0.05, 2.2)
	var fr := _sign_mat("frame", Color(0.72, 0.73, 0.74), "inox", 0.32, 0.9, 6.0)
	var band_col := Color(0.79, 0.6, 0.31) if not dark_text else (col if col.b > col.r + 0.15 else Color(0.79, 0.6, 0.31))
	var band_h := minf(h * 0.12, 0.03)
	var t := 0.012
	# todo en UNA malla con una superficie por material (placa, marco y pernos de inox, franja, fondo)
	var parts := [
		[_bm(Vector3(w, h, 0.01)), Vector3(0, 0, 0.003), pm],
		[_bm(Vector3(w + 2 * t, t, 0.016)), Vector3(0, h * 0.5 + t * 0.5, 0.004), fr],
		[_bm(Vector3(w + 2 * t, t, 0.016)), Vector3(0, -h * 0.5 - t * 0.5, 0.004), fr],
		[_bm(Vector3(t, h, 0.016)), Vector3(-w * 0.5 - t * 0.5, 0, 0.004), fr],
		[_bm(Vector3(t, h, 0.016)), Vector3(w * 0.5 + t * 0.5, 0, 0.004), fr],
		[_bm(Vector3(w + 2 * t, h + 2 * t, 0.006)), Vector3(0, 0, -0.006), mats["dark"]],
		[_bm(Vector3(w, band_h, 0.011)), Vector3(0, -h * 0.5 + band_h * 0.5, 0.0035), _sign_mat("band", band_col, "enamel", 0.55, 0.05, 3.0)]]
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.0075
	cm.height = 0.008
	cm.radial_segments = 8
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			parts.append([cm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * (w * 0.5 - 0.02), sy * (h * 0.5 - 0.018) + (0.006 if sy < 0 else 0.0), 0.011)), fr])
	root.add_child(_merged(parts))
	if mount == "posts":
		var right := Vector3(cos(rot_y), 0, -sin(rot_y))
		for sx in [-1.0, 1.0]:
			var pp: Vector3 = pos + right * float(sx) * (w * 0.5 + 0.03)
			var fy := floor_y(pp.x, pp.z)
			var top := pos.y + h * 0.5 + 0.06
			_sbox(root, Vector3(0.045, top - fy, 0.045), Vector3(sx * (w * 0.5 + 0.03), (top + fy) * 0.5 - pos.y, -0.02), mats["dark"])
			_sbox(root, Vector3(0.16, 0.05, 0.16), Vector3(sx * (w * 0.5 + 0.03), fy + 0.025 - pos.y, -0.02), mats["dark"])
	elif mount == "wall":
		# en los muros con malla apernada (estacion de arriba y pasillo) la placa va por DELANTE de la malla,
		# sobre escuadras; lo pintado directo en el hormigon queda a ras del relieve
		if sign_standoff > 0.0:
			root.set_meta("standoff", sign_standoff if plate else 0.055)
			if not plate:
				root.set_meta("nobr", true)
		signs.append([root, w, h])
	return root


## Cartel impreso en PVC rigido (textures/env/poster_*.png, tools/make_labels.py) sobre placa de aluminio
## con cuatro remaches. Mira hacia +Z local.
func _poster(tex: String, pos: Vector3, rot_y: float, size := Vector2(0.42, 0.56)) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/%s.png" % tex)
	m.roughness = 0.62
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	q.mesh = qm
	q.material_override = m
	# (25-11) el impreso va 3 mm delante de la placa (a 1 mm se peleaba con ella y parpadeaba al caminar)
	q.position = Vector3(0, 0, 0.009)
	root.add_child(q)
	var fr := _sign_mat("frame", Color(0.72, 0.73, 0.74), "inox", 0.32, 0.9, 6.0)
	# placa y cuatro remaches en UNA malla (antes eran cinco objetos por cartel)
	var parts := [[_bm(Vector3(size.x + 0.016, size.y + 0.016, 0.012)), Vector3.ZERO, fr]]
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.007
	cm.height = 0.006
	cm.radial_segments = 8
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			parts.append([cm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * (size.x * 0.5 - 0.018), sy * (size.y * 0.5 - 0.018), 0.011)), fr])
	root.add_child(_merged(parts))
	if sign_standoff > 0.0:
		root.set_meta("standoff", sign_standoff)
	signs.append([root, size.x, size.y])
	return root


func _bm(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


## Junta piezas [malla, posicion o Transform3D, material] en una ArrayMesh con una superficie por material.
func _merged(parts: Array) -> MeshInstance3D:
	var by_mat := {}
	var order := []
	for pt in parts:
		var m: Material = pt[2]
		if not by_mat.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[m] = st
			order.append(m)
		var xf: Transform3D = pt[1] if pt[1] is Transform3D else Transform3D(Basis.IDENTITY, pt[1])
		(by_mat[m] as SurfaceTool).append_from(pt[0], 0, xf)
	var am := ArrayMesh.new()
	for m in order:
		var st: SurfaceTool = by_mat[m]
		st.generate_tangents()
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	return mi


## Despues de construir: cada letrero de muro busca el muro detras (rayo). Si quedo separado, se le ponen
## escuadras de perfil hasta el muro; si no hay muro cerca pero si techo, cuelga de dos tirantes con tensor.
func mount_signs() -> void:
	var space := get_world_3d().direct_space_state
	var steel: StandardMaterial3D = _sign_mat("frame", Color(0.72, 0.73, 0.74), "inox", 0.32, 0.9, 6.0)
	var n_br := 0
	var n_hang := 0
	for sg in signs:
		var root: Node3D = sg[0]
		if not is_instance_valid(root):
			continue
		var w: float = sg[1]
		var h: float = sg[2]
		_seat_sign(space, root, w, h)
		var bz: Vector3 = root.global_transform.basis.z.normalized()
		var bx: Vector3 = root.global_transform.basis.x.normalized()
		var worst := 0.0
		var hit_any := true
		for fx in [-0.35, 0.35]:
			var o: Vector3 = root.global_position + bx * w * float(fx)
			var q := PhysicsRayQueryParameters3D.create(o + bz * 0.02, o - bz * 1.2)
			var r := space.intersect_ray(q)
			if r.is_empty():
				hit_any = false
				break
			worst = maxf(worst, o.distance_to(r["position"]))
		if hit_any and worst > 0.03 and not root.has_meta("nobr"):
			# escuadras: dos perfiles desde el dorso de la placa hasta el muro
			for fx in [-0.32, 0.32]:
				var len := worst + 0.01
				_sbox(root, Vector3(0.025, 0.025, len), Vector3(w * float(fx), h * 0.25, -len * 0.5 - 0.006), steel)
				_sbox(root, Vector3(0.025, 0.025, len), Vector3(w * float(fx), -h * 0.25, -len * 0.5 - 0.006), steel)
				_sbox(root, Vector3(0.06, h * 0.7, 0.008), Vector3(w * float(fx), 0, -len - 0.006), steel)
			n_br += 1
		elif not hit_any:
			var top: Vector3 = root.global_position + Vector3(0, h * 0.5 + 0.012, 0)
			var q := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.02, 0), top + Vector3(0, 2.5, 0))
			var r := space.intersect_ray(q)
			if not r.is_empty():
				var dy: float = (r["position"] as Vector3).y - top.y
				for fx in [-0.38, 0.38]:
					_sbox(root, Vector3(0.008, dy, 0.008), Vector3(w * float(fx), h * 0.5 + 0.012 + dy * 0.5, 0.0), steel)
					_sbox(root, Vector3(0.05, 0.012, 0.05), Vector3(w * float(fx), h * 0.5 + 0.012 + dy - 0.006, 0.0), steel)
					_sbox(root, Vector3(0.016, 0.05, 0.016), Vector3(w * float(fx), h * 0.5 + 0.06, 0.0), mats["dark"])
				n_hang += 1
	print("LETREROS montados: %d, escuadras: %d, colgados: %d" % [signs.size(), n_br, n_hang])


## Asienta el letrero contra lo que tiene detras (roca o mueble): se gira para seguir el muro y se acerca/aleja
## hasta que el dorso toca el punto mas saliente. Arregla letreros metidos en la roca o separados del muro.
func _seat_sign(space: PhysicsDirectSpaceState3D, root: Node3D, w: float, h: float) -> void:
	for it in 2:
		var bz: Vector3 = root.global_transform.basis.z.normalized()
		var bx: Vector3 = root.global_transform.basis.x.normalized()
		var by: Vector3 = root.global_transform.basis.y.normalized()
		var dmin := 9.0
		var dl := 9.0
		var dr := 9.0
		var dt := 9.0
		var db := 9.0
		var cnt := 0
		for fx in [-0.42, 0.0, 0.42]:
			for fy in [-0.4, 0.0, 0.4]:
				var o: Vector3 = root.global_position + bx * w * float(fx) + by * h * float(fy)
				var d := _front_hit(space, o + bz * 0.7, o - bz * 1.2)
				if d > 8.0:
					continue
				d -= 0.7
				cnt += 1
				dmin = minf(dmin, d)
				if fx < 0:
					dl = minf(dl, d)
				elif fx > 0:
					dr = minf(dr, d)
				if fy > 0:
					dt = minf(dt, d)
				elif fy < 0:
					db = minf(db, d)
		if cnt < 5 or dmin > 0.6:
			return
		if it == 0:
			# se gira de lado y se inclina para seguir el muro (en una boveda curva una placa recta
			# quedaba con una esquina despegada varios centimetros)
			var turned := false
			if dl < 0.6 and dr < 0.6:
				var a := clampf(atan2(dr - dl, w * 0.84), -0.3, 0.3)
				if absf(a) > 0.01:
					root.rotate_y(a)
					turned = true
			if dt < 0.6 and db < 0.6 and not root.has_meta("noplumb"):
				var b := clampf(atan2(db - dt, h * 0.8), -0.22, 0.22)
				if absf(b) > 0.01:
					root.rotate_object_local(Vector3.RIGHT, b)
					turned = true
			if turned:
				continue
		var gap: float = root.get_meta("standoff", 0.01)
		if absf(dmin - gap) > 0.003:
			root.global_position -= bz * (dmin - gap)
		return


func _front_hit(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> float:
	## distancia al primer choque de cara frontal (ignora jugador y caras traseras de roca); 9 si no hay
	var dir := (b - a).normalized()
	var from := a
	var ex: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(from, b)
		q.exclude = ex
		q.collision_mask = 1
		var r := space.intersect_ray(q)
		if r.is_empty():
			return 9.0
		var col: Object = r["collider"]
		if col is CharacterBody3D:
			ex.append((col as CollisionObject3D).get_rid())
			continue
		if (r["normal"] as Vector3).dot(dir) > 0.0:
			from = (r["position"] as Vector3) + dir * 0.01
			continue
		return a.distance_to(r["position"])
	return 9.0


func _sbox(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Cinta de peligro tensada entre dos puntos (leve caida al centro), como franja plana texturizada.
func _tape(a: Vector3, b: Vector3) -> void:
	var prev := a
	var sag := a.distance_to(b) * 0.025
	for k in range(1, 9):
		var f := float(k) / 8.0
		var p := a.lerp(b, f) + Vector3(0, -sin(f * PI) * sag, 0)
		var d := p - prev
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(d.length() + 0.01, 0.07, 0.004)
		mi.mesh = bm
		mi.material_override = props.mats["M_hazard"]
		add_child(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.BACK, atan2(d.y, Vector2(d.x, d.z).length())), (p + prev) * 0.5)
		prev = p


## Cerramiento de seguridad: dos postes con base, travesano, dos cintas tensadas y el letrero apernado al centro.
func _barrier(a: Vector3, b: Vector3, text: String) -> void:
	var fa := Vector3(a.x, floor_y(a.x, a.z), a.z)
	var fb := Vector3(b.x, floor_y(b.x, b.z), b.z)
	var hgt := 1.55
	for p in [fa, fb]:
		_add("yellow", _xf(p + Vector3(0, hgt * 0.5, 0), Vector3(0.06, hgt, 0.06)))
		_add("dark", _xf(p + Vector3(0, 0.04, 0), Vector3(0.28, 0.08, 0.28)))
	var top_a := fa + Vector3(0, hgt - 0.05, 0)
	var top_b := fb + Vector3(0, hgt - 0.05, 0)
	var mid := (top_a + top_b) * 0.5
	var d := top_b - top_a
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(d.length(), 0.05, 0.05)
	bar.mesh = bm
	bar.material_override = mats["dark"]
	add_child(bar)
	bar.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), mid)
	_tape(fa + Vector3(0, 1.0, 0), fb + Vector3(0, 1.0, 0))
	_tape(fa + Vector3(0, 0.55, 0), fb + Vector3(0, 0.55, 0))
	var face_rot := atan2(-d.z, d.x)
	_sign(text, mid + Vector3(0, -0.2, 0) + Vector3(sin(face_rot), 0, cos(face_rot)) * 0.035, face_rot, Color(0.62, 0.12, 0.08), 96, 0.0009, true, "none_plate")


func _locker(pos: Vector3, rot_y: float, loot: Array, name := "casillero oxidado") -> StaticBody3D:
	pos.y = floor_y(pos.x, pos.z) - 0.02
	# (25-11) lo que hay adentro ya esta ahi antes de abrir: se ve al abrir la puerta y se toma objeto por objeto
	var data := {"kind": "search", "name": name}
	var sb := _inter(pos, Vector3(0.6, 1.9, 0.5), data, true, rot_y)
	# cuerpo hueco (fondo, costados, techo y zocalo): la caja maciza tapaba la mira y no se podia apuntar a lo
	# que hay adentro. La interaccion va en la puerta, que gira con ella.
	sb.collision_layer = 1
	for ch in sb.get_children():
		ch.queue_free()
	for b in [[Vector3(0.6, 1.9, 0.04), Vector3(0, 0.95, -0.23)], [Vector3(0.04, 1.9, 0.5), Vector3(-0.28, 0.95, 0)],
			[Vector3(0.04, 1.9, 0.5), Vector3(0.28, 0.95, 0)], [Vector3(0.6, 0.08, 0.5), Vector3(0, 0.04, 0)], [Vector3(0.6, 0.05, 0.5), Vector3(0, 1.83, 0)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		sb.add_child(cs)
	var ln: Node3D = props.spawn("casillero", sb, Vector3(0, 0, 0), PI, {"M_frio": old_paint}, Vector3(1.3, 1.0, 1.0))
	ray_mesh(ln)
	var lid: Node3D = props.part(ln, "puerta")
	var door := StaticBody3D.new()
	door.collision_layer = 16
	door.collision_mask = 0
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	var lb: AABB = (lid as MeshInstance3D).get_aabb()
	dbs.size = lb.size + Vector3(0.02, 0.02, 0.03)
	dcs.shape = dbs
	dcs.position = lb.get_center()
	door.add_child(dcs)
	lid.add_child(door)
	for target in [sb, door]:
		target.set_meta("inter", data)
		target.set_meta("lid", lid)
		target.set_meta("lid_open", Vector3(0, 1.7, 0))
		target.set_meta("stock", loot)
	door.set_meta("outline_node", ln)
	sb.remove_meta("inter")
	stock_locker(sb, loot, 1.3)
	return sb


## (25-11) MUEBLES CON COSAS ADENTRO. Cada objeto es el modelo del inventario (it_<id>) apoyado de verdad
## en la repisa, el piso del cajon o la parrilla, con su propia interaccion "grab". 'p' es el punto de apoyo
## (centro de la base) en coordenadas del padre; 'lay' lo acuesta (bolsitas y cajas largas).
const LAY := {"mani": true, "galletas": false}


func stock_item(parent: Node3D, id: String, p: Vector3, rot_y := 0.0, box = null) -> Node3D:
	var nm := "it_" + id
	if not props.has(nm):
		return null
	var n: Node3D = props.spawn(nm, parent, p, rot_y)
	if LAY.get(id, false):
		n.rotation.x = -PI * 0.5
	var bb: AABB = Transform3D(n.basis, Vector3.ZERO) * props.aabb_of(nm)
	n.position.y = p.y - bb.position.y + 0.001
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var lb: AABB = props.aabb_of(nm)
	bs.size = lb.size + Vector3(0.008, 0.008, 0.008)        # justo: un borde grande asomaba por fuera del mueble
	cs.shape = bs
	cs.position = lb.get_center()
	var sb := StaticBody3D.new()
	sb.collision_layer = 16
	sb.collision_mask = 0
	sb.add_child(cs)
	sb.set_meta("inter", {"kind": "grab", "item": id, "box": box})
	sb.set_meta("outline_node", n)
	n.add_child(sb)
	n.set_meta("grab", id)
	return n


## (25-11 d) Colision con la forma exacta de un mueble y de cada pieza movil (puerta, cajon, tapa), solo para la
## MIRA (capa 6, el jugador no choca con ella): lo de adentro se alcanza solo por donde se ve, no a traves de
## costados, fondos o tapas cerradas. Las cosas sueltas (meta "grab") se saltan.
func ray_mesh(n: Node) -> void:
	var list: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	for mi: MeshInstance3D in list:
		if mi.mesh == null or mi.has_meta("ray_mesh"):
			continue
		var skip := false
		var p: Node = mi
		while p != null and p != n.get_parent():
			if p.has_meta("grab"):
				skip = true
				break
			p = p.get_parent()
		if skip:
			continue
		mi.set_meta("ray_mesh", true)
		var sb := StaticBody3D.new()
		sb.collision_layer = 32
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		sb.add_child(cs)
		mi.add_child(sb)


## Repisa y piso de un casillero (frente hacia +Z local, modelo build_props.locker: repisa a 1,505 m, zocalo
## a 0,08 m). Hasta tres cosas arriba y el resto abajo; sx = escala en x del casillero.
## (30-11) pedido del usuario: muebles con pocas cosas. Se conservan las herramientas y repuestos (crafteo y
## puzles) y la comida/bebida se recorta a 'food_cap'. Recorta el MISMO arreglo (es el "stock" del mueble).
func trim_stock(items: Array, food_cap: int) -> Array:
	var keep := []
	var food := 0
	for it in items:
		var k := String(world.ITEMS.get(String(it), {}).get("k", "")) if world != null else ""
		if k == "food" or k == "drink":
			if food >= food_cap:
				continue
			food += 1
		keep.append(it)
	items.clear()
	items.append_array(keep)
	return items


func stock_locker(parent: Node3D, items: Array, sx := 1.0) -> void:
	trim_stock(items, 1)
	var up := 0
	var dn := 0
	for i in items.size():
		var id := String(items[i])
		var tall := id in ["agua", "jugo", "bebida", "duraznos", "mani", "leche", "porotos"]
		var shelf := up < 3 and (tall or i % 2 == 0 or dn >= 3)
		var k := up if shelf else dn
		var x := (-0.13 + 0.13 * k) * sx
		var y := 1.506 if shelf else 0.081
		stock_item(parent, id, Vector3(x, y, 0.02 + 0.03 * float(k % 2)), randf_range(-0.5, 0.5) + (0.0 if shelf else PI * 0.5), items)
		if shelf:
			up += 1
		else:
			dn += 1


## Herramienta o resto antiguo apoyado en el piso real (capa A).
func _old(name: String, p: Vector3, rot: float, tilt := Vector3.ZERO, align := false) -> Node3D:
	var fp := _on_floor(p, 0.8 if tilt != Vector3.ZERO or align else 0.7)
	if tilt != Vector3.ZERO or align:
		# herramienta acostada: se elige el giro que deja el mango paralelo a la pared mas cercana,
		# y se apoya en los puntos altos del piso bajo todo su largo (no se hunde en la roca)
		var e := 0.1
		var g := Vector2(occ_at(fp.x + e, fp.z) - occ_at(fp.x - e, fp.z), occ_at(fp.x, fp.z + e) - occ_at(fp.x, fp.z - e))
		var best := 9.0
		for k in 24:
			var r := k * TAU / 24.0
			var hd := Basis.from_euler(Vector3(tilt.x, r, tilt.z)) * (Vector3.RIGHT if align else Vector3.UP)
			var d2 := Vector2(hd.x, hd.z).normalized()
			var score := absf(d2.dot(g.normalized())) if g.length() > 0.001 else 0.0
			if score < best - 0.001:
				best = score
				rot = r
		var hdir := Basis.from_euler(Vector3(tilt.x, rot, tilt.z)) * (Vector3.RIGHT if align else Vector3.UP)
		hdir.y = 0.0
		var top := fp.y
		var half := 1.1 if align else 0.5
		for k in [-half, -half * 0.5, 0.0, half * 0.5, half]:
			var q: Vector3 = fp + hdir * float(k)
			top = maxf(top, floor_y(q.x, q.z))
		fp.y = top
	var n: Node3D = props.spawn(name, self, fp + Vector3(0, 0.01, 0), 0.0)
	n.rotation = Vector3(tilt.x, rot, tilt.z)
	# siempre apoyada por su punto mas bajo (al girar sobre la base del mango la cabeza bajaria del piso;
	# algunos modelos, como la polea, tienen el pivote al centro)
	var wb: AABB = n.transform * props.aabb_of(name)
	var support := fp.y
	for i in 3:
		for j in 3:
			var q := wb.position + Vector3(wb.size.x * i * 0.5, 0, wb.size.z * j * 0.5)
			support = maxf(support, floor_y(q.x, q.z))
	n.position.y += support + 0.005 - wb.position.y
	return n


## Cuerda guia tendida entre postes (capa B): segmentos finos con leve caida.
func _rope(a: Vector3, b: Vector3) -> void:
	var prev := a
	for k in range(1, 7):
		var f := float(k) / 6.0
		var p := a.lerp(b, f) + Vector3(0, -sin(f * PI) * a.distance_to(b) * 0.03, 0)
		var d := p - prev
		_add("dark", Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(0.012, 0.012, d.length())), (p + prev) * 0.5))
		prev = p


## Calcomania pintada en muro o piso de la mina.
func _paint_decal(tex: String, pos: Vector3, size: Vector3, rot: Vector3, tint: Color, alpha := 0.9) -> void:
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/%s.png" % tex)
	dc.size = size
	dc.position = pos
	dc.rotation = rot
	dc.modulate = tint
	dc.albedo_mix = alpha
	add_child(dc)


## Foco LED de faena (capa B) con su luz y el cable hasta una caja de derivacion en el muro.
func _led(p: Vector3, yaw: float, aim_down := 0.35, energy := 3.0) -> void:
	var fp := _on_floor(p)
	props.spawn("foco_tripode", self, fp, yaw)
	var sl := SpotLight3D.new()
	sl.light_color = Color(0.95, 0.97, 1.0)
	sl.light_energy = energy * 2.2
	sl.spot_range = 14.0
	sl.spot_angle = 48.0
	sl.spot_angle_attenuation = 0.8
	sl.light_volumetric_fog_energy = 1.5
	sl.shadow_enabled = true
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 30.0
	add_child(sl)
	sl.position = fp + Vector3(0, 1.72, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.1
	sl.rotation = Vector3(-aim_down, yaw, 0)


## Zona investigada y restringida: perimetro, ruta segura, senal, foco, huellas de trabajo moderno y antiguo.
func _staged_sites() -> void:
	var yel := Color(0.75, 0.55, 0.12)
	var pink := Color(0.85, 0.25, 0.4)
	# --- orilla del tramo inundado (celdas 18,27 -> 18,28)
	var e := Vector3(18 * CELL, 0, 27.55 * CELL)
	var pst := []
	for x in [-0.85, -0.42, 0.42, 0.85]:
		var pp: Vector3 = _on_floor(e + Vector3(x, 0, 0), 0.6)
		props.spawn("poste_seguridad", self, pp, 0.0)
		pst.append(pp)
	_tape(pst[0] + Vector3(0, 0.9, 0), pst[1] + Vector3(0, 0.9, 0))
	_tape(pst[2] + Vector3(0, 0.9, 0), pst[3] + Vector3(0, 0.9, 0))
	# ruta segura: hueco central con postes guia y cuerda que baja al agua
	for z in [0.4, 1.6, 2.8]:
		for x in [-0.42, 0.42]:
			props.spawn("poste_guia", self, _on_floor(e + Vector3(x, 0, z), 0.6), 0.0)
	for x in [-0.42, 0.42]:
		_rope(_on_floor(e + Vector3(x, 0, 0.4), 0.6) + Vector3(0, 0.8, 0), _on_floor(e + Vector3(x, 0, 1.6), 0.6) + Vector3(0, 0.8, 0))
		_rope(_on_floor(e + Vector3(x, 0, 1.6), 0.6) + Vector3(0, 0.8, 0), _on_floor(e + Vector3(x, 0, 2.8), 0.6) + Vector3(0, 0.8, 0))
	var sgp := e + Vector3(-1.0, 0, -0.35)
	_sign("PELIGRO\nORILLA INESTABLE · AGUA PROFUNDA", Vector3(sgp.x, floor_y(sgp.x, sgp.z) + 1.4, sgp.z), PI, Color(0.62, 0.12, 0.08), 96, 0.0008, true, "posts")
	var rgp := e + Vector3(1.0, 0, -0.35)
	_sign("RUTA SEGURA\nSIGA LA CUERDA", Vector3(rgp.x, floor_y(rgp.x, rgp.z) + 1.35, rgp.z), PI, Color(0.15, 0.15, 0.15), 96, 0.0007, true, "posts")
	_led(e + Vector3(0.55, 0, -3.3), PI * 0.95, 0.45, 2.8)
	props.spawn("caja_muestras", self, _on_floor(e + Vector3(-0.6, 0, -2.0)), PI * 0.5)
	_old("cinta_metrica", e + Vector3(-0.2, 0, -1.1), 1.1)
	for z in [-0.95, -1.9]:
		props.spawn("estaca", self, _on_floor(e + Vector3(0.75, 0, z)), 0.0)
	_paint_decal("decal_topo", _on_floor(e + Vector3(0.2, 0, -0.9)), Vector3(0.4, 0.2, 0.4), Vector3.ZERO, pink)
	_paint_decal("decal_flecha", _on_floor(e + Vector3(0, 0, -1.6)) + Vector3(0, 0.02, 0), Vector3(0.7, 0.2, 0.35), Vector3(0, -PI * 0.5, 0), yel)
	# rastros antiguos, mas atras: farol, picota, polea, cuerda podrida y tablones caidos
	_old("farol", e + Vector3(-0.65, 0, -3.1), 0.3)
	_old("picota", e + Vector3(-0.6, 0, -4.6), 0.0, Vector3(0, 0, PI * 0.45))
	_old("cuerda_vieja", e + Vector3(0.5, 0, -5.3), 0.7)
	for k in 3:
		_old("tablon_b", e + Vector3(0.35 - k * 0.12, 0, -6.0 + k * 0.1), 0.0, Vector3.ZERO, true).position.y += k * 0.05
	# --- frente de tronadura: zona restringida (el cerramiento ya existe)
	var f := Vector3(18 * CELL, 0, 45.6 * CELL)
	_led(f + Vector3(-0.55, 0, -3.1), PI * 1.05, 0.35, 2.4)
	_paint_decal("decal_flecha", _on_floor(f + Vector3(0.5, 0, -1.2)) + Vector3(0, 0.02, 0), Vector3(0.7, 0.2, 0.35), Vector3(0, PI * 0.5, 0), yel)
	props.spawn("estaca", self, _on_floor(f + Vector3(0.75, 0, -0.45)), 0.0)
	props.spawn("caja_muestras", self, _on_floor(f + Vector3(-0.6, 0, -1.3)), PI * 0.5)
	_old("balde", f + Vector3(0.7, 0, -1.7), 0.0)
	_old("pala", f + Vector3(0.65, 0, -4.5), 0.0, Vector3(PI * 0.47, 0, 0))
	_old("chatarra_mina", f + Vector3(-0.5, 0, -4.9), 0.5)
	# --- restos antiguos repartidos con logica: junto a marcos, en el caseron y en la sala oriente
	for spot in [[Vector3(15 * CELL + 1.0, 0, 9 * CELL + 2.5), "balde"], [Vector3(16 * CELL, 0, 10 * CELL + 2.4), "pala"],
			[Vector3(46 * CELL, 0, 21 * CELL - 2.0), "farol"], [Vector3(47 * CELL - 1.2, 0, 22 * CELL), "chatarra_mina"],
			[Vector3(18 * CELL + 1.0, 0, 16 * CELL), "picota"], [Vector3(15 * CELL + 2.4, 0, 49 * CELL - 1.5), "polea"]]:
		var tilt := Vector3(0, 0, PI * 0.45) if spot[1] in ["picota", "pala"] else Vector3.ZERO
		_old(spot[1], spot[0], rng.randf() * TAU, tilt)
	# marcas de topografia y flechas de ruta pintadas en la pared de la galeria (capa B)
	for m in [[27, 14, "decal_flecha", 1.0], [28, 24, "decal_topo", -1.0], [27, 30, "decal_topo", 1.0], [27, 20, "decal_flecha", 1.0]]:
		var side: float = m[3]
		var cx: float = m[0] * CELL
		var cz: float = m[1] * CELL
		var wp2 := surf(cx + side * 1.6, cz, 0.45)
		_wall_decal(m[2], wp2 - Vector3(side, 0, 0) * 0.15, Vector3(-side, 0, 0), Vector3(0, 0, 1), Vector2(0.55, 0.28) if m[2] == "decal_flecha" else Vector2(0.35, 0.35), yel if m[2] == "decal_flecha" else pink)
	# geologia: calcita en el piso bajo los goteos (el hierro y la humedad de muros van en el shader)
	for gp in [Vector2(18, 29), Vector2(22, 31), Vector2(26, 38), Vector2(30, 36), Vector2(24, 40)]:
		var fp2 := surf(gp.x * CELL + 0.4, gp.y * CELL - 0.3, 0.0)
		_paint_decal("decal_calcita", fp2 + Vector3(0, 0.05, 0), Vector3(0.7, 0.3, 0.7), Vector3.ZERO, Color(1, 1, 1), 0.85)


## Calcomania sobre un muro: into_room = normal del muro hacia la galeria, along = direccion del texto/flecha.
func _wall_decal(tex: String, pos: Vector3, into_room: Vector3, along: Vector3, size: Vector2, tint: Color) -> void:
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/%s.png" % tex)
	dc.size = Vector3(size.x, 0.5, size.y)
	dc.modulate = tint
	dc.albedo_mix = 0.9
	add_child(dc)
	var y := into_room.normalized()
	var x := along.normalized()
	dc.global_transform = Transform3D(Basis(x, y, x.cross(y)), pos)


## Punto sobre el piso real, desplazado hacia el centro de la galeria si cayo dentro de la roca.
## Retira las piedras sueltas que quedarian dentro de un objeto colocado (nada fusionado con nada).
func _clear_rocks_under_props() -> void:
	var boxes := []
	for n in find_children("*", "Node3D", true, false):
		# solo props de la biblioteca: el robot aplastado ("robot_destrozado") se arma a mano y no esta en props.lib
		if n.has_meta("prop") and props.lib.has(String(n.get_meta("prop"))):
			boxes.append((n as Node3D).global_transform * props.aabb_of(String(n.get_meta("prop"))))
	for k in batch:
		var nm: String = String(k).split("|")[0]
		if nm in ["tubo", "via", "marco_a", "marco_b", "marco_c"]:
			var bb: AABB = props.aabb_of(nm)
			for xf in batch[k]:
				boxes.append((xf as Transform3D) * bb)
	var keep := []
	for rt in mm.get("rock", []):
		var rp: Vector3 = (rt as Transform3D).origin
		var rr: float = (rt as Transform3D).basis.get_scale().x * 0.6
		var hit := false
		for b in boxes:
			if (b as AABB).grow(rr).has_point(rp):
				hit = true
				break
		if not hit:
			keep.append(rt)
	mm["rock"] = keep


func _on_floor(p: Vector3, clear := 0.7) -> Vector3:
	# se aleja de la roca siguiendo el gradiente de ocupacion (perpendicular a la pared), sin correrse a lo largo del tunel
	var k := 0
	while occ_at(p.x, p.z) < clear and k < 24:
		var e := 0.1
		var g := Vector2(occ_at(p.x + e, p.z) - occ_at(p.x - e, p.z), occ_at(p.x, p.z + e) - occ_at(p.x, p.z - e))
		if g.length() < 0.0005:
			break
		g = g.normalized() * 0.06
		p += Vector3(g.x, 0, g.y)
		k += 1
	return Vector3(p.x, floor_y(p.x, p.z), p.z)


func _crate(pos: Vector3, rot_y: float, loot: Array, s := 0.8) -> void:
	pos.y = floor_y(pos.x, pos.z) - 0.02             # asentada en el piso real (la roca tiene relieve)
	var sb := _inter(pos, Vector3(s, s * 0.8, s), {"kind": "search", "name": "caja de madera", "loot": loot}, true, rot_y)
	var cn: Node3D = props.spawn("caja_madera", sb, Vector3.ZERO, 0.0, {"M_wood": mats["wood_old"]}, Vector3(s / 0.7, s * 0.8 / 0.525, s / 0.7))
	sb.set_meta("lid", props.part(cn, "tapa"))
	sb.set_meta("lid_open", Vector3(-1.9, 0, 0))


var toolbox_paint: StandardMaterial3D


func _toolbox(pos: Vector3, rot_y: float, loot: Array) -> void:
	# (25-11 b) la tapa se abre y lo de adentro se ve y se toma por separado (antes se "rebuscaba" a ciegas)
	var sb := _inter(pos, Vector3(0.55, 0.3, 0.28), {"kind": "search", "name": "caja de herramientas", "art": "la "}, false, rot_y)
	# (19-11) caja de herramientas de acero pintada rojo (como las de verdad): la gris oscura no se distinguia
	if toolbox_paint == null:
		toolbox_paint = StandardMaterial3D.new()
		toolbox_paint.albedo_color = Color(0.52, 0.06, 0.035)
		toolbox_paint.roughness = 0.42
		toolbox_paint.metallic = 0.35
	var tb: Node3D = props.spawn("caja_metal", sb, Vector3.ZERO, 0.0, {"M_steel_dark": toolbox_paint}, Vector3(0.9, 0.75, 0.7))
	ray_mesh(tb)
	sb.set_meta("lid", props.part(tb, "tapa"))
	sb.set_meta("lid_open", Vector3(1.95, 0, 0))
	sb.set_meta("stock", trim_stock(loot, 0))
	for k in loot.size():
		stock_item(sb, String(loot[k]), Vector3(-0.15 + 0.3 * float(k) / maxf(1.0, float(loot.size() - 1)), 0.008, -0.06), randf_range(-0.4, 0.4), loot)


func _barrel(pos: Vector3) -> void:
	props.spawn("tambor", self, Vector3(pos.x, floor_y(pos.x, pos.z) - 0.02, pos.z), rng.randf() * TAU, {"M_drum": mats["rust"], "M_tambor_print": mats["rust"]})


func _rubble(c: Vector3, radius: float, count: int, big := 0.5) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var s := rng.randf_range(0.1, big)
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = floor_y(p.x, p.z) + s * 0.3
		_add("rock", Transform3D(Basis.from_euler(Vector3(rng.randf() * 3, a, rng.randf() * 3)) * Basis.from_scale(Vector3(s, s * 0.7, s * 1.2)), p))


func _timber_set(p: Vector3, along_x: bool, hgt: float) -> void:
	## marco de madera modular (A/B/C) con cunas y tirantes; leve variacion de giro, nunca identicos seguidos
	var kind: String = ["marco_a", "marco_b", "marco_c"][timber_i % 3]
	timber_i += 1 + int(rng.randf() < 0.3)
	var rot := (PI * 0.5 if along_x else 0.0) + rng.randf_range(-0.05, 0.05) + (PI if rng.randf() < 0.5 else 0.0)
	var sc := hgt / 2.55
	_bt(kind, Transform3D(Basis(Vector3.UP, rot) * Basis.from_scale(Vector3(0.92, sc, 0.92)), p - Vector3(0, 0.05, 0)))


func _ladder(base: Vector3, height: float, rot_y: float) -> Node3D:
	var nd3 := Node3D.new()
	add_child(nd3)
	nd3.position = base
	nd3.rotation.y = rot_y
	for s in [-0.22, 0.22]:
		_box(nd3, Vector3(0.05, height, 0.05), Vector3(s, height * 0.5, 0), mats["steel"])
	var y := 0.3
	while y < height:
		_box(nd3, Vector3(0.44, 0.035, 0.035), Vector3(0, y, 0), mats["steel"])
		y += 0.32
	return nd3


# ------------------------------------------------------------------ NIVEL -640
func _props_mine() -> void:
	var prev_bulb = null
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://game/water.gdshader")
	var wn := FastNoiseLite.new()
	wn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wn.frequency = 0.02
	wn.fractal_octaves = 3
	var wt := NoiseTexture2D.new()
	wt.width = 256
	wt.height = 256
	wt.seamless = true
	wt.as_normal_map = true
	wt.bump_strength = 5.0
	wt.noise = wn
	water_mat.set_shader_parameter("nmap", wt)
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	wst.set_normal(Vector3.UP)
	var idx := 0
	for c in open_cells:
		var tt: String = g[c.y][c.x]
		if tt == "k":
			continue
		idx += 1
		var P := Vector3(c.x * CELL, 0, c.y * CELL)
		var ns := is_open(c.x, c.y - 1) or is_open(c.x, c.y + 1)      # corre norte-sur
		var ew := is_open(c.x - 1, c.y) or is_open(c.x + 1, c.y)
		var along_x := ew and not ns
		if tt == ":":
			# rieles y durmientes
			var d := Vector3(0, 0, 1) if not along_x else Vector3(1, 0, 0)
			var sd := Vector3(1, 0, 0) if not along_x else Vector3(0, 0, 1)
			var fy := floor_y(P.x, P.z)
			_bt("via", Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI * 0.5), P + Vector3(0, fy - 0.02, 0)), "rust")
			# CAPA RECIENTE · ventilacion auxiliar: ducto flexible negro colgado con flejes y cadena a pernos de roca (cada 1,5 m)
			var yaw := 0.0 if along_x else PI * 0.5
			var cy := surf(P.x + sd.x * -0.7, P.z + sd.z * -0.7, 1.0).y
			var dp := P + sd * -0.7 + Vector3(0, fy + 2.75, 0)       # altura constante: el tramo es continuo
			var _cy = cy
			_bt("ducto_flex", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(CELL, 1, 1)), dp))
			for k in [-0.75, 0.75]:
				_bt("fleje", Transform3D(Basis(Vector3.UP, yaw), dp + d * k))
			for sgn in [-1, 1]:
				var nx: int = c.x + int(d.x) * sgn
				var nz: int = c.y + int(d.z) * sgn
				if t(nx, nz) != ":":
					# el tramo termina en una boca de descarga con rejilla, no en un corte abierto
					var cap := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.27
					cm.bottom_radius = 0.23
					cm.height = 0.12
					cap.mesh = cm
					cap.material_override = props.mats["M_steel_dark"]
					add_child(cap)
					cap.position = dp + d * (CELL * 0.5 * sgn)
					cap.rotation = Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
			# CAPA RECIENTE · aire comprimido: acero amarillo industrial en mensulas de muro cada 1,5 m
			var wall_p := surf(P.x + sd.x * 1.6, P.z + sd.z * 1.6, 0.35)
			var off := clampf((wall_p - P).dot(sd) - 0.17, 0.8, 1.35)
			var pp := P + sd * off + Vector3(0, fy + 1.35, 0)
			_bt("tubo", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(CELL, 1, 1)), pp), "air")
			for k in [-0.75, 0.75]:
				_bt("mensula", Transform3D(Basis(Vector3.UP, atan2(-sd.x, -sd.z) + PI), pp + d * k + sd * 0.12))
			for sgn in [-1, 1]:
				var nx2: int = c.x + int(d.x) * sgn
				var nz2: int = c.y + int(d.z) * sgn
				if t(nx2, nz2) != ":":
					_bt("tapon", Transform3D(Basis(Vector3.UP, yaw + (PI if sgn < 0 else 0.0)), pp + d * (CELL * 0.5 * sgn)))
		if tt == ":" or (tt == "." and c.y == 14):
			# ampolletas incandescentes colgadas de un cable por la pared
			var sd2 := Vector3(1, 0, 0) if not along_x else Vector3(0, 0, 1)
			var bp := P + sd2 * 0.95 + Vector3(0, 2.45, 0)
			if idx % 2 == 0:
				var dead := rng.randf() < (0.22 if zone == 1 else 0.55) or (zone == 1 and c.y > 30)
				_bulb(bp, 0.0 if dead else rng.randf_range(1.3, 1.9), 1 if rng.randf() < 0.18 else 0)
			if prev_bulb != null and (prev_bulb as Vector3).distance_to(bp) < CELL * 1.6:
				_cable(prev_bulb, bp)
			prev_bulb = bp
		if tt == "t":
			_timber_set(P + Vector3(0, floor_y(P.x, P.z), 0), along_x, 2.5)
			if rng.randf() < 0.2:
				_add("wood", _xf(P + Vector3(rng.randf_range(-0.6, 0.6), floor_y(P.x, P.z) + 0.06, rng.randf_range(-0.6, 0.6)), Vector3(0.2, 0.07, 1.8), Vector3(0, rng.randf() * TAU, 0)))
		if false and tt == "t" and rng.randf() < 0.45:      # canerias viejas en el piso: quitadas (se veian como llaves de agua)
			# CAPA ANTIGUA · cañeria de hierro abandonada, baja junto a la pared, sobre soportes viejos de madera
			var sdo := Vector3(1, 0, 0) if not along_x else Vector3(0, 0, 1)
			var yawo := 0.0 if along_x else PI * 0.5
			var po := P + sdo * -1.05 + Vector3(0, floor_y(P.x, P.z) + 0.45, 0)
			_bt("tubo", Transform3D(Basis(Vector3.UP, yawo) * Basis.from_scale(Vector3(CELL * 0.9, 0.8, 0.8)), po), "old")
			var dd := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
			for k in [-0.9, 0.9]:
				_add("wood", _xf(po + dd * k - Vector3(0, 0.25, 0), Vector3(0.12, 0.42, 0.12)))
		if tt in ["n", "C", "W"]:
			# estalactitas solo en cavidades naturales (no en labores excavadas); color calcita
			for i in rng.randi_range(2, 5) + (3 if tt in ["C", "W"] else 0):
				var sx := P.x + rng.randf_range(-1.4, 1.4)
				var sz := P.z + rng.randf_range(-1.4, 1.4)
				var ln := rng.randf_range(0.3, 1.1) * (2.0 if tt in ["C", "W"] else 1.0)
				var r := ln * rng.randf_range(0.1, 0.18)
				var top := surf(sx, sz, 1.0)
				# estalactita colgando (forma al azar entre las variantes, base metida en la roca)
				var cb := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.06, 0.06))
				_add("stal%d" % rng.randi_range(0, 2), Transform3D(cb * Basis.from_scale(Vector3(r * rng.randf_range(0.85, 1.15), ln, r * rng.randf_range(0.85, 1.15))), top + Vector3(0, 0.25, 0)))
				if rng.randf() < 0.3 and not tt in WET:
					_stalagmite(Vector3(sx, 0, sz), ln, r)
		if false:
			var hh := CELL * 0.5
			var x0 := P.x - hh
			var x1 := P.x + hh
			var z0 := P.z - hh
			var z1 := P.z + hh
			var rects := [[x0, z0, x1, z1]]
			for sd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nt := t(c.x + sd[0], c.y + sd[1])
				if nt != "#" and not nt in WET:
					if sd[0] == 1:
						rects.append([x1, z0, x1 + 1.4, z1])
					elif sd[0] == -1:
						rects.append([x0 - 1.4, z0, x0, z1])
					elif sd[1] == 1:
						rects.append([x0, z1, x1, z1 + 1.4])
					else:
						rects.append([x0, z0 - 1.4, x1, z0])
			for r in rects:
				var wy := -0.32
				for v in [Vector3(r[0], wy, r[1]), Vector3(r[2], wy, r[1]), Vector3(r[2], wy, r[3]), Vector3(r[0], wy, r[1]), Vector3(r[2], wy, r[3]), Vector3(r[0], wy, r[3])]:
					wst.add_vertex(v)
		if not tt in WET:
			# piedras agrupadas al pie de las paredes (caidas de fracturas), nunca en el centro de la ruta ni en la via
			for sd2 in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				if is_open(c.x + sd2[0], c.y + sd2[1]):
					continue
				var chance := 0.55 if tt in ["O", "C", "n", "t", "F"] else (0.06 if tt in SHOT else 0.25)
				if rng.randf() < chance:
					var foot := P + Vector3(sd2[0], 0, sd2[1]) * 1.05 + Vector3(sd2[1], 0, sd2[0]) * rng.randf_range(-0.9, 0.9)
					_rubble(foot, 0.35, rng.randi_range(2, 5), 0.25 if tt in [":", "R"] else 0.45)


	# goteo real en las zonas humedas (tramo inundado, laguna y caverna)
	var gs: AudioStreamWAV = load("res://audio/amb_goteo.wav")
	gs.loop_mode = AudioStreamWAV.LOOP_FORWARD
	gs.loop_end = int(gs.get_length() * gs.mix_rate)
	_seep_sounds()
	for gp in _drip_spots():
		var ap := AudioStreamPlayer3D.new()
		ap.stream = gs
		ap.volume_db = -8.0
		ap.unit_size = 4.0
		ap.max_distance = 22.0
		ap.bus = "Cueva"
		ap.autoplay = true
		ap.pitch_scale = 0.9 + fmod(gp.x * 0.37, 0.2)
		ap.position = Vector3(gp.x * CELL, 2.0, gp.y * CELL)
		add_child(ap)
	# lamina de agua: un plano por zona inundada (rectangulo envolvente + margen); bajo la roca no se ve
	var seen := {}
	for c0 in open_cells:
		if not t(c0.x, c0.y) in WET or seen.has(c0):
			continue
		var lo := Vector2(c0) * CELL
		var hi := lo
		var stack: Array = [c0]
		seen[c0] = true
		while not stack.is_empty():
			var cc: Vector2i = stack.pop_back()
			lo = lo.min(Vector2(cc) * CELL)
			hi = hi.max(Vector2(cc) * CELL)
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc2: Vector2i = cc + dv
				if t(nc2.x, nc2.y) in WET and not seen.has(nc2):
					seen[nc2] = true
					stack.append(nc2)
		lo -= Vector2.ONE * (CELL * 0.5 + 1.6)
		hi += Vector2.ONE * (CELL * 0.5 + 1.6)
		var wy := WATER_Y
		var lagoon := t(c0.x, c0.y) == "W" or t(c0.x + 1, c0.y) == "W" or t(c0.x, c0.y + 1) == "W"
		var rst := SurfaceTool.new()
		rst.begin(Mesh.PRIMITIVE_TRIANGLES)
		rst.set_normal(Vector3.UP)
		for v in [Vector3(lo.x, wy, lo.y), Vector3(hi.x, wy, lo.y), Vector3(hi.x, wy, hi.y), Vector3(lo.x, wy, lo.y), Vector3(hi.x, wy, hi.y), Vector3(lo.x, wy, hi.y)]:
			rst.add_vertex(v)
		# tunel inundado: agua barrosa y parda con sedimento; laguna: oscura, limpia y casi inmovil
		var wm: ShaderMaterial = water_mat.duplicate()
		if lagoon:
			wm.set_shader_parameter("shallow_col", Vector3(0.03, 0.04, 0.04))
			wm.set_shader_parameter("deep_col", Vector3(0.003, 0.009, 0.012))
			wm.set_shader_parameter("turbidity", 0.0)
			wm.set_shader_parameter("flow", 0.3)
		else:
			wm.set_shader_parameter("shallow_col", Vector3(0.12, 0.085, 0.05))
			wm.set_shader_parameter("deep_col", Vector3(0.05, 0.035, 0.02))
			wm.set_shader_parameter("turbidity", 0.85)
			wm.set_shader_parameter("flow", 1.0)
		water_mats.append(wm)
		var rmi := MeshInstance3D.new()
		rmi.mesh = rst.commit()
		rmi.material_override = wm
		add_child(rmi)
	var wmi := MeshInstance3D.new()
	wmi.mesh = wst.commit()
	wmi.material_override = water_mat
	add_child(wmi)
	if zone == 1:
		_props_zone1()
	else:
		_props_zone2()


func _drip_spots() -> Array:
	if zone == 2:
		return [Vector2(18, 24), Vector2(32, 24), Vector2(20, 32), Vector2(34, 22), Vector2(10, 32)]
	return [Vector2(34, 26), Vector2(35, 29), Vector2(17, 37), Vector2(19, 38), Vector2(16, 34), Vector2(18, 40), Vector2(10, 36), Vector2(3, 41)]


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


var rock_tm: Array = []         # TriangleMesh de la roca: rayos exactos durante la construccion (sin fisica)
var terrain_body: StaticBody3D  # colision de la roca (para apoyar objetos con rayos)
var mine                       # mine640.gd: contenido del nivel -640 (rework 2026-11-16)


func _props_zone1() -> void:
	mine = load("res://game/mine640.gd").new()
	add_child(mine)
	mine.build(self)
	mine.visible = world == null or world.in_mine or world.auto
	_clear_rocks_under_props()


# ------------------------------------------------------------------ INSTALACIONES
func _props_facility_antigua() -> void:
	var tube := _flat(Color(0.85, 0.92, 1.0), 0.3, 3.0)
	for c in [Vector2i(2, 2), Vector2i(5, 2), Vector2i(2, 4), Vector2i(5, 4), Vector2i(10, 3)]:
		var p := Vector3(c.x * CELL, 3.3, c.y * CELL)
		_box(self, Vector3(1.4, 0.06, 0.25), p, tube)
		var l := OmniLight3D.new()
		l.light_color = Color(0.85, 0.92, 1.0)
		l.light_energy = 1.5
		l.omni_range = 9.0
		l.position = p + Vector3(0, -0.2, 0)
		add_child(l)
		bulbs.append([l, 1.5, rng.randf() * 100.0, 1 if c.x == 5 and c.y == 4 else 0, tube])
	# consolas con pantallas
	var scr := _flat(Color(0.2, 0.6, 0.75), 0.3, 1.6)
	var red := _flat(Color(0.9, 0.12, 0.08), 0.3, 2.0)
	for i in 3:
		var p := Vector3(2.0 + i * 2.6, 0, 0.6 * CELL - 0.9)
		_add("steel", _xf(p + Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 0.7)))
		_box(self, Vector3(1.6, 0.9, 0.06), p + Vector3(0, 1.5, -0.2), mats["dark"])
		_box(self, Vector3(1.45, 0.75, 0.02), p + Vector3(0, 1.5, -0.16), red if i == 1 else scr)
	_sign("SIN SENAL\nNIVEL -640", Vector3(2.0 + 2.6, 1.5, 0.6 * CELL - 1.03), 0.0, Color(1, 1, 1), 26)
	_sign("YACIMIENTO SANTA BARBARA\nCONTROL DE FAENA", Vector3(4 * CELL, 2.7, 5.5 * CELL - 0.06), PI, Color(0.85, 0.85, 0.8), 40)
	# casilleros de practica
	_locker(Vector3(1.2 * CELL, 0, 5.5 * CELL - 0.35), PI, ["barra"], "casillero")
	_locker(Vector3(1.2 * CELL + 0.66, 0, 5.5 * CELL - 0.35), PI, [], "casillero")
	_crate(Vector3(6.6 * CELL, 0, 5 * CELL), 0.3, ["agua"])
	# franjas de peligro y compuerta de acero
	var dp := Vector3(8 * CELL, 0, 3 * CELL)
	for s in [-1.0, 1.0]:
		_add("yellow", _xf(dp + Vector3(-1.9, 1.65, s * 1.42), Vector3(0.5, 3.3, 0.14)))
	_add("yellow", _xf(dp + Vector3(-1.9, 3.2, 0), Vector3(0.5, 0.25, 3.0)))
	door = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 3.4, 3.2)
	cs.shape = bs
	cs.position.y = 1.7
	door.add_child(cs)
	_box(door, Vector3(0.22, 3.4, 3.2), Vector3(0, 1.7, 0), mats["steel"])
	for i in 4:
		_box(door, Vector3(0.26, 0.08, 3.2), Vector3(0, 0.5 + i * 0.8, 0), mats["rust"])
	add_child(door)
	door.position = dp + Vector3(-0.9, 0, 0)
	_sign("PIQUE PRINCIPAL", dp + Vector3(-1.62, 2.75, 0), -PI * 0.5, Color(0.95, 0.8, 0.2), 36)
	# pique: escotilla con escalera
	var hp := Vector3(10 * CELL, 0, 3 * CELL)
	var hatch := _inter(hp, Vector3(1.6, 1.2, 1.6), {"kind": "descend", "name": "escalera del pique"}, false)
	_box(hatch, Vector3(1.5, 0.02, 1.5), Vector3(0, 0.02, 0), mats["dark"])
	for s in [-1.0, 1.0]:
		_box(hatch, Vector3(1.7, 0.12, 0.1), Vector3(0, 0.06, s * 0.8), mats["yellow"])
		_box(hatch, Vector3(0.1, 0.12, 1.7), Vector3(s * 0.8, 0.06, 0), mats["yellow"])
		_box(hatch, Vector3(0.05, 1.0, 0.05), Vector3(s * 0.8, 0.5, 0.8), mats["yellow"])
		_box(hatch, Vector3(0.05, 1.0, 0.05), Vector3(s * 0.8, 0.5, -0.8), mats["yellow"])
	_box(hatch, Vector3(1.7, 0.05, 0.05), Vector3(0, 1.0, 0.8), mats["yellow"])
	var lad := _ladder(hp + Vector3(0, -0.6, -0.55), 1.9, 0.0)
	lad.name = "LadderTop"
	# robots obreros
	var Robot = load("res://game/robot.gd")
	for info in [["capataz", "CAPATAZ U-1", Vector3(4 * CELL, 0, 2.2 * CELL), 0.4, Color(0.85, 0.55, 0.1), 0.8],
			["topo", "TOPO-3", Vector3(6.6 * CELL, 0, 3 * CELL - 1.6), -1.9, Color(0.75, 0.6, 0.12), 1.25],
			["mula", "MULA-7", Vector3(2.4 * CELL, 0, 4.4 * CELL), 2.3, Color(0.5, 0.52, 0.5), 0.6]]:
		var r = Robot.new()
		add_child(r)
		r.position = info[2]
		r.rotation.y = info[3]
		r.setup(self, info[1], info[4], info[5])
		var sb := _inter(info[2], Vector3(0.9, 1.9, 0.9), {"kind": "talk", "who": info[0], "name": info[1]}, true)
		sb.set_meta("robot", r)
		robots[info[0]] = r


# ------------------------------------------------------------------ PICOTA Y PIQUE CIEGO (zona 1)
var winze_rocks: Array = []           # rocas que tapan el pique ciego de la tronadura
var winze_body: StaticBody3D


## Malla de roca suelta: esfera deformada con ruido (cada semilla da una forma distinta).
func boulder_mesh(seed_i: int, rad := 1.0) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 14
	sm.rings = 9
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nz := FastNoiseLite.new()
	nz.seed = seed_i
	nz.frequency = 1.3
	for i in vs.size():
		var v := vs[i]
		var k := 1.0 + 0.28 * nz.get_noise_3dv(v * 2.0) + 0.08 * nz.get_noise_3dv(v * 6.0)
		v *= k
		v.y *= 0.72                     # las rocas caidas quedan apoyadas, no esfericas
		v.y = maxf(v.y, -0.3)           # base aplanada
		vs[i] = v * rad
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in ids:
		st.add_vertex(vs[i])
	st.generate_normals()
	return st.commit()


## Pique ciego (winze) con collar de madera y escalera, tapado por rocas grandes de la tronadura.
func _winze_blocked(p: Vector3) -> void:
	var fy := floor_y(p.x, p.z)
	var c := Vector3(p.x, fy, p.z)
	# boca: fondo negro (no hay piso) y collar de vigas
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.5, 0.02, 1.5)
	hole.mesh = hm
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0, 0, 0)
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.material_override = black
	hole.position = c + Vector3(0, 0.03, 0)
	add_child(hole)
	for k in 4:
		var a := k * PI * 0.5
		var off := Vector3(sin(a), 0, cos(a)) * 0.85
		_add("wood", Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(1.9, 0.2, 0.22)), c + off + Vector3(0, 0.1, 0)))
	_ladder(c + Vector3(0, -3.5, -0.66), 3.9, 0.0)     # asoma 40 cm por el borde de la boca
	_sign("PIQUE CIEGO 7-B\nNO HABILITADO", c + Vector3(1.6, 1.5, -0.2), -PI * 0.5, Color(0.92, 0.8, 0.45), 96, 0.0007, true, "posts")
	winze_body = _inter(c, Vector3(1.4, 0.5, 1.4), {"kind": "winze", "name": "pique ciego"}, false)
	# una roca grande encajada en la boca y una mediana apoyada encima (como quedaron tras la tronadura)
	winze_c = c
	# una sola roca grandota encajada sobre la boca; tapa el collar completo
	var big := make_rock(c + Vector3(0, 0.36, 0), 2.0, 41)     # ~2 m de ancho: cubre boca y collar
	big.rotation.y = 0.6
	# escombro chico alrededor (solo decorado, no estorba)
	_rubble(c + Vector3(1.4, 0, 0.6), 0.7, 8, 0.22)
	_rubble(c + Vector3(-1.3, 0, -0.5), 0.6, 6, 0.2)


var winze_c := Vector3.ZERO
var blast_rocks: Array = []
var charge_pos := Vector3.ZERO
const HOLE_R := 0.75
const ROCK_HP := 4                  # golpes de picota que aguanta cualquier roca


## Roca partible: cuerpo rigido congelado (estatico) con forma convexa de su propia malla.
## Si la roca de abajo desaparece, se descongela y cae con fisica.
func make_rock(pos: Vector3, r: float, seed_i: int, frozen := true) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 1 | 16
	rb.collision_mask = 1
	rb.mass = 900.0 * r * r * r
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	rb.freeze = frozen
	var mesh := boulder_mesh(seed_i, r)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape(true, true)
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats["rock"]
	rb.add_child(mi)
	add_child(rb)
	rb.global_position = pos
	rb.set_meta("inter", {"kind": "rock", "name": "roca", "hp": ROCK_HP, "r": r})
	rb.set_meta("mesh", mi)
	winze_rocks.append(rb)
	return rb


func _alive_rocks() -> Array:
	var out := []
	for r in winze_rocks:
		if is_instance_valid(r) and not (r as Node).is_queued_for_deletion() and (r as CollisionObject3D).collision_layer != 0:
			out.append(r)
	return out


## Rocas que todavia tapan la boca del pique.
func rocks_left() -> int:
	var n := 0
	for r in _alive_rocks():
		var p: Vector3 = (r as Node3D).global_position
		var rr: float = (r as Node).get_meta("inter")["r"]
		if Vector2(p.x - winze_c.x, p.z - winze_c.z).length() < HOLE_R + rr * 0.6 and p.y < winze_c.y + 2.5:
			n += 1
	return n


## La roca rota revienta: la malla se infla un instante y desaparece, y salen esquirlas que vuelan en arco,
## giran y se disuelven (sin fisica: no dejan escombro ni gastan CPU en el visor). Lo que estaba apoyado encima cae.
func break_rock(rb: RigidBody3D) -> void:
	var r: float = rb.get_meta("inter")["r"]
	var at := rb.global_position
	rb.collision_layer = 0
	for o in _alive_rocks():
		if o.has_meta("rests_on") and o.get_meta("rests_on") == rb:
			o.remove_meta("rests_on")
			(o as RigidBody3D).freeze = false
			(o as RigidBody3D).apply_central_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (o as RigidBody3D).mass * 0.5)
			_settle_later(o)
	var mi: MeshInstance3D = rb.get_meta("mesh")
	var tw := rb.create_tween()
	tw.tween_property(mi, "scale", mi.scale * 1.12, 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_callback(rb.queue_free)
	_shatter(at, r)
	get_tree().create_timer(0.4).timeout.connect(func(): world.on_rock_settled())


func _shatter(at: Vector3, r: float) -> void:
	var m: StandardMaterial3D = (mats["rock"] as StandardMaterial3D).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	var shards := []
	var n := clampi(int(8 + r * 6.0), 8, 20)
	for i in n:
		var s := MeshInstance3D.new()
		var sz := r * randf_range(0.1, 0.24)
		s.mesh = boulder_mesh(randi() % 900, sz)
		s.material_override = m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)
		var a := randf() * TAU
		var p0 := Vector3(cos(a), randf_range(0.0, 0.8), sin(a)) * r * 0.35
		s.position = p0
		var v := Vector3(cos(a), randf_range(0.5, 1.6), sin(a)) * randf_range(1.6, 3.6) * clampf(0.6 + r * 0.3, 0.7, 1.4)
		var w := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		shards.append([s, p0, v, w])
	var floor_y := -r * 0.45
	var life := 1.1
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(t: float):
		for sh in shards:
			var node: MeshInstance3D = sh[0]
			var p: Vector3 = sh[1] + sh[2] * t + Vector3(0, -6.5, 0) * t * t
			p.y = maxf(p.y, floor_y)
			node.position = p
			node.rotation = sh[3] * t
			node.scale = Vector3.ONE * (1.0 - smoothstep(0.45, 1.0, t / life) * 0.85)
		, 0.0, life, life)
	tw.tween_property(m, "albedo_color:a", 0.0, life * 0.55).set_delay(life * 0.45).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


## Cuando un trozo deja de moverse: si quedo sobre la boca y es chico, cae por el pique; si no, se congela.
func _settle_later(b: RigidBody3D) -> void:
	get_tree().create_timer(1.3).timeout.connect(func():
		if not is_instance_valid(b):
			return
		var p := b.global_position
		var rr: float = b.get_meta("inter")["r"]
		# todo trozo que cabe por la boca (hasta ~1,2 m) y quedo encima, se va por el pique
		var over := Vector2(p.x - winze_c.x, p.z - winze_c.z).length() < HOLE_R + rr * 0.6
		if over and rr < 1.25:          # (r es el diametro aprox.: hasta ~1,2 m cabe por la boca)
			_drop_in_hole(b)
		else:
			b.freeze = true
			if rr < 0.2:
				b.collision_layer = 0
		world.on_rock_settled())


func _drop_in_hole(b: RigidBody3D) -> void:
	## la roca chica que queda sobre la boca se hunde en la oscuridad y se disuelve con un degradado
	b.collision_layer = 0
	b.freeze = true
	var mi: MeshInstance3D = b.get_meta("mesh")
	var m: StandardMaterial3D = (mats["rock"] as StandardMaterial3D).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mi.material_override = m
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "albedo_color", Color(0.15, 0.12, 0.1, 0.0), 1.4)
	tw.tween_property(b, "global_position:y", b.global_position.y - 0.6, 1.4).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(b.queue_free)
	# golpes cada vez mas lejanos contra las paredes del pique
	for k in 3:
		get_tree().create_timer(0.35 + k * 0.55).timeout.connect(func():
			world.play3d("piedra", winze_c - Vector3(0, 1.0 + k, 0), -4.0 - k * 6.0, 0.8 - k * 0.08))


## Picota moderna dejada por la cuadrilla junto a la caja de muestras de la tronadura.
func _modern_pick(p: Vector3) -> void:
	var n := _old("picota_moderna", p, 0.0, Vector3(0, 0, PI * 0.47))
	var sb := _inter(n.position - Vector3(0, 0.05, 0), Vector3(1.0, 0.3, 1.0), {"kind": "pick", "name": "picota"}, false)
	sb.set_meta("outline_node", n)
	sb.set_meta("prop_node", n)


# ------------------------------------------------------------------ ZONA 2: galerias antiguas bajo el pique ciego
const Z2_START := Vector2i(5, 5)
const Z2_EXIT := Vector2i(71, 4)


func _layout2() -> void:
	for z in GH:
		var row := []
		for x in GW:
			row.append("#")
		g.append(row)
	carve(4, 4, 6, 6, "O")          # fondo del pique ciego (llegada)
	carve(7, 5, 16, 5, "t")
	carve(17, 3, 20, 7, "O")        # J1
	carve(18, 8, 18, 14, "t")
	carve(16, 15, 21, 18, "O")      # J2
	carve(5, 7, 5, 16, "n")
	carve(5, 17, 15, 17, "t")       # vuelta 1: llegada -> J1 -> J2 -> llegada
	carve(9, 18, 9, 26, "t")        # estocada ciega
	carve(21, 5, 30, 5, ":")        # via antigua
	carve(31, 3, 35, 8, "R")        # J3: sala de faena abandonada
	carve(36, 6, 42, 6, ".")        # estocada ciega
	carve(33, 9, 33, 20, "t")
	carve(34, 13, 40, 13, "n")      # grieta sin salida
	carve(29, 21, 37, 27, "C")      # J4: caverna
	carve(31, 23, 33, 25, "W")
	carve(22, 16, 28, 16, ".")      # vuelta 2: J2 -> J4
	carve(28, 17, 28, 21, ".")
	carve(18, 19, 18, 30, "w")      # galeria inundada
	carve(14, 31, 22, 34, "O")      # J5
	carve(33, 28, 33, 33, "n")
	carve(23, 34, 33, 34, "t")      # vuelta 3: J4 -> J5
	carve(6, 32, 13, 32, "m")       # barro
	carve(6, 33, 6, 42, "t")
	carve(6, 43, 14, 43, ".")
	carve(18, 35, 18, 42, ":")
	carve(19, 41, 23, 41, ".")
	carve(24, 39, 30, 42, "C")      # caverna lateral sin salida
	carve(15, 43, 22, 46, "R")      # J6
	carve(23, 45, 43, 45, "t")      # vuelta 5: J6 -> J7
	carve(38, 24, 44, 24, "t")
	carve(44, 25, 44, 38, "n")
	carve(40, 39, 47, 44, "O")      # J7
	# --- ampliacion: mas salas, vueltas largas y atajos estrechos (gateras) para esconderse y despistar
	carve(48, 42, 58, 42, "t")      # J7 -> gran caverna oriente
	carve(59, 36, 67, 46, "C")      # J8: gran caverna con laguna
	carve(62, 39, 64, 42, "W")
	carve(63, 20, 63, 35, "n")
	carve(58, 14, 66, 19, "O")      # J9: caseron oriente
	carve(42, 7, 42, 15, ".")       # la estocada (42,6) ahora sigue al sur
	carve(43, 16, 57, 16, ":")      # via larga hacia J9
	carve(62, 7, 62, 13, "t")
	carve(56, 2, 68, 6, "R")        # J10: sala de maquinas
	carve(42, 3, 42, 5, ".")
	carve(43, 3, 55, 3, "t")        # J3 -> J10 por arriba
	carve(69, 4, 71, 4, "n")        # chimenea de salida (sellada por un derrumbe)
	carve(63, 47, 63, 54, "t")
	carve(52, 55, 66, 58, "O")      # J11: polvorin y bodegas
	carve(30, 56, 51, 56, ".")
	carve(30, 47, 30, 55, "t")
	carve(18, 47, 18, 55, "m")
	carve(8, 56, 29, 56, "t")       # gran vuelta sur
	carve(8, 44, 8, 55, "n")
	carve(10, 6, 10, 16, "n")       # atajo: galeria norte -> vuelta 1
	carve(24, 17, 24, 33, "n")      # atajo: J2 -> galeria de J5
	carve(38, 25, 38, 44, "n")      # atajo: J4 -> galeria sur
	carve(50, 17, 50, 41, "n")      # atajo largo: via de J9 -> J7/oriente
	carve(45, 27, 49, 27, "n")      # gatera entre atajos
	carve(54, 43, 54, 54, ".")      # oriente -> sur
	carve(46, 50, 53, 50, "t")
	carve(46, 46, 46, 49, "t")      # sala chica sin salida con cajones
	carve(44, 48, 47, 49, "O")
	for z in GH:
		for x in GW:
			if g[z][x] != "#":
				open_cells.append(Vector2i(x, z))


func _props_zone2() -> void:
	# llegada: la escalera del pique cortada, escombros que cayeron con el jugador
	var s0 := center(Z2_START.x, Z2_START.y)
	_ladder(Vector3(s0.x + 0.4, floor_y(s0.x, s0.z) + 2.8, s0.z - 0.9), 3.2, 0.0)
	_rubble(s0 + Vector3(0.6, 0, -0.9), 1.0, 14, 0.4)
	# salas con luminarias viejas (la mayoria muerta o parpadeando)
	for rc in [[Vector2i(33, 5), 1.5, 1], [Vector2i(18, 44), 1.4, 0], [Vector2i(21, 44), 1.2, 1], [Vector2i(43, 41), 1.3, 1], [Vector2i(18, 16), 1.0, 1], [Vector2i(5, 5), 0.9, 1]]:
		var cc: Vector2i = rc[0]
		var bp := center(cc.x, cc.y)
		bp.y = minf(floor_y(bp.x, bp.z) + 3.0, surf(bp.x, bp.z, 1.0).y - 0.4)
		_bulb(bp, rc[1], rc[2])
	# restos de un turno anterior que nadie registro
	for sp in [[Vector2i(18, 5), "farol"], [Vector2i(19, 6), "balde"], [Vector2i(32, 4), "pala"], [Vector2i(34, 7), "chatarra_mina"],
			[Vector2i(15, 32), "polea"], [Vector2i(20, 33), "farol"], [Vector2i(41, 40), "picota"], [Vector2i(9, 25), "balde"]]:
		var tilt := Vector3(0, 0, PI * 0.45) if sp[1] in ["picota", "pala"] else Vector3.ZERO
		var c2: Vector2i = sp[0]
		_old(sp[1], center(c2.x, c2.y) + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), rng.randf() * TAU, tilt)
	_crate(center(9, 26) + Vector3(0.6, 0, 0.3), 0.3, ["agua", "barra"])
	_crate(center(42, 6), 0.8, ["pila", "agua"])
	_crate(center(29, 41), 0.2, ["barra"])
	_crate(center(34, 3) + Vector3(0, 0, 0.6), 0.1, ["bengala"])
	# polvorin abandonado al fondo de la grieta: caja de explosivos con la dinamita
	_crate(center(40, 13), 0.3, ["pila", "barra"], 0.6)
	var pv := center(64, 57)
	_crate(pv, 0.3, ["dinamita"], 0.6)
	_sign("EXPLOSIVOS\nPELIGRO", Vector3(pv.x - 1.0, floor_y(pv.x, pv.z) + 1.5, pv.z - 0.9), 0.0, Color(0.7, 0.12, 0.08), 96, 0.0008, true, "posts")
	# el mechero quedo en la mochila de alguien, en la sala inundada del sur
	_crate(center(15, 33) + Vector3(-0.4, 0, 0.5), 1.2, ["mechero", "agua"], 0.55)
	_barrel(center(35, 8) + Vector3(0.5, 0, 0))
	_barrel(center(16, 46) + Vector3(-0.4, 0, 0.5))
	# cajones grandes de embarque donde cabe una persona agachada (para esconderse)
	for hb in [[Vector2i(19, 3), Vector3(0.4, 0, -0.2), 0.0], [Vector2i(16, 18), Vector3(-0.2, 0, 0.4), PI * 0.5], [Vector2i(35, 4), Vector3(0.3, 0, -0.3), PI],
			[Vector2i(29, 26), Vector3(0.3, 0, 0.2), -PI * 0.5], [Vector2i(21, 31), Vector3(0.3, 0, -0.3), PI], [Vector2i(15, 45), Vector3(-0.3, 0, 0.3), PI * 0.5],
			[Vector2i(46, 43), Vector3(0.2, 0, 0.3), PI], [Vector2i(44, 26), Vector3(0.3, 0, 0), -PI * 0.5], [Vector2i(5, 11), Vector3(0.0, 0, 0), PI * 0.5]]:
		var hc: Vector2i = hb[0]
		_hide_box(_on_floor(center(hc.x, hc.y) + hb[1], 1.0), hb[2])
	for hb2 in [[Vector2i(60, 37), 0.0], [Vector2i(66, 45), PI], [Vector2i(59, 18), PI * 0.5], [Vector2i(57, 5), 0.0], [Vector2i(67, 3), PI],
			[Vector2i(53, 57), PI * 0.5], [Vector2i(13, 56), 0.0], [Vector2i(45, 49), -PI * 0.5], [Vector2i(30, 52), PI * 0.5], [Vector2i(50, 30), 0.0], [Vector2i(24, 25), PI * 0.5]]:
		var hc2: Vector2i = hb2[0]
		_hide_box(_on_floor(center(hc2.x, hc2.y), 1.0), hb2[1])
	for rc2 in [[Vector2i(62, 4), 1.6, 0], [Vector2i(66, 4), 1.2, 1], [Vector2i(59, 57), 1.3, 1], [Vector2i(62, 16), 1.0, 1], [Vector2i(63, 44), 0.0, 0]]:
		var cc2: Vector2i = rc2[0]
		var bp2 := center(cc2.x, cc2.y)
		bp2.y = minf(floor_y(bp2.x, bp2.z) + 3.0, surf(bp2.x, bp2.z, 1.0).y - 0.4)
		_bulb(bp2, rc2[1], rc2[2])
	_crate(center(46, 49), 0.4, ["agua", "barra"])
	_crate(center(66, 15), 0.9, ["pila"])
	_crate(center(9, 56), 0.2, ["agua"])
	_barrel(center(58, 3) + Vector3(0.3, 0, 0.4))
	_barrel(center(65, 56) + Vector3(0.4, 0, -0.3))
	_rubble(center(56, 16), 1.0, 12, 0.45)
	var cart := center(26, 5)
	cart.y = floor_y(cart.x, cart.z) + 0.07
	props.spawn("vagoneta", self, cart, PI * 0.5 + 0.05)
	_rubble(center(30, 5), 1.2, 14, 0.5)
	# marcas de tiza de alguien que busco la salida antes (no todas son confiables)
	var chalk := Color(0.85, 0.83, 0.78)
	for m in [[Vector2i(17, 5), Vector3(0, 0, -1)], [Vector2i(18, 15), Vector3(-1, 0, 0)], [Vector2i(22, 16), Vector3(0, 0, 1)],
			[Vector2i(23, 45), Vector3(0, 0, -1)], [Vector2i(40, 45), Vector3(0, 0, 1)], [Vector2i(44, 30), Vector3(1, 0, 0)]]:
		var c3: Vector2i = m[0]
		var cc3: Vector3 = center(c3.x, c3.y)
		var sd: Vector3 = m[1]
		var wp := surf(cc3.x + sd.x * 1.6, cc3.z + sd.z * 1.6, 0.42)
		_wall_decal("decal_flecha", wp - sd * 0.15, -sd, Vector3(absf(sd.z), 0, absf(sd.x)), Vector2(0.5, 0.25), chalk)
	# salida: chimenea antigua con escala y luz fria que baja desde arriba
	var ex := center(Z2_EXIT.x, Z2_EXIT.y)
	var exl := _ladder(Vector3(ex.x + 0.6, floor_y(ex.x + 0.6, ex.z), ex.z), 6.5, -PI * 0.5)
	var _u = exl
	var day := SpotLight3D.new()
	day.light_color = Color(0.75, 0.85, 1.0)
	day.light_energy = 6.0
	day.spot_range = 12.0
	day.spot_angle = 28.0
	day.light_volumetric_fog_energy = 4.0
	day.shadow_enabled = true
	add_child(day)
	day.position = Vector3(ex.x + 0.3, surf(ex.x, ex.z, 1.0).y - 0.2, ex.z)
	day.rotation = Vector3(-PI * 0.5, 0, 0)
	_inter(Vector3(ex.x + 0.4, floor_y(ex.x, ex.z), ex.z), Vector3(1.0, 2.0, 1.2), {"kind": "exit", "name": "escala hacia la luz"}, false)
	# derrumbe que sella la chimenea: un taco de rocas grandes trabadas unas sobre otras hasta el techo,
	# con piedras medianas y gravilla rellenando los huecos (la picota no puede con esto)
	var bc := center(70, 4)
	blast_rocks.clear()
	var r3 := RandomNumberGenerator.new()
	r3.seed = 9071
	var layers := [[0.55, 5, 1.7, 2.1], [1.35, 4, 1.5, 1.9], [2.05, 3, 1.2, 1.6], [2.6, 3, 0.9, 1.2]]
	for li in layers.size():
		var L: Array = layers[li]
		for k in int(L[1]):
			var t := (k + 0.5) / float(L[1]) - 0.5
			var off := Vector3(r3.randf_range(-0.6, 0.7), 0, t * 2.6 + r3.randf_range(-0.2, 0.2))
			var rr := r3.randf_range(L[2], L[3])
			var top := surf(bc.x + off.x, bc.z + off.z, 1.0).y
			var y: float = minf(floor_y(bc.x + off.x, bc.z + off.z) + float(L[0]), top - rr * 0.25)
			var rk := make_rock(bc + off + Vector3(0, y - bc.y, 0), rr, 300 + li * 31 + k * 7)
			rk.rotation = Vector3(r3.randf_range(-0.4, 0.4), r3.randf() * TAU, r3.randf_range(-0.4, 0.4))
			rk.set_meta("inter", {"kind": "blast", "name": "derrumbe", "r": rr})
			winze_rocks.erase(rk)
			blast_rocks.append(rk)
	_rubble(bc + Vector3(-1.1, 0, 0), 1.3, 26, 0.35)
	_rubble(bc + Vector3(-0.6, 0, 0), 1.0, 18, 0.22)
	charge_pos = Vector3(bc.x - 1.35, floor_y(bc.x - 1.35, bc.z) + 0.25, bc.z)



## Cajon grande de embarque: el jugador se mete adentro (kind "hide"). La tapa tiene bisagra atras.
func _hide_box(pos: Vector3, rot_y: float) -> void:
	var sz := 1.3
	pos.y = floor_y(pos.x, pos.z) - 0.02
	var sb := _inter(pos, Vector3(sz, sz * 0.8, sz), {"kind": "hide", "name": "cajón"}, true, rot_y)
	var cn: Node3D = props.spawn("caja_madera", sb, Vector3.ZERO, 0.0, {"M_wood": mats["wood_old"]}, Vector3(sz / 0.7, sz * 0.8 / 0.525, sz / 0.7))
	var lid := props.part(cn, "tapa")
	sb.set_meta("lid", lid)
	sb.set_meta("lid_rx", lid.rotation.x)
	sb.set_meta("height", sz * 0.8)
	hide_boxes.append(sb)


var hide_boxes: Array = []


## PERFO-2: el robot perforador que bajo con la cuadrilla, aplastado por el derrumbe de la tronadura
## (pedido 2026-11-13). Tendido de espaldas con la cabeza hacia el acceso, piernas y cadera bajo una roca,
## el brazo perforador arrancado, cables cortados que chispean, placas rotas y fluido hidraulico rojo oscuro
## que le sale como sangre: charco brillante, chorreos y goteo. Los ojos parpadean como si se apagara.
var perfo_face: StandardMaterial3D
var perfo_spark_at: Array = []
var perfo_body: Node3D


func _perfo_wreck(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "PERFO2"
	add_child(root)
	root.position = Vector3(at.x, floor_y(at.x, at.z), at.z)
	var P = props
	perfo_face = P.flat(Color(1.0, 0.45, 0.2), 0.3, 0.0)
	var paint: StandardMaterial3D = P.textured("worn", Color(0.55, 0.16, 0.08), 0.6, 0.3, 1.8)
	var armor: StandardMaterial3D = P.textured("worn", Color(0.36, 0.34, 0.32), 0.65, 0.35, 1.8)
	var dark: StandardMaterial3D = P.textured("worn", Color(0.16, 0.16, 0.16), 0.6, 0.6, 2.2)
	var dead: StandardMaterial3D = P.flat(Color(0.08, 0.07, 0.06), 0.4)
	var body: Node3D = P.spawn("robot", root, Vector3(0, 0.3, 0), 0.0, {"M_sodio": paint, "M_robot_armor": armor, "M_steel_dark": dark,
			"M_led": dead, "M_light_warm": dead, "M_robot_face": perfo_face})
	perfo_body = body
	body.set_meta("prop", "robot_destrozado")      # aplastado a proposito: el control de fusiones no lo cuenta
	# tendido de espaldas (cabeza hacia -z), algo ladeado; la roca le aplasta piernas y cadera
	body.rotation = Vector3(-1.36, 0.12, 0.2)
	body.scale = Vector3(1.0, 1.0, 0.8)            # chapa hundida: el torso quedo aplastado de frente a espalda
	var head: Node3D = P.part(body, "cabeza")
	head.rotation = Vector3(0.45, 0.75, 0.25)
	P.part(body, "brazo_i").rotation = Vector3(-0.4, 0, 1.25)
	P.part(body, "pierna_i").rotation = Vector3(0.2, 0, -0.15)
	P.part(body, "pierna_d").rotation = Vector3(0.05, 0, 0.25)
	var arm_r: Node3D = P.part(body, "brazo_d")
	var stump: Vector3 = arm_r.global_position
	arm_r.visible = false
	# rotulo en el pecho
	P.chest_tag(body, "PERFO-2\nINV-0461 · MANT. 08/71", Vector3(0.12, 1.08, 0.287))
	# roca grande sobre piernas y cadera (y piedras alrededor)
	var rk := MeshInstance3D.new()
	rk.mesh = boulder_mesh(4611, 1.35)
	rk.material_override = mats["rock"]
	root.add_child(rk)
	rk.position = Vector3(0.05, 0.5, 0.15)          # solo piernas y cadera: el torso queda a la vista
	rk.rotation = Vector3(0.3, 1.1, -0.2)
	var rsb := StaticBody3D.new()
	var rcs := CollisionShape3D.new()
	rcs.shape = rk.mesh.create_convex_shape(true, true)
	rsb.add_child(rcs)
	rk.add_child(rsb)
	for k in 6:
		var a := k * 1.1
		var pp := root.position + Vector3(cos(a) * 0.95, 0, -0.3 + sin(a) * 0.75)
		pp.y = floor_y(pp.x, pp.z) + 0.08
		var sc := 0.25 + 0.12 * (k % 3)
		_add("rock", Transform3D(Basis.from_euler(Vector3(a, a * 2.0, 0.5)) * Basis.from_scale(Vector3(sc, sc * 0.7, sc)), pp))
	# brazo perforador arrancado, tirado a un lado
	var dp := root.position + Vector3(1.15, 0, -1.5)
	var drill: Node3D = P.spawn("brazo_perforador", self, Vector3(dp.x, floor_y(dp.x, dp.z) + 0.08, dp.z), 0.0, {"M_perfo_paint": paint})
	drill.rotation = Vector3(PI * 0.5 - 0.08, 0.9, 0.0)
	# cables y placas que asoman del hombro arrancado y del pecho abierto
	var r1: Node3D = P.spawn("perfo_restos", self, stump, 0.0, {"M_perfo_paint": paint})
	r1.rotation = Vector3(-0.3, -1.2, 0.4)
	var chest: Vector3 = body.to_global(Vector3(-0.12, 1.15, 0.32))
	var r2: Node3D = P.spawn("perfo_restos", self, chest, 0.0, {"M_perfo_paint": paint})
	r2.rotation = Vector3(1.2, 0.4, 0.0)
	r2.scale = Vector3.ONE * 0.8
	perfo_spark_at = [stump + Vector3(0.12, -0.15, 0.1), chest + Vector3(0, 0.05, 0.12)]
	# fluido hidraulico: charco bajo el hombro y el pecho, otro bajo la roca, chorreos sobre roca y chapa
	var ground := Vector3(stump.x, floor_y(stump.x, stump.z), stump.z)
	# el charco nace debajo del cuerpo (hombro arrancado y pecho) y se escurre un poco hacia afuera
	var chest_g := Vector3(chest.x, floor_y(chest.x, chest.z), chest.z)
	_fluid_decal(ground.lerp(chest_g, 0.35) + Vector3(0.12, 0, 0), Vector3(1.4, 1.2, 1.0), 0.3)
	_fluid_decal(chest_g + Vector3(-0.1, 0, -0.15), Vector3(0.8, 1.2, 0.7), 1.2)
	_fluid_decal(root.position + Vector3(-0.35, 0, -0.45), Vector3(0.9, 1.0, 0.7), 2.0)     # bajo la roca
	# goteo desde la manguera cortada
	var drip := GPUParticles3D.new()
	var dm := ParticleProcessMaterial.new()
	dm.gravity = Vector3(0, -9.8, 0)
	dm.initial_velocity_min = 0.0
	dm.initial_velocity_max = 0.05
	dm.scale_min = 0.6
	dm.scale_max = 1.0
	drip.process_material = dm
	var sph := SphereMesh.new()
	sph.radius = 0.012
	sph.height = 0.03
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.12, 0.015, 0.01)
	dmat.roughness = 0.05
	dmat.metallic = 0.2
	sph.material = dmat
	drip.draw_pass_1 = sph
	drip.amount = 4
	drip.lifetime = 0.5
	add_child(drip)
	drip.global_position = stump + Vector3(0.1, -0.05, 0.12)
	# chispas: rafagas cortas en las puntas de los cables con destello y sonido
	var sp := GPUParticles3D.new()
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 70.0
	spm.initial_velocity_min = 1.2
	spm.initial_velocity_max = 3.0
	spm.gravity = Vector3(0, -9.8, 0)
	spm.scale_min = 0.5
	spm.scale_max = 1.0
	sp.process_material = spm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.012, 0.05)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.8, 0.45)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.7, 0.3)
	smat.emission_energy_multiplier = 6.0
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = smat
	sp.draw_pass_1 = qm
	sp.amount = 18
	sp.lifetime = 0.35
	sp.one_shot = true
	sp.explosiveness = 0.9
	sp.emitting = false
	add_child(sp)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.75, 0.45)
	fl.light_energy = 0.0
	fl.omni_range = 3.0
	add_child(fl)
	var tm := Timer.new()
	tm.wait_time = 2.0
	tm.autostart = true
	add_child(tm)
	tm.timeout.connect(func():
		tm.wait_time = rng.randf_range(1.2, 4.5)
		var where: Vector3 = perfo_spark_at[rng.randi() % perfo_spark_at.size()]
		sp.global_position = where
		fl.global_position = where
		sp.restart()
		var tw := create_tween()
		for k in 3:
			tw.tween_property(fl, "light_energy", rng.randf_range(1.5, 3.5), 0.03)
			tw.tween_property(fl, "light_energy", 0.0, 0.05)
		if world != null and world.in_mine:
			world.play3d("chispa", where, -8.0, rng.randf_range(0.9, 1.15))
			if rng.randf() < 0.4:
				world.play3d("drip", drip.global_position, -14.0, 0.7))
	# ojos y boca que se apagan: casi siempre negros, de vez en cuando un parpadeo debil
	var ft := Timer.new()
	ft.wait_time = 0.5
	ft.autostart = true
	add_child(ft)
	ft.timeout.connect(func():
		ft.wait_time = rng.randf_range(0.08, 2.5)
		var on := rng.randf() < 0.3
		perfo_face.emission_enabled = on
		perfo_face.emission = Color(1.0, 0.45, 0.2)
		perfo_face.emission_energy_multiplier = rng.randf_range(0.3, 1.4) if on else 0.0)
	# examinar
	var ex := root.position + Vector3(0, 0, -1.0)
	_inter(Vector3(ex.x, floor_y(ex.x, ex.z), ex.z), Vector3(1.2, 1.0, 1.6), {"kind": "examine", "name": "Revisar a PERFO-2",
			"text": "PERFO-2. El perforador que bajó con la cuadrilla.\nQuedó bajo el derrumbe. Todavía le sale fluido hidráulico y le chispean los cables. Su registro se detuvo a las 03:12.",
			"snd": "chispa"}, false)


func _fluid_decal(pos: Vector3, size: Vector3, rot_y: float) -> void:
	var dc := Decal.new()
	dc.texture_albedo = load("res://textures/env/decal_fluido.png")
	dc.texture_orm = load("res://textures/env/decal_fluido_orm.png")
	dc.size = size
	add_child(dc)
	dc.global_position = pos
	dc.rotation.y = rot_y
