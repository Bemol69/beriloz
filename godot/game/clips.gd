extends RefCounted
## Grabacion de tomas para el edit de TikTok (24-11). Sin interfaz, sin puntero.
## Uso: Godot --path godot --write-movie ../Video/tomas/<nombre>/f.png --fixed-fps 30 --resolution 1080x1920 \
##        res://game/game.tscn -- --autotest --clip=<nombre>
## Tomas: pasillo, robot, sala, ascensor, linterna, charcos, gps

var w
var ROLL := false


func _clean() -> void:
	w.ui.visible = false
	w.ui.crosshair = false
	w.ui_mode = ""
	w.objective = ""
	if w.outline_rect != null:
		w.outline_rect.visible = false


func _walk(dir := Vector2(0, -1), secs := 3.0, yaw_drift := 0.0, pitch_to := INF) -> void:
	var p = w.player
	p.s_move = dir
	var t := 0.0
	var p0: float = p.pitch
	while t < secs:
		var d: float = w.get_process_delta_time()
		t += d
		p.yaw += yaw_drift * d
		if pitch_to != INF:
			p.pitch = lerpf(p0, pitch_to, clampf(t / secs, 0.0, 1.0))
		_clean()
		await w.get_tree().process_frame
	p.s_move = Vector2.ZERO


func _hold(secs: float, track: Node3D = null) -> void:
	var t := 0.0
	while t < secs:
		t += w.get_process_delta_time()
		if track != null:
			var to: Vector3 = track.global_position + Vector3(0, 1.0, 0) - w.player.cam.global_position
			var yw := atan2(-to.x, -to.z)
			w.player.yaw = lerp_angle(w.player.yaw, yw, 0.08)
			w.player.pitch = lerpf(w.player.pitch, atan2(to.y, Vector2(to.x, to.z).length()), 0.08)
		_clean()
		await w.get_tree().process_frame


## ---------------------------------------------------------------- tomas por fotogramas clave (JSON)
## --clip=json:<ruta>;<nombre>  graba una toma;  --clip=stills:<ruta>  saca una foto por toma (renders/clip_<nombre>.png)
## toma: {"name", "setup": base|intro|mine, "keys": [[t, x, y, z, yaw, pitch], ...], "ev": [[t, accion], ...], "dur"}
func _setup(kind: String) -> void:
	match kind:
		"mine":
			await w._test_mina640_setup()
		"intro":
			w._start_play()
		_:
			w._start_play()
			w.gstep = 7
	if kind != "mine":
		w.in_mine = false
		w._env_for(false)
		if w.level.base != null:
			w.level.base.visible = true
		if w.level.get("mine") != null:
			w.level.mine.visible = false
	w.player.set_physics_process(false)
	w.player.velocity = Vector3.ZERO


func _pose(k0: Array, k1: Array, u: float) -> void:
	var e := u * u * (3.0 - 2.0 * u)
	var p0 := Vector3(k0[1], k0[2], k0[3])
	var p1 := Vector3(k1[1], k1[2], k1[3])
	var p = w.player
	p.global_position = p0.lerp(p1, e)
	p.yaw = lerp_angle(deg_to_rad(k0[4]), deg_to_rad(k1[4]), e)
	p.pitch = lerpf(deg_to_rad(k0[5]), deg_to_rad(k1[5]), e)
	p.rotation.y = p.yaw
	p.cam.rotation.x = p.pitch
	if ROLL:
		p.cam.rotation.z = -PI / 2.0     # se graba acostado (1920x1080) y despues se endereza a 1080x1920


func _at(keys: Array, t: float) -> void:
	if t <= keys[0][0] or keys.size() == 1:
		_pose(keys[0], keys[0], 0.0)
		return
	for i in range(keys.size() - 1):
		if t <= keys[i + 1][0]:
			_pose(keys[i], keys[i + 1], (t - keys[i][0]) / maxf(0.001, keys[i + 1][0] - keys[i][0]))
			return
	_pose(keys[-1], keys[-1], 0.0)


func _event(a: String) -> void:
	var cor = w.level.base.corridor if w.level.base != null else null
	match a:
		"unlock_entry":
			cor.unlock_entry()
		"guard_aside":
			cor.guard_aside(func(): pass)
		"open_south":
			cor.open_south()
		"lamp_on":
			w.player.lamp.visible = true
		"lamp_off":
			w.player.lamp.visible = false
		"gps_out":
			w.has_gps = true
			if not w.inventory.has("gps"):
				w.give("gps")
			w.gps_dev().force_near = false
			w.gps_dev().view_roll = -PI / 2.0 if ROLL else 0.0
			if not w.gps_dev().out:
				w.gps_dev().toggle()
		"gps_near":
			w.gps_dev().force_near = true
		"close_cage":
			var top = w.level.base.top_cage
			w.Jaula.gate_move(w.level.base.top_gate, false, 0.01)
			top.set_door(-1, false, 0.01)
		"descend":
			w.player.set_physics_process(true)
			w._descend()


func _shot_json(shot: Dictionary, still := false) -> void:
	await _setup(String(shot.get("setup", "base")))
	var keys: Array = shot["keys"]
	var evs: Array = shot.get("ev", [])
	for e in evs:
		if float(e[0]) < 0.0:
			_event(String(e[1]))
	w.player.lamp.visible = bool(shot.get("lamp", false))
	for e in evs:
		if float(e[0]) < 0.0 and String(e[1]).begins_with("lamp"):
			_event(String(e[1]))
	ROLL = "--acostado" in w.args
	if ROLL:
		w.player.cam.keep_aspect = Camera3D.KEEP_WIDTH    # el ancho de la ventana es el alto del video
	w.player.cam.fov = float(shot.get("fov", 68.0))
	_at(keys, 0.0)
	await _hold(float(shot.get("pre", 2.5)))
	if still:
		for tt in shot.get("still_t", [0.0]):
			_at(keys, float(tt))
			_clean()
			await w.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var out := ProjectSettings.globalize_path("res://").path_join("../Video/tomas/stills")
			DirAccess.make_dir_recursive_absolute(out)
			w.get_viewport().get_texture().get_image().save_png(out.path_join("%s_%.1f.png" % [shot["name"], float(tt)]))
		return
	var dur: float = float(shot.get("dur", keys[-1][0]))
	var t := 0.0
	var done := {}
	var out := ProjectSettings.globalize_path("res://").path_join("../Video/tomas/hq/" + String(shot["name"])).simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var fi := 1
	var track = null
	var track_off := Vector3.ZERO
	if shot.has("track"):
		track = w.level.robots[String(shot["track"])]
		var o: Array = shot["track_off"]
		track_off = Vector3(o[0], o[1], o[2])
	while t < dur:
		for i in evs.size():
			if not done.has(i) and float(evs[i][0]) >= 0.0 and t >= float(evs[i][0]):
				done[i] = true
				_event(String(evs[i][1]))
		if track != null:
			var tp: Vector3 = track.global_position
			w.player.global_position = tp + track_off + Vector3(0, 0, -0.25 * t)
			var to: Vector3 = tp + Vector3(0, 0.9, 0) - w.player.cam.global_position
			w.player.yaw = atan2(-to.x, -to.z)
			w.player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
			w.player.rotation.y = w.player.yaw
			w.player.cam.rotation.x = w.player.pitch
			if ROLL:
				w.player.cam.rotation.z = -PI / 2.0
		elif not w.riding:
			_at(keys, t)
		_clean()
		await w.get_tree().process_frame
		await RenderingServer.frame_post_draw
		w.get_viewport().get_texture().get_image().save_png(out.path_join("f%08d.png" % fi))
		fi += 1
		t += w.get_process_delta_time()


func run_json(world, spec: String) -> void:
	w = world
	w.player.scripted = true
	var still := spec.begins_with("stills:")
	var rest := spec.substr(spec.find(":") + 1)
	var parts := rest.split(";")
	var shots = JSON.parse_string(FileAccess.get_file_as_string(parts[0]))
	for s in shots:
		if still and (parts.size() < 2 or String(s["name"]) in parts[1].split(",")):
			await _shot_json(s, true)
		elif not still and String(s["name"]) in parts[1].split(","):
			await _shot_json(s)
	print("CLIP listo: ", spec)


func run(world, name: String) -> void:
	w = world
	if name.begins_with("json:") or name.begins_with("stills:") or name.begins_with("rec:"):
		await run_json(world, name)
		return
	w.player.scripted = true
	match name:
		"info":
			for c in [[27, 10], [27, 10.4], [27, 16], [27, 21]]:
				print("CENTRO ", c, " = ", w.level.center(c[0], c[1]))
			print("JAULA ARRIBA ", w.level.base.top_cage.global_position)
			print("JAULA MINA ", w.level.mine.cage_node.global_position)
			print("GUARDIA ", w.level.base.corridor.guard.global_position)
			print("MULA ", w.level.robots["mula"].global_position)
		"pasillo":
			w._start_play()
			w.gstep = 7
			w.player.global_position = Vector3(10.0, 0.1, -36.0)
			w.player.yaw = PI
			w.player.pitch = -0.02
			w.player.lamp.visible = false
			await _hold(1.0)
			await _walk(Vector2(0, -1), 5.0, 0.03)
		"robot":
			w._start_play()
			w.gstep = 7
			await _hold(6.0)
			var mula = w.level.robots["mula"]
			var away: Vector3 = (Vector3(9.0, 0, 7.0) - mula.global_position).normalized()
			w.player.global_position = mula.global_position + away * 2.6
			w.player.velocity = Vector3.ZERO
			w.player.look_dir(mula.global_position + Vector3(0, 1.0, 0) - w.player.cam.global_position)
			await _hold(14.0, mula)
		"sala":
			w._start_play()
			w.gstep = 7
			w.player.global_position = Vector3(10.2, 0.1, -2.5)
			w.player.yaw = PI
			w.player.pitch = -0.03
			w.player.lamp.visible = false
			await _hold(0.8)
			await _walk(Vector2(0, -1), 6.0, -0.06)
		"ascensor":
			w._start_play()
			await w._wait(1.0)
			w.player.global_position = Vector3(15.0, 0.1, 16.4)
			w.player.yaw = PI
			w.player.pitch = -0.05
			w.player.lamp.visible = true
			await _hold(0.8)
			w._descend()
			var guard := 0
			while w.riding or guard < 10:
				await _hold(0.5)
				guard += 1
				if guard > 120:
					break
			await _hold(1.5)
			await _walk(Vector2(0, -1), 2.5)
		"linterna":
			await w._test_mina640_setup()
			w.player.global_position = w.level.center(27, 16) + Vector3(0, 0.2, 0)
			w.player.yaw = PI
			w.player.pitch = -0.08
			w.player.lamp.visible = false
			await _hold(1.6)
			w.player.lamp.visible = true
			w.play("interruptor", -4.0)
			await _hold(0.6)
			await _walk(Vector2(0, -1), 5.0, 0.04)
		"charcos":
			w._start_play()
			w.gstep = 7
			var spot := Vector3.ZERO
			var z := -30.0
			while z < -2.0 and spot == Vector3.ZERO:
				for x in [9.6, 10.0, 10.4, 10.8]:
					if w.puddle_at(Vector3(x, 0.05, z)):
						spot = Vector3(x, 0.1, z)
						break
				z += 0.25
			w.player.global_position = spot - Vector3(0, 0, 1.6)
			w.player.yaw = PI
			w.player.pitch = -0.55
			w.player.lamp.visible = true
			await _hold(0.8)
			await _walk(Vector2(0, -1), 3.2)
			# se da vuelta y mira las huellas que dejo
			var t := 0.0
			var y0: float = w.player.yaw
			while t < 1.4:
				t += w.get_process_delta_time()
				w.player.yaw = lerp_angle(y0, 0.0, smoothstep(0.0, 1.0, t / 1.4))
				w.player.pitch = lerpf(-0.55, -0.85, smoothstep(0.0, 1.0, t / 1.4))
				_clean()
				await w.get_tree().process_frame
			await _walk(Vector2(0, -1), 2.5)
		"gps":
			await w._test_mina640_setup()
			w.has_gps = true
			w.give("gps")
			w.player.global_position = w.level.center(27, 16) + Vector3(0, 0.2, 0)
			w.player.yaw = PI
			w.player.pitch = -0.05
			w.player.lamp.visible = true
			await _hold(0.5)
			w.toggle_map()
			await _hold(1.2)
			await _walk(Vector2(0, -1), 2.5, 0.05)
			w.gps_dev().force_near = true
			await _walk(Vector2(0, -1), 4.0, -0.05)
	print("CLIP listo: ", name)
