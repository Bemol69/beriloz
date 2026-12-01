extends CanvasLayer
## Interfaz con lenguaje de faena minera: todo se dibuja en codigo.
## - Tipografia industrial condensada (Bahnschrift / Stencil / Consolas del sistema).
## - Mochila de lona vista desde arriba: bolsillos con cierre, objetos sujetos con elasticos
##   y una etiqueta de carton colgando con la ficha del objeto.
## - Dialogo como radio de faena con el rostro del robot en una pantalla.
## - Medidores segmentados, avisos con franjas de peligro y tablero electrico de pausa.

const W := 854.0
const H := 480.0
const INK := Color(0.93, 0.9, 0.82)
const AMBER := Color(1.0, 0.72, 0.18)
const HAZ := Color(0.98, 0.74, 0.1)
const DARK := Color(0.06, 0.05, 0.045)
const RUST := Color(0.78, 0.2, 0.1)
const CANVAS := Color(0.43, 0.32, 0.2)
const KRAFT := Color(0.8, 0.65, 0.45)
const KIND_STAMP := {"food": "VÍVERES", "drink": "VÍVERES", "tool": "HERRAMIENTA", "pieza": "PIEZA", "key": "OBJETO CLAVE", "belt": "HERRAMIENTA"}

var world
var post: ShaderMaterial
# nodos que world.gd lee o escribe (se mantienen por compatibilidad; el dibujo los consulta)
var prompt: Label
var obj_l: Label
var an_l: Label
var menu_l: Label
var term: Control
var dlg: Control
var dlg_text: RichTextLabel
var dlg_shown := 0.0
var dlg_last := 0
var dlg_pitch := 1.0
var dlg_typing := false
var dlg_voiced := false          # la linea tiene voz grabada: sin pitidos, el medidor sigue a la voz
var dlg_rate := 42.0             # letras por segundo
var inv: Control
var menu: Control
var mapc: Control
var keypad: Control
var intro_bg: ColorRect
var intro_text: RichTextLabel
var fade_r: ColorRect
var prog_bg: Control
var prog: Control
var icons := {}

var hud: Control
var top: Control
var f_cond: Font
var f_body: Font
var f_sten: Font
var f_mono: Font
var tex_weave: ImageTexture
var tex_haz: ImageTexture
var tex_noise: ImageTexture
var t := 0.0
var toast_text := ""
var toast_t := 0.0
var toast_len := 1.0
var title_text := ""
var title_t := 0.0
var obj_prev := ""
var obj_t := 0.0
var dlg_who := ""
var dlg_col := AMBER
var dlg_open_t := 0.0
var voice := 0.0
var tag_ang := 0.0
var tag_vel := 0.0
var sel_prev := ""
var sel_t := 0.0
var backdrop: ColorRect
var backdrop_mat: ShaderMaterial
var back_k := 0.0
var note_c: Control
var note := {}
var note_t := 0.0
var note_fonts := {}


# ------------------------------------------------------------------ FUENTES Y TEXTURAS
func _sysfont(names: Array, weight := 400) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	return f


func _variant(base: Font, wdth: float, wght: float) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wdth"): wdth, TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	return v


func _make_fonts() -> void:
	var bahn := _sysfont(["Bahnschrift", "Agency FB", "Arial Narrow", "Arial"])
	f_cond = _variant(bahn, 75.0, 600.0)
	f_body = _variant(bahn, 90.0, 380.0)
	f_sten = _sysfont(["Stencil", "Impact", "Bahnschrift"], 700)
	f_mono = _sysfont(["Consolas", "Lucida Console", "Courier New"])
	ThemeDB.fallback_font = f_body


func _make_textures() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# tejido de lona: hilos que se cruzan con irregularidad
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rowv: Array = []
	var colv: Array = []
	for i in 64:
		rowv.append(rng.randf_range(-0.08, 0.08))
		colv.append(rng.randf_range(-0.08, 0.08))
	for y in 64:
		for x in 64:
			var over := ((x >> 1) + (y >> 1)) % 2 == 0
			var v := 0.5 + (0.1 if over else -0.1) + float(rowv[y] if over else colv[x]) + rng.randf_range(-0.05, 0.05)
			if rng.randf() < 0.006:
				v -= 0.3
			im.set_pixel(x, y, Color(v, v * 0.97, v * 0.92, 0.2))
	tex_weave = ImageTexture.create_from_image(im)
	# franjas de peligro diagonales
	var hz := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			hz.set_pixel(x, y, HAZ if ((x + y) / 8) % 2 == 0 else Color(0.08, 0.07, 0.06))
	tex_haz = ImageTexture.create_from_image(hz)
	# estatica de radio
	var nz := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var n := rng.randf()
			nz.set_pixel(x, y, Color(1, 0.9, 0.7, 0.9 if n > 0.93 else 0.0))
	tex_noise = ImageTexture.create_from_image(nz)


# ------------------------------------------------------------------ AYUDAS DE DIBUJO
func _hidden_label(parent: Node) -> Label:
	var l := Label.new()
	l.visible = false
	parent.add_child(l)
	return l


func _canvas(name_: String, draw_fn: Callable, vis := true) -> Control:
	var c := Control.new()
	c.name = name_
	c.position = Vector2.ZERO
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.visible = vis
	c.draw.connect(draw_fn)
	add_child(c)
	return c


func _box(c: CanvasItem, r: Rect2, col: Color, radius := 0, border := Color(0, 0, 0, 0), bw := 0, shadow := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(2, 4)
	sb.anti_aliasing = radius > 0
	c.draw_style_box(sb, r)


func _stitch(c: CanvasItem, r: Rect2, col: Color, dash := 4.0, gap := 3.0) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var s := 0.0
		while s < len:
			c.draw_line(a + dir * s, a + dir * minf(s + dash, len), col, 1.0)
			s += dash + gap


func _txt(c: CanvasItem, f: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	if outline > 0:
		c.draw_string_outline(f, pos, s, align, width, size, outline, Color(0, 0, 0, col.a * 0.85))
	c.draw_string(f, pos, s, align, width, size, col)


func _tw(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Tecla dibujada como tapa de teclado. Devuelve el ancho ocupado.
func _key(c: CanvasItem, pos: Vector2, label: String, a := 1.0) -> float:
	var w := maxf(16.0, _tw(f_cond, label, 11) + 10.0)
	_box(c, Rect2(pos + Vector2(0, 2), Vector2(w, 16)), Color(0.02, 0.02, 0.02, 0.8 * a), 3)
	_box(c, Rect2(pos, Vector2(w, 16)), Color(0.86, 0.82, 0.72, a), 3)
	_box(c, Rect2(pos + Vector2(2, 1), Vector2(w - 4, 11)), Color(0.95, 0.92, 0.84, a), 2)
	_txt(c, f_cond, pos + Vector2(0, 12), label, 11, Color(0.12, 0.1, 0.08, a), HORIZONTAL_ALIGNMENT_CENTER, w)
	return w


func _hazard(c: CanvasItem, r: Rect2, a := 1.0) -> void:
	c.draw_texture_rect(tex_haz, r, true, Color(1, 1, 1, a))


func _screw(c: CanvasItem, p: Vector2, rot := 0.6) -> void:
	c.draw_circle(p, 3.2, Color(0.12, 0.11, 0.1))
	c.draw_circle(p, 2.5, Color(0.55, 0.53, 0.5))
	var d := Vector2(cos(rot), sin(rot)) * 2.0
	c.draw_line(p - d, p + d, Color(0.2, 0.19, 0.18), 1.0)


# ------------------------------------------------------------------ CONSTRUCCION
func setup(w) -> void:
	world = w
	layer = 2
	_make_fonts()
	_make_textures()
	for id in world.ITEMS.keys():
		icons[id] = load("res://textures/icons/%s.png" % id)
	# filtro de imagen en una capa inferior
	var l0 := CanvasLayer.new()
	l0.layer = 1
	add_child(l0)
	var pr := ColorRect.new()
	pr.set_anchors_preset(Control.PRESET_FULL_RECT)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://game/post.gdshader")
	pr.material = post
	l0.add_child(pr)

	hud = _canvas("Hud", _draw_hud)
	prompt = _hidden_label(hud)
	obj_l = _hidden_label(hud)
	an_l = _hidden_label(hud)
	prog_bg = Control.new()
	prog_bg.visible = false
	hud.add_child(prog_bg)
	prog = Control.new()
	prog_bg.add_child(prog)

	dlg = _canvas("Radio", _draw_radio, false)
	dlg_text = RichTextLabel.new()
	dlg_text.position = Vector2(236, 376)
	dlg_text.size = Vector2(474, 70)
	dlg_text.bbcode_enabled = true
	dlg_text.scroll_active = false
	dlg_text.add_theme_font_override("normal_font", f_body)
	# subtitulo (pedido del usuario 2026-11-13): centrado abajo, letra grande con contorno oscuro
	dlg_text.add_theme_font_size_override("normal_font_size", 20)
	dlg_text.add_theme_color_override("default_color", Color(0.97, 0.95, 0.9))
	dlg_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	dlg_text.add_theme_constant_override("outline_size", 5)
	dlg_text.add_theme_constant_override("line_separation", 2)
	dlg_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dlg_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	dlg_text.fit_content = false
	dlg_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(dlg_text)

	# gotas de agua sobre la visera (lente refractiva, gotas_casco.gdshader)
	drop_rect = ColorRect.new()
	drop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	drop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_mat = ShaderMaterial.new()
	drop_mat.shader = load("res://game/gotas_casco.gdshader")
	drop_mat.set_shader_parameter("trail_tex", load("res://textures/fx_gotas_rastro.png"))
	drop_rect.material = drop_mat
	drop_rect.visible = false
	add_child(drop_rect)
	# fondo con niebla para la mochila y las notas (mundo desenfocado y oscurecido)
	backdrop = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_mat = ShaderMaterial.new()
	backdrop_mat.shader = load("res://game/fog_backdrop.gdshader")
	var fnz := FastNoiseLite.new()
	fnz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnz.frequency = 0.012
	fnz.fractal_octaves = 4
	var fnt := NoiseTexture2D.new()
	fnt.width = 256
	fnt.height = 256
	fnt.seamless = true
	fnt.noise = fnz
	backdrop_mat.set_shader_parameter("fog_noise", fnt)
	backdrop_mat.set_shader_parameter("amount", 0.0)
	backdrop.material = backdrop_mat
	backdrop.visible = false
	add_child(backdrop)
	inv = _canvas("Mochila", _draw_pack, false)
	note_c = _canvas("Nota", _draw_note, false)
	menu = _canvas("Tablero", _draw_menu, false)
	term = _canvas("Terminal", _draw_term, false)
	keypad = _canvas("Teclado", _draw_keypad, false)
	menu_l = _hidden_label(menu)

	mapc = Control.new()
	mapc.position = Vector2(W * 0.5 - 250, 30)
	mapc.size = Vector2(500, 420)
	mapc.visible = false
	mapc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mapc.draw.connect(_draw_map)
	add_child(mapc)
	top = _canvas("Avisos", func():
		if toast_t > 0.0 and world.ui_mode != "map" and world.ui_mode != "menu":
			_draw_toast(top))

	# prologo y fundido
	intro_bg = ColorRect.new()
	intro_bg.color = Color(0, 0, 0, 0.55)
	intro_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_bg.visible = false
	add_child(intro_bg)
	intro_text = RichTextLabel.new()
	intro_text.position = Vector2(W * 0.5 - 330, H * 0.5 - 60)
	intro_text.size = Vector2(660, 140)
	intro_text.bbcode_enabled = true
	intro_text.scroll_active = false
	intro_text.add_theme_font_override("normal_font", f_body)
	intro_text.add_theme_font_size_override("normal_font_size", 21)
	intro_text.add_theme_color_override("default_color", INK)
	intro_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_bg.add_child(intro_text)
	var skip := _canvas("Saltar", func():
		var c: Control = intro_bg.get_node("Saltar")
		var x := W - 120.0
		x += _key(c, Vector2(x, H - 30), "ESPACIO", 0.7) + 6
		_txt(c, f_cond, Vector2(x, H - 18), "SALTAR", 11, Color(1, 1, 1, 0.55)))
	remove_child(skip)
	intro_bg.add_child(skip)
	fade_r = ColorRect.new()
	fade_r.color = Color(0, 0, 0, 0)
	fade_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_r)
	call_deferred("_ignore_mouse", self)


# ------------------------------------------------------------------ API USADA POR world.gd
func toast(text: String, secs := 3.5) -> void:
	toast_text = text
	toast_t = secs
	toast_len = secs


func show_title(text: String) -> void:
	title_text = text
	title_t = 5.0


func dialog(who: String, text: String, pitch: float) -> void:
	if not dlg.visible:
		dlg_open_t = 0.0
	dlg.visible = true
	dlg_who = who
	var r = world.dlg_robot
	dlg_col = r.paint if r != null else AMBER
	dlg_text.text = text
	dlg_text.visible_characters = 0
	dlg_shown = 0.0
	dlg_last = 0
	dlg_pitch = pitch
	dlg_typing = true
	dlg_rate = 42.0


func dialog_finish() -> void:
	dlg_typing = false
	dlg_text.visible_characters = -1


func inv_refresh() -> void:
	var id := _sel_id()
	if id != sel_prev:
		tag_vel += 2.6 if randf() > 0.5 else -2.6
		sel_prev = id
		sel_t = 0.0
	inv.queue_redraw()


func _sel_id() -> String:
	var ids: Array = world.pocket_items(world.pocket)
	return String(ids[world.inv_sel]) if world.inv_sel < ids.size() else ""


# ------------------------------------------------------------------ HUD
func _draw_hud() -> void:
	var c := hud
	var playing: bool = world.mode == "play"
	var free: bool = world.ui_mode == ""
	# mira: punto y, si hay algo con que interactuar, un anillo que respira
	if playing and free:
		c.draw_rect(Rect2(W * 0.5 - 1, H * 0.5 - 1, 2, 2), Color(1, 1, 1, 0.6))
		if prompt.text != "":
			c.draw_arc(Vector2(W * 0.5, H * 0.5), 7.0 + sin(t * 4.0), 0, TAU, 24, Color(AMBER, 0.75), 1.2)
			_draw_prompt(c, prompt.text)
	if playing and world.ui_mode in ["", "dialog", "search"]:
		_draw_objective(c)
		if world.ui_mode != "dialog":
			_draw_gauges(c)
		if an_l.text != "":
			_draw_analyzer(c)
	if prog_bg.visible:
		_draw_search(c)
	if title_t > 0.0:
		_draw_title(c)
	_draw_drops(c)


## Gotas sobre la vista: una gota del techo golpea la visera del casco, se queda un instante y resbala a
## tirones dejando un rastro mojado. Se dibujan con gotas_casco.gdshader (lente que refracta la imagen).
var drops: Array = []          # [x, y, edad, radio, x0, y0, semilla, vel]
var drop_rect: ColorRect
var drop_mat: ShaderMaterial


func droplet() -> void:
	if drops.size() >= 8:
		drops.pop_front()
	var x := randf_range(W * 0.15, W * 0.85)
	var y := randf_range(H * 0.02, H * 0.35)
	drops.append([x, y, 0.0, randf_range(H * 0.03, H * 0.048), x, y, randf(), 0.0])


func _draw_drops(_c: CanvasItem) -> void:
	pass


func _update_drops(d: float) -> void:
	for dr in drops:
		var age: float = float(dr[2]) + d
		dr[2] = age
		# se queda pegada 0.3 s; despues resbala a tirones (se frena y suelta), cada vez mas rapido
		if age > 0.3:
			var tug := 0.35 + 0.65 * absf(sin(age * 5.0 + float(dr[6]) * 9.0))
			dr[7] = minf(float(dr[7]) + d * 150.0 * tug, 170.0) * (0.9 if tug < 0.5 else 1.0)
			dr[1] = float(dr[1]) + float(dr[7]) * d
			dr[0] = float(dr[0]) + sin(age * 2.3 + float(dr[6]) * 6.0) * d * 4.0
			# pierde agua en el rastro
			dr[3] = maxf(float(dr[3]) - d * 2.0, H * 0.016)
	drops = drops.filter(func(x): return float(x[2]) < 2.6 and float(x[1]) < H + 20.0)
	drop_rect.visible = drops.size() > 0
	if not drop_rect.visible:
		return
	var a1: Array[Vector4] = []
	var a2: Array[Vector4] = []
	for i in 8:
		if i < drops.size():
			var dr: Array = drops[i]
			var al := 1.0 - smoothstep(1.9, 2.6, float(dr[2]))
			al *= smoothstep(0.0, 0.05, float(dr[2]))
			a1.append(Vector4(float(dr[0]) / W, float(dr[1]) / H, float(dr[2]), float(dr[3]) / H))
			a2.append(Vector4(float(dr[4]) / W, float(dr[5]) / H, float(dr[6]), al))
		else:
			a1.append(Vector4.ZERO)
			a2.append(Vector4.ZERO)
	drop_mat.set_shader_parameter("drops", a1)
	drop_mat.set_shader_parameter("starts", a2)
	drop_mat.set_shader_parameter("count", drops.size())
	var vs := get_viewport().get_visible_rect().size
	drop_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))


func _draw_prompt(c: CanvasItem, s: String) -> void:
	## sobrio: tecla + accion, sin caja; legible sobre cualquier fondo por la sombra
	var keyl := ""
	var body := s
	if s.begins_with("[") and s.find("]") > 0:
		keyl = s.substr(1, s.find("]") - 1)
		body = s.substr(s.find("]") + 1).strip_edges()
	var tw := _tw(f_body, body, 13)
	var total := tw + (26.0 if keyl != "" else 0.0)
	var x := W * 0.5 - total * 0.5
	var y := H * 0.5 + 22
	if keyl != "":
		x += _key(c, Vector2(x, y), keyl, 0.85) + 8
	_txt(c, f_body, Vector2(x + 1, y + 13), body, 13, Color(0, 0, 0, 0.6))
	_txt(c, f_body, Vector2(x, y + 12), body, 13, Color(0.92, 0.9, 0.86, 0.92) if keyl != "" else Color(0.8, 0.78, 0.74, 0.6))


func _draw_objective(c: CanvasItem) -> void:
	## linea fina ambar, rotulo pequeno y la tarea en letra normal (sin cintas ni adornos)
	var s := obj_l.text
	if s != obj_prev:
		obj_prev = s
		obj_t = 0.0
	if s == "":
		return
	var a := clampf(obj_t * 2.0, 0.0, 1.0)
	var x := 18.0 + (1.0 - a) * -10.0
	c.draw_rect(Rect2(x, 16, 2, 30), Color(AMBER, 0.85 * a))
	_txt(c, f_cond, Vector2(x + 9, 25), "OBJETIVO", 9, Color(0.75, 0.72, 0.66, 0.75 * a), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
	_txt(c, f_body, Vector2(x + 10, 42), s, 14, Color(0, 0, 0, 0.55 * a))
	_txt(c, f_body, Vector2(x + 9, 41), s, 14, Color(0.94, 0.92, 0.88, 0.95 * a))
	if obj_t < 2.0:
		c.draw_rect(Rect2(x, 16, 2, 30), Color(1, 0.85, 0.5, (1.0 - obj_t / 2.0) * 0.8))


func _draw_gauges(c: CanvasItem) -> void:
	## tres lineas finas abajo a la izquierda; se acentuan solo cuando un valor esta bajo
	var vals := [["ALIENTO", float(world.player.stamina), Color(0.86, 0.85, 0.8)],
			["COMIDA", float(world.hunger), Color(0.9, 0.62, 0.3)],
			["AGUA", float(world.thirst), Color(0.5, 0.68, 0.85)]]
	var x := 18.0
	var y0 := H - 50.0
	for i in 3:
		var y := y0 + i * 14.0
		var v: float = vals[i][1]
		var col: Color = vals[i][2]
		var low := v < 0.25
		var a := 0.9 if low else 0.6
		if low:
			col = Color(1.0, 0.35, 0.25).lerp(col, 0.5 + 0.5 * sin(t * 5.0))
		_txt(c, f_cond, Vector2(x, y + 4), vals[i][0], 9, Color(0.8, 0.78, 0.72, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		var bx := x + 52
		c.draw_rect(Rect2(bx, y, 110, 3), Color(0, 0, 0, 0.45))
		c.draw_rect(Rect2(bx, y, 110 * v, 3), Color(col, a))


func _draw_analyzer(c: CanvasItem) -> void:
	## el analizador como instrumento: pantalla LCD oscura con marco delgado
	var p := an_l.text.split(" ", false)
	if p.size() < 5:
		return
	var o2 := p[2].trim_suffix("%").to_float()
	var ch4 := p[4].trim_suffix("%").to_float()
	var r := Rect2(W - 150, 14, 132, 40)
	_box(c, r, Color(0.05, 0.05, 0.045, 0.78), 3, Color(0.4, 0.38, 0.34, 0.6), 1)
	var lit := Color(0.95, 0.75, 0.4)
	_txt(c, f_cond, r.position + Vector2(8, 11), "GAS · ANALIZADOR", 8, Color(0.7, 0.68, 0.62, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var led := Color(0.9, 0.35, 0.15) if fmod(t, 1.6) < 0.12 else Color(0.3, 0.12, 0.06)
	c.draw_circle(r.position + Vector2(r.size.x - 8, 8), 2.0, led)
	var o2_ok := o2 >= 19.5
	_txt(c, f_mono, r.position + Vector2(8, 24), "O₂", 10, Color(lit, 0.6))
	_txt(c, f_mono, r.position + Vector2(30, 24), "%5.1f %%" % o2, 11, lit if o2_ok else Color(1, 0.3, 0.15))
	_txt(c, f_mono, r.position + Vector2(8, 35), "CH₄", 10, Color(lit, 0.6))
	_txt(c, f_mono, r.position + Vector2(30, 35), "%5.1f %%" % ch4, 11, lit if ch4 < 1.0 else Color(1, 0.3, 0.15))
	var bx := r.position.x + 88
	c.draw_rect(Rect2(bx, r.position.y + 19, 36, 2), Color(1, 1, 1, 0.1))
	c.draw_rect(Rect2(bx, r.position.y + 19, 36 * clampf((o2 - 17.0) / 4.0, 0.0, 1.0), 2), Color(lit, 0.85))
	c.draw_rect(Rect2(bx, r.position.y + 30, 36, 2), Color(1, 1, 1, 0.1))
	c.draw_rect(Rect2(bx, r.position.y + 30, 36 * clampf(ch4 / 1.5, 0.0, 1.0), 2), Color(lit, 0.85))


func _draw_search(c: CanvasItem) -> void:
	var f := clampf(prog.size.x / 160.0, 0.0, 1.0)
	var x := W * 0.5 - 60
	var y := H * 0.5 + 46
	_txt(c, f_body, Vector2(x, y - 5), "Revisando…", 12, Color(0.9, 0.88, 0.84, 0.85))
	c.draw_rect(Rect2(x, y, 120, 2), Color(0, 0, 0, 0.5))
	c.draw_rect(Rect2(x, y, 120 * f, 2), Color(AMBER, 0.9))


func _toast_head(s: String) -> Array:
	if s.begins_with("Encontraste"):
		return ["HALLAZGO", AMBER]
	if s.begins_with("Recibiste"):
		return ["EQUIPO RECIBIDO", Color(0.95, 0.8, 0.45)]
	if s.begins_with("Creaste"):
		return ["FABRICADO", Color(1.0, 0.6, 0.2)]
	if s.begins_with("Comiste") or s.begins_with("Bebiste"):
		return ["RACIÓN", Color(0.9, 0.85, 0.7)]
	if s.contains("no combinan") or s.begins_with("No "):
		return ["ATENCIÓN", Color(1, 0.35, 0.2)]
	return ["AVISO", Color(0.9, 0.85, 0.7)]


func _draw_toast(c: CanvasItem) -> void:
	## aviso sobrio: panel translucido con linea de color a la izquierda, sin franjas de peligro
	var head := _toast_head(toast_text)
	# (18-11) los avisos largos se salian de la pantalla: se cortan por palabras a un 72 % del ancho
	var max_w := W * 0.72
	var lines: Array = []
	for para in toast_text.split("\n"):
		var cur := ""
		for word in para.split(" "):
			var cand: String = word if cur == "" else cur + " " + word
			if cur != "" and _tw(f_body, cand, 13) > max_w:
				lines.append(cur)
				cur = word
			else:
				cur = cand
		lines.append(cur)
	var tw := 0.0
	for l in lines:
		tw = maxf(tw, _tw(f_body, l, 13))
	var w := maxf(tw, _tw(f_cond, head[0], 9)) + 28.0
	var h := 22.0 + lines.size() * 16.0
	var age := toast_len - toast_t
	var a := clampf(toast_t * 1.5, 0.0, 1.0) * clampf(age * 5.0, 0.0, 1.0)
	var x := W * 0.5 - w * 0.5
	var y := 372.0 if world.ui_mode == "inv" else 70.0
	_box(c, Rect2(x, y, w, h), Color(0.04, 0.04, 0.035, 0.7 * a), 2)
	c.draw_rect(Rect2(x, y, 2, h), Color(head[1], 0.9 * a))
	_txt(c, f_cond, Vector2(x + 12, y + 13), head[0], 9, Color(head[1], 0.85 * a), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	for i in lines.size():
		_txt(c, f_body, Vector2(x + 12, y + 30 + i * 16.0), lines[i], 13, Color(0.93, 0.91, 0.87, a))


func _draw_title(c: CanvasItem) -> void:
	var a := clampf(minf(title_t, 5.0 - title_t) * 1.2, 0.0, 1.0)
	var shown := int(clampf((5.0 - title_t) * 30.0, 0.0, title_text.length()))
	var s := title_text.substr(0, shown)
	var size := 30
	var y := H * 0.33
	var tw := _tw(f_sten, title_text, size)
	var x := W * 0.5 - tw * 0.5
	_hazard(c, Rect2(x - 24, y - 34, tw + 48, 6), a)
	_hazard(c, Rect2(x - 24, y + 12, tw + 48, 6), a)
	_txt(c, f_sten, Vector2(x, y), s, size, Color(0.98, 0.9, 0.7, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)


# ------------------------------------------------------------------ RADIO (DIALOGO)
func _draw_radio() -> void:
	## dialogo como SUBTITULO: centrado abajo, letra grande; arriba el nombre de quien habla en su color.
	## Detras una banda oscura suave del tamano del texto (legible sobre cualquier fondo).
	var c := dlg
	var a := 1.0 - pow(1.0 - clampf(dlg_open_t * 5.0, 0.0, 1.0), 3.0)
	var tw := 640.0
	var bottom := H - 26.0
	var box := Rect2(W * 0.5 - tw * 0.5, bottom - 90.0, tw, 90.0)
	dlg_text.position = box.position
	dlg_text.size = box.size
	dlg_text.modulate.a = a
	# alto real de las lineas escritas hasta ahora (para ajustar la banda y subir el nombre)
	var lines := maxi(1, dlg_text.get_line_count())
	var lh := 26.0
	var th := lines * lh
	var widest := 0.0
	for ln in dlg_text.get_parsed_text().split("
"):
		widest = maxf(widest, _tw(f_body, ln, 20))
	var bw := minf(tw, widest) + 40.0
	var band := Rect2(W * 0.5 - bw * 0.5, bottom - th - 30.0, bw, th + 40.0)
	c.draw_rect(band, Color(0, 0, 0, 0.42 * a))
	c.draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 1), Color(dlg_col, 0.5 * a))
	# nombre de quien habla, centrado sobre el texto
	var who := dlg_who.to_upper()
	var nw := _tw(f_cond, who, 12)
	_txt(c, f_cond, Vector2(W * 0.5 - nw * 0.5, band.position.y + 16), who, 12, Color(dlg_col.lightened(0.35), a), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	# vumetro chico al lado del nombre (sigue la voz)
	for i in 5:
		var bh := 2.0 + i * 1.4
		var on := float(i) < 1.0 + voice * 4.0
		c.draw_rect(Rect2(W * 0.5 + nw * 0.5 + 8 + i * 4.0, band.position.y + 14 - bh, 2, bh), Color(dlg_col, (0.85 if on else 0.15) * a))
	if not dlg_typing and fmod(t, 1.2) < 0.85:
		# a la derecha de la banda, abajo: nunca encima del nombre aunque la frase sea corta
		var kx := band.end.x + 8
		kx += _keycap(c, Vector2(kx, band.end.y - 17), "E", 0.75) + 4
		_txt(c, f_body, Vector2(kx, band.end.y - 6), "seguir", 10, Color(1, 1, 1, 0.55))


func _draw_face(c: CanvasItem, scr: Rect2) -> void:
	c.draw_rect(scr.grow(3), Color(0.03, 0.03, 0.025))
	c.draw_rect(scr, Color(0.12, 0.085, 0.05))
	# halo calido del visor
	var ctr := scr.get_center() + Vector2(0, 4 + sin(t * 1.9) * 1.2)
	for i in 4:
		c.draw_circle(ctr + Vector2(0, -8), 40.0 - i * 8.0, Color(1, 0.6, 0.2, 0.04))
	var paint := dlg_col
	# cuello, cabeza y antena
	c.draw_rect(Rect2(ctr + Vector2(-8, 18), Vector2(16, 14)), Color(0.4, 0.4, 0.42))
	c.draw_rect(Rect2(ctr + Vector2(-34, -24), Vector2(68, 44)), paint.darkened(0.45))
	c.draw_rect(Rect2(ctr + Vector2(-32, -26), Vector2(64, 42)), paint)
	c.draw_rect(Rect2(ctr + Vector2(-32, -26), Vector2(64, 4)), paint.lightened(0.3))
	c.draw_rect(Rect2(ctr + Vector2(-32, 8), Vector2(64, 8)), paint.darkened(0.25))
	c.draw_line(ctr + Vector2(22, -26), ctr + Vector2(25, -44), Color(0.6, 0.6, 0.62), 2.0)
	c.draw_circle(ctr + Vector2(25, -45), 2.5, Color(1, 0.2, 0.1) if fmod(t, 0.9) < 0.3 else Color(0.35, 0.08, 0.04))
	# visor: late con la voz
	var glow := 0.55 + 0.45 * voice
	c.draw_rect(Rect2(ctr + Vector2(-27, -13), Vector2(54, 14)), Color(0.05, 0.03, 0.02))
	c.draw_rect(Rect2(ctr + Vector2(-25, -11), Vector2(50, 10)), Color(1.0, 0.65 + 0.2 * glow, 0.25, 0.4 + 0.6 * glow))
	# onda de voz en la parte baja de la pantalla
	var base := scr.end.y - 10
	var prev := Vector2(scr.position.x + 4, base)
	for i in range(1, 31):
		var x := scr.position.x + 4 + i * 3.0
		var amp := voice * 6.0 * sin(i * 0.9 + t * 25.0) * sin(float(i) / 30.0 * PI)
		var p := Vector2(x, base + amp)
		c.draw_line(prev, p, Color(1, 0.7, 0.25, 0.8), 1.0)
		prev = p
	# lineas de barrido, estatica y vidrio
	for y in range(int(scr.position.y), int(scr.end.y), 2):
		c.draw_line(Vector2(scr.position.x, y), Vector2(scr.end.x, y), Color(0, 0, 0, 0.22), 1.0)
	var off := Vector2(randi() % 64, randi() % 64)
	c.draw_texture_rect_region(tex_noise, scr, Rect2(off, scr.size), Color(1, 1, 1, 0.25 if dlg_open_t > 0.3 else 1.0))
	c.draw_rect(Rect2(scr.position + Vector2(3, 3), Vector2(scr.size.x - 6, 10)), Color(1, 1, 1, 0.05))
	c.draw_rect(scr, Color(0, 0, 0, 0.7), false, 2.0)


# ------------------------------------------------------------------ MOCHILA (rediseno 2026-11-16)
## La mochila abierta se dibuja en 3D (world.bag_vp) sobre el fondo con niebla. Arriba, los tres bolsillos
## como pestanas de texto; sobre cada casilla, el marco de seleccion; a la derecha, la ficha del objeto en un
## panel oscuro translucido con su modelo girando. Sin cajas dibujadas ni texturas de juguete.
const BAG_RECT := Rect2(14, 40, 470, 392)
var glow_tex: GradientTexture2D


func _draw_pack() -> void:
	var c := inv
	var k := clampf(world.bag_t, 0.0, 1.0)
	var vt: Texture2D = world.bag_vp.get_texture() if world.bag_vp != null else null
	if vt != null:
		var r := BAG_RECT
		r.position.y += (1.0 - k) * 18.0
		c.draw_texture_rect(vt, r, false, Color(1, 1, 1, k))
	# pestanas de los bolsillos
	var x := BAG_RECT.position.x + 18.0
	var y := 34.0
	_txt(c, f_cond, Vector2(x, y - 12), "MOCHILA", 10, Color(INK, 0.45 * k))
	var names: Array = world.POCKETS
	for i in 3:
		var active: bool = i == world.pocket
		var label := "%s" % String(names[i]).to_upper()
		var n: int = world.pocket_items(i).size()
		var col := Color(1.0, 0.86, 0.6, k) if active else Color(INK, 0.42 * k)
		_txt(c, f_cond, Vector2(x, y + 6), str(i + 1), 9, Color(col, col.a * 0.7))
		x += 9.0
		_txt(c, f_cond, Vector2(x, y + 6), label, 14, col)
		var w := _tw(f_cond, label, 14)
		_txt(c, f_cond, Vector2(x + w + 3, y - 1), str(n), 9, Color(col, col.a * 0.8))
		if active:
			c.draw_rect(Rect2(x, y + 11, w, 2), Color(1.0, 0.72, 0.3, k))
		x += w + 28.0
	# marco de seleccion y marca de combinar sobre las casillas (proyectadas desde el 3D)
	var ids: Array = world.pocket_items(world.pocket)
	if world.bag_cam != null and k > 0.5 and world.bag_swap <= 0.0 and world.bag_pocket == world.pocket:
		for i in mini(ids.size(), 12):
			var p: Vector2 = world.bag_slot_screen(i, BAG_RECT)
			if String(ids[i]) == String(world.inv_mark):
				_frame(c, Rect2(p - Vector2(25, 23), Vector2(50, 46)), Color(1.0, 0.35, 0.25, 0.9), 2.0)
			var qty := int(world.inventory.get(ids[i], 1))
			if qty > 1:
				_txt(c, f_cond, p + Vector2(14, 20), "x%d" % qty, 11, Color(INK, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		if world.inv_sel < ids.size():
			var sp: Vector2 = world.bag_slot_screen(world.inv_sel, BAG_RECT)
			var pulse := 1.0 + 0.03 * sin(t * 4.0)
			var rr := Rect2(sp - Vector2(26, 24) * pulse, Vector2(52, 48) * pulse)
			for g in 4:
				_box(c, rr.grow(2 + g * 2), Color(0, 0, 0, 0), 7 + g, Color(1, 1, 1, 0.05 - g * 0.01), 1)
			_box(c, rr, Color(1, 1, 1, 0.04), 6, Color(1, 1, 1, 0.85), 1)
		elif ids.is_empty():
			_txt(c, f_body, Vector2(BAG_RECT.position.x, BAG_RECT.get_center().y + 60), "Este bolsillo está vacío.", 13, Color(INK, 0.5), HORIZONTAL_ALIGNMENT_CENTER, BAG_RECT.size.x)
	# leyenda de teclas abajo, sobria
	var lx := 22.0
	var ly := H - 26.0
	for pair in [["WASD", "Mover"], ["E", "Usar"], ["C", "Combinar"], ["1 2 3", "Bolsillo"], ["TAB", "Cerrar"]]:
		lx += _keycap(c, Vector2(lx, ly), pair[0], k) + 6
		_txt(c, f_body, Vector2(lx, ly + 11), pair[1], 11, Color(INK, 0.7 * k))
		lx += _tw(f_body, pair[1], 11) + 16
	_draw_card(c)


func _frame(c: CanvasItem, r: Rect2, col: Color, w: float) -> void:
	var L := 8.0
	for cn in [[r.position, Vector2(1, 0), Vector2(0, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)], [r.end, Vector2(-1, 0), Vector2(0, -1)]]:
		c.draw_line(cn[0], cn[0] + cn[1] * L, col, w)
		c.draw_line(cn[0], cn[0] + cn[2] * L, col, w)


## Tecla como chapita oscura con borde claro (sin el aspecto de juguete de antes).
func _keycap(c: CanvasItem, pos: Vector2, label: String, a := 1.0) -> float:
	var w := maxf(15.0, _tw(f_cond, label, 10) + 9.0)
	_box(c, Rect2(pos, Vector2(w, 15)), Color(0.08, 0.08, 0.08, 0.75 * a), 3, Color(1, 1, 1, 0.45 * a), 1)
	_txt(c, f_cond, pos + Vector2(0, 11), label, 10, Color(INK, 0.95 * a), HORIZONTAL_ALIGNMENT_CENTER, w)
	return w


const KIND_COL := {"food": Color(0.95, 0.66, 0.2), "drink": Color(0.45, 0.68, 0.95), "tool": Color(0.45, 0.82, 0.86),
		"pieza": Color(0.72, 0.72, 0.68), "key": Color(0.9, 0.32, 0.22)}
const KIND_TXT := {"food": "Víveres · comida", "drink": "Víveres · bebida", "tool": "Herramienta", "pieza": "Pieza · se combina", "key": "Objeto clave", "belt": "Herramienta"}


## Ficha del objeto: panel oscuro translucido, modelo 3D girando con un halo de luz, nombre, tipo, cantidad,
## descripcion y las acciones con su tecla.
func _draw_card(c: CanvasItem) -> void:
	var k := clampf(world.bag_t, 0.0, 1.0)
	var body := Rect2(W - 300, 48, 280, 372)
	body.position.x += (1.0 - k) * 24.0 + (1.0 - clampf(sel_t * 5.0, 0.0, 1.0)) * 6.0
	_box(c, Rect2(body.position + Vector2(0, 6), body.size), Color(0, 0, 0, 0.35 * k), 10)
	_box(c, body, Color(0.045, 0.045, 0.045, 0.78 * k), 10, Color(1, 1, 1, 0.1 * k), 1)
	var id := _sel_id()
	var win := Rect2(body.position.x + 1, body.position.y + 1, body.size.x - 2, 178)
	var cx := win.get_center()
	# luz suave detras del objeto (degradado radial continuo, sin anillos)
	if glow_tex == null:
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		glow_tex = GradientTexture2D.new()
		glow_tex.gradient = g
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		glow_tex.width = 256
		glow_tex.height = 256
	var gr := Vector2(135, 100)
	c.draw_texture_rect(glow_tex, Rect2(cx + Vector2(0, 4) - gr, gr * 2.0), false, Color(1.0, 0.8, 0.55, 0.26 * k))
	c.draw_line(Vector2(body.position.x + 18, win.end.y), Vector2(body.end.x - 18, win.end.y), Color(1, 1, 1, 0.08 * k), 1.0)
	if id == "":
		_txt(c, f_cond, Vector2(body.position.x, cx.y + 4), "Nada seleccionado", 15, Color(INK, 0.45 * k), HORIZONTAL_ALIGNMENT_CENTER, body.size.x)
		return
	var it: Dictionary = world.ITEMS[id]
	var kind: String = it["k"]
	var kc: Color = KIND_COL.get(kind, INK)
	var vt: Texture2D = world.item_vp.get_texture() if world.item_vp != null and world.item3d != null else null
	if vt != null:
		var vs := vt.get_size()
		var sc := minf(win.size.x / vs.x, win.size.y / vs.y) * 0.95
		var sz := vs * sc
		c.draw_texture_rect(vt, Rect2(cx - sz * 0.5, sz), false, Color(1, 1, 1, k))
	var x0 := body.position.x + 20
	var y0 := win.end.y + 30
	_txt(c, f_cond, Vector2(x0, y0), String(it["n"]), 21, Color(INK, k), HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 40)
	var kt: String = KIND_TXT.get(kind, "Pieza")
	c.draw_circle(Vector2(x0 + 3, y0 + 13), 3.0, Color(kc, k))
	_txt(c, f_body, Vector2(x0 + 11, y0 + 17), kt, 11, Color(kc, 0.9 * k))
	var n: int = int(world.inventory.get(id, 1))
	if n > 1:
		_txt(c, f_cond, Vector2(body.end.x - 60, y0), "x%d" % n, 17, Color(INK, 0.7 * k), HORIZONTAL_ALIGNMENT_RIGHT, 40)
	c.draw_multiline_string(f_body, Vector2(x0, y0 + 42), String(it["d"]), HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 40, 12, 5, Color(INK, 0.78 * k))
	var act := "Comer" if kind == "food" else ("Beber" if kind == "drink" else ("Combinar" if kind == "pieza" else "Examinar"))
	var keyl := "C" if kind == "pieza" else "E"
	if String(world.inv_mark) != "":
		keyl = "C"
		act = ("Combinar con " + String(world.ITEMS[world.inv_mark]["n"]).to_lower()) if world.inv_mark != id else "Soltar la marca"
	var ay := body.end.y - 34
	c.draw_line(Vector2(x0, ay - 10), Vector2(body.end.x - 20, ay - 10), Color(1, 1, 1, 0.08 * k), 1.0)
	var kx := x0
	kx += _keycap(c, Vector2(kx, ay), keyl, k) + 8
	_txt(c, f_body, Vector2(kx, ay + 11), act, 12, Color(INK, 0.9 * k), HORIZONTAL_ALIGNMENT_LEFT, body.end.x - 20 - kx)


# ------------------------------------------------------------------ NOTAS DE PAPEL
## La hoja aparece en grande sobre el fondo con niebla, un poco ladeada, con sombra; la letra depende de quien
## la escribio (manuscrita, apurada, maquina de escribir, impresora) y se acomoda a las lineas del papel.
const NOTE_FONTS := {"mano": "res://fonts/Caveat.ttf", "apuro": "res://fonts/ReenieBeanie.ttf",
		"maquina": "res://fonts/SpecialElite.ttf", "impreso": "res://fonts/CourierPrime.ttf"}
## papel -> [margen izq, margen der, primera linea, interlineado] como fraccion del papel
const NOTE_LAYOUT := {"papel_rayas": [0.15, 0.06, 0.14, 0.0397], "papel_cuadro": [0.08, 0.07, 0.07, 0.0517],
		"papel_form": [0.08, 0.08, 0.17, 0.034], "papel_impreso": [0.08, 0.08, 0.14, 0.032], "papel_carton": [0.08, 0.07, 0.16, 0.075]}


func show_note(data: Dictionary) -> void:
	note = data
	note_t = 0.0
	note_c.visible = true


func hide_note() -> void:
	note_c.visible = false


func _note_font(style: String) -> Font:
	if not note_fonts.has(style):
		note_fonts[style] = load(NOTE_FONTS.get(style, NOTE_FONTS["mano"]))
	return note_fonts[style]


func _draw_note() -> void:
	if note.is_empty():
		return
	var c := note_c
	var a := clampf(note_t / 0.25, 0.0, 1.0)
	var paper: String = note.get("paper", "papel_rayas")
	var tex: Texture2D = load("res://textures/notes/%s.png" % paper)
	var ts := tex.get_size()
	var ph := 430.0 if paper != "papel_carton" else 300.0
	var pw := ph * ts.x / ts.y
	var ctr := Vector2(W * 0.5, H * 0.5 + 4 + (1.0 - a) * 20.0)
	var ang := -0.025 if paper != "papel_carton" else 0.03
	c.draw_set_transform(ctr + Vector2(8, 10), ang, Vector2.ONE)
	for g in 6:
		_box(c, Rect2(-pw * 0.5 - g * 3, -ph * 0.5 - g * 3, pw + g * 6, ph + g * 6), Color(0, 0, 0, 0.05 * a), 6 + g * 3)
	c.draw_set_transform(ctr, ang, Vector2.ONE)
	c.draw_texture_rect(tex, Rect2(-pw * 0.5, -ph * 0.5, pw, ph), false, Color(1, 1, 1, a))
	var style: String = note.get("style", "mano")
	var f := _note_font(style)
	var lay: Array = NOTE_LAYOUT.get(paper, NOTE_LAYOUT["papel_rayas"])
	var lh: float = float(lay[3]) * ph
	var size := int(lh * (1.25 if style in ["mano", "apuro"] else 0.62))
	if paper == "papel_cuadro":
		size = int(lh * 0.92)
	var x0: float = -pw * 0.5 + float(lay[0]) * pw
	var maxw: float = pw * (1.0 - float(lay[0]) - float(lay[1]))
	var y: float = -ph * 0.5 + float(lay[2]) * ph
	var ink := Color(0.12, 0.17, 0.36, 0.92 * a) if style in ["mano", "apuro"] else Color(0.1, 0.1, 0.1, 0.92 * a)
	var lines: Array = []
	for para in String(note["text"]).split("\n"):
		if para == "":
			lines.append("")
			continue
		var cur := ""
		for word in para.split(" "):
			var test := word if cur == "" else cur + " " + word
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > maxw and cur != "":
				lines.append(cur)
				cur = word
			else:
				cur = test
		lines.append(cur)
	# si no cabe, se achica la letra
	var avail: float = ph * 0.9 - (y + ph * 0.5)
	if lines.size() * lh > avail:
		var kk: float = avail / (lines.size() * lh)
		lh *= kk
		size = int(size * kk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(note.get("title", "")))
	for i in lines.size():
		var ln: String = lines[i]
		# la letra a mano no queda perfecta: cada linea con un leve desvio
		var dy := rng.randf_range(-1.2, 1.2) if style in ["mano", "apuro"] else 0.0
		var dx := rng.randf_range(-2.0, 2.0) if style in ["mano", "apuro"] else 0.0
		c.draw_string(f, Vector2(x0 + dx, y + lh * (i + 1) - lh * 0.22 + dy), ln, HORIZONTAL_ALIGNMENT_LEFT, maxw + 20, size, ink)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_txt(c, f_cond, Vector2(0, H - 16), String(note.get("title", "")).to_upper() + "     ·     E  cerrar", 11, Color(INK, 0.55 * a), HORIZONTAL_ALIGNMENT_CENTER, W)


# ------------------------------------------------------------------ TABLERO DE PAUSA
func _draw_menu() -> void:
	## pausa sobria: el mundo atenuado detras, lista alineada a la izquierda, seleccion con una linea
	var c := menu
	c.draw_rect(Rect2(0, 0, W, H), Color(0.0, 0.0, 0.0, 0.62))
	var x := 90.0
	var y := 120.0
	c.draw_rect(Rect2(x - 22, y - 34, 2, 250), Color(AMBER, 0.6))
	_txt(c, f_cond, Vector2(x, y - 18), "BERILOZ · NIVEL -640", 10, Color(0.75, 0.72, 0.66, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	_txt(c, f_body, Vector2(x, y + 8), "En pausa", 26, Color(0.95, 0.93, 0.9))
	var sel: int = world.menu_sel
	var rows := ["Música", "Sonidos", "Pantalla completa", "Continuar", "Salir del juego"]
	for i in 5:
		var ry := y + 48 + i * 30.0
		var on := i == sel
		var col := Color(0.97, 0.95, 0.9) if on else Color(0.75, 0.73, 0.68, 0.7)
		if on:
			c.draw_rect(Rect2(x - 12, ry - 12, 3, 16), AMBER)
		_txt(c, f_body, Vector2(x, ry), rows[i], 15, col)
		var vx := x + 170
		if i < 2:
			var v: float = world.vol_music if i == 0 else world.vol_sfx
			c.draw_rect(Rect2(vx, ry - 6, 140, 2), Color(1, 1, 1, 0.15))
			c.draw_rect(Rect2(vx, ry - 6, 140 * v, 2), Color(AMBER, 0.9 if on else 0.6))
			_txt(c, f_mono, Vector2(vx + 150, ry), "%3d" % roundi(v * 100.0), 11, Color(col, 0.8))
		elif i == 2:
			_txt(c, f_body, Vector2(vx, ry), "Sí" if world.fullscreen else "No", 14, Color(AMBER, 0.9) if world.fullscreen else Color(col, 0.7))
	var kx := x
	var ky := y + 220
	for pair in [["W S", "ELEGIR"], ["A D", "AJUSTAR"], ["E", "ACEPTAR"], ["ESC", "VOLVER"]]:
		kx += _key(c, Vector2(kx, ky), pair[0], 0.8) + 4
		_txt(c, f_cond, Vector2(kx, ky + 12), pair[1], 9, Color(1, 1, 1, 0.5))
		kx += _tw(f_cond, pair[1], 9) + 14


# ------------------------------------------------------------------ TERMINAL DE CONTROL (fosforo ambar)
func _draw_term() -> void:
	var c := term
	c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
	var r := Rect2(W * 0.5 - 300, 44, 600, 392)
	# carcasa del monitor y pantalla con leve curvatura de brillo
	_box(c, r.grow(10), Color(0.11, 0.11, 0.1), 10, Color(0.04, 0.04, 0.04), 2, 10)
	_box(c, r, Color(0.035, 0.028, 0.012), 6)
	for k in 6:
		c.draw_rect(r.grow(-k * 2.0), Color(1.0, 0.7, 0.25, 0.012), false, 2.0)
	var ph := Color(1.0, 0.72, 0.3)
	var dim := Color(ph, 0.55)
	var x := r.position.x + 20
	var y := r.position.y + 26
	_txt(c, f_mono, Vector2(x, y), "SANTA BÁRBARA · CONTROL DE FAENA · TERMINAL 02", 11, dim)
	_txt(c, f_mono, Vector2(r.end.x - 20, y), "05:4%d" % (int(t / 60.0) % 10), 11, dim, HORIZONTAL_ALIGNMENT_RIGHT, 80)
	y += 10
	c.draw_line(Vector2(x, y), Vector2(r.end.x - 20, y), Color(ph, 0.3), 1.0)
	y += 22
	var cats: Array = world.TERM_CATS
	var cx := x
	for i in cats.size():
		var on: bool = i == world.term_cat
		var tw := _tw(f_mono, cats[i], 12) + 14
		if on:
			c.draw_rect(Rect2(cx - 4, y - 14, tw, 19), Color(ph, 0.9))
		_txt(c, f_mono, Vector2(cx + 3, y), cats[i], 12, Color(0.05, 0.03, 0.01) if on else dim)
		cx += tw + 6
	y += 22
	if world.term_open >= 0:
		var doc: Array = world.TERM_DOCS[world.term_open]
		_txt(c, f_mono, Vector2(x, y + 4), "> " + String(doc[1]), 13, ph)
		y += 26
		for ln in String(doc[2]).split("
"):
			_txt(c, f_mono, Vector2(x, y), ln, 12, Color(ph, 0.9))
			y += 18
		_txt(c, f_mono, Vector2(x, r.end.y - 16), "[E] VOLVER A LA LISTA", 11, dim)
	else:
		var docs: Array = world.term_docs()
		if docs.is_empty():
			_txt(c, f_mono, Vector2(x, y + 4), "SIN ENTRADAS.", 12, dim)
		for k in docs.size():
			var on2: bool = k == world.term_sel
			if on2:
				c.draw_rect(Rect2(x - 6, y - 13, r.size.x - 28, 20), Color(ph, 0.16))
			_txt(c, f_mono, Vector2(x, y + 2), ("> " if on2 else "  ") + String(world.TERM_DOCS[docs[k]][1]), 13, ph if on2 else dim)
			y += 24
		_txt(c, f_mono, Vector2(x, r.end.y - 16), "[A/D] SECCIÓN   [W/S] ELEGIR   [E] ABRIR   [ESC] SALIR", 11, dim)
	if fmod(t, 1.0) < 0.5:
		c.draw_rect(Rect2(r.end.x - 34, r.end.y - 26, 9, 14), Color(ph, 0.8))
	# lineas de barrido del fosforo
	for k in int(r.size.y / 3.0):
		c.draw_line(Vector2(r.position.x, r.position.y + k * 3.0), Vector2(r.end.x, r.position.y + k * 3.0), Color(0, 0, 0, 0.18), 1.0)


# ------------------------------------------------------------------ GPS
func _draw_map() -> void:
	var lv = world.level
	var x0 := 12
	var z0 := 7
	var s := 8.3
	var org := Vector2(84, 34)
	var gw := 40
	var gh := 44
	var z2: bool = lv.zone == 2
	if z2:
		# zona 2: el GPS no trae plano; se ajusta al tamano de las galerias y solo muestra lo recorrido
		var lo := Vector2i(999, 999)
		var hi := Vector2i(-1, -1)
		for c in lv.open_cells:
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		x0 = lo.x
		z0 = lo.y
		gw = hi.x - lo.x + 1
		gh = hi.y - lo.y + 1
		var area := mapc.size - Vector2(24, 64)
		s = minf(area.x / gw, area.y / gh)
		org = Vector2(12, 32) + (area - Vector2(gw, gh) * s) * 0.5
	# carcasa de goma del equipo
	_box(mapc, Rect2(Vector2(-14, -12), mapc.size + Vector2(28, 26)), Color(0.12, 0.11, 0.1, 0.97), 16, Color(0.95, 0.68, 0.12), 3, 12)
	for p in [Vector2(-4, -2), Vector2(mapc.size.x + 4, -2), Vector2(-4, mapc.size.y + 4), Vector2(mapc.size.x + 4, mapc.size.y + 4)]:
		_screw(mapc, p)
	mapc.draw_rect(Rect2(Vector2(6, 26), mapc.size - Vector2(12, 52)), Color(0.0, 0.04, 0.05))
	for i in range(0, maxi(gw, gh) + 1, 4):          # reticula
		if i <= gw:
			mapc.draw_line(org + Vector2(i * s, 0), org + Vector2(i * s, gh * s), Color(0.3, 0.9, 1.0, 0.08))
		if i <= gh:
			mapc.draw_line(org + Vector2(0, i * s), org + Vector2(gw * s, i * s), Color(0.3, 0.9, 1.0, 0.08))
	for cc in lv.open_cells:
		if cc.y < z0:
			continue
		var r := Rect2(org + Vector2((cc.x - x0) * s, (cc.y - z0) * s), Vector2(s + 0.5, s + 0.5))
		var tt: String = lv.g[cc.y][cc.x]
		if world.explored.has(cc):
			var col := Color(0.3, 0.92, 1.0, 0.85)
			if tt in ["w", "W", "D"]:
				col = Color(0.2, 0.45, 1.0, 0.9)
			elif tt == "m":
				col = Color(0.7, 0.55, 0.3, 0.9)
			mapc.draw_rect(r, col)
		elif not z2 and not tt in ["t", "O", "n"]:      # el plano oficial no trae las labores antiguas
			mapc.draw_rect(r, Color(0.3, 0.9, 1.0, 0.13))
	var pp: Vector3 = world.player.global_position
	var pc := org + Vector2((pp.x / lv.CELL - x0 + 0.5) * s, (pp.z / lv.CELL - z0 + 0.5) * s)
	var yaw: float = world.player.yaw
	var f := Vector2(-sin(yaw), -cos(yaw))
	var rt := Vector2(f.y, -f.x)
	var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	mapc.draw_circle(pc, 12.0 + 6.0 * fmod(t, 1.0), Color(1.0, 0.85, 0.2, 0.3 * (1.0 - fmod(t, 1.0))))
	mapc.draw_colored_polygon(PackedVector2Array([pc + f * 9.0, pc - f * 5.0 + rt * 5.0, pc - f * 5.0 - rt * 5.0]), Color(1.0, 0.85, 0.2, blink))
	for y in range(26, int(mapc.size.y) - 26, 3):
		mapc.draw_line(Vector2(6, y), Vector2(mapc.size.x - 6, y), Color(0, 0, 0, 0.18))
	var ttl := "GPS MINERO  ·  SIN PLANO" if z2 else "GPS MINERO  ·  NIVEL -640"
	mapc.draw_rect(Rect2(4, 3, 170, 18), Color(0.95, 0.68, 0.12))
	_txt(mapc, f_cond, Vector2(10, 17), ttl, 14, Color(0.1, 0.08, 0.05))
	_txt(mapc, f_mono, Vector2(300, 17), "X %05.1f  Z %05.1f" % [pp.x, pp.z], 12, Color(0.95, 0.68, 0.12))
	var x := 10.0
	var y2 := mapc.size.y - 18
	for pair in [["", "RECORRIDO", Color(0.3, 0.92, 1.0)], ["", "SIN EXPLORAR", Color(0.3, 0.9, 1.0, 0.3)], ["", "AGUA", Color(0.2, 0.45, 1.0)], ["", "BARRO", Color(0.7, 0.55, 0.3)]]:
		mapc.draw_rect(Rect2(x, y2, 10, 10), pair[2])
		_txt(mapc, f_cond, Vector2(x + 14, y2 + 9), pair[1], 10, Color(1, 1, 1, 0.65))
		x += _tw(f_cond, pair[1], 10) + 28
	x = mapc.size.x - 80
	x += _key(mapc, Vector2(x, y2 - 4), "M") + 5
	_txt(mapc, f_cond, Vector2(x, y2 + 8), "CERRAR", 10, Color(1, 1, 1, 0.65))


# ------------------------------------------------------------------ BUCLE
func _process(d: float) -> void:
	t += d
	obj_t += d
	sel_t += d
	if dlg.visible:
		dlg_open_t += d
	if toast_t > 0.0:
		toast_t -= d
	if title_t > 0.0:
		title_t -= d
	_update_drops(d)
	voice = maxf(0.0, voice - d * 5.0)
	var vl: float = world.voice_level()
	if vl >= 0.0:
		voice = maxf(voice, vl)
	if dlg_typing:
		dlg_shown += d * dlg_rate
		var n := int(dlg_shown)
		var total := dlg_text.get_total_character_count()
		if n >= total:
			dialog_finish()
		else:
			dlg_text.visible_characters = n
			if n - dlg_last >= 2:
				dlg_last = n
				var ch := dlg_text.get_parsed_text().substr(n - 1, 1)
				if ch != " " and ch != "." and ch != "," and not dlg_voiced:
					world.blip(dlg_pitch)
					voice = 1.0
	# etiqueta de carton: pendulo amortiguado
	tag_vel += (-tag_ang * 30.0 - tag_vel * 3.5) * d
	tag_ang += tag_vel * d * 0.06
	tag_ang += sin(t * 1.3) * 0.0004
	var want_back: bool = world.ui_mode in ["inv", "note"]
	back_k = move_toward(back_k, 1.0 if want_back else 0.0, d / 0.22)
	backdrop.visible = back_k > 0.0
	backdrop_mat.set_shader_parameter("amount", back_k)
	if note_c.visible:
		note_t += d
		note_c.queue_redraw()
	hud.queue_redraw()
	top.queue_redraw()
	if inv.visible:
		inv.queue_redraw()            # la vitrina gira: la ficha se redibuja cada cuadro
	if dlg.visible:
		dlg.queue_redraw()
	if inv.visible:
		inv.queue_redraw()
	if menu.visible:
		menu.queue_redraw()
	if term.visible:
		term.queue_redraw()
	if keypad.visible:
		keypad.queue_redraw()
	if mapc.visible:
		mapc.queue_redraw()
	if intro_bg.visible:
		intro_bg.get_node("Saltar").queue_redraw()


# ------------------------------------------------------------------ panel de acceso (clave)
func _draw_keypad() -> void:
	## Vista de cerca del teclado: caja azul sobre placa de inox, pantalla de estado, 12 teclas de acero y la
	## tarjeta del jefe con su clave.
	var c: Control = keypad
	var w = world
	c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	var pw := 184.0
	var ph := 214.0
	var r := Rect2(W * 0.5 - pw * 0.5 + 40, H * 0.5 - ph * 0.5 - 4, pw, ph)
	_box(c, r.grow(12), Color(0.6, 0.62, 0.63), 4, Color(0.32, 0.33, 0.34), 1, 10)
	for q in [Vector2(-6, -6), Vector2(pw + 6, -6), Vector2(-6, ph + 6), Vector2(pw + 6, ph + 6)]:
		_screw(c, r.position + q, 0.4 + q.x * 0.01)
	_box(c, r, Color(0.11, 0.29, 0.58), 16, Color(0.05, 0.14, 0.3), 2)
	_box(c, Rect2(r.position + Vector2(6, 4), Vector2(pw - 12, 10)), Color(1, 1, 1, 0.07), 6)
	var st: String = w.kp_state
	var green := st == "ok"
	var red_on: bool = st == "bad" and fmod(float(w.kp_t), 0.3) < 0.15
	c.draw_circle(r.position + Vector2(pw - 22, 18), 5.0, Color(0.25, 1.0, 0.4) if green else (Color(1.0, 0.2, 0.1) if red_on or st != "bad" else Color(0.35, 0.06, 0.04)))
	_txt(c, f_cond, r.position + Vector2(12, 22), "S-1 · ACCESO", 11, Color(0.8, 0.88, 1.0, 0.8))
	# pantalla de estado
	var sr := Rect2(r.position + Vector2(18, 34), Vector2(pw - 36, 40))
	_box(c, sr, Color(0.02, 0.07, 0.08), 3, Color(0, 0, 0), 2)
	var l1 := "INGRESE CLAVE"
	var l2 := ""
	var col := Color(0.45, 0.9, 1.0)
	match st:
		"code":
			l1 = "INGRESE CLAVE"
			var dots := ""
			for i in 4:
				dots += ("●" if i < w.kp_code.length() else "_") + " "
			l2 = dots.strip_edges()
		"bad":
			l1 = "CLAVE INCORRECTA"
			l2 = "intente de nuevo"
			col = Color(1.0, 0.35, 0.25)
		"ok":
			l1 = "ACCESO CONCEDIDO"
			l2 = "abriendo puerta"
			col = Color(0.4, 1.0, 0.55)
	_txt(c, f_mono, sr.position + Vector2(0, 16), l1, 11, col, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	_txt(c, f_mono, sr.position + Vector2(0, 33), l2, 13, col, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	# teclado 3 x 4
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
	var kw := 40.0
	var kh := 22.0
	var k0 := Vector2(r.position.x + (pw - kw * 3 - 16) * 0.5, sr.end.y + 10)
	for i in 12:
		var kr := Rect2(k0 + Vector2((i % 3) * (kw + 8), (i / 3) * (kh + 6)), Vector2(kw, kh))
		var hot: bool = w.kp_key_t > 0.0 and w.kp_key == keys[i]
		_box(c, Rect2(kr.position + Vector2(0, 2), kr.size), Color(0.02, 0.05, 0.1), 4)
		_box(c, Rect2(kr.position + Vector2(0, 1.5 if hot else 0.0), kr.size), Color(0.62, 0.66, 0.68) if not hot else Color(0.85, 0.95, 1.0), 4, Color(0.3, 0.32, 0.34), 1)
		_txt(c, f_cond, kr.position + Vector2(0, 16 + (1.5 if hot else 0.0)), keys[i], 15, Color(0.1, 0.12, 0.14), HORIZONTAL_ALIGNMENT_CENTER, kw)
	# tarjeta del jefe (cuelga del cordon de la credencial)
	var cr := Rect2(r.position.x - 210, r.position.y + 50, 168, 100)
	c.draw_set_transform(cr.get_center(), -0.06, Vector2.ONE)
	var lr := Rect2(-cr.size * 0.5, cr.size)
	_box(c, lr, Color(0.93, 0.91, 0.86), 6, Color(0.6, 0.58, 0.52), 1, 6)
	_box(c, Rect2(lr.position, Vector2(lr.size.x, 18)), Color(0.11, 0.29, 0.58), 6)
	_txt(c, f_cond, lr.position + Vector2(8, 13), "CREDENCIAL · SANTA BÁRBARA", 10, Color(0.9, 0.94, 1.0))
	_box(c, Rect2(lr.position + Vector2(8, 26), Vector2(36, 44)), Color(0.55, 0.58, 0.6), 3)
	c.draw_circle(lr.position + Vector2(26, 42), 9.0, Color(0.38, 0.4, 0.42))
	_box(c, Rect2(lr.position + Vector2(14, 54), Vector2(24, 14)), Color(0.38, 0.4, 0.42), 6)
	_txt(c, f_cond, lr.position + Vector2(52, 36), "JEFE DE MINA", 13, Color(0.12, 0.1, 0.08))
	_txt(c, f_body, lr.position + Vector2(52, 52), "Nivel de acceso: TOTAL", 10, Color(0.25, 0.23, 0.2))
	_txt(c, f_body, lr.position + Vector2(52, 66), "Clave personal:", 10, Color(0.25, 0.23, 0.2))
	_txt(c, f_mono, lr.position + Vector2(52, 86), "2 0 7 1", 17, Color(0.6, 0.12, 0.08))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ayuda
	var x := W * 0.5 - 170
	var y := H - 26.0
	x += _key(c, Vector2(x, y), "0-9", 0.85) + 5
	_txt(c, f_cond, Vector2(x, y + 12), "MARCAR", 11, Color(1, 1, 1, 0.7))
	x += 58
	x += _key(c, Vector2(x, y), "RETROCESO", 0.85) + 5
	_txt(c, f_cond, Vector2(x, y + 12), "BORRAR", 11, Color(1, 1, 1, 0.7))
	x += 56
	x += _key(c, Vector2(x, y), "ESC", 0.85) + 5
	_txt(c, f_cond, Vector2(x, y + 12), "SALIR", 11, Color(1, 1, 1, 0.7))


func _ignore_mouse(n: Node) -> void:
	for ch in n.get_children():
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(ch)
