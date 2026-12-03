extends Node3D
## Controlador del juego: prologo, instalaciones con robots y tutorial, descenso y nivel -640.
## WASD mover, Shift correr, E interactuar, TAB mochila, F lampara del casco, M mapa GPS, R reiniciar.

const Sfx = preload("res://game/sfx.gd")
const ITEMS := {
	"carcasa": {"n": "Carcasa de analizador", "d": "Cuerpo del analizador portátil. Sin energía no sirve: combínala con una celda.", "c": Color(0.45, 0.5, 0.55), "k": "pieza"},
	"celda": {"n": "Celda de energía", "d": "Batería industrial. Alimenta herramientas.", "c": Color(0.9, 0.75, 0.15), "k": "pieza"},
	"analizador": {"n": "Analizador portátil", "d": "Mide oxígeno y gases de la galería. Queda activo en la esquina de la pantalla.", "c": Color(0.3, 0.85, 0.9), "k": "tool"},
	"barra": {"n": "Barra de cereal", "d": "Ración de faena. Quita el hambre.", "c": Color(0.7, 0.2, 0.2), "k": "food", "gain": 0.4, "use": "Te comiste la barra de cereal."},
	"agua": {"n": "Botella de agua", "d": "Medio litro. Quita la sed.", "c": Color(0.4, 0.6, 0.9), "k": "drink", "gain": 0.45, "use": "Bebiste agua."},
	# (25-11) comida y bebida que la cuadrilla dejo en casilleros, cajones, el refrigerador y el meson
	"duraznos": {"n": "Duraznos en conserva", "d": "Lata de 590 g con abre fácil. Mitades en almíbar: quitan el hambre y un poco la sed.", "c": Color(0.85, 0.55, 0.25), "k": "food", "gain": 0.5, "sed": 0.15, "use": "Abriste la lata y te comiste los duraznos con almíbar y todo."},
	"jugo": {"n": "Jugo en caja", "d": "Néctar de durazno de 200 ml, con su bombilla pegada atrás.", "c": Color(0.9, 0.6, 0.3), "k": "drink", "gain": 0.3, "food": 0.08, "use": "Te tomaste el jugo con la bombilla hasta que sonó vacío."},
	"bebida": {"n": "Lata de bebida", "d": "Bebida cola de 350 ml. Está tibia.", "c": Color(0.6, 0.12, 0.12), "k": "drink", "gain": 0.35, "food": 0.05, "use": "Abriste la lata. La bebida está tibia y con poco gas, pero pasa."},
	"galletas": {"n": "Galletas de agua", "d": "Un paquete de cuatro tacos. Secas: llenan algo y dan sed.", "c": Color(0.85, 0.75, 0.5), "k": "food", "gain": 0.3, "use": "Te comiste un taco de galletas de agua. Te quedó la boca seca."},
	"chocolate": {"n": "Chocolate de leche", "d": "Barra de 100 g. Un poco blanda por el calor de la mina.", "c": Color(0.4, 0.2, 0.15), "k": "food", "gain": 0.25, "use": "Te comiste el chocolate a pedazos."},
	"mani": {"n": "Maní salado", "d": "Bolsita de 45 g de maní tostado y salado.", "c": Color(0.75, 0.55, 0.3), "k": "food", "gain": 0.2, "use": "Te comiste el maní. Quedaste con sed."},
	"pan": {"n": "Pan amasado", "d": "Pan amasado del casino, guardado para el turno C. Es el pan que Galen pidió guardar.", "c": Color(0.8, 0.62, 0.38), "k": "food", "gain": 0.45, "use": "Te comiste el pan amasado. Ya estaba un poco duro."},
	"porotos": {"n": "Porotos en conserva", "d": "Lata de 425 g de porotos granados con salsa de tomate. Fríos, pero llenan.", "c": Color(0.6, 0.2, 0.12), "k": "food", "gain": 0.55, "use": "Abriste la lata y te comiste los porotos fríos."},
	"sardinas": {"n": "Sardinas en lata", "d": "Lata plana de sardinas en salsa de tomate, con llave para abrir.", "c": Color(0.75, 0.2, 0.2), "k": "food", "gain": 0.4, "use": "Abriste la lata de sardinas con la llave y te las comiste."},
	"leche": {"n": "Leche larga vida", "d": "Caja de 1 litro de leche entera. No necesita frío mientras esté cerrada.", "c": Color(0.85, 0.88, 0.95), "k": "drink", "gain": 0.4, "food": 0.15, "use": "Te tomaste la leche directo de la caja."},
	"manzana": {"n": "Manzana", "d": "Una manzana roja, un poco machucada.", "c": Color(0.75, 0.12, 0.1), "k": "food", "gain": 0.2, "sed": 0.08, "use": "Te comiste la manzana."},
	"platano": {"n": "Plátano", "d": "Un plátano ya con pintas negras.", "c": Color(0.9, 0.8, 0.3), "k": "food", "gain": 0.25, "use": "Te comiste el plátano."},
	"medialuna": {"n": "Medialuna", "d": "Medialuna del casino, aplastada en una bolsa.", "c": Color(0.8, 0.55, 0.25), "k": "food", "gain": 0.3, "use": "Te comiste la medialuna. Se deshizo en migas."},
	"pila": {"n": "Pila", "d": "Pila común. Con un fusible se arma una celda de energía.", "c": Color(0.75, 0.75, 0.3), "k": "pieza"},
	"fusible": {"n": "Fusible", "d": "Fusible cerámico de tablero.", "c": Color(0.85, 0.85, 0.8), "k": "pieza"},
	"tarjeta_litvak": {"n": "Tarjeta de Litvak", "d": "Tarjeta de acceso de Á. Litvak, el eléctrico del turno. Abre su candado electrónico de bloqueo.", "c": Color(0.2, 0.4, 0.7), "k": "key"},
	"fusible_quemado": {"n": "Fusible quemado", "d": "Cartucho cerámico de fusible, reventado, del casillero de Litvak. El cuerpo sirve; le falta el hilo. Combínalo con alambre de cobre fino.", "c": Color(0.4, 0.37, 0.33), "k": "pieza"},
	"alambre_cobre": {"n": "Alambre de cobre fino", "d": "Carrete de alambre de cobre de 0,3 mm. Con un cartucho de fusible vacío se rebobina un fusible.", "c": Color(0.85, 0.5, 0.25), "k": "pieza"},
	"cable": {"n": "Cable", "d": "Un par de metros de cable de cobre.", "c": Color(0.8, 0.45, 0.2), "k": "pieza"},
	"cinta": {"n": "Cinta aislante", "d": "Rollo de cinta negra.", "c": Color(0.12, 0.12, 0.14), "k": "pieza"},
	"empalme": {"n": "Puente eléctrico", "d": "Trozo de cable con las puntas peladas y cinta aislante: sirve de puente entre dos bornes de un tablero.", "c": Color(0.6, 0.35, 0.6), "k": "pieza"},
	"chatarra": {"n": "Chatarra", "d": "Restos de metal oxidado.", "c": Color(0.4, 0.25, 0.15), "k": "pieza"},
	"bengala": {"n": "Bengala", "d": "Bengala de emergencia. Todavía no tiene uso.", "c": Color(0.95, 0.3, 0.1), "k": "pieza"},
	"picota": {"n": "Picota", "d": "Picota nueva de la cuadrilla: mango de fibra y cabeza forjada. [Q] sacarla o guardarla, [Clic] golpear.", "c": Color(0.85, 0.65, 0.1), "k": "belt"},
	"dinamita": {"n": "Dinamita", "d": "Tres cartuchos atados con su mecha. Sirve para abrir un derrumbe. Se enciende con fuego.", "c": Color(0.75, 0.15, 0.1), "k": "key"},
	"mechero": {"n": "Mechero", "d": "Encendedor de bencina, todavia con carga.", "c": Color(0.7, 0.7, 0.72), "k": "tool"},
	"cizalla": {"n": "Cizalla", "d": "Napoleón de 24 pulgadas del taller. Corta cadenas, alambre y malla.", "c": Color(0.75, 0.2, 0.15), "k": "belt"},
	"gps": {"n": "GPS minero", "d": "Posicionador de interior con el plano del nivel. Ábrelo con M.", "c": Color(0.2, 0.8, 0.9), "k": "key"},
}
const POCKETS := ["Provisiones", "Herramientas", "Objetos clave"]
const Jaula = preload("res://game/jaula.gd")
# terminal de control de la estacion: entradas cortas de lore (categoria, titulo, cuerpo)
const TERM_CATS := ["INBOX", "REPORTES", "MAPAS", "INCIDENTES", "PERSONAL"]
const TERM_DOCS := [
	["INBOX", "AVISO DE EMERGENCIA · JEFE DE MINA", "De: Control de acceso (CENTINELA S-1)
Para: Jefe de mina

A las 03:12 se registró un retumbo en el nivel -640, dos minutos
después de la tronadura de la galería 7. Desde esa hora no hay
contacto con el turno C (seis personas y el perforador PERFO-2).

A las 03:16 avisé a la Asociación de Seguridad y al personal de
emergencia. Usted es el primero en llegar, así que la inspección
inicial queda a su cargo y los robots de faena quedan a su disposición."],
	["INBOX", "AUTORIZACIÓN · RECONOCIMIENTO INICIAL -640", "De: Gerencia de Operaciones, turno de llamada
Para: Jefe de mina
Copia: Asociación de Seguridad

Se autoriza un reconocimiento inicial limitado del nivel -640 mientras
llega la brigada de rescate, que viene desde la ciudad (90 minutos).

Alcance: bajar en la jaula 1, recorrer el nivel sin entrar a la galería 7
ni a las frentes, reponer la comunicación con superficie y esperar a la
brigada en la estación del pique.

Usted es el primero porque vive en el campamento, a cinco minutos del
pique. Lleve autorrescatador y analizador de gases."],
	["INBOX", "RE: INCIDENTE -640 · ING. E. CINABAR", "De: Elías Cinabar, Berilios-Z, Gerencia de Proyectos
Para: Jefe de mina

Me informaron del incidente. Antes de cualquier comunicado necesito
que me confirme el estado de las muestras G7-11 a G7-13, que están
en la caja sellada BRL-Z del container de geología.

Hasta nuevo aviso no entregue información sobre la galería 7 a
personal ajeno a la compañía, incluida la Asociación de Seguridad.
Le agradezco la discreción, y cualquier novedad me la manda a mí."],
	["REPORTES", "HALLAZGO NO DOCUMENTADO", "Reporte preliminar de Ingeniería de Minas

Después de la tronadura de las 03:10 la cámara 3 alcanzó a grabar una
cavidad detrás de la frente G7, con marcos de madera muy antiguos,
rieles angostos y herramientas de mano.

Esas labores no figuran en los planos de la compañía ni en el
catastro minero, y por ahora no sabemos quién las hizo."],
	["REPORTES", "NOTA DE LA GEÓLOGA (S. OPALINSKI)", "Las muestras G7-11, G7-12 y G7-13 no son de la veta de cobre, son
berilo rojo, y no se parece a ningún berilo que haya visto antes.

Los canales del cristal están llenos de algo que no pude identificar
y el testigo G7-13 sigue tibio dos días después de sacarlo.

Se lo conté a Cinabar y me pidió que no lo pusiera en el informe
oficial, así que lo dejo anotado acá."],
	["REPORTES", "PROGRAMA BRL-Z · CONFIDENCIAL", "Berilios-Z · Resumen trimestral

Producción acumulada de BRL-Z en Santa Bárbara: 41,2 kg.
La galería 7 tiene la ley más alta que ha registrado la compañía.
Todo lo extraído viene de vetillas de la periferia; el cuerpo masivo
detrás de la frente sigue sin intervenir.

Meta del trimestre: llegar a la cavidad que marcó el sondaje G7-13.
En los informes al Estado la producción se declara como cobre."],
	["REPORTES", "GUÍA DE DESPACHO · OCTUBRE 2071", "Berilios-Z · Santa Bárbara · Declaración mensual al Estado

Concentrado de cobre despachado en octubre: 412 t.
Origen declarado: nivel -640, galería 7.

Parte diario de la galería 7, octubre: 3 tronaduras, 0 t de marina a
planta. Avance para muestreo.

Con lápiz, en el margen: «¿412 t de dónde?». Debajo, otra letra:
«Se cuadra con el -580. No es tema tuyo. E.C.»"],
	["MAPAS", "PLANO OFICIAL · NIVEL -640", "Estación del pique, galería de transporte y cruce 4.
Taller de mantención, comedor y gruta de Santa Bárbara.
Subestación eléctrica, ventilador principal y sumidero.
Cámara refugio, container de geología y polvorín.
Galería 7 hasta la frente (tronadura de las 03:10).

Al poniente de la galería 7 el plano no registra ninguna labor."],
	["INCIDENTES", "REGISTRO 03:10 – 03:31", "03:10  Tronadura en la frente G7, sin novedad.
03:11  Cámara 3: polvo, y marcos de madera detrás de la frente.
03:12  Radio -640: «...¿escucharon eso?...» y se corta.
03:12  Telemetría del -640 sin datos.
03:14  Alarma de ventilación en el ramal G7, silenciada desde superficie.
03:16  Aviso a la Asociación de Seguridad.
03:19  La cámara refugio del -640 marca puerta cerrada desde adentro.
       Nadie contesta el intercomunicador.
03:31  Llega el jefe de mina."],
	["PERSONAL", "TURNO C · NÓMINA", "R. Galen (supervisor) · S. Opalinski (geóloga)
J. Talbot (operador) · A. Kobel (mecánico)
T. Paz (ayudante, primer mes) · Á. Litvak (eléctrica)

Fichas en el tablero: 6 en INTERIOR MINA.
La ficha 13 no corresponde a ningún trabajador activo."],
]
const POCKET_OF := {"food": 0, "drink": 0, "tool": 1, "pieza": 1, "key": 2, "belt": 3}   # belt = amarrado al costado de la mochila
const RECIPES := [["carcasa", "celda", "analizador"], ["cable", "cinta", "empalme"], ["pila", "fusible", "celda"], ["fusible_quemado", "alambre_cobre", "fusible"]]
const INTRO := [
	"AÑO 2071
YACIMIENTO SANTA BÁRBARA · OPERADO POR BERILIOS-Z",
	"El turno C trabajaba en la galería 7 del nivel -640,
siguiendo una veta que en los papeles era de cobre.",
	"Antes de cada tronadura se revisa la roca con georradar y sondajes,
y esa noche ningún instrumento mostró nada fuera de lo normal.",
	"A las 03:10 se disparó la tronadura en la frente de la galería 7.",
	"A las 03:12 se cortaron al mismo tiempo la radio,
la telemetría y las cámaras de todo el nivel.",
	"En la última imagen de la cámara 3 se ve polvo
y, detrás de la frente, unos marcos de madera
que no aparecen en ningún plano de la empresa.",
	"El jefe de mina llega a las 03:31, antes que nadie.",
]

var level
var player
var ui
var env: Environment
var cam_attr: CameraAttributesPractical
var args: PackedStringArray
var auto := false
var mode := "intro"            # intro | play
var vr = null                  # jugador VR (game/vr.gd) cuando el juego corre en el Meta Quest
var kp_sel := 0                # tecla marcada en el panel de clave (mandos VR o flechas)
var kp_cursor := false         # se dibuja el marco de la tecla marcada
var ui_mode := ""              # "" | dialog | inv | map | search
var inventory := {}
var inv_ids: Array = []
var inv_sel := 0
var pocket := 0
var inv_mark := ""
var has_pack := false
var has_helmet := false
var has_gps := false
var briefed := false
var gstep := -10               # -10 vestibulo (panel de acceso), 0 sala del guardia, 1 tomar mochila, 2 abrir mochila, 3 tomar casco,
                               # 4 lampara, 5 hablar con el guardia, -3 el guardia se corre, 6 pasar agachado, 7 hacia la estacion
var kp_state := ""             # teclado de acceso: scan, code, ok, bad
var kp_code := ""
var kp_t := 0.0
var kp_key := ""
var kp_key_t := 0.0
var mula_told := false   # MULA-7 ya conto lo de PERFO-2 (no lo repite al terminar las cajas ni en charlas siguientes)
var tut := 0                   # 0 sin empezar, 1 mochila, 2 casco, 3 piezas, 4 crafteado, 5 listo
var pending := ""              # dialogo automatico pendiente del tutorial
var in_mine := false
var explored := {}
var hunger := 0.8
var thirst := 0.75
var time := 0.0
var dlg_lines: Array = []
var dlg_i := 0
var dlg_done: Callable
var dlg_robot = null
var search_t := 0.0
var search_node: Node = null
var intro_t := 0.0
var intro_cam: Camera3D
var vr_slice := false             # (03-12) VR por etapas: solo la sala y el pasillo (sin el -640 todavia)
var streams := {}
var rev: AudioEffectReverb
var dl: AudioEffectDelay
var echo := 0.1
var hard_k := 0.5               # 0 = muro de shotcrete (eco apagado), 1 = roca desnuda / agua (eco brillante)
var music: AudioStreamPlayer
var outline: ShaderMaterial
const OUTLINE_LAYER := 20          # capa visual de los objetos enfocados (solo la ve la camara de la mascara)
var mask_vp: SubViewport
var mask_cam: Camera3D
var outline_rect: ColorRect
var focus_count := 0
var tick := 0.0
var rip := PackedVector4Array()
var rip_i := 0
var wake_t := 0.0
var prints: Array = []
var foot := 1.0
var mud_left := 0
var splash: GPUParticles3D
var print_mesh: PlaneMesh
var vol_music := 0.8
var vol_sfx := 0.9
var fullscreen := false
var menu_sel := 0
var objective := ""
var term_cat := 0
var term_sel := 0
var term_open := -1
var view_pitch := 0.0
var wade_player: AudioStreamPlayer
var depth := 0.0                 # profundidad del agua en los pies del jugador (suavizada)
var pack: Node3D                 # mochila 3D en las manos
var pack_t := 0.0
var pack_open := false
var pack_pitch := 0.0
var pack_flaps := {}
var item3d: Node3D
var item3d_id := ""
var pitch_tw: Tween


func _ready() -> void:
	args = OS.get_cmdline_user_args()
	DisplayServer.window_set_title("Beriloz")
	auto = "--autotest" in args
	# la interfaz se disena en 854x480 y se escala nitida; el 3D se dibuja a la resolucion real de la ventana
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	get_window().content_scale_size = Vector2i(854, 480)
	_setup_render_quality()
	# (24-11) paleta "no tan naranja": toda luz que entra a la escena pasa por Paleta.light (blanco LED en vez
	# de ambar). Se hace al final del cuadro, cuando el codigo que la creo ya le puso su color.
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Light3D:
			_cool_light.call_deferred(n))
	_make_audio()
	_make_env()
	var oxr0 := XRServer.find_interface("OpenXR")
	vr_slice = ((oxr0 != null and oxr0.is_initialized()) and not auto) or "--vrsala" in args
	var t_build := Time.get_ticks_msec()
	level = load("res://game/level.gd").new()
	add_child(level)
	level.build(self)
	print("TIEMPO nivel construido en %d ms (desde el arranque del motor: %d ms)" % [Time.get_ticks_msec() - t_build, Time.get_ticks_msec()])
	_mount_signs_later()
	_optimize_later()
	outline = ShaderMaterial.new()
	outline.shader = load("res://game/outline.gdshader")
	player = load("res://game/player.gd").new()
	player.world = self
	add_child(player)
	if auto:
		player.global_position = Vector3(9.0, 0.1, 11.0)   # las pruebas antiguas parten en la sala
		player.yaw = 0.0
	else:
		player.global_position = level.base.corridor.START  # en el vestibulo sellado, mirando la puerta hermetica
		player.yaw = PI
	_make_splash()
	_make_pack()
	# (18-11) sin polvo pegado al jugador: frente a la camara se veia como bolas blancas flotando (pedido)
	ui = load("res://game/ui.gd").new()
	add_child(ui)
	ui.setup(self)
	_make_outline_pass()
	_make_z2_ui()
	# (01-12) Meta Quest 3: con el casco puesto (o -- --vr en las pruebas) se arma el jugador VR (game/vr.gd)
	var oxr := XRServer.find_interface("OpenXR")
	if (oxr != null and oxr.is_initialized()) or "--vr" in args:
		vr = load("res://game/vr.gd").new()
		add_child(vr)
		vr.setup(self)
	intro_cam = Camera3D.new()
	intro_cam.fov = 62
	add_child(intro_cam)
	var il := SpotLight3D.new()              # lampara de casco de quien registra la escena
	il.light_color = Color(1.0, 0.9, 0.75)
	il.light_energy = 3.5
	il.spot_range = 18.0
	il.spot_angle = 40.0
	il.shadow_enabled = true
	intro_cam.add_child(il)
	if auto:
		_autotest()
	elif "--skipintro" in args:
		_start_play()
		if "--mousetest" in args:
			_mouse_test()
	else:
		# al abrir el juego: la presentacion de BEMOL (el estudio) y despues el menu
		var sp = load("res://game/splash_bemol.gd").new()
		ui.add_child(sp)
		await sp.run()
		_start_menu()            # (01-12 noche) tambien en VR: el menu se juega dentro de la galeria


# ------------------------------------------------------------------ AUDIO
func _make_audio() -> void:
	if AudioServer.get_bus_index("Cueva") < 0:
		for bn in ["Musica", "SFX"]:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bn)
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Cueva")
		AudioServer.set_bus_send(i, "SFX")
		AudioServer.add_bus_effect(i, AudioEffectReverb.new())
		AudioServer.add_bus_effect(i, AudioEffectDelay.new())
	var bi := AudioServer.get_bus_index("Cueva")
	rev = AudioServer.get_bus_effect(bi, 0)
	dl = AudioServer.get_bus_effect(bi, 1)
	rev.damping = 0.7
	rev.spread = 1.0
	rev.dry = 0.9
	rev.predelay_msec = 50.0
	dl.tap1_delay_ms = 270.0
	dl.tap2_delay_ms = 560.0
	dl.feedback_active = false            # sin repeticiones encadenadas: eran molestas
	dl.feedback_delay_ms = 330.0
	for n in ["prologo", "zona1", "gps", "notif", "nuevo_objeto", "inv_move", "craft_ok", "volver"]:
		streams[n] = load("res://audio/%s.mp3" % n)
	streams["zona1"].loop = true
	for n in ["puerta", "mochila_abre", "mochila_baja", "temblor"]:
		streams[n] = load("res://audio/%s.mp3" % n)
	for n in ["casillero_abre", "casillero_cierra", "cajon", "cajon_cierra", "taza", "papel", "servo", "monitor", "micro_bip",
			"comer", "beber", "interruptor", "cierre", "rebuscar"]:
		streams[n] = load("res://audio/%s.wav" % n)
	var wade: AudioStreamWAV = load("res://audio/vadeo_torso.wav")
	wade.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wade.loop_end = int(wade.get_length() * wade.mix_rate)
	wade_player = AudioStreamPlayer.new()
	wade_player.stream = wade
	wade_player.bus = "Cueva"
	wade_player.volume_db = -60.0
	add_child(wade_player)
	for pair in [["rock", 6], ["conc", 4], ["mud", 8], ["water", 4], ["slab", 8], ["slabrun", 8], ["ankle", 4]]:
		var arr := []
		for i in pair[1]:
			arr.append(load("res://audio/step_%s_%d.wav" % [pair[0], i]))
		streams["step_" + pair[0]] = arr
	# robots (sonidos del usuario recortados en make_assets.make_robot_sfx)
	for pair in [["robot_paso", 10], ["robot_manip", 6]]:
		var arr2 := []
		for i in pair[1]:
			arr2.append(load("res://audio/%s_%d.wav" % [pair[0], i]))
		streams[pair[0]] = arr2
	streams["robot_motor"] = load("res://audio/robot_motor.wav")
	var ch := []
	for i in 4:
		ch.append(load("res://audio/chispa_%d.wav" % i))
	streams["chispa"] = ch
	_make_z2_audio()
	streams["blip"] = Sfx.blip()
	streams["drip"] = Sfx.drip()
	streams["click"] = Sfx.click()
	streams["door"] = Sfx.rumble()
	streams["jaula_llega"] = load("res://audio/jaula_llega.wav")
	for n in ["puerta_corredera", "cerrojo", "tecla", "escaner", "acceso_ok", "acceso_no"]:
		streams[n] = load("res://audio/%s.wav" % n)
	streams["alarma"] = load("res://audio/alarma.wav") if ResourceLoader.exists("res://audio/alarma.wav") else Sfx.alarm()
	music = AudioStreamPlayer.new()
	music.bus = "Musica"
	add_child(music)
	_load_settings()


## Sonido por nombre: si no esta precargado se busca en res://audio (wav, mp3 u ogg) y se guarda.
func _stream(name: String):
	if not streams.has(name):
		for ext in ["wav", "mp3", "ogg"]:
			var path := "res://audio/%s.%s" % [name, ext]
			if ResourceLoader.exists(path):
				streams[name] = load(path)
				break
	return streams.get(name, streams.get("click"))


func play(name: String, vol := 0.0, pitch := 1.0, bus := "SFX") -> void:
	var p := AudioStreamPlayer.new()
	var sv = _stream(name)
	p.stream = sv[randi() % sv.size()] if sv is Array else sv
	p.volume_db = vol
	p.pitch_scale = pitch
	p.bus = bus
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## (19-11) Pitido de oidos tapados: el archivo "zumbido" esta importado en bucle (sirve de ambiente), asi que
## aqui se corta solo: suena 'dur' segundos y se apaga en un fundido. Antes despues de la caida sonaba para siempre.
func _ring_once(vol: float, dur: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = streams["zumbido"]
	p.volume_db = vol
	p.bus = "SFX"
	add_child(p)
	p.play()
	var tw := p.create_tween()
	tw.tween_interval(dur * 0.4)
	tw.tween_property(p, "volume_db", -60.0, dur * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)
	return p


## Sonido con posicion en el mundo (puertas, cajones, robots...).
func play3d(name: String, pos: Vector3, vol := 0.0, pitch := 1.0, unit := 3.0) -> void:
	var p := AudioStreamPlayer3D.new()
	var sv = _stream(name)
	p.stream = sv[randi() % sv.size()] if sv is Array else sv
	p.volume_db = vol
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.unit_size = unit
	p.max_distance = 25.0 * unit / 3.0
	p.bus = "Cueva"
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func give_loot(loot: Array) -> void:
	if not has_pack:
		ui.toast("No tienes donde guardarlo todavía.", 3.0)
		return
	var names := []
	for id in loot:
		give(String(id))
		names.append(String(ITEMS[id]["n"]))
	if not names.is_empty():
		play("notif", -4.0)
		ui.toast("Encontraste: " + ", ".join(names), 4.0)


func blip(pitch: float) -> void:
	play("blip", -9.0, pitch * randf_range(0.93, 1.08))


func in_water() -> bool:
	return depth > 0.05


## Banda de profundidad: 0 seco, 1 tobillo, 2 rodilla, 3 torso (con histeresis por umbrales).
var depth_band := 0
func _update_depth(d: float) -> void:
	var raw: float = level.water_depth(player.global_position)
	depth = lerpf(depth, raw, clampf(d * 4.0, 0.0, 1.0))
	var up := [0.05, 0.28, 0.72]
	var down := [0.03, 0.22, 0.62]
	while depth_band < 3 and depth > up[depth_band]:
		depth_band += 1
	while depth_band > 0 and depth < down[depth_band - 1]:
		depth_band -= 1


## Multiplicador de velocidad por profundidad (lo usa player.gd); cambia suave, no de golpe.
func water_speed() -> float:
	return [1.0, 0.88, 0.66, 0.42][depth_band]


func _ripple(pos: Vector3, strength: float) -> void:
	rip[rip_i] = Vector4(pos.x, pos.z, time, strength)
	rip_i = (rip_i + 1) % 8


func _bootprint(alpha: float) -> void:
	# huella de bota apoyada en el piso: alterna pie izquierdo y derecho y apunta hacia donde caminas
	foot = -foot
	var right: Vector3 = player.global_transform.basis.x
	var pos: Vector3 = player.global_position + right * (0.11 * foot)
	var mi := MeshInstance3D.new()
	mi.mesh = print_mesh
	mi.transparency = 1.0 - alpha
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(pos.x, level.floor_y(pos.x, pos.z) + 0.025, pos.z)
	mi.rotation.y = player.yaw + randf_range(-0.1, 0.1) - 0.12 * foot
	prints.append(mi)
	if prints.size() > 120:
		(prints.pop_front() as Node).queue_free()


var steps_n := 0
var wet_left := 0
var wet_mesh: PlaneMesh


## (23-11) Huella de bota mojada sobre el hormigon (al salir de un charco): solo oscurece y brilla, sin color
## de barro. Se queda unos 20 s y se seca en 25 s, como el agua sobre el cemento.
func _wetprint(alpha: float) -> void:
	if wet_mesh == null:
		var wm: StandardMaterial3D = (print_mesh.material as StandardMaterial3D).duplicate()
		wm.albedo_color = Color(0.16, 0.17, 0.17)
		wm.roughness = 0.08
		wm.metallic_specular = 0.7
		wet_mesh = print_mesh.duplicate()
		wet_mesh.material = wm
	foot = -foot
	var right: Vector3 = player.global_transform.basis.x
	var pos: Vector3 = player.global_position + right * (0.11 * foot)
	var mi := MeshInstance3D.new()
	mi.mesh = wet_mesh
	mi.transparency = 1.0 - alpha
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var fy: float = player.global_position.y
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -1.0, 0), 1)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		fy = (hit["position"] as Vector3).y
	mi.global_position = Vector3(pos.x, fy + 0.004, pos.z)
	mi.rotation.y = player.yaw + randf_range(-0.1, 0.1) - 0.12 * foot
	var tw := mi.create_tween()
	tw.tween_interval(20.0)
	tw.tween_property(mi, "transparency", 1.0, 25.0)
	tw.tween_callback(mi.queue_free)
## (23-11) Zonas mojadas del piso de la zona 1: las mismas que pinta floor_grime.gdshader (canal azul de
## grime_mask a escala 0,05 con desfase 0,61 / 0,13; brilla sobre 0,67) mas los charcos puestos a mano.
var _wet_img: Image
var puddles: Array = []             # [Vector3 centro, radio]


func puddle_at(p: Vector3) -> bool:
	var lst: Array = puddles
	if level != null and level.base != null and "puddles" in level.base:
		lst = lst + level.base.puddles
	for pd in lst:
		if Vector2(p.x - pd[0].x, p.z - pd[0].z).length() < float(pd[1]):
			return true
	var zone1 := (p.x > 2.0 and p.x < 16.0 and p.z > 2.0 and p.z < 12.0) or (p.x > 7.8 and p.x < 12.8 and p.z > -54.0 and p.z < 2.0)
	if not zone1 or p.y > 1.0:
		return false
	if _wet_img == null:
		var t: Texture2D = load("res://textures/env/grime_mask.png")
		_wet_img = t.get_image()
		if _wet_img.is_compressed():
			_wet_img.decompress()
	# (23-11) solo suena en el centro de los charcos que se ven de verdad (oscuros y brillantes): el piso se ve
	# mojado del todo desde 0,72 en floor_grime; se exige 0,82 en el pie y 0,76 a 50 cm alrededor (13 % del piso, antes 37 %) (no en los bordes
	# humedos ni en manchas apenas oscuras)
	if _wet_at(p.x, p.z) < 0.82:
		return false
	for o in [Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)]:
		if _wet_at(p.x + o.x, p.z + o.y) < 0.76:
			return false
	return true


func _wet_at(x: float, z: float) -> float:
	var uv := Vector2(x, z) * 0.05 + Vector2(0.61, 0.13)
	uv = uv - uv.floor()
	var px := Vector2i(int(uv.x * _wet_img.get_width()) % _wet_img.get_width(), int(uv.y * _wet_img.get_height()) % _wet_img.get_height())
	return _wet_img.get_pixelv(px).b


## (23-11) Optimizacion sin cambiar el aspecto (pedido: mas FPS). Medido en la sala: casi la mitad de las
## llamadas de dibujo eran pasadas de sombra de objetos chicos (tazas, pernos, etiquetas, basura) que no
## proyectan una sombra visible. Ahora:
##  - piezas de menos de 25 cm no proyectan sombra (la oclusion ambiental ya las asienta);
##  - piezas de menos de 60 cm dejan de dibujarse a 24 m (a esa distancia ocupan 1-2 pixeles en la penumbra);
##  - calcos (decals) se apagan con la distancia; luces sin sombra se apagan a 30 m y sus sombras a 16 m.
func _optimize_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if level == null:
		return
	var shadow_off := 0
	var ranged := 0
	var dec := 0
	var lig := 0
	var stack: Array = [level]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_meta("robot") or n.get_script() == load("res://game/robot.gd"):
			continue
		stack.append_array(n.get_children())
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if gi is GPUParticles3D or gi is Label3D:
				continue
			var ab := gi.get_aabb()
			var sz := ab.size * (gi as Node3D).global_basis.get_scale()
			var big := maxf(sz.x, maxf(sz.y, sz.z))
			if big < 0.25 and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				shadow_off += 1
			if big < 0.6 and gi.visibility_range_end == 0.0:
				gi.visibility_range_end = 24.0
				gi.visibility_range_end_margin = 2.0
				ranged += 1
		elif n is Decal:
			var dc := n as Decal
			if not dc.distance_fade_enabled:
				dc.distance_fade_enabled = true
				dc.distance_fade_begin = 22.0
				dc.distance_fade_length = 6.0
				dec += 1
		elif n is Light3D and not (n is DirectionalLight3D):
			var l := n as Light3D
			# (30-11 b) sombra omni en dos paraboloides (2 pasadas) en vez del cubo (6 pasadas)
			if l is OmniLight3D and l.shadow_enabled and not ("--sinopt" in args):
				(l as OmniLight3D).omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
			if not l.distance_fade_enabled:
				l.distance_fade_enabled = true
				l.distance_fade_begin = 30.0
				l.distance_fade_length = 6.0
				l.distance_fade_shadow = 16.0
				lig += 1
	print("PRUEBA optimizacion: sin_sombra=%d rango=%d calcos=%d luces=%d" % [shadow_off, ranged, dec, lig])


func footstep(surface: String, fast: bool) -> void:
	steps_n += 1
	# lo que oye el monstruo: correr se oye lejos, caminar casi nada; el agua y el barro delatan mas
	# (19-11) el monstruo no oye tus pasos hasta que prueba tu sangre (primer golpe); desde ahi te oye CORRER sobre
	# barro o agua, a distancia media. Caminar o correr en roca seca no lo atrae.
	if fast and (in_water() or surface == "m") and monster != null and is_instance_valid(monster) and monster.tasted:
		make_noise(player.global_position, 12.0)
	var key := "step_rock"
	var wet := in_water()
	if surface == "k":
		key = "step_slabrun" if fast else "step_slab"
	elif surface == "m":
		key = "step_mud"
		_bootprint(0.95)
		mud_left = 7                       # al salir sigues dejando barro unos pasos
	elif wet:
		if depth_band == 3:
			return                     # al torso no hay pisadas: solo la capa continua de vadeo (ver _process)
		key = ["step_rock", "step_ankle", "step_water", "step_water"][depth_band]
		_ripple(player.global_position, 0.5 + depth_band * 0.35)
		splash.global_position = Vector3(player.global_position.x, level.WATER_Y + 0.02, player.global_position.z)
		if depth_band < 3:
			splash.restart()
		# al salir del agua las botas mojadas dejan huella oscura unos metros (pedido 18-11)
		mud_left = 7 if depth_band < 3 else 0
	elif mud_left > 0:
		mud_left -= 1
		_bootprint(0.12 * mud_left)
	# (23-11) charcos del piso de la zona 1: el paso normal suena igual y encima va el chapoteo
	var in_puddle := surface != "m" and not wet and puddle_at(player.global_position)
	if not in_puddle and wet_left > 0 and surface != "m" and not wet:
		# (23-11) recien salido de un charco: huellas humedas que se van secando (cualquier piso duro)
		wet_left -= 1
		_wetprint(0.18 + 0.11 * wet_left)
	if in_puddle:
		wet_left = 6
		var sp := AudioStreamPlayer.new()
		var wa: Array = streams["step_ankle"]
		sp.stream = wa[randi() % wa.size()]
		sp.volume_db = (-9.0 if fast else -15.0) + randf_range(-1.5, 1.0) - (6.0 if player.crouched else 0.0)
		sp.pitch_scale = randf_range(1.05, 1.2)
		sp.bus = "Cueva"
		add_child(sp)
		sp.play()
		sp.finished.connect(sp.queue_free)
	var arr: Array = streams[key]
	var p := AudioStreamPlayer.new()
	p.stream = arr[randi() % arr.size()]
	p.volume_db = (-6.0 if fast else -12.0) + randf_range(-1.5, 1.0) + (4.0 if wet else 0.0)
	p.pitch_scale = randf_range(0.92, 1.08)
	if surface == "k":
		p.volume_db = (-5.0 if fast else -13.0) + randf_range(-1.5, 1.0)
	if wet and depth_band == 3:                 # bajo el agua el paso suena mas grave y amortiguado
		p.pitch_scale *= 0.8
		p.volume_db -= 3.0
	p.bus = "Cueva"                 # el eco depende de la zona
	if player.crouched:
		p.volume_db -= 7.0              # agachado se pisa con cuidado
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _make_splash() -> void:
	splash = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.8
	pm.gravity = Vector3(0, -9.0, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	splash.process_material = pm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.55, 0.6, 0.58, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.1
	var q := SphereMesh.new()
	q.radius = 0.016
	q.height = 0.04
	q.radial_segments = 10              # gota redonda (con 4 lados salia un octaedro)
	q.rings = 5
	q.material = dm
	splash.draw_pass_1 = q
	splash.amount = 22
	splash.lifetime = 0.55
	splash.one_shot = true
	splash.explosiveness = 0.95
	splash.emitting = false
	add_child(splash)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://textures/env/bootprint.png")
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.normal_enabled = true
	pmat.normal_texture = load("res://textures/env/bootprint_n.png")
	pmat.normal_scale = 1.5
	pmat.roughness = 0.12                # el fondo de la huella queda mojado y brilla
	pmat.render_priority = 1
	print_mesh = PlaneMesh.new()
	print_mesh.size = Vector2(0.19, 0.4)
	print_mesh.material = pmat
	for i in 8:
		rip.append(Vector4(0, 0, -99, 0))


# ------------------------------------------------------------------ MENU DE PAUSA (Escape)
func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://ajustes.cfg") == OK:
		vol_music = float(cf.get_value("audio", "musica", vol_music))
		vol_sfx = float(cf.get_value("audio", "sonidos", vol_sfx))
		fullscreen = bool(cf.get_value("video", "pantalla_completa", false))
	_apply_settings(false)


func _apply_settings(save := true) -> void:
	for pair in [["Musica", vol_music], ["SFX", vol_sfx]]:
		var bi := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_mute(bi, pair[1] <= 0.01)
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(pair[1], 0.01)))
	if not auto:
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	if save and not auto:                     # las pruebas automaticas nunca tocan los ajustes del jugador
		var cf := ConfigFile.new()
		cf.set_value("audio", "musica", vol_music)
		cf.set_value("audio", "sonidos", vol_sfx)
		cf.set_value("video", "pantalla_completa", fullscreen)
		cf.save("user://ajustes.cfg")


func _vol_bar(v: float) -> String:
	var n := roundi(v * 10.0)
	return "#".repeat(n) + "-".repeat(10 - n) + "  %d%%" % (n * 10)


func menu_refresh() -> void:
	var rows := ["Música        " + _vol_bar(vol_music), "Sonidos       " + _vol_bar(vol_sfx),
			("Modo una mano:  " + ("SÍ" if vr.one_hand else "NO")) if vr != null else ("Pantalla completa:  " + ("SÍ" if fullscreen else "NO")),
			"Continuar", "Salir del juego"]
	var text := ""
	for i in rows.size():
		text += ("> " if i == menu_sel else "   ") + rows[i] + "\n"
	ui.menu_l.text = text


func toggle_menu() -> void:
	if ui_mode == "menu":
		ui_mode = ""
		ui.menu.visible = false
		play("volver", -8.0)
		if not auto:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif ui_mode == "" and mode == "play":
		ui_mode = "menu"
		menu_sel = 0
		ui.menu.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		play("inv_move", -8.0)
		menu_refresh()


func menu_key(k: int) -> void:
	if k in [KEY_W, KEY_UP]:
		menu_sel = posmod(menu_sel - 1, 5)
		play("inv_move", -10.0)
	elif k in [KEY_S, KEY_DOWN]:
		menu_sel = posmod(menu_sel + 1, 5)
		play("inv_move", -10.0)
	elif k in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
		var step := -0.1 if k in [KEY_A, KEY_LEFT] else 0.1
		if menu_sel == 0:
			vol_music = clampf(snappedf(vol_music + step, 0.1), 0.0, 1.0)
		elif menu_sel == 1:
			vol_sfx = clampf(snappedf(vol_sfx + step, 0.1), 0.0, 1.0)
		elif menu_sel == 2:
			if vr != null:
				vr.set_one_hand(not vr.one_hand)     # en el casco esta fila es el modo una mano
			else:
				fullscreen = not fullscreen
		_apply_settings()
		play("inv_move", -8.0, 1.2)
	elif k in [KEY_E, KEY_ENTER, KEY_SPACE]:
		if menu_sel == 2:
			if vr != null:
				vr.set_one_hand(not vr.one_hand)
			else:
				fullscreen = not fullscreen
				_apply_settings()
		elif menu_sel == 3:
			toggle_menu()
			return
		elif menu_sel == 4:
			if auto:
				print("PRUEBA: se eligio Salir del juego en la pausa")
			get_tree().quit()
			return
	menu_refresh()


# ------------------------------------------------------------------ AMBIENTE
func _make_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# AgX: las luces fuertes (luminarias, lampara de cerca) se desaturan hacia blanco como en una camara,
	# en vez de quemarse en amarillo/naranjo plano como con Filmic
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_agx_contrast = 1.35        # el AgX base es plano; la mina necesita negros firmes
	env.tonemap_agx_white = 10.0
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_hdr_threshold = 1.3
	# rebote de luz en pantalla (SSIL): un tubo amarillo o un cartel alumbrado tine levemente el muro de al lado.
	# Media resolucion y calidad baja: en la penumbra no se distingue de la alta y cuesta ~1/4.
	env.ssil_enabled = "--no-ssil" not in args
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.ssil_sharpness = 0.98
	env.ssil_normal_rejection = 1.0
	# (23-11) calidad alta por defecto (pedido: aprovechar el potencial, estilo Outlast / SH2 remake); --bajo = antes
	if "--bajo" in args:
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	else:
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
	# reflejos en pantalla: solo los ven las superficies mojadas (charcos, shotcrete humedo, metal)
	env.ssr_enabled = "--no-ssr" not in args
	env.ssr_max_steps = 28
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.25
	# oclusion ambiental en rincones y bajo los muebles (el modelo de Beriloz no esta en esta escena)
	env.ssao_enabled = "--no-ssao" not in args
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	# SSAO en calidad baja a media resolucion: casi igual en la penumbra de la mina y bastante mas barato
	if "--bajo" in args:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	else:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 0.95
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 48.0
	var we := WorldEnvironment.new()
	we.environment = env
	# adaptacion del ojo: al salir de una zona iluminada la galeria se ve negra y en un par de segundos se
	# "abre"; al reves, la estacion encandila un momento. Rango corto a proposito: la oscuridad debe seguir
	# siendo oscuridad (no se convierte en dia como una camara automatica).
	cam_attr = CameraAttributesPractical.new()
	cam_attr.auto_exposure_enabled = "--no-autoexp" not in args
	cam_attr.auto_exposure_min_sensitivity = 32.0      # 18-11: la oscuridad tiene que pesar; el ojo se adapta poco
	cam_attr.auto_exposure_max_sensitivity = 400.0
	cam_attr.auto_exposure_speed = 0.45
	cam_attr.auto_exposure_scale = 0.075
	we.camera_attributes = cam_attr
	add_child(we)
	_env_for(false)


## Calidad de imagen pensada para PC media (medido en RX 580 a 1080p). Resolucion nativa con SMAA: limpia los
## bordes sin el costo del MSAA y, a diferencia de FSR 2 / TAA, no deja estela detras de las particulas (el polvo
## transparente no aporta vectores de movimiento y la reconstruccion temporal lo arrastraba como un cometa).
## Opciones: --fsr2 (escala 77 % con reconstruccion temporal), --taa, --msaa (el modo anterior).
func _setup_render_quality() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	# FSR 1 (solo espacial, sin historia de cuadros: no arrastra particulas) a 85 %: ~28 % menos pixeles para
	# niebla, rebote de luz y reflejos; el afilado de FSR recupera el detalle de la roca. --nativo lo quita.
	if "--bajo" in args:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = 0.9
		vp.fsr_sharpness = 0.1
	if "--msaa" in args:
		vp.msaa_3d = Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	elif "--taa" in args:
		vp.scaling_3d_scale = 1.0
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = true
	elif "--fsr2" in args:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale = 0.77
		vp.fsr_sharpness = 0.35
		vp.texture_mipmap_bias = -0.38
	# niebla volumetrica: grilla de 48x48x48 en vez de 64^3 (casi la mitad de celdas); con el filtro activo
	# no se distingue en la penumbra y es de lo que mas cuesta en una GPU media
	if "--bajo" in args:
		RenderingServer.environment_set_volumetric_fog_volume_size(48, 48)
	else:
		RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if "--bajo" in args else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	vp.positional_shadow_atlas_size = 4096
	vp.positional_shadow_atlas_16_bits = true
	vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	vp.set_positional_shadow_atlas_quadrant_subdiv(1, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(2, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	vp.set_positional_shadow_atlas_quadrant_subdiv(3, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64)


func _cool_light(l: Light3D) -> void:
	if is_instance_valid(l) and not l.has_meta("pal"):
		l.set_meta("pal", true)
		l.light_color = Paleta.light(l.light_color)


func _env_for(mine: bool) -> void:
	if mine:
		env.ambient_light_color = Color(0.74, 0.78, 0.82)
		env.ambient_light_energy = 0.012     # 18-11: abajo casi no hay luz de rebote; sin lampara no se ve
		env.volumetric_fog_density = 0.011   # menos velo: con las luminarias prendidas la niebla lo emborronaba todo
		env.volumetric_fog_albedo = Color(0.68, 0.7, 0.72)
	else:
		# (23-11) estilo de referencia: sombras que de verdad son sombras y una neblina de polvo que se ve en
		# el cono de cada luminaria
		env.ambient_light_color = Color(0.76, 0.8, 0.84)
		env.ambient_light_energy = 0.035
		env.volumetric_fog_density = 0.011        # (23-11) menos velo: imagen mas limpia
		env.volumetric_fog_albedo = Color(0.68, 0.7, 0.72)
		env.volumetric_fog_anisotropy = 0.55


# ------------------------------------------------------------------ MENU PRINCIPAL (tablero de fichas)
var menu3d: Node3D


func _start_menu() -> void:
	mode = "menu"
	_env_for(true)
	env.ambient_light_energy = 0.02
	menu3d = load("res://game/menu_mina.gd").new()
	add_child(menu3d)
	menu3d.build(self)
	menu3d.cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	music.stream = streams["prologo"]
	music.volume_db = -14.0
	music.play()


func menu_done() -> void:
	if vr != null:
		vr.exit_menu()
	if menu3d != null:
		menu3d.queue_free()
		menu3d = null
	if vr != null:
		# (01-12 noche) con casco sin prologo (pedido): del menu se entra directo al pasillo, desde negro
		_start_play()
		ui.fade_r.color.a = 1.0
		create_tween().tween_property(ui.fade_r, "color:a", 0.0, 2.0).set_trans(Tween.TRANS_SINE)
		return
	_start_intro()


# ------------------------------------------------------------------ PROLOGO
func _start_intro() -> void:
	mode = "intro"
	_env_for(vr == null)                 # en VR se ve el pasillo de acceso: su ambiente, no el de la mina
	intro_cam.current = true
	ui.intro_bg.visible = true
	ui.intro_bg.color.a = 0.0 if vr != null else 0.55     # en VR el texto flota sin el velo negro
	if vr != null:
		# (01-12 noche) con casco el prologo no es texto sobre negro: uno ya esta parado en el pasillo de acceso
		# (donde empieza el juego, con su luz), mira alrededor en 360 y el texto flota delante; el cuerpo queda
		# quieto hasta que empieza el juego
		if vr.frozen:
			vr.freeze_at(vr.saved_pos, vr.saved_yaw)      # viene del menu: de vuelta al pasillo
		else:
			vr.freeze_at(player.global_position, player.yaw)
	ui.intro_text.text = ""
	# la cinematica tambien entra desde negro
	ui.fade_r.color.a = 1.0
	create_tween().tween_property(ui.fade_r, "color:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	if music.stream != streams["prologo"] or not music.playing:
		music.stream = streams["prologo"]
		music.play()
	create_tween().tween_property(music, "volume_db", -3.0, 2.0)
	intro_t = 0.0


func _intro_process(d: float) -> void:
	intro_t += d
	# la camara retrocede desde la frente de tronadura por las labores que no estan en los planos
	var pts := [Vector2(17, 48.6), Vector2(18, 46), Vector2(18, 43.2), Vector2(18, 42), Vector2(20.5, 42), Vector2(22.5, 41)]
	var dist := intro_t * 0.42
	var pos := Vector3.ZERO
	var ahead := Vector3.ZERO
	for pass_i in 2:
		var dd := dist + pass_i * 3.0
		var res: Vector3 = Vector3(pts[pts.size() - 1].x, 0, pts[pts.size() - 1].y) * level.CELL
		for i in pts.size() - 1:
			var a: Vector3 = Vector3(pts[i].x, 0, pts[i].y) * level.CELL
			var b: Vector3 = Vector3(pts[i + 1].x, 0, pts[i + 1].y) * level.CELL
			var l: float = a.distance_to(b)
			if dd <= l:
				res = a.lerp(b, dd / l)
				break
			dd -= l
		if pass_i == 0:
			pos = res
		else:
			ahead = res
	if vr == null:
		intro_cam.global_position = pos + Vector3(0, 1.75 + sin(intro_t * 0.8) * 0.05, 0)
	if vr == null and ahead.distance_to(pos) > 0.1:
		# mira hacia atras, a la frente que se aleja
		intro_cam.look_at(pos - (ahead - pos) + Vector3(0, 1.5 + sin(intro_t * 0.3) * 0.1, 0))
	# cada texto dura segun su largo (minimo 4,5 s) para que alcance a leerse con calma
	var t0 := 0.0
	var idx := INTRO.size()
	var k := 0.0
	var dur := 0.0
	for i in INTRO.size():
		dur = _intro_dur(i)
		if intro_t < t0 + dur:
			idx = i
			k = intro_t - t0
			break
		t0 += dur
	if idx < INTRO.size():
		ui.intro_text.text = "[center]" + INTRO[idx] + "[/center]"
		var a := clampf(minf(k / 0.7, (dur - k) / 0.6), 0.0, 1.0) if idx < INTRO.size() - 1 else clampf(k / 0.7, 0.0, 1.0)
		ui.intro_text.modulate.a = a
	if intro_t > t0 + 3.0 and idx >= INTRO.size():
		_end_intro()


func _intro_dur(i: int) -> float:
	return maxf(4.5, 2.6 + String(INTRO[i]).length() * 0.055) + (2.5 if i == INTRO.size() - 1 else 0.0)


func _end_intro() -> void:
	if mode != "intro":
		return
	mode = "fading"
	# degradado largo (pedido 15-11): la cinematica se apaga, un momento en negro y el vestibulo aparece de a poco
	var tw := create_tween()
	tw.tween_property(ui.fade_r, "color:a", 1.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(music, "volume_db", -50.0, 2.4)
	tw.tween_callback(_start_play)
	tw.tween_interval(1.6)
	tw.tween_property(ui.fade_r, "color:a", 0.0, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _start_play() -> void:
	mode = "play"
	if vr != null:
		vr.unfreeze()                  # vuelve al pasillo de acceso (donde estaba antes del menu y el prologo)

	music.stop()
	ui.intro_bg.visible = false
	_env_for(false)
	player.cam.current = true
	if not auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if gstep == -10:
		objective = "Abre la puerta: ingresa tu clave en el panel de acceso"


# ------------------------------------------------------------------ ESTADO / INVENTARIO
func blocked() -> bool:
	return mode != "play" or ui_mode != ""


func give(id: String, n := 1) -> void:
	if not inventory.has(id):
		inventory[id] = 0
		inv_ids.append(id)
	inventory[id] += n


func take(id: String) -> void:
	inventory[id] -= 1
	if inventory[id] <= 0:
		inventory.erase(id)
		inv_ids.erase(id)


func _mount_signs_later() -> void:
	## los letreros buscan su muro con rayos: hace falta que la fisica ya tenga las colisiones del nivel
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(level):
		if level.mine != null and is_instance_valid(level.mine):
			level.mine.fit_pass()
			await get_tree().physics_frame
		level.mount_signs()


func _make_outline_pass() -> void:
	## Contorno en pantalla: una SubViewport dibuja SOLO los objetos enfocados (capa 20) con la misma camara;
	## outline_screen.gdshader ensancha esa silueta y pinta el borde encima de la imagen.
	mask_vp = SubViewport.new()
	mask_vp.transparent_bg = true
	mask_vp.size = get_viewport().size
	mask_vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	mask_vp.msaa_3d = Viewport.MSAA_DISABLED
	mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(mask_vp)
	mask_cam = Camera3D.new()
	mask_cam.cull_mask = 1 << (OUTLINE_LAYER - 1)
	mask_vp.add_child(mask_cam)
	var menv := Environment.new()               # sin cielo, niebla ni brillo: solo la silueta sobre transparente
	menv.background_mode = Environment.BG_CLEAR_COLOR
	menv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	menv.ambient_light_color = Color.WHITE
	mask_cam.environment = menv
	mask_vp.own_world_3d = false
	var lay := CanvasLayer.new()
	lay.layer = 1
	add_child(lay)
	outline_rect = ColorRect.new()
	outline_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	outline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/outline_screen.gdshader")
	sm.set_shader_parameter("mask", mask_vp.get_texture())
	outline_rect.material = sm
	outline_rect.visible = false
	lay.add_child(outline_rect)


func _outline_process() -> void:
	if mask_vp == null:
		return
	var on: bool = focus_count > 0 and ui_mode == "" and player != null and player.cam != null and player.cam.is_current()
	outline_rect.visible = on
	mask_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var vs: Vector2i = get_viewport().size
	if mask_vp.size != vs:
		mask_vp.size = vs
	var c: Camera3D = player.cam
	mask_cam.global_transform = c.global_transform
	mask_cam.fov = c.fov
	mask_cam.near = c.near
	mask_cam.far = 30.0


func set_focus(old: Node, new: Node) -> void:
	focus_count = 1 if new != null and is_instance_valid(new) else 0
	for pair in [[old, false], [new, true]]:
		var n: Node = pair[0]
		if n != null and is_instance_valid(n):
			var targets: Array = n.find_children("*", "MeshInstance3D", true, false)
			if n.has_meta("outline_node"):
				var on: Node = n.get_meta("outline_node")
				targets = on.find_children("*", "MeshInstance3D", true, false)
				if on is MeshInstance3D:
					targets.append(on)
			if n.has_meta("robot"):
				targets = (n.get_meta("robot") as Node).find_children("*", "MeshInstance3D", true, false)
			for mi in targets:
				(mi as MeshInstance3D).set_layer_mask_value(OUTLINE_LAYER, pair[1])


func _prompt_text() -> String:
	if not is_instance_valid(player.focus):
		player.focus = null
	var f: Node = player.focus
	if f == null or ui_mode != "" or mode != "play":
		return ""
	var data: Dictionary = f.get_meta("inter")
	match data["kind"]:
		"talk":
			var rb = f.get_meta("robot") if f.has_meta("robot") else null
			if (String(data["who"]) == "guardia" and gstep < 0) or (rb != null and String(rb.get("march_state")) != ""):
				return String(data["name"]) + " está ocupado"      # escaneando o caminando: no se le puede hablar
			return "[E] Hablar con " + String(data["name"])
		"search":
			if f.has_meta("stock"):
				return "[E] Abrir " + String(data.get("art", "el ")) + String(data["name"])
			return ("[E] Rebuscar en " + String(data["name"])) if not data.get("done", false) else String(data["name"]).capitalize() + " (ya revisado)"
		"gps":
			if data.get("take", false):
				return "[E] Tomar el " + String(data["name"])
			return "[E] Revisar la " + String(data["name"]) if not data.get("done", false) else "Chaqueta (vacía)"
		"descend":
			return "[E] " + String(data.get("label", "Bajar por la " + String(data["name"])))
		"take_pack", "take_helmet", "keypad":
			return "[E] " + String(data["name"])
		"pick":
			return "[E] Tomar la picota"
		"grab":
			return "[E] Tomar: " + String(ITEMS[String(data["item"])]["n"]).to_lower()
		"rock":
			if not has_pick:
				return "Roca suelta: hace falta una herramienta"
			return "[Clic] Picar la roca" if pickaxe.out else "[Q] Sacar la picota"
		"winze":
			return "[Mantén E] Bajar por el pique ciego" if winze_open else "Pique ciego tapado por una roca"
		"exit":
			return "[E] Subir por la " + String(data["name"])
		"hide":
			return "[E] Esconderse en el cajón"
		"blast":
			match blast_stage:
				0:
					return "[E] Colocar la dinamita" if inventory.has("dinamita") else "Derrumbe: la picota no puede con esto"
				1:
					return "[E] Encender la mecha" if inventory.has("mechero") else "Dinamita puesta: falta con qué encenderla"
				2:
					return "¡La mecha está encendida! ¡Aléjate!"
			return ""
	if level.get("mine") != null:
		var mp: String = level.mine.prompt_for(data)
		if mp != "":
			return mp
	if level.base == null:
		return ""
	return level.base.prompt_for(data)


func interact(f: Node) -> void:
	var data: Dictionary = f.get_meta("inter")
	match data["kind"]:
		"talk":
			var rb = f.get_meta("robot")
			if rb != null and String(rb.get("march_state")) != "":
				return
			_talk(String(data["who"]), rb)
		"search":
			if f.has_meta("stock"):
				# (25-11) casillero con cosas adentro de verdad: se abre al tiro y cada objeto se toma por separado
				data["done"] = true
				data["opened"] = true
				var lid2: Node3D = f.get_meta("lid")
				var tw2 := create_tween()
				tw2.tween_property(lid2, "rotation", lid2.rotation + (f.get_meta("lid_open") as Vector3), 0.45).set_trans(Tween.TRANS_SINE)
				play3d("caja_abre" if String(data.get("art", "")) == "la " else "casillero_abre", lid2.global_position, -6.0)
				(f as CollisionObject3D).set_collision_layer_value(5, false)   # ya no tapa lo que hay adentro
				set_focus(f, null)
				player.focus = null
				if (f.get_meta("stock") as Array).is_empty():
					ui.toast("Está vacío.", 2.0)
				return
			if data.get("done", false):
				ui.toast("Ya no queda nada aquí.", 2.0)
			elif not has_pack:
				ui.toast("No tienes donde guardar nada. Tu mochila está en el perchero del acceso.", 3.0)
			else:
				ui_mode = "search"
				search_t = 0.0
				search_node = f
				# la tapa del cajon o la puerta del casillero se abre de verdad (y queda abierta)
				if f.has_meta("lid") and f.get_meta("lid") != null and not data.get("opened", false):
					data["opened"] = true
					var lid: Node3D = f.get_meta("lid")
					var tw := create_tween()
					tw.tween_property(lid, "rotation", lid.rotation + (f.get_meta("lid_open") as Vector3), 0.45).set_trans(Tween.TRANS_SINE)
					play3d("casillero_abre" if (f.get_meta("lid_open") as Vector3).y != 0.0 else "caja_abre", lid.global_position, -6.0)
				ui.prog_bg.visible = true
				play("rebuscar", -6.0)
		"gps":
			if not data.get("done", false):
				data["done"] = true
				has_gps = true
				give("gps")
				play("gps", -2.0)
				if data.get("take", false):
					# (23-11) el GPS de la mesa de geologia: se toma el objeto de verdad
					var gn = f.get_meta("prop_node") if f.has_meta("prop_node") else null
					set_focus(f, null)
					player.focus = null
					if gn != null:
						(gn as Node3D).visible = false
					f.queue_free()
					ui.toast("Tomaste: GPS minero SB-NAV 4.\nPulsa M para sacarlo y verlo en la mano.", 6.0)
				else:
					ui.toast("Encontraste un GPS minero en el bolsillo.\nPulsa M para ver el mapa.", 6.0)
		"descend":
			_descend()
		"keypad":
			_open_keypad()
		"take_pack":
			_take_pack()
		"take_helmet":
			_take_helmet()
		"pick":
			take_pick(f)
		"grab":
			# (25-11) objeto suelto dentro de un mueble (casillero, cajon, refrigerador, mueble del meson)
			if not has_pack:
				ui.toast("No tienes dónde guardarlo. Tu mochila está en el perchero del acceso.", 3.0)
				return
			var gid := String(data["item"])
			give(gid)
			play("nuevo_objeto", -4.0)
			ui.toast("Tomaste: " + String(ITEMS[gid]["n"]), 2.5)
			var on2: Node = f.get_meta("outline_node") if f.has_meta("outline_node") else null
			set_focus(f, null)
			player.focus = null
			var box = data.get("box")
			if box is Array:
				(box as Array).erase(gid)
			if on2 != null:
				on2.queue_free()
			else:
				f.queue_free()
		"rock":
			# (23-11) el objetivo de las rocas aparece aqui, al llegar a ellas (no al tomar la picota)
			if level.get("mine") != null and level.mine.power and not level.mine.plug_open and not objective.begins_with("Rompe"):
				objective = "Rompe las rocas que tapan la grieta de la frente"
			if has_pick:
				if not pickaxe.out:
					pickaxe.toggle()
				ui.toast("Pica la roca con [Clic].", 2.0)
			else:
				ui.toast("Está demasiado firme para moverla a mano.", 2.5)
		"winze":
			if not winze_open:
				_use_winze()
		"exit":
			_win()
		"blast":
			_use_blast()
		"hide":
			_enter_box(f)
		_:
			if level.get("mine") != null and level.mine.use(self, f, data):
				return
			if level.base != null:
				level.base.use(self, f, data)


func _finish_search() -> void:
	ui.prog_bg.visible = false
	ui_mode = ""
	var data: Dictionary = search_node.get_meta("inter")
	data["done"] = true
	var loot: Array = data["loot"]
	if loot.is_empty():
		ui.toast("Vacío.", 2.0)
		play("volver", -8.0)
		return
	var names := []
	for id in loot:
		give(id)
		names.append(String(ITEMS[id]["n"]))
	play("notif", -4.0)
	ui.toast("Encontraste: " + ", ".join(names), 4.0)


# ------------------------------------------------------------------ DIALOGOS Y TUTORIAL
## Voces grabadas (ElevenLabs + procesado de robot en make_assets.make_voices): texto exacto -> archivo.
## Una linea sin voz sigue con los pitidos de tipeo de siempre.
const VOICE_LINES := {
	"Jefe. Qué bueno que llegó.": "voz_capataz_01",
	"A las 03:12 perdimos de golpe toda comunicación con la cuadrilla del nivel -640. Radio, telemetría, cámaras. Todo al mismo tiempo.": "voz_capataz_02",
	"Lo último que registramos fue la tronadura en la frente de la galería 7.": "voz_capataz_03",
	"Los obreros no estamos autorizados a bajar sin un humano a cargo. Como jefe de la brigada de rescate, le corresponde a usted ir a ver qué ocurrió.": "voz_capataz_04",
	"Antes de bajar pase con TOPO-3, junto a la compuerta. Él le entrega el equipo.": "voz_capataz_05",
	"Seguimos sin señal del nivel -640, jefe. Cada minuto cuenta.": "voz_capataz_06",
	"Primero hable con el CAPATAZ, jefe. Él le explicará la situación.": "voz_topo_01",
	"Jefe de brigada, un gusto que esté aquí. Tengo su equipo listo.": "voz_topo_02",
	"Primero, la mochila. Puede guardar todo lo que le parezca útil en ella.": "voz_topo_03",
	"Ábrala con TAB para ver lo que lleva.": "voz_topo_04",
	"La compuerta está abierta. El pique baja directo al nivel -640. Suerte, jefe.": "voz_topo_05",
	"Un momento, jefe. Estoy ordenando la carga del turno: nadie la va a venir a buscar.": "voz_mula_01",
	"Carga ordenada, jefe. Cuatro cajas de repuestos, apiladas bajo control de faena.": "voz_mula_02",
	"Era lo que me tocaba hacer antes del cambio de turno. Ya no queda nadie que lo revise, pero igual.": "voz_mula_03",
	"Yo me quedé arriba con la carga. Con la cuadrilla bajó PERFO-2, el perforador: él me iba informando por el canal de servicio.": "voz_mula_04",
	"Antes del disparo me transmitió los datos de la frente. El georradar no marcaba nada. Los sondajes tampoco. Roca maciza, decían todos los instrumentos.": "voz_mula_05",
	"Después de la tronadura llamó una sola vez. Dijo que el eco había vuelto distinto. Como si atrás hubiera estado hueco.": "voz_mula_06",
	"Luego, estática. No he vuelto a recibir su señal, jefe.": "voz_mula_07",
}
var voice_player: AudioStreamPlayer3D
var voice_env := {}          # nombre -> envolvente (30 valores por segundo) para el medidor de la radio


func _voice_stream(id: String) -> AudioStreamWAV:
	if not streams.has(id):
		var st: AudioStreamWAV = load("res://audio/%s.wav" % id)
		streams[id] = st
		# envolvente RMS a 30 Hz (datos PCM de 16 bits mono)
		var data: PackedByteArray = st.data
		var hop := int(st.mix_rate / 30.0)
		var env := PackedFloat32Array()
		var i := 0
		var n := data.size() / 2
		var peak := 0.001
		while i < n:
			var acc := 0.0
			var c := 0
			for k in range(i, mini(i + hop, n), 4):
				var v := float(data.decode_s16(k * 2)) / 32768.0
				acc += v * v
				c += 1
			var r := sqrt(acc / maxf(1.0, c))
			env.append(r)
			peak = maxf(peak, r)
			i += hop
		for k in env.size():
			env[k] = clampf(env[k] / peak, 0.0, 1.0)
		voice_env[id] = env
	return streams[id]


func _speak(robot, line: String) -> void:
	## Reproduce la voz de la linea (si tiene) desde la cabeza del robot; corta la anterior.
	_voice_stop()
	ui.dlg_voiced = false
	if robot == null or not VOICE_LINES.has(line):
		return
	var id: String = VOICE_LINES[line]
	var st := _voice_stream(id)
	if voice_player == null:
		voice_player = AudioStreamPlayer3D.new()
		voice_player.bus = "SFX"
		voice_player.unit_size = 8.0
		voice_player.max_distance = 30.0
		add_child(voice_player)
	voice_player.stream = st
	voice_player.global_position = (robot.head as Node3D).global_position + Vector3(0, 0.1, 0)
	voice_player.play()
	voice_player.set_meta("id", id)
	ui.dlg_voiced = true
	ui.dlg_rate = float(line.length()) / maxf(0.5, st.get_length() * 0.92)   # el texto termina junto con la voz


func _voice_stop() -> void:
	if voice_player != null and voice_player.playing:
		voice_player.stop()


## Nivel actual de la voz (0..1) para el medidor de la radio; -1 si no hay voz sonando.
func voice_level() -> float:
	if voice_player == null or not voice_player.playing:
		return -1.0
	var env: PackedFloat32Array = voice_env.get(String(voice_player.get_meta("id", "")), PackedFloat32Array())
	var k := int(voice_player.get_playback_position() * 30.0)
	return env[k] if k < env.size() else 0.0


var dlg_name := ""


func start_dialog(robot, lines: Array, done := Callable(), who := "") -> void:
	dlg_lines = lines
	dlg_i = 0
	dlg_done = done
	dlg_robot = robot
	dlg_name = who
	ui_mode = "dialog"
	if robot != null:
		robot.talking = true
		if robot.head != null:
			player.face_node = robot.head
	ui.dialog(robot.title if robot != null else who, lines[0], robot.pitch if robot != null else 0.8)
	if robot != null:
		_speak(robot, String(lines[0]))


func advance_dialog() -> void:
	if ui.dlg_typing:
		ui.dialog_finish()
		return
	dlg_i += 1
	if dlg_i < dlg_lines.size():
		ui.dialog(dlg_robot.title if dlg_robot != null else dlg_name, dlg_lines[dlg_i], dlg_robot.pitch if dlg_robot != null else 0.8)
		if dlg_robot != null:
			_speak(dlg_robot, String(dlg_lines[dlg_i]))
		return
	_voice_stop()
	ui.dlg_voiced = false
	ui.dlg.visible = false
	ui_mode = ""
	player.face_node = null
	if dlg_robot != null:
		dlg_robot.talking = false
	if dlg_done.is_valid():
		dlg_done.call()


func _talk(who: String, robot) -> void:
	match who:
		"guardia":
			if gstep == 0:
				_guard_welcome()
			elif gstep < 0:
				return
			elif gstep < 5:
				start_dialog(robot, ["Antes de entrar al pasillo tiene que equiparse con la mochila, el casco y la lámpara encendida. " + objective + "."])
			elif gstep == 5:
				start_dialog(robot, LINES["guardia_acceso"], _guard_opens)
			else:
				start_dialog(robot, ["Mantendré el acceso hasta que llegue la brigada, jefe.",
						"El CAPATAZ U-1 lo espera en la estación. Pase agachado bajo el andamio, que esos cables siguen con corriente."])
		"capataz":
			if not briefed:
				start_dialog(robot, LINES["capataz_briefing"], func():
					briefed = true
					gstep = maxi(gstep, 7)
					objective = "Pide el analizador de gases a TOPO-3")
			else:
				start_dialog(robot, ["Seguimos sin señal del nivel -640, jefe. Cada minuto cuenta."])
		"mula":
			# MULA-7 no bajo: se quedo arriba con la carga. PERFO-2 bajo con la cuadrilla (los robots solo bajan con
			# humanos) y le iba informando por radio. A PERFO-2 se lo encontrara despues aplastado en el derrumbe.
			var relato: Array = LINES["mula_relato"]
			# el relato de PERFO-2 se cuenta UNA sola vez (en la primera charla); despues solo habla de la carga
			var extra: Array = [] if mula_told else relato
			var told := func(): mula_told = true
			if robot.done_n >= robot.job.size():
				start_dialog(robot, (LINES["mula_listo"] as Array) + extra, told)
				return
			start_dialog(robot, (LINES["mula_trabajando"] as Array) + extra, told)
		"topo":
			if not briefed:
				start_dialog(robot, ["Primero hable con el CAPATAZ, jefe. Él le explicará la situación."])
			elif tut <= 2:
				start_dialog(robot, LINES["topo_analizador"], func():
					give("carcasa")
					give("celda")
					tut = 3
					play("notif", -4.0)
					ui.toast("Recibiste: Carcasa de analizador, Celda de energía", 4.0)
					objective = "En la mochila (TAB) combina la carcasa y la celda con C")
			elif tut == 4 and pending == "raciones":
				_tutorial_auto()
			elif tut < 5:
				start_dialog(robot, ["Siga las instrucciones, jefe. " + objective + "."])
			else:
				start_dialog(robot, ["La compuerta está abierta. El pique baja directo al nivel -640. Suerte, jefe."])


## Todas las lineas de los robots en un solo lugar. El usuario las corrige en BERILOZ_Dialogos_Robots.pdf
## (tools/make_dialogos_pdf.py lo genera desde aqui) y despues manda las voces en mp3.
const LINES := {
	"guardia_bienvenida": [
		"Identificación en curso, quédese quieto un momento.",
		"Jefe de mina confirmado. Bienvenido.",
		"Hace diecinueve minutos hubo un retumbo en el nivel -640, justo después de la tronadura de la galería 7.",
		"Desde entonces no tenemos radio, telemetría ni cámaras con el turno C, que son seis personas y el perforador PERFO-2.",
		"Avisé a la Asociación de Seguridad y al resto del personal. Vienen en camino, pero usted llegó primero.",
		"La brigada viene desde la ciudad y tarda hora y media. Usted vive en el campamento, por eso llegó primero.",
		"Gerencia autorizó un reconocimiento inicial: bajar, recorrer el nivel sin entrar a la galería 7, reponer la comunicación y esperar a la brigada en la estación.",
		"Los robots no bajamos sin un humano a cargo. La autorización completa está en el terminal de la estación.",
		"Su equipo está en el perchero, a su derecha. Tome primero la mochila.",
	],
	"guardia_casco": [
		"Ahí puede guardar lo que vaya encontrando.",
		"Ahora tome el casco de la repisa, porque abajo hay tramos completos sin luz.",
	],
	"guardia_lampara": [
		"La lámpara funciona y ya tiene el equipo completo.",
		"Avíseme cuando esté listo y le abro el pasillo.",
	],
	"guardia_acceso": [
		"Acceso autorizado, jefe.",
		"Con el retumbo se soltó una bandeja de cables más adelante. MULA-7 alcanzó a asegurarla con un andamio, pero sigue con corriente, así que no la toque y pase agachado con CONTROL.",
		"Siga hasta la estación, donde lo espera el CAPATAZ U-1. Le abro la puerta.",
	],
	"capataz_briefing": [
		"Llegó rápido, jefe.",
		"La tronadura de la frente de la galería 7 se disparó a las 03:10 y el retumbo vino dos minutos después.",
		"Desde ese momento no recibimos nada del nivel -640, ni radio ni telemetría ni cámaras.",
		"La jaula quedó acá arriba con la alarma, y el tablero del nivel cortó la energía, así que abajo va a encontrar casi todo a oscuras.",
		"Hace un rato llamó el ingeniero Cinabar, de Berilios-Z. Preguntó por las muestras de la galería 7 antes que por la gente.",
		"Antes de bajar pase donde TOPO-3, junto a la compuerta, para que le entregue el analizador de gases.",
	],
	"topo_analizador": [
		"Después de un retumbo el aire de abajo puede venir cargado, jefe.",
		"Le tengo el analizador de gases, pero viene en dos piezas, la carcasa y la celda de energía.",
		"Abra la mochila, marque una pieza con C y después la otra para combinarlas. Casi todo lo que se arma acá abajo funciona igual.",
	],
	"topo_raciones": [
		"Ya quedó armado y le va a ir mostrando el aire que respira.",
		"Llévese también estas barras de cereal y el agua, que se usan desde la mochila con E.",
		"Revise los casilleros y las cajas que vea abajo, porque la cuadrilla dejó de todo.",
		"Eso sería todo. Le abro la compuerta, y que le vaya bien.",
	],
	"mula_trabajando": ["Un momento, jefe. Estoy ordenando la carga del turno: nadie la va a venir a buscar."],
	"mula_listo": [
		"Carga ordenada, jefe. Cuatro cajas de repuestos, apiladas bajo control de faena.",
		"Era lo que me tocaba hacer antes del cambio de turno. Ya no queda nadie que lo revise, pero igual.",
	],
	"mula_relato": [
		"Yo me quedé arriba con la carga. Con la cuadrilla bajó PERFO-2, el perforador: él me iba informando por el canal de servicio.",
		"Antes del disparo me transmitió los datos de la frente. El georradar no marcaba nada. Los sondajes tampoco. Roca maciza, decían todos los instrumentos.",
		"Después de la tronadura llamó una sola vez. Dijo que el eco había vuelto distinto. Como si atrás hubiera estado hueco.",
		"Luego, estática. No he vuelto a recibir su señal, jefe.",
	],
}


# ------------------------------------------------------------------ PASILLO DE ACCESO (CENTINELA S-1)
func _guard_welcome() -> void:
	var cor = level.base.corridor
	gstep = -1
	cor.scan()
	play3d("blip", cor.guard.head.global_position, -4.0, 0.55)
	get_tree().create_timer(0.4 if auto else 1.2).timeout.connect(func():
		start_dialog(cor.guard, LINES["guardia_bienvenida"], func():
			gstep = 1
			objective = "Toma la mochila del perchero"
			_guard_sync()))   # si ya tomo algo mientras lo escaneaba, el tutorial salta a lo que falta


func _guard_opens() -> void:
	## despues de autorizar: el CENTINELA se corre con pasos firmes y abre la puerta al pasillo
	var cor = level.base.corridor
	gstep = -3
	objective = ""
	cor.guard_aside(func():
		cor.open_south()
		gstep = 6
		objective = "Pasa agachado (CTRL) bajo el andamio")


# ------------------------------------------------------------------ panel de acceso: clave
func _open_keypad() -> void:
	var cor = level.base.corridor
	if cor.entry_state != "closed":
		ui.toast("La puerta ya está desbloqueada.", 2.0)
		return
	ui_mode = "keypad"
	kp_state = "code"
	kp_sel = 0
	kp_cursor = vr != null
	kp_code = ""
	kp_t = 0.0
	ui.keypad.visible = true
	play3d("tecla", cor.panel.global_position, -6.0, 1.3)


func _keypad_process(d: float) -> void:
	kp_t += d
	kp_key_t = maxf(0.0, kp_key_t - d)
	if kp_state == "bad" and kp_t > 1.3:
		kp_state = "code"
		kp_code = ""
		kp_t = 0.0
	elif kp_state == "ok" and kp_t > 1.1:
		_close_keypad()
		level.base.corridor.unlock_entry()
		gstep = 0
		objective = "Entra a la sala de control de acceso"


func _close_keypad() -> void:
	ui_mode = ""
	ui.keypad.visible = false
	if kp_state != "ok":
		kp_state = ""


func _keypad_key(k: int) -> void:
	var cor = level.base.corridor
	if k in [KEY_ESCAPE, KEY_Q, KEY_TAB]:
		if kp_state != "ok":
			_close_keypad()
			play("volver", -8.0)
		return
	if kp_state != "code":
		return
	# (01-12) tecla marcada: flechas (o stick del mando VR) la mueven en la grilla 3x4 y E / Enter la aprieta
	if k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		kp_cursor = true
		var cx := kp_sel % 3 + (1 if k == KEY_RIGHT else (-1 if k == KEY_LEFT else 0))
		var cy := kp_sel / 3 + (1 if k == KEY_DOWN else (-1 if k == KEY_UP else 0))
		kp_sel = posmod(cy, 4) * 3 + posmod(cx, 3)
		play3d("tecla", level.base.corridor.panel.global_position, -18.0, 1.4)
		return
	if k in [KEY_E, KEY_ENTER, KEY_KP_ENTER] and kp_cursor:
		var lab: String = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"][kp_sel]
		if lab == "*":
			_keypad_key(KEY_BACKSPACE)
		elif lab != "#":
			_keypad_key(KEY_0 + int(lab))
		return
	var dig := -1
	if k >= KEY_0 and k <= KEY_9:
		dig = k - KEY_0
	elif k >= KEY_KP_0 and k <= KEY_KP_9:
		dig = k - KEY_KP_0
	if dig >= 0 and kp_code.length() < 4:
		kp_code += str(dig)
		kp_key = str(dig)
		kp_key_t = 0.15
		play3d("tecla", cor.panel.global_position, -6.0, randf_range(0.98, 1.02))
		if kp_code.length() == 4:
			kp_t = 0.0
			if kp_code == cor.CODE:
				kp_state = "ok"
				play3d("acceso_ok", cor.panel.global_position, -3.0)
			else:
				kp_state = "bad"
				play3d("acceso_no", cor.panel.global_position, -3.0)
	elif k == KEY_BACKSPACE and kp_code.length() > 0:
		kp_code = kp_code.substr(0, kp_code.length() - 1)
		kp_key = "*"
		kp_key_t = 0.15
		play3d("tecla", cor.panel.global_position, -8.0, 0.9)


func _take_pack() -> void:
	level.base.corridor.take_pack()
	has_pack = true
	play("mochila_equipar", -2.0)          # se la cuelga a la espalda (sonido del usuario)
	get_tree().create_timer(1.2).timeout.connect(func(): play("nuevo_objeto", -5.0))
	ui.toast("Tomaste: Mochila", 3.0)
	if gstep == 0:
		_guard_welcome()          # lo tomo antes de que el CENTINELA alcanzara a saludarlo
	_guard_sync()


func _take_helmet() -> void:
	level.base.corridor.take_helmet()
	has_helmet = true
	play("nuevo_objeto", -3.0)
	ui.toast("Tomaste: Casco con lámpara", 3.0)
	if gstep == 0:
		_guard_welcome()
	_guard_sync()


## Paso del equipamiento segun lo que el jugador YA hizo (en cualquier orden): 1 mochila, 2 abrirla, 3 casco,
## 4 lampara, 5 listo. No dispara un dialogo que ya no corresponde.
var pack_seen := false
var lamp_tested := false
const GEAR_OBJ := ["", "Toma la mochila del perchero", "Abre la mochila con TAB", "Toma el casco de la repisa del perchero",
		"Enciende la lámpara del casco con F"]


func _guard_sync() -> void:
	if gstep < 1 or gstep > 4 or pending.begins_with("g_"):
		return
	var s := 1
	if has_pack:
		s = 2
		if pack_seen:
			s = 3
			if has_helmet:
				s = 4
				if lamp_tested:
					s = 5
	if s == 5:
		pending = "g_lampara"
	elif s == 3 and gstep == 2:
		pending = "g_casco"
	elif s != gstep:
		gstep = s
		objective = GEAR_OBJ[s]

func _corridor_process() -> void:
	if level.base == null or level.base.corridor == null or ui_mode != "" or mode != "play" or zone != 1:
		return
	var cor = level.base.corridor
	var pp: Vector3 = player.global_position
	if gstep == 0 and pp.z > cor.VEST.w + 1.4 and pp.distance_to(cor.guard.global_position) < 5.5:
		_guard_welcome()
	elif gstep == 6 and pp.z > cor.DAMAGE_Z + 1.2:
		gstep = 7
		objective = "Ve a la estación y habla con el CAPATAZ U-1"


func _tutorial_auto() -> void:
	var topo = level.robots["topo"]
	var guard = level.base.corridor.guard
	match pending:
		"g_casco":
			pending = ""
			# si ya tiene el casco puesto, el CENTINELA no le pide que lo tome
			var gl: Array = LINES["guardia_casco"] if not has_helmet else [LINES["guardia_casco"][0]]
			start_dialog(guard, gl, func():
				gstep = 3
				objective = GEAR_OBJ[3]
				_guard_sync())
		"g_lampara":
			pending = ""
			start_dialog(guard, LINES["guardia_lampara"], func():
				gstep = 5
				tut = 2
				objective = "Habla con el CENTINELA S-1 para entrar al pasillo")
		"raciones":
			# TOPO no le habla a distancia: si el jugador se alejo con el analizador, espera a que vuelva
			if player.global_position.distance_to(topo.global_position) > 4.0:
				if objective != "Vuelve con TOPO-3 por el resto del equipo":
					objective = "Vuelve con TOPO-3 por el resto del equipo"
				return
			pending = ""
			start_dialog(topo, LINES["topo_raciones"], func():
				give("barra", 2)
				give("agua", 2)
				tut = 5
				play("notif", -4.0)
				ui.toast("Recibiste: 2 barras de cereal, 2 botellas de agua", 4.0)
				objective = "Cruza la compuerta y baja por el pique"
				_open_door())


func _open_door() -> void:
	level.base.gate_open(self)


var riding := false             # viajando en la jaula: se puede mirar alrededor pero no caminar


func _descend() -> void:
	if mode != "play":
		return
	var top = level.base.top_cage if level.base != null else null
	if top == null:
		_descend_fade()
		return
	_cage_ride(top)


## Viaje en la jaula 1 (pedido 16-11): el jugador entra, toca el timbre, la reja de la estacion baja, la
## puerta de tijera se cierra y la jaula baja por el pique revestido. A oscuras se cambia al nivel -640, donde
## la jaula frena en la estacion, se abre su puerta del otro lado y sube la reja.
func _cage_ride(top) -> void:
	mode = "cutscene"
	riding = true
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	var off := Vector3(0.1, 0.08, 0.4)            # al fondo sur de la jaula, mirando la reja que se cierra
	var p0: Vector3 = player.global_position
	var tw := create_tween()
	tw.tween_method(func(k: float):
		player.global_position = p0.lerp(top.global_position + off, k)
		player.yaw = lerp_angle(player.yaw, 0.0, k * 0.3)
		player.pitch = lerpf(player.pitch, 0.0, k * 0.2), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await _wait(0.6)
	# (18-11) sonidos metalicos reales de Pixabay: reja que se arrastra y topa, puerta de tijera vieja, tiron del
	# montacargas al arrancar, quejidos del cable y golpe de acero al llegar. La bajada sigue siendo jaula_llega.
	play3d("jaula_reja_baja", level.base.top_gate.global_position + Vector3(0, 2.0, 0), -3.0, 1.0)
	await Jaula.gate_move(level.base.top_gate, false, 1.8).finished
	play("jaula_reja_tope", -5.0, 0.9)
	player.shake(0.25)
	await _wait(0.4)
	play("jaula_puerta_cierra", -3.0, 1.0)
	await top.set_door(-1, false, 1.2).finished
	await _wait(1.3)
	# baja: arranca con un tiron y toma velocidad; las vigas del pique pasan por la malla
	play("jaula_arranque", -2.0, 1.0)
	player.shake(0.7)
	await _wait(0.5)
	play("jaula_llega", -3.0, 0.95)
	get_tree().create_timer(3.2).timeout.connect(func(): play("jaula_quejido", -7.0, 0.85))
	_cage_flicker(top, 7.5)
	var y0: float = top.global_position.y
	var dn := create_tween()
	dn.tween_method(func(v: float):
		top.set_y(v)
		player.global_position = top.global_position + off
		player.shake(0.12), y0, y0 - 19.0, 8.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dn.parallel().tween_property(ui.fade_r, "color:a", 1.0, 1.6).set_delay(6.4)
	await dn.finished
	# a oscuras: cambio al -640 con la jaula unos metros sobre la estacion
	in_mine = true
	_env_for(true)
	if level.base != null:
		level.base.visible = false
	var mine = level.get("mine")
	var bot = null
	if mine != null:
		mine.visible = true
		bot = mine.cage_node
	objective = "Inspecciona el nivel -640 y devuelve la energía al nivel"     # (23-11) la meta es que vuelva la luz
	music.stream = streams["zona1"]
	music.volume_db = -16.0
	music.play()
	if bot == null:
		player.global_position = level.center(27, 10) + Vector3(0, 0.15, 0.6)
		player.set_physics_process(true)
		riding = false
		mode = "play"
		create_tween().tween_property(ui.fade_r, "color:a", 0.0, 1.6)
		return
	var yb: float = bot.global_position.y
	bot.door_now(1, false)
	Jaula.gate_move(mine.station_gate, false, 0.01)
	bot.set_y(yb + 9.0)
	player.global_position = bot.global_position + off
	player.yaw = 0.0
	await _wait(0.3)
	var ar := create_tween()
	ar.tween_method(func(v: float):
		bot.set_y(v)
		player.global_position = bot.global_position + off
		player.shake(0.1), yb + 9.0, yb, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ar.parallel().tween_property(ui.fade_r, "color:a", 0.0, 2.0)
	await ar.finished
	# frena: golpe seco, un rebote corto en el cable y queda quieta
	play("jaula_tope", -2.0, 0.9)
	player.shake(1.0)
	var bounce := create_tween()
	bounce.tween_method(func(v: float):
		bot.set_y(yb + v)
		player.global_position = bot.global_position + off, 0.0, -0.05, 0.12)
	bounce.tween_method(func(v: float):
		bot.set_y(yb + v)
		player.global_position = bot.global_position + off, -0.05, 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC)
	await bounce.finished
	# se da vuelta hacia la puerta sur, la de la estacion
	var turn := create_tween()
	turn.tween_method(func(v: float): player.yaw = v, player.yaw, PI, 1.1).set_trans(Tween.TRANS_SINE)
	await turn.finished
	play("jaula_puerta_abre", -3.0, 0.95)
	await bot.set_door(1, true, 1.2).finished
	play3d("jaula_reja_sube", mine.station_gate.global_position + Vector3(0, 1.0, 0), -3.0, 1.0)
	await Jaula.gate_move(mine.station_gate, true, 1.8).finished
	player.set_physics_process(true)
	riding = false
	mode = "play"
	for i in 3:
		footstep("k", false)


## La ampolleta de la jaula titila mientras baja: el cable de alimentacion viaja colgando y hace mal contacto.
func _cage_flicker(cage, dur: float) -> void:
	if cage == null or cage.light == null:
		return
	var e0: float = cage.light.light_energy
	var t_end := Time.get_ticks_msec() + int(dur * 1000.0)
	while Time.get_ticks_msec() < t_end and is_instance_valid(cage):
		var r := randf()
		cage.light.light_energy = e0 * (0.08 if r < 0.12 else (0.55 if r < 0.3 else 1.0))
		await _wait(randf_range(0.04, 0.25))
	if is_instance_valid(cage):
		cage.light.light_energy = e0


## (01-12 noche) Efectos de camara del PC (inclinarse al caer o morir, temblores, mirar hacia arriba): con
## casco la camara es la cabeza real y escribirle encima la hacia tiritar contra el seguimiento del visor.
## En VR esos efectos van a un nodo vacio.
var _cam_dummy: Node3D


func cam_fx() -> Node3D:
	if vr == null:
		return player.cam
	if _cam_dummy == null:
		_cam_dummy = Node3D.new()
		_cam_dummy.name = "CamaraEfectosVR"
		add_child(_cam_dummy)
	return _cam_dummy


func _process_ride() -> void:
	## con la fisica del jugador apagada, la mirada se aplica aca
	if riding:
		player.rotation.y = player.yaw
		cam_fx().rotation.x = player.pitch
		player.shake_amt = move_toward(player.shake_amt, 0.0, get_process_delta_time() * 1.6)
		if vr == null: player.cam.h_offset = randf_range(-1.0, 1.0) * player.shake_amt * 0.03
		if vr == null: player.cam.v_offset = randf_range(-1.0, 1.0) * player.shake_amt * 0.03


func _descend_fade() -> void:
	if mode != "play":
		return
	mode = "fading"
	var tw := create_tween()
	tw.tween_property(ui.fade_r, "color:a", 1.0, 1.0)
	tw.tween_callback(func():
		in_mine = true
		_env_for(true)
		# rendimiento: arriba (estacion y pasillo) no se ve desde el -640 y viceversa
		if level.base != null:
			level.base.visible = false
		if level.get("mine") != null:
			level.mine.visible = true
		player.global_position = level.center(27, 10) + Vector3(0, 0.15, 0.6)
		player.velocity = Vector3.ZERO
		player.yaw = PI
		player.pitch = 0.0
		objective = "Averigua qué pasó con la cuadrilla"
		music.stream = streams["zona1"]
		music.volume_db = -16.0
		music.play()
		for i in 5:
			footstep("k", false))
	tw.tween_interval(1.4)
	tw.tween_callback(func():
		mode = "play")
	tw.tween_property(ui.fade_r, "color:a", 0.0, 1.6)


# ------------------------------------------------------------------ MOCHILA
func pocket_items(p: int) -> Array:
	var out := []
	for id in inv_ids:
		if int(POCKET_OF[ITEMS[id]["k"]]) == p:
			out.append(id)
	return out


func select_item(id: String) -> void:
	var np := int(POCKET_OF[ITEMS[id]["k"]])
	if np > 2:
		return                                  # va amarrado al costado: no tiene casilla
	if np != pocket and ui_mode == "inv" and pack != null:
		_flap(pocket, false)
		_flap(np, true)
	pocket = np
	inv_sel = maxi(0, pocket_items(pocket).find(id))


# Mochila fisica: TAB la saca de la espalda, el personaje baja la mirada y se abre el bolsillo.
# El mundo sigue corriendo (robots, sonido, agua): solo se detienen los pasos del jugador.
const PACK_FLAP := ["frontal", "tapa", "organizador"]          # 1 Provisiones, 2 Herramientas, 3 Objetos clave
const PACK_OPEN := [Vector3(1.0, 0, 0), Vector3(-1.85, 0, 0), Vector3(1.05, 0, 0)]
const PACK_HELD := Vector3(0.17, 1.0, -0.6)
## Fuelles de lona entre cada tapa y su bolsillo (coordenadas locales de la mochila, ver build_props.backpack):
## [bolsillo, x del costado, A = esquina de la bisagra (fija), B = esquina de la boca (fija); la tercera esquina
## es B arrastrada por la tapa, asi el fuelle es plano cerrado y se despliega en triangulo al abrir.
## (mochila v2, build_props_r04.mochila2: el cuerpo se angosta 7,5 % hacia arriba, por eso x es algo menor)
const PACK_GUSSET := [
	[0, 0.141, Vector3(0, 0.0635, 0.156), Vector3(0, 0.2845, 0.156)],
	[2, 0.0943, Vector3(0, 0.3105, 0.136), Vector3(0, 0.3925, 0.136)],
	[1, 0.125, Vector3(0, 0.46, -0.07), Vector3(0, 0.46, 0.07)]]
var gusset_mesh: ImmediateMesh
var gusset_mat: StandardMaterial3D
const PACK_BACK := Vector3(0.28, 1.3, 0.3)


func _make_pack() -> void:
	# lona de verdad: tejido con relieve, tono gastado, reflejo controlado
	# nylon ripstop de mochila tecnica (ambientCG, CC0): tejido cuadriculado fino y brillo suave
	# (16-11) Cordura 1000D propia (tools/make_cordura.py): tejido de cesta, manchas de uso y roces
	var lona: StandardMaterial3D = level.props.textured("cordura", Color(0.3, 0.31, 0.28), 0.86, 0.0, 9.0)
	lona.normal_scale = 0.9
	lona.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var correa: StandardMaterial3D = level.props.textured("worn", Color(0.12, 0.12, 0.11), 0.85, 0.0, 4.0)
	pack = level.props.spawn("mochila", player, PACK_BACK, PI, {"M_fabric": lona, "M_carbon": correa})
	pack.visible = false
	gusset_mesh = ImmediateMesh.new()
	gusset_mat = lona.duplicate()
	gusset_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gusset_mat.albedo_color = Color(0.11, 0.115, 0.1)
	var gm := MeshInstance3D.new()
	gm.mesh = gusset_mesh
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pack.add_child(gm)
	for i in 3:
		pack_flaps[i] = level.props.part(pack, PACK_FLAP[i])
	for mi in pack.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(pack as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (Cambios.docx) la mochila no la ilumina la lampara del casco (capa visual 2, excluida de la lampara):
	# solo la luz del lugar. En la oscuridad cuesta verla, como en la vida real.
	for mi in pack.find_children("*", "VisualInstance3D", true, false):
		(mi as VisualInstance3D).layers = 2
	if pack is VisualInstance3D:
		(pack as VisualInstance3D).layers = 2


## MOCHILA ABIERTA (rediseno 2026-11-16, referencia del usuario tipo Sons of the Forest): la mochila de lona
## se ve de frente con el bolsillo abierto y los objetos de verdad (modelos 3D) sujetos con elasticos en una
## grilla de 4 x 3. Se dibuja en un estudio propio con la luz de una lampara; la interfaz (ui.gd) pone encima
## el marco de seleccion proyectando la posicion 3D de cada casilla.
var bag_vp: SubViewport
var bag_cam: Camera3D
var bag_root: Node3D
var bag_node: Node3D
var bag_flaps: Array = []         # tapa de cada bolsillo: frontal (provisiones), tapa (herramientas), organizador (clave)
var bag_bands: Array = []         # elasticos de cada bolsillo (solo se ven los del bolsillo abierto)
var bag_items: Array = []          # [nodo, id, indice]
var bag_pocket := -1
var bag_sig := ""
var bag_t := 0.0
var bag_swap := 0.0
var bag_open := [0.0, 0.0, 0.0]
const BAG_COLS := 4
const BAG_ROWS := 3
# por bolsillo: separacion entre casillas, tamano del objeto, giro de la mochila (x), camara (desde, hacia)
#  0 Provisiones: de frente, bolsillo grande abierto con elasticos
#  1 Herramientas: la mochila se inclina y se ve desde arriba el compartimento principal abierto
#  2 Objetos clave: de cerca, el organizador chico del medio
const BAG_VIEW := [
	{"s": 0.07, "size": 0.056, "tilt": 0.0, "from": Vector3(0.03, 0.42, 1.3), "to": Vector3(0.0, 0.235, 0.05)},
	{"s": 0.06, "size": 0.046, "tilt": 0.42, "from": Vector3(0.03, 0.98, 0.86), "to": Vector3(0.0, 0.36, 0.15)},
	{"s": 0.032, "size": 0.03, "tilt": 0.0, "from": Vector3(0.015, 0.5, 0.66), "to": Vector3(0.0, 0.352, 0.1)},
]
# (25-11) la tapa del organizador se abre hasta quedar casi horizontal: con 1,75 rad bajaba y atravesaba el
# bolsillo frontal (se veia la tapa cortada por el plastico del bolsillo)
const BAG_FLAP_OPEN := [1.85, -1.9, 1.38]


func bag_slot_local(p: int, i: int) -> Vector3:
	var c := i % BAG_COLS
	var r := i / BAG_COLS
	match p:
		1:   # parados sobre la ropa que llena el compartimento principal (boca a 0.46 m)
			return Vector3(-0.09 + c * 0.06, 0.416, -0.044 + r * 0.044)
		2:   # dentro del organizador chico (boca en z = 0.136)
			return Vector3(-0.048 + c * 0.032, 0.385 - r * 0.032, 0.12)
	return Vector3(-0.105 + c * 0.07, 0.252 - r * 0.07, 0.122)


func bag_slot_pos(i: int) -> Vector3:
	var p := bag_pocket if bag_pocket >= 0 else pocket
	if bag_root == null:
		return bag_slot_local(p, i)
	return bag_root.global_transform * bag_slot_local(p, i)


func _make_bag_vp() -> void:
	bag_vp = SubViewport.new()
	bag_vp.own_world_3d = true
	bag_vp.transparent_bg = true
	bag_vp.size = Vector2i(940, 784)
	bag_vp.msaa_3d = Viewport.MSAA_4X
	bag_vp.positional_shadow_atlas_size = 4096
	bag_vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	bag_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(bag_vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.47, 0.5)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.ssao_radius = 0.04
	e.ssao_intensity = 1.2
	var we := WorldEnvironment.new()
	we.environment = e
	bag_vp.add_child(we)
	bag_cam = Camera3D.new()
	bag_cam.fov = 24.0
	bag_vp.add_child(bag_cam)
	bag_cam.look_at_from_position(Vector3(0.03, 0.42, 1.3), Vector3(0.0, 0.235, 0.05))
	# luz de lampara de casco desde arriba a la izquierda (calida, con sombra) + relleno frio + contraluz
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.88, 0.72)
	key.light_energy = 5.5
	key.spot_range = 1.6
	key.spot_angle = 32.0
	key.shadow_enabled = true
	# (25-11) la mochila mide 50 cm: con el sesgo de sombra por defecto (pensado para salas) las sombras de los
	# elasticos quedaban corridas y borrosas, como manchas. Sesgo chico, atlas grande y poco desenfoque.
	key.shadow_bias = 0.004
	key.shadow_normal_bias = 0.4
	key.shadow_blur = 0.6
	key.light_size = 0.0
	bag_vp.add_child(key)
	key.look_at_from_position(Vector3(-0.35, 0.75, 0.75), Vector3(0, 0.18, 0.1))
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.6, 0.7, 0.85)
	fill.light_energy = 0.35
	fill.omni_range = 2.0
	fill.position = Vector3(0.5, 0.2, 0.5)
	bag_vp.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.75, 0.5)
	rim.light_energy = 0.6
	bag_vp.add_child(rim)
	rim.look_at_from_position(Vector3(0.3, 0.6, -0.8), Vector3.ZERO)
	bag_root = Node3D.new()
	bag_vp.add_child(bag_root)
	var lona: StandardMaterial3D = level.props.textured("cordura", Color(0.21, 0.22, 0.2), 0.88, 0.0, 9.0)
	lona.normal_scale = 0.9
	var correa: StandardMaterial3D = level.props.textured("worn", Color(0.12, 0.12, 0.11), 0.85, 0.0, 6.0)
	bag_node = level.props.spawn("mochila", bag_root, Vector3.ZERO, 0.0, {"M_fabric": lona, "M_carbon": correa,
			"M_reflect": level.props.flat(Color(0.45, 0.46, 0.43), 0.35)})
	bag_flaps = [level.props.part(bag_node, "frontal"), level.props.part(bag_node, "tapa"), level.props.part(bag_node, "organizador")]
	# elasticos: una cinta por fila con costuras entre casillas (los objetos quedan sujetos, no flotan)
	var ela: StandardMaterial3D = level.props.textured("fabric", Color(0.09, 0.09, 0.085), 0.7, 0.0, 14.0)
	var stitch: StandardMaterial3D = level.props.flat(Color(0.5, 0.45, 0.35), 0.8)
	for p in 3:
		var grp := Node3D.new()
		grp.visible = false
		bag_root.add_child(grp)
		bag_bands.append(grp)
		if p == 1:
			# compartimento principal: ropa de recambio y una bolsa estanca llenan el fondo; las herramientas
			# van paradas encima, sujetas por un elastico cruzado de lado a lado por fila
			var ropa := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.262, 0.2, 0.132)
			ropa.mesh = rm
			ropa.material_override = level.props.textured("fabric", Color(0.2, 0.22, 0.2), 0.95, 0.0, 9.0)
			ropa.position = Vector3(0, 0.298, 0)
			grp.add_child(ropa)
		var s: float = BAG_VIEW[p]["s"]
		if p == 1:
			# (Cambios y Mejoras) cada herramienta va en su fundita de lona cosida al organizador: cuatro paredes
			# y ribete claro. El objeto asoma apenas; al elegirlo sale de la funda.
			var rib: StandardMaterial3D = level.props.textured("fabric", Color(0.3, 0.29, 0.26), 0.9, 0.0, 14.0)
			for i in BAG_COLS * BAG_ROWS:
				var c0: Vector3 = bag_slot_local(1, i)
				var px := 0.054
				var pz := 0.04
				var ph := 0.05
				var base_y := 0.398
				for w4 in [[Vector3(px, ph, 0.003), Vector3(0, ph * 0.5, pz * 0.5)], [Vector3(px, ph, 0.003), Vector3(0, ph * 0.5, -pz * 0.5)],
						[Vector3(0.003, ph, pz), Vector3(px * 0.5, ph * 0.5, 0)], [Vector3(0.003, ph, pz), Vector3(-px * 0.5, ph * 0.5, 0)]]:
					var wm := MeshInstance3D.new()
					var wb := BoxMesh.new()
					wb.size = w4[0]
					wm.mesh = wb
					wm.material_override = lona
					wm.position = Vector3(c0.x, base_y, c0.z) + (w4[1] as Vector3)
					grp.add_child(wm)
					var rm2 := MeshInstance3D.new()
					var rb := BoxMesh.new()
					rb.size = Vector3((w4[0] as Vector3).x + 0.002, 0.005, (w4[0] as Vector3).z + 0.002)
					rm2.mesh = rb
					rm2.material_override = rib
					rm2.position = Vector3(c0.x, base_y + ph, c0.z) + Vector3((w4[1] as Vector3).x, 0, (w4[1] as Vector3).z)
					grp.add_child(rm2)
			continue
		for r in BAG_ROWS:
			var a: Vector3 = bag_slot_local(p, r * BAG_COLS)
			var band := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var w: float = s * BAG_COLS
			if p == 1:
				bm.size = Vector3(0.264, 0.008, 0.012)
				band.position = Vector3(0, a.y - 0.008, a.z)
			else:
				bm.size = Vector3(w, s * 0.2, 0.005)
				band.position = Vector3(0, a.y - s * 0.23, a.z + s * 0.19)
			band.mesh = bm
			band.material_override = ela
			grp.add_child(band)
			for c in BAG_COLS + 1:
				var st := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.002, bm.size.y + 0.0005, bm.size.z + 0.001)
				st.mesh = sm
				st.material_override = stitch
				st.position = band.position + Vector3(-w * 0.5 + c * s, 0, 0)
				grp.add_child(st)
	bag_root.rotation.y = -0.12                 # apenas de tres cuartos: se lee el volumen de la mochila


func _bag_fill() -> void:
	for it in bag_items:
		(it[0] as Node).queue_free()
	bag_items.clear()
	var ids := pocket_items(pocket)
	var size: float = BAG_VIEW[pocket]["size"]
	for i in mini(ids.size(), BAG_COLS * BAG_ROWS):
		var id: String = ids[i]
		if not level.props.has("it_" + id):
			continue
		var holder := Node3D.new()
		bag_root.add_child(holder)
		holder.position = bag_slot_local(pocket, i)
		var m: Node3D = level.props.spawn("it_" + id, holder, Vector3.ZERO, 0.0)
		var aabb: AABB = level.props.aabb_of("it_" + id)
		var k := size / maxf(0.01, maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)))
		m.scale = Vector3.ONE * k
		m.position = -aabb.get_center() * k
		holder.rotation = Vector3(-0.15 if pocket != 1 else 0.0, (0.35 if pocket != 1 else 0.0) * (1.0 if i % 2 == 0 else -1.0), 0.0)
		bag_items.append([holder, id, i])
	bag_pocket = pocket
	bag_sig = str(ids) + str(inventory.has("picota")) + str(inventory.has("cizalla"))
	_bag_sides()
	for p in bag_bands.size():
		(bag_bands[p] as Node3D).visible = p == pocket


var bag_side: Array = []


## Picota y cizalla: van amarradas a los costados de la mochila con dos correas cada una (no ocupan casilla).
## La picota al costado derecho, con el mango metido en el bolsillo de malla; la cizalla al izquierdo.
func _bag_sides() -> void:
	for n in bag_side:
		(n as Node).queue_free()
	bag_side.clear()
	var strap: StandardMaterial3D = level.props.textured("worn", Color(0.1, 0.1, 0.095), 0.85, 0.0, 6.0)
	var buckle: StandardMaterial3D = level.props.flat(Color(0.5, 0.5, 0.48), 0.4, 0.0, 0.7)
	# (16-11) pegadas al costado: la mochila v2 se angosta hacia arriba, asi que cada herramienta se inclina
	# un poco hacia adentro; la cizalla va algo hacia la espalda para pasar detras de la botella
	for cfg in [["picota", "picota_moderna", 0.198, 0.0, 0.5, 0.05], ["cizalla", "it_cizalla", -0.2, -0.058, 0.36, 0.08]]:
		if not inventory.has(cfg[0]) or not level.props.has(cfg[1]):
			continue
		var holder := Node3D.new()
		bag_root.add_child(holder)
		bag_side.append(holder)
		var sx: float = cfg[2]
		holder.position = Vector3(sx, float(cfg[5]), float(cfg[3]))
		holder.rotation.z = 0.045 * signf(sx)
		var m: Node3D = level.props.spawn(cfg[1], holder, Vector3.ZERO, 0.0)
		var ab: AABB = level.props.aabb_of(cfg[1])
		var k: float = float(cfg[4]) / maxf(0.01, maxf(ab.size.x, maxf(ab.size.y, ab.size.z)))
		# el eje largo queda vertical
		var bs := Basis.IDENTITY
		if ab.size.x >= ab.size.y and ab.size.x >= ab.size.z:
			bs = Basis(Vector3.BACK, PI * 0.5)
		elif ab.size.z >= ab.size.y:
			bs = Basis(Vector3.RIGHT, -PI * 0.5)
		bs = Basis(Vector3.UP, PI * 0.5 * signf(sx)) * bs
		m.transform = Transform3D(bs.scaled(Vector3.ONE * k), Vector3.ZERO)
		var rb2: AABB = Transform3D(bs, Vector3.ZERO) * ab
		m.position = Vector3(-rb2.get_center().x * k, -rb2.position.y * k, -rb2.get_center().z * k)
		# dos correas que abrazan la herramienta contra el costado, con su hebilla
		for sy in [0.1, 0.25]:
			for part in [[Vector3(0.07, 0.02, 0.003), Vector3(0, sy, 0.03)], [Vector3(0.07, 0.02, 0.003), Vector3(0, sy, -0.03)],
					[Vector3(0.003, 0.02, 0.063), Vector3(0.034 * signf(sx), sy, 0)]]:
				var sm2 := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = part[0]
				sm2.mesh = sb
				sm2.material_override = strap
				sm2.position = (part[1] as Vector3) + Vector3(-0.02 * signf(sx), 0, 0)
				holder.add_child(sm2)
			var bk := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.006, 0.026, 0.022)
			bk.mesh = bb
			bk.material_override = buckle
			bk.position = Vector3(0.017 * signf(sx), sy, 0)
			holder.add_child(bk)


func _bag_snap() -> void:
	var v: Dictionary = BAG_VIEW[pocket]
	bag_root.rotation.x = float(v["tilt"])
	bag_cam.set_meta("from", v["from"])
	bag_cam.set_meta("to", v["to"])
	bag_cam.look_at_from_position(v["from"], v["to"])
	for p in 3:
		bag_open[p] = 0.0


func _update_bag(d: float) -> void:
	if bag_vp == null:
		_make_bag_vp()
	var on := ui_mode == "inv"
	bag_t = move_toward(bag_t, 1.0 if on else 0.0, d / 0.25)
	bag_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if bag_t > 0.0 else SubViewport.UPDATE_DISABLED
	if bag_t <= 0.0:
		return
	# cambio de bolsillo: la tapa se cierra, la mochila se gira hacia el otro bolsillo, se cambian los objetos
	# y se abre la tapa nueva
	if on and bag_pocket != pocket and bag_swap <= 0.0:
		if bag_pocket < 0:
			_bag_fill()
			_bag_snap()
		else:
			bag_swap = 0.5
	if bag_swap > 0.0:
		bag_swap -= d
		if bag_swap < 0.25 and bag_pocket != pocket:
			_bag_fill()
	# lo que hay en el bolsillo cambio (se combino, se uso o se recogio algo): se rehace en el momento
	if bag_swap <= 0.0 and bag_pocket == pocket and bag_sig != str(pocket_items(pocket)) + str(inventory.has("picota")) + str(inventory.has("cizalla")):
		_bag_fill()
	var show := bag_pocket if bag_pocket >= 0 else pocket
	for p in 3:
		var want := 1.0 if (p == show and bag_swap <= 0.25) else 0.0
		# (25-11) con el organizador abierto, la tapa del bolsillo frontal (que sobresale 8 cm) tambien baja:
		# vista desde arriba se cruzaba delante de las casillas como un arco de plastico
		if p == 0 and show == 2 and bag_swap <= 0.25:
			want = 1.0
		bag_open[p] = move_toward(bag_open[p], want, d / 0.22)
		var f: Node3D = bag_flaps[p] if p < bag_flaps.size() else null
		if f != null:
			f.rotation.x = BAG_FLAP_OPEN[p] * bag_t * smoothstep(0.0, 1.0, bag_open[p])
	# la mochila y la camara van hacia la vista del bolsillo (suave, sin cortes)
	var v: Dictionary = BAG_VIEW[pocket]
	var kk := minf(1.0, d * 7.0)
	bag_root.rotation.x = lerpf(bag_root.rotation.x, float(v["tilt"]), kk)
	var cf: Vector3 = bag_cam.get_meta("from", v["from"])
	var ct: Vector3 = bag_cam.get_meta("to", v["to"])
	cf = cf.lerp(v["from"], kk)
	ct = ct.lerp(v["to"], kk)
	bag_cam.set_meta("from", cf)
	bag_cam.set_meta("to", ct)
	bag_cam.look_at_from_position(cf, ct)
	# el objeto elegido se adelanta un poco y gira; los demas quedan quietos en su elastico
	var lift: Vector3 = [Vector3(0, 0.004, 0.03), Vector3(0, 0.042, 0.0), Vector3(0, 0.002, 0.016)][bag_pocket if bag_pocket >= 0 else 0]
	for it in bag_items:
		var h: Node3D = it[0]
		var sel: bool = int(it[2]) == inv_sel
		var base: Vector3 = bag_slot_local(bag_pocket, int(it[2]))
		h.position = h.position.lerp(base + (lift if sel else Vector3.ZERO), minf(1.0, d * 12.0))
		if sel:
			h.rotation.y += d * 0.9
		else:
			h.rotation.y = lerp_angle(h.rotation.y, (0.35 if bag_pocket != 1 else 0.0) * (1.0 if int(it[2]) % 2 == 0 else -1.0), minf(1.0, d * 6.0))
		if String(it[1]) == inv_mark:
			h.rotation.z = sin(time * 6.0) * 0.08


## Posicion en pantalla (coordenadas del lienzo 854 x 480) de una casilla de la mochila, dentro de 'rect'.
func bag_slot_screen(i: int, rect: Rect2) -> Vector2:
	if bag_cam == null:
		return rect.get_center()
	var p := bag_cam.unproject_position(bag_slot_pos(i))
	return rect.position + p * rect.size / Vector2(bag_vp.size)


## Vitrina del objeto (Cambios.docx): el objeto elegido se dibuja en un estudio propio (SubViewport con su
## mundo, luz de estudio y fondo transparente) y la ficha de la derecha (ui.gd) lo muestra girando.
var item_vp: SubViewport
var item_pivot: Node3D


func _make_item_vp() -> void:
	item_vp = SubViewport.new()
	item_vp.own_world_3d = true
	item_vp.transparent_bg = true
	item_vp.size = Vector2i(560, 400)
	item_vp.msaa_3d = Viewport.MSAA_4X
	item_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(item_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	item_vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	item_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.03, 0.62), Vector3.ZERO)
	for L in [[Vector3(-0.5, 0.6, 0.6), 1.6, Color(1.0, 0.95, 0.88)], [Vector3(0.6, 0.2, 0.3), 0.6, Color(0.75, 0.85, 1.0)], [Vector3(0.0, 0.5, -0.7), 1.4, Color(1.0, 0.85, 0.6)]]:
		var dl := DirectionalLight3D.new()
		dl.light_color = L[2]
		dl.light_energy = L[1]
		item_vp.add_child(dl)
		dl.look_at_from_position(L[0], Vector3.ZERO)
	item_pivot = Node3D.new()
	item_vp.add_child(item_pivot)


func _update_item3d(d: float) -> void:
	if item_vp == null:
		_make_item_vp()
	var want := ""
	if ui_mode == "inv" and pack_t > 0.6:
		want = _sel_id()
	item_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want != "" else SubViewport.UPDATE_DISABLED
	if want != item3d_id:
		if item3d != null:
			item3d.queue_free()
			item3d = null
		item3d_id = want
		if want != "" and level.props.has("it_" + want):
			item3d = Node3D.new()
			item_pivot.add_child(item3d)
			var m: Node3D = level.props.spawn("it_" + want, item3d, Vector3.ZERO, 0.0)
			var aabb: AABB = level.props.aabb_of("it_" + want)
			var k := 0.2 / maxf(0.02, aabb.size.length())       # todos del mismo tamano en la vitrina
			m.scale = Vector3.ONE * k
			m.position = -aabb.get_center() * k
			item3d.scale = Vector3.ONE * 0.3
			create_tween().tween_property(item3d, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	if item3d != null:
		item_pivot.rotation.y += d * 0.8
		item_pivot.rotation.x = 0.25 + sin(time * 0.7) * 0.08


func _update_gussets() -> void:
	gusset_mesh.clear_surfaces()
	var any := false
	for g in PACK_GUSSET:
		var f: Node3D = pack_flaps[g[0]]
		if f != null and f.rotation.length() > 0.02:
			any = true
	if not any:
		return
	gusset_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, gusset_mat)
	for g in PACK_GUSSET:
		var f: Node3D = pack_flaps[g[0]]
		if f == null or f.rotation.length() < 0.02:
			continue
		for sx in [-1.0, 1.0]:
			var off := Vector3(sx * float(g[1]), 0, 0)
			var a: Vector3 = (g[2] as Vector3) + off
			var b: Vector3 = (g[3] as Vector3) + off
			var c: Vector3 = f.transform * (b - f.position)
			# pliegue: la lona se dobla hacia adentro en la mitad del borde libre (menos mientras mas abierto)
			var open := clampf((b - c).length() / maxf(0.01, (b - a).length()), 0.0, 1.0)
			var m := (b + c) * 0.5 + Vector3(-sx * 0.018 * (1.0 - open * 0.6), 0, 0)
			for tri in [[a, b, m], [a, m, c]]:
				var n: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized() * sx
				for v in tri:
					gusset_mesh.surface_set_normal(n)
					gusset_mesh.surface_add_vertex(v)
	gusset_mesh.surface_end()


func _pack_pose(t: float) -> void:
	## t = 0 en la espalda, 1 en las manos frente al pecho (curva por el costado, sin saltos)
	var k := smoothstep(0.0, 1.0, t)
	var side := Vector3(0.48, 1.12, -0.12)
	var a := PACK_BACK.lerp(side, k)
	var b := side.lerp(PACK_HELD, k)
	pack.position = a.lerp(b, k)
	pack.rotation = Vector3(lerpf(0.0, 0.12, k), lerp_angle(PI, 0.0, k) + sin(k * PI) * 0.4, sin(k * PI) * -0.25)


func _flap(i: int, open: bool) -> void:
	var f: Node3D = pack_flaps[i]
	if f == null:
		return
	var tw := create_tween()
	tw.tween_property(f, "rotation", PACK_OPEN[i] if open else Vector3.ZERO, 0.22).set_trans(Tween.TRANS_SINE)


func toggle_inv() -> void:
	if ui_mode == "inv":
		ui_mode = ""
		ui.inv.visible = false
		inv_mark = ""
		pack_open = false
		for i in 3:
			_flap(i, false)
		play("volver", -10.0)
		play("mochila_baja", -6.0, 1.1)
		if pitch_tw != null and pitch_tw.is_valid():
			pitch_tw.kill()
		pitch_tw = create_tween()
		pitch_tw.tween_property(player, "pitch", pack_pitch, 0.3).set_trans(Tween.TRANS_SINE)
		pack_seen = true
		if gstep >= 1 and gstep <= 4:
			_guard_sync()
		elif tut == 4:
			pending = "raciones"
	elif ui_mode == "" and has_pack:
		ui_mode = "inv"
		bag_pocket = -1                            # se rellena la mochila al abrir
		if pocket_items(pocket).is_empty():        # abrir en un bolsillo que tenga algo
			for p in 3:
				if not pocket_items(p).is_empty():
					pocket = p
					break
		inv_sel = 0
		pack_open = true
		if pitch_tw != null and pitch_tw.is_valid():
			pitch_tw.kill()
		else:
			pack_pitch = player.pitch            # si se reabre a media animacion se conserva la mirada original
		pitch_tw = create_tween()
		pitch_tw.tween_property(player, "pitch", -0.5, 0.3).set_trans(Tween.TRANS_SINE)
		play("mochila_baja", -4.0)
		var p0 := pocket
		get_tree().create_timer(0.28).timeout.connect(func():
			if pack_open:
				_flap(p0, true)
				play("mochila_abre", -2.0)
				ui.inv.visible = true)
		ui.inv_refresh()


func inv_pocket(p: int) -> void:
	var prev := pocket
	pocket = posmod(p, 3)
	inv_sel = 0
	if prev != pocket and pack != null:
		_flap(prev, false)
		_flap(pocket, true)
		play("cierre", -8.0, randf_range(0.95, 1.1))
	play("inv_move", -12.0, 0.85)
	ui.inv_refresh()


func inv_move(dx: int, dy: int) -> void:
	var col := inv_sel % 4
	var row := inv_sel / 4
	if dx != 0:
		col += dx
		if col < 0:                                 # salir por un borde cambia de bolsillo
			inv_pocket(pocket - 1)
			return
		if col > 3:
			inv_pocket(pocket + 1)
			return
	row = clampi(row + dy, 0, 2)
	inv_sel = row * 4 + col
	play("inv_move", -10.0)
	ui.inv_refresh()


func _sel_id() -> String:
	var ids := pocket_items(pocket)
	return ids[inv_sel] if inv_sel < ids.size() else ""


func inv_use() -> void:
	var id := _sel_id()
	if id == "":
		return
	match ITEMS[id]["k"]:
		"food":
			if not in_mine:
				ui.toast("No tengo hambre.", 2.0)
				play("volver", -10.0)
				return
			hunger = minf(1.0, hunger + float(ITEMS[id].get("gain", 0.4)))
			thirst = minf(1.0, thirst + float(ITEMS[id].get("sed", 0.0)))
			take(id)
			play("comer", -4.0)
			ui.toast(String(ITEMS[id].get("use", "Comiste.")), 2.5)
		"drink":
			if not in_mine:
				ui.toast("No tengo sed.", 2.0)
				play("volver", -10.0)
				return
			thirst = minf(1.0, thirst + float(ITEMS[id].get("gain", 0.45)))
			hunger = minf(1.0, hunger + float(ITEMS[id].get("food", 0.0)))
			take(id)
			play("beber", -4.0)
			ui.toast(String(ITEMS[id].get("use", "Bebiste.")), 2.5)
		"pieza":
			ui.toast("Eso no se usa solo. Márcalo con C y combínalo con otra pieza.", 3.0)
		_:
			ui.toast(String(ITEMS[id]["d"]), 3.5)
	ui.inv_refresh()


func inv_combine() -> void:
	var id := _sel_id()
	if id == "":
		return
	if inv_mark == "":
		inv_mark = id
		play("inv_move", -8.0, 1.3)
	elif inv_mark == id:
		inv_mark = ""
	else:
		var made := ""
		for r in RECIPES:
			if (r[0] == inv_mark and r[1] == id) or (r[1] == inv_mark and r[0] == id):
				made = r[2]
		if made != "":
			take(inv_mark)
			take(id)
			give(made)
			play("craft_ok", -2.0)
			ui.toast("Creaste: " + String(ITEMS[made]["n"]), 4.0)
			select_item(made)
			if made == "analizador" and tut == 3:
				tut = 4
				objective = "Cierra la mochila (TAB)"
		else:
			play("volver", -8.0)
			ui.toast("Esas dos piezas no combinan.", 2.5)
		inv_mark = ""
	ui.inv_refresh()


func term_docs() -> Array:
	var out := []
	for i in TERM_DOCS.size():
		if TERM_DOCS[i][0] == TERM_CATS[term_cat]:
			out.append(i)
	return out


func open_terminal() -> void:
	ui_mode = "term"
	term_open = -1
	term_sel = 0
	play("monitor", -6.0)
	ui.term.visible = true


func _term_key(k: int) -> void:
	var docs := term_docs()
	if term_open >= 0:
		if k in [KEY_ESCAPE, KEY_Q, KEY_E, KEY_BACKSPACE, KEY_ENTER]:
			term_open = -1
			play("inv_move", -10.0)
		return
	if k in [KEY_A, KEY_LEFT]:
		term_cat = posmod(term_cat - 1, TERM_CATS.size())
		term_sel = 0
		play("inv_move", -10.0)
	elif k in [KEY_D, KEY_RIGHT]:
		term_cat = posmod(term_cat + 1, TERM_CATS.size())
		term_sel = 0
		play("inv_move", -10.0)
	elif k in [KEY_W, KEY_UP] and not docs.is_empty():
		term_sel = posmod(term_sel - 1, docs.size())
		play("inv_move", -12.0)
	elif k in [KEY_S, KEY_DOWN] and not docs.is_empty():
		term_sel = posmod(term_sel + 1, docs.size())
		play("inv_move", -12.0)
	elif k in [KEY_E, KEY_ENTER] and not docs.is_empty():
		term_open = docs[term_sel]
		play("monitor", -10.0, 1.4)
	elif k in [KEY_ESCAPE, KEY_TAB, KEY_Q]:
		ui_mode = ""
		ui.term.visible = false
		play("volver", -8.0)


func toggle_lamp() -> void:
	if not has_helmet:
		return
	player.lamp.visible = not player.lamp.visible
	play("interruptor", -4.0, 1.1 if player.lamp.visible else 0.9)
	if player.lamp.visible:
		lamp_tested = true
		_guard_sync()


func _key_q() -> void:
	if (vr == null or vr.one_hand) and gps_hand != null and gps_hand.out and not pickaxe.out:
		gps_hand.toggle()                    # sacar la picota guarda el GPS (en VR cada cosa va en su mano)
	pickaxe.toggle()


## (23-11) Analizador de 4 gases (como los de faena: O2 %vol, CO ppm, H2S ppm, EX %LIE). Valores segun el
## lugar: labores antiguas con poco oxigeno, agua y barro con algo de H2S, y cerca de la frente tronada los
## gases de la tronadura (CO). Mientras mas cerca de la galeria 7, las lecturas laten cada 4 s, el mismo golpe
## lento que anoto Opalinski. Cerca del monstruo baja el oxigeno y el sensor de EX se vuelve loco.
## Alarmas reales: A1 CO >= 25 ppm, A2 CO >= 50 ppm (DS 594: limite 40 ppm), O2 < 19,5 %, H2S >= 10, EX >= 10.
var gas := {"o2": 20.9, "co": 0.0, "h2s": 0.0, "ex": 0.0}
var gas_beat := 0.0
var gas_alarm := ""
var gas_glitch := 0.0
var gas_force := {}
var _gas_beep := 0.0
const G7_SRC := Vector3(37.0, 0.0, 111.0)         # detras de la frente tronada


func _gas_update() -> void:
	var tt: String = level.type_at(player.global_position) if in_mine else ""
	var o2 := 20.9
	var co := 0.0
	var h2s := 0.0
	var ex := 0.0
	if in_mine:
		co = 2.0
		if tt in ["t", "O", "n"]:
			o2 = 19.7
			ex = 2.0
		elif tt in ["w", "W", "D", "C", "m"]:
			o2 = 20.3
			h2s = 1.0
		var dg := Vector2(player.global_position.x - G7_SRC.x, player.global_position.z - G7_SRC.z).length()
		var near := clampf((45.0 - dg) / 35.0, 0.0, 1.0)          # 0 lejos .. 1 en la frente
		# el latido: un golpe corto cada 4 s (subida rapida, bajada lenta)
		var ph := fmod(time, 4.0) / 4.0
		var beat := exp(-ph * 9.0) * near
		gas_beat = beat
		co += near * near * 34.0 + beat * 14.0                  # humos de la tronadura
		o2 -= near * 0.9 + beat * 0.25
		ex += near * 3.0 + beat * 5.0
		h2s += near * 2.0
		# Beriloz cerca: el oxigeno cae y el EX hace lecturas imposibles
		var mon = get("monster")
		if mon != null and is_instance_valid(mon) and (mon as Node3D).is_inside_tree() and (mon as Node3D).visible:
			var dm: float = (mon as Node3D).global_position.distance_to(player.global_position)
			var mk := clampf((18.0 - dm) / 14.0, 0.0, 1.0)
			o2 -= mk * 1.6
			ex += mk * randf_range(0.0, 40.0)
			gas_glitch = mk
		else:
			gas_glitch = 0.0
	gas["o2"] = o2 + sin(time * 0.7) * 0.04
	gas["co"] = maxf(0.0, co + sin(time * 1.3) * 0.6)
	gas["h2s"] = maxf(0.0, h2s)
	gas["ex"] = clampf(ex, 0.0, 99.0)
	for gk in gas_force:                    # solo pruebas: fija lecturas para revisar alarmas
		if gk == "glitch":
			gas_glitch = float(gas_force[gk])
		else:
			gas[gk] = float(gas_force[gk])
	var al := ""
	if gas["co"] >= 50.0:
		al = "A2 CO"
	elif gas["co"] >= 25.0:
		al = "A1 CO"
	elif gas["o2"] < 19.5:
		al = "A1 O2"
	elif gas["h2s"] >= 10.0:
		al = "A1 H2S"
	elif gas["ex"] >= 10.0:
		al = "A1 EX"
	if al != "" and gas_alarm == "":
		ui.toast("El analizador da alarma: " + al.substr(3) + ". El aire de aquí está cargado.", 3.5)
	gas_alarm = al
	ui.an_l.text = "GAS"
	# pitido de alarma (doble, como los equipos reales); A2 mas rapido
	if al != "":
		_gas_beep -= 0.25
		if _gas_beep <= 0.0:
			_gas_beep = 0.45 if al.begins_with("A2") else 0.9
			play("blip", -14.0, 2.6)
			get_tree().create_timer(0.11).timeout.connect(func(): play("blip", -14.0, 2.6))


## (23-11) M saca o guarda el GPS de mano (gps_hand.gd): se ve en la mano izquierda, en tiempo real, y se
## puede caminar con el. La vista plana antigua (ui_mode "map") queda solo para las pruebas.
var gps_hand: Node3D


func gps_dev() -> Node3D:
	if gps_hand == null or not is_instance_valid(gps_hand):
		gps_hand = load("res://game/gps_hand.gd").new()
		gps_hand.setup(self, player.cam)
		if vr != null and vr.one_hand:
			gps_hand.set_vr_side(true)          # modo una mano: va en el mando derecho
	return gps_hand


func toggle_map() -> void:
	if ui_mode == "map":
		ui_mode = ""
		ui.mapc.visible = false
		play("volver", -8.0)
	elif ui_mode == "" and has_gps:
		var g := gps_dev()
		if (vr == null or vr.one_hand) and not g.out and pickaxe != null and pickaxe.out:
			pickaxe.toggle()                 # una mano para cada cosa: se guarda la picota
		g.toggle()
		if g.out and not has_meta("gps_hint"):
			set_meta("gps_hint", true)
			ui.toast("Mantén [Clic derecho] para acercar el GPS.  [M] guardarlo.", 4.0)


# ------------------------------------------------------------------ ENTRADA
func _unhandled_input(e: InputEvent) -> void:
	if mode == "menu" and menu3d != null:
		if e is InputEventMouseMotion:
			menu3d.pointer(get_viewport().get_mouse_position(), false)
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			menu3d.pointer(get_viewport().get_mouse_position(), true)
		elif e is InputEventKey and e.pressed and not e.echo:
			menu3d.key(e.physical_keycode)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and mode == "play" and ui_mode == "" 			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and pickaxe != null and pickaxe.out:
		pickaxe.swing()
		return
	if not (e is InputEventKey and e.pressed and not e.echo):
		if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not auto and ui_mode != "menu":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var k: int = e.physical_keycode
	if k == KEY_ESCAPE and ui_mode == "keypad":
		_keypad_key(k)
		return
	if k == KEY_ESCAPE and ui_mode == "term":
		_term_key(k)
		return
	if k == KEY_ESCAPE and ui_mode == "hide":
		_exit_box()
		return
	if k == KEY_ESCAPE and ui_mode == "note":
		close_note()
		return
	if k == KEY_ESCAPE:
		if ui_mode == "inv":
			toggle_inv()
		elif ui_mode == "map":
			toggle_map()
		elif ui_mode == "menu" or (ui_mode == "" and mode == "play"):
			toggle_menu()
		return
	if mode == "intro":
		if k in [KEY_SPACE, KEY_ENTER, KEY_E]:
			_end_intro()
		return
	if mode == "dead":
		if k in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_R]:
			_retry()
		return
	if mode == "end":
		if k in [KEY_E, KEY_ENTER, KEY_SPACE]:
			get_tree().reload_current_scene()
		return
	if mode != "play":
		return
	# (beta 2026-11-16) R ya no reinicia el juego en medio de la partida: se perdia todo con un dedo
	if k == KEY_Q and ui_mode == "" and pickaxe != null:
		_key_q()
		return
	if ui_mode == "hide":
		if k == KEY_E:
			_toggle_lid()
		elif k in [KEY_SPACE, KEY_ESCAPE]:
			_exit_box()
		return
	match ui_mode:
		"keypad":
			_keypad_key(k)
		"dialog":
			if k in [KEY_E, KEY_SPACE, KEY_ENTER]:
				advance_dialog()
		"inv":
			if k in [KEY_W, KEY_UP]:
				inv_move(0, -1)
			elif k in [KEY_S, KEY_DOWN]:
				inv_move(0, 1)
			elif k in [KEY_A, KEY_LEFT]:
				inv_move(-1, 0)
			elif k in [KEY_D, KEY_RIGHT]:
				inv_move(1, 0)
			elif k in [KEY_1, KEY_2, KEY_3]:
				inv_pocket(k - KEY_1)
			elif (k == KEY_E or k == KEY_ENTER) and pack_t > 0.6:      # durante la animacion de apertura no se usa nada por accidente
				inv_use()
			elif k == KEY_C and pack_t > 0.6:
				inv_combine()
			elif k == KEY_TAB:
				toggle_inv()
		"map":
			if k == KEY_M or k == KEY_TAB:
				toggle_map()
		"menu":
			menu_key(k)
		"term":
			_term_key(k)
		"note":
			if k in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_Q, KEY_TAB, KEY_BACKSPACE]:
				close_note()
		"":
			if k == KEY_E and player.focus != null:
				interact(player.focus)
			elif k == KEY_TAB:
				toggle_inv()
			elif k == KEY_F:
				toggle_lamp()
			elif k == KEY_C:
				player.toggle_crouch()
			elif k == KEY_M:
				toggle_map()
			elif k == KEY_9 or k == KEY_KP_9:
				ui.crosshair = not ui.crosshair     # tecla secreta: sin punto en medio de la pantalla


# ------------------------------------------------------------------ BUCLE
func _process(d: float) -> void:
	time += d
	_process_ride()
	_ladder_process(d)
	if mode == "intro":
		_intro_process(d)
	# ampolletas: parpadeo
	for b in level.bulbs:
		var kf := 1.0
		if b[3] == 1:
			kf = 1.0 if fmod(time * 0.9 + b[2], 4.0) > 0.7 and sin(time * 37.0 + b[2]) > -0.75 else 0.1
		else:
			kf = 0.95 + 0.05 * sin(time * 7.0 + b[2])
		b[0].light_energy = b[1] * kf
		b[4].emission_energy_multiplier = 4.0 * kf
	if pack != null:
		pack_t = move_toward(pack_t, 1.0 if pack_open else 0.0, d / 0.32)
		# (rediseno 2026-11-16) la mochila ya no se dibuja en las manos: se ve abierta en su estudio (bag_vp)
		pack.visible = false
		_update_bag(d)
	_update_item3d(d)
	_outline_process()
	_update_depth(d)
	_z2_process(d)
	_process_hiding()
	_hold_descend(d)
	# capa continua de vadeo con el agua al torso: sube con la velocidad de avance
	var hsp: float = player.real_hs
	var wade_target := -60.0
	if depth_band == 3 and hsp > 0.12:        # solo suena si el cuerpo realmente avanza
		wade_target = lerpf(-20.0, -7.0, clampf(hsp / 0.9, 0.0, 1.0))
	wade_player.volume_db = move_toward(wade_player.volume_db, wade_target, d * (60.0 if wade_target < wade_player.volume_db else 40.0))
	if wade_player.volume_db > -55.0 and not wade_player.playing:
		wade_player.play()
	elif wade_player.volume_db <= -59.0 and wade_player.playing:
		wade_player.stop()
	if mode != "play":
		ui.prompt.text = ""
		return
	ui.prompt.text = _prompt_text()
	ui.obj_l.text = objective
	if ui_mode == "search":
		search_t += d
		ui.prog.size.x = 160.0 * clampf(search_t / 1.3, 0.0, 1.0)
		if search_t >= 1.3:
			_finish_search()
	if pending != "" and ui_mode == "":
		_tutorial_auto()
	if ui_mode == "keypad":
		_keypad_process(d)
	_corridor_process()
	# (23-11) hambre y sed solo corren abajo, en la mina (arriba no se gastan ni se muestran)
	if in_mine:
		hunger = maxf(0.0, hunger - d / 600.0)
		thirst = maxf(0.0, thirst - d / 420.0)
	if in_mine and thirst <= 0.001 and not has_meta("thirst_told"):
		set_meta("thirst_told", true)
		ui.toast("Tienes la boca seca y se te nubla la vista. Bebe agua.", 4.0)
	elif thirst > 0.1 and has_meta("thirst_told"):
		remove_meta("thirst_told")
	if hunger > 0.1 and has_meta("starve_told"):
		remove_meta("starve_told")
	tick -= d
	if tick <= 0.0:
		tick = 0.25
		# eco segun el tamano de la zona
		var target: float = level.openness(player.global_position)
		echo = lerpf(echo, target, 0.25)
		# eco mas discreto (pedido del usuario): menos reverberacion y repeticiones mas bajas
		rev.wet = lerpf(0.02, 0.12, echo)
		rev.room_size = lerpf(0.15, 0.6, echo)
		dl.tap1_level_db = lerpf(-60.0, -32.0, echo)
		dl.tap2_level_db = lerpf(-70.0, -42.0, echo)
		dl.feedback_level_db = -80.0
		# tipo de muro (pedido 18-11): la roca desnuda y el agua de la caverna devuelven un eco brillante y
		# largo; el hormigon proyectado con malla lo apaga (graves, corto)
		var tt0: String = level.type_at(player.global_position) if in_mine else ""
		var hard := 1.0 if tt0 in ["C", "W", "w", "D", "O", "n", "t"] else (0.0 if tt0 in level.SHOT or tt0 == "k" else 0.5)
		hard_k = lerpf(hard_k, hard, 0.2)
		rev.damping = lerpf(0.85, 0.25, hard_k)
		rev.room_size = lerpf(rev.room_size * 0.85, minf(0.85, rev.room_size * 1.35), hard_k)
		rev.wet = lerpf(rev.wet * 0.8, minf(0.2, rev.wet * 1.6), hard_k)
		dl.tap1_level_db += lerpf(-6.0, 4.0, hard_k)
		if in_mine:
			var c: Vector2i = level.cell_of(player.global_position)
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if level.is_open(c.x + dx, c.y + dz):
						explored[Vector2i(c.x + dx, c.y + dz)] = true
		if inventory.has("analizador"):
			_gas_update()
	# estela al moverse dentro del agua
	if in_water():
		# estela: con agua profunda el cuerpo empuja ondas mas seguido (y algo incluso quieto)
		var hs: float = player.real_hs
		wake_t -= d * hs                          # quieto no genera ondas nuevas; las existentes se disipan solas
		if wake_t <= 0.0 and hs > 0.12:
			wake_t = 0.55 if depth_band < 3 else 0.35
			_ripple(player.global_position + player.velocity.normalized() * 0.2, 0.45 + 0.2 * depth_band)
	for wm in level.water_mats:
		(wm as ShaderMaterial).set_shader_parameter("ripples", rip)
		(wm as ShaderMaterial).set_shader_parameter("now", time)


# ------------------------------------------------------------------ PRUEBA AUTOMATICA
## Nivel -640 rehecho (2026-11-16): vistas de cada sala sin energia y con energia, progresion completa
## (cizalla, empalme, alimentador, puerta G7, picota, tapon de la grieta, derrumbe, bajada) y medicion de FPS.
## --mina640 solo=<vista> limita a una vista; --mina640 rapido = sin progresion.
const SLICE_CAMS := [
	# [nombre, ojo, mira hacia]
	["a_salida_estacion", Vector3(81.2, 1.65, 35.2), Vector3(81.0, 1.5, 50.0)],
	["b_portal_taller", Vector3(80.2, 1.65, 38.6), Vector3(83.6, 1.7, 42.6)],
	["c_servicios_este", Vector3(80.1, 1.65, 45.5), Vector3(82.4, 2.2, 49.5)],
	["d_portal_comedor", Vector3(81.8, 1.65, 47.6), Vector3(78.6, 1.6, 51.4)],
	["e_hacia_el_cruce", Vector3(81.0, 1.65, 54.5), Vector3(81.0, 1.5, 66.0)],
	["f_vuelta_al_pique", Vector3(81.0, 1.65, 62.5), Vector3(81.0, 1.6, 45.0)],
	["g_muro_oeste_cerca", Vector3(81.6, 1.65, 57.0), Vector3(79.2, 1.5, 58.2)],
]


func _slice_bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tag := "antes"
	for a in args:
		if String(a).begins_with("tag="):
			tag = String(a).substr(4)
	await _test_mina640_setup()
	await _wait(2.0)
	var rows := []
	for state in ["sin_energia", "con_energia"]:
		if state == "con_energia":
			level.mine.power_on(self)
			await _wait(5.5)
		player.lamp.visible = true
		for cam in SLICE_CAMS:
			var eye: Vector3 = cam[1]
			player.global_position = Vector3(eye.x, level.floor_y(eye.x, eye.z) + 0.1, eye.z)
			player.velocity = Vector3.ZERO
			player.look_dir((cam[2] as Vector3) - eye)
			await _wait(1.2)
			var st := await _frame_stats(3.0)
			st["cam"] = cam[0]
			st["estado"] = state
			rows.append(st)
			print("SLICE %s %s: %.2f ms prom (%.0f fps) p95 %.2f p99 %.2f max %.2f | dc %d obj %d prim %d | vram %.0f MB tex %.0f MB" % [state, cam[0],
					st["avg_ms"], 1000.0 / st["avg_ms"], st["p95_ms"], st["p99_ms"], st["max_ms"], st["draw_calls"], st["objects"], st["primitives"], st["video_mb"], st["texture_mb"]])
			await _shot("slice_%s_%s_%s" % [tag, cam[0], state])
		# recorrido completo caminando (peor caso de carga de sombras y culling al avanzar)
		player.global_position = Vector3(81.0, level.floor_y(81.0, 35.0) + 0.1, 35.0)
		player.look_dir(Vector3(0, -0.03, 1))
		await _wait(0.8)
		var t0 := Time.get_ticks_usec()
		var times := PackedFloat32Array()
		var last := t0
		while player.global_position.z < 64.0:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			player.global_position.z = 35.0 + (now - t0) / 1e6 * 2.4
			player.global_position.y = level.floor_y(81.0, player.global_position.z) + 0.1
		var ws := _stats_of(times)
		ws["cam"] = "recorrido_2.4_m_s"
		ws["estado"] = state
		rows.append(ws)
		print("SLICE %s recorrido: %.2f ms prom (%.0f fps) p95 %.2f p99 %.2f max %.2f (%d cuadros)" % [state, ws["avg_ms"], 1000.0 / ws["avg_ms"], ws["p95_ms"], ws["p99_ms"], ws["max_ms"], times.size()])
	var info := {"tag": tag, "resolucion": str(get_viewport().get_visible_rect().size), "gpu": RenderingServer.get_video_adapter_name(),
			"renderer": String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus")), "godot": Engine.get_version_info()["string"], "filas": rows}
	var f := FileAccess.open(ProjectSettings.globalize_path("res://").path_join("../renders/slice_%s.json" % tag), FileAccess.WRITE)
	f.store_string(JSON.stringify(info, "  "))
	f.close()


func _frame_stats(seconds: float) -> Dictionary:
	var times := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1e6)
	while last < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var d := _stats_of(times)
	d["draw_calls"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	d["objects"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	d["primitives"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	d["video_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	d["texture_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
	return d


func _stats_of(times: PackedFloat32Array) -> Dictionary:
	var arr := Array(times)
	arr.sort()
	var n := arr.size()
	var sum := 0.0
	for v in arr:
		sum += v
	return {"frames": n, "avg_ms": sum / maxf(1.0, n), "p50_ms": arr[int(n * 0.5)], "p95_ms": arr[mini(n - 1, int(n * 0.95))],
			"p99_ms": arr[mini(n - 1, int(n * 0.99))], "max_ms": arr[n - 1]}


func _test_mina640_setup() -> void:
	_start_play()
	await _wait(0.4)
	has_pack = true
	has_helmet = true
	in_mine = true
	_env_for(true)
	zone = 1
	ui_mode = ""
	mode = "play"
	level.mine.visible = true
	level.mine.ev["radio_spoke"] = true
	level.mine.ev["knock"] = true
	if level.base != null:
		level.base.visible = false
	player.global_position = level.center(27, 16) + Vector3(0, 0.2, 0)


func _test_mina640() -> void:
	if "--novsync" in args:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_start_play()
	await _wait(0.4)
	has_pack = true
	has_helmet = true
	in_mine = true
	_env_for(true)
	zone = 1
	ui_mode = ""
	mode = "play"
	objective = "Averigua qué pasó con la cuadrilla"
	level.mine.ev["radio_spoke"] = true          # la radio se prueba aparte (si no, el dialogo tapa las capturas)
	level.mine.ev["knock"] = true
	if level.base != null:
		level.base.visible = false
	var only := ""
	for a in args:
		if String(a).begins_with("solo="):
			only = String(a).substr(5)
	view_pitch = -0.05
	var views := [[27, 10.4, 180, "m_llegada"], [27, 10.6, 0, "m_jaula"], [26.2, 10.3, 90, "m_senalero"], [28.2, 10.3, -90, "m_estacion_e"],
			[27, 16, 180, "m_galeria_n"], [30.5, 14, -90, "m_taller"], [33.2, 15.4, 0, "m_taller_banco"], [34.5, 13.0, 135, "m_scoop"],
			[24.3, 17, 90, "m_comedor"], [21.6, 17.6, 90, "m_gruta"], [22.0, 16.6, -90, "m_comedor_e"], [27, 21.4, 180, "m_cruce"],
			[23.6, 23, 90, "m_refugio"], [33.5, 23.4, 0, "m_subest"], [37.2, 23, -90, "m_vent"], [34, 26.8, 180, "m_sumidero"],
			[21.5, 29.6, 0, "m_geologia"], [21.6, 29.0, 180, "m_geo_mesa"], [29.3, 34, -90, "m_polvorin"], [25.6, 37, 90, "m_g7_puerta"],
			[27, 19, 0, "m_tubos_1"], [27, 30, 180, "m_tubos_2"], [28.6, 14, 90, "m_tubos_3"], [23.4, 17, -90, "m_tubos_4"],
			[36.5, 23, 90, "m_tubos_5"], [26.4, 23.6, 45, "m_tubos_6"], [21.0, 37.0, 90, "m_tubos_7"],
			[32.6, 13.4, 10, "m_ph_banco"], [32.2, 15.0, 140, "m_ph_cemento"], [22.5, 16.3, -110, "m_ph_comedor"], [11.6, 36.6, 120, "m_ph_frente"]]
	for v in views:
		if only != "" and not String(v[3]).begins_with(only):
			continue
		await _view(v[0], v[1], v[2], v[3])
	# interfaz: mochila nueva y notas de papel
	if only == "" or only == "ui":
		for it in ["barra", "agua", "agua", "pila", "fusible", "cable", "cinta", "analizador", "gps", "cizalla", "carcasa", "picota"]:
			give(it)
		player.global_position = level.center(27, 16) + Vector3(0, 0.2, 0)
		player.yaw = PI
		player.lamp.visible = true
		await _wait(0.5)
		toggle_inv()
		await _wait(1.2)
		await _shot("ui_mochila_1")
		inv_move(1, 0)
		await _wait(0.6)
		await _shot("ui_mochila_1b")
		inv_pocket(1)
		await _wait(1.0)
		await _shot("ui_mochila_2")
		inv_pocket(2)
		await _wait(1.0)
		await _shot("ui_mochila_3")
		# combinar: pila + fusible = celda; la mochila 3D tiene que quedar igual que el inventario
		inv_pocket(1)
		await _wait(1.0)
		var n0 := bag_items.size()
		select_item("pila")
		inv_combine()
		select_item("fusible")
		inv_combine()
		await _wait(0.5)
		var vis := []
		for it in bag_items:
			vis.append(it[1])
		print("PRUEBA combinar: antes=%d despues=%d inventario=%s en_mochila=%s ok=%s" % [n0, bag_items.size(), pocket_items(pocket), vis, str(vis) == str(pocket_items(pocket))])
		await _shot("ui_mochila_comb")
		toggle_inv()
		await _wait(0.5)
		# rotulo del pecho de cada robot (la placa tiene que tapar todo el texto)
		for rn in ["TOPO-3", "CAPATAZ U-1"]:
			var rb = load("res://game/robot.gd").new()
			level.add_child(rb)
			rb.global_position = player.global_position + Vector3(0, -0.2, -2.5)
			rb.setup(level, rn, Color(0.42, 0.5, 0.55), 1.0)
			await _wait(0.2)
			var bn: Node3D = rb.body_node
			var cam := Camera3D.new()
			add_child(cam)
			cam.fov = 30.0
			cam.look_at_from_position(bn.to_global(Vector3(0.14, 1.12, 0.75)), bn.to_global(Vector3(0.14, 1.08, 0.29)))
			cam.current = true
			var lt := OmniLight3D.new()
			lt.omni_range = 3.0
			cam.add_child(lt)
			await _wait(0.3)
			await _shot("ui_rotulo_r_" + String(rn).left(4).to_lower())
			cam.queue_free()
			rb.queue_free()
			player.cam.current = true
		await _wait(0.6)
		var nn := 0
		for n in level.mine.find_children("*", "StaticBody3D", true, false):
			var dd = n.get_meta("inter", {})
			if dd.get("kind", "") == "note" and nn < 4:
				open_note(dd)
				await _wait(0.6)
				await _shot("ui_nota_%d" % nn)
				close_note()
				nn += 1
		if only == "ui":
			return
	if "rapido" in args:
		return
	# progresion (L02): el alimentador principal sigue bloqueado; se corta la malla y se cambia el fusible del
	# circuito auxiliar
	var mine = level.mine
	give("cizalla")
	if inventory.has("fusible"):
		take("fusible")
	if inventory.has("empalme"):
		take("empalme")
	mine._power_panel(self)      # sin tarjeta: candado de Litvak
	print("PRUEBA candado intacto: ", mine.get_node_or_null("candado") != null, " objetivo: ", objective)
	give("tarjeta_litvak")
	mine._power_panel(self)      # la tarjeta abre el candado y la puerta
	print("PRUEBA candado abierto: ", mine.ev.has("lock_open"))
	give("cable")
	give("cinta")
	for r in RECIPES:
		if r[2] == "empalme":
			take(r[0])
			take(r[1])
			give(r[2])
	await _wait(2.0)
	var mp: Node3D = mine.main_panel
	var meye: Vector3 = mp.global_position + Vector3(0.6, 0.9, 1.3)
	player.global_position = Vector3(meye.x, level.floor_y(meye.x, meye.z) + 0.1, meye.z)
	player.look_dir(mp.global_position + Vector3(0, 0.6, 0.1) - (meye + Vector3(0, 0.75, 0)))
	player.lamp.visible = true
	mine._power_panel(self)      # pone el puente y gira hacia el auxiliar
	await _wait(1.0)
	await _shot("alimentador_puente")
	await _wait(4.5)
	await _shot("cinematica_auxiliar")
	print("PRUEBA puente: ", mine.ev.has("jumper"), " objetivo: ", objective)
	var gab: Node3D = mine.get_node("gabinete_aux")
	var geye: Vector3 = gab.global_position + Vector3(0.9, 0.0, 2.2)
	player.global_position = Vector3(geye.x, level.floor_y(geye.x, geye.z) + 0.1, geye.z)
	player.velocity = Vector3.ZERO
	player.look_dir(gab.global_position + Vector3(-0.4, -0.3, 0.3) - (geye + Vector3(0, 0.15, 0)))
	await _wait(1.4)
	await _shot("gabinete_jaula")
	mine._aux_panel(self)        # corta la cadena con la cizalla
	await _wait(0.5)
	await _shot("gabinete_corte")
	await _wait(2.5)
	await _shot("gabinete_jaula_abierta")
	mine._aux_panel(self)        # abre la puerta del gabinete
	geye = gab.global_position + Vector3(0.3, 0.0, 1.25)
	player.global_position = Vector3(geye.x, level.floor_y(geye.x, geye.z) + 0.1, geye.z)
	player.look_dir(gab.global_position + Vector3(0, 0, 0.1) - (geye + Vector3(0, 0.15, 0)))
	await _wait(1.6)
	await _shot("gabinete_abierto")
	mine._aux_panel(self)        # palanca sin fusible: F1 vacio, ayuda
	print("PRUEBA sin fusible objetivo: ", objective)
	give("fusible_quemado")
	give("alambre_cobre")
	for r in RECIPES:
		if r[0] == "fusible_quemado" and r[1] == "alambre_cobre":
			take(r[0])
			take(r[1])
			give(r[2])
	print("PRUEBA fusible armado: ", inventory.has("fusible"))
	mine._aux_panel(self)        # pone el fusible y sube la palanca
	print("PRUEBA energia: ", mine.power, " luces de red: ", mine.plights.size())
	await _wait(6.0)
	print("PRUEBA puerta G7 abierta: ", mine.g7_col.disabled)
	for v in [[27, 16, 180, "m_galeria_n_luz"], [27, 21.4, 180, "m_cruce_luz"], [30.5, 14, -90, "m_taller_luz"], [37.2, 23, -90, "m_vent_luz"],
			[25.6, 37, 90, "m_g7_abierta"], [21.6, 37, 90, "m_g7"], [20.3, 37.4, 100, "m_caverna"], [17.5, 37.6, 80, "m_caverna_agua"], [16.0, 35.6, 200, "m_laguna"],
			[14.2, 37.6, 90, "m_barro"], [12.8, 37, 90, "m_frente"], [11.0, 36.3, 160, "m_perfo"], [10.0, 37.0, 90, "m_tapon"]]:
		if only != "" and v[3] != only:
			continue
		await _view(v[0], v[1], v[2], v[3])
	# picota y tapon
	has_pick = true
	give("picota")
	pickaxe = load("res://game/pickaxe.gd").new()
	pickaxe.setup(self, player.cam)
	var guard := 0
	while mine.plug_left() > 0 and guard < 40:
		for r in level._alive_rocks():
			if absf((r as Node3D).global_position.x - mine.plug_c.x) < 1.6 and (r as CollisionObject3D).collision_layer != 0:
				level.break_rock(r)
				break
		await _wait(1.6)
		guard += 1
	print("PRUEBA tapon abierto: ", mine.plug_open, " rocas: ", mine.plug_left())
	await _view(9.6, 37.0, 90, "m_grieta_boca")
	player.toggle_crouch()
	await _wait(0.6)
	for v in [[7.2, 37.0, 90, "m_grieta"], [4.5, 37.0, 90, "m_grieta_honda"], [3.0, 39.0, 180, "m_grieta_codo"], [3.0, 41.2, 180, "m_camara"]]:
		await _view(v[0], v[1], v[2], v[3])
	print("PRUEBA derrumbe detras: ", mine.crawl_fall)


## BETA TESTER (pedido del usuario 2026-11-16): cientos de acciones al azar en el nivel -640 -> teclas sueltas,
## abrir/cerrar mochila a mitad de animacion, notas encima de dialogos, picota contra todo, teletransportes a
## celdas al azar caminando contra muros. Revisa que el jugador no caiga del mundo ni quede trabado en un modo.
func _test_monkey() -> void:
	_start_play()
	await _wait(0.4)
	has_pack = true
	has_helmet = true
	in_mine = true
	_env_for(true)
	if level.base != null:
		level.base.visible = false
	level.mine.visible = true
	for it in ["barra", "agua", "pila", "fusible", "cable", "cinta", "analizador", "gps", "cizalla", "carcasa", "celda"]:
		give(it)
	has_pick = true
	give("picota")
	pickaxe = load("res://game/pickaxe.gd").new()
	pickaxe.setup(self, player.cam)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = int(Time.get_unix_time_from_system()) % 100000
	for a2 in args:
		if String(a2).begins_with("semilla="):
			rng2.seed = int(String(a2).substr(8))     # repetir una corrida exacta
	print("PRUEBA monkey semilla=", rng2.seed)
	var keys := [KEY_TAB, KEY_E, KEY_Q, KEY_C, KEY_F, KEY_M, KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_SPACE, KEY_ENTER, KEY_W, KEY_A, KEY_S, KEY_D, KEY_BACKSPACE, KEY_R, KEY_0, KEY_9]
	var inters := []
	for n in level.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter"):
			inters.append(n)
	var errs := []
	var stuck := 0
	var cells: Array = []
	for c in level.open_cells:
		if level.t(c.x, c.y) != "k":
			cells.append(c)
	for step in 700:
		var r := rng2.randf()
		if ui_mode == "menu":
			_key_ev(KEY_ESCAPE)             # en la pausa no se elige "Salir" al azar
		elif r < 0.45:
			_key_ev(keys[rng2.randi() % keys.size()])
		elif r < 0.6:
			player.s_move = Vector2(rng2.randf_range(-1, 1), rng2.randf_range(-1, 1))
			player.s_run = rng2.randf() < 0.4
			player.yaw += rng2.randf_range(-1.5, 1.5)
		elif r < 0.7 and not inters.is_empty():
			var n = inters[rng2.randi() % inters.size()]
			if is_instance_valid(n) and ui_mode == "" and String((n as Node).get_meta("inter", {}).get("kind", "")) != "deep":
				var src: Vector3 = (n as Node3D).global_position + Vector3(0, 0.3, 0)
				var dst: Vector3 = src + Vector3(rng2.randf_range(-1.2, 1.2), 0.0, rng2.randf_range(-1.2, 1.2))
				# junto a un muro el punto al azar podia quedar dentro de la roca y el jugador "caia bajo el piso"
				if level.rock_hit(src, dst) != null:
					dst = src
				player.global_position = dst
				player.velocity = Vector3.ZERO
				if mode == "play":
					interact(n)
		elif r < 0.78:
			var c: Vector2i = cells[rng2.randi() % cells.size()]
			player.global_position = level.center(c.x, c.y) + Vector3(0, 0.3, 0)
			player.velocity = Vector3.ZERO
		elif r < 0.85 and pickaxe != null:
			if not pickaxe.out:
				pickaxe.toggle()
			pickaxe.swing()
		elif r < 0.9 and ui_mode == "dialog":
			advance_dialog()
		else:
			player.toggle_crouch()
		await get_tree().process_frame
		if step % 4 == 0:
			await get_tree().physics_frame
		if zone != 1:
			break                          # se bajo a la zona 2: las celdas del -640 ya no sirven
		# chequeos (despues de teletransportarse dentro de un objeto solido el motor lo empuja: se espera un poco)
		if r >= 0.6 and r < 0.78:
			continue
		var pp: Vector3 = player.global_position
		var fy: float = level.floor_y(pp.x, pp.z)
		# bajando en la jaula del pique no es caerse (la semilla 44018 la toma y daba 190 falsos errores)
		if pp.y < fy - 1.5 and level.water_depth(pp) < 0.1 and not riding and mode != "cutscene":
			errs.append("cayo bajo el piso en %s (piso %.2f)" % [pp, fy])
			player.global_position = Vector3(pp.x, fy + 0.3, pp.z)
		if mode == "cutscene":
			continue                       # tomo la jaula al azar: el viaje es una escena legitima
		if mode != "play" and mode != "fading":
			errs.append("modo raro: " + mode)
			mode = "play"
		if ui_mode != "":
			stuck += 1
			if stuck > 160:
				errs.append("trabado en ui_mode=" + ui_mode)
				if ui_mode == "dialog":
					await _skip_dialog()
				elif ui_mode == "inv":
					toggle_inv()
				elif ui_mode == "note":
					close_note()
				elif ui_mode == "map":
					toggle_map()
				elif ui_mode == "menu":
					toggle_menu()
				stuck = 0
		else:
			stuck = 0
	player.s_move = Vector2.ZERO
	print("PRUEBA monkey errores=", errs.size())
	for e in errs.slice(0, 20):
		print("  ", e)
	print("PRUEBA monkey estado final ui=", ui_mode, " modo=", mode, " zona=", zone)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	get_viewport().get_texture().get_image().save_png(out.path_join("juego_%s.png" % name))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _skip_dialog() -> void:
	var guard := 0
	while ui_mode == "dialog" and guard < 60:
		advance_dialog()
		guard += 1
		await get_tree().process_frame


func _view(cx: float, cz: float, yaw_deg: float, name: String, lamp := true) -> void:
	player.global_position = Vector3(cx * level.CELL, level.floor_y(cx * level.CELL, cz * level.CELL) + 0.2, cz * level.CELL)
	player.velocity = Vector3.ZERO
	player.yaw = deg_to_rad(yaw_deg)
	player.pitch = view_pitch
	player.lamp.visible = lamp
	await _wait(0.7)
	var p: Vector3 = player.global_position
	await _wait(0.6)
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	print("PRUEBA vista %s: celda=%s tipo=%s en_piso=%s fps=%d draw_calls=%d objetos=%d" % [name, level.cell_of(p), level.type_at(p), player.is_on_floor(), Engine.get_frames_per_second(), dc, ob])
	await _shot(name)


## Vistas de cada punto del documento Bugs.docx (2026-11-13). Prefijo de archivo: juego_bug_<n>.png
## --bugs solo=<nombre> limita a una vista; --bugs vistas = sin mochila ni robot.
func _bugs_test() -> void:
	_start_play()
	await _wait(0.6)
	var only := ""
	for a in args:
		if String(a).begins_with("solo="):
			only = String(a).substr(5)
	# [ojo, yaw, pitch, nombre]  (yaw 0 mira a -z, PI a +z, -PI/2 a +x, PI/2 a -x)
	var views := [
		[Vector3(2.75, 1.62, 3.05), 0.0, -0.35, "casillero_doc"], [Vector3(3.4, 1.5, 4.5), 0.25, -0.75, "botas"],
		[Vector3(6.4, 1.6, 3.5), 0.0, -0.1, "chaquetas"], [Vector3(12.2, 1.5, 5.3), 0.0, -0.95, "mesa"],
		[Vector3(14.95, 1.6, 4.3), -PI * 0.5 + 0.35, -0.75, "lavaplatos"], [Vector3(14.5, 1.5, 6.9), -PI * 0.5 - 0.6, -0.55, "banco"],
		[Vector3(14.4, 0.9, 6.6), -PI * 0.5 - 0.5, -0.35, "banco_bajo"], [Vector3(15.0, 1.5, 8.0), -PI * 0.5 + 0.5, -0.35, "banco_caja"],
		[Vector3(12.4, 1.6, 7.9), PI + 0.3, -0.55, "tarro_carton"], [Vector3(11.6, 2.1, 10.9), PI, 0.35, "carteles_tubos"],
		[Vector3(3.6, 1.35, 7.6), PI * 0.5, -0.05, "ventilacion"], [Vector3(12.2, 1.55, 2.75), PI, -0.6, "sillas"],
		[Vector3(11.3, 1.2, 4.2), -PI * 0.5, -0.3, "sillas_lado"],
		[Vector3(5.6, 1.9, 10.3), PI, 0.3, "reloj"], [Vector3(12.9, 1.5, 18.9), PI + 0.4, -0.35, "tubos_caja"],
		[Vector3(9.0, 1.6, 11.45), PI, 0.0, "jaula"], [Vector3(8.6, 1.6, 11.6), PI - 0.35, 0.0, "jaula_lado"],
		[Vector3(15.0, 1.7, 17.2), PI, -0.75, "brocal"], [Vector3(10.0, 1.6, -10.6), -PI * 0.5, -0.05, "pas_plano"],
		[Vector3(10.3, 1.6, -14.0), PI * 0.12, -0.7, "pas_cuneta"], [Vector3(10.0, 1.6, -16.0), -PI * 0.5 + 0.3, 0.0, "pas_cercha"], [Vector3(7.5, 1.5, 3.0), 0.0, -0.12, "chaquetas_cerca"]]
	for v in views:
		if only != "" and v[3] != only:
			continue
		player.global_position = v[0] - Vector3(0, 1.62, 0)
		player.velocity = Vector3.ZERO
		player.yaw = v[1]
		player.pitch = v[2]
		player.lamp.visible = false
		await _wait(0.8)
		await _shot("bug_" + v[3])
	# casillero 01 abierto (documento rojo sobre la repisa)
	if only == "" or only == "casillero_doc":
		for sb in level.base.find_children("*", "StaticBody3D", true, false):
			var info = sb.get_meta("inter", {})
			if info is Dictionary and String(info.get("name", "")).contains("SUPERVISOR"):
				player.global_position = Vector3(2.75, 0.0, 3.25)
				player.yaw = 0.0
				player.pitch = -0.3
				interact(sb)
				await _wait(1.6)
				_skip_dialog()
				await _wait(0.3)
				await _shot("bug_casillero_abierto")
				interact(sb)
				ui_mode = ""
				await _wait(0.5)
				break
	if "vistas" in args:
		return
	# mochila abierta: los tres bolsillos
	if only == "" or only == "mochila":
		has_pack = true
		for id in ["barra", "agua", "analizador", "gps", "pila"]:
			give(id)
		player.global_position = Vector3(9.0, 0.1, 7.0)
		player.yaw = 0.0
		player.pitch = 0.0
		toggle_inv()
		await _wait(0.9)
		for k in 3:
			inv_pocket(k)
			await _wait(0.7)
			await _shot("bug_mochila_%d" % k)
		toggle_inv()
		await _wait(0.5)
	# robot que ordena cajas: vista general cada cierto tiempo y una charla en medio
	if only == "" or only == "robot":
		var cam := Camera3D.new()
		add_child(cam)
		cam.global_position = Vector3(9.6, 2.6, 10.6)
		cam.look_at(Vector3(6.6, 0.4, 9.2))
		cam.fov = 70
		cam.current = true
		for k in 8:
			await _wait(5.0 if k > 0 else 0.5)
			var r = level.robots["mula"]
			print("PRUEBA robot t=%d pos=%s estado=%s cajas_ordenadas=%d" % [k, r.global_position, r.get("job_state"), r.get("done_n")])
			await _shot("bug_robot_%d" % k)
		cam.current = false
		player.cam.current = true
		var mula = level.robots["mula"]
		var away: Vector3 = (Vector3(9.0, 0, 7.0) - mula.global_position).normalized()
		player.global_position = mula.global_position + away * 1.7
		player.velocity = Vector3.ZERO
		player.look_dir(mula.global_position + Vector3(0, 1.2, 0) - player.cam.global_position)
		var p0: Vector3 = mula.global_position
		_talk("mula", mula)
		await _wait(3.0)
		print("PRUEBA robot hablando: se_movio=%.3f talking=%s" % [mula.global_position.distance_to(p0), mula.talking])
		await _shot("bug_robot_habla")
		_skip_dialog()
		await _wait(4.0)
		print("PRUEBA robot tras charla: se_movio=%.3f estado=%s" % [mula.global_position.distance_to(p0), mula.get("job_state")])
		# el jugador mira al robot mientras carga (contorno de foco) hasta que termina; ninguna caja debe quedar marcada
		player.global_position = Vector3(10.6, 0.1, 6.2)     # fuera del camino del robot
		var guard := 0
		while mula.job_state != "listo" and guard < 200:
			set_focus(null, mula.talk_body)
			await _wait(0.5)
			guard += 1
		set_focus(mula.talk_body, null)
		var marked := 0
		for step in mula.job:
			for mi in (step[0] as Node).find_children("*", "MeshInstance3D", true, false) + [step[0]]:
				if mi is MeshInstance3D and (mi as MeshInstance3D).get_layer_mask_value(OUTLINE_LAYER):
					marked += 1
		print("PRUEBA robot termino: estado=%s cajas=%d cajas_con_contorno=%d" % [mula.job_state, mula.done_n, marked])
		_talk("mula", mula)
		await _wait(0.5)
		print("PRUEBA robot dialogo final: %s" % [dlg_lines[0] if dlg_lines.size() > 0 else "?"])
		# el relato de PERFO-2 ya se conto en la primera charla: al terminar las cajas no debe repetirse
		var repite := false
		for l in dlg_lines:
			if String(l).contains("PERFO-2"):
				repite = true
		print("PRUEBA robot relato_repetido=%s lineas_finales=%d ya_contado=%s" % [repite, dlg_lines.size(), mula_told])
		await _shot("bug_robot_final")
		_skip_dialog()


func _test_torso() -> void:
	# entrar caminando al pozo inundado (celdas D): agua al tobillo -> rodilla -> torso
	# (nivel -640 rehecho) desde la orilla seca de la caverna hacia el hoyo del paso inundado (celda 17,38)
	player.global_position = Vector3(17 * level.CELL, 0.3, 36.0 * level.CELL)
	player.yaw = PI
	player.pitch = -0.2
	player.lamp.visible = true
	player.s_move = Vector2(0, -1)
	var seen := {}
	for i in 40:
		await _wait(0.25)
		seen[depth_band] = true
		if i % 4 == 0:
			print("PRUEBA vadeo z=%.1f prof=%.2f banda=%d vel=%.2f mult=%.2f vadeo_db=%.0f" % [player.global_position.z / level.CELL, depth, depth_band,
					Vector2(player.velocity.x, player.velocity.z).length(), player.wmul, wade_player.volume_db])
		if depth_band == 3 and i > 20:
			break
	print("PRUEBA bandas vistas=", seen.keys())
	await _shot("torso")
	# quieto en agua al torso: sin pasos, sin ondas nuevas, sin vadeo
	player.s_move = Vector2.ZERO
	await _wait(1.0)
	var r0 := rip_i
	var s0 := steps_n
	await _wait(4.0)
	print("PRUEBA quieto torso: ondas_nuevas=%d pasos=%d vadeo_db=%.0f banda=%d" % [rip_i - r0, steps_n - s0, wade_player.volume_db, depth_band])
	# empujar contra la pared en el agua: tampoco debe sonar
	player.yaw = PI * 0.5
	player.s_move = Vector2(0, -1)
	await _wait(2.5)
	var s1 := steps_n
	var r1 := rip_i
	await _wait(2.0)
	print("PRUEBA contra pared en agua: vel_real=%.2f pasos=%d ondas=%d vadeo_db=%.0f" % [player.real_hs, steps_n - s1, rip_i - r1, wade_player.volume_db])
	# salir caminando hacia atras
	player.yaw = 0.0
	player.s_move = Vector2(0, -1)
	await _wait(5.0)
	print("PRUEBA salida del agua: banda=%d vadeo_db=%.0f" % [depth_band, wade_player.volume_db])
	player.s_move = Vector2.ZERO


func _test_agua() -> void:
	# caminar por el barro hacia el agua y mirar atras
	# (nivel -640 rehecho) del barro de la caverna hacia el paso inundado, caminando al oriente
	player.global_position = Vector3(13.2 * level.CELL, 0.3, 37.6 * level.CELL)
	player.yaw = -PI * 0.5
	player.pitch = -0.95
	player.lamp.visible = true
	player.s_move = Vector2(0, -1)
	await _wait(4.2)
	print("PRUEBA huellas=%d tipo=%s" % [prints.size(), level.type_at(player.global_position)])
	await _wait(2.6)
	print("PRUEBA en_agua=%s y=%.2f ondas=%d" % [in_water(), player.global_position.y, rip_i])
	await _shot("vadeo")
	player.s_move = Vector2.ZERO
	await _view(15.4, 37.6, 90.0, "huellas", true)
	player.global_position = Vector3(41.0, 0.2, 112.8)
	player.pitch = -1.25
	await _wait(0.4)
	await _shot("huellas_cerca")
	await _view(17.0, 36.4, 0.0, "laguna", true)
	toggle_menu()
	menu_key(KEY_S)
	menu_key(KEY_A)
	menu_key(KEY_A)
	await _wait(0.3)
	print("PRUEBA menu: modo=%s sonidos=%.1f bus_db=%.1f" % [ui_mode, vol_sfx, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))])
	await _shot("menu")
	menu_key(KEY_D)
	menu_key(KEY_D)
	toggle_menu()
	get_tree().quit()
	return


func _autotest() -> void:
	player.scripted = true
	for a in args:
		if String(a).begins_with("--clip="):
			# (24-11) tomas sin interfaz para el video de TikTok (game/clips.gd)
			await load("res://game/clips.gd").new().run(self, String(a).substr(7))
			get_tree().quit()
			return
	if "--cambios" in args:
		await _test_cambios()
		get_tree().quit()
		return
	if "--gps" in args:
		await _test_gps()
		get_tree().quit()
		return
	if "--huellas" in args:
		await _test_huellas()
		get_tree().quit()
		return
	if "--objetivos" in args:
		await _test_objetivos()
		get_tree().quit()
		return
	if "--orden" in args:
		await _test_orden()
		get_tree().quit()
		return
	if "--pasillo" in args:
		await _test_pasillo()
		get_tree().quit()
		return
	if "--vr" in args and vr != null:
		await vr.run_test()
		get_tree().quit()
		return
	if "--mina640" in args:
		await _test_mina640()
		get_tree().quit()
		return
	if "--scoop" in args:
		await _test_mina640_setup()
		level.mine.power_on(self)
		await _wait(5.0)
		var sc: Node3D = null
		for n in level.mine.get_children():
			if n.has_meta("prop") and n.get_meta("prop") == "scoop":
				sc = n
		print("PRUEBA scoop: ", sc.global_position if sc != null else "NO HAY")
		var cam := Camera3D.new()
		add_child(cam)
		cam.current = true
		var sp: Vector3 = sc.global_position
		for v in [[Vector3(4.5, 2.4, 4.0), "scoop_a"], [Vector3(-4.5, 2.0, 3.5), "scoop_b"], [Vector3(0.5, 2.6, -5.0), "scoop_c"], [Vector3(2.8, 1.5, 1.6), "scoop_d"]]:
			cam.global_position = sp + v[0]
			cam.look_at(sp + Vector3(0, 1.0, 0))
			await _wait(0.4)
			await _shot(v[1])
		get_tree().quit()
		return
	if "--gotas" in args:
		await _test_mina640_setup()
		player.global_position = level.center(27, 16) + Vector3(0, 0.2, 0)
		player.yaw = PI
		player.pitch = -0.05
		player.lamp.visible = true
		await _wait(1.0)
		for k in 3:
			ui.droplet()
		play("gota_casco_1", -9.0)
		for k in 5:
			await _wait(0.12 if k == 0 else 0.45)
			await _shot("gotas_%d" % k)
		get_tree().quit()
		return
	if "--obra" in args:
		await _test_obra()
		get_tree().quit()
		return
	if "--vistas" in args:
		# inspeccion libre: -- --autotest --vistas v=x,y,z,mirax,miray,miraz,nombre [luz] (metros; se puede repetir v=)
		var arriba := "arriba" in args          # estacion de arriba y pasillo de acceso (sin bajar a la mina)
		if arriba:
			_start_play()
			await _wait(1.5)
			has_pack = true
			has_helmet = true
			mode = "play"
			ui_mode = ""
		else:
			await _test_mina640_setup()
		await _wait(1.5)
		if "luz" in args:
			level.mine.power_on(self)
			await _wait(5.0)
		for a in args:
			if not String(a).begins_with("v="):
				continue
			var q := String(a).substr(2).split(",")
			var eye := Vector3(float(q[0]), float(q[1]), float(q[2]))
			player.global_position = Vector3(eye.x, (eye.y - 1.6) if arriba else level.floor_y(eye.x, eye.z) + 0.1, eye.z)
			player.velocity = Vector3.ZERO
			if "rel" in args:       # (19-11) alturas relativas al piso: la del ojo y la del punto mirado
				eye.y = level.floor_y(eye.x, eye.z) + float(q[1])
				q[4] = str(level.floor_y(float(q[3]), float(q[5])) + float(q[4]))
			player.look_dir(Vector3(float(q[3]), float(q[4]), float(q[5])) - eye)
			player.lamp.visible = not ("sinlampara" in args)
			if "abrir" in args:
				for nd in level.base.find_children("*__puerta", "Node3D", true, false):
					if (nd as Node3D).global_position.distance_to(eye) < 2.5:
						(nd as Node3D).rotation.y = 1.6
			await _wait(1.0)
			await _shot("v_" + q[6])
			if "malla" in args:
				# vertices reales de la roca cerca del punto mirado, en una franja de altura
				var tgt := Vector3(float(q[3]), float(q[4]), float(q[5]))
				var seen := {}
				for nd in level.get_children():
					if not (nd is MeshInstance3D) or (nd as MeshInstance3D).material_override != level.mats["terrain"]:
						continue
					var av: PackedVector3Array = (nd as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for i in range(0, av.size(), 3):
						var c3: Vector3 = (av[i] + av[i + 1] + av[i + 2]) / 3.0
						if Vector2(c3.x - tgt.x, c3.z - tgt.z).length() < 1.3 and c3.y > 0.9 and c3.y < 1.4:
							var k3 := "%.2f,%.2f,%.2f | %.2f,%.2f,%.2f | %.2f,%.2f,%.2f" % [av[i].x, av[i].y, av[i].z, av[i + 1].x, av[i + 1].y, av[i + 1].z, av[i + 2].x, av[i + 2].y, av[i + 2].z]
							if not seen.has(k3):
								seen[k3] = true
								print("TRI ", k3)
			if "quien" in args:
				# que hay en el centro de la vista: choque fisico y mallas visibles cuyo volumen contiene ese punto
				var cam := get_viewport().get_camera_3d()
				var fr := cam.global_position
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(fr, fr - cam.global_transform.basis.z * 12.0))
				print("QUIEN ", q[6], ": ", hit.get("position"), " ", hit.get("collider"))
				for k in range(1, 40):
					var pt: Vector3 = fr - cam.global_transform.basis.z * (k * 0.15)
					for nd in level.find_children("*", "GeometryInstance3D", true, false):
						var gi := nd as GeometryInstance3D
						if not gi.is_visible_in_tree():
							continue
						var bb: AABB = gi.global_transform * gi.get_aabb()
						if bb.size.length() < 6.0 and bb.grow(0.02).has_point(pt):
							print("   a %.2f m: %s (%s) padre=%s tam=%s" % [k * 0.15, gi.name, gi.get_class(), gi.get_parent().name, bb.size])
		get_tree().quit()
		return
	if "--slice" in args:
		# REVISION ARTISTICA 04: medicion y capturas de la galeria de transporte norte (estacion -640 -> cruce 4)
		# con camaras fijas, para comparar antes/despues. tag=<nombre> separa los archivos de cada corrida.
		await _slice_bench()
		get_tree().quit()
		return
	if "--viaje" in args:
		# viaje en la jaula: arriba, rejas cerrandose, bajando, llegada al -640 (capturas en el camino)
		mode = "play"
		_start_play()
		await _wait(1.0)
		player.global_position = Vector3(12.6, 0.1, 16.1)
		player.velocity = Vector3.ZERO
		player.look_dir(Vector3(15.0, 1.4, 19.5) - Vector3(12.6, 1.7, 16.1))
		player.lamp.visible = true
		await _wait(0.8)
		await _shot("pique")
		player.global_position = Vector3(15.0, 0.1, 16.4)
		player.yaw = PI
		player.pitch = -0.05
		player.lamp.visible = true
		await _wait(0.8)
		await _shot("viaje_0_arriba")
		_descend()
		for st in [[2.2, "viaje_1_timbre"], [2.2, "viaje_2_reja"], [1.6, "viaje_3_puerta"], [3.5, "viaje_4_bajando"], [8.0, "viaje_5_llegando"], [5.0, "viaje_6_abierta"]]:
			await _wait(st[0])
			await _shot(st[1])
		for i in 40:
			await _wait(0.5)
			if mode == "play":
				break
		print("PRUEBA viaje: en_mina=%s modo=%s pos=%s" % [in_mine, mode, player.global_position])
		await _wait(0.5)
		await _shot("viaje_7_sale")
		get_tree().quit()
		return
	if "--orden" in args:
		# (19-11) los dos tableros en otro orden: primero todo el auxiliar, despues el principal; y cortar la jaula
		# antes de poner el puente. Los avisos no deben pedir lo que ya esta hecho.
		await _test_mina640_setup()
		await _wait(1.0)
		var mn = level.mine
		var say := func(tag: String):
			print("ORDEN %s | objetivo: %s | aviso: %s" % [tag, objective, ui.toast_text])
		give("cizalla")
		mn._aux_panel(self); say.call("A1 corta jaula")
		await _wait(2.0)
		mn._aux_panel(self); say.call("A2 abre gabinete")
		mn._aux_panel(self); say.call("A3 palanca sin fusible")
		give("fusible_quemado")
		mn._aux_panel(self); say.call("A3b solo cartucho")
		give("fusible")
		mn._aux_panel(self); say.call("A4 pone fusible sin puente ni tarjeta")
		mn._aux_panel(self); say.call("A5 palanca otra vez")
		mn._power_panel(self); say.call("B1 principal sin tarjeta")
		give("tarjeta_litvak")
		give("empalme")
		mn._power_panel(self); say.call("B2 tarjeta (ya con puente armado)")
		await _wait(2.5)
		mn._power_panel(self); say.call("B3 pone puente")
		mn._aux_panel(self); say.call("A6 sube palanca")
		print("ORDEN energia=", mn.power)
		get_tree().quit()
		return
	if "--bajada" in args:
		# (18-11) agujero, bajada por la escalera, caida y llegada a la zona 2 (capturas en el camino)
		await _test_mina640_setup()
		await _wait(1.5)
		var hp: Vector3 = level.mine.deep_hole
		player.global_position = Vector3(hp.x + 2.6, level.floor_y(hp.x + 2.6, hp.z - 1.2) + 0.1, hp.z - 1.2)
		player.look_dir(hp + Vector3(0, -0.6, 0) - (player.global_position + Vector3(0, 1.6, 0)))
		player.lamp.visible = true
		await _wait(2.0)
		await _shot("agujero_borde")
		player.global_position = Vector3(hp.x + 0.9, level.floor_y(hp.x + 0.9, hp.z + 0.6) + 0.1, hp.z + 0.6)
		player.look_dir(hp + Vector3(0, -4.0, 0) - (player.global_position + Vector3(0, 1.6, 0)))
		await _wait(1.0)
		await _shot("agujero_asomado")
		player.global_position = Vector3(hp.x + 0.5, level.floor_y(hp.x + 0.5, hp.z + 0.9) + 0.1, hp.z + 0.9)
		player.look_dir(hp + Vector3(0, -9.0, -0.3) - (player.global_position + Vector3(0, 1.6, 0)))
		await _wait(0.8)
		await _shot("agujero_cenital")
		go_deep()
		while ladder_y < 2.5:
			await get_tree().process_frame
		await _shot("bajada_1")
		var pitch0: float = player.pitch
		player.pitch = 1.2
		await _wait(0.2)
		await _shot("bajada_arriba")
		player.pitch = pitch0
		while ladder_y < 4.5:
			await get_tree().process_frame
		player.yaw += 1.4
		await _wait(0.2)
		await _shot("bajada_pared")
		player.yaw -= 1.4
		while ladder_y < 6.0:
			await get_tree().process_frame
		await _shot("bajada_2")
		while not ladder_fall:
			await get_tree().process_frame
		await _wait(0.5)
		await _shot("caida")
		while mode != "play" or zone != 2:
			await get_tree().process_frame
		await _wait(1.0)
		await _shot("fondo_cuerpos")
		player.look_dir(Vector3(1, -0.6, 0.5))
		await _wait(0.6)
		await _shot("fondo_cuerpos_2")
		var nb := 0
		for bd in z2_bodies:
			var bp: Vector3 = (bd as Node3D).global_position
			var ep: Vector3 = bp + Vector3(1.4, 0, 1.0)
			player.global_position = Vector3(ep.x, level.floor_y(ep.x, ep.z) + 0.1, ep.z)
			player.look_dir(bp + Vector3(0, 0.2, 0) - (player.global_position + Vector3(0, 1.6, 0)))
			await _wait(0.5)
			await _shot("cuerpo_%d" % nb)
			nb += 1
		print("PRUEBA bajada zona=%d modo=%s" % [zone, mode])
		get_tree().quit()
		return
	if "--jaula" in args:
		await _test_mina640_setup()
		await _wait(1.0)
		player.lamp.visible = true
		for v in [[Vector3(81, 1.65, 31.5), Vector3(81, 2.2, 26.8), "jaula_0"], [Vector3(81.2, 1.6, 30.0), Vector3(81, 7.5, 26.8), "jaula_arriba"],
				[Vector3(81.4, 1.6, 29.2), Vector3(81, -2.0, 26.8), "jaula_pozo"], [Vector3(84.5, 1.7, 33.0), Vector3(81, 3.5, 27.0), "jaula_lado"],
				[Vector3(81.0, 1.6, 29.0), Vector3(81, 9.0, 27.6), "jaula_cenit"]]:
			player.global_position = v[0] - Vector3(0, 1.6, 0)
			player.velocity = Vector3.ZERO
			var to: Vector3 = v[1] - v[0]
			player.yaw = atan2(-to.x, -to.z)
			player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			await _wait(0.8)
			await _shot(v[2])
		player.global_position = level.center(27, 13)
		await _wait(16.0)
		print("PRUEBA jaula se va: y=%.2f reja_y=%.2f luz=%s" % [level.mine.cage_node.global_position.y, level.mine.station_gate.position.y, level.mine.cage_light.visible])
		player.global_position = Vector3(81, 0.1, 31.5)
		player.yaw = 0.0
		player.pitch = 0.35
		await _wait(0.8)
		await _shot("jaula_se_fue")
		get_tree().quit()
		return
	if "--casco" in args:
		await _test_mina640_setup()
		await _wait(1.0)
		var hp: Vector3 = level.mine.falling_helmet.global_position
		player.global_position = Vector3(97.5, level.floor_y(97.5, 41.5) + 0.1, 41.5)
		player.velocity = Vector3.ZERO
		var to: Vector3 = hp - (player.global_position + Vector3(0, 1.6, 0))
		player.yaw = atan2(-to.x, -to.z) + 0.6
		player.pitch = -0.1
		player.lamp.visible = true
		await _wait(0.8)
		await _shot("casco_0")
		player.yaw -= 0.6
		player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		await _wait(0.6)
		await _shot("casco_1")
		await _wait(0.5)
		await _shot("casco_2")
		await _wait(2.0)
		await _shot("casco_3")
		print("PRUEBA casco: cayo=%s golpes=%d pos=%s" % [str(level.mine.ev.has("helmet")), level.mine._helmet_hits, str(level.mine.falling_helmet.global_position)])
		get_tree().quit()
		return
	if "--flotando" in args:
		await _test_mina640_setup()
		await _wait(1.0)
		await load("res://game/qa_flota.gd").new().run(self, not ("sinfotos" in args))
		get_tree().quit()
		return
	if "--solapes" in args:
		# (25-11 b) objetos chicos metidos uno dentro de otro (termo con lata, termo con libreta...)
		_start_play()
		await _wait(1.5)
		var objs := []
		for n in level.find_children("*", "Node3D", true, false):
			if not (n.has_meta("prop") or n.has_meta("ph")):
				continue
			if n.get_parent() != null and (n.get_parent().has_meta("prop") or n.get_parent().has_meta("ph")):
				continue
			var ab := AABB()
			var first := true
			var ms: Array = n.find_children("*", "MeshInstance3D", true, false)
			if n is MeshInstance3D:
				ms.append(n)
			for mi: MeshInstance3D in ms:
				if not mi.is_visible_in_tree():
					continue
				var wb: AABB = mi.global_transform * mi.get_aabb()
				ab = wb if first else ab.merge(wb)
				first = false
			if first or ab.size.x > 0.6 or ab.size.z > 0.6 or ab.size.y > 1.4:
				continue
			objs.append([n, ab])
		var hits := 0
		for i in objs.size():
			for j in range(i + 1, objs.size()):
				var a: AABB = objs[i][1]
				var b2: AABB = objs[j][1]
				if not a.intersects(b2):
					continue
				var it := a.intersection(b2)
				var va := maxf(a.get_volume(), 1e-6)
				var vb := maxf(b2.get_volume(), 1e-6)
				var k := it.get_volume() / minf(va, vb)
				if k > 0.12 and it.size.y > 0.01:
					hits += 1
					var na: Node = objs[i][0]
					var nb: Node = objs[j][0]
					print("SOLAPE %.0f%%  %s @%s  <->  %s" % [k * 100.0, String(na.get_meta("prop", na.get_meta("ph", ""))), str(a.get_center().snapped(Vector3.ONE * 0.01)), String(nb.get_meta("prop", nb.get_meta("ph", "")))])
		print("PRUEBA solapes: objetos=%d solapes=%d" % [objs.size(), hits])
		get_tree().quit()
		return
	if "--r05" in args:
		await _test_r05()
		get_tree().quit()
		return
	if "--zfight" in args:
		# (25-11) analisis de caras coplanares que parpadean (game/qa_zfight.gd)
		_start_play()
		await _wait(2.0)
		await load("res://game/qa_zfight.gd").new().run(self)
		get_tree().quit()
		return
	if "--monkey" in args:
		await _test_monkey()
		get_tree().quit()
		return
	if "--detalles" in args:
		_start_play()
		await _wait(0.5)
		for v in [[Vector3(12.2, 1.45, 5.0), 0.0, -0.9, "det_mesa"], [Vector3(12.9, 0.25, 4.95), 0.0, 0.5, "det_chicle"],
				[Vector3(12.9, 1.6, 10.6), PI, -0.25, "det_filtracion"], [Vector3(6.2, 1.9, 10.4), PI, 0.25, "det_reloj"],
				[Vector3(10.4, 1.9, 6.2), PI * 0.9, -0.15, "det_robot"], [Vector3(4.0, 1.6, 4.6), PI * 0.5 + 0.3, -0.1, "det_corcho"],
				[Vector3(13.5, 1.6, 10.0), 0.6, -0.6, "det_huellas"], [Vector3(14.6, 1.6, 8.0), -PI * 0.5, -0.5, "det_banco"]]:
			player.global_position = v[0] - Vector3(0, 1.62, 0)
			player.velocity = Vector3.ZERO
			player.yaw = v[1]
			player.pitch = v[2]
			player.scripted = true
			await _wait(0.8)
			await _shot(v[3])
		level.base.ev_t = 0.0
		level.base.ev_i = 3
		player.global_position = Vector3(12.0, 0.1, 7.6)
		player.yaw = PI * 0.75
		player.pitch = 0.1
		await _wait(0.4)
		level.base.ev_t = 0.0
		await _wait(0.5)
		await _shot("evento_retumbo")
		get_tree().quit()
		return
	if "--perfo" in args:
		_start_play()
		await _wait(0.5)
		in_mine = true
		has_helmet = true
		_env_for(true)
		player.global_position = Vector3(50.3, level.floor_y(50.3, 141.0) + 0.1, 141.0)
		player.lamp.visible = true
		var torso: Vector3 = level.perfo_body.to_global(Vector3(0, 1.15, 0))
		var cam := Camera3D.new()
		add_child(cam)
		cam.fov = 60
		cam.current = true
		var fill := SpotLight3D.new()           # la lampara del casco del jugador, apuntando al robot
		fill.light_color = Color(1.0, 0.9, 0.75)
		fill.light_energy = 2.5
		fill.spot_range = 8.0
		fill.spot_angle = 35.0
		cam.add_child(fill)
		for v in [[Vector3(0.3, 1.5, -2.3), "perfo_frente"], [Vector3(-2.0, 1.1, -0.2), "perfo_lado"], [Vector3(1.0, 0.8, -1.1), "perfo_cerca"],
				[Vector3(1.6, 1.0, 0.6), "perfo_hombro"]]:
			cam.global_position = torso + (v[0] as Vector3)
			cam.look_at(torso + Vector3(0, -0.15, 0.2))
			await _wait(1.4)
			await _shot(v[1])
		get_tree().quit()
		return
	if "--voz" in args:
		_start_play()
		await _wait(0.5)
		var cap = level.robots["capataz"]
		# el jugador queda a un costado-atras del robot para forzar un giro grande
		var back: Vector3 = -cap.global_transform.basis.z
		player.global_position = cap.global_position + (back + cap.global_transform.basis.x).normalized() * 1.6 + Vector3(0, 0.1, 0)
		player.look_dir(cap.global_position + Vector3(0, 1.4, 0) - player.cam.global_position)
		var y0: float = cap.rotation.y
		_talk("capataz", cap)
		for k in 8:
			await _wait(0.25)
			print("PRUEBA giro t=%.2f yaw=%.2f girando=%s cara=%.2f" % [0.25 * (k + 1), cap.rotation.y, cap.rt_active, cap.visor.emission_energy_multiplier])
			if k == 1:
				await _shot("giro_capataz_a")
		await _shot("giro_capataz_b")
		for k in 5:
			await _wait(1.2 if k > 0 else 0.6)
			print("PRUEBA voz linea=%d sonando=%s nivel=%.2f pitidos=%s vel_texto=%.1f" % [dlg_i, voice_level() >= 0.0, voice_level(), not ui.dlg_voiced, ui.dlg_rate])
			await _shot("voz_capataz_%d" % k)
			advance_dialog()        # 1er E: completa el texto (la voz sigue)
			advance_dialog()        # 2do E: corta y pasa a la siguiente
		while ui_mode == "dialog":
			advance_dialog()
			await get_tree().process_frame
		await _wait(0.2)
		print("PRUEBA voz al cerrar: sonando=%s" % (voice_level() >= 0.0))
		for k in 10:
			await _wait(0.5)
			print("PRUEBA cara callado=%.2f" % cap.visor.emission_energy_multiplier)
			print("PRUEBA giro vuelta t=%.1f yaw=%.2f (inicial %.2f) talking=%s girando=%s pausa=%.2f espera=%.2f" % [0.5 * (k + 1), cap.rotation.y, y0, cap.talking, cap.rt_active, cap.rt_pause, cap.home_wait])
		await _shot("giro_capataz_vuelta")
		get_tree().quit()
		return
	if "--bugs" in args:
		gstep = 7                   # la puerta del guardia ya esta abierta: MULA-7 trabaja
		await _bugs_test()
		get_tree().quit()
		return
	if "--galeria" in args:
		_start_play()
		await _wait(0.5)
		# [x, z, yaw, pitch, nombre, lampara, en_mina] en metros
		var shots := [
			[2.7, 11.4, -45.0, -0.05, "g_sala_general_so", false, false], [15.2, 6.7, 120.0, -0.05, "g_sala_general_ne", false, false],
			[15.4, 11.4, 45.0, -0.08, "g_sala_general_se", false, false], [2.6, 2.6, -135.0, -0.05, "g_sala_general_no", false, false],
			[4.6, 5.6, 10.0, -0.12, "g_casilleros", false, false], [12.2, 6.2, 0.0, -0.3, "g_comedor_mesa", false, false],
			[14.0, 5.6, -60.0, -0.1, "g_cocina", false, false], [4.2, 8.3, 100.0, -0.15, "g_control_consola", false, false],
			[3.5, 10.6, 100.0, 0.05, "g_control_mapas", false, false], [13.6, 8.0, -90.0, -0.25, "g_taller_banco", false, false],
			[9.4, 10.6, -150.0, -0.15, "g_carga_cargador", false, false], [8.7, 9.0, -137.0, 0.22, "g_canerias", false, false], [13.6, 8.4, 137.0, -0.1, "g_zona_carga", false, false],
			[9.0, 6.0, 0.0, 0.55, "g_techo_servicios", false, false], [14.5, 11.2, 180.0, 0.0, "g_compuerta", false, false],
			[14.5, 16.2, 180.0, -0.25, "g_pique", false, false],
			[81.0, 30.4, 180.0, 0.0, "g_estacion", false, true], [79.6, 33.6, 30.0, -0.15, "g_apartadero", true, true],
			[81.0, 40.0, 180.0, 0.0, "g_galeria", true, true], [102.0, 38.5, -60.0, -0.05, "g_refugio", false, true],
			[57.0, 60.0, 90.0, -0.05, "g_labor", true, true], [54.0, 81.0, 180.0, -0.2, "g_inundado", true, true],
			[77.0, 93.0, 90.0, -0.3, "g_barro", true, true], [72.0, 30.0, 90.0, 0.0, "g_abertura", true, true],
			[93.0, 108.0, 150.0, 0.05, "g_caverna", true, true], [79.0, 111.0, 200.0, -0.2, "g_laguna", true, true],
			[129.6, 113.1, -150.0, -0.1, "g_taller_mina", true, true], [54.0, 136.0, 180.0, -0.05, "g_tronadura", true, true],
			[54.0, 78.0, 180.0, -0.15, "g_orilla_investigada", false, true], [55.0, 77.0, 160.0, -0.3, "g_orilla_detalle", true, true],
			[54.0, 132.0, 180.0, -0.1, "g_tronadura_zona", false, true], [81.0, 52.0, 180.0, 0.25, "g_servicios_galeria", true, true],
			[54.0, 49.0, 0.0, -0.1, "g_labor_restos", true, true]]
		for v in shots:
			if v[6] and not in_mine:
				in_mine = true
				has_helmet = true
				_env_for(true)
			player.global_position = Vector3(v[0], level.floor_y(v[0], v[1]) + 0.15, v[1]) if v[6] else Vector3(v[0], 0.1, v[1])
			player.velocity = Vector3.ZERO
			player.yaw = deg_to_rad(v[2])
			player.pitch = v[3]
			player.lamp.visible = v[5]
			await _wait(1.2)
			await _shot(v[4])
		get_tree().quit()
		return
	if "--fix_fotos" in args:
		_start_play()
		await _wait(0.5)
		for v in [[Vector3(55.0, 0.0, 77.2), PI * 0.85, -0.45, "fix_orilla_atras", true, true], [Vector3(54.0, 0.0, 79.5), PI, -0.3, "fix_orilla_frente", true, true],
				[Vector3(54.0, 0.0, 130.0), PI, -0.3, "fix_tronadura", true, true], [Vector3(12.9, 0.0, 6.3), 0.15, -0.45, "fix_comedor", false, false],
				[Vector3(4.0, 0.0, 9.0), PI * 0.5, -0.3, "fix_monitores", false, false], [Vector3(15.0, 0.0, 16.5), -PI * 0.75, -0.3, "fix_pique", false, false]]:
			if v[5] and not in_mine:
				in_mine = true
				has_helmet = true
				_env_for(true)
			var pp: Vector3 = v[0]
			player.global_position = Vector3(pp.x, level.floor_y(pp.x, pp.z) + 0.15 if v[5] else 0.1, pp.z)
			player.velocity = Vector3.ZERO
			player.yaw = v[1]
			player.pitch = v[2]
			player.lamp.visible = v[4]
			await _wait(1.0)
			await _shot(v[3])
		get_tree().quit()
		return
	if "--colisiones" in args:
		_start_play()
		await load("res://game/qa.gd").new().run(self)
		get_tree().quit()
		return
	if "--rev3" in args:
		_start_play()
		await _wait(0.5)
		has_pack = true
		for id in ["barra", "agua", "analizador", "gps", "pila"]:
			give(id)
		player.global_position = Vector3(4.6, 0.1, 9.0)
		player.yaw = PI * 0.5
		player.pitch = -0.25
		open_terminal()
		await _wait(0.6)
		await _shot("r3_terminal")
		_term_key(KEY_D)
		_term_key(KEY_E)
		await _wait(0.4)
		await _shot("r3_terminal_doc")
		_term_key(KEY_ESCAPE)
		_term_key(KEY_ESCAPE)
		player.global_position = Vector3(9.0, 0.1, 7.0)
		player.yaw = 0.0
		player.pitch = 0.0
		toggle_inv()
		await _wait(0.8)
		inv_pocket(1)
		await _wait(0.6)
		await _shot("r3_mochila_item")
		toggle_inv()
		await _wait(0.6)
		player.global_position = Vector3(3.5, 0.1, 4.2)
		player.yaw = 0.15
		player.pitch = -0.1
		await _wait(0.8)
		await _shot("r3_casilleros")
		player.global_position = Vector3(14.6, 0.1, 10.0)     # TOPO-3 de guardia junto a la compuerta
		player.yaw = atan2(0.95, -3.0)                       # camara de Godot: mira hacia -Z con yaw 0
		player.pitch = -0.1
		await _wait(0.8)
		await _shot("r3_robot")
		# rebuscar un cajon de la mina (la tapa se abre)
		in_mine = true
		has_helmet = true
		_env_for(true)
		for n in level.get_children():
			if n.has_meta("lid") and (n.get_meta("inter") as Dictionary).get("name", "") == "caja de madera":
				player.global_position = n.global_position + Vector3(0, 0.1, 1.5)
				player.yaw = 0.0
				player.pitch = -0.5
				player.lamp.visible = true
				await _wait(0.6)
				interact(n)
				await _wait(1.6)
				await _shot("r3_cajon_abierto")
				break
		get_tree().quit()
		return
	if "--recorrido" in args:
		await _route_test()
		return
	if "--zona2" in args:
		await _z2_test()
		return
	if "--revision" in args:
		_start_play()
		has_helmet = true
		has_gps = true
		_build_zone2()
		monster.verbose = true
		await _wait(1.0)
		# 1) le alumbras la espalda a 11 m: gira de golpe y persigue mas rapido que tu
		monster.frozen = true
		var mp: Vector3 = level.center(18, 16)
		monster.respawn(mp)
		monster.rotation.y = 0.0             # mira hacia +z (de espaldas al jugador que esta en -z)
		monster._to(1)
		player.global_position = mp + Vector3(0, 0.2, -11.0)
		player.lamp.visible = true
		player.look_dir(mp + Vector3(0, 1.6, 0) - player.cam.global_position)
		await _wait(0.3)
		monster.frozen = false
		var seen := []
		var tt := 0.0
		var shot_done := false
		while tt < 3.0:
			await get_tree().physics_frame
			tt += get_physics_process_delta_time()
			if seen.is_empty() or seen[-1] != mon_state:
				seen.append(mon_state)
			if mon_state == "GIRA_DE_GOLPE" and monster.st > 0.2 and not shot_done:
				shot_done = true
				await _shot("rev_giro")
		print("PRUEBA luz espalda: %s" % [seen])
		monster.frozen = true
		# 2) salir de todos los cajones: nunca queda dentro de la pared
		var bad := 0
		for hb in level.hide_boxes:
			player.global_position = (hb as Node3D).global_position + Vector3(0, 0.2, 1.5)
			_enter_box(hb)
			await _wait(0.7)
			_exit_box()
			await _wait(0.15)
			var p0: Vector3 = player.global_position
			player.scripted = true
			player.s_move = Vector2(0, -1)
			player.yaw = randf() * TAU
			await _wait(0.5)
			player.s_move = Vector2.ZERO
			player.scripted = false
			var cap := CapsuleShape3D.new()
			cap.radius = 0.3
			cap.height = 1.6
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 1
			q.exclude = [player.get_rid()]
			q.transform = Transform3D(Basis(), p0 + Vector3(0, 0.9, 0))
			var stuck: bool = not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
			if stuck or not player.is_on_floor():
				bad += 1
				print("PRUEBA cajon atrapado en %s piso=%s" % [level.cell_of(p0), player.is_on_floor()])
		print("PRUEBA cajones=%d atrapado=%d" % [level.hide_boxes.size(), bad])
		# 3) derrumbe de la salida y 4) mapa
		var bc: Vector3 = level.center(68, 4)
		player.global_position = bc + Vector3(-1.0, 0.2, 0)
		player.look_dir(level.center(70, 4) + Vector3(0, 1.2, 0) - player.cam.global_position)
		await _wait(1.0)
		await _shot("rev_derrumbe")
		for c in level.open_cells:
			if (c as Vector2i).x < 40:
				explored[c] = true
		toggle_map()
		await _wait(0.5)
		await _shot("rev_mapa")
		get_tree().quit()
		return
	if "--orilla" in args:
		_start_play()
		in_mine = true
		has_helmet = true
		_env_for(true)
		for v in [[18.0, 24.0, 180.0, "orilla_a"], [18.0, 25.5, 180.0, "orilla_b"], [18.0, 22.5, 180.0, "orilla_c"]]:
			await _view(v[0], v[1], v[2], v[3], true)
		get_tree().quit()
		return
	if "--z2vista" in args:
		_start_play()
		has_helmet = true
		_build_zone2()
		monster.frozen = true
		await _wait(1.0)
		if "--zona1" in args:
			level.queue_free()
			level = null
		for v in [[12.0, 5.0, -90.0, "z2v_galeria"], [18.0, 10.0, 180.0, "z2v_marcos"], [33.0, 12.0, 0.0, "z2v_marcos2"], [44.0, 30.0, 180.0, "z2v_n"]]:
			await _view(v[0], v[1], v[2], v[3], true)
		get_tree().quit()
		return
	if "--sondeo" in args:
		_start_play()
		for z in [1, 2]:
			if z == 2:
				_build_zone2()
				await _wait(1.0)
			for nd in level.get_children():
				if nd is MultiMeshInstance3D and nd.multimesh != null:
					var me: Mesh = nd.multimesh.mesh
					var info := []
					for i in me.get_surface_count():
						var m = me.surface_get_material(i)
						if m is StandardMaterial3D:
							info.append("%s tex=%s col=%s" % [m.resource_name, m.albedo_texture != null, m.albedo_color])
						else:
							info.append(str(m))
					print("PRUEBA z%d mm n=%d %s" % [z, nd.multimesh.instance_count, info])
		get_tree().quit()
		return
	if "--objetos" in args:
		await _objects_test()
		return
	if "--filtraciones" in args:
		# cada filtracion vista de frente a 2,3 m con la lampara; y espeleotemas de la caverna
		_start_play()
		in_mine = true
		has_helmet = true
		_env_for(true)
		var i := 0
		for sp in level.seeps:
			if i >= 5:
				break
			var cc: Vector2i = level.cell_of(sp)
			var ctr: Vector3 = level.center(cc.x, cc.y)
			var dv: Vector3 = sp - ctr
			dv.y = 0
			var from: Vector3 = sp - dv.normalized() * 2.3
			view_pitch = -0.12
			await _view(from.x / level.CELL, from.z / level.CELL, rad_to_deg(atan2(-dv.x, -dv.z)), "filtracion_%d" % i, true)
			i += 1
		view_pitch = -0.25
		await _view(30.5, 35.6, 150.0, "estalagmitas_1", true)
		await _view(23.0, 36.0, 120.0, "estalagmitas_2", true)
		await _view(28.0, 40.5, 20.0, "estalagmitas_3", true)
		get_tree().quit()
		return
	if "--esquinas" in args:
		# altura libre real de cada celda de la mina (piso y techo de la malla en una grilla de 5x5 por celda)
		var low := 0
		var worst := 99.0
		var worst_c := Vector2i.ZERO
		for c in level.open_cells:
			if level.t(c.x, c.y) == "k":
				continue
			for j in 5:
				for i in 5:
					var x: float = c.x * level.CELL - 1.2 + i * 0.6
					var z: float = c.y * level.CELL - 1.2 + j * 0.6
					var cl: float = level.surf(x, z, 1.0).y - level.surf(x, z, 0.0).y
					if cl < worst:
						worst = cl
						worst_c = c
					if cl < 2.3 and i in [1, 2, 3] and j in [1, 2, 3]:
						low += 1
		print("PRUEBA altura libre minima=%.2f en %s, puntos centrales bajo 2.3 m=%d" % [worst, worst_c, low])
		_start_play()
		in_mine = true
		has_helmet = true
		_env_for(true)
		for v in [[27.0, 17.2, 200.0, "esq_galeria"], [27.6, 18.6, 160.0, "esq_galeria2"], [18.0, 19.4, 30.0, "esq_labor"],
				[34.0, 14.0, -90.0, "esq_refugio"], [18.0, 30.6, 120.0, "esq_inundado"], [26.0, 31.0, -90.0, "orilla"],
				[21.0, 10.0, -90.0, "esq_abertura"], [43.1, 37.7, -150.0, "taller_gps"], [18.0, 45.0, 180.0, "tronadura_cerca"],
				[28.0, 21.5, 180.0, "galeria_ductos"], [18.0, 27.7, 180.0, "orilla_tunel"], [26.0, 37.2, 160.0, "orilla_laguna"]]:
			await _view(float(v[0]), float(v[1]), float(v[2]), String(v[3]), true)
		view_pitch = -0.35
		await _view(17.85, 28.6, 90.0, "humedad_muro", true)
		await _view(18.15, 29.4, -90.0, "humedad_muro2", true)
		view_pitch = 0.0
		get_tree().quit()
		return
	if "--estres" in args:
		await _stress()
		return
	if "--bench" in args:
		_start_play()
		has_helmet = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		if "--perfinfo" in args:
			var cpos := Vector3(78, 0, 114)
			var tally := {}
			var stack: Array = [level]
			while not stack.is_empty():
				var nd: Node = stack.pop_back()
				stack.append_array(nd.get_children())
				var tris := 0
				var nm := ""
				if nd is MultiMeshInstance3D and nd.multimesh != null and nd.multimesh.mesh != null:
					if (nd as Node3D).global_position.distance_to(cpos) > 60.0 and nd.get_aabb().size.length() < 200.0:
						var ab: AABB = nd.get_aabb()
						if (ab.get_center()).distance_to(cpos) > 50.0:
							continue
					var mt: int = nd.multimesh.mesh.get_faces().size() / 3
					tris = mt * nd.multimesh.instance_count
					nm = "MM:" + str(nd.multimesh.mesh.resource_name) + str(nd.multimesh.mesh.get_surface_count())
				elif nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
					var ab2: AABB = (nd as MeshInstance3D).get_aabb()
					var wc: Vector3 = (nd as Node3D).global_transform * ab2.get_center()
					if wc.distance_to(cpos) > 45.0:
						continue
					var me: Mesh = (nd as MeshInstance3D).mesh
					tris = me.get_faces().size() / 3
					nm = "MI:" + str(nd.get_parent().name) + ":" + me.get_class()
				if tris > 0:
					tally[nm] = int(tally.get(nm, 0)) + tris
			var ks := tally.keys()
			ks.sort_custom(func(a, b): return tally[a] > tally[b])
			for k in ks.slice(0, 25):
				print("PRUEBA perf %s: %d" % [k, tally[k]])
			get_tree().quit()
			return
		var pts := [[9.0, 11.3, 0.0, false], [10.0, 7.2, -135.0, false], [72.0, 60.0, 90.0, true], [93.0, 108.0, 150.0, true]]
		if "--sala" in args:
			pts = [[81.0, 33.0, 0.0, true], [81.0, 33.0, 180.0, true], [54.0, 80.0, 180.0, true], [66.0, 108.0, -120.0, true], [81.0, 114.0, 90.0, true], [78.0, 120.0, 0.0, true]]
			if "--sala2" in args:
				pts = [[66.0, 108.0, -120.0, true], [78.0, 120.0, 0.0, true]]
		for v in pts:
			if float(v[1]) > 20.0:
				in_mine = true
				_env_for(true)
			player.global_position = Vector3(v[0], level.floor_y(v[0], v[1]) + 0.2, v[1])
			player.yaw = deg_to_rad(v[2])
			player.lamp.visible = v[3]
			var cfgs := ["todo", "sin_niebla", "sin_ssao", "sin_msaa", "sin_sombras"]
			if "--sala2" in args:
				cfgs = ["todo", "sin_agua", "sin_espeleo", "sin_terreno", "sin_luces", "sin_niebla"]
			for cfg in cfgs:
				for nd in level.get_children():
					if nd is MeshInstance3D and (nd as MeshInstance3D).material_override in level.water_mats + [level.water_mat]:
						nd.visible = cfg != "sin_agua"
					elif nd is MultiMeshInstance3D and str(nd.multimesh.mesh.get_class()) == "ArrayMesh" and nd.multimesh.mesh.resource_name == "" and nd.material_override != null:
						nd.visible = cfg != "sin_espeleo"
					elif nd is MeshInstance3D and (nd as MeshInstance3D).material_override == level.mats["terrain"]:
						nd.visible = cfg != "sin_terreno"
					elif nd is Light3D and nd != player.lamp:
						nd.visible = cfg != "sin_luces"
				for b in level.bulbs:
					b[0].shadow_enabled = cfg != "sin_sombras" and b[1] > 1.7
				env.volumetric_fog_enabled = cfg != "sin_niebla"
				env.ssao_enabled = cfg != "sin_ssao"
				pass
				await _wait(1.0)
				var f0 := Engine.get_process_frames()
				var t0 := Time.get_ticks_usec()
				await _wait(2.0)
				var fps := float(Engine.get_process_frames() - f0) / (float(Time.get_ticks_usec() - t0) / 1e6)
				print("PRUEBA bench (%.0f,%.0f,%.0f) %s: %.1f fps  dc=%d  prims=%d" % [v[0], v[1], v[2], cfg, fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()
		return
	if "--menu" in args:
		_start_menu()
		await _wait(3.5)
		await _shot("menu_tablero")
		# mouse sobre la pantalla 3D: el centro de "Ajustes" proyectado a la pantalla debe seleccionarlo
		var orr: Rect2 = menu3d._opt_rect(1)
		var cc: Vector2 = orr.get_center() / menu3d.SCR.size
		var lp := Vector3(-0.024 + cc.x * 0.048, 0.001 + (1.0 - cc.y) * 0.058, 0.0167)
		var sp: Vector2 = menu3d.gcam.unproject_position(menu3d.gmodel.global_transform * lp) / menu3d.GVP_SCALE
		menu3d.pointer(sp, false)
		print("PRUEBA mouse sobre GPS 3D: punto=%s sel=%d (esperado 1)" % [sp, menu3d.sel])
		menu3d.key(KEY_W)
		menu3d.key(KEY_S)
		await _wait(0.4)
		await _shot("menu_ajustes_sel")
		menu3d.key(KEY_E)
		await _wait(1.2)
		await _shot("menu_ajustes")
		menu3d.key(KEY_ESCAPE)
		await _wait(0.9)
		menu3d.key(KEY_W)
		menu3d.key(KEY_E)
		await _wait(1.6)
		await _shot("menu_ficha")
		await _wait(3.6)
		print("PRUEBA menu -> modo=", mode)
		intro_t = 2.0
		await _wait(0.5)
		await _shot("prologo")
		intro_t = 6 * 3.3 + 1.0
		await _wait(0.5)
		await _shot("prologo_galerias")
		get_tree().quit()
		return
	if "--agua" in args:
		_start_play()
		in_mine = true
		has_helmet = true
		_env_for(true)
		await _wait(1.0)
		if "--mochila" in args:
			has_pack = true
			for id in ["barra", "barra", "agua", "agua", "agua", "duraznos", "jugo", "bebida", "galletas", "chocolate", "mani", "pan", "carcasa", "celda", "pila", "fusible", "cable", "cinta", "chatarra", "bengala", "gps", "analizador", "empalme", "tarjeta_litvak"]:
				give(id)
			for p in 3:
				toggle_inv()
				await _wait(0.5)
				inv_pocket(p)
				if p == 1:
					inv_move(1, 0)
					inv_combine()
					inv_move(1, 0)
					inv_move(0, 1)
				await _wait(0.3)
				await _shot("bolsillo_%d" % p)
				toggle_inv()
			print("PRUEBA bolsillos: ", pocket_items(0), pocket_items(1), pocket_items(2))
			in_mine = false
			ui.toast("Encontraste: Pila, Cable", 4.0)
			await _wait(0.5)
			player.global_position = Vector3(6.0, 0.2, 6.5)
			player.yaw = 0.6
			player.pitch = -0.1
			await _wait(0.5)
			await _shot("hud")
			_talk("mula", level.robots["mula"])
			await _wait(0.9)
			await _shot("radio")
			await _skip_dialog()
			toggle_menu()
			menu_key(KEY_S)
			await _wait(0.3)
			await _shot("pausa")
			toggle_menu()
			get_tree().quit()
			return
		await _test_torso()
		await _test_agua()
		return
	# conectividad del nivel -640
	var seen := {Vector2i(27, 10): true}
	var queue: Array = [Vector2i(27, 10)]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if level.is_open(n.x, n.y) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	var mine_cells := 0
	for c in level.open_cells:
		if level.t(c.x, c.y) != "k":
			mine_cells += 1
	print("PRUEBA celdas mina=%d alcanzables=%d (deben ser iguales)" % [mine_cells, seen.size()])
	_start_intro()
	await _wait(4.2)
	await _shot("prologo")
	intro_t = 8 * 3.3 + 1.5
	await _wait(0.4)
	await _shot("prologo_final")
	_start_play()
	await _wait(1.0)
	player.look_dir(level.robots["capataz"].global_position + Vector3(0, 1.2, 0) - player.cam.global_position)
	await _wait(0.5)
	await _shot("instalaciones")
	# recorrido de la sala nueva (sin lampara: solo la iluminacion instalada)
	for v in [[9.0, 11.3, 0.0, "sala_entrada"], [6.8, 5.0, 45.0, "sala_casilleros"], [9.6, 6.0, -45.0, "sala_comedor"],
			[6.5, 8.0, 116.0, "sala_control"], [10.0, 7.2, -135.0, "sala_taller"], [12.0, 9.0, -140.0, "sala_salida"]]:
		await _view(float(v[0]) / 3.0, float(v[1]) / 3.0, float(v[2]), String(v[3]), false)
	# abrir el casillero 03 y un cajon del banco
	for n in level.base.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter"):
			var dd: Dictionary = n.get_meta("inter")
			if String(dd.get("name", "")).contains("03") or (String(dd.get("name", "")) == "cajón" and not dd.has("tested")):
				dd["tested"] = true
				interact(n)
	await _wait(0.8)
	await _view(4.0 / 3.0 + 0.4, 4.4 / 3.0, 20.0, "casillero_abierto", false)
	player.global_position = Vector3(9.0, 0.1, 11.0)
	player.yaw = 0.0
	# el pasillo de acceso ya entrego mochila y casco (su recorrido se prueba con --pasillo)
	has_pack = true
	has_helmet = true
	gstep = 7
	tut = 2
	# hablar con el capataz
	_talk("capataz", level.robots["capataz"])
	await _wait(1.2)
	await _shot("dialogo")
	await _skip_dialog()
	print("PRUEBA briefing=", briefed)
	_talk("topo", level.robots["topo"])
	await _skip_dialog()
	print("PRUEBA piezas=", inv_ids, " tut=", tut)
	toggle_inv()
	select_item("carcasa")
	inv_combine()
	select_item("celda")
	ui.inv_refresh()
	await _wait(0.7)
	await _shot("mochila_marcado")
	inv_combine()
	await _wait(0.3)
	await _shot("mochila")
	print("PRUEBA tras combinar=", inv_ids, " tut=", tut)
	toggle_inv()
	await _wait(0.3)
	await _skip_dialog()
	print("PRUEBA raciones=", inventory, " tut=", tut)
	await _wait(3.0)
	await _wait(1.5)
	print("PRUEBA compuerta y=%.2f (abierta si > 2.5)" % level.base.gate_leaf.position.y)
	await _view(14.5 / 3.0, 10.4 / 3.0, 180.0, "compuerta", false)
	await _view(14.5 / 3.0, 15.0 / 3.0, 180.0, "pique", false)
	_descend()
	for i in 80:
		await _wait(0.5)
		if in_mine and mode == "play":
			break
	print("PRUEBA en_mina=", in_mine, " modo=", mode)
	await _view(27.0, 10.6, 180.0, "estacion", false)
	await _view(27.0, 13.0, 180.0, "galeria", false)
	await _view(27.0, 13.0, 180.0, "galeria_lampara", true)
	await _view(34.6, 14.0, -70.0, "refugio", false)
	await _view(24.0, 20.0, 90.0, "labor_antigua", true)
	await _view(18.0, 27.2, 180.0, "inundado", true)
	await _view(25.5, 31.0, 90.0, "barro", true)
	await _view(23.0, 10.0, 90.0, "abertura", true)
	await _view(30.5, 35.6, 150.0, "caverna", true)
	await _view(40.6, 38.0, -100.0, "taller", false)
	await _view(18.0, 46.0, 180.0, "tronadura", true)
	# rebuscar un casillero del refugio
	player.global_position = Vector3(34 * level.CELL + 1.9, 0.2, 12 * level.CELL + 0.9)
	player.yaw = 0.0
	player.pitch = -0.1
	player.lamp.visible = false
	await _wait(0.6)
	print("PRUEBA foco=", player.focus != null, " aviso='", _prompt_text(), "'")
	await _shot("contorno")
	if player.focus != null:
		interact(player.focus)
		await _wait(1.7)
	print("PRUEBA tras rebuscar inventario=", inventory)
	# chaqueta con GPS
	for n in level.get_children():
		if n.has_meta("inter") and (n.get_meta("inter") as Dictionary)["kind"] == "gps":
			interact(n)
	print("PRUEBA gps=", has_gps)
	toggle_map()
	await _wait(0.4)
	await _shot("gps")
	print("PRUEBA celdas exploradas=", explored.size())
	get_tree().quit()


## Comprueba que el movimiento del mouse llega a la camara: godot ... -- --skipintro --mousetest
func _mouse_test() -> void:
	await get_tree().create_timer(1.0).timeout
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var y0: float = player.yaw
	for i in 5:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(40, 10)
		ev.position = Vector2(427, 240)
		Input.parse_input_event(ev)
		await get_tree().process_frame
	print("PRUEBA mouse: yaw %.3f -> %.3f, pitch %.3f (debe cambiar)" % [y0, player.yaw, player.pitch])
	get_tree().quit()



## Pruebas de combinaciones: teclas repetidas y acciones superpuestas. Al final todo debe quedar consistente.
func _key_ev(k: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = true
	_unhandled_input(e)


func _stress() -> void:
	_start_play()
	await _wait(0.5)
	var errs := []
	# 1) TAB sin mochila no hace nada
	_key_ev(KEY_TAB)
	if ui_mode != "":
		errs.append("TAB sin mochila abrio algo")
	# desde el pasillo de acceso la mochila se toma del perchero: la prueba sigue con ella puesta
	has_pack = true
	has_helmet = true
	# 2) dialogo + TAB/M/F/ESC/E durante el dialogo
	_talk("capataz", level.robots["capataz"])
	for k in [KEY_TAB, KEY_M, KEY_F, KEY_ESCAPE, KEY_R]:
		_key_ev(k)
	if ui_mode != "dialog":
		errs.append("una tecla rompio el dialogo: " + ui_mode)
	await _skip_dialog()
	_talk("topo", level.robots["topo"])
	await _skip_dialog()
	# 3) spam de TAB (abrir/cerrar a mitad de animacion) y la mirada vuelve a su sitio
	player.pitch = 0.1
	for i in 7:
		_key_ev(KEY_TAB)
		await _wait(0.05)
	await _wait(0.6)
	if ui_mode == "inv":
		_key_ev(KEY_TAB)
	await _wait(0.6)
	await _skip_dialog()
	if absf(player.pitch - 0.1) > 0.05:
		errs.append("la mirada no volvio tras spam de TAB: %.2f" % player.pitch)
	if pack.visible:
		errs.append("la mochila quedo visible")
	# 4) inventario abierto + ESC + teclas de bolsillo rapidas + combinar sin seleccion
	_key_ev(KEY_TAB)
	await _wait(0.1)
	for k in [KEY_1, KEY_3, KEY_2, KEY_C, KEY_C, KEY_E, KEY_D, KEY_D, KEY_D, KEY_D, KEY_A, KEY_S, KEY_S, KEY_S]:
		_key_ev(k)
	_key_ev(KEY_ESCAPE)
	await _wait(0.5)
	await _skip_dialog()
	if ui_mode != "":
		errs.append("ESC no cerro el inventario: " + ui_mode)
	# 5) rebuscar y en medio abrir mochila / pausa
	for n in level.base.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter") and String((n.get_meta("inter") as Dictionary).get("name", "")).contains("02"):
			interact(n)
			interact(n)
			interact(n)
	await _wait(0.6)
	# 6) pausa encima de todo y volver
	_key_ev(KEY_ESCAPE)
	_key_ev(KEY_TAB)
	_key_ev(KEY_ESCAPE)
	if ui_mode != "":
		errs.append("pausa dejo estado raro: " + ui_mode)
	# 7) eventos de la sala forzados mientras el inventario esta abierto
	_key_ev(KEY_TAB)
	for i in 6:
		level.base.ev_t = 0.0
		await _wait(0.3)
	_key_ev(KEY_TAB)
	await _wait(1.6)
	for l in level.base.lights:
		if absf((l[0] as Light3D).light_energy - float(l[1])) > 0.01:
			errs.append("una luz quedo atenuada tras el corte")
			break
	# 8) caminar contra la compuerta cerrada no la atraviesa
	player.global_position = Vector3(14.5, 0.1, 12.6)
	player.yaw = PI
	player.s_move = Vector2(0, -1)
	await _wait(2.0)
	player.s_move = Vector2.ZERO
	if player.global_position.z > 13.75 and level.base.gate_leaf.position.y < 1.0:
		errs.append("atraveso la compuerta cerrada z=%.2f" % player.global_position.z)
	# 9) caminar contra muros, muebles y robots (no se sale de la sala)
	for target in [Vector2(1.0, 7.0), Vector2(17.0, 4.0), Vector2(5.0, 0.5), Vector2(4.4, 8.6)]:
		player.global_position = Vector3(9.0, 0.1, 7.0)
		var dv := Vector2(target.x - 9.0, target.y - 7.0)
		player.yaw = atan2(-dv.x, -dv.y)
		player.s_move = Vector2(0, -1)
		player.s_run = true
		await _wait(3.0)
		var p: Vector3 = player.global_position
		if p.x < 2.0 or p.x > 16.0 or p.z < 2.0 or p.z > 12.2 or p.y < -0.5:
			errs.append("se salio de la sala hacia %s: %s" % [target, p])
	player.s_move = Vector2.ZERO
	player.s_run = false
	print("PRUEBA estres errores=", errs.size(), " ", errs)
	print("PRUEBA estres estado final ui=", ui_mode, " modo=", mode, " mochila_visible=", pack.visible)
	get_tree().quit()



func _bfs_path(a: Vector2i, b: Vector2i) -> Array:
	var prev := {a: a}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			break
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if level.is_open(n.x, n.y) and level.t(n.x, n.y) != "k" and not prev.has(n):
				prev[n] = c
				q.append(n)
	var path := []
	var c2 := b
	while c2 != a:
		path.push_front(c2)
		c2 = prev[c2]
	return path


## Recorrido fisico real con la capsula del jugador: camina y corre por la ruta y vuelve.
func _route_test() -> void:
	_start_play()
	in_mine = true
	has_helmet = true
	_env_for(true)
	player.lamp.visible = true
	player.scripted = true
	Engine.time_scale = 2.0
	var legs := [[Vector2i(27, 10), Vector2i(17, 49)], [Vector2i(17, 49), Vector2i(41, 38)], [Vector2i(41, 38), Vector2i(27, 10)]]
	var stuck := 0
	var hitch_n := 0
	var ceil_hits := 0
	var cells := 0
	var t0 := Time.get_ticks_msec()
	for li in legs.size():
		var leg: Array = legs[li]
		var path := _bfs_path(leg[0], leg[1])
		player.global_position = level.center(leg[0].x, leg[0].y) + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		player.s_run = li == 1                 # el segundo tramo se hace corriendo
		for c in path:
			var goal: Vector3 = level.center(c.x, c.y)
			var best := 999.0
			var since := 0.0
			while true:
				var dv: Vector3 = goal - player.global_position
				dv.y = 0
				if dv.length() < 0.7:
					break
				player.yaw = atan2(-dv.x, -dv.z)
				# si algo bloquea el frente (vagoneta, marco), rodearlo de lado como lo haria una persona
				player.s_move = Vector2(0, -1) if since < 1.2 else Vector2(1.0 if int(since / 2.0) % 2 == 0 else -1.0, -0.5)
				await get_tree().physics_frame
				if player.is_on_ceiling():
					ceil_hits += 1
				if li == 1 and dv.length() > 1.6 and since < 0.5 and player.real_hs < 2.2 and player.stamina > 0.15 and player.wmul > 0.95 and level.t(c.x, c.y) != "m":
					hitch_n += 1
					if hitch_n % 20 == 1:
						print("PRUEBA tiron corriendo celda %s (%s) hs=%.2f est=%.2f pos=%s piso=%s" % [c, level.t(c.x, c.y), player.real_hs, player.stamina, player.global_position, player.is_on_floor()])
				var dd: float = dv.length()
				if dd < best - 0.05:
					best = dd
					since = 0.0
				else:
					since += get_physics_process_delta_time()
				if since > 8.0:
					stuck += 1
					print("PRUEBA atasco en celda %s (%s) pos=%s" % [c, level.t(c.x, c.y), player.global_position])
					player.global_position = goal + Vector3(0, 0.3, 0)
					break
			cells += 1
		player.s_move = Vector2.ZERO
	Engine.time_scale = 1.0
	print("PRUEBA tirones=%d" % hitch_n)
	print("PRUEBA recorrido: celdas=%d atascos=%d golpes_techo=%d tiempo=%.0fs" % [cells, stuck, ceil_hits, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()


# ------------------------------------------------------------------ PICOTA, PIQUE CIEGO Y ZONA 2
var has_pick := false
var pickaxe: Node3D
var monster: Node3D
var dead := false
var zone := 1
var hurt_t := 0.0                 # tiempo desde el ultimo golpe del monstruo (para recuperar salud)
var heart: AudioStreamPlayer
var hurt_r: ColorRect
var death_l: Label
var deaths := 0
var mon_state := ""


func _make_z2_audio() -> void:
	for pair in [["pico", 6], ["swing", 3], ["piedra", 4], ["bestia_paso", 8], ["bestia_corre", 6], ["escalera", 4]]:
		var arr := []
		for i in pair[1]:
			arr.append(load("res://audio/%s_%d.wav" % [pair[0], i]))
		streams[pair[0]] = arr
	streams["roca_rompe"] = [load("res://audio/roca_rompe.wav"), load("res://audio/roca_rompe_1.wav"), load("res://audio/roca_rompe_2.wav")]
	for n in ["caja_abre", "caja_cierra", "caja_mira", "caja_baja", "mecha", "mechero", "explosion", "zumbido", "roca_desarma", "rocas_caen", "golpe", "latido", "rugido", "rugido_b", "grunido", "grunido_b", "respira", "respira_b"]:
		streams[n] = load("res://audio/%s.wav" % n)
	for n in ["latido", "respira", "respira_b", "mecha"]:
		var w: AudioStreamWAV = streams[n]
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
	heart = AudioStreamPlayer.new()
	heart.stream = streams["latido"]
	heart.volume_db = -60.0
	heart.bus = "SFX"
	add_child(heart)


func _make_z2_ui() -> void:
	hurt_r = ColorRect.new()
	hurt_r.color = Color(0.45, 0.02, 0.0, 0.0)
	hurt_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hurt_r)
	ui.move_child(hurt_r, 0)
	death_l = Label.new()
	death_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_l.add_theme_font_override("font", ui.f_body)
	death_l.add_theme_font_size_override("font_size", 22)
	death_l.add_theme_color_override("font_color", Paleta.INK)
	death_l.visible = false
	ui.add_child(death_l)


## Un ruido en el mundo: el monstruo lo oye si esta dentro del alcance.
func make_noise(pos: Vector3, radius: float) -> void:
	if monster != null and is_instance_valid(monster):
		monster.hear(pos, radius)


# ------------------------------------------------------------------ NOTAS DE PAPEL
var note_data := {}


func open_note(data: Dictionary) -> void:
	note_data = data
	ui_mode = "note"
	play("papel" if streams.has("papel") else "click", -4.0)
	ui.show_note(data)


func close_note() -> void:
	ui_mode = ""
	ui.hide_note()
	play("papel" if streams.has("papel") else "click", -10.0, 1.2)


## Baja por la escalera de madera del fondo de la grieta (por ahora lleva a la zona de prueba del monstruo).
func go_deep() -> void:
	# (18-11) en el -640 se baja de verdad por la escalera del agujero y uno se cae; en otros casos, fundido
	if level.zone == 1 and level.get("mine") != null and level.mine.get("deep_hole") != null and level.mine.deep_hole != Vector3.ZERO:
		_ladder_descent()
		return
	_go_zone2()


func take_pick(f: Node) -> void:
	has_pick = true
	give("picota")
	var n: Node = f.get_meta("prop_node")
	set_focus(f, null)
	player.focus = null
	f.queue_free()
	if n != null:
		n.queue_free()
	play("nuevo_objeto", -6.0)
	pickaxe = load("res://game/pickaxe.gd").new()
	pickaxe.setup(self, player.cam)
	pickaxe.toggle()
	ui.toast("Picota moderna: [Q] sacarla o guardarla · [Clic] golpear.\nSirve para romper rocas sueltas.", 6.0)
	# (23-11) tomar la picota no cambia el objetivo (sigue siendo devolver la energia); el de las rocas aparece
	# recien cuando uno llega a la frente con la energia repuesta (ver mine640)


## Llamado cada vez que un trozo termina de caer: revisa si la boca del pique quedo libre.
var winze_open := false
func on_rock_settled() -> void:
	if level.zone == 1 and level.get("mine") != null:
		level.mine.on_rock_settled(self)
		return
	if level.zone != 1 or winze_open:
		return
	if level.rocks_left() == 0:
		winze_open = true
		play3d("rocas_caen", level.winze_c - Vector3(0, 1.5, 0), -4.0, 0.85)
		player.shake(0.25)
		ui.toast("La boca del pique quedó libre. Las piedras siguen sonando muy abajo.\nHay una escalera.", 5.0)
		objective = "Baja por el pique ciego"


func _use_winze() -> void:
	if level.rocks_left() > 0 or not winze_open:
		ui.toast("Una roca de la tronadura quedó encajada en la boca del pique." + ("" if has_pick else "\nHace falta algo para romperlas."), 3.5)
		return
	_go_zone2()


## Baja por la escalera del pique ciego: se reemplaza el nivel completo por la zona 2.
func _go_zone2() -> void:
	if mode != "play":
		return
	mode = "fading"
	var tw := create_tween()
	tw.tween_property(ui.fade_r, "color:a", 1.0, 0.9)
	for i in 6:
		tw.tween_callback(func(): play("escalera", -6.0, randf_range(0.9, 1.05)))
		tw.tween_interval(0.42)
	tw.tween_callback(func():
		play("rocas_caen", -2.0, 0.8)
		death_l.add_theme_color_override("font_color", Paleta.INK)
		death_l.text = ui.vt("Bajando por la escalera de madera…" if level.zone == 1 and level.get("mine") != null else "Bajando por el pique ciego…")
		death_l.visible = true)
	tw.tween_interval(0.6)
	tw.tween_callback(_build_zone2)
	tw.tween_callback(func(): death_l.visible = false)
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		mode = "play"
		ui.toast("La escalera estaba podrida y el último tramo cedió.\nEstas galerías no aparecen en ningún plano de la empresa.", 6.0))
	tw.tween_property(ui.fade_r, "color:a", 0.0, 2.0)


func _build_zone2() -> void:
	if player.focus != null:
		set_focus(player.focus, null)
		player.focus = null
	var old = level
	remove_child(old)
	old.queue_free()
	level = load("res://game/level.gd").new()
	level.zone = 2
	add_child(level)
	level.build(self)
	_mount_signs_later()
	_optimize_later()
	zone = 2
	in_mine = true
	explored = {}
	_env_for(true)
	env.ambient_light_energy = 0.022
	_place_at_start()
	player.lamp.visible = true
	# (18-11) ambiente de la zona 2: golpe de la roca, berilos que laten, ruidos lejanos, muros con historia
	z2amb = load("res://game/ambiente_z2.gd").new()
	level.add_child(z2amb)
	z2amb.build(self)
	monster = load("res://game/stalker.gd").new()
	add_child(monster)
	monster.verbose = "--verbose" in args
	monster.setup(self, level.center(33, 24))
	objective = "Encuentra la salida"
	blast_stage = 0
	music.stream = streams["zona1"]
	music.pitch_scale = 0.8
	music.volume_db = -22.0
	music.play()


func _place_at_start() -> void:
	var s0: Vector3 = level.center(level.Z2_START.x, level.Z2_START.y)
	player.global_position = s0 + Vector3(0, 0.2, 0.6)
	player.velocity = Vector3.ZERO
	player.yaw = -PI * 0.5
	player.pitch = 0.0
	player.health = player.MAX_HEALTH
	player.stamina = 1.0
	first_blood = false
	env.tonemap_exposure = 1.0               # por si murio dentro del cajon con la vista adaptada


## Piedra lanzada por el monstruo: vuela en parabola, rebota y suena fuerte donde cae.
func throw_stone(_from: Vector3, target: Vector3, _src: Node) -> void:
	# llega rodando desde un costado, como si alguien la hubiera lanzado desde otra galeria
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var from := target - dir * 1.6 + Vector3(0, 1.4, 0)
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 2.0
	b.contact_monitor = true
	b.max_contacts_reported = 2
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.09
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = level.boulder_mesh(randi() % 500)
	mi.scale = Vector3.ONE * 0.12
	mi.material_override = level.mats["rock"]
	b.add_child(mi)
	level.add_child(b)
	b.global_position = from
	var T := 0.55
	var g := Vector3(0, -ProjectSettings.get_setting("physics/3d/default_gravity", 9.8), 0)
	b.linear_velocity = (target - from) / T - 0.5 * g * T
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	world_stone_sound(b)
	get_tree().create_timer(8.0).timeout.connect(func():
		if is_instance_valid(b):
			b.freeze = true)


func world_stone_sound(b: RigidBody3D) -> void:
	var hits := [0]
	b.body_entered.connect(func(_o):
		if hits[0] < 3 and is_instance_valid(b):
			play3d("piedra", b.global_position, 4.0 - hits[0] * 7.0, randf_range(0.9, 1.1))
			hits[0] += 1)


## (18-11) El primer golpe te bota al piso sangrando (sangre en la pantalla) y Beriloz se queda saboreando tu
## sangre: tiempo para levantarse y correr. Desde ahi cualquier golpe mata de una (no se recupera con el tiempo).
var first_blood := false


func player_hit(dir: Vector3) -> void:
	if dead:
		return
	hurt_t = 0.0
	if first_blood:
		player.health = 0
		play("golpe_sangre", 2.0, 0.9)
		_die()
		return
	first_blood = true
	player.health = 1
	_knockdown(dir)


func _knockdown(dir: Vector3) -> void:
	play("golpe", 2.0, 0.85)
	play("golpe_sangre", 0.0, 1.0)
	player.shake(1.1)
	hurt_r.color.a = 0.3
	_blood_screen(1.0)
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	var p0: Vector3 = player.global_position
	var fall := p0 + dir * 0.9
	fall.y = level.floor_y(fall.x, fall.z) + 0.05
	var tw := create_tween()
	tw.tween_property(player, "global_position", fall, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(cam_fx(), "rotation:z", 0.55, 0.35)
	tw.parallel().tween_property(cam_fx(), "position:y", 0.32, 0.35)
	tw.tween_callback(func(): play("caida_impacto", -6.0, 1.1))
	# (19-11) tirado en el piso miras al monstruo: se mira la mano con tu sangre, la lame y grita; te levantas
	# cuando empieza a bailar (antes la camara quedaba tirada mirando a cualquier lado y no se veia nada)
	create_tween().tween_method(_watch_monster, 0.0, 1.0, 3.6)
	tw.tween_interval(2.4)
	tw.tween_property(cam_fx(), "rotation:z", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(cam_fx(), "position:y", 1.62, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		if not dead:
			player.set_physics_process(true)
			ui.toast("¡Levántate y corre! Otro golpe así y no te levantas.", 3.5))


func _watch_monster(_v: float) -> void:
	if monster == null or not is_instance_valid(monster):
		return
	var dv: Vector3 = monster.global_position + Vector3(0, 1.75, 0) - player.cam.global_position
	if dv.length() < 0.1:
		return
	var ty := atan2(-dv.x, -dv.z)
	var tp := clampf(atan2(dv.y, Vector2(dv.x, dv.z).length()), -0.6, 1.0)
	player.yaw = lerp_angle(player.yaw, ty, 0.07)
	player.pitch = lerpf(player.pitch, tp, 0.07)
	player.rotation.y = player.yaw
	cam_fx().rotation.x = player.pitch


## Sangre en la pantalla: salpicadura en los bordes que escurre y se va secando en ~10 s.
func _blood_screen(k: float) -> void:
	if blood_r == null:
		blood_r = ColorRect.new()
		blood_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		blood_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bm := ShaderMaterial.new()
		bm.shader = load("res://game/blood_screen.gdshader")
		blood_r.material = bm
		ui.add_child(blood_r)
	var m := blood_r.material as ShaderMaterial
	m.set_shader_parameter("seed", randf() * 100.0)
	m.set_shader_parameter("amount", k)
	m.set_shader_parameter("t0", Time.get_ticks_msec() / 1000.0)
	blood_r.visible = true
	var tw := create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("amount", v), k, 0.0, 10.0).set_delay(2.0)


var blood_r: ColorRect


func _die(why := "BERILOZ TE ATRAPÓ") -> void:
	dead = true
	deaths += 1
	mode = "dead"
	if ui_mode == "inv":
		toggle_inv()
	elif ui_mode == "map":
		toggle_map()
	play("rugido_b", -2.0, 0.9)
	var tw := create_tween()
	tw.tween_property(cam_fx(), "rotation:z", 0.5, 0.8)
	tw.parallel().tween_property(cam_fx(), "position:y", 0.35, 0.8)
	tw.tween_property(ui.fade_r, "color:a", 1.0, 1.4)
	tw.tween_callback(func():
		death_l.text = ui.vt(why + "\n\n[E] Reintentar desde el fondo del pique")
		death_l.visible = true)


func _retry() -> void:
	if not dead:
		return
	cam_fx().rotation.z = 0.0
	player.collision_layer = 2
	player.set_physics_process(true)
	if blast_stage == 2:
		blast_stage = 1
	death_l.visible = false
	dead = false
	if auto:
		print("PRUEBA retry llamado")
	cam_fx().rotation.z = 0.0
	cam_fx().position.y = 1.62
	_place_at_start()
	hurt_r.color.a = 0.0
	# el monstruo vuelve a una sala lejana: siempre hay unos segundos para orientarse
	var far: Vector3 = level.center(33, 24)
	for c in [Vector2i(43, 41), Vector2i(33, 24), Vector2i(18, 44)]:
		var p: Vector3 = level.center(c.x, c.y)
		if p.distance_to(player.global_position) > far.distance_to(player.global_position):
			far = p
	monster.respawn(far)
	mode = "play"
	var tw := create_tween()
	tw.tween_property(ui.fade_r, "color:a", 0.0, 1.5)
	ui.toast("Intento %d. Escucha antes de moverte." % (deaths + 1), 3.0)


func _win() -> void:
	if mode != "play" or (zone == 2 and blast_stage < 3):
		return
	mode = "end"
	for i in 8:
		get_tree().create_timer(i * 0.45).timeout.connect(func(): play("escalera", -5.0, randf_range(0.9, 1.05)))
	if monster != null:
		monster.frozen = true
	var tw := create_tween()
	ui.fade_r.color = Color(0.9, 0.92, 0.95, 0.0)
	tw.tween_property(ui.fade_r, "color:a", 1.0, 3.5)
	tw.tween_callback(func():
		death_l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
		death_l.text = ui.vt("Arriba entra aire frío. Afuera está amaneciendo.\n\nSALISTE DE LAS GALERÍAS\n\n[E] Volver al inicio")
		death_l.visible = true)


func on_monster_state(s: String) -> void:
	mon_state = s
	# (18-11) musica de persecucion: entra cuando sale volando o te persigue; se va cuando te pierde de vista
	var on := s in ["VUELA", "PERSIGUE", "FLANQUEA", "ATACA"]
	if chase_mus == null:
		chase_mus = AudioStreamPlayer.new()
		chase_mus.stream = load("res://audio/persecucion.wav")
		if chase_mus.stream is AudioStreamWAV:
			(chase_mus.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(chase_mus.stream as AudioStreamWAV).loop_end = (chase_mus.stream as AudioStreamWAV).data.size() / 2
		chase_mus.bus = "Musica"           # respeta el volumen de Musica del menu
		chase_mus.volume_db = -60.0
		add_child(chase_mus)
	if on and not chase_on:
		chase_on = true
		if not chase_mus.playing:
			chase_mus.play()
		var tw := create_tween()
		tw.tween_property(chase_mus, "volume_db", -4.0, 0.6)
		tw.parallel().tween_property(music, "volume_db", -40.0, 0.6)
	elif not on and chase_on and s in ["INVESTIGA", "BUSCA", "PATRULLA", "SE_RETIRA", "QUIETO", "ACECHA"]:
		chase_on = false
		var tw2 := create_tween()
		tw2.tween_property(chase_mus, "volume_db", -60.0, 4.0)
		tw2.parallel().tween_property(music, "volume_db", -22.0, 4.0)
		tw2.tween_callback(chase_mus.stop)


var chase_mus: AudioStreamPlayer
var chase_on := false


var z2amb


func _z2_process(d: float) -> void:
	if z2amb != null and is_instance_valid(z2amb):
		z2amb.tick(d)
	if hurt_r != null:
		hurt_r.color.a = move_toward(hurt_r.color.a, 0.18 if (player.health < player.MAX_HEALTH and not dead) else 0.0, d * 0.5)
	if player.health < player.MAX_HEALTH and not dead:
		hurt_t += d                       # (18-11) ya no se recupera: el segundo golpe mata
	# latido: sube cuando el monstruo te acecha o persigue cerca
	var target := -60.0
	if monster != null and is_instance_valid(monster) and not dead:
		var dd: float = monster.global_position.distance_to(player.global_position)
		var alert := mon_state in ["PERSIGUE", "ACECHA", "LANZA", "ATACA", "FLANQUEA", "SE_RETIRA"]
		if alert or dd < 10.0:
			target = lerpf(-6.0, -24.0, clampf(dd / 22.0, 0.0, 1.0)) if alert else -26.0
	heart.volume_db = move_toward(heart.volume_db, target, d * 25.0)
	if heart.volume_db > -55.0 and not heart.playing:
		heart.play()
	elif heart.volume_db <= -59.0 and heart.playing:
		heart.stop()
	heart.pitch_scale = 1.25 if mon_state == "PERSIGUE" else 1.0


# ------------------------------------------------------------------ PRUEBA: picota -> pique -> zona 2 -> monstruo
## (25-11) Prueba de los muebles que se abren y la comida nueva: abre casilleros, cajones, refrigerador y el
## mueble del meson; toma cada objeto suelto con interact() como lo haria el jugador; saca capturas.
func _test_r05() -> void:
	_start_play()
	await _wait(1.0)
	has_pack = true
	has_helmet = true
	mode = "play"
	ui_mode = ""
	var cam_shot := func(eye: Vector3, at: Vector3, nm: String) -> void:
		player.global_position = eye - Vector3(0, 1.6, 0)
		player.velocity = Vector3.ZERO
		player.look_dir(at - eye)
		await _wait(0.9)
		await _shot(nm)
	if "muestra" in args:
		# envoltorios de cerca sobre la mesa de geologia, con una luz de estudio
		var ids := ["barra", "galletas", "mani", "chocolate", "jugo", "bebida", "duraznos", "leche"]
		for k in ids.size():
			var it: Node3D = level.stock_item(level.base, ids[k], Vector3(5.75 + 0.2 * k, 0.7875, 6.98), 0.35 if k % 2 == 0 else -0.3)
			if ids[k] == "mani":
				it.rotation.x = 0.0
				it.position.y = 0.7875
		var lt := OmniLight3D.new()
		lt.omni_range = 3.0
		lt.light_energy = 2.0
		level.base.add_child(lt)
		lt.global_position = Vector3(6.4, 1.6, 6.2)
		await cam_shot.call(Vector3(6.45, 1.15, 6.3), Vector3(6.45, 0.8, 7.0), "r07_envoltorios")
		await cam_shot.call(Vector3(6.0, 0.98, 6.62), Vector3(5.85, 0.8, 6.98), "r07_envoltorios_cerca")
		lt.queue_free()
	var opened := 0
	for n in level.base.find_children("*", "StaticBody3D", true, false):
		if not n.has_meta("inter"):
			continue
		var d: Dictionary = n.get_meta("inter")
		if String(d.get("kind", "")) == "open" and not d.get("locked", false) and not d.get("is_open", false):
			interact(n)
			opened += 1
	await _wait(1.0)
	print("PRUEBA r05: muebles abiertos=", opened)
	await cam_shot.call(Vector3(3.9, 1.55, 3.3), Vector3(3.9, 1.1, 2.2), "r05_casilleros")
	await cam_shot.call(Vector3(14.6, 1.5, 4.0), Vector3(15.6, 0.4, 4.3), "r05_meson")
	await cam_shot.call(Vector3(14.6, 1.55, 3.0), Vector3(15.8, 0.8, 2.6), "r05_refri")
	await cam_shot.call(Vector3(3.6, 1.5, 9.0), Vector3(2.4, 0.5, 9.2), "r05_consola")
	await cam_shot.call(Vector3(6.55, 1.5, 6.0), Vector3(6.55, 0.5, 7.0), "r05_mesa_cajones")
	await cam_shot.call(Vector3(14.4, 1.55, 8.6), Vector3(15.3, 0.9, 8.5), "r06_banco")
	await cam_shot.call(Vector3(12.2, 1.6, 5.3), Vector3(12.3, 0.75, 4.1), "r06_comedor")
	await cam_shot.call(Vector3(5.6, 1.6, 3.6), Vector3(5.6, 0.6, 2.2), "r06_escoba_sala")
	await cam_shot.call(Vector3(10.2, 1.6, -0.9), Vector3(8.9, 0.6, -1.9), "r06_escoba_pasillo")
	if level.get("mine") != null:
		for n in level.mine.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("inter"):
				var dm: Dictionary = n.get_meta("inter")
				if String(dm.get("kind", "")) == "open" and not dm.get("is_open", false):
					interact(n)
		await _wait(1.0)
		var tb2: Vector3 = level.mine.onf(Vector3(64.0, 0, 51.0))
		await cam_shot.call(tb2 + Vector3(1.0, 1.6, 0.6), tb2 + Vector3(0, 0.75, 0.2), "r06_mina_comedor")
		await cam_shot.call(level.mine.onf(Vector3(66.8, 0, 51.0)) + Vector3(0.9, 1.6, -0.4), level.mine.onf(Vector3(66.8, 0, 51.0)) + Vector3(0, 0.75, -0.6), "r06_mina_termo")
	# (25-11 c) prueba con la mira de verdad: para cada objeto suelto se buscan puntos de vista de un jugador
	# real (de pie u agachado, frente al mueble, a 0,5-0,9 m) y se lanza el mismo rayo que player.gd (que
	# atraviesa los cuerpos marcados pass_ray). Falla si desde ningun punto se puede apuntar al objeto.
	if level.get("mine") != null:
		for n in level.mine.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("inter"):
				var dm0: Dictionary = n.get_meta("inter")
				if String(dm0.get("kind", "")) == "open" and not dm0.get("is_open", false):
					interact(n)
		for n in level.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("stock") and n.has_meta("inter") and not n.get_meta("inter").get("opened", false):
				interact(n)
		await _wait(1.0)
	var space := get_world_3d().direct_space_state
	var aim_ok := 0
	var aim_bad := []
	# cajones: se prueba cada uno abierto SOLO (con todos abiertos, el de arriba tapa al de abajo, como debe ser)
	var drawers := {}
	for n in level.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter"):
			var dd0: Dictionary = n.get_meta("inter")
			if String(dd0.get("kind", "")) == "open" and dd0.get("slide", false) and dd0.get("part") != null:
				drawers[dd0["part"]] = dd0
	var hinged := []          # [pieza, rotacion cerrada, rotacion abierta]
	for n in level.find_children("*", "StaticBody3D", true, false):
		if not n.has_meta("inter"):
			continue
		var hd: Dictionary = n.get_meta("inter")
		if String(hd.get("kind", "")) == "open" and not hd.get("slide", false) and hd.get("part") != null and hd.get("is_open", false):
			hinged.append([hd["part"], hd["closed"], hd["open_to"]])
		elif n.has_meta("stock") and n.has_meta("lid") and hd.get("opened", false) and n.get_parent() == n.get_meta("lid"):
			var lid3: Node3D = n.get_meta("lid")
			hinged.append([lid3, lid3.rotation - (n.get_meta("lid_open") as Vector3), lid3.rotation])
	for n in level.find_children("*", "StaticBody3D", true, false):
		if not (n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == "grab"):
			continue
		var own: Node = n.get_parent().get_parent()
		if drawers.has(own):
			for pk in drawers:
				(pk as Node3D).position = drawers[pk]["closed"]
			(own as Node3D).position = drawers[own]["open_to"]
			for k in 2:
				await get_tree().physics_frame
		else:
			# puertas y tapas: abierta solo la del mueble de este objeto (las vecinas abiertas tapan, como debe ser)
			var origin: Vector3 = (own as Node3D).global_position
			for h in hinged:
				var hp: Node3D = h[0]
				(hp as Node3D).rotation = h[2] if (hp.get_parent() as Node3D).global_position.distance_to(origin) < 0.1 else h[1]
			for k in 2:
				await get_tree().physics_frame
		var tgt: Vector3 = (n.get_child(0) as Node3D).global_position
		var cont: Node3D = null
		var pp: Node = n.get_parent().get_parent()
		while pp != null and pp != level:
			if pp is Node3D and (pp.has_meta("prop") or pp.has_meta("ph") or pp.has_meta("stock")):
				cont = pp
				break
			pp = pp.get_parent()
		var fronts := []
		if cont != null and not cont.has_meta("stock"):
			var fw: Vector3 = -cont.global_transform.basis.z
			fw.y = 0.0
			fronts.append(fw.normalized())
		elif cont != null:
			var fw2: Vector3 = cont.global_transform.basis.z
			fw2.y = 0.0
			fronts.append(fw2.normalized())
		for k in 8:
			fronts.append(Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)))
		var fy: float = 0.0 if tgt.x < 30.0 else level.floor_y(tgt.x, tgt.z)
		var best := ""
		var found := false
		for fwv in fronts:
			for dist in [0.55, 0.8]:
				for eh in [1.62, 0.98]:
					var eye: Vector3 = Vector3(tgt.x, fy + eh, tgt.z) + (fwv as Vector3) * dist
					if not _head_fits(eye):
						continue
					var q := PhysicsRayQueryParameters3D.create(eye, eye + (tgt - eye).normalized() * 2.8, 1 | 16 | 32)
					q.exclude = [player.get_rid()]
					var hit := space.intersect_ray(q)
					var ex: Array[RID] = [player.get_rid()]
					while not hit.is_empty() and hit["collider"].has_meta("pass_ray") and ex.size() < 6:
						ex.append((hit["collider"] as CollisionObject3D).get_rid())
						q.exclude = ex
						hit = space.intersect_ray(q)
					if not hit.is_empty() and hit["collider"] == n:
						found = true
						break
					if best == "" and not hit.is_empty():
						var hc: Object = hit["collider"]
						best = String(hc.get_meta("inter").get("name", hc.get_meta("inter").get("kind", ""))) if hc.has_meta("inter") else String((hc as Node).name)
				if found:
					break
			if found:
				break
		if found:
			aim_ok += 1
		else:
			aim_bad.append("%s @%s tapa=%s" % [n.get_meta("inter")["item"], str(tgt.snapped(Vector3.ONE * 0.01)), best])
	print("PRUEBA r05 mira: ok=", aim_ok, " fallan=", aim_bad.size())
	for e in aim_bad:
		print("   MIRA FALLA ", e)
	# al reves: todo cerrado, nada de adentro se tiene que poder apuntar desde ningun lado
	var opens := []
	for n in level.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter"):
			var od: Dictionary = n.get_meta("inter")
			if String(od.get("kind", "")) == "open" and od.get("part") != null:
				opens.append(od)
				if od.get("slide", false):
					(od["part"] as Node3D).position = od["closed"]
				else:
					(od["part"] as Node3D).rotation = od["closed"]
	for k in 3:
		await get_tree().physics_frame
	var leaks := []
	var closed_n := 0
	for n in level.find_children("*", "StaticBody3D", true, false):
		if not (n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == "grab"):
			continue
		var holder: Node = n.get_parent().get_parent()
		if holder == level.base or holder == level or holder == level.get("mine"):
			continue                          # suelto en una mesa
		if holder.get_parent() != null and holder.get_parent().has_meta("stock"):
			continue                          # casillero de la mina (queda abierto)
		if holder.has_meta("stock"):
			continue
		closed_n += 1
		var tgt2: Vector3 = (n.get_child(0) as Node3D).global_position
		var fy2: float = 0.0 if tgt2.x < 30.0 else level.floor_y(tgt2.x, tgt2.z)
		var leak := ""
		for k in 12:
			var fw3 := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
			for dist in [0.5, 0.9]:
				for eh in [1.62, 0.98, 0.5]:
					var eye2: Vector3 = Vector3(tgt2.x, fy2 + eh, tgt2.z) + fw3 * dist
					if not _head_fits(eye2):
						continue
					var q2 := PhysicsRayQueryParameters3D.create(eye2, eye2 + (tgt2 - eye2).normalized() * 2.8, 1 | 16 | 32)
					var ex2: Array[RID] = [player.get_rid()]
					q2.exclude = ex2
					var h2 := space.intersect_ray(q2)
					while not h2.is_empty() and h2["collider"].has_meta("pass_ray") and ex2.size() < 6:
						ex2.append((h2["collider"] as CollisionObject3D).get_rid())
						q2.exclude = ex2
						h2 = space.intersect_ray(q2)
					if not h2.is_empty() and h2["collider"] == n:
						leak = "desde %s" % str(eye2.snapped(Vector3.ONE * 0.01))
						break
				if leak != "":
					break
			if leak != "":
				break
		if leak != "":
			leaks.append("%s @%s %s" % [n.get_meta("inter")["item"], str(tgt2.snapped(Vector3.ONE * 0.01)), leak])
	print("PRUEBA r05 cerrado: objetos dentro de muebles cerrados=", closed_n, " alcanzables a traves=", leaks.size())
	for e in leaks:
		print("   A TRAVES ", e)
	for od in opens:
		if od.get("is_open", false):
			if od.get("slide", false):
				(od["part"] as Node3D).position = od["open_to"]
			else:
				(od["part"] as Node3D).rotation = od["open_to"]
	# tomar todo lo suelto
	var before := inventory.duplicate()
	var grabbed := []
	for n in level.base.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == "grab":
			grabbed.append(String(n.get_meta("inter")["item"]))
			interact(n)
	await _wait(0.3)
	print("PRUEBA r05: tomados=", grabbed.size(), " ", grabbed)
	print("PRUEBA r05: inventario antes=", before, " despues=", inventory)
	# casillero de la mina: se abre al tiro y deja las cosas a la vista
	var lk := 0
	if level.get("mine") != null:
		for n in level.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("stock") and n.has_meta("inter") and (n as Node3D).global_position.x > 50.0:
				interact(n)
				lk += 1
				if lk == 1:
					var lp: Vector3 = (n as Node3D).global_position
					await _wait(0.6)
					await cam_shot.call(lp + Vector3(0, 1.55, 1.3), lp + Vector3(0, 1.0, 0), "r05_casillero_mina")
		var g2 := 0
		for n in level.find_children("*", "StaticBody3D", true, false):
			if n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == "grab" and (n as Node3D).global_position.x > 50.0:
				interact(n)
				g2 += 1
		print("PRUEBA r05: casilleros mina=", lk, " tomados=", g2)
	# comer y beber todo lo nuevo
	in_mine = true
	hunger = 0.1
	thirst = 0.1
	for id in ["duraznos", "jugo", "bebida", "galletas", "chocolate", "mani", "pan"]:
		if inventory.has(id):
			select_item(id)
			inv_use()
	print("PRUEBA r05: hambre=%.2f sed=%.2f" % [hunger, thirst])
	for id in ["duraznos", "jugo", "bebida", "galletas", "chocolate", "mani", "pan", "barra", "agua"]:
		give(id)
	await _skip_dialog()
	ui_mode = ""
	player.global_position = Vector3(6.0, 0.1, 6.5)
	await _wait(0.5)
	for p in 3:
		toggle_inv()
		await _wait(0.6)
		inv_pocket(p)
		await _wait(0.9)
		await _shot("r05_bolsillo_%d" % p)
		if p == 2 and "diag" in args:
			var tests := {"sin_frontal": bag_flaps[0], "sin_org": bag_flaps[2], "sin_bandas": bag_bands[2]}
			for nm in tests:
				(tests[nm] as Node3D).visible = false
				await _wait(0.4)
				await _shot("r05_b2_" + nm)
				(tests[nm] as Node3D).visible = true
			for ch in bag_node.get_children():
				print("BAGPART ", ch.name, " ", ch.get_class())
		toggle_inv()
		await _wait(0.3)


## (25-11 d) cabe la cabeza del jugador en ese punto (nada solido a menos de 18 cm): para que las pruebas de
## la mira no miren desde dentro de un mueble o entre el mueble y la pared
func _head_fits(p: Vector3) -> bool:
	var sp := SphereShape3D.new()
	sp.radius = 0.18
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sp
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = 1 | 32
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _find_inter(kind: String) -> Node:
	for n in level.get_children():
		if n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == kind:
			return n
	return null


func _z2_test() -> void:
	if "--picar" in args:
		await _pick_real_test()
		get_tree().quit()
		return
	if "--z2amb" in args:
		# (18-11) ambiente de la zona 2: vistas de cada lugar con el demonio congelado lejos
		_start_play()
		in_mine = true
		has_pack = true
		_build_zone2()
		monster.frozen = true
		monster.respawn(level.center(66, 57))
		await _wait(3.0)
		for v in [[5.0, 5.0, -90.0, "z2a_llegada"], [7.0, 5.0, 90.0, "z2a_tablero"], [17.0, 5.0, 90.0, "z2a_j1"], [24.0, 5.0, -90.0, "z2a_via"],
				[31.0, 24.0, -90.0, "z2a_trofeos"], [33.0, 5.0, 0.0, "z2a_j3"], [57.0, 42.0, -90.0, "z2a_berilo"], [62.0, 40.0, 180.0, "z2a_corazon"]]:
			await _view(v[0], v[1], v[2], v[3], true)
		# cada frase rayada, de frente a 2,2 m con la lampara
		print("PRUEBA trofeos colgados=", z2amb.trophies)
		var nl := 0
		for lb in z2amb.get_children():
			if not (lb is Decal) or nl >= 8 or not String((lb as Decal).texture_albedo.resource_path).contains("z2_raya"):
				continue
			var lp: Vector3 = (lb as Decal).global_position
			var nrm: Vector3 = (lb as Decal).global_transform.basis.y
			var eye: Vector3 = lp + nrm * 2.2
			player.global_position = Vector3(eye.x, level.floor_y(eye.x, eye.z) + 0.1, eye.z)
			player.look_dir(lp - (player.global_position + Vector3(0, 1.62, 0)))
			player.lamp.visible = true
			await _wait(0.8)
			await _shot("z2a_muro_%d" % nl)
			nl += 1
		# cascos colgados vistos desde abajo
		var tc: Vector3 = level.center(33, 24)
		player.global_position = Vector3(tc.x + 3.0, level.floor_y(tc.x + 3.0, tc.z) + 0.1, tc.z)
		player.look_dir(tc + Vector3(0, level.floor_y(tc.x, tc.z) - tc.y + 2.3, 0) - (player.global_position + Vector3(0, 1.62, 0)))
		await _wait(0.8)
		await _shot("z2a_trofeos_arriba")
		print("PRUEBA z2amb ok")
		get_tree().quit()
		return
	if "--golpe" in args:
		# (18-11) primer golpe: al piso con sangre en pantalla y el monstruo saborea; el segundo mata
		_start_play()
		in_mine = true
		has_pack = true
		_build_zone2()
		await _wait(2.0)
		var pp: Vector3 = player.global_position
		var fw := Vector3(sin(player.yaw + PI), 0, cos(player.yaw + PI))
		monster.respawn(pp + fw * 2.0)
		monster._to(11)
		var tp: Vector3 = pp - monster.global_position
		monster.rotation.y = atan2(tp.x, tp.z)
		player.look_dir(monster.global_position + Vector3(0, 1.6, 0) - player.cam.global_position)
		player_hit(-fw)
		monster.start_savor()
		await _wait(0.6)
		await _shot("golpe_piso")
		await _wait(2.6)
		player.look_dir(monster.global_position + Vector3(0, 1.8, 0) - player.cam.global_position)
		await _shot("saborea_lame")
		await _wait(0.6)
		await _shot("saborea_grito")
		await _wait(1.6)
		await _shot("saborea_baile")
		print("PRUEBA primer golpe: salud=%d muerto=%s estado=%s" % [player.health, dead, mon_state])
		await _wait(4.0)
		player_hit(fw)
		await _wait(0.3)
		print("PRUEBA segundo golpe: muerto=%s" % dead)
		get_tree().quit()
		return
	if "--cajon" in args:
		_start_play()
		in_mine = true
		has_pack = true
		_build_zone2()
		monster.verbose = true
		await _wait(2.0)
		await _z2_box_test()
		get_tree().quit()
		return
	_start_play()
	in_mine = true
	has_helmet = true
	has_pack = true
	_env_for(true)
	player.lamp.visible = true
	# 1) la picota en la tronadura
	var pk := _find_inter("pick")
	player.global_position = pk.global_position + Vector3(0, 0.2, 1.6)
	player.look_dir(pk.global_position - player.cam.global_position)
	await _wait(1.2)
	await _shot("z2_picota_suelo")
	print("PRUEBA foco picota=%s aviso='%s'" % [player.focus == pk, ui.prompt.text])
	take_pick(pk)
	await _wait(1.0)
	await _shot("z2_picota_mano")
	# 2) (nivel -640 rehecho) romper las rocas que tapan la grieta de la frente
	var mine = level.mine
	var wz: Vector3 = mine.plug_c
	player.global_position = wz + Vector3(2.2, 0.2, 0.0)
	player.look_dir(wz + Vector3(0, 0.6, 0) - player.cam.global_position)
	await _wait(1.0)
	await _shot("z2_pique_tapado")
	var swings := 0
	while mine.plug_left() > 0 and swings < 80:
		var best: Node3D = null
		for r in level._alive_rocks():
			var rp0: Vector3 = (r as Node3D).global_position
			if absf(rp0.x - wz.x) > 1.6 or absf(rp0.z - wz.z) > 2.0:
				continue
			if best == null or rp0.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
				best = r
		if best == null:
			await _wait(0.5)
			swings += 1
			continue
		var rp: Vector3 = best.global_position
		var dv: Vector3 = rp - player.global_position
		dv.y = 0
		player.global_position = rp - dv.normalized() * 1.5 + Vector3(0, 0.1, 0)
		player.global_position.y = level.floor_y(player.global_position.x, player.global_position.z) + 0.1
		await _wait(0.15)
		player.look_dir(rp - player.cam.global_position)
		pickaxe.swing()
		swings += 1
		await _wait(0.85)
	print("PRUEBA rocas restantes=%d golpes=%d objetivo='%s'" % [mine.plug_left(), swings, objective])
	await _wait(1.5)
	await _shot("z2_pique_libre")
	# 3) bajar por la escalera del fondo de la grieta
	go_deep()
	# (18-11) ahora se baja por la escalera y uno se cae: se espera a despertar en el fondo
	var tz := 0.0
	while (zone != 2 or mode != "play") and tz < 60.0:
		await get_tree().process_frame
		tz += get_process_delta_time()
	await _wait(1.0)
	print("PRUEBA zona=%d modo=%s objetivo='%s' celda=%s piso=%s" % [zone, mode, objective, level.cell_of(player.global_position), player.is_on_floor()])
	await _shot("z2_llegada")
	monster.verbose = true
	# 4) vistas de la zona 2
	for v in [[18.0, 5.0, 90.0, "z2_j1"], [33.0, 6.0, 180.0, "z2_j3"], [33.0, 22.0, 180.0, "z2_caverna"], [18.0, 44.0, 0.0, "z2_j6"], [61.0, 41.0, -60.0, "z2_gran_caverna"], [62.0, 4.0, -90.0, "z2_sala_maquinas"], [69.0, 4.0, -90.0, "z2_salida"]]:
		monster.frozen = true
		await _view(v[0], v[1], v[2], v[3], true)
	# 5) el monstruo de cerca
	monster.frozen = true
	var mp: Vector3 = level.center(33, 24)
	monster.respawn(mp)
	player.global_position = mp + Vector3(0, 0.2, 5.0)
	player.look_dir(monster.global_position + Vector3(0, 1.6, 0) - player.cam.global_position)
	monster.rotation.y = 0.0
	await _wait(1.5)
	await _shot("z2_monstruo")
	# 6) te ve de lejos con la lampara: acecha y lanza piedras
	monster.frozen = false
	var j1: Vector3 = level.center(33, 21)
	monster.respawn(level.center(33, 25))
	monster.rotation.y = PI
	monster._to(1)
	player.global_position = level.center(33, 19) + Vector3(0, 0.2, 0)
	player.look_dir(Vector3(0, 0, 1))
	var states := {}
	var t0 := 0.0
	var dbg := 0.0
	while t0 < 22.0:
		await get_tree().physics_frame
		t0 += get_physics_process_delta_time()
		states[mon_state] = true
		dbg += get_physics_process_delta_time()
		if dbg > 1.0:
			dbg = 0.0
			var fw := Vector3(sin(monster.rotation.y), 0, cos(monster.rotation.y))
			var tp: Vector3 = player.global_position - monster.global_position
			tp.y = 0
			print("PRUEBA dbg los=%s dist=%.1f cono=%.2f notice=%.2f lamp=%s" % [monster.sees_player(), tp.length(), fw.dot(tp.normalized()), monster.notice, player.lamp.visible])
	print("PRUEBA acecho estados=%s" % [states.keys()])
	await _shot("z2_acecho")
	# 7) persecucion y huida corriendo: debe flanquear en vez de seguir el rastro
	monster.respawn(level.center(28, 17))
	monster._start_chase()
	player.global_position = level.center(25, 16) + Vector3(0, 0.2, 0)
	player.scripted = true
	player.s_run = true
	var route: Array = _bfs_path(Vector2i(25, 16), Vector2i(5, 17))
	states = {}
	for c in route:
		var goal: Vector3 = level.center(c.x, c.y)
		var tt := 0.0
		while tt < 3.0:
			var dv2: Vector3 = goal - player.global_position
			dv2.y = 0
			if dv2.length() < 0.7:
				break
			player.yaw = atan2(-dv2.x, -dv2.z)
			player.s_move = Vector2(0, -1)
			await get_tree().physics_frame
			tt += get_physics_process_delta_time()
			states[mon_state] = true
		if dead:
			break
	player.s_move = Vector2.ZERO
	var t1 := 0.0
	while t1 < 6.0:
		await get_tree().physics_frame
		t1 += get_physics_process_delta_time()
		states[mon_state] = true
	print("PRUEBA huida estados=%s salud=%d muerto=%s dist=%.1f" % [states.keys(), player.health, dead, monster.global_position.distance_to(player.global_position)])
	# 8) quedarse quieto frente a el: dos golpes y muere; luego reintento
	player.s_run = false
	monster.respawn(player.global_position + Vector3(2.0, 0, 0))
	monster._start_chase()
	var t2 := 0.0
	while not dead and t2 < 25.0:
		await get_tree().physics_frame
		t2 += get_physics_process_delta_time()
		if mon_state == "SE_RETIRA" and t2 > 3.0:
			monster.respawn(player.global_position + Vector3(2.0, 0, 0))
			monster._start_chase()
	print("PRUEBA muerte=%s tras %.1fs muertes=%d" % [dead, t2, deaths])
	await _wait(2.6)
	await _shot("z2_muerte")
	_retry()
	await _wait(2.0)
	print("PRUEBA reintento modo=%s celda=%s salud=%d monstruo_dist=%.1f" % [mode, level.cell_of(player.global_position), player.health, monster.global_position.distance_to(player.global_position)])
	await _shot("z2_reintento")
	player.scripted = false
	await _z2_box_test()
	# 9) dinamita en el derrumbe de la salida
	monster.frozen = true
	monster.respawn(level.center(5, 5))
	var bface: Vector3 = level.charge_pos + Vector3(-1.4, 0, 0)
	player.global_position = Vector3(bface.x, level.floor_y(bface.x, bface.z) + 0.2, bface.z)
	player.look_dir(level.charge_pos + Vector3(1.4, 0.4, 0) - player.cam.global_position)
	await _wait(1.0)
	print("PRUEBA derrumbe aviso='%s'" % ui.prompt.text)
	await _shot("z2_derrumbe")
	give("dinamita")
	give("mechero")
	_use_blast()
	await _wait(0.5)
	_use_blast()
	await _wait(1.5)
	await _shot("z2_mecha")
	var safe: Vector3 = level.center(62, 9)
	player.global_position = safe + Vector3(0, 0.2, 0)
	player.look_dir(level.charge_pos - player.cam.global_position)
	await _wait(FUSE_SECS - 1.5)
	await _wait(0.15)
	await _shot("z2_explosion")
	await _wait(2.0)
	print("PRUEBA explosion etapa=%d salud=%d muerto=%s monstruo=%s dist_monstruo=%.0f" % [blast_stage, player.health, dead, mon_state, monster.global_position.distance_to(player.global_position)])
	var t3 := 0.0
	var d0: float = monster.global_position.distance_to(player.global_position)
	while t3 < 8.0:
		await get_tree().physics_frame
		t3 += get_physics_process_delta_time()
	print("PRUEBA el monstruo viene: %.0f m -> %.0f m (%s)" % [d0, monster.global_position.distance_to(player.global_position), mon_state])
	monster.frozen = true
	# 10) salida
	var ex: Vector3 = level.center(level.Z2_EXIT.x, level.Z2_EXIT.y)
	player.global_position = ex + Vector3(-1.8, 0.2, 0)
	player.look_dir(ex + Vector3(0.4, 1.0, 0) - player.cam.global_position)
	await _wait(1.0)
	print("PRUEBA salida aviso='%s'" % ui.prompt.text)
	_win()
	await _wait(5.0)
	await _shot("z2_fin")
	print("PRUEBA fin modo=%s" % mode)
	get_tree().quit()


# ------------------------------------------------------------------ DINAMITA EN EL DERRUMBE DE LA SALIDA
var blast_stage := 0          # 0 sellado, 1 dinamita puesta, 2 mecha encendida, 3 abierto
var charge_node: Node3D
var fuse_player: AudioStreamPlayer3D
var ring_player: AudioStreamPlayer
const FUSE_SECS := 12.0
const BLAST_KILL := 9.0
const BLAST_HURT := 17.0


func _use_blast() -> void:
	match blast_stage:
		0:
			if not inventory.has("dinamita"):
				ui.toast("Rocas enormes trabadas. Con la picota tardarías días.\nUn derrumbe así se abre con explosivo.", 4.0)
				return
			take("dinamita")
			blast_stage = 1
			_place_charge()
			play3d("rebuscar", level.charge_pos, -6.0)
			objective = "Enciende la mecha y aléjate"
			ui.toast("Dinamita colocada entre las rocas." + ("" if inventory.has("mechero") else "\nFalta algo para encender la mecha."), 4.0)
		1:
			if not inventory.has("mechero"):
				ui.toast("Necesitas fuego para encender la mecha.", 3.0)
				return
			blast_stage = 2
			play3d("mechero", level.charge_pos, -2.0)
			fuse_player = AudioStreamPlayer3D.new()
			fuse_player.stream = streams["mecha"]
			fuse_player.unit_size = 2.0
			fuse_player.max_distance = 18.0
			fuse_player.bus = "Cueva"
			level.add_child(fuse_player)
			fuse_player.global_position = level.charge_pos
			fuse_player.play()
			_fuse_spark()
			objective = "¡Aléjate de la dinamita!"
			ui.toast("¡Mecha encendida! Tienes %d segundos.\nAléjate todo lo que puedas." % int(FUSE_SECS), 4.0)
			get_tree().create_timer(FUSE_SECS).timeout.connect(_explode)


func _place_charge() -> void:
	charge_node = Node3D.new()
	level.add_child(charge_node)
	charge_node.global_position = level.charge_pos
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.1, 0.07)
	red.roughness = 0.7
	for k in 3:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.028
		cm.bottom_radius = 0.028
		cm.height = 0.22
		c.mesh = cm
		c.material_override = red
		c.rotation = Vector3(0, 0, PI * 0.5)
		c.position = Vector3(0, k * 0.05 - 0.02, (k - 1) * 0.04)
		charge_node.add_child(c)
	var fuse := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.004
	fm.bottom_radius = 0.004
	fm.height = 0.6
	fuse.mesh = fm
	fuse.material_override = level.mats["dark"]
	fuse.rotation = Vector3(0, 0, PI * 0.5)
	fuse.position = Vector3(-0.38, -0.12, 0)
	charge_node.add_child(fuse)


func _fuse_spark() -> void:
	var sp := OmniLight3D.new()
	sp.light_color = Color(1.0, 0.6, 0.25)
	sp.light_energy = 1.4
	sp.omni_range = 2.5
	charge_node.add_child(sp)
	sp.position = Vector3(-0.68, -0.1, 0)
	var tw := create_tween().set_loops(int(FUSE_SECS / 0.1))
	tw.tween_callback(func():
		if is_instance_valid(sp):
			sp.light_energy = randf_range(0.6, 2.0))
	tw.tween_interval(0.1)
	# la chispa avanza por la mecha hacia los cartuchos
	var tw2 := create_tween()
	tw2.tween_property(sp, "position:x", -0.12, FUSE_SECS)


func _explode() -> void:
	if blast_stage != 2:
		return
	blast_stage = 3
	var at: Vector3 = level.charge_pos
	if fuse_player != null:
		fuse_player.queue_free()
	if charge_node != null:
		charge_node.queue_free()
	var dd: float = player.global_position.distance_to(at)
	# sonido: fuerte en todas partes (se escucha en toda la mina)
	play("explosion", clampf(4.0 - dd * 0.12, -6.0, 4.0))
	play3d("explosion", at, 8.0)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.75, 0.45)
	fl.light_energy = 16.0
	fl.omni_range = 22.0
	level.add_child(fl)
	fl.global_position = at + Vector3(0, 1.0, 0)
	var tw := create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.5)
	tw.tween_callback(fl.queue_free)
	for rk in level.blast_rocks:
		if is_instance_valid(rk):
			if pickaxe != null:
				pickaxe._chips((rk as Node3D).global_position, 4, (rk as Node).get_meta("inter")["r"] * 0.35)
				pickaxe._dust((rk as Node3D).global_position, Vector3.UP, 50)
			rk.queue_free()
	player.shake(clampf(2.2 - dd * 0.05, 0.4, 2.0))
	ring_player = _ring_once(clampf(-2.0 - dd * 0.5, -26.0, -4.0), 5.0)
	# la musica y el ambiente se apagan un momento (oidos tapados)
	var mb := AudioServer.get_bus_index("Cueva")
	AudioServer.set_bus_volume_db(mb, -18.0)
	get_tree().create_timer(4.0).timeout.connect(func(): AudioServer.set_bus_volume_db(mb, 0.0))
	if dd < BLAST_KILL:
		hurt_r.color.a = 0.9
		_die("LA EXPLOSIÓN TE ALCANZÓ")
		return
	if dd < BLAST_HURT:
		player.health = maxi(1, player.health - 1)
		hurt_t = 0.0
		hurt_r.color.a = 0.6
		ui.toast("Estabas demasiado cerca. Te zumban los oídos...", 3.0)
	# el monstruo lo oye en toda la mina: viene corriendo; si estaba muy cerca, venia de lejos
	if monster != null and is_instance_valid(monster):
		if monster.global_position.distance_to(player.global_position) < 35.0:
			var far: Vector3 = monster.global_position
			for c in [Vector2i(5, 5), Vector2i(18, 16), Vector2i(33, 5), Vector2i(18, 44), Vector2i(15, 32)]:
				var p: Vector3 = level.center(c.x, c.y)
				if p.distance_to(player.global_position) > far.distance_to(player.global_position):
					far = p
			monster.respawn(far)
		monster.alarm()
	objective = "¡Corre a la salida!"
	get_tree().create_timer(1.5).timeout.connect(func(): ui.toast("Se escucha un rugido. Algo viene corriendo.\n¡Corre a la salida!", 4.0))


# ------------------------------------------------------------------ ESCONDERSE EN CAJONES
var hiding: StaticBody3D = null
var lid_open := false
var box_view_mat: ShaderMaterial
var box_exp_tw: Tween
var hide_yaw := 0.0
var hide_from := Vector3.ZERO
var hide_lamp := false
var hide_dark: ColorRect
var hide_slit: Control
var hide_l: Label
var lp_fx: AudioEffectLowPassFilter


func _hide_ui() -> void:
	if hide_dark != null:
		return
	hide_dark = ColorRect.new()
	hide_dark.color = Color(0.0, 0.0, 0.0, 0.985)
	# (18-11) una sola capa con shader: rendija ancha con bordes suaves o, con la tapa cerrada, dos rendijas
	# finas entre las tablas (antes negro total y una franja dura del 20 %)
	box_view_mat = ShaderMaterial.new()
	box_view_mat.shader = load("res://game/box_view.gdshader")
	hide_dark.material = box_view_mat
	hide_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	hide_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide_dark.visible = false
	ui.add_child(hide_dark)
	# rendija: solo se ve una franja horizontal entre la tapa y el borde del cajon
	hide_slit = Control.new()
	hide_slit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hide_slit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide_slit.visible = false
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0.0, 0.0, 0.0, 1.0)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_left = 0.0
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 0.6
		r.anchor_bottom = 0.4 if top else 1.0
		hide_slit.add_child(r)
		# borde de madera de la tapa (un poco de textura de luz en el canto)
		var edge := ColorRect.new()
		edge.color = Color(0.16, 0.11, 0.07, 1.0)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.anchor_left = 0.0
		edge.anchor_right = 1.0
		edge.anchor_top = 0.385 if top else 0.6
		edge.anchor_bottom = 0.4 if top else 0.615
		hide_slit.add_child(edge)
	ui.add_child(hide_slit)
	hide_l = Label.new()
	hide_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hide_l.position = Vector2(-220, -46)
	hide_l.size = Vector2(440, 30)
	hide_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hide_l.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75, 0.75))
	hide_l.add_theme_font_size_override("font_size", 12)
	hide_l.visible = false
	ui.add_child(hide_l)
	# dentro del cajon todo suena apagado
	lp_fx = AudioEffectLowPassFilter.new()
	lp_fx.cutoff_hz = 1400.0
	AudioServer.add_bus_effect(0, lp_fx)
	AudioServer.set_bus_effect_enabled(0, AudioServer.get_bus_effect_count(0) - 1, false)


func _lp(on: bool) -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == lp_fx:
			AudioServer.set_bus_effect_enabled(0, i, on)


func _enter_box(f: Node) -> void:
	_hide_ui()
	hiding = f
	lid_open = false
	set_focus(f, null)
	player.focus = null
	hide_from = player.global_position
	hide_lamp = player.lamp.visible
	player.lamp.visible = false
	if pickaxe != null and pickaxe.out:
		pickaxe.toggle()
	ui_mode = "hide"
	player.set_physics_process(false)
	player.collision_layer = 0
	player.velocity = Vector3.ZERO
	var h: float = f.get_meta("height")
	# agachado adentro: los ojos quedan justo bajo la tapa
	player.global_position = Vector3(f.global_position.x, f.global_position.y + h - 0.1 - 1.62, f.global_position.z)
	hide_yaw = wrapf((f as Node3D).rotation.y + PI, -PI, PI)
	player.yaw = hide_yaw
	player.pitch = -0.1
	player.rotation.y = player.yaw
	cam_fx().rotation.x = player.pitch
	# la camara no dibuja el propio cajon mientras uno esta adentro: por la rendija y las grietas se ve afuera
	# (antes se veia la pared interior de tablas); el marco lo pone box_view.gdshader
	for mi in (f as Node).find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1 << 18
	player.cam.cull_mask &= ~(1 << 18)
	var lid: Node3D = f.get_meta("lid")
	var tw := create_tween()
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (-1.1), 0.25)
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (0.0), 0.35)
	play3d("caja_abre", f.global_position, -8.0)
	tw.tween_callback(func():
		play3d("caja_cierra", f.global_position, -6.0)
		box_view_mat.set_shader_parameter("open", 0.0)
		hide_dark.visible = true
		_lp(true))
	# adentro el ojo se acostumbra a la oscuridad: se ve lo que pasa afuera por las rendijas
	if box_exp_tw != null:
		box_exp_tw.kill()
	box_exp_tw = create_tween()
	box_exp_tw.tween_property(env, "tonemap_exposure", 3.0, 2.0)
	hide_l.text = ui.vt("[E] levantar la tapa   ·   [ESPACIO] salir")
	hide_l.visible = true
	# si el monstruo te vio entrar, viene a revisar el cajon (no lo abre si no te delatas)
	if monster != null and is_instance_valid(monster) and mon_state in ["PERSIGUE", "ACECHA", "FLANQUEA", "LANZA"]:
		var q := PhysicsRayQueryParameters3D.create(monster.global_position + Vector3(0, 2, 0), f.global_position + Vector3(0, 1, 0), 1)
		q.exclude = [f.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			monster.check_box(f.global_position)


func _toggle_lid() -> void:
	if hiding == null:
		return
	lid_open = not lid_open
	var f := hiding
	var lid: Node3D = hiding.get_meta("lid")
	var tw := create_tween()
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (-0.32 if lid_open else 0.0), 0.3).set_trans(Tween.TRANS_SINE)
	play3d("caja_mira" if lid_open else "caja_baja", hiding.global_position, -14.0)
	hide_dark.visible = true
	hide_slit.visible = false
	create_tween().tween_property(box_view_mat, "shader_parameter/open", 1.0 if lid_open else 0.0, 0.3)
	_lp(not lid_open)
	hide_l.text = ui.vt(("[E] bajar la tapa   ·   [ESPACIO] salir" if lid_open else "[E] levantar la tapa   ·   [ESPACIO] salir"))
	if not lid_open:
		player.yaw = hide_yaw
		player.pitch = -0.1


func _process_hiding() -> void:
	if hiding == null:
		return
	player.rotation.y = player.yaw
	cam_fx().rotation.x = player.pitch


func _exit_box() -> void:
	if hiding == null:
		return
	var f := hiding
	hiding = null
	lid_open = false
	hide_dark.visible = false
	hide_slit.visible = false
	hide_l.visible = false
	_lp(false)
	ui_mode = ""
	if box_exp_tw != null:
		box_exp_tw.kill()
	box_exp_tw = create_tween()
	box_exp_tw.tween_property(env, "tonemap_exposure", 1.0, 1.2)
	for mi in (f as Node).find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1
	var lid: Node3D = f.get_meta("lid")
	var tw := create_tween()
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (-1.4), 0.25)
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (0.0), 0.4)
	play3d("caja_abre", f.global_position, -6.0)
	# sale por el lado que tenga espacio real para la capsula del jugador (prueba 16 puntos alrededor)
	player.global_position = _free_spot_near(f.global_position, hide_from, hide_yaw)
	player.collision_layer = 2
	player.set_physics_process(true)
	player.lamp.visible = hide_lamp


## Levantaste la tapa con el monstruo encima: abre el cajon de golpe, te saca y te mata (sin segunda oportunidad).
func box_grab(m: Node3D) -> void:
	if auto:
		print("PRUEBA box_grab hiding=%s dead=%s lid=%s" % [hiding, dead, lid_open])
	if hiding == null or dead:
		return
	var f := hiding
	hide_slit.visible = false
	hide_dark.visible = false
	create_tween().tween_property(env, "tonemap_exposure", 1.0, 0.4)
	for mi in (f as Node).find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1
	hide_l.visible = false
	_lp(false)
	ui_mode = ""
	if not first_blood:
		# (18-11) la primera vez te saca de un tiron, te tira al piso y se queda saboreando tu sangre
		first_blood = true
		player.health = 1
		play("rugido", 4.0, 1.05)
		var lid1: Node3D = f.get_meta("lid")
		var tw1 := create_tween()
		tw1.tween_property(lid1, "rotation:x", float(f.get_meta("lid_rx")) + (-2.2), 0.12).set_trans(Tween.TRANS_BACK)
		tw1.tween_callback(func():
			hiding = null
			player.collision_layer = 2
			player.global_position = _free_spot_near(f.global_position, hide_from, hide_yaw)
			player.lamp.visible = hide_lamp
			var away: Vector3 = player.global_position - m.global_position
			away.y = 0.0
			_knockdown(away.normalized() if away.length() > 0.01 else Vector3.FORWARD)
			m.start_savor())
		return
	dead = true
	deaths += 1
	mode = "dead"
	play("rugido", 4.0, 1.05)
	var lid: Node3D = f.get_meta("lid")
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(lid, "rotation:x", float(f.get_meta("lid_rx")) + (-2.2), 0.12).set_trans(Tween.TRANS_BACK)
	# te levanta: la camara sube y gira hacia su cara
	var face: Vector3 = m.global_position + Vector3(0, 2.0, 0)
	tw.tween_callback(func():
		play("golpe", 2.0, 0.8)
		player.look_dir(face - player.cam.global_position))
	tw.tween_property(player, "global_position", player.global_position + Vector3(0, 1.1, 0) + (m.global_position - f.global_position).normalized() * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cam_fx(), "rotation:z", -0.6, 0.45)
	tw.tween_callback(func():
		player.shake(1.2)
		hurt_r.color.a = 0.9
		play("golpe", 4.0, 0.7))
	tw.tween_interval(0.25)
	tw.tween_property(ui.fade_r, "color:a", 1.0, 0.6)
	tw.tween_callback(func():
		hiding = null
		player.collision_layer = 2
		player.set_physics_process(true)
		death_l.text = ui.vt("TE SACÓ DEL CAJÓN\n\n[E] Reintentar desde el fondo del pique")
		death_l.visible = true)


func _z2_box_test() -> void:
	# 8b) cajones: escondido con la tapa cerrada no te encuentra; si miras con el cerca, te saca
	var hbx: StaticBody3D = level.hide_boxes[3]
	player.global_position = hbx.global_position + Vector3(0, 0.2, 0) + (hbx.global_transform.basis.z) * 1.3
	player.look_dir(hbx.global_position - player.cam.global_position)
	await _wait(0.8)
	print("PRUEBA cajon aviso='%s'" % ui.prompt.text)
	monster.frozen = false
	monster.respawn(hbx.global_position + Vector3(6.0, 0, 0))
	monster._start_chase()
	await _wait(0.3)
	_enter_box(hbx)
	await _wait(1.0)
	await _shot("z2_cajon_cerrado")
	var t5 := 0.0
	var states := {}
	var closest := 99.0
	while t5 < 14.0:
		await get_tree().physics_frame
		t5 += get_physics_process_delta_time()
		states[mon_state] = true
		closest = minf(closest, monster.global_position.distance_to(hbx.global_position))
	print("PRUEBA escondido estados=%s muerto=%s mas_cerca=%.1f" % [states.keys(), dead, closest])
	monster.frozen = true
	monster.respawn(hbx.global_position + Vector3(0, 0, 0) - hbx.global_transform.basis.z * -7.0)
	_toggle_lid()
	await _wait(0.8)
	await _shot("z2_cajon_rendija")
	_toggle_lid()
	# de espaldas a 3 m: se le puede mirar por la rendija sin que pase nada
	monster.frozen = false
	# a 3 m del cajon, hacia el lado donde no hay roca (antes caia detras de un muro y no podia ver la rendija)
	var mpos: Vector3 = hbx.global_position + hbx.global_transform.basis.z * 3.0
	for dv in [hbx.global_transform.basis.z, -hbx.global_transform.basis.z, hbx.global_transform.basis.x, -hbx.global_transform.basis.x]:
		var cand: Vector3 = hbx.global_position + (dv as Vector3) * 3.0
		var qq := PhysicsRayQueryParameters3D.create(hbx.global_position + Vector3(0, 1.0, 0), cand + Vector3(0, 1.0, 0), 1)
		qq.exclude = [hbx.get_rid(), player.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(qq).is_empty():
			mpos = cand
			break
	monster.respawn(mpos)
	monster._to(11)
	var away: Vector3 = mpos - hbx.global_position
	monster.rotation.y = atan2(away.x, away.z)
	await _wait(0.5)
	_toggle_lid()
	await _wait(2.0)
	print("PRUEBA espalda con la tapa arriba: muerto=%s estado=%s" % [dead, mon_state])
	await _shot("z2_cajon_espalda")
	_toggle_lid()
	await _wait(0.6)
	monster.respawn(mpos)
	monster._to(11)                     # quieto y mirando el cajon (en ACECHA se alejaba y la prueba no era estable)
	monster.rotation.y = atan2(-away.x, -away.z)
	await _wait(1.0)
	_toggle_lid()
	var t6 := 0.0
	while not dead and t6 < 5.0:
		await get_tree().physics_frame
		t6 += get_physics_process_delta_time()
	var qd := PhysicsRayQueryParameters3D.create(monster.global_position + Vector3(0, 2.0, 0), player.cam.global_position, 1)
	qd.exclude = [hbx.get_rid(), player.get_rid()]
	var rd := get_world_3d().direct_space_state.intersect_ray(qd)
	if not rd.is_empty():
		print("PRUEBA rayo choca con ", rd["collider"], " ", (rd["collider"] as Node).get_path(), " en ", rd["position"], " cam ", player.cam.global_position, " caja ", hbx.global_position)
	var tb: Vector3 = hbx.global_position - monster.global_position
	tb.y = 0.0
	print("PRUEBA mirar con el cerca: muerto=%s estado=%s dist=%.2f mira=%.2f ve=%s tapa=%s" % [dead, mon_state, tb.length(), Vector3(sin(monster.rotation.y), 0, cos(monster.rotation.y)).dot(tb.normalized()), monster.sees_player(), lid_open])
	await _wait(0.75)
	await _shot("z2_cajon_sacado")
	await _wait(1.5)
	_retry()
	await _wait(1.5)
	print("PRUEBA reintento tras cajon modo=%s fisica=%s capa=%d" % [mode, player.is_physics_processing(), player.collision_layer])


## Picar como un jugador real: de pie, sin teletransportarse, con clics de verdad; vigila al jugador.
func _pick_real_test() -> void:
	_start_play()
	in_mine = true
	has_helmet = true
	has_pack = true
	_env_for(true)
	player.lamp.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	take_pick(_find_inter("pick"))
	var wz: Vector3 = level.winze_c
	player.global_position = wz + Vector3(0, 0.3, -2.4)
	player.look_dir(wz + Vector3(0, 0.4, 0) - player.cam.global_position)
	await _wait(1.0)
	await _shot("pique_roca_grande")
	var t := 0.0
	var clicks := 0
	while t < 40.0 and not winze_open:
		var tgt: Vector3 = wz + Vector3(0, 0.5, 0)
		for r in level._alive_rocks():
			tgt = (r as Node3D).global_position
			break
		player.look_dir(tgt - player.cam.global_position)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		Input.parse_input_event(ev)
		clicks += 1
		for k in 9:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		print("PRUEBA picar t=%.1f modo=%s ui=%s jugador=%s piso=%s vel=%s rocas=%d vivas=%d" % [t, mode, ui_mode, player.global_position, player.is_on_floor(), player.velocity, level.rocks_left(), level._alive_rocks().size()])
	await _wait(3.0)
	print("PRUEBA fin picar clics=%d abierto=%s modo=%s jugador=%s" % [clicks, winze_open, mode, player.global_position])
	# un E de mas no debe bajar; mantenerlo 1 s si
	player.look_dir(level.winze_c - player.cam.global_position)
	await _wait(0.3)
	print("PRUEBA aviso pique='%s'" % ui.prompt.text)
	var ek := InputEventKey.new()
	ek.physical_keycode = KEY_E
	ek.pressed = true
	Input.parse_input_event(ek)
	await _wait(0.2)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_E
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.5)
	print("PRUEBA E corto: zona=%d modo=%s" % [zone, mode])
	Input.parse_input_event(ek)
	await _wait(1.4)
	Input.parse_input_event(up)
	await _wait(9.0)
	print("PRUEBA E mantenido: zona=%d modo=%s objetivo='%s'" % [zone, mode, objective])
	await _shot("z2_bajada_ok")


## Bajar por el pique exige mantener E un segundo (antes un E de mas al picar te mandaba abajo sin querer).
var descend_t := 0.0
func _hold_descend(d: float) -> void:
	var f: Node = player.focus if is_instance_valid(player.focus) else null
	var on: bool = mode == "play" and ui_mode == "" and winze_open and f != null and f == level.winze_body \
			and Input.is_physical_key_pressed(KEY_E)
	if on:
		descend_t += d
		ui.prog_bg.visible = true
		ui.prog.size.x = 160.0 * clampf(descend_t / 1.0, 0.0, 1.0)
		if descend_t >= 1.0:
			descend_t = 0.0
			ui.prog_bg.visible = false
			_go_zone2()
	elif descend_t > 0.0:
		descend_t = 0.0
		ui.prog_bg.visible = false


## Capturas de cerca de objetos de la sala con sus puertas abiertas.
func _objects_test() -> void:
	_start_play()
	player.lamp.visible = false
	var b = level.base
	for n in b.find_children("*", "StaticBody3D", true, false):
		if not n.has_meta("inter"):
			continue
		var dd: Dictionary = n.get_meta("inter")
		if String(dd.get("kind", "")) == "open" and String(dd.get("name", "")) in ["casillero 01 · SUPERVISOR", "refrigerador", "congelador", "tablero eléctrico"]:
			var part: Node3D = dd["part"]
			if dd.get("slide", false):
				part.position = dd["open_to"]
			else:
				part.rotation = dd["open_to"]
	var shots := [
		["obj_casillero", Vector3(2.75, 1.0, b.Z0 + 1.15), Vector3(2.75, 1.55, b.Z0 + 0.2)],
		["obj_casillero_num", Vector3(3.45, 1.4, b.Z0 + 1.0), Vector3(2.75, 1.73, b.Z0 + 0.5)],
		["obj_refri", Vector3(b.X1 - 1.6, 1.1, b.Z0 + 0.6), Vector3(b.X1 - 0.38, 0.9, b.Z0 + 0.4)],
		["obj_tablero", Vector3(b.X0 + 1.1, 1.5, 10.6), Vector3(b.X0 + 0.13, 1.6, 10.9)],
		["obj_herramientas", Vector3(b.X1 - 2.0, 1.6, 8.3), Vector3(b.X1 - 0.2, 1.4, 8.0)],
	]
	for sh in shots:
		player.global_position = Vector3(sh[1].x, 0.05, sh[1].z)
		player.velocity = Vector3.ZERO
		await _wait(0.3)
		player.look_dir(sh[2] - player.cam.global_position)
		await _wait(0.8)
		await _shot(sh[0])
	# microondas de cerca (el reloj parpadea: esperar a que se vea)
	var mic: Node3D = b.reloj.get_parent()
	var front: Vector3 = mic.global_transform * Vector3(0.05, 0.15, -0.75)
	player.global_position = Vector3(front.x, 0.05, front.z)
	await _wait(0.3)
	player.look_dir(mic.global_transform * Vector3(0.05, 0.15, 0) - player.cam.global_position)
	while not b.reloj.visible:
		await get_tree().process_frame
	await _wait(0.1)
	await _shot("obj_microondas")
	get_tree().quit()


## Punto libre junto a un objeto donde cabe la capsula del jugador (no queda metido en roca ni en muebles).
func _free_spot_near(at: Vector3, fallback: Vector3, prefer_yaw: float) -> Vector3:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	var best := fallback
	var best_s := -1e9
	for ring in [1.15, 1.45, 1.8]:
		for k in 16:
			var a := prefer_yaw + PI + TAU * k / 16.0
			var p: Vector3 = at + Vector3(sin(a), 0, cos(a)) * ring
			var fy: float = level.floor_y(p.x, p.z)
			p.y = fy + 0.12
			q.transform = Transform3D(Basis(), p + Vector3(0, 0.875 + 0.05, 0))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var sc: float = -absf(wrapf(a - prefer_yaw - PI, -PI, PI)) - ring
			if sc > best_s:
				best_s = sc
				best = p
		if best_s > -1e8:
			break
	return best


# ------------------------------------------------------------------ prueba del pasillo de acceso (--pasillo)
func _cview(pos: Vector3, yaw: float, pitch: float, name: String, lamp := false) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.yaw = yaw
	player.pitch = pitch
	player.lamp.visible = lamp
	await _wait(1.0)
	print("PRUEBA vista %s fps=%d" % [name, Engine.get_frames_per_second()])
	await _shot(name)


## (23-11) GPS de mano: sobre la mesa de geologia, tomarlo, sacarlo con M (en la mano, cerca, a oscuras,
## caminando, con hambre baja). Capturas renders/juego_gps_*.png
func _test_gps() -> void:
	await _test_mina640_setup()
	var gb: Node = null
	for n in level.mine.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter") and (n.get_meta("inter") as Dictionary).get("kind", "") == "gps":
			gb = n
	var gp: Vector3 = (gb as Node3D).global_position
	print("PRUEBA gps en mesa pos=%s" % gp)
	await _cview(Vector3(gp.x - 0.35, gp.y - 0.78, gp.z - 0.75), PI + 0.4, -0.75, "gps_mesa", true)
	print("PRUEBA aviso='%s'" % _prompt_text())
	interact(gb)
	await _wait(0.3)
	print("PRUEBA gps tomado=%s inventario=%s" % [has_gps, inventory.has("gps")])
	player.global_position = Vector3(64.0, gp.y - 0.78, 86.0)
	player.yaw = PI * 0.5
	player.pitch = -0.05
	player.lamp.visible = true
	toggle_map()
	await _wait(1.2)
	await _shot("gps_mano")
	gps_hand.vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/juego_gps_pantalla.png"))
	print("PRUEBA gps en mano out=%s visible=%s fps=%d" % [gps_hand.out, gps_hand.visible, Engine.get_frames_per_second()])
	gps_hand.force_near = true
	await _wait(0.8)
	await _shot("gps_cerca")
	# estrellitas: contenedores sin abrir; al abrir el mas cercano debe haber una menos
	gps_hand._scan_containers()
	var cnt := func() -> int:
		var c := 0
		for cb in gps_hand._cont:
			if is_instance_valid(cb) and not GpsHand._opened((cb as Node).get_meta("inter")):
				c += 1
		return c
	var n0: int = cnt.call()
	var best: Node3D = null
	for cb in gps_hand._cont:
		if best == null or (cb as Node3D).global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
			best = cb
	if best != null:
		interact(best)
		await _wait(1.8)
		if ui_mode != "":
			ui_mode = ""
	print("PRUEBA estrellas sin abrir: antes=%d despues=%d (abierto %s)" % [n0, cnt.call(), (best.get_meta("inter") as Dictionary).get("name", "?") if best != null else "-"])
	player.lamp.visible = false
	await _wait(0.5)
	await _shot("gps_oscuro")
	gps_hand.force_near = false
	player.lamp.visible = true
	hunger = 0.18
	player.s_move = Vector2(0, -1)
	await _wait(2.5)
	player.s_move = Vector2.ZERO
	await _shot("gps_caminando")
	print("PRUEBA migas=%d" % gps_hand.trail.size())
	# suavidad: corriendo con el GPS cerca, cambio de velocidad cuadro a cuadro (tirones) en mm/cuadro
	player.global_position = Vector3(64.0, gp.y - 0.78, 86.0)
	player.yaw = 0.0
	gps_hand.force_near = true
	player.s_run = true
	player.s_move = Vector2(0, -1)
	var prev := Vector3.ZERO
	var pv := Vector3.ZERO
	var jerk_max := 0.0
	var jerk_sum := 0.0
	var nfr := 0
	for i in 90:
		await get_tree().process_frame
		var cur: Vector3 = gps_hand.position
		var v := cur - prev
		if i > 20:
			var j := (v - pv).length() * 1000.0
			jerk_max = maxf(jerk_max, j)
			jerk_sum += j
			nfr += 1
		pv = v
		prev = cur
	player.s_run = false
	player.s_move = Vector2.ZERO
	gps_hand.force_near = false
	print("PRUEBA suavidad gps corriendo de cerca: tiron medio=%.3f mm max=%.3f mm" % [jerk_sum / maxf(1, nfr), jerk_max])
	pickaxe = load("res://game/pickaxe.gd").new()
	pickaxe.setup(self, player.cam)
	has_pick = true
	_key_q()
	await _wait(0.6)
	print("PRUEBA Q con gps: gps_out=%s picota_out=%s" % [gps_hand.out, pickaxe.out])
	toggle_map()
	await _wait(0.6)
	print("PRUEBA M con picota: gps_out=%s picota_out=%s" % [gps_hand.out, pickaxe.out])
	toggle_map()
	# (23-11) comida y agua: ganancia en la ficha, sin comida no se corre, sin agua se ve borroso
	give("barra", 2)
	give("agua", 2)
	hunger = 0.35
	thirst = 0.2
	toggle_inv()
	select_item("barra")
	await _wait(1.2)
	await _shot("ficha_barra")
	select_item("agua")
	await _wait(0.6)
	await _shot("ficha_agua")
	toggle_inv()
	await _wait(0.5)
	hunger = 0.0
	player.s_run = true
	player.s_move = Vector2(0, -1)
	await _wait(1.5)
	print("PRUEBA sin comida corre=%s run_k=%.2f" % [player.real_hs > 3.0, player.run_k])
	hunger = 0.5
	await _wait(1.5)
	print("PRUEBA con comida corre=%s run_k=%.2f" % [player.real_hs > 3.0, player.run_k])
	player.s_run = false
	player.s_move = Vector2.ZERO
	player.yaw = PI * 0.5
	thirst = 0.0
	await _wait(5.0)
	await _shot("sed_borroso")
	print("PRUEBA sed vacia borroso=%.2f" % ui.thirst_k)
	thirst = 0.8
	await _wait(2.0)
	give("analizador")
	player.global_position = Vector3(64.0, level.floor_y(64.0, 86.0) + 0.1, 86.0)
	await _wait(3.0)
	await _shot("gas_normal")
	print("PRUEBA gas geologia=%s alarma=%s" % [gas, gas_alarm])
	var fp := Vector3(44.0, 0, 111.0)
	player.global_position = Vector3(fp.x, level.floor_y(fp.x, fp.z) + 0.2, fp.z)
	player.yaw = -PI * 0.5
	await _wait(6.0)
	await _shot("gas_frente")
	print("PRUEBA gas frente=%s alarma=%s latido=%.2f" % [gas, gas_alarm, gas_beat])


## (23-11) charco del pasillo: chapoteo solo en el centro y huellas humedas al salir, que se secan
func _test_huellas() -> void:
	var cor = level.base.corridor
	_start_play()
	gstep = 7
	await _wait(0.5)
	var spot := Vector3.ZERO
	var z := -30.0
	while z < -2.0 and spot == Vector3.ZERO:
		for x in [9.6, 10.0, 10.4, 10.8]:
			if puddle_at(Vector3(x, 0.05, z)):
				spot = Vector3(x, 0.1, z)
				break
		z += 0.25
	print("PRUEBA charco encontrado en %s" % spot)
	player.global_position = spot - Vector3(0, 0, 0.9)
	player.yaw = PI                   # hacia el sur (+z), hacia la estacion
	player.pitch = 0.0
	player.lamp.visible = true
	player.s_move = Vector2(0, -1)
	await _wait(4.5)
	player.s_move = Vector2.ZERO
	var n := 0
	for ch in get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == wet_mesh and wet_mesh != null:
			n += 1
	print("PRUEBA huellas humedas=%d pasos=%d z_final=%.1f wet_left=%d" % [n, steps_n, player.global_position.z, wet_left])
	player.yaw = 0.0
	player.pitch = -0.75
	await _wait(0.6)
	await _shot("huellas_humedas")
	await _wait(46.0)
	var n2 := 0
	for ch in get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == wet_mesh:
			n2 += 1
	print("PRUEBA huellas tras secarse=%d" % n2)


## (23-11) el objetivo de la mina no se cambia con cosas que no son de la energia
func _test_objetivos() -> void:
	await _test_mina640_setup()
	var obj0 := "Inspecciona el nivel -640 y devuelve la energía al nivel"
	objective = obj0
	take_pick(_find_inter("pick"))
	await _wait(0.3)
	print("OBJ tras picota: %s  ok=%s" % [objective, objective == obj0])
	level.mine._radio_voice()
	await _wait(0.2)
	await _skip_dialog()
	print("OBJ tras radio sin luz: %s  ok=%s" % [objective, objective == obj0])
	level.mine.power = true
	var rk = _find_inter("rock")
	if rk != null:
		interact(rk)
	print("OBJ al tocar rocas con luz: %s  ok=%s" % [objective, objective.begins_with("Rompe")])


## Beta tester: el tutorial del CENTINELA hecho en desorden (toma todo mientras lo escanea, prende la lampara
## antes de abrir la mochila, le habla mientras camina). El tutorial no debe retroceder ni trabarse.
func _test_orden() -> void:
	var cor = level.base.corridor
	_start_play()
	cor.unlock_entry()
	gstep = 0
	player.global_position = Vector3(9.8, 0.1, -41.4)
	await _wait(0.2)
	print("ORDEN entra gstep=%d" % gstep)
	_take_pack()                 # durante el escaneo (antes de que hable)
	_take_helmet()
	toggle_lamp()
	print("ORDEN tomo todo antes del saludo gstep=%d objetivo=%s" % [gstep, objective])
	await _wait(1.6)
	await _skip_dialog()
	print("ORDEN tras saludo gstep=%d objetivo=%s pending=%s" % [gstep, objective, pending])
	toggle_inv()
	await _wait(0.3)
	toggle_inv()
	await _wait(0.3)
	for i in 3:
		await _skip_dialog()
		await _wait(0.2)
	print("ORDEN tras abrir mochila gstep=%d objetivo=%s" % [gstep, objective])
	var ok1 := gstep == 5
	player.global_position = Vector3(9.6, 0.1, -40.3)
	_talk("guardia", cor.guard)
	await _skip_dialog()
	await _wait(0.5)
	var f = cor.guard.talk_body
	player.focus = f
	print("ORDEN prompt en marcha=%s" % _prompt_text())
	interact(f)
	print("ORDEN hablar en marcha abre dialogo=%s" % (ui_mode == "dialog"))
	# se para donde el guardia va a pisar
	player.global_position = Vector3(11.5, 0.1, -37.5)
	await _wait(4.0)
	var gp: Vector3 = cor.guard.global_position
	print("ORDEN guardia espera al jugador: dist=%.2f estado=%s" % [Vector2(gp.x - 11.5, gp.z + 37.5).length(), cor.guard.march_state])
	player.global_position = Vector3(9.6, 0.1, -40.3)
	await _wait(9.0)
	print("ORDEN final gstep=%d objetivo=%s RESULTADO=%s" % [gstep, objective, "OK" if ok1 and gstep == 6 else "FALLA"])


## (30-11) rework de construccion de la zona 1: vistas de la boveda, la instalacion electrica y los equipos
## conectados. -- --autotest --obra [solo=<nombre>] [lampara] -> renders/obra_<nombre>.png
const OBRA_VIEWS := [
	# ojo (x, y, z), punto mirado, nombre
	[Vector3(9.0, 1.6, 11.0), Vector3(9.0, 4.2, 5.0), "boveda_sur"],
	[Vector3(4.0, 1.6, 7.0), Vector3(13.0, 3.6, 7.0), "boveda_larga"],
	[Vector3(3.05, 0.55, 8.55), Vector3(2.15, 0.2, 8.45), "pc_bajo"],
	[Vector3(3.3, 1.6, 9.0), Vector3(2.15, 0.7, 8.7), "escritorio"],
	[Vector3(3.5, 1.75, 11.6), Vector3(2.05, 2.4, 10.4), "td1"],
	[Vector3(13.6, 1.6, 4.4), Vector3(15.9, 1.2, 4.4), "comedor_meson"],
	[Vector3(14.3, 0.9, 3.0), Vector3(15.2, 0.2, 2.2), "refrigerador"],
	[Vector3(12.0, 1.6, 10.0), Vector3(12.8, 2.0, 12.0), "taller_ce1"],
	[Vector3(8.3, 1.6, 4.2), Vector3(8.3, 2.6, 2.0), "interruptor"],
	[Vector3(5.0, 1.6, 7.6), Vector3(4.0, 2.9, 9.6), "luminaria"],
	[Vector3(13.0, 1.6, 6.0), Vector3(15.0, 3.0, 4.3), "coraza_comedor"],
	[Vector3(10.3, 1.6, -42.4), Vector3(10.3, 2.4, -36.2), "recep_norte"],
	[Vector3(10.0, 1.6, -38.4), Vector3(8.4, 1.8, -36.2), "recep_td2"],
	[Vector3(10.6, 1.6, -38.6), Vector3(12.8, 1.4, -39.6), "recep_guardia"],
	[Vector3(11.7, 0.6, -39.3), Vector3(12.7, 0.2, -39.6), "recep_pc"],
	[Vector3(9.4, 1.6, -40.5), Vector3(10.5, 3.3, -41.0), "recep_boveda"],
	[Vector3(10.4, 1.6, -45.8), Vector3(10.0, 1.9, -43.2), "vest_puerta"],
	[Vector3(10.4, 1.6, -48.5), Vector3(10.4, 2.8, -44.0), "vest_boveda"],
	[Vector3(10.4, 1.4, -45.2), Vector3(10.42, 3.3, -44.9), "vest_cielo"],
	[Vector3(10.3, 1.6, -34.5), Vector3(10.3, 1.8, -20.0), "pas_tramo"],
	[Vector3(10.0, 1.6, -28.6), Vector3(12.9, 1.4, -25.2), "pas_subest"],
	[Vector3(10.3, 1.5, -12.0), Vector3(10.3, 3.4, -8.0), "pas_boveda"],
	[Vector3(11.0, 1.6, -27.5), Vector3(8.8, 1.5, -24.0), "pas_emergencia"],
	[Vector3(10.3, 1.6, -9.0), Vector3(10.3, 1.7, 3.0), "pas_boca"],
	[Vector3(11.3, 1.7, -6.0), Vector3(11.6, 2.4, -1.5), "pas_bandeja"],
	[Vector3(9.4, 1.7, -31.5), Vector3(10.4, 3.1, -29.0), "pas_mensajero"],
	[Vector3(11.2, 1.7, -24.9), Vector3(13.4, 1.9, -25.2), "pas_nicho"],
	[Vector3(11.3, 2.0, -26.5), Vector3(12.8, 2.75, -24.7), "pas_nicho_cielo"],
	[Vector3(9.6, 1.6, -21.5), Vector3(10.4, 2.8, -19.0), "pas_danada"],
	[Vector3(10.6, 1.6, -27.6), Vector3(8.8, 2.6, -26.0), "pas_telefono"],
	[Vector3(10.3, 1.1, -19.5), Vector3(11.5, 2.5, -16.8), "pas_corte"],
	[Vector3(10.3, 1.4, -21.5), Vector3(10.3, 3.0, -19.0), "pas_cordon"],
	[Vector3(10.4, 2.5, -19.2), Vector3(11.5, 2.3, -16.6), "pas_rep"],
	[Vector3(11.0, 3.05, -19.3), Vector3(11.5, 2.25, -16.2), "cab_dano"],
	[Vector3(10.9, 2.1, -4.0), Vector3(11.5, 2.6, -2.3), "cab_fin"],
	[Vector3(9.8, 2.5, -30.2), Vector3(10.7, 3.05, -29.0), "cab_lum"],
	[Vector3(4.6, 2.4, 5.0), Vector3(4.6, 3.0, 4.0), "cab_sala_lum"],
	[Vector3(3.0, 2.3, 5.2), Vector3(2.3, 2.9, 4.0), "cab_sala_fin"]]


var ocam: Camera3D


## registro "as built" de la zona 1 para las laminas (tools/make_planos_zona1.py)
func _dump_obra() -> void:
	var b = level.base
	var out := {"obra": b.obra.built, "muebles": [], "luminarias": []}
	for n in b.get_children():
		if not (n is Node3D) or not n.has_meta("prop"):
			continue
		var nd := n as Node3D
		var bb := AABB()
		var first := true
		for mi: MeshInstance3D in nd.find_children("*", "MeshInstance3D", true, false):
			var w: AABB = mi.global_transform * mi.get_aabb()
			bb = w if first else bb.merge(w)
			first = false
		if first:
			continue
		var c := nd.global_position
		out["muebles"].append({"n": String(nd.get_meta("prop")), "x": c.x, "y": c.y, "z": c.z, "rot": nd.rotation.y,
				"min": [bb.position.x, bb.position.y, bb.position.z], "max": [bb.end.x, bb.end.y, bb.end.z]})
	for fx in b.fixtures:
		var p: Vector3 = fx[2]
		out["luminarias"].append({"n": fx[0], "x": p.x, "y": p.y, "z": p.z})
	var path := ProjectSettings.globalize_path("res://").path_join("../renders/planos")
	DirAccess.make_dir_recursive_absolute(path)
	var f := FileAccess.open(path.path_join("obra_zona1_asbuilt.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("PRUEBA planos: ", out["obra"].size(), " piezas de obra, ", out["muebles"].size(), " muebles")


func _test_obra() -> void:
	_start_play()
	await _wait(1.5)
	if "planos" in args:
		_dump_obra()
		return
	gstep = -2
	has_pack = true
	has_helmet = true
	mode = "play"
	ui_mode = ""
	var solo := ""
	for a in args:
		if String(a).begins_with("solo="):
			solo = String(a).substr(5)
	var flash: OmniLight3D = null
	if "flash" in args:
		# luz de inspeccion (solo para revisar la geometria de cerca)
		flash = OmniLight3D.new()
		flash.light_energy = 1.6
		flash.omni_range = 6.0
		flash.shadow_enabled = true
		get_viewport().get_camera_3d().add_child(flash)
		flash.position = Vector3(0.25, 0.3, 0.2)
	for v in OBRA_VIEWS:
		if solo != "":
			var hit := false
			for sv in solo.split(","):
				if String(v[2]).contains(sv):
					hit = true
			if not hit:
				continue
		var eye: Vector3 = v[0]
		player.global_position = Vector3(eye.x, maxf(eye.y - 1.6, 0.05), eye.z)
		player.velocity = Vector3.ZERO
		player.look_dir((v[1] as Vector3) - eye)
		player.lamp.visible = "lampara" in args
		# camara propia de inspeccion: puede ir agachada bajo un escritorio (la del jugador no)
		if ocam == null:
			ocam = Camera3D.new()
			ocam.fov = 70.0
			ocam.near = 0.02
			add_child(ocam)
		ocam.global_position = eye
		ocam.look_at(v[1], Vector3.UP if absf(((v[1] as Vector3) - eye).normalized().y) < 0.98 else Vector3.BACK)
		ocam.make_current()
		if flash != null and flash.get_parent() != ocam:
			flash.reparent(ocam, false)
		await _wait(1.0)
		if "bench" in args:
			# (30-11 b) banco: tiempo de GPU y de cuadro promediados en 120 cuadros
			var vp := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vp, true)
			await _wait(0.8)
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for f in 120:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			var frame_ms := float(Time.get_ticks_usec() - t0) / 120000.0
			print("BANCO %s gpu=%.2f ms cuadro=%.2f ms" % [v[2], gpu / 120.0, frame_ms])
			continue
		print("PRUEBA obra %s fps=%d" % [v[2], Engine.get_frames_per_second()])
		await _shot("obra_" + String(v[2]))


func _test_pasillo() -> void:
	var cor = level.base.corridor
	_start_play()
	player.global_position = cor.START
	player.yaw = PI
	var g0 := gstep
	gstep = -2                  # sin saludo mientras se sacan las vistas fijas
	await _wait(1.5)
	var solo := ""
	for a in args:
		if String(a).begins_with("solo="):
			solo = String(a).substr(5)
	# vistas fijas (sin lampara: solo la iluminacion instalada y las balizas)
	var views := [
		[cor.START, PI, -0.05, "pas_inicio"],
		[cor.START + Vector3(0, 0, -1.0), 0.0, -0.05, "pas_vest_atras"],
		[Vector3(9.7, 0.1, -44.3), PI - 0.51, -0.29, "pas_panel"],
		[Vector3(9.8, 0.1, -42.2), PI, -0.05, "pas_sala"],
		[Vector3(9.5, 0.1, -40.1), PI * 0.5, -0.12, "pas_perchero"],
		[Vector3(9.9, 0.1, -40.0), -PI * 0.5 + 0.3, -0.08, "pas_puesto"],
		[Vector3(10.9, 0.1, -38.6), 0.15, 0.0, "pas_sala_norte"],
		[Vector3(10.0, 0.1, -34.6), PI - 0.3, -0.05, "pas_primer_tramo"],
		[Vector3(10.0, 0.1, -29.0), PI - 0.5, -0.05, "pas_subestacion"],
		[Vector3(10.3, 0.1, -20.5), PI, 0.0, "pas_danio"],
		[Vector3(10.6, 0.1, -14.0), PI + 0.5, -0.05, "pas_pizarra"],
		[Vector3(10.3, 0.1, 6.0), 0.0, 0.05, "pas_desde_sala"],
		# (23-11) vistas de cerca del rework de la zona 1
		[Vector3(10.2, 0.1, -22.2), PI * 0.5, -0.12, "pas_rw_gabinete"],
		[Vector3(10.3, 0.1, -21.0), PI, -0.38, "pas_rw_conos"],
		[Vector3(9.7, 0.1, -10.6), -PI * 0.5, 0.0, "pas_rw_plano"],
		[Vector3(10.95, 0.1, -42.55), 0.55, 0.0, "pas_rw_rendija"],
		[Vector3(10.3, 0.1, -39.3), PI, 0.14, "pas_rw_robot"],
		[Vector3(10.3, 0.1, -31.0), PI, -0.42, "pas_rw_piso"],
		[Vector3(10.0, 0.1, -6.0), PI + 0.4, -0.3, "pas_rw_mojado"],
		[Vector3(10.4, 0.1, -37.2), 0.3, -0.25, "pas_rw_carro"],
		[Vector3(9.0, 0.1, 11.3), 0.0, -0.05, "pas_rw_sala_entrada"],
		[Vector3(6.8, 0.1, 5.0), deg_to_rad(45.0), -0.05, "pas_rw_sala_casilleros"],
		[Vector3(9.6, 0.1, 6.0), deg_to_rad(-45.0), -0.05, "pas_rw_sala_comedor"],
		[Vector3(6.5, 0.1, 8.0), deg_to_rad(116.0), -0.05, "pas_rw_sala_control"],
		[Vector3(10.0, 0.1, 7.2), deg_to_rad(-135.0), -0.05, "pas_rw_sala_taller"],
		[Vector3(12.0, 0.1, 9.0), deg_to_rad(-140.0), -0.05, "pas_rw_sala_salida"],
	]
	for v in views:
		if solo != "" and not String(v[3]).contains(solo):
			continue
		await _cview(v[0], v[1], v[2], v[3])
	if solo != "":
		return
	# vestibulo: clave (primero una equivocada)
	gstep = g0
	player.global_position = Vector3(9.7, 0.1, -44.3)
	player.yaw = PI - 0.3
	player.pitch = -0.1
	await _wait(0.5)
	_open_keypad()
	await _wait(1.0)
	await _shot("pas_teclado_vacio")
	for k in [KEY_1, KEY_1, KEY_1, KEY_1]:
		_keypad_key(k)
		await _wait(0.12)
	print("PRUEBA clave mala estado=", kp_state)
	await _shot("pas_teclado_malo")
	await _wait(1.6)
	for k in [KEY_2, KEY_0, KEY_7]:
		_keypad_key(k)
		await _wait(0.12)
	await _shot("pas_teclado")
	_keypad_key(KEY_1)
	await _wait(1.6)
	print("PRUEBA puerta entrada=%s gstep=%d sellado=%s objetivo=%s" % [cor.entry_state, gstep, cor.sealed, objective])
	await _wait(2.0)
	await _cview(Vector3(9.8, 0.1, -44.6), PI, -0.05, "pas_puerta_abierta")
	# entra a la sala: la puerta se cierra detras y el guardia saluda
	player.global_position = Vector3(9.8, 0.1, -41.4)
	player.yaw = 0.0            # entra de espaldas al guardia: la camara debe girar sola hacia el
	player.pitch = 0.0
	await _wait(0.6)
	print("PRUEBA puerta tras entrar=%s gstep=%d" % [cor.entry_state, gstep])
	await _wait(2.2)
	var gd: Vector3 = cor.guard.head.global_position - player.cam.global_position
	var fw: Vector3 = -player.cam.global_transform.basis.z
	print("PRUEBA camara mira al guardia: angulo=%.1f grados dialogo=%s" % [rad_to_deg(fw.angle_to(gd)), ui_mode])
	await _shot("pas_saludo")
	await _skip_dialog()
	print("PRUEBA tras saludo gstep=%d objetivo=%s" % [gstep, objective])
	_talk("guardia", cor.guard)
	print("PRUEBA mula espera: estado=%s cajas=%d" % [level.robots["mula"].job_state, level.robots["mula"].done_n])
	print("PRUEBA guardia sin equipo dice=", dlg_lines[0] if dlg_lines.size() > 0 else "")
	await _skip_dialog()
	_take_pack()
	await _wait(0.3)
	print("PRUEBA mochila=%s gstep=%d" % [has_pack, gstep])
	toggle_inv()
	await _wait(0.4)
	toggle_inv()
	await _wait(0.4)
	await _skip_dialog()
	print("PRUEBA casco pedido gstep=%d objetivo=%s" % [gstep, objective])
	_take_helmet()
	toggle_lamp()
	await _wait(0.4)
	await _skip_dialog()
	print("PRUEBA lampara gstep=%d tut=%d objetivo=%s" % [gstep, tut, objective])
	# hablar con el guardia: se corre con pasos firmes y abre el pasillo
	player.global_position = Vector3(9.6, 0.1, -40.3)
	player.yaw = PI + 0.25
	player.pitch = 0.05
	player.lamp.visible = false
	_talk("guardia", cor.guard)
	await _skip_dialog()
	print("PRUEBA guardia en marcha gstep=%d estado=%s" % [gstep, cor.guard.march_state])
	await _wait(3.2)
	await _shot("pas_guardia_camina")
	await _wait(9.0)
	print("PRUEBA guardia al lado pos=%s gstep=%d puerta_sur_x=%.2f objetivo=%s" % [cor.guard.global_position, gstep, cor.south_leaf.position.x, objective])
	await _wait(3.0)
	print("PRUEBA mula tras abrir: estado=%s" % level.robots["mula"].job_state)
	await _wait(2.5)
	await _cview(Vector3(9.8, 0.1, -40.6), PI + 0.15, 0.0, "pas_pasillo_abierto")
	# bandeja caida: de pie no se pasa, agachado si
	player.global_position = Vector3(10.3, 0.1, cor.DAMAGE_Z - 2.6)
	player.yaw = PI
	player.pitch = 0.0
	player.s_move = Vector2(0, -1)
	await _wait(3.0)
	var z_stand: float = player.global_position.z
	print("PRUEBA de pie z=%.2f (bloqueado si < %.2f)" % [z_stand, cor.DAMAGE_Z - 0.5])
	player.crouch_toggle = true
	await _wait(0.6)
	await _cview(Vector3(10.3, 0.1, cor.DAMAGE_Z - 1.4), PI, 0.15, "pas_agachado", true)
	player.s_move = Vector2(0, -1)
	await _wait(5.0)
	print("PRUEBA agachado z=%.2f (paso si > %.2f) gstep=%d" % [player.global_position.z, cor.DAMAGE_Z + 1.2, gstep])
	player.crouch_toggle = false
	player.s_move = Vector2.ZERO
	await _wait(0.6)
	print("PRUEBA de pie otra vez=", not player.crouched)
	await _cview(Vector3(10.3, 0.1, -12.0), PI, 0.0, "pas_lampara_sur", true)


## Prueba de Cambios.docx (15-11-2026): contorno, cajones, sensor, ficha del inventario, tablero, cortina,
## cocina, estacion, plano, canerias, guardia, carteles y giro de robot. Capturas renders/juego_cam_*.png
func _test_cambios() -> void:
	var cor = level.base.corridor
	_start_play()
	gstep = 7
	await _wait(1.0)
	# 1 contorno del teclado
	await _cview(Vector3(9.7, 0.1, -44.3), PI - 0.51, -0.29, "cam_panel")
	var img: Image = mask_vp.get_texture().get_image()
	var px := 0
	for yy in range(0, img.get_height(), 4):
		for xx in range(0, img.get_width(), 4):
			if img.get_pixel(xx, yy).a > 0.5:
				px += 1
	print("PRUEBA contorno: foco=%s mascara_px=%d visible=%s" % [player.focus != null, px, outline_rect.visible])
	# 2 escritorio: cajones, monitor, silla
	await _cview(Vector3(11.2, 0.1, -40.2), -PI * 0.5 + 0.15, -0.55, "cam_escritorio")
	# (25-11 d) el cajon de abajo del escritorio del guardia, donde quede (el escritorio se corrio)
	var dpos := Vector3(12.0, 0.25, -41.33)
	for nd in level.base.find_children("*", "StaticBody3D", true, false):
		if nd.has_meta("inter") and String(nd.get_meta("inter").get("name", "")) == "cajón" and (nd as Node3D).global_position.z < -38.0 and (nd as Node3D).global_position.x > 11.5:
			var cp: Vector3 = (nd.get_child(0) as Node3D).global_position
			if cp.y < dpos.y + 0.05:
				dpos = cp
	player.global_position = Vector3(11.25, 0.1, dpos.z + 0.03)
	player.look_dir(dpos - player.cam.global_position)
	await _wait(0.5)
	var qq := PhysicsRayQueryParameters3D.create(player.cam.global_position, player.cam.global_position - player.cam.global_transform.basis.z * 2.8, 1 | 16 | 32)
	var hh := get_world_3d().direct_space_state.intersect_ray(qq)
	print("PRUEBA rayo escritorio: ", hh.get("collider"), " en ", hh.get("position"), " padre ", (hh["collider"] as Node).get_parent().name if not hh.is_empty() else "")
	var f: Node = player.focus
	print("PRUEBA foco escritorio: ", f.get_meta("inter").get("name", "?") if f != null else "nada")
	if f != null:
		var dd: Dictionary = f.get_meta("inter")
		has_pack = true
		if dd.get("kind", "") == "open":
			level.base.use(self, f, dd)
			await _wait(0.6)
			# lo de adentro se toma objeto por objeto
			for g in (dd["part"] as Node).find_children("*", "StaticBody3D", true, false):
				if g.has_meta("inter") and String(g.get_meta("inter").get("kind", "")) == "grab":
					interact(g)
	await _wait(0.8)
	await _shot("cam_cajon")
	print("PRUEBA inventario tras cajon: ", inventory)
	# 3 sensor de gases de la sala (texto dentro de la pantalla) y chaquetas del vestidor
	await _cview(Vector3(12.35, 0.1, -38.2), -PI * 0.5, -0.02, "cam_sensor")
	await _cview(Vector3(7.8, 0.1, 3.6), 0.25, -0.08, "cam_chaquetas")
	# 4 ficha del inventario
	has_pack = true
	for it in ["analizador", "agua", "barra"]:
		give(it)
	player.global_position = Vector3(10.3, 0.1, -39.0)
	player.yaw = PI
	player.pitch = 0.0
	toggle_inv()
	await _wait(1.6)
	await _shot("cam_inv_1")
	select_item("agua")
	await _wait(0.8)
	await _shot("cam_inv_2")
	toggle_inv()
	await _wait(0.6)
	# 5 tablero de la subestacion
	await _cview(Vector3(12.75, 0.1, -23.7), -PI * 0.5, -0.3, "cam_tablero_cerrado")
	f = player.focus
	print("PRUEBA foco tablero: ", f.get_meta("inter").get("name", "?") if f != null else "nada")
	if f != null:
		level.base.use(self, f, f.get_meta("inter"))
	await _wait(0.8)
	await _shot("cam_tablero_abierto")
	# 6 cortina de lamas
	await _cview(Vector3(10.0, 0.1, -3.2), PI, 0.05, "cam_cortina")
	var maxa := 0.0
	for k in 24:
		player.global_position = Vector3(10.1, 0.1, -1.6 + k * 0.08)
		player.velocity = Vector3(0, 0, 1.4)
		await _wait(0.05)
		for st in cor.strips:
			maxa = maxf(maxa, absf(float(st[3])))
	print("PRUEBA cortina: lamas=%d angulo_max=%.2f" % [cor.strips.size(), maxa])
	player.velocity = Vector3.ZERO
	await _wait(2.5)
	var rest := 0.0
	for st in cor.strips:
		rest = maxf(rest, absf(float(st[3])))
	print("PRUEBA cortina en reposo: %.3f" % rest)
	# 7 estacion: codo del ducto y letrero libre
	await _cview(Vector3(10.6, 0.1, -5.5), PI + 0.1, 0.32, "cam_estacion")
	# 8 plano de evacuacion
	await _cview(Vector3(10.4, 0.1, -10.6), -PI * 0.5, -0.12, "cam_evac")
	# 9 canerias y cerchas
	await _cview(Vector3(10.4, 0.1, -27.3), PI * 0.5 + 0.5, 0.35, "cam_canerias")
	# 10 bandeja caida
	await _cview(Vector3(10.6, 0.1, -20.0), PI - 0.15, -0.05, "cam_danio")
	# 11 guardia de cerca
	await _cview(Vector3(10.3, 0.1, -39.2), PI, 0.22, "cam_guardia")
	# 12 sala de vestidores: carteles, guantes, banca
	await _cview(Vector3(5.6, 0.1, 3.8), 0.15, -0.15, "cam_carteles")
	await _cview(Vector3(4.4, 0.1, 4.7), 0.3, -0.75, "cam_banca")
	# 13 cocina: refrigerador abierto
	player.global_position = Vector3(14.3, 0.1, 3.3)
	player.look_dir(Vector3(15.6, 0.9, 2.5) - player.cam.global_position)
	await _wait(0.6)
	f = player.focus
	print("PRUEBA foco cocina: ", f.get_meta("inter").get("name", "?") if f != null else "nada")
	if f != null and f.get_meta("inter").get("kind", "") == "open":
		level.base.use(self, f, f.get_meta("inter"))
	await _wait(0.8)
	player.global_position = Vector3(13.6, 0.1, 4.6)
	player.look_dir(Vector3(15.6, 1.0, 2.8) - player.cam.global_position)
	await _wait(0.6)
	await _shot("cam_cocina")
	# 14 giro del CAPATAZ al hablarle por la espalda
	var cap = level.robots["capataz"]
	var behind: Vector3 = cap.global_position - Vector3(sin(cap.rotation.y), 0, cos(cap.rotation.y)) * 1.6
	player.global_position = behind + Vector3(0, 0.1, 0)
	await _wait(0.3)
	_talk("capataz", cap)
	var sway := 0.0
	var lift := 0.0
	for k in 40:
		await _wait(0.05)
		if cap.body_node != null:
			sway = maxf(sway, absf(cap.rt_sway))
		lift = maxf(lift, maxf(cap.lift_l, cap.lift_r))
	print("PRUEBA giro robot: meneo_max=%.3f pie_max=%.3f" % [sway, lift])
	await _skip_dialog()


## (pedido 18-11) Bajada por la escalera del agujero, entera y en primera persona: solo se puede bajar
## ([W] o [S]); cada peldaño cruje, el aire se pone turbio, la lampara titila cada vez mas y el latido sube.
## A los ~7 m un peldaño se quiebra, el jugador se suelta y cae; la escalera se le viene encima. Negro, golpe,
## huesos, y despierta en el fondo (zona 2) entre los cuerpos de la cuadrilla.
var ladder_on := false
var ladder_y := 0.0
var ladder_step := 0.0
var ladder_fall := false


func _ladder_descent() -> void:
	if mode != "play":
		return
	var mine = level.mine
	var hp: Vector3 = mine.deep_hole
	mode = "cutscene"
	riding = true
	ladder_on = true
	ladder_fall = false
	ladder_y = 0.0
	ladder_step = 0.0
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	if pickaxe != null and pickaxe.out:
		pickaxe.toggle()
	player.lamp.visible = true
	# se pone frente a la escalera, de espaldas al hueco, mirando los peldaños
	var top := hp + Vector3(0, 0.0, -0.18)
	var tw := create_tween()
	var p0: Vector3 = player.global_position
	tw.tween_method(func(k: float):
		player.global_position = p0.lerp(top + Vector3(0, -0.6 * k, 0), k)
		player.yaw = lerp_angle(player.yaw, 0.0, k * 0.4)
		player.pitch = lerpf(player.pitch, -0.25, k * 0.4), 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE)
	play("escalera", -6.0, 0.9)
	await tw.finished
	ui.toast("[W] bajar", 3.0)
	play("piano_bajada", -9.0, 0.82)


func _ladder_process(d: float) -> void:
	if not ladder_on or ladder_fall:
		return
	var mine = level.mine
	var hp: Vector3 = mine.deep_hole
	_process_ride()
	var going: bool = Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_S) or auto 			or (vr != null and absf(vr.move_input().y) > 0.3)          # en el Quest: stick izquierdo
	if going:
		var dy := d * 0.55
		ladder_y += dy
		ladder_step += dy
		if ladder_step > 0.3:
			ladder_step = 0.0
			play("escalera", -8.0 + ladder_y, randf_range(0.8, 0.95))
			player.shake(0.06)
	player.global_position = hp + Vector3(0, -0.6 - ladder_y, -0.18)
	# todo se va poniendo turbio: niebla, oscuridad, la lampara titila, el latido sube
	var k := clampf(ladder_y / 7.0, 0.0, 1.0)
	env.volumetric_fog_density = lerpf(0.011, 0.06, k)
	env.volumetric_fog_albedo = Color(0.68, 0.7, 0.72).lerp(Color(0.45, 0.12, 0.08), k)
	player.lamp.light_energy = 5.0 * (0.2 if randf() < 0.04 + k * 0.12 else 1.0)
	if heart != null:
		heart.volume_db = lerpf(-40.0, -4.0, k)
		heart.pitch_scale = lerpf(1.0, 1.35, k)
		if not heart.playing:
			heart.play()
	if ladder_y > 5.6 and not ladder_ev.has("crack"):
		ladder_ev["crack"] = true
		play("escalera_quiebra", -10.0, 1.3)
		player.shake(0.4)
	if ladder_y > 7.0:
		_ladder_fall()


var ladder_ev := {}


func _ladder_fall() -> void:
	ladder_fall = true
	var mine = level.mine
	var hp: Vector3 = mine.deep_hole
	play("escalera_quiebra", 2.0, 0.9)
	player.shake(1.0)
	await _wait(0.12)
	play("caida_viento", 0.0, 1.0)
	# se suelta: cae de espaldas, la mirada se va hacia arriba y la escalera se le viene encima
	var y0: float = player.global_position.y
	var lad: Node3D = mine.deep_ladders[0] if mine.deep_ladders.size() > 0 else null
	var tw := create_tween()
	tw.tween_method(func(t: float):
		player.global_position.y = y0 - 9.8 * 0.5 * t * t * 1.4
		player.pitch = lerpf(-0.25, 1.35, clampf(t / 0.35, 0.0, 1.0))
		player.yaw += 0.02
		player.shake(0.6), 0.0, 1.05, 1.05)
	if lad != null:
		var lp: Vector3 = lad.global_position
		# el tramo de arriba se desclava y cae detras, casi derecho (en un pozo de 1,7 m no tiene donde girar)
		tw.parallel().tween_property(lad, "global_position", lp + Vector3(0, -6.0, 0.25), 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(lad, "rotation", Vector3(0.05, 0.08, 0.06), 1.1)
	tw.parallel().tween_property(ui.fade_r, "color:a", 1.0, 0.25).set_delay(0.85)
	await tw.finished
	play("caida_impacto", 4.0, 1.0)
	player.shake(1.5)
	await _wait(0.5)
	play("escalera_quiebra", -6.0, 0.7)
	play("golpe", -8.0, 0.8)
	await _wait(1.2)
	if streams.has("zumbido"):
		_ring_once(-14.0, 3.5)
	ladder_on = false
	riding = false
	env.volumetric_fog_albedo = Color(0.68, 0.7, 0.72)
	if heart != null:
		heart.volume_db = -60.0
	mode = "play"
	_go_zone2_fallen()


## Igual que _go_zone2 pero sin la bajada con fundido: ya se cayo. Despierta tirado mirando el hueco de arriba.
func _go_zone2_fallen() -> void:
	mode = "fading"
	_build_zone2()
	_z2_landing_scene()
	death_l.visible = false
	var s0: Vector3 = player.global_position
	player.set_physics_process(false)
	riding = true
	mode = "cutscene"
	player.global_position = s0 + Vector3(0, -1.2, 0)
	player.pitch = 1.3
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(ui.fade_r, "color:a", 0.55, 2.5)
	tw.tween_property(ui.fade_r, "color:a", 0.75, 0.8)
	tw.tween_property(ui.fade_r, "color:a", 0.0, 2.0)
	tw.parallel().tween_method(func(k: float):
		player.global_position = s0 + Vector3(0, -1.2 * (1.0 - k), 0)
		player.pitch = lerpf(1.3, -0.15, k), 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE)
	await tw.finished
	player.set_physics_process(true)
	riding = false
	mode = "play"
	ui.toast("La escalera se vino abajo conmigo. No hay forma de volver a subir.", 5.0)


## Fondo del pozo en la zona 2: la cuadrilla. Cuerpos boca abajo con charcos de sangre, la escalera rota encima
## de uno, cascos, una lampara que todavia alumbra y manos marcadas en la roca.
var z2_bodies: Array = []


## Lugar para acostar un cuerpo (1,9 m a lo largo de 'yaw'): sin rocas ni objetos encima del piso (rayos hacia
## abajo en cinco puntos del largo y dos del ancho) y separado de los otros cuerpos. Prueba anillos alrededor.
func _clear_body_spot(s0: Vector3, want: Vector3, yaw: float, used: Array) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var ax := Vector3(sin(yaw), 0, cos(yaw))
	var sd := Vector3(ax.z, 0, -ax.x)
	var near_rocks := []
	for key in level.mm:
		if not String(key).contains("rock"):
			continue
		for rt in level.mm[key]:
			var o: Vector3 = (rt as Transform3D).origin
			if Vector2(o.x - s0.x, o.z - s0.z).length() < 6.0:
				near_rocks.append([o, (rt as Transform3D).basis.get_scale().length() * 0.6 + 0.3])
	var why := {}
	var cands := [want]
	for r in [1.4, 2.0, 2.6, 3.2]:
		for k in 10:
			var a := atan2(want.z, want.x) + k * TAU / 10.0
			cands.append(Vector3(cos(a) * r, 0, sin(a) * r))
	for off in cands:
		var c: Vector3 = s0 + (off as Vector3)
		var ok := true
		for u in used:
			if Vector2(c.x - (u as Vector3).x, c.z - (u as Vector3).z).length() < 1.3:
				ok = false
		for t in [-0.95, -0.5, 0.0, 0.5, 0.95, 100.0, -100.0]:
			if not ok:
				break
			var q: Vector3 = c + ax * t if absf(t) < 10.0 else c + sd * (0.3 if t > 0.0 else -0.3)
			var fy: float = level.floor_y(q.x, q.z)
			# todas las capas: las rocas de picar son cuerpos de interaccion (capa 16), no solidos de la capa 1
			var rq := PhysicsRayQueryParameters3D.create(Vector3(q.x, fy + 0.9, q.z), Vector3(q.x, fy - 0.3, q.z), 0xFFFFFFFF)
			var hit := space.intersect_ray(rq)
			if not hit.is_empty() and (hit["position"] as Vector3).y > fy + 0.12:
				ok = false
				why["rayo"] = why.get("rayo", 0) + 1
			if level.ceil_y(q.x, q.z) - fy < 1.0:
				ok = false
				why["techo"] = why.get("techo", 0) + 1
			# piedras del derrumbe: van en multimalla sin colision, se miden con sus transformaciones
			for nr in near_rocks:
				if Vector2((nr[0] as Vector3).x - q.x, (nr[0] as Vector3).z - q.z).length() < float(nr[1]):
					ok = false
					break
		if ok:
			if auto:
				print("PRUEBA cuerpo: rocas cerca=%d, puesto en %s (pedido %s)" % [near_rocks.size(), str(c - s0), str(want)])
			return c
	if auto:
		print("PRUEBA cuerpo sin sitio libre: ", why, " rocas cerca=", near_rocks.size())
	return s0 + want


## Acuesta un cuerpo en el piso disparejo: altura y giro segun el piso bajo sus extremos.
func _lay_on_floor(body: Node3D, p: Vector3) -> void:
	var ab := AABB()
	var first := true
	for mi in body.find_children("*", "MeshInstance3D", true, false) + ([body] if body is MeshInstance3D else []):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		b = ((mi as Node3D).transform if mi != body else Transform3D()) * b
		ab = b if first else ab.merge(b)
		first = false
	body.global_position = p
	var bx: Basis = body.global_transform.basis
	var long_ax: Vector3 = bx.z if ab.size.z >= ab.size.x else bx.x
	var half: float = maxf(ab.size.z, ab.size.x) * 0.45
	var side_ax: Vector3 = bx.x if ab.size.z >= ab.size.x else bx.z
	var c: Vector3 = body.global_transform * ab.get_center()
	c.y = p.y
	var f := func(q: Vector3) -> float: return level.floor_y(q.x, q.z)
	var ya: float = f.call(c + long_ax * half)
	var yb: float = f.call(c - long_ax * half)
	var yc: float = f.call(c + side_ax * 0.2)
	var yd: float = f.call(c - side_ax * 0.2)
	var ym: float = maxf((ya + yb) * 0.5, (yc + yd) * 0.5)
	var pitch := atan2(ya - yb, half * 2.0)
	var roll := atan2(yc - yd, 0.4)
	body.rotate(side_ax.normalized(), -pitch)
	body.rotate(long_ax.normalized(), roll)
	body.global_position = Vector3(p.x, ym + 0.01 - ab.position.y * 0.0, p.z)


func _z2_landing_scene() -> void:
	var s0: Vector3 = level.center(level.Z2_START.x, level.Z2_START.y)
	var cp := "res://models/cuerpos.glb"
	if not ResourceLoader.exists(cp):
		return
	var scene: PackedScene = load(cp)
	var blood_ov := ShaderMaterial.new()
	blood_ov.shader = load("res://game/blood.gdshader")
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.05
	nt.noise = fn
	nt.seamless = true
	blood_ov.set_shader_parameter("noise_tex", nt)
	blood_ov.set_shader_parameter("amount", 0.24)
	# (19-11) tres posturas distintas con articulaciones dobladas (tools/build_corpses.py): boca abajo, de espaldas
	# y de costado; antes era el mismo cuerpo de pie, girado 90 grados y tieso
	var spots := [[Vector3(1.3, 0, 0.9), 0.4, "P_cuerpo_boca_abajo", false], [Vector3(-1.4, 0, 1.6), 2.3, "P_cuerpo_espalda", false],
			[Vector3(0.6, 0, -1.7), -1.1, "P_cuerpo_costado", false]]
	var blood := Color(0.16, 0.015, 0.01)
	var used := []
	for sp in spots:
		# (19-11) el sitio se busca libre de rocas: un cuerpo quedaba atravesado por el derrumbe del piso
		var p: Vector3 = _clear_body_spot(s0, sp[0] as Vector3, float(sp[1]), used)
		used.append(p)
		p.y = level.floor_y(p.x, p.z)
		var inst := scene.instantiate()
		var body: Node3D = inst.get_node_or_null(String(sp[2]))
		if body == null:
			inst.queue_free()
			continue
		inst.remove_child(body)
		inst.queue_free()
		level.add_child(body)
		body.rotation.y = float(sp[1]) + (0.35 if sp[3] else 0.0)
		# (19-11) sin espejo (escala -1 daba vuelta las normales y el cuerpo se veia por dentro) y apoyado en el
		# piso real: se mide bajo la cabeza, los pies y los costados y el cuerpo se inclina con la pendiente
		_lay_on_floor(body, p)
		z2_bodies.append(body)
		for mi in body.find_children("*", "MeshInstance3D", true, false) + ([body] if body is MeshInstance3D else []):
			(mi as MeshInstance3D).material_overlay = blood_ov
		var dc := Decal.new()
		dc.texture_albedo = load("res://textures/env/decal_fluido.png")
		dc.size = Vector3(1.6, 0.6, 1.9)
		dc.position = p + Vector3(0, 0.1, 0)
		dc.rotation.y = float(sp[1])
		dc.modulate = blood
		dc.albedo_mix = 0.95
		level.add_child(dc)
	# la escalera que cayo con el: la misma del pozo, partida en dos tramos tirados en el piso (no encima de nadie)
	if level.get("mine") != null:
		for pc in [[Vector3(-0.2, 0, -0.3), 2.6, 0.9, []], [Vector3(1.9, 0, -0.6), 1.7, -0.4, [1, 3]]]:
			var lp: Vector3 = s0 + (pc[0] as Vector3)
			var ld: Node3D = level.mine.make_ladder(float(pc[1]), pc[2 + 1])
			level.add_child(ld)
			ld.rotation = Vector3(-PI * 0.5, float(pc[2]), 0)
			var dirv := Vector3(sin(float(pc[2])), 0, cos(float(pc[2])))
			var y0: float = level.floor_y(lp.x, lp.z)
			var e: Vector3 = lp - dirv * float(pc[1])
			var y1: float = level.floor_y(e.x, e.z)
			ld.global_position = Vector3(lp.x, y0 + 0.03, lp.z)
			ld.rotate_object_local(Vector3.RIGHT, atan2(y1 - y0, float(pc[1])))
	# una lampara de casco que todavia alumbra la escena, tirada en el piso
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.93, 0.8)
	lamp.light_energy = 2.2
	lamp.spot_range = 6.0
	lamp.spot_angle = 35.0
	lamp.shadow_enabled = true
	level.add_child(lamp)
	lamp.global_position = s0 + Vector3(-0.4, level.floor_y(s0.x, s0.z) - s0.y + 0.15, -0.6)
	lamp.look_at(s0 + Vector3(1.3, -1.0, 0.9), Vector3.UP)
	for k in 5:
		var a := k * 1.3
		var p2: Vector3 = s0 + Vector3(cos(a) * 2.4, 0, sin(a) * 2.4)
		p2.y = level.floor_y(p2.x, p2.z) + 0.05
		var dc2 := Decal.new()
		dc2.texture_albedo = load("res://textures/env/decal_mano.png" if k % 2 == 0 else "res://textures/env/decal_fluido.png")
		dc2.size = Vector3(0.4, 0.5, 0.5)
		dc2.position = p2
		dc2.rotation.y = a
		dc2.modulate = blood
		level.add_child(dc2)
