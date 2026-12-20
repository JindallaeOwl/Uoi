extends SceneTree
## 움직임 점검: 동작을 자동으로 시켜 옆(또는 뒤)에서 연속 장면을 찍고, 발 미끄러짐과 바닥 뚫림을 잰다.
## 실행: <console.exe> --path . --fixed-fps 60 -s res://tools/motion_check.gd -- --out=C:/경로/폴더 [--only=walk,run]

const CELL := Vector2i(260, 330)
const COLS := 8
## 이름: [[누를 입력, 프레임 수], ...], 찍기 시작할 프레임, 몇 프레임마다, 장 수, 보는 쪽
const CLIPS := {
	"idle": [[[[], 160]], 40, 8, 8, "side"],
	"walk": [[[["move_forward"], 200]], 90, 3, 16, "side"],
	"walk_back": [[[["move_forward"], 200]], 90, 3, 16, "back"],
	"run": [[[["move_forward", "run"], 200]], 90, 2, 16, "side"],
	"run_back": [[[["move_forward", "run"], 200]], 90, 2, 16, "back"],
	"walk_front": [[[["move_forward"], 200]], 90, 3, 16, "front"],
	"run_front": [[[["move_forward", "run"], 200]], 90, 2, 16, "front"],
	"stairs": [[[["move_forward"], 260]], 20, 6, 16, "side", Vector3(7.5, 0.05, -8)],
	"start": [[[[], 30], [["move_forward", "run"], 80]], 28, 3, 16, "side"],
	"stop": [[[["move_forward", "run"], 90], [[], 90]], 88, 3, 16, "side"],
	"reverse": [[[["move_forward", "run"], 90], [["move_back", "run"], 90]], 88, 4, 16, "world"],
	"turn": [[[["move_forward", "run"], 90], [["move_right", "run"], 90]], 88, 4, 16, "back"],
	"jump": [[[["move_forward", "run"], 60], [["move_forward", "run", "jump"], 8], [["move_forward", "run"], 90]], 58, 4, 16, "side"],
	"jump_idle": [[[[], 30], [["jump"], 8], [[], 90]], 29, 4, 16, "side"],
}

var _out := "user://"
var _p: Player
var _puppet: Node3D


func _initialize() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	_run(only)


func _run(only: Array) -> void:
	physics_interpolation = false # 찍는 순간의 자세를 그대로 보려고
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_p = main.find_children("*", "Player", true, false)[0]
	_puppet = _p.find_children("*", "Node3D", true, false).filter(func(n): return n.get("model") is CharacterModel)[0]
	var vp := SubViewport.new()
	vp.size = CELL
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.world_3d = root.find_world_3d()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.65
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(cam)
	cam.current = true
	for i in 30:
		await physics_frame
	for id in CLIPS:
		if only.is_empty() or id in only:
			await _clip(id, CLIPS[id], vp, cam)
	quit()


## 신발 바닥의 [뒤꿈치, 앞코] 위치
func _sole(side: String) -> Array:
	var sk: Skeleton3D = _puppet.model.skeleton
	var b := sk.find_bone("foot." + side)
	var x := -0.0615 if side == "L" else 0.0615
	var to := sk.global_transform * sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()
	return [to * Vector3(x, 0, 0.045), to * Vector3(x, 0, -0.1)]


func _clip(id: String, c: Array, vp: SubViewport, cam: Camera3D) -> void:
	_p._respawn()
	_p.facing_yaw = 0.0
	if c.size() > 5:
		_p.global_position = c[5]
	for i in 40:
		await physics_frame
	var steps: Array = c[0]
	var img := Image.create(CELL.x * COLS, CELL.y * ceili(c[3] / float(COLS)), false, Image.FORMAT_RGB8)
	var f := 0
	var shot := 0
	var prev := {}
	var slide := []
	var steps_seen := 0.0
	var last_phase := _p.stride_phase
	var low := 9.0
	var floats := []
	var speeds := []
	var fixed_yaw := _p.facing_yaw
	for st in steps:
		for a in st[0]:
			Input.action_press(a)
		for i in st[1]:
			await physics_frame
			await process_frame
			_puppet.apply_pose(1.0)
			var yaw: float = fixed_yaw if c[4] == "world" else _p.facing_yaw
			var ang: float = yaw + {"back": 0.0, "front": PI}.get(c[4], PI * 0.5)
			var pos := _p.global_position
			cam.position = Vector3(pos.x + sin(ang) * 1.3, pos.y + 0.66, pos.z + cos(ang) * 1.3)
			cam.rotation = Vector3(0, ang, 0)
			# 디딘 발이 땅 위를 얼마나 미끄러지는가 (공중에 뜬 발은 빼고 잰다)
			var floor_y := pos.y
			var best := 9.0
			var key := ""
			var pts := {}
			for side in ["L", "R"]:
				if not _puppet._feet[0 if side == "L" else 1].planted:
					continue
				var s := _sole(side)
				for k in 2:
					pts[side + str(k)] = s[k]
					if s[k].y - floor_y < best:
						best = s[k].y - floor_y
						key = side + str(k)
			if f >= c[1] and _p.is_on_floor() and key != "":
				low = minf(low, best)
				floats.append(best)
				speeds.append(_p.ground_speed)
				if prev.has(key) and _p.ground_speed > 0.1:
					# 몸이 나아가는 방향 속도. +면 앞으로 끌리고 -면 뒤로 헛돈다. 앞으로 내딛는 발(몸보다 빠른 발)은 뺀다
					var d: Vector3 = (pts[key] - prev[key]) * 60.0
					var v := d.dot(Vector3(-sin(_p.facing_yaw), 0, -cos(_p.facing_yaw)))
					slide.append(v)
			prev = pts
			if f >= c[1] and absf(_p.stride_phase - last_phase) < 1.0:
				steps_seen += (_p.stride_phase - last_phase) / PI
			last_phase = _p.stride_phase
			if f >= c[1] and (f - c[1]) % int(c[2]) == 0 and shot < c[3]:
				RenderingServer.force_draw(false) # 창을 숨기고 실행해도 그려지게
				var s := vp.get_texture().get_image()
				s.convert(Image.FORMAT_RGB8)
				img.blit_rect(s, Rect2i(Vector2i.ZERO, CELL), Vector2i(shot % COLS * CELL.x, shot / COLS * CELL.y))
				shot += 1
			f += 1
		for a in st[0]:
			Input.action_release(a)
	img.save_png(_out.path_join(id + ".png"))
	var avg := func(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0.0) / maxf(a.size(), 1)
	var n: float = (f - c[1]) / 60.0
	print("%s | 속도 %.2f m/s | 초당 걸음 %.1f | 디딘 발 속도 평균 %.2f (최소 %.2f 최대 %.2f) m/s | 디딘 발 높이 %.1f~%.1fcm" % [id, avg.call(speeds), steps_seen / n, avg.call(slide), slide.min() if slide else 0.0, slide.max() if slide else 0.0, low * 100.0, (floats.max() if floats else 0.0) * 100.0])
