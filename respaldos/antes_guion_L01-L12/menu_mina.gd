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
	w.env.volumetric_fog_albedo = Color(0.78, 0.72, 0.64)
	w.env.ambient_light_energy = 0.012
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
	fl.material_override = P.textured("ground", Color(0.85, 0.75, 0.62), 0.95, 0.0, 0.5, true, true)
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
	var m := P.flat(Color(1.0, 0.72, 0.42), 0.25, 5.0 if mode != 2 else 0.0)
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
	if not busy:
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
				world.fullscreen = not world.fullscreen
			world._apply_settings()
		elif k in [KEY_E, KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
			if set_sel == 3 or k == KEY_ESCAPE:
				settings_open = false
			elif set_sel == 2:
				world.fullscreen = not world.fullscreen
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


func pointer(pos: Vector2, click: bool) -> void:
	if busy:
		return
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


# ------------------------------------------------------------------ INTERFAZ
const OPT_LABELS := ["Bajar a la mina", "Ajustes", "Salir"]
const OPT_HINTS := ["Empezar desde el pasillo de acceso", "Volumen y pantalla", "Cerrar el juego"]
var ui_layer: CanvasLayer
var ui_c: Control


func _make_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 3
	add_child(ui_layer)
	ui_c = Control.new()
	ui_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_c.draw.connect(_draw_ui)
	ui_layer.add_child(ui_c)


func _opt_rect(i: int) -> Rect2:
	return Rect2(54, 300 + i * 36, 250, 30)


func _set_rect(i: int) -> Rect2:
	return Rect2(486, 150 + i * 46, 330, 40)


func _draw_ui() -> void:
	var u = world.ui
	var c := ui_c
	var W := 854.0
	var H := 480.0
	var amber := Color(0.95, 0.68, 0.25)
	var fade := clampf(t / 2.5, 0.0, 1.0) * (1.0 - clampf(confirm_t * 0.6, 0.0, 1.0) if confirm_t >= 0.0 else 1.0)
	# vineta: oscurece los bordes y la izquierda (donde va el texto)
	for k in 16:
		c.draw_rect(Rect2(0, 0, 330 - k * 18, H), Color(0, 0, 0, 0.035))
	for k in 10:
		c.draw_rect(Rect2(0, H - 120 + k * 12, W, 12), Color(0, 0, 0, 0.04 * k))
	# titulo: letras anchas y espaciadas, con un parpadeo muy leve como un letrero mal conectado
	var flick := 1.0
	var ph := fmod(t, 7.3)
	if ph > 6.6 and ph < 6.66:
		flick = 0.35
	var title := "B E R I L O Z"
	u._txt(c, u.f_cond, Vector2(54, 150), title, 64, Color(0.93, 0.9, 0.84, 0.95 * fade * flick), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	c.draw_rect(Rect2(56, 166, 70, 2), Color(0.75, 0.12, 0.1, 0.9 * fade))
	u._txt(c, u.f_cond, Vector2(56, 188), "MINA SANTA BÁRBARA  ·  NIVEL -640", 12, Color(0.85, 0.82, 0.76, 0.7 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
	if not settings_open:
		for i in OPT_LABELS.size():
			var r := _opt_rect(i)
			var on := i == sel
			if on:
				c.draw_rect(Rect2(r.position + Vector2(0, 6), Vector2(2, r.size.y - 12)), Color(amber, fade))
				if confirm_t >= 0.0 and fmod(confirm_t, 0.2) < 0.1:
					c.draw_rect(r, Color(amber, 0.12))
			var col := Color(0.98, 0.96, 0.92, fade) if on else Color(0.8, 0.78, 0.73, 0.55 * fade)
			u._txt(c, u.f_body, r.position + Vector2(14 if on else 10, 21), OPT_LABELS[i], 18, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		u._txt(c, u.f_body, Vector2(56, 418), OPT_HINTS[sel] if confirm_t < 0.0 else "Bajando…", 12, Color(0.85, 0.82, 0.76, 0.7 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		var x := 56.0
		for pair in [["W S", "Elegir"], ["E", "Confirmar"], ["Mouse", "Señalar"]]:
			x += u._keycap(c, Vector2(x, 446), pair[0], 0.85 * fade) + 6
			u._txt(c, u.f_body, Vector2(x, 457), pair[1], 11, Color(1, 1, 1, 0.6 * fade), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			x += u._tw(u.f_body, pair[1], 11) + 16
		u._txt(c, u.f_cond, Vector2(W - 120, H - 16), "BEMOL · 2026", 10, Color(1, 1, 1, 0.3 * fade))
	else:
		var panel := Rect2(470, 104, 362, 290)
		u._box(c, panel, Color(0.04, 0.04, 0.035, 0.8), 10, Color(1, 1, 1, 0.1), 1)
		u._txt(c, u.f_body, panel.position + Vector2(18, 32), "Ajustes", 20, Color(0.97, 0.95, 0.9))
		var rows := ["Música", "Sonidos", "Pantalla completa", "Volver"]
		for i in rows.size():
			var r := _set_rect(i)
			var on := i == set_sel
			if on:
				c.draw_rect(Rect2(r.position + Vector2(0, 8), Vector2(2, r.size.y - 16)), amber)
			var col := Color(0.97, 0.95, 0.9) if on else Color(0.8, 0.78, 0.73, 0.8)
			u._txt(c, u.f_body, r.position + Vector2(14, 26), rows[i], 15, col)
			if i < 2:
				var v: float = world.vol_music if i == 0 else world.vol_sfx
				var bar := Rect2(r.position.x + 150, r.position.y + 18, 130, 4)
				c.draw_rect(bar, Color(1, 1, 1, 0.12))
				c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * v, bar.size.y)), Color(amber, 0.95 if on else 0.6))
				c.draw_circle(bar.position + Vector2(bar.size.x * v, 2), 5, Color(0.97, 0.95, 0.9) if on else Color(0.75, 0.73, 0.7))
				u._txt(c, u.f_mono, Vector2(bar.end.x + 12, r.position.y + 26), "%d" % roundi(v * 100.0), 13, col)
			elif i == 2:
				u._txt(c, u.f_body, Vector2(r.position.x + 150, r.position.y + 26), "Sí" if world.fullscreen else "No", 15, amber if world.fullscreen else col)
		var x2 := panel.position.x + 18
		for pair in [["W S", "Elegir"], ["A D", "Ajustar"], ["Esc", "Volver"]]:
			x2 += u._keycap(c, Vector2(x2, panel.end.y - 32), pair[0], 0.9) + 6
			u._txt(c, u.f_body, Vector2(x2, panel.end.y - 21), pair[1], 11, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
			x2 += u._tw(u.f_body, pair[1], 11) + 16


func _settings_pointer(pos: Vector2, click: bool) -> void:
	for i in 4:
		var r := _set_rect(i)
		if r.has_point(pos):
			if set_sel != i:
				set_sel = i
				world.play("inv_move", -16.0)
			if click:
				if i < 2:
					var bar := Rect2(r.position.x + 150, r.position.y + 10, 130, 22)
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
