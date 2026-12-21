class_name Gait
extends RefCounted
## 걸음 애니메이션 (재생은 puppet.gd의 AnimationTree).
##
## 애니메이션은 예전(절차적) 걸음을 곧은 평지에서 녹화해 굽은 것이다 (tools/bake_gait.gd).
## 예전 걸음 값(puppet.gd의 "걸음"·"뒤뚱거림"·"상체" 등)을 바꾸면 녹화 도구를 다시 돌린다.
##
## - idle: 서서 숨쉬기 한 번 (길이 = 초)
## - walk_slow, walk, run, sprint: 곧게 나아가는 한 주기 (길이 1 = 한 주기). 박자 0 = 왼발이 닿음, 0.5 = 오른발이 닿음.
##   메타 "speed" = 녹화한 빠르기 (m/s), "cycle" = 한 주기에 나아가는 거리 (m), "duty" = 한 발이 땅에 있는 비율

const DIR := "res://scenes/player/gait/"
## 녹화하는 걸음: [이름, 빠르기 정하는 법, 기어 (0 걷기, 1 달리기, 2 전력질주)]. 빠르기 순서.
## 걷기와 달리기는 발이 땅에 머무는 비율이 크게 달라 둘만 섞으면 발이 끌리므로, 사이 빠르기도 녹화해 촘촘히 섞는다
const MOVES := [
	["walk_slow", "slow", 0], ["walk_mid", "walk 0.5", 0], ["walk", "walk", 0],
	["jog_1", "run 0.25", 1], ["jog_2", "run 0.5", 1], ["jog_3", "run 0.75", 1], ["run", "run", 1],
	["sprint_mid", "sprint 0.5", 2], ["sprint", "sprint", 2],
]


## 녹화한 애니메이션을 모두 불러온다. 없으면 null (bake_gait.gd를 먼저 돌려야 한다)
static func load_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for n in ["idle"] + MOVES.map(func(m: Array) -> String: return m[0]):
		var path: String = DIR + n + ".tres"
		if not ResourceLoader.exists(path):
			push_warning("걸음 애니메이션이 없음: %s (tools/bake_gait.gd를 돌리세요)" % path)
			return null
		lib.add_animation(n, load(path))
	return lib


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
