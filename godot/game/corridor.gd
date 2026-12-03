extends Node3D
## Pasillo de acceso (pedido 15-11-2026): aqui empieza el juego. Galeria de 38 m que une la JAULA 1 (llegada
## desde superficie) con la estacion operativa, abierta en el muro norte a la derecha de las chaquetas.
## Hace minutos hubo un accidente en el nivel -640: alarma activa, balizas girando, un tramo danado por el
## temblor (bandeja de cables caida: hay que pasar agachado). El CENTINELA S-1 recibe al jefe de mina.
##
## De norte a sur: jaula 1 -> control de acceso (perchero del jefe con mochila y casco, autorrescatadores,
## tablero de fichas, puesto del guardia) -> servicios (subestacion en un nicho, telefono de emergencia,
## botiquin, camilla, red humeda) -> tramo danado -> pizarra de turno, plano de evacuacion, fuga de aire ->
## cortina de ventilacion y entrada a la estacion.

const XA := 8.8                    # muro poniente
const XB := 11.8                   # muro oriente
const CXc := 10.3                  # eje
const ZS := 2.0                    # boca en el muro norte de la sala
const ZN := -36.0                  # fondo: jaula 1
const WALL_H := 2.6                # muros rectos; encima, la boveda
const CROWN := 3.45
const NICHE := Vector4(11.8, 13.7, -27.4, -23.0)   # subestacion: x0, x1, z0, z1
const DAMAGE_Z := -16.8            # bandeja caida
const ROOM := Vector4(7.8, 12.8, -43.0, -36.0)      # sala de control de acceso: x0, x1, z0, z1
const ROOM_H := 3.0
const VEST := Vector4(8.5, 12.4, -54.0, -43.0)      # vestibulo sellado que viene de la jaula 1
const VEST_H := 2.7
const VEST_RISE := 0.6                              # (30-11) flecha de la boveda del vestibulo
const ROOM_RISE := 0.75                             # (30-11) flecha de la boveda de la sala de control de acceso
var guard_ddz := 0.0                                # (30-11) corrimiento del escritorio del guardia (obra lo usa)
const LUM_Y := 3.0                                  # (30-11) luminarias del pasillo: cuelgan del mensajero de la clave
var lum_z: Array = []                               # (30-11) z de cada luminaria del pasillo (obra las conecta)
var dmg_lum: Node3D                                 # (30-11) la luminaria del tramo danado (cuelga de una cadena)
var dmg_A: Vector3                                  # (30-11 b) extremos del tramo de bandeja caido
var dmg_B: Vector3
const ENTRY_X := 10.1                               # eje de la puerta hermetica del vestibulo
const START := Vector3(10.1, 0.1, -46.4)             # aqui despierta el jugador, mirando la puerta
const GUARD_SPOT := Vector3(10.3, 0.0, -37.4)       # el CENTINELA tapa la puerta al pasillo
const ASIDE_SPOT := Vector3(11.85, 0.0, -37.55)     # adonde se corre al abrir
const CODE := "2071"                                # clave personal del jefe de mina

var b                              # base.gd (helpers de geometria, materiales y utileria)
var P
var level
var guard
var pack_node: Node3D
var helmet_node: Node3D
var beacons: Array = []            # [nodo, luz]
var flicker: Array = []            # [luz, energia, material]
var flick_t := 0.0
var alarm_t := 2.0
var alarm_on := true
var spark: GPUParticles3D
var spark_light: OmniLight3D
var spark_t := 3.0
var trickle: GPUParticles3D
var led_label: Label3D
var led_scroll := 0.0
const LED_TEXT := "   ALERTA · EMERGENCIA NIVEL -640 · ACCESO SOLO PERSONAL AUTORIZADO · BRIGADA EN CAMINO · "
var scan_light: SpotLight3D
var scan_t := 0.0
var air_leak: GPUParticles3D
var t := 0.0
var entry_door: Node3D
var entry_leaf: Node3D
var entry_lamp: StandardMaterial3D
var entry_state := "closed"        # closed -> open -> locked (se cierra a la espalda del jugador)
var panel: Node3D
var panel_led: StandardMaterial3D
var panel_label: Label3D
var south_door: Node3D
var south_leaf: Node3D
var south_lamp: StandardMaterial3D
var sealed := true                 # hasta abrir la puerta del vestibulo no se oye la emergencia
var sealed_snd: Array = []         # [emisor, volumen real]


var malla: ShaderMaterial
var floor_mat: ShaderMaterial
var first_child := 0


func build(base) -> void:
	b = base
	first_child = base.get_child_count()
	P = base.P
	level = base.level
	# malla electrosoldada de 10 x 10 cm (la de la sala es mas abierta): mas fina y menos dominante
	malla = (b.M["malla"] as ShaderMaterial).duplicate()
	malla.set_shader_parameter("scale", 2.2)
	# piso de hormigon gastado (Poly Haven CC0), mas oscuro que el de la sala: transito de botas y barro
	floor_mat = b.grime_floor(false, 0.62)
	var so_prev: float = level.sign_standoff
	level.sign_standoff = 0.1          # los muros llevan malla: los letreros van sobre ella, en escuadras
	b.obra.ceil_fn.append(_ceil_at)
	var tq := Time.get_ticks_msec()
	for step in [_shell, _vestibule, _room, _services, _access_control, _service_bay, _damage, _south_stretch, _curtain,
			_atmosphere, _guard, _tray_cables, _swap_mesh, _floor_grime, _floor_props, _merge_flush]:
		step.call()
		print("TIEMPO pasillo.%s %d ms" % [step.get_method(), Time.get_ticks_msec() - tq])
		tq = Time.get_ticks_msec()
	level.sign_standoff = so_prev


func _swap_mesh() -> void:
	## base._wall pone la malla compartida de la sala; en los muros del pasillo se cambia por la fina
	for i in range(first_child, b.get_child_count()):
		var n: Node = b.get_child(i)
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == b.M["malla"]:
			(n as MeshInstance3D).material_override = malla


var _ph_cache := {}


func _ph(id: String, pos: Vector3, rot_y := 0.0, tilt := Vector3.ZERO) -> Node3D:
	## modelo escaneado de Poly Haven (CC0, RECURSOS/polyhaven_modelos/LICENCIA.txt)
	var path := "res://models/polyhaven/%s/%s_1k.gltf" % [id, id]
	if not ResourceLoader.exists(path):
		return null
	if not _ph_cache.has(id):
		_ph_cache[id] = load(path)
	var n: Node3D = (_ph_cache[id] as PackedScene).instantiate()
	b.add_child(n)
	n.position = pos
	n.rotation = Vector3(tilt.x, rot_y, tilt.z)
	n.set_meta("ph", id)
	return n


func _floor_props() -> void:
	## (23-11) objetos con razon de estar: lo que dejo la cuadrilla al bajar a las 22:00 y lo de mantencion
	# piso mojado junto a la gotera de la caneria de agua (el charco esta en x XA+0,45, z -4,1)
	_ph("WetFloorSign_01", Vector3(XA + 1.05, 0.0, -3.4), 0.6)
	# escoba y pala apoyadas al muro, junto a la cortina (alguien barrio el barro de las botas)
	b.lean_broom(Vector3(XA, 0.0, -1.9), Vector3.RIGHT, 0.03, true)
	_ph("dustpan", Vector3(XA + 0.32, 0.0, -2.35), 1.2)
	# carro de carga con la caja de repuestos que no alcanzaron a subir, junto a la puerta de la sala
	var ht := _ph("hand_truck", Vector3(XB - 0.75, 0.0, -34.6), PI * 0.5 + 0.25)
	if ht != null:
		b._col_box(Vector3(0.6, 1.2, 0.6), Vector3(XB - 0.75, 0.6, -34.6))
	_ph("cardboard_box_01", Vector3(XB - 0.7, 0.0, -33.75), 0.4)
	# mantencion: caja plastica con pernos y un bidon de combustible para el generador del foco
	_ph("plastic_crate_03", Vector3(XA + 0.4, 0.0, -20.1), 0.15)
	_ph("plastic_jerrycan", Vector3(XA + 0.38, 0.0, -13.9), -0.4)
	b._col_box(Vector3(0.5, 0.4, 0.5), Vector3(XA + 0.4, 0.2, -20.1))
	# contenedor de residuos industriales junto a la reja de la subestacion
	# grava y polvo de roca que se junta al pie de los muros (lo que cae de la boveda y arrastran las botas)
	b.rocks(Vector4(XA + 0.06, XA + 0.45, ZN + 0.5, ZS - 1.0), 120)
	b.rocks(Vector4(XB - 0.75, XB - 0.45, ZN + 0.5, ZS - 1.0), 64, 0.8)
	# restos con sentido: amarras y una tuerca bajo el andamio (alli trabajaron los cables), papeles, un cordon
	b.litter("amarras", Vector3(10.6, 0.0, DAMAGE_Z - 0.9), 0.5)
	b.litter("amarras", Vector3(9.7, 0.0, DAMAGE_Z + 0.7), 2.0)
	b.litter("tuerca", Vector3(10.9, 0.0, DAMAGE_Z + 0.2), 0.0)
	b.litter("papel_bola", Vector3(XA + 0.55, 0.0, -12.3), 0.0)    # bajo la pizarra
	b.litter("papel_hoja", Vector3(10.6, 0.0, -33.2), 0.6)         # se le cayo a alguien al salir del control
	b.litter("cordon", Vector3(9.9, 0.0, -7.4), 1.3)
	_ph("industrial_pastic_container", Vector3(XB - 0.72, 0.0, -28.6), -PI * 0.5)
	b._col_box(Vector3(0.6, 0.8, 0.6), Vector3(XB - 0.72, 0.4, -28.6))


func _floor_grime() -> void:
	## manchas de humedad, aceite y barro pisado en el piso (transito de la cuadrilla)
	# (23-11) piso mucho mas trabajado: mugre pegada al pie de los muros, barro del paso por el centro y
	# manchones grandes de humedad (referencias de estilo del usuario: suelos sucios, nada liso)
	for k in 30:
		var zz: float = ZN + 0.6 + k * 1.25
		for sx in [-1.0, 1.0]:
			var xw: float = XA + 0.25 if sx < 0 else XB - 0.6
			b._decal("decal_humedad", Vector3(xw, 0.0, zz), Vector3(b.rng.randf_range(0.6, 1.0), 0.05, b.rng.randf_range(1.2, 1.8)),
					Vector3(0, b.rng.randf_range(-0.2, 0.2), 0), b.rng.randf_range(0.5, 0.8), Color(0.45, 0.42, 0.38))
	for k in 22:
		var zc: float = ZN + 1.0 + k * 1.7 + b.rng.randf_range(-0.4, 0.4)
		b._decal(["decal_ocre", "decal_humedad"][k % 2], Vector3(CXc + b.rng.randf_range(-0.6, 0.4), 0.0, zc),
				Vector3(b.rng.randf_range(0.8, 1.6), 0.05, b.rng.randf_range(1.0, 2.2)), Vector3(0, b.rng.randf() * TAU, 0),
				b.rng.randf_range(0.3, 0.55), Color(0.5, 0.44, 0.38))
	for k in 16:
		var z: float = ZN + 2.0 + k * 2.3 + b.rng.randf_range(-0.6, 0.6)
		var x: float = b.rng.randf_range(XA + 0.6, XB - 0.8)
		var tex: String = ["decal_humedad", "decal_aceite", "decal_ocre"][k % 3]
		b._decal(tex, Vector3(x, 0.0, z), Vector3(b.rng.randf_range(0.6, 1.6), 0.05, b.rng.randf_range(0.8, 2.0)),
				Vector3(0, b.rng.randf() * TAU, 0), b.rng.randf_range(0.35, 0.7), Color(0.6, 0.55, 0.5))


# ------------------------------------------------------------------ vestibulo sellado (aqui despierta el jugador)
func _vestibule() -> void:
	## Mini pasillo que viene de la jaula 1: shotcrete con malla, cielo bajo, una tortuga sobre la puerta.
	## Hacia atras la galeria se pierde en la oscuridad (degradado a negro). Silencio: la alarma esta del otro
	## lado de la puerta hermetica.
	var x0 := VEST.x
	var x1 := VEST.y
	var z0 := VEST.z
	var z1 := VEST.w
	var L := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, L)
	pm.subdivide_depth = 8
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = floor_mat
	fl.position = Vector3(cx, 0.0, cz)
	b.add_child(fl)
	b._col_box(Vector3(x1 - x0 + 0.6, 0.4, L), Vector3(cx, -0.2, cz))
	b._wall(Vector2(x0, z1), Vector2(x0, z0), Vector3.RIGHT, "shot", VEST_H, 0.4)
	b._wall(Vector2(x1, z0), Vector2(x1, z1), Vector3.LEFT, "shot", VEST_H, 0.4)
	# (30-11) boveda de 3,9 m de luz y 0,6 m de flecha (antes un cielo plano); hacia la jaula sigue abierta
	b.obra.vault(x0, x1, z0, z1 - 0.15, VEST_H, VEST_RISE, "z", 0.8, [false, true])      # termina en la cara del muro de la puerta
	b._col_box(Vector3(x1 - x0 + 0.6, 0.3, L), Vector3(cx, VEST_H + 0.15, cz))
	_door_wall(z1, x0, x1, ENTRY_X, VEST_H, "shot", Vector3.FORWARD, true)
	# atras: la galeria a la jaula se pierde en negro (velos cada vez mas opacos) y no se puede volver
	var DARK_Z := z0 + 4.4
	for k in 8:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(x1 - x0 + 0.2, VEST_H + 0.1)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0, 0, 0, [0.12, 0.22, 0.34, 0.48, 0.62, 0.78, 0.9, 1.0][k])
		m.disable_receive_shadows = true
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(cx, VEST_H * 0.5, DARK_Z - k * 0.5)
		b.add_child(q)
	b._col_box(Vector3(x1 - x0, VEST_H, 0.3), Vector3(cx, VEST_H * 0.5, DARK_Z + 0.4))
	# servicios por el cielo: canerias de agua y aire y una bandeja con cables que vienen de la jaula
	b._pipe_run(Vector3(x0 + 0.16, 2.3, z0), Vector3(x0 + 0.16, 2.3, z1 - 0.2), b.M["pipe_water"], true, PI * 0.5)
	b._pipe_run(Vector3(x0 + 0.2, 2.5, z0), Vector3(x0 + 0.2, 2.5, z1 - 0.2), b.M["pipe_air"], true, PI * 0.5)
	var z := z0 + 0.5
	while z < z1 - 0.4:
		b._batch("escalerilla_vacia", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 - 0.32, 2.42, z)))
		b._batch("mensula", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x1 - 0.04, 2.37, z)))
		z += 1.0
	# luz: una tortuga calida sobre la puerta y otra mas atras, tenue (lo demas queda en penumbra)
	b._fixture("luz_tortuga", Vector3(ENTRY_X + 0.9, VEST_H - 0.12, z1 - 0.5), Color(1.0, 0.86, 0.66), 1.3, 5.5, true)
	b._fixture("luz_tortuga", Vector3(cx, VEST_H - 0.12, z1 - 4.6), Color(1.0, 0.84, 0.62), 0.45, 3.6)
	# letreros
	level._sign("CONTROL DE ACCESO  ·  S-1", Vector3(ENTRY_X + 0.35, 2.48, z1 - 0.17), PI, Color(0.92, 0.9, 0.84), 52, 0.0016)
	level._sign("INGRESO CON\nCLAVE PERSONAL", Vector3(ENTRY_X - 1.05, 1.86, z1 - 0.17), PI, Color(0.1, 0.1, 0.1), 40, 0.0009)
	level._sign("←  JAULA 1", Vector3(x1 - 0.06, 1.7, z0 + 5.6), -PI * 0.5, Color(0.92, 0.9, 0.84), 44, 0.0016)
	level._sign("NIVEL -2  ·  ESTACIÓN OPERATIVA", Vector3(x0 + 0.06, 2.0, z1 - 2.2), PI * 0.5, Color("C99B50"), 44, 0.0015)
	# registro de la jaula (el que estaba en la reja), en un tablero junto al muro
	b.examine("letrero", Vector3(x0 + 0.05, 1.45, z1 - 3.4), PI * 0.5, "Leer el registro de la jaula",
			"REGISTRO JAULA 1\n22:00  Baja turno C (6 personas, PERFO-2)\n03:14  Alarma. Jaula detenida en la estación de acceso\n03:31  Baja el jefe de mina", "papel")
	b.spawn("extintor", Vector3(x1 - 0.2, 0.0, z1 - 1.6), -PI * 0.5)
	# camara de vigilancia sobre la puerta con su LED rojo (el guardia ve quien llega)
	# (30-11) a la derecha del cabezal de la puerta (a la izquierda baja la tuberia del teclado), girada hacia la puerta
	var cam_x := ENTRY_X + 2.25
	var cam_b: MeshInstance3D = b._flat_box(Vector3(0.12, 0.1, 0.24), Vector3(cam_x, 2.5, z1 - 0.32), P.mats["M_carbon"])
	cam_b.rotation = Vector3(-0.35, -0.5, 0)
	b._flat_box(Vector3(0.04, 0.12, 0.04), Vector3(cam_x, 2.62, z1 - 0.2), P.mats["M_steel_dark"])
	var led_cam: MeshInstance3D = b._flat_box(Vector3(0.02, 0.02, 0.01), Vector3(cam_x - 0.05, 2.46, z1 - 0.435), P.flat(Color(1.0, 0.1, 0.05), 0.3, 4.0))
	led_cam.rotation.y = -0.5
	# franja de seguridad en el piso frente a la puerta
	b._flat_box(Vector3(1.6, 0.004, 0.1), Vector3(ENTRY_X, 0.002, z1 - 0.75), P.mats["M_hazard"])
	# pasos y goteo en la oscuridad (lo unico que se oye antes de abrir)
	b._drip(Vector3(x0 + 0.5, VEST_H - 0.05, z0 + 5.0))
	b._emitter("amb_vent", Vector3(cx, VEST_H - 0.1, z1 - 2.0), -32.0, 7.0, 0.7)
	for k in 6:
		b._decal("bootprint", Vector3(ENTRY_X + (0.11 if k % 2 == 0 else -0.11), 0.0, z0 + 5.4 + k * 0.62), Vector3(0.18, 0.05, 0.38), Vector3(0, PI, 0), 0.22)
	# puerta hermetica y teclado de clave a su derecha
	entry_door = P.spawn("puerta_corredera", b, Vector3(ENTRY_X, 0.0, z1 - 0.15), PI)
	entry_leaf = P.part(entry_door, "hoja")
	_leaf_collider(entry_leaf)
	entry_lamp = _status_lamp(Vector3(ENTRY_X - 0.85, 2.3, z1 - 0.18), PI)
	panel = P.spawn("panel_acceso", b, Vector3(ENTRY_X - 1.05, 1.32, z1 - 0.15), PI)
	panel_led = P.flat(Color(1.0, 0.12, 0.08), 0.3, 4.0)
	P.apply_mats(panel, {"M_acc_led": panel_led})
	panel_label = Label3D.new()
	panel_label.font = level.sign_font(true)
	panel_label.font_size = 48
	panel_label.pixel_size = 0.00026
	panel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel_label.double_sided = false
	panel_label.modulate = Color(1.0, 0.3, 0.2)
	panel_label.outline_size = 0
	panel_label.shaded = false
	panel_label.text = "BLOQUEADO"
	panel_label.position = Vector3(0, 0.07, 0.0565)
	panel.add_child(panel_label)
	b._inter(panel, Vector3(0.3, 0.4, 0.2), Vector3(0, 0, 0.05), {"kind": "keypad", "name": "Ingresar clave"}, false)
	# retroiluminacion del teclado: un brillo frio chico para que se distinga en la penumbra
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.8, 1.0)
	glow.light_energy = 0.5
	glow.omni_range = 0.9
	glow.position = Vector3(0, 0.0, 0.25)
	panel.add_child(glow)


func _leaf_collider(leaf: Node3D) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.36, 2.2, 0.1)
	cs.shape = bs
	cs.position = Vector3(0, 1.1, 0.165)
	sb.add_child(cs)
	leaf.add_child(sb)


func _status_lamp(pos: Vector3, rot_y: float) -> StandardMaterial3D:
	## luz de estado de la puerta: roja cerrada, verde abierta
	var m: StandardMaterial3D = P.flat(Color(1.0, 0.1, 0.06), 0.3, 3.5)
	var mi: MeshInstance3D = b._flat_box(Vector3(0.09, 0.09, 0.05), pos, m, rot_y)
	b._flat_box(Vector3(0.13, 0.13, 0.03), pos - Vector3(0, 0, 0.02).rotated(Vector3.UP, rot_y), P.mats["M_carbon"], rot_y)
	mi.name = "LuzEstado"
	return m


func _door_wall(z: float, x0: float, x1: float, dx: float, h: float, kind: String, inward: Vector3, no_lintel := false) -> void:
	## muro de 30 cm con el vano de una puerta corredera (1,2 x 2,3 m) centrado en dx. La cara mira hacia
	## 'inward'. Pone el dintel y las mochetas del vano.
	var hw := 0.6
	var fz := z + inward.z * 0.15
	var dir := 1.0 if inward.z > 0.0 else -1.0       # el muro se recorre de modo que u x UP = inward
	var segs := [[x0, dx - hw], [dx + hw, x1]]
	for sg in segs:
		var xa: float = sg[0]
		var xb: float = sg[1]
		if xb - xa < 0.05:
			continue
		if dir > 0.0:
			b._wall(Vector2(xa, fz), Vector2(xb, fz), inward, kind, h)
		else:
			b._wall(Vector2(xb, fz), Vector2(xa, fz), inward, kind, h)
	if no_lintel:
		return
	b._flat_box(Vector3(2 * hw + 0.02, h - 2.3, 0.3), Vector3(dx, (h + 2.3) * 0.5, z), b.M["shot"])
	b._col_box(Vector3(2 * hw, h - 2.3, 0.3), Vector3(dx, (h + 2.3) * 0.5, z))
	for sx in [-1.0, 1.0]:
		b._flat_box(Vector3(0.03, 2.3, 0.3), Vector3(dx + sx * (hw + 0.015), 1.15, z), b.M["shot"])


# ------------------------------------------------------------------ sala de control de acceso (CENTINELA S-1)
func _room() -> void:
	## Salita entre las dos puertas: aqui se equipa el jefe (perchero con mochila y casco), con el puesto del
	## guardia, el tablero de fichas y el letrero LED. El CENTINELA S-1 vigila la puerta al pasillo.
	var x0 := ROOM.x
	var x1 := ROOM.y
	var z0 := ROOM.z
	var z1 := ROOM.w
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, z1 - z0)
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = floor_mat
	fl.position = Vector3(cx, 0.0, cz)
	b.add_child(fl)
	b._col_box(Vector3(x1 - x0 + 0.6, 0.4, z1 - z0), Vector3(cx, -0.2, cz))
	# (30-11) boveda de 5 m de luz y 0,75 m de flecha, redondeada contra los dos muros de las puertas
	b.obra.vault(x0, x1, z0 + 0.15, z1 - 0.15, ROOM_H, ROOM_RISE, "z", 0.9, [true, true])      # entre las caras de los muros de las puertas
	b._col_box(Vector3(x1 - x0 + 0.6, 0.3, z1 - z0), Vector3(cx, ROOM_H + 0.15, cz))
	b._wall(Vector2(x0, z1), Vector2(x0, z0), Vector3.RIGHT, "panel_cold", ROOM_H)
	b._wall(Vector2(x1, z0), Vector2(x1, z1), Vector3.LEFT, "panel_cold", ROOM_H)
	_door_wall(z0, x0, x1, ENTRY_X, ROOM_H, "panel_cold", Vector3.BACK)
	_door_wall(z1, x0, x1, CXc, ROOM_H, "panel_cold", Vector3.FORWARD, true)
	_door_wall(z1, XA, XB, CXc, CROWN, "shot", Vector3.BACK)
	# luminarias lineales frias (sala tecnica limpia, distinta de la galeria)
	# centradas en el cielo de la sala (antes corridas al poniente)
	# (30-11) escalerilla de 300 mm por el eje de la sala, colgada de la boveda: trae el alimentador del pasillo y
	# sigue al vestibulo por un pasamuro; las luminarias cuelgan de ella con cadenas
	b._tray_z(cx - 0.55, z0 + 0.1, z1 - 0.1, 2.98)
	b._fixture("luz_lineal", Vector3(cx - 0.55, 2.55, cz - 1.75), Color(0.92, 0.95, 1.0), 1.5, 6.5, true)
	b._fixture("luz_lineal", Vector3(cx - 0.55, 2.55, cz + 1.75), Color(0.92, 0.95, 1.0), 1.3, 6.0)
	var bx := x1 - 0.95
	_beacon(Vector3(bx, b.obra.ceil_at(bx, z1 - 0.7) - 0.02, z1 - 0.7))
	# perchero del jefe de mina en el muro poniente: mochila colgada y casco en la repisa
	var wx := x0 + 0.1
	var rz := -40.0
	var ry := 1.55
	b.spawn("perchero_epp", Vector3(wx, ry, rz), PI * 0.5)
	level._sign("JEFE DE MINA", Vector3(wx + 0.05, ry - 0.25, rz + 0.3), PI * 0.5, Color(0.1, 0.1, 0.1), 40, 0.0008, false)
	pack_node = P.spawn("mochila", b, Vector3(wx + 0.12, ry + 0.36 - 0.52, rz + 0.2), PI * 0.5,
			{"M_fabric": P.textured("cordura", Color(0.3, 0.31, 0.28), 0.86, 0.0, 9.0)})
	b._inter(pack_node, Vector3(0.4, 0.55, 0.3), Vector3(0, 0.25, 0), {"kind": "take_pack", "name": "Tomar la mochila"}, false)
	helmet_node = P.spawn("casco", b, Vector3(wx + 0.12, ry - 0.12 + 0.008 - 0.03, rz - 0.3), PI * 0.92, {"M_plastic_white": P.paint(Color(0.9, 0.9, 0.86), 0.5, 0.6)})
	b._inter(helmet_node, Vector3(0.34, 0.24, 0.42), Vector3(0, 0.06, 0), {"kind": "take_helmet", "name": "Tomar el casco"}, false)
	level._sign("USO OBLIGATORIO\nCASCO · LÁMPARA · AUTORRESCATADOR", Vector3(x0 + 0.06, 2.45, rz), PI * 0.5, Color(0.12, 0.3, 0.7), 40, 0.0012)
	b.spawn("banca", Vector3(x0 + 0.35, 0.0, -38.0), PI * 0.5, true)
	b.spawn("estante_autorrescatador", Vector3(x0 + 0.12, 0, -41.9), PI * 0.5, true)
	# puesto del guardia en el muro oriente: consola, monitor con la alarma, radio y letrero LED
	# escritorio contra el muro, monitor al fondo mirando a la sala, teclado y mouse al frente, silla y radio
	# (25-11 c) el punto de seguridad queda en su lugar (z -42) y el escritorio con todo lo suyo se corre hacia
	# la puerta del pasillo lo justo para dejarle 8 cm: antes el punto se metia en la pared o en el escritorio
	var sst0: AABB = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x1 - 0.32, 0.0, -42.0)) * P.aabb_of("stand_seguridad")
	var dsk0: AABB = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 - 0.475, 0.0, -40.4)) * P.aabb_of("consola")
	var ddz := maxf(0.0, sst0.end.z + 0.08 - dsk0.position.z)
	guard_ddz = ddz
	var desk: Node3D = b.spawn("consola", Vector3(x1 - 0.475, 0, -40.4 + ddz), PI * 0.5, true)      # (25-11) 2,5 cm del zocalo
	var loot_txt := ["Formularios de ingreso en blanco y una barra de cereal del turno C.", "Pilas de repuesto para las radios.", "Planos de evacuación doblados y un timbre de goma."]
	for i in 3:
		var dd: Dictionary = b._openable(desk, "cajon_%d" % i, "cajón", Vector3.ZERO, "cajon", "cajon_cierra", {"text": loot_txt[i]}, Vector3(0, 0, -0.34))
		b._inter(dd["part"], Vector3(0.48, 0.2, 0.1), Vector3(0, 0.175 + i * 0.215, -0.035), dd, false)
		b.drawer_stock(dd["part"], [["barra"], [], []][i], 0.075 + i * 0.215 + 0.016)
	b.spawn("silla_taller", Vector3(x1 - 1.3, 0, -40.05 + ddz), -PI * 0.5 + 0.35, true)
	var mon: Node3D = P.spawn("monitor", b, Vector3(x1 - 0.3, 0.76, -40.55 + ddz), PI * 0.5 - 0.12)
	# imagen de la pantalla: cuadro sin sombreado con el sismografo de la alarma, justo sobre el panel
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.47, 0.29)
	scr.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = _alarm_texture()
	sm.albedo_color = Color(0.95, 0.9, 0.9)
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	scr.material_override = sm
	scr.position = Vector3(0, 0.275, -0.036)
	scr.rotation.y = PI
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mon.add_child(scr)
	var sglow := OmniLight3D.new()                  # la pantalla encendida tine el escritorio y el muro
	sglow.light_color = Color(1.0, 0.45, 0.35)
	sglow.light_energy = 0.55
	sglow.omni_range = 1.6
	sglow.position = Vector3(0, 0.3, -0.25)
	mon.add_child(sglow)
	b._inter(mon, Vector3(0.6, 0.45, 0.12), Vector3(0, 0.26, 0), {"kind": "examine", "name": "Mirar el monitor del guardia",
			"text": "ALARMA SÍSMICA · NIVEL -640 · 03:12\nTurno C: sin respuesta (6 personas, 1 robot).\nAviso enviado a la Asociación de Seguridad y al personal de emergencia: 03:16.", "snd": "monitor"}, false)
	b.spawn("radio", Vector3(x1 - 0.35, 0.76, -39.55 + ddz), PI * 0.5 - 0.35)
	level.stock_item(b, "manzana", Vector3(x1 - 0.62, 0.76, -39.35 + ddz), 0.4)       # (25-11 b) la colacion del guardia humano que ya no hay
	var led_box: MeshInstance3D = b._flat_box(Vector3(0.08, 0.22, 1.5), Vector3(x1 - 0.06, 2.35, -40.4 + ddz), P.mats["M_carbon"])
	led_box.name = "LedBox"
	led_label = Label3D.new()
	led_label.font_size = 48
	led_label.pixel_size = 0.0019
	led_label.modulate = Color(1.0, 0.25, 0.12)
	led_label.outline_size = 0
	led_label.shaded = false
	led_label.double_sided = false
	led_label.position = Vector3(x1 - 0.105, 2.35, -40.4 + ddz)
	led_label.rotation.y = -PI * 0.5
	led_label.text = LED_TEXT.substr(0, 26)
	b.add_child(led_label)
	var ex := x1 - 0.06
	# (23-11) punto de seguridad (prevencion de riesgos real) con el control de fichas abajo; reemplaza el
	# tablero de fichas de muro. Se lee entero: consejos y la ficha 13 que sobra
	# (25-11) corrido hacia la puerta del vestibulo: antes su marco se metia en el escritorio del guardia
	var sdz := 0.0
	b.examine("stand_seguridad", Vector3(x1 - 0.32, 0.0, -42.0 + sdz), -PI * 0.5, "Leer el punto de seguridad",
			"PUNTO DE SEGURIDAD · DÍAS SIN ACCIDENTES: 0 (el récord era 412).
CONTROL DE FICHAS · INTERIOR MINA: Galen, Opalinski, Talbot, Kobel, Paz, Litvak.
Sobra una ficha sin nombre, la 13, tirada bajo los ganchos.", "papel", true)
	level._sign("SUPERFICIE      INTERIOR MINA", Vector3(x1 - 0.365, 0.47, -42.0 + sdz), -PI * 0.5, Color(0.9, 0.88, 0.8), 40, 0.0008, false, "none")
	var gs: Node3D = b.examine("sensor_gas", Vector3(ex, 1.6, -38.2), -PI * 0.5, "Mirar el sensor de gases",
			"SENSOR FIJO · CONTROL DE ACCESO\nCO 6 ppm · O₂ 20,8 % · CH₄ 0,0 %\nÚltima alarma: 03:12, retumbo sísmico, nivel -640.", "monitor")
	_screen_text(gs, "CO   6 ppm\nO2  20.8 %\nCH4  0.0 %", Vector3(0, 0.06, 0.0535), Paleta.LCD_FG)
	# puerta al pasillo (detras del guardia) con su luz de estado, letrero y franja de espera
	south_door = P.spawn("puerta_corredera", b, Vector3(CXc, 0.0, z1 - 0.165), PI)      # (25-11) el marco se peleaba con el revestimiento
	south_leaf = P.part(south_door, "hoja")
	_leaf_collider(south_leaf)
	south_lamp = _status_lamp(Vector3(CXc - 0.85, 2.3, z1 - 0.18), PI)
	level._sign("PASILLO DE ACCESO  →  ESTACIÓN OPERATIVA", Vector3(CXc + 0.35, 2.62, z1 - 0.17), PI, Color(0.92, 0.9, 0.84), 48, 0.0015)
	level._sign("SOLO PERSONAL EQUIPADO", Vector3(CXc - 1.25, 1.75, z1 - 0.17), PI, Color(0.1, 0.1, 0.1), 40, 0.0011)
	for k in 2:
		b._flat_box(Vector3(2.4, 0.004, 0.1), Vector3(CXc, 0.002, z1 - 1.9 - k * 0.25), P.mats["M_hazard"])     # (25-11) eran dos franjas en el mismo lugar
	level._sign("SALA DE CONTROL DE ACCESO", Vector3(cx, ROOM_H - 0.3, z0 + 0.17), 0.0, Color(0.85, 0.85, 0.8), 52, 0.0016)
	b._emitter("amb_ac", Vector3(cx, ROOM_H - 0.2, cz), -26.0, 7.0)
	b.points["acceso"] = Vector3(cx, 1.4, -41.0)


func slide(leaf: Node3D, open: bool, secs := 2.6) -> void:
	var w = level.world
	var at: Vector3 = leaf.global_position + Vector3(0, 1.2, 0)
	if w != null and w.mode == "play":
		w.play3d("cerrojo", at, -10.0, 1.0 if open else 0.9)
		w.play3d("puerta_corredera", at, -4.0, 1.0 if open else 0.94)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(leaf, "position:x", -1.4 if open else 0.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not open:
		tw.tween_callback(func():
			if w != null and w.mode == "play":
				w.play3d("cerrojo", at, -6.0, 0.8))


func unlock_entry() -> void:
	## clave correcta: luz verde, se abre la puerta y entra el sonido de la emergencia
	entry_state = "open"
	entry_lamp.albedo_color = Color(0.2, 1.0, 0.35)
	entry_lamp.emission = Color(0.2, 1.0, 0.35)
	panel_led.albedo_color = Color(0.2, 1.0, 0.35)
	panel_led.emission = Color(0.2, 1.0, 0.35)
	panel_label.text = "ACCESO OK"
	panel_label.modulate = Color(0.35, 1.0, 0.5)
	slide(entry_leaf, true)
	sealed = false
	alarm_t = 1.6
	for e in sealed_snd:
		var tw := create_tween()
		tw.tween_interval(0.6)
		tw.tween_property(e[0], "volume_db", float(e[1]), 2.5)


func open_south() -> void:
	south_lamp.albedo_color = Color(0.2, 1.0, 0.35)
	south_lamp.emission = Color(0.2, 1.0, 0.35)
	slide(south_leaf, true, 2.8)


func guard_aside(done: Callable) -> void:
	## el CENTINELA se hace a un lado con pasos firmes y queda mirando la sala
	var look: Vector3 = b.points["acceso"]
	var yaw := atan2(look.x - ASIDE_SPOT.x, look.z - ASIDE_SPOT.z)
	guard.march_to([ASIDE_SPOT], yaw, done)


# ------------------------------------------------------------------ casco de la galeria
func _shell() -> void:
	# piso de hormigon (la cuneta va aparte, al oriente) y su colision a lo ancho
	var L := ZS - ZN
	var cz := (ZS + ZN) * 0.5
	var pm := PlaneMesh.new()
	pm.size = Vector2(XB - XA - 0.4, L)
	pm.subdivide_depth = 20
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = floor_mat
	fl.position = Vector3((XA + XB - 0.4) * 0.5, 0.0, cz)
	b.add_child(fl)
	b._col_box(Vector3(XB - XA + 0.6, 0.4, L), Vector3(CXc, -0.2, cz))
	# muros de shotcrete con malla y pernos desde 0,4 m; el oriente se abre en el nicho de la subestacion
	# (23-11) los muros se recortan RR antes de cada esquina saliente: ahi va el canto redondeado de shotcrete
	b._wall(Vector2(XA, ZS - RR), Vector2(XA, ZN), Vector3.RIGHT, "shot", WALL_H, 0.4)
	b._wall(Vector2(XB, NICHE.w + RR), Vector2(XB, ZS), Vector3.LEFT, "shot", WALL_H, 0.4)
	b._wall(Vector2(XB, ZN), Vector2(XB, NICHE.z - RR), Vector3.LEFT, "shot", WALL_H, 0.4)
	_round_corners()
	# (25-11) boveda continua: una sola malla curva con normales suaves (antes siete fajas planas que se leian
	# como recortes rectangulares). El shotcrete ondula con ruido en 3D, asi no hay costuras entre tramos.
	var hw := (XB - XA) * 0.5
	_vault(hw, L, 0.0, 0.05, b.M["shot"], 48, int(L * 12))
	b._col_box(Vector3(XB - XA + 1.0, 0.3, L), Vector3(CXc, CROWN + 0.15, cz))
	# malla del techo sobre la boveda (apernada): misma curva, 4 cm por dentro
	var mi: MeshInstance3D = _vault(hw - 0.015, L, 0.015, 0.0, malla, 48, int(L * 4))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# marcos de refuerzo (cerchas de acero) cada 6 m, apoyados en placas
	var z := SET_Z0
	while z < ZS - 1.0:
		_steel_set(z)
		z += 6.0
	# cuneta de drenaje al oriente con rejilla y agua al fondo
	var cw := 0.36
	var cxx := XB - cw * 0.5 - 0.02
	b._flat_box(Vector3(cw, 0.02, L), Vector3(cxx, -0.17, cz), P.mats["M_steel_dark"])
	# solera de hormigon: su cara de arriba quedaba justo en el plano del piso y parpadeaba al moverse; ahora
	# sobresale 1 cm como un borde real
	b._flat_box(Vector3(0.04, 0.18, L), Vector3(XB - cw - 0.04, -0.08, cz), level.mats["concrete"])
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.05, 0.055, 0.05, 0.85)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.04
	wm.metallic_specular = 0.9
	b._flat_box(Vector3(cw - 0.02, 0.005, L), Vector3(cxx, -0.12, cz), wm)
	var gz := ZN + 0.1
	while gz < ZS:
		b._batch("bandeja", Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, cw / 0.3)), Vector3(cxx, -0.04, gz + 0.5)),
				{}, "rejilla_cuneta")
		gz += 1.0
	# dintel sobre la boca (lado sala) y del lado pasillo: (23-11) con el canto de abajo redondeado (media
	# cana de 15 cm, como queda el proyectado sobre una viga), ya no una caja con aristas vivas
	b._flat_box(Vector3(XB - XA, b.CH - 2.9, 0.3), Vector3(CXc, (b.CH + 2.9) * 0.5, ZS - 0.15), b.M["shot"])
	var lc := CylinderMesh.new()
	lc.top_radius = 0.15
	lc.bottom_radius = 0.15
	lc.height = XB - XA - 0.02
	lc.radial_segments = 20
	var lmi := MeshInstance3D.new()
	lmi.mesh = lc
	lmi.material_override = b.M["shot"]
	lmi.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(CXc, 2.9, ZS - 0.15))
	b.add_child(lmi)
	b._col_box(Vector3(XB - XA, b.CH - 2.75, 0.3), Vector3(CXc, (b.CH + 2.75) * 0.5, ZS - 0.15))
	# marcas de kilometraje (PK) pintadas con spray directo en el shotcrete del muro poniente (calcomania
	# proyectada: sigue el relieve del hormigon, ya no es un letrero flotando)
	# (la de 0+014 caia detras de la pizarra: se pinto un metro mas alla, en 0+015)
	for pk in [6, 15, 22, 30]:
		var pz := ZS - float(pk)
		var dc: Decal = b._decal("grafiti_pk_%03d" % pk, Vector3(XA + 0.05, 1.95, pz), Vector3(0.9, 0.5, 0.26), Vector3.ZERO, 0.95)
		# el decal proyecta por su -Y: se acuesta contra el muro poniente (proyecta hacia -X) con el texto leible
		dc.basis = Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).orthonormalized()
		dc.upper_fade = 0.3
		dc.lower_fade = 0.3


## (25-11) Boveda de medio punto rebajado como una sola malla: 'na' divisiones en el arco, 'nz' a lo largo.
## inset = cuanto entra respecto del arranque (malla), amp = ondulacion del shotcrete hacia adentro.
func _vault(hw: float, L: float, inset: float, amp: float, mat: Material, na: int, nz: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := CROWN - WALL_H - inset
	for j in nz + 1:
		var z := ZN + L * float(j) / nz
		for i in na + 1:
			var a := PI * float(i) / na
			var p := Vector3(CXc - hw * cos(a), WALL_H + hh * sin(a), z)
			var out := Vector3(-cos(a) / hw, sin(a) / maxf(0.05, hh), 0.0).normalized()
			if b.obra != null:
				# (30-11) relieve real del proyectado (mismo que muros y bovedas de la zona 1); la malla lo sigue
				var fade2 := clampf(minf(a, PI - a) / 0.12, 0.0, 1.0)
				var q := Vector3(CXc - (hw + inset) * cos(a), WALL_H + (hh + inset) * sin(a), z)
				p = q - out * inset - out * float(b.obra.shot_offset(q, -out)) * fade2
			elif amp > 0.0:
				var fade := clampf(minf(a, PI - a) / 0.25, 0.0, 1.0)
				var nn: float = b.noise.get_noise_3dv(p) + 0.45 * b.noise.get_noise_3dv(p * 2.7)
				p -= out * (nn * amp + amp * 0.3) * fade
			st.set_uv(Vector2(a * hw, z))
			st.add_vertex(p)
	for j in nz:
		for i in na:
			var v0 := j * (na + 1) + i
			var v1 := v0 + 1
			var v2 := v0 + na + 1
			var v3 := v2 + 1
			for idx in [v0, v3, v1, v0, v2, v3]:          # caras hacia adentro de la galeria
				st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	b.add_child(mi)
	return mi


## (23-11) Cantos redondeados de shotcrete en las esquinas salientes del pasillo (boca de la sala y bordes
## del nicho de la subestacion) y media cana al pie del muro poniente. Del lado oriente de la boca la sala
## va revestida de planchas: ahi el canto lleva un esquinero de acero galvanizado, como se hace en faena.
const RR := 0.14


func _round_corners() -> void:
	b.shot_round(Vector3(XA, 0, ZS), Vector3.RIGHT, Vector3.BACK, 0.0, 2.8, RR)
	b.shot_round(Vector3(XB, 0, NICHE.z), Vector3.LEFT, Vector3.BACK, 0.0, WALL_H, RR)
	b.shot_round(Vector3(XB, 0, NICHE.w), Vector3.LEFT, Vector3.FORWARD, 0.0, WALL_H, RR)
	b.shot_cove(Vector3(XA, 0.0, ZS - RR), Vector3(XA, 0.0, ZN + 0.1), Vector3.RIGHT, 0.13)
	# esquinero galvanizado (angulo 60 x 60 x 4 mm) en el canto oriente de la boca, de piso a dintel
	var gm: Material = P.mats["M_galv"]
	b._flat_box(Vector3(0.06, 2.75, 0.004), Vector3(XB + 0.03, 1.375, ZS + 0.05), gm)
	b._flat_box(Vector3(0.004, 2.75, 0.064), Vector3(XB - 0.002, 1.375, ZS + 0.018), gm)
	for y in [0.35, 1.35, 2.35]:
		b._flat_box(Vector3(0.012, 0.012, 0.006), Vector3(XB + 0.045, y, ZS + 0.054), P.mats["M_steel_dark"])


func _steel_set(z: float) -> void:
	## (30-11) marco de acero como se fabrica: viga doble T de 150 mm curvada en frio (pies derechos + arco en
	## una sola pieza con empalme apernado en la clave), placas base con pernos al piso, cuñas de madera entre
	## el ala exterior y la roca cada ~0,7 m y tirantes a la cercha vecina. Antes: siete cajas rectas.
	if not b.M.has("cercha"):
		b.M["cercha"] = P.pipe_paint(Color(0.13, 0.13, 0.125), false, 1.6)
	var steel: Material = b.M["cercha"]
	var H := 0.15                                   # canto de la viga
	var hw := (XB - XA) * 0.5 - 0.1 - H * 0.5      # eje de la viga
	var rise := CROWN - WALL_H - 0.1 - H * 0.5
	var niche := z > NICHE.z and z < NICHE.w
	var path := []
	var ups := []
	# pie poniente (sube), arco, pie oriente (baja); 'up' = hacia la roca
	for k in 6:
		path.append(Vector3(CXc - hw, WALL_H * float(k) / 5.0, z))
		ups.append(Vector3.LEFT)
	for i in range(1, 32):
		var a := PI * float(i) / 32.0
		var p := Vector3(CXc - hw * cos(a), WALL_H + rise * sin(a), z)
		path.append(p)
		ups.append(Vector3(-cos(a) / hw, sin(a) / rise, 0.0).normalized())
	path.append(Vector3(CXc + hw, WALL_H, z))
	ups.append(Vector3.RIGHT)
	if not niche:
		for k in range(1, 6):
			path.append(Vector3(CXc + hw, WALL_H * (1.0 - float(k) / 5.0), z))
			ups.append(Vector3.RIGHT)
	b.obra.ibeam(path, ups, H, 0.15, 0.008, 0.011, steel)
	# placas base con 4 pernos de anclaje
	var galv: Material = P.mats["M_galv"]
	for sx in ([-1.0] if niche else [-1.0, 1.0]):
		var x: float = CXc + sx * hw
		b._flat_box(Vector3(0.26, 0.016, 0.26), Vector3(x, 0.008, z), steel)
		for dx in [-0.09, 0.09]:
			for dz in [-0.09, 0.09]:
				b._flat_box(Vector3(0.024, 0.02, 0.024), Vector3(x + dx, 0.026, z + dz), galv)
	if niche:
		# frente al nicho la cercha descarga en una mensula apernada al hastial (sin pie derecho)
		b._flat_box(Vector3(0.2, 0.24, 0.2), Vector3(CXc + hw + 0.02, WALL_H - 0.12, z), steel)
	# empalme en la clave: dos placas con 4 pernos
	for sz in [-1.0, 1.0]:
		b._flat_box(Vector3(0.22, 0.16, 0.012), Vector3(CXc, WALL_H + rise, z + sz * 0.081), steel)
	# cuñas de madera (encostillado) entre el ala exterior y el shotcrete
	if not b.M.has("cuna"):
		b.M["cuna"] = P.textured("wood", Color(0.55, 0.45, 0.35), 0.9, 0.0, 2.0)
	for i in range(1, 9):
		var a2 := PI * float(i) / 9.0
		var u := Vector3(-cos(a2) / hw, sin(a2) / rise, 0.0).normalized()
		var p2 := Vector3(CXc - hw * cos(a2), WALL_H + rise * sin(a2), z) + u * (H * 0.5)
		var gap := 0.06
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, gap + 0.04, 0.12)
		w.mesh = bm
		w.material_override = b.M["cuna"]
		b.add_child(w)
		w.global_transform = Transform3D(Basis(Vector3.BACK.cross(u).normalized(), u, Vector3.BACK).rotated(u, 0.15 * float(i % 3 - 1)), p2 + u * (gap * 0.5))


# ------------------------------------------------------------------ redes de servicio a lo largo
const SET_Z0 := ZN + 3.0             # primera cercha; despues cada 6 m
const PIPE_X := XA + 0.34            # canerias por DENTRO de las cerchas (antes las atravesaban)


func _near_set(z: float, tol := 0.3) -> bool:
	var k := roundf((z - SET_Z0) / 6.0)
	return absf(z - (SET_Z0 + k * 6.0)) < tol and z > ZN and z < ZS - 1.0


func _services() -> void:
	# ventilacion: ducto bajo la clave (mas bajo que las cerchas). Nace del muro de la sala con su collarin
	# y antes de la entrada de la estacion sube con un codo y entra a la boveda (antes cruzaba el letrero).
	var dy := 2.9
	var dz1 := -2.2
	b._duct_run(Vector3(9.6, dy, ZN - 0.1), Vector3(9.6, dy, dz1))
	var crown_y := _crown_y(9.6)
	var vl := crown_y - dy + 0.15
	b._batch("ducto", Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(vl, 1, 1)), Vector3(9.6, dy + vl * 0.5, dz1)))
	_collar(Vector3(9.6, crown_y - 0.02, dz1), Vector3.UP, 0.27)
	_collar(Vector3(9.6, dy, ZN + 0.16), Vector3.BACK, 0.27)
	for zz in range(int(ZN) + 2, int(dz1)):
		if not _near_set(float(zz), 0.5):
			b._batch("fleje", Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(0.75, 0.75, 0.75)), Vector3(9.6, dy, float(zz) + 0.5)))
	# bandejas portacables en el muro oriente; nacen de una caja de conexion en el muro de la sala y al
	# final los cables suben por la boveda a otra caja (antes terminaban cortados en el aire)
	_tray_run(ZN + 0.15, DAMAGE_Z - 1.6)
	_tray_run(DAMAGE_Z + 1.4, -2.4)
	b.spawn("caja_conexion", Vector3(XB - 0.32, 2.62, ZN + 0.2), 0.0)
	var tx := XB - 0.32
	var top_y := _crown_y(tx)
	# (30-11 b) los cables de la escalerilla son continuos de punta a punta (_tray_cables)
	var jb: Node3D = b.spawn("caja_conexion", Vector3(tx - 0.05, top_y - 0.12, -2.2), 0.0)
	jb.rotation.x = -0.4
	# canerias de agua (azul) y aire comprimido (amarillo): por dentro de las cerchas, con abrazaderas al
	# muro (o al pie de la cercha), y en los extremos doblan y entran al muro con su collarin
	for pr in [[2.25, b.M["pipe_water"]], [2.5, b.M["pipe_air"]]]:
		var y: float = pr[0]
		var m: Material = pr[1]
		var za := ZN - 0.1
		var zb := -1.7
		b._pipe_run(Vector3(PIPE_X, y, za), Vector3(PIPE_X, y, zb), m, false)
		_collar(Vector3(PIPE_X, y, ZN + 0.16), Vector3.BACK, 0.09)
		# codo final hacia el muro y entrada al hormigon
		b._pipe_run(Vector3(PIPE_X, y, zb), Vector3(XA - 0.1, y, zb), m, false)
		var j := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.062
		sm.height = 0.124
		j.mesh = sm
		j.material_override = m
		j.position = Vector3(PIPE_X, y, zb)
		b.add_child(j)
		_collar(Vector3(XA + 0.02, y, zb), Vector3.RIGHT, 0.09)
		var z := ZN + 1.0
		while z < zb - 0.3:
			_pipe_bracket(Vector3(PIPE_X, y, z))
			z += 1.5
		var sz := SET_Z0
		while sz < zb:
			_pipe_bracket(Vector3(PIPE_X, y, sz + 0.11), true)
			sz += 6.0
	# rotulos de linea pegados sobre la caneria (flecha del sentido del flujo)
	var z2 := ZN + 4.5
	while z2 < -3.0:
		var water := int(z2) % 2 == 0
		level._sign("AGUA →" if water else "AIRE COMPRIMIDO →", Vector3(PIPE_X + 0.058, 2.25 if water else 2.5, z2 + 0.6), PI * 0.5,
				Color(0.85, 0.9, 1.0) if water else Color(0.1, 0.1, 0.1), 32, 0.0011, true, "none")
		z2 += 9.0
	# luminarias lineales en la clave cada 5 m; la del tramo danado cuelga de una cadena y parpadea
	var neutral := Color(0.98, 0.94, 0.86)
	var zz2 := ZN + 2.0
	var i := 0
	while zz2 < ZS - 1.0:
		var dmg := absf(zz2 - DAMAGE_Z) < 2.6
		lum_z.append(zz2)
		if dmg:
			var fx: Node3D = P.spawn("luz_lineal", b, Vector3(CXc, LUM_Y, zz2), 0.0)
			# (30-11) se solto una cadena con el retumbo: cuelga de la otra, ladeada
			fx.transform = Transform3D(Basis(Vector3.BACK, -0.42), Vector3(CXc + 0.45, LUM_Y + 0.09, zz2)) * Transform3D(Basis.IDENTITY, Vector3(-0.45, -0.09, 0))
			dmg_lum = fx
			var fm: StandardMaterial3D = P.flat(Color(0.95, 0.96, 1.0), 0.3, 3.0)
			P.apply_mats(fx, {"M_light_cool": fm})
			var sl := OmniLight3D.new()
			sl.light_color = neutral
			sl.light_energy = 1.2
			sl.omni_range = 6.0
			sl.shadow_enabled = true
			sl.position = Vector3(CXc, LUM_Y - 0.15, zz2)
			b.add_child(sl)
			flicker.append([sl, 1.2, fm])
		elif i % 3 == 2:
			# (23-11) tubo quemado: la luminaria queda apagada y el tramo en penumbra (pozos de luz y oscuridad
			# entre medio, como en las referencias de estilo del usuario)
			var dead: Node3D = P.spawn("luz_lineal", b, Vector3(CXc, LUM_Y, zz2), 0.0)
			P.apply_mats(dead, {"M_light_cool": P.flat(Color(0.2, 0.2, 0.19), 0.4)})
		else:
			b._fixture("luz_lineal", Vector3(CXc, LUM_Y, zz2), Color(0.95, 0.96, 0.84), 1.5, 7.0, i == 0 or i == 4)
		zz2 += 5.0
		i += 1


func _ceil_at(x: float, z: float) -> float:
	## (30-11) cielo real del pasillo y del nicho de la subestacion (para colgadores de obra.gd)
	if z > NICHE.z and z < NICHE.w and x > XB - 0.01 and x < NICHE.y:
		return WALL_H + 0.3
	if z > ZN and z < ZS and x >= XA and x <= XB:
		return _crown_y(x) - 0.02
	return -1.0


## (30-11 b) cables continuos: escalerilla del pasillo (de la caja de la recepcion, por el tramo caido, hasta
## subir a la caja de la boveda junto a la sala) y la del vestibulo (de la oscuridad al pasamuro)
func _tray_cables() -> void:
	var tx := XB - 0.32
	var y := 2.55
	var A := dmg_A
	var B := dmg_B
	var top_y := _crown_y(tx)
	var line := [Vector3(tx, 2.52, ZN + 0.12), Vector3(tx, y, ZN + 0.35), Vector3(tx, y, A.z - 0.05), A + Vector3(0, 0.0, 0.05),
			B - Vector3(0, -0.02, 0.1), Vector3(tx, B.y - 0.07, B.z + 0.25), Vector3(tx, 2.33, B.z + 0.32),
			Vector3(tx, y, DAMAGE_Z + 1.75), Vector3(tx, y, -2.55), Vector3(tx, 2.6, -2.33), Vector3(tx - 0.02, 2.7, -2.22),
			Vector3(tx - 0.04, top_y - 0.17, -2.2)]
	var blk: Material = P.textured("rubber", Color(0.05, 0.05, 0.05), 0.55, 0.0, 3.0)
	var red: Material = P.textured("rubber", Color(0.38, 0.07, 0.05), 0.55, 0.0, 3.0)
	var gry: Material = P.textured("rubber", Color(0.2, 0.21, 0.22), 0.55, 0.0, 3.0)
	b.obra.tray_cables(line, Vector3.RIGHT, [[-0.08, 0.0175, blk], [0.0, 0.0175, red], [0.08, 0.0175, gry], [-0.12, 0.008, gry], [0.04, 0.006, blk]], 1.0)
	var vx := VEST.y - 0.32
	b.obra.tray_cables([Vector3(vx, 2.42, VEST.z + 0.6), Vector3(vx, 2.42, VEST.w - 0.1), Vector3(vx, 2.42, VEST.w + 0.06)], Vector3.RIGHT,
			[[-0.07, 0.012, blk], [-0.03, 0.011, gry], [0.01, 0.009, blk], [0.05, 0.007, red]], 2.0)


func _crown_y(x: float) -> float:
	## altura de la boveda (shotcrete) sobre la abscisa x
	var hw := (XB - XA) * 0.5
	var c := clampf((CXc - x) / hw, -1.0, 1.0)
	return WALL_H + (CROWN - WALL_H) * sqrt(1.0 - c * c)


## Piezas chicas estaticas (abrazaderas, collarines, cables en curva) se juntan en UNA malla por material
## (SurfaceTool): mismo aspecto, una llamada de dibujo en vez de cientos.
var _merge := {}


func _merge_add(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	if not _merge.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_merge[mat] = st
	(_merge[mat] as SurfaceTool).append_from(mesh, 0, xf)


func _merge_flush() -> void:
	for mat in _merge:
		var st: SurfaceTool = _merge[mat]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		b.add_child(mi)
	_merge.clear()


func _ring(r: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.05
	cm.radial_segments = 14
	return cm


func _box_mesh(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _collar(pos: Vector3, normal: Vector3, r: float) -> void:
	## collarin de chapa donde una caneria o ducto entra al hormigon
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r + 0.01
	cm.height = 0.02
	cm.radial_segments = 20
	var up := normal.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var xx := ref.cross(up).normalized()
	var xf := Transform3D(Basis(xx, up, xx.cross(up)), pos)
	_merge_add(cm, xf, P.mats["M_galv"])
	var bm := CylinderMesh.new()
	bm.top_radius = 0.008
	bm.bottom_radius = 0.008
	bm.height = 0.016
	bm.radial_segments = 6
	for k in 4:
		var lp := Vector3(cos(k * PI * 0.5 + 0.78) * r * 0.85, 0.012, sin(k * PI * 0.5 + 0.78) * r * 0.85)
		_merge_add(bm, xf * Transform3D(Basis.IDENTITY, lp), P.mats["M_steel"])


var _br_mats := {}


func _pipe_bracket(c: Vector3, on_set := false) -> void:
	## abrazadera: anillo alrededor del tubo, brazo de perfil y placa apernada al muro (o al pie de la cercha)
	var galv: Material = P.mats["M_galv"]
	var wall_x := (CXc - ((XB - XA) * 0.5 - 0.1)) + 0.07 if on_set else XA + 0.01
	var tm := TorusMesh.new()
	tm.inner_radius = 0.05
	tm.outer_radius = 0.064
	tm.rings = 16
	tm.ring_segments = 6
	_merge_add(tm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), galv)
	var arm_len := c.x - 0.064 - wall_x
	_merge_add(_box_mesh(Vector3(arm_len, 0.03, 0.03)), Transform3D(Basis.IDENTITY, Vector3(wall_x + arm_len * 0.5, c.y, c.z)), galv)
	_merge_add(_box_mesh(Vector3(0.012, 0.14, 0.07)), Transform3D(Basis.IDENTITY, Vector3(wall_x + 0.006, c.y, c.z)), galv)


func _cable_path(pts: Array, r: float, m: Material) -> void:
	## cable grueso por una lista de puntos (tramos de cilindro con union redonda), fusionado por material
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 8
	sp.rings = 4
	for k in range(pts.size() - 1):
		var a: Vector3 = pts[k]
		var c: Vector3 = pts[k + 1]
		var d := c - a
		if d.length() < 0.001:
			continue
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = d.length()
		cm.radial_segments = 8
		var up := d.normalized()
		var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
		var xx := ref.cross(up).normalized()
		_merge_add(cm, Transform3D(Basis(xx, up, xx.cross(up)), (a + c) * 0.5), m)
		if k > 0:
			_merge_add(sp, Transform3D(Basis.IDENTITY, a), m)


func _tray_run(za: float, zb: float) -> void:
	var x := XB - 0.32
	var y := 2.55
	var z := za + 0.5
	while z <= zb - 0.5 + 0.01:
		b._batch("escalerilla_vacia", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, y, z)))
		var in_niche := z > NICHE.z - 0.1 and z < NICHE.w + 0.1
		if in_niche:
			# (30-11) frente al nicho no hay muro: trapecio colgado de la boveda
			b.tray_hanger(Vector3(x, y, z), 0.0)
		elif not _near_set(z, 0.25):
			b._batch("mensula", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(XB - 0.04, y - 0.05, z)))
		z += 1.0
	pass



# ------------------------------------------------------------------ control de acceso
func _access_control() -> void:
	## primer tramo del pasillo, recien pasada la puerta del guardia: autorrescatadores y sensor de gases
	var wx := XA + 0.08
	b.spawn("estante_autorrescatador", Vector3(wx + 0.14, 0, -30.0), PI * 0.5, true)
	level._sign("AUTORRESCATADORES
TOME UNO ANTES DE BAJAR", Vector3(wx + 0.04, 2.2, -30.0), PI * 0.5, Color(0.1, 0.1, 0.1), 40, 0.0011)
	var gs: Node3D = b.examine("sensor_gas", Vector3(XB - 0.06, 1.6, -31.2), -PI * 0.5, "Mirar el sensor de gases",
			"SENSOR FIJO · PASILLO DE ACCESO
CO 7 ppm · O₂ 20,8 % · CH₄ 0,0 %
Última alarma: 03:12, retumbo sísmico, nivel -640.", "monitor")
	_screen_text(gs, "CO   7 ppm
O2  20.8 %
CH4  0.0 %", Vector3(0, 0.06, 0.0535), Paleta.LCD_FG)
	_beacon(Vector3(CXc, CROWN - 0.06, -31.5))


func _screen_text(n: Node3D, txt: String, local: Vector3, col: Color) -> void:
	## lectura del sensor centrada dentro de su pantalla (15 x 8 cm)
	var l := Label3D.new()
	var lines := PackedStringArray()
	for ln in txt.split("
"):
		var parts := ln.split(" ", false)
		lines.append("  ".join(parts))
	l.text = "
".join(lines)
	l.font_size = 64
	l.pixel_size = 0.00024
	l.line_spacing = -6.0
	l.double_sided = false
	l.render_priority = 1
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.font = level.sign_font(false)
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.position = local
	n.add_child(l)


func _alarm_texture() -> ImageTexture:
	var img := Image.create(96, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.03, 0.02, 0.02))
	img.fill_rect(Rect2i(0, 0, 96, 12), Color(0.7, 0.08, 0.05))
	for x in 92:                       # sismografo: calma, el pico de 03:12 y replicas
		var amp := 1.0
		if x > 40 and x < 52:
			amp = 14.0 * (1.0 - absf(x - 46) / 6.0) + 2.0
		elif x > 60:
			amp = 3.0 + randf() * 3.0
		var y := 38 + int(sin(x * 2.1) * amp)
		img.set_pixel(2 + x, clampi(y, 13, 63), Color(1.0, 0.5, 0.3))
	return ImageTexture.create_from_image(img)


func _beacon(pos: Vector3) -> void:
	var n: Node3D = P.spawn("baliza", b, pos, 0.0, {"M_lamp_red": b.M["amber"]})
	n.rotation.x = PI                  # cuelga del techo
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.12)
	l.light_energy = 3.0
	l.spot_range = 9.0
	l.spot_angle = 22.0
	l.light_volumetric_fog_energy = 2.0
	l.position = Vector3(0, 0.1, 0)
	n.add_child(l)
	beacons.append([n, l])


# ------------------------------------------------------------------ servicios: subestacion y emergencia
func _service_bay() -> void:
	var x0 := NICHE.x
	var x1 := NICHE.y
	var z0 := NICHE.z
	var z1 := NICHE.w
	# nicho de la subestacion (roca con shotcrete) y su reja de malla con puerta
	b._wall(Vector2(x0 + RR, z0), Vector2(x1, z0), Vector3.BACK, "shot", WALL_H + 0.3, 0.4)
	b._wall(Vector2(x1, z0), Vector2(x1, z1), Vector3.LEFT, "shot", WALL_H + 0.3, 0.4)
	b._wall(Vector2(x0 + RR, z1), Vector2(x1, z1), Vector3.FORWARD, "shot", WALL_H + 0.3, 0.4)
	# rincones interiores del nicho: media cana vertical (el proyectado rellena el rincon)
	for zc in [[z0, Vector3.BACK], [z1, Vector3.FORWARD]]:
		b.shot_cove(Vector3(x0 + RR, 0.0, zc[0]), Vector3(x1 - 0.05, 0.0, zc[0]), zc[1], 0.1)
	b._quad_mesh(Vector3(x0, WALL_H + 0.3, z0), Vector3(x1 - x0, 0, 0), Vector3(0, 0, z1 - z0), 6, 12, b.M["shot"], 0.05, Vector3.DOWN)
	b._col_box(Vector3(x1 - x0, 0.3, z1 - z0), Vector3((x0 + x1) * 0.5, WALL_H + 0.45, (z0 + z1) * 0.5))
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0, z1 - z0)
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = level.mats["concrete"]
	fl.position = Vector3((x0 + x1) * 0.5, 0.002, (z0 + z1) * 0.5)
	b.add_child(fl)
	b._col_box(Vector3(x1 - x0, 0.4, z1 - z0), Vector3((x0 + x1) * 0.5, -0.2, (z0 + z1) * 0.5))
	b.spawn("transformador", Vector3((x0 + x1) * 0.5 + 0.2, 0, (z0 + z1) * 0.5 - 0.5), -PI * 0.5, true)
	# el frente del tablero mira al pasillo (antes miraba a la roca: se veia la espalda y la puerta no se notaba)
	var tp: Node3D = b.spawn("tablero_energia", Vector3(x1 - 0.16, 1.2, z1 - 0.95), PI * 0.5, false, {"M_rubber": P.paint(Color(0.33, 0.42, 0.45), 0.5, 0.8)})
	var pd: Dictionary = b._openable(tp, "puerta", "tablero de la subestación", Vector3(0, 1.6, 0), "casillero_abre", "casillero_cierra",
			{"text": "Alimentador nivel -640: DISPARADO 03:12 por falla a tierra.\nAlguien escribió con plumón: «no reponer sin el jefe»."})
	b._inter(tp, Vector3(0.62, 0.92, 0.1), Vector3(0, 0.45, -0.13), pd, false)
	# reja de malla (cerco) a ras del pasillo, con puerta entreabierta y candado colgando
	var fence_y := 2.2
	var fence_m: ShaderMaterial = malla.duplicate()       # el cerco si es malla completa (no parches)
	fence_m.set_shader_parameter("coverage", 1.5)
	for seg in [[z0 + 0.05, z1 - 1.25]]:
		var len: float = seg[1] - seg[0]
		var fm: MeshInstance3D = b._flat_box(Vector3(0.02, fence_y, len), Vector3(x0 + 0.02, fence_y * 0.5, (seg[0] + seg[1]) * 0.5), fence_m)
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b._col_box(Vector3(0.05, fence_y, len), Vector3(x0 + 0.02, fence_y * 0.5, (seg[0] + seg[1]) * 0.5))
	for zz in [z0 + 0.05, z1 - 1.25, z1 - 0.05]:
		b._flat_box(Vector3(0.06, fence_y + 0.05, 0.06), Vector3(x0 + 0.02, (fence_y + 0.05) * 0.5, zz), P.mats["M_galv"])
	# (la puerta de malla entreabierta se saco: no tenia colision y se podia atravesar; el vano queda libre)
	level._poster("poster_electrico", Vector3(x0 - 0.02, 1.45, z0 + 1.3), -PI * 0.5, Vector2(0.36, 0.48))
	level._sign("SUBESTACIÓN S-2", Vector3(x0 - 0.02, 2.4, (z0 + z1) * 0.5 + 0.6), -PI * 0.5, Color(0.9, 0.88, 0.8), 48, 0.0016)
	var hum: AudioStreamPlayer3D = b._emitter("transformador", Vector3((x0 + x1) * 0.5, 1.0, (z0 + z1) * 0.5), -8.0, 11.0)
	hum.name = "Zumbido"
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.95, 0.9, 0.8)
	lamp.light_energy = 0.8
	lamp.omni_range = 3.5
	lamp.position = Vector3((x0 + x1) * 0.5, WALL_H, (z0 + z1) * 0.5)
	b.add_child(lamp)
	b.spawn("luz_tortuga", Vector3((x0 + x1) * 0.5, WALL_H + 0.25, (z0 + z1) * 0.5), 0.0)
	# lado poniente: estacion de emergencia
	var wx := XA + 0.06
	b.examine("telefono_emergencia", Vector3(wx + 0.02, 1.45, -26.6), PI * 0.5, "Levantar el teléfono de emergencia",
			"Hay tono. Marcas el -640 y suena varias veces, pero nadie contesta.\nAl colgar, el auricular queda tibio de tu mano.", "monitor", false,
			{"M_hazard": P.paint(Color(0.85, 0.62, 0.12), 0.5, 0.8)})
	level._sign("TELÉFONO DE EMERGENCIA", Vector3(wx + 0.03, 1.95, -26.6), PI * 0.5, Color(0.1, 0.1, 0.1), 40, 0.0012)
	b.examine("botiquin", Vector3(wx + 0.09, 1.45, -25.3), PI * 0.5, "Revisar el botiquín",
			"Vendas, suero y férulas inflables, aunque falta la mitad.\nUna nota: «se llevaron todo al -640 a las 22:00 — Galen».", "casillero_abre")
	b.spawn("camilla", Vector3(wx + 0.16, 1.25, -23.8), PI * 0.5)
	var gab: Node3D = b.spawn("gabinete_incendio", Vector3(wx + 0.12, 1.15, -22.1), PI * 0.5)
	var gglass: StandardMaterial3D = P.flat(Color(0.55, 0.6, 0.6, 0.18), 0.04)
	gglass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gglass.metallic_specular = 0.9
	P.apply_mats(gab, {"M_glass": gglass})
	# la red humeda se alimenta de la caneria de agua: tee, bajada de 1" y copla en el techo del gabinete
	var wm: Material = b.M["pipe_water"]
	_cable_path([Vector3(PIPE_X, 2.25, -21.85), Vector3(XA + 0.17, 2.25, -21.85), Vector3(XA + 0.17, 1.58, -21.85)], 0.022, wm)
	_merge_add(_ring(0.03), Transform3D(Basis.IDENTITY, Vector3(XA + 0.17, 1.6, -21.85)), P.mats["M_galv"])
	_pipe_bracket(Vector3(PIPE_X, 2.25, -21.85))
	b.spawn("extintor", Vector3(wx + 0.12, 0.0, -21.2), PI * 0.5)
	# (23-11) el letrero cruzaba el ducto de ventilacion (x 9,6): ahora cuelga al oriente del ducto, mas chico
	level._sign("ESTACIÓN DE EMERGENCIA", Vector3(10.92, CROWN - 0.62, -25.0), PI, Color(0.85, 0.85, 0.8), 60, 0.00145)
	# parlante de la alarma
	var horn: MeshInstance3D = b._flat_box(Vector3(0.18, 0.18, 0.22), Vector3(XA + 0.15, 2.85, -24.0), P.mats["M_hazard"])
	horn.name = "Parlante"
	b.points["subestacion"] = Vector3(12.8, 1.0, -25.2)


# ------------------------------------------------------------------ tramo en reparacion
func _bez(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n := 10) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n
		var u := 1.0 - t
		out.append(p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t))
	return out


func _strap(a: Vector3, c: Vector3, w := 0.035) -> void:
	## cinta de eslinga (poliester naranja) tensada entre dos puntos
	var d := c - a
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, d.length(), 0.004)
	mi.mesh = bm
	mi.material_override = P.mats["M_hivis"]
	var up := d.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var zz := ref.cross(up).normalized()
	mi.transform = Transform3D(Basis(up.cross(zz), up, zz), (a + c) * 0.5)
	b.add_child(mi)


func _damage() -> void:
	## Tramo en reparacion (Cambios y Mejoras, 16-11): con el retumbo cedio la mensula sur de un tramo de
	## bandeja. Mantencion alcanzo a cruzar un andamio rodante bajo el tramo, que ahora descansa en su marco,
	## a amarrarlo con dos eslingas y a dejar la mensula nueva lista para instalar. Nada roto ni tirado: los
	## cables siguen dentro de la bandeja y suben en una curva holgada al tramo sano. Se pasa agachado por
	## debajo de la plataforma (1,30 m).
	var z := DAMAGE_Z
	var sc_x := 10.18
	var sc_z := z + 0.15
	P.spawn("andamio", b, Vector3(sc_x, 0.0, sc_z), 0.0)
	# colision: plataforma y barandas a todo el ancho (de 1,28 m hacia arriba) y los cuatro pies
	var ob := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bxs := BoxShape3D.new()
	bxs.size = Vector3(XB - XA, 1.4, 1.34)
	cs.shape = bxs
	ob.add_child(cs)
	ob.position = Vector3(CXc, 1.28 + 0.7, sc_z)
	b.add_child(ob)
	for sx in [-1.18, 1.18]:
		for sz in [-0.65, 0.65]:
			b._col_box(Vector3(0.1, 1.3, 0.1), Vector3(sc_x + sx, 0.65, sc_z + sz))
	# el tramo de bandeja: sigue apernado al norte, apoya en el marco oriente del andamio y el extremo sur
	# quedo medio metro mas abajo que el tramo sano
	var tx := XB - 0.32
	var A := Vector3(tx, 2.55, z - 1.6)
	var rest := Vector3(tx, 2.145, sc_z + 0.65)
	var slope := (rest.y - A.y) / (rest.z - A.z)
	var B := Vector3(tx, A.y + slope * 3.0, z + 1.4)
	var dir := (B - A).normalized()
	var L := A.distance_to(B)
	for k in 3:
		var c := A.lerp(B, (k + 0.5) / 3.0)
		var zz := dir.cross(Vector3.UP).normalized()
		var yy := zz.cross(dir).normalized()
		b._batch("escalerilla_vacia", Transform3D(Basis(dir, yy, zz) * Basis.from_scale(Vector3(L / 3.0, 1, 1)), c), {}, "bandeja_rep")
	b._batch("mensula", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(XB - 0.04, 2.5, z - 1.55)))
	# la mensula que cedio sigue en el muro, doblada; la nueva espera sobre la plataforma con su taladro
	var bent: Node3D = P.spawn("mensula", b, Vector3(XB - 0.04, 2.38, z + 1.25), -PI * 0.5)
	bent.rotation.x = 0.9
	var fresh: Node3D = P.spawn("mensula", b, Vector3(sc_x + 0.55, 1.335, sc_z + 0.25), 0.4)
	fresh.rotation.x = -PI * 0.5
	# cables de potencia: continuos (corridor._tray_cables): bajan por la bandeja inclinada y en la union sur suben
	# al tramo sano con holgura
	dmg_A = A
	dmg_B = B
		# amarras plasticas cada 60 cm (los cables no se mueven dentro de la bandeja)
	for k in 4:
		var tp := A.lerp(B, 0.15 + k * 0.24) + Vector3(0, 0.062, 0)
		var tie: MeshInstance3D = b._flat_box(Vector3(0.26, 0.004, 0.008), tp, P.mats["M_rubber"])
		tie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# eslingas: una cuelga el extremo sur del tramo sano; la otra amarra la bandeja al marco del andamio
	for sx in [-0.16, 0.16]:
		_strap(Vector3(tx + sx, B.y - 0.005, B.z - 0.12), Vector3(tx + sx, 2.6, z + 1.52))
	_strap(Vector3(tx - 0.16, B.y - 0.006, B.z - 0.12), Vector3(tx + 0.16, B.y - 0.006, B.z - 0.12))
	var rt: Node3D = P.spawn("trinquete", b, Vector3(tx - 0.165, 2.33, z + 1.46), PI * 0.5)
	rt.rotation.x = 0.3
	var ry: float = A.y + slope * (sc_z - 0.3 - A.z)
	for sx in [-0.16, 0.16]:
		_strap(Vector3(tx + sx, ry + 0.07, sc_z - 0.3), Vector3(sc_x + 1.18, 2.1, sc_z - 0.3 + sx * 0.3))
	_strap(Vector3(tx - 0.16, ry + 0.066, sc_z - 0.3), Vector3(tx + 0.16, ry + 0.066, sc_z - 0.3))
	# herramientas del trabajo a medio hacer
	var chest_path := "res://models/polyhaven/metal_tool_chest/metal_tool_chest_1k.gltf"
	if ResourceLoader.exists(chest_path):
		var ch: Node3D = (load(chest_path) as PackedScene).instantiate()
		b.add_child(ch)
		ch.position = Vector3(sc_x - 0.55, 1.32, sc_z - 0.1)
		ch.rotation.y = 0.35
		ch.set_meta("ph", "metal_tool_chest")
	var drum: Node3D = P.spawn("carrete", b, Vector3(XA + 0.42, 0.0, z - 2.5), PI * 0.5 + 0.2)
	b._col_box(Vector3(0.5, 0.6, 0.7), Vector3(XA + 0.42, 0.3, z - 2.5))
	var _dr = drum
	# foco de trabajo a bateria apuntando a la mensula
	var foco: Node3D = P.spawn("foco_tripode", b, Vector3(XA + 0.85, 0.0, z + 2.3), PI * 0.5 + 0.9)      # una pata entraba al muro
	var _fc = foco
	var wl := SpotLight3D.new()
	wl.light_color = Color(1.0, 0.93, 0.8)
	wl.light_energy = 2.4
	wl.spot_range = 6.5
	wl.spot_angle = 34.0
	wl.shadow_enabled = true
	b.add_child(wl)
	wl.look_at_from_position(Vector3(XA + 0.6, 1.5, z + 2.25), Vector3(XB - 0.2, 2.3, z + 1.2))
	# conos a los dos lados y los letreros amarrados a la baranda del andamio
	for cz in [sc_z - 1.5, sc_z + 1.5]:
		for cx2 in [XA + 0.55, XB - 0.75]:
			P.spawn("cono", b, Vector3(cx2, 0.0, cz + (0.25 if cx2 > CXc else 0.0)), b.rng.randf() * TAU)
	level._sign("ZONA EN REPARACIÓN\nPASE AGACHADO BAJO EL ANDAMIO", Vector3(sc_x, 1.93, sc_z - 0.69), PI, Color(0.95, 0.75, 0.15), 44, 0.0013, true, "none")
	level._sign("ZONA EN REPARACIÓN\nPASE AGACHADO BAJO EL ANDAMIO", Vector3(sc_x, 1.93, sc_z + 0.69), 0.0, Color(0.95, 0.75, 0.15), 44, 0.0013, true, "none")
	# tarjeta de bloqueo colgada de la baranda: quien dejo el trabajo y a que hora
	var tag: Node3D = P.spawn("gn_tarjeta", b, Vector3(sc_x - 0.85, 1.775, sc_z - 0.675), PI, {}, Vector3.ONE * 1.7)
	b._inter(tag, Vector3(0.12, 0.2, 0.05), Vector3(0, -0.09, 0.0), {"kind": "examine", "name": "Leer la tarjeta de mantención",
			"text": "MANTENCIÓN · TRABAJO EN CURSO
Bandeja portacables, tramo PK 0+019: cedió la ménsula sur con el retumbo de las 03:12.
Asegurada con eslingas a las 03:20. Falta instalar la ménsula nueva.
Responsable: MULA-7. No retirar el andamio.", "snd": "papel"}, false)


# ------------------------------------------------------------------ tramo sur: pizarra, plano, fuga de aire
func _south_stretch() -> void:
	var wx := XA + 0.06
	# (25-11) avisos de faena escritos con plumon (tools/make_r05_tex.py); se lee de cerca, sin interaccion
	var pz: Node3D = b.spawn("pizarra", Vector3(wx + 0.02, 1.5, -11.5), PI * 0.5)
	b.bolt_block.append(AABB(Vector3(XA - 0.3, 0.9, -12.4), Vector3(0.7, 1.3, 1.8)))
	var ink := MeshInstance3D.new()
	var iq := QuadMesh.new()
	iq.size = Vector2(1.36, 0.86)
	ink.mesh = iq
	var im := StandardMaterial3D.new()
	im.albedo_texture = load("res://textures/env/pizarra_turno.png")
	im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.roughness = 1.0
	im.metallic_specular = 0.0
	ink.material_override = im
	ink.position = Vector3(0.0, 0.0, 0.0245)
	im.render_priority = 1
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pz.add_child(ink)
	# plano de evacuacion en el muro oriente
	var ex := XB - 0.08
	level._poster("poster_evacuacion", Vector3(ex - 0.03, 1.55, -10.6), -PI * 0.5, Vector2(1.5, 0.91))     # se lee en el muro (pedido 18-11: sin interaccion)
	# en el muro oriente la jaula queda a la IZQUIERDA de quien lo lee (antes la flecha apuntaba a la estacion)
	level._sign("VÍA DE EVACUACIÓN  ·  REFUGIO  →", Vector3(XB - 0.05, 2.0, -6.5), -PI * 0.5, Color(0.95, 0.75, 0.15), 48, 0.0016)
	level._sign("←  REFUGIO  ·  VÍA DE EVACUACIÓN", Vector3(XA + 0.05, 2.0, -19.5), PI * 0.5, Color(0.95, 0.75, 0.15), 48, 0.0016)
	# segundo sensor de gases con su lectura
	var gs: Node3D = b.spawn("sensor_gas", Vector3(XB - 0.06, 1.6, -13.5), -PI * 0.5)
	_screen_text(gs, "CO   7 ppm\nO2  20.7 %\nCH4  0.0 %", Vector3(0, 0.06, 0.0535), Paleta.LCD_FG)
	# fuga en una union del aire comprimido: soplido con polvo, y una gotera del agua con charco
	var leak_at := Vector3(XA + 0.2, 2.5, -6.0)
	b._wall_plate(Vector3(XA + 0.03, 2.5, -6.0), Vector3.RIGHT)
	var lm := ParticleProcessMaterial.new()
	lm.direction = Vector3(1, -0.25, 0.15)
	lm.spread = 9.0
	lm.initial_velocity_min = 2.4
	lm.initial_velocity_max = 3.4
	lm.damping_min = 1.3
	lm.damping_max = 1.9
	lm.gravity = Vector3(0, 0.12, 0)
	lm.turbulence_enabled = true
	lm.turbulence_noise_strength = 0.6
	lm.turbulence_noise_scale = 2.2
	lm.turbulence_influence_min = 0.05
	lm.turbulence_influence_max = 0.18
	lm.scale_min = 0.7
	lm.scale_max = 1.15
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.06))
	sc.add_point(Vector2(0.35, 0.5))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	lm.scale_curve = st
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.0))
	cr.add_point(0.18, Color(1, 1, 1, 0.07))
	cr.add_point(0.6, Color(1, 1, 1, 0.05))
	cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	lm.color_ramp = ct
	air_leak = GPUParticles3D.new()
	air_leak.process_material = lm
	air_leak.draw_pass_1 = b.soft_particle_mat(Color(0.86, 0.85, 0.82), 0.5)[1]
	air_leak.amount = 36
	air_leak.lifetime = 1.9
	air_leak.position = leak_at
	air_leak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air_leak.visibility_aabb = AABB(Vector3(-1, -2, -1.5), Vector3(4.5, 3.5, 3))
	b.add_child(air_leak)
	b._emitter("fuga_aire", leak_at, -12.0, 12.0)            # Pixabay: Air Hiss
	b._drip(Vector3(XA + 0.16, 2.2, -4.2))
	b._decal("decal_aceite", Vector3(XA + 0.45, 0.0, -4.1), Vector3(0.9, 0.05, 0.7), Vector3.ZERO, 0.6, Color(0.55, 0.65, 0.7))
	b.puddles.append([Vector3(XA + 0.45, 0.0, -4.1), 0.5])
	b._decal("decal_humedad", Vector3(XA + 0.05, 1.3, -4.2), Vector3(0.6, 0.2, 2.2), Vector3(0, 0, PI * 0.5), 0.75)
	# huellas de botas embarradas del turno C (bajaron a las 22:00) y una de robot
	for k in 14:
		var zz := -2.0 - k * 1.9
		var off := 0.11 if k % 2 == 0 else -0.11
		b._decal("bootprint", Vector3(CXc - 0.5 + off, 0.0, zz), Vector3(0.18, 0.05, 0.38), Vector3(0, PI, 0), 0.25)
	level._sign("ESTACIÓN OPERATIVA  ·  TURNO C", Vector3(CXc, CROWN - 0.55, -1.2), PI, Color("C99B50"), 60, 0.0018)
	_beacon(Vector3(CXc, CROWN - 0.06, -12.0))


# ------------------------------------------------------------------ cortina de ventilacion (lamas de goma)
var strips: Array = []             # [pivote, tramo bajo, x, angulo, vel, angulo_bajo, vel_bajo]
const CURTAIN_Z := -0.6


func _curtain() -> void:
	## Cortina de ventilacion de lamas de goma negra (Cambios.docx): cerrada de muro a muro, lamas de 20 cm
	## traslapadas. Cada lama es un pendulo de dos tramos (arriba rigido, abajo flexible): al pasar el
	## jugador se levantan y se apartan, y vuelven solas con un vaiven corto. Fisica liviana hecha a mano.
	var z := CURTAIN_Z
	b._flat_box(Vector3(XB - XA, 0.14, 0.12), Vector3(CXc, 2.72, z), P.mats["M_steel_dark"])
	# PVC ahumado semitransparente (como las cortinas de lamas reales): se adivina la luz de la estacion detras
	var rub: StandardMaterial3D = P.textured("rubber", Color(0.16, 0.17, 0.17, 0.82), 0.35, 0.0, 3.0)
	rub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	rub.cull_mode = BaseMaterial3D.CULL_DISABLED
	rub.metallic_specular = 0.7
	var x := XA + 0.12
	var i := 0
	while x < XB - 0.08:
		var piv := Node3D.new()
		piv.position = Vector3(x, 2.66, z + (0.008 if i % 2 == 0 else -0.008))
		piv.rotation.y = b.rng.randf_range(-0.09, 0.09)
		b.add_child(piv)
		var up_m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 1.3, 0.006)
		up_m.mesh = bm
		up_m.material_override = rub
		up_m.position = Vector3(0, -0.65, 0)
		piv.add_child(up_m)
		var low := Node3D.new()
		low.position = Vector3(0, -1.3, 0)
		piv.add_child(low)
		var lo_m := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.2, 1.28, 0.006)
		lo_m.mesh = bm2
		lo_m.material_override = rub
		lo_m.position = Vector3(0, -0.64, 0)
		low.add_child(lo_m)
		# grampa de la lama al riel
		b._flat_box(Vector3(0.18, 0.05, 0.03), Vector3(x, 2.64, z), P.mats["M_galv"])
		strips.append([piv, low, x, 0.0, 0.0, 0.0, 0.0])
		x += 0.17
		i += 1


func _curtain_process(d: float) -> void:
	var w = level.world
	if w == null or w.player == null or strips.is_empty():
		return
	var pp: Vector3 = w.player.global_position
	var near := absf(pp.z - CURTAIN_Z) < 1.2
	var pv: Vector3 = w.player.velocity
	for st in strips:
		var dx: float = absf(pp.x - float(st[2]))
		var target := 0.0
		if near and dx < 0.36:
			# el cuerpo empuja la lama hacia donde camina el jugador; mas cerca, mas se levanta
			var side := signf(pp.z - CURTAIN_Z)
			var push := clampf(1.0 - absf(pp.z - CURTAIN_Z) / 0.55, 0.0, 1.0) * clampf(1.0 - dx / 0.36, 0.0, 1.0)
			target = side * push * 1.15
			if absf(pv.z) > 0.2:
				target = -signf(pv.z) * push * 1.25
		# resorte amortiguado (tramo alto) y el tramo bajo sigue con retardo y algo de latigazo
		var a: float = st[3]
		var v: float = st[4]
		v += ((target - a) * 38.0 - v * 6.5) * d
		a += v * d
		st[3] = a
		st[4] = v
		var a2: float = st[5]
		var v2: float = st[6]
		v2 += ((target * 0.6 - a2) * 26.0 - v2 * 4.0 - v * 0.6) * d
		a2 += v2 * d
		st[5] = a2
		st[6] = v2
		(st[0] as Node3D).rotation.x = a
		(st[1] as Node3D).rotation.x = a2


# ------------------------------------------------------------------ ambiente: polvo, sonido
func _atmosphere() -> void:
	var dust: GPUParticles3D = b.dust_node(Vector3(1.5, 1.4, 19.0), 380)
	dust.position = Vector3(CXc, 1.6, (ZS + ZN) * 0.5)
	b.add_child(dust)
	for z in [-30.0, -18.0, -6.0]:
		_seal(b._emitter("amb_vent", Vector3(9.6, 3.0, z), -24.0, 12.0, 0.85 + absf(z) * 0.003))
	# fondo industrial lejano (Pixabay) que llega por la galeria
	_seal(b._emitter("amb_pasillo", Vector3(CXc, 2.0, ZN + 1.0), -18.0, 30.0))
	# zumbido del fluorescente danado (sube y baja con el parpadeo)
	for f in flicker:
		var e: AudioStreamPlayer3D = b._emitter("fluorescente", (f[0] as Node3D).position, -14.0, 9.0)
		f.append(e)


func _seal(e: AudioStreamPlayer3D) -> void:
	sealed_snd.append([e, e.volume_db])
	e.volume_db = -80.0


# ------------------------------------------------------------------ CENTINELA S-1
func _guard() -> void:
	var Robot = load("res://game/robot.gd")
	var r = Robot.new()
	b.add_child(r)
	r.position = GUARD_SPOT
	r.rotation.y = PI                        # vigila la puerta del vestibulo
	r.setup(level, "CENTINELA S-1", Color(0.74, 0.76, 0.74), 0.45, "robot_guardia")
	r.look_points = [b.points["acceso"]]
	r.base = b
	var sb: StaticBody3D = level._inter(r.position, Vector3(0.9, 2.2, 0.9), {"kind": "talk", "who": "guardia", "name": "CENTINELA S-1"}, true)
	sb.set_meta("robot", r)
	r.talk_body = sb
	b.robots["guardia"] = r
	guard = r
	scan_light = SpotLight3D.new()           # barrido de identificacion (rojo) al recibir al jefe
	scan_light.light_color = Color(1.0, 0.25, 0.15)
	scan_light.spot_angle = 4.0
	scan_light.spot_range = 7.0
	scan_light.light_energy = 0.0
	scan_light.light_volumetric_fog_energy = 4.0
	scan_light.position = Vector3(0, 0.14, 0.16)
	scan_light.rotation.y = PI
	r.head.add_child(scan_light)


func scan() -> void:
	scan_t = 2.6


func take_pack() -> void:
	pack_node.visible = false
	for ch in pack_node.get_children():
		if ch is StaticBody3D:
			ch.queue_free()


func take_helmet() -> void:
	helmet_node.visible = false
	for ch in helmet_node.get_children():
		if ch is StaticBody3D:
			ch.queue_free()


func _process(d: float) -> void:
	t += d
	var w = level.world
	_curtain_process(d)
	for bc in beacons:
		(bc[0] as Node3D).rotation.y += d * 5.5
		(bc[1] as SpotLight3D).rotation.x = -0.5
	# fluorescente danado: parpadeo irregular con zumbido de arranque
	flick_t -= d
	if flick_t <= 0.0:
		flick_t = randf_range(0.04, 0.35) if randf() < 0.7 else randf_range(1.0, 3.5)
		for f in flicker:
			var on := randf() < 0.55
			(f[0] as OmniLight3D).light_energy = float(f[1]) * (1.0 if on else 0.05)
			(f[2] as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.1
			if f.size() > 3:
				(f[3] as AudioStreamPlayer3D).volume_db = -12.0 if on else -26.0
	# chispas intermitentes del cable cortado
	spark_t -= d
	if spark != null and spark_t <= 0.0:
		spark_t = randf_range(2.5, 7.0)
		spark.restart()
		spark_light.light_energy = 3.0
		if w != null and w.mode == "play":
			w.play3d("chispa", spark.global_position, -8.0)
	if spark_light != null:
		spark_light.light_energy = move_toward(spark_light.light_energy, 0.0, d * 18.0)
	# letrero LED corrido
	led_scroll += d * 6.0
	var n := LED_TEXT.length()
	var s := int(led_scroll) % n
	led_label.text = (LED_TEXT + LED_TEXT).substr(s, 26)
	# alarma: lejana y suave (pedido 15-11), solo despues de abrir la puerta del vestibulo
	if alarm_on and not sealed and w != null and w.mode == "play":
		alarm_t -= d
		if alarm_t <= 0.0:
			alarm_t = 9.0
			w.play3d("alarma", Vector3(XA + 0.15, 2.85, -24.0), -19.0, 1.0, 5.0)
			w.play3d("alarma", Vector3(CXc, 2.8, -39.5), -23.0, 1.0, 4.0)
		if w.player.global_position.z > ZS + 1.5:
			alarm_on = false
	# la puerta hermetica se cierra a la espalda del jefe cuando ya entro a la sala
	if entry_state == "open" and w != null and w.mode == "play" and w.player.global_position.z > VEST.w + 1.2:
		entry_state = "locked"
		slide(entry_leaf, false, 2.2)
		entry_lamp.albedo_color = Color(1.0, 0.1, 0.06)
		entry_lamp.emission = Color(1.0, 0.1, 0.06)
	# barrido rojo de identificacion del guardia
	if scan_light != null:
		scan_t -= d
		scan_light.light_energy = 6.0 if scan_t > 0.0 else move_toward(scan_light.light_energy, 0.0, d * 8.0)
		if scan_t > 0.0:
			scan_light.rotation.x = -0.15 + sin(scan_t * 3.0) * 0.32
