extends Node3D
## MENU PRINCIPAL (rediseno 2026-11-16): una escena propia, solo para el menu. Una galeria antigua de mina que se
## pierde en la oscuridad: marcos de madera, rieles, una vagoneta abandonada, ampolletas colgando de su cable
## (una se mece, otra titila, otra esta muerta), polvo y gotas que caen, niebla que se mueve con la luz y, muy al
## fondo, un brillo rojo que late. La camara avanza muy despacio, como alguien que entra caminando.
## Misma interfaz que el menu anterior (build, cam, key, pointer) para que world.gd no cambie.

const ORIGIN := Vector3(600, 0, 600)
const LEN := 48.0
const R := 1.75
const H0 := 1.45
var world
const Props = preload("res://game/props.gd")
var P: Props
var cam: Camera3D
var t := 0.0
var sel := 0
var busy := false
var settings_open := false
var set_sel := 0
var bulbs: Array = []          # [luz, energia, modo, fase, material, nodo]
var swing_node: Node3D
var red_light: OmniLight3D
var crystal_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var cam_z := 1.2
var confirm_t := -1.0
var rumble_t := 14.0
var tags: Array = [{"action": "start"}, {"action": "settings"}, {"action": "quit"}]


func build(w) -> void:
	world = w
	P = w.level.props
	position = ORIGIN
	rng.seed = 1741
	noise.seed = 1741
	noise.frequency = 0.35
	noise.fractal_octaves = 3
	_tunnel()
	_dressing()
	_lights()
	_particles()
	_sound()
	cam = Camera3D.new()
	cam.fov = 58
	add_child(cam)
	cam.position = Vector3(0.15, 1.55, cam_z)
	cam.look_at(global_position + Vector3(0.0, 1.35, -20.0))
	w.env.volumetric_fog_density = 0.05
	w.env.volumetric_fog_albedo = Color(0.7, 0.72, 0.74)
	w.env.ambient_light_energy = 0.012
	if w.vr != null:
		vr_mode = true
		_make_ui_vr()
	else:
		_make_ui()


# ------------------------------------------------------------------ GALERIA
func _ring(z: float) -> Array:
	## seccion en D: piso, muros verticales y boveda; cada punto se desplaza hacia afuera con ruido de roca
	var pts := []
	var n_floor := 8
	for i in n_floor + 1:
		var x := -R + 2.0 * R * i / n_floor
		pts.append([Vector3(x, 0.0, z), Vector3.UP])
	for i in range(1, 6):
		var y := H0 * i / 5.0
		pts.append([Vector3(R, y, z), Vector3.LEFT])
	for i in range(1, 18):
		var a := PI * i / 18.0
		pts.append([Vector3(R * cos(a), H0 + R * 0.95 * sin(a), z), -Vector3(cos(a), sin(a), 0)])
	for i in range(5, -1, -1):
		var y := H0 * i / 5.0
		pts.append([Vector3(-R, y, z), Vector3.RIGHT])
	var out := []
	for pr in pts:
		var p: Vector3 = pr[0]
		var inward: Vector3 = pr[1]
		var k := 0.25 if inward == Vector3.UP else 1.0
		var d := noise.get_noise_3dv(p * Vector3(1, 1, 0.8)) * 0.32 + noise.get_noise_3dv(p * 3.1) * 0.08
		out.append(p - inward * d * k)
	return out


func _tunnel() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	var z := 2.0
	while z > -LEN:
		rings.append(_ring(z))
		z -= 0.3
	for j in rings.size() - 1:
		var a: Array = rings[j]
		var b: Array = rings[j + 1]
		for i in a.size() - 1:
			for v in [a[i], b[i], b[i + 1], a[i], b[i + 1], a[i + 1]]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = P.textured("rock", Color(0.95, 0.88, 0.78), 0.9, 0.0, 0.32, true, true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	# piso de tierra con barro en las huellas (una placa encima del piso de roca)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(R * 2.0 - 0.3, LEN + 2)
	pm.subdivide_width = 8
	pm.subdivide_depth = 60
	fl.mesh = pm
	fl.material_override = P.textured("ground", Color(0.72, 0.77, 0.78), 0.95, 0.0, 0.5, true, true)
	fl.position = Vector3(0, 0.04, -LEN * 0.5 + 1.0)
	add_child(fl)
	# fondo: la galeria termina en un derrumbe (no en un muro plano)
	for k in 14:
		var rk := MeshInstance3D.new()
		rk.mesh = world.level.boulder_mesh(500 + k, rng.randf_range(0.6, 1.4))
		rk.material_override = m
		rk.position = Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(0.0, 2.2), -LEN + 1.5 + rng.randf_range(-0.6, 0.6))
		rk.rotation = Vector3(rng.randf() * 3, rng.randf() * 3, 0)
		add_child(rk)


func _dressing() -> void:
	var wood: StandardMaterial3D = P.mats["M_wood_old"]
	# marcos de madera cada 2,4 m: dos postes con su sombrero y cunas contra la boveda (algunos cedidos)
	var z := -1.0
	var i := 0
	while z > -LEN + 4:
		var lean := rng.randf_range(-0.03, 0.03) + (0.09 if i == 6 else 0.0)
		for sx in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.11
			cm.bottom_radius = 0.12
			cm.height = 2.3
			cm.radial_segments = 10
			post.mesh = cm
			post.material_override = wood
			post.position = Vector3(sx * (R - 0.32), 1.15, z)
			post.rotation.z = sx * 0.06 + lean
			add_child(post)
		var cap := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(R * 2.0 - 0.2, 0.22, 0.24)
		cap.mesh = bm
		cap.material_override = wood
		cap.position = Vector3(0, 2.36, z)
		cap.rotation.z = lean * 0.6 + (0.12 if i == 6 else 0.0)
		add_child(cap)
		for k in 3:
			var wedge := MeshInstance3D.new()
			var wb := BoxMesh.new()
			wb.size = Vector3(0.12, 0.5 + k * 0.1, 0.16)
			wedge.mesh = wb
			wedge.material_override = wood
			wedge.position = Vector3(-0.8 + k * 0.8, 2.75, z)
			add_child(wedge)
		# tablones de revestimiento en el techo entre marcos
		if i % 2 == 0:
			for k in 5:
				var pl := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(0.22, 0.05, 2.3)
				pl.mesh = pb
				pl.material_override = wood
				pl.position = Vector3(-0.9 + k * 0.45, 2.52, z - 1.2)
				pl.rotation.z = rng.randf_range(-0.05, 0.05)
				add_child(pl)
		z -= 2.4
		i += 1
	# rieles con durmientes
	for k in int(LEN / 3.0):
		if P.has("via"):
			var rust: StandardMaterial3D = P.textured("rust", Color(0.45, 0.32, 0.24), 0.8, 0.4, 1.4)
			P.spawn("via", self, Vector3(0, 0.05, -1.5 - k * 3.0), PI * 0.5, {"M_steel": rust, "M_steel_dark": rust, "M_sodio": rust, "M_oxido": rust, "M_wood": P.mats["M_wood_old"]})
	# vagoneta abandonada y una carretilla de madera volcada
	if P.has("vagoneta"):
		P.spawn("vagoneta", self, Vector3(0.0, 0.12, -13.5), PI * 0.5 + 0.03, {"M_steel": P.mats["M_oxido"]})
	for nm in [["balde", Vector3(1.05, 0.05, -6.2)], ["pala", Vector3(-1.1, 0.05, -9.0)], ["farol", Vector3(1.1, 0.05, -18.0)], ["picota", Vector3(-1.05, 0.05, -21.5)]]:
		if P.has(nm[0]):
			var n: Node3D = P.spawn(nm[0], self, nm[1], rng.randf() * TAU)
			if nm[0] in ["pala", "picota"]:
				n.rotation = Vector3(0, rng.randf() * TAU, PI * 0.47)
	# cristales de berilo rojo en el derrumbe del fondo
	crystal_mat = StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.2, 0.015, 0.03)
	crystal_mat.roughness = 0.04
	crystal_mat.metallic = 0.35
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.8, 0.05, 0.07)
	crystal_mat.emission_energy_multiplier = 0.6
	crystal_mat.rim_enabled = true
	crystal_mat.rim = 0.8
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 6
	for k in 26:
		var c := MeshInstance3D.new()
		c.mesh = cyl
		c.material_override = crystal_mat
		var s := rng.randf_range(0.03, 0.09)
		c.scale = Vector3(s, s * rng.randf_range(3, 7), s)
		c.position = Vector3(rng.randf_range(-1.3, 1.3), rng.randf_range(0.1, 2.4), -LEN + 2.6 + rng.randf_range(-0.6, 0.4))
		c.rotation = Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-1.2, 1.2))
		add_child(c)


func _bulb(z: float, x: float, energy: float, mode: int) -> void:
	## mode 0 firme, 1 titila, 2 muerta, 3 se mece
	var pivot := Node3D.new()
	pivot.position = Vector3(x, 2.48, z)
	add_child(pivot)
	var cable := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.005
	cm.bottom_radius = 0.005
	cm.height = 0.5
	cable.mesh = cm
	cable.material_override = P.mats["M_rubber"]
	cable.position = Vector3(0, -0.25, 0)
	pivot.add_child(cable)
	var m := P.flat(Color(0.95, 0.97, 1.0), 0.25, 5.0 if mode != 2 else 0.0)
	var b: Node3D = P.spawn("luz_antigua", pivot, Vector3(0, -0.5, 0), rng.randf() * TAU, {"M_light_warm": m})
	var _u = b
	if mode == 2:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.42)
	l.light_energy = energy
	l.omni_range = 7.0
	l.omni_attenuation = 1.4
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 1.6
	l.position = Vector3(0, -0.58, 0)
	pivot.add_child(l)
	bulbs.append([l, energy, mode, rng.randf() * 10.0, m, pivot])
	if mode == 3:
		swing_node = pivot


func _lights() -> void:
	_bulb(-2.5, 0.2, 1.5, 0)
	_bulb(-8.5, -0.1, 1.3, 3)
	_bulb(-14.5, 0.15, 1.1, 1)
	_bulb(-20.5, 0.0, 0.0, 2)
	_bulb(-26.5, -0.15, 0.9, 1)
	_bulb(-33.0, 0.1, 0.6, 0)
	red_light = OmniLight3D.new()
	red_light.light_color = Color(1.0, 0.12, 0.1)
	red_light.light_energy = 1.2
	red_light.omni_range = 7.0
	red_light.light_volumetric_fog_energy = 3.0
	red_light.position = Vector3(0, 1.2, -LEN + 4.0)
	add_child(red_light)


func _particles() -> void:
	var dust: GPUParticles3D = world.level.base.dust_node(Vector3(1.6, 1.3, 12.0), 520) if world.level.base != null else null
	if dust != null:
		dust.position = Vector3(0, 1.4, -10.0)
		add_child(dust)
	# gotas que caen del techo en dos puntos y polvo que se desprende de un marco
	for zp in [-5.3, -16.8, -24.0]:
		var pm := ParticleProcessMaterial.new()
		pm.gravity = Vector3(0, -9.8, 0)
		var p := GPUParticles3D.new()
		p.process_material = pm
		var q := SphereMesh.new()
		q.radius = 0.006
		q.height = 0.016
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.7, 0.75, 0.78, 0.8)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.roughness = 0.05
		q.material = wm
		p.draw_pass_1 = q
		p.amount = 2
		p.lifetime = 1.4
		p.position = Vector3(rng.randf_range(-0.8, 0.8), 2.9, zp)
		p.visibility_aabb = AABB(Vector3(-0.5, -3.5, -0.5), Vector3(1, 4, 1))
		add_child(p)


func _sound() -> void:
	for pr in [["amb_vent", Vector3(0, 1.5, -12.0), -24.0, 0.5], ["amb_goteo", Vector3(0.5, 1.0, -5.3), -16.0, 1.0], ["zumbido", Vector3(0, 1.0, -LEN + 4.0), -20.0, 0.6]]:
		var path := "res://audio/%s.wav" % pr[0]
		if not ResourceLoader.exists(path):
			continue
		var s: AudioStreamWAV = load(path)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		var a := AudioStreamPlayer3D.new()
		a.stream = s
		a.volume_db = pr[2]
		a.pitch_scale = pr[3]
		a.unit_size = 4.0
		a.max_distance = 40.0
		a.autoplay = true
		a.bus = "SFX"
		a.position = pr[1]
		add_child(a)


# ------------------------------------------------------------------ BUCLE
func _process(d: float) -> void:
	t += d
	if confirm_t >= 0.0:
		confirm_t += d
	if ui_c != null:
		ui_c.queue_redraw()
	# camara que avanza despacio, con respiracion de mano
	if vr_mode:
		_vr_pose(d)                      # en el casco la vista no avanza sola (marea)
	elif not busy:
		cam_z = maxf(cam_z - d * 0.06, -9.0)
	cam.position = Vector3(0.15 + sin(t * 0.21) * 0.05, 1.55 + sin(t * 0.37) * 0.015, cam_z)
	cam.rotation.z = sin(t * 0.17) * 0.006
	for b in bulbs:
		var l: OmniLight3D = b[0]
		if l.get_meta("off", false):
			continue
		var e: float = b[1]
		match int(b[2]):
			0:
				l.light_energy = e * (0.95 + 0.05 * sin(t * 11.0 + float(b[3])))
			1:
				# titila irregular: cortes breves en rafagas
				var ph := fmod(t + float(b[3]), 6.3)
				var off := (ph > 4.0 and ph < 4.08) or (ph > 4.2 and ph < 4.24) or (ph > 5.1 and ph < 5.5 and sin(t * 60.0) > 0.0)
				l.light_energy = 0.05 if off else e * (0.85 + 0.15 * sin(t * 17.0))
				(b[4] as StandardMaterial3D).emission_energy_multiplier = 0.2 if off else 5.0
			3:
				l.light_energy = e
	if swing_node != null:
		swing_node.rotation.z = sin(t * 1.1) * 0.12
		swing_node.rotation.x = sin(t * 0.8 + 1.0) * 0.05
	var pulse := 0.5 + 0.5 * sin(t * 0.8)
	red_light.light_energy = 0.6 + 1.2 * pulse
	crystal_mat.emission_energy_multiplier = 0.3 + 0.8 * pulse
	# retumbo lejano de vez en cuando (polvo que cae, las ampolletas tiemblan)
	rumble_t -= d
	if rumble_t <= 0.0 and not busy:
		rumble_t = rng.randf_range(22.0, 38.0)
		world.play("temblor", -22.0, 0.8)
		if swing_node != null:
			var tw := create_tween()
			tw.tween_property(swing_node, "rotation:x", 0.25, 0.3)


# ------------------------------------------------------------------ ENTRADA
func key(k: int) -> void:
	if busy:
		return
	if settings_open:
		if k in [KEY_W, KEY_UP]:
			set_sel = posmod(set_sel - 1, 4)
		elif k in [KEY_S, KEY_DOWN]:
			set_sel = posmod(set_sel + 1, 4)
		elif k in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
			var step := -0.1 if k in [KEY_A, KEY_LEFT] else 0.1
			if set_sel == 0:
				world.vol_music = clampf(snappedf(world.vol_music + step, 0.1), 0.0, 1.0)
			elif set_sel == 1:
				world.vol_sfx = clampf(snappedf(world.vol_sfx + step, 0.1), 0.0, 1.0)
			elif set_sel == 2:
				_toggle_row2()
			world._apply_settings()
		elif k in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
			if set_sel == 3 or k == KEY_ESCAPE:
				settings_open = false
			elif set_sel == 2:
				_toggle_row2()
				world._apply_settings()
		world.play("inv_move", -14.0)
		return
	if k in [KEY_W, KEY_UP]:
		sel = posmod(sel - 1, 3)
		world.play("menu_select", -8.0)
	elif k in [KEY_S, KEY_DOWN]:
		sel = posmod(sel + 1, 3)
		world.play("menu_select", -8.0)
	elif k in [KEY_E, KEY_ENTER, KEY_SPACE]:
		_activate()


## Fila 2 de Ajustes: pantalla completa en el PC, modo una mano en el casco.
func _toggle_row2() -> void:
	if vr_mode:
		world.vr.set_one_hand(not world.vr.one_hand)
	else:
		world.fullscreen = not world.fullscreen


func pointer(pos: Vector2, click: bool) -> void:
	if busy:
		return
	pos = _screen_point(pos)            # (23-11) el mouse apunta sobre la pantalla del GPS 3D
	if settings_open:
		_settings_pointer(pos, click)
		return
	for i in OPT_LABELS.size():
		if _opt_rect(i).has_point(pos):
			if i != sel:
				sel = i
				world.play("menu_select", -8.0)
			if click:
				_activate()
			return


func _activate() -> void:
	match sel:
		0:
			busy = true
			confirm_t = 0.0
			world.play("menu_apagar", -2.0)        # nueva partida: el sistema se apaga (sonido del usuario)
			# las ampolletas se apagan de la mas lejana a la mas cercana; al final queda solo el brillo rojo
			var order := bulbs.duplicate()
			order.sort_custom(func(a, b): return (a[5] as Node3D).position.z < (b[5] as Node3D).position.z)
			var tw := create_tween()
			for b in order:
				tw.tween_interval(0.32)
				tw.tween_callback(func():
					(b[0] as OmniLight3D).set_meta("off", true)
					(b[0] as OmniLight3D).light_energy = 0.0
					(b[4] as StandardMaterial3D).emission_energy_multiplier = 0.0)
			tw.tween_interval(1.4)
			tw.tween_callback(func():
				world._env_for(true)
				world.menu_done())
		1:
			settings_open = true
			set_sel = 0
			world.play("menu_select", -6.0)
		2:
			busy = true
			world.play("menu_select", -6.0)
			var tw2 := create_tween()
			tw2.tween_interval(0.4)
			tw2.tween_callback(func(): world.get_tree().quit())


# ------------------------------------------------------------------ MENU EN EL CASCO (Meta Quest 3)
## (01-12 noche) En VR no hay capas 2D sobre la pantalla: el jugador queda parado dentro de la galeria del menu
## (sin mover la vista por codigo), el GPS del menu aparece de verdad frente a uno, grande para leerlo, con las
## opciones en su pantalla, y el titulo BERILOZ es un cartel en el fondo del tunel. Stick: elegir, A o gatillo:
## confirmar, B: volver. En Ajustes, "Pantalla completa" es "Una mano" (modo de un solo mando).
var vr_mode := false
var vr_gps: Node3D
var vr_title: MeshInstance3D
var vr_title_vp: SubViewport
var vr_dir := Vector3.ZERO
var vr_low := 0.0                        # el GPS baja al confirmar
const VR_GPS_SCALE := 2.1
const VR_GPS_DIST := 0.42


func _make_ui_vr() -> void:
	_gps_map = load("res://textures/ui/gps_mapa.png")
	# pantalla del GPS (la misma que en el PC)
	svp = SubViewport.new()
	svp.size = Vector2i(int(SCR.size.x * 2), int(SCR.size.y * 2))
	svp.disable_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(svp)
	svp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))     # ya en el arbol (antes daba error)
	scr_c = Control.new()
	scr_c.size = SCR.size
	scr_c.draw.connect(_draw_screen)
	svp.add_child(scr_c)
	# el aparato de verdad, en el mundo
	vr_gps = Node3D.new()
	vr_gps.top_level = true
	add_child(vr_gps)
	gmodel = P.spawn("gps_mano", vr_gps, Vector3.ZERO)
	var lcd := StandardMaterial3D.new()
	lcd.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lcd.albedo_texture = svp.get_texture()
	lcd.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for mi: MeshInstance3D in GpsHand._meshes(gmodel):
		for si in mi.mesh.get_surface_count():
			var sm2 := mi.mesh.surface_get_material(si)
			if sm2 != null and sm2.resource_name == "M_gps_lcd":
				mi.set_surface_override_material(si, lcd)
	g_glow = OmniLight3D.new()
	g_glow.light_color = Color(0.7, 0.86, 1.0)
	g_glow.light_energy = 0.25
	g_glow.omni_range = 0.6
	vr_gps.add_child(g_glow)
	g_glow.position = Vector3(0, 0.03, 0.08)
	g_rim = OmniLight3D.new()
	g_rim.light_color = Color(1.0, 0.2, 0.12)
	g_rim.light_energy = 0.5
	g_rim.omni_range = 1.2
	vr_gps.add_child(g_rim)
	g_rim.position = Vector3(-0.25, 0.05, -0.2)
	# cartel del titulo al fondo de la galeria
	vr_title_vp = SubViewport.new()
	vr_title_vp.size = Vector2i(1708, 960)
	vr_title_vp.transparent_bg = true
	vr_title_vp.disable_3d = true
	vr_title_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vr_title_vp)
	vr_title_vp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))
	ui_c = Control.new()
	ui_c.size = Vector2(854, 480)
	ui_c.draw.connect(_draw_ui)
	vr_title_vp.add_child(ui_c)
	vr_title = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.4, 4.4 * 480.0 / 854.0)
	vr_title.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = vr_title_vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vr_title.material_override = m
	vr_title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vr_title)
	vr_title.position = Vector3(0.15, 1.42, cam_z - 5.0)    # el texto queda a la altura de los ojos, bajo las vigas
	world.vr.enter_menu(global_position + Vector3(0.15, 0.0, cam_z))


func _vr_pose(d: float) -> void:
	if vr_gps == null:
		return
	var h: Transform3D = world.vr.cam.global_transform
	var f := -h.basis.z
	f.y = 0.0
	if f.length() < 0.05:
		f = Vector3.FORWARD
	f = f.normalized()
	# sigue la mirada con calma (si uno se da vuelta, el GPS vuelve al frente)
	if vr_dir == Vector3.ZERO:
		vr_dir = f
	elif vr_dir.angle_to(f) > 0.45:
		vr_dir = vr_dir.slerp(f, 1.0 - exp(-d * 2.5)).normalized()
	var up := 1.0 - pow(1.0 - clampf((t - 0.3) / 1.4, 0.0, 1.0), 3.0)
	if confirm_t >= 0.0:
		vr_low = clampf(confirm_t / 1.2, 0.0, 1.0)
	var pos: Vector3 = h.origin + vr_dir * VR_GPS_DIST + Vector3(0, -0.33 - (1.0 - up) * 0.25 - vr_low * vr_low * 0.4, 0)
	pos.y += sin(t * 0.8) * 0.004
	var look := Basis.looking_at(pos - h.origin, Vector3.UP)
	vr_gps.global_transform = Transform3D(look * Basis(Vector3.RIGHT, 0.15), pos)
	vr_gps.scale = Vector3.ONE * VR_GPS_SCALE
	g_rim.light_energy = 0.3 + 0.4 * (0.5 + 0.5 * sin(t * 0.8))
	g_glow.light_energy = 0.25 * (1.0 - vr_low)


## Titulo y ayudas del cartel (VR): centrado, con los botones del mando.
func _draw_ui_vr() -> void:
	var u = world.ui
	var c := ui_c
	var fade := clampf(t / 2.5, 0.0, 1.0) * (1.0 - clampf(confirm_t * 0.6, 0.0, 1.0) if confirm_t >= 0.0 else 1.0)
	scr_c.queue_redraw()
	var flick := 1.0
	var ph := fmod(t, 7.3)
	if ph > 6.6 and ph < 6.66:
		flick = 0.35
	var tw: float = u._tw(u.f_sten, "BERILOZ", 96)
	var x := 427.0 - tw * 0.5
	u._txt(c, u.f_sten, Vector2(x + 3, 213), "BERILOZ", 96, Color(0, 0, 0, 0.5 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	u._txt(c, u.f_sten, Vector2(x, 210), "BERILOZ", 96, Color(0.87, 0.90, 0.90, 0.95 * fade * flick), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	c.draw_rect(Rect2(427 - 40, 226, 80, 3), Color(0.75, 0.12, 0.1, 0.9 * fade))
	var sub := "MINA SANTA BÁRBARA  ·  NIVEL -640"
	u._txt(c, u.f_cond, Vector2(427 - u._tw(u.f_cond, sub, 15) * 0.5, 254), sub, 15, Color(0.80, 0.82, 0.82, 0.75 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
	var pairs := [["STICK", "Elegir"], ["A / GATILLO", "Confirmar"], ["B", "Volver"]]
	var total := 0.0
	for pair in pairs:
		total += u._tw(u.f_cond, pair[0], 12) + 18 + u._tw(u.f_body, pair[1], 12) + 22
	var hx := 427.0 - total * 0.5
	for pair in pairs:
		hx += u._keycap(c, Vector2(hx, 286), pair[0], 0.85 * fade) + 6
		u._txt(c, u.f_body, Vector2(hx, 297), pair[1], 12, Color(1, 1, 1, 0.65 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		hx += u._tw(u.f_body, pair[1], 12) + 22
	u._txt(c, u.f_cond, Vector2(427 - 40, 330), "BEMOL · 2026", 11, Color(1, 1, 1, 0.3 * fade))


# ------------------------------------------------------------------ INTERFAZ
const OPT_LABELS := ["Bajar a la mina", "Ajustes", "Salir"]
const OPT_HINTS := ["Empezar desde el pasillo de acceso", "Volumen y pantalla", "Cerrar el juego"]
var ui_layer: CanvasLayer
var ui_c: Control


var _gps_map: Texture2D
# (pedido 23-11, version 2) el GPS del menu es el MISMO modelo 3D del juego (gps_mano), sostenido frente a la
# camara, con el menu dibujado en vivo en su pantalla. Se renderiza en un SubViewport aparte (mundo propio y
# fondo transparente) que va ENCIMA del filtro de lente: la galeria se ve distorsionada, el GPS nitido.
var gvp: SubViewport
var gcam: Camera3D
var gpivot: Node3D
var gmodel: Node3D
var svp: SubViewport
var scr_c: Control
var g_glow: OmniLight3D
var g_rim: OmniLight3D
const GVP_SCALE := 2.0
const GPS_AT := Vector3(-0.078, -0.016, -0.188)


func _make_ui() -> void:
	# (23-11) filtro de lente sobre la galeria (debajo del GPS)
	var fl := CanvasLayer.new()
	fl.layer = 2
	add_child(fl)
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/menu_distort.gdshader")
	cr.material = sm
	fl.add_child(cr)
	_gps_map = load("res://textures/ui/gps_mapa.png")
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 3
	add_child(ui_layer)
	_make_gps3d()
	ui_c = Control.new()
	ui_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_c.draw.connect(_draw_ui)
	ui_layer.add_child(ui_c)


func _make_gps3d() -> void:
	# pantalla del GPS: 48 x 58 mm -> 270 x 326 unidades de menu, dibujadas al doble de resolucion
	svp = SubViewport.new()
	svp.size = Vector2i(int(SCR.size.x * 2), int(SCR.size.y * 2))
	svp.disable_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(svp)
	svp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))     # ya en el arbol (antes daba error)
	scr_c = Control.new()
	scr_c.size = SCR.size
	scr_c.draw.connect(_draw_screen)
	svp.add_child(scr_c)
	# mundo propio para el aparato
	gvp = SubViewport.new()
	gvp.size = Vector2i(int(854 * GVP_SCALE), int(480 * GVP_SCALE))
	gvp.own_world_3d = true
	gvp.world_3d = World3D.new()
	gvp.transparent_bg = true
	gvp.msaa_3d = Viewport.MSAA_4X
	gvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(gvp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.5, 0.53)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	gvp.add_child(we)
	gcam = Camera3D.new()
	gcam.fov = 58
	gcam.near = 0.02
	gvp.add_child(gcam)
	gpivot = Node3D.new()
	gcam.add_child(gpivot)
	gmodel = P.spawn("gps_mano", gpivot, Vector3.ZERO)
	var lcd := StandardMaterial3D.new()
	lcd.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lcd.albedo_texture = svp.get_texture()
	lcd.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for mi: MeshInstance3D in GpsHand._meshes(gmodel):
		for si in mi.mesh.get_surface_count():
			var sm2 := mi.mesh.surface_get_material(si)
			if sm2 != null and sm2.resource_name == "M_gps_lcd":
				mi.set_surface_override_material(si, lcd)
	# luces: la ampolleta tibia de la galeria arriba a la derecha, un contraluz rojo (el berilo del fondo) y
	# el resplandor ambar de la propia pantalla sobre la carcasa y los botones
	var key_l := OmniLight3D.new()
	key_l.light_color = Color(1.0, 0.78, 0.52)
	key_l.light_energy = 0.42
	key_l.omni_range = 3.0
	key_l.position = Vector3(0.45, 0.35, 0.1)
	gcam.add_child(key_l)
	g_rim = OmniLight3D.new()
	g_rim.light_color = Color(1.0, 0.2, 0.12)
	g_rim.light_energy = 0.5
	g_rim.omni_range = 1.0
	g_rim.position = Vector3(-0.22, 0.05, -0.32)
	gcam.add_child(g_rim)
	g_glow = OmniLight3D.new()
	g_glow.light_color = Color(0.7, 0.86, 1.0)
	g_glow.light_energy = 0.12
	g_glow.omni_range = 0.2
	gpivot.add_child(g_glow)
	g_glow.position = Vector3(0, 0.03, 0.05)
	var tr := TextureRect.new()
	tr.texture = gvp.get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(tr)
	_gps_pose()


func _gps_pose() -> void:
	## sube a la vista al abrir el menu (como quien saca el GPS del bolsillo), vaiven de la mano y, al empezar,
	## baja fuera de cuadro
	var up := 1.0 - pow(1.0 - clampf((t - 0.3) / 1.6, 0.0, 1.0), 3.0)
	var down := clampf(confirm_t / 1.2, 0.0, 1.0) if confirm_t >= 0.0 else 0.0
	down = down * down
	var pos := GPS_AT + Vector3(sin(t * 0.6) * 0.0012, sin(t * 0.83) * 0.001, 0)
	pos.y -= (1.0 - up) * 0.2 + down * 0.22
	gpivot.position = pos
	var aim := Basis.looking_at(pos.normalized(), Vector3.UP)
	gpivot.basis = aim * Basis(Vector3.UP, 0.1) * Basis(Vector3.FORWARD, 0.045 + sin(t * 0.5) * 0.008) * Basis(Vector3.RIGHT, -(1.0 - up) * 0.8 - down * 0.6)
	g_rim.light_energy = 0.3 + 0.4 * (0.5 + 0.5 * sin(t * 0.8))
	g_glow.light_energy = 0.12 * (1.0 - down)


## La pantalla del GPS: 270 x 326 unidades (se dibuja en svp al doble).
const SCR := Rect2(0, 0, 270, 326)


func _opt_rect(i: int) -> Rect2:
	return Rect2(SCR.position.x + 14, SCR.position.y + 74 + i * 40, SCR.size.x - 28, 32)


func _set_rect(i: int) -> Rect2:
	return Rect2(SCR.position.x + 14, SCR.position.y + 58 + i * 44, SCR.size.x - 28, 36)


## pantalla -> punto del mouse: rayo desde la camara del GPS contra el plano de la LCD
func _screen_point(pos: Vector2) -> Vector2:
	if gcam == null or gmodel == null:
		return Vector2(-999, -999)
	var o := gcam.project_ray_origin(pos * GVP_SCALE)
	var dvec := gcam.project_ray_normal(pos * GVP_SCALE)
	var xf := gmodel.global_transform
	var pn := Plane(xf.basis.z.normalized(), xf * Vector3(0, 0.03, 0.0167))
	var hit = pn.intersects_ray(o, dvec)
	if hit == null:
		return Vector2(-999, -999)
	var lp: Vector3 = xf.affine_inverse() * (hit as Vector3)
	var u := (lp.x + 0.024) / 0.048
	var v := 1.0 - (lp.y - 0.001) / 0.058
	return Vector2(u * SCR.size.x, v * SCR.size.y)


func _draw_ui() -> void:
	## titulo, firma y ayuda (el GPS 3D va debajo, en su propia capa)
	if vr_mode:
		_draw_ui_vr()
		return
	var u = world.ui
	var c := ui_c
	var W := 854.0
	var H := 480.0
	var fade := clampf(t / 2.5, 0.0, 1.0) * (1.0 - clampf(confirm_t * 0.6, 0.0, 1.0) if confirm_t >= 0.0 else 1.0)
	_gps_pose()
	scr_c.queue_redraw()
	for k in 10:
		c.draw_rect(Rect2(0, H - 120 + k * 12, W, 12), Color(0, 0, 0, 0.035 * k))
	var flick := 1.0
	var ph := fmod(t, 7.3)
	if ph > 6.6 and ph < 6.66:
		flick = 0.35
	u._txt(c, u.f_sten, Vector2(430, 394), "BERILOZ", 84, Color(0, 0, 0, 0.5 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	u._txt(c, u.f_sten, Vector2(428, 392), "BERILOZ", 84, Color(0.87, 0.90, 0.90, 0.95 * fade * flick), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	c.draw_rect(Rect2(430, 404, 70, 2), Color(0.75, 0.12, 0.1, 0.9 * fade))
	u._txt(c, u.f_cond, Vector2(430, 426), "MINA SANTA BÁRBARA  ·  NIVEL -640", 12, Color(0.80, 0.82, 0.82, 0.7 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
	u._txt(c, u.f_cond, Vector2(W - 92, H - 14), "BEMOL · 2026", 10, Color(1, 1, 1, 0.3 * fade))
	var x := 430.0
	for pair in [["W S", "Elegir"], ["E", "Confirmar"], ["Mouse", "Señalar"]]:
		x += u._keycap(c, Vector2(x, 446), pair[0], 0.85 * fade) + 6
		u._txt(c, u.f_body, Vector2(x, 457), pair[1], 11, Color(1, 1, 1, 0.6 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		x += u._tw(u.f_body, pair[1], 11) + 16


func _draw_screen() -> void:
	var u = world.ui
	var c := scr_c
	var amber := Color(0.72, 0.88, 0.92)
	# la pantalla "enciende" con el aparato y se apaga al bajar a la mina
	var fade := clampf((t - 0.9) / 0.8, 0.0, 1.0) * (1.0 - clampf(confirm_t * 0.8, 0.0, 1.0) if confirm_t >= 0.0 else 1.0)
	# pantalla LCD
	var sr := SCR
	c.draw_rect(sr, Color(0.03, 0.03, 0.03))
	c.draw_texture_rect(_gps_map, sr, false, Color(1, 1, 1, 0.55 * fade))
	# posicion parpadeante sobre el plano (el pique, donde esta la jaula)
	if fmod(t, 1.2) < 0.8:
		c.draw_circle(sr.position + Vector2(20, 290), 4.0, Color(1.0, 0.35, 0.2, fade))
	var on_col := Color(amber, fade)
	# barra de estado
	c.draw_rect(Rect2(sr.position, Vector2(sr.size.x, 20)), Color(amber, 0.16 * fade))
	u._txt(c, u.f_mono, sr.position + Vector2(8, 14), "NIVEL -640", 10, on_col)
	u._txt(c, u.f_mono, sr.position + Vector2(110, 14), "03:31" if fmod(t, 1.0) < 0.6 else "03 31", 10, on_col)
	for k in 4:
		var hb := 3.0 + k * 3.0
		c.draw_rect(Rect2(sr.end.x - 62 + k * 5, sr.position.y + 16 - hb, 3, hb), Color(amber, (0.9 if k < 1 else 0.2) * fade))
	c.draw_rect(Rect2(sr.end.x - 34, sr.position.y + 6, 22, 9), Color(amber, 0.8 * fade), false, 1.0)
	c.draw_rect(Rect2(sr.end.x - 32, sr.position.y + 8, 7, 5), Color(amber, 0.8 * fade))
	c.draw_rect(Rect2(sr.end.x - 12, sr.position.y + 8, 2, 5), Color(amber, 0.8 * fade))
	if not settings_open:
		u._txt(c, u.f_cond, sr.position + Vector2(14, 44), "MENÚ PRINCIPAL", 13, Color(amber, 0.6 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		for i in OPT_LABELS.size():
			var r := _opt_rect(i)
			var on := i == sel
			if on:
				var blink := confirm_t >= 0.0 and fmod(confirm_t, 0.2) < 0.1
				c.draw_rect(r, Color(amber, (0.55 if blink else 0.9) * fade))
				u._txt(c, u.f_mono, r.position + Vector2(8, 20), ">", 14, Color(0.04, 0.04, 0.05, fade))
				u._txt(c, u.f_cond, r.position + Vector2(24, 21), String(OPT_LABELS[i]).to_upper(), 17, Color(0.04, 0.04, 0.05, fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			else:
				c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(amber, 0.15 * fade))
				u._txt(c, u.f_cond, r.position + Vector2(24, 21), String(OPT_LABELS[i]).to_upper(), 17, Color(amber, 0.6 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		u._txt(c, u.f_body, Vector2(sr.position.x + 14, sr.end.y - 12), OPT_HINTS[sel] if confirm_t < 0.0 else "Bajando…", 10, Color(amber, 0.7 * fade), HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 28)
	else:
		u._txt(c, u.f_cond, sr.position + Vector2(14, 40), "AJUSTES", 13, Color(amber, 0.6 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		var rows := ["Música", "Sonidos", "Una mano" if vr_mode else "Pantalla completa", "Volver"]
		for i in rows.size():
			var r := _set_rect(i)
			var on := i == set_sel
			if on:
				c.draw_rect(r, Color(amber, 0.18 * fade))
				c.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), on_col)
			var col := Color(amber, fade) if on else Color(amber, 0.6 * fade)
			u._txt(c, u.f_cond, r.position + Vector2(10, 22), String(rows[i]).to_upper(), 15, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			if i < 2:
				var v: float = world.vol_music if i == 0 else world.vol_sfx
				var bar := Rect2(r.position.x + 120, r.position.y + 15, 82, 5)
				c.draw_rect(bar, Color(amber, 0.15 * fade))
				var segs := 10
				for k in segs:
					if float(k) / segs < v - 0.001:
						c.draw_rect(Rect2(bar.position.x + k * 8.2, bar.position.y - 3, 6.5, 11), Color(amber, (0.95 if on else 0.6) * fade))
				u._txt(c, u.f_mono, Vector2(bar.end.x + 8, r.position.y + 23), "%d" % roundi(v * 100.0), 11, col)
			elif i == 2:
				var on2: bool = world.vr.one_hand if vr_mode else world.fullscreen
				u._txt(c, u.f_cond, Vector2(r.position.x + 120, r.position.y + 22), "SÍ" if on2 else "NO", 15, col)
	# lineas de barrido, reflejo del vidrio y vineta de la LCD
	var y := sr.position.y
	while y < sr.end.y:
		c.draw_rect(Rect2(sr.position.x, y, sr.size.x, 1), Color(0, 0, 0, 0.18 * fade))
		y += 3.0
	var scan := fmod(t * 40.0, sr.size.y + 40.0) - 20.0
	c.draw_rect(Rect2(sr.position.x, sr.position.y + clampf(scan, 0.0, sr.size.y - 6), sr.size.x, 6), Color(amber, 0.04 * fade))
	c.draw_colored_polygon(PackedVector2Array([sr.position, sr.position + Vector2(sr.size.x * 0.55, 0), sr.position + Vector2(sr.size.x * 0.25, sr.size.y), sr.position + Vector2(0, sr.size.y)]), Color(1, 1, 1, 0.035 * fade))
	for k in 5:
		c.draw_rect(sr.grow(-k * 3.0), Color(0, 0, 0, 0.0), false, 3.0)


func _settings_pointer(pos: Vector2, click: bool) -> void:
	for i in 4:
		var r := _set_rect(i)
		if r.has_point(pos):
			if set_sel != i:
				set_sel = i
				world.play("inv_move", -16.0)
			if click:
				if i < 2:
					var bar := Rect2(r.position.x + 120, r.position.y + 6, 82, 22)
					if bar.grow(6).has_point(pos):
						var v := clampf(snappedf((pos.x - bar.position.x) / bar.size.x, 0.05), 0.0, 1.0)
						if i == 0:
							world.vol_music = v
						else:
							world.vol_sfx = v
						world._apply_settings()
				elif i == 2:
					world.fullscreen = not world.fullscreen
					world._apply_settings()
				else:
					key(KEY_ESCAPE)
			return
