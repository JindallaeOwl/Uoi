extends Node3D
## 3인칭 카메라. 캐릭터를 살짝 늦게 따라가서 움직임의 무게가 화면에 남게 한다.
## 구조: CameraRig(좌우 회전) → Pitch(위아래) → SpringArm3D(벽에 막히면 당겨짐) → Camera3D

@export var target_path: NodePath
@export var pivot_height := 0.85 ## 발에서 카메라 중심까지 높이
@export var distance := 3.6
@export var min_distance := 0.8 ## 마우스 휠로 당길 수 있는 가장 가까운 거리
@export var max_distance := 6.0
@export var zoom_step := 0.12 ## 휠 한 칸에 거리가 바뀌는 비율
@export var zoom_sharpness := 12.0 ## 거리가 목표를 따라가는 빠르기
@export var mouse_sensitivity := 0.0025
@export var stick_speed_deg := 160.0
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 35.0
@export var follow_sharpness := 10.0 ## 수평 따라가기 (클수록 딱 붙음)
@export var vertical_follow_sharpness := 5.0 ## 수직 따라가기 (점프·계단에서 덜 출렁이게)
@export var invert_y := false

@onready var _pitch: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D

var _target: Node3D
var _yaw := 0.0
var _pitch_angle := deg_to_rad(-18.0)
var _zoom := 0.0 ## 휠로 정한 목표 거리


func _ready() -> void:
	# 카메라는 매 프레임(_process) 움직이므로 물리 보간을 끈다
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_node_or_null(target_path)
	_arm.spring_length = distance
	_zoom = distance
	if _target == null:
		return
	if _target is CollisionObject3D:
		_arm.add_excluded_object((_target as CollisionObject3D).get_rid())
	var yaw = _target.get("facing_yaw")
	if yaw != null:
		_yaw = yaw
	global_position = _target_point()
	# 개발용: -- --cam-yaw=180 --cam-dist=2 --cam-pitch=-5 (스크린샷으로 캐릭터 앞모습 확인)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cam-yaw="):
			_yaw += deg_to_rad(float(arg.get_slice("=", 1)))
		elif arg.begins_with("--cam-dist="):
			_arm.spring_length = float(arg.get_slice("=", 1))
			_zoom = _arm.spring_length
		elif arg.begins_with("--cam-pitch="):
			_pitch_angle = deg_to_rad(float(arg.get_slice("=", 1)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		_yaw -= m.relative.x * mouse_sensitivity
		_pitch_angle -= m.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
	elif event is InputEventMouseButton and event.pressed:
		var b := event as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom * (1.0 - zoom_step), min_distance)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom * (1.0 + zoom_step), max_distance)


func _process(delta: float) -> void:
	if _target == null:
		return
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	var spd := deg_to_rad(stick_speed_deg) * delta
	_yaw -= stick.x * spd
	_pitch_angle -= stick.y * spd * (-1.0 if invert_y else 1.0)
	_pitch_angle = clampf(_pitch_angle, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_arm.spring_length = lerpf(_arm.spring_length, _zoom, 1.0 - exp(-zoom_sharpness * delta))

	var tp := _target_point()
	var p := global_position
	var kh := 1.0 - exp(-follow_sharpness * delta)
	var kv := 1.0 - exp(-vertical_follow_sharpness * delta)
	p.x = lerpf(p.x, tp.x, kh)
	p.z = lerpf(p.z, tp.z, kh)
	p.y = lerpf(p.y, tp.y, kv)
	global_position = p

	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch.rotation = Vector3(_pitch_angle, 0.0, 0.0)


func _target_point() -> Vector3:
	var at := _target.get_global_transform_interpolated().origin
	if _target is Player: # 계단에서 화면이 단마다 덜컥거리지 않게
		at.y = (_target as Player).view_height()
	return at + Vector3.UP * pivot_height
