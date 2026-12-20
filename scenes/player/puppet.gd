extends Node3D
## 캐릭터 움직임 — CharacterModel(로우폴리 + 뼈대)의 뼈를 코드로 움직인다.
## 정식 모델이 나와도 여기서 정한 움직임 규칙(보폭, 팔 흔들기, 착지 웅크림,
## 배낭 출렁임)은 그대로 옮겨 쓴다.
##
## 각도 규칙: 관절의 x 회전 + = 앞으로 (다리·팔·팔꿈치), 무릎 - = 뒤로 굽힘.

const HIP_H := 0.62 # 모델의 골반 뼈 높이
const ARM_REST_OUT := 5.0 # 모델이 이미 A포즈라 팔을 벌리는 각도에서 이만큼 뺀다 (도)

@export var leg_sharpness := 22.0 ## 관절이 목표 자세를 따라가는 빠르기
@export var arm_sharpness := 14.0 ## 팔은 조금 늦게 (끌려오는 느낌)
@export var head_sharpness := 10.0
@export var pack_stiffness := 140.0
@export var pack_damping := 9.0

@onready var player: Player = owner

var _j := {} # 관절 이름 → Node3D
var _cur := {} # 관절 이름 → 현재 회전 (Vector3)
var _hip_drop := 0.0
var _time := 0.0
var _prev_speed := 0.0
var _prev_vy := 0.0
var _prev_yaw := 0.0
var _pack_rot := Vector2.ZERO # x = 앞뒤, y = 좌우
var _pack_rot_vel := Vector2.ZERO
var _pack_y := 0.0
var _pack_y_vel := 0.0


func _ready() -> void:
	_build()
	for k in _j:
		_cur[k] = Vector3.ZERO


# ---------------------------------------------------------------- 몸 만들기

## 퍼펫 관절 이름 → 모델 뼈
const JOINT_BONES := {
	"thighL": CharacterModel.B.THIGH_L, "thighR": CharacterModel.B.THIGH_R,
	"kneeL": CharacterModel.B.SHIN_L, "kneeR": CharacterModel.B.SHIN_R,
	"armL": CharacterModel.B.UARM_L, "armR": CharacterModel.B.UARM_R,
	"elbowL": CharacterModel.B.FARM_L, "elbowR": CharacterModel.B.FARM_R,
	"torso": CharacterModel.B.SPINE, "head": CharacterModel.B.HEAD,
}

var model: CharacterModel


func _build() -> void:
	model = CharacterModel.new()
	add_child(model)
	for k in JOINT_BONES:
		_j[k] = JOINT_BONES[k]


func _apply(k: String, rot: Vector3) -> void:
	model.skeleton.set_bone_pose_rotation(_j[k], Quaternion.from_euler(rot))

# ---------------------------------------------------------------- 움직임

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	var p := player
	var spd := p.ground_speed
	var walk_t := clampf(spd / p.walk_speed, 0.0, 1.0)
	var run_t := clampf((spd - p.walk_speed) / maxf(p.run_speed - p.walk_speed, 0.01), 0.0, 1.0)
	var ph := p.stride_phase
	var s := sin(ph)
	var c := cos(ph)
	var D := PI / 180.0

	# --- 기본: 걷기/뛰기 + 숨쉬기
	var thigh_amp := lerpf(28.0, 48.0, run_t) * walk_t * D
	var knee_amp := lerpf(35.0, 80.0, run_t) * walk_t * D
	var arm_amp := lerpf(20.0, 45.0, run_t) * walk_t * D
	var breath := sin(_time * 2.2) * (1.0 - walk_t)
	var arm_out := (5.0 + run_t * 6.0 + breath * 1.5) * D
	var elbow := (8.0 + walk_t * 6.0 + run_t * 55.0) * D

	var t := {}
	t["thighL"] = Vector3(s * thigh_amp, 0, 0)
	t["thighR"] = Vector3(-s * thigh_amp, 0, 0)
	t["kneeL"] = Vector3(-maxf(0.0, c) * knee_amp - 4.0 * D, 0, 0)
	t["kneeR"] = Vector3(-maxf(0.0, -c) * knee_amp - 4.0 * D, 0, 0)
	t["armL"] = Vector3(-s * arm_amp, 0, -arm_out)
	t["armR"] = Vector3(s * arm_amp, 0, arm_out)
	t["elbowL"] = Vector3(elbow + maxf(0.0, -s) * 15.0 * walk_t * D, 0, 0)
	t["elbowR"] = Vector3(elbow + maxf(0.0, s) * 15.0 * walk_t * D, 0, 0)
	var torso := Vector3((run_t * 8.0 + walk_t * 2.0 + breath * 1.5) * D, s * 7.0 * walk_t * D, 0)
	t["torso"] = torso
	t["head"] = Vector3(-torso.x * 0.5, -torso.y * 0.7, 0)
	var hip_drop := 0.0

	# --- 상태별 자세 (기본 자세를 덮어쓴다)
	match p.state:
		"jump":
			_set_legs(t, 35, -70, 35, -70)
			_set_arms(t, 20, 35, 30)
		"fall":
			var flail := sin(_time * 14.0) * 10.0 if p.velocity.y < -8.0 else 0.0
			_set_legs(t, 20, -30, -10, -25)
			_set_arms(t, 30 + flail, 60 - flail, 20)
		"windup":
			_set_legs(t, 30, -60, 30, -60)
			_set_arms(t, -25, 15, 20)
			t["torso"] = Vector3(15 * D, 0, 0)
			hip_drop = 0.08
		"hard_landing":
			_set_legs(t, 60, -110, 55, -105)
			_set_arms(t, 30, 25, 40)
			t["torso"] = Vector3(30 * D, 0, 0)
			t["head"] = Vector3(-20 * D, 0, 0)
			hip_drop = 0.2
		"brake":
			_set_legs(t, 30, -10, -15, -30)
			_set_arms(t, 25, 40, 25)
			t["torso"] = Vector3(-10 * D, 0, 0)
			hip_drop = 0.04

	# --- 목표 자세로 부드럽게 이동 (부위마다 빠르기를 달리해 시간차를 만든다)
	t["armL"].z += ARM_REST_OUT * D
	t["armR"].z -= ARM_REST_OUT * D
	for k in t:
		var sharp := leg_sharpness
		if k.begins_with("arm") or k.begins_with("elbow"):
			sharp = arm_sharpness
		elif k == "head":
			sharp = head_sharpness
		_cur[k] = (_cur[k] as Vector3).lerp(t[k], 1.0 - exp(-sharp * delta))
		_apply(k, _cur[k])
	_hip_drop = lerpf(_hip_drop, hip_drop, 1.0 - exp(-leg_sharpness * delta))
	model.skeleton.set_bone_pose_position(CharacterModel.B.HIPS, Vector3(0, HIP_H - _hip_drop, 0))

	_update_pack(delta)


func _update_pack(delta: float) -> void:
	var p := player
	var accel := (p.ground_speed - _prev_speed) / delta
	var vy_acc := (p.velocity.y - _prev_vy) / delta
	var yaw_rate := angle_difference(_prev_yaw, p.facing_yaw) / delta
	_prev_speed = p.ground_speed
	_prev_vy = p.velocity.y
	_prev_yaw = p.facing_yaw

	# 가속하면 뒤로, 감속하면 앞으로, 돌면 바깥으로 쏠린다
	var target := Vector2(clampf(-accel * 0.035, -0.5, 0.5), clampf(-yaw_rate * 0.06, -0.4, 0.4))
	var heavy := 1.0 + p.backpack_load # 무거울수록 느리게 크게 흔들림
	_pack_rot_vel += ((target - _pack_rot) * pack_stiffness / heavy - _pack_rot_vel * pack_damping) * delta
	_pack_rot += _pack_rot_vel * delta
	var y_target := clampf(-vy_acc * 0.0015, -0.06, 0.06)
	_pack_y_vel += ((y_target - _pack_y) * pack_stiffness / heavy - _pack_y_vel * pack_damping) * delta
	_pack_y += _pack_y_vel * delta

	var pk := model.pack_pivot
	pk.rotation = Vector3(_pack_rot.x, 0, _pack_rot.y)
	pk.position.y = 0.07 + _pack_y
	pk.scale = Vector3.ONE * (1.0 + p.backpack_load * 0.35)


func _set_legs(t: Dictionary, tl: float, kl: float, tr_: float, kr: float) -> void:
	t["thighL"] = Vector3(deg_to_rad(tl), 0, 0)
	t["kneeL"] = Vector3(deg_to_rad(kl), 0, 0)
	t["thighR"] = Vector3(deg_to_rad(tr_), 0, 0)
	t["kneeR"] = Vector3(deg_to_rad(kr), 0, 0)


func _set_arms(t: Dictionary, forward: float, out: float, elbow: float) -> void:
	t["armL"] = Vector3(deg_to_rad(forward), 0, -deg_to_rad(out))
	t["armR"] = Vector3(deg_to_rad(forward), 0, deg_to_rad(out))
	t["elbowL"] = Vector3(deg_to_rad(elbow), 0, 0)
	t["elbowR"] = Vector3(deg_to_rad(elbow), 0, 0)
