extends SceneTree
## 움직임 점검: 동작을 자동으로 시켜 옆(또는 뒤)에서 연속 장면을 찍고, 발 미끄러짐과 바닥 뚫림을 잰다.
## 실행: <console.exe> --path . --fixed-fps 60 -s res://tools/motion_check.gd -- --out=C:/경로/폴더 [--only=walk,run]

const CELL := Vector2i(260, 330)
const COLS := 8
## 이름: [[누를 입력, 프레임 수], ...], 찍기 시작할 프레임, 몇 프레임마다, 장 수, 보는 쪽
var CLIPS := {
	"idle": [[[[], 160]], 40, 8, 8, "side"],
	"walk": [[[["move_forward"], 200]], 90, 3, 16, "side"],
	"walk_back": [[[["move_forward"], 200]], 90, 3, 16, "back"],
	"run": [[[["move_forward", "run"], 200]], 90, 2, 16, "side"],
	"sprint": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 190]], 90, 2, 16, "side"],
	"sprint_back": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 190]], 90, 2, 16, "back"],
	"sprint_front": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 190]], 90, 2, 16, "front"],
	"sprint_stop": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 90], [[], 90]], 98, 3, 16, "side"],
	"sprint_turn": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 90], [["move_right", "run"], 90]], 98, 4, 16, "back"],
	"sprint_circle": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run", "cam_left:1"], 210]], 90, 3, 16, "back"],
	"sprint_up": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 130]], 30, 3, 24, "side", Vector3(-12, 0.05, -5)],
	"sprint_stairs": [[[["move_forward", "run"], 5], [["move_forward"], 5], [["move_forward", "run"], 130]], 30, 3, 24, "side", Vector3(7.5, 0.05, -5)],
	"walk_half": [[[["load_up"], 2], [[], 2], [["load_up"], 2], [["move_forward"], 200]], 96, 3, 16, "back"],
	"walk_heavy": [[[["load_up"], 2], [[], 2], [["load_up"], 2], [[], 2], [["load_up"], 2], [[], 2], [["load_up"], 2], [["move_forward"], 200]], 104, 3, 16, "back"],
	"run_back": [[[["move_forward", "run"], 200]], 90, 2, 16, "back"],
	"walk_front": [[[["move_forward"], 200]], 90, 3, 16, "front"],
	"run_front": [[[["move_forward", "run"], 200]], 90, 2, 16, "front"],
	"stairs": [[[["move_forward"], 260]], 20, 6, 16, "side", Vector3(7.5, 0.05, -8)],
	"stairs_low": [[[["move_forward"], 130]], 50, 4, 16, "side", Vector3(4, 0.05, -9)],
	"stairs_high": [[[["move_forward"], 170]], 50, 4, 24, "side", Vector3(11, 0.05, -9)],
	"stairs_run": [[[["move_forward", "run"], 110]], 35, 3, 16, "side", Vector3(7.5, 0.05, -8)],
	"stairs_down": [[[["move_back"], 170]], 45, 4, 24, "side", Vector3(7.5, 1.25, -13)],
	"stairs_down_run": [[[["move_back", "run"], 100]], 25, 3, 16, "side", Vector3(7.5, 1.25, -13.4)],
	"stairs_low_down": [[[["move_back"], 150]], 30, 3, 24, "side", Vector3(4, 0.65, -13.4)],
	"stairs_low_down_run": [[[["move_back", "run"], 100]], 20, 2, 24, "side", Vector3(4, 0.65, -13.4)],
	"stairs_low_diag": [[[["move_back", "move_left", "run"], 100]], 30, 2, 24, "side", Vector3(5.1, 0.65, -13.6)],
	# 경사 30도·15도·40도 (오르기는 아래에서, 내리기는 꼭대기에서 출발)
	"slope_up": [[[["move_forward", "run"], 130]], 30, 3, 24, "side", Vector3(-12, 0.05, -8)],
	"slope_down": [[[["move_back", "run"], 130]], 30, 3, 24, "side", Vector3(-12, 2.55, -16)],
	"slope_up_walk": [[[["move_forward"], 230]], 60, 4, 24, "side", Vector3(-12, 0.05, -9)],
	"slope_down_walk": [[[["move_back"], 230]], 60, 4, 24, "side", Vector3(-12, 2.55, -15)],
	"slope_steep_up": [[[["move_forward", "run"], 130]], 30, 3, 24, "side", Vector3(-8, 0.05, -8)],
	"slope_steep_down": [[[["move_back", "run"], 130]], 30, 3, 24, "side", Vector3(-8, 3.27, -15.5)],
	# 경사에 서 있기: 오르막 보기 / 내리막 보기 / 옆으로
	"stand_up": [[[["move_forward"], 20], [[], 100]], 30, 10, 8, "side", Vector3(-12, 1.0, -11.5)],
	"stand_down": [[[["move_back"], 35], [[], 100]], 45, 10, 8, "side", Vector3(-12, 2.0, -13.2)],
	"stand_side": [[[["move_right"], 35], [[], 100]], 45, 10, 8, "side", Vector3(-12.8, 1.3, -12)],
	"start": [[[[], 30], [["move_forward", "run"], 80]], 28, 3, 16, "side"],
	"stop": [[[["move_forward", "run"], 90], [[], 90]], 88, 3, 16, "side"],
	"reverse": [[[["move_forward", "run"], 90], [["move_back", "run"], 90]], 88, 4, 16, "world"],
	"turn": [[[["move_forward", "run"], 90], [["move_right", "run"], 90]], 88, 4, 16, "back"],
	# 걷다가 뒤로 돌기 / 좌우로 번갈아 / 서 있다가 뒤로 돌아 걷기
	"walk_turn": [[[["move_forward"], 60], [["move_back"], 60], [["move_forward"], 60]], 56, 4, 32, "world"],
	"walk_zigzag": [[[["move_left"], 22], [["move_right"], 22], [["move_left"], 22], [["move_right"], 60]], 18, 4, 24, "world"],
	"turn_start": [[[[], 30], [["move_back"], 60], [[], 60]], 28, 3, 32, "world"],
	# 시점을 계속 돌리며 걷기·달리기 (뒤의 숫자 = 스틱 세기, 1이면 초당 160도)
	"walk_circle": [[[["move_forward", "cam_right:0.65"], 220]], 90, 3, 24, "back"],
	"walk_circle_fast": [[[["move_forward", "cam_left:1"], 220]], 90, 3, 24, "back"],
	"run_circle": [[[["move_forward", "run", "cam_left:1"], 220]], 90, 3, 16, "back"],
	"heavy_run": [[[["load_up"], 2], [[], 2], [["load_up"], 2], [[], 2], [["load_up"], 2], [[], 2], [["load_up"], 2], [["move_forward", "run"], 100], [[], 70]], 80, 4, 24, "side"],
	"walk_stop": [[[["move_forward"], 60], [[], 60]], 56, 3, 16, "side"],
	# 끊어 누르기: 짧게 / 중간 / 불규칙 / 달리면서
	"tap": [_taps([[4, 8]], 20), 60, 7, 24, "side"],
	"tap_mid": [_taps([[10, 14]], 12), 60, 8, 24, "side"],
	"tap_mix": [_taps([[3, 5], [14, 6], [6, 22], [2, 10], [20, 3]], 4), 40, 11, 24, "side"],
	"tap_run": [_taps([[8, 10]], 14, ["move_forward", "run"]), 60, 7, 24, "side"],
	"jump": [[[["move_forward", "run"], 60], [["move_forward", "run", "jump"], 8], [["move_forward", "run"], 90]], 58, 4, 16, "side"],
	"drop": [[[[], 110]], 12, 4, 24, "side", Vector3(0, 0.05, 14), 2.0],
	"jump_idle": [[[[], 30], [["jump"], 8], [[], 90]], 29, 4, 16, "side"],
}

## [누르는 프레임, 떼는 프레임]을 번갈아 times번
static func _taps(beats: Array, times: int, keys := ["move_forward"]) -> Array:
	var out := []
	for i in times:
		for b in beats:
			out.append([keys, b[0]])
			out.append([[], b[1]])
	return out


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
	_puppet.use_keyframes = "--keys" in OS.get_cmdline_user_args() # 기본은 예전 방식(발 딛기 계산)을 점검한다. 넘겨주기와 걸음 녹화의 원본이다. 화면에 나오는 최종 걸음은 gait_check.gd
	var vp := SubViewport.new()
	vp.size = CELL
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.world_3d = root.find_world_3d()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.65
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zoom="): # 상체만 크게
			cam.size = float(a.trim_prefix("--zoom="))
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
	return [to * Vector3(x, 0, 0.045), to * Vector3(x, 0, -0.1), to * Vector3(x, 0, -0.165)]


func _clip(id: String, c: Array, vp: SubViewport, cam: Camera3D) -> void:
	_p._respawn()
	_p.facing_yaw = 0.0
	_p.backpack_load = 0.0
	root.get_camera_3d().get_parent().get_parent().get_parent()._yaw = 0.0
	if c.size() > 5:
		_p.global_position = c[5]
	for i in 40:
		await physics_frame
	if c.size() > 6: # 이 높이에서 떨어뜨린다
		_p.global_position.y += c[6]
	var steps: Array = c[0]
	var img := Image.create(CELL.x * COLS, CELL.y * ceili(c[3] / float(COLS)), false, Image.FORMAT_RGB8)
	var f := 0
	var shot := 0
	var prev := {}
	var slide := []
	var steps_seen := 0.0
	var lifts := [0, 0]
	var air := [0, 0]
	var air_max := 0
	var was := [true, true]
	var gap := 0.0
	var hip_y := INF # 골반 높이 (지난 프레임)
	var hip_v := 0.0
	var world_y := INF # 착지까지 포함해 화면에서 보이는 골반 높이
	var world_v := 0.0
	var jolt := 0.0
	var jolt_at := ""
	var sole_y := [INF, INF]
	var snap := 0.0
	var pack_lo := Vector3.ZERO # 배낭이 등에서 돌아간 각도 (x + = 등으로 파고듦, - = 뒤로 뜸)
	var pack_hi := Vector3.ZERO
	var pack_y := [9.0, -9.0]
	var head_x := [9.0, -9.0] # 머리가 좌우로 움직인 범위
	var pop := 0.0
	var twist := 0.0
	var cross := 0.0
	var wide := 0.0
	var knee := [0.0, 0.0] # 무릎이 엉덩이-발목 선에서 안쪽, 바깥쪽으로 벗어난 거리
	var bend := [-99.0, 99.0] # 디딘 발목이 접힌 각도 (+ 정강이가 발등 쪽으로)
	var look := [99.0, -99.0] # 얼굴이 향한 위아래 각도 (+ 위)
	var last_phase := _p.stride_phase
	var low := 9.0
	var floats := []
	var speeds := []
	var fixed_yaw := _p.facing_yaw
	for st in steps:
		for a in st[0]:
			var key_power: PackedStringArray = a.split(":")
			Input.action_press(key_power[0], float(key_power[1]) if key_power.size() > 1 else 1.0)
		for i in st[1]:
			await physics_frame
			await process_frame
			_puppet.apply_pose(1.0)
			var yaw: float = fixed_yaw if c[4] == "world" else _p.facing_yaw
			var ang: float = yaw + {"back": 0.0, "front": PI}.get(c[4], PI * 0.5)
			var pos := _p.global_position
			cam.position = Vector3(pos.x + sin(ang) * 1.3, pos.y + (0.66 if cam.size > 1.0 else 0.74), pos.z + cos(ang) * 1.3)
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
				for k in 3:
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
			for k in 2:
				var foot = _puppet._feet[k]
				lifts[k] += int(was[k] and not foot.planted and f >= c[1])
				was[k] = foot.planted
				air[k] = 0 if foot.planted or not _p.is_on_floor() else air[k] + 1
				air_max = maxi(air_max, air[k])
				if foot.planted and f >= c[1] and _p.is_on_floor(): # 다리가 짧아 디딜 자리에 못 닿은 거리
					var sk: Skeleton3D = _puppet.model.skeleton
					gap = maxf(gap, (sk.global_transform * sk.get_bone_global_pose(_puppet.LEGS[k][2]).origin).distance_to(_puppet._foot_pose(foot).origin))
			# 몸이 위아래로 튀는가 / 골반과 발이 얼마나 비틀렸나 / 왼발이 오른발을 넘어갔나
			var rig: Skeleton3D = _puppet.model.skeleton
			var hips := rig.global_transform * rig.get_bone_global_pose(CharacterModel.B.HIPS)
			var h: float = hips.origin.y # 화면에 보이는 높이. 충돌 원기둥은 경사 모서리에서 튀므로 기준으로 삼지 않는다
			var v: float = h - hip_y if hip_y < INF else 0.0
			if f >= c[1] and _p.is_on_floor():
				pop = maxf(pop, absf(v - hip_v))
				var at := []
				for foot in _puppet._feet:
					var fwd := hips.basis * Vector3.FORWARD
					twist = maxf(twist, absf(angle_difference(atan2(-fwd.x, -fwd.z), foot.yaw)))
					at.append(hips.affine_inverse() * foot.pos)
				cross = maxf(cross, at[0].x - at[1].x)
				wide = maxf(wide, at[1].x - at[0].x)
			if f >= c[1]:
				var face := (rig.global_transform * rig.get_bone_global_pose(CharacterModel.B.HEAD)).basis * Vector3.FORWARD
				look = [minf(look[0], rad_to_deg(asin(clampf(face.y, -1, 1)))), maxf(look[1], rad_to_deg(asin(clampf(face.y, -1, 1))))]
				for k in 2: # 경사 동작은 경사 위에서만
					if not _puppet._feet[k].planted or not _p.is_on_floor() or (id.begins_with("slope") and absf(_p.slope) < 0.3):
						continue
					var leg: Array = _puppet.LEGS[k]
					var foot_pose := rig.global_transform * rig.get_bone_global_pose(leg[2])
					var shin := foot_pose.basis.inverse() * ((rig.global_transform * rig.get_bone_global_pose(leg[1])).origin - foot_pose.origin)
					var deg := rad_to_deg(atan2(-shin.z, shin.y))
					bend = [maxf(bend[0], deg), minf(bend[1], deg)]
				var side_x := Basis(Vector3.UP, _p.facing_yaw).x
				for k in 2:
					var j := []
					for b in _puppet.LEGS[k]:
						j.append((rig.global_transform * rig.get_bone_global_pose(b)).origin)
					var off := (j[1] as Vector3 - Geometry3D.get_closest_point_to_segment(j[1], j[0], j[2])).dot(side_x) * (-1.0 if k == 0 else 1.0)
					knee = [minf(knee[0], off), maxf(knee[1], off)]
			var wv: float = hips.origin.y - world_y if world_y < INF else 0.0
			if f >= c[1]:
				if absf(wv - world_v) > jolt:
					jolt = absf(wv - world_v)
					jolt_at = "%d프레임 %s, 높이 %.2fm, 직전 착지 %.1fm/s" % [f, _p.state, _p.global_position.y, _p.last_impact_speed]
			world_y = hips.origin.y
			world_v = wv
			if f >= c[1]:
				var hx: float = (_p.global_transform.affine_inverse() * rig.global_transform * rig.get_bone_global_pose(CharacterModel.B.HEAD).origin).rotated(Vector3.UP, -_p.facing_yaw).x
				var pr: Vector3 = _puppet.model.pack_pivot.rotation
				pack_lo = pack_lo.min(pr)
				pack_hi = pack_hi.max(pr)
				pack_y = [minf(pack_y[0], _puppet.model.pack_pivot.position.y), maxf(pack_y[1], _puppet.model.pack_pivot.position.y)]
				head_x = [minf(head_x[0], hx), maxf(head_x[1], hx)]
			for k in 2: # 발이 한 프레임에 위아래로 순간이동하는 거리 (몸이 움직인 만큼은 뺀다)
				var fy: float = _puppet._feet[k].pos.y
				if f >= c[1] and sole_y[k] < INF:
					snap = maxf(snap, absf(fy - sole_y[k]) - absf(_p.velocity.y) / 60.0)
				sole_y[k] = fy
			hip_y = h
			hip_v = v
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
			Input.action_release(a.get_slice(":", 0))
	img.save_png(_out.path_join(id + ".png"))
	var avg := func(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0.0) / maxf(a.size(), 1)
	var n: float = (f - c[1]) / 60.0
	print("%s | 속도 %.2f m/s | 초당 걸음 %.1f | 디딘 발 속도 평균 %.2f (최소 %.2f 최대 %.2f) m/s | 디딘 발 높이 %.1f~%.1fcm | 뗀 횟수 왼%d 오%d, 가장 오래 든 시간 %.2f초, 못 닿음 %.1fcm | 몸 튐 %.1fcm, 비틀림 %.0f도, 다리 꼬임 %.1fcm, 벌어짐 %.1fcm, 무릎 안 %.1f 밖 %.1fcm | 발목 %.0f~%.0f도, 얼굴 %.0f~%.0f도 | 화면 몸 튐 %.1fcm (%s), 발 순간이동 %.1fcm, 머리 좌우 %.1fcm | 배낭 파고듦 %.0f도, 뜸 %.0f도, 좌우 %.0f도, 위아래 %.1fcm" % [id, avg.call(speeds), steps_seen / n, avg.call(slide), slide.min() if slide else 0.0, slide.max() if slide else 0.0, low * 100.0, (floats.max() if floats else 0.0) * 100.0, lifts[0], lifts[1], air_max / 60.0, gap * 100.0, pop * 100.0, rad_to_deg(twist), cross * 100.0, wide * 100.0, -knee[0] * 100.0, knee[1] * 100.0, bend[1], bend[0], look[0], look[1], jolt * 100.0, jolt_at, snap * 100.0, (head_x[1] - head_x[0]) * 100.0, rad_to_deg(pack_hi.x), rad_to_deg(-pack_lo.x), rad_to_deg(maxf(pack_hi.z, -pack_lo.z)), (pack_y[1] - pack_y[0]) * 100.0])
