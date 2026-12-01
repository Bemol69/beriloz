extends Node3D
## IA de Beriloz: patrulla, te huele, te oye si corres, y si lo miras fijo por la espalda
## gira torso y cabeza hacia ti. Si entonces te mueves, te persigue y te golpea.

enum S { PATROL, SNIFF, TRACK, INVESTIGATE, SEARCH, TURNING, CALMING, CHASE, ATTACK }
const NAMES := ["PATRULLA", "OLFATEA", "RASTREA", "INVESTIGA", "BUSCA", "GIRA", "SE_CALMA", "PERSIGUE", "ATACA"]

var mine
var player
var state: int = S.PATROL
var anim: AnimationPlayer
var turn
var growl: AudioStreamPlayer3D
var path := PackedVector3Array()
var pidx := 0
var st := 0.0            # tiempo en el estado actual
var stare := 0.0         # cuanto llevas mirandolo por la espalda
var notice := 0.0
var lost := 0.0
var smell_cd := 4.0
var track_t := 0.0
var repath := 0.0
var immune := 0.0
var still_t := 0.0
var hit_done := false
var hold := false        # solo para la prueba automatica
var cur_anim := ""
var step_acc := 0.0
var last_seen := Vector3.ZERO
var calm_from := 0.0


func setup(m, p) -> void:
	mine = m
	player = p
	var scene: PackedScene = load("res://models/beriloz.glb")
	var ch := scene.instantiate()
	add_child(ch)
	anim = ch.find_children("*", "AnimationPlayer", true, false)[0]
	for mi in ch.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			var mname := String(mat.resource_name)
			if mname.contains("Feather"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.5
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname.contains("Hair"):
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname.contains("Mask"):
				pass  # el metal lo trae el glb (v1: 0.85 metalica negra; v2: porcelana blanca sin metal)
	for a in ["Idle", "Walk", "Run", "Levitate", "LevitateForward", "Crawl"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	anim.get_animation("Attack").loop_mode = Animation.LOOP_NONE
	var sk: Skeleton3D = ch.find_children("*", "Skeleton3D", true, false)[0]
	turn = load("res://game/head_turn.gd").new()
	sk.add_child(turn)
	growl = AudioStreamPlayer3D.new()
	growl.stream = mine.sfx["growl"]
	growl.unit_size = 5.0
	growl.max_distance = 34.0
	growl.volume_db = 2.0
	growl.position.y = 2.0
	add_child(growl)
	growl.play()
	_play("Idle")


func _play(a: String, spd := 1.0, blend := 0.3) -> void:
	if cur_anim != a:
		cur_anim = a
		anim.play(a, blend, spd)
	else:
		anim.speed_scale = 1.0
		if anim.is_playing():
			anim.play(a, blend, spd)


func _to(s: int) -> void:
	if state == s:
		return
	state = s
	st = 0.0
	if mine.verbose:
		print("ESTADO ", NAMES[s], " t=%.1f" % mine.time)
	match s:
		S.SNIFF:
			mine.play3d("sniff", global_position + Vector3(0, 2, 0), 4.0)
		S.TURNING:
			still_t = 0.0
			mine.play3d("crack", global_position + Vector3(0, 2, 0), 6.0)
		S.CALMING:
			calm_from = turn.yaw
		S.CHASE:
			lost = 0.0
			repath = 0.0
		S.ATTACK:
			hit_done = false
			cur_anim = "Attack"
			anim.play("Attack", 0.1, 1.4)
		S.PATROL:
			path = PackedVector3Array()


func _go(s: int, target: Vector3) -> void:
	path = mine.find_path(global_position, target)
	pidx = 0
	_to(s)
	st = 0.0


func _chase() -> void:
	if state != S.CHASE and state != S.ATTACK:
		mine.play3d("screech", global_position + Vector3(0, 2, 0), 8.0)
		mine.on_chase()
	_to(S.CHASE)


func _los() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 2.0, 0), player.cam.global_position, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _follow(d: float, spd: float) -> bool:
	if pidx >= path.size():
		return true
	var to := path[pidx] - global_position
	to.y = 0.0
	if to.length() < 0.25:
		pidx += 1
		return pidx >= path.size()
	var dir := to.normalized()
	global_position += dir * minf(spd * d, to.length())
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, d * 7.0))
	step_acc += spd * d
	if step_acc > (1.9 if spd > 3.0 else 1.2):
		step_acc = 0.0
		mine.play3d("mstep", global_position, 6.0 if spd > 3.0 else 0.0, randf_range(0.85, 1.1))
	return false


func _physics_process(d: float) -> void:
	if mine.over:
		_play("Idle")
		return
	st += d
	immune = maxf(0.0, immune - d)
	var pp: Vector3 = player.global_position
	var to_p := pp - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var dir_p := to_p.normalized() if dist > 0.01 else Vector3.FORWARD
	var los := _los()
	var fwd := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var pmove := Vector2(player.velocity.x, player.velocity.z).length()
	if state != S.TURNING and state != S.CALMING:
		turn.yaw = move_toward(turn.yaw, 0.0, d * 3.0)

	if state <= S.SEARCH:      # estados tranquilos: puede detectarte
		# vista: solo hacia delante
		var seen: bool = los and dist < (11.0 if player.light.visible else 7.5) and fwd.dot(dir_p) > 0.55
		notice = notice + d if seen else maxf(0.0, notice - d)
		if notice > 0.45 or (los and dist < 2.0):
			_chase()
			return
		# oido: correr se oye lejos, caminar casi nada
		if player.noise > dist and immune <= 0.0:
			if player.noise > 10.0 and dist < 7.0:
				_chase()
				return
			if state != S.INVESTIGATE or st > 1.0:
				_go(S.INVESTIGATE, pp)
		# mirada fija por la espalda
		var look: Vector3 = -player.cam.global_transform.basis.z
		var to_head: Vector3 = (global_position + Vector3(0, 1.9, 0) - player.cam.global_position).normalized()
		var staring: bool = los and dist < 16.0 and look.dot(to_head) > 0.965 and fwd.dot(dir_p) < -0.2 and immune <= 0.0
		stare = stare + d if staring else maxf(0.0, stare - d * 0.7)
		if stare > 1.4:
			stare = 0.0
			_to(S.TURNING)
			return

	match state:
		S.PATROL:
			if hold:
				_play("Idle")
				return
			if path.is_empty() or _follow(d, 1.6):
				path = mine.find_path(global_position, mine.random_cell_pos(global_position))
				pidx = 0
			_play("Walk", 0.9)
			smell_cd -= d
			if smell_cd <= 0.0:
				smell_cd = 2.5
				if mine.freshest_scent(global_position, 13.0) != null:
					track_t = 0.0
					_to(S.SNIFF)
		S.SNIFF:
			_play("Idle")
			turn.yaw = sin(st * 5.0) * 0.5
			if st > 1.6:
				var sc = mine.freshest_scent(global_position, 16.0)
				if sc == null or track_t > 28.0:
					smell_cd = 12.0
					_to(S.PATROL)
				else:
					_go(S.TRACK, sc)
		S.TRACK:
			_play("Walk", 1.05)
			track_t += d
			if _follow(d, 1.9):
				if dist < 3.0:
					_chase()
				else:
					_to(S.SNIFF)
		S.INVESTIGATE:
			_play("Walk", 1.3)
			if _follow(d, 2.4):
				_to(S.SEARCH)
		S.SEARCH:
			_play("Idle")
			turn.yaw = sin(st * 1.6) * 0.9
			if st > 3.5:
				_to(S.PATROL)
		S.TURNING:
			_play("Idle")
			var ang := wrapf(atan2(dir_p.x, dir_p.z) - rotation.y, -PI, PI)
			var w := clampf(st / 1.8, 0.0, 1.0)
			w = w * w * (3.0 - 2.0 * w)
			turn.yaw = clampf(ang, -2.6, 2.6) * w
			if st > 0.6 and pmove > 0.5:
				_chase()
				return
			if st > 1.8:
				still_t += d
				if still_t > 6.0:
					_to(S.CALMING)
		S.CALMING:
			_play("Idle")
			turn.yaw = calm_from * (1.0 - clampf(st / 1.5, 0.0, 1.0))
			if st > 1.6:
				immune = 6.0
				smell_cd = 10.0
				_to(S.PATROL)
		S.CHASE:
			_play("Run", 1.15, 0.2)
			repath -= d
			if repath <= 0.0:
				repath = 0.25
				path = mine.find_path(global_position, pp)
				pidx = 0
			_follow(d, 5.0)
			if los:
				lost = 0.0
				last_seen = pp
			else:
				lost += d
			if dist < 2.2 and los:
				_to(S.ATTACK)
			elif lost > 6.0:
				_go(S.INVESTIGATE, last_seen)
		S.ATTACK:
			rotation.y = lerp_angle(rotation.y, atan2(dir_p.x, dir_p.z), minf(1.0, d * 9.0))
			if st > 0.42 and not hit_done:
				hit_done = true
				if dist < 2.9:
					player.hurt(dir_p)
			if st > 1.05:
				_to(S.CHASE)
