extends Node3D
## Beriloz en la zona 2: un cazador que juega con el jugador, no un perseguidor tonto.
##  PATRULLA   recorre salas lejanas, se detiene a escuchar y olfatear.
##  INVESTIGA  va hacia un ruido (correr, golpes de picota, piedras) y revisa el lugar.
##  ACECHA     si te ve de lejos no carga: te sigue a distancia, se esconde si lo alumbras de frente
##             y te lanza piedras a un costado para distraerte mientras se acerca por el otro.
##  PERSIGUE   corre detras tuyo (algo mas lento que tu trote: se puede escapar).
##  FLANQUEA   si corriendo le sacas distancia y te pierde, no sigue tu rastro: calcula hacia donde
##             vas y busca OTRO camino por la red de galerias para salirte al paso.
##  BUSCA      revisa la ultima posicion conocida y se rinde (siempre hay forma de zafar).
##  ATACA / SE RETIRA  el primer golpe te hiere y se aleja un momento (juega); el segundo mata.

enum S { PATROL, LISTEN, INVESTIGATE, SEARCH, STALK, THROW, HIDE, CHASE, FLANK, ATTACK, RETREAT, IDLE, GRAB, SNAP, FLY, SAVOR }
const NAMES := ["PATRULLA", "ESCUCHA", "INVESTIGA", "BUSCA", "ACECHA", "LANZA", "SE_ESCONDE", "PERSIGUE", "FLANQUEA", "ATACA", "SE_RETIRA", "QUIETO", "SACA_DE_CAJA", "GIRA_DE_GOLPE", "VUELA", "SABOREA"]
const RUN_SPEED := 5.7          # siempre mas rapido que el trote del jugador (4.6): hay que esconderse
const LIGHT_RANGE := 17.0       # a esta distancia o menos, alumbrarlo lo provoca
## (18-11) VUELA: si te ve de lejos se eleva y se lanza por la galeria a toda velocidad con un chillido; al
## llegar cerca baja al piso y sigue corriendo. Mientras vuela/persigue suena la musica de persecucion.
const FLY_SPEED := 14.0
const FLY_FROM := 10.0          # desde esta distancia (o mas) sale volando en vez de correr
const FLY_LAND := 5.5           # a esta distancia aterriza y corre
var fly_h := 0.0
var fly_y := 0.0                 # (19-11) altura real de vuelo: cambia lento, no copia cada lomo del piso
var scream_cd := 0.0             # (19-11) el chillido de vuelo no se repite: antes sonaba en cada cambio de estado
var roar_cd := 0.0
var tasted := false              # (19-11) ya probo tu sangre: desde ahi te oye correr en barro o agua (rango medio)
var savor_base := Vector3.ZERO
var savor                       # savor.gd: se mira la mano, la lame, grita y baila (tras el primer golpe)

var world
var level
var player
var state: int = S.PATROL
var anim: AnimationPlayer
var turn
var breath: AudioStreamPlayer3D
var path: Array[Vector3] = []
var pidx := 0
var st := 0.0
var notice := 0.0            # 0..1 cuanto te ha visto
var lost := 0.0
var chase_t := 0.0
var stalk_t := 0.0
var throw_cd := 6.0
var listen_cd := 9.0
var growl_cd := 6.0
var last_seen := Vector3.ZERO
var last_vel := Vector3.ZERO
var seen_running := false
var hit_done := false
var cur_anim := ""
var step_acc := 0.0
var spd_now := 0.0
var trail: Array[Vector2i] = []      # celdas recientes del jugador (para evitar seguir su rastro al flanquear)
var noise_pos := Vector3.ZERO
var lit_t := 0.0
var hunt_t := 0.0
var lit_by := 0.0                     # cuanto tiempo lo esta alumbrando la lampara
var snap_from := 0.0
var snap_to := 0.0                     # tras la explosion sabe donde estas y viene corriendo
var verbose := false
var frozen := false                   # para pruebas


func setup(w, at: Vector3) -> void:
	world = w
	level = w.level
	player = w.player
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
			var mname := String(mat.resource_name)
			if mname.contains("Feather"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.5
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname.contains("Hair"):
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname.contains("Mask"):
				pass  # el metal lo trae el glb (v1: 0.85 metalica negra; v2: porcelana blanca sin metal)
	for a in ["Idle", "Walk", "Run"]:
		if anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if anim.has_animation("Attack"):
		anim.get_animation("Attack").loop_mode = Animation.LOOP_NONE
	var sks := ch.find_children("*", "Skeleton3D", true, false)
	if not sks.is_empty():
		turn = load("res://game/head_turn.gd").new()
		(sks[0] as Skeleton3D).add_child(turn)
		savor = load("res://game/savor.gd").new()
		(sks[0] as Skeleton3D).add_child(savor)
	breath = AudioStreamPlayer3D.new()
	breath.stream = world.streams["respira"]
	breath.unit_size = 2.5
	breath.max_distance = 16.0
	breath.volume_db = -6.0
	breath.bus = "Cueva"
	breath.position.y = 1.8
	add_child(breath)
	breath.play()
	respawn(at)


func respawn(at: Vector3) -> void:
	global_position = Vector3(at.x, level.floor_y(at.x, at.z), at.z)
	fly_h = 0.0
	path.clear()
	notice = 0.0
	chase_t = 0.0
	_to(S.PATROL)


# ------------------------------------------------------------------ utilidades
func _say(s: String) -> void:
	if verbose:
		print("MONSTRUO ", s)


func _play(a: String, spd := 1.0, blend := 0.25) -> void:
	if not anim.has_animation(a):
		return
	if cur_anim != a:
		cur_anim = a
		anim.play(a, blend, spd)
	else:
		anim.speed_scale = spd


func _to(s: int) -> void:
	if state == s and s != S.ATTACK:
		return
	if s == S.FLY:
		fly_y = global_position.y
	state = s
	st = 0.0
	if s != S.FLY and fly_h > 0.0 and s in [S.ATTACK, S.SAVOR, S.GRAB, S.IDLE, S.PATROL]:
		fly_h = 0.0
		global_position.y = level.floor_y(global_position.x, global_position.z)
	_say(NAMES[s])
	world.on_monster_state(NAMES[s])
	match s:
		S.SNAP:
			world.play3d("grunido_b", _head(), 6.0, 1.15)
		S.CHASE:
			lost = 0.0
			chase_t = 0.0
		S.ATTACK:
			hit_done = false
			cur_anim = "Attack"
			if anim.has_animation("Attack"):
				anim.play("Attack", 0.1, 1.3)
		S.THROW:
			hit_done = false
			cur_anim = "Attack"
			if anim.has_animation("Attack"):
				anim.play("Attack", 0.15, 0.85)


func _head() -> Vector3:
	return global_position + Vector3(0, 2.0, 0)


func sees_player() -> bool:
	if world.hiding != null and not world.lid_open:
		return false                   # dentro de la caja con la tapa cerrada no hay nada que ver
	var tgt: Vector3 = player.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(_head(), tgt, 1)
	if world.hiding != null:
		# la tapa y las tablas del cajon son otros cuerpos de colision: todos quedan fuera del rayo
		var ex: Array[RID] = [world.hiding.get_rid(), player.get_rid()]
		for co in (world.hiding as Node).find_children("*", "CollisionObject3D", true, false):
			ex.append((co as CollisionObject3D).get_rid())
		q.exclude = ex
		return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	q.exclude = [player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _cell(p: Vector3) -> Vector2i:
	return level.cell_of(p)


## Ruta por la red de galerias (Dijkstra sobre celdas). avoid: celdas con castigo (rastro del jugador).
func route(to: Vector3, avoid := {}) -> void:
	var a := _cell(global_position)
	var b := _cell(to)
	path.clear()
	pidx = 0
	if a == b:
		path.append(to)
		return
	var dist := {a: 0.0}
	var prev := {}
	var open: Array = [[0.0, a]]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if open[i][0] < open[best][0]:
				best = i
		var cur: Array = open.pop_at(best)
		var c: Vector2i = cur[1]
		if c == b:
			break
		if cur[0] > dist.get(c, 1e9):
			continue
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if not level.is_open(n.x, n.y):
				continue
			var cost: float = dist[c] + 1.0 + float(avoid.get(n, 0.0))
			if cost < dist.get(n, 1e9):
				dist[n] = cost
				prev[n] = c
				open.append([cost, n])
	if not prev.has(b):
		path.append(to)
		return
	var cells: Array[Vector2i] = []
	var c2 := b
	while c2 != a:
		cells.push_front(c2)
		c2 = prev[c2]
	for c3 in cells:
		path.append(level.center(c3.x, c3.y))
	path[path.size() - 1] = to


## Avanza por la ruta; devuelve true al llegar.
func _follow(d: float, spd: float) -> bool:
	spd_now = spd
	if pidx >= path.size():
		return true
	# atajo: si ya ve el punto siguiente, lo salta (esquinas mas naturales)
	if pidx + 1 < path.size() and global_position.distance_to(path[pidx]) < 1.6:
		pidx += 1
	var tgt: Vector3 = path[pidx]
	var to := tgt - global_position
	to.y = 0.0
	if to.length() < 0.35:
		pidx += 1
		return pidx >= path.size()
	var dir := to.normalized()
	var np := global_position + dir * minf(spd * d, to.length())
	if fly_h > 0.0:
		# (19-11) planea a una altura pareja: sube rapido al despegar y despues solo se ajusta despacio
		# (antes copiaba cada lomo y monton de piedras del piso y subia y bajaba sobre ellas)
		var fl: float = level.floor_y(np.x, np.z)
		fly_y = move_toward(fly_y, fl + fly_h, d * (3.0 if (fly_h < 1.2 or state != S.FLY) else 0.6))
		np.y = maxf(fly_y, fl + 0.35 * fly_h)
		fly_y = np.y
	else:
		np.y = level.floor_y(np.x, np.z)
	global_position = np
	if fly_h > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, d * 6.0))
		return false
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, d * 6.0))
	step_acc += spd * d
	if step_acc > (1.7 if spd > 3.0 else 1.1):
		step_acc = 0.0
		# pasos que se oyen de lejos: el jugador puede saber por donde anda
		if spd > 3.0:
			world.play3d("bestia_corre", global_position, 4.0, randf_range(0.9, 1.05), 6.0)
		else:
			world.play3d("bestia_paso", global_position, 0.0, randf_range(0.9, 1.05), 5.0)
	return false


func _face(p: Vector3, d: float, k := 6.0) -> void:
	var v := p - global_position
	rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), minf(1.0, d * k))


func _random_far_cell() -> Vector3:
	var cells: Array = level.open_cells
	for i in 30:
		var c: Vector2i = cells[randi() % cells.size()]
		var p: Vector3 = level.center(c.x, c.y)
		if p.distance_to(global_position) > 18.0 and p.distance_to(player.global_position) > 10.0:
			return p
	return level.center(cells[0].x, cells[0].y)


## Punto oculto cerca: una celda abierta a 6-12 m sin linea de vista al jugador.
func _hide_spot() -> Vector3:
	var best := global_position
	var best_s := -1e9
	var c0 := _cell(global_position)
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var c := c0 + Vector2i(dx, dz)
			if not level.is_open(c.x, c.y):
				continue
			var p: Vector3 = level.center(c.x, c.y)
			var dpl: float = p.distance_to(player.global_position)
			if dpl < 7.0 or dpl > 16.0:
				continue
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.8, 0), player.cam.global_position, 1)
			q.exclude = [player.get_rid()]
			var hidden: bool = not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
			var sc := (5.0 if hidden else 0.0) - absf(dpl - 10.0) - p.distance_to(global_position) * 0.2
			if sc > best_s:
				best_s = sc
				best = p
	return best


## Hacia donde va el jugador: proyecta su ultima velocidad y elige una celda abierta adelante.
func _predict() -> Vector3:
	var guess := last_seen + Vector3(last_vel.x, 0, last_vel.z).normalized() * 14.0
	var best := last_seen
	var bd := 1e9
	for c in level.open_cells:
		var p: Vector3 = level.center(c.x, c.y)
		var dd := p.distance_to(guess)
		if dd < bd:
			bd = dd
			best = p
	return best


# ------------------------------------------------------------------ percepcion
## Ruido del mundo (pasos fuertes, picota, piedras del jugador). radius = alcance.
func hear(pos: Vector3, radius: float) -> void:
	if state in [S.CHASE, S.ATTACK, S.RETREAT, S.FLANK]:
		return
	var dd := pos.distance_to(global_position)
	if dd > radius:
		return
	noise_pos = pos
	if state in [S.STALK, S.THROW, S.HIDE]:
		return
	if dd < radius * 0.35 and sees_player():
		_start_chase()
		return
	_say("oyo algo a %.0f m" % dd)
	route(pos)
	_to(S.INVESTIGATE)


## La tronadura se oye en toda la mina: viene corriendo hacia ti desde donde este.
func alarm() -> void:
	hunt_t = 50.0
	frozen = false
	world.play3d("rugido", _head(), 8.0, 0.9)
	_to(S.CHASE)
	route(player.global_position)


## Te vio meterte al cajon: va a revisarlo, olfatea alrededor y, si no te delatas, se va.
func check_box(at: Vector3) -> void:
	route(at + (global_position - at).normalized() * 1.8)
	_to(S.INVESTIGATE)


## Despues del primer golpe (o de sacarte del cajon la primera vez): se queda saboreando la sangre.
func start_savor() -> void:
	hunt_t = 0.0
	savor_base = global_position
	_to(S.SAVOR)
	if savor != null:
		savor.t = 0.0


func savor_len() -> float:
	return float(savor.LEN) if savor != null else 9.4


func _start_chase() -> void:
	var far: bool = global_position.distance_to(player.global_position) >= FLY_FROM
	if far and state != S.FLY and state != S.CHASE:
		# (19-11) un solo chillido: volvia a sonar cada vez que te perdia y te volvia a ver (diez veces seguidas)
		if scream_cd <= 0.0:
			scream_cd = 15.0
			world.play3d("demonio_grito", _head(), 12.0, randf_range(0.95, 1.05), 14.0)
			world.player.shake(0.35)
		_to(S.FLY)
		route(player.global_position)
		return
	if state != S.CHASE and roar_cd <= 0.0 and scream_cd < 12.0:
		roar_cd = 8.0
		world.play3d("rugido", _head(), 6.0)
	_to(S.CHASE)
	route(player.global_position)


func _physics_process(d: float) -> void:
	if world == null or frozen or world.mode != "play" or world.dead:
		_play("Idle")
		return
	st += d
	throw_cd -= d
	growl_cd -= d
	scream_cd -= d
	roar_cd -= d
	if state != S.FLY and fly_h > 0.0:
		# (19-11) aterriza bajando suave mientras corre (antes caia 1,25 m de golpe)
		fly_h = move_toward(fly_h, 0.0, d * 2.2)
		var fl0: float = level.floor_y(global_position.x, global_position.z)
		fly_y = move_toward(fly_y, fl0 + fly_h, d * 3.0)
		global_position.y = maxf(fly_y, fl0)
	var pp: Vector3 = player.global_position
	var to_p := pp - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var los := dist < 30.0 and sees_player()
	var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var dir_p := to_p.normalized() if dist > 0.01 else fwd
	var pc := _cell(pp)
	if trail.is_empty() or trail[-1] != pc:
		trail.append(pc)
		if trail.size() > 10:
			trail.pop_front()
	if los:
		last_seen = pp
		last_vel = player.velocity
		seen_running = player.real_hs > 3.0
	if turn != null and state not in [S.LISTEN, S.SEARCH]:
		turn.yaw = move_toward(turn.yaw, 0.0, d * 3.0)
	# vista: cono frontal; la lampara encendida te delata desde mucho mas lejos
	if state in [S.PATROL, S.LISTEN, S.INVESTIGATE, S.SEARCH]:
		var lamp: bool = player.lamp.visible
		var rng_v := 20.0 if lamp else 8.0
		var cone := fwd.dot(dir_p)
		var in_cone := cone > 0.3 or dist < 2.5
		if los and dist < rng_v and in_cone:
			notice += d * (1.6 if dist < 8.0 else 0.8) * (1.0 if lamp else 0.6)
		elif los and lamp and cone > -0.3 and dist < 14.0 and world.hiding == null:
			notice += d * 0.45            # el haz de la lampara se nota de reojo
		else:
			notice = maxf(0.0, notice - d * 0.4)
		if notice >= 1.0:
			notice = 0.0
			if dist < 7.0:
				_start_chase()
			else:
				stalk_t = 0.0
				throw_cd = randf_range(2.5, 4.0)
				world.play3d("grunido_b", _head(), 0.0)
				_to(S.STALK)
			return
	# la luz lo provoca: si lo alumbras a media distancia se da vuelta (de golpe si estaba de espaldas) y te persigue
	if state in [S.PATROL, S.LISTEN, S.INVESTIGATE, S.SEARCH, S.STALK, S.THROW, S.HIDE, S.FLANK]:
		var lit: bool = player.lamp.visible and world.hiding == null and dist < LIGHT_RANGE and los and _player_looks_at_me(0.93)
		lit_by = lit_by + d if lit else maxf(0.0, lit_by - d * 2.0)
		if lit_by > 0.2:
			lit_by = 0.0
			if fwd.dot(dir_p) < 0.2:
				_to(S.SNAP)
			else:
				_start_chase()
			return
	# gruñidos sueltos para que el jugador sepa que anda cerca (nunca en silencio total)
	if growl_cd <= 0.0 and state in [S.PATROL, S.SEARCH, S.LISTEN]:
		growl_cd = randf_range(12.0, 22.0)
		world.play3d("grunido", _head(), -4.0, randf_range(0.9, 1.05))

	# levantaste la tapa con el muy cerca: te ve y te saca del cajon
	if world.hiding != null and world.lid_open and state != S.GRAB:
		var bd: float = global_position.distance_to(world.hiding.global_position)
		# (18-11) solo te pilla si mira hacia el cajon: de espaldas se le puede espiar por la rendija sin que pase nada
		var to_box: Vector3 = world.hiding.global_position - global_position
		to_box.y = 0.0
		var facing: bool = fwd.dot(to_box.normalized()) > 0.25 or bd < 1.2
		if bd < 4.2 and facing and sees_player():
			_to(S.GRAB)
			world.box_grab(self)
			return
	match state:
		S.SNAP:
			# se detiene en seco, la cabeza gira de golpe hacia la luz, el cuerpo la sigue y sale corriendo
			_play("Idle", 1.0, 0.05)
			var ang := wrapf(atan2(dir_p.x, dir_p.z) - rotation.y, -PI, PI)
			if turn != null:
				turn.yaw = clampf(ang, -2.8, 2.8) * clampf(st / 0.12, 0.0, 1.0) * (1.0 - clampf((st - 0.55) / 0.35, 0.0, 1.0))
			if st > 0.55:
				_face(pp, d, 9.0)
			if st > 0.9:
				_start_chase()
		S.GRAB:
			hunt_t = 0.0
			_face(world.hiding.global_position if world.hiding != null else pp, d, 10.0)
			if st < 0.9:
				var to_b: Vector3 = (world.hiding.global_position if world.hiding != null else pp) - global_position
				to_b.y = 0
				if to_b.length() > 1.4:
					var np := global_position + to_b.normalized() * minf(7.0 * d, to_b.length() - 1.4)
					np.y = level.floor_y(np.x, np.z)
					global_position = np
					_play("Run", 1.4, 0.1)
		S.SAVOR:
			# mano a la cara, lamida, grito y baile a tirones (savor.gd); te ignora mientras dura
			_play("Idle", 0.6)
			if savor != null:
				savor.t = st
			for ev_t in [[1.3, "demonio_lame", -2.0], [2.1, "demonio_lame", -4.0], [2.7, "demonio_lame", -3.0], [3.0, "demonio_grito", 10.0], [3.9, "demonio_risa", 6.0]]:
				if st >= ev_t[0] and st - d < ev_t[0]:
					world.play3d(String(ev_t[1]), _head(), float(ev_t[2]), randf_range(0.95, 1.05), 10.0)
			if st > 3.8:
				# baile: salta compulsivo de un lado a otro levantando las patas (unos 4 s despues de que te levantas)
				var dt := st - 3.8
				var right := Vector3(cos(rotation.y), 0, -sin(rotation.y))
				var np: Vector3 = savor_base + right * sin(dt * PI * 1.3) * 0.75
				var hop := absf(sin(dt * PI * 2.6))
				global_position = Vector3(np.x, level.floor_y(np.x, np.z) + 0.42 * hop, np.z)
				if hop < 0.08 and absf(sin((dt - d) * PI * 2.6)) >= 0.08:
					world.play3d("bestia_corre", global_position, 2.0, randf_range(0.8, 1.1), 6.0)
			if st > savor_len():
				tasted = true
				if savor != null:
					savor.t = -1.0
				global_position = Vector3(savor_base.x, level.floor_y(savor_base.x, savor_base.z), savor_base.z)
				if los:
					_start_chase()
				else:
					route(last_seen)
					_to(S.SEARCH)
		S.PATROL:
			if path.is_empty() or _follow(d, 1.5):
				route(_random_far_cell())
			_play("Walk", 0.85)
			listen_cd -= d
			if listen_cd <= 0.0:
				listen_cd = randf_range(10.0, 18.0)
				_to(S.LISTEN)
		S.LISTEN:
			_play("Idle")
			if turn != null:
				turn.yaw = sin(st * 1.4) * 1.0
			if st > 3.0:
				_to(S.PATROL)
		S.INVESTIGATE:
			_play("Walk", 1.25)
			if _follow(d, 2.6):
				_to(S.SEARCH)
		S.SEARCH:
			_play("Idle")
			if turn != null:
				turn.yaw = sin(st * 1.7) * 1.1
			if st > 4.5:
				route(_random_far_cell())
				_to(S.PATROL)
		S.STALK:
			# juega: se mantiene a 8-12 m, a veces fuera de tu vista; si lo alumbras de frente se esconde
			stalk_t += d
			_face(pp, d)
			var looked: bool = los and player.lamp.visible and _player_looks_at_me(0.97) and dist < 16.0
			lit_t = lit_t + d if looked else maxf(0.0, lit_t - d)
			if false and lit_t > 1.2:
				lit_t = 0.0
				route(_hide_spot())
				_to(S.HIDE)
				return
			if dist < 5.5 or stalk_t > 26.0:
				_start_chase()
				return
			# desde donde no lo ves, hace sonar piedras por la zona para que creas que esta en otro lado
			if not los and throw_cd <= 0.0 and dist < 26.0:
				_to(S.THROW)
				return
			if not los and st > 6.0:
				route(last_seen)
			if dist > 11.0 or not los:
				if path.is_empty() or pidx >= path.size() or st > 1.0:
					route(pp if los else last_seen)
					st = 0.0
				_follow(d, 2.0)
				_play("Walk", 1.1)
			elif dist < 8.0:
				_play("Walk", 0.7)
				var back := global_position - dir_p * 1.0 * d
				back.y = level.floor_y(back.x, back.z)
				if level.is_open(_cell(back).x, _cell(back).y):
					global_position = back
			else:
				_play("Idle")
		S.THROW:
			if st > 0.55 and not hit_done:
				hit_done = true
				_throw_stone(pp)
			if st > 1.2:
				throw_cd = randf_range(8.0, 13.0)
				# despues del ruido se mueve en silencio hacia otro escondite
				route(_hide_spot())
				_to(S.HIDE)
		S.HIDE:
			_play("Walk", 1.3)
			if _follow(d, 3.0) or st > 6.0:
				_to(S.STALK)
		S.CHASE:
			chase_t += d
			hunt_t = maxf(0.0, hunt_t - d)
			_play("Run", 1.1, 0.2)
			if st > (1.0 if hunt_t > 0.0 and not los else 0.3) or path.is_empty():
				st = 0.0
				route(pp if (los or (hunt_t > 0.0 and world.hiding == null)) else last_seen)
			_follow(d, (RUN_SPEED - 0.5) if hunt_t > 0.0 else RUN_SPEED)   # siempre mas rapido que el jugador
			if hunt_t > 0.0:
				lost = 0.0
				chase_t = 0.0
			if los:
				lost = 0.0
			else:
				lost += d
			if dist < 1.9 and los:
				_to(S.ATTACK)
			elif lost > 1.2 and seen_running and dist > 6.0 and hunt_t <= 0.0:
				# no te sigue el rastro: te intercepta por otra galeria
				var avoid := {}
				for c in trail:
					avoid[c] = 6.0
				route(_predict(), avoid)
				_to(S.FLANK)
			elif lost > 3.5 or chase_t > 40.0:
				route(last_seen)
				_to(S.INVESTIGATE)
		S.FLY:
			# se eleva rapido, vuela recto hacia ti por la red de galerias y aterriza cerca para correr
			fly_h = move_toward(fly_h, 1.25, d * 2.5)
			_play("LevitateForward" if anim.has_animation("LevitateForward") else "Run", 1.6, 0.15)
			if st > 0.25 or path.is_empty():
				st = 0.0 if st > 0.25 else st
				route(pp if los else last_seen)
			_follow(d, FLY_SPEED if fly_h > 0.6 else 4.0)
			if los:
				lost = 0.0
			else:
				lost += d
			if dist < FLY_LAND:
				world.play3d("bestia_corre", global_position, 6.0, 0.9, 6.0)
				_to(S.CHASE)
			elif lost > 2.0:
				route(last_seen)
				_to(S.INVESTIGATE)
		S.FLANK:
			_play("Run", 1.0, 0.2)
			if los and dist < 14.0:
				_start_chase()
				return
			if _follow(d, RUN_SPEED - 0.4) or st > 18.0:
				_to(S.SEARCH)
		S.ATTACK:
			_face(pp, d, 10.0)
			if st > 0.42 and not hit_done:
				hit_done = true
				if dist < 2.6:
					world.player_hit(dir_p)
			if st > 1.0:
				if world.dead:
					_to(S.IDLE)
				elif player.health < player.MAX_HEALTH:
					# (18-11) primer golpe: se queda saboreando tu sangre; eso te da tiempo de levantarte y correr
					start_savor()
				else:
					_to(S.CHASE)
		S.RETREAT:
			_play("Walk", 1.4)
			if _follow(d, 3.2) or st > 5.0:
				stalk_t = 0.0
				throw_cd = 3.0
				_to(S.STALK)
		S.IDLE:
			_play("Idle")


func _player_looks_at_me(cos_min: float) -> bool:
	var look: Vector3 = -player.cam.global_transform.basis.z
	var to_me: Vector3 = (_head() - player.cam.global_position).normalized()
	return look.dot(to_me) > cos_min


## Piedras para confundir: caen en una galeria cerca del jugador pero del lado CONTRARIO a donde esta el,
## asi el sonido hace creer que anda por ahi. Nunca apunta al jugador.
func _throw_stone(pp: Vector3) -> void:
	var away := (pp - global_position)
	away.y = 0
	away = away.normalized()
	var best := Vector3.ZERO
	var best_s := -1e9
	var pc := _cell(pp)
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			var c := pc + Vector2i(dx, dz)
			if not level.is_open(c.x, c.y):
				continue
			var p: Vector3 = level.center(c.x, c.y)
			var dd := p.distance_to(pp)
			if dd < 5.0 or dd > 12.0:
				continue
			var side := (p - pp).normalized().dot(away)     # 1 = detras del jugador, lejos del monstruo
			var sc := side * 3.0 - absf(dd - 8.0) * 0.3 + randf() * 1.5
			if sc > best_s:
				best_s = sc
				best = p
	if best_s < -1e8:
		return
	best += Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7))
	best.y = level.floor_y(best.x, best.z)
	world.throw_stone(global_position, best, self)
