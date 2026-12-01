extends Node3D
## Jaula de pique pasante (pedido 16-11): se baja al -640 en la jaula y no por escalera. Tiene una puerta de
## tijera en cada extremo (norte y sur), de barrotes que se pliegan hacia un costado; arriba el cabezal con la
## brida y el cable de izaje, abajo el cable de cola en U y zapatas sobre las guias del pique. Los cables se
## estiran cuando la jaula se mueve (rope_top / tail_y en coordenadas del mundo).
## Tambien arma la reja del piso de cada estacion (landing_gate): sube para abrir y baja para cerrar.

const W2 := 1.1
const D2 := 0.9
const HC := 2.8
const GX := 1.42             # media distancia entre guias

var doors := {}              # lado (+1 sur, -1 norte) -> {"bars": [], "rails": [], "open": 0..1, "col": CollisionShape3D}
var light: OmniLight3D
var body: StaticBody3D
var rope_top := 20.0         # y del mundo donde el cable de izaje entra a la polea
var tail_y := -4.0           # y del mundo del fondo de la U del cable de cola
var _rope: MeshInstance3D
var _tails: Array = []
var _loop: Node3D
var _tail_r := 0.55


static func malla_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/env/malla.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.metallic = 0.6
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Plano de malla de a hacia a+u (horizontal) y a+v (vertical), en coordenadas de 'parent'.
static func mesh_panel(parent: Node3D, a: Vector3, u: Vector3, v: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := u.cross(v).normalized()
	for p in [a, a + u, a + u + v, a, a + u + v, a + v]:
		st.set_normal(n)
		st.add_vertex(p)
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 1.0
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	parent.add_child(mi)
	_rod_xf(mi, a, b)
	return mi


static func _rod_xf(mi: Node3D, a: Vector3, b: Vector3) -> void:
	var L := maxf(0.001, a.distance_to(b))
	var y := (b - a) / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y * L, x.cross(y)), (a + b) * 0.5)


static func col(body_: StaticBody3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body_.add_child(cs)
	return cs


func build(P, paint: Material, bulb_mat: Material) -> void:
	# (18-11) jaula vieja de verdad: pintura amarilla desconchada con oxido abajo y chorreos (shader de canerias),
	# piso de plancha oxidada, barrotes y malla con oxido, acero negro sucio. Que de miedo subirse.
	paint = P.pipe_paint(Color(0.58, 0.46, 0.2), false, 1.8)
	var steel: Material = P.textured("rust", Color(0.34, 0.3, 0.27), 0.8, 0.55, 2.2)
	var galv: Material = P.textured("rust", Color(0.62, 0.52, 0.44), 0.75, 0.6, 3.5)
	var floor_m: Material = P.textured("rust", Color(0.48, 0.4, 0.34), 0.85, 0.5, 1.4)
	var rope_m: Material = P.textured("worn", Color(0.16, 0.15, 0.14), 0.45, 0.8, 6.0)
	var malla := malla_mat()
	malla.albedo_color = Color(0.52, 0.4, 0.32)
	malla.roughness = 0.8
	malla.metallic = 0.35
	body = StaticBody3D.new()
	add_child(body)
	# piso de plancha sobre vigas
	box(self, Vector3(2 * W2, 0.08, 2 * D2), Vector3(0, 0.04, 0), floor_m)
	for sz in [-0.6, 0.0, 0.6]:
		box(self, Vector3(2 * W2, 0.16, 0.1), Vector3(0, -0.08, sz), steel)
	col(body, Vector3(2 * W2, 0.24, 2 * D2), Vector3(0, -0.04, 0))
	# esqueleto pintado, techo de plancha, costados de malla con dos largueros
	for sx in [-W2, W2]:
		for sz in [-D2, D2]:
			box(self, Vector3(0.1, HC, 0.1), Vector3(sx, HC * 0.5, sz), paint)
	box(self, Vector3(2 * W2 + 0.1, 0.1, 2 * D2 + 0.1), Vector3(0, HC, 0), paint)
	box(self, Vector3(2 * W2, 0.03, 2 * D2), Vector3(0, HC + 0.06, 0), steel)
	for yy in [1.1, 2.0]:
		for sx in [-W2, W2]:
			box(self, Vector3(0.06, 0.06, 2 * D2), Vector3(sx, yy, 0), paint)
	for sx in [-W2, W2]:
		mesh_panel(self, Vector3(sx, 0.08, -D2), Vector3(0, 0, 2 * D2), Vector3(0, HC - 0.12, 0), malla)
		col(body, Vector3(0.08, HC, 2 * D2), Vector3(sx, HC * 0.5, 0))
	col(body, Vector3(2 * W2, 0.1, 2 * D2), Vector3(0, HC, 0))
	# botonera de senales en el costado oeste, por dentro (pedido 18-11: que no se vea de juguete)
	_botonera(P, Vector3(-W2 + 0.06, 1.25, -0.35))
	# placa de capacidad remachada, vieja y con la pintura gastada
	var plate := Label3D.new()
	plate.text = "JAULA N.° 1
CAPACIDAD 6 PERSONAS · 450 kg
PROHIBIDO VIAJAR CON LA REJA ABIERTA
ÚLT. INSPECCIÓN: 03-2019"
	plate.font_size = 18
	plate.pixel_size = 0.0008
	plate.modulate = Color(0.12, 0.11, 0.1)
	plate.outline_size = 0
	plate.rotation.y = PI * 0.5
	plate.position = Vector3(-W2 + 0.09, 1.7, 0.25)
	box(self, Vector3(0.01, 0.12, 0.34), Vector3(-W2 + 0.08, 1.7, 0.25), P.paint(Color(0.72, 0.68, 0.58), 0.6, 1.4))
	add_child(plate)
	# puertas de tijera en los dos extremos
	for side in [-1, 1]:
		var d := {"bars": [], "rails": [], "open": 0.0}
		var z: float = side * (D2 + 0.03)
		var bx := -W2 + 0.12
		while bx < W2 - 0.05:
			# (25-11) barras en zigzag (adelante y atras), como una reja de tijera real: plegadas ya no se pisan
			d["bars"].append(box(self, Vector3(0.025, 2.1, 0.025), Vector3(bx, 1.15, z + (0.008 if d["bars"].size() % 2 == 0 else -0.008)), galv))
			bx += 0.16
		for yy in [0.12, 1.15, 2.2]:
			d["rails"].append(box(self, Vector3(1.0, 0.05, 0.04), Vector3(0, yy, z), galv))
		d["col"] = col(body, Vector3(2 * W2, 2.2, 0.08), Vector3(0, 1.15, z))
		doors[side] = d
		_door_pose(side)
	# eslingas laterales, cabezal y zapatas de guia
	for sx in [-1.0, 1.0]:
		box(self, Vector3(0.07, HC + 0.6, 0.16), Vector3(sx * (W2 + 0.04), (HC + 0.6) * 0.5 - 0.15, 0), steel)
		for yy in [0.15, HC + 0.3]:
			box(self, Vector3(GX - W2 - 0.02, 0.24, 0.28), Vector3(sx * (W2 + (GX - W2) * 0.5), yy, 0), steel)
	box(self, Vector3(2 * W2 + 0.2, 0.3, 0.3), Vector3(0, HC + 0.45, 0), steel)
	# brida: cuatro tirantes al grillete y el casquillo del cable
	var sh := Vector3(0, HC + 0.85, 0)
	for sx in [-0.7, 0.7]:
		for sz in [-0.1, 0.1]:
			rod(self, Vector3(sx, HC + 0.6, sz), sh, 0.018, galv)
	rod(self, sh, sh + Vector3(0, 0.3, 0), 0.06, steel, 10)
	_rope = rod(self, sh + Vector3(0, 0.3, 0), sh + Vector3(0, 1.0, 0), 0.022, rope_m)
	# cable de cola en U
	for sx in [-_tail_r, _tail_r]:
		box(self, Vector3(0.12, 0.1, 0.12), Vector3(sx, -0.2, 0), steel)
		_tails.append(rod(self, Vector3(sx, -0.2, 0), Vector3(sx, -1.0, 0), 0.024, rope_m))
	_loop = Node3D.new()
	add_child(_loop)
	for i in 8:
		var t0 := PI + PI * i / 8.0
		var t1 := PI + PI * (i + 1) / 8.0
		rod(_loop, Vector3(cos(t0) * _tail_r, sin(t0) * _tail_r, 0), Vector3(cos(t1) * _tail_r, sin(t1) * _tail_r, 0), 0.024, rope_m)
	# ampolleta de la jaula
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 2.2
	light.omni_range = 7.0
	light.position = Vector3(0, HC - 0.25, 0)
	add_child(light)
	var bulb := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.05
	bs.height = 0.1
	bulb.mesh = bs
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0, HC - 0.1, 0)
	add_child(bulb)
	# rejilla protectora de la ampolleta (cuatro alambres en arco y un aro)
	for k in 4:
		var a := k * PI * 0.5
		rod(self, Vector3(cos(a) * 0.08, HC - 0.02, sin(a) * 0.08), Vector3(cos(a) * 0.07, HC - 0.17, sin(a) * 0.07), 0.004, steel, 4)
	for k in 8:
		var a0 := k * TAU / 8.0
		var a1 := (k + 1) * TAU / 8.0
		rod(self, Vector3(cos(a0) * 0.075, HC - 0.1, sin(a0) * 0.075), Vector3(cos(a1) * 0.075, HC - 0.1, sin(a1) * 0.075), 0.004, steel, 4)
	update_ropes()


## Pone la jaula a la altura y del mundo y estira los cables.
func set_y(y: float) -> void:
	global_position.y = y
	update_ropes()


func update_ropes() -> void:
	if _rope == null or not is_inside_tree():
		return
	var y0 := global_position.y
	var a := Vector3(0, HC + 1.15, 0)
	_rod_xf(_rope, a, Vector3(0, maxf(rope_top - y0, a.y + 0.1), 0))
	var bot := minf(tail_y + _tail_r - y0, -0.4)
	for i in _tails.size():
		var sx: float = -_tail_r if i == 0 else _tail_r
		_rod_xf(_tails[i], Vector3(sx, -0.2, 0), Vector3(sx, bot, 0))
	_loop.position = Vector3(0, bot, 0)


func _door_pose(side: int) -> void:
	var d: Dictionary = doors[side]
	var k: float = d["open"]
	var bars: Array = d["bars"]
	var x0 := -W2 + 0.12
	var x1 := x0
	for i in bars.size():
		var closed := x0 + i * 0.16
		var folded := -W2 + 0.1 + i * 0.027
		var x := lerpf(closed, folded, k)
		(bars[i] as Node3D).position.x = x
		x1 = x
	for r in d["rails"]:
		(r as Node3D).scale.x = maxf(0.02, x1 - x0 + 0.03)
		(r as Node3D).position.x = (x0 + x1) * 0.5
	(d["col"] as CollisionShape3D).disabled = k > 0.5


func set_door(side: int, open: bool, dur := 1.1) -> Tween:
	var d: Dictionary = doors[side]
	var tw := create_tween()
	tw.tween_method(func(v: float):
		d["open"] = v
		_door_pose(side), float(d["open"]), 1.0 if open else 0.0, dur).set_trans(Tween.TRANS_SINE)
	return tw


func door_now(side: int, open: bool) -> void:
	doors[side]["open"] = 1.0 if open else 0.0
	_door_pose(side)


## Reja de la estacion: marco de acero, malla y barra, de ancho w, mirando hacia +Z local. Se abre subiendo.
## Devuelve el nodo; su meta "open_dy" es cuanto sube al abrirse.
static func landing_gate(parent: Node3D, w: float, paint: Material, galv: Material, lock: Material) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	var malla := malla_mat()
	for sx in [-1.0, 1.0]:
		box(g, Vector3(0.07, 2.1, 0.06), Vector3(sx * (w * 0.5 - 0.06), 1.15, 0), paint)
	for yy in [0.12, 1.1, 2.2]:
		box(g, Vector3(w - 0.08, 0.06, 0.05), Vector3(0, yy, 0), paint)
	mesh_panel(g, Vector3(-w * 0.5 + 0.08, 0.15, 0), Vector3(w - 0.16, 0, 0), Vector3(0, 2.02, 0), malla)
	box(g, Vector3(0.3, 0.02, 0.02), Vector3(w * 0.5 - 0.35, 1.0, 0.05), galv)
	box(g, Vector3(0.05, 0.06, 0.025), Vector3(w * 0.5 - 0.2, 0.97, 0.06), lock)
	var b := StaticBody3D.new()
	g.add_child(b)
	col(b, Vector3(w, 2.3, 0.12), Vector3(0, 1.15, 0))
	g.set_meta("open_dy", 2.25)
	return g


static func gate_move(g: Node3D, open: bool, dur := 1.6) -> Tween:
	var y0: float = g.get_meta("y0", g.position.y)
	g.set_meta("y0", y0)
	var tw := g.create_tween()
	tw.tween_property(g, "position:y", y0 + (float(g.get_meta("open_dy")) if open else 0.0), dur).set_trans(Tween.TRANS_SINE)
	return tw


## Botonera de senales de pique como las reales: caja de aluminio fundido gris (IP65) con tapa atornillada,
## pulsadores redondos con collar (SUBIR negro, BAJAR verde, TIMBRE amarillo), hongo rojo de parada de
## emergencia con su anillo amarillo, rotulos grabados, prensaestopas abajo y el cable que sube por la malla.
## p = centro de la cara posterior apoyada en el costado; el frente mira a +x (hacia adentro de la jaula).
func _botonera(P, p: Vector3) -> void:
	var alu: Material = P.textured("metal", Color(0.58, 0.6, 0.6), 0.55, 0.6, 3.0)
	var dark: Material = P.mats["M_steel_dark"]
	var rubber: Material = P.mats["M_rubber"]
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var D := 0.075
	box(root, Vector3(D, 0.36, 0.16), Vector3(D * 0.5, 0, 0), alu)                 # cuerpo
	box(root, Vector3(0.008, 0.34, 0.14), Vector3(D + 0.004, 0, 0), alu)          # tapa con reborde
	for sy in [-0.155, 0.155]:
		for sz in [-0.06, 0.06]:
			var t := _cylx(root, 0.006, 0.004, Vector3(D + 0.01, sy, sz), dark)       # tornillos de la tapa
			t.set_meta("x", true)
	var fx := D + 0.008
	var buttons := [[0.11, Color(0.08, 0.08, 0.08), "SUBIR"], [0.04, Color(0.1, 0.42, 0.16), "BAJAR"], [-0.03, Color(0.85, 0.66, 0.08), "TIMBRE"]]
	for b in buttons:
		_cylx(root, 0.019, 0.01, Vector3(fx + 0.005, b[0], 0.02), dark)              # collar
		var bm := StandardMaterial3D.new()
		bm.albedo_color = b[1]
		bm.roughness = 0.35
		_cylx(root, 0.014, 0.012, Vector3(fx + 0.012, b[0], 0.02), bm)
		_label(root, String(b[2]), Vector3(fx + 0.002, b[0], -0.035))
	# parada de emergencia: anillo amarillo, hongo rojo grande
	var yel := StandardMaterial3D.new()
	yel.albedo_color = Color(0.9, 0.7, 0.08)
	_cylx(root, 0.032, 0.004, Vector3(fx + 0.002, -0.11, 0.0), yel)
	_cylx(root, 0.012, 0.022, Vector3(fx + 0.013, -0.11, 0.0), dark)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.72, 0.08, 0.06)
	red.roughness = 0.3
	_cylx(root, 0.025, 0.016, Vector3(fx + 0.03, -0.11, 0.0), red)
	_label(root, "PARADA", Vector3(fx + 0.002, -0.155, 0.0))
	# prensaestopa abajo y cable que sube por la malla hasta el techo
	var g := MeshInstance3D.new()
	var gc := CylinderMesh.new()
	gc.top_radius = 0.012
	gc.bottom_radius = 0.012
	gc.height = 0.03
	gc.radial_segments = 6
	g.mesh = gc
	g.material_override = dark
	g.position = Vector3(D * 0.5, -0.195, 0)
	root.add_child(g)
	rod(root, Vector3(D * 0.5, -0.21, 0), Vector3(0.02, -0.32, 0.0), 0.008, rubber, 6)
	rod(root, Vector3(0.02, -0.32, 0.0), Vector3(0.015, -0.34, 0.25), 0.008, rubber, 6)
	rod(root, Vector3(0.015, -0.34, 0.25), Vector3(0.015, HC - 1.25 - 0.1, 0.3), 0.008, rubber, 6)


## Cilindro con el eje a lo largo de +x (botones que salen de la tapa)
func _cylx(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 20
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation.z = PI * 0.5
	mi.position = pos
	parent.add_child(mi)
	return mi


func _label(parent: Node3D, text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 20
	l.pixel_size = 0.0006
	l.modulate = Color(0.08, 0.08, 0.08)
	l.outline_size = 0
	l.rotation.y = PI * 0.5
	l.position = pos
	parent.add_child(l)
