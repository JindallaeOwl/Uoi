class_name Gait
extends RefCounted
## 걷기·서기 동작을 키프레임 곡선으로 적고 Godot 애니메이션으로 굽는다. 재생은 AnimationTree가 한다 (puppet.gd).
##
## - 다리는 한 주기 동안의 엉덩이·무릎·발목 각도 곡선으로 정한다. 사람 보행 분석 자료가 출발점이다.
## - 발바닥이 바닥(높이 0)에 닿도록 골반 높이를 맞춰 굽는다. 골반이 오르내리는 것은 여기서 저절로 나온다.
## - 굽는 김에 박자마다 "땅에 닿은 점이 뒤로 가는 빠르기"를 표(rate)로 남긴다.
##   재생할 때 이 표로 재생 빠르기를 맞추면 디딘 발이 미끄러지지 않는다 (puppet.gd의 _drive_gait).
##
## 각도(도): 엉덩이 + 앞으로, 무릎 + 굽힘, 발목 + 발등 쪽으로. 박자 0 = 왼발 뒤꿈치가 닿음, 오른발은 반 박자 뒤.
## 몸통·팔은 puppet.gd와 같은 규칙: 팔 x + = 앞으로, 몸통·머리 x - = 앞으로 숙임.

const ANKLE_H := 0.18 # puppet.gd와 같은 값
const SOLE_TIP := 0.178
const SOLE_HEEL := 0.04
const HIP_H := 0.62
const KEYS := 48 # 걷기 한 주기에 찍는 키 수
const RATE_STEPS := 64

const LEGS := [
	[CharacterModel.B.THIGH_L, CharacterModel.B.SHIN_L, CharacterModel.B.FOOT_L],
	[CharacterModel.B.THIGH_R, CharacterModel.B.SHIN_R, CharacterModel.B.FOOT_R],
]
const UPPER := {
	"spine": CharacterModel.B.SPINE, "chest": CharacterModel.B.CHEST, "head": CharacterModel.B.HEAD,
	"armL": CharacterModel.B.UARM_L, "armR": CharacterModel.B.UARM_R,
	"elbowL": CharacterModel.B.FARM_L, "elbowR": CharacterModel.B.FARM_R,
}

# 걷기: [박자, 각도]
const WALK_HIP := [Vector2(0.0, 30), Vector2(0.1, 27), Vector2(0.3, 10), Vector2(0.5, -8), Vector2(0.56, -10), Vector2(0.63, -4), Vector2(0.75, 15), Vector2(0.87, 32), Vector2(1.0, 30)]
const WALK_KNEE := [Vector2(0.0, 4), Vector2(0.12, 17), Vector2(0.3, 6), Vector2(0.42, 4), Vector2(0.5, 9), Vector2(0.62, 38), Vector2(0.72, 60), Vector2(0.82, 48), Vector2(0.92, 15), Vector2(1.0, 4)]
const WALK_ANKLE := [Vector2(0.0, 0), Vector2(0.07, -6), Vector2(0.2, 3), Vector2(0.4, 9), Vector2(0.48, 10), Vector2(0.55, 0), Vector2(0.62, -17), Vector2(0.7, -8), Vector2(0.8, 0), Vector2(0.9, 1), Vector2(1.0, 0)]

const BREATH_RATE := 2.2 # 서 있을 때 숨 (라디안/초)


## 한 순간의 자세 (골격 공간. 바닥 = 높이 0, 앞 = -Z)
class Pose:
	var hips := Transform3D(Basis.IDENTITY, Vector3(0, HIP_H, 0))
	var ankle := [Vector3.ZERO, Vector3.ZERO]
	var foot := [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var upper := {} # 관절 이름 → 도 (Vector3)
	var shoulders := 0.0 # 어깨가 오르내린 높이 (m)


## 키프레임 곡선을 되풀이되는 한 주기로 읽는다 (끝과 처음이 매끄럽게 이어진다)
static func loop_curve(keys: Array, x: float) -> float:
	x = fposmod(x, 1.0)
	var n := keys.size()
	var i := 0
	while i < n - 2 and x > keys[i + 1].x:
		i += 1
	var a: Vector2 = keys[i]
	var b: Vector2 = keys[i + 1]
	var pre: Vector2 = keys[i - 1] if i > 0 else keys[n - 2] - Vector2(1, 0)
	var post: Vector2 = keys[i + 2] if i + 2 < n else keys[1] + Vector2(1, 0)
	return cubic_interpolate_in_time(a.y, b.y, pre.y, post.y, (x - a.x) / (b.x - a.x), b.x - a.x, pre.x - a.x, post.x - a.x)


## 발이 닿을 때의 충격 모양 (한 걸음 = 1). 닿고 나서 솟았다가 천천히 돌아온다 (puppet.gd의 _jolt와 같다)
static func jolt(step: float) -> float:
	var x := fposmod(step, 1.0)
	return (smoothstep(0.0, 0.35, x) if x < 0.35 else 1.0 - smoothstep(0.35, 1.0, x)) - 0.5


## 박자 x가 c 둘레 w 안에 있으면 1에 가깝다 (주기를 넘어 이어진다)
static func _near(x: float, c: float, w: float) -> float:
	var d := absf(fposmod(x - c + 0.5, 1.0) - 0.5)
	return 1.0 - smoothstep(0.0, w, d)


## 엉덩이·무릎·발목 각도로 발목 위치와 발 기울기(+ 뒤꿈치 들림)를 구한다
static func _leg(sk: Skeleton3D, i: int, hips: Transform3D, hip_deg: float, knee_deg: float, ankle_deg: float) -> Array:
	var l1 := sk.get_bone_rest(LEGS[i][1]).origin.length()
	var l2 := sk.get_bone_rest(LEGS[i][2]).origin.length()
	var hj := hips * sk.get_bone_rest(LEGS[i][0]).origin
	var th := deg_to_rad(hip_deg)
	var sh := th - deg_to_rad(knee_deg) # 정강이가 앞으로 기운 각도
	var ankle := hj + Vector3.FORWARD * (sin(th) * l1 + sin(sh) * l2) + Vector3.DOWN * (cos(th) * l1 + cos(sh) * l2)
	return [ankle, -sh - deg_to_rad(ankle_deg)]


## 신발 바닥에서 가장 낮은 점의 높이
static func sole_low(ankle: Vector3, pitch: float) -> float:
	var r := Basis(Vector3.RIGHT, -pitch)
	return minf((ankle + r * Vector3(0, -ANKLE_H, -SOLE_TIP)).y, (ankle + r * Vector3(0, -ANKLE_H, SOLE_HEEL)).y)


## 두 발 중 낮은 쪽이 바닥에 닿게 골반째 내린다
static func _ground(p: Pose, pitches: Array) -> void:
	var low := minf(sole_low(p.ankle[0], pitches[0]), sole_low(p.ankle[1], pitches[1]))
	p.hips.origin.y -= low
	for i in 2:
		p.ankle[i].y -= low


## s: 묵직함 설정 (puppet.gd가 넘긴다). 빠진 값은 기본값
static func walk_pose(sk: Skeleton3D, ph: float, s := {}) -> Pose:
	var crouch: float = s.get("crouch_deg", 12.0)
	var stride: float = s.get("stride", 1.25)
	var strike: float = s.get("strike_deg", 16.0)
	var lean: float = s.get("lean_deg", 6.0)
	var sway: float = s.get("sway", 0.012)
	var roll: float = s.get("roll_deg", 2.5)
	var hip_roll: float = s.get("hip_roll_deg", 1.5)
	var twist: float = s.get("twist_deg", 12.0)
	var arm: float = s.get("arm_deg", 22.0)
	var bow: float = s.get("bow_deg", 4.0)
	var bounce: float = s.get("shoulder_bounce", 0.009)
	var t := TAU * ph
	var p := Pose.new()
	# 골반: 앞으로 나간 다리 쪽이 앞으로 돌고, 디딘 다리 위로 실리며, 든 다리 쪽이 조금 처진다
	var rot := Quaternion.from_euler(Vector3(deg_to_rad(-2.0), deg_to_rad(-5.0 * cos(t)), deg_to_rad(-hip_roll * sin(t))))
	p.hips = Transform3D(Basis(rot), Vector3(-sway * sin(t), HIP_H, 0))
	var pitches := [0.0, 0.0]
	for i in 2:
		var x := ph + 0.5 * i
		# 무릎을 더 굽혀 낮게 걷는다 (허벅지를 그 절반만큼 들고 발목을 그만큼 접어 발 자리는 그대로).
		# 디딜 때는 발끝을 덜 들어 발바닥으로 묵직하게 딛는다
		# 보폭: 엉덩이가 앞뒤로 흔드는 폭을 늘린다 (가운데 10도 기준)
		var hip := 10.0 + (loop_curve(WALK_HIP, x) - 10.0) * stride + crouch * 0.5
		var knee := loop_curve(WALK_KNEE, x) + crouch
		var ankle := loop_curve(WALK_ANKLE, x) + crouch * 0.5 - strike * _near(x, 0.0, 0.18)
		var r := _leg(sk, i, p.hips, hip, knee, ankle)
		p.ankle[i] = r[0]
		pitches[i] = r[1]
		p.foot[i] = Quaternion(Vector3.RIGHT, -r[1])
	_ground(p, pitches)
	# 상체: 숙이고, 디딘 발 쪽으로 기울며, 골반과 거꾸로 돌아 어깨는 앞을 본다.
	# 발이 닿을 때마다 허리 → 가슴 → 고개 순으로 조금씩 늦게 끄덕이고 어깨가 들썩인다
	var step := 2.0 * ph
	p.upper["spine"] = Vector3(-lean * 0.55 - bow * 0.5 * jolt(step), twist * 0.4 * cos(t), roll * 0.6 * sin(t))
	p.upper["chest"] = Vector3(-lean * 0.45 - bow * 0.5 * jolt(step - 0.1), twist * 0.4 * cos(t - 0.3), roll * 0.5 * sin(t))
	p.upper["head"] = Vector3(lean * 0.75 + bow * 0.9 * jolt(step - 0.05), -1.0 * cos(t), -roll * 0.6 * sin(t))
	p.shoulders = -bounce * jolt(step - 0.2)
	# 팔: 반대쪽 다리와 함께 조금 늦게 흔든다. 숙인 만큼 앞으로 늘어진다
	for k in 2:
		var sd := -1.0 if k == 0 else 1.0
		var sw := sd * cos(t - 0.35)
		p.upper["arm" + "LR"[k]] = Vector3(arm * sw + lean * 0.9, 0, 0)
		p.upper["elbow" + "LR"[k]] = Vector3(18.0 + 7.0 * sw, 0, 0)
	return p


static func idle_pose(sk: Skeleton3D, sec: float) -> Pose:
	var breath := sin(sec * BREATH_RATE)
	var p := Pose.new()
	var pitches := [0.0, 0.0]
	for i in 2:
		var r := _leg(sk, i, p.hips, 3.0, 6.0, 3.0)
		p.ankle[i] = r[0]
		pitches[i] = r[1]
		p.foot[i] = Quaternion(Vector3.RIGHT, -r[1])
	_ground(p, pitches)
	p.upper["spine"] = Vector3(-breath, 0, 0)
	p.upper["chest"] = Vector3(-breath, 0, 0)
	p.upper["head"] = Vector3(breath * 0.5, 0, 0)
	p.shoulders = breath * 0.0015
	for k in 2:
		p.upper["arm" + "LR"[k]] = Vector3(2.0, 0, 0)
		p.upper["elbow" + "LR"[k]] = Vector3(10.0 + breath, 0, 0)
	return p


## 애니메이션들을 굽는다. root는 애니메이션이 뼈를 찾을 기준 노드
## 느린 걷기(walk_slow)는 보폭만 slow_stride배로 줄인 걷기. 느리게 걸을수록 이쪽으로 섞는다
static func build(sk: Skeleton3D, root: Node, settings := {}, slow_stride := 0.6) -> Dictionary:
	var path := String(root.get_path_to(sk))
	var slow := settings.duplicate()
	slow["stride"] = float(settings.get("stride", 1.25)) * slow_stride
	var out := {}
	for k in [["walk", settings], ["walk_slow", slow]]:
		var s: Dictionary = k[1]
		out[k[0]] = _bake(sk, path, 1.0, KEYS, func(x: float) -> Pose: return walk_pose(sk, x, s))
		# 박자마다 땅에 닿은 점이 뒤로 가는 빠르기 (한 주기를 1로 잰 거리)
		var rate := PackedFloat32Array()
		var cycle := 0.0
		for i in RATE_STEPS:
			var r := maxf(_contact_slope(sk, float(i) / RATE_STEPS, s), 0.0)
			rate.append(r)
			cycle += r / RATE_STEPS
		out[k[0] + "_rate"] = rate
		out[k[0] + "_cycle"] = cycle
	var idle_len := TAU / BREATH_RATE
	out["idle"] = _bake(sk, path, idle_len, 24, func(x: float) -> Pose: return idle_pose(sk, x * idle_len))
	return out


static func _bake(sk: Skeleton3D, path: String, length: float, keys: int, pose_at: Callable) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var track := func(bone: int, type: int) -> int:
		var t := a.add_track(type)
		a.track_set_path(t, NodePath(path + ":" + sk.get_bone_name(bone)))
		return t
	var hips_pos: int = track.call(CharacterModel.B.HIPS, Animation.TYPE_POSITION_3D)
	var hips_rot: int = track.call(CharacterModel.B.HIPS, Animation.TYPE_ROTATION_3D)
	var legs := []
	for leg in LEGS:
		for b in leg:
			legs.append(track.call(b, Animation.TYPE_ROTATION_3D))
	var upper := {}
	for k in UPPER:
		upper[k] = track.call(UPPER[k], Animation.TYPE_ROTATION_3D)
	var arms := [CharacterModel.B.UARM_L, CharacterModel.B.UARM_R]
	var shoulders := [track.call(arms[0], Animation.TYPE_POSITION_3D), track.call(arms[1], Animation.TYPE_POSITION_3D)]
	for n in keys:
		var x := float(n) / keys
		var time := x * length
		var p: Pose = pose_at.call(x)
		a.position_track_insert_key(hips_pos, time, p.hips.origin)
		a.rotation_track_insert_key(hips_rot, time, p.hips.basis.get_rotation_quaternion())
		for i in 2:
			var q := solve_leg(sk, LEGS[i], p.hips, p.ankle[i], p.foot[i])
			for j in 3:
				a.rotation_track_insert_key(legs[i * 3 + j], time, q[j])
		for k in p.upper:
			a.rotation_track_insert_key(upper[k], time, Quaternion.from_euler(p.upper[k] * (PI / 180.0)))
		for k in 2:
			a.position_track_insert_key(shoulders[k], time, sk.get_bone_rest(arms[k]).origin + Vector3.UP * p.shoulders)
	return a


## 땅에 닿은 점(신발 바닥에서 가장 낮은 점)이 박자 ph에서 뒤로 가는 빠르기 (한 주기 = 1)
static func _contact_slope(sk: Skeleton3D, ph: float, settings: Dictionary) -> float:
	var a := _contact(sk, ph, -1, settings)
	var b := _contact(sk, ph + 0.005, int(a.x), settings)
	return (b.y - a.y) / 0.005


static func _contact(sk: Skeleton3D, ph: float, pick: int, settings: Dictionary) -> Vector2: # (점 번호, 앞뒤 위치)
	var p := walk_pose(sk, ph, settings)
	var best := INF
	var id := 0
	var zs := []
	for i in 2:
		var r := Basis(p.foot[i])
		for j in 2:
			var q: Vector3 = p.ankle[i] + r * Vector3(0, -ANKLE_H, -SOLE_TIP if j == 0 else SOLE_HEEL)
			zs.append(q.z)
			if q.y < best:
				best = q.y
				id = i * 2 + j
	if pick >= 0:
		id = pick
	return Vector2(id, zs[id])


## 골반과 발목 사이에 허벅지와 정강이를 맞춘다 → [허벅지, 정강이, 발] 뼈 회전
## 무릎은 몸과 발이 향한 쪽으로 굽는다
static func solve_leg(sk: Skeleton3D, leg: Array, hips: Transform3D, ankle: Vector3, foot: Quaternion) -> Array:
	var v1 := sk.get_bone_rest(leg[1]).origin
	var v2 := sk.get_bone_rest(leg[2]).origin
	var l1 := v1.length()
	var l2 := v2.length()
	var hip := hips * sk.get_bone_rest(leg[0]).origin
	var to := ankle - hip
	var dist := clampf(to.length(), 0.12, (l1 + l2) * 0.998)
	var dir := to.normalized()
	# 골반이 기울거나 발끝이 처져도 무릎이 벌어지지 않게, 좌우로 도는 방향만 따른다
	var side := (hips.basis.x * 0.3 + Basis(foot).x * 0.7) * Vector3(1, 0, 1)
	var fwd := side.cross(dir).normalized()
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var knee := hip + dir * a + fwd * sqrt(maxf(l1 * l1 - a * a, 0.0))
	var right := dir.cross(fwd)
	var thigh := aim(knee - hip, right) * aim(v1, Vector3.RIGHT).inverse()
	var shin := aim(hip + dir * dist - knee, right) * aim(v2, Vector3.RIGHT).inverse()
	var base := hips.basis.get_rotation_quaternion()
	return [base.inverse() * thigh, thigh.inverse() * shin, shin.inverse() * foot]


## 아래(-Y)가 down을 향하고 오른쪽(+X)이 right에 가까운 회전
static func aim(down: Vector3, right: Vector3) -> Quaternion:
	var y := -down.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y)).get_rotation_quaternion()
