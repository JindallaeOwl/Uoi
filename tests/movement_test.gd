extends SceneTree
## 이동 자동 테스트. 실행:
##   Godot_console.exe --headless --path . -s res://tests/movement_test.gd
## 캐릭터를 테스트장 소품 앞에 세우고 앞으로 걷게 한 뒤 도착 높이를 확인한다.

var _main: Node
var _player: Player
var _fails := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	if not InputMap.has_action("move_forward"):
		var g = load("res://scripts/game.gd").new()
		g._setup_input()
		g.free()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	await _frames(10)

	# 계단: 0.1~0.3m는 걸어서 올라가고, 0.4m는 막혀야 한다 (꼭대기 = 단 높이 × 6)
	await _walk_case("계단 0.1m", Vector3(4, 0.05, -8), 4.0, 0.6, true)
	await _walk_case("계단 0.2m", Vector3(7.5, 0.05, -8), 4.0, 1.2, true)
	await _walk_case("계단 0.3m", Vector3(11, 0.05, -8), 4.0, 1.8, true)
	await _walk_case("계단 0.4m (막혀야 함)", Vector3(14.5, 0.05, -8), 4.0, 0.1, false)
	# 경사로: 40°는 올라가고 50°는 못 올라가야 한다
	await _walk_case("경사 15°", Vector3(-16, 0.05, -8), 6.0, 5.0 * sin(deg_to_rad(15)), true)
	await _walk_case("경사 40°", Vector3(-8, 0.05, -8), 6.0, 5.0 * sin(deg_to_rad(40)), true)
	await _walk_case("경사 50° (못 올라가야 함)", Vector3(-4, 0.05, -8), 6.0, 1.0, false)
	# 경사 꼭대기 모서리에 걸려 멈추지 않고 받침 위로 올라서야 한다
	for x in [-12.0, -8.0]:
		_place(Vector3(x, 0.05, -9))
		Input.action_press("move_forward")
		var stalls := 0
		for i in 380: # 걷는 속도로 꼭대기까지 갈 시간
			await physics_frame
			if i > 60 and _player.ground_speed < 0.3:
				stalls += 1
		Input.action_release("move_forward")
		_check("경사 %d° 꼭대기 넘기" % (30 if x == -12.0 else 40), stalls == 0 and _player.global_position.z < -14.5, "도착 z %.2f, 멈춘 프레임 %d" % [_player.global_position.z, stalls])
		await _frames(30)

	# 낙하: 8m에서 떨어지면 경직(hard_landing)
	_place(Vector3(0, 8, 0))
	var saw_hard := false
	for i in 180:
		await physics_frame
		if _player.state == "hard_landing":
			saw_hard = true
	_check("8m 낙하 → 경직", saw_hard, "착지 속도 %.1f m/s" % _player.last_impact_speed)

	# 점프: 0.8m 턱은 올라가고 1.3m 턱은 못 올라가야 한다
	await _jump_case("턱 0.8m 점프", Vector3(23, 0.05, 2.0), 0.75, true)
	await _jump_case("턱 1.3m 점프 (못 올라가야 함)", Vector3(29, 0.05, 2.0), 1.25, false)

	# 전력질주: 달리기 키를 톡 누르고 다시 눌러 유지. 한 번만 누르거나 배낭이 무거우면 안 된다
	await _sprint_case("한 번 누르면 달리기", false, 0.0, _player.run_speed)
	await _sprint_case("두 번 누르면 전력질주", true, 0.0, _player.sprint_speed)
	await _sprint_case("배낭이 절반 차면 전력질주 안 됨", true, 0.5, _player.run_speed * (1.0 - 0.5 * _player.load_speed_penalty))

	# 키프레임 걸음: 녹화한 걸음을 불러 켜져 있고, 곧게 걸을 때는 예전 방식에 넘기지 않는다
	await _keyframe_case()

	print("\n결과: %s" % ("모두 통과" if _fails == 0 else "%d개 실패" % _fails))
	quit(1 if _fails > 0 else 0)


func _walk_case(label: String, start: Vector3, seconds: float, expect_y: float, should_reach: bool) -> void:
	_place(start)
	Input.action_press("move_forward")
	var y := 0.0
	for i in int(seconds * 60):
		await physics_frame
		y = maxf(y, _player.global_position.y)
	Input.action_release("move_forward")
	await _frames(30)
	var ok := (y >= expect_y - 0.05) if should_reach else (y < expect_y)
	_check(label, ok, "최고 높이 %.2fm (기준 %.2fm)" % [y, expect_y])


func _jump_case(label: String, start: Vector3, expect_y: float, should_reach: bool) -> void:
	# start는 턱의 +Z 쪽. 턱(2×2) 쪽(-Z)으로 걸으며 점프
	_place(start)
	Input.action_press("move_forward")
	await _frames(20)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(30)
	var y := _player.global_position.y
	var ok := (y >= expect_y) if should_reach else (y < expect_y)
	_check(label, ok, "도착 높이 %.2fm" % y)


func _sprint_case(label: String, twice: bool, load: float, expect: float) -> void:
	_place(Vector3(0, 0.05, 14))
	_player.backpack_load = load
	Input.action_press("move_forward")
	await _frames(20)
	if twice:
		Input.action_press("run")
		await _frames(5)
		Input.action_release("run")
		await _frames(5)
	Input.action_press("run")
	await _frames(90)
	var speed := _player.ground_speed
	Input.action_release("run")
	Input.action_release("move_forward")
	await _frames(40)
	_player.backpack_load = 0.0
	_check(label, absf(speed - expect) < 0.05, "속력 %.2f (기준 %.2f)" % [speed, expect])


func _place(pos: Vector3) -> void:
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.ground_speed = 0.0
	_player.facing_yaw = 0.0
	_player.backpack_load = 0.0


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _keyframe_case() -> void:
	var puppet: Node = _player.get_node("Visual/Lean/Puppet")
	var ready: bool = puppet.use_keyframes and puppet._tree != null
	_check("키프레임 걸음 켜짐", ready, "녹화한 걸음 %s" % ("불러옴" if ready else "없음 (tools/bake_gait.gd를 돌리세요)"))
	if not ready:
		return
	_place(Vector3(30, 0.05, 50)) # 빈 평지
	Input.action_press("move_forward")
	await _frames(150)
	var handed: float = puppet._proc_w
	Input.action_release("move_forward")
	await _frames(40)
	_check("곧게 걸으면 키프레임이 맡음", handed < 0.05, "예전 방식에 넘긴 정도 %.0f%%" % (handed * 100.0))


func _check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s — %s" % ["[통과]" if ok else "[실패]", label, detail])
