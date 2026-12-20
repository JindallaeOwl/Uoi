extends Node
## 레퍼런스 비교 이미지 만들기.
## 실행: <console.exe> --path . res://tools/compare.tscn -- --out=C:/경로/compare.png
## 결과: [레퍼런스 | 정면 | 옆면] 을 나란히 붙이고, 기준 높이에 빨간 선을 긋는다.
## 레퍼런스 왼쪽 캐릭터의 키(약 507px)와 발 위치(y=592)에 모델 크기를 맞춘다.

const REF_PATH := "res://ref/reference_char.png"
const W := 513
const H := 630
const FOOT_PX := 592.0
const HEIGHT_PX := 507.0
const MODEL_H := 1.2
const GUIDES := [1.2, 0.95, 0.905, 0.59, 0.36, 0.17] # 머리끝, 턱, 어깨, 가랑이, 무릎, 신발 위

var _vp: SubViewport
var _cam: Camera3D


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.56, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.72)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, PI + 0.5, 0) # 앞-위-왼쪽에서 비춤
	sun.light_energy = 0.9
	_vp.add_child(sun)

	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.82, 0.82, 0.82)
	gray.roughness = 1.0
	var hair := gray.duplicate()
	hair.albedo_color = Color(0.72, 0.72, 0.74)
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model = load("res://scenes/player/character_model.gd").new()
	if "--gray" in OS.get_cmdline_user_args():
		model.body_material = gray
		model.hair_material = hair
	_vp.add_child(model)

	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.size = H / HEIGHT_PX * MODEL_H
	_vp.add_child(_cam)
	_cam.current = true
	_run()


func _run() -> void:
	if "--face" in OS.get_cmdline_user_args():
		await _run_views(0.34, 1.06, [0.0, 0.6, PI * 0.5])
		return
	if "--body" in OS.get_cmdline_user_args():
		await _run_views(1.28, 0.6, [0.0, 0.7, PI * 0.5, PI])
		return
	if "--torso" in OS.get_cmdline_user_args():
		await _run_views(0.56, 0.72, [0.0, 0.7, PI])
		return
	var center_y := _cam.size * 0.5 - (H - FOOT_PX) / HEIGHT_PX * MODEL_H
	# 정면: 캐릭터가 -Z를 보므로 카메라는 -Z 쪽에서 +Z를 본다
	_cam.position = Vector3(0, center_y, -5)
	_cam.rotation = Vector3(0, PI, 0)
	var front := await _grab()
	# 옆면 (캐릭터의 왼쪽)
	_cam.position = Vector3(-5, center_y, 0)
	_cam.rotation = Vector3(0, -PI * 0.5, 0)
	var side := await _grab()

	var ref := Image.load_from_file(ProjectSettings.globalize_path(REF_PATH))
	ref.convert(Image.FORMAT_RGBA8)
	ref.resize(W, H)
	var out := Image.create(W * 3, H, false, Image.FORMAT_RGBA8)
	out.blit_rect(ref, Rect2i(0, 0, W, H), Vector2i(0, 0))
	out.blit_rect(front, Rect2i(0, 0, W, H), Vector2i(W, 0))
	out.blit_rect(side, Rect2i(0, 0, W, H), Vector2i(W * 2, 0))
	for g in GUIDES:
		var py := int(FOOT_PX - g / MODEL_H * HEIGHT_PX)
		for x in W * 3:
			if x % 6 < 3:
				out.set_pixel(x, py, out.get_pixel(x, py).lerp(Color.RED, 0.6))

	var path := "user://compare.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			path = arg.trim_prefix("--out=")
	out.save_png(path)
	print("compare saved: ", path)
	get_tree().quit()


## 여러 각도로 본 그림 (--face 머리, --torso 몸통, --body 전신). yaws 0 = 정면, PI = 뒤
func _run_views(size: float, y: float, yaws: Array) -> void:
	_cam.size = size
	var out := Image.create(W * yaws.size(), H, false, Image.FORMAT_RGBA8)
	for i in yaws.size():
		var a: float = yaws[i]
		_cam.position = Vector3(-sin(a) * 5.0, y, -cos(a) * 5.0)
		_cam.rotation = Vector3(0, PI + a, 0)
		out.blit_rect(await _grab(), Rect2i(0, 0, W, H), Vector2i(W * i, 0))
	var path := "user://face.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			path = arg.trim_prefix("--out=")
	out.save_png(path)
	print("compare saved: ", path)
	get_tree().quit()


func _grab() -> Image:
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img
