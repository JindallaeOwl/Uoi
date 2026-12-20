class_name Player
extends CharacterBody3D
## 작은 방랑자 — M0 임시 캐릭터.
## 목표: 리틀 나이트메어처럼 "작지만 묵직한" 움직임.
##
## 핵심 아이디어
## - 몸은 바라보는 방향(facing)으로만 나아간다. 입력 방향으로 즉시 꺾이지 않고
##   회전 속도 한계 안에서 돌기 때문에, 빠를수록 크게 원을 그린다.
## - 달리다 반대로 꺾으면 먼저 브레이크를 밟고 멈춘 뒤 돈다.
## - 배낭 무게(backpack_load)가 속도·가속·회전·점프를 모두 무겁게 만든다.
## - 기울기, 눌림/늘어남, 걸음 흔들림은 Visual 노드에만 적용한다 (충돌 판정과 분리).

@export_group("이동")
@export var walk_speed := 1.9
@export var run_speed := 4.0
@export var acceleration := 6.0 ## 초당 속도 증가량 (m/s²)
@export var deceleration := 8.0
@export var brake_deceleration := 14.0 ## 급반전·착지 경직 때 감속
@export var turn_speed_walk_deg := 420.0 ## 느릴 때 초당 회전 각도
@export var turn_speed_run_deg := 240.0 ## 빠를 때 초당 회전 각도
@export var reverse_brake_angle_deg := 130.0 ## 이 각도 이상 꺾으면 브레이크
@export_range(0.0, 1.0) var air_control := 0.3

@export_group("점프")
@export var jump_height := 0.85
@export var jump_windup := 0.07 ## 점프 전 웅크리는 시간 (초)
@export var gravity := 20.0
@export var fall_gravity_multiplier := 1.6 ## 떨어질 때 중력 배수 (묵직한 낙하)
@export var max_fall_speed := 28.0
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.15

@export_group("착지")
@export var soft_landing_speed := 6.0 ## 이 속도 이상이면 착지 때 속도가 줄어든다
@export var hard_landing_speed := 12.5 ## 이 속도 이상이면 경직 (약 2.4m 낙하)
@export var hard_landing_recovery := 0.4

@export_group("계단")
@export var step_height := 0.32 ## 점프 없이 올라가는 최대 높이
@export var step_rise := 8.0 ## 계단에서 몸이 따라 올라가는 빠르기 (작을수록 다리로 밀어 올리는 느낌)

@export_group("경사")
@export_range(0.0, 1.0) var uphill_slowdown := 0.35 ## 45도를 걸어 오를 때 느려지는 비율
@export_range(0.0, 1.0) var uphill_run_slowdown := 0.55 ## 45도를 달려 오를 때
@export_range(0.0, 1.0) var downhill_slowdown := 0.2

@export_group("배낭")
@export_range(0.0, 1.0) var backpack_load := 0.0
@export_range(0.0, 1.0) var load_speed_penalty := 0.4
@export_range(0.0, 1.0) var load_accel_penalty := 0.5
@export_range(0.0, 1.0) var load_turn_penalty := 0.45
@export_range(0.0, 1.0) var load_jump_penalty := 0.5

@export_group("연출")
@export var lean_forward_max_deg := 3.0 ## 몸 전체 기울기. 허리 숙임은 puppet.gd의 start_lean_deg
@export var lean_side_max_deg := 10.0
@export var lean_stiffness := 90.0
@export var lean_damping := 14.0
@export_range(0.0, 1.0) var squash_amount := 0.2 ## 몸이 납작해지는 정도. 충격은 무릎으로 받는다 (puppet.gd)
@export var squash_stiffness := 260.0
@export var squash_damping := 18.0
@export var step_base := 0.22 ## 한 걸음 길이 = step_base + 속력 × step_per_speed (m)
@export var uphill_step_cut := 0.45 ## 45도를 달려 오를 때 보폭을 줄이는 비율
@export var step_per_speed := 0.22 ## 크면 성큼성큼, 작으면 종종걸음

@onready var _visual: Node3D = $Visual
@onready var _lean: Node3D = $Visual/Lean

var state := "idle"
var ground_speed := 0.0
var facing_yaw := 0.0
var slope := 0.0 ## 나아가는 쪽 경사. 1m 갈 때 오르는 높이 (- 내리막), 부드럽게 따라간 값
var flat_speed := 0.0 ## 위에서 내려다본 속력 (경사에서는 ground_speed보다 느리다)
var last_impact_speed := 0.0

var _spawn: Transform3D
var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_pending := false
var _windup := 0.0
var _recovery := 0.0
var _braking := false
var _turn_vel := 0.0 # 지금 도는 빠르기 (초당 라디안)
var _prev_speed := 0.0
var _prev_yaw := 0.0
var _lean_val := Vector2.ZERO # x = 앞뒤, y = 좌우 (도)
var _lean_vel := Vector2.ZERO
var _squash := 0.0 # + 눌림, - 늘어남
var _squash_vel := 0.0
var stride_phase := 0.0
var _step_offset := 0.0 # 계단 오를 때 화면상 튐 보정


func _ready() -> void:
	facing_yaw = rotation.y
	rotation.y = 0.0
	_prev_yaw = facing_yaw
	_spawn = global_transform
	floor_snap_length = step_height
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(46.0)
	_visual.rotation.y = facing_yaw


func _physics_process(delta: float) -> void:
	_handle_debug_keys()

	var on_floor := is_on_floor()
	var wish := _get_wish_dir()
	var wish_len := minf(wish.length(), 1.0)
	var running := Input.is_action_pressed("run")
	var load_k := backpack_load

	# --- 타이머
	_coyote = coyote_time if on_floor else _coyote - delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer -= delta
	_recovery -= delta

	# --- 수평 이동 (바라보는 방향 + 속력)
	var max_speed := (run_speed if running else walk_speed) * (1.0 - load_k * load_speed_penalty)
	if on_floor:
		var n := _normal_ahead()
		var rise := (sin(facing_yaw) * n.x + cos(facing_yaw) * n.z) / maxf(n.y, 0.5)
		slope = lerpf(slope, clampf(rise, -1.0, 1.0), 1.0 - exp(-12.0 * delta))
		max_speed *= 1.0 - maxf(slope, 0.0) * (uphill_run_slowdown if running else uphill_slowdown) - maxf(-slope, 0.0) * downhill_slowdown
	else:
		slope = lerpf(slope, 0.0, 1.0 - exp(-6.0 * delta))
	var target_speed := max_speed * wish_len
	var control := 1.0 if on_floor else air_control
	var accel_k := (1.0 - load_k * load_accel_penalty) * control

	if wish_len > 0.05 and _recovery <= 0.0:
		var wish_yaw := atan2(-wish.x, -wish.z)
		var diff := angle_difference(facing_yaw, wish_yaw)
		if on_floor and absf(diff) > deg_to_rad(reverse_brake_angle_deg) and ground_speed > walk_speed * 0.7:
			_braking = true
		if _braking:
			_turn_vel = 0.0
			ground_speed = move_toward(ground_speed, 0.0, brake_deceleration * delta)
			if ground_speed < 0.4:
				_braking = false
		else:
			var speed_t := clampf(ground_speed / run_speed, 0.0, 1.0)
			var turn_rate := deg_to_rad(lerpf(turn_speed_walk_deg, turn_speed_run_deg, speed_t))
			turn_rate *= (1.0 - load_k * load_turn_penalty) * control
			# 천천히 돌기 시작해 끝에서 부드럽게 멎는다
			var want_vel := signf(diff) * minf(turn_rate, absf(diff) * 14.0)
			_turn_vel = move_toward(_turn_vel, want_vel, 60.0 * delta)
			facing_yaw = rotate_toward(facing_yaw, wish_yaw, absf(_turn_vel) * delta) if _turn_vel * diff > 0.0 else facing_yaw + _turn_vel * delta
			# 아직 덜 돈 만큼 속도를 낮춘다 → 크게 꺾을 때 자연스럽게 감속
			var remaining := absf(angle_difference(facing_yaw, wish_yaw))
			target_speed *= lerpf(1.0, 0.35, clampf(remaining / (PI * 0.5), 0.0, 1.0))
			# 달리다 크게 꺾으면 발로 버티며 속도를 확 줄인 뒤 돈다
			var slow := lerpf(deceleration, brake_deceleration, smoothstep(0.5, 1.2, remaining))
			var rate := acceleration if target_speed > ground_speed else slow
			ground_speed = move_toward(ground_speed, target_speed, rate * accel_k * delta)
	else:
		_braking = false
		_turn_vel = move_toward(_turn_vel, 0.0, 60.0 * delta)
		# 짐이 무거우면 멈출 때 더 밀린다
		var stop_rate := deceleration * (1.0 - load_k * 0.35) * control
		if _recovery > 0.0:
			stop_rate = brake_deceleration
		ground_speed = move_toward(ground_speed, 0.0, stop_rate * delta)

	# --- 점프 (짧게 웅크린 뒤 뛴다)
	if _jump_buffer > 0.0 and _coyote > 0.0 and not _jump_pending and _recovery <= 0.0:
		_jump_pending = true
		_windup = jump_windup
		_jump_buffer = 0.0
		_squash_vel += 2.5
	if _jump_pending:
		_windup -= delta
		if _windup <= 0.0:
			_jump_pending = false
			_coyote = 0.0
			var h := jump_height * (1.0 - load_k * load_jump_penalty)
			velocity.y = sqrt(2.0 * gravity * h)
			_squash_vel -= 5.0

	# --- 중력
	if not on_floor:
		var g := gravity * (fall_gravity_multiplier if velocity.y < 0.0 else 1.0)
		velocity.y = maxf(velocity.y - g * delta, -max_fall_speed)
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var fwd := Vector3(-sin(facing_yaw), 0.0, -cos(facing_yaw))
	velocity.x = fwd.x * ground_speed
	velocity.z = fwd.z * ground_speed

	# --- 이동
	var fall_speed := -velocity.y
	if on_floor and velocity.y <= 0.0:
		_try_step_up(delta)
	var from := global_transform
	var want := velocity
	move_and_slide()
	if on_floor and want.y <= 0.0 and is_on_wall():
		_cross_edge(from, want, delta)

	# 벽에 막히면 그만큼 속력을 잃는다
	if is_on_wall() and velocity != want:
		ground_speed = minf(ground_speed, Vector2(velocity.x, velocity.z).length())

	if is_on_floor() and not on_floor:
		_on_landed(fall_speed)

	if global_position.y < -30.0:
		_respawn()

	flat_speed = ground_speed / sqrt(1.0 + slope * slope)
	_update_visual(delta)
	_update_state()


## 몸 중심보다 조금 앞의 바닥 방향. 경사로 들어서거나 벗어나기 직전에 자세를 미리 바꾼다 (빠를수록 멀리 본다)
func _normal_ahead() -> Vector3:
	var at := global_position + Vector3(-sin(facing_yaw), 0.0, -cos(facing_yaw)) * (0.08 + ground_speed * 0.06)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.normal if hit and hit.normal.y > 0.7 else Vector3.UP


func _get_wish_dir() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y)
	var b := cam.global_basis
	var cam_fwd := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
	var cam_right := Vector3(b.x.x, 0.0, b.x.z).normalized()
	return cam_right * input.x + cam_fwd * -input.y


## 계단 오르기: 앞이 막혔을 때 위로 올려서 앞으로 가 본 뒤, 다시 내려 디딜 곳이 있으면 올라선다.
func _try_step_up(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length_squared() < 1e-8:
		return
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit):
		return
	if hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return # 걸을 수 있는 경사는 일반 이동이 처리
	var up := Vector3.UP * step_height
	if test_move(global_transform, up):
		return
	var raised := global_transform.translated(up)
	if test_move(raised, motion):
		return
	var moved := raised.translated(motion)
	var down_hit := KinematicCollision3D.new()
	if not test_move(moved, -up, down_hit):
		return
	if down_hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return
	var new_pos := moved.origin + down_hit.get_travel()
	var dy := new_pos.y - global_position.y
	if dy <= 0.01:
		return
	global_position = new_pos
	_step_offset -= dy


## 경사가 끝나는 모서리에 원기둥 테두리가 닿으면 벽으로 잡혀 멈춘다. 살짝 들어 앞으로 옮겨서 디딜 수 있으면 그대로 지나간다
func _cross_edge(from: Transform3D, want: Vector3, delta: float) -> void:
	var motion := Vector3(want.x, 0.0, want.z) * delta
	var up := Vector3.UP * 0.05
	if motion.length_squared() < 1e-8 or test_move(from, up) or test_move(from.translated(up), motion):
		return
	var hit := KinematicCollision3D.new()
	var moved := from.translated(up + motion)
	if not test_move(moved, -up * 2.0, hit) or hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return
	global_position = moved.origin + hit.get_travel()
	velocity = want


func _on_landed(impact: float) -> void:
	last_impact_speed = impact
	var heavy := 1.0 + backpack_load * 0.5
	if impact > hard_landing_speed:
		_recovery = hard_landing_recovery * heavy
		ground_speed *= 0.15
		_squash_vel += 9.0 * heavy
	elif impact > soft_landing_speed:
		ground_speed *= 0.75
		_squash_vel += 5.0 * heavy
	else:
		_squash_vel += 2.0 * heavy


func _update_visual(delta: float) -> void:
	var accel := (ground_speed - _prev_speed) / delta
	var yaw_rate := angle_difference(_prev_yaw, facing_yaw) / delta
	_prev_speed = ground_speed
	_prev_yaw = facing_yaw
	var speed_t := clampf(ground_speed / run_speed, 0.0, 1.0)
	var grounded := is_on_floor()

	# 기울기: 가속하면 앞으로, 감속·브레이크면 뒤로, 회전하면 안쪽으로
	var target := Vector2.ZERO
	if grounded:
		target.x = clampf(accel / acceleration, -1.0, 1.0) * lean_forward_max_deg
		target.y = clampf(yaw_rate * ground_speed / 10.0, -1.0, 1.0) * lean_side_max_deg * speed_t
		if _braking:
			target.x = -lean_forward_max_deg
	_lean_vel += ((target - _lean_val) * lean_stiffness - _lean_vel * lean_damping) * delta
	_lean_val += _lean_vel * delta

	# 눌림/늘어남 (스프링)
	_squash_vel += (-_squash * squash_stiffness - _squash_vel * squash_damping) * delta
	_squash = clampf(_squash + _squash_vel * delta, -0.35, 0.45)

	# 걸음 박자 (몸의 오르내림은 puppet.gd가 발에 맞춰 만든다)
	if grounded and ground_speed > 0.1:
		stride_phase += flat_speed / step_length() * PI * delta

	_step_offset *= exp(-step_rise * delta)

	_visual.rotation.y = facing_yaw
	_visual.position.y = _step_offset
	_lean.rotation = Vector3(deg_to_rad(-_lean_val.x), 0.0, deg_to_rad(_lean_val.y))
	var flat := _squash * squash_amount
	_lean.scale = Vector3(1.0 + flat * 0.5, 1.0 - flat, 1.0 + flat * 0.5)


## 오르막에서 달리는 정도 (0~1). 경사가 급하면 달려도 느리므로, 그 경사를 걷는 속력과 견준다
func climb_run() -> float:
	var walk := walk_speed * (1.0 - maxf(slope, 0.0) * uphill_slowdown)
	return smoothstep(walk * 1.05, walk * 1.4, ground_speed)


## 지금 속력에서 한 걸음의 길이 (m)
func step_length() -> float:
	var cut := 0.5 # 경사에서는 종종걸음. 달려 오를 때는 더 잘게 (보폭이 크면 앞 무릎이 가슴까지 올라온다)
	if slope > 0.0:
		cut = lerpf(0.5, uphill_step_cut, climb_run())
	return (step_base + ground_speed * step_per_speed) * (1.0 - minf(absf(slope), 0.8) * cut)


func _update_state() -> void:
	if _recovery > 0.0:
		state = "hard_landing"
	elif not is_on_floor():
		state = "jump" if velocity.y > 0.0 else "fall"
	elif _jump_pending:
		state = "windup"
	elif _braking:
		state = "brake"
	elif ground_speed < 0.05:
		state = "idle"
	elif ground_speed > walk_speed * 1.15:
		state = "run"
	else:
		state = "walk"


func _handle_debug_keys() -> void:
	if Input.is_action_just_pressed("load_up"):
		backpack_load = clampf(backpack_load + 0.25, 0.0, 1.0)
	if Input.is_action_just_pressed("load_down"):
		backpack_load = clampf(backpack_load - 0.25, 0.0, 1.0)
	if Input.is_action_just_pressed("respawn"):
		_respawn()


func _respawn() -> void:
	global_transform = _spawn
	velocity = Vector3.ZERO
	ground_speed = 0.0
	_recovery = 0.0
	_jump_pending = false
	reset_physics_interpolation()
