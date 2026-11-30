extends Node3D
## Visor de animaciones de Beriloz.
## Botones o teclas 1-7 cambian la animacion. Arrastrar con el mouse orbita, la rueda acerca/aleja.

const ANIMS := [
	["Idle", "Reposo"],
	["Walk", "Caminar"],
	["Run", "Correr"],
	["Levitate", "Levitar"],
	["LevitateForward", "Avanzar levitando"],
	["Attack", "Atacar"],
	["Crawl", "Arrastrarse"],
]
const ONE_SHOT := ["Attack"]

var player: AnimationPlayer
var cam: Camera3D
var label: Label
var yaw := 0.45
var pitch := 0.12
var dist := 5.2
var target := Vector3(0, 1.35, 0)


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.04, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.3
	env.glow_intensity = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.11, 0.14)
	env.fog_density = 0.035
	var args := OS.get_cmdline_user_args()
	if "--ssao" in args:
		env.ssao_enabled = true
		env.ssao_radius = 0.5
		env.ssao_intensity = 2.5
	if "--no-ssil" in args: env.ssil_enabled = false
	if "--no-ssao" in args: env.ssao_enabled = false
	if "--no-fog" in args: env.fog_enabled = false
	if "--no-msaa" in args: get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if "--no-glow" in args: env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(0.92, 0.95, 1.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -155, 0)
	rim.light_energy = 0.35
	rim.light_color = Color(0.8, 0.6, 0.6)
	add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.5, 1.2, 3.0)
	fill.light_energy = 0.6
	fill.light_color = Color(0.6, 0.7, 1.0)
	fill.omni_range = 9.0
	add_child(fill)

	# piso de piedra (ruido procedural)
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.05, 0.06))
	grad.set_color(1, Color(0.22, 0.22, 0.24))
	var alb := NoiseTexture2D.new()
	alb.width = 1024; alb.height = 1024; alb.seamless = true; alb.noise = fn; alb.color_ramp = grad
	var nrm := NoiseTexture2D.new()
	nrm.width = 1024; nrm.height = 1024; nrm.seamless = true; nrm.noise = fn; nrm.as_normal_map = true; nrm.bump_strength = 6.0
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = alb
	mat.normal_enabled = true
	mat.normal_texture = nrm
	mat.uv1_scale = Vector3(6, 6, 1)
	mat.roughness = 0.85
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)

	# personaje
	# `-- --v2` muestra el modelo en revision (models/beriloz_v2.glb) sin tocar el del juego
	var scene: PackedScene = load("res://models/beriloz_v2.glb" if "--v2" in args else "res://models/beriloz.glb")
	var character := scene.instantiate()
	character.name = "Beriloz"
	add_child(character)
	player = character.find_children("*", "AnimationPlayer", true, false)[0]
	# materiales: colores por vertice en sRGB, plumas con recorte alfa y doble cara
	for mi in character.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null:
				continue
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			var mname := String(m.resource_name)
			if mname.contains("Feather"):
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.backlight_enabled = true
				m.backlight = Color(0.25, 0.2, 0.2)
			elif mname.contains("Mask"):
				pass  # el metal lo trae el glb (v1: 0.85 metalica negra; v2: porcelana blanca sin metal)
			elif mname.contains("Hair"):
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname.contains("Flesh"):
				m.clearcoat_enabled = true
				m.clearcoat = 0.6
			elif mname.contains("Bone"):
				m.rim_enabled = true
				m.rim = 0.25
	for a in ANIMS:
		var anim := player.get_animation(a[0])
		anim.loop_mode = Animation.LOOP_NONE if a[0] in ONE_SHOT else Animation.LOOP_LINEAR
	player.animation_finished.connect(func(_n): play("Idle"))

	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	_update_cam()

	# interfaz
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 16)
	box.add_theme_constant_override("separation", 6)
	layer.add_child(box)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 20)
	box.add_child(label)
	for i in ANIMS.size():
		var b := Button.new()
		b.text = "%d  %s" % [i + 1, ANIMS[i][1]]
		b.custom_minimum_size = Vector2(220, 36)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(play.bind(ANIMS[i][0]))
		box.add_child(b)
	var help := Label.new()
	help.text = "Arrastrar: orbitar   Rueda: zoom   Teclas 1-7"
	help.modulate = Color(1, 1, 1, 0.6)
	box.add_child(help)

	play("Idle")
	if "--shots" in OS.get_cmdline_user_args():
		_shots()


func play(anim: String) -> void:
	player.play(anim, 0.25)
	for a in ANIMS:
		if a[0] == anim:
			label.text = "Beriloz  -  " + a[1]


func _update_cam() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = target + dir * dist
	cam.look_at(target)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= e.relative.x * 0.008
		pitch = clamp(pitch + e.relative.y * 0.006, -0.1, 1.4)
		_update_cam()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = max(2.0, dist * 0.9); _update_cam()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = min(14.0, dist * 1.1); _update_cam()
	elif e is InputEventKey and e.pressed and not e.echo:
		var i: int = e.keycode - KEY_1
		if i >= 0 and i < ANIMS.size():
			play(ANIMS[i][0])


## Modo de verificacion: `godot --path godot -- --shots` guarda una captura por animacion y sale.
func _shots() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../renders")
	var pre := "godot_v2_" if "--v2" in OS.get_cmdline_user_args() else "godot_"
	if pre == "godot_v2_":
		out = out.path_join("beriloz_v2")
	var views := [["front", 0.0, 0.03, 4.9, 1.5], ["close", 0.25, 0.05, 2.3, 1.95], ["face", 0.0, 0.0, 0.8, 2.56], ["face34", 0.55, 0.0, 0.85, 2.56], ["legs", 0.3, 0.05, 2.6, 0.65], ["wing", -0.7, 0.1, 3.2, 1.6], ["back", 3.14, 0.1, 5.2, 1.5]]
	if "--quick" in OS.get_cmdline_user_args():
		views = [views[2], views[3]]
	for vw in views:
		yaw = vw[1]; pitch = vw[2]; dist = vw[3]; target.y = vw[4]
		_update_cam()
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(pre + "view_%s.png" % vw[0]))
	if "--quick" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	yaw = 0.45; pitch = 0.12; dist = 5.2; target.y = 1.35
	_update_cam()
	for a in ANIMS:
		play(a[0])
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(pre + "%s.png" % a[0]))
	get_tree().quit()
