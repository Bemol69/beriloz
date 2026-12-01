extends Node3D
## Ambiente de la zona 2 (pedido 18-11): galerias viejas que no estan en ningun plano. Aqui la ambientacion juega
## con la cabeza del jugador antes que el monstruo:
##  - el "golpe lento cada cuatro segundos" que anoto Opalinski: un latido grave de la roca que nace en la gran
##    caverna (J8) y se oye mas fuerte cuanto mas cerca; los berilos laten con el, en rojo
##  - zumbido de catacumba de fondo; la niebla se espesa y se pone roja hacia el fondo
##  - ruidos lejanos detras del jugador: voces con eco, pasos, cadenas, picotazos, piedras; a veces un susurro
##  - pasos que siguen un instante despues de que el jugador se detiene
##  - la lampara del casco se corta un segundo, de vez en cuando
##  - una lampara de carburo encendida al fondo de la via antigua que se apaga cuando uno se acerca
##  - historia en los muros: mina de 1958, marcas de dias rayadas, frases de los que estuvieron antes, arañazos
##    altos y cascos viejos colgados del techo de la caverna como trofeos

var w
var level
var P
var rng := RandomNumberGenerator.new()
var heart := Vector3.ZERO
var beat_t := 0.0
var golpe: AudioStreamPlayer3D
var drone: AudioStreamPlayer
var pulse: Array = []            # [luz, energia base]
var cryst_mat: StandardMaterial3D
var ev_t := 25.0
var lamp_t := 75.0
var lamp_off := 0.0
var far_lamp: OmniLight3D
var far_snd: AudioStreamPlayer3D
var far_done := false
var was_moving := false
var still_t := 0.0
var mimic_cd := 0.0
var trophies := 0

const BEAT := 4.0


func build(world) -> void:
	w = world
	level = world.level
	P = level.props
	rng.seed = 7202
	heart = level.center(63, 41)
	cryst_mat = StandardMaterial3D.new()
	cryst_mat.albedo_color = Color(0.32, 0.03, 0.04)
	cryst_mat.roughness = 0.08
	cryst_mat.metallic = 0.1
	cryst_mat.emission_enabled = true
	cryst_mat.emission = Color(0.9, 0.08, 0.06)
	cryst_mat.emission_energy_multiplier = 0.2
	_sound_bed()
	_walls_story()
	_trophies()
	_carbide_lamps()
	_veins()
	_far_lamp()


# ------------------------------------------------------------------ SONIDO DE FONDO
func _sound_bed() -> void:
	drone = AudioStreamPlayer.new()
	var ds: AudioStreamWAV = load("res://audio/z2_drone.wav")
	ds.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ds.loop_end = int(ds.get_length() * ds.mix_rate)
	drone.stream = ds
	drone.volume_db = -20.0
	drone.bus = "SFX"
	add_child(drone)
	drone.play()
	golpe = AudioStreamPlayer3D.new()
	golpe.stream = load("res://audio/z2_golpe.wav")
	golpe.unit_size = 22.0
	golpe.max_distance = 160.0
	golpe.volume_db = 4.0
	golpe.bus = "Cueva"
	golpe.position = heart + Vector3(0, 1.0, 0)
	add_child(golpe)


# ------------------------------------------------------------------ MUROS QUE CUENTAN ALGO
## Punto del muro mas cercano desde el centro de una celda en una direccion, a una altura dada.
func _wall(cx: int, cz: int, dir: Vector3, h: float):
	var c: Vector3 = level.center(cx, cz)
	var a := Vector3(c.x, level.floor_y(c.x, c.z) + h, c.z)
	var hit = level.rock_hit(a, a + dir * 8.0)
	return hit


## Frase rayada en la roca: Decal con la textura z2_raya_<key> proyectada sobre el relieve real (un texto plano
## quedaba medio enterrado en las rocas). Si no hay muro en 'dir', prueba las otras tres direcciones.
func _scratch(cx: int, cz: int, dir: Vector3, h: float, key: String, width := 1.6) -> void:
	var hit = null
	for dv in [dir, Vector3(dir.z, 0, -dir.x), Vector3(-dir.z, 0, dir.x), -dir]:
		hit = _wall(cx, cz, dv, h)
		if hit != null:
			dir = dv
			break
	if hit == null:
		return
	var tex: Texture2D = load("res://textures/env/z2_raya_%s.png" % key)
	var dc := Decal.new()
	dc.texture_albedo = tex
	var aspect := float(tex.get_height()) / float(tex.get_width())
	dc.size = Vector3(width, 0.6, width * aspect)
	var right := dir.cross(Vector3.UP).normalized()
	add_child(dc)
	dc.global_transform = Transform3D(Basis(right, -dir, Vector3.DOWN), (hit as Vector3) - dir * 0.05)
	dc.modulate = Color(0.9, 0.88, 0.84)
	dc.albedo_mix = 0.85
	dc.upper_fade = 0.3
	dc.lower_fade = 0.3


func _walls_story() -> void:
	# tablero viejo de la mina anterior en la llegada
	var hit = _wall(5, 5, Vector3.LEFT, 1.8)
	if hit != null:
		level._sign("SOCAVÓN SAN LORENZO\nNIVEL -720 · 1958", (hit as Vector3) + Vector3(0.03, 0, 0), PI * 0.5, Color(0.55, 0.5, 0.42), 40, 0.0012, true, "wall")
	# alguien conto los dias aqui abajo, rayando la roca
	_scratch(5, 5, Vector3.BACK, 1.3, "dias", 1.3)
	_scratch(18, 5, Vector3.FORWARD, 1.6, "luz", 1.9)
	_scratch(33, 5, Vector3.BACK, 1.5, "golpes", 1.6)
	_scratch(18, 16, Vector3.LEFT, 1.4, "nombre", 1.7)
	_scratch(18, 33, Vector3.FORWARD, 1.5, "duerme", 1.7)
	_scratch(9, 26, Vector3.RIGHT, 1.2, "maria", 1.2)
	_scratch(43, 41, Vector3.FORWARD, 1.6, "respirar", 1.8)
	_scratch(60, 16, Vector3.LEFT, 1.5, "poraqui", 1.3)
	# arañazos altos: algo grande rasguño la roca (a 2,4 m del piso)
	for cl in [[Vector2i(33, 22), Vector3.FORWARD], [Vector2i(44, 30), Vector3.RIGHT], [Vector2i(62, 38), Vector3.FORWARD], [Vector2i(20, 45), Vector3.BACK], [Vector2i(50, 30), Vector3.LEFT]]:
		var c: Vector2i = cl[0]
		var hh = _wall(c.x, c.y, cl[1], 2.4)
		if hh == null:
			continue
		var dc := Decal.new()
		dc.texture_albedo = load("res://textures/env/decal_rayas.png")
		dc.size = Vector3(1.2, 0.5, 1.6)
		dc.position = hh
		var dv: Vector3 = cl[1]
		dc.rotation = Vector3(PI * 0.5, atan2(dv.x, dv.z), 0)
		dc.modulate = Color(0.18, 0.15, 0.12)
		dc.albedo_mix = 0.95
		add_child(dc)


# ------------------------------------------------------------------ TROFEOS EN LA CAVERNA
## Cascos viejos colgados del techo de la caverna (J4) con alambre, a distintas alturas, girando apenas.
func _trophies() -> void:
	for k in 9:
		var c: Vector3 = level.center(33, 24) + Vector3(rng.randf_range(-5.0, 5.0), 0, rng.randf_range(-3.5, 3.5))
		var top: float = level.surf(c.x, c.z, 1.0).y - 0.05
		var fy: float = level.floor_y(c.x, c.z)
		if top - fy < 2.2:
			continue
		var y := rng.randf_range(fy + 1.7, top - 0.5)
		var wire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.003
		cm.bottom_radius = 0.003
		cm.height = top - y
		cm.radial_segments = 4
		wire.mesh = cm
		wire.material_override = P.mats["M_steel_dark"]
		wire.position = Vector3(c.x, (top + y) * 0.5, c.z)
		add_child(wire)
		var hm: Node3D = P.spawn("casco", self, Vector3(c.x, y - 0.12, c.z), rng.randf() * TAU)
		hm.rotation.x = PI + rng.randf_range(-0.3, 0.3)        # colgado del barbiquejo, boca abajo
		hm.set_meta("sway", rng.randf() * TAU)
		trophies += 1


# ------------------------------------------------------------------ LAMPARAS DE CARBURO MUERTAS
func _carbide_lamps() -> void:
	for lc in [[Vector2i(10, 5), Vector3.FORWARD], [Vector2i(14, 5), Vector3.BACK], [Vector2i(25, 5), Vector3.FORWARD], [Vector2i(33, 12), Vector3.LEFT],
			[Vector2i(18, 25), Vector3.RIGHT], [Vector2i(30, 34), Vector3.BACK], [Vector2i(44, 33), Vector3.LEFT], [Vector2i(52, 16), Vector3.FORWARD]]:
		var c: Vector2i = lc[0]
		var hit = _wall(c.x, c.y, lc[1], 1.85)
		if hit == null:
			continue
		var dv: Vector3 = lc[1]
		var p: Vector3 = (hit as Vector3) - dv * 0.09
		m_rod(p + Vector3(0, 0.1, 0), (hit as Vector3) + Vector3(0, 0.1, 0) + dv * 0.03, 0.004)
		P.spawn("farol", self, p - Vector3(0, 0.12, 0), atan2(dv.x, dv.z))


func m_rod(a: Vector3, b: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = 5
	mi.mesh = cm
	mi.material_override = P.mats["M_steel_dark"]
	add_child(mi)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)


# ------------------------------------------------------------------ VETAS DE BERILO QUE LATEN
func _veins() -> void:
	var xs: Array = []
	var spots := [Vector2i(60, 38), Vector2i(66, 40), Vector2i(61, 45), Vector2i(65, 44), Vector2i(63, 36), Vector2i(58, 42),
			Vector2i(54, 42), Vector2i(50, 42), Vector2i(63, 50), Vector2i(57, 56), Vector2i(62, 57)]
	for sp in spots:
		var c: Vector3 = level.center(sp.x, sp.y)
		for k in 7:
			var dir := Vector3(cos(k * 0.9 + sp.x), 0, sin(k * 0.9 + sp.y)).normalized()
			var fy: float = level.floor_y(c.x, c.z)
			var a := Vector3(c.x, fy + rng.randf_range(0.1, 1.6), c.z)
			var hit = level.rock_hit(a, a + dir * 7.0)
			if hit == null:
				continue
			var s := rng.randf_range(0.02, 0.06)
			var ln := s * rng.randf_range(3.0, 6.0)
			var out := (-dir + Vector3(0, rng.randf_range(-0.2, 0.5), 0)).normalized()
			var b := Basis.looking_at(out, Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(s, ln, s))
			xs.append(Transform3D(b, (hit as Vector3) + out * ln * 0.3))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.12, 0.08)
		l.light_energy = 0.22
		l.omni_range = 4.0
		l.light_volumetric_fog_energy = 0.5
		l.position = c + Vector3(0, level.floor_y(c.x, c.z) - c.y + 1.0, 0)
		add_child(l)
		pulse.append([l, 0.22])
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = cryst_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ------------------------------------------------------------------ LA LAMPARA DEL FONDO DE LA VIA ANTIGUA
func _far_lamp() -> void:
	var c: Vector3 = level.center(29, 5)
	var fy: float = level.floor_y(c.x, c.z)
	var lp := Vector3(c.x, fy + 0.15, c.z + 0.5)
	P.spawn("farol", self, lp, 0.6)
	far_lamp = OmniLight3D.new()
	far_lamp.light_color = Color(1.0, 0.78, 0.45)
	far_lamp.light_energy = 1.6
	far_lamp.omni_range = 6.0
	far_lamp.shadow_enabled = true
	far_lamp.position = lp + Vector3(0, 0.3, 0)
	add_child(far_lamp)
	far_snd = AudioStreamPlayer3D.new()
	var ls: AudioStreamWAV = load("res://audio/z2_lampara.wav")
	ls.loop_mode = AudioStreamWAV.LOOP_FORWARD
	ls.loop_end = int(ls.get_length() * ls.mix_rate)
	far_snd.stream = ls
	far_snd.unit_size = 2.0
	far_snd.max_distance = 14.0
	far_snd.volume_db = -8.0
	far_snd.position = far_lamp.position
	add_child(far_snd)
	far_snd.play()


# ------------------------------------------------------------------ CADA CUADRO
func tick(d: float) -> void:
	if w == null or w.dead:
		return
	var pp: Vector3 = w.player.global_position
	var dh: float = pp.distance_to(heart)
	# el golpe de la roca cada 4 s; los berilos laten con el
	beat_t += d
	if beat_t >= BEAT:
		beat_t -= BEAT
		golpe.pitch_scale = rng.randf_range(0.95, 1.02)
		golpe.play()
		if dh < 18.0:
			w.player.shake(0.12 * (1.0 - dh / 18.0))
	var k := exp(-beat_t * 3.0)
	cryst_mat.emission_energy_multiplier = 0.15 + 0.9 * k
	for pl in pulse:
		(pl[0] as OmniLight3D).light_energy = float(pl[1]) * (0.4 + 1.8 * k)
	# la niebla se espesa y enrojece hacia el corazon
	var near := clampf(1.0 - (dh - 10.0) / 45.0, 0.0, 1.0)
	w.env.volumetric_fog_density = lerpf(0.016, 0.034, near)
	w.env.volumetric_fog_albedo = Color(0.58, 0.58, 0.58).lerp(Color(0.55, 0.16, 0.12), near * near)
	# cascos colgados que giran apenas
	for hm in get_children():
		if hm.has_meta("sway"):
			(hm as Node3D).rotation.y += sin(w.time * 0.4 + float(hm.get_meta("sway"))) * d * 0.15
	var chasing: bool = w.mon_state in ["VUELA", "PERSIGUE", "ATACA", "FLANQUEA", "SABOREA"]
	# ruidos lejanos detras del jugador
	ev_t -= d
	if ev_t <= 0.0:
		ev_t = rng.randf_range(22.0, 48.0)
		if not chasing:
			_distant_event(pp)
	# pasos que siguen un momento despues de que uno se detiene
	mimic_cd -= d
	var moving: bool = w.player.real_hs > 1.0
	if moving:
		still_t = 0.0
	else:
		still_t += d
	if was_moving and not moving and mimic_cd <= 0.0 and not chasing and rng.randf() < 0.3:
		mimic_cd = 40.0
		_mimic_steps(pp)
	was_moving = moving
	# la lampara del casco se corta un segundo, de vez en cuando
	lamp_t -= d
	if lamp_off > 0.0:
		lamp_off -= d
		if lamp_off <= 0.0 and w.hiding == null:
			w.player.lamp.visible = true
			w.play("click", -12.0, 0.8)
	elif lamp_t <= 0.0:
		lamp_t = rng.randf_range(80.0, 150.0)
		if w.player.lamp.visible and not chasing and w.hiding == null:
			lamp_off = rng.randf_range(0.9, 1.6)
			w.player.lamp.visible = false
			w.play("chispa", -10.0, 0.9)
	# la lampara de carburo del fondo se apaga cuando uno se acerca
	if not far_done and far_lamp != null and pp.distance_to(far_lamp.global_position) < 11.0:
		far_done = true
		var tw := create_tween()
		tw.tween_property(far_lamp, "light_energy", 0.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(far_snd, "volume_db", -60.0, 0.5)
		tw.tween_callback(func():
			far_snd.stop()
			w.play3d("z2_susurro", far_lamp.global_position, -6.0, 0.9, 6.0))


## Un ruido 18-35 m detras del jugador, en una galeria abierta (voces, pasos, cadenas, picotazos o piedras).
func _distant_event(pp: Vector3) -> void:
	var fwd: Vector3 = -w.player.cam.global_transform.basis.z
	fwd.y = 0.0
	var best := Vector3.ZERO
	for i in 30:
		var c: Vector2i = level.open_cells[rng.randi() % level.open_cells.size()]
		var p: Vector3 = level.center(c.x, c.y)
		var dd := Vector2(p.x - pp.x, p.z - pp.z)
		if dd.length() < 18.0 or dd.length() > 35.0:
			continue
		if Vector3(dd.x, 0, dd.y).normalized().dot(fwd.normalized()) > -0.2:
			continue
		best = Vector3(p.x, level.floor_y(p.x, p.z) + 1.2, p.z)
		break
	if best == Vector3.ZERO:
		return
	var pick := rng.randi() % 5
	match pick:
		0:
			w.play3d("z2_voces", best, -2.0, rng.randf_range(0.9, 1.0), 14.0)
		1:
			w.play3d("z2_pasos", best, -4.0, 1.0, 12.0)
		2:
			w.play3d("z2_cadenas", best, -6.0, rng.randf_range(0.85, 1.0), 12.0)
		3:
			for j in 3:
				get_tree().create_timer(j * 1.1).timeout.connect(func(): w.play3d("golpes_metal", best, -10.0, rng.randf_range(1.4, 1.6), 12.0))
		4:
			w.play3d("rocas_caen", best, -6.0, 0.8, 14.0)


func _mimic_steps(pp: Vector3) -> void:
	var back: Vector3 = w.player.cam.global_transform.basis.z
	back.y = 0.0
	var p: Vector3 = pp + back.normalized() * 3.5 + Vector3(0, 0.1, 0)
	var surf: String = "rock"
	for j in 2:
		get_tree().create_timer(0.45 + j * 0.55).timeout.connect(func():
			if w.player.real_hs < 0.5:
				w.play3d("step_" + surf, p, -9.0, 0.92, 6.0))
