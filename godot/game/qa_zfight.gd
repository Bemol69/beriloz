extends RefCounted
## (25-11) Analisis de parpadeo (z-fighting): busca caras de objetos DISTINTOS que quedan en el mismo plano
## (menos de 1,5 mm entre si, mirando al mismo lado) y se superponen. Esas caras se pelean el pixel en el
## buffer de profundidad y la textura "tiembla" o hace franjas al moverse. Recorre MeshInstance3D y
## MultiMeshInstance3D visibles del nivel, agrupa los triangulos por plano y compara solo dentro de cada grupo.
## Uso: -- --autotest --zfight [min=<cm2>]   -> lista ordenada por area superpuesta

const TOL := 0.0015
const MAX_TRIS := 60000

var tris := []          # [inst_id, a, b, c, n]
var names := []         # inst_id -> descripcion
var buckets := {}


func run(w) -> void:
	var lv = w.level
	var t0 := Time.get_ticks_msec()
	var n_inst := 0
	for gi in lv.find_children("*", "GeometryInstance3D", true, false):
		if not (gi as Node3D).is_visible_in_tree():
			continue
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.mesh == null or _skip(mi):
				continue
			n_inst += _add_mesh(mi.mesh, mi.global_transform, _desc(mi))
		elif gi is MultiMeshInstance3D:
			var mm := (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			for k in mm.instance_count:
				n_inst += _add_mesh(mm.mesh, (gi as Node3D).global_transform * mm.get_instance_transform(k), _desc(gi) + "#%d" % k)
	print("PRUEBA zfight: instancias=%d triangulos=%d (%.1f s)" % [n_inst, tris.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	# agrupa por plano: normal cuantizada (~3 grados) y distancia al origen en pasos de 3 mm
	for i in tris.size():
		var tr: Array = tris[i]
		var n: Vector3 = tr[4]
		var d: float = n.dot(tr[1])
		var key := "%d,%d,%d|%d" % [roundi(n.x * 20), roundi(n.y * 20), roundi(n.z * 20), roundi(d / 0.003)]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)
	var pairs := {}
	for key in buckets:
		var lst: Array = buckets[key]
		if lst.size() < 2:
			continue
		# vecinos de distancia (el redondeo puede separar dos caras a 1 mm en grupos contiguos)
		var parts: PackedStringArray = String(key).split("|")
		var nb := "%s|%d" % [parts[0], int(parts[1]) + 1]
		var nbl: Array = buckets.get(nb, [])
		if lst.size() * (lst.size() + nbl.size()) > 400000:
			print("ZFIGHT grupo grande omitido: ", key, " ", lst.size())
			continue
		for x in lst.size():
			var ia: int = lst[x]
			var cand: Array = lst.slice(x + 1) + nbl
			for ib in cand:
				_test(ia, ib, pairs)
	var lst2 := []
	for pk in pairs:
		lst2.append([pairs[pk][0], pk, pairs[pk][1]])
	lst2.sort_custom(func(a, b): return a[0] > b[0])
	var min_a := 0.0
	for a in w.args:
		if String(a).begins_with("min="):
			min_a = float(String(a).substr(4)) / 10000.0
	var shown := 0
	for e in lst2:
		if float(e[0]) < min_a:
			continue
		var ids: PackedStringArray = String(e[1]).split("|")
		print("ZFIGHT %7.1f cm2  en %s  :  %s  <->  %s" % [float(e[0]) * 10000.0, str((e[2] as Vector3).snapped(Vector3.ONE * 0.01)), names[int(ids[0])], names[int(ids[1])]])
		shown += 1
		if shown >= 120:
			break
	print("PRUEBA zfight: pares=%d (%.1f s)" % [lst2.size(), (Time.get_ticks_msec() - t0) / 1000.0])


func _test(ia: int, ib: int, pairs: Dictionary) -> void:
	var A: Array = tris[ia]
	var B: Array = tris[ib]
	if A[0] == B[0]:
		return
	var na: Vector3 = A[4]
	if na.dot(B[4]) < 0.995:
		return
	if absf(na.dot(B[1]) - na.dot(A[1])) > TOL:
		return
	var area := _overlap(A, B)
	if area > 0.00002:
		var pk := "%d|%d" % [mini(A[0], B[0]), maxi(A[0], B[0])]
		if not pairs.has(pk):
			pairs[pk] = [0.0, (A[1] as Vector3)]
		pairs[pk][0] += area


func _skip(mi: MeshInstance3D) -> bool:
	var m := mi.material_override
	if m == null and mi.mesh.get_surface_count() > 0:
		m = mi.get_active_material(0)
	if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return true               # vidrio, agua, film: no escriben profundidad, no parpadean asi
	return false


func _desc(n: Node) -> String:
	var s := String(n.name)
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		var mat: Material = gi.material_override
		var msh: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else ((gi as MultiMeshInstance3D).multimesh.mesh if gi is MultiMeshInstance3D else null)
		if mat == null and gi is MeshInstance3D and msh != null and msh.get_surface_count() > 0:
			mat = (gi as MeshInstance3D).get_active_material(0)
		var mn := ""
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
			mn = (mat as BaseMaterial3D).albedo_texture.resource_path.get_file()
		elif mat != null:
			mn = mat.resource_name if mat.resource_name != "" else mat.get_class()
		s += "[%s %s %s]" % [msh.get_class() if msh != null else "-", str(gi.get_aabb().size.snapped(Vector3.ONE * 0.01)), mn]
	var p := n.get_parent()
	for k in 3:
		if p == null:
			break
		if p.has_meta("prop"):
			s = String(p.get_meta("prop")) + "/" + s
			break
		if p.has_meta("ph"):
			s = String(p.get_meta("ph")) + "/" + s
			break
		s = String(p.name) + "/" + s
		p = p.get_parent()
	return s


func _add_mesh(mesh: Mesh, xf: Transform3D, desc: String) -> int:
	var id := names.size()
	names.append(desc)
	var count := 0
	for si in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var nt: int = (idx.size() if idx != null and idx.size() > 0 else v.size()) / 3
		if count + nt > MAX_TRIS:
			return 1
		for t in nt:
			var a: Vector3
			var b: Vector3
			var c: Vector3
			if idx != null and idx.size() > 0:
				a = xf * v[idx[t * 3]]
				b = xf * v[idx[t * 3 + 1]]
				c = xf * v[idx[t * 3 + 2]]
			else:
				a = xf * v[t * 3]
				b = xf * v[t * 3 + 1]
				c = xf * v[t * 3 + 2]
			var cr := (b - a).cross(c - a)
			var ar := cr.length()
			if ar < 0.00004:          # triangulos de menos de 0,2 cm2 no importan
				continue
			tris.append([id, a, b, c, cr / ar])
			count += 1
	return 1


## Area aproximada de la superposicion de dos triangulos coplanares: se muestrea el triangulo A con una
## grilla de 6x6 puntos y se cuenta cuantos caen dentro de B.
func _overlap(A: Array, B: Array) -> float:
	var a: Vector3 = A[1]
	var b: Vector3 = A[2]
	var c: Vector3 = A[3]
	var lo := Vector3(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)), minf(a.z, minf(b.z, c.z)))
	var hi := Vector3(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)), maxf(a.z, maxf(b.z, c.z)))
	var b0: Vector3 = B[1]
	var b1: Vector3 = B[2]
	var b2: Vector3 = B[3]
	var lo2 := Vector3(minf(b0.x, minf(b1.x, b2.x)), minf(b0.y, minf(b1.y, b2.y)), minf(b0.z, minf(b1.z, b2.z)))
	var hi2 := Vector3(maxf(b0.x, maxf(b1.x, b2.x)), maxf(b0.y, maxf(b1.y, b2.y)), maxf(b0.z, maxf(b1.z, b2.z)))
	if lo.x > hi2.x + TOL or lo2.x > hi.x + TOL or lo.y > hi2.y + TOL or lo2.y > hi.y + TOL or lo.z > hi2.z + TOL or lo2.z > hi.z + TOL:
		return 0.0
	var area := (b - a).cross(c - a).length() * 0.5
	var n: Vector3 = A[4]
	var inside := 0
	var tot := 0
	for i in 6:
		for j in 6 - i:
			var u := (i + 0.33) / 6.0
			var vv := (j + 0.33) / 6.0
			var p := a + (b - a) * u + (c - a) * vv
			tot += 1
			if _in_tri(p, b0, b1, b2, n):
				inside += 1
	return area * float(inside) / float(maxi(1, tot))


func _in_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> bool:
	var e := -0.0005
	return (b - a).cross(p - a).dot(n) >= e and (c - b).cross(p - b).dot(n) >= e and (a - c).cross(p - c).dot(n) >= e
