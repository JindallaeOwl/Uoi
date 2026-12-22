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

const SPRINT_TAP := 0.25 # 두 번 누르기로 치는 시간 (초)

@export_group("이동")
@export var walk_speed := 1.6
@export var run_speed := 3.6
@export var sprint_speed := 4.6 ## 전력질주 (달리기 키를 톡 누르고 바로 다시 눌러 유지)
@export_range(0.0, 1.0) var sprint_max_load := 0.5 ## 배낭이 이만큼 차면 전력질주를 못 한다
@export var acceleration := 6.0 ## 초당 속도 증가량 (m/s²)
@export var deceleration := 8.0
@export var brake_deceleration := 14.0 ## 급반전·착지 경직 때 감속
@export var turn_speed_walk_deg := 420.0 ## 느릴 때 초당 회전 각도
@export var turn_speed_run_deg := 240.0 ## 빠를 때 초당 회전 각도
@export_range(0.0, 1.0) var turn_slowdown := 0.35 ## 급하게 도는 동안 속력을 줄이는 비율
@export_range(0.0, 1.0) var turn_step_cut := 0.2 ## 급하게 도는 동안 보폭을 더 줄이는 비율 (잔걸음)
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

@export_group("부딪힘")
@export var bump_speed := 1.2 ## 벽에 막혀 한 번에 이만큼 넘게 느려지면 부딪힌 동작을 한다 (m/s)
@export var bump_lean := 110.0 ## 부딪혔을 때 몸이 뒤로 튕기는 세기

@export_group("계단")
@export var step_height := 0.32 ## 점프 없이 올라가는 최대 높이
@export var step_rise := 8.0 ## 계단에서 몸이 따라 올라가는 빠르기 (작을수록 다리로 밀어 올리는 느낌)

@export_group("경사")
@export_range(0.0, 1.0) var uphill_slowdown := 0.35 ## 45도를 걸어 오를 때 느려지는 비율
@export_range(0.0, 1.0) var stair_run_speed := 0.8 ## 계단을 달릴 때 남는 속력 비율 (한 단씩 딛느라 느려진다)
@export_range(0.0, 1.0) var stair_walk_speed := 0.86 ## 낮은 계단(0.1m)을 걸을 때 남는 속력 비율. 크면 종종걸음이 된다
@export_range(0.0, 1.0) var stair_up_slowdown := 0.2 ## 계단을 걸어 오를 때 가파를수록 느려지는 비율 (경사의 uphill_slowdown 대신)
@export_range(0.0, 1.0) var stair_down_walk_speed := 0.69 ## 낮은 계단을 걸어 내려갈 때 남는 속력 비율. 작으면 차분하고 크면 종종걸음이 된다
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
@export var step_base := 0.256 ## 한 걸음 길이 = step_base + 속력 × step_per_speed (m)
@export var uphill_step_cut := 0.45 ## 45도를 달려 오를 때 보폭을 줄이는 비율
@export var step_per_speed := 0.24 ## 크면 성큼성큼, 작으면 종종걸음
@export var turn_step_deg := 15.0 ## 계속 돌며 걸을 때 한 걸음 동안 몸이 돌 수 있는 최대 각도. 넘으면 보폭을 줄여 잔걸음으로 걷는다 (디딘 발 위에서 몸이 덜 돌아 다리가 덜 꼬인다). 크게 하면 예전처럼
@export_range(0.1, 1.0) var turn_step_floor := 0.5 ## 그때 보폭을 줄일 수 있는 한계 (평소 보폭에 대한 비율)

@onready var _visual: Node3D = $Visual
@onready var _lean: Node3D = $Visual/Lean

var state := "idle"
var ground_speed := 0.0
var facing_yaw := 0.0
var slope := 0.0 ## 나아가는 쪽 경사. 1m 갈 때 오르는 높이 (- 내리막), 부드럽게 따라간 값
var stop_left := INF ## 멈추는 중이면 멈출 때까지 더 나아갈 거리 (m)
var turning := 0.0 ## 얼마나 급하게 도는 중인가 (0~1)
var turn_step_k := 1.0 ## 돌고 있어서 줄인 보폭 비율 (1이면 줄이지 않음)
var spin := 0.0 ## 한쪽으로 계속 돌고 있는 정도 (0~1). 한 번 꺾는 것은 0에 가깝다
var _spun := 0.0 # 최근에 한쪽으로 돈 각도 (라디안). 서서히 잊는다
var _circle := 0.0 # 부드럽게 따라간 도는 빠르기 (초당 라디안)
var grounded := false ## 땅을 딛고 있는가. 계단 모서리에 걸친 순간도 친다
var bump := 0.0 ## 막 벽에 부딪힌 정도 (0~1, 금방 0으로 줄어든다)
var stair := 0.0 ## 계단을 비탈로 본 기울기 (계단이 아니면 0). 이때는 slope도 이 값을 따라간다
var stair_rise := 0.0 ## 한 단의 높이 (m)
var stair_floor := 0.0 ## 발밑에서 그 비탈의 높이 (월드)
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
var running := false # 달리기 키를 누르고 있는가
var turn_ahead := 0.0 # 가려는 방향까지 남은 각도 (라디안, + 왼쪽). 퍼펫이 고개를 먼저 돌리는 데 쓴다
var speed_limit := INF # 최고 속력을 이 값으로 묶는다 (걸음 녹화 도구 tools/bake_gait.gd가 중간 빠르기를 녹화할 때 쓴다)
var stride_phase := 0.0
var _run_held := 0.0 # 달리기 키를 누르고 있은 시간
var _run_off := 9.0 # 뗀 뒤 지난 시간
var _sprint_key := false # 두 번 눌러 유지하는 중
var _sprint_pad := false # 왼쪽 스틱을 눌러 시작했다 (스틱을 놓을 때까지)
var _view_off := 0.0
var _view_before := 0.0
var _view_now := 0.0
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

	var on_floor := grounded
	var wish := _get_wish_dir()
	var wish_len := minf(wish.length(), 1.0)
	running = Input.is_action_pressed("run")
	var sprinting := _read_sprint(running, wish_len, delta)
	running = running or sprinting
	var load_k := backpack_load

	# --- 타이머
	_coyote = coyote_time if on_floor else _coyote - delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer -= delta
	_recovery -= delta
	bump = move_toward(bump, 0.0, delta * 2.5)
	stop_left = INF

	# --- 수평 이동 (바라보는 방향 + 속력)
	var max_speed := minf((sprint_speed if sprinting else run_speed if running else walk_speed) * (1.0 - load_k * load_speed_penalty), speed_limit)
	if on_floor:
		var n := _normal_ahead()
		var rise := (sin(facing_yaw) * n.x + cos(facing_yaw) * n.z) / maxf(n.y, 0.5)
		_read_stairs()
		if stair != 0.0:
			rise = stair * smoothstep(0.1, 0.6, ground_speed) # 서 있을 때는 단 위에 똑바로 선다
		slope = lerpf(slope, clampf(rise, -1.0, 1.0), 1.0 - exp(-12.0 * delta))
		max_speed *= 1.0 - maxf(slope, 0.0) * (uphill_run_slowdown if running else uphill_slowdown if stair == 0.0 else stair_up_slowdown) - maxf(-slope, 0.0) * downhill_slowdown
		if stair != 0.0:
			if running:
				max_speed *= lerpf(1.0, stair_run_speed, smoothstep(0.1, 0.4, absf(slope)))
			elif stair < 0.0:
				max_speed *= lerpf(1.0, lerpf(stair_down_walk_speed, 0.85, smoothstep(0.15, 0.3, stair_rise)), smoothstep(0.05, 0.2, absf(slope)))
			else:
				max_speed *= lerpf(1.0, stair_walk_speed, smoothstep(0.05, 0.2, absf(slope)) * smoothstep(0.2, 0.12, stair_rise))
			max_speed /= sqrt(1.0 + slope * slope) # 경사에서는 물리 엔진이 비탈을 따라 움직이며 느려진다. 계단도 같게
	else:
		stair = 0.0
		slope = lerpf(slope, 0.0, 1.0 - exp(-6.0 * delta))
	turning = lerpf(turning, smoothstep(0.8, 4.0, absf(_turn_vel)) if on_floor else 0.0, 1.0 - exp(-10.0 * delta))
	# 한 걸음 동안 몸이 turn_step_deg보다 많이 돌면 보폭을 줄인다. 디딘 발 위에서 몸이 크게 돌면 바깥 다리가 안쪽으로 쓸려 와 꼬인다
	# 한 번 꺾는 것(뒤로 도는 180도까지)은 세지 않고, 그보다 많이 돌면 계속 도는 것으로 본다. 잠깐 멈췄다 다시 돌아도 이어서 센다
	_spun = clampf((_spun + _turn_vel * delta) * exp(-0.7 * delta), -6.0, 6.0) if on_floor and not _braking else 0.0
	spin = smoothstep(3.2, 4.2, absf(_spun)) if _turn_vel * _spun >= 0.0 else 0.0
	var circling := absf(_turn_vel) * smoothstep(0.5, 1.0, ground_speed) * (1.0 - smoothstep(3.2, 5.5, absf(_turn_vel)) * (1.0 - spin)) if on_floor else 0.0
	_circle = lerpf(_circle, circling, 1.0 - exp(-(lerpf(2.0, 12.0, spin) if circling > _circle else lerpf(6.0, 1.5, spin * smoothstep(1.0, 0.6, ground_speed))) * delta)) # 다 돌고 걸어 나가면 바로 보폭을 되찾는다
	var plain := step_base + ground_speed * step_per_speed
	var fit := clampf(deg_to_rad(turn_step_deg) * ground_speed / maxf(_circle * plain, 0.001), turn_step_floor, 1.0)
	turn_step_k = lerpf(1.0, fit, smoothstep(0.3, 0.8, ground_speed)) if stair == 0.0 else 1.0
	var target_speed := max_speed * wish_len
	var control := 1.0 if on_floor else air_control
	var accel_k := (1.0 - load_k * load_accel_penalty) * control

	turn_ahead = 0.0
	if wish_len > 0.05 and _recovery <= 0.0:
		var wish_yaw := atan2(-wish.x, -wish.z)
		var diff := angle_difference(facing_yaw, wish_yaw)
		turn_ahead = diff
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
			var cut := lerpf(1.0, 0.35, clampf(remaining / (PI * 0.5), 0.0, 1.0))
			var steady := 1.0 - turning * turn_slowdown # 조금씩 계속 돌 때(걸으며 시점을 돌릴 때)도 줄인다
			target_speed *= lerpf(cut * steady, minf(cut, steady), smoothstep(0.5, 0.7, speed_t)) # 달릴 때는 겹쳐 줄이지 않는다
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
		if on_floor:
			stop_left = ground_speed * ground_speed / (2.0 * stop_rate)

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
	var from := global_transform
	var want := velocity
	if on_floor and velocity.y <= 0.0 and _try_step_up(delta):
		grounded = true # 올라서면서 이미 이번 틱만큼 나아갔다. 또 움직이면 단마다 몸이 앞으로 튄다
	else:
		move_and_slide()
		if on_floor and want.y <= 0.0 and is_on_wall():
			_cross_edge(from, want, delta)

		# 벽에 막히면 그만큼 속력을 잃는다
		if is_on_wall() and velocity != want:
			var left := minf(ground_speed, Vector2(velocity.x, velocity.z).length())
			if on_floor and ground_speed - left > bump_speed: # 달리다 부딪혔다: 몸이 뒤로 튕긴다
				bump = clampf((ground_speed - left) / run_speed, 0.0, 1.0)
				_lean_vel.x -= bump * bump_lean
			ground_speed = left

		grounded = is_on_floor()
	if on_floor and not grounded and want.y <= 0.0 and stair != 0.0:
		_hold_stair(want)

	# 단을 내려설 때 몸이 뚝 떨어져 보이지 않게
	if on_floor and grounded and (stair != 0.0 or get_floor_normal().y > 0.999) and from.origin.y - global_position.y > 0.03:
		_step_offset += from.origin.y - global_position.y

	if grounded and not on_floor:
		_on_landed(fall_speed)

	if global_position.y < -30.0:
		_respawn()

	flat_speed = ground_speed if stair != 0.0 else ground_speed / sqrt(1.0 + slope * slope)
	_update_visual(delta)
	_update_state()
	_update_view(from.origin.y, delta)


## 달리기 키를 톡 누르고 바로 다시 눌러 유지하면 전력질주. 게임패드는 왼쪽 스틱을 누른다.
## 배낭이 무겁거나 경사·계단이면 그냥 달리고, 벗어나면 다시 전력질주한다
func _read_sprint(running: bool, wish_len: float, delta: float) -> bool:
	if running:
		if _run_off > 0.0: # 막 눌렀다
			_sprint_key = _run_held < SPRINT_TAP and _run_off < SPRINT_TAP
			_run_held = 0.0
		_run_held += delta
		_run_off = 0.0
	else:
		_run_off += delta
		_sprint_key = false
	if Input.is_action_just_pressed("sprint"):
		_sprint_pad = true
	if wish_len < 0.3:
		_sprint_pad = false
	return (_sprint_key or _sprint_pad) and backpack_load < sprint_max_load and stair == 0.0 and absf(slope) < 0.12 and _flat_ahead()


## 곧 계단이나 경사가 시작되는가. 전력질주로 첫 단에 뛰어들면 발이 꼬이니 미리 속도를 줄인다
func _flat_ahead() -> bool:
	var fwd := Vector3(-sin(facing_yaw), 0.0, -cos(facing_yaw))
	var space := get_world_3d().direct_space_state
	for d: float in [0.7, 1.0, 1.3]:
		var at := global_position + fwd * d
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.75, at + Vector3.DOWN * 1.1, collision_mask, [get_rid()]))
		if hit and absf(hit.position.y - global_position.y) > 0.06:
			return not grounded # 뛰는 중에는 높이가 다른 것이 당연하다
	return true


## 카메라가 따라갈 높이. 몸통은 단마다 한 번에 오르내리지만, 화면은 단들을 잇는 비탈을 따라간다
func view_height() -> float:
	var f := Engine.get_physics_interpolation_fraction() if is_physics_interpolated_and_enabled() else 1.0
	return lerpf(_view_before, _view_now, f)


func _update_view(y_before: float, delta: float) -> void:
	var y := global_position.y
	if absf(y - y_before) > 1.0: # 순간이동
		_view_off = 0.0
	elif stair != 0.0 or absf(_step_offset) > 0.01:
		_view_off -= y - y_before
	_view_off = lerpf(_view_off, stair_floor - y if stair != 0.0 else 0.0, 1.0 - exp(-10.0 * delta))
	_view_before = _view_now if absf(y - y_before) <= 1.0 else y
	_view_now = y + _view_off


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
func _try_step_up(delta: float) -> bool:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length_squared() < 1e-8:
		return false
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit):
		return false
	if hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return false # 걸을 수 있는 경사는 일반 이동이 처리
	var up := Vector3.UP * step_height
	if test_move(global_transform, up):
		return false
	var raised := global_transform.translated(up)
	if test_move(raised, motion):
		return false
	var moved := raised.translated(motion)
	var down_hit := KinematicCollision3D.new()
	if not test_move(moved, -up, down_hit):
		return false
	if not _can_stand(moved.origin + down_hit.get_travel(), motion):
		return false
	var new_pos := moved.origin + down_hit.get_travel()
	var dy := new_pos.y - global_position.y
	if dy <= 0.01:
		return false
	global_position = new_pos
	_step_offset -= dy
	return true


## 앞뒤 바닥을 훑어 계단인지 보고, 계단이면 단들을 잇는 비탈을 구한다 (가까운 곳일수록 크게 친다)
func _read_stairs() -> void:
	const N := 6
	const GAP := 0.09
	var was := stair
	stair = 0.0
	var fwd := Vector3(-sin(facing_yaw), 0.0, -cos(facing_yaw))
	var space := get_world_3d().direct_space_state
	var y := PackedFloat32Array()
	var sum := Vector3.ZERO # 무게, 무게×높이, 무게×거리²
	var slant := 0.0
	var rises := 0
	for i in range(-N, N + 1):
		var at := global_position + fwd * (i * GAP)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.75, at + Vector3.DOWN * 1.1, collision_mask, [get_rid()])
		var hit := space.intersect_ray(q)
		if not hit or hit.normal.y < 0.999:
			return
		var h: float = hit.position.y
		if y.size() > 0:
			var d := h - y[-1]
			if absf(d) > step_height + 0.01:
				return
			if absf(d) > 0.03:
				rises += 1
				stair_rise = absf(d)
		y.append(h)
		var w := 0.5 + 0.5 * cos(PI * i / (N + 1))
		sum += Vector3(w, w * h, w * i * GAP * i * GAP)
		slant += w * h * i * GAP
	if rises == 0:
		return
	stair_floor = sum.y / sum.x
	stair = clampf(slant / sum.z, -0.9, 0.9)
	if absf(stair) < 0.02:
		stair = 0.02 * (signf(was) if was != 0.0 else (1.0 if slant > 0.0 else -1.0))


## 벽에 막혔다고 나왔지만 넘을 수 있는 곳을 지나간다. 경사가 끝나는 모서리에 원기둥 테두리가 닿은 때와,
## 다음 단에 딱 맞닿아 _try_step_up이 알아채지 못한 때
func _cross_edge(from: Transform3D, want: Vector3, delta: float) -> void:
	var motion := Vector3(want.x, 0.0, want.z) * delta
	if motion.length_squared() < 1e-8:
		return
	motion = motion.normalized() * maxf(motion.length(), 0.02)
	for lift: float in [0.05, step_height]:
		var up := Vector3.UP * lift
		if test_move(from, up) or test_move(from.translated(up), motion):
			continue
		var hit := KinematicCollision3D.new()
		var moved := from.translated(up + motion)
		if not test_move(moved, -up * 2.0, hit) or not _can_stand(moved.origin + hit.get_travel(), motion):
			return
		global_position = moved.origin + hit.get_travel()
		if lift > 0.05:
			_step_offset -= global_position.y - from.origin.y
		velocity = want
		return


## 계단을 내려갈 때 단 끝에 걸치면 물리 엔진은 공중으로 본다. 바로 아래에 디딜 단이 있으면 붙어서 내려간다
func _hold_stair(want: Vector3) -> void:
	var hit := KinematicCollision3D.new()
	if test_move(global_transform, Vector3.DOWN * (step_height + 0.05), hit):
		global_position += hit.get_travel()
		velocity = want
		grounded = true


## 올라선 자리의 앞 테두리 바로 안쪽이 걸을 수 있는 바닥인가. 단 끝에 살짝 걸치면 충돌 방향이 모서리를 따라 비스듬하게 나와서 바닥을 직접 잰다
func _can_stand(at: Vector3, motion: Vector3) -> bool:
	var edge := at + motion.normalized() * (($CollisionShape3D.shape as CylinderShape3D).radius + 0.02)
	var q := PhysicsRayQueryParameters3D.create(edge + Vector3.UP * 0.1, edge + Vector3.DOWN * 0.1, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit and hit.normal.angle_to(Vector3.UP) <= floor_max_angle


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
	var free := (step_base + ground_speed * step_per_speed) * (1.0 - minf(absf(slope), 0.8) * cut)
	free *= (1.0 - turning * turn_step_cut) * turn_step_k
	if stair == 0.0:
		return free
	# 계단은 한 걸음에 한 단. 낮은 단을 달릴 때는 두 단씩
	var depth := clampf(stair_rise / maxf(absf(slope), 0.05), 0.25, 0.5)
	if stair_rise < 0.15 and ground_speed > walk_speed * 1.2:
		depth *= 2.0
	return lerpf(free, depth, smoothstep(0.1, 0.25, absf(slope)))


func _update_state() -> void:
	if _recovery > 0.0:
		state = "hard_landing"
	elif not grounded:
		state = "jump" if velocity.y > 0.0 else "fall"
	elif _jump_pending:
		state = "windup"
	elif _braking:
		state = "brake"
	elif ground_speed < 0.05:
		state = "idle"
	elif ground_speed > walk_speed * 1.15:
		state = "sprint" if ground_speed > run_speed * 1.1 else "run"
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
