extends CharacterBody3D
## Jugador en primera persona: caminar, correr, lampara de casco y mirada para interactuar.

var world
var cam: Camera3D
var lamp: SpotLight3D
var yaw := 0.0
var pitch := 0.0
var stamina := 1.0
var scripted := false
var s_move := Vector2.ZERO
var s_run := false
var step_acc := 0.0
var bob_t := 0.0
var focus: Node = null
var wmul := 1.0
var real_hs := 0.0
const MAX_HEALTH := 2
var health := 2
var shake_amt := 0.0
var winded := false            # sin aliento: no puede volver a correr hasta recuperar parte
var run_k := 0.0               # 0 caminando .. 1 corriendo (transicion suave)
var lamp_q := Quaternion.IDENTITY   # orientacion de la lampara (sigue a la cabeza con retraso)
var lamp_sway := 0.0
var lamp_step := 1.05
var crouch_k := 0.0            # 0 de pie .. 1 agachado (transicion suave de la camara)
var crouched := false
var crouch_toggle := false     # C alterna; CTRL se mantiene apretado
var shape: CapsuleShape3D
var shape_node: CollisionShape3D
const STAND_H := 1.75
const CROUCH_H := 1.1


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	shape = cap
	shape_node = cs
	cam = Camera3D.new()
	cam.position.y = 1.62
	cam.fov = 68
	cam.near = 0.06
	cam.far = 120.0
	add_child(cam)
	lamp = SpotLight3D.new()            # lampara del casco
	lamp.spot_range = 26.0
	lamp.spot_angle = 42.0
	lamp.spot_angle_attenuation = 1.6
	lamp.light_energy = 4.2
	lamp.spot_attenuation = 1.2
	lamp.light_color = Color(1.0, 0.95, 0.85)
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = 0.5
	lamp.light_cull_mask = 0xFFFFF & ~(1 << 1)     # no ilumina la mochila en las manos (capa 2)
	lamp.position = Vector3(0.0, 0.14, 0.0)
	lamp.visible = false
	# patron real de una lampara minera LED: centro caliente, anillo del reflector y halo ancho mas debil.
	# El cono lo dibuja la imagen, asi que la atenuacion del borde queda suave.
	lamp.light_projector = _lamp_pattern()
	lamp.spot_angle = 44.0
	lamp.spot_angle_attenuation = 0.9
	lamp.light_energy = 5.0
	# sombra suave (PCSS): el LED mide ~3 cm, las sombras cercanas salen nitidas y las lejanas se abren
	lamp.light_size = 0.03
	lamp.shadow_blur = 1.2
	lamp.shadow_normal_bias = 1.4
	cam.add_child(lamp)


## Imagen del haz generada al vuelo (sin archivo): perfil radial medido a ojo de fotos de lamparas de casco.
func _lamp_pattern() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	var bumps := PackedFloat32Array()
	for i in 24:
		bumps.append(rng.randf())
	for y in n:
		for x in n:
			var dx := (x + 0.5) / n * 2.0 - 1.0
			var dy := (y + 0.5) / n * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			# el reflector no es perfecto: el borde del anillo ondula un poco segun el angulo
			var ai := (a / TAU + 0.5) * 24.0
			var i0 := int(floor(ai)) % 24
			var wob := lerpf(bumps[i0], bumps[(i0 + 1) % 24], ai - floor(ai)) - 0.5
			var rr := r * (1.0 + wob * 0.035)
			var core := exp(-pow(rr / 0.24, 2.0))
			var ring := exp(-pow((rr - 0.44) / 0.1, 2.0)) * 0.1
			var halo := (1.0 - smoothstep(0.2, 0.95, rr)) * 0.3
			var dip := 0.0
			var v := clampf(core + ring + halo - dip, 0.0, 1.0)
			# borde del cono suave: sin corte duro al final de la imagen
			v *= 1.0 - smoothstep(0.8, 0.98, r)
			# LED: centro algo mas frio, halo mas calido (el lente filtra distinto)
			var c := Color(v * (0.97 + 0.03 * (1.0 - core)), v, v * (0.96 + 0.06 * core))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## La lampara va en el casco, no en los ojos: al girar rapido se queda un instante atras y al caminar se mece
## con el paso. Se calcula por cuadro de render (no de fisica) para que no tiemble.
func _process(d: float) -> void:
	if lamp == null or not lamp.visible:
		lamp_q = cam.global_basis.get_rotation_quaternion()
		return
	var tq := cam.global_basis.get_rotation_quaternion()
	if lamp_q.angle_to(tq) > 0.9:
		lamp_q = tq                         # teletransporte o giro guionado: sin barrido raro
	lamp_q = lamp_q.slerp(tq, 1.0 - exp(-14.0 * d)).normalized()
	var ph := bob_t * TAU / lamp_step
	var sw := Basis.from_euler(Vector3(sin(ph * 2.0) * 0.006, sin(ph) * 0.011, 0.0) * lamp_sway)
	lamp.global_basis = Basis(lamp_q) * sw


func _input(e: InputEvent) -> void:
	if world.hiding != null and world.lid_open and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# por la rendija de la tapa: se mira hacia afuera con giro limitado
		yaw = clampf(yaw - e.relative.x * 0.0026, world.hide_yaw - 0.9, world.hide_yaw + 0.9)
		pitch = clampf(pitch - e.relative.y * 0.0026, -0.35, 0.12)
		return
	if scripted or (world.blocked() and not world.riding):
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0026
		pitch = clampf(pitch - e.relative.y * 0.0026, -1.4, 1.4)


func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)


func look_dir(d: Vector3) -> void:
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())


var face_node: Node3D = null    # mientras un robot habla, la camara gira suave hacia su cabeza


func _face_update(d: float) -> void:
	if face_node == null or not is_instance_valid(face_node):
		face_node = null
		return
	var dv := face_node.global_position - cam.global_position
	if dv.length() < 0.05:
		return
	var ty := atan2(-dv.x, -dv.z)
	var tp := clampf(atan2(dv.y, Vector2(dv.x, dv.z).length()), -1.0, 0.6)
	var k := 1.0 - exp(-4.5 * d)
	yaw = lerp_angle(yaw, ty, k)
	pitch = lerpf(pitch, tp, k)


func _physics_process(d: float) -> void:
	_face_update(d)
	rotation.y = yaw
	cam.rotation.x = pitch
	var iv := Vector2.ZERO
	var want_run := false
	if not world.blocked():
		iv = s_move
		want_run = s_run
		if not scripted:
			iv = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
					float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
			want_run = Input.is_physical_key_pressed(KEY_SHIFT)
	_update_crouch(d)
	var surface: String = world.level.type_at(global_position)
	var moving := iv.length() > 0.1
	# correr: el aliento baja de a poco y, al agotarse, el trote decae suave en vez de cortarse de golpe;
	# hay que recuperar un tercio del aliento antes de volver a correr (sin parpadeo correr/caminar)
	if stamina <= 0.01:
		if not winded and not world.auto:
			world.play("respiracion_cansado", -4.0)    # se quedo sin aliento: jadeo largo (sonido del usuario)
		winded = true
	elif winded and stamina > 0.35:
		winded = false
	var running: bool = want_run and moving and not winded and world.depth_band < 3 and not crouched
	var tired := clampf(stamina / 0.25, 0.45, 1.0)          # con poco aliento el trote se hace mas lento
	run_k = move_toward(run_k, (1.0 if running else 0.0), d * (5.0 if running else 2.5))
	var spd := lerpf(1.9, 4.6 * tired, run_k)
	# el agua frena segun la profundidad, con transicion suave (no cambia de golpe en una pendiente)
	wmul = move_toward(wmul, world.water_speed(), d * 0.9)
	spd *= wmul
	spd *= lerpf(1.0, 0.45, crouch_k)          # agachado se avanza a media marcha
	if surface == "m":
		spd *= 0.72
	var dir := Vector3.ZERO
	if moving:
		dir = (transform.basis * Vector3(iv.x, 0.0, iv.y)).normalized()
	velocity.x = move_toward(velocity.x, dir.x * spd, d * 22.0)
	velocity.z = move_toward(velocity.z, dir.z * spd, d * 22.0)
	velocity.y = -0.6 if is_on_floor() else velocity.y - 14.0 * d
	move_and_slide()
	# velocidad fisica real (si una pared frena al jugador no cuenta como caminar)
	var rv := get_real_velocity()
	var hs := Vector2(rv.x, rv.z).length()
	real_hs = hs
	# "fast" depende de si de verdad esta corriendo (no de un umbral de velocidad que el agua o el barro cruzan)
	var fast := running and run_k > 0.6 and hs > 1.2
	var regen := 1.0 / (6.0 if world.hunger > 0.05 and world.thirst > 0.05 else 12.0)
	stamina = clampf(stamina + (-d / 14.0 if fast else d * regen * (0.4 if moving else 1.0)), 0.0, 1.0)
	# pisadas: un paso cada ~1 m caminando (1.8 pasos/s), cada 1.55 m corriendo
	step_acc += hs * d
	if step_acc > (1.55 if fast else 1.05):
		step_acc = 0.0
		world.footstep(surface, fast)
	bob_t += hs * d
	var bob := (0.045 if fast else 0.022) * (0.5 if world.depth_band == 3 else 1.0)
	if world.dead:
		return
	cam.position.y = lerpf(1.62, 0.98, crouch_k) + sin(bob_t * TAU / (1.55 if fast else 1.05)) * bob * minf(1.0, hs)
	lamp_sway = minf(1.0, hs / 2.0) * (1.6 if fast else 1.0)
	lamp_step = 1.55 if fast else 1.05
	# temblor de camara (golpes de picota, derrumbes, golpe del monstruo)
	shake_amt = move_toward(shake_amt, 0.0, d * 1.6)
	cam.h_offset = randf_range(-1.0, 1.0) * shake_amt * 0.05
	cam.v_offset = randf_range(-1.0, 1.0) * shake_amt * 0.05
	# que estoy mirando
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * 2.8, 1 | 16)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not is_instance_valid(focus):
		focus = null
	var f: Node = null
	if not hit.is_empty() and hit["collider"].has_meta("inter"):
		f = hit["collider"]
	if f != focus:
		world.set_focus(focus, f)
		focus = f


## Agacharse: CTRL mantenido o C para alternar. La capsula baja a 1,1 m; no se levanta si hay techo encima.
func _update_crouch(d: float) -> void:
	var want: bool = crouch_toggle or Input.is_physical_key_pressed(KEY_CTRL)
	if world.hiding != null or world.blocked() or world.depth_band >= 2:
		want = crouched and world.depth_band < 2 and world.hiding == null
	if want and not crouched:
		crouched = true
		shape.height = CROUCH_H
		shape_node.position.y = CROUCH_H * 0.5
	elif not want and crouched:
		# levantarse solo si cabe: se prueba la capsula subiendo lo que falta para estar de pie
		if not test_move(global_transform, Vector3(0, STAND_H - CROUCH_H + 0.02, 0)):
			crouched = false
			shape.height = STAND_H
			shape_node.position.y = STAND_H * 0.5
	crouch_k = move_toward(crouch_k, 1.0 if crouched else 0.0, d * 5.0)


func toggle_crouch() -> void:
	crouch_toggle = not crouch_toggle
