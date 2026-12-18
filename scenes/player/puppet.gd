extends Node3D
## 임시 인형 캐릭터 — 도형을 관절로 잇고 코드로 움직인다.
## 정식 모델이 나오면 교체하지만, 여기서 정한 움직임 규칙(보폭, 팔 흔들기,
## 착지 웅크림, 배낭 출렁임)은 그대로 옮겨 쓴다.
##
## 각도 규칙: 관절의 x 회전 + = 앞으로 (다리·팔), 무릎 - = 뒤로 굽힘.

const HIP_H := 0.45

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
	var hoodie := _mat(Color(0.12, 0.12, 0.14))
	var skin := _mat(Color(0.95, 0.8, 0.76))
	var legs := _mat(Color(0.93, 0.72, 0.72))
	var white := _mat(Color(0.9, 0.9, 0.88))
	var hair := _mat(Color(0.83, 0.81, 0.77))
	var eye := _mat(Color(0.15, 0.45, 0.3))
	var red := _mat(Color(0.6, 0.15, 0.15))
	var pack := _mat(Color(0.45, 0.27, 0.2))

	var hips := _pivot("hips", self, Vector3(0, HIP_H, 0))
	# 다리
	for side in [-1.0, 1.0]:
		var n := "L" if side < 0 else "R"
		var thigh := _pivot("thigh" + n, hips, Vector3(0.075 * side, 0, 0))
		_capsule(thigh, 0.055, 0.25, Vector3(0, -0.11, 0), legs)
		var knee := _pivot("knee" + n, thigh, Vector3(0, -0.22, 0))
		_capsule(knee, 0.05, 0.22, Vector3(0, -0.1, 0), legs)
		_box(knee, Vector3(0.1, 0.07, 0.17), Vector3(0, -0.2, -0.03), white)
	# 옷 밑단 (반바지)
	_box(hips, Vector3(0.26, 0.08, 0.2), Vector3(0, -0.01, 0), white)

	var torso := _pivot("torso", hips, Vector3.ZERO)
	_capsule(torso, 0.17, 0.44, Vector3(0, 0.19, 0), hoodie)
	_box(torso, Vector3(0.05, 0.12, 0.02), Vector3(0, 0.22, -0.165), red) # 가슴 포인트
	_sphere(torso, 0.11, Vector3(0, 0.36, 0.1), hoodie, Vector3(1.3, 0.6, 1.0)) # 후드

	var head := _pivot("head", torso, Vector3(0, 0.36, 0))
	_sphere(head, 0.2, Vector3(0, 0.19, 0), skin)
	_sphere(head, 0.215, Vector3(0, 0.235, 0.03), hair)
	_sphere(head, 0.21, Vector3(0, 0.12, 0.07), hair, Vector3(1.05, 1.1, 0.8)) # 뒷머리
	for side in [-1.0, 1.0]:
		_sphere(head, 0.033, Vector3(0.07 * side, 0.17, -0.175), eye)

	# 팔 (큰 소매가 손을 덮는다)
	for side in [-1.0, 1.0]:
		var n := "L" if side < 0 else "R"
		var arm := _pivot("arm" + n, torso, Vector3(0.19 * side, 0.3, 0))
		_capsule(arm, 0.075, 0.38, Vector3(0, -0.16, 0), hoodie)

	# 배낭 (윗부분을 축으로 흔들린다)
	var pk := _pivot("pack", torso, Vector3(0, 0.33, 0.15))
	_box(pk, Vector3(0.3, 0.36, 0.18), Vector3(0, -0.18, 0.09), pack)
	_box(pk, Vector3(0.24, 0.1, 0.05), Vector3(0, -0.24, 0.2), pack)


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
	var arm_out := (8.0 + run_t * 6.0 + breath * 2.0) * D

	var t := {}
	t["thighL"] = Vector3(s * thigh_amp, 0, 0)
	t["thighR"] = Vector3(-s * thigh_amp, 0, 0)
	t["kneeL"] = Vector3(-maxf(0.0, c) * knee_amp - 4.0 * D, 0, 0)
	t["kneeR"] = Vector3(-maxf(0.0, -c) * knee_amp - 4.0 * D, 0, 0)
	t["armL"] = Vector3(-s * arm_amp, 0, -arm_out)
	t["armR"] = Vector3(s * arm_amp, 0, arm_out)
	var torso := Vector3((run_t * 8.0 + walk_t * 2.0 + breath * 1.5) * D, s * 7.0 * walk_t * D, 0)
	t["torso"] = torso
	t["head"] = Vector3(-torso.x * 0.5, -torso.y * 0.7, 0)
	var hip_drop := 0.0

	# --- 상태별 자세 (기본 자세를 덮어쓴다)
	match p.state:
		"jump":
			_set_legs(t, 35, -70, 35, -70)
			_set_arms(t, 20, 35)
		"fall":
			var flail := sin(_time * 14.0) * 10.0 if p.velocity.y < -8.0 else 0.0
			_set_legs(t, 20, -30, -10, -25)
			_set_arms(t, 30 + flail, 60 - flail)
		"windup":
			_set_legs(t, 30, -60, 30, -60)
			_set_arms(t, -25, 15)
			t["torso"] = Vector3(15 * D, 0, 0)
			hip_drop = 0.08
		"hard_landing":
			_set_legs(t, 60, -110, 55, -105)
			_set_arms(t, 30, 25)
			t["torso"] = Vector3(30 * D, 0, 0)
			t["head"] = Vector3(-20 * D, 0, 0)
			hip_drop = 0.16
		"brake":
			_set_legs(t, 30, -10, -15, -30)
			_set_arms(t, 25, 40)
			t["torso"] = Vector3(-10 * D, 0, 0)
			hip_drop = 0.04

	# --- 목표 자세로 부드럽게 이동 (부위마다 빠르기를 달리해 시간차를 만든다)
	for k in t:
		var sharp := leg_sharpness
		if k.begins_with("arm"):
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
	pk.position.y = 0.33 + _pack_y
	pk.scale = Vector3.ONE * (1.0 + p.backpack_load * 0.35)


func _set_legs(t: Dictionary, tl: float, kl: float, tr: float, kr: float) -> void:
	t["thighL"] = Vector3(deg_to_rad(tl), 0, 0)
	t["kneeL"] = Vector3(deg_to_rad(kl), 0, 0)
	t["thighR"] = Vector3(deg_to_rad(tr), 0, 0)
	t["kneeR"] = Vector3(deg_to_rad(kr), 0, 0)


func _set_arms(t: Dictionary, forward: float, out: float) -> void:
	t["armL"] = Vector3(deg_to_rad(forward), 0, -deg_to_rad(out))
	t["armR"] = Vector3(deg_to_rad(forward), 0, deg_to_rad(out))


# ---------------------------------------------------------------- 도형 도우미

func _pivot(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = n
	j.position = pos
	parent.add_child(j)
	_j[n] = j
	return j


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, scl := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)


func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> void:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 3
	m.material = mat
	_add_mesh(parent, m, pos)


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	m.material = mat
	_add_mesh(parent, m, pos, scl)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	_add_mesh(parent, m, pos)


func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	return m
