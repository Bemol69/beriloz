extends RefCounted
## Control de calidad: busca objetos de pie "fusionados" con muros, roca o con otros muebles.
## Los objetos montados en muro (carteles, mensulas, cañerias, paneles) NO se revisan contra el muro: van pegados a proposito.
## Cada objeto se prueba con su caja orientada real, achicada un margen (tocar no es error, atravesar si).

# objetos que deben apoyarse en el piso sin meterse en nada
const STANDING := ["casillero", "caja_madera", "caja_metal", "maleta", "caja_carton", "tambor", "mesa_comedor", "banca",
	"silla_a", "silla_plegable", "silla_taller", "banco_trabajo", "refrigerador", "meson", "dispensador", "basurero",
	"consola", "foco_tripode", "poste_seguridad", "poste_guia", "estaca", "caja_muestras", "vagoneta", "robot",
	"extintor", "contenedor", "balde", "farol", "chatarra_mina", "cuerda_vieja", "polea", "picota", "pala",
	"tablon_a", "tablon_b", "tablon_c", "microondas", "hervidor", "termo", "monitor", "radio", "cargador", "muestras",
	"lonchera", "bateria", "engranaje", "cinta_metrica", "botas", "casco"]
const CONTAINERS := ["casillero", "refrigerador", "caja_madera"]
const SMALL := ["botas", "casco", "termo", "taza", "bateria", "farol"]
const SIDE := 0.04          # margen lateral permitido (m)
const BOTTOM := 0.1         # margen inferior: el apoyo en el piso no cuenta
const AREA_LAYER := 1 << 6

var world
var items := []             # {node, name, xform, size, area}


func run(w) -> void:
	world = w
	var root: Node = w.level
	for n in root.find_children("*", "Node3D", true, false):
		# herramientas apoyadas contra el muro (meta "apoyado"): la punta toca la roca a proposito
		if n.has_meta("prop") and String(n.get_meta("prop")) in STANDING and not n.has_meta("apoyado"):
			_add(n)
	# un area por objeto para detectar tambien choques entre objetos sin colision propia
	for it in items:
		var ar := Area3D.new()
		ar.collision_layer = AREA_LAYER
		ar.collision_mask = 0
		ar.monitoring = false
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = it["size"]
		cs.shape = bs
		ar.add_child(cs)
		root.add_child(ar)
		ar.global_transform = it["xform"]
		it["area"] = ar
	await w.get_tree().physics_frame
	await w.get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = w.player.get_world_3d().direct_space_state
	var found := []
	for it in items:
		var hits := _probe(space, it)
		for h in hits:
			found.append([it, h])
	# piedras sueltas (multimalla) metidas dentro de un objeto de pie
	var rocks: Array = world.level.mm.get("rock", [])
	for it in items:
		var xf: Transform3D = it["xform"]
		var half: Vector3 = (it["size"] as Vector3) * 0.5
		for rt in rocks:
			var rp: Vector3 = (rt as Transform3D).origin
			var rr: float = (rt as Transform3D).basis.get_scale().x * 0.55
			var lp: Vector3 = xf.affine_inverse() * rp
			var cl := Vector3(clampf(lp.x, -half.x, half.x), clampf(lp.y, -half.y, half.y), clampf(lp.z, -half.z, half.z))
			if lp.distance_to(cl) < rr - 0.06 and rp.y + rr > xf.origin.y - half.y + 0.05:
				found.append([it, "piedra suelta (r=%.2f)" % rr])
	print("PRUEBA colisiones: objetos revisados=%d piedras=%d problemas=%d" % [items.size(), rocks.size(), found.size()])
	var shot := 0
	var seen := {}
	for f in found:
		var it: Dictionary = f[0]
		var p: Vector3 = (it["xform"] as Transform3D).origin
		# cuanto se hunde: piso mas alto bajo la huella vs la base del objeto
		var sz: Vector3 = it["size"]
		var hi := -99.0
		for i in 5:
			for j in 5:
				var q := p + (it["xform"] as Transform3D).basis * Vector3((i / 4.0 - 0.5) * sz.x, 0, (j / 4.0 - 0.5) * sz.z)
				hi = maxf(hi, world.level.floor_y(q.x, q.z)) if p.x > 20 or p.z > 22 else 0.0
		print("  FUSION %s en (%.2f, %.2f, %.2f) con %s  base=%.2f piso_max=%.2f" % [it["name"], p.x, p.y, p.z, f[1], float(it["ymin"]), hi])
		if shot < 24 and not seen.has(it["node"]):
			seen[it["node"]] = true
			await _shot_at(it, "qa_%02d_%s" % [shot, it["name"]])
			shot += 1
	for it in items:
		(it["area"] as Node).queue_free()


func _add(n: Node3D) -> void:
	var name := String(n.get_meta("prop"))
	var bb: AABB = world.level.props.aabb_of(name)
	var gt := n.global_transform
	var sc := gt.basis.get_scale()
	var size := bb.size * sc
	var center := gt * bb.get_center()
	var basis := gt.basis.orthonormalized()
	if basis.y.dot(Vector3.UP) < 0.94:
		# herramienta acostada o inclinada: se usa su caja envolvente en el mundo (asi el margen de piso es vertical)
		var waabb: AABB = gt * bb
		size = waabb.size
		center = waabb.get_center()
		basis = Basis.IDENTITY
	var ymin := center.y - size.y * 0.5
	var ymax := center.y + size.y * 0.5
	items.append({"node": n, "name": name, "xform": Transform3D(basis, center), "size": size, "area": null, "ymin": ymin, "ymax": ymax})


func _owner_body(n: Node) -> Node:
	while n != null and not (n is CollisionObject3D):
		n = n.get_parent()
	return n


func _probe(space: PhysicsDirectSpaceState3D, it: Dictionary) -> Array:
	var size: Vector3 = it["size"]
	var shrunk := Vector3(maxf(size.x - SIDE * 2.0, 0.02), maxf(size.y - BOTTOM - SIDE, 0.02), maxf(size.z - SIDE * 2.0, 0.02))
	var xf: Transform3D = it["xform"]
	xf.origin += xf.basis.y * (BOTTOM - SIDE) * 0.5          # sube la caja: el piso no cuenta
	var bs := BoxShape3D.new()
	bs.size = shrunk
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bs
	q.transform = xf
	q.collision_mask = 1 | AREA_LAYER
	q.collide_with_areas = true
	var excl: Array[RID] = [(it["area"] as Area3D).get_rid()]
	var own := _owner_body(it["node"])
	if own != null:
		excl.append((own as CollisionObject3D).get_rid())
	q.exclude = excl
	var out := []
	for r in space.intersect_shape(q, 32):
		var col: Object = r["collider"]
		if col is Area3D:
			for o in items:
				if o["area"] == col and o["node"] != it["node"] and not _related(it["node"], o["node"]):
					# apilado (uno apoyado encima del otro) no es fusion
					var stacked: bool = float(o["ymin"]) >= float(it["ymax"]) - 0.15 or float(it["ymin"]) >= float(o["ymax"]) - 0.15
					# apoyado sobre la parte alta del otro (cubierta de un meson con su llave, repisa de un casillero)
					stacked = stacked or float(it["ymin"]) >= lerpf(float(o["ymin"]), float(o["ymax"]), 0.6) or float(o["ymin"]) >= lerpf(float(it["ymin"]), float(it["ymax"]), 0.6)
					# guardado dentro de un contenedor abierto (botas en el casillero)
					stacked = stacked or (String(o["name"]) in CONTAINERS and String(it["name"]) in SMALL) or (String(it["name"]) in CONTAINERS and String(o["name"]) in SMALL)
					if not stacked:
						out.append("objeto " + String(o["name"]))
			continue
		var body := col as CollisionObject3D
		var owner_id := body.shape_find_owner(int(r["shape"]))
		var shape_node: Object = body.shape_owner_get_owner(owner_id)
		var sn := String((shape_node as Node).name) if shape_node is Node else ""
		if shape_node is Node and (shape_node as Node).has_meta("solid_of"):
			continue                  # otro mueble de la base: ya lo detecta su area
		if body.has_meta("inter"):
			continue                  # mueble interactivo de la mina: idem
		if body == world.level.base.gate_body:
			continue
		out.append("muro/roca [%s / %s]" % [body.name, sn])
	return out


func _related(a: Node, b: Node) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)


func _shot_at(it: Dictionary, name: String) -> void:
	var p: Vector3 = (it["xform"] as Transform3D).origin
	var cam := Camera3D.new()
	world.add_child(cam)
	var lv = world.level
	# camara desde el lado mas abierto, a 1.8 m, mirando el objeto
	var best := Vector3(0, 0, 1)
	var bo := -1.0
	for a in 8:
		var d := Vector3(sin(a * TAU / 8.0), 0, cos(a * TAU / 8.0))
		var q := p + d * 1.8
		var o: float = lv.occ_at(q.x, q.z) if q.y > -5.0 else 0.0
		if p.x < 20 and p.z < 22:
			o = 1.0 if (q.x > 2.2 and q.x < 15.8 and q.z > 2.2 and q.z < 11.8) else 0.0
		if o > bo:
			bo = o
			best = d
	var low: bool = (it["xform"] as Transform3D).basis == Basis.IDENTITY and float(it["ymax"]) - float(it["ymin"]) < 0.4
	cam.global_position = p + best * (0.9 if low else 1.8) + Vector3(0, 0.35 if low else 0.9, 0)
	cam.look_at(p + Vector3(0, 0.0 if low else 0.3, 0))
	cam.current = true
	var l := OmniLight3D.new()
	l.light_energy = 1.2
	l.omni_range = 5.0
	cam.add_child(l)
	await world.get_tree().create_timer(0.35).timeout
	await world._shot(name)
	cam.queue_free()
	world.player.cam.current = true
