extends Node
## 전역 관리 (autoload "Game").
## - 입력 액션 등록 (키보드 + 게임패드)
## - 마우스 잡기/풀기, 전체화면
## - 개발용 스크린샷: 실행 인자 `-- --screenshot=경로.png`

var _screenshot_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_screenshot_path = arg.trim_prefix("--screenshot=")
		elif arg.begins_with("--hold="): # 개발용: 입력을 누른 채로 시작 (예: --hold=move_left,run)
			for action in arg.trim_prefix("--hold=").split(","):
				Input.action_press(action)
	if _screenshot_path != "":
		_take_screenshot_and_quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("toggle_fullscreen"):
		var win := get_window()
		if win.mode == Window.MODE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		else:
			win.mode = Window.MODE_FULLSCREEN


func _take_screenshot_and_quit() -> void:
	for i in 90:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(_screenshot_path)
	print("screenshot saved: ", _screenshot_path)
	get_tree().quit()


# ---------------------------------------------------------------- 입력

func _setup_input() -> void:
	_bind("move_forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("move_back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("run", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_bind("sprint", [], [JOY_BUTTON_LEFT_STICK], []) # 키보드는 달리기 키를 두 번 (player.gd)
	_bind("jump", [KEY_SPACE], [JOY_BUTTON_A], [])
	_bind("cam_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_bind("cam_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_bind("cam_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_bind("cam_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_bind("load_down", [KEY_Q], [JOY_BUTTON_DPAD_LEFT], [])
	_bind("load_up", [KEY_E], [JOY_BUTTON_DPAD_RIGHT], [])
	_bind("respawn", [KEY_R], [JOY_BUTTON_BACK], [])
	_bind("toggle_fullscreen", [KEY_F11], [], [])
	_bind("toggle_hud", [KEY_F1], [], [])
	_bind("toggle_gait", [KEY_G], [], []) # 걸음 방식 바꾸기 (키프레임 / 예전)


func _bind(action: StringName, keys: Array, buttons: Array, axes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
