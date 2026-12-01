extends Node3D
## Picota moderna en primera persona: Q la guarda o la saca, clic izquierdo da un golpe.
## El golpe es fisico: alza, baja y en el instante del impacto se lanza un rayo desde la camara.
## Las rocas sueltas (meta "inter" kind "rock") pierden resistencia, tiemblan, sueltan polvo y al final se parten.

var world
var cam: Camera3D
var model: Node3D
var out := false             # en la mano
var swing_t := -1.0          # -1 sin golpe; 0..SW tiempo dentro del golpe
var hit_done := false
var bob := 0.0
var dust_mat: StandardMaterial3D
# golpe de picota real en 5 claves (posicion de la mano, giro): reposo -> alzada sobre el hombro derecho
# (anticipacion lenta) -> mitad del arco -> impacto con la punta hacia abajo (rapido) -> rebote -> reposo
const KEYS := [
	[0.00, Vector3(0.34, -0.50, -0.50), Vector3(-0.55, 0.0, 0.42)],
	[0.30, Vector3(0.30, 0.02, -0.18), Vector3(1.15, -0.15, 0.45)],
	[0.37, Vector3(0.20, -0.06, -0.52), Vector3(0.0, -0.05, 0.25)],
	[0.42, Vector3(0.06, -0.36, -0.60), Vector3(-1.38, 0.0, 0.06)],
	[0.50, Vector3(0.08, -0.31, -0.57), Vector3(-1.18, 0.0, 0.08)],
	[0.80, Vector3(0.34, -0.50, -0.50), Vector3(-0.55, 0.0, 0.42)],
]
const SW := 0.80             # duracion total del golpe
const HIT_AT := 0.42         # instante del impacto
const REST_P := Vector3(0.34, -0.50, -0.50)
const REST_R := Vector3(-0.55, 0.0, 0.42)

# (01-12) Quest 3: la picota va en la mano derecha (pose "grip" del mando: -Z sale por el puno, -Y hacia los
# nudillos, +Y hacia uno). El mango apunta por el puno hacia adelante/arriba y la punta hacia los nudillos, tomada a 10 cm del
# extremo. Se golpea moviendo el brazo: si la punta va rapido y cruza algo, hay impacto.
const VR_BASIS := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
const VR_GRIP_UP := 0.15             # el origen de la picota queda 15 cm mas arriba del puno por el mango
const VR_MIN_SPEED := 1.7            # m/s de la punta para que cuente como golpe
var vr_hand: Node3D = null
var tip_local := Vector3(0, 0.3, -0.12)
var prev_tip := Vector3.ZERO
var tip_ok := false
var hit_cd := 0.0
var whoosh_cd := 0.0
var tip_vel := Vector3.ZERO


func setup(w, c: Camera3D) -> void:
	world = w
	cam = c
	if w.vr != null:
		vr_hand = w.vr.ctl_r
		vr_hand.add_child(self)
	else:
		cam.add_child(self)
	model = world.level.props.spawn("picota_moderna", self, Vector3.ZERO, 0.0)
	# el mango se toma a 25 cm del extremo: se corre el modelo para que la mano quede en el origen
	model.position = Vector3(0, -0.25, 0)
	model.rotation.y = PI * 0.5          # la punta mira hacia adelante (la pala hacia atras)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).layers = 2
	# la lampara del casco no la ilumina (a 30 cm la quemaba): luz suave propia que imita el rebote del haz
	world.player.lamp.light_cull_mask = 0xFFFFF & ~2
	var fill := OmniLight3D.new()
	fill.light_cull_mask = 2
	fill.light_color = Color(1.0, 0.93, 0.82)
	fill.light_energy = 0.55
	fill.omni_range = 2.0
	fill.position = Vector3(-0.1, 0.35, 0.2)
	add_child(fill)
	visible = false
	position = REST_P + Vector3(0, -0.6, 0)
	rotation = REST_R
	if vr_hand != null:
		# punta de la cabeza: el punto mas alto y mas adelantado del modelo (en el espacio de la picota)
		var top := -1e9
		var front := 1e9
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).get_aabb()
			var xf: Transform3D = global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
			var box: AABB = xf * ab
			top = maxf(top, box.end.y)
			front = minf(front, box.position.z)
		if top > -1e8:
			tip_local = Vector3(0, top - 0.04, front + 0.03)
		transform = Transform3D(VR_BASIS, VR_BASIS * Vector3(0, 0.15, 0))
	dust_mat = StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.55, 0.47, 0.38, 0.6)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.8))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gt.gradient = gr
	gt.width = 64
	gt.height = 64
	dust_mat.albedo_texture = gt
	dust_mat.vertex_color_use_as_albedo = true


func toggle() -> void:
	out = not out
	visible = true
	swing_t = -1.0
	world.play("cierre" if not out else "rebuscar", -14.0, 1.3)


func swing() -> void:
	if not out or swing_t >= 0.0:
		return
	swing_t = 0.0
	hit_done = false


func _process(d: float) -> void:
	if world == null:
		return
	if vr_hand != null:
		_vr_process(d)
		return
	var target_p := REST_P
	var target_r := REST_R
	if not out:
		target_p = REST_P + Vector3(0, -0.7, 0.1)
		if position.y < -0.85:
			visible = false
	if swing_t >= 0.0:
		swing_t += d
		var t := swing_t
		var i := 0
		while i < KEYS.size() - 2 and t > float(KEYS[i + 1][0]):
			i += 1
		var k0: Array = KEYS[i]
		var k1: Array = KEYS[i + 1]
		var u := clampf((t - float(k0[0])) / (float(k1[0]) - float(k0[0])), 0.0, 1.0)
		match i:
			0: u = 1.0 - pow(1.0 - u, 2.2)        # alzar: arranca rapido y frena arriba (anticipacion)
			1, 2: u = pow(u, 1.8)                  # bajar: acelera hasta el impacto
			_: u = smoothstep(0.0, 1.0, u)
		position = (k0[1] as Vector3).lerp(k1[1], u)
		rotation = (k0[2] as Vector3).lerp(k1[2], u)
		if t >= HIT_AT and not hit_done:
			hit_done = true
			_impact()
		if t >= SW:
			swing_t = -1.0
		return
	# vaiven leve al caminar
	bob += d * clampf(world.player.real_hs, 0.0, 5.0) * 1.6
	target_p += Vector3(sin(bob) * 0.01, absf(cos(bob)) * 0.012, 0)
	position = position.lerp(target_p, minf(1.0, d * 10.0))
	rotation = rotation.lerp(target_r, minf(1.0, d * 10.0))


## VR: la picota sigue al mando. El gatillo (sin nada enfocado) da un golpe corto de muneca para quien juega
## sentado; el golpe de verdad es mover el brazo.
func _vr_process(d: float) -> void:
	hit_cd = maxf(0.0, hit_cd - d)
	whoosh_cd = maxf(0.0, whoosh_cd - d)
	var shown: bool = out and world.ui_mode == "" and world.hiding == null and not world.dead
	visible = shown
	if not shown:
		tip_ok = false
		swing_t = -1.0
		return
	# el mango pasa por el hueco del puno (medido en los huesos de la mano), tomado a 10 cm del extremo
	var base: Transform3D = world.vr.fist_frame(true) * Transform3D(Basis(), Vector3(0, VR_GRIP_UP, 0))
	if swing_t >= 0.0:
		swing_t += d
		# alzar 0..0,16 s, bajar rapido hasta 0,26 s, volver hasta 0,45 s (giro sobre el puno)
		var a := 0.0
		if swing_t < 0.16:
			a = -0.9 * smoothstep(0.0, 0.16, swing_t)
		elif swing_t < 0.26:
			a = lerpf(-0.9, 0.7, pow((swing_t - 0.16) / 0.1, 1.6))
		else:
			a = lerpf(0.7, 0.0, smoothstep(0.26, 0.45, swing_t))
		base = base * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO)
		if swing_t >= 0.26 and not hit_done:
			hit_done = true
			var aim: Node3D = world.vr.aim_r
			var from := aim.global_position
			if not _impact_ray(from, from - aim.global_basis.z * 1.4):
				world.play("swing", -12.0, randf_range(0.92, 1.08))
		if swing_t >= 0.45:
			swing_t = -1.0
	transform = base
	# golpe fisico: la punta recorre un tramo este cuadro; si va rapido y cruza roca o un mueble, pega ahi
	var tip: Vector3 = global_transform * tip_local
	if tip_ok and d > 0.0:
		tip_vel = (tip - prev_tip) / d
		var sp := tip_vel.length()
		var dir := tip_vel / maxf(sp, 0.001)
		var hit_now := false
		if hit_cd <= 0.0 and sp > VR_MIN_SPEED:
			# mas fuerte el golpe, mas dano: un golpe con todo el brazo (> 4 m/s) vale por dos
			hit_now = _impact_ray(prev_tip - dir * 0.03, tip + dir * 0.05, clampf(sp / 4.0, 0.5, 1.4))
			if hit_now:
				hit_cd = 0.35
				whoosh_cd = 0.5
		# silbido de la cabeza de acero cortando el aire: se oye que el brazo mueve la picota
		if not hit_now and sp > 3.2 and whoosh_cd <= 0.0:
			whoosh_cd = 0.45
			world.play3d("swing", tip, -10.0 + minf(6.0, (sp - 3.2) * 2.0), randf_range(0.95, 1.12))
			world.vr._buzz(world.vr.ctl_r, 0.12, 0.03)
	prev_tip = tip
	tip_ok = true


func _impact() -> void:
	var from := cam.global_position
	if not _impact_ray(from, from - cam.global_transform.basis.z * 2.3):
		# golpe al aire: el silbido de la cabeza de acero (antes sonaba el cierre de la mochila; tools/make_swing.py)
		world.play("swing", -12.0, randf_range(0.92, 1.08))


## Lanza el rayo del golpe; devuelve true si pego en algo. 'power' escala el temblor y la vibracion (VR).
func _impact_ray(from: Vector3, to: Vector3, power := 1.0) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [world.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	if world.vr != null:
		world.vr._buzz(world.vr.ctl_r, clampf(0.6 * power, 0.3, 1.0), 0.09)
	var pos: Vector3 = hit["position"]
	var col: Object = hit["collider"]
	world.play3d("pico", pos, -2.0, randf_range(0.95, 1.05))
	world.make_noise(pos, 22.0)                    # los golpes se oyen lejos (el monstruo tambien)
	_dust(pos, hit["normal"], 14)
	world.player.shake(0.12)
	if col is Node and (col as Node).has_meta("inter") and String((col as Node).get_meta("inter").get("kind", "")) == "rock":
		_hit_rock(col as RigidBody3D, pos)          # toda roca aguanta 4 golpes, con o sin casco
	elif col is RigidBody3D and vr_hand != null:
		# lo suelto (cajas, tarros) sale empujado hacia donde iba la picota
		(col as RigidBody3D).apply_impulse(tip_vel.limit_length(6.0) * 0.6 * power, pos - (col as RigidBody3D).global_position)
	return true


func _hit_rock(rb: RigidBody3D, pos: Vector3, dmg := 1) -> void:
	var data: Dictionary = rb.get_meta("inter")
	data["hp"] = int(data["hp"]) - dmg
	var mi: MeshInstance3D = rb.get_meta("mesh")
	if int(data["hp"]) > 0:
		# se agrieta: se achica un poco, tiembla y suelta esquirlas
		# cada golpe la deja mas oscura y trizada: se nota cuanto le falta (aguanta 4)
		var tw := create_tween()
		var s0 := mi.scale
		var mat := mi.material_override as StandardMaterial3D
		if mat != null and not rb.has_meta("own_mat"):
			mat = mat.duplicate()
			mi.material_override = mat
			rb.set_meta("own_mat", true)
		if mat != null:
			mat.albedo_color = mat.albedo_color.darkened(0.12)
		tw.tween_property(mi, "scale", s0 * 0.94, 0.05)
		tw.tween_property(mi, "position", Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03)), 0.04)
		tw.tween_property(mi, "position", Vector3.ZERO, 0.08)
		_chips(pos, 3, 0.05)
		return
	# cuarto golpe: revienta y se deshace en esquirlas y polvo (no deja trozos para seguir picando)
	world.play3d("roca_rompe", rb.global_position, -1.0, randf_range(0.88, 1.0))
	_dust(rb.global_position, Vector3.UP, 60)
	world.player.shake(0.3)
	if world.vr != null:
		world.vr._buzz(world.vr.ctl_r, 1.0, 0.22)
	if world.player.focus == rb:
		world.set_focus(rb, null)
		world.player.focus = null
	world.level.break_rock(rb)


func _chips(at: Vector3, n: int, size: float) -> void:
	for i in n:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 3.0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		var s := size * randf_range(0.5, 1.0)
		sh.radius = s * 0.7
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = world.level.boulder_mesh(randi() % 1000)
		mi.scale = Vector3.ONE * s
		mi.material_override = world.level.mats["rock"]
		b.add_child(mi)
		world.level.add_child(b)
		b.global_position = at + Vector3(randf_range(-0.2, 0.2), randf_range(0.05, 0.3), randf_range(-0.2, 0.2))
		b.linear_velocity = Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.5), randf_range(-1.5, 1.5))
		b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		# las esquirlas caen, se achican y se deshacen: no queda escombro en el piso
		get_tree().create_timer(randf_range(1.6, 2.2)).timeout.connect(func():
			if is_instance_valid(b):
				b.freeze = true
				var tw := b.create_tween()
				tw.tween_property(mi, "scale", Vector3.ONE * 0.001, 0.6).set_ease(Tween.EASE_IN)
				tw.tween_callback(b.queue_free))


func _dust(at: Vector3, nrm: Vector3, amount: int) -> void:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = nrm
	pm.spread = 70.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -1.2, 0)
	pm.damping_min = 1.5
	pm.damping_max = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.alpha_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	q.material = dust_mat
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.9
	world.level.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
