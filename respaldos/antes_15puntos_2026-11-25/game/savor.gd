extends SkeletonModifier3D
## (pedido 18-11) Despues del primer golpe: Beriloz se mira la mano con sangre, se la lame, le gusta, grita y
## baila a tirones de forma horrible. Rotaciones en ejes del modelo (adelante = +Z, arriba = +Y, derecha = -X)
## sumadas encima de la animacion en curso, como head_turn.gd. t = segundos desde que empezo; activo = t >= 0.

var t := -1.0
const LEN := 9.4          # (19-11) el baile dura mas: el jugador ya esta de pie y tiene unos 5 s para escapar

const A_RAISE := 1.2      # 0..1,2 s levanta la mano a la cara
const A_LICK := 3.0       # 1,2..3,0 s la lame
const A_SCREAM := 3.8     # 3,0..3,8 s grita con los brazos abiertos
                          # 3,8..9,4 s baila a tirones


func _rot(sk: Skeleton3D, bn: String, axis: Vector3, ang: float) -> void:
	if absf(ang) < 0.0005:
		return
	var i := sk.find_bone(bn)
	if i < 0:
		return
	var gb := sk.get_bone_global_pose(i).basis.orthonormalized()
	var ax := (gb.inverse() * axis).normalized()
	sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(ax, ang))


func _ss(a: float, b: float, x: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or t < 0.0 or t > LEN:
		return
	var X := Vector3.RIGHT
	var Y := Vector3.UP
	var Z := Vector3.BACK
	# pesos de cada fase, con entrada y salida suaves
	var hand := _ss(0.0, A_RAISE, t) * (1.0 - _ss(A_LICK, A_LICK + 0.35, t))
	var lick := _ss(A_RAISE, A_RAISE + 0.2, t) * (1.0 - _ss(A_LICK - 0.1, A_LICK + 0.1, t))
	var scream := _ss(A_LICK, A_LICK + 0.25, t) * (1.0 - _ss(A_SCREAM, A_SCREAM + 0.3, t))
	var dance := _ss(A_SCREAM, A_SCREAM + 0.3, t) * (1.0 - _ss(LEN - 0.5, LEN, t))
	# mano derecha a la cara (brazo adelante y arriba, codo doblado) y la cabeza baja a mirarla
	_rot(sk, "UpperArm.R", X, -1.25 * hand)
	_rot(sk, "UpperArm.R", Z, 0.45 * hand)
	_rot(sk, "ForeArm.R", X, -1.5 * hand)
	_rot(sk, "Hand.R", X, -0.4 * hand)
	_rot(sk, "Neck", X, 0.25 * hand)
	_rot(sk, "Head", X, 0.35 * hand)
	_rot(sk, "Head", Y, -0.25 * hand)
	# lamida: la cabeza se mete a la mano en cabeceos cortos, el pecho se encorva
	var nod := sin(t * 9.0) * 0.16 + sin(t * 17.0) * 0.05
	_rot(sk, "Head", X, (0.2 + nod) * lick)
	_rot(sk, "Head", Z, sin(t * 4.0) * 0.18 * lick)
	_rot(sk, "Chest", X, 0.18 * lick)
	# grito: cabeza atras, pecho abierto, brazos y alas extendidos
	_rot(sk, "Head", X, -0.75 * scream)
	_rot(sk, "Neck", X, -0.35 * scream)
	_rot(sk, "Chest", X, -0.3 * scream)
	_rot(sk, "UpperArm.R", Z, 1.1 * scream)
	_rot(sk, "UpperArm.L", Z, -1.1 * scream)
	for wb in ["Wing1", "Wing2", "Wing3", "Wing4"]:
		_rot(sk, wb + ".R", Y, 0.6 * scream)
		_rot(sk, wb + ".L", Y, -0.6 * scream)
	# baile: tirones a destiempo (seno con escalones), cadera que gira, cabeza que se quiebra de lado
	var jerk := func(f: float, ph: float) -> float:
		var s := sin(t * f + ph)
		return s * 0.6 + signf(s) * 0.4
	_rot(sk, "Hips", Y, 0.55 * jerk.call(5.3, 0.0) * dance)
	_rot(sk, "Spine", Z, 0.35 * jerk.call(7.1, 1.0) * dance)
	_rot(sk, "Chest", Y, 0.45 * jerk.call(3.7, 2.0) * dance)
	_rot(sk, "Head", Z, 0.7 * jerk.call(11.0, 0.5) * dance)
	_rot(sk, "Head", X, 0.3 * sin(t * 6.3) * dance)
	_rot(sk, "UpperArm.R", X, 1.2 * jerk.call(6.0, 0.0) * dance)
	_rot(sk, "UpperArm.L", X, -1.2 * jerk.call(6.0, 1.7) * dance)
	_rot(sk, "UpperArm.R", Z, 0.7 * dance)
	_rot(sk, "UpperArm.L", Z, -0.7 * dance)
	_rot(sk, "ForeArm.R", X, -0.9 * (0.5 + 0.5 * sin(t * 9.0)) * dance)
	_rot(sk, "ForeArm.L", X, -0.9 * (0.5 + 0.5 * sin(t * 8.0 + 1.0)) * dance)
	# patas: las levanta alto en cada salto, alternadas, con la rodilla doblada
	var hop := absf(sin((t - A_SCREAM) * PI * 2.6))
	var alt := sin((t - A_SCREAM) * PI * 1.3)
	_rot(sk, "Thigh.R", X, -1.15 * hop * maxf(0.2, alt) * dance)
	_rot(sk, "Thigh.L", X, -1.15 * hop * maxf(0.2, -alt) * dance)
	_rot(sk, "Shin.R", X, 1.3 * hop * maxf(0.2, alt) * dance)
	_rot(sk, "Shin.L", X, 1.3 * hop * maxf(0.2, -alt) * dance)
	for wb in ["Wing1", "Wing2", "Wing3", "Wing4"]:
		_rot(sk, wb + ".R", Y, 0.5 * jerk.call(8.0, 0.3) * dance)
		_rot(sk, wb + ".L", Y, -0.5 * jerk.call(8.0, 1.1) * dance)
