extends RefCounted
## (30-11-2026) Proyecto de instalaciones de la ESTACION OPERATIVA (sala de 14 x 10 m, nivel -2).
## Es el "plano" hecho datos: lo que se dibuja en las laminas (tools/make_planos_zona1.py lee el registro
## "as built" que deja obra.gd) es exactamente lo que se construye aqui.
##
## Alimentacion: subestacion unitaria del pasillo (nicho z -27) -> alimentador por la escalerilla del pasillo
## -> TD-1 (tablero de distribucion de fuerza y alumbrado, muro poniente). Desde TD-1:
##   C1  alumbrado sector norte (escalerilla z 4,0)          10 A curva C   3 x 1,5 mm2
##   C2  alumbrado sector sur (escalerilla z 9,6)            10 A curva C   3 x 1,5 mm2
##   C3  enchufes de control (E-1 -> UPS, zapatilla)         16 A + diferencial 30 mA   3 x 2,5 mm2
##   C4  enchufes de comedor (E-3 meson, E-4 refrigerador, E-5 dispensador)   16 A + dif. 30 mA
##   C5  fuerza del taller (CE-1: IEC 230 V 16 A y 400 V 32 A)                32 A trifasico + dif.
##   C6  alumbrado de emergencia y senalizacion (equipos autonomos)           10 A
## Regla de obra: cada bajada desde la escalerilla va en coraza a una caja de paso en el muro (2,0 m) y de
## ahi en EMT sobrepuesta hasta el aparato; abrazadera cada metro y a 20 cm de cada curva o caja.

const X0 := 2.0                    # = base.X0 .. Z1 (sala)
const X1 := 16.0
const Z0 := 2.0
const Z1 := 12.0
const PANEL := 0.061                 # cara de la chapa trapezoidal (revestimiento) respecto del muro
const EMT20 := 0.0117
var o                                # obra.gd
var b                                # base.gd
var P


func build(obra, base) -> void:
	o = obra
	b = base
	P = base.P
	_td1()
	_control()
	_comedor()
	_taller()
	_interruptores()
	_luminarias()
	_recepcion()
	_vestibulo()
	_pasillo()


func _wallx(x: float, inward: float) -> float:
	## eje de una tuberia sobre el revestimiento de un muro poniente/oriente
	return x + inward * (PANEL + EMT20)


# ------------------------------------------------------------------ TD-1 y su paquete de tuberias
func _td1() -> void:
	## TD-1 = tablero_energia (x 2,13, z 10,9, de 1,2 a 2,1 m). Cinco tuberias salen por arriba: el
	## alimentador de 40 mm y cuatro de 20/25 mm con los circuitos; bajan del extremo de la escalerilla z 9,6
	## en curvas concentricas (cada una dobla 7 cm mas arriba que la anterior).
	var x := _wallx(X0, 1.0)
	var circs := ["ALIM", "C1-C2", "C4", "C5", "C6"]
	var ds := [40, 20, 25, 25, 20]
	for i in 5:
		var zc := 10.68 + 0.105 * i
		var zt := 9.47 + 0.07 * i
		var yh := 2.27 + 0.075 * i
		var pts := [Vector3(x, 2.1, zc), Vector3(x, yh, zc), Vector3(x, yh, zt), Vector3(x, 2.98, zt), Vector3(2.36, 2.98, zt), Vector3(2.36, 3.11, zt)]
		if i == 0:
			pts = [Vector3(x + 0.014, 2.1, zc), Vector3(x + 0.014, yh, zc), Vector3(x + 0.014, yh, zt), Vector3(x + 0.014, 2.96, zt), Vector3(2.36, 2.96, zt), Vector3(2.36, 3.11, zt)]
		o.emt(pts, ds[i], Vector3.RIGHT, [true, false], circs[i])
	# C3 sale por abajo del tablero hacia E-1 (detras del escritorio, bajo el panel de privacidad)
	o.emt([Vector3(x, 1.2, 10.75), Vector3(x, 0.52, 10.75), Vector3(x, 0.52, 8.75), Vector3(x, 0.305, 8.75)], 20, Vector3.RIGHT, [true, true], "C3")
	level_label("TD-1", Vector3(X0 + 0.245, 2.0, 10.9), -PI * 0.5)


func level_label(t: String, p: Vector3, rot: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = b.level.sign_font(true)
	l.font_size = 40
	l.pixel_size = 0.0011
	l.modulate = Color(0.08, 0.08, 0.08)
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = p
	l.rotation.y = rot
	b.add_child(l)


# ------------------------------------------------------------------ enchufes y clavijas
## clavija tipo L metida en el enchufe 'outlet' (lado -1 izquierda / +1 derecha mirando el enchufe).
## Devuelve el punto donde sale el cable (hacia abajo).
func plug_in(outlet: Node3D, side: int, kind := "clavija_l") -> Vector3:
	var xf: Transform3D = outlet.transform
	var lp := Vector3(0.036 * side, 0.0, -0.0545)
	var pl: Node3D = P.spawn(kind, b, xf * lp, outlet.rotation.y)
	var _u = pl
	return xf * Vector3(0.036 * side, -0.03, -0.085)


## clavija enchufada desde arriba en un toma de la zapatilla (o UPS tumbada)
func plug_down(p: Vector3, along: Vector3) -> Vector3:
	var zax := Vector3.DOWN
	var xax := along.normalized()
	var yax := zax.cross(xax)
	var n: Node3D = P.lib["clavija_l"].duplicate()
	n.transform = Transform3D(Basis(xax, yax, zax), p)
	b.add_child(n)
	P.apply_mats(n)
	return p + Vector3(0, 0.026, 0) - yax * 0.03


func outlet(name: String, p: Vector3, n: Vector3, tag := "") -> Node3D:
	var nd: Node3D = o.on_wall(name, p, n)
	if tag != "":
		var l := Label3D.new()
		l.text = tag
		l.font_size = 32
		l.pixel_size = 0.0005
		l.modulate = Color(0.1, 0.1, 0.1)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		nd.add_child(l)
		l.position = Vector3(0, -0.058, -0.03)
	return nd


func box(p: Vector3, n: Vector3, big := false) -> Node3D:
	return o.on_wall("caja_paso_grande" if big else "caja_paso", p, n)


# ------------------------------------------------------------------ C3: puesto de control
func _control() -> void:
	## E-1 bajo la cubierta del escritorio; UPS y PC de torre en el piso; zapatilla para radio y pantalla.
	var wx := X0 + PANEL
	var e1 := outlet("enchufe_doble", Vector3(wx, 0.25, 8.75), Vector3.RIGHT, "E-1 C3")
	var pc: Node3D = P.spawn("pc_torre", b, Vector3(2.36, 0.0, 8.2), -PI * 0.5)
	var ups: Node3D = P.spawn("ups", b, Vector3(2.32, 0.0, 8.5), -PI * 0.5)
	b._col_box(Vector3(0.44, 0.44, 0.2), Vector3(2.36, 0.22, 8.2))
	b._col_box(Vector3(0.36, 0.22, 0.15), Vector3(2.32, 0.11, 8.5))
	var zp: Node3D = P.spawn("zapatilla", b, Vector3(2.32, 0.0, 9.35), -PI * 0.5)
	var _u = [pc, ups, zp]
	var c_l := plug_in(e1, -1)
	var c_r := plug_in(e1, 1)
	# UPS: entrada C14 atras abajo -> E-1 izquierda
	o.cord(Vector3(2.139, 0.05, 8.5), c_l, 0.12, 0.0042, null, Vector3.LEFT, Vector3.DOWN)
	# PC: salida C13 de la UPS -> entrada de la fuente
	_c13(Vector3(2.14, 0.15, 8.465))
	_c13(Vector3(2.1365, 0.08, 8.155))
	o.cord(Vector3(2.11, 0.15, 8.465), Vector3(2.107, 0.08, 8.155), 0.18, 0.0042, null, Vector3.LEFT, Vector3.LEFT)
	# zapatilla -> E-1 derecha
	o.cord(Vector3(2.32, 0.018, 9.172), c_r, 0.08, 0.004, o.M["cordon_bl"], Vector3.BACK * -1.0, Vector3.DOWN)
	# monitores: video al PC (por el pasacables) y energia a la UPS
	var grom := Vector3(2.155, 0.745, 8.25)
	for mz in [8.3, 9.04]:
		var mb := Vector3(2.27, 0.86, mz)
		o.cord(mb, Vector3(2.137, 0.2, 8.19 + (0.03 if mz > 9.0 else 0.0)), 0.05, 0.0035, null, Vector3.DOWN, Vector3.RIGHT,
				0.0, [Vector3(2.24, 0.775, mz), Vector3(2.2, 0.775, lerpf(mz, 8.25, 0.6)), grom + Vector3(0, 0.03, 0), grom + Vector3(0, -0.12, 0)])
		o.cord(mb + Vector3(0, -0.04, 0.02), Vector3(2.11, 0.105, 8.465 + (0.07 if mz > 9.0 else 0.0)), 0.06, 0.004, null, Vector3.DOWN, Vector3.LEFT,
				0.0, [Vector3(2.235, 0.775, mz + 0.03), Vector3(2.19, 0.775, lerpf(mz, 8.25, 0.7)), grom + Vector3(0.01, 0.03, 0.01), grom + Vector3(0.0, -0.15, 0.03)])
	# teclado y mouse: del pasacables a los USB del panel trasero
	o.cord(grom + Vector3(0, -0.01, 0), Vector3(2.137, 0.38, 8.135), 0.04, 0.0025, null, Vector3.DOWN, Vector3.RIGHT)
	o.cord(grom + Vector3(0.005, -0.01, 0.004), Vector3(2.137, 0.358, 8.135), 0.05, 0.0025, null, Vector3.DOWN, Vector3.RIGHT)
	# radio (sobre el escritorio) y pantalla del muro -> zapatilla
	var zs := [9.25, 9.31, 9.37, 9.43]
	var t1 := plug_down(Vector3(2.32, 0.04, zs[1]), Vector3.BACK)
	o.cord(Vector3(2.45, 0.8, 9.55), t1, 0.1, 0.0035, null, Vector3.LEFT, Vector3.RIGHT, 0.0, [Vector3(2.2, 0.77, 9.5), Vector3(2.15, 0.5, 9.45)])
	var t2 := plug_down(Vector3(2.32, 0.04, zs[3]), Vector3.BACK)
	o.cord(Vector3(X0 + 0.1, 1.44, 10.35), t2, 0.15, 0.004, null, Vector3.DOWN, Vector3.RIGHT, 0.0, [Vector3(X0 + 0.085, 0.9, 10.2), Vector3(2.12, 0.3, 9.7)])


func _c13(p: Vector3) -> void:
	## conector C13 negro enchufado en un equipo cuya cara trasera mira a -X
	var n: Node3D = P.spawn("clavija_c13", b, p, -PI * 0.5)
	var _u = n


# ------------------------------------------------------------------ C4: comedor
func _comedor() -> void:
	var n := Vector3.LEFT
	var wx := X1 - PANEL
	var cx := _wallx(X1, -1.0)
	box(Vector3(wx, 2.08, 4.7), n)
	var e3 := outlet("enchufe_doble", Vector3(wx, 1.12, 4.7), n, "E-3 C4")
	var e5 := outlet("enchufe_doble", Vector3(wx, 0.35, 6.25), n, "E-5 C4")
	var e4 := outlet("enchufe_doble", Vector3(14.95, 0.35, Z0 + PANEL), Vector3.BACK, "E-4 C4")
	o.emt([Vector3(cx, 2.03, 4.7), Vector3(cx, 1.175, 4.7)], 20, n, [true, true], "C4")
	o.emt([Vector3(cx, 2.08, 4.65), Vector3(cx, 2.08, Z0 + PANEL + EMT20), Vector3(14.95, 2.08, Z0 + PANEL + EMT20), Vector3(14.95, 0.405, Z0 + PANEL + EMT20)], 20, n, [true, true], "C4")
	o.emt([Vector3(cx, 2.08, 4.75), Vector3(cx, 2.08, 6.25), Vector3(cx, 0.405, 6.25)], 20, n, [true, true], "C4")
	# bajada en coraza desde el extremo de la escalerilla norte
	o.coraza([Vector3(14.48, 3.1, 4.06), Vector3(14.7, 3.2, 4.15), Vector3(15.35, 2.85, 4.5), Vector3(15.86, 2.35, 4.68), Vector3(cx - 0.02, 2.14, 4.7)], 20, "C4")
	# microondas y hervidor -> E-3 ; refrigerador -> E-4 (por el piso, entre el refrigerador y el muro norte);
	# dispensador -> E-5
	var a := plug_in(e3, -1)
	var c := plug_in(e3, 1)
	o.cord(Vector3(15.8, 0.98, 4.95), c, 0.06, 0.004, null, Vector3.RIGHT, Vector3.DOWN, 0.9)
	o.cord(Vector3(15.6, 0.905, 4.42), a, 0.05, 0.0035, o.M["cordon_bl"], Vector3.RIGHT, Vector3.DOWN, 0.9)
	var f := plug_in(e4, 1)
	o.cord(Vector3(15.9, 0.15, 2.62), f, 0.2, 0.0045, null, Vector3.RIGHT, Vector3.DOWN, 0.0,
			[Vector3(15.93, 0.03, 2.4), Vector3(15.5, 0.0, 2.17), Vector3(15.1, 0.0, 2.14)])
	var d := plug_in(e5, -1)
	o.cord(Vector3(15.88, 0.3, 6.12), d, 0.06, 0.004, null, Vector3.RIGHT, Vector3.DOWN)


# ------------------------------------------------------------------ C5: taller
func _taller() -> void:
	## CE-1 (centro de enchufes IEC) en el muro sur junto a la salida; tuberia aerea hasta la escalerilla z 9,6
	var wz := Z1 - 0.04
	var ce: Node3D = o.on_wall("centro_enchufes", Vector3(12.45, 1.35, wz), Vector3.FORWARD)
	level_label("CE-1  C5", Vector3(12.45, 1.6, wz - 0.135), 0.0)
	var cz := wz - EMT20
	o.emt([Vector3(12.45, 1.568, cz), Vector3(12.45, 2.05, cz), Vector3(13.12, 2.05, cz), Vector3(13.12, 3.22, cz), Vector3(13.12, 3.22, 9.68), Vector3(13.12, 3.13, 9.68)], 25, Vector3.FORWARD, [true, false], "C5")
	# cargador de lamparas: su cordon a la caja de conexion existente
	o.cord(Vector3(10.9, 0.5, Z1_in(0.12)), Vector3(10.9, 1.12, Z1_in(0.06)), 0.05, 0.005, null, Vector3.UP, Vector3.UP)
	# alargador industrial enrollado colgando del CE-1 (toma azul) hacia el banco
	var p0: Vector3 = ce.transform * Vector3(-0.075, -0.13, -0.19)
	o.cord(p0, Vector3(15.2, 0.9, 8.6), 0.6, 0.0055, o.M["cordon"], Vector3.DOWN, Vector3.UP, 0.0, [Vector3(12.9, 0.0, 11.3), Vector3(14.3, 0.0, 10.0)])
	P.spawn("clavija_ind", b, p0 + Vector3(0, 0.0, -0.01), PI)


func Z1_in(d: float) -> float:
	return Z1 - d


# ------------------------------------------------------------------ interruptor de alumbrado (C1)
func _interruptores() -> void:
	var wz := Z0 + 0.04
	o.on_wall("interruptor", Vector3(8.33, 1.25, wz), Vector3.BACK)
	box(Vector3(8.33, 2.35, wz), Vector3.BACK)
	var cz := wz + EMT20
	o.emt([Vector3(8.33, 1.31, cz), Vector3(8.33, 2.3, cz)], 20, Vector3.BACK, [true, true], "C1")
	o.coraza([Vector3(8.33, 2.41, wz + 0.03), Vector3(8.33, 2.75, wz + 0.1), Vector3(8.33, 3.28, 2.55), Vector3(8.33, 3.25, 3.3), Vector3(8.33, 3.12, 3.9)], 20, "C1")


# ------------------------------------------------------------------ luminarias: cadenas, tallos y cordones
## Sala: escalerillas a 3,08 m. Sala de control de acceso: escalerilla por el eje a 2,98 m. Vestibulo: sin
## escalerilla sobre las tortugas -> tallo rigido de EMT 16 hasta una caja en la boveda.
func _luminarias() -> void:
	for fx in b.fixtures:
		var kind: String = fx[0]
		var p: Vector3 = fx[2]
		var in_sala := p.x > X0 and p.x < X1 and p.z > Z0 and p.z < Z1
		var room: Vector4 = b.corridor.ROOM
		var in_room := p.x > room.x and p.x < room.y and p.z > room.z and p.z < room.w
		var vest: Vector4 = b.corridor.VEST
		var in_vest := p.x > vest.x and p.x < vest.y and p.z > vest.z and p.z < vest.w
		if not (in_sala or in_room or in_vest):
			continue
		var tray_y := 3.08 if in_sala else 2.98
		if kind == "luz_lineal" and (in_sala or in_room):
			for s in [-0.45, 0.45]:
				o.chain(p + Vector3(s, 0.09, 0), Vector3(p.x + s, tray_y - 0.005, p.z))
			# cordon de goma desde la caja en el larguero hasta la prensaestopa
			# (30-11 b) el cordon baja AMARRADO a la cadena derecha (antes colgaba suelto en curva)
			var top := Vector3(p.x + 0.45, tray_y - 0.01, p.z + 0.014)
			if in_sala:
				o.on_wall("caja_paso", Vector3(p.x + 0.62, tray_y + 0.03, p.z - 0.175), Vector3.FORWARD)
				_tied_cord([Vector3(p.x + 0.62, tray_y - 0.02, p.z - 0.2), Vector3(p.x + 0.56, tray_y + 0.005, p.z - 0.08), top], p, 0.45)
			else:
				o.on_wall("caja_paso", Vector3(p.x + 0.175, tray_y + 0.03, p.z + 0.3), Vector3.RIGHT)
				_tied_cord([Vector3(p.x + 0.2, tray_y - 0.02, p.z + 0.3), Vector3(p.x + 0.35, tray_y + 0.005, p.z + 0.12), top], p, 0.45)
		elif kind == "luz_tortuga":
			var top := tray_y - 0.08
			if in_vest:
				top = o.ceil_at(p.x + 0.11, p.z) - 0.065
			# (la luz queda justo bajo el tallo: sin sombra propia, si no dibuja una mancha en la boveda)
			o.emt([p + Vector3(0.11, 0.062, 0), Vector3(p.x + 0.11, top, p.z)], 16, Vector3.ZERO, [false, false], "R1" if in_vest else "C1", false)
			var cj: Node3D = o.on_wall("caja_paso", Vector3(p.x + 0.11, top + 0.065, p.z), Vector3.DOWN)
			if cj is GeometryInstance3D:
				(cj as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------ TD-2: sala de control de acceso
## TD-2 en el muro de la puerta al pasillo (tramo poniente). Lo alimenta el pasillo (ALIM) y reparte:
##   R1 alumbrado recepcion + vestibulo, R2 enchufes del puesto del guardia (E-R1), R3 control de acceso
##   (teclado, camara, luz de estado, motor de la puerta, sensor de gases y letrero LED).
func _recepcion() -> void:
	var cor = b.corridor
	var room: Vector4 = cor.ROOM
	var wz: float = room.w - 0.15 - PANEL                 # cara del revestimiento del muro de la puerta sur
	o.on_wall("tablero_energia", Vector3(8.35, 1.2, wz - 0.11), Vector3.FORWARD)
	level_label("TD-2", Vector3(8.35, 2.02, wz - 0.235), 0.0)
	var cz := wz - EMT20
	var tx: float = cor.CXc - 0.55                         # eje de la escalerilla
	var xs := [8.45, 8.35, 8.25]
	var xe := [tx - 0.07, tx, tx + 0.07]
	var yh := [2.62, 2.7, 2.78]
	var cc := ["ALIM", "R1", "R2-R3"]
	for i in 3:
		o.emt([Vector3(xs[i], 2.1, cz), Vector3(xs[i], yh[i], cz), Vector3(xe[i], yh[i], cz), Vector3(xe[i], yh[i], wz - 0.36), Vector3(xe[i], 3.0, wz - 0.36)],
				25 if i == 0 else 20, Vector3.FORWARD, [true, false], cc[i])
	# muro oriente: caja de derivacion CJ-R con tuberia aerea desde la escalerilla
	var ex: float = room.y - PANEL
	var ecx := ex - EMT20
	var bz := -38.75
	box(Vector3(ex, 2.62, bz), Vector3.LEFT)
	o.emt([Vector3(tx + 0.17, 3.02, bz), Vector3(tx + 0.3, 2.92, bz), Vector3(ecx, 2.92, bz), Vector3(ecx, 2.675, bz)], 20, Vector3.ZERO, [false, true], "R2-R3")
	# sensor de gases (z -38,2, caja de 28 cm centrada en 1,6 m)
	o.emt([Vector3(ecx, 2.62, bz + 0.05), Vector3(ecx, 2.62, -38.2), Vector3(ecx, 1.745, -38.2)], 16, Vector3.LEFT, [true, true], "R3")
	# letrero LED (caja de 1,5 m a 2,35 m) y puesto del guardia
	var ddz: float = cor.guard_ddz
	o.emt([Vector3(ecx, 2.62, bz - 0.05), Vector3(ecx, 2.62, -39.62 + ddz), Vector3(ecx, 2.465, -39.62 + ddz)], 16, Vector3.LEFT, [true, true], "R3")
	var ez := -39.2 + ddz + 0.22
	var er := outlet("enchufe_doble", Vector3(ex, 0.3, ez), Vector3.LEFT, "E-R1 R2")
	o.emt([Vector3(ecx, 2.57, bz + 0.02), Vector3(ecx, 1.4, bz + 0.02), Vector3(ecx, 1.4, ez), Vector3(ecx, 0.355, ez)], 20, Vector3.LEFT, [true, true], "R2")
	# PC y UPS bajo el escritorio del guardia (frente hacia la sala, -X)
	var pcz := -39.6 + ddz
	P.spawn("pc_torre", b, Vector3(room.y - 0.34, 0.0, pcz), PI * 0.5)
	P.spawn("ups", b, Vector3(room.y - 0.3, 0.0, pcz - 0.32), PI * 0.5)
	b._col_box(Vector3(0.44, 0.44, 0.2), Vector3(room.y - 0.34, 0.22, pcz))
	var bx: float = room.y - 0.34 + 0.2215                  # trasera de los equipos (x)
	var bxu: float = room.y - 0.3 + 0.18
	var c_l := plug_in(er, -1)
	var c_r := plug_in(er, 1)
	o.cord(Vector3(bxu + 0.002, 0.05, pcz - 0.32), c_l, 0.15, 0.0042, null, Vector3.RIGHT, Vector3.DOWN)
	_c13r(Vector3(bxu, 0.15, pcz - 0.32 + 0.035))
	_c13r(Vector3(bx, 0.08, pcz + 0.045))
	o.cord(Vector3(bxu + 0.03, 0.15, pcz - 0.285), Vector3(bx + 0.03, 0.08, pcz + 0.045), 0.15, 0.0042, null, Vector3.RIGHT, Vector3.RIGHT)
	# monitor del guardia: video y energia por el pasacables
	var grom := Vector3(room.y - 0.155, 0.745, -39.65 + ddz)
	var mb := Vector3(room.y - 0.24, 0.86, -40.55 + ddz)
	o.cord(mb, Vector3(bx + 0.001, 0.2, pcz - 0.0), 0.05, 0.0035, null, Vector3.DOWN, Vector3.RIGHT, 0.0,
			[Vector3(room.y - 0.2, 0.775, -40.5 + ddz), Vector3(room.y - 0.17, 0.775, -40.0 + ddz), grom + Vector3(0, 0.03, 0), grom + Vector3(0, -0.12, 0)])
	o.cord(mb + Vector3(0, -0.04, 0.03), Vector3(bxu + 0.03, 0.105, pcz - 0.285), 0.06, 0.004, null, Vector3.DOWN, Vector3.RIGHT, 0.0,
			[Vector3(room.y - 0.21, 0.775, -40.45 + ddz), Vector3(room.y - 0.18, 0.775, -39.95 + ddz), grom + Vector3(0.01, 0.03, 0.01), grom + Vector3(0.0, -0.15, 0.03)])
	# radio base: cordon a E-R1 derecha
	o.cord(Vector3(room.y - 0.25, 0.8, -39.55 + ddz), c_r, 0.12, 0.0035, null, Vector3.RIGHT, Vector3.DOWN, 0.0, [Vector3(room.y - 0.12, 0.77, -39.45 + ddz)])


func _c13r(p: Vector3) -> void:
	## conector C13 en un equipo cuya cara trasera mira a +X
	P.spawn("clavija_c13", b, p, PI * 0.5)


# ------------------------------------------------------------------ vestibulo: control de acceso (R3)
func _vestibulo() -> void:
	## desde la escalerilla del muro oriente, por sobre el cabezal de la puerta hermetica (tope 2,56 m), baja a
	## la izquierda del teclado (fuera del marco) y entra por arriba; caja intermedia para la luz de estado
	var cor = b.corridor
	var vest: Vector4 = cor.VEST
	var wz: float = vest.w - 0.15 - 0.03                   # cara del shotcrete del muro de la puerta
	var cz := wz - EMT20
	var tx: float = vest.y - 0.32
	var ex: float = cor.ENTRY_X
	var px := ex - 1.05                                     # teclado
	var dx := ex - 1.32                                     # bajada
	o.emt([Vector3(tx, 2.45, wz - 0.3), Vector3(tx, 2.625, wz - 0.3), Vector3(tx, 2.625, cz), Vector3(dx, 2.625, cz), Vector3(dx, 1.62, cz), Vector3(px, 1.62, cz), Vector3(px, 1.53, cz)],
			20, Vector3.FORWARD, [false, true], "R3")
	box(Vector3(dx, 2.05, wz), Vector3.FORWARD)
	# luz de estado -> caja ; camara -> escalerilla
	o.cord(Vector3(ex - 0.85, 2.24, wz - 0.04), Vector3(dx + 0.03, 2.03, wz - 0.06), 0.04, 0.0028, null, Vector3.DOWN, Vector3.LEFT)
	o.cord(Vector3(ex + 2.25, 2.47, wz - 0.2), Vector3(tx + 0.02, 2.47, wz - 0.25), 0.05, 0.003, null, Vector3.UP, Vector3.DOWN)


# ------------------------------------------------------------------ pasillo de acceso
## Alumbrado por la clave en mensajero de acero (cable de alumbrado amarrado); subestacion S-2: ramal de
## escalerilla en el nicho, cables de media tension a los aisladores y tres alimentadores en EMT 40 desde el
## tablero de la S/E; sensor de gases, CE-2 de servicio, telefono y bocina en coraza por la boveda; equipos
## autonomos de emergencia bajo la escalerilla.
func _pasillo() -> void:
	var cor = b.corridor
	var cx: float = cor.CXc
	var zn: float = cor.ZN
	var zs: float = cor.ZS
	var xa: float = cor.XA
	var xb: float = cor.XB
	var niche: Vector4 = cor.NICHE
	var dz: float = cor.DAMAGE_Z
	var galv: Material = P.mats["M_galv"]
	# --- mensajero: pernos de ojo en la clave cada 3 m, varilla de 0,3 m, cable de acero con comba de 2 cm
	var my := 3.15
	var anchors := []
	var z := zn + 1.0
	while z < zs - 1.0:
		if absf(z - dz) > 1.2:                        # en el tramo danado se arranco un anclaje: comba larga
			anchors.append(z)
		z += 3.0
	for az in anchors:
		var top: float = cor._crown_y(cx) - 0.02
		o.tube([Vector3(cx, top, az), Vector3(cx, my + 0.01, az)], 0.006, galv, 6, false)
		o.tube([Vector3(cx - 0.02, top - 0.005, az), Vector3(cx + 0.02, top - 0.005, az)], 0.012, galv, 6, true)
	var mpts := []
	var lpts := []
	for i in anchors.size() - 1:
		var a0: float = anchors[i]
		var a1: float = anchors[i + 1]
		var sag := 0.02 + 0.06 * float(a1 - a0 > 4.0)
		for k in 8:
			var f := float(k) / 8.0
			var zz := lerpf(a0, a1, f)
			var yy := my - sag * 4.0 * f * (1.0 - f)
			mpts.append(Vector3(cx, yy, zz))
			lpts.append(Vector3(cx + 0.014, yy - 0.012, zz))
	mpts.append(Vector3(cx, my, anchors[-1]))
	lpts.append(Vector3(cx + 0.014, my - 0.012, anchors[-1]))
	o.tube(mpts, 0.004, galv, 6, true)
	o.tube(lpts, 0.0065, o.M["cordon"], 8, true)
	# amarras plasticas del cable al mensajero
	for k in range(0, lpts.size(), 2):
		var q: Vector3 = lpts[k]
		o.tube([q + Vector3(-0.012, 0.018, 0), q + Vector3(0.006, -0.01, 0)], 0.0022, P.mats["M_rubber"], 4, true)
	o.built.append({"tipo": "mensajero", "circ": "R1", "pts": o._plain([Vector3(cx, my, anchors[0]), Vector3(cx, my, anchors[-1])])})
	# --- luminarias: dos cadenas en V al mensajero y cordon a la prensaestopa
	var ly: float = cor.LUM_Y
	for lz in cor.lum_z:
		var mz: float = lz
		var m_y := _messenger_y(mpts, mz)
		if absf(lz - dz) < 2.6:
			# la del tramo danado: una sola cadena (la otra quedo colgando)
			o.chain(Vector3(cx + 0.45, ly + 0.09, lz), Vector3(cx + 0.02, m_y - 0.004, lz))
			o.chain(Vector3(cx - 0.45, ly + 0.09 - 0.38, lz), Vector3(cx - 0.45, ly - 0.15, lz))
			o.cord(Vector3(cx + 0.015, m_y - 0.02, lz + 0.3), Vector3(cx + 0.38, ly - 0.08, lz), 0.25, 0.0045)
			continue
		for sx in [-0.45, 0.45]:
			o.chain(Vector3(cx + sx, ly + 0.09, lz), Vector3(cx + sx * 0.35, m_y - 0.004, lz))
		# cordon: sale del cable de alumbrado junto al mensajero y baja amarrado a la cadena derecha
		_tied_cord([Vector3(cx + 0.015, m_y - 0.02, lz + 0.18), Vector3(cx + 0.1, m_y - 0.03, lz + 0.06), Vector3(cx + 0.45 * 0.35, m_y - 0.01, lz + 0.014)],
				Vector3(cx, ly, lz), 0.45)
	# --- subestacion S-2: ramal de escalerilla en el nicho (y 2,72, eje z -24,75) colgado del cielo del nicho
	var sz := -24.75
	var sy := 2.72
	for xx in [12.15, 13.15]:
		b._batch("escalerilla", Transform3D(Basis.IDENTITY, Vector3(xx, sy, sz)))
		b.tray_hanger(Vector3(xx, sy, sz), PI * 0.5)
	# cables de media tension: de los aisladores (techo del transformador) al ramal
	var mt: StandardMaterial3D = P.textured("rubber", Color(0.32, 0.06, 0.05), 0.5, 0.0, 3.0)
	for k in 3:
		var iz := -25.7 + (k - 1) * 0.35
		var p0 := Vector3(13.1, 1.82, iz)
		o.cord(p0, Vector3(13.25 - k * 0.07, sy + 0.04, sz - 0.06 + k * 0.06), 0.06, 0.016, mt, Vector3.UP, Vector3.DOWN, 0.0,
				[Vector3(13.1, 2.25, iz + 0.05), Vector3(13.2 - k * 0.04, 2.6, lerpf(iz, sz, 0.7))])
		o.tube([Vector3(13.1, 1.8, iz), Vector3(13.1, 1.86, iz)], 0.022, P.mats["M_steel_dark"], 10, true)    # terminal
	# y bajan del ramal a la escalerilla del pasillo
	var tx: float = xb - 0.32
	for k in 3:
		var kz := sz - 0.08 + k * 0.08
		o.cord(Vector3(11.7, sy + 0.035, kz), Vector3(tx + 0.02 * k, 2.6, kz - 0.4), 0.04, 0.016 if k < 2 else 0.0175, mt if k < 2 else o.M["cordon"], Vector3.LEFT, Vector3.BACK * -1.0)
	# alimentadores TD-1, TD-2 y -640 desde el tablero de la S/E (EMT 40) al ramal
	var tpx: float = niche.y - 0.08
	var tzs := [niche.w - 1.13, niche.w - 0.95, niche.w - 0.77]
	var names := ["ALIM TD-1", "ALIM TD-2", "ALIM -640"]
	for i in 3:
		var tz: float = tzs[i]
		var yh := 2.48 + 0.06 * i
		var xe := 12.4 + 0.12 * i
		o.emt([Vector3(tpx, 2.1, tz), Vector3(tpx, yh, tz), Vector3(xe, yh, tz), Vector3(xe, yh, sz + 0.08 - 0.08 * i), Vector3(xe, sy + 0.02, sz + 0.08 - 0.08 * i)],
				40, Vector3.ZERO, [true, false], names[i])
	# CE-2 de servicio en el muro sur del nicho
	var cwz: float = niche.z + 0.04
	o.on_wall("centro_enchufes", Vector3(12.9, 1.35, cwz), Vector3.BACK)
	level_label("CE-2  S/E", Vector3(12.9, 1.6, cwz + 0.135), PI)
	o.emt([Vector3(12.9, 1.568, cwz + EMT20), Vector3(12.9, 2.5, cwz + EMT20), Vector3(12.9, 2.5, sz - 0.1), Vector3(12.9, sy + 0.02, sz - 0.1)], 25, Vector3.BACK, [true, false], "S/E")
	# --- sensor de gases del primer tramo (muro oriente z -31,2) desde la escalerilla
	var ex := xb - 0.045
	o.emt([Vector3(tx + 0.1, 2.62, -31.2), Vector3(ex, 2.62, -31.2), Vector3(ex, 1.775, -31.2)], 16, Vector3.LEFT, [false, true], "R3")
	# --- equipos autonomos de emergencia bajo la escalerilla (muro oriente), con su bajada corta
	for ez in [-34.2, -20.5, -6.5]:
		var em: Node3D = o.on_wall("luz_emergencia", Vector3(xb - 0.03, 2.2, ez), Vector3.LEFT)
		var _u = em
		o.emt([Vector3(tx + 0.1, 2.6, ez + 0.1), Vector3(ex, 2.6, ez + 0.1), Vector3(ex, 2.29, ez + 0.1)], 16, Vector3.LEFT, [false, true], "R1")
	# --- telefono y bocina (muro poniente): coraza amarrada a la boveda hasta el mensajero
	var wx := xa + 0.04
	o.emt([Vector3(wx, 1.67, -26.6), Vector3(wx, 2.42, -26.6)], 20, Vector3.RIGHT, [true, true], "COM")
	o.on_wall("caja_paso", Vector3(xa + 0.03, 2.47, -26.6), Vector3.RIGHT)
	for item in [[Vector3(xa + 0.08, 2.53, -26.6), -26.6], [Vector3(xa + 0.24, 2.85, -23.9), -23.9]]:
		var st: Vector3 = item[0]
		var zz2: float = item[1]
		var vp := [st]
		for k in range(1, 7):
			var xx2 := lerpf(st.x + 0.05, cx - 0.05, float(k) / 6.0)
			vp.append(Vector3(xx2, cor._crown_y(xx2) - 0.035, zz2))
		vp.append(Vector3(cx, my - 0.01, zz2))
		o.coraza(vp, 16, "COM")


func _messenger_y(pts: Array, z: float) -> float:
	var best := 3.15
	var bd := 1e9
	for q: Vector3 in pts:
		if absf(q.z - z) < bd:
			bd = absf(q.z - z)
			best = q.y
	return best


## cordon de goma que baja junto a una cadena (de su punto de arriba al ojo de la luminaria), con amarras
## cada ~12 cm, y entra a la prensaestopa del extremo. head = tramo antes de la cadena; p = luminaria.
func _tied_cord(head: Array, p: Vector3, sx: float) -> void:
	var a: Vector3 = head[-1]
	var eye := p + Vector3(sx, 0.09, 0.014)
	var pts := head.duplicate()
	var n := maxi(2, int(a.distance_to(eye) / 0.12))
	for k in range(1, n + 1):
		var q := a.lerp(eye, float(k) / n)
		pts.append(q)
		if k < n:
			o.tube([q + Vector3(0, 0.004, -0.02), q + Vector3(0, -0.004, 0.006)], 0.002, P.mats["M_rubber"], 4, true, false)
	pts.append(p + Vector3(0.53, 0.115, 0.01))
	pts.append(p + Vector3(0.575, 0.1, 0))
	o.tube(o._smooth(pts, 3), 0.0045, o.M["cordon"], 6, true, false)
