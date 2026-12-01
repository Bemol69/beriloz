extends Node3D
## Ambiente del nivel -640 (pedido 18-11): lo que hace que la faena se sienta usada y recien abandonada.
##  - polvo en suspension que se ve en el haz de las luminarias; mas denso tras la puerta de la galeria 7
##  - una gotera sobre un balde que alguien puso, y otro balde al lado que ya rebalso
##  - sensores fijos de gas: pantalla apagada sin energia; al volver la luz marcan normal, salvo el de la G7
##  - manga de ventilacion parchada con cinta y una rotura que aletea y silba cuando corre el aire
##  - crujidos de roca con polvo y piedrecillas que caen del techo justo donde suena
##  - el aire del ventilador: silencio pesado sin energia, rumor que sube cuando arranca

var m                       # mine640.gd
var level
var P
var rng := RandomNumberGenerator.new()
var t := 0.0
var powered := false

var sensors: Array = []     # [pantalla Label3D, led, luz, alto (bool)]
var flap: Node3D
var whistle: AudioStreamPlayer3D
var vent_amb: AudioStreamPlayer
var creak_t := 40.0
var drips: Array = []       # [gota MeshInstance3D, desde, hasta, periodo, fase, onda MeshInstance3D, ultimo ciclo]
var pdust: GPUParticles3D   # polvo que acompana al jugador (world.gd)

const G7_DUST := Rect2(62.0, 106.0, 11.0, 10.0)     # tras la puerta de la galeria 7 (x, z)
const FRENTE_DUST := Rect2(22.0, 104.0, 20.0, 14.0)


func build(mm) -> void:
	m = mm
	level = mm.level
	P = mm.P
	rng.seed = 18112026
	_light_dust()
	_g7_haze()
	_buckets(Vector3(82.0, 0, 88.0))
	_sensors()
	_duct_damage()
	_air()
	_clutter()


# ------------------------------------------------------------------ POLVO EN LOS HACES
func _light_dust() -> void:
	# bajo una de cada dos luminarias: una nube fina de polvo. Las particulas se sombrean por vertice, asi que
	# sin energia no se ven (salvo con la lampara del casco) y al volver la luz aparecen dentro del cono
	var i := 0
	for pl in m.plights:
		var l: SpotLight3D = pl[0]
		l.light_volumetric_fog_energy = 1.0
		i += 1
		if i % 2 == 1:
			continue
		var p: Vector3 = pl[2]
		var fy: float = level.floor_y(p.x, p.z)
		var h: float = (p.y - fy) * 0.5
		var dn: GPUParticles3D = m.dust_node(Vector3(1.1, h * 0.85, 1.1), 42)
		dn.position = Vector3(p.x, fy + h, p.z)
		add_child(dn)


func _g7_haze() -> void:
	# polvo de la tronadura que todavia no se asienta: niebla volumetrica local, calida, y particulas mas densas
	for r in [G7_DUST, FRENTE_DUST]:
		var rr: Rect2 = r
		var fv := FogVolume.new()
		fv.size = Vector3(rr.size.x, 3.6, rr.size.y)
		var fm := FogMaterial.new()
		fm.density = 0.07
		fm.albedo = Color(0.78, 0.7, 0.6)
		fm.height_falloff = 0.25
		fm.edge_fade = 0.35
		fv.material = fm
		var c := rr.get_center()
		fv.position = Vector3(c.x, level.floor_y(c.x, c.y) + 1.6, c.y)
		add_child(fv)
		var dn: GPUParticles3D = m.dust_node(Vector3(rr.size.x * 0.5, 1.5, rr.size.y * 0.5), 260)
		dn.position = fv.position
		add_child(dn)


# ------------------------------------------------------------------ GOTERA Y BALDES
func _water_mat() -> StandardMaterial3D:
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(0.11, 0.1, 0.08)
	w.roughness = 0.04
	w.metallic_specular = 0.9
	return w


func _soft_tex() -> GradientTexture2D:
	# mancha de borde difuso e irregular (charco)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.55, Color(1, 1, 1, 0.8))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	return gt


func _disc(r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.004
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _buckets(near: Vector3) -> void:
	# una filtracion del techo: alguien puso un balde debajo y otro al lado ya rebalso. Van contra el muro oeste
	var base: Vector3 = m.wall_at(near, Vector3.LEFT, 0.42, 0.3)
	var fy: float = level.floor_y(base.x, base.z)
	var a := Vector3(base.x, fy, base.z)
	var b := Vector3(base.x + 0.08, fy, base.z + 0.4)
	m._sp("balde", a, rng.randf() * TAU)
	m._sp("balde", b, rng.randf() * TAU)
	var wm := _water_mat()
	# el de la gotera, a medio llenar (radio interior a esa altura ~12,6 cm)
	_disc(0.124, a + Vector3(0, 0.15, 0), wm)
	# el rebalsado: agua al borde, un hilo que cae por el costado y el charco en el piso
	_disc(0.136, b + Vector3(0, 0.255, 0), wm)
	var sheet := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.25)
	sheet.mesh = qm
	var sm := wm.duplicate() as StandardMaterial3D
	sm.albedo_color = Color(0.2, 0.18, 0.15, 0.55)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.material_override = sm
	add_child(sheet)
	sheet.position = b + Vector3(0.13, 0.13, 0.0)
	sheet.rotation = Vector3(0, PI * 0.5, 0.06)
	# lamina del charco: plano oscuro y brillante sobre la mancha
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.95, 0.6)
	var pmi := MeshInstance3D.new()
	pmi.mesh = pm
	var pmat := wm.duplicate() as StandardMaterial3D
	pmat.albedo_color = Color(0.07, 0.06, 0.05, 0.85)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_texture = _soft_tex()
	pmi.material_override = pmat
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pmi)
	pmi.position = Vector3(b.x + 0.33, level.floor_y(b.x + 0.33, b.z - 0.05) + 0.03, b.z - 0.05)
	pmi.rotation.y = 0.35
	# tierra mojada alrededor (proyectada: sigue las piedras del piso)
	var wet := Decal.new()
	wet.texture_albedo = _soft_tex()
	wet.modulate = Color(0.16, 0.12, 0.09)
	wet.albedo_mix = 0.9
	wet.size = Vector3(1.5, 0.4, 1.0)
	wet.upper_fade = 0.2
	wet.lower_fade = 0.2
	add_child(wet)
	wet.position = Vector3(b.x + 0.3, fy + 0.05, b.z - 0.08)
	wet.rotation.y = 0.35
	# la mancha de humedad en el techo de donde baja la gota
	var cy: float = m.ceil_at(a.x, a.z)
	var cd: Decal = m._decal("decal_humedad", Vector3(a.x, cy, a.z), Vector3(0.9, 0.4, 0.9), Vector3(PI, 0, 0), 0.85, Color(0.55, 0.5, 0.42))
	cd.reparent(self)
	_add_drip(Vector3(a.x, cy - 0.03, a.z), a.y + 0.15, 1.7, 0.0)
	_add_drip(Vector3(b.x, cy - 0.03, b.z), b.y + 0.255, 2.9, 0.8)


func _add_drip(top: Vector3, water_y: float, period: float, phase: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.006
	sm.height = 0.018
	sm.radial_segments = 8
	sm.rings = 4
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.7, 0.75, 0.78, 0.75)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.03
	var g := MeshInstance3D.new()
	g.mesh = sm
	g.material_override = gm
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	# onda: anillo que se abre en la superficie al caer la gota
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 16
	tm.ring_segments = 4
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.75, 0.75, 0.72, 0.5)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.roughness = 0.05
	var ring := MeshInstance3D.new()
	ring.mesh = tm
	ring.material_override = rmat
	ring.visible = false
	add_child(ring)
	ring.position = Vector3(top.x, water_y + 0.003, top.z)
	drips.append([g, top, water_y, period, phase, ring, -1])


func _tick_drips(w, pp: Vector3) -> void:
	for dr in drips:
		var g: MeshInstance3D = dr[0]
		var top: Vector3 = dr[1]
		var wy: float = dr[2]
		var per: float = dr[3]
		var ring: MeshInstance3D = dr[5]
		var near := pp.distance_to(top) < 26.0
		g.visible = near
		if not near:
			ring.visible = false
			continue
		var ph := fmod(t + float(dr[4]), per)
		var cyc := int(floor((t + float(dr[4])) / per))
		var fall := sqrt(2.0 * (top.y - wy) / 9.8)
		var hang := per - fall                            # la gota crece colgada del techo y luego cae
		if ph < hang:
			g.position = top
			g.scale = Vector3.ONE * lerpf(0.3, 1.0, ph / hang)
		else:
			var tf := ph - hang
			g.scale = Vector3(0.8, 1.4, 0.8)
			g.position = top + Vector3(0, -0.5 * 9.8 * tf * tf, 0)
		# impacto: suena y abre una onda (una vez por ciclo)
		if ph < 0.45 and int(dr[6]) != cyc and cyc > 0:
			dr[6] = cyc
			w.play3d("gota_casco_%d" % rng.randi_range(1, 4), Vector3(top.x, wy, top.z), -15.0, rng.randf_range(0.62, 0.72), 2.0)
		if ph < 0.45:
			ring.visible = true
			var k := ph / 0.45
			ring.scale = Vector3(0.015 + k * 0.1, 0.004, 0.015 + k * 0.1)
			(ring.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - k)
		else:
			ring.visible = false


# ------------------------------------------------------------------ SENSORES DE GAS
func _sensors() -> void:
	# sensores fijos en el muro a 1,7 m: sin energia la pantalla esta negra. El de la puerta de la G7 marca
	# monoxido alto (humos de la tronadura que no se ventilaron)
	var spots := [
		[Vector3(84.0, 0, 29.45), Vector3.RIGHT, false, 2.05],
		[Vector3(82.0, 0, 72.5), Vector3.LEFT, false],
		[Vector3(82.0, 0, 96.0), Vector3.RIGHT, false],
		[Vector3(74.3, 0, 111.0), Vector3.FORWARD, true],
	]
	for s in spots:
		var p0: Vector3 = s[0]
		var dir: Vector3 = s[1]
		var fy: float = level.floor_y(p0.x, p0.z)
		var hh: float = s[3] if s.size() > 3 else 1.7
		var wp: Vector3 = m.wall_at(p0, dir, 0.05, hh)
		var rot := atan2(dir.x, dir.z)
		var n: Node3D = m._sp("sensor_gas", Vector3(wp.x, fy + hh, wp.z), rot)
		var lb := Label3D.new()
		lb.text = ""
		lb.font_size = 40
		lb.pixel_size = 0.00045
		lb.outline_size = 0
		lb.modulate = Color(0.55, 1.0, 0.62)
		lb.line_spacing = -6.0
		lb.position = Vector3(0, 0.06, 0.0515)
		lb.double_sided = false
		n.add_child(lb)
		var scr := MeshInstance3D.new()
		var sq := QuadMesh.new()
		sq.size = Vector2(0.14, 0.072)
		scr.mesh = sq
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.02, 0.025, 0.02)
		smat.roughness = 0.15
		scr.material_override = smat
		scr.position = Vector3(0, 0.06, 0.0508)
		n.add_child(scr)
		var ls := SphereMesh.new()
		ls.radius = 0.007
		ls.height = 0.014
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(0.1, 0.1, 0.1)
		lm.emission_enabled = false
		var led := MeshInstance3D.new()
		led.mesh = ls
		led.material_override = lm
		led.position = Vector3(0.06, -0.06, 0.05)
		n.add_child(led)
		var ol := OmniLight3D.new()
		ol.light_color = Color(0.5, 1.0, 0.6)
		ol.light_energy = 0.0
		ol.omni_range = 0.35
		ol.position = Vector3(0, 0.06, 0.12)
		n.add_child(ol)
		m._inter(n, Vector3(0.22, 0.32, 0.12), Vector3(0, 0, 0), {"kind": "examine", "name": "Mirar el sensor de gas",
				"text": "Sensor fijo de gases: CO, O₂ y CH₄. Manda la lectura a la sala de control por la red.\nSin energía la pantalla queda negra y no avisa nada.", "snd": "papel"}, false)
		sensors.append([lb, led, ol, bool(s[2])])


func _tick_sensors() -> void:
	if not powered:
		return
	for s in sensors:
		var lb: Label3D = s[0]
		var lm: StandardMaterial3D = (s[1] as MeshInstance3D).material_override
		if bool(s[3]):
			var on := fmod(t, 1.0) < 0.55
			lb.text = "O2   20.4 %%\nCO   %d ppm  ALTO\nCH4   0.0 %%" % (46 + int(fmod(t * 0.37, 3.0)))
			lb.modulate = Color(1.0, 0.72, 0.2) if on else Color(1.0, 0.72, 0.2, 0.35)
			lm.emission = Color(1.0, 0.15, 0.08)
			lm.emission_energy_multiplier = 4.0 if on else 0.2
			(s[2] as OmniLight3D).light_color = Color(1.0, 0.6, 0.2)
		else:
			lb.text = "O2   20.9 %\nCO   0 ppm\nCH4   0.0 %"
			lm.emission = Color(0.2, 1.0, 0.3)
			lm.emission_energy_multiplier = 2.5 if fmod(t, 4.0) < 0.12 else 1.0


# ------------------------------------------------------------------ MANGA DE VENTILACION
func _duct_damage() -> void:
	# tramo del ducto en la galeria de transporte, cerca de la estacion: dos parches de cinta en X y una rotura
	# con una solapa de tela que aletea cuando el ventilador empuja aire
	if m.duct_pts.is_empty():
		return
	var best: Array = m.duct_pts[0]
	var bd := 1e9
	for dp in m.duct_pts:
		var d: float = (dp[0] as Vector3).distance_to(Vector3(81.0, 3.0, 44.0))
		if d < bd:
			bd = d
			best = dp
	var c: Vector3 = best[0]
	var yaw: float = best[1]
	var ax := Vector3(cos(yaw), 0, -sin(yaw))         # eje del ducto
	var sd := Vector3(-ax.z, 0, ax.x)                 # costado
	# que costado mira al centro de la galeria (el que ve el jugador)
	var to_mid := Vector3(level.cell_of(c).x * level.CELL + level.CELL * 0.5, 0, level.cell_of(c).y * level.CELL + level.CELL * 0.5) - c
	if sd.dot(to_mid) < 0.0:
		sd = -sd
		ax = -ax                                      # base derecha: los quads miran hacia afuera
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.5, 0.51, 0.5)
	tape.roughness = 0.45
	tape.metallic = 0.4
	var R := 0.259
	for off in [-0.9, 0.55]:
		var pc: Vector3 = c + ax * off + sd * R
		for ang in [0.6, -0.6]:
			var strip := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.3, 0.05, 0.003)
			strip.mesh = bm
			strip.material_override = tape
			add_child(strip)
			strip.global_transform = Transform3D(Basis(ax, Vector3.UP, sd).orthonormalized().rotated(sd, ang), pc)
	# rotura: hueco oscuro y la solapa colgando de su borde de arriba
	var hole := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(0.2, 0.13)
	hole.mesh = hq
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.0, 0.0, 0.0)
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.material_override = hm
	add_child(hole)
	var hp: Vector3 = c - ax * 0.15 + sd * (R + 0.002) + Vector3(0, -0.06, 0)
	hole.global_transform = Transform3D(Basis(ax, Vector3.UP, sd), hp)
	flap = Node3D.new()
	add_child(flap)
	flap.global_transform = Transform3D(Basis(ax, Vector3.UP, sd), hp + Vector3(0, 0.065, 0.0) + sd * 0.004)
	var fm := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.21, 0.14)
	fm.mesh = fq
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.11, 0.115, 0.12)
	cm.roughness = 0.85
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.material_override = cm
	fm.position = Vector3(0, -0.07, 0)
	flap.add_child(fm)
	flap.set_meta("b0", flap.basis)
	whistle = m._emitter("viento_grieta", hp, -80.0, 14.0, 2.3)
	whistle.reparent(self)


func _tick_flap(d: float) -> void:
	if flap == null:
		return
	var fs: float = m.fan_speed
	# con aire la solapa se infla hacia afuera y tiembla; sin aire cuelga casi pegada
	var ang := 0.06 + fs * (0.55 + 0.18 * sin(t * 21.0) + 0.1 * sin(t * 33.0 + 1.3) + 0.08 * sin(t * 7.0))
	flap.basis = (flap.get_meta("b0") as Basis).rotated((flap.get_meta("b0") as Basis).x, -ang)
	if whistle != null:
		whistle.volume_db = lerpf(-80.0, -19.0 + 2.0 * sin(t * 0.8), clampf(fs * 1.4, 0.0, 1.0))
		whistle.pitch_scale = 1.9 + fs * 0.5 + 0.05 * sin(t * 1.7)
	var _u = d


# ------------------------------------------------------------------ AIRE DEL VENTILADOR
func _air() -> void:
	# el ventilador se oye de lejos (antes solo a 30 m) y el rumor del aire en las galerias aparece con el
	if m.fan_snd != null:
		m.fan_snd.max_distance = 90.0
		m.fan_snd.unit_size = 6.0
	var s: AudioStream = load("res://audio/amb_vent.wav")
	if s is AudioStreamWAV:
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = int(s.get_length() * (s as AudioStreamWAV).mix_rate)
	vent_amb = AudioStreamPlayer.new()
	vent_amb.stream = s
	vent_amb.volume_db = -80.0
	vent_amb.bus = "SFX"
	add_child(vent_amb)


func power(_w) -> void:
	powered = true
	for s in sensors:
		(s[1] as MeshInstance3D).material_override.emission_enabled = true
		(s[2] as OmniLight3D).light_energy = 0.03
	if vent_amb != null:
		vent_amb.play()


# ------------------------------------------------------------------ CRUJIDOS DE ROCA
func _creak(w, pp: Vector3) -> void:
	# un punto del techo a 3-7 m del jugador, en galeria abierta (no sobre el pique ni sobre el agua)
	for tries in 8:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.0, 7.0)
		var q := pp + Vector3(cos(a), 0, sin(a)) * r
		var c: Vector2i = level.cell_of(q)
		if not level.is_open(c.x, c.y) or level.water_depth(q) > 0.02:
			continue
		if not (level.type_at(q) in level.SHOT or level.type_at(q) in ["F", "."]):
			continue
		var cy: float = m.ceil_at(q.x, q.z)
		var fy: float = level.floor_y(q.x, q.z)
		if cy - fy < 2.0:
			continue
		var top := Vector3(q.x, cy - 0.05, q.z)
		w.play3d("roca_desarma", top, -9.0, rng.randf_range(0.42, 0.55), 5.0)
		get_tree().create_timer(0.5).timeout.connect(func(): w.play3d("grava_cae", Vector3(q.x, fy + 0.3, q.z), -14.0, rng.randf_range(0.9, 1.1), 3.0))
		_falling_dust(top, cy - fy)
		if r < 4.5:
			w.player.shake(0.12)
		return


func _falling_dust(top: Vector3, h: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.25, 0.02, 0.25)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.4
	pm.gravity = Vector3(0, -1.6, 0)
	pm.damping_min = 0.2
	pm.damping_max = 0.6
	pm.scale_min = 1.0
	pm.scale_max = 3.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.6))
	var stx := CurveTexture.new()
	stx.curve = sc
	pm.scale_curve = stx
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.0))
	cr.add_point(0.1, Color(1, 1, 1, 0.4))
	cr.set_color(cr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	pm.color_ramp = ct
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = m.soft_particle_mat(Color(0.72, 0.66, 0.58, 0.5), 0.05)[1]
	p.amount = 70
	p.lifetime = 2.6
	p.explosiveness = 0.35
	p.one_shot = true
	p.visibility_aabb = AABB(Vector3(-1.5, -h - 0.5, -1.5), Vector3(3, h + 1.0, 3))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = top
	add_child(p)
	p.emitting = true
	# piedrecillas: caen libres y duran justo lo que tardan en llegar al piso
	var pr := ParticleProcessMaterial.new()
	pr.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pr.emission_box_extents = Vector3(0.15, 0.01, 0.15)
	pr.direction = Vector3(0, -1, 0)
	pr.initial_velocity_min = 0.0
	pr.initial_velocity_max = 0.3
	pr.gravity = Vector3(0, -9.8, 0)
	pr.scale_min = 0.5
	pr.scale_max = 1.4
	# piedrecillas con forma de roca (la misma malla irregular de los bolones, a 1 cm), no cajitas
	var bm: Mesh = m.level.boulder_mesh(7)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.42, 0.38, 0.33)
	rm.roughness = 0.95
	pr.scale_min = 0.006
	pr.scale_max = 0.016
	pr.angle_min = 0.0
	pr.angle_max = 360.0
	pr.angular_velocity_min = -400.0
	pr.angular_velocity_max = 400.0
	pr.particle_flag_rotate_y = true
	bm = bm.duplicate()
	for si in bm.get_surface_count():
		bm.surface_set_material(si, rm)
	var stones := GPUParticles3D.new()
	stones.process_material = pr
	stones.draw_pass_1 = bm
	stones.amount = 9
	stones.lifetime = sqrt(2.0 * maxf(h - 0.05, 0.5) / 9.8)
	stones.explosiveness = 0.6
	stones.one_shot = true
	stones.visibility_aabb = p.visibility_aabb
	stones.position = top
	add_child(stones)
	stones.emitting = true
	get_tree().create_timer(4.0).timeout.connect(func():
		p.queue_free()
		stones.queue_free())


# ------------------------------------------------------------------ CADA CUADRO
func tick(d: float, w, pp: Vector3) -> void:
	t += d
	_tick_drips(w, pp)
	_tick_sensors()
	_tick_flap(d)
	if vent_amb != null and powered:
		var fs: float = m.fan_speed
		vent_amb.volume_db = lerpf(-60.0, -23.0, fs)
		vent_amb.pitch_scale = 0.55 + 0.45 * fs
	# polvo del jugador: mas denso tras la tronadura
	if pdust == null:
		for c in w.player.get_children():
			if c is GPUParticles3D:
				pdust = c
				pdust.amount = 240
				break
	if pdust != null:
		var in_blast := G7_DUST.grow(1.0).has_point(Vector2(pp.x, pp.z)) or FRENTE_DUST.grow(1.0).has_point(Vector2(pp.x, pp.z))
		pdust.amount_ratio = move_toward(pdust.amount_ratio, 1.0 if in_blast else 0.45, d * 0.3)
	if "crujido" in w.args and creak_t > 3.0:          # prueba: forzar un crujido pronto
		creak_t = 2.0
	if w.mode == "play":
		creak_t -= d
		if creak_t <= 0.0:
			creak_t = rng.randf_range(45.0, 110.0)
			_creak(w, pp)
			if "crujido" in w.args:
				print("PRUEBA crujido en ", pp)


# ------------------------------------------------------------------ MATERIAL DE FAENA (pedido 18-11: mas vida)
## Lo que queda tirado en una mina que se trabaja: tubos de recambio apilados sobre polines contra el muro,
## un atado de pernos de anclaje con sus planchuelas y tuercas sueltas que se cayeron al fortificar.
func _clutter() -> void:
	_pipe_stack(81.5, 78.0, Vector3.LEFT)
	_pipe_stack(81.0, 55.5, Vector3.RIGHT)
	_bolt_bundle(82.0, 84.5, Vector3.RIGHT)
	_bolt_bundle(81.0, 47.0, Vector3.LEFT)
	_loose_hardware(Vector3(81.4, 0, 61.5), 7)
	_loose_hardware(Vector3(82.3, 0, 83.6), 6)
	_loose_hardware(Vector3(80.6, 0, 40.5), 5)


func _box_at(size: Vector3, xf: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = xf
	add_child(mi)
	return mi


func _solid(size: Vector3, xf: Transform3D) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.transform = xf
	add_child(sb)


## Pila 3-2-1 de tubos de 3 m con brida sobre dos polines, paralela al muro del lado 'side' de la galeria.
func _pipe_stack(cx: float, z: float, side: Vector3) -> void:
	var wx: float = m.wall_at(Vector3(cx, 0, z), side, 0.0, 0.3).x
	var x: float = wx - side.x * 0.45                      # centro de la pila a 45 cm del muro
	var fy: float = level.floor_y(x, z)
	for dz in [-1.6, 0.0, 1.6]:
		fy = maxf(fy, level.floor_y(x, z + dz))
	var wood: Material = level.mats["wood_old"]
	for dz in [-1.0, 1.0]:
		_box_at(Vector3(0.75, 0.09, 0.11), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), Vector3(x, fy + 0.045, z + dz)), wood)
	var mat: Material = P.pipe_paint([Color(0.55, 0.45, 0.22), Color(0.3, 0.38, 0.45)][rng.randi() % 2], false, 1.6)
	var R := 0.095                                         # radio de la brida
	var rows := [[-2.0, -0.0, 2.0], [-1.0, 1.0], [0.0]]
	for li in rows.size():
		for k in rows[li]:
			var p := Vector3(x + float(k) * R, fy + 0.09 + R + li * R * 1.732, z + rng.randf_range(-0.06, 0.06))
			P.spawn("tubo", self, p, PI * 0.5 + rng.randf_range(-0.015, 0.015), {"M_steel": mat}, Vector3(3.0, 1.0, 1.0))
	_solid(Vector3(0.62, 0.62, 3.1), Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.31, z)))


## Atado de seis pernos de anclaje (barra helicoidal de 1,8 m) amarrados con alambre, apoyado en el piso junto
## al muro, con planchuelas apiladas al lado.
func _bolt_bundle(cx: float, z: float, side: Vector3) -> void:
	var wx: float = m.wall_at(Vector3(cx, 0, z), side, 0.0, 0.2).x
	var x: float = wx - side.x * 0.3
	var fy: float = maxf(level.floor_y(x, z - 0.9), level.floor_y(x, z + 0.9))
	var steel: Material = P.textured("rust", Color(0.5, 0.42, 0.36), 0.75, 0.6, 3.0)
	for k in 6:
		var o := Vector3((k % 3 - 1) * 0.026, 0.014 + int(k / 3) * 0.024, 0)
		m._rod(self, Vector3(x, fy, z - 0.9) + o, Vector3(x, fy, z + 0.9) + o + Vector3(0, 0.01, 0), 0.011, steel, 6)
	for dz in [-0.5, 0.5]:
		m._rod(self, Vector3(x - 0.05, fy + 0.03, z + dz), Vector3(x + 0.05, fy + 0.03, z + dz), 0.03, P.mats["M_steel_dark"], 6)
	var pf: float = level.floor_y(x - side.x * 0.35, z + 1.25)
	for k in 5:
		_box_at(Vector3(0.15, 0.006, 0.15), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(x - side.x * 0.35, pf + 0.003 + k * 0.0065, z + 1.25)), steel)


## Tuercas, golillas y algun perno corto tirados en el piso (se cayeron al fortificar)
func _loose_hardware(c: Vector3, n: int) -> void:
	var steel: Material = P.textured("rust", Color(0.55, 0.47, 0.4), 0.7, 0.65, 4.0)
	for i in n:
		var p := c + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var fy: float = level.floor_y(p.x, p.z)
		var kind := rng.randi() % 3
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		if kind == 0:                       # tuerca hexagonal de 22 mm
			cm.top_radius = 0.019
			cm.bottom_radius = 0.019
			cm.height = 0.018
			cm.radial_segments = 6
			mi.position = Vector3(p.x, fy + 0.009, p.z)
			mi.rotation.y = rng.randf() * TAU
		elif kind == 1:                     # golilla
			cm.top_radius = 0.024
			cm.bottom_radius = 0.024
			cm.height = 0.004
			cm.radial_segments = 14
			mi.position = Vector3(p.x, fy + 0.002, p.z)
		else:                               # perno corto acostado
			cm.top_radius = 0.009
			cm.bottom_radius = 0.009
			cm.height = 0.16
			cm.radial_segments = 8
			mi.position = Vector3(p.x, fy + 0.009, p.z)
			mi.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
		mi.mesh = cm
		mi.material_override = steel
		add_child(mi)
