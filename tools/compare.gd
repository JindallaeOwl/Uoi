extends Node
## 레퍼런스 비교 이미지 만들기.
## 실행: <console.exe> --path . res://tools/compare.tscn -- --out=C:/경로/compare.png
## 기본: 정면·옆·뒤를 [레퍼런스 | 모델] 쌍으로 같은 배율로 붙이고, 기준 높이에 빨간 선을 긋는다.
## --head: 머리만 확대해서 같은 비교.  --gray: 텍스처 없이 형태만.
## --body / --torso / --shoulder / --joint / --chin / --skull / --hand / --hip / --ankle / --shoe / --face: 모델만 여러 각도로 (배낭 포함).
## --outfit=tank,shorts,sneakers: 입힐 옷을 고른다 (--outfit= 이면 소체만). --no-pack: 배낭 빼기.
## --shoe-front: 신발 정면을 레퍼런스와 같은 기울기로 비교.
## 재질 실험: --cloth (옷 조명), --sky-ao=0.35 (옷의 아래 보는 면 주변광 줄이기), --shadow-lift=0.3 (캐릭터 셰이더의 그늘 밝기), --ssao (틈새 그늘 켜기), --standard (Godot 기본 재질로 바꿔 그리기)

const REF_FRONT := "res://ref/char_front.png"
const REF_SIDE_BACK := "res://ref/char_side_back.png"
const PX := 0.0013825 ## 레퍼런스 1픽셀 = 몇 m
const GROUND := 1010.0 ## 레퍼런스에서 바닥 높이 (px)
const GUIDES := [1.2, 1.07, 0.987, 0.92, 0.767, 0.64, 0.565, 0.385, 0.2] # 정수리, 머리 최대 폭, 턱, 어깨, 허리, 나시 밑단, 반바지 밑단, 무릎, 신발 위

var _vp: SubViewport
var _cam: Camera3D
var _args := OS.get_cmdline_user_args()


func _ready() -> void:
	_vp = SubViewport.new()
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
	if "--ssao" in _args:
		env.ssao_enabled = true
		env.ssao_radius = 0.12 # 캐릭터가 1.2m로 작아서 반경도 작게
		env.ssao_intensity = 2.5
		env.ssao_power = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, PI + 0.5, 0) # 앞-위-왼쪽에서 비춤
	sun.light_energy = 0.75
	_vp.add_child(sun)

	var model = load("res://scenes/player/character_model.gd").new()
	if "--gray" in _args:
		var gray := StandardMaterial3D.new()
		gray.albedo_color = Color(0.82, 0.82, 0.82)
		gray.roughness = 1.0
		var hair := gray.duplicate()
		hair.albedo_color = Color(0.72, 0.72, 0.74)
		hair.cull_mode = BaseMaterial3D.CULL_DISABLED
		model.body_material = gray
		model.hair_material = hair

	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT

	var views := {"--pack": [0.5, 0.74, [PI, 2.3, PI * 0.5, 0.75, 0.0]], "--face": [0.34, 1.06, [0.0, 0.6, PI * 0.5]], "--body": [1.28, 0.6, [0.0, 0.7, PI * 0.5, PI]], "--torso": [0.56, 0.72, [0.0, 0.7, PI]], "--hand": [0.2, 0.56, [0.0, 0.7, PI * 0.5, 2.3, PI], -0.17], "--shoe": [0.46, 0.14, [0.0, 0.7, PI * 0.5, 2.3, PI]], "--hip": [0.26, 0.6, [0.0, 0.7, PI * 0.5, 2.3, PI]], "--ankle": [0.3, 0.12, [0.0, 0.7, PI * 0.5, 2.3, PI]], "--skull": [0.34, 1.09, [0.0, 0.7, PI * 0.5, 2.3, PI]], "--chin": [0.17, 1.0, [0.0, 0.6, PI * 0.5, 2.3]], "--joint": [0.13, 0.9, [0.0, 0.7, PI * 0.5, 2.3, PI], 0.075], "--shoulder": [0.22, 0.89, [0.0, 0.7, PI * 0.5, 2.3, PI]]}
	var view := ""
	for k in views:
		if k in _args:
			view = k
	model.show_hair = not "--no-hair" in _args
	model.show_pack = view != "" and not "--no-pack" in _args
	for arg in _args:
		if arg.begins_with("--outfit="): # 입힐 옷 (쉼표로 구분, 비우면 소체만)
			var ids: Array[String] = []
			ids.assign(arg.trim_prefix("--outfit=").split(",", false))
			model.outfit = ids
	_vp.add_child(model)
	_swap_materials(model)
	_vp.add_child(_cam)
	_cam.current = true
	if "--shoe-front" in _args:
		await _run_shoe_front()
	elif view != "":
		await _run_views(views[view][0], views[view][1], views[view][2], views[view][3] if views[view].size() > 3 else 0.0)
	elif "--head" in _args:
		await _run_compare(Rect2(0, 130, 190, 225), 2.6)
	else:
		await _run_compare(Rect2(0, 110, 300, 940), 1.0)
	get_tree().quit()


## area: 레퍼런스에서 잘라 볼 범위 (x는 무시하고 캐릭터 중심에 맞춘다). zoom: 확대 배율
func _run_compare(area: Rect2, zoom: float) -> void:
	var w := int(area.size.x * zoom)
	var h := int(area.size.y * zoom)
	_vp.size = Vector2i(w, h)
	_cam.size = area.size.y * PX
	var y := (GROUND - area.get_center().y) * PX
	var out := Image.create(w * 6, h, false, Image.FORMAT_RGBA8)
	# [레퍼런스 파일, 캐릭터 중심 x(px), 보는 각도]
	var panels := [[REF_FRONT, 285, 0.0], [REF_SIDE_BACK, 272, PI * 0.5], [REF_SIDE_BACK, 631, PI]]
	for i in panels.size():
		var ref := Image.load_from_file(ProjectSettings.globalize_path(panels[i][0]))
		ref.convert(Image.FORMAT_RGBA8)
		var crop := ref.get_region(Rect2i(int(panels[i][1] - area.size.x * 0.5), int(area.position.y), int(area.size.x), int(area.size.y)))
		crop.resize(w, h, Image.INTERPOLATE_CUBIC)
		_look(panels[i][2], y)
		out.blit_rect(crop, Rect2i(0, 0, w, h), Vector2i(w * i * 2, 0))
		out.blit_rect(await _grab(), Rect2i(0, 0, w, h), Vector2i(w * (i * 2 + 1), 0))
	for g in GUIDES:
		var py := int((GROUND - g / PX - area.position.y) * zoom)
		if py >= 0 and py < h:
			for x in range(0, w * 6, 6):
				for k in 2:
					out.set_pixel(x + k, py, Color(0.9, 0.2, 0.2))
	_save(out)


## 신발 정면. 레퍼런스는 발끝을 20.4° 내린 자세라서 모델도 그만큼 위에서 내려다본다.
## [레퍼런스 | 모델 | 모델을 수평으로 본 정면 | 게임 카메라처럼 비스듬히]
func _run_shoe_front() -> void:
	var area := Rect2(188, 845, 100, 200)
	var zoom := 4.0
	var size := Vector2i(area.size * zoom)
	_vp.size = size
	_cam.size = area.size.y * PX
	var out := Image.create(size.x * 4, size.y, false, Image.FORMAT_RGBA8)
	var ref := Image.load_from_file(ProjectSettings.globalize_path(REF_FRONT))
	ref.convert(Image.FORMAT_RGBA8)
	ref = ref.get_region(Rect2i(area))
	ref.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	out.blit_rect(ref, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	var i := 1
	for a in [[0.0, 0.356], [0.0, 0.0], [0.7, 0.356]]:
		var dir := Vector3(0, 0, 1).rotated(Vector3.RIGHT, -a[1]).rotated(Vector3.UP, PI + a[0])
		# 레퍼런스 945행이 화면 가운데 오도록
		_cam.position = Vector3(0.0625, 0.083, -0.05) + dir * 3.0
		_cam.rotation = Vector3(-a[1], PI + a[0], 0)
		out.blit_rect(await _grab(), Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
		i += 1
	_save(out)


func _run_views(size: float, y: float, yaws: Array, x := 0.0) -> void:
	var w := 513
	var h := 630
	_vp.size = Vector2i(w, h)
	_cam.size = size
	var out := Image.create(w * yaws.size(), h, false, Image.FORMAT_RGBA8)
	for i in yaws.size():
		_look(yaws[i], y)
		for arg in _args:
			if arg.begins_with("--pitch="): # 위에서 내려다보는 각도 (도)
				var a := deg_to_rad(float(arg.trim_prefix("--pitch=")))
				_cam.position = Vector3(-sin(yaws[i]) * cos(a), sin(a), -cos(yaws[i]) * cos(a)) * 5.0 + Vector3(0, y, 0)
				_cam.rotation.x = -a
		_cam.position.x += x
		out.blit_rect(await _grab(), Rect2i(0, 0, w, h), Vector2i(w * i, 0))
	_save(out)


## yaw 0 = 정면, PI/2 = 옆, PI = 뒤
func _look(yaw: float, y: float) -> void:
	_cam.position = Vector3(-sin(yaw) * 5.0, y, -cos(yaw) * 5.0)
	_cam.rotation = Vector3(0, PI + yaw, 0)


func _save(out: Image) -> void:
	var path := "user://compare.png"
	for arg in _args:
		if arg.begins_with("--out="):
			path = arg.trim_prefix("--out=")
	out.save_png(path)
	print("compare saved: ", path)


func _grab() -> Image:
	for i in 6:
		await get_tree().process_frame
		RenderingServer.force_draw(false) # 창을 숨기고 실행해도 그려지게
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## 재질 실험: 모델 안 모든 메시의 재질을 고친다
func _swap_materials(node: Node) -> void:
	var lift := -1.0
	for arg in _args:
		if arg.begins_with("--shadow-lift="):
			lift = float(arg.trim_prefix("--shadow-lift="))
	var std := "--standard" in _args
	var cloth := "--cloth" in _args
	var sky := 0.0
	for arg in _args:
		if arg.begins_with("--sky-ao="):
			sky = float(arg.trim_prefix("--sky-ao="))
	if lift < 0.0 and not std and not cloth and sky <= 0.0:
		return
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if not m is ShaderMaterial:
				continue
			if std:
				var sm := StandardMaterial3D.new()
				sm.albedo_texture = m.get_shader_parameter("atlas")
				sm.roughness = 0.9
				sm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(i, sm)
			else:
				var c: ShaderMaterial = m.duplicate()
				if lift >= 0.0:
					c.set_shader_parameter("shadow_lift", lift)
				var is_cloth: bool = float(m.get_shader_parameter("fleece")) > 0.0
				if cloth and is_cloth:
					c.set_shader_parameter("cloth_light", 1.0)
					if "--cloth-strong" in _args: # 그늘을 더 어둡게, 감싸기를 좁게
						c.set_shader_parameter("cloth_wrap", 0.08)
						c.set_shader_parameter("cloth_floor", 0.25)
				if sky > 0.0 and is_cloth:
					c.set_shader_parameter("sky_ao", sky)
				mi.set_surface_override_material(i, c)
