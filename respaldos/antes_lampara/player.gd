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
	cam.add_child(lamp)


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
