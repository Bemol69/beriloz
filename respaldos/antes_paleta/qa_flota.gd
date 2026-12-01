extends RefCounted
## Control de calidad del nivel -640: objetos que flotan (nada debajo, ni muro al lado, ni techo arriba)
## y letreros/carteles despegados del muro o metidos en la roca. Imprime la lista y saca capturas.

const GAP := 0.035            # separacion permitida bajo un objeto (m)

var world
var lv
var cands := []               # {node, name, aabb}


func run(w, shots := true) -> Dictionary:
	world = w
	lv = w.level
	var mine: Node = lv.mine
	for n in mine.get_children():
		_cand(n)
	for n in lv.get_children():
		if n == mine or n == lv.base:
			continue
		if n is Node3D and n.has_meta("prop"):
			_cand(n)
	await w.get_tree().physics_frame
	await w.get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = w.player.get_world_3d().direct_space_state
	if "probe" in w.args:
		for pr in [[Vector3(80, 1.3, 31), Vector3(73, 1.3, 31)], [Vector3(80, 2.5, 33), Vector3(73, 2.5, 33)], [Vector3(82, 2.5, 27.5), Vector3(89, 2.5, 27.5)], [Vector3(81, 1.0, 31), Vector3(81, 1.0, 24)]]:
			var q := PhysicsRayQueryParameters3D.create(pr[0], pr[1])
			var r := space.intersect_ray(q)
			print("PROBE ", pr[0], " -> ", r.get("position"), " n=", r.get("normal"), " ", r.get("collider"), " occ_end=", lv.occ_at(pr[1].x, pr[1].z))
	var floating := []
	for c in cands:
		var g := _gap(space, c)
		if g > GAP:
			floating.append([c, g])
	print("PRUEBA flotantes: objetos=%d flotando=%d" % [cands.size(), floating.size()])
	# muebles con la base bajo la lamina de agua (un mueble no se pone en el agua)
	var wet := 0
	for c in cands:
		var bb: AABB = c["aabb"]
		var bc := Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
		if lv.water_depth(bc) > 0.04 and bb.position.y < lv.WATER_Y - 0.02 and bb.size.y > 0.3:
			print("  EN AGUA %s en (%.2f, %.2f, %.2f) prof=%.2f tam=(%.2f %.2f %.2f)" % [c["name"], bc.x, bc.y, bc.z, lv.water_depth(bc), bb.size.x, bb.size.y, bb.size.z])
			wet += 1
	print("PRUEBA en agua: %d" % wet)
	var k := 0
	for f in floating:
		var c: Dictionary = f[0]
		var bb: AABB = c["aabb"]
		print("  FLOTA %s en (%.2f, %.2f, %.2f) separacion=%.2f m tam=(%.2f %.2f %.2f)" % [c["name"], bb.get_center().x, bb.position.y, bb.get_center().z, f[1], bb.size.x, bb.size.y, bb.size.z])
		if shots and k < 40:
			await _shot_at(bb.get_center(), "fl_%02d_%s" % [k, String(c["name"]).left(20)])
			k += 1
	# letreros
	var bad := []
	for sg in lv.signs:
		var root: Node3D = sg[0]
		if not is_instance_valid(root) or not root.is_visible_in_tree():
			continue
		if root.global_position.x < 20 and root.global_position.z < 22:
			continue
		var r := _sign_fit(space, root, float(sg[1]), float(sg[2]))
		if r != "" or "todos" in world.args:
			bad.append([root, r])
	print("PRUEBA letreros: revisados=%d problemas=%d" % [lv.signs.size(), bad.size()])
	k = 0
	for b in bad:
		var root: Node3D = b[0]
		print("  LETRERO (%.2f, %.2f, %.2f) %s" % [root.global_position.x, root.global_position.y, root.global_position.z, b[1]])
		if shots and k < 48:
			var bz: Vector3 = root.global_transform.basis.z.normalized()
			await _shot_from(root.global_position + bz * 1.2 + Vector3(0, 0.1, 0), root.global_position, "le_%02d" % k)
			k += 1
	return {"floating": floating.size(), "signs": bad.size()}


func _cand(n: Node) -> void:
	if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
		return
	if n is Light3D or n is Decal or n is GPUParticles3D or n is CPUParticles3D or n is AudioStreamPlayer3D or n is CollisionObject3D:
		return
	if n is MultiMeshInstance3D:
		return
	var bb := _aabb(n)
	if bb.size == Vector3.ZERO or bb.size.x > 7.0 or bb.size.z > 7.0 or bb.size.y > 5.0:
		return
	var name := String(n.get_meta("prop")) if n.has_meta("prop") else String(n.name)
	cands.append({"node": n, "name": name, "aabb": bb})


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = [n]
	list.append_array(n.find_children("*", "GeometryInstance3D", true, false))
	for m in list:
		if not (m is GeometryInstance3D) or m is Label3D or not (m as Node3D).visible:
			continue
		if m is MeshInstance3D and (m as MeshInstance3D).mesh == null:
			continue
		var b: AABB = (m as GeometryInstance3D).global_transform * (m as VisualInstance3D).get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## Menor separacion entre el objeto y algo que lo sostenga: piso/mueble debajo, muro al lado o techo arriba.
func _gap(space: PhysicsDirectSpaceState3D, c: Dictionary) -> float:
	var bb: AABB = c["aabb"]
	var y0 := bb.position.y
	var best := 9.0
	var self_rids: Array[RID] = []
	for b in (c["node"] as Node).find_children("*", "CollisionObject3D", true, false):
		self_rids.append((b as CollisionObject3D).get_rid())
	for i in 3:
		for j in 3:
			var x := bb.position.x + bb.size.x * (0.15 + 0.35 * i)
			var z := bb.position.z + bb.size.z * (0.15 + 0.35 * j)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 0.02, z), Vector3(x, y0 - 1.0, z))
			q.exclude = self_rids
			var r := space.intersect_ray(q)
			if not r.is_empty():
				best = minf(best, y0 - (r["position"] as Vector3).y)
			# otro objeto (sin colision) cuya caja lo sostiene o lo contiene
			for o in cands:
				if o == c:
					continue
				var ob: AABB = o["aabb"]
				if x < ob.position.x or x > ob.end.x or z < ob.position.z or z > ob.end.z:
					continue
				if y0 >= ob.position.y - 0.02 and y0 <= ob.end.y + 0.01:
					best = minf(best, maxf(0.0, y0 - ob.end.y))
					if y0 <= ob.end.y:
						best = 0.0
	if best <= GAP:
		return best
	# montado en muro (caja tocando roca a un lado) o colgado del techo
	var ctr := bb.get_center()
	var half := bb.size * 0.5
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		for hy in [-0.35, 0.0, 0.35]:
			var o: Vector3 = ctr + Vector3(0, half.y * float(hy), 0)
			var reach: float = absf(d.dot(half)) + 0.06
			var q := PhysicsRayQueryParameters3D.create(o, o + d * reach)
			q.exclude = self_rids
			if not space.intersect_ray(q).is_empty():
				return 0.0
	var top := Vector3(ctr.x, bb.end.y - 0.02, ctr.z)
	var qu := PhysicsRayQueryParameters3D.create(top, top + Vector3(0, 0.12, 0))
	qu.exclude = self_rids
	if not space.intersect_ray(qu).is_empty():
		return 0.0
	return best


func _sign_fit(space: PhysicsDirectSpaceState3D, root: Node3D, w: float, h: float) -> String:
	var bz: Vector3 = root.global_transform.basis.z.normalized()
	var bx: Vector3 = root.global_transform.basis.x.normalized()
	var by: Vector3 = root.global_transform.basis.y.normalized()
	var ds := []
	var own: Array[RID] = []          # la zona para leer el letrero no es roca
	for b in root.find_children("*", "CollisionObject3D", true, false):
		own.append((b as CollisionObject3D).get_rid())
	for fx in [-0.45, 0.0, 0.45]:
		for fy in [-0.45, 0.0, 0.45]:
			var o: Vector3 = root.global_position + bx * w * float(fx) + by * h * float(fy)
			var q := PhysicsRayQueryParameters3D.create(o + bz * 0.3, o - bz * 0.6)
			q.exclude = own
			var r := space.intersect_ray(q)
			ds.append(0.6 if r.is_empty() else (o + bz * 0.3).distance_to(r["position"]) - 0.3)
	var mn: float = ds.min()
	var mx: float = ds.max()
	var out := ""
	if mn < -0.01:
		out += "METIDO en la roca %.2f m; " % -mn
	if mx > 0.06 and not root.get_child_count() > 6:
		out += "separado %.2f m; " % mx
	return out


func _shot_at(p: Vector3, name: String) -> void:
	var best := Vector3(0, 0, 1)
	var bo := -1.0
	for a in 8:
		var d := Vector3(sin(a * TAU / 8.0), 0, cos(a * TAU / 8.0))
		var q := p + d * 1.6
		var o: float = lv.occ_at(q.x, q.z)
		if o > bo:
			bo = o
			best = d
	await _shot_from(p + best * 1.5 + Vector3(0, 0.5, 0), p, name)


func _shot_from(from: Vector3, at: Vector3, name: String) -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.current = true
	var l := OmniLight3D.new()
	l.light_energy = 1.4
	l.omni_range = 5.0
	cam.add_child(l)
	await world.get_tree().create_timer(0.3).timeout
	await world._shot(name)
	cam.queue_free()
	world.player.cam.current = true
