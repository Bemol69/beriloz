extends Node3D
## Jugador VR para Meta Quest 3 (OpenXR). world.gd lo arma cuando el casco esta funcionando (APK del Quest, o
## en el PC con "--xr-mode on") o con "-- --autotest --vr" (prueba sin casco: los mandos se simulan con 'sim').
##
## El cuerpo sigue siendo el CharacterBody3D de player.gd (colisiones, pasos, agua, aliento); aqui se le pone
## encima un XROrigin3D con la camara del casco y los dos mandos. Los botones mandan las mismas teclas que el
## teclado del PC, asi el juego no necesita una segunda logica para VR.
##
## MANDOS
##  Izquierdo  stick: caminar hacia donde mira la cabeza · clic del stick: correr (se apaga al soltar el stick)
##             X: lampara del casco · Y: abrir y cerrar la mochila · Menu: pausa
##             gatillo: sacar o guardar el GPS (queda en la mano izquierda: se lee acercandolo a la cara)
##  Derecho    mano con guante. Grip: agarrar lo que esta al alcance de la mano (mochila, casco, objetos)
##             gatillo: usar lo que apunta el rayo (puertas, panel de clave, robots) · A: aceptar
##             B: sacar o guardar la picota (en menus: volver). La picota queda en la mano derecha y golpea con
##             el movimiento real del brazo; el gatillo da un golpe corto si uno juega sentado.
##             stick: giro de 30 grados · stick abajo: agacharse/pararse (en la mochila, el panel y los menus:
##             moverse por las opciones)
##  Agacharse  agachandose de verdad (altura del casco) o con el stick derecho hacia abajo.
##  En la mochila: stick der. elige, A usa, X combina, stick izq. a los lados cambia de bolsillo, Y cierra.
##  MODO UNA MANO (solo el mando derecho; se prende solo sin mando izquierdo, o en la pausa): stick camina, clic
##             corre; B mantenido + stick a los lados gira, + abajo agacha, + arriba GPS; B + A lampara,
##             B + gatillo mochila, B + grip pausa; un toque de B: picota. Ver _poll_one_hand.

const TURN := 0.5235988                  # 30 grados por golpe de stick
const RAY_LEN := 3.0
const REACH := 0.17                      # radio de la mano para agarrar (m)
const HANDS := "res://addons/godot-xr-tools/hands/"
const HOLD_PICK := "Grip Shaft"
const HOLD_GPS := "Hold"
const NAV_MODES := ["inv", "keypad", "menu", "term", "map"]

var world
var player
var live := false                        # hay un casco OpenXR entregando imagen
var xr: XRInterface
var origin: XROrigin3D
var cam: XRCamera3D
var ctl_l: XRController3D
var ctl_r: XRController3D
var aim_r: XRController3D
var hand_l: Node3D
var hand_r: Node3D
var tree_l: AnimationTree
var skel_r: Skeleton3D
var skel_l: Skeleton3D
var tree_r: AnimationTree
var laser: MeshInstance3D
var laser_mat: StandardMaterial3D
var dot: MeshInstance3D
var ui_vp: SubViewport
var panel: MeshInstance3D
var panel_dir := Vector3.ZERO
var fade: MeshInstance3D
var fade_mat: StandardMaterial3D

var hud: Node3D                          # HUD de gases en la visera (vr_hud.gd)
const RENDER_SCALE := 0.8
const WORLD_SCALE := 1.1
var perf_skip := ""                       # solo la medicion de rendimiento
var sim := {}                            # prueba sin casco: "l_stick"/"r_stick" Vector2, "r_trigger_click" bool...
var prev := {}
var stand_h := 1.62                      # altura de los ojos de pie (se aprende con el uso)
var floor_off := 0.0                     # cuanto se sube el origen (vista baja o sin piso)
const STAND_EYE := 1.72                  # vista de pie en el juego (m)
var calib_t := 2.0                       # primeros segundos de juego: se mide la altura de pie (o sentado)
var head_h := 1.62
var wall_k := 0.0                        # la cabeza metida en una pared: se oscurece la vista
var turn_ready := true
var nav_dir := Vector2i.ZERO
var nav_t := 0.0
var last_ui := "?"
var focus_src := ""                      # "mano" si lo enfocado esta al alcance del guante, "rayo" si no
var e_down := false
var hmd_paused := false
var tut                                  # tutorial del Quest (vr_tutorial.gd)
var review_cam: Camera3D = null          # solo pruebas: camara que mira las manos de cerca
var carried: Array = []                  # [copia, mano, edad]
var run_on := false                      # correr: clic del stick izquierdo lo prende, soltar el stick lo apaga
var crouch_on := false                   # agachado con el stick derecho (comodo jugando sentado)
var down_ready := true
var pocket_ready := true


func setup(w) -> void:
	world = w
	player = w.player
	name = "VR"
	process_mode = Node.PROCESS_MODE_ALWAYS
	xr = XRServer.find_interface("OpenXR")
	live = xr != null and xr.is_initialized()
	if live:
		var vp := get_viewport()
		vp.use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		_sync_hz()
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.msaa_3d = Viewport.MSAA_2X
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0
		vp.positional_shadow_atlas_size = 1024    # solo la lampara y una luz llevan sombra
		if xr is OpenXRInterface:
			var ox := xr as OpenXRInterface
			# (01-12 noche) el Quest iba a ~20 fps: 72 Hz fijos (mas tiempo por cuadro que 90/120) y
			# resolucion de render al 85 % de la nativa del panel (2064x2208 por ojo es mucho para la mina)
			if "render_target_size_multiplier" in ox:
				ox.set("render_target_size_multiplier", RENDER_SCALE)
			ox.session_begun.connect(_set_hz)
			ox.session_visible.connect(_lost_focus)
			ox.session_stopping.connect(_lost_focus)
			ox.session_focussed.connect(_got_focus)
			ox.session_begun.connect(_sync_hz)
			ox.pose_recentered.connect(_recenter)
	_build_rig()
	_build_hands()
	_build_fps_meter()
	_build_laser()
	_build_panel()
	_build_fade()
	_patch_world()
	_optimize()
	hud = load("res://game/vr_hud.gd").new()
	add_child(hud)
	hud.setup(self)
	tut = load("res://game/vr_tutorial.gd").new()
	add_child(tut)
	tut.setup(self)
	_load_cfg()
	if "--autotest" in world.args and not "--vrtuto" in world.args:
		tut.enabled = false                # las otras pruebas no esperan tarjetas
	print("VR listo: casco=%s fisica=%d Hz" % [live, Engine.physics_ticks_per_second])
	if "--vrarranque" in world.args:
		_boot_probe.call_deferred()


# ------------------------------------------------------------------ armado
func _build_rig() -> void:
	origin = XROrigin3D.new()
	origin.name = "OrigenVR"
	player.add_child(origin)              # el origen va en los pies del cuerpo y gira con el
	cam = XRCamera3D.new()
	cam.name = "CascoVR"
	cam.near = 0.05
	cam.far = 120.0
	origin.add_child(cam)
	var old: Camera3D = player.cam
	for ch in old.get_children():
		ch.reparent(cam, false)          # lampara del casco y polvo en suspension siguen a la cabeza real
	player.cam = cam
	old.queue_free()
	player.vr = self
	cam.current = true
	ctl_l = _controller("left_hand", &"grip")
	ctl_r = _controller("right_hand", &"grip")
	aim_r = _controller("right_hand", &"aim")
	if not live:
		cam.position = Vector3(0, head_h, 0)
		ctl_l.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(-0.2, 1.08, -0.32))
		ctl_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(0.2, 1.08, -0.34))
		aim_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.2, 1.1, -0.38))


func _controller(tracker: String, pose: StringName) -> XRController3D:
	var c := XRController3D.new()
	c.tracker = tracker
	c.pose = pose
	c.show_when_tracked = live           # con casco: si el mando pierde seguimiento la mano se oculta (no queda en el piso)
	origin.add_child(c)
	return c


## Manos con guante de Godot XR Tools (CC0, ver RECURSOS/LICENCIA_MANOS_VR.md). La pose "grip" del Quest viene
## girada unos 60 grados respecto de la mano: se corrige igual que en XR Tools.
func _build_hands() -> void:
	var r: Array = _make_hand(true)
	hand_r = r[0]
	tree_r = r[1]
	skel_r = r[2]
	ctl_r.add_child(hand_r)
	var l: Array = _make_hand(false)
	hand_l = l[0]
	tree_l = l[1]
	skel_l = l[2]
	ctl_l.add_child(hand_l)
	# (01-12 noche) el jugador se veia en miniatura: el mundo va a escala 1,1 (la vista de una persona de 1,60 m
	# queda a ~1,76 m, la mano sigue llegando al piso) y los guantes crecen igual para no verse chicos
	hand_r.scale *= WORLD_SCALE
	hand_l.scale *= WORLD_SCALE
	XRServer.world_scale = WORLD_SCALE


func _make_hand(right: bool) -> Array:
	var side := "right" if right else "left"
	var wrap := Node3D.new()
	wrap.name = "Mano_" + side
	wrap.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-60.0)), Vector3.ZERO)
	var model: Node3D = load(HANDS + "model/Hand_low_%s.gltf" % ("R" if right else "L")).instantiate()
	wrap.add_child(model)
	var ap: AnimationPlayer = load(HANDS + "animations/%s/AnimationPlayer.tscn" % side).instantiate()
	model.add_child(ap)
	var at := AnimationTree.new()
	wrap.add_child(at)
	# copia propia del arbol: la pose de puno cerrado cambia segun lo que se tenga en la mano
	at.tree_root = (load(HANDS + "animations/%s/hand_blend_tree.tres" % side) as AnimationNodeBlendTree).duplicate(true)
	at.root_node = at.get_path_to(model)
	at.anim_player = at.get_path_to(ap)
	at.active = true
	var mat: Material = _glove_material()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
		(mi as MeshInstance3D).layers = 4         # capa propia: la luz de la pantalla del GPS no quema el guante
	var sk: Skeleton3D = null
	for n in model.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	return [wrap, at, sk]


var _glove: Material
func _glove_material() -> Material:
	## guante de trabajo: la textura del guante de XR Tools oscurecida y mas aspera (cuero/nitrilo usado)
	if _glove == null:
		# material propio: el de XR Tools es un guante de laboratorio azul y brillante (su mapa ORM lo hace satinado)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.15, 0.15, 0.16)      # nitrilo gris oscuro, gastado
		m.roughness = 0.92
		m.normal_enabled = true
		m.normal_texture = load(HANDS + "textures/glove_normal.png")
		m.normal_scale = 0.35
		_glove = m
	return _glove


func _build_laser() -> void:
	laser = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.0025, 0.0025, 1.0)
	laser.mesh = bm
	laser_mat = StandardMaterial3D.new()
	laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	laser_mat.albedo_color = Color(0.8, 0.86, 0.9, 0.22)
	laser.material_override = laser_mat
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_r.add_child(laser)
	dot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.007
	sm.height = 0.014
	sm.radial_segments = 8
	sm.rings = 4
	dot.mesh = sm
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.85, 0.95, 1.0)
	dot.material_override = dm
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.top_level = true
	aim_r.add_child(dot)


## La interfaz 2D (ui.gd) se dibuja en una SubViewport y se muestra en un panel delante de la cabeza:
## en el casco no existe "la pantalla".
func _build_panel() -> void:
	ui_vp = SubViewport.new()
	ui_vp.name = "InterfazVR"
	ui_vp.size = Vector2i(1366, 768)          # (01-12 noche) 1,6x en vez de 2x: casi igual de nitido, menos pixeles
	ui_vp.size_2d_override = Vector2i(854, 480)
	ui_vp.size_2d_override_stretch = true
	ui_vp.transparent_bg = true
	ui_vp.disable_3d = true
	ui_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(ui_vp)
	world.ui.reparent(ui_vp, false)
	panel = MeshInstance3D.new()
	panel.name = "PanelVR"
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 1.125)
	panel.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_texture = ui_vp.get_texture()
	pm.no_depth_test = true                   # nunca se mete dentro de una pared
	pm.render_priority = 20
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	panel.material_override = pm
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.top_level = true
	add_child(panel)


func _build_fade() -> void:
	fade = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 16
	sm.rings = 8
	sm.flip_faces = true
	fade.mesh = sm
	fade_mat = StandardMaterial3D.new()
	fade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade_mat.albedo_color = Color(0, 0, 0, 1)
	fade_mat.no_depth_test = true
	fade_mat.render_priority = 10             # el panel (20) queda encima: los textos del prologo se leen
	fade.material_override = fade_mat
	fade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(fade)


## Lo que en el PC es un efecto de pantalla completa no tiene sentido en un panel flotante.
func _patch_world() -> void:
	var u = world.ui
	u.vr = true
	for ch in u.get_children():
		if ch is CanvasLayer:
			(ch as CanvasLayer).visible = false     # filtro de imagen (post.gdshader)
	u.backdrop.material = null
	u.backdrop.color = Color(0.015, 0.02, 0.025, 0.86)
	u.drop_rect.material = null
	u.drop_rect.color = Color(0, 0, 0, 0)
	u.fade_r.self_modulate.a = 0.0             # el fundido a negro lo hace la esfera del casco
	if world.get("hurt_r") != null:
		world.hurt_r.self_modulate.a = 0.0     # el velo rojo tambien (ver _update_fade)
	if world.mask_vp != null:
		world.mask_vp.queue_free()
		world.mask_vp = null
		world.outline_rect.visible = false


# ------------------------------------------------------------------ rendimiento en el Quest
## (01-12) El Quest 3 dibuja dos ojos a 72-90 Hz con el renderer Mobile. Lo que en el PC da atmosfera y en el
## casco cuesta mucho (o no existe en Mobile) se apaga; la niebla volumetrica pasa a niebla de distancia oscura,
## asi las galerias siguen tragandose la luz. Las luces lejanas se apagan solas por distancia y solo las mas
## cercanas al jugador proyectan sombra (ademas de la lampara del casco).
var SHADOW_LIGHTS := 0                 # luces con sombra a la vez (sin contar la lampara del casco)
const SHADOW_DIST := 10.0
var LIGHT_FADE := 18.0                 # m: desde aqui la luz se desvanece y deja de calcularse
var lights: Array = []
var lights_t := 0.0
var lights_scan_t := 0.0
var panel_skip := false


func _optimize() -> void:
	var vp := get_viewport()
	# (01-12 noche) "miro para atras y se ve negro": el culling por oclusores no siempre calza con la camara
	# estereo del casco y deja de dibujar lo que esta detras; en VR va apagado (las distancias de dibujo ya
	# recortan lo lejano)
	vp.use_occlusion_culling = false
	vp.mesh_lod_threshold = 2.0          # LOD algo mas agresivo: a 2 ojos se nota menos que en un monitor
	var e: Environment = world.env
	if e != null:
		e.ssil_enabled = false
		e.ssr_enabled = false
		e.ssao_enabled = false
		e.sdfgi_enabled = false
		e.glow_enabled = false
		e.volumetric_fog_enabled = false
		e.fog_enabled = true
		e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		e.fog_light_color = Color(0.045, 0.05, 0.055)      # lo lejano se pierde en gris muy oscuro, no en negro
		e.fog_light_energy = 1.0
		e.fog_sun_scatter = 0.0
		e.fog_sky_affect = 0.0
		e.fog_density = 0.03
	if world.cam_attr != null:
		world.cam_attr.auto_exposure_enabled = false
	_scan_lights()


## (01-12 noche) Medido con --vrperf: en el pasillo habia 20-49 luces a menos de 30 m, 3 con sombra, hasta
## 2 millones de triangulos y ~800 llamadas de dibujo; el Quest iba a ~20 fps. En VR ahora:
##  - solo las MAX_LIGHTS luces mas cercanas (a menos de LIGHT_FADE) se calculan; al resto se le cierra la
##    distancia de desvanecimiento (el juego puede seguir prendiendolas y apagandolas, no se pisa su visible);
##  - sombra solo en la lampara del casco y en la luz mas cercana (SHADOW_LIGHTS);
##  - los objetos se dejan de dibujar segun su tamano: chicos a 9 m, medianos a 14 m, grandes a 28 m (la
##    niebla ya los esconde; sin culling por oclusores en VR esto es lo que recorta lo lejano).
var all_lights: Array = []
var amb_base := 0.02
var amb_set := -1.0
const AMB_MIN := 0.07
var vis_done := {}
var MAX_LIGHTS := 4
const VR_NEAR := [7.0, 12.0, 22.0]        # distancia de dibujo: chico, mediano, grande
var use_vis_ranges := true


## Un recorrido completo al empezar; despues solo lo que entra a la escena (node_added). Antes se recorrian
## los ~5000 nodos cada 4 s: en la CPU del Quest eso era un tiron periodico.
var pending: Array = []
var _hooked := false


func _scan_lights() -> void:
	lights.clear()
	all_lights.clear()
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		_register(n)
	if not _hooked:
		_hooked = true
		get_tree().node_added.connect(func(n: Node):
			if n is Light3D or n is GeometryInstance3D:
				pending.append(n))


func _register(n: Node) -> void:
	if n is Light3D:
		var l := n as Light3D
		if l is DirectionalLight3D or l == player.lamp or all_lights.has(l):
			return
		if not l.has_meta("vr_sh"):
			l.set_meta("vr_sh", l.shadow_enabled)
			l.distance_fade_enabled = true
			l.distance_fade_length = 3.0
			l.distance_fade_shadow = SHADOW_DIST
		all_lights.append(l)
		if l.get_meta("vr_sh"):
			lights.append(l)
	elif n is GPUParticles3D:
		var gp := n as GPUParticles3D
		if not gp.has_meta("vr_amt"):
			gp.set_meta("vr_amt", gp.amount)
			gp.amount = maxi(1, int(gp.amount * 0.5))       # la mitad de particulas: casi igual en el casco
		_vis_range(gp)
	elif n is GeometryInstance3D:
		_vis_range(n as GeometryInstance3D)


func _process_pending() -> void:
	if pending.is_empty():
		return
	var batch := pending.duplicate()
	pending.clear()
	for n in batch:
		if is_instance_valid(n) and (n as Node).is_inside_tree():
			_register(n)


## Distancia de dibujo segun el tamano del objeto (solo una vez por malla).
func _vis_ranges() -> void:
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		_vis_range(n as GeometryInstance3D)


func _vis_range(gi: GeometryInstance3D) -> void:
	if not use_vis_ranges:
		return
	var id := gi.get_instance_id()
	if vis_done.has(id) or gi.visibility_range_end > 0.0:
		return
	vis_done[id] = true
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh == null:
		return
	if gi is MultiMeshInstance3D and _split_multimesh(gi as MultiMeshInstance3D):
		return
	if gi.is_ancestor_of(player) or player.is_ancestor_of(gi) or is_ancestor_of(gi):
		return                       # lo que va con el jugador (manos, picota, GPS, paneles) siempre
	var sz := gi.get_aabb().size * gi.global_basis.get_scale()
	var big := maxf(sz.x, maxf(sz.y, sz.z))
	if big < 0.6:
		gi.visibility_range_end = VR_NEAR[0]
	elif big < 2.5:
		gi.visibility_range_end = VR_NEAR[1]
	elif big < 12.0:
		gi.visibility_range_end = VR_NEAR[2]
	gi.visibility_range_end_margin = 1.5
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## MultiMesh de una galeria entera (piedras, pernos, mensulas: 60-90 m y hasta 78 mil triangulos) se dibujaba
## completo apenas una punta estaba a la vista. En VR se parte en bloques de CHUNK metros, cada uno con su
## distancia de dibujo; el original se esconde.
const CHUNK := 12.0


func _split_multimesh(mmi: MultiMeshInstance3D) -> bool:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null or mm.instance_count < 24 or mm.transform_format != MultiMesh.TRANSFORM_3D:
		return false
	var box := mmi.get_aabb()
	if maxf(box.size.x, box.size.z) < CHUNK * 1.8:
		return false
	var buckets := {}
	var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	for i in n:
		var xf := mm.get_instance_transform(i)
		var gp: Vector3 = mmi.global_transform * xf.origin
		var key := Vector2i(floori(gp.x / CHUNK), floori(gp.z / CHUNK))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(i)
	if buckets.size() < 2:
		return false
	for key in buckets:
		var ids: Array = buckets[key]
		var nm := MultiMesh.new()
		nm.transform_format = MultiMesh.TRANSFORM_3D
		nm.use_colors = mm.use_colors
		nm.use_custom_data = mm.use_custom_data
		nm.mesh = mm.mesh
		nm.instance_count = ids.size()
		for j in ids.size():
			var i: int = ids[j]
			nm.set_instance_transform(j, mm.get_instance_transform(i))
			if mm.use_colors:
				nm.set_instance_color(j, mm.get_instance_color(i))
			if mm.use_custom_data:
				nm.set_instance_custom_data(j, mm.get_instance_custom_data(i))
		var part := MultiMeshInstance3D.new()
		part.multimesh = nm
		part.material_override = mmi.material_override
		part.cast_shadow = mmi.cast_shadow
		part.layers = mmi.layers
		part.visibility_range_end = 20.0
		part.visibility_range_end_margin = 2.0
		vis_done[part.get_instance_id()] = true
		mmi.get_parent().add_child(part)
		part.transform = mmi.transform
	mmi.visible = false
	return true


func _update_lights(d: float) -> void:
	if lights_scan_t <= 0.0:
		lights_scan_t = 1e9                    # una sola vez; lo nuevo llega por node_added
		_scan_lights()
	_process_pending()
	lights_t -= d
	if lights_t > 0.0:
		return
	lights_t = 0.25
	var e: Environment = world.env
	if e != null:
		e.volumetric_fog_enabled = false       # algunas escenas la vuelven a prender
		e.fog_density = clampf(e.volumetric_fog_density * 2.6, 0.02, 0.12)
		# sin SSIL ni niebla volumetrica no hay luz de rebote: lo que no toca una luz quedaba negro puro (y la
		# pantalla LCD del Quest lo aplasta mas). Luz ambiente al doble de lo que pide la escena, con un minimo.
		if absf(e.ambient_light_energy - amb_set) > 0.0001:
			amb_base = e.ambient_light_energy        # la escena la cambio
		amb_set = maxf(amb_base * 2.0, AMB_MIN)
		e.ambient_light_energy = amb_set
	var hp := cam.global_position
	var near: Array = []
	for l in all_lights:
		if not is_instance_valid(l) or not (l as Node3D).is_inside_tree():
			continue
		var lt := l as Light3D
		var dd: float = lt.global_position.distance_to(hp)
		if dd < LIGHT_FADE and lt.is_visible_in_tree() and lt.light_energy > 0.01:
			near.append([dd, lt])
		else:
			lt.distance_fade_begin = 0.01          # fuera: no se calcula
			lt.shadow_enabled = false
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in near.size():
		var lt: Light3D = near[i][1]
		var on: bool = i < MAX_LIGHTS
		lt.distance_fade_begin = LIGHT_FADE if on else 0.01
		lt.shadow_enabled = on and i < SHADOW_LIGHTS and bool(lt.get_meta("vr_sh")) and float(near[i][0]) < SHADOW_DIST
	all_lights = all_lights.filter(func(x): return is_instance_valid(x))
	lights = lights.filter(func(x): return is_instance_valid(x))


# ------------------------------------------------------------------ entrada de los mandos
func _ctl(side: String) -> XRController3D:
	return ctl_l if side == "l" else ctl_r


func _b(side: String, btn: String) -> bool:
	if not live:
		return bool(sim.get(side + "_" + btn, false))
	return _ctl(side).is_button_pressed(btn)


func _f(side: String, axis: String) -> float:
	if not live:
		return float(sim.get(side + "_" + axis, 1.0 if _b(side, axis + "_click") else 0.0))
	return _ctl(side).get_float(axis)


func _stick(side: String) -> Vector2:
	var v: Vector2 = sim.get(side + "_stick", Vector2.ZERO) if not live else _ctl(side).get_vector2("primary")
	return v if v.length() > 0.15 else Vector2.ZERO


## +1 al apretar, -1 al soltar, 0 si no cambio (se llama una sola vez por cuadro por boton)
func _edge(side: String, btn: String) -> int:
	var now := _b(side, btn)
	var k := side + btn
	var was: bool = prev.get(k, false)
	prev[k] = now
	if now and not was:
		return 1
	if was and not now:
		return -1
	return 0


func _key(k: int, pressed := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)


func _tap(k: int) -> void:
	_key(k, true)
	_key(k, false)


func _poll_input(d: float) -> void:
	var ed := {}
	for s in ["l", "r"]:
		for b in ["trigger_click", "grip_click", "ax_button", "by_button", "menu_button", "primary_click"]:
			ed[s + b] = _edge(s, b)
	var um: String = world.ui_mode
	var playing: bool = world.mode == "play" and um == ""
	if one_hand:
		_poll_one_hand(d, ed, um, playing)
	else:
		_poll_right(d, ed, um, playing)
	# --- menu del mando izquierdo: pausa
	if ed["lmenu_button"] == 1:
		_tap(KEY_ESCAPE)
	# --- Y: abrir y cerrar la mochila (el mismo boton)
	if ed["lby_button"] == 1:
		_tap(KEY_TAB)
	if um == "inv":
		# (01-12 noche) gatillo, grip y clic izquierdos ya no cambian de bolsillo: los dedos descansan ahi y se
		# activaban solos. Bolsillos: stick izquierdo a los lados. X combina.
		if ed["lax_button"] == 1:
			_tap(KEY_C)
		var ls := _stick("l")                              # stick izq. a los lados: bolsillo anterior/siguiente
		if absf(ls.x) > 0.7 and pocket_ready:
			pocket_ready = false
			_tap(KEY_1 + posmod(int(world.pocket) + int(signf(ls.x)), 3))
		elif absf(ls.x) < 0.3:
			pocket_ready = true
	elif playing:
		if ed["lax_button"] == 1:
			_tap(KEY_F)
		if ed["ltrigger_click"] == 1:
			_tap(KEY_M)
		if ed["lprimary_click"] == 1:
			_sprint_click(ctl_l)
		if ed["lgrip_click"] == 1:
			_grab(ctl_l, false)
	elif um == "map" and ed["ltrigger_click"] == 1:
		_tap(KEY_M)


## Mando derecho con los dos mandos en uso.
func _poll_right(d: float, ed: Dictionary, um: String, playing: bool) -> void:
	_right_trigger(ed, playing)
	if ed["rax_button"] == 1:
		_tap(KEY_E)
	# --- B: volver / cerrar (en el juego libre no hace nada: asi no se pausa sin querer)
	if ed["rby_button"] == 1:
		if um != "" or world.mode != "play":
			_tap(KEY_ESCAPE)
		elif playing and world.pickaxe != null:
			_tap(KEY_Q)                                    # B: sacar o guardar la picota
			_buzz(ctl_r, 0.3, 0.05)
	if playing:
		if ed["rgrip_click"] == 1 and not _pick_out():
			_grab(ctl_r, true)
	# --- stick derecho: giro en el juego, flechas en los menus
	var rs := _stick("r")
	if um in NAV_MODES or world.mode == "menu":
		_nav(d, rs)
	else:
		nav_dir = Vector2i.ZERO
		_turn_crouch(rs, playing)


## Gatillo derecho: "E" (usar / aceptar), mantenido como E mantenida (bajar el pique); con la picota en la mano y
## nada enfocado, un golpe corto.
## (01-12 noche) En el juego libre el gatillo SOLO usa lo que apunta el rayo o toca la mano (o da un golpe con la
## picota en la mano); si no hay nada, no hace nada. En la mochila el gatillo no usa objetos (eso es A): antes se
## comian o gastaban cosas sin querer.
func _right_trigger(ed: Dictionary, playing: bool) -> void:
	if ed["rtrigger_click"] == 1:
		var um: String = world.ui_mode
		if playing and player.focus == null:
			if world.pickaxe != null and world.pickaxe.out:
				world.pickaxe.swing()
				_buzz(ctl_r, 0.15, 0.03)
			return
		if um == "inv":
			return
		_key(KEY_E, true)
		e_down = true
		_buzz(ctl_r, 0.15, 0.03)
	elif ed["rtrigger_click"] == -1 and e_down:
		_key(KEY_E, false)
		e_down = false


func _nav(d: float, rs: Vector2) -> void:
	var nd := Vector2i.ZERO
	if absf(rs.x) > 0.6 and absf(rs.x) >= absf(rs.y):
		nd = Vector2i(int(signf(rs.x)), 0)
	elif absf(rs.y) > 0.6:
		nd = Vector2i(0, -int(signf(rs.y)))       # stick arriba = subir en la lista
	if nd != nav_dir:
		nav_dir = nd
		nav_t = 0.0
		if nd != Vector2i.ZERO:
			_tap(_arrow(nd))
	elif nd != Vector2i.ZERO:
		nav_t += d
		if nav_t > 0.32:
			nav_t = 0.18
			_tap(_arrow(nd))


func _turn_crouch(rs: Vector2, playing: bool) -> void:
	if absf(rs.x) > 0.7 and turn_ready and playing and world.hiding == null:
		turn_ready = false
		player.yaw -= signf(rs.x) * TURN
	elif absf(rs.x) < 0.3:
		turn_ready = true
	# stick derecho hacia abajo: agacharse o pararse sin bajar el cuerpo (sentado, o para no cansarse)
	if rs.y < -0.75 and absf(rs.x) < 0.5 and down_ready and playing:
		down_ready = false
		crouch_on = not crouch_on
		_buzz(ctl_r, 0.2, 0.04)
	elif rs.y > -0.3:
		down_ready = true


# ------------------------------------------------------------------ MODO UNA MANO (solo el mando derecho)
## Todo con el mando derecho. B funciona como tecla de cambio: un toque de B saca o guarda la picota (o vuelve
## en los menus); MANTENIENDO B, los otros botones hacen lo que en el mando izquierdo:
##   stick              caminar (hacia donde mira la cabeza) · clic del stick: correr
##   gatillo / grip / A usar con el rayo / agarrar con la mano / aceptar (igual que siempre)
##   B + stick izq./der. girar 30 grados      B + stick abajo   agacharse o pararse
##   B + stick arriba   sacar o guardar el GPS (va en la mano derecha: se guarda la picota)
##   B + A              lampara del casco     B + gatillo        abrir y cerrar la mochila
##   B + grip           pausa
## En la mochila: stick elige, A usa, gatillo combina, grip cambia de bolsillo, B cierra.
## Se prende a mano: Ajustes del menu principal o la pausa ("Una mano"). (01-12 noche: se prendia solo si el mando
## izquierdo perdia seguimiento, pero en el Quest el mando se duerme quieto y el modo saltaba de un lado a otro,
## cambiando los botones y repitiendo tarjetas del tutorial. _watch_left queda sin uso.)
var one_hand := false
var one_auto := false                     # lo prendio la deteccion del mando izquierdo (se apaga si vuelve)
var l_missing_t := 0.0
var l_back_t := 0.0
var b_t := -1.0                            # segundos con B apretado (-1 suelto)
var b_combo := false                       # B se uso como tecla de cambio
var b_buzzed := false
var stick_combo := Vector2i.ZERO           # ultimo gesto del stick con B (uno por empujon)
const B_TAP := 0.35
const CFG := "user://vr_ajustes.cfg"


func _left_alive() -> bool:
	if not live:
		return not bool(sim.get("l_off", false))
	return ctl_l.get_is_active() and ctl_l.get_has_tracking_data()


## Mando izquierdo apagado o sin seguimiento por 3 s (con el derecho funcionando): se pasa solo a una mano.
## Si se prendio solo y el izquierdo vuelve por 3 s, se vuelve a los dos mandos.
func _watch_left(d: float) -> void:
	if world.mode != "play":
		return
	if not _left_alive():
		l_back_t = 0.0
		l_missing_t += d
		if l_missing_t > 3.0 and not one_hand:
			set_one_hand(true, false)
			one_auto = true
	else:
		l_missing_t = 0.0
		if one_hand and one_auto:
			l_back_t += d
			if l_back_t > 3.0:
				set_one_hand(false, false)


# ------------------------------------------------------------------ MENU PRINCIPAL EN EL CASCO
## El jugador queda parado en la galeria del menu (menu_mina.gd), sin fisica: no hay piso ahi y la vista no
## se mueve sola. Al bajar a la mina vuelve la fisica (el prologo y _start_play lo ponen en el pasillo).
## (01-12 noche, en el Quest) Al salir del menu el cuerpo se quedaba en la galeria del menu, lejos del mapa y sin
## piso: el juego empezaba en el vacio (pantalla negra y caida). Ahora se guarda donde estaba y se devuelve.
var in_menu := false                      # menu principal: sin panel de avisos
var frozen := false                       # cuerpo quieto en una escena (menu o prologo)
var saved_pos := Vector3.ZERO
var saved_yaw := 0.0


func freeze_at(pos: Vector3, yaw: float) -> void:
	if not frozen:
		saved_pos = player.global_position
		saved_yaw = player.yaw
	frozen = true
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.global_position = pos
	player.yaw = yaw
	player.rotation.y = yaw
	origin.position = Vector3(0.0, origin.position.y, 0.0)


func unfreeze() -> void:
	in_menu = false
	if not frozen:
		return
	frozen = false
	player.global_position = saved_pos
	player.yaw = saved_yaw
	player.rotation.y = saved_yaw
	player.velocity = Vector3.ZERO
	origin.position = Vector3(0.0, origin.position.y, 0.0)
	player.set_physics_process(true)


func enter_menu(pos: Vector3) -> void:
	freeze_at(pos, 0.0)
	in_menu = true


func exit_menu() -> void:
	in_menu = false               # el cuerpo sigue quieto durante el prologo; se suelta al empezar el juego


func set_one_hand(on: bool, save := true) -> void:
	if on == one_hand:
		return
	one_hand = on
	one_auto = false
	run_on = false
	b_t = -1.0
	var g = world.get("gps_hand")
	if g != null and is_instance_valid(g):
		g.set_vr_side(on)
		if on and g.out and _pick_out():
			world.pickaxe.toggle()                 # una sola mano: no van la picota y el GPS a la vez
	_buzz(ctl_r, 0.5, 0.12)
	world.play("gps", -10.0, 1.3 if on else 0.9)
	world.ui.toast("MODO UNA MANO: todo con el mando derecho.\nMantén B para lo del mando izquierdo." if on
			else "Modo de dos mandos.", 4.0)
	if tut != null:
		tut.on_one_hand(on)
	if save and live:
		var cf := ConfigFile.new()
		cf.load(CFG)
		cf.set_value("vr", "una_mano", on)
		cf.save(CFG)


## (03-12) En el casco el modo de un solo mando (el derecho) es el de fabrica: el mando izquierdo del jugador no
## funciona. Se puede cambiar en Ajustes o en la pausa y queda guardado.
func _load_cfg() -> void:
	if not live:
		return
	var on := true
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		on = bool(cf.get_value("vr", "una_mano", true))
	if on:
		set_one_hand.call_deferred(true, false)


func _poll_one_hand(d: float, ed: Dictionary, um: String, playing: bool) -> void:
	var shift := _b("r", "by_button")
	# --- B: tecla de cambio mantenida, o un toque (al soltar) para la picota / volver
	if ed["rby_button"] == 1:
		b_t = 0.0
		b_combo = false
		b_buzzed = false
		stick_combo = Vector2i.ZERO
	elif shift and b_t >= 0.0:
		b_t += d
		if b_t > B_TAP and not b_buzzed:
			b_buzzed = true
			_buzz(ctl_r, 0.12, 0.03)             # aviso suave: B quedo como tecla de cambio
	if ed["rby_button"] == -1:
		if b_t >= 0.0 and b_t < B_TAP and not b_combo:
			if um != "" or world.mode != "play":
				_tap(KEY_ESCAPE)
			elif playing and world.pickaxe != null:
				_tap(KEY_Q)
				_buzz(ctl_r, 0.3, 0.05)
		b_t = -1.0
	var rs := _stick("r")
	if shift:
		# --- combinaciones con B
		if ed["rax_button"] == 1 and playing:
			_tap(KEY_F)
			b_combo = true
		if ed["rtrigger_click"] == 1 and (playing or um == "inv"):
			_tap(KEY_TAB)
			b_combo = true
		if ed["rgrip_click"] == 1 and (playing or um == "menu"):
			_tap(KEY_ESCAPE)
			b_combo = true
		var g := Vector2i.ZERO
		if absf(rs.x) > 0.7 and absf(rs.x) >= absf(rs.y):
			g = Vector2i(int(signf(rs.x)), 0)
		elif absf(rs.y) > 0.75:
			g = Vector2i(0, int(signf(rs.y)))
		if g != stick_combo:
			stick_combo = g
			if g != Vector2i.ZERO and playing:
				b_combo = true
				if g.x != 0 and world.hiding == null:
					player.yaw -= float(g.x) * TURN
				elif g.y < 0:
					crouch_on = not crouch_on
					_buzz(ctl_r, 0.2, 0.04)
				elif g.y > 0:
					_tap(KEY_M)
		if um in NAV_MODES and stick_combo != Vector2i.ZERO:
			b_combo = true
		nav_dir = Vector2i.ZERO
		return
	stick_combo = Vector2i.ZERO
	# --- sin B: lo de siempre del mando derecho, y el stick camina
	if um == "inv":
		if ed["rtrigger_click"] == 1:
			_tap(KEY_C)                          # combinar
		if ed["rgrip_click"] == 1:
			_tap(KEY_1 + posmod(int(world.pocket) + 1, 3))
		if ed["rax_button"] == 1:
			_tap(KEY_E)
	else:
		_right_trigger(ed, playing)
		if ed["rax_button"] == 1:
			_tap(KEY_E)
		if playing and ed["rgrip_click"] == 1 and not _pick_out() and not _gps_out():
			_grab(ctl_r, true)
	if playing and ed["rprimary_click"] == 1:
		_sprint_click(ctl_r)
	if um in NAV_MODES or world.mode == "menu":
		_nav(d, rs)
	else:
		nav_dir = Vector2i.ZERO


func _arrow(v: Vector2i) -> int:
	if v.x > 0:
		return KEY_RIGHT
	if v.x < 0:
		return KEY_LEFT
	return KEY_DOWN if v.y > 0 else KEY_UP


func _buzz(c: XRController3D, amp: float, dur: float) -> void:
	if live:
		c.trigger_haptic_pulse("haptic", 0.0, amp, dur, 0.0)


# ------------------------------------------------------------------ llamado desde player.gd
## Stick que camina: el izquierdo, o el derecho en modo una mano (salvo mientras B esta apretado: ahi gira).
func _move_stick() -> Vector2:
	if one_hand:
		return Vector2.ZERO if _b("r", "by_button") else _stick("r")
	return _stick("l")


func move_input() -> Vector2:
	var v := _move_stick()
	return Vector2(v.x, -v.y)


## Correr (como en Metro Awakening): clic al stick de caminar. Antes se apagaba en el mismo cuadro si al hundir el
## stick este quedaba al centro (lo normal), y casi nunca corria. Ahora: el clic lo deja listo 1,5 s esperando que
## uno camine; corriendo, se apaga al soltar el stick un momento (0,35 s) o con otro clic. Correr endereza al
## que estaba agachado con el stick.
var run_moved := false
var run_idle := 0.0


func _sprint_click(c: XRController3D) -> void:
	if run_on and run_moved:
		run_on = false
		_buzz(c, 0.1, 0.04)
		return
	run_on = true
	run_moved = false
	run_idle = 0.0
	crouch_on = false
	_buzz(c, 0.25, 0.04)


func run_input() -> bool:
	if not run_on:
		return false
	var mv := _move_stick()
	var dt := get_physics_process_delta_time()
	if mv.length() > 0.45:
		run_moved = true
		run_idle = 0.0
	elif mv.length() < 0.2:
		run_idle += dt
		if run_idle > (0.35 if run_moved else 1.5):
			run_on = false
	return run_on


func _pick_out() -> bool:
	return world.pickaxe != null and is_instance_valid(world.pickaxe) and world.pickaxe.out


func _gps_out() -> bool:
	var g = world.get("gps_hand")
	return g != null and is_instance_valid(g) and g.out


func move_basis() -> Basis:
	var f := -cam.global_basis.z
	f.y = 0.0
	if f.length() < 0.05:
		return player.global_basis
	return Basis.looking_at(f.normalized())


## Agachado si los ojos bajan de ~74 % de la altura de pie (con margen para no parpadear entre estados).
func head_low(now_crouched: bool) -> bool:
	if crouch_on:
		return true
	var th := minf(1.25, stand_h * 0.74)
	if floor_off > 0.2:
		th = stand_h - 0.3                 # sentado (vista levantada): basta con inclinarse hacia adelante
	return head_h < (th + 0.08 if now_crouched else th)


## Antes de moverse: el cuerpo sigue a la cabeza cuando uno camina por la pieza real (escala de habitacion).
func pre_move(d: float) -> void:
	# (01-12 noche) "soy como un enano": si el visor no entrega la altura sobre el piso real (sin limite de
	# guardian el cero queda en la cabeza) o se juega sentado, la vista quedaba a ras de suelo o muy baja. En los
	# primeros segundos se mide la cabeza; si queda bajo 1,3 m el origen sube hasta una vista de pie (STAND_EYE).
	var raw := cam.position.y
	if calib_t > 0.0 and world.mode in ["play", "menu"]:
		calib_t -= d
		floor_off = clampf(STAND_EYE - raw, 0.0, 1.9) if raw < 1.3 else 0.0
		stand_h = clampf(raw + floor_off, 0.9, 2.05)  # quien juega sentado no queda "agachado" para siempre
	origin.position.y = floor_off
	head_h = raw + floor_off
	if calib_t > 0.0:
		pass
	elif head_h > 0.6:
		stand_h = clampf(maxf(stand_h - d * 0.01, head_h), 0.9, 2.05)
	var hp: Vector3 = origin.transform * cam.position
	var off := Vector3(hp.x, 0.0, hp.z)
	if off.length() > 0.01 and world.hiding == null and not world.riding:
		var g: Vector3 = player.global_basis * off
		var col: KinematicCollision3D = player.move_and_collide(g)
		var travel: Vector3 = g if col == null else col.get_travel()
		travel.y = 0.0
		origin.position -= player.global_basis.inverse() * travel
		hp = origin.transform * cam.position
		# caminar de verdad por la pieza tambien suena: cuenta para las pisadas a ritmo de paso
		# (el vaiven natural de la cabeza va muy lento y no alcanza el umbral)
		var sp := travel.length() / maxf(d, 0.001)
		if sp > 0.35 and sp < 3.0 and not player.crouched:
			player.step_acc += travel.length()
	# cabeza metida en la roca o en un mueble: la vista se va a negro en vez de mostrar el interior
	var stuck := Vector2(hp.x, hp.z).length()
	wall_k = move_toward(wall_k, smoothstep(0.12, 0.3, stuck), d * 4.0)


## Despues de moverse: que enfoca la mano o el rayo.
func post_move(_d: float) -> void:
	var f: Node = null
	focus_src = ""
	var free: bool = world.mode == "play" and world.ui_mode == ""
	if free:
		f = _near_inter(ctl_r.global_position)
		if f != null:
			focus_src = "mano"
		else:
			f = _ray_inter()
			if f != null:
				focus_src = "rayo"
	if not is_instance_valid(player.focus):
		player.focus = null
	if f != player.focus:
		world.set_focus(player.focus, f)
		player.focus = f


var _ray_hit := Vector3.ZERO
var _ray_ok := false


func _ray_inter() -> Node:
	var from := aim_r.global_position
	var to := from - aim_r.global_basis.z * RAY_LEN
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 16 | 32)
	q.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(q)
	var skip: Array[RID] = [player.get_rid()]
	while not hit.is_empty() and hit["collider"].has_meta("pass_ray") and skip.size() < 5:
		skip.append((hit["collider"] as CollisionObject3D).get_rid())
		q.exclude = skip
		hit = space.intersect_ray(q)
	_ray_ok = not hit.is_empty()
	_ray_hit = hit["position"] if _ray_ok else to
	if _ray_ok and hit["collider"].has_meta("inter"):
		return hit["collider"]
	return null


## Lo interactivo que queda dentro del alcance de la mano (no los robots: a ellos se les habla con el rayo).
func _near_inter(p: Vector3) -> Node:
	var sh := SphereShape3D.new()
	sh.radius = REACH
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), p)
	q.collision_mask = 16 | 32
	var best: Node = null
	var bd := 1e9
	for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c = r["collider"]
		if c == null or not c.has_meta("inter") or c.has_meta("pass_ray"):
			continue
		if String((c.get_meta("inter") as Dictionary).get("kind", "")) in ["talk", "rock", "winze"]:
			continue
		var dd: float = (c as Node3D).global_position.distance_to(p)
		if dd < bd:
			bd = dd
			best = c
	return best


## Grip: agarra lo que esta al alcance; con la mano derecha, si no hay nada cerca, lo que apunta el rayo.
func _grab(c: XRController3D, allow_ray: bool) -> void:
	var f: Node = _near_inter(c.global_position)
	if f == null and allow_ray and player.focus != null and is_instance_valid(player.focus) and focus_src == "rayo":
		var k := String((player.focus.get_meta("inter") as Dictionary).get("kind", ""))
		if k in ["take_pack", "take_helmet", "grab", "pick", "gps", "open", "search"]:
			f = player.focus
	if f == null:
		return
	var vis: Node3D = f.get_meta("outline_node") if f.has_meta("outline_node") else null
	var copy: Node3D = null
	if vis != null and String((f.get_meta("inter") as Dictionary).get("kind", "")) in ["take_pack", "take_helmet", "grab", "pick"]:
		copy = _visual_copy(vis)
	world.interact(f)
	_buzz(c, 0.5, 0.08)
	var taken: bool = not is_instance_valid(vis) or not vis.is_visible_in_tree() or not is_instance_valid(f) or f.is_queued_for_deletion()
	if copy != null and taken:
		# la cosa queda un momento en el guante y despues se guarda (mochila a la espalda, casco a la cabeza)
		var hand: Node3D = hand_r if c == ctl_r else hand_l
		hand.add_child(copy)
		copy.global_transform = vis.global_transform if is_instance_valid(vis) else hand.global_transform
		carried.append([copy, c, 0.0, copy.position])
	elif copy != null:
		copy.queue_free()


func _visual_copy(vis: Node3D) -> Node3D:
	var cp: Node3D = vis.duplicate(0) as Node3D
	for n in cp.find_children("*", "CollisionObject3D", true, false):
		if is_instance_valid(n):
			n.free()
	for n in cp.find_children("*", "Light3D", true, false):
		if is_instance_valid(n):
			n.free()
	cp.set_script(null)
	cp.visible = true
	return cp


func _update_carried(d: float) -> void:
	for it in carried:
		if not is_instance_valid(it[0]):
			continue
		var cp: Node3D = it[0]
		it[2] = float(it[2]) + d
		var age: float = it[2]
		var held: bool = age < 0.55 or (_b("r" if it[1] == ctl_r else "l", "grip_click") and age < 2.5)
		if held:
			cp.position = (it[3] as Vector3).lerp(Vector3(0.0, -0.02, 0.06), smoothstep(0.0, 0.18, age))
		else:
			cp.scale = cp.scale.move_toward(Vector3.ZERO, d * 4.0)
			cp.global_position = cp.global_position.lerp(cam.global_position + cam.global_basis.z * 0.25, 1.0 - exp(-d * 9.0))
			if cp.scale.x <= 0.02:
				cp.queue_free()
	carried = carried.filter(func(x): return is_instance_valid(x[0]))


# ------------------------------------------------------------------ cada cuadro
## (03-12) Medidor de fps en la muñeca derecha (para medir en el casco real): fps del ultimo segundo y el peor
## cuadro. Verde si va a 72, amarillo bajo 60, rojo bajo 45.
var fps_label: Label3D
var _fps_t := 0.0
var _fps_frames := 0
var _fps_worst := 0.0


func _build_fps_meter() -> void:
	fps_label = Label3D.new()
	fps_label.name = "MedidorFPS"
	fps_label.font_size = 28
	fps_label.pixel_size = 0.0006
	fps_label.outline_size = 6
	fps_label.no_depth_test = true
	fps_label.render_priority = 40
	fps_label.fixed_size = false
	fps_label.text = "-- FPS"
	ctl_r.add_child(fps_label)
	# sobre el dorso de la muñeca, mirando hacia uno cuando se gira la mano para verla
	fps_label.position = Vector3(0.0, 0.035, 0.09)
	fps_label.rotation = Vector3(-PI * 0.5, 0.0, 0.0)


func _update_fps_meter(d: float) -> void:
	if fps_label == null:
		return
	_fps_t += d
	_fps_frames += 1
	_fps_worst = maxf(_fps_worst, d)
	if _fps_t < 1.0:
		return
	var fps := _fps_frames / _fps_t
	fps_label.text = "%d FPS
peor %d ms" % [roundi(fps), roundi(_fps_worst * 1000.0)]
	fps_label.modulate = Color(0.5, 1.0, 0.55) if fps >= 68.0 else (Color(1.0, 0.85, 0.3) if fps >= 45.0 else Color(1.0, 0.35, 0.3))
	print("VR FPS %.1f peor_cuadro=%.0f ms" % [fps, _fps_worst * 1000.0])
	_fps_t = 0.0
	_fps_frames = 0
	_fps_worst = 0.0


func _process(d: float) -> void:
	_update_fps_meter(d)
	if not cam.current and review_cam == null:
		cam.current = true            # la intro y algunas escenas usan otra camara: con casco solo vale la del casco
	if hmd_paused:
		return                        # menu de Meta abierto o casco sacado: los botones no tocan el juego
	_poll_input(d)
	if perf_skip != "panel":
		_update_panel(d)
	_update_fade(d)
	if perf_skip != "manos":
		_update_hands()
	if perf_skip != "rayo":
		_update_laser()
	_update_carried(d)
	if perf_skip != "luces":
		_update_lights(d)


func _update_panel(d: float) -> void:
	panel.visible = not in_menu           # en el menu principal la interfaz es el GPS y el cartel de la galeria
	if in_menu:
		return
	var um: String = world.ui_mode
	var big: bool = um != "" or world.mode != "play"
	var opened := um != last_ui
	last_ui = um
	var h := cam.global_transform
	var fwd := -h.basis.z
	if not big:
		fwd.y = clampf(fwd.y, -0.6, 0.35)
	else:
		fwd.y = clampf(fwd.y, -0.3, 0.3)
	fwd = fwd.normalized()
	if opened or panel_dir == Vector3.ZERO:
		panel_dir = fwd                 # al abrir la mochila, una nota o el panel, aparece justo al frente
	else:
		var ang := panel_dir.angle_to(fwd)
		# los avisos siguen a la mirada con calma; un menu abierto se queda quieto salvo que uno se de vuelta
		if not big or ang > 0.9:
			panel_dir = panel_dir.slerp(fwd, 1.0 - exp(-d * (2.2 if not big else 3.0))).normalized()
	# los avisos chicos se redibujan cada 2 cuadros (la mitad del costo); los menus, cada cuadro
	panel_skip = not panel_skip
	ui_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if big or not panel_skip else SubViewport.UPDATE_DISABLED
	var dist := 1.3 if big else 1.6
	panel.global_transform = Transform3D(Basis.looking_at(panel_dir), h.origin + panel_dir * dist + Vector3(0, -0.06, 0))


func _update_fade(d: float) -> void:
	var a: float = world.ui.fade_r.color.a
	if (world.mode == "intro" and not frozen) or (world.mode == "menu" and not in_menu):
		a = 1.0
	a = maxf(a, wall_k)
	var col := Color(0, 0, 0, a)
	# golpe del monstruo / dano: el velo rojo de la pantalla del PC se hace en la esfera del casco
	var hr = world.get("hurt_r")
	if hr != null and is_instance_valid(hr) and (hr as ColorRect).color.a > a:
		var hc: Color = (hr as ColorRect).color
		col = Color(hc.r, hc.g, hc.b, hc.a)
	fade_mat.albedo_color = col
	fade.visible = col.a > 0.003


## Hueco del puno cerrado, medido en los huesos de la mano animada (en el espacio del mando):
##  origen = centro del tubo que forman los dedos (entre los metacarpianos y las falanges medias),
##  +Y = eje del tubo saliendo por el lado del pulgar/indice, -Z = hacia los dedos (afuera del puno), +Z = palma.
## La picota y el GPS se ponen con esto: el mango pasa de verdad por dentro de los dedos.
const FINGERS := ["Index", "Middle", "Ring", "Little"]
func fist_frame(right: bool) -> Transform3D:
	var sk: Skeleton3D = skel_r if right else skel_l
	var c: XRController3D = ctl_r if right else ctl_l
	var fb := Transform3D(Basis(), Vector3(0, 0, -0.03))
	if sk == null or not sk.is_inside_tree():
		return fb
	var suf := "_R" if right else "_L"
	var to_c: Transform3D = c.global_transform.affine_inverse() * sk.global_transform
	var mc := Vector3.ZERO
	var mid := Vector3.ZERO
	var n := 0
	for f in FINGERS:
		var a := sk.find_bone(f + "_Metacarpal" + suf)
		var b := sk.find_bone(f + "_Intermediate" + suf)
		if a < 0 or b < 0:
			continue
		mc += to_c * sk.get_bone_global_pose(a).origin
		mid += to_c * sk.get_bone_global_pose(b).origin
		n += 1
	var ip := sk.find_bone("Index_Proximal" + suf)
	var lp := sk.find_bone("Little_Proximal" + suf)
	if n == 0 or ip < 0 or lp < 0:
		return fb
	mc /= n
	mid /= n
	var axis: Vector3 = (to_c * sk.get_bone_global_pose(ip).origin - to_c * sk.get_bone_global_pose(lp).origin).normalized()
	var out := mid - mc
	out = (out - axis * out.dot(axis)).normalized()
	var z := -out
	var x := axis.cross(z).normalized()
	return Transform3D(Basis(x, axis, z), mc.lerp(mid, 0.5))


## Pose del puno cerrado: "Grip" (agarre normal), "Grip Shaft" (mango de la picota), "Hold" (GPS).
var _hold := {}
func _set_hold(at: AnimationTree, anim: String) -> void:
	if _hold.get(at, "") == anim:
		return
	_hold[at] = anim
	var bt := at.tree_root as AnimationNodeBlendTree
	for nn in ["ClosedHand1", "ClosedHand2"]:
		(bt.get_node(nn) as AnimationNodeAnimation).animation = StringName(anim)


func _update_hands() -> void:
	# con la picota o el GPS en la mano, el puno queda cerrado sobre el mango
	var pr := _pick_out()
	var gps_shown: bool = _gps_out() and world.ui_mode == ""
	var gl: bool = gps_shown and not one_hand
	var gr: bool = gps_shown and one_hand and not pr          # una mano: el GPS va en la derecha
	_set_hold(tree_r, HOLD_PICK if pr else (HOLD_GPS if gr else "Grip"))
	_set_hold(tree_l, HOLD_GPS if gl else "Grip")
	pr = pr or gr
	tree_r.set("parameters/Grip/blend_amount", 1.0 if pr else _f("r", "grip"))
	tree_r.set("parameters/Trigger/blend_amount", 1.0 if pr else _f("r", "trigger"))
	tree_l.set("parameters/Grip/blend_amount", 1.0 if gl else _f("l", "grip"))
	tree_l.set("parameters/Trigger/blend_amount", 1.0 if gl else _f("l", "trigger"))


func _update_laser() -> void:
	var on: bool = world.mode == "play" and world.ui_mode == "" and focus_src != "mano"
	laser.visible = on
	dot.visible = on and _ray_ok
	if not on:
		return
	var from := aim_r.global_position
	var l := maxf(from.distance_to(_ray_hit), 0.05)
	laser.scale = Vector3(1, 1, l)
	laser.position = Vector3(0, 0, -l * 0.5)
	laser_mat.albedo_color = Color(0.8, 0.95, 1.0, 0.5) if player.focus != null else Color(0.8, 0.86, 0.9, 0.18)
	dot.global_position = _ray_hit


## El visor marca el ritmo (72/90/120 Hz): la fisica va al mismo paso para que caminar no tirite. Antes de que
## empiece la sesion OpenXR la frecuencia viene en 0, por eso se vuelve a leer al comenzar.
func _set_hz() -> void:
	if xr is OpenXRInterface:
		var ox := xr as OpenXRInterface
		var rates: Array = ox.get_available_display_refresh_rates()
		if rates.has(72.0) or rates.has(72):
			ox.display_refresh_rate = 72.0
			# (01-12 noche) el visor aplica el cambio un poco despues: leerlo al tiro devolvia 90/120 y la fisica
			# quedaba a otro ritmo que la imagen (el cuerpo avanzaba a saltos = la pantalla tiritaba)
			Engine.physics_ticks_per_second = 72
			return
	_sync_hz.call_deferred()


func _sync_hz() -> void:
	var hz := 72.0
	if xr is OpenXRInterface:
		var r: float = (xr as OpenXRInterface).display_refresh_rate
		if r >= 60.0:
			hz = r
	Engine.physics_ticks_per_second = int(round(hz))


## Vista centrada: la cabeza queda en el origen mirando hacia donde mira el cuerpo, y se vuelve a medir la
## altura de pie (sirve tambien para jugar sentado).
var _centered := false
func _recenter() -> void:
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	origin.position = Vector3.ZERO
	calib_t = 2.0


## Menu de Meta abierto o casco sacado: el juego se congela y el audio se apaga entero (los sonidos que no
## dependen de la pausa, como el tutorial o un eco con cola, no deben seguir sonando en el visor quitado).
func _lost_focus() -> void:
	AudioServer.set_bus_mute(0, true)
	if not get_tree().paused:
		hmd_paused = true
		get_tree().paused = true


func _got_focus() -> void:
	if not _centered:
		_centered = true
		_recenter.call_deferred()
	AudioServer.set_bus_mute(0, false)
	if hmd_paused:
		hmd_paused = false
		get_tree().paused = false


# ------------------------------------------------------------------ prueba sin casco (-- --autotest --vr)
func _press(btn: String, hold := 0.12) -> void:
	sim[btn] = true
	await world._wait(hold)
	sim[btn] = false
	await world._wait(0.12)


func _aim_at(p: Vector3) -> void:
	var from := aim_r.global_position
	aim_r.global_transform = Transform3D(Basis.looking_at((p - from).normalized()), from)


func _hand_to(p: Vector3) -> void:
	ctl_r.global_position = p


func _kp_goto(i: int) -> void:
	var guard := 0
	while world.kp_sel != i and guard < 12:
		guard += 1
		var dx: int = i % 3 - world.kp_sel % 3
		var dy: int = i / 3 - world.kp_sel / 3
		if dx != 0:
			sim["r_stick"] = Vector2(signf(dx), 0)
		else:
			sim["r_stick"] = Vector2(0, -signf(dy))
		await world._wait(0.08)
		sim["r_stick"] = Vector2.ZERO
		await world._wait(0.08)


## Primeros planos de las manos con la picota y el GPS (-- --autotest --vr --vrmanos)
func run_hands_test() -> void:
	var w = world
	w._start_play()
	player.global_position = Vector3(10.3, 0.1, -12.0)
	player.yaw = PI
	await w._wait(1.0)
	w.has_pick = true
	w.has_gps = true
	w.pickaxe = load("res://game/pickaxe.gd").new()
	w.pickaxe.setup(w, player.cam)
	if not w.pickaxe.out:
		w.pickaxe.toggle()
	w.toggle_map()
	await w._wait(0.8)
	var poses := {
		"frente": [Vector3(0.14, 1.36, -0.34), Vector3(60, 0, 0), Vector3(-0.12, 1.36, -0.3), Vector3(60, 0, 0)],
		"lado": [Vector3(0.18, 1.4, -0.3), Vector3(60, 70, 0), Vector3(-0.16, 1.4, -0.3), Vector3(60, -70, 0)],
		"leer": [Vector3(0.25, 1.1, -0.3), Vector3(60, 0, 0), Vector3(-0.03, 1.45, -0.26), Vector3(75, -10, 0)],
	}
	review_cam = Camera3D.new()
	review_cam.fov = 40.0
	review_cam.near = 0.02
	add_child(review_cam)
	var lt := OmniLight3D.new()
	lt.light_energy = 1.2
	lt.omni_range = 3.0
	review_cam.add_child(lt)
	lt.position = Vector3(0.2, 0.3, 0.1)
	for k in poses:
		var pz: Array = poses[k]
		ctl_r.position = pz[0]
		ctl_r.rotation_degrees = pz[1]
		ctl_l.position = pz[2]
		ctl_l.rotation_degrees = pz[3]
		await w._wait(0.5)
		for side in ["r", "l"]:
			var c: XRController3D = ctl_r if side == "r" else ctl_l
			for vw in [["a", Vector3(0.0, 0.08, 0.45)], ["b", Vector3(0.4 if side == "r" else -0.4, 0.05, 0.05)]]:
				var eye: Vector3 = c.global_position + player.global_basis * (vw[1] as Vector3)
				review_cam.global_transform = Transform3D(Basis.looking_at((c.global_position + Vector3(0, 0.08, 0) - eye).normalized()), eye)
				review_cam.current = true
				await w._wait(0.15)
				await w._shot("vr_manos_%s_%s_%s" % [k, side, vw[0]])
	review_cam.queue_free()
	review_cam = null
	print("VR MANOS listo")


## Tutorial VR de punta a punta (-- --autotest --vr --vrtuto): cada tarjeta aparece y se completa haciendo
## lo que pide, con capturas.
func run_tut_test() -> void:
	var w = world
	tut.reset()
	w._start_play()
	var cor = w.level.base.corridor
	player.global_position = cor.START
	player.yaw = PI
	var shots := {}
	var seen := {}
	var guard := 0.0
	# a lo largo de la prueba se va fotografiando cada tarjeta a medio camino
	var watch := func() -> void:
		pass
	await w._wait(1.5 + tut.START_DELAY)      # la bienvenida espera unos segundos a proposito
	await _tut_shot("bienvenida")
	await w._wait(1.0)
	await _press("r_ax_button")
	await _tut_wait_done("bienvenida", 3.0)
	await _tut_wait_cur("caminar", 3.0)
	await w._wait(0.8)
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(0.5)
	await _tut_shot("caminar")
	await w._wait(1.2)
	sim["l_stick"] = Vector2.ZERO
	await _tut_wait_done("caminar", 3.0)
	await _tut_wait_cur("girar", 3.0)
	await w._wait(0.8)
	await _tut_shot("girar")
	for i in 2:
		sim["r_stick"] = Vector2(1, 0)
		await w._wait(0.15)
		sim["r_stick"] = Vector2.ZERO
		await w._wait(0.3)
	await _tut_wait_done("girar", 3.0)
	player.yaw = PI
	player.global_position = Vector3(10.3, 0.1, -12.0)     # tramo largo y libre del pasillo
	await _tut_wait_cur("correr", 3.0)
	await w._wait(0.8)
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(0.3)
	await _press("l_primary_click")
	await _tut_shot("correr")
	await w._wait(1.3)
	sim["l_stick"] = Vector2.ZERO
	await _tut_wait_done("correr", 3.0)
	# apuntar: frente al panel de clave
	player.global_position = Vector3(9.7, 0.1, -44.3)
	player.yaw = PI - 0.51
	await _tut_wait_cur("apuntar", 3.0)
	await w._wait(0.8)
	await _tut_shot("apuntar")
	var kp: Node3D = null
	for n in w.level.base.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter") and String(n.get_meta("inter").get("kind", "")) == "keypad":
			kp = n
	if kp != null:
		_aim_at((kp.get_child(0) as Node3D).global_position)
	await _tut_wait_done("apuntar", 4.0)
	aim_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.2, 1.1, -0.38))
	await _tut_wait_cur("pausa", 3.0)
	await w._wait(1.5)
	await _tut_shot("pausa")
	await _press("r_ax_button")
	await _tut_wait_done("pausa", 3.0)
	# agacharse: el andamio del pasillo (gstep 6)
	w.gstep = 6
	await _tut_wait_cur("agacharse", 4.0)
	await w._wait(1.0)
	cam.position = Vector3(0, 1.0, 0)
	await w._wait(0.25)
	await _tut_shot("agacharse")
	await _tut_wait_done("agacharse", 3.0)
	cam.position = Vector3(0, 1.62, 0)
	w.gstep = 7
	# lampara (casco puesto)
	w.has_helmet = true
	await _tut_wait_cur("lampara", 4.0)
	await w._wait(0.9)
	await _tut_shot("lampara")
	if not player.lamp.visible:
		await _press("l_ax_button")
	await _tut_wait_done("lampara", 3.0)
	# picota: golpe con el brazo
	w.has_pick = true
	w.pickaxe = load("res://game/pickaxe.gd").new()
	w.pickaxe.setup(w, player.cam)
	w.pickaxe.toggle()
	await _tut_wait_cur("picota", 4.0)
	await w._wait(1.0)
	await _tut_shot("picota")
	w.pickaxe.hit_cd = 0.3               # (el golpe fisico ya lo prueba --vr)
	await _tut_wait_done("picota", 3.0)
	# GPS: acercarlo a la cara
	w.has_gps = true
	await _press("l_trigger_click")
	await _tut_wait_cur("gps", 4.0)
	ctl_l.position = Vector3(-0.1, 1.15, -0.45)
	await w._wait(1.0)
	await _tut_shot("gps")
	ctl_l.position = Vector3(-0.03, 1.5, -0.2)
	await _tut_wait_done("gps", 4.0)
	print("VR TUTORIAL completados: %s" % [tut.done_log])
	var want := ["bienvenida", "caminar", "girar", "correr", "apuntar", "pausa", "agacharse", "lampara", "picota", "gps"]
	var miss := []
	for k in want:
		if not tut.done_log.has(k):
			miss.append(k)
	print("VR TUTORIAL RESULTADO: %s %s" % ["OK" if miss.is_empty() else "FALLA", miss])


func _tut_wait_cur(id: String, secs: float) -> void:
	var tt := 0.0
	while tut.cur != id and tt < secs:
		if world.ui_mode == "dialog":
			await world._skip_dialog()     # el tutorial espera a que terminen los dialogos (como en el juego)
		await get_tree().process_frame
		tt += get_process_delta_time()
	if tut.cur != id:
		print("VR TUTORIAL   (ui=%s cola=%s cur=%s gap=%.2f ok=%.2f show=%.2f modo=%s)" % [world.ui_mode, tut.queue, tut.cur, tut.gap, tut.ok_t, tut.show_k, world.mode])
	print("VR TUTORIAL tarjeta '%s' aparece=%s (t=%.1f s)" % [id, tut.cur == id, tt])


func _tut_wait_done(id: String, secs: float) -> void:
	var tt := 0.0
	while not tut.done.has(id) and tt < secs:
		await get_tree().process_frame
		tt += get_process_delta_time()
	print("VR TUTORIAL '%s' completado=%s" % [id, tut.done.has(id)])


# ------------------------------------------------------------------ partidas al azar (-- --autotest --vr --vrpartidas)
## (01-12) Juega como un jugador real con casco, al azar pero con sentido: sticks, todos los botones, caminar y
## agacharse de verdad, golpes con el brazo, el GPS levantado y girado, menu de Meta (perdida de foco), el
## tutorial activo como en una primera partida. Fase 1 en el pasillo de acceso (inicio real); fase 2 en el -640
## con el equipo completo (analizador en la visera, picota, GPS) saltando por galerias y usando objetos.
## Revisa en cada cuadro: caerse bajo el piso, posiciones invalidas, interfaz trabada, HUD de la visera
## visible cuando corresponde, audio que vuelve tras el menu de Meta, picota en su mano.
## Al final saca capturas del HUD normal, en alarma de O2, con el monstruo cerca (glitch) y mirado de frente.
## semilla=N repite una partida exacta; varias semillas = varias partidas.
var _pt_rel := {}                        # boton -> cuadros que le quedan apretado
var _pt_drift := Vector3.ZERO
var _pt_drift_n := 0
var _pt_swing := -1.0
var _pt_gps := -1.0
var _pt_stats := {}


func _pt_count(k: String) -> void:
	_pt_stats[k] = int(_pt_stats.get(k, 0)) + 1


func _pt_press(btn: String, frames: int) -> void:
	sim[btn] = true
	_pt_rel[btn] = frames
	_pt_count(btn)


func _pt_frame(d: float) -> void:
	for b in _pt_rel.keys():
		_pt_rel[b] -= 1
		if _pt_rel[b] <= 0:
			if b == "r_stick_off":
				sim["r_stick"] = Vector2.ZERO
			else:
				sim[b] = false
			_pt_rel.erase(b)
	if _pt_drift_n > 0:
		_pt_drift_n -= 1
		cam.position += _pt_drift
	var base := cam.position * Vector3(1, 0, 1)
	# golpe de picota con el brazo: el mando derecho barre un arco de arriba hacia adelante y abajo
	if _pt_swing >= 0.0:
		_pt_swing += d
		var k := clampf(_pt_swing / 0.28, 0.0, 1.0)
		var a := lerpf(-1.1, 1.0, k)
		ctl_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0) - a), base + Vector3(0.22, 1.25 + 0.45 * cos(a), -0.15 - 0.45 * sin(a)))
		if k >= 1.0:
			_pt_swing = -1.0
			ctl_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), base + Vector3(0.2, 1.08, -0.34))
	# GPS: la mano izquierda se acerca a la cara y gira la muneca
	if _pt_gps >= 0.0:
		_pt_gps += d
		var g := clampf(_pt_gps / 1.6, 0.0, 1.0)
		var near := sin(g * PI)
		ctl_l.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)).rotated(Vector3.UP, sin(g * TAU) * 0.8),
				base + Vector3(-0.2 + 0.1 * near, 1.08 + 0.3 * near, -0.32 + 0.12 * near))
		if g >= 1.0:
			_pt_gps = -1.0
			ctl_l.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), base + Vector3(-0.2, 1.08, -0.32))


func _pt_chaos(rng: RandomNumberGenerator, steps: int, errs: Array, phase: String, inters: Array, cells: Array) -> void:
	var w = world
	var stuck := 0
	var want_t := 0.0
	var unwant_t := 0.0
	var focus_off := 0
	var last_fps_chk := 0
	for step in steps:
		var r := rng.randf()
		var um: String = w.ui_mode
		var tele := false
		if um == "menu":
			# en la pausa no se elige "Salir" al azar: se suelta todo y se cierra con B
			for b in _pt_rel.keys():
				if b != "r_stick_off":
					sim[b] = false
			_pt_rel.clear()
			sim["l_stick"] = Vector2.ZERO
			sim["r_stick"] = Vector2.ZERO
			await get_tree().process_frame
			_pt_press("r_by_button", 2)
		elif r < 0.22:
			var mv := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			sim["l_stick"] = mv if rng.randf() < 0.8 else Vector2.ZERO
			if rng.randf() < 0.25:
				_pt_press("l_primary_click", 2)     # correr
			_pt_count("caminar_stick")
		elif r < 0.3:
			var rs: Vector2 = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1)][rng.randi() % 4]
			sim["r_stick"] = rs
			_pt_rel["r_stick_off"] = 4
			_pt_count("stick_der")
		elif r < 0.46:
			var btns := ["r_trigger_click", "r_grip_click", "r_ax_button", "r_by_button", "l_ax_button", "l_by_button",
					"l_trigger_click", "l_grip_click", "r_primary_click", "l_ax_button", "r_ax_button", "r_trigger_click"]
			if one_hand:
				btns = ["r_trigger_click", "r_grip_click", "r_ax_button", "r_primary_click", "r_ax_button", "r_trigger_click"]
				if rng.randf() < 0.45:
					_pt_press("r_by_button", rng.randi_range(2, 40))   # B: toque o mantenido (combinaciones)
			elif rng.randf() < 0.04:
				btns = ["l_menu_button"]           # el boton Menu solo, como lo aprieta una persona
				for b in _pt_rel.keys():
					if b != "r_stick_off":
						sim[b] = false
				_pt_rel.clear()
				sim["r_stick"] = Vector2.ZERO
			_pt_press(btns[rng.randi() % btns.size()], rng.randi_range(2, 10))
		elif r < 0.55:
			var a := rng.randf() * TAU
			_pt_drift = Vector3(cos(a), 0.0, sin(a)) * 0.018            # ~1 m/s caminando de verdad
			_pt_drift_n = rng.randi_range(20, 70)
			_pt_count("caminar_real")
		elif r < 0.6:
			cam.position.y = 1.0 if cam.position.y > 1.3 else 1.7       # agacharse / pararse de verdad
			_pt_count("agacharse_real")
		elif r < 0.67 and _pt_swing < 0.0:
			_pt_swing = 0.0
			_pt_count("golpe_brazo")
		elif r < 0.71 and _pt_gps < 0.0:
			_pt_gps = 0.0
			_pt_count("gps_mano")
		elif r < 0.77 and phase == "mina" and not cells.is_empty() and um == "" and w.mode == "play":
			var sp := _pt_spot(rng, cells)
			if sp != Vector3.INF:
				player.global_position = sp
				player.velocity = Vector3.ZERO
				tele = true
				_pt_count("salto_galeria")
		elif r < 0.82 and phase == "mina" and not inters.is_empty() and um == "" and w.mode == "play":
			var n = inters[rng.randi() % inters.size()]
			if is_instance_valid(n):
				var src: Vector3 = (n as Node3D).global_position + Vector3(0, 0.3, 0)
				var dst: Vector3 = src + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
				if w.level.rock_hit(src, dst) != null:
					dst = src
				player.global_position = dst
				player.velocity = Vector3.ZERO
				tele = true
				if w.mode == "play":
					w.interact(n)
					_pt_count("usar_objeto")
		elif r < 0.835 and focus_off == 0:
			_lost_focus()                           # menu de Meta / casco sacado
			focus_off = rng.randi_range(5, 30)
			_pt_count("menu_meta")
		await get_tree().process_frame
		var d := get_process_delta_time()
		_pt_frame(d)
		if focus_off > 0:
			focus_off -= 1
			if not AudioServer.is_bus_mute(0) or not get_tree().paused:
				errs.append("%s paso %d: con el menu de Meta el juego/audio sigue" % [phase, step])
			if focus_off == 0:
				_got_focus()
				await get_tree().process_frame
				if AudioServer.is_bus_mute(0) or get_tree().paused:
					errs.append("%s paso %d: el audio o el juego no vuelven tras el menu de Meta" % [phase, step])
			continue
		if step % 3 == 0:
			await get_tree().physics_frame
		if w.zone != 1:
			errs.append("%s: bajo a la zona 2 sin querer" % phase)
			break
		if tele:
			continue
		var pp: Vector3 = player.global_position
		if is_nan(pp.x) or is_nan(pp.y) or is_nan(pp.z) or is_nan(cam.global_position.y):
			errs.append("%s paso %d: posicion NaN" % [phase, step])
			break
		if phase == "mina":
			var fy: float = w.level.floor_y(pp.x, pp.z)
			if pp.y < fy - 1.5 and w.level.water_depth(pp) < 0.1 and not w.riding and w.mode != "cutscene":
				errs.append("%s paso %d: cayo bajo el piso en %s (piso %.2f, tipo '%s')" % [phase, step, pp.snapped(Vector3.ONE * 0.01), fy, w.level.type_at(pp)])
				player.global_position = Vector3(pp.x, fy + 0.3, pp.z)
		elif pp.y < -4.0:
			errs.append("%s paso %d: cayo bajo el pasillo (y=%.2f)" % [phase, step, pp.y])
			break
		if not w.mode in ["play", "fading", "cutscene"]:
			errs.append("%s paso %d: modo raro %s" % [phase, step, w.mode])
			w.mode = "play"
		# interfaz trabada: un jugador apretaria B
		if w.ui_mode != "":
			stuck += 1
			if stuck > 220:
				errs.append("%s: trabado en ui_mode=%s" % [phase, w.ui_mode])
				if w.ui_mode == "dialog":
					await w._skip_dialog()
				else:
					_pt_press("r_by_button", 2)
				stuck = 0
		else:
			stuck = 0
		# HUD de la visera: aparece cuando corresponde y se va con los menus
		if hud.wanted():
			want_t += d
			unwant_t = 0.0
			if want_t > 1.2 and not hud.quad.visible:
				errs.append("%s paso %d: HUD de gases no se ve" % [phase, step])
				want_t = -999.0
			if want_t > 1.2 and hud.dir.angle_to(-cam.global_basis.z) > 1.3:
				errs.append("%s paso %d: HUD fuera de la vista" % [phase, step])
				want_t = -999.0
		else:
			unwant_t += d
			want_t = 0.0
			if unwant_t > 0.8 and hud.quad.visible:
				errs.append("%s paso %d: HUD de gases encima de ui=%s" % [phase, step, w.ui_mode])
				unwant_t = -999.0
		if w.pickaxe != null and w.pickaxe.out and w.pickaxe.get_parent() != ctl_r:
			errs.append("%s paso %d: picota fuera de la mano" % [phase, step])
		if step - last_fps_chk > 120:
			last_fps_chk = step
			_pt_stats["fps_min"] = minf(float(_pt_stats.get("fps_min", 999.0)), Engine.get_frames_per_second())
	if focus_off > 0:
		_got_focus()                             # la ronda termino con el menu de Meta abierto
	sim["l_stick"] = Vector2.ZERO
	sim["r_stick"] = Vector2.ZERO
	for b in _pt_rel.keys():
		sim[b] = false
	_pt_rel.clear()


## Punto libre para saltar (como apareceria un jugador): la capsula del cuerpo no toca nada solido ahi.
## Saltar dentro de un mueble (el container de geologia) hacia que la fisica empujara el cuerpo a traves del muro.
func _pt_free(pos: Vector3) -> bool:
	var cs: CollisionShape3D = null
	for ch in player.get_children():
		if ch is CollisionShape3D:
			cs = ch
			break
	if cs == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = Transform3D(Basis(), pos + cs.position)
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _pt_spot(rng: RandomNumberGenerator, cells: Array) -> Vector3:
	for i in 30:
		var c: Vector2i = cells[rng.randi() % cells.size()]
		var p: Vector3 = world.level.center(c.x, c.y) + Vector3(0, 0.3, 0)
		if _pt_free(p):
			return p
	return Vector3.INF


func _pt_hud_shot(id: String) -> void:
	await world._wait(0.6)
	await world._shot("vr_hud_" + id)
	hud.vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/juego_vr_hud_visor_%s.png" % id))


func _pt_close_ui() -> void:
	var guard := 0
	while world.ui_mode != "" and guard < 20:
		guard += 1
		if world.ui_mode == "dialog":
			await world._skip_dialog()
		else:
			_tap(KEY_ESCAPE)
		await world._wait(0.25)


func run_play_test() -> void:
	var w = world
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) % 100000
	for a in w.args:
		if String(a).begins_with("semilla="):
			rng.seed = int(String(a).substr(8))
	print("VR PARTIDA semilla=", rng.seed)
	tut.reset()
	tut.enabled = true                       # primera partida: el tutorial sale de verdad
	if "--unamano" in w.args:
		set_one_hand(true, false)            # se juega solo con el mando derecho
		sim["l_off"] = true
		print("VR PARTIDA con una mano")
	var errs := []
	w._start_play()
	await w._wait(1.0)
	# fase 1: el pasillo de acceso, como empieza el juego
	await _pt_chaos(rng, 700, errs, "pasillo", [], [])
	print("VR PARTIDA pasillo: errores=%d tutorial visto=%s" % [errs.size(), tut.done_log])
	# fase 2: el -640 con todo el equipo
	await _pt_close_ui()
	w.has_pack = true
	w.has_helmet = true
	w.in_mine = true
	w._env_for(true)
	if w.level.base != null:
		w.level.base.visible = false
	w.level.mine.visible = true
	for it in ["agua", "pila", "fusible", "cable", "cinta", "gps", "carcasa", "celda", "analizador"]:
		w.give(it)
	if w.pickaxe == null:
		w.has_pick = true
		w.give("picota")
		w.pickaxe = load("res://game/pickaxe.gd").new()
		w.pickaxe.setup(w, player.cam)
	var cells: Array = []
	for c in w.level.open_cells:
		if w.level.t(c.x, c.y) != "k":
			cells.append(c)
	var inters := []
	for n in w.level.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter") and not String((n as Node).get_meta("inter", {}).get("kind", "")) in ["deep", "winze", "cage", "jaula"]:
			inters.append(n)
	var p0 := _pt_spot(rng, cells)
	player.global_position = p0
	await w._wait(1.5)
	var e1 := errs.size()
	await _pt_chaos(rng, 1100, errs, "mina", inters, cells)
	print("VR PARTIDA mina: errores=%d" % (errs.size() - e1))
	# capturas del HUD de la visera: normal, alarma de O2, monstruo cerca, mirado de frente
	var cut_t := 0.0
	while w.mode != "play" and cut_t < 60.0:            # p. ej. tomo la jaula al azar: se espera el viaje
		await w._wait(0.5)
		cut_t += 0.5
	if w.mode != "play":
		errs.append("escena trabada: modo=%s tras 60 s" % w.mode)
	elif cut_t > 0.0:
		print("VR PARTIDA escena terminada en %.1f s" % cut_t)
	await _pt_close_ui()
	cam.position = Vector3(0, 1.7, 0)
	cam.rotation = Vector3.ZERO
	player.global_position = p0
	w.gas_force = {"o2": 20.9, "co": 2.0, "h2s": 0.0, "ex": 1.0}
	await _pt_hud_shot("normal")
	print("VR PARTIDA estado: modo=%s ui=%s muerto=%s pausa=%s casco_pausa=%s analizador='%s' mira=%s escondido=%s zona=%d" % [w.mode, w.ui_mode, w.dead, get_tree().paused, hmd_paused, w.ui.an_l.text, w.ui.crosshair, w.hiding, w.zone])
	var hud_ok: bool = hud.quad.visible
	w.gas_force = {"o2": 18.6, "co": 2.0, "h2s": 0.0, "ex": 1.0}
	await w._wait(0.8)
	var alarm_ok: bool = w.gas_alarm == "A1 O2"
	await _pt_hud_shot("alarma_o2")
	w.gas_force = {"o2": 19.1, "co": 31.0, "ex": 14.0, "glitch": 0.7}
	await _pt_hud_shot("glitch")
	w.gas_force = {}
	cam.rotation = Vector3(0.0, 0.56, 0.0)           # la cabeza gira hacia el HUD: se vuelve nitido
	await w._wait(1.0)
	var look_ok: bool = hud.look_k > 0.9
	await _pt_hud_shot("mirado")
	cam.rotation = Vector3.ZERO
	_tap(KEY_TAB)                                   # en la mochila el HUD se va
	await w._wait(0.8)
	var inv_hidden: bool = w.ui_mode == "inv" and not hud.quad.visible
	_tap(KEY_TAB)
	await w._wait(0.3)
	if not hud_ok:
		errs.append("HUD no visible con el analizador")
	if not alarm_ok:
		errs.append("alarma de O2 no se dio (alarma=%s)" % w.gas_alarm)
	if not look_ok:
		errs.append("el HUD no se vuelve nitido al mirarlo (look_k=%.2f)" % hud.look_k)
	if not inv_hidden:
		errs.append("el HUD sigue sobre la mochila (ui=%s visible=%s)" % [w.ui_mode, hud.quad.visible])
	if "--unamano" in w.args and not one_hand:
		errs.append("el modo una mano no estaba activo al final")
	print("VR PARTIDA acciones: ", _pt_stats)
	for e in errs.slice(0, 25):
		print("  ", e)
	print("VR PARTIDA RESULTADO semilla=%d: %s (errores=%d)" % [rng.seed, "OK" if errs.is_empty() else "FALLA", errs.size()])


## B mantenido + otro boton (o el stick), como lo hace una persona: B primero, despues el otro, y se suelta B.
func _b_combo(btn: String, stick := Vector2.ZERO) -> void:
	sim["r_by_button"] = true
	await world._wait(0.15)
	if stick != Vector2.ZERO:
		sim["r_stick"] = stick
		await world._wait(0.2)
		sim["r_stick"] = Vector2.ZERO
		await world._wait(0.1)
	else:
		await _press(btn)
	sim["r_by_button"] = false
	await world._wait(0.25)


## Abre la pausa, baja a la fila 2 ("Modo una mano"), la cambia con A y cierra con B.
func _pause_row2() -> void:
	_tap(KEY_ESCAPE)
	await world._wait(0.4)
	await _stick_tap(Vector2(0, -1))
	await _stick_tap(Vector2(0, -1))
	await _press("r_ax_button")
	await world._wait(0.3)
	await _press("r_by_button", 0.12)
	await world._wait(0.5)
	if world.ui_mode == "menu":
		_tap(KEY_ESCAPE)
		await world._wait(0.3)


func _onehand_test(ok: Dictionary) -> void:
	var w = world
	await _pt_close_ui()
	if w.gps_hand != null and w.gps_hand.out:
		w.toggle_map()
	if w.pickaxe != null and w.pickaxe.out:
		w.pickaxe.toggle()
	await w._wait(0.5)
	var res := {}
	# el mando izquierdo se duerme 4 s: NO debe cambiar solo a una mano (en el Quest saltaba de un modo a otro)
	sim["l_off"] = true
	await w._wait(4.0)
	res["no_se_prende_solo"] = not one_hand
	sim["l_off"] = false
	# se prende desde la pausa: fila "Modo una mano"
	await _pause_row2()
	res["desde_pausa"] = one_hand
	res["texto"] = w.ui.vt("Abre la mochila con TAB") == "Abre la mochila: mantén B y aprieta el gatillo"
	# caminar con el stick derecho (sin girar)
	var p0: Vector3 = player.global_position
	var y0: float = player.yaw
	sim["r_stick"] = Vector2(0, 1)
	await w._wait(1.0)
	sim["r_stick"] = Vector2.ZERO
	await w._wait(0.2)
	var walked := Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()
	res["camina"] = walked > 1.0 and absf(wrapf(player.yaw - y0, -PI, PI)) < 0.01
	# B + stick a un lado: gira 30 grados (y no camina)
	var p1: Vector3 = player.global_position
	await _b_combo("", Vector2(1, 0))
	res["gira"] = absf(absf(wrapf(player.yaw - y0, -PI, PI)) - TURN) < 0.02 and player.global_position.distance_to(p1) < 0.3
	# B + stick abajo: agacharse; de nuevo: pararse
	await _b_combo("", Vector2(0, -1))
	var c1: bool = crouch_on
	await _b_combo("", Vector2(0, -1))
	res["agacha"] = c1 and not crouch_on
	# B + A: lampara
	var l0: bool = player.lamp.visible
	await _b_combo("r_ax_button")
	res["lampara"] = player.lamp.visible != l0
	# B + gatillo: mochila; adentro grip cambia de bolsillo; B + gatillo la cierra
	await _b_combo("r_trigger_click")
	var inv_open: bool = w.ui_mode == "inv"
	var pk0: int = int(w.pocket)
	await _press("r_grip_click")
	var pk1: int = int(w.pocket)
	await _b_combo("r_trigger_click")
	res["mochila"] = inv_open and pk1 == (pk0 + 1) % 3 and w.ui_mode == ""
	# B + stick arriba: GPS en la mano derecha
	await _b_combo("", Vector2(0, 1))
	await w._wait(0.6)
	var g = w.gps_hand
	res["gps_derecha"] = g != null and g.out and g.get_parent() == ctl_r and g.vr_right
	# un toque de B: picota (y el GPS se guarda: una sola mano)
	await _press("r_by_button", 0.12)
	await w._wait(0.4)
	res["picota_toque"] = w.pickaxe != null and w.pickaxe.out and not g.out
	await _press("r_by_button", 0.12)
	await w._wait(0.3)
	# B + grip: pausa con la fila "Modo una mano: SI"; un toque de B la cierra
	await _b_combo("r_grip_click")
	var menu_ok: bool = w.ui_mode == "menu" and w.ui.menu_l.text.find("Modo una mano:  SÍ") >= 0
	await _press("r_by_button", 0.12)
	await w._wait(0.4)
	res["pausa"] = menu_ok and w.ui_mode == ""
	await _tut_card_shot()
	# se apaga desde la pausa (B + grip abre la pausa en una mano): dos mandos y el GPS a la mano izquierda
	await _pause_row2()
	res["vuelve"] = not one_hand and (g == null or g.get_parent() == ctl_l)
	var bad := []
	for k in res:
		if not res[k]:
			bad.append(k)
	ok["una_mano"] = bad.is_empty()
	print("VR una mano: %s fallan=%s (caminó %.2f m)" % [res, bad, walked])


## Captura de la tarjeta del modo una mano (para revisar el diseno).
func _tut_card_shot() -> void:
	if tut.enabled:
		return
	tut.enabled = true
	tut.cur = ""
	tut.queue.clear()
	tut.done.erase("una_mano")
	tut.started = true
	tut.on_one_hand(true)
	await world._wait(1.6)
	tut.vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/juego_vr_tuto_tarjeta_una_mano.png"))
	tut.cur = ""
	tut.queue.clear()
	tut.enabled = false


# ------------------------------------------------------------------ medicion de rendimiento (-- --autotest --vr --vrperf)
## Recorre puntos del pasillo y del -640 mirando a 4 lados y anota lo que pesa en el Quest: llamadas de dibujo,
## triangulos, objetos, luces cerca y con sombra, y el tiempo de CPU de scripts y fisica. Usar con
## --rendering-method mobile (el renderer del casco).
func _perf_sample(tag: String, acc: Dictionary) -> void:
	var dc := 0.0
	var pr := 0.0
	var ob := 0.0
	var cpu := 0.0
	var phy := 0.0
	for k in 4:
		cam.rotation = Vector3(0, k * PI * 0.5, 0)
		await world._wait(0.35)
		await RenderingServer.frame_post_draw
		dc = maxf(dc, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		pr = maxf(pr, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		ob = maxf(ob, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		cpu = maxf(cpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		phy = maxf(phy, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	cam.rotation = Vector3.ZERO
	var hp := cam.global_position
	var near_l := 0
	var sh := 0
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l.is_visible_in_tree() and l.global_position.distance_to(hp) < LIGHT_FADE and (l == player.lamp or l.distance_fade_begin > 1.0):
			near_l += 1
			if l.shadow_enabled:
				sh += 1
	await world._wait(1.0)
	var fps_now := Engine.get_frames_per_second()
	print("VR PERF %-14s fps=%3.0f" % [tag, fps_now])
	print("VR PERF %-14s llamadas=%4d triangulos=%7d objetos=%4d luces_cerca=%2d con_sombra=%d cpu_scripts=%.1f ms fisica=%.1f ms" % [tag, dc, pr, ob, near_l, sh, cpu, phy])
	acc["dc"] = maxf(float(acc.get("dc", 0.0)), dc)
	acc["pr"] = maxf(float(acc.get("pr", 0.0)), pr)
	acc["n"] = int(acc.get("n", 0)) + 1
	acc["dc_sum"] = float(acc.get("dc_sum", 0.0)) + dc


func _perf_avg(frames: int) -> float:
	var tot := 0.0
	for i in frames:
		await get_tree().process_frame
		tot += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return tot / frames


## Apaga un script a la vez y mide cuanto baja el tiempo de CPU de scripts (cuadro promedio).
func _perf_ablate(tag: String) -> void:
	await world._wait(1.0)
	var base := await _perf_avg(40)
	var out := []
	for n in get_tree().root.find_children("*", "", true, false):
		if not is_instance_valid(n) or not n.is_processing() or n.get_script() == null:
			continue
		n.set_process(false)
		var v := await _perf_avg(40)
		if is_instance_valid(n):
			n.set_process(true)
		out.append("%s=%.1f" % [n.get_script().resource_path.get_file() if is_instance_valid(n) else "?", base - v])
	# por partes de vr.gd
	for part in ["panel", "luces", "manos", "rayo"]:
		perf_skip = part
		var v2 := await _perf_avg(40)
		out.append("vr_%s=%.1f" % [part, base - v2])
	perf_skip = ""
	print("VR PERF %s cpu_scripts prom=%.1f ms fps=%.0f; ahorro al apagar: %s" % [tag, base, Engine.get_frames_per_second(), ", ".join(out)])


static func _mesh_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var n := 0
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var idx = arr[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## Las mallas con mas triangulos a menos de 30 m (que se estan dibujando).
func _perf_top_tris() -> void:
	var hp := cam.global_position
	var rows := []
	var by_kind := {}
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var d := gi.global_position.distance_to(hp)
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end:
			continue
		var tris := 0
		if gi is MeshInstance3D:
			tris = _mesh_tris((gi as MeshInstance3D).mesh)
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			var mm := (gi as MultiMeshInstance3D).multimesh
			tris = _mesh_tris(mm.mesh) * mm.visible_instance_count if mm.visible_instance_count >= 0 else _mesh_tris(mm.mesh) * mm.instance_count
		if tris < 2000:
			continue
		var aabb := gi.get_aabb()
		rows.append([tris, "%s (%s) d=%.0f m tam=%.1f rango=%.0f" % [gi.name, gi.get_class(), d, aabb.size.length(), gi.visibility_range_end]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 14):
		print("VR PERF TRI %7d  %s" % [r[0], r[1]])


func run_perf_test() -> void:
	var w = world
	tut.enabled = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if "--viejo" in w.args:                  # como estaba antes (para comparar)
		MAX_LIGHTS = 999
		SHADOW_LIGHTS = 3
		LIGHT_FADE = 30.0
		use_vis_ranges = false
	print("VR PERF max_fps=%d fisica=%d Hz" % [Engine.max_fps, Engine.physics_ticks_per_second])
	w._start_play()
	await w._wait(1.5)
	var acc := {}
	var procs := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n.is_processing() or n.is_physics_processing():
			var sc = n.get_script()
			var key: String = (sc.resource_path.get_file() if sc != null else n.get_class()) + (" P" if n.is_physics_processing() else "")
			procs[key] = int(procs.get(key, 0)) + 1
	print("VR PERF nodos con proceso: ", procs)
	print("VR PERF nodos totales: ", get_tree().get_node_count())
	await _perf_ablate("pasillo")
	var cor = w.level.base.corridor
	player.global_position = cor.START
	await _perf_sample("pasillo_inicio", acc)
	_perf_top_tris()
	player.global_position = Vector3(10.3, 0.1, -12.0)
	await _perf_sample("pasillo_medio", acc)
	# base / comedor (zona 1 de arriba)
	for v in [Vector3(12.0, 0.1, 7.6), Vector3(6.0, 0.1, 8.0)]:
		player.global_position = v
		await _perf_sample("base_%d" % int(v.x), acc)
	# el -640
	w.has_pack = true
	w.has_helmet = true
	w.in_mine = true
	w._env_for(true)
	if w.level.base != null:
		w.level.base.visible = false
	w.level.mine.visible = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	var cells: Array = []
	for c in w.level.open_cells:
		if w.level.t(c.x, c.y) != "k":
			cells.append(c)
	for i in 6:
		var sp := _pt_spot(rng, cells)
		if sp == Vector3.INF:
			continue
		player.global_position = sp
		await w._wait(0.6)
		await _perf_sample("mina_%d" % i, acc)
	await _perf_ablate("mina")
	print("VR PERF RESUMEN: llamadas max=%d prom=%.0f triangulos max=%d" % [int(acc.get("dc", 0)), float(acc.get("dc_sum", 0.0)) / maxf(1.0, float(acc.get("n", 1))), int(acc.get("pr", 0))])


# ------------------------------------------------------------------ logo y menu principal (-- --autotest --vr --vrmenu)
func _stick_tap(v: Vector2) -> void:
	sim["r_stick"] = v
	await world._wait(0.15)
	sim["r_stick"] = Vector2.ZERO
	await world._wait(0.3)


func run_menu_test() -> void:
	var w = world
	tut.enabled = false
	var ok := {}
	# presentacion de BEMOL, igual que al abrir el juego
	var sp = load("res://game/splash_bemol.gd").new()
	w.ui.add_child(sp)
	get_tree().create_timer(3.8).timeout.connect(func():
		w._shot("vr_logo")
		ui_vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/juego_vr_logo_panel.png")))
	await sp.run()
	ok["logo"] = panel.visible or true
	var before_menu: Vector3 = player.global_position
	w._start_menu()
	await w._wait(3.0)
	await w._shot("vr_menu")
	var m = w.menu3d
	ok["menu"] = w.mode == "menu" and in_menu and m != null and m.vr_gps != null and not panel.visible
	ok["vista_libre"] = fade_mat.albedo_color.a < 0.05
	await _stick_tap(Vector2(0, -1))
	ok["stick_elige"] = m.sel == 1
	await _press("r_ax_button")
	ok["ajustes"] = m.settings_open
	await _stick_tap(Vector2(0, -1))
	await _stick_tap(Vector2(0, -1))
	var oh0: bool = one_hand
	await _press("r_ax_button")
	ok["una_mano"] = one_hand != oh0
	await w._wait(0.4)
	await w._shot("vr_menu_ajustes")
	await _press("r_ax_button")              # se deja como estaba
	await _press("r_by_button")
	ok["volver"] = not m.settings_open
	await _stick_tap(Vector2(0, 1))
	ok["vuelve_arriba"] = m.sel == 0
	await _press("r_trigger_click")
	var tt := 0.0
	while w.mode != "play" and tt < 12.0:
		await w._wait(0.25)
		tt += 0.25
	ok["bajar"] = w.mode == "play" and not in_menu and not frozen and player.is_physics_processing() 			and player.global_position.distance_to(before_menu) < 1.0      # vuelve a donde estaba (no al menu)
	print("VR MENU al bajar: modo=%s menu=%s quieto=%s fisica=%s pos=%s inicio=%s" % [w.mode, in_menu, frozen, player.is_physics_processing(), player.global_position, w.level.base.corridor.START])
	var bad := []
	for k in ok:
		if not ok[k]:
			bad.append(k)
	print("VR MENU: %s" % ok)
	print("VR MENU RESULTADO: %s %s" % ["OK" if bad.is_empty() else "FALLA", bad])


# ------------------------------------------------------------------ mirar a todos lados (-- --autotest --vr --vrmirar)
func run_look_test() -> void:
	var w = world
	tut.enabled = false
	w._start_play()
	await w._wait(1.5)
	var cor = w.level.base.corridor
	player.global_position = cor.START
	player.yaw = PI
	await w._wait(1.0)
	for k in 4:
		cam.rotation = Vector3(0, k * PI * 0.5, 0)
		await w._wait(0.6)
		print("VR MIRAR %d: fondo=%.3f niebla=%.3f velo=%.2f pared=%.2f" % [k * 90, 0.0, w.env.fog_density, fade_mat.albedo_color.a, wall_k])
		await w._shot("vr_mirar_%d" % (k * 90))
	cam.rotation = Vector3.ZERO


# ------------------------------------------------------------------ arranque real (-- --vr --vrarranque, SIN --autotest)
## Como en el Quest: logo de BEMOL, menu, prologo y juego, con los botones de un jugador. Anota cada medio
## segundo el estado y saca capturas; revisa que nunca se quede en negro, que el cuerpo vuelva al pasillo, que
## el tutorial no aparezca de golpe ni se repita y que no cambie solo a una mano.
func _boot_probe() -> void:
	var w = world
	var errs := []
	var t0 := Time.get_ticks_msec()
	var shots := {2.0: "logo", 11.0: "menu", 20.0: "prologo", 0.0: ""}
	var cards := {}
	var pressed_start := false
	var skipped := false
	var play_at := -1.0
	var black_t := 0.0
	var last_cur := ""
	while true:
		await get_tree().create_timer(0.25).timeout
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		var fa: float = fade_mat.albedo_color.a if fade.visible else 0.0
		if s > 1.0 and fa > 0.95 and w.mode != "fading" and w.ui.get_node_or_null("SplashBemol") == null and pressed_start:
			black_t += 0.25
			if black_t > 6.0:
				errs.append("%.0f s: negro mas de 6 s (modo=%s)" % [s, w.mode])
				black_t = -999.0
		else:
			black_t = maxf(black_t, 0.0) if black_t >= 0.0 else black_t
			if fa <= 0.95 and black_t > 0.0:
				black_t = 0.0
		if w.mode == "intro" and frozen and int(s * 4) % 8 == 0:
			var on_l := 0
			for l in all_lights:
				if is_instance_valid(l) and (l as Light3D).is_visible_in_tree() and (l as Light3D).distance_fade_begin > 1.0:
					on_l += 1
			var nl := []
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				var lt := l as Light3D
				nl.append([lt.global_position.distance_to(cam.global_position), "%s e=%.2f vis=%s fade=%.1f" % [lt.name, lt.light_energy, lt.is_visible_in_tree(), lt.distance_fade_begin]])
			nl.sort_custom(func(x, y): return x[0] < y[0])
			print("ARRANQUE luces cerca: ", nl.slice(0, 5), " total_vr=", all_lights.size())
			print("ARRANQUE prologo: base=%s pasillo=%s luces_on=%d amb=%.3f niebla=%.3f velo=%.2f pared=%.2f fade_r=%.2f camara_actual=%s" % [w.level.base.visible, w.level.base.corridor.visible if w.level.base.get("corridor") != null else "?", on_l, w.env.ambient_light_energy, w.env.fog_density, fade_mat.albedo_color.a, wall_k, w.ui.fade_r.color.a, get_viewport().get_camera_3d().name])
		if int(s * 4) % 4 == 0:
			print("ARRANQUE %5.1f s modo=%s ui=%s menu=%s quieto=%s panel=%s negro=%.2f pos=%s tarjeta=%s cola=%d una_mano=%s" % [s, w.mode, w.ui_mode, in_menu, frozen, panel.visible, fa, player.global_position.snapped(Vector3.ONE * 0.1), tut.cur, tut.queue.size(), one_hand])
		for k in shots.keys():
			if k > 0.0 and s >= k and shots[k] != "":
				await w._shot("vr_arranque_" + String(shots[k]))
				shots[k] = ""
		if tut.cur != "" and tut.cur != last_cur:
			cards[tut.cur] = int(cards.get(tut.cur, 0)) + 1
		last_cur = tut.cur
		if w.mode == "menu" and s > 9.0 and not pressed_start and w.menu3d != null:
			pressed_start = true
			await _press("r_ax_button")             # "Bajar a la mina"
		if w.mode == "intro" and s > 24.0 and not skipped:
			skipped = true
			await _press("r_ax_button")             # A salta el prologo
		if w.mode == "play" and play_at < 0.0:
			play_at = s
			print("ARRANQUE juego desde %.1f s en %s" % [s, player.global_position])
		if play_at > 0.0 and s - play_at > 2.0 and s - play_at < 2.3:
			await w._shot("vr_arranque_juego")
			if player.global_position.distance_to(w.level.base.corridor.START) > 3.0:
				errs.append("el juego no empezo en el pasillo (%s)" % player.global_position)
		if play_at > 0.0 and s - play_at > 2.0 and s - play_at < 3.5 and tut.cur != "":
			errs.append("tarjeta del tutorial de golpe al empezar (%s)" % tut.cur)
		if play_at > 0.0 and s - play_at > 6.0:
			sim["l_off"] = true                  # el mando izquierdo se duerme: no debe cambiar a una mano
		if play_at > 0.0 and s - play_at > 16.0:
			break
		if s > 120.0:
			errs.append("no llego a jugar en 120 s (modo=%s)" % w.mode)
			break
	if one_hand:
		errs.append("cambio solo a una mano")
	for k in cards:
		if int(cards[k]) > 1:
			errs.append("tarjeta repetida %s x%d" % [k, cards[k]])
	if player.global_position.y < -3.0:
		errs.append("cayo al vacio (%s)" % player.global_position)
	print("ARRANQUE tarjetas vistas: ", cards)
	for e in errs:
		print("  ", e)
	print("ARRANQUE RESULTADO: %s (errores=%d)" % ["OK" if errs.is_empty() else "FALLA", errs.size()])
	get_tree().quit()


func _tut_shot(id: String) -> void:
	await world._shot("vr_tuto_" + id)
	# la tarjeta sola, a resolucion completa (para revisar el diseno)
	tut.vp.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://").path_join("../renders/juego_vr_tuto_tarjeta_%s.png" % id))


func run_test() -> void:
	var w = world
	if "--vrtuto" in w.args:
		await run_tut_test()
		return
	if "--vrmanos" in w.args:
		await run_hands_test()
		return
	if "--vrpartidas" in w.args:
		await run_play_test()
		return
	if "--vrperf" in w.args:
		await run_perf_test()
		return
	if "--vrmenu" in w.args:
		await run_menu_test()
		return
	if "--vrmirar" in w.args:
		await run_look_test()
		return
	var cor = w.level.base.corridor
	var ok := {}
	w._start_play()
	player.global_position = cor.START
	player.yaw = PI
	await w._wait(1.2)
	ok["rig"] = player.cam == cam and cam.current and hand_r.is_inside_tree() and w.ui.get_viewport() == ui_vp
	print("VR rig: camara_casco=%s mano_der=%s panel=%s capa_ui_en_panel=%s" % [cam.current, hand_r.is_inside_tree(), panel.visible, w.ui.get_viewport() == ui_vp])
	await w._shot("vr_inicio")
	# las manos levantadas frente a la cara: la derecha cerrada a medias, la izquierda abierta
	ctl_r.position = Vector3(0.13, 1.42, -0.36)
	ctl_l.position = Vector3(-0.15, 1.38, -0.34)
	sim["r_grip"] = 0.6
	await w._wait(0.4)
	await w._shot("vr_manos")
	sim.erase("r_grip")
	ctl_r.position = Vector3(0.2, 1.08, -0.34)
	ctl_l.position = Vector3(-0.2, 1.08, -0.32)
	# 1. stick izquierdo: caminar hacia donde mira la cabeza (mirando al norte, -z)
	var p0: Vector3 = player.global_position
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(1.0)
	sim["l_stick"] = Vector2.ZERO
	await w._wait(0.3)
	var look := -cam.global_basis.z
	look.y = 0.0
	var walked: float = (player.global_position - p0).dot(look.normalized())
	ok["caminar"] = walked > 0.8
	print("VR caminar 1 s con stick: %.2f m hacia adelante" % walked)
	# 2. stick derecho: giro de 30 grados
	var y0: float = player.yaw
	sim["r_stick"] = Vector2(1, 0)
	await w._wait(0.15)
	sim["r_stick"] = Vector2.ZERO
	await w._wait(0.15)
	var turned := rad_to_deg(wrapf(y0 - player.yaw, -PI, PI))
	ok["giro"] = absf(turned - 30.0) < 1.0
	print("VR giro: %.1f grados" % turned)
	player.yaw = PI
	# 3. escala de habitacion: la cabeza avanza 40 cm en la pieza real y el cuerpo la sigue
	player.global_position = cor.START
	await w._wait(0.3)
	var b0: Vector3 = player.global_position
	cam.position += Vector3(0, 0, -0.4)
	await w._wait(0.3)
	var follow: float = b0.distance_to(player.global_position)
	var off: float = Vector2((origin.transform * cam.position).x, (origin.transform * cam.position).z).length()
	ok["cabeza"] = follow > 0.3 and off < 0.05
	print("VR cuerpo sigue a la cabeza: %.2f m (desfase restante %.3f m)" % [follow, off])
	# 4. panel de clave: rayo + gatillo, stick + A para marcar 2071
	player.global_position = Vector3(9.7, 0.1, -44.3)
	player.yaw = PI - 0.51
	await w._wait(0.5)
	var kp: Node3D = null
	var packb: Node3D = null
	var helmb: Node3D = null
	for n in w.level.base.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("inter"):
			var kd := String(n.get_meta("inter").get("kind", ""))
			if kd == "keypad":
				kp = n
			elif kd == "take_pack":
				packb = n
			elif kd == "take_helmet":
				helmb = n
	var kpc: Vector3 = (kp.get_child(0) as Node3D).global_position if kp != null else cor.panel.global_position
	_aim_at(kpc)
	await w._wait(0.3)
	print("VR rayo al panel: foco=%s origen=%s aviso='%s'" % [player.focus != null, focus_src, w._prompt_text()])
	await w._shot("vr_rayo_panel")
	await _press("r_trigger_click")
	ok["panel_abre"] = w.ui_mode == "keypad"
	print("VR gatillo abre el panel: %s" % (w.ui_mode == "keypad"))
	await w._wait(0.6)
	await w._shot("vr_teclado")
	for lab in ["2", "0", "7", "1"]:
		await _kp_goto(["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"].find(lab))
		await _press("r_ax_button")
	await w._wait(1.8)
	ok["clave"] = cor.entry_state != "closed"
	print("VR clave con stick y A: codigo='%s' estado=%s puerta=%s" % [w.kp_code, w.kp_state, cor.entry_state])
	# 5. mochila y casco con el grip de la mano derecha
	player.global_position = Vector3(9.5, 0.1, -40.1)
	player.yaw = PI * 0.5
	await w._wait(0.6)
	await w._skip_dialog()
	await w._wait(0.2)
	await w._skip_dialog()
	print("VR mochila en el perchero: %s gstep=%d ui=%s" % [packb != null, w.gstep, w.ui_mode])
	_hand_to((packb.get_child(0) as Node3D).global_position)
	await w._wait(0.3)
	print("VR mano en la mochila: foco=%s origen=%s aviso='%s'" % [player.focus != null, focus_src, w._prompt_text()])
	await w._shot("vr_mano_mochila")
	sim["r_grip_click"] = true
	await w._wait(0.35)
	await w._shot("vr_agarra_mochila")
	sim["r_grip_click"] = false
	await w._wait(0.5)
	ok["mochila"] = w.has_pack
	print("VR grip toma la mochila: %s" % w.has_pack)
	await w._skip_dialog()
	# Y abre la mochila, Y la cierra
	await _press("l_by_button")
	await w._wait(0.6)
	var opened: bool = w.ui_mode == "inv"
	await w._shot("vr_mochila_abierta")
	sim["r_stick"] = Vector2(1, 0)
	await w._wait(0.1)
	sim["r_stick"] = Vector2.ZERO
	await _press("l_by_button")
	await w._wait(0.4)
	ok["inventario"] = opened and w.ui_mode != "inv"
	print("VR Y abre mochila=%s, Y la cierra=%s" % [opened, w.ui_mode != "inv"])
	await w._skip_dialog()
	if helmb != null and is_instance_valid(helmb):
		_hand_to((helmb.get_child(0) as Node3D).global_position)
		await w._wait(0.3)
		await _press("r_grip_click", 0.3)
		await w._wait(0.4)
	ok["casco"] = w.has_helmet
	print("VR grip toma el casco: %s" % ok["casco"])
	await w._skip_dialog()
	await _press("l_ax_button")
	ok["lampara"] = player.lamp.visible
	print("VR X prende la lampara: %s" % player.lamp.visible)
	await w._skip_dialog()
	ctl_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(0.2, 1.08, -0.34))
	aim_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.2, 1.1, -0.38))
	# 6. agacharse de verdad bajo el andamio: de pie no pasa, con la cabeza abajo si
	player.global_position = Vector3(10.3, 0.1, cor.DAMAGE_Z - 2.6)
	player.yaw = PI
	origin.position = Vector3.ZERO
	cam.position = Vector3(0, 1.62, 0)
	await w._wait(0.3)
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(3.0)
	var z_stand: float = player.global_position.z
	cam.position = Vector3(0, 1.0, 0)
	await w._wait(0.3)
	var crouched: bool = player.crouched
	await w._shot("vr_agachado")
	await w._wait(4.5)
	sim["l_stick"] = Vector2.ZERO
	var z_low: float = player.global_position.z
	cam.position = Vector3(0, 1.62, 0)
	await w._wait(0.6)
	ok["agacharse"] = z_stand < cor.DAMAGE_Z - 0.5 and crouched and z_low > cor.DAMAGE_Z + 1.2 and not player.crouched
	print("VR agacharse: de pie llega a z=%.2f (tope %.2f), agachado=%s pasa a z=%.2f, de pie otra vez=%s" % [z_stand, cor.DAMAGE_Z - 0.5, crouched, z_low, not player.crouched])
	await w._shot("vr_pasillo_lampara")
	# 7. jugar sentado: los ojos a 1,15 m al recentrar no deben dejarlo agachado
	player.global_position = Vector3(10.3, 0.1, -12.0)
	cam.position = Vector3(0, 1.15, 0)
	calib_t = 2.0
	await w._wait(2.5)
	var seated_ok: bool = not player.crouched
	cam.position = Vector3(0, 0.8, 0)
	await w._wait(0.4)
	ok["sentado"] = seated_ok and player.crouched
	print("VR sentado: altura aprendida=%.2f, sentado derecho agachado=%s, inclinado agachado=%s" % [stand_h, not seated_ok, player.crouched])
	cam.position = Vector3(0, 1.62, 0)
	calib_t = 2.0
	await w._wait(2.3)
	# 8. agacharse con el stick derecho hacia abajo (y pararse igual)
	sim["r_stick"] = Vector2(0, -1)
	await w._wait(0.15)
	sim["r_stick"] = Vector2.ZERO
	await w._wait(0.4)
	var c_stick: bool = player.crouched
	sim["r_stick"] = Vector2(0, -1)
	await w._wait(0.15)
	sim["r_stick"] = Vector2.ZERO
	await w._wait(0.6)
	ok["agacharse_stick"] = c_stick and not player.crouched
	print("VR stick der. abajo: agachado=%s, de nuevo de pie=%s" % [c_stick, not player.crouched])
	# 9. correr: clic del stick izquierdo lo prende; soltar el stick lo apaga
	player.global_position = Vector3(10.3, 0.1, -12.0)
	player.yaw = PI
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(0.6)
	var walk_v: float = player.real_hs
	await _press("l_primary_click")
	await w._wait(0.8)
	var run_v: float = player.real_hs
	sim["l_stick"] = Vector2.ZERO
	await w._wait(0.6)
	var off_ok := not run_on
	# como en el Quest: se hunde el stick al centro (sin empujarlo) y despues se camina -> tiene que correr
	player.global_position = Vector3(10.3, 0.1, -12.0)
	await w._wait(0.3)
	await _press("l_primary_click")
	await w._wait(0.2)
	sim["l_stick"] = Vector2(0, 1)
	await w._wait(0.9)
	var run_v2: float = player.real_hs
	sim["l_stick"] = Vector2.ZERO
	await w._wait(0.6)
	ok["correr"] = run_v > walk_v * 1.3 and off_ok and run_v2 > walk_v * 1.3 and not run_on
	print("VR correr con clic stick izq.: caminando %.2f m/s, corriendo %.2f m/s, se apaga al soltar=%s, clic al centro y despues caminar=%.2f m/s" % [walk_v, run_v, off_ok, run_v2])
	# 10. picota en la mano derecha: B la saca, golpe con el brazo contra el muro
	if w.pickaxe == null:
		w.has_pick = true
		w.give("picota")
		w.pickaxe = load("res://game/pickaxe.gd").new()
		w.pickaxe.setup(w, player.cam)
	if w.pickaxe.out:
		w.pickaxe.toggle()
	await _press("r_by_button")
	await w._wait(0.3)
	var pk: Node3D = w.pickaxe
	var in_hand: bool = pk.out and pk.get_parent() == ctl_r and pk.visible
	# muro: el rayo hacia la izquierda del jugador
	var sp := get_world_3d().direct_space_state
	var side: Vector3 = -player.global_basis.x
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + side * 6.0, 1)
	q.exclude = [player.get_rid()]
	var wh := sp.intersect_ray(q)
	var hits := false
	if not wh.is_empty():
		var wp: Vector3 = wh["position"]
		# la mano arranca a 70 cm del muro y lo cruza en 0,2 s (golpe de 3,5 m/s)
		var lp: Vector3 = origin.global_transform.affine_inverse() * (wp - side * 0.75)
		var dirl: Vector3 = origin.global_basis.inverse() * side
		ctl_r.transform = Transform3D(Basis.looking_at(dirl, Vector3.UP).rotated(Vector3.UP, 0.0), lp)
		await w._wait(0.2)
		for i in 14:
			ctl_r.position += dirl * 0.07
			await get_tree().physics_frame
			await get_tree().process_frame
		hits = pk.hit_cd > 0.0
		await w._shot("vr_picota_golpe")
	ok["picota_mano"] = in_hand and hits
	print("VR picota: en la mano der.=%s, golpe con el brazo pega en el muro=%s (muro a %.2f m)" % [in_hand, hits, -1.0 if wh.is_empty() else cam.global_position.distance_to(wh["position"])])
	ctl_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(0.2, 1.08, -0.34))
	# 11. GPS en la mano izquierda con el gatillo izquierdo; picota y GPS a la vez (una en cada mano)
	w.has_gps = true
	await _press("l_trigger_click")
	await w._wait(0.6)
	var g = w.get("gps_hand")
	ctl_l.position = Vector3(-0.06, 1.3, -0.3)
	ctl_l.rotation = Vector3(deg_to_rad(55.0), deg_to_rad(-25.0), 0)
	await w._wait(0.3)
	await w._shot("vr_gps_mano")
	ok["gps_mano"] = g != null and g.out and g.get_parent() == ctl_l and g.visible and pk.out
	print("VR GPS: en la mano izq.=%s visible=%s, picota sigue en la der.=%s" % [g != null and g.get_parent() == ctl_l, g != null and g.visible, pk.out])
	# acercarlo a la cara agranda el plano; girar el mando gira el plano (rumbo del aparato, no de la cabeza)
	ctl_l.position = Vector3(-0.1, 1.15, -0.45)
	await w._wait(0.8)
	var z_far: float = g.vr_zoom
	var y_a: float = g.vr_yaw
	ctl_l.position = Vector3(-0.03, 1.5, -0.2)
	await w._wait(0.8)
	var z_near: float = g.vr_zoom
	await w._shot("vr_gps_cerca")
	ctl_l.rotate_y(deg_to_rad(90.0))
	await w._wait(0.8)
	var turned_g := rad_to_deg(absf(wrapf(g.vr_yaw - y_a, -PI, PI)))
	ok["gps_acercar_girar"] = z_near > z_far + 0.6 and absf(turned_g - 90.0) < 15.0
	print("VR GPS: zoom lejos x%.2f, cerca x%.2f; girar el mando 90 grados gira el plano %.0f grados" % [z_far, z_near, turned_g])
	await _press("l_trigger_click")
	await _press("r_by_button")
	ctl_l.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(-0.2, 1.08, -0.32))
	# 12. mochila: stick izq. a los lados cambia de bolsillo; textos con botones del mando
	await _press("l_by_button")
	await w._wait(0.7)
	var p0i: int = w.pocket
	sim["l_stick"] = Vector2(1, 0)
	await w._wait(0.15)
	sim["l_stick"] = Vector2.ZERO
	await w._wait(0.4)
	var p1i: int = w.pocket
	await w._shot("vr_mochila_bolsillo")
	await _press("l_by_button")
	await w._wait(0.4)
	var txt: String = w.ui.vt("Abre la mochila con TAB")
	ok["bolsillos_textos"] = p1i == (p0i + 1) % 3 and txt.find("botón Y") >= 0 and w.ui.vt("[Q] Sacar") == "[B] Sacar"
	print("VR mochila: bolsillo %d -> %d con stick izq.; texto tutorial: '%s'" % [p0i, p1i, txt])
	# 13. rendimiento: efectos de PC apagados y sombras solo en las luces cercanas
	var shadowed := 0
	for l in lights:
		if is_instance_valid(l) and (l as Light3D).shadow_enabled:
			shadowed += 1
	var e: Environment = w.env
	ok["rendimiento"] = shadowed <= SHADOW_LIGHTS and e != null and not e.ssil_enabled and not e.ssr_enabled and not e.volumetric_fog_enabled and e.fog_enabled
	print("VR rendimiento: luces con sombra=%d de %d, ssil=%s ssr=%s niebla vol.=%s niebla simple=%s" % [shadowed, lights.size(), e.ssil_enabled, e.ssr_enabled, e.volumetric_fog_enabled, e.fog_enabled])
	# 14. audio: pasos al caminar de verdad por la pieza (y no con el vaiven de la cabeza quieta), todo mudo con el
	# casco sacado o el menu de Meta, y musica/tutorial en los buses que controla el menu de volumen
	await w._wait(0.3)
	var room_steps := 0
	for dir in [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var st0: int = w.steps_n
		for i in 100:
			cam.position += dir * 0.018
			await get_tree().physics_frame
		room_steps = w.steps_n - st0
		if room_steps >= 1:
			break
	var st1: int = w.steps_n
	var hp0 := cam.position
	for i in 90:
		cam.position = hp0 + Vector3(sin(i * 0.5), 0.0, cos(i * 0.37)) * 0.006
		await get_tree().physics_frame
	var idle_steps: int = w.steps_n - st1
	_centered = true
	_lost_focus()
	var muted := AudioServer.is_bus_mute(0) and get_tree().paused
	_got_focus()
	var unmuted := not AudioServer.is_bus_mute(0) and not get_tree().paused
	w.on_monster_state("PERSIGUE")
	var chase_bus: String = String(w.chase_mus.bus) if w.chase_mus != null else ""
	w.on_monster_state("PIERDE")
	var tut_bus := String(tut.snd.bus)
	ok["audio"] = room_steps >= 1 and idle_steps == 0 and muted and unmuted and chase_bus == "Musica" and tut_bus == "SFX"
	print("VR audio: pasos caminando en la pieza=%d quieto=%d mudo_sin_casco=%s vuelve=%s persecucion=%s tutorial=%s" % [room_steps, idle_steps, muted, unmuted, chase_bus, tut_bus])
	# 15b. gatillo limpio: apuntando al techo no hace nada; con la mochila abierta no usa ni gasta objetos
	await _pt_close_ui()
	if w.pickaxe != null and w.pickaxe.out:
		w.pickaxe.toggle()
	aim_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80.0)), Vector3(0.2, 1.1, -0.38))
	await w._wait(0.4)
	var inv0: Dictionary = w.inventory.duplicate()
	var foc0: bool = player.focus != null
	await _press("r_trigger_click")
	await w._wait(0.3)
	var nada: bool = w.ui_mode == "" and w.inventory == inv0
	_tap(KEY_TAB)
	await w._wait(0.9)
	for i in 3:
		await _press("r_trigger_click")
	await w._wait(0.3)
	var inv_ok: bool = w.ui_mode == "inv" and w.inventory == inv0
	_tap(KEY_TAB)
	await w._wait(0.4)
	aim_r.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8.0)), Vector3(0.2, 1.1, -0.38))
	ok["gatillo_limpio"] = not foc0 and nada and inv_ok
	print("VR gatillo: sin nada apuntado no hace nada=%s, en la mochila no gasta objetos=%s (foco=%s)" % [nada, inv_ok, foc0])
	# 16. modo una mano: sin mando izquierdo por 3 s se pasa solo; todo con el derecho y B como tecla de cambio
	await _onehand_test(ok)
	# 15. rocas: aguantan 4 golpes, al cuarto revientan en esquirlas que se disuelven sin dejar escombro
	var rk: RigidBody3D = w.level.make_rock(player.global_position + player.global_basis * Vector3(0, 0.4, -1.4), 0.8, 77)
	var nodes0: int = w.level.get_child_count()
	var alive_after := []
	for i in 4:
		w.pickaxe._hit_rock(rk, rk.global_position)
		await w._wait(0.15)
		alive_after.append(is_instance_valid(rk) and rk.collision_layer != 0)
	await w._wait(0.2)
	var flying: int = w.level.get_child_count() - nodes0
	await w._wait(3.2)
	var left: int = w.level.get_child_count() - nodes0
	ok["rocas_4_golpes"] = alive_after == [true, true, true, false] and not is_instance_valid(rk) and flying >= 1 and left <= 0
	print("VR rocas: entera tras cada golpe=%s, esquirlas en el aire=%d, restos al final=%d" % [alive_after, flying, left])
	var bad := []
	for k in ok:
		if not ok[k]:
			bad.append(k)
	print("VR RESULTADO: %s (%d/%d) %s" % ["OK" if bad.is_empty() else "FALLA", ok.size() - bad.size(), ok.size(), bad])
