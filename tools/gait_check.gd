extends SceneTree
## 화면에 나오는 최종 걸음(키프레임 + 예전 방식 넘겨주기)을 점검한다.
## 동작마다 땅에 닿은 신발 바닥이 미끄러진 빠르기와, 예전 방식에 넘겨준 정도를 적는다.
##   <console.exe> --path . --fixed-fps 60 -s res://tools/gait_check.gd -- [--old] [--only=walk,flick_walk] [--out=C:/폴더]
## --old: 모두 예전 방식으로 (비교용). --out: 동작마다 옆에서 본 장면을 2틱마다 png로
## (예전 방식 자체의 자세한 점검은 motion_check.gd)

const OPEN := Vector3(30, 0.05, 50) # 빈 평지 (-Z로 40m 넘게 비어 있다)
const FRAMES := 200
## 이름: [시작 위치, [[틱, 입력, 세기 (0 = 뗌)], ...]]. 입력 "flick" = 화면을 한 번에 90도 돌림
const MOVES := {
	"walk": [OPEN, [[0, "move_forward", 1.0]]],
	"run": [OPEN, [[0, "move_forward", 1.0], [5, "run", 1.0]]],
	"sprint": [OPEN, [[0, "move_forward", 1.0], [10, "run", 1.0], [15, "run", 0.0], [20, "run", 1.0]]],
	"circle_walk": [OPEN, [[0, "move_forward", 1.0], [0, "cam_right", 0.6]]],
	"circle_run": [OPEN, [[0, "move_forward", 1.0], [5, "run", 1.0], [0, "cam_right", 0.6]]],
	"flick_walk": [OPEN, [[0, "move_forward", 1.0], [100, "flick", 1.0]]],
	"flick_run": [OPEN, [[0, "move_forward", 1.0], [5, "run", 1.0], [100, "flick", 1.0]]],
	"startstop": [OPEN, [[10, "move_forward", 1.0], [90, "move_forward", 0.0]]],
	"jump": [OPEN, [[0, "move_forward", 1.0], [5, "run", 1.0], [70, "jump", 1.0], [76, "jump", 0.0], [150, "move_forward", 0.0]]],
	"brake": [OPEN, [[0, "move_forward", 1.0], [5, "run", 1.0], [70, "move_forward", 0.0], [70, "move_back", 1.0], [150, "move_back", 0.0]]],
	"stairs_up": [Vector3(7.5, 0.05, -8), [[0, "move_forward", 1.0]]],
	"stairs_down": [Vector3(7.5, 1.25, -13), [[0, "move_back", 1.0]]],
	"slope_up": [Vector3(-12, 0.05, -9), [[0, "move_forward", 1.0]]],
	"slope_down": [Vector3(-12, 2.55, -15), [[0, "move_back", 1.0]]],
}
const KEYS := ["move_forward", "move_back", "run", "jump", "cam_right"]


## 마지막에 도는 뼈 수정자: 그 프레임에 실제로 그려지는 발 위치를 적어 둔다
## (수정자가 바꾼 자세는 그 프레임에만 쓰이므로, 나중에 뼈를 읽으면 애니메이션 자세가 나온다)
class Probe extends SkeletonModifier3D:
	var feet := [Transform3D(), Transform3D()]

	func _process_modification() -> void:
		var sk := get_skeleton()
		feet[0] = sk.global_transform * sk.get_bone_global_pose(CharacterModel.B.FOOT_L)
		feet[1] = sk.global_transform * sk.get_bone_global_pose(CharacterModel.B.FOOT_R)


var _p: Player
var _puppet
var _probe: Probe


func _initialize() -> void:
	_run()


func _run() -> void:
	physics_interpolation = false
	var old := false
	var only := []
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a == "--old":
			old = true
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_p = main.find_children("*", "Player", true, false)[0]
	_puppet = _p.find_children("*", "Node3D", true, false).filter(func(n): return n.get("model") is CharacterModel)[0]
	_puppet.use_keyframes = not old
	_probe = Probe.new()
	_puppet.model.skeleton.add_child(_probe)
	var cam: Camera3D = null
	var vp: SubViewport = null
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		vp = SubViewport.new()
		vp.size = Vector2i(400, 400)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		vp.world_3d = root.find_world_3d()
		cam = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 1.6
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		vp.add_child(cam)
		cam.current = true
	print("걸음 점검: ", "예전 방식" if old else "키프레임")
	for id in MOVES:
		if only.is_empty() or id in only:
			await _move(id, cam, vp, out)
	quit()


func _move(id: String, cam: Camera3D, vp: SubViewport, out: String) -> void:
	var rig: Node = root.get_camera_3d().get_parent().get_parent().get_parent() # 카메라 받침 (_yaw)
	_p._respawn()
	_p.facing_yaw = 0.0
	_p.backpack_load = 0.0
	rig._yaw = 0.0
	_p.global_position = MOVES[id][0]
	for i in 40:
		await physics_frame
	var slip := 0.0
	var count := 0
	var slip_max := 0.0
	var handed := 0.0
	var handed_max := 0.0
	var prev := {}
	for i in FRAMES:
		for e in MOVES[id][1]:
			if e[0] != i:
				continue
			if e[1] == "flick":
				rig._yaw += PI * 0.5
			elif e[2] > 0.0:
				Input.action_press(e[1], e[2])
			else:
				Input.action_release(e[1])
		await physics_frame
		await process_frame
		if cam:
			var ang: float = _p.facing_yaw - PI * 0.5
			var pos := _p.global_position
			cam.look_at_from_position(pos + Vector3(sin(ang) * 2.5, 0.6, cos(ang) * 2.5), pos + Vector3(0, 0.6, 0))
		await RenderingServer.frame_post_draw
		# 땅(1cm 안)에 닿은 신발 바닥 점이 다음 틱에도 닿아 있으면, 그동안 수평으로 움직인 빠르기
		var cur := {}
		for k in 2:
			var g: Transform3D = _probe.feet[k]
			for z in 5:
				var q := g * Vector3(0, -0.18, lerpf(-0.178, 0.04, z / 4.0))
				if _p.is_on_floor() and absf(q.y - _floor_y(q)) < 0.01:
					cur[k * 10 + z] = q
		for key in cur:
			if prev.has(key):
				var v := Vector2(cur[key].x - prev[key].x, cur[key].z - prev[key].z).length() * 60.0
				slip += v
				count += 1
				slip_max = maxf(slip_max, v)
		prev = cur
		if _puppet.use_keyframes:
			handed += _puppet._proc_w
			handed_max = maxf(handed_max, _puppet._proc_w)
		if vp and i % 2 == 0:
			vp.get_texture().get_image().save_png("%s/%s_%03d.png" % [out, id, i / 2])
	for k in KEYS:
		Input.action_release(k)
	print("%-12s | 미끄러짐 평균 %.2f 최대 %.1f m/s | 예전 방식에 넘김 평균 %3.0f%% 최대 %3.0f%%" % [id, slip / maxi(count, 1), slip_max, handed / FRAMES * 100.0, handed_max * 100.0])


func _floor_y(q: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(q + Vector3.UP * 0.3, q - Vector3.UP * 0.5)
	ray.exclude = [_p.get_rid()]
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else -INF
