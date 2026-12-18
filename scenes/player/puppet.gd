extends Node3D
## 임시 캐릭터 — 코드로 만든 PS2풍 로우폴리 몸(CharacterArt)을 관절로 잇고 코드로 움직인다.
## 정식 모델이 나와도 여기서 정한 움직임 규칙(보폭, 팔 흔들기, 착지 웅크림,
## 배낭 출렁임)은 그대로 옮겨 쓴다.
##
## 각도 규칙: 관절의 x 회전 + = 앞으로 (다리·팔·팔꿈치), 무릎 - = 뒤로 굽힘.

const HIP_H := 0.63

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

func _build() -> void:
	var art := CharacterArt.new()
	var m_face := art.material(art.paint(512, 256, art.face))
	var m_hair := art.material(art.paint(256, 128, art.hair), true)
	var m_tank := art.material(art.paint(256, 128, art.tank))
	var m_neck := art.material(art.paint(64, 32, art.neck))
	var m_skin := art.material(art.paint(64, 64, art.skin))
	var m_shorts := art.material(art.paint(128, 64, art.shorts))
	var m_shoe := art.material(art.paint(128, 64, art.shoe))
	var m_pack := art.material(art.paint(128, 128, art.pack))
	var m_strap := StandardMaterial3D.new()
	m_strap.albedo_color = CharacterArt.STRAP
	m_strap.roughness = 1.0

	var hips := _pivot("hips", self, Vector3(0, HIP_H, 0))
	_mesh(hips, art.loft([[-0.11, 0, 0, 0], [-0.1, 0.105, 0.08, 0], [-0.02, 0.105, 0.08, 0],
		[0.07, 0.088, 0.068, 0], [0.08, 0, 0, 0]], 12, m_shorts))

	for side in [-1.0, 1.0]:
		var n := "L" if side < 0 else "R"
		var thigh := _pivot("thigh" + n, hips, Vector3(0.055 * side, 0, 0))
		_mesh(thigh, art.loft([[-0.31, 0, 0, 0], [-0.3, 0.034, 0.036, 0], [-0.15, 0.043, 0.046, 0],
			[-0.02, 0.05, 0.052, 0], [0.03, 0, 0, 0]], 8, m_skin))
		var knee := _pivot("knee" + n, thigh, Vector3(0, -0.3, 0))
		_mesh(knee, art.loft([[-0.3, 0, 0, 0], [-0.29, 0.026, 0.026, 0], [-0.22, 0.03, 0.032, 0],
			[-0.12, 0.038, 0.042, 0.008], [-0.02, 0.034, 0.036, 0], [0.02, 0, 0, 0]], 8, m_skin))
		_mesh(knee, art.loft([[-0.332, 0, 0, -0.025], [-0.33, 0.045, 0.09, -0.025], [-0.3, 0.047, 0.09, -0.025],
			[-0.28, 0.042, 0.075, -0.02], [-0.265, 0.035, 0.04, 0.0], [-0.255, 0, 0, 0]], 10, m_shoe))

	var torso := _pivot("torso", hips, Vector3.ZERO)
	_mesh(torso, art.loft([[0.04, 0.085, 0.065, 0], [0.12, 0.09, 0.068, 0], [0.2, 0.105, 0.08, -0.005],
		[0.26, 0.11, 0.072, 0], [0.31, 0.1, 0.06, 0], [0.34, 0.04, 0.035, 0], [0.345, 0, 0, 0]], 12, m_tank,
		Vector2(CharacterArt.TORSO_Y0, CharacterArt.TORSO_Y1)))
	_mesh(torso, art.loft([[0.3, 0, 0, 0], [0.31, 0.03, 0.03, 0], [0.4, 0.028, 0.028, 0], [0.41, 0, 0, 0]], 8, m_neck,
		Vector2(CharacterArt.NECK_Y0, CharacterArt.NECK_Y1)))
	# 배낭 어깨끈
	for side in [-1.0, 1.0]:
		_box(torso, Vector3(0.022, 0.2, 0.012), Vector3(0.06 * side, 0.2, -0.083), m_strap)
		_box(torso, Vector3(0.022, 0.012, 0.15), Vector3(0.07 * side, 0.312, 0.0), m_strap)

	var head := _pivot("head", torso, Vector3(0, 0.375, 0))
	_mesh(head, art.loft([[-0.015, 0, 0, -0.05], [0.0, 0.04, 0.045, -0.035], [0.05, 0.085, 0.09, -0.01],
		[0.1, 0.108, 0.108, 0], [0.15, 0.112, 0.112, 0], [0.2, 0.1, 0.105, 0.005], [0.24, 0.065, 0.07, 0.005],
		[0.26, 0, 0, 0.005]], 16, m_face, Vector2(CharacterArt.HEAD_Y0, CharacterArt.HEAD_Y1)))
	_mesh(head, art.hair_shell(m_hair))

	for side in [-1.0, 1.0]:
		var n := "L" if side < 0 else "R"
		var arm := _pivot("arm" + n, torso, Vector3(0.125 * side, 0.295, 0))
		_mesh(arm, art.loft([[-0.2, 0, 0, 0], [-0.195, 0.022, 0.022, 0], [-0.1, 0.027, 0.027, 0],
			[-0.01, 0.032, 0.032, 0], [0.025, 0, 0, 0]], 8, m_skin))
		var elbow := _pivot("elbow" + n, arm, Vector3(0, -0.2, 0))
		_mesh(elbow, art.loft([[-0.19, 0, 0, 0], [-0.18, 0.018, 0.016, 0], [-0.06, 0.024, 0.022, 0],
			[0.0, 0.022, 0.022, 0], [0.015, 0, 0, 0]], 8, m_skin))
		_mesh(elbow, art.loft([[-0.255, 0, 0, -0.005], [-0.245, 0.02, 0.01, -0.005], [-0.2, 0.024, 0.012, 0],
			[-0.185, 0, 0, 0]], 8, m_skin))

	var pk := _pivot("pack", torso, Vector3(0, 0.3, 0.07))
	_mesh(pk, art.loft([[-0.36, 0, 0, 0.11], [-0.35, 0.13, 0.07, 0.11], [-0.05, 0.13, 0.075, 0.11],
		[0.0, 0.1, 0.06, 0.1], [0.01, 0, 0, 0.1]], 10, m_pack))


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
	for k in t:
		var sharp := leg_sharpness
		if k.begins_with("arm") or k.begins_with("elbow"):
			sharp = arm_sharpness
		elif k == "head":
			sharp = head_sharpness
		_cur[k] = (_cur[k] as Vector3).lerp(t[k], 1.0 - exp(-sharp * delta))
		_j[k].rotation = _cur[k]
	_hip_drop = lerpf(_hip_drop, hip_drop, 1.0 - exp(-leg_sharpness * delta))
	_j["hips"].position.y = HIP_H - _hip_drop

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

	var pk: Node3D = _j["pack"]
	pk.rotation = Vector3(_pack_rot.x, 0, _pack_rot.y)
	pk.position.y = 0.3 + _pack_y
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


# ---------------------------------------------------------------- 도우미

func _pivot(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = pos
	parent.add_child(j)
	_j[n] = j
	return j


func _mesh(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)
