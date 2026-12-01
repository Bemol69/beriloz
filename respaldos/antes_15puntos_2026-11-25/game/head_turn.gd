extends SkeletonModifier3D
## Gira el torso levemente y la cabeza mucho, encima de la animacion en curso.
## yaw = angulo total (radianes) repartido entre columna, pecho, cuello y cabeza.

var yaw := 0.0
const W := {"Spine": 0.10, "Chest": 0.18, "Neck": 0.30, "Head": 0.42}


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or absf(yaw) < 0.001:
		return
	for bn in W:
		var i := sk.find_bone(bn)
		if i < 0:
			continue
		var gb := sk.get_bone_global_pose(i).basis.orthonormalized()
		var ax := (gb.inverse() * Vector3.UP).normalized()
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(ax, yaw * W[bn]))
