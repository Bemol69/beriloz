extends RefCounted
## Biblioteca de utileria modelada en Blender (tools/build_props.py -> models/props.glb).
## spawn() duplica un objeto por nombre y le pone los materiales de la familia (pintura, metal, madera...)
## con texturas en proyeccion triplanar local, para que todos tengan la misma densidad de texel.

const PALETTE := {
	"carbon": Color("252C2C"), "frio": Color("67848C"), "sodio": Color("8E8D82"),
	"alerta": Color("A43E36"), "oxido": Color("85542D"), "hazard": Color("C99B50"),
}

var lib := {}
var mats := {}
var root: Node3D


func _init() -> void:
	# props.glb = biblioteca general; props_r04.glb = piezas de ingenieria de la revision artistica 04;
	# props_r05.glb (25-11) reemplaza por nombre: perno real, consola, meson con puertas, comida, minerales
	# props_r06.glb (30-11) instalacion electrica de obra: enchufes, cajas, EMT, PC, UPS, luminarias, escalerilla
	for path in ["res://models/props.glb", "res://models/props_r04.glb", "res://models/props_r05.glb", "res://models/props_r06.glb"]:
		if not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path)
		var r: Node3D = ps.instantiate()
		if root == null:
			root = r
		for ch in r.get_children():
			if String(ch.name).begins_with("P_"):
				lib[String(ch.name).substr(2)] = ch
	_make_mats()


## (23-11) rework zona 1: capa de mugre en parches irregulares (manchas, roce, polvo pegado) sobre cualquier
## material opaco de la utileria. Va en la capa de detalle del mismo material: casi sin costo extra.
var _gd: Texture2D
var _gm: Texture2D


## (23-11) quita la capa de mugre a un objeto ya creado (papeles, libretas): duplica sus materiales
func cleaned(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m = mi.get_active_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).detail_enabled:
				var c: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
				c.detail_enabled = false
				if c.albedo_texture != null and c.albedo_texture.resource_path.contains("paint"):
					c.albedo_texture = null
				mi.set_surface_override_material(i, c)


func dirty(m: StandardMaterial3D, amt := 1.0) -> StandardMaterial3D:
	if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled:
		return m
	if _gd == null:
		_gd = _tex("grime_detail")
		_gm = _tex("grime_detail_mask")
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.detail_albedo = _gd
	m.detail_mask = _gm
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	if not m.uv1_triplanar:
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.5
	m.albedo_color = m.albedo_color.darkened(0.06 * amt)
	return m


func _tex(name: String) -> Texture2D:
	return load("res://textures/env/%s.png" % name)


func textured(tex: String, col: Color, rough: float, metal := 0.0, scale := 1.0, normal := true, world := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(tex)
	m.albedo_color = col
	if normal:
		m.normal_enabled = true
		m.normal_texture = _tex(tex + "_n")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = rough
	m.metallic = metal
	# (25-11) filtro anisotropico: en muros y pisos vistos de lado la textura ya no tiembla al caminar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# (23-11) telas y cuero sin capa de mugre (la mochila se veia mejor limpia, pedido del usuario)
	if tex in ["cordura", "fabric", "poly", "polyv", "leather"]:
		return m
	return dirty(m)


func flat(col: Color, rough := 0.6, emit := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		# (24-11) paleta: lo que emite luz (ampolletas, LEDs, visores) sigue a las luces: blanco, no ambar
		col = Paleta.light(col)
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
		return m
	if col.a < 1.0:
		return m
	return dirty(m)


## Pintura industrial de un color dado (para variantes por instancia: casillero sucio, tuberia azul...)
func paint(col: Color, rough := 0.55, wear := 1.0) -> StandardMaterial3D:
	var m := textured("paint", col, rough, 0.2, 1.6)
	m.normal_scale = wear
	return m


## Tela de trabajo (chaquetas, bolsos): Cordura propia con relieve del tejido, manchas de uso y roces.
func cloth(col: Color, scale := 11.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/cloth.gdshader")
	m.set_shader_parameter("cloth_tex", _tex("cordura"))
	m.set_shader_parameter("cloth_n", _tex("cordura_n"))
	m.set_shader_parameter("grime_tex", _tex("mud"))
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("scale", scale)
	return m


## Caneria o ducto con pintura gastada real (pipe_paint.gdshader, ambientCG PaintedMetal002 y Metal016, CC0):
## desconchados con acero y oxido, polvo arriba, mugre abajo y chorreos. bare = acero sin pintar.
func pipe_paint(col: Color, bare := false, scale := 1.3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/pipe_paint.gdshader")
	m.set_shader_parameter("paint_tex", _tex("pm_pintura"))
	m.set_shader_parameter("paint_n", _tex("pm_pintura_n"))
	m.set_shader_parameter("paint_r", _tex("pm_pintura_r"))
	m.set_shader_parameter("steel_tex", _tex("pm_acero"))
	m.set_shader_parameter("steel_n", _tex("pm_acero_n"))
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("bare", 1.0 if bare else 0.0)
	m.set_shader_parameter("scale", scale)
	return m


func _make_mats() -> void:
	for k in PALETTE:
		mats["M_" + k] = paint(PALETTE[k])
	mats["M_hazard"] = textured("hazard", Color(1, 1, 1), 0.6, 0.15, 2.5)
	mats["M_hazard_dome"] = textured("hazard", Color(1, 1, 1), 0.55, 0.2, 3.0)
	mats["M_robot_armor"] = textured("paint", Color(0.5, 0.49, 0.46), 0.55, 0.35, 1.6)
	mats["M_pouch"] = textured("fabric", Color(0.42, 0.29, 0.18), 0.9, 0.0, 5.0)
	mats["M_steel"] = textured("metal", Color(0.62, 0.63, 0.64), 0.38, 0.85, 2.0)
	mats["M_steel_dark"] = textured("metal", Color(0.24, 0.25, 0.26), 0.45, 0.75, 2.0)
	mats["M_galv"] = textured("metal", Color(0.72, 0.74, 0.74), 0.5, 0.8, 1.5)
	mats["M_oxido"] = textured("rust", Color(1.0, 0.85, 0.7), 0.75, 0.4, 1.4)
	mats["M_wood"] = textured("wood", Color(0.9, 0.82, 0.74), 0.85, 0.0, 1.2)
	mats["M_wood_old"] = textured("wood", Color(0.7, 0.62, 0.55), 0.9, 0.0, 1.2)
	mats["M_fabric"] = textured("fabric", Color(0.055, 0.058, 0.062), 1.0, 0.0, 8.0)
	mats["M_fabric"].specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mats["M_fabric_inner"] = textured("fabric", Color(0.1, 0.1, 0.095), 1.0, 0.0, 9.0)   # forro: se lee el fondo del bolsillo
	mats["M_hivis"] = textured("fabric", Color(0.17, 0.22, 0.3), 0.85, 0.0, 6.0)
	var refl := flat(Color(0.82, 0.83, 0.78), 0.22)
	refl.rim_enabled = true
	refl.rim = 1.0
	refl.emission_enabled = true
	refl.emission = Color(0.3, 0.3, 0.28)
	refl.emission_energy_multiplier = 0.15
	mats["M_reflect"] = refl
	mats["M_rubber"] = flat(Color(0.06, 0.06, 0.06), 0.9)
	# (30-11) instalacion electrica (props_r06): PVC gris claro con polvo, plastico de enchufes, chasis de PC
	mats["M_caja_gris"] = textured("plastic", Color(0.74, 0.75, 0.72), 0.55, 0.0, 3.0)
	mats["M_enchufe_blanco"] = textured("plastic", Color(0.86, 0.85, 0.81), 0.42, 0.0, 3.0)
	mats["M_iec_azul"] = textured("plastic", Color(0.17, 0.3, 0.52), 0.45, 0.0, 3.0)
	mats["M_iec_rojo"] = textured("plastic", Color(0.55, 0.14, 0.12), 0.45, 0.0, 3.0)
	mats["M_pc_chasis"] = textured("paint", Color(0.11, 0.115, 0.12), 0.42, 0.55, 2.5)
	mats["M_pc_frente"] = flat(Color(0.075, 0.078, 0.08), 0.5)
	mats["M_pc_gris"] = flat(Color(0.15, 0.155, 0.16), 0.55)
	mats["M_lum_base"] = textured("plastic", Color(0.6, 0.62, 0.61), 0.5, 0.0, 3.0)
	mats["M_hueco"] = flat(Color(0.02, 0.02, 0.02), 0.9)
	mats["M_aluminio"] = textured("metal", Color(0.7, 0.72, 0.73), 0.35, 0.85, 3.0)
	mats["M_cable_gris"] = flat(Color(0.25, 0.26, 0.27), 0.6)
	mats["M_plastic_white"] = textured("paint", Color(0.84, 0.82, 0.76), 0.45, 0.0, 1.6)
	mats["M_plastic_blue"] = flat(Color(0.2, 0.3, 0.38), 0.45)
	mats["M_plastic_red"] = flat(Color(0.55, 0.18, 0.14), 0.45)
	mats["M_screen"] = flat(Color(0.02, 0.05, 0.06), 0.15)
	var glass := flat(Color(0.08, 0.1, 0.1, 0.55), 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["M_glass"] = glass
	var bottle := flat(Color(0.45, 0.6, 0.7, 0.45), 0.08)
	bottle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["M_bottle"] = bottle
	mats["M_light_cool"] = flat(Color(0.95, 0.96, 1.0), 0.3, 3.0)
	mats["M_light_warm"] = flat(Color(1.0, 0.8, 0.55), 0.3, 3.0)
	mats["M_lamp_red"] = flat(Color(0.8, 0.12, 0.08), 0.3, 1.5)
	mats["M_led"] = flat(Color(0.95, 0.68, 0.25), 0.3, 2.5)
	mats["M_paper"] = flat(Color(0.78, 0.75, 0.66), 0.95)
	mats["M_cork"] = flat(Color(0.45, 0.33, 0.21), 0.95)
	mats["M_cardboard"] = textured("cardboard", Color(1, 1, 1), 0.95, 0.0, 2.2)
	mats["M_kraft_dark"] = textured("cardboard", Color(0.6, 0.55, 0.5), 0.95, 0.0, 2.2, false)
	mats["M_tape"] = flat(Color(0.62, 0.55, 0.4), 0.35)
	mats["M_carton_print"] = _print_mat("carton_print", 0.85)
	mats["M_tambor_print"] = _print_mat("tambor_print", 0.6)
	mats["M_drum"] = textured("drum", Color(1, 1, 1), 0.5, 0.55, 1.4)
	# nivel -640 (rework 2026-11-16)
	mats["M_naranja"] = paint(Color("A9ADAA"), 0.55, 1.4)     # (24-11) refugio y equipos: esmalte gris claro, no naranja
	mats["M_yeso"] = textured("paint", Color(0.92, 0.89, 0.82), 0.75, 0.0, 2.0)
	mats["M_yeso_manto"] = textured("paint", Color(0.56, 0.16, 0.13), 0.5, 0.0, 3.0)
	mats["M_yeso_piel"] = textured("paint", Color(0.82, 0.66, 0.53), 0.55, 0.0, 3.0)
	mats["M_yeso_torre"] = textured("paint", Color(0.6, 0.56, 0.5), 0.7, 0.0, 3.0)
	mats["M_nicho_fondo"] = textured("paint", Color(0.24, 0.35, 0.47), 0.8, 0.0, 2.0)
	mats["M_brass"] = flat(Color(0.69, 0.54, 0.24), 0.35, 0.0, 0.9)
	var ber := flat(Color(0.42, 0.04, 0.06), 0.08, 0.0, 0.1)
	ber.emission_enabled = true
	ber.emission = Color(0.85, 0.06, 0.08)
	ber.emission_energy_multiplier = 0.5
	ber.rim_enabled = true
	ber.rim = 0.5
	mats["M_berilo"] = ber
	mats["M_hose_blue"] = textured("fabric", Color(0.18, 0.29, 0.4), 0.7, 0.0, 6.0)
	mats["M_tape_brown"] = flat(Color(0.55, 0.42, 0.25), 0.35)
	mats["M_copper"] = flat(Color(0.6, 0.35, 0.2), 0.4, 0.0, 0.85)
	mats["M_food"] = flat(Color(0.35, 0.2, 0.1), 0.8)
	mats["M_rock"] = textured("rock", Color(1, 1, 1), 0.92, 0.0, 2.0)
	mats["M_rope"] = textured("fabric", Color(0.42, 0.34, 0.23), 0.95, 0.0, 10.0)
	mats["M_pink"] = flat(Color(0.8, 0.25, 0.38), 0.6)
	mats["M_duct_black"] = textured("fabric", Color(0.09, 0.095, 0.1), 0.8, 0.0, 3.0)
	# ---- materiales reales (ambientCG CC0, Cambios.docx 15-11-2026): ninguna superficie plana sin textura
	mats["M_door_inox"] = textured("inox", Color(0.95, 0.96, 0.97), 0.3, 0.9, 1.6)
	mats["M_steel_polish"] = textured("inox", Color(1.0, 1.0, 1.0), 0.22, 0.95, 2.0)
	mats["M_door_panel"] = textured("enamel", Color(0.6, 0.72, 0.77), 0.45, 0.1, 1.2)
	mats["M_door_sign"] = textured("enamel", Color(1.0, 0.78, 0.15), 0.5, 0.0, 2.0)
	mats["M_plastic_white"] = textured("enamel", Color(0.92, 0.9, 0.85), 0.42, 0.05, 1.4)
	mats["M_plastic_blue"] = textured("plastic", Color(0.28, 0.4, 0.5), 0.45, 0.0, 3.0)
	mats["M_plastic_red"] = textured("plastic", Color(0.72, 0.22, 0.16), 0.42, 0.0, 3.0)
	mats["M_orange_plastic"] = textured("plastic", Color(0.62, 0.16, 0.12), 0.48, 0.0, 3.0)
	mats["M_acc_housing"] = textured("plastic", Color(0.16, 0.35, 0.72), 0.42, 0.0, 4.0)
	mats["M_rubber"] = textured("rubber", Color(0.1, 0.1, 0.1), 0.88, 0.0, 4.0)
	mats["M_fiberglass"] = textured("plastic", Color(1.0, 0.78, 0.22), 0.38, 0.0, 3.0)
	mats["M_whiteboard"] = textured("enamel", Color(1.0, 1.0, 0.98), 0.2, 0.0, 1.0)
	mats["M_fridge_liner"] = textured("enamel", Color(1.0, 1.0, 1.0), 0.35, 0.0, 1.5)
	mats["M_duct_gray"] = pipe_paint(Color(0.78, 0.8, 0.8), true, 0.9)       # ducto galvanizado, con polvo y mugre
	mats["M_brass"] = textured("inox", Color(0.85, 0.66, 0.32), 0.32, 0.9, 2.0)
	mats["M_forged"] = textured("metal", Color(0.24, 0.26, 0.28), 0.4, 0.75, 2.0)
	mats["M_leather"] = textured("leather", Color(0.55, 0.36, 0.2), 0.7, 0.0, 4.0)
	mats["M_glove"] = textured("leather", Color(0.5, 0.45, 0.37), 0.75, 0.0, 5.0)
	mats["M_poly"] = textured("poly", Color(0.12, 0.13, 0.13), 0.85, 0.0, 6.0)
	mats["M_hivis"] = cloth(Color(0.17, 0.22, 0.3))         # (24-11) ropa de trabajo azul marino, no naranja
	mats["M_knit"] = textured("fabric", Color(0.1, 0.1, 0.1), 0.95, 0.0, 12.0)
	mats["M_phone_yellow"] = textured("paint", Color(0.92, 0.64, 0.1), 0.5, 0.15, 1.8)
	mats["M_ext_red"] = textured("enamel", Color(0.68, 0.11, 0.08), 0.3, 0.1, 1.5)
	mats["M_pad_blue"] = textured("poly", Color(0.2, 0.3, 0.42), 0.85, 0.0, 6.0)
	mats["M_key"] = textured("plastic", Color(0.2, 0.21, 0.22), 0.5, 0.0, 6.0)
	mats["M_wrap_red"] = textured("plastic", Color(0.66, 0.14, 0.1), 0.3, 0.1, 4.0)
	mats["M_wrap_dark"] = flat(Color(0.45, 0.1, 0.07), 0.4)
	mats["M_an_yellow"] = textured("plastic", Color(0.9, 0.64, 0.1), 0.45, 0.0, 4.0)
	mats["M_cell_dark"] = textured("plastic", Color(0.16, 0.16, 0.17), 0.5, 0.0, 4.0)
	mats["M_beacon_amber"] = flat(Color(1.0, 0.6, 0.12), 0.25, 1.2)
	# revision artistica 04: HDPE (negro mate con leve relieve), carcasa del letrero de evacuacion
	# (23-11) gabinete de red humeda: chapa roja con pintura gastada; cono vial de PVC con laminas reflectantes
	mats["M_cab_red"] = pipe_paint(Color(0.55, 0.07, 0.05), false, 1.8)
	mats["M_hose_red"] = textured("rubber", Color(0.5, 0.09, 0.06), 0.6, 0.0, 6.0)
	mats["M_nozzle_black"] = textured("plastic", Color(0.08, 0.08, 0.08), 0.55, 0.0, 4.0)
	mats["M_valve_red"] = textured("plastic", Color(0.6, 0.1, 0.07), 0.45, 0.0, 4.0)
	var pvc: ShaderMaterial = pipe_paint(Color(1.0, 0.3, 0.05), false, 2.2)
	pvc.set_shader_parameter("chip_amt", 0.0)
	pvc.set_shader_parameter("rust_amt", 0.0)
	pvc.set_shader_parameter("streaks", 0.0)
	mats["M_cone_pvc"] = pvc
	var slv := textured("enamel", Color(0.86, 0.87, 0.84), 0.3, 0.0, 3.0)
	slv.rim_enabled = true
	slv.rim = 0.8
	mats["M_cone_sleeve"] = slv
	mats["M_cone_base"] = textured("rubber", Color(0.07, 0.07, 0.07), 0.9, 0.0, 5.0)
	# (23-11) basura suelta
	mats["M_paper_crumple"] = flat(Color(0.72, 0.69, 0.61), 0.95)
	mats["M_cord_wet"] = flat(Color(0.09, 0.08, 0.075), 0.35)
	mats["M_aglet"] = flat(Color(0.12, 0.12, 0.12), 0.4)
	mats["M_can_alu"] = textured("inox", Color(0.8, 0.8, 0.82), 0.3, 0.9, 6.0)
	mats["M_tie_black"] = flat(Color(0.05, 0.05, 0.05), 0.5)
	# (23-11) stand de prevencion de riesgos
	var sp := StandardMaterial3D.new()
	sp.albedo_texture = _tex("poster_stand")
	sp.roughness = 0.35
	sp.metallic_specular = 0.6
	mats["M_stand_print"] = sp
	mats["M_stand_frame"] = pipe_paint(Color(0.16, 0.17, 0.17), false, 2.0)
	mats["M_flyer"] = flat(Color(0.18, 0.45, 0.28), 0.6)
	mats["M_hdpe"] = textured("plastic", Color(0.075, 0.08, 0.085), 0.62, 0.0, 3.0)
	mats["M_hdpe_blue"] = textured("plastic", Color(0.16, 0.27, 0.4), 0.55, 0.0, 3.0)
	mats["M_evac_box"] = textured("paint", Color(0.16, 0.19, 0.18), 0.5, 0.3, 1.6)
	mats["M_pipe_steel"] = pipe_paint(Color(0.62, 0.63, 0.62), true)
	var lbl := _print_mat("labels", 0.55)
	lbl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mats["M_labels"] = lbl
	# (25-11) etiquetas de la comida nueva y de las muestras de roca (tools/make_r05_tex.py)
	var l5 := _print_mat("labels_r05", 0.5)
	l5.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats["M_labels_r05"] = l5
	# planchuela del perno: acero negro con oxido en los bordes y polvo de shotcrete pegado
	mats["M_perno_placa"] = textured("rust", Color(0.66, 0.63, 0.58), 0.62, 0.55, 9.0)
	# cuarzo: transparente lechoso con reflejo fuerte; pirita: bronce palido muy metalico
	var qz := StandardMaterial3D.new()
	qz.albedo_color = Color(0.86, 0.9, 0.92, 0.55)
	qz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	qz.roughness = 0.05
	qz.metallic_specular = 0.9
	qz.rim_enabled = true
	qz.rim = 0.4
	mats["M_cuarzo"] = qz
	mats["M_pirita"] = flat(Color(0.74, 0.64, 0.38), 0.22, 0.0, 1.0)
	var film := StandardMaterial3D.new()
	film.albedo_color = Color(0.92, 0.95, 0.97, 0.22)
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.roughness = 0.08
	film.metallic_specular = 0.9
	mats["M_film"] = film
	# (25-11 b) envoltorios con arrugas de verdad (tools/make_r05_tex.py arrugas_n): plastico metalizado y papel
	# que brillan distinto en cada pliegue; sin esto se veian lisos, de plasticina
	for k in [["M_envase_barra", Color(0.1, 0.16, 0.28), 0.28, 0.55, 26.0], ["M_envase_galletas", Color(0.12, 0.2, 0.38), 0.3, 0.45, 22.0],
			["M_envase_mani", Color(0.5, 0.08, 0.09), 0.26, 0.55, 26.0], ["M_papel_choco", Color(0.27, 0.09, 0.08), 0.62, 0.0, 18.0],
			["M_foil", Color(0.72, 0.73, 0.75), 0.22, 1.0, 30.0], ["M_carton_brik", Color(0.92, 0.9, 0.86), 0.55, 0.0, 8.0]]:
		var wm := StandardMaterial3D.new()
		wm.albedo_color = k[1]
		wm.roughness = k[2]
		wm.metallic = k[3]
		wm.normal_enabled = true
		wm.normal_texture = _tex("arrugas_n")
		wm.normal_scale = 0.8 if String(k[0]) != "M_carton_brik" else 0.25
		wm.uv1_triplanar = true
		wm.uv1_scale = Vector3.ONE * float(k[4])
		mats[k[0]] = wm
	var fw: StandardMaterial3D = film.duplicate()
	fw.normal_enabled = true
	fw.normal_texture = _tex("arrugas_n")
	fw.uv1_triplanar = true
	fw.uv1_scale = Vector3.ONE * 20.0
	mats["M_film"] = fw
	# (25-11 c) envoltorios de una pieza: la impresion es la superficie (UV de la hoja labels_r05) y las arrugas
	# van como relieve de detalle en UV2 triplanar, asi no deforman la etiqueta
	for k in [["M_labels_r05_film", 0.3, 0.4, 0.9, 30.0], ["M_labels_r05_carton", 0.62, 0.0, 0.25, 10.0]]:
		var lm := StandardMaterial3D.new()
		lm.albedo_texture = _tex("labels_r05")
		lm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		lm.roughness = k[1]
		lm.metallic = k[2]
		lm.detail_enabled = true
		lm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		lm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
		lm.detail_normal = _tex("arrugas_n")
		lm.uv2_triplanar = true
		lm.uv2_scale = Vector3.ONE * float(k[4])
		lm.normal_enabled = true
		lm.normal_scale = float(k[3])
		mats[k[0]] = lm
	mats["M_maletin_pp"] = textured("plastic", Color(0.3, 0.32, 0.33), 0.55, 0.0, 6.0)
	mats["M_lonchera_azul"] = textured("plastic", Color(0.2, 0.3, 0.4), 0.45, 0.0, 8.0)
	mats["M_lonchera_tapa"] = textured("plastic", Color(0.82, 0.81, 0.77), 0.45, 0.0, 8.0)
	# (24-11) GPS de mano metalico: aluminio anodizado grafito con roces que dejan ver el metal (pintura con
	# desconchados en coordenadas del objeto, se mueve con la mano), acero inoxidable en tornillos y anillas,
	# bisel de acero granallado y goma sobremoldeada con textura. Escalas altas: el aparato mide 16 cm.
	var alu: ShaderMaterial = pipe_paint(Color(0.3, 0.31, 0.33), false, 10.0)
	alu.set_shader_parameter("local_space", true)
	alu.set_shader_parameter("dust", 0.0)
	alu.set_shader_parameter("streaks", 0.0)
	alu.set_shader_parameter("low_rust", 0.0)
	alu.set_shader_parameter("rust_amt", 0.0)
	alu.set_shader_parameter("chip_amt", 1.0)
	mats["M_gps_alu"] = alu
	# cantos diamantados (chaflanes de las piezas metalicas): metal desnudo que agarra la luz
	mats["M_gps_alu_edge"] = textured("inox", Color(0.8, 0.81, 0.83), 0.22, 1.0, 30.0)
	mats["M_gps_steel_edge"] = textured("inox", Color(0.7, 0.71, 0.72), 0.25, 1.0, 30.0)
	mats["M_gps_steel"] = textured("inox", Color(0.92, 0.92, 0.94), 0.26, 0.95, 30.0)
	mats["M_gps_bezel"] = textured("metal", Color(0.4, 0.41, 0.42), 0.55, 0.85, 22.0)
	mats["M_gps_rubber"] = textured("rubber", Color(0.11, 0.11, 0.11), 0.8, 0.0, 28.0)
	mats["M_gps_orange"] = textured("rubber", Color(0.6, 0.13, 0.1), 0.7, 0.0, 28.0)      # (24-11) rojo de senal, no naranja
	for gk in ["M_gps_rubber", "M_gps_orange"]:
		(mats[gk] as StandardMaterial3D).metallic_specular = 0.12      # la goma casi no refleja


## Impreso con UV propios (marcas del carton, rotulo del tambor): recorte alfa, sin sombra propia.
## (25-11) Muestra de mena: toma la roca escaneada y la vuelve metalica (calcopirita: bronce con empanado;
## bornita: violeta y azul tornasol). El color escaneado queda debajo como manchas de oxido y ganga.
func ore(n: Node3D, kind: String) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		for i in mi.mesh.get_surface_count():
			var src = mi.get_active_material(i)
			if not (src is StandardMaterial3D):
				continue
			var m: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
			m.metallic = 0.85 if kind == "calcopirita" else 0.7
			m.roughness = 0.32
			m.metallic_specular = 0.8
			m.albedo_color = Color(1.35, 1.12, 0.62) if kind == "calcopirita" else Color(0.82, 0.62, 1.05)
			m.rim_enabled = kind == "bornita"
			m.rim = 0.5
			m.rim_tint = 0.9
			mi.set_surface_override_material(i, m)


func _print_mat(tex: String, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(tex)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.roughness = rough
	return m


func has(name: String) -> bool:
	return lib.has(name)


## Duplica el objeto 'name'. over: {"M_frio": material} reemplaza una familia solo en esta instancia.
func spawn(name: String, parent: Node, pos: Vector3, rot_y := 0.0, over := {}, scale := Vector3.ONE) -> Node3D:
	var src: Node3D = lib[name]
	var n := src.duplicate() as Node3D
	n.transform = Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(scale), pos)
	n.set_meta("prop", name)
	parent.add_child(n)
	apply_mats(n, over)
	return n


func apply_mats(n: Node, over := {}) -> void:
	var list: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	for mi: MeshInstance3D in list:
		var mesh := mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			if sm == null:
				continue
			var key := sm.resource_name
			var m = over.get(key, mats.get(key))
			if m != null:
				mi.set_surface_override_material(i, m)


## Rotulo de inventario pegado al pecho de un robot: placa de papel del tamano justo del texto (antes el
## texto era mas ancho que la placa y quedaba flotando a los lados). 'at' = centro de la placa.
func chest_tag(body: Node3D, text: String, at: Vector3, max_w := 0.15) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 48
	tag.outline_size = 0
	tag.modulate = Color(0.12, 0.1, 0.08)
	tag.shaded = true
	tag.double_sided = false
	tag.line_spacing = -6
	var f: Font = tag.font if tag.font != null else ThemeDB.fallback_font
	var sz := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 48, -1, TextServer.BREAK_MANDATORY)
	sz.y += tag.line_spacing * (text.count("\n"))
	tag.pixel_size = max_w * 0.8 / maxf(1.0, sz.x)      # Label3D dibuja algo mas ancho que la medida de la fuente
	tag.position = at + Vector3(0, 0, 0.0035)
	body.add_child(tag)
	var plate := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(max_w, sz.y * tag.pixel_size * 1.1 + 0.014, 0.003)
	plate.mesh = pb
	plate.material_override = mats["M_paper"]
	plate.position = at
	body.add_child(plate)


## Pieza movil (puerta, cajon, tapa) dentro de un objeto instanciado.
func part(n: Node3D, child: String) -> Node3D:
	for ch in n.get_children():
		if String(ch.name).ends_with("__" + child):
			return ch
	return null


## Caja envolvente local de un objeto (incluye hijos) para colisiones.
func aabb_of(name: String) -> AABB:
	var src: Node3D = lib[name]
	var box := AABB()
	var first := true
	var list: Array = src.find_children("*", "MeshInstance3D", true, false)
	if src is MeshInstance3D:
		list.append(src)
	for mi: MeshInstance3D in list:
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != src and p != null:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Muchas copias estaticas de un objeto en una sola MultiMesh (una llamada de dibujo por superficie).
## Solo para objetos sin piezas moviles. xforms: Array[Transform3D] en coordenadas del padre.
var multi_cache := {}


func multi(name: String, parent: Node, xforms: Array, over := {}, shadows := true) -> MultiMeshInstance3D:
	var src: MeshInstance3D = lib[name]
	var ck := name + "|" + str(over.hash())
	var mesh: Mesh = multi_cache.get(ck)          # la misma malla se comparte entre trozos del nivel
	if mesh == null:
		mesh = src.mesh.duplicate()
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			if sm != null:
				var m = over.get(sm.resource_name, mats.get(sm.resource_name))
				if m != null:
					mesh.surface_set_material(i, m)
		multi_cache[ck] = mesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
