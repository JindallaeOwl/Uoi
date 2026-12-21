@tool
extends Node3D
## 캐릭터 확인용 씬 (Godot 에디터에서 열어 두는 용도).
## character_model.gd / character_paint.gd가 바뀌면 0.5초 안에 저절로 다시 만든다.
## 텍스처는 구워 둔 아틀라스를 읽는다. 아틀라스가 옛것이면 BAKE_WAIT초 동안 새로 구워지길 기다렸다가,
## 그래도 안 바뀌면 직접 칠한다 (이때만 에디터가 15초쯤 멈춘다).
## 오른쪽에 레퍼런스 이미지(ref/char_front.png)를 같은 크기로 세워 둔다.
## 인스펙터의 스위치로 머리카락만·몸만 볼 수 있다.

const MODEL_PATH := "res://scenes/player/character_model.gd"
const PAINT_PATH := "res://scenes/player/character_paint.gd"
const PACK_PATHS := ["res://scenes/player/backpack_paint.gd", "res://scenes/player/backpack.gd"]
## 레퍼런스 [파일, 잘라 볼 범위(px)]: 정면, 옆, 뒤
const REFS := [
	["res://ref/char_front.png", Rect2(125, 110, 320, 940)],
	["res://ref/char_side_back.png", Rect2(112, 110, 320, 940)],
	["res://ref/char_side_back.png", Rect2(471, 110, 320, 940)],
]
const BAKE_WAIT := 30.0
const STAGE_VERSION := 1 ## 무대(_setup_stage)를 고치면 올린다. 열려 있는 씬도 저절로 다시 차려진다.
const REF_PX := 0.0013825 # 레퍼런스 1픽셀 = 몇 m (tools/compare.gd와 같은 값)

@export var show_body := true:
	set(v):
		show_body = v
		_show_parts()
@export var wear_top := true: ## 나시 입기
	set(v):
		wear_top = v
		_change_clothes("tank", v)
@export var wear_hoodie := true: ## 후드티 입기 (나시보다 먼저)
	set(v):
		wear_hoodie = v
		_change_clothes("hoodie", v)
		if not v and wear_top:
			_change_clothes("tank", true)
@export var wear_bottom := true: ## 반바지 입기
	set(v):
		wear_bottom = v
		_change_clothes("shorts", v)
@export var wear_shoes := true: ## 신발 신기
	set(v):
		wear_shoes = v
		_change_clothes("sneakers", v)
@export var show_hair := true:
	set(v):
		show_hair = v
		_show_parts()
@export var show_pack := false:
	set(v):
		show_pack = v
		_show_parts()
@export var textured := true: ## 끄면 회색 (형태만 보기)
	set(v):
		textured = v
		_dirty = true
@export var show_reference := true:
	set(v):
		show_reference = v
		if _ref:
			_ref.visible = v
@export_enum("정면", "옆", "뒤") var reference_view := 0: ## 어느 쪽 레퍼런스를 세울지
	set(v):
		reference_view = v
		_update_reference()
@export var rebuild_now := false: ## 눌러서 텍스처까지 강제로 다시 만들기 (15초쯤 멈춤)
	set(v):
		_texture = null
		_force_bake = true
		_dirty = true

var _model: Node3D
var _ref: Sprite3D
var _stamp := {}
var _timer := 0.0
var _dirty := true
var _stage := 0
var _texture: ImageTexture ## 지금 쓰는 텍스처
var _texture_stamp := "" ## 그 텍스처를 칠한 코드의 지문
var _force_bake := false
var _stale := 0.0 ## 아틀라스가 옛것인 채로 지난 시간 (초). 0이면 최신


func _process(delta: float) -> void:
	if _stage != STAGE_VERSION:
		_stage = STAGE_VERSION
		_setup_stage()
	_timer += delta
	if _timer > 0.5:
		if _stale > 0.0:
			_stale += _timer
			if _stale > BAKE_WAIT or _saved_stamp() == _stamp_now():
				_dirty = true
		_timer = 0.0
		for r in REFS:
			var rt := FileAccess.get_modified_time(r[0])
			if _stamp.get(r[0], 0) != rt:
				_stamp[r[0]] = rt
				_update_reference()
		for p in [MODEL_PATH, PAINT_PATH] + PACK_PATHS:
			var t := FileAccess.get_modified_time(p)
			if _stamp.get(p, 0) != t:
				_stamp[p] = t
				_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()


## 다시 만들지 않고 보이기만 바꾼다
func _show_parts() -> void:
	if is_instance_valid(_model):
		_model.show_body = show_body
		_model.show_hair = show_hair
		_model.show_pack = show_pack
		_model.update_visibility()


func _saved_stamp() -> String:
	var path: String = load(MODEL_PATH).STAMP_PATH
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _stamp_now() -> String:
	return load(PAINT_PATH).stamp()


func _update_texture() -> void:
	var now := _stamp_now()
	if _texture and _texture_stamp == now and not _force_bake:
		_stale = 0.0
		return
	var fresh := _saved_stamp() == now
	if _force_bake or (not fresh and (_stale > BAKE_WAIT or not FileAccess.file_exists(load(MODEL_PATH).ATLAS_PATH))):
		var img: Image = load(PAINT_PATH).new().bake()
		img.generate_mipmaps()
		_texture = ImageTexture.create_from_image(img)
		_texture_stamp = now
		_stale = 0.0
	else:
		_texture = load(MODEL_PATH).load_atlas()
		_texture_stamp = now if fresh else ""
		_stale = 0.0 if fresh else maxf(_stale, 0.001)
	_force_bake = false


## 모델을 다시 만들지 않고 옷만 입히거나 벗긴다
func _change_clothes(id: String, on: bool) -> void:
	if not is_instance_valid(_model):
		return
	if on:
		_model.wear(id)
	else:
		_model.take_off(_model.CLOTHES[id].slot)


func _rebuild() -> void:
	if _model:
		_model.free()
		_model = null
	# 디스크에서 바뀐 스크립트를 다시 읽는다 (그리는 쪽 먼저)
	for p in PACK_PATHS + [PAINT_PATH, MODEL_PATH]:
		var s: GDScript = load(p)
		s.source_code = FileAccess.get_file_as_string(p)
		var err := s.reload(true)
		if err != OK:
			push_warning("캐릭터 스크립트 오류: %s" % p)
			return
	var model_script: GDScript = load(MODEL_PATH)
	var mats: Array
	if textured:
		_update_texture()
		mats = model_script.make_materials(_texture)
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
	var ids: Array[String] = []
	for k in [["tank", wear_top and not wear_hoodie], ["hoodie", wear_hoodie], ["shorts", wear_bottom], ["sneakers", wear_shoes]]:
		if k[1]:
			ids.append(k[0])
	m.outfit = ids
	m.show_pack = show_pack
	add_child(m)
	_model = m


func _setup_stage() -> void:
	for c in get_children():
		c.free()
	_model = null
	_dirty = true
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
	_ref.region_enabled = true
	_ref.pixel_size = REF_PX
	_ref.shaded = false
	_ref.double_sided = true
	_ref.rotation.y = PI # 캐릭터처럼 -Z 쪽에서 보이게
	_ref.position = Vector3(0.53, (1010.0 - 580.0) * REF_PX, 0)
	_ref.visible = show_reference
	add_child(_ref)
	_update_reference()


func _update_reference() -> void:
	if not is_instance_valid(_ref):
		return
	var r: Array = REFS[reference_view]
	if FileAccess.file_exists(r[0]):
		_ref.texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(r[0])))
	_ref.region_rect = r[1]
