extends SceneTree
## 예전(절차적) 걸음을 곧은 평지에서 녹화해 키프레임 애니메이션으로 굽는다 → scenes/player/gait/
## 키프레임 걸음(퍼펫의 use_keyframes)이 이 애니메이션을 재생한다. 예전 걸음 값을 바꾸면 다시 돌린다.
##   <console.exe> --headless --path . --fixed-fps 60 -s res://tools/bake_gait.gd
## (--fixed-fps 60: 화면 한 프레임에 물리 한 틱씩 돌아야 녹화 간격이 고르다)

const KEYS := 64 # 한 주기에 찍는 키 수
const WARM := 150 # 걷기 시작하고 걸음이 자리 잡을 때까지 기다리는 틱
const START := Vector3(30, 0.05, 50) # 곧게 달릴 평지 (-Z로 40m 넘게 비어 있다)
const BREATH := 2.2 # 서 있을 때 숨 빠르기 (puppet.gd의 _update_upper와 같게)
const B := CharacterModel.B
const ROT_BONES := [B.HIPS, B.THIGH_L, B.SHIN_L, B.FOOT_L, B.THIGH_R, B.SHIN_R, B.FOOT_R,
	B.SPINE, B.CHEST, B.HEAD, B.UARM_L, B.UARM_R, B.FARM_L, B.FARM_R]
const POS_BONES := [B.HIPS, B.UARM_L, B.UARM_R]

var _p: Player
var _puppet # puppet.gd (예전 걸음 값과 상태를 읽는다)
var _model: CharacterModel
var _sk: Skeleton3D
var _ok := true


func _initialize() -> void:
	_run()


func _run() -> void:
	physics_interpolation = false # 물리 틱의 자세를 그대로 녹화한다
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_p = main.find_children("*", "Player", true, false)[0]
	_puppet = _p.find_children("*", "Node3D", true, false).filter(func(n): return n.get("model") is CharacterModel)[0]
	_puppet.use_keyframes = false
	_puppet.idle_gestures = false # 서 있기 몸짓은 재생할 때 덧입힌다
	_model = _puppet.model
	_sk = _model.skeleton
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Gait.DIR))
	_save("idle", await _record_idle())
	for m in Gait.MOVES:
		_save(m[0], await _record_walk(_speed_of(m[1]), m[2]))
	print("BAKE ", "OK" if _ok else "경고 있음 (위를 보세요)")
	quit(0 if _ok else 1)


func _reset() -> void:
	_p._respawn()
	_p.facing_yaw = 0.0
	_p.backpack_load = 0.0
	root.get_camera_3d().get_parent().get_parent().get_parent()._yaw = 0.0
	_p.global_position = START


## 서서 숨 한 번
func _record_idle() -> Animation:
	_reset()
	for i in 120:
		await process_frame
	var samples := []
	var start: float = _puppet._time
	while _puppet._time - start < 2.2 * TAU / BREATH:
		await process_frame
		samples.append([_puppet._time * BREATH / TAU, _sample()])
	var period := TAU / BREATH
	var a := _bake(_resample(samples, 48), period)
	print("BAKE idle %.2f초, 녹화 %d틱" % [period, samples.size()])
	return a


## "slow" = 느린 걸음, "walk 0.5" = 느린 걸음과 걷기의 가운데, "run 0.25" = 걷기에서 달리기로 1/4, "sprint 0.5" = 달리기와 전력질주의 가운데
func _speed_of(how: String) -> float:
	var w: float = _puppet.gait_slow_speed
	var parts := how.split(" ")
	var t := float(parts[1]) if parts.size() > 1 else 1.0
	match parts[0]:
		"slow": return w
		"walk": return lerpf(w, _p.walk_speed, t)
		"run": return lerpf(_p.walk_speed, _p.run_speed, t)
		"sprint": return lerpf(_p.run_speed, _p.sprint_speed, t)
	return w


## 곧게 나아가는 한 주기 (박자 0 = 왼발이 닿음). gear: 0 걷기, 1 달리기, 2 전력질주 (달리기 키를 톡 누르고 다시 꾹)
func _record_walk(speed: float, gear := 0) -> Animation:
	_reset()
	var keep := _p.walk_speed
	if gear == 0:
		_p.walk_speed = speed # 걷기는 그 빠르기를 "다 걷는" 빠르기로 (짐이 무거워 느려졌을 때와 같은 모습)
	else:
		_p.speed_limit = speed # 달리기 사이 빠르기는 달리기 값을 그대로 두고 최고 속력만 묶는다 (가속하며 지나갈 때와 같은 모습)
	for i in 30:
		await process_frame
	Input.action_press("move_forward")
	for i in 20:
		await process_frame
	if gear == 2:
		Input.action_press("run")
		for i in 5:
			await process_frame
		Input.action_release("run")
		for i in 5:
			await process_frame
	if gear > 0:
		Input.action_press("run")
	for i in WARM:
		await process_frame
	var samples := []
	var turns := 0.0
	var last := -1.0
	var lo := INF
	var hi := -INF
	var start := _p.global_position
	while samples.is_empty() or samples[-1][0] - samples[0][0] < 2.2:
		await process_frame
		var ph := _p.stride_phase / TAU
		if ph < last - 0.5:
			turns += 1.0
		last = ph
		samples.append([turns + ph, _sample()])
		lo = minf(lo, _p.ground_speed)
		hi = maxf(hi, _p.ground_speed)
		if _p.stair != 0.0 or absf(_p.slope) > 0.01 or absf(_puppet._yaw_rate) > 0.05:
			_warn("걷는 길이 평지가 아니거나 돌았음 (z %.1f)" % _p.global_position.z)
	Input.action_release("move_forward")
	Input.action_release("run")
	if hi - lo > 0.03 or absf(hi - speed) > 0.03:
		_warn("빠르기가 고르지 않음: %.3f ~ %.3f (목표 %.2f)" % [lo, hi, speed])
	var cycle := 2.0 * _p.step_length()
	var a := _bake(_resample(samples, KEYS), 1.0)
	a.set_meta("cycle", cycle)
	a.set_meta("speed", speed)
	a.set_meta("duty", _puppet._duty())
	print("BAKE %d %.2fm/s: 한 주기 %.3fm, 초당 %.2f걸음, 디딤 %.2f, 녹화 %d틱, z %.1f → %.1f" % [gear, speed, cycle, 2.0 * speed / cycle, a.get_meta("duty"), samples.size(), start.z, _p.global_position.z])
	_p.walk_speed = keep
	_p.speed_limit = INF
	for i in 60:
		await process_frame
	return a


func _warn(msg: String) -> void:
	if _ok:
		push_warning(msg)
	_ok = false


## 지금 그려진 자세 (예전 방식은 물리 틱에서 계산하고 apply_pose로 그린다)
func _sample() -> Dictionary:
	_puppet.apply_pose(1.0)
	var s := {"rot": [], "pos": [], "pack_rot": _model.pack_pivot.rotation, "pack_pos": _model.pack_pivot.position}
	for b in ROT_BONES:
		s.rot.append(_sk.get_bone_pose_rotation(b))
	for b in POS_BONES:
		s.pos.append(_sk.get_bone_pose_position(b))
	return s


## [주기 수, 자세] 목록에서 둘째 주기를 n칸으로 고르게 다시 뽑는다
func _resample(samples: Array, n: int) -> Array:
	var base := ceilf(samples[0][0])
	var out := []
	var i := 0
	for k in n:
		var t := base + float(k) / n
		while samples[i + 1][0] < t:
			i += 1
		var a: Dictionary = samples[i][1]
		var b: Dictionary = samples[i + 1][1]
		var f := inverse_lerp(samples[i][0], samples[i + 1][0], t)
		var s := {"rot": [], "pos": [], "pack_rot": a.pack_rot.lerp(b.pack_rot, f), "pack_pos": a.pack_pos.lerp(b.pack_pos, f)}
		for j in a.rot.size():
			s.rot.append((a.rot[j] as Quaternion).slerp(b.rot[j], f))
		for j in a.pos.size():
			s.pos.append((a.pos[j] as Vector3).lerp(b.pos[j], f))
		out.append(s)
	return out


func _bake(keys: Array, length: float) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var path := String(_model.get_path_to(_sk))
	var pack := String(_model.get_path_to(_model.pack_pivot))
	var n := keys.size()
	for j in ROT_BONES.size():
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath(path + ":" + _sk.get_bone_name(ROT_BONES[j])))
		for k in n:
			a.rotation_track_insert_key(t, length * k / n, keys[k].rot[j])
	for j in POS_BONES.size():
		var t := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(t, NodePath(path + ":" + _sk.get_bone_name(POS_BONES[j])))
		for k in n:
			a.position_track_insert_key(t, length * k / n, keys[k].pos[j])
	for v in [["rotation", "pack_rot"], ["position", "pack_pos"]]:
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath(pack + ":" + v[0]))
		a.value_track_set_update_mode(t, Animation.UPDATE_CONTINUOUS)
		for k in n:
			a.track_insert_key(t, length * k / n, keys[k][v[1]])
	return a


func _save(name: String, a: Animation) -> void:
	var err := ResourceSaver.save(a, Gait.DIR + name + ".tres")
	if err != OK:
		_warn("저장 실패 %s: %d" % [name, err])
