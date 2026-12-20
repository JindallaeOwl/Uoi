@tool
extends Node3D
## 캐릭터 확인용 씬 (Godot 에디터에서 열어 두는 용도).
## character_model.gd / character_paint.gd가 바뀌면 0.5초 안에 저절로 다시 만든다.
## 오른쪽에 레퍼런스 이미지(ref/char_front.png)를 같은 크기로 세워 둔다.
## 인스펙터의 스위치로 머리카락만·몸만 볼 수 있다.

const MODEL_PATH := "res://scenes/player/character_model.gd"
const PAINT_PATH := "res://scenes/player/character_paint.gd"
const REF_PATH := "res://ref/char_front.png"
const REF_PX := 0.0013825 # 레퍼런스 1픽셀 = 몇 m (tools/compare.gd와 같은 값)

@export var show_body := true:
	set(v):
		show_body = v
		_dirty = true
@export var show_hair := true:
	set(v):
		show_hair = v
		_dirty = true
@export var show_pack := false:
	set(v):
		show_pack = v
		_dirty = true
@export var textured := true: ## 끄면 회색 (형태만 보기)
	set(v):
		textured = v
		_dirty = true
@export var show_reference := true:
	set(v):
		show_reference = v
		if _ref:
			_ref.visible = v
@export var rebuild_now := false: ## 눌러서 강제로 다시 만들기
	set(v):
		_dirty = true

var _model: Node3D
var _ref: Sprite3D
var _stamp := {}
var _timer := 0.0
var _dirty := true


func _ready() -> void:
	_setup_stage()


func _process(delta: float) -> void:
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		for p in [MODEL_PATH, PAINT_PATH]:
			var t := FileAccess.get_modified_time(p)
			if _stamp.get(p, 0) != t:
				_stamp[p] = t
				_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()


func _rebuild() -> void:
	if _model:
		_model.free()
		_model = null
	# 디스크에서 바뀐 스크립트를 다시 읽는다 (그리는 쪽 먼저)
	for p in [PAINT_PATH, MODEL_PATH]:
		var s: GDScript = load(p)
		s.source_code = FileAccess.get_file_as_string(p)
		var err := s.reload(true)
		if err != OK:
			push_warning("캐릭터 스크립트 오류: %s" % p)
			return
	var model_script: GDScript = load(MODEL_PATH)
	var mats: Array
	if textured:
		var img: Image = load(PAINT_PATH).new().bake()
		img.generate_mipmaps()
		mats = model_script.make_materials(ImageTexture.create_from_image(img))
	else:
		var gray := StandardMaterial3D.new()
		gray.albedo_color = Color(0.82, 0.82, 0.82)
		gray.roughness = 1.0
		var hair := gray.duplicate()
		hair.albedo_color = Color(0.72, 0.72, 0.74)
		hair.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats = [gray, hair]
	var m = model_script.new()
	m.name = "Character"
	m.body_material = mats[0]
	m.hair_material = mats[1]
	m.show_body = show_body
	m.show_hair = show_hair
	m.show_pack = show_pack
	add_child(m)
	_model = m


func _setup_stage() -> void:
	for c in get_children():
		c.free()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.56, 0.56, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.72)
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, PI + 0.5, 0) # 캐릭터 앞-위-왼쪽에서 비춤
	sun.light_energy = 0.75
	add_child(sun)

	# 레퍼런스: 왼쪽 캐릭터 부분만 잘라서, 모델 오른쪽(정면에서 볼 때)에 같은 크기로 세운다
	_ref = Sprite3D.new()
	_ref.name = "Reference"
	if FileAccess.file_exists(REF_PATH):
		_ref.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(REF_PATH)))
	_ref.region_enabled = true
	_ref.region_rect = Rect2(125, 110, 320, 940)
	_ref.pixel_size = REF_PX
	_ref.shaded = false
	_ref.double_sided = true
	_ref.rotation.y = PI # 캐릭터처럼 -Z 쪽에서 보이게
	_ref.position = Vector3(0.53, (1010.0 - 580.0) * REF_PX, 0)
	_ref.visible = show_reference
	add_child(_ref)
