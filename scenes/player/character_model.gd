@tool
class_name CharacterModel
extends Node3D
## 캐릭터 모델 — 소체(기본 속옷 차림의 몸) + 그 위에 입는 옷 + 뼈대(스키닝).
## 옷은 별도 메시이고 소체와 같은 뼈대를 쓴다. 옷을 입으면 그 옷이 가리는 소체 구역은 그리지 않는다 (CLOTHES의 hides).
## 설계: docs/character-art.md
##
## 정점은 아래 _build_* 함수에 좌표로 직접 적는다 (공식으로 만들지 않음).
## 단면(ring)은 오른쪽 절반만 뒤→앞 순서로 적으면 왼쪽은 자동으로 대칭된다.
## 좌표: 미터, 발바닥 중심이 원점, 캐릭터는 -Z(앞)를 본다. 캐릭터의 왼쪽 = -X.
## 키 1.2m. 턱 0.987, 어깨 0.92, 허리 0.767, 나시 밑단 0.64, 무릎 0.385, 신발 위 0.2 (레퍼런스에서 잰 값)
##
## 텍스처: 1024px 아틀라스 한 장 (CharacterPaint가 그림). 부위별 영역은 R_* 상수.
## 관 모양 부위의 UV: u = 둘레 위치(뒤 중앙 0 → 정면 0.5), v = 높이(위가 0).

enum B { ROOT, HIPS, SPINE, CHEST, NECK, HEAD,
	UARM_L, FARM_L, HAND_L, UARM_R, FARM_R, HAND_R,
	THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R,
	KNUCKLE_L, FINGER_L, KNUCKLE_R, FINGER_R }

## [이름, 부모, 전역 위치]
const BONES := [
	["root", -1, Vector3(0, 0, 0)],
	["hips", B.ROOT, Vector3(0, 0.62, 0)],
	["spine", B.HIPS, Vector3(0, 0.7, 0)],
	["chest", B.SPINE, Vector3(0, 0.8, 0)],
	["neck", B.CHEST, Vector3(0, 0.93, 0.012)],
	["head", B.NECK, Vector3(0, 0.985, 0.005)],
	["upper_arm.L", B.CHEST, Vector3(-0.084, 0.9, 0.018)],
	["forearm.L", B.UARM_L, Vector3(-0.1255, 0.735, 0.022)],
	["hand.L", B.FARM_L, Vector3(-0.1635, 0.615, 0.012)],
	["upper_arm.R", B.CHEST, Vector3(0.084, 0.9, 0.018)],
	["forearm.R", B.UARM_R, Vector3(0.1255, 0.735, 0.022)],
	["hand.R", B.FARM_R, Vector3(0.1635, 0.615, 0.012)],
	["thigh.L", B.HIPS, Vector3(-0.05, 0.6, 0)],
	["shin.L", B.THIGH_L, Vector3(-0.0565, 0.385, 0.004)],
	["foot.L", B.SHIN_L, Vector3(-0.057, 0.18, 0.013)],
	["thigh.R", B.HIPS, Vector3(0.05, 0.6, 0)],
	["shin.R", B.THIGH_R, Vector3(0.0565, 0.385, 0.004)],
	["foot.R", B.SHIN_R, Vector3(0.057, 0.18, 0.013)],
	["knuckle.L", B.HAND_L, Vector3(-0.1815, 0.567, 0.01)], # 엄지를 뺀 네 손가락이 함께 굽는다
	["finger.L", B.KNUCKLE_L, Vector3(-0.1845, 0.543, 0.01)],
	["knuckle.R", B.HAND_R, Vector3(0.1815, 0.567, 0.01)],
	["finger.R", B.KNUCKLE_R, Vector3(0.1845, 0.543, 0.01)],
]

const ATLAS_SIZE := Vector2(2048, 2048) ## 왼쪽 1024는 몸·얼굴·머리카락, 오른쪽은 옷 (고해상도)
const ATLAS_PATH := "res://art/character_atlas.png"
const STAMP_PATH := "res://art/character_atlas.stamp" ## 아틀라스를 구운 코드의 지문 (CharacterPaint.stamp)
# 아틀라스 영역 (픽셀)
const R_HEAD := Rect2(0, 1024, 1024, 1024) # 얼굴: 정면에서 평면으로 펼친다 (FACE_PLANE)
const FACE_PLANE := Rect2(-0.125, 1.19, 0.25, 0.25) # x 시작, 위쪽 y, 폭, 높이 (모델 좌표)
const R_HAIR_OUTER := Rect2(0, 0, 1024, 256) # 겉머리 (u: 뒤에서 한 바퀴, v: 높이)
const R_HAIR_INNER := Rect2(0, 256, 512, 128) # 속머리 (u: 정면에서 한 바퀴, v: 높이)
const R_TANK := Rect2(0, 384, 512, 256)
const R_TORSO_UP := Rect2(512, 512, 512, 128) # 소체 가슴·어깨 (높이 0.96~0.825)
const R_TORSO_LOW := Rect2(512, 896, 512, 128) # 소체 배·골반 (높이 0.835~0.565)
const R_FOOT := Rect2(768, 448, 128, 64) # 맨발 (u: 둘레, 높이 0.175~0)
const R_SHORTS := Rect2(512, 384, 256, 128)
const R_NECK := Rect2(768, 384, 128, 64)
const R_HAIR_CAP := Rect2(896, 384, 128, 128) # 머리카락 속면 (v: 높이 1.195~1.075)
const R_LEG := Rect2(0, 640, 256, 384)
const R_ARM := Rect2(256, 640, 256, 384)
const R_SHOE := Rect2(512, 640, 256, 256) # 신발: 옆에서 평면으로 펼친다 (SHOE_PLANE)
const SHOE_PLANE := Rect2(-0.182, 0.229, 0.24, 0.237) # z 시작(앞코), 위쪽 y, 길이, 높이
const R_HOODIE := Rect2(1024, 0, 1024, 512) # 후드티 몸판 (u: 둘레, 높이 0.985~0.445)
const R_SLEEVE := Rect2(1024, 512, 512, 512) # 후드티 소매 (u: 둘레, 높이 0.945~0.575)
const R_HOOD := Rect2(1536, 512, 512, 128) # 등 뒤로 넘긴 모자 (u: 앞 왼쪽 → 뒤 → 앞 오른쪽, v: 단면 둘레)

## 소체 구역. SKIN은 항상 보이고, 나머지는 옷이 가리면 그리지 않는다
enum Zone { SKIN, TORSO, HIPS, THIGH, SHIN, FEET, UPPER_ARM, FOREARM, HAND }

## 옷 목록. slot: 입는 자리 (자리마다 하나만), hides: 입으면 숨길 소체 구역, build: 메시를 만드는 함수
const CLOTHES := {
	"tank": {"slot": "top", "hides": [Zone.TORSO], "build": "_build_tank"},
	"shorts": {"slot": "bottom", "hides": [Zone.HIPS], "build": "_build_shorts"},
	"hoodie": {"slot": "top", "hides": [Zone.TORSO, Zone.UPPER_ARM, Zone.FOREARM], "build": "_build_hoodie"},
	"sneakers": {"slot": "shoes", "hides": [Zone.FEET], "build": "_build_sneakers"},
}

@export var outfit: Array[String] = ["hoodie", "shorts", "sneakers"] ## 처음 입고 있을 옷
@export var body_material: Material
@export_group("후드티 천")
@export_range(0.0, 3.0, 0.05) var fleece_bump := 1.2 ## 기모 결 굴곡의 깊이 (0 끔)
@export_range(0.0, 1.0, 0.01) var fleece_sheen := 0.35 ## 빛 받는 쪽 가장자리의 보송한 빛
@export var cloth_light := true ## 옷 조명: 밝은 쪽을 자르지 않아 부피가 읽힌다 (끄면 피부와 같은 조명)
@export_range(0.0, 1.0, 0.01) var cloth_wrap := 0.08 ## 빛이 등 쪽으로 감싸 도는 정도 (작을수록 명암이 또렷)
@export_range(0.0, 1.0, 0.01) var cloth_floor := 0.25 ## 빛을 등진 면의 밝기
@export_range(0.0, 1.0, 0.01) var cloth_sky_ao := 0.4 ## 아래를 보는 면일수록 어둡게 (위에서 빛을 받는 느낌)
@export_group("")
@export var hair_material: Material
@export var show_body := true
@export var show_hair := true
@export var show_pack := true

var skeleton: Skeleton3D
var worn := {} ## 입고 있는 옷 {자리: 옷 이름}

var _body_mesh: MeshInstance3D
var _hair_mesh: MeshInstance3D
var _body_zones := {} ## {구역: 정점 배열들}. 보이는 구역만 이어 붙여 메시 하나로 그린다
var _clothes := {} ## 만들어 둔 옷 {이름: MeshInstance3D}
var _strap_faces := {} ## 어깨끈을 얹을 옷의 면 {이름: 꼭짓점}. 없으면 그 옷 메시 전체 (소매처럼 끈이 닿지 않는 곳은 뺀다)
var pack_pivot: Backpack ## 배낭 (가슴 뼈에 매달려 흔들린다)


func _ready() -> void:
	build()


func build() -> void:
	if body_material == null or hair_material == null:
		var mats := make_materials()
		body_material = mats[0]
		hair_material = mats[1]

	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for b in BONES:
		skeleton.add_bone(b[0])
	for i in BONES.size():
		var parent: int = BONES[i][1]
		var local: Vector3 = BONES[i][2]
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
			local -= BONES[parent][2]
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, local))
	skeleton.reset_bone_poses()

	var body := Mesher.new()
	_build_legs(body)
	_build_torso(body)
	_build_arms(body)
	_build_head(body)
	_body_zones = body.commit_zones()
	_body_mesh = _add_skinned(null, "Body")
	for id in outfit:
		if CLOTHES.has(id):
			_put_on(id)
	_refresh_body()

	var hair := Mesher.new()
	_build_hair(hair)
	_hair_mesh = _add_skinned(hair.commit(hair_material), "Hair")

	_build_pack()
	update_visibility()


## show_body / show_hair / show_pack을 바꾼 뒤 부른다. 다시 만들지 않고 보이기만 바꾼다
func update_visibility() -> void:
	_body_mesh.visible = show_body
	for slot in worn:
		_clothes[worn[slot]].visible = show_body
	_hair_mesh.visible = show_hair
	pack_pivot.visible = show_pack
	pack_pivot.strap_mesh.visible = show_pack


## 옷을 입는다. 같은 자리에 입고 있던 옷은 벗는다
func wear(id: String) -> void:
	take_off(CLOTHES[id].slot)
	_put_on(id)
	_refresh_body()


## 그 자리의 옷을 벗는다 ("top", "bottom", "shoes")
func take_off(slot: String) -> void:
	if worn.has(slot):
		_clothes[worn[slot]].visible = false
		worn.erase(slot)
		_refresh_body()


func _put_on(id: String) -> void:
	var slot: String = CLOTHES[id].slot
	if worn.has(slot) and worn[slot] != id:
		_clothes[worn[slot]].visible = false
	if not _clothes.has(id):
		var m := Mesher.new()
		call(CLOTHES[id].build, m)
		_clothes[id] = _add_skinned(m.commit(_cloth_material(id)), id.capitalize())
	_clothes[id].visible = show_body
	worn[CLOTHES[id].slot] = id


## 옷마다 쓸 재질. 기모 옷은 몸 재질에 결과 가장자리 빛을 켠 사본
func _cloth_material(id: String) -> Material:
	if id != "hoodie" or not body_material is ShaderMaterial:
		return body_material
	var mat: ShaderMaterial = body_material.duplicate()
	mat.set_shader_parameter("fleece", fleece_bump)
	mat.set_shader_parameter("fleece_sheen", fleece_sheen)
	mat.set_shader_parameter("cloth_light", 1.0 if cloth_light else 0.0)
	mat.set_shader_parameter("cloth_wrap", cloth_wrap)
	mat.set_shader_parameter("cloth_floor", cloth_floor)
	mat.set_shader_parameter("sky_ao", cloth_sky_ao)
	return mat


## 옷에 가려지지 않은 구역만 모아 소체 메시를 다시 만든다
func _refresh_body() -> void:
	var hidden := []
	for slot in worn:
		hidden += CLOTHES[worn[slot]].hides
	var out := []
	for zone in _body_zones:
		if zone in hidden:
			continue
		var a: Array = _body_zones[zone]
		if out.is_empty():
			out = a.duplicate()
		else:
			for i in a.size():
				if a[i] != null:
					out[i] = out[i] + a[i]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, body_material)
	_body_mesh.mesh = mesh


func _add_skinned(mesh: ArrayMesh, n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skeleton.create_skin_from_rest_transforms()
	return mi


# ================================================================ 재질

const SHADER_CODE := """
shader_type spatial;
render_mode specular_disabled%s;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 shadow_tint : source_color = vec3(0.9, 0.78, 0.76);
uniform float wrap = 0.4;
uniform float light_cap = 0.75; // 햇빛이 강한 곳에서도 칠한 색이 하얗게 날아가지 않게
uniform float shade_level = 0.83; // 햇빛을 등진 면의 밝기
uniform float shadow_lift = 0.8; // 그늘 밝기 (명암은 텍스처가 주로 맡으므로 조명 그늘은 얕게)
uniform float fleece = 0.0; // 기모 천 (0 끔). 결 굴곡의 깊이 배수
uniform float fleece_sheen = 0.0; // 빛 받는 쪽 가장자리의 보송한 빛
uniform float cloth_light = 0.0; // 1이면 옷 조명: 밝은 쪽을 자르지 않고 명암을 단계적으로 (부피가 읽히게)
uniform float cloth_wrap = 0.25; // 옷 조명: 빛이 등 쪽으로 감싸 도는 정도
uniform float cloth_floor = 0.5; // 옷 조명: 빛을 등진 면의 밝기
uniform float sky_ao = 0.0; // 아래를 보는 면일수록 주변광을 덜 받는다 (위에서 빛을 받는 느낌)
varying vec3 rest; // 차렷 자세 때의 위치. 결이 움직이는 천에 붙어 있게 한다

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// 한 겹의 결: 화면에서 촘촘해지면(멀리서) 흐려져 지글거리지 않는다
float grain(vec3 q, float amp) {
	float fade = 1.0 - smoothstep(0.25, 0.7, length(fwidth(q)));
	return (vnoise(q) - 0.5) * amp * fade;
}

void vertex() {
	rest = CUSTOM0.xyz;
}

void fragment() {
	ALBEDO = texture(atlas, UV).rgb;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (fleece > 0.0) {
		// 기모 결: 1cm 남짓한 보송한 덩어리 + 3~4mm의 잔 보풀. 높이(m)의 화면 미분으로 법선을 기울인다
		float h = grain(rest * 90.0, 0.0006) + grain(rest * 270.0 + 7.3, 0.00035) + grain(rest * 30.0 + 3.1, 0.0009);
		h *= fleece;
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - g);
		ALBEDO *= 1.0 + h * 45.0; // 솟은 털은 조금 밝게, 골은 조금 어둡게
	}
	if (sky_ao > 0.0) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		AO = mix(1.0 - sky_ao, 1.0, up * 0.5 + 0.5);
		AO_LIGHT_AFFECT = 0.0;
	}
}

// 손칠 느낌: 그늘을 검게 하지 않고 따뜻하고 옅은 색으로 옮긴다
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-wrap, 0.9, ndl) * ATTENUATION;
	vec3 shade = mix(shadow_tint, vec3(1.0), shadow_lift);
	if (cloth_light > 0.0) {
		// 옷: 감싸기를 좁히고 밝은 쪽을 평평하게 자르지 않아 정면에서 옆으로 갈수록 차츰 어두워진다. 그늘 색은 따뜻하게
		// 햇빛 세기 한도(light_cap)는 전체 밝기에만 걸어 명암 단계는 그대로 둔다
		float d = clamp((ndl + cloth_wrap) / (1.0 + cloth_wrap), 0.0, 1.0) * ATTENUATION;
		vec3 cs = mix(shadow_tint, vec3(1.0), 0.55) * cloth_floor;
		DIFFUSE_LIGHT += mix(cs, vec3(1.0), d) * min(LIGHT_COLOR / PI, vec3(light_cap));
	} else {
		DIFFUSE_LIGHT += mix(shade * shade_level, vec3(1.0), lit) * min(LIGHT_COLOR / PI, vec3(light_cap));
	}
	// 기모의 보송한 가장자리 빛: 비스듬히 보이는 면이 빛을 받으면 털끝이 밝게 뜬다
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += rim * fleece_sheen * smoothstep(-0.2, 0.6, ndl) * ATTENUATION * min(LIGHT_COLOR / PI, vec3(light_cap));
}
"""


## [몸 재질, 머리카락 재질(양면)]
static func make_materials(tex: Texture2D = null) -> Array:
	if tex == null:
		tex = load_atlas()
	var out := []
	for cull in ["", ", cull_disabled"]:
		var sh := Shader.new()
		sh.code = SHADER_CODE % cull
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("atlas", tex)
		if cull != "":
			m.set_shader_parameter("shadow_tint", Color(0.94, 0.84, 0.76)) # 머리카락 그늘은 보라 대신 갈색으로
			m.set_shader_parameter("shadow_lift", 0.9)
			m.set_shader_parameter("shade_level", 0.8)
		out.append(m)
	return out


## 저장된 아틀라스를 읽는다. 없으면 바로 그린다 (tools/bake_atlas.gd로 미리 구워 두면 빠름).
static func load_atlas() -> Texture2D:
	var img: Image
	if FileAccess.file_exists(ATLAS_PATH):
		img = Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	else:
		img = CharacterPaint.new().bake()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func region_uv(r: Rect2) -> Rect2:
	var q := r.grow(-3.0) # 가장자리에서 옆 영역 색이 번져 이음선이 생기지 않게
	return Rect2(q.position / ATLAS_SIZE, q.size / ATLAS_SIZE)


# ================================================================ 다리 + 신발
# 수치는 레퍼런스(ref/char_front.png, char_side_back.png)에서 픽셀로 잰 값. 1px = 0.0013825m, 바닥 y = 1010px.
# 모든 관은 아래 → 위 순서로 쌓는다 (반대로 쌓으면 면이 안팎으로 뒤집힌다).

## [높이, 중심 x, 중심 z, 옆 반지름, 앞 반지름, 뒤 반지름, 허벅지 뼈 비중]
const LEG := [
	[0.16, 0.057, 0.013, 0.018, 0.02, 0.02, 0.0],
	[0.2, 0.057, 0.013, 0.0185, 0.021, 0.021, 0.0],
	[0.23, 0.0568, 0.013, 0.0195, 0.023, 0.024, 0.0],
	[0.263, 0.0568, 0.0125, 0.0221, 0.025, 0.028, 0.0],
	[0.318, 0.056, 0.0105, 0.0242, 0.028, 0.03, 0.05],
	[0.36, 0.056, 0.006, 0.0242, 0.029, 0.028, 0.3],
	[0.4, 0.0565, 0.001, 0.0249, 0.031, 0.029, 0.75],
	[0.442, 0.0546, -0.001, 0.0283, 0.034, 0.034, 1.0],
	[0.484, 0.053, 0.0, 0.0325, 0.039, 0.039, 1.0],
	[0.53, 0.0515, 0.0, 0.036, 0.044, 0.043, 1.0],
	[0.575, 0.051, 0.0, 0.039, 0.047, 0.046, 1.0],
	[0.585, 0.051, 0.0, 0.0393, 0.0468, 0.0468, 1.0], # 여기서 골반으로 이어진다 (_build_hips)
]
## 신발 [높이, 뒤꿈치 z, 앞코 z, 뒤꿈치 반폭, 발볼 바깥, 발볼 안쪽, 앞코 반폭].
## 레퍼런스는 발끝으로 선 자세라서, 밑창이 바닥에 닿도록 돌린 뒤 잰 값이다 (shoe_ref_point).
const SHOE := [
	[0.0, 0.0475, -0.16, 0.032, 0.047, 0.036, 0.0245],
	[0.0115, 0.049, -0.174, 0.0346, 0.0505, 0.0385, 0.0265],
	[0.018, 0.048, -0.172, 0.0338, 0.0492, 0.0378, 0.0262],
	[0.045, 0.0478, -0.161, 0.0335, 0.048, 0.037, 0.0258],
	[0.073, 0.0475, -0.146, 0.032, 0.046, 0.036, 0.0245],
	[0.084, 0.0465, -0.124, 0.0315, 0.0445, 0.035, 0.024],
	[0.1, 0.045, -0.101, 0.031, 0.0425, 0.034, 0.0215],
	[0.131, 0.042, -0.074, 0.0305, 0.0375, 0.0325, 0.018],
	[0.163, 0.0398, -0.049, 0.0295, 0.0325, 0.03, 0.0155],
	[0.181, 0.0385, -0.036, 0.0278, 0.0272, 0.0265, 0.0185],
	[0.1915, 0.0365, -0.027, 0.0262, 0.0255, 0.025, 0.018],
	[0.1925, 0.033, -0.019, 0.0222, 0.022, 0.0215, 0.015],
]


## 신발의 (z, 높이)를 레퍼런스 옆 그림의 px로 바꾼다. 신발 무늬를 그 그림의 좌표로 칠하는 데 쓴다
static func shoe_ref_point(z: float, y: float) -> Vector2:
	var up := y / 0.0013825 if y < 0.069 else 50.0 + (y - 0.069) / 0.00188
	var along := 155.0 - (0.049 - z - maxf(up - 30.0, 0.0) * 0.00039) / 0.0013825
	return Vector2(184.0 + along * 0.937 - up * 0.349, 1037.0 - along * 0.349 - up * 0.937)

## 맨발 [높이, 뒤꿈치 z, 발끝 z, 뒤꿈치 반폭, 발볼 바깥, 발볼 안쪽, 발끝 반폭]. 위로 LEG에 이어진다
const FOOT := [
	[0.0, 0.033, -0.108, 0.017, 0.027, 0.024, 0.017],
	[0.006, 0.039, -0.116, 0.0215, 0.031, 0.028, 0.021],
	[0.014, 0.04, -0.115, 0.022, 0.031, 0.028, 0.02],
	[0.024, 0.039, -0.1, 0.0215, 0.029, 0.026, 0.018],
	[0.036, 0.0365, -0.074, 0.021, 0.0265, 0.024, 0.017],
	[0.05, 0.034, -0.048, 0.02, 0.0235, 0.022, 0.016],
	[0.068, 0.032, -0.026, 0.019, 0.02, 0.019, 0.0145],
	[0.1, 0.032, -0.01, 0.0175, 0.0175, 0.0175, 0.0175],
]


## 소체: 다리와 맨발
func _build_legs(m: Mesher) -> void:
	m.zones = [[0.185, Zone.FEET], [0.385, Zone.SHIN], [0.585, Zone.THIGH], [9.0, Zone.HIPS]]
	_legs = []
	for s: float in [-1.0, 1.0]:
		var thigh := B.THIGH_L if s < 0 else B.THIGH_R
		var shin := B.SHIN_L if s < 0 else B.SHIN_R
		var foot := B.FOOT_L if s < 0 else B.FOOT_R
		# 발바닥부터 허벅지 위까지 한 덩어리
		var rings := []
		for k in FOOT:
			var r := Ring.new()
			r.w = _mix_w(foot, shin, smoothstep(0.07, 0.17, k[0]))
			var sharp := lerpf(0.6, 1.0, smoothstep(0.03, 0.1, k[0])) # 발은 네모지게, 발목은 둥글게
			for n in 16:
				var a := TAU * n / 16
				var q := 0.5 - 0.5 * cos(a) # 0 뒤꿈치, 1 발끝
				var ball: float = k[4] if s * sin(a) > 0.0 else k[5]
				var wide := lerpf(lerpf(k[3], ball, smoothstep(0.15, 0.62, q)), k[6], smoothstep(0.65, 1.0, q))
				r.p.append(Vector3(s * 0.057 + signf(sin(a)) * pow(absf(sin(a)), sharp) * wide, k[0], lerpf(k[1], k[2], q)))
			rings.append(r)
		for k in LEG:
			var w := _mix_w(foot, shin, smoothstep(0.07, 0.17, k[0])) if k[0] < 0.17 else _mix_w(shin, thigh, k[6])
			rings.append(_oval(Vector3(s * k[1], k[0], k[2]), Vector3.UP, k[3], k[4], k[5], 16, w))
		_legs.append(_smooth(rings, 2, 3))


## 옷: 운동화
func _build_sneakers(m: Mesher) -> void:
	for s: float in [-1.0, 1.0]:
		var foot := B.FOOT_L if s < 0 else B.FOOT_R
		m.side_plane = true
		var shoe := []
		for k in SHOE:
			var heel: float = k[1]
			var toe: float = k[2]
			var r := Ring.new()
			r.w = {foot: 1.0}
			# 뒤꿈치 → 바깥쪽 발볼 → 앞코 → 안쪽 (x는 바깥이 +)
			# 아래쪽은 발볼이 앞에 있고 앞코까지 곧게 좁아진다 (위에서 보면 육각형).
			# 발등부터는 가장 넓은 곳이 뒤로 물러나서, 정면에서도 끈 양옆으로 천이 보인다.
			var up := smoothstep(0.03, 0.085, k[0])
			var wide := lerpf(0.6, 0.4, up)
			var mid := lerpf(0.82, 0.74, up)
			var bevel := lerpf(0.4, 0.5, up)
			var tip := lerpf(0.95, 0.72, up)
			for q in [[0.0, 0.0], [k[3] * 0.8, 0.025], [k[3], 0.12], [lerpf(k[3], k[4], 0.6), wide * 0.6], [k[4], wide], [lerpf(k[6], k[4], bevel), mid], [k[6] * tip, 0.985], [0.0, 1.0],
					[-k[6] * tip, 0.985], [-lerpf(k[6], k[5], bevel), mid], [-k[5], wide], [-lerpf(k[3], k[5], 0.6), wide * 0.6], [-k[3], 0.12], [-k[3] * 0.8, 0.025]]:
				r.p.append(Vector3(s * (0.0585 + q[0]), k[0], lerpf(heel, toe, q[1])))
			if s < 0.0:
				r.p.reverse()
			shoe.append(r)
		m.tube(_smooth(shoe, 3, 2), Vector3(s * 0.0585, 0.0, -0.04), Vector3(s * 0.0575, 0.185, 0.012), R_SHOE)
		# 혀: 발목 앞으로 솟아 다리를 감싸듯 휜 판 [높이, z, 반폭, 두께]
		var tongue := []
		for k in [[0.16, -0.036, 0.0185, 0.0065], [0.18, -0.0315, 0.0192, 0.0062], [0.2, -0.0275, 0.0195, 0.0056], [0.216, -0.0255, 0.0188, 0.005], [0.2215, -0.025, 0.0172, 0.003]]:
			var r := _oval(Vector3(s * 0.0575, k[0], k[1]), Vector3.UP, k[2], k[3], k[3], 16, {foot: 1.0})
			for q in r.p.size():
				var bend: float = (r.p[q].x - s * 0.0575) / 0.019
				r.p[q].z += bend * bend * 0.011
			tongue.append(r)
		m.tube(_smooth(tongue, 1, 3), null, Vector3(s * 0.0575, 0.222, -0.0235), R_SHOE)
		m.side_plane = false

# ================================================================ 몸통 (반바지 + 나시 + 목)

## 나시와 어깨 윗부분 [높이, 반폭, 앞 깊이, 뒤 깊이]. 밑단이 넓게 퍼진 A라인. 텍스처를 칠할 때도 쓴다.
const TANK := [
	[0.65, 0.089, 0.057, 0.064], # 밑단 안쪽으로 접힌 부분
	[0.64, 0.0985, 0.066, 0.072],
	[0.657, 0.0972, 0.065, 0.0705],
	[0.691, 0.0865, 0.061, 0.058],
	[0.733, 0.0735, 0.0567, 0.044],
	[0.767, 0.0664, 0.0567, 0.04],
	[0.802, 0.067, 0.0575, 0.043],
	[0.83, 0.0698, 0.066, 0.0482],
	[0.857, 0.0718, 0.0715, 0.0528],
	[0.878, 0.0735, 0.0615, 0.0567],
	[0.899, 0.0745, 0.046, 0.0586],
	[0.92, 0.0742, 0.031, 0.0575],
	# 어깨선: 어깨 끝에서 목까지 완만하게 올라간다
	[0.9355, 0.0725, 0.0245, 0.053],
	[0.9455, 0.0668, 0.0197, 0.0475],
	[0.9525, 0.0545, 0.0169, 0.042],
	[0.9585, 0.0378, 0.0152, 0.0368],
	# 목: 앞선은 위로 갈수록 살짝 앞으로 나오고 뒷선은 거의 수직
	[0.9645, 0.0245, 0.0146, 0.0328],
	[0.972, 0.0178, 0.0148, 0.0305],
	[0.985, 0.0167, 0.0162, 0.0298],
	[1.005, 0.0167, 0.0185, 0.0297],
	[1.02, 0.0167, 0.0185, 0.0297], # 머리 속에 묻히는 끝
]


## 소체 몸통 [높이, 반폭, 앞 깊이, 뒤 깊이]. 가슴 위부터는 TANK와 같은 값을 쓴다
const TORSO := [
	[0.625, 0.0885, 0.045, 0.053], # 여기서 양다리로 갈라진다
	[0.655, 0.0845, 0.0465, 0.0515],
	[0.691, 0.0738, 0.048, 0.0455],
	[0.733, 0.0655, 0.049, 0.039],
	[0.767, 0.0628, 0.05, 0.0365],
	[0.802, 0.0638, 0.0525, 0.04],
	[0.83, 0.067, 0.059, 0.0455],
	[0.857, 0.0698, 0.065, 0.051],
]
## 팔 구멍: 몸통 단면 48점 중 [시작, 끝] (오른쪽. 왼쪽은 대칭), TANK 단면 번호 [아래, 위]
const ARM_HOLE := [9, 15, 8, 13]
const ARMPIT := 0.8535 ## 나시 팔 트임의 맨 아래 높이. 팔 구멍(0.857)보다 조금 낮다
const CLOTH := 0.0016 ## 옷이 살에서 떠 있는 거리 (m)


## 몸통 표면의 한 점 (|x|, 높이). u: 둘레 위치, row: TANK의 몇 번째 단면인지 (소수면 그 사이).
## _smooth와 같은 곡선으로 계산하므로 무늬와 메시가 정확히 겹친다. 어깨 위처럼 평평한 곳도 고르게 나뉜다
static func trunk_point(u: float, row: float) -> Vector2:
	var i := clampi(int(row), 0, TANK.size() - 2)
	var pts: Array[Vector2] = []
	for k in 4:
		var r: Array = TANK[clampi(i + k - 1, 0, TANK.size() - 1)]
		var side: float = r[1]
		var mid := side * tank_corner(r[0])
		var xs := [0.0, mid, side, mid, 0.0, -mid, -side, -mid]
		var j := fposmod(u, 1.0) * 8.0
		var n := int(j)
		pts.append(Vector2(cubic_interpolate(xs[n % 8], xs[(n + 1) % 8], xs[(n + 7) % 8], xs[(n + 2) % 8], j - n), r[0]))
	var p := pts[1].cubic_interpolate(pts[2], pts[0], pts[3], row - i)
	return Vector2(absf(p.x), p.y)


## 나시 천이 덮는 범위: 목선 바깥이면서 진동둘레 안쪽 [목선까지 거리, 진동둘레까지 거리] (m). 둘 다 양수면 천.
## 목선은 아래쪽의 완만한 V와, 어깨끈 안쪽의 거의 곧은 선으로 이루어진다 (레퍼런스에서 잰 값)
static func tank_edges(u: float, row: float) -> Vector2:
	var p := trunk_point(u, row)
	var ax := p.x
	var y := p.y
	var back := smoothstep(0.21, 0.29, absf(u - 0.5)) # 0 앞판, 1 뒤판. 어깨 위에서 부드럽게 바뀐다
	var low := lerpf(0.8903 + ax * 0.43, 0.9249 + ax * ax * 4.7, back)
	var strap := lerpf(lerpf(0.0387, 0.0484, clampf((y - 0.907) / 0.047, 0.0, 1.0)), lerpf(0.0405, 0.0465, clampf((y - 0.93) / 0.026, 0.0, 1.0)), back)
	# 진동둘레: 옆선(side)과 겨드랑이 아래(under)를 둥근 모서리로 이은 U자
	var hole := trunk_point(ARM_HOLE[0] / 48.0, row).x + 0.002 + smoothstep(0.943, 0.9465, y) * 0.05 # 팔 구멍을 넘지 않는다
	var side := ax - minf(0.0637, hole)
	if side > 0.0:
		side *= 2.2 # 옆으로 돌아갈수록 x가 조금씩만 늘어서, 표면을 따라 잰 거리에 가깝게 늘린다
	var under := y - ARMPIT
	const ROUND := 0.016
	var skin := ROUND - Vector2(maxf(ROUND - side, 0.0), maxf(ROUND - under, 0.0)).length()
	return Vector2(maxf(low - y, ax - strap), -skin)


## 몸통 단면의 앞·뒤 모서리가 옆으로 나온 정도 (반폭에 대한 비율). 겨드랑이 높이에서는 더 각져서 팔 앞이 옆을 본다
static func tank_corner(y: float) -> float:
	return lerpf(0.72, 0.86, smoothstep(0.85, 0.895, y) * smoothstep(0.97, 0.95, y))


## 몸통 단면. 목으로 갈수록 납작한 모양에서 둥근 모양으로 바뀐다
func _slab(y: float, hw: float, front: float, back: float, w: Dictionary) -> Ring:
	var cz := (back - front) * 0.5
	var r := (back + front) * 0.5
	var t := smoothstep(0.945, 0.975, y)
	var corner := tank_corner(y)
	var fz := lerpf(0.87, 0.62, (corner - 0.72) / 0.14)
	return _ring(y, 0, 0, [Vector2(0, back), Vector2(hw * corner, lerpf(back * 0.86, cz + r * 0.72, t)), Vector2(hw, cz), Vector2(hw * corner, lerpf(-front * fz, cz - r * 0.72, t)), Vector2(0, -front)], true, w)


## 높이마다 [높이, 반폭, 앞, 뒤]인 몸통 단면들을 매끈하게 잇는다. 뼈 비중은 높이로 정해서 옷과 몸이 똑같이 움직인다
func _trunk_rings(rows: Array) -> Array:
	var out := []
	for k in rows:
		var y: float = k[0]
		var w: Dictionary
		if y < 0.7:
			w = _mix_w(B.HIPS, B.SPINE, smoothstep(0.62, 0.75, y))
		elif y < 0.93:
			w = _mix_w(B.SPINE, B.CHEST, smoothstep(0.74, 0.85, y))
		elif y < 0.98:
			w = _mix_w(B.CHEST, B.NECK, smoothstep(0.946, 0.978, y)) # 팔 구멍 위부터
		else:
			w = _mix_w(B.NECK, B.HEAD, smoothstep(0.975, 1.0, y))
		out.append(_slab(y, k[1], k[2], k[3], w))
	return _smooth(out, 6, 3)


## 링들 중 높이가 a~b인 것만. 텍스처 세로 위치는 top~bottom을 0~1로 (링을 나눠 다른 영역에 칠할 때)
func _band(rings: Array, a: float, b: float, top: float, bottom: float) -> Array:
	var out := []
	for r: Ring in rings:
		var y: float = r.p[0].y
		if y > a - 0.0001 and y < b + 0.0001:
			var q := Ring.new()
			q.p = r.p
			q.w = r.w
			q.gaps = r.gaps
			q.v = clampf((top - y) / (top - bottom), 0.0, 1.0)
			out.append(q)
	return out


## 소체: 몸통 맨 아래 단면을 좌우로 갈라 한쪽 다리로 잇는 면. 몸통·다리와 꼭짓점을 공유해서 이음매가 없다.
## 몸통 단면은 48점이다: 바깥 반쪽 25점 + 가랑이를 앞에서 뒤로 건너는 7점 = 다리 단면 32점
func _build_hips(m: Mesher, s: float, leg: Ring) -> void:
	const STEPS := 8
	var base: Ring = _torso[0]
	var above: Ring = _torso[1]
	var rings := []
	for k in STEPS + 1:
		var r := Ring.new()
		r.w = base.w if k == STEPS else _mix_w(B.THIGH_L if s < 0.0 else B.THIGH_R, B.HIPS, smoothstep(0.0, 1.0, float(k) / STEPS))
		r.v = 0.8
		r.p.resize(32)
		rings.append(r)
	for c in 32:
		var i := c if s > 0.0 else (c + 16) % 32 # 안쪽 다리 기준으로 돌린 번호
		var from: Vector3 = leg.p[c]
		var to: Vector3
		var dir: Vector3 # 몸통 쪽 끝에서 면이 올라가는 방향
		var j := (i + 4) % 32 # 0~24: 몸통 반쪽 (오른쪽은 뒤→앞, 왼쪽은 앞→뒤)
		if j <= 24:
			var q := j if s > 0.0 else (j + 24) % 48
			to = base.p[q]
			dir = (above.p[q] - to).normalized()
		else:
			var t := (j - 24) / 8.0
			var a: Vector3 = base.p[24 if s > 0.0 else 0]
			var b: Vector3 = base.p[0 if s > 0.0 else 24]
			to = a.lerp(b, t) + Vector3.DOWN * 0.033 * pow(sin(PI * t), 0.5)
			dir = Vector3(-s, 0.0, 0.0)
		var reach := from.distance_to(to)
		for k in STEPS + 1:
			var t := float(k) / STEPS
			rings[k].p[c] = from if k == 0 else to if k == STEPS else from.bezier_interpolate(from + Vector3.UP * reach * 0.35, to - dir * reach * 0.35, to, t)
	m.tube(rings, null, null, R_TORSO_LOW)


## 소체: 골반부터 목까지 한 덩어리
func _build_torso(m: Mesher) -> void:
	_torso = _trunk_rings(TORSO + TANK.slice(9))
	_arms = [_arm_rings(-1.0), _arm_rings(1.0)]
	for i in range((ARM_HOLE[2] - 1) * 3, (ARM_HOLE[3] - 1) * 3): # TORSO의 단면 번호는 TANK보다 1 작다
		for k in range(ARM_HOLE[0], ARM_HOLE[1]):
			_torso[i].gaps.append_array([k, 47 - k])
	for i in 2:
		m.tube(_band(_legs[i], 0.0, 0.16, 0.175, 0.0), Vector3(0.057 * (i * 2 - 1), 0.0, -0.035), null, R_FOOT)
		m.tube(_band(_legs[i], 0.16, 9.0, 0.62, 0.16), null, null, R_LEG)
		_build_hips(m, i * 2.0 - 1.0, _legs[i][-1])
	m.zones = [[0.675, Zone.HIPS], [0.845, Zone.TORSO], [9.0, Zone.SKIN]]
	m.tube(_band(_torso, 0.0, 0.83, 0.835, 0.565), null, null, R_TORSO_LOW)
	var upper := _torso.slice(18, 43) # TANK의 7(높이 0.83)~15(0.9585)번 단면
	for i in upper.size():
		upper[i].v = 1.0 - float(i) / (upper.size() - 1)
	m.tube(upper, null, null, R_TORSO_UP)
	m.tube(_band(_torso, 0.9585, 9.0, 0.995, 0.93), null, null, R_NECK)


# ================================================================ 옷: 반바지, 나시

func _build_shorts(m: Mesher) -> void:
	# 1) 골반: 양쪽 통 사이를 메우고 허리까지 올라간다. 끝 링들은 허리 안쪽으로 접힌 부분
	var pelvis := []
	for k in [[0.592, 0.045, 0.02, 0.045], [0.612, 0.084, 0.04, 0.0535], [0.64, 0.0895, 0.049, 0.0565], [0.665, 0.0845, 0.0505, 0.0535], [0.682, 0.0795, 0.0512, 0.0505], [0.683, 0.078, 0.0495, 0.049], [0.678, 0.076, 0.047, 0.047]]:
		var r := _slab(k[0], k[1], k[2], k[3], _mix_w(B.HIPS, B.SPINE, smoothstep(0.62, 0.75, k[0])))
		r.v = clampf((0.66 - k[0]) / 0.1, 0.0, 1.0)
		pelvis.append(r)
	m.tube(_smooth(pelvis, 3, 3), Vector3(0, 0.588, 0), null, R_SHORTS)
	# 2) 양쪽 통: 다리를 따라 움직인다. 첫 링은 밑단 안쪽으로 접힌 부분.
	for s: float in [-1.0, 1.0]:
		var thigh := B.THIGH_L if s < 0 else B.THIGH_R
		var legs := []
		for k in [[0.582, 0.052, 0.043, 0.052, 0.6], [0.565, 0.052, 0.049, 0.058, 0.6], [0.57, 0.052, 0.0495, 0.0585, 0.6], [0.605, 0.046, 0.054, 0.058, 0.35], [0.64, 0.038, 0.052, 0.055, 0.1], [0.665, 0.032, 0.044, 0.044, 0.0]]:
			var r := _oval(Vector3(s * k[1], k[0], 0.002), Vector3.UP, k[2], k[3], k[3] + 0.003, 20, _mix_w(B.HIPS, thigh, k[4]))
			r.v = clampf((0.66 - k[0]) / 0.1, 0.0, 1.0)
			legs.append(r)
		m.tube(_smooth(legs, 1, 2), null, null, R_SHORTS)


## 소체 가슴·어깨 표면을 조금 띄운 천. 목선과 진동둘레를 따라 잘라 내고, 자른 자리에 천 두께를 만든다
func _build_tank(m: Mesher) -> void:
	var rings := _trunk_rings(TANK)
	var extra := _torso.size() - rings.size() # 두 표의 단면 수가 다르다
	var last := 0
	var rows := [] # 링마다 꼭짓점 [위치, 법선, u, 단면 번호, 뼈 비중]
	for i in rings.size():
		var r: Ring = rings[i]
		var y: float = r.p[0].y
		if y > 0.9586:
			break
		last = i
		var n := r.p.size()
		if i >= 9: # 소체와 링이 하나씩 짝이 맞는 높이
			var skin: Ring = _torso[i + extra]
			for j in n:
				var nrm := _ring_normal(_torso, i + extra, j)
				r.p[j] += nrm * maxf(nrm.dot(skin.p[j] + nrm * CLOTH - r.p[j]), 0.0)
	for i in last + 1:
		var r: Ring = rings[i]
		var row := []
		for j in r.p.size() + 1:
			var c := j % r.p.size()
			row.append([r.p[c], _ring_normal(rings, i, c), float(j) / r.p.size(), i / 3.0, r.w])
		rows.append(row)
	for i in rows.size() - 1:
		for c in rows[i].size() - 1:
			var quad := [rows[i][c], rows[i + 1][c], rows[i + 1][c + 1], rows[i][c + 1]]
			var near := 99.0
			var far := -99.0
			for v in quad:
				var f := _tank_inside(v)
				near = minf(near, f)
				far = maxf(far, f)
			if far < -0.012:
				continue
			var cuts := 1 if near > 0.012 else 3 # 가장자리만 잘게 나눠 매끈하게 자른다
			for a in cuts:
				for b in cuts:
					var corner := []
					for t in [Vector2(a, b), Vector2(a + 1, b), Vector2(a + 1, b + 1), Vector2(a, b + 1)]:
						corner.append(_mix_vert(_mix_vert(quad[0], quad[1], t.x / cuts), _mix_vert(quad[3], quad[2], t.x / cuts), t.y / cuts))
					_cloth_tri(m, [corner[0], corner[1], corner[2]])
					_cloth_tri(m, [corner[0], corner[2], corner[3]])


func _tank_inside(v: Array) -> float:
	var e := tank_edges(v[2], v[3])
	return minf(e.x, e.y)


func _mix_vert(a: Array, b: Array, t: float) -> Array:
	if t <= 0.0:
		return a
	if t >= 1.0:
		return b
	var w := {}
	for k in a[4]:
		w[k] = a[4][k] * (1.0 - t)
	for k in b[4]:
		w[k] = w.get(k, 0.0) + b[4][k] * t
	return [a[0].lerp(b[0], t), a[1].lerp(b[1], t).normalized(), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t), w]


## 천의 삼각형을 가장자리 선에 맞춰 잘라 넣는다
func _cloth_tri(m: Mesher, tri: Array) -> void:
	var keep := [] # [꼭짓점, 자른 선 위에 있는지]
	for i in 3:
		var a: Array = tri[i]
		var b: Array = tri[(i + 1) % 3]
		var fa := _tank_inside(a)
		var fb := _tank_inside(b)
		if fa >= 0.0:
			keep.append([a, false])
		if (fa >= 0.0) != (fb >= 0.0):
			keep.append([_mix_vert(a, b, fa / (fa - fb)), true])
	if keep.size() < 3:
		return
	var ruv := region_uv(R_TANK)
	var uvs := []
	for k in keep:
		var v: Array = k[0]
		m.normal_fix[v[0]] = v[1]
		uvs.append(ruv.position + ruv.size * Vector2(v[2], 1.0 - v[3] / 15.0))
	for i in range(1, keep.size() - 1):
		m.tri(keep[0][0][0], keep[i][0][0], keep[i + 1][0][0], keep[0][0][4], keep[i][0][4], keep[i + 1][0][4], uvs[0], uvs[i], uvs[i + 1])
	for i in keep.size():
		var j := (i + 1) % keep.size()
		if keep[i][1] and keep[j][1]: # 자른 선: 살 쪽으로 접어 천 두께를 보인다
			var a: Array = keep[i][0]
			var b: Array = keep[j][0]
			var a2: Vector3 = a[0] - a[1] * CLOTH * 1.5
			var b2: Vector3 = b[0] - b[1] * CLOTH * 1.5
			m.normal_fix[a2] = a[1]
			m.normal_fix[b2] = b[1]
			m.tri(b[0], a[0], a2, b[4], a[4], a[4], uvs[j], uvs[i], uvs[i])
			m.tri(b[0], a2, b2, b[4], a[4], b[4], uvs[j], uvs[i], uvs[j])


# ================================================================ 옷: 후드티 (오버핏 집업, 모자는 등 뒤로 넘김)

## 후드티 몸판 [높이, 반폭, 앞 깊이, 뒤 깊이]. 첫 단면은 밑단 안쪽으로 접힌 부분.
## 엉덩이 쪽으로 볼록한 고치 모양. 팔이 몸 옆에 붙어 있어 가로는 크게 넓히지 않고, 넉넉함은 소매와 길이로 낸다. 팔을 내리면 소매 안쪽이 몸판 속으로 조금 들어간다 (일부러 허용: 뒤에서는 배낭이 가린다)
const HOODIE := [
	[0.515, 0.104, 0.064, 0.058],
	[0.488, 0.114, 0.072, 0.064], # 밑단: 허벅지 위쪽. 뒤는 _hem_curve가 더 내린다
	[0.494, 0.116, 0.074, 0.066],
	[0.54, 0.12, 0.08, 0.068], # 밑단 시보리 위. 시보리가 살짝 오므려 그 위가 불룩하다
	[0.556, 0.13, 0.091, 0.072],
	[0.6, 0.132, 0.095, 0.074], # 가장 넓은 곳. 볼륨은 가로보다 앞뒤 두께로 (팔이 몸 옆에 붙어 있으므로)
	[0.65, 0.13, 0.096, 0.073],
	[0.7, 0.125, 0.096, 0.071],
	[0.74, 0.12, 0.095, 0.069], # 앞은 가슴에서 곧게 떨어진다
	[0.775, 0.116, 0.094, 0.068],
	[0.81, 0.113, 0.093, 0.067],
	[0.84, 0.111, 0.093, 0.067],
	[0.865, 0.11, 0.091, 0.068],
	[0.89, 0.108, 0.082, 0.068],
	[0.91, 0.104, 0.069, 0.068],
	[0.928, 0.096, 0.055, 0.065],
	[0.942, 0.083, 0.043, 0.06],
	[0.952, 0.067, 0.034, 0.054],
	[0.961, 0.049, 0.029, 0.047],
	[0.969, 0.036, 0.026, 0.042],
	[0.976, 0.031, 0.025, 0.04], # 목둘레
	[0.975, 0.027, 0.021, 0.036],
	[0.968, 0.026, 0.02, 0.035],
]
## 소매 [x, 높이, z, 두께 반지름, 앞뒤 반지름, 뼈 비중]. 팔(_arm_rings)과 같은 길을 따라 넉넉하게 내려와 손등 절반을 덮는다.
## 첫 단면은 소매 끝 안쪽으로 접힌 부분이고, 끝은 몸판 속으로 들어가 어깨가 내려간 이음선을 만든다
func _sleeve_keys(s: float) -> Array:
	var ua := B.UARM_L if s < 0 else B.UARM_R
	var fa := B.FARM_L if s < 0 else B.FARM_R
	var hd := B.HAND_L if s < 0 else B.HAND_R
	# 손목 아래는 손 방향, 위는 아래팔 방향을 따라 놓는다
	var down := func(y: float) -> float: return 0.1635 + 0.375 * (0.615 - y)
	var up := func(y: float) -> float: return 0.1635 - 0.317 * (y - 0.615)
	return [
		[down.call(0.598), 0.598, 0.012, 0.02, 0.023, {fa: 0.7, hd: 0.3}], # 소매 끝 안쪽으로 접힌 두께
		[down.call(0.588), 0.588, 0.012, 0.026, 0.029, {fa: 0.7, hd: 0.3}], # 끝: 손등 절반을 덮는다
		[down.call(0.596), 0.596, 0.012, 0.0275, 0.03, {fa: 0.75, hd: 0.25}],
		[up.call(0.618), 0.618, 0.013, 0.028, 0.03, {fa: 0.9, hd: 0.1}], # 두껍고 헐렁한 시보리
		[up.call(0.638), 0.638, 0.014, 0.0285, 0.0305, {fa: 1.0}],
		[up.call(0.652), 0.652, 0.015, 0.041, 0.043, {fa: 1.0}], # 시보리 위로 천이 남아 부푼다
		[up.call(0.672), 0.672, 0.016, 0.043, 0.045, {fa: 1.0}],
		[0.1395, 0.7, 0.0185, 0.042, 0.044, {fa: 0.95, ua: 0.05}],
		[0.1275, 0.735, 0.021, 0.042, 0.044, {fa: 0.5, ua: 0.5}], # 굵기가 고른 넓은 팔통
		[0.117, 0.77, 0.021, 0.043, 0.045, {fa: 0.1, ua: 0.9}],
		[0.107, 0.805, 0.0205, 0.044, 0.046, {ua: 1.0}],
		[0.0985, 0.838, 0.0195, 0.045, 0.047, {ua: 1.0}],
		[0.0905, 0.869, 0.0185, 0.046, 0.047, {ua: 0.85, B.CHEST: 0.15}], # 어깨가 둥글게 내려앉는다 (드롭 숄더)
		[0.0825, 0.895, 0.018, 0.043, 0.046, {ua: 0.6, B.CHEST: 0.4}],
		[0.0725, 0.917, 0.018, 0.038, 0.042, {ua: 0.3, B.CHEST: 0.7}],
		[0.058, 0.926, 0.018, 0.031, 0.035, {ua: 0.08, B.CHEST: 0.92}],
		[0.04, 0.928, 0.018, 0.024, 0.028, {B.CHEST: 1.0}],
	]


func _build_hoodie(m: Mesher) -> void:
	m.rest_pos = true
	m.st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var strap := Mesher.new() # 어깨끈이 얹히는 몸판과 모자
	for mm: Mesher in [m, strap]:
		var rings := _trunk_rings(HOODIE)
		for r: Ring in rings:
			r.v = clampf((0.985 - r.p[0].y) / 0.54, 0.0, 1.0)
			_hem_weights(r)
			_hem_curve(r)
		mm.tube(rings, null, null, R_HOODIE)
		_build_hood(mm, rings)
	_strap_faces["hoodie"] = strap.commit_arrays()[Mesh.ARRAY_VERTEX]
	for s: float in [-1.0, 1.0]:
		var keys := _sleeve_keys(s)
		var rings := []
		for i in keys.size():
			var k: Array = keys[i]
			var a: Array = keys[maxi(i - 1, 0)]
			var b: Array = keys[mini(i + 1, keys.size() - 1)]
			if i <= 1: # 접힌 단면은 방향을 소매 끝에 맞춘다
				a = keys[1]
				b = keys[3]
			var up := Vector3(s * (b[0] - a[0]), b[1] - a[1], 0).normalized()
			var r := _oval(Vector3(s * k[0], k[1], k[2]), up, k[3], k[4], k[4], 16, k[5])
			r.v = clampf((0.945 - k[1]) / 0.37, 0.0, 1.0)
			rings.append(r)
		m.tube(_smooth(rings, 2, 2), null, null, R_SLEEVE)


## 허벅지까지 내려온 밑단은 다리를 조금 따라가서, 걸을 때 허벅지가 천을 뚫고 나오지 않는다 (가운데는 골반만 따름)
func _hem_weights(r: Ring) -> void:
	var y: float = r.p[0].y
	if y > 0.62:
		return
	for p in r.p:
		var t := smoothstep(0.62, 0.48, y) * 0.6 * smoothstep(0.01, 0.06, absf(p.x))
		var leg := B.THIGH_L if p.x < 0.0 else B.THIGH_R
		var w := {}
		for k in r.w:
			w[k] = r.w[k] * (1.0 - t)
		if t > 0.0:
			w[leg] = t
		r.pw.append(w)


## 밑단 곡선: 뒤가 앞보다 2cm쯤 더 내려온다 (자로 그은 듯한 수평 밑단을 피함)
func _hem_curve(r: Ring) -> void:
	var y: float = r.p[0].y
	if y > 0.6:
		return
	var t := smoothstep(0.6, 0.48, y)
	for i in r.p.size():
		var p: Vector3 = r.p[i]
		p.y -= 0.02 * t * smoothstep(-0.03, 0.06, p.z)
		r.p[i] = p


## 몸판 링들에서 높이 y, 방향 dir(xz, 길이 1)으로 겉면까지의 거리
func _trunk_radius(rings: Array, dir: Vector2, y: float) -> float:
	var ys := []
	var rs := []
	for r: Ring in rings:
		var ry: float = r.p[0].y
		if not ys.is_empty() and ry <= ys[ys.size() - 1]:
			if ry < 0.95:
				ys.clear() # 밑단 안쪽 접힘은 건너뛴다
				rs.clear()
			else:
				break # 목둘레 안쪽으로 접혀 들어가는 링부터는 끝
		var best := 0.0
		var n := r.p.size()
		for c in n:
			var a := Vector2(r.p[c].x, r.p[c].z)
			var b := Vector2(r.p[(c + 1) % n].x, r.p[(c + 1) % n].z)
			var e := b - a
			var den := dir.x * e.y - dir.y * e.x
			if absf(den) < 1e-9:
				continue
			var t := (a.x * e.y - a.y * e.x) / den # 원점에서 dir 방향으로의 거리
			var k := (a.x * dir.y - a.y * dir.x) / den # 선분 위 위치
			if t > 0.0 and k >= -0.001 and k <= 1.001:
				best = maxf(best, t)
		ys.append(ry)
		rs.append(best)
	if ys.is_empty() or y <= ys[0]:
		return rs[0] if not rs.is_empty() else 0.0
	for i in ys.size() - 1:
		if y <= ys[i + 1]:
			return lerpf(rs[i], rs[i + 1], (y - ys[i]) / (ys[i + 1] - ys[i]))
	return rs[rs.size() - 1]


## 등 뒤로 넘긴 모자: 목둘레를 감싸는 두툼한 천 뭉치. 앞(지퍼 위)에서는 가늘고, 뒤로 갈수록 두꺼워져 등 위에 눕는다
func _build_hood(m: Mesher, body: Array) -> void:
	const ALONG := 36
	const AROUND := 12
	var w := {B.CHEST: 0.55, B.NECK: 0.45}
	var ruv := region_uv(R_HOOD)
	var secs := [] # [단면 중심, 단면 점들]
	for i in ALONG + 1:
		var th := deg_to_rad(lerpf(-160.0, 160.0, float(i) / ALONG)) # 0 = 뒤
		var t := (1.0 + cos(th)) * 0.5 # 1 뒤, 0 앞
		var flat := Vector3(sin(th), 0.0, cos(th))
		var upv := (Vector3.UP * 0.96 - flat * 0.28 * t).normalized() # 뒤에서는 등을 따라 눕는다
		var outv := (flat * 0.96 + Vector3.UP * 0.28 * t).normalized()
		var thick := lerpf(0.0012, 0.013, smoothstep(0.0, 0.45, t)) # 바깥으로 두께 (반). 얇은 천이 겹친 정도. 지퍼 쪽 끝은 납작하게 잦아든다
		var tall := lerpf(0.003, 0.05, pow(smoothstep(0.0, 1.0, t), 0.9)) # 등 쪽으로 넓게 눕는 폭 (반)
		var y := lerpf(0.968, 0.934, t * t)
		var neck := Vector2(0.043, 0.047 if cos(th) > 0.0 else 0.026) # 목둘레 (옆, 앞뒤)
		var c := Vector3(sin(th) * neck.x, y, cos(th) * neck.y + 0.004 * t) + outv * thick * 0.75
		var pts := []
		for k in AROUND:
			var a := TAU * k / AROUND
			pts.append(c + outv * cos(a) * thick + upv * sin(a) * tall)
		# 몸판 속에 묻히지 않게: 가장 깊이 들어간 점이 겉면에 닿을 때까지 바깥으로 민다
		var push := 0.0
		for q: Vector3 in pts:
			var d := Vector2(q.x, q.z)
			if d.length() < 0.001:
				continue
			push = maxf(push, _trunk_radius(body, d.normalized(), q.y) + 0.003 - d.length())
		if push > 0.0:
			c += flat * push
			for q in pts.size():
				pts[q] += flat * push
		secs.append([c, pts])
	for i in ALONG:
		for k in AROUND:
			var k1 := (k + 1) % AROUND
			var u0 := float(i) / ALONG
			var u1 := float(i + 1) / ALONG
			var v0 := float(k) / AROUND
			var v1 := float(k + 1) / AROUND
			var p: Array = [secs[i][1][k], secs[i + 1][1][k], secs[i + 1][1][k1], secs[i][1][k1]]
			var uv: Array = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
			for q in 4:
				uv[q] = ruv.position + ruv.size * uv[q]
			var out: Vector3 = (p[0] + p[2]) * 0.5 - (secs[i][0] + secs[i + 1][0]) * 0.5
			m.tri_out(p[0], p[1], p[2], w, uv[0], uv[1], uv[2], out)
			m.tri_out(p[0], p[2], p[3], w, uv[0], uv[2], uv[3], out)
	for e in [[0, -1.0], [ALONG, 1.0]]: # 양 끝을 막는다
		var sec: Array = secs[e[0]]
		var tip: Vector3 = sec[0]
		var cuv := ruv.position + ruv.size * Vector2(float(e[0]) / ALONG, 0.5)
		for k in AROUND:
			var a: Vector3 = sec[1][k]
			var b: Vector3 = sec[1][(k + 1) % AROUND]
			var nb := secs[mini(maxi(e[0] - int(e[1]), 0), ALONG)][0] as Vector3
			m.tri_out(tip, a, b, w, cuv, cuv, cuv, tip - nb)


# ================================================================ 팔

var _arms := [] ## [왼팔 링들, 오른팔 링들]
var _legs := [] ## [왼다리 링들, 오른다리 링들]
var _skull := [] ## 머리 링들. 머리카락 속면이 이 표면을 덮는다
var _torso := [] ## 소체 몸통 링들. 나시가 이 표면에 맞춰 떠 있는다


## base를 부풀려 limb에 잇는다. 둘 다 부풀리면 면이 겹쳐 경계가 물결치므로 limb는 법선만 섞는다
func _weld_points(m: Mesher, base: Array, limb: Array, width: float, lift := 1.0) -> void:
	var moves := _weld_moves(base, limb, lift, width) + _weld_moves(limb, base, 0.0, width)
	for k in moves:
		var r: Ring = k[0]
		r.p[k[1]] = k[2]
		m.normal_fix[k[2]] = k[3]


## 링들의 점과 법선 [링, 번호, 위치, 법선]. box: 쓸 범위 (|x|, 높이)
func _surface_points(rings: Array, box: Rect2) -> Array:
	var out := []
	for i in range(1, rings.size() - 1):
		var r: Ring = rings[i]
		var n := r.p.size()
		var mid := Vector3.ZERO
		for p in r.p:
			mid += p / n
		for j in n:
			var p := r.p[j]
			if not box.has_point(Vector2(absf(p.x), p.y)):
				continue
			out.append([r, j, p, _ring_normal(rings, i, j, mid)])
	return out


## 링 표면의 바깥쪽 법선
func _ring_normal(rings: Array, i: int, j: int, mid := Vector3.INF) -> Vector3:
	var r: Ring = rings[i]
	var n := r.p.size()
	if mid == Vector3.INF:
		mid = Vector3.ZERO
		for p in r.p:
			mid += p / n
	var nrm: Vector3 = (r.p[(j + 1) % n] - r.p[(j + n - 1) % n]).cross(rings[mini(i + 1, rings.size() - 1)].p[j] - rings[maxi(i - 1, 0)].p[j]).normalized()
	return -nrm if nrm.dot(r.p[j] - mid) < 0.0 else nrm


func _weld_moves(own: Array, other: Array, amount: float, width: float) -> Array:
	var out := []
	var spread := width * width * 0.234 # 상대 면을 이 범위에서 평균 낸다
	for a in own:
		var p: Vector3 = a[2]
		var sum := 0.0
		var dist := 0.0
		var nrm := Vector3.ZERO
		for b in other:
			var v: Vector3 = p - b[2]
			var l := v.length_squared()
			if l < spread * 8.0:
				var w := exp(-l / spread)
				sum += w
				dist += w * v.dot(b[3])
				nrm += w * b[3]
		if sum < 0.002:
			continue
		dist /= sum
		if absf(dist) >= width:
			continue
		var lift := (width - absf(dist)) * (width - absf(dist)) / (4.0 * width) * amount
		var mix := 0.5 - 0.5 * dist / width
		var fade := smoothstep(0.002, 0.1, sum)
		var blended: Vector3 = a[3].lerp(nrm.normalized(), mix * fade).normalized()
		out.append([a[0], a[1], p + blended * lift * fade, blended])
	return out


func _arm_rings(s: float) -> Array:
	var ua := B.UARM_L if s < 0 else B.UARM_R
	var fa := B.FARM_L if s < 0 else B.FARM_R
	var hd := B.HAND_L if s < 0 else B.HAND_R
	# 손등에서 올라와 어깨에서 안쪽으로 휘어 몸통 속으로 들어간다 (A포즈).
	# [x, 높이, z, 두께 반지름, 앞뒤 반지름, 뼈 비중]
	var keys := [
		# 손: 손목에서 바깥으로 벌어지며 앞뒤로 넓어지는 납작한 손등
		[0.1852, 0.554, 0.0104, 0.0042, 0.0215, {hd: 1.0}],
		[0.1843, 0.5655, 0.0104, 0.0067, 0.0245, {hd: 1.0}],
		[0.1785, 0.5834, 0.0104, 0.0088, 0.0238, {hd: 1.0}],
		[0.1705, 0.6014, 0.0106, 0.0098, 0.0195, {hd: 0.95, fa: 0.05}],
		[0.1625, 0.618, 0.0122, 0.011, 0.0148, {fa: 0.55, hd: 0.45}],
		[0.155, 0.638, 0.0145, 0.0135, 0.015, {fa: 1.0}],
		[0.1385, 0.691, 0.0195, 0.017, 0.0182, {fa: 0.95, ua: 0.05}],
		[0.1255, 0.735, 0.022, 0.0182, 0.0188, {fa: 0.5, ua: 0.5}],
		[0.1155, 0.77, 0.0215, 0.018, 0.0192, {fa: 0.1, ua: 0.9}],
		[0.1055, 0.805, 0.0205, 0.0184, 0.0202, {ua: 1.0}],
		[0.0965, 0.838, 0.0195, 0.0194, 0.0218, {ua: 1.0}],
		[0.0885, 0.869, 0.0185, 0.0204, 0.024, {ua: 0.85, B.CHEST: 0.15}],
		[0.0815, 0.895, 0.018, 0.0215, 0.026, {ua: 0.6, B.CHEST: 0.4}],
		[0.0735, 0.918, 0.018, 0.0225, 0.026, {ua: 0.3, B.CHEST: 0.7}],
		[0.06, 0.929, 0.018, 0.021, 0.0235, {ua: 0.08, B.CHEST: 0.92}],
		[0.042, 0.931, 0.018, 0.017, 0.02, {B.CHEST: 1.0}],
	]
	var rings := []
	for i in keys.size():
		var k: Array = keys[i]
		var a: Array = keys[maxi(i - 1, 0)]
		var b: Array = keys[mini(i + 1, keys.size() - 1)]
		var up := Vector3(s * (b[0] - a[0]), b[1] - a[1], 0).normalized() # 팔이 뻗은 방향에 단면을 맞춘다
		var r := _oval(Vector3(s * k[0], k[1], k[2]), up, k[3], k[4], k[4], 21, k[5])
		r.v = clampf((0.945 - k[1]) / 0.44, 0.0, 1.0)
		rings.append(r)
	return _smooth(rings, 2, 3).slice(0, 33) # 겨드랑이 높이(0.859)까지. 그 위는 _build_shoulder가 잇는다


## 몸통의 팔 구멍 테두리(42점)에서 팔 단면(42점)까지 잇는 어깨. 양쪽과 꼭짓점을 공유해서 이음매가 없다
func _build_shoulder(m: Mesher, s: float, arm: Ring) -> void:
	const STEPS := 9
	var c0: int = ARM_HOLE[0]
	var c1: int = ARM_HOLE[1]
	var r0: int = (ARM_HOLE[2] - 1) * 3
	var r1: int = (ARM_HOLE[3] - 1) * 3
	# 테두리를 팔 단면과 같은 순서로 돈다: 뒤 → 위 → 앞 → 아래. 값은 [열, 행]
	var loop := []
	for i in range(r0, r1):
		loop.append(Vector2i(c0, i))
	for i in range(c0, c1):
		loop.append(Vector2i(i, r1))
	for i in range(r1, r0, -1):
		loop.append(Vector2i(c1, i))
	for i in range(c1, c0, -1):
		loop.append(Vector2i(i, r0))
	var n := loop.size()
	var rings := []
	for k in STEPS + 1:
		var r := Ring.new()
		var t := float(k) / STEPS # 0 팔, 1 몸통
		r.w = {}
		for b in arm.w:
			r.w[b] = arm.w[b] * (1.0 - smoothstep(0.0, 1.0, t))
		r.w[B.CHEST] = r.w.get(B.CHEST, 0.0) + smoothstep(0.0, 1.0, t)
		r.v = lerpf(arm.v, 0.03, t)
		r.p.resize(n)
		rings.append(r)
	var down := Vector3(s * 0.28, -0.96, 0.0) # 팔이 뻗은 방향
	var edge := PackedVector3Array() # 테두리 점과, 거기서 면이 뻗어 나갈 방향
	var dirs := PackedVector3Array()
	for i in n:
		var q: Vector2i = loop[(i + 7) % n]
		var into := Vector2i(int(q.x == c0) - int(q.x == c1), int(q.y == r0) - int(q.y == r1)) # 구멍 안쪽을 향한 칸 방향
		var p: Vector3 = _torso[q.y].p[q.x if s > 0.0 else 48 - q.x]
		var prev: Vector3 = _torso[q.y - into.y].p[q.x - into.x if s > 0.0 else 48 - q.x + into.x]
		edge.append(p)
		var high := inverse_lerp(float(r0), float(r1), q.y)
		var toward: Vector3 = arm.p[i if s > 0.0 else (n - i) % n] - p
		dirs.append(((p - prev).normalized() * 0.6 + Vector3(s * lerpf(0.45, 0.75, high), lerpf(0.5, -0.35, smoothstep(0.0, 0.6, high)), clampf(toward.z / 0.012, -1.0, 1.0) * 0.7)).normalized()) # 몸통 면을 잇되 팔 쪽으로 벌린다
	for pass_i in 6: # 구멍 모서리에서 방향이 꺾여 면이 접히지 않게 고른다
		var smooth := dirs.duplicate()
		for i in n:
			smooth[i] = (dirs[i] * 2.0 + dirs[(i + 1) % n] + dirs[(i + n - 1) % n]).normalized()
		dirs = smooth
	for i in n:
		var idx := i if s > 0.0 else (n - i) % n
		var from: Vector3 = arm.p[idx]
		var to := edge[i]
		var reach := from.distance_to(to) * 0.36
		for k in STEPS + 1:
			rings[k].p[idx] = from if k == 0 else to if k == STEPS else from.bezier_interpolate(from - down * reach, to + dirs[i] * reach, to, float(k) / STEPS)
	m.tube(rings, null, null, R_ARM)


func _build_arms(m: Mesher) -> void:
	m.zones = [[0.615, Zone.HAND], [0.735, Zone.FOREARM], [0.87, Zone.UPPER_ARM], [9.0, Zone.SKIN]]
	for s: float in [-1.0, 1.0]:
		var hd := B.HAND_L if s < 0 else B.HAND_R
		var arm: Array = _arms[0 if s < 0.0 else 1]
		var fingers := []
		# 손가락 [뿌리 z, 끝 z, 끝 높이, 마디 x, 끝 x, 굵기]. 검지로 갈수록 안쪽으로 더 굽는다 (레퍼런스에서 잰 값)
		for f in [[-0.0085, -0.0122, 0.5135, 0.1845, 0.1735, 0.0062], [0.0047, 0.0022, 0.508, 0.1855, 0.1775, 0.0064], [0.0175, 0.0158, 0.5135, 0.1862, 0.1812, 0.0061], [0.029, 0.0272, 0.5215, 0.1865, 0.1845, 0.0055]]:
			var y: float = f[2]
			fingers.append(_finger(Vector3(s * 0.1805, 0.58, f[0]), Vector3(s * f[3], lerpf(0.566, y, 0.45), lerpf(f[0], f[1], 0.4)), Vector3(s * f[4], y, f[1]), f[5], hd, 1.0))
			for ring: Ring in fingers[-1]:
				ring.w = _finger_weight(ring.p[0].lerp(ring.p[5], 0.5).y, s)
		# 엄지: 손목 아래에서 몸 쪽 앞으로 갈라져 나온다
		fingers.append(_finger(Vector3(s * 0.1665, 0.612, 0.005), Vector3(s * 0.1622, 0.58, -0.0165), Vector3(s * 0.1635, 0.5535, -0.0243), 0.0064, hd, 1.4))
		var box := Rect2(0.14, 0.548, 0.06, 0.075)
		var limb := []
		for rings in fingers:
			limb += _surface_points(rings, box)
		_weld_points(m, _surface_points(arm, box), limb, 0.007, 0.15)
		m.tube(arm, Vector3(s * 0.1853, 0.552, 0.0104), null, R_ARM)
		_build_shoulder(m, s, arm[-1])
		for rings: Array in fingers:
			var a: Ring = rings[0]
			var tip := Vector3.ZERO
			for p in a.p:
				tip += p / a.p.size()
			m.tube(rings, tip.lerp(tip + (tip - rings[1].p[0].lerp(rings[1].p[5], 0.5)), 0.5), null, R_ARM)


## 손가락 높이에 따라 손등·첫 마디·끝 마디로 나눈 뼈 무게
func _finger_weight(y: float, s: float) -> Dictionary:
	var a := smoothstep(0.575, 0.559, y)
	var b := smoothstep(0.55, 0.536, y)
	if s < 0.0:
		return {B.HAND_L: 1.0 - a, B.KNUCKLE_L: a * (1.0 - b), B.FINGER_L: a * b}
	return {B.HAND_R: 1.0 - a, B.KNUCKLE_R: a * (1.0 - b), B.FINGER_R: a * b}


## 손가락의 링들 (끝 → 뿌리). 마디마다 굽은 방향에 단면을 맞춘다. 뿌리 끝은 손등 속에서 가늘어져 단면이 드러나지 않는다.
## root_k: 손등과 만나는 곳의 굵기 배율
func _finger(root: Vector3, mid: Vector3, tip: Vector3, r: float, bone: int, root_k: float) -> Array:
	var w := {bone: 1.0}
	var line := _curve(PackedVector3Array([tip, mid, root]), 7)
	var last := line.size() - 1
	var rings := []
	for i in line.size():
		var t := float(i) / last # 0 끝, 1 뿌리
		var up := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
		var k := lerpf(0.82, 1.0, smoothstep(0.0, 0.45, t)) * lerpf(1.0, root_k, smoothstep(0.4, 0.75, t)) * lerpf(1.0, 0.45, smoothstep(0.8, 1.0, t))
		var ring := _oval(line[i], up, r * k, r * k, r * k, 10, w)
		ring.v = clampf((0.945 - line[i].y) / 0.44, 0.0, 1.0)
		rings.append(ring)
	# 둥근 손끝
	var dir := (line[0] - line[1]).normalized()
	var cap := _oval(line[0] + dir * r * 0.5, -dir, r * 0.5, r * 0.5, r * 0.5, 10, w)
	cap.v = rings[0].v
	rings.push_front(cap)
	return rings

# ================================================================ 머리

## 얼굴 가운데 옆선. 레퍼런스 옆 그림에서 잰 [세로 px, 가로 px] (이마 → 콧대 → 코끝 → 입 → 턱)
const FACE_PROFILE := [
	[200, 225.5], [215, 224.2], [225, 224.4], [231, 225.5], [236, 227], [241, 228.4], [247, 229], [252, 228.8], [256, 227.3], [259, 225.2],
	[262, 222.3], [264, 220.6], [265.5, 221], [270, 223.7], [276, 226.8], [282, 229.5], [288, 231.8], [292, 233.7], [294.5, 235.4], [296, 237.2],
]


## 정면 턱선. 레퍼런스 정면 그림에서 잰 [높이, 반폭]: 볼 모서리(1.0078)에서 꺾여 턱 끝까지 곧은 V자
const JAW := [[0.988, 0.0065], [0.9895, 0.0088], [0.9955, 0.0185], [1.0078, 0.0443], [1.019, 0.0488], [1.042, 0.0573]]


## 그 높이에서 턱의 반폭. 목록보다 위는 -1 (그대로 둔다)
static func _jaw_width(y: float) -> float:
	for i in JAW.size() - 1:
		if y <= JAW[i + 1][0]:
			return lerpf(JAW[i][1], JAW[i + 1][1], clampf(inverse_lerp(JAW[i][0], JAW[i + 1][0], y), 0.0, 1.0))
	return -1.0


## 그 높이에서 얼굴 가운데 선의 z
static func _face_profile(y: float) -> float:
	var row := 1010.0 - y / 0.0013825
	var last := FACE_PROFILE.size() - 1
	for i in last:
		if row <= FACE_PROFILE[i + 1][0]:
			var t := clampf(inverse_lerp(FACE_PROFILE[i][0], FACE_PROFILE[i + 1][0], row), 0.0, 1.0)
			return (lerpf(FACE_PROFILE[i][1], FACE_PROFILE[i + 1][1], t) - 272.0) * 0.0013825
	return (FACE_PROFILE[last][1] - 272.0) * 0.0013825


func _build_head(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	m.zones = []
	# 조절점 [뒤 중앙, 뒤-옆, 옆, 볼 모서리, 코 옆, 앞 중앙]을 곡면으로 잇는다.
	# 앞면은 좁고 볼에서 뒤로 꺾인다. 옆선은 눈에서 들어가고 코끝에서 나왔다가 턱으로 물러난다.
	m.planar = true
	m.soft_jaw = true
	var face := _smooth([
		# 턱: 넓은 볼 모서리(세로 281px)에서 낮은 V자로 모인다
		_ring(0.988, 0, 0, [Vector2(0, -0.037), Vector2(0.007, -0.038), Vector2(0.01, -0.0415), Vector2(0.0075, -0.0458), Vector2(0.004, -0.0481), Vector2(0, -0.0485)], true, h),
		_ring(0.9955, 0, 0, [Vector2(0, -0.019), Vector2(0.015, -0.022), Vector2(0.021, -0.033), Vector2(0.0175, -0.0445), Vector2(0.008, -0.0523), Vector2(0, -0.0535)], true, h),
		_ring(1.0035, 0, 0, [Vector2(0, 0.0225), Vector2(0.026, 0.012), Vector2(0.0356, -0.0226), Vector2(0.0312, -0.0419), Vector2(0.0135, -0.055), Vector2(0, -0.0571)], true, h), # 뒤통수의 비스듬한 선이 목까지 곧게 이어지게
		_ring(1.0078, 0, 0, [Vector2(0, 0.029), Vector2(0.032, 0.019), Vector2(0.0435, -0.017), Vector2(0.0385, -0.0405), Vector2(0.0165, -0.0565), Vector2(0, -0.059)], true, h),
		_ring(1.019, 0, 0, [Vector2(0, 0.0437), Vector2(0.041, 0.033), Vector2(0.0525, -0.008), Vector2(0.045, -0.044), Vector2(0.0165, -0.0595), Vector2(0, -0.0625)], true, h),
		_ring(1.0314, 0, 0, [Vector2(0, 0.061), Vector2(0.0505, 0.0465), Vector2(0.0595, 0.002), Vector2(0.0455, -0.0465), Vector2(0.0155, -0.0595), Vector2(0, -0.0622)], true, h),
		_ring(1.052, 0, 0, [Vector2(0, 0.0775), Vector2(0.0595, 0.058), Vector2(0.0645, 0.002), Vector2(0.0445, -0.0465), Vector2(0.016, -0.0575), Vector2(0, -0.0595)], true, h),
		# 두상: 민머리 레퍼런스(ref/char_bald.png)에서 잰 값. 이마가 둥글게 나오고 뒤통수가 깊다
		_ring(1.075, 0, 0, [Vector2(0, 0.0885), Vector2(0.064, 0.066), Vector2(0.0695, 0.005), Vector2(0.046, -0.047), Vector2(0.018, -0.062), Vector2(0, -0.0635)], true, h),
		_ring(1.1, 0, 0, [Vector2(0, 0.0905), Vector2(0.066, 0.068), Vector2(0.0728, 0.006), Vector2(0.049, -0.0495), Vector2(0.0205, -0.0695), Vector2(0, -0.0718)], true, h),
		_ring(1.1175, 0, 0, [Vector2(0, 0.0905), Vector2(0.0665, 0.067), Vector2(0.0743, 0.007), Vector2(0.0495, -0.0485), Vector2(0.021, -0.0692), Vector2(0, -0.0722)], true, h),
		_ring(1.135, 0, 0, [Vector2(0, 0.0885), Vector2(0.061, 0.064), Vector2(0.0707, 0.007), Vector2(0.0468, -0.0455), Vector2(0.02, -0.0662), Vector2(0, -0.0706)], true, h),
		_ring(1.158, 0, 0, [Vector2(0, 0.076), Vector2(0.052, 0.057), Vector2(0.0614, 0.008), Vector2(0.0402, -0.0345), Vector2(0.018, -0.052), Vector2(0, -0.0585)], true, h),
		_ring(1.176, 0, 0, [Vector2(0, 0.056), Vector2(0.036, 0.042), Vector2(0.045, 0.009), Vector2(0.029, -0.02), Vector2(0.013, -0.033), Vector2(0, -0.038)], true, h),
		_ring(1.187, 0, 0, [Vector2(0, 0.029), Vector2(0.017, 0.023), Vector2(0.021, 0.009), Vector2(0.014, -0.006), Vector2(0.006, -0.012), Vector2(0, -0.0135)], true, h),
	], 4, 7)
	# 가운데 선을 잰 옆선에 맞춘다. 코는 좁게, 이마·콧대·턱은 넓게 따라 움직인다
	for r: Ring in face:
		var y: float = r.p[0].y
		var jaw := _jaw_width(y)
		if jaw > 0.0:
			var now := 0.0
			for p in r.p:
				now = maxf(now, p.x)
			for i in r.p.size():
				r.p[i].x *= lerpf(jaw / now, 1.0, smoothstep(1.017, 1.04, y)) # 귀 높이에서는 원래 폭으로 이어진다
		if y > 1.12:
			continue
		var dz := (_face_profile(y) - r.p[r.p.size() / 2].z) * smoothstep(1.084, 1.076, y) * smoothstep(0.988, 0.996, y)
		var wide := lerpf(0.0078, 0.02, smoothstep(0.005, 0.018, absf(y - 1.0305)))
		for i in r.p.size():
			if r.p[i].z < -0.03:
				r.p[i].z += dz * exp(-pow(r.p[i].x / wide, 2.0))
	m.tube(face, Vector3(0, 0.9865, -0.043), Vector3(0, 1.1905, 0.008), R_HEAD)
	_skull = face
	m.planar = false
	for s: float in [-1.0, 1.0]:
		_build_ear(m, s)


## 귀 윤곽 [옆 그림의 가로 px, 세로 px]
const EAR := [[279, 246], [279.5, 238], [283, 233], [287, 234.5], [290.5, 240], [292.5, 246], [290.5, 252], [287, 258], [283, 263], [280, 261], [278.5, 254]]

## 귀: 바깥 테두리 → 도톰한 귓바퀴 → 움푹한 안쪽. 뒤로 갈수록 머리에서 떨어져 나온다.
func _build_ear(m: Mesher, s: float) -> void:
	var h := {B.HEAD: 1.0}
	var ruv := region_uv(R_NECK)
	var skin := ruv.position + ruv.size * Vector2(0.5, 0.4) # 목 텍스처에서 옆얼굴과 비슷한 살구색을 빌린다
	var root := ruv.position + ruv.size * Vector2(0.5, 0.34)
	var shade := ruv.position + ruv.size * Vector2(0.5, 0.2)
	var outline := Ring.new()
	for p in EAR:
		outline.p.append(_ref_point(s, 0.0, p[0], p[1]))
	outline = _smooth([outline, outline], 2, 1)[0]
	var mid := _ref_point(s, 0.0, 285.0, 247.0)
	var n := outline.p.size()
	var loops := []
	# [중심에서의 크기, 바깥으로 나온 정도, 색]
	for k in [[0.88, -0.014, skin], [1.0, 0.0015, skin], [0.92, 0.0055, skin], [0.76, 0.0055, skin], [0.54, 0.0025, shade], [0.02, 0.002, shade]]:
		var pts := PackedVector3Array()
		for p in outline.p:
			var q := mid.lerp(p, k[0] * 1.1) + Vector3(0, -0.002, 0)
			q.x = s * (lerpf(0.0585, 0.0635, smoothstep(1.033, 1.055, q.y)) + (q.z - 0.0097) * 0.58 + k[1]) # 아래로 갈수록 턱에 붙는다
			if k[1] < -0.01:
				q.x = s * 0.048 # 뿌리는 머리 속 깊이 묻는다
			pts.append(q)
		loops.append(pts)
	var cols := [root, root, skin, skin, shade, shade]
	for i in loops.size() - 1:
		for j in n:
			var j1 := (j + 1) % n
			var out: Vector3 = Vector3(s, 0, 0) if i > 0 else (loops[1][j] - mid)
			m.tri_out(loops[i][j], loops[i + 1][j], loops[i + 1][j1], h, cols[i], cols[i + 1], cols[i + 1], out)
			m.tri_out(loops[i][j], loops[i + 1][j1], loops[i][j1], h, cols[i], cols[i + 1], cols[i], out)


## 레퍼런스 좌표 → 모델 좌표. x는 정면 그림의 가로 px(왼쪽 반), z는 옆 그림의 가로 px, 높이는 세로 px.
static func _ref_point(s: float, front_px: float, side_px: float, row: float) -> Vector3:
	return Vector3(s * (285.0 - front_px) * 0.0013825, (1010.0 - row) * 0.0013825, (side_px - 272.0) * 0.0013825)

# ================================================================ 머리카락 (두 겹)
# 겉머리: 정수리에서 내려와 들쭉날쭉하게 끝나는 밝은 덮개.
# 속머리: 그 아래로 어깨까지 내려오는 갈색 갈래. 얼굴 앞은 비어 있다.
# 끝선은 [각도(도), 높이] 목록. 0도 = 정면, +90도 = +X쪽(화면 정면에서 왼쪽), 180도 = 뒤.

const HAIR_TOP := 1.2
const HAIR_SPAN := 0.28 ## 텍스처가 덮는 높이 (HAIR_TOP에서 아래로)
## 높이별 굵기 [높이, 비율]. 1.0이면 반폭 0.0965
const HAIR_PROFILE := [
	[1.2, 0.0], [1.194, 0.24], [1.185, 0.48], [1.174, 0.67], [1.16, 0.8], [1.135, 0.895], [1.106, 0.945],
	[1.07, 1.0], [1.04, 0.98], [1.0, 0.955], [0.92, 0.92],
]
## 뒤는 레퍼런스 뒷모습에서 잰 비대칭 갈래 3개. 뒤통수의 골(-160.8도)에서 시작해 한 바퀴 돈다.
const HAIR_OUTER := [
	[-160.8, 1.0604], [-142, 0.994], [-126, 1.066], [-113, 0.939], [-104, 0.98], [-100.5, 1.01], [-100, 1.07], [-90, 1.147], [-86, 1.073], [-66, 1.056], [-52, 1.04],
	[-42.5, 1.0275], [-42.4, 1.145], [41.4, 1.145], [41.5, 1.0275], # 이 사이는 앞머리 갈래(BANGS)가 채운다
	[52, 1.04], [66, 1.056], [86, 1.073], [90, 1.147], [100, 1.07], [100.5, 1.01], [104, 0.98], [113, 0.939], [127.4, 1.0673],
	[143.1, 0.9954], [162.6, 1.0673], [171.6, 0.9995], [180, 1.018], [199.2, 1.0604],
]
## 귀 뒤에서 뒤통수로 이어지는 속머리
const HAIR_INNER := [
	[80, 1.076], [98.5, 1.072], [99.5, 1.03], [104, 0.985], [112.7, 0.944],
	[141.1, 0.994], [155.2, 0.94], [167.8, 0.972], [180, 0.9387], [192.7, 0.972], [204.8, 0.9394], [218.2, 0.994],
	[247.3, 0.9456], [256, 0.985], [260.5, 1.03], [261.5, 1.072], [280, 1.076],
]
## 맨 안쪽의 어두운 머리. 속머리의 깊은 골 사이로만 보인다
const HAIR_DEEP := [
	[110, 1.0], [122, 0.958], [136.6, 0.944], [150, 0.97], [165, 1.0], [195, 1.0], [210, 0.97], [223.4, 0.944], [238, 0.958], [250, 1.0],
]
## 볼 옆으로 내려오는 속머리 [세로 px, 안쪽 모서리의 정면 px와 옆 px, 바깥 모서리의 정면 px와 옆 px]
const SIDE_LOCKS := [
	# 볼을 감싸는 넓은 갈래
	[[230, 246, 252, 227, 274], [250, 246.5, 250, 225.5, 273], [262, 247, 249.5, 225, 271.5], [275, 249, 249, 228, 269], [290, 252.8, 249.5, 231.5, 265.5], [304, 253.5, 250, 235.5, 262], [316, 251, 250.8, 238.3, 259.5], [328, 248, 252.2, 241.2, 257], [341, 244.6, 254.5, 244.4, 254.7]],
	# 그 안쪽에서 갈라져 나온 작은 끝
	[[270, 247.5, 250, 240, 257], [285, 251.3, 250, 245, 256], [298, 257, 250, 249.5, 254.5], [308, 258.6, 250.6, 254, 253], [318, 259, 251.4, 258.8, 251.6]],
	# 귀 바로 앞의 어두운 갈래
	[[205, 228, 271, 226, 284], [236, 225, 269, 224, 281], [250, 226, 267.5, 224.5, 279.5], [265, 228, 266, 226, 276], [285, 233, 263, 230, 271], [300, 236, 260.5, 233, 266], [322, 239, 259, 238.6, 259.6]],
	# 귀 뒤에 붙어 목을 따라 내려가는 그늘진 속머리
	[[205, 242, 279, 234, 298], [235, 242, 281, 232, 301], [250, 242, 282, 231, 302], [265, 242, 284, 230, 303], [285, 242, 290, 229, 304], [300, 241, 296, 229, 305], [314, 238, 301, 230, 306], [328, 233, 306.5, 232.6, 307]],
]
## 갈래마다 쓰는 텍스처 자리 (R_HAIR_INNER의 가로 시작, 폭)
const LOCK_U := [[0.06, 0.14], [0.06, 0.1], [0.78, 0.14], [0.935, 0.05]]
## 앞머리 갈래. 레퍼런스 정면 그림(ref/char_front.png)의 윤곽을 그대로 옮긴 [세로 px, 왼쪽 x px, 오른쪽 x px].
## x가 0이면 옆머리 속으로 파고든다 (이음매를 숨김).
const BANGS := [
	# 화면 왼쪽 옆머리의 안쪽: 휘어진 틈을 따라 나왔다가 눈 바깥에서 아래로 떨어진다
	[[176, 0, 253.5], [190, 0, 254.5], [200, 0, 256.5], [210, 0, 259], [220, 0, 262.5], [229, 0, 266], [236, 0, 268.5], [236.6, 0, 250.5], [247, 0, 251.5], [257, 0, 252.5]],
	# 가운데 큰 갈래: 왼쪽에서 오른쪽 아래로 쓸려 내려와 미간 옆에서 뾰족하게 끝난다
	[[176, 252.5, 281], [190, 255.5, 284], [200, 259.5, 286.5], [210, 263, 289], [220, 268.5, 292], [226, 275, 294], [231, 284, 295.7], [236.5, 296.6, 297.6]],
	# 오른쪽 눈 위 갈래
	[[176, 280, 315], [190, 283, 315], [200, 285.5, 315.5], [212, 289, 316.5], [220, 294.5, 317.3], [227, 300.5, 318], [232, 307, 319]],
	# 화면 오른쪽 옆머리의 안쪽
	[[176, 314, 0], [190, 314.5, 0], [200, 315.5, 0], [212, 318, 0], [222, 320, 0], [232, 320.5, 0], [245, 319.5, 0], [257, 318, 0]],
]


## 그 높이에서 머리카락의 굵기 비율
static func hair_width(y: float) -> float:
	var last := HAIR_PROFILE.size() - 1
	for i in last:
		if y >= HAIR_PROFILE[i + 1][0]:
			var t := inverse_lerp(HAIR_PROFILE[i][0], HAIR_PROFILE[i + 1][0], y)
			return cubic_interpolate(HAIR_PROFILE[i][1], HAIR_PROFILE[i + 1][1], HAIR_PROFILE[maxi(i - 1, 0)][1], HAIR_PROFILE[mini(i + 2, last)][1], t)
	return HAIR_PROFILE[last][1]


## 앞쪽 단면의 둥근 정도. 2면 타원, 1에 가까울수록 앞이 좁고 옆으로 비스듬히 꺾인다
static func _hair_round(deg: float, y: float) -> float:
	return lerpf(1.15, 1.9, smoothstep(1.03, 1.15, y)) if absf(wrapf(deg, -180.0, 180.0)) < 90.0 else 2.0


static func hair_x(deg: float, y: float) -> float:
	var sn := sin(deg_to_rad(deg))
	return signf(sn) * pow(absf(sn), 2.0 / _hair_round(deg, y)) * 0.0965 * hair_width(y)


## 앞쪽에서 x가 되는 각도 (hair_x의 반대)
static func hair_deg(x: float, y: float) -> float:
	return signf(x) * rad_to_deg(asin(pow(clampf(absf(x) / (0.0965 * hair_width(y)), 0.0, 1.0), _hair_round(0.0, y) * 0.5)))


static func _hair_point(deg: float, y: float, k: float) -> Vector3:
	var cs := cos(deg_to_rad(deg))
	# 눈 바깥을 가리는 옆머리 앞선은 옆에서 볼 때 앞으로 나와 있다
	var fwd := 0.0055 * exp(-pow((absf(wrapf(deg, -180.0, 180.0)) - 40.0) / 15.0, 2.0)) * smoothstep(1.12, 1.05, y)
	return Vector3(hair_x(deg, y) * k, y, 0.015 - fwd - signf(cs) * pow(absf(cs), 2.0 / _hair_round(deg, y)) * 0.1 * hair_width(y) * k)


func _build_side_locks(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	var ruv := region_uv(R_HAIR_INNER)
	const COLS := 6
	for s: float in [-1.0, 1.0]:
		for n in SIDE_LOCKS.size():
			var lock: Array = SIDE_LOCKS[n]
			var puff := 0.0 if n == 3 else 0.15
			var inner := PackedVector3Array()
			var outer := PackedVector3Array()
			for r in lock:
				inner.append(_ref_point(s, r[1], r[2], r[0]))
				outer.append(_ref_point(s, r[3], r[4], r[0]))
			inner = _curve(inner, 3)
			outer = _curve(outer, 3)
			var pts := []
			var uvs := []
			for i in inner.size():
				var line := PackedVector3Array()
				var luv := PackedVector2Array()
				var wide := inner[i].distance_to(outer[i])
				for q in COLS + 1:
					var w := float(q) / COLS
					var p := inner[i].lerp(outer[i], w)
					p += Vector3(s * 0.7, 0, -0.7) * sin(w * PI) * wide * puff * smoothstep(1.045, 1.0, p.y) # 아래로 갈수록 바깥으로 도톰하게 (위는 겉머리 속)
					line.append(p)
					luv.append(ruv.position + ruv.size * Vector2(LOCK_U[n][0] + LOCK_U[n][1] * w, (HAIR_TOP - p.y) / HAIR_SPAN))
				pts.append(line)
				uvs.append(luv)
			var out := Vector3(s, 0, -1)
			for i in pts.size() - 1:
				for q in COLS:
					m.tri_out(pts[i][q], pts[i + 1][q], pts[i + 1][q + 1], h, uvs[i][q], uvs[i + 1][q], uvs[i + 1][q + 1], out)
					m.tri_out(pts[i][q], pts[i + 1][q + 1], pts[i][q + 1], h, uvs[i][q], uvs[i + 1][q + 1], uvs[i][q + 1], out)


func _curve(p: PackedVector3Array, k: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := p.size() - 1
	for i in last:
		for j in k:
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, last)], float(j) / k))
	out.append(p[last])
	return out

## 앞머리: 정면 그림의 좌표를 머리 곡면에 붙인다
func _build_bangs(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	var ruv := region_uv(R_HAIR_OUTER)
	const COLS := 8
	for b in BANGS.size():
		var rows: Array = BANGS[b]
		var pts := []
		var uvs := []
		for i in rows.size():
			var steps := 1 if i == rows.size() - 1 or rows[i + 1][0] - rows[i][0] < 1.0 else 3
			for j in steps:
				var t := float(j) / steps
				var nxt: Array = rows[mini(i + 1, rows.size() - 1)]
				var px_y := lerpf(rows[i][0], nxt[0], t)
				var y := (1010.0 - px_y) * 0.0013825
				var ends := []
				for side: int in [1, 2]:
					var d := []
					for k: Array in [rows[i], nxt]:
						if k[side] == 0:
							d.append(46.0 if b == 0 else -46.0)
						else:
							d.append(hair_deg((285.0 - k[side]) * 0.0013825, (1010.0 - k[0]) * 0.0013825))
					ends.append(lerpf(d[0], d[1], t))
				var line := PackedVector3Array()
				var luv := PackedVector2Array()
				for q in COLS + 1:
					var w := float(q) / COLS
					var deg := lerpf(ends[0], ends[1], w)
					# 아래로 갈수록 가운데가 도톰하고 끝은 이마 쪽으로 감긴다
					var k := 1.0 + (sin(w * PI) * 0.045 - 0.015) * smoothstep(180.0, 215.0, px_y) - 0.035 * smoothstep(222.0, 240.0, px_y)
					if absf(deg) > 40.5:
						k -= 0.02 # 옆머리 밑으로 들어가는 부분
					line.append(_hair_point(deg, y, k))
					luv.append(ruv.position + ruv.size * Vector2((deg + 180.0) / 360.0, (HAIR_TOP - y) / HAIR_SPAN))
				pts.append(line)
				uvs.append(luv)
		for r in pts.size() - 1:
			for q in COLS:
				m.tri(pts[r][q + 1], pts[r + 1][q + 1], pts[r + 1][q], h, h, h, uvs[r][q + 1], uvs[r + 1][q + 1], uvs[r + 1][q])
				m.tri(pts[r][q + 1], pts[r + 1][q], pts[r][q], h, h, h, uvs[r][q + 1], uvs[r + 1][q], uvs[r][q])

## 머리카락 속면: 갈래 틈으로 두피 대신 보이는 그늘진 면. 두상보다 0.7mm 떠 있다
func _build_hair_cap(m: Mesher) -> void:
	var cap := []
	for i in _skull.size():
		var src: Ring = _skull[i]
		var y := src.p[0].y
		if y < 1.077:
			continue
		var r := Ring.new()
		r.w = src.w
		r.v = clampf((1.195 - y) / 0.12, 0.0, 1.0)
		for j in src.p.size():
			r.p.append(src.p[j] + _ring_normal(_skull, i, j) * 0.0007)
		cap.append(r)
	m.tube(cap, null, Vector3(0, 1.192, 0.008), R_HAIR_CAP)


func _build_hair(m: Mesher) -> void:
	_build_hair_cap(m)
	_hair_sheet(m, HAIR_DEEP, 1.1, 0.85, 0.03, 6, R_HAIR_INNER, 0.0, 345.0)
	_hair_sheet(m, HAIR_INNER, 1.15, 0.94, 0.07, 10, R_HAIR_INNER, 0.0)
	_hair_sheet(m, HAIR_OUTER, HAIR_TOP, 1.0, 0.07, 18, R_HAIR_OUTER, 180.0)
	_build_bangs(m)
	_build_side_locks(m)


## 끝선의 i번째 점이 갈래 끝에 얼마나 가까운지 (1 = 끝, 0 = 골)
static func _tipness(edge: Array, i: int) -> float:
	var lo: float = edge[i][1]
	var hi: float = lo
	for dir: int in [-1, 1]:
		for up: bool in [true, false]:
			var j := i
			while j + dir >= 0 and j + dir < edge.size() and (edge[j + dir][1] > edge[j][1]) == up and edge[j + dir][1] != edge[j][1]:
				j += dir
			lo = minf(lo, edge[j][1])
			hi = maxf(hi, edge[j][1])
	return 0.5 if hi - lo < 0.001 else (hi - edge[i][1]) / (hi - lo)


## 머리를 감싼 한 장짜리 면. 아래 끝이 edge를 따라 갈라진다. 갈래마다 가운데가 도톰하다.
func _hair_sheet(m: Mesher, edge: Array, top: float, k: float, bulge: float, rows: int, region: Rect2, u_shift: float, u_fixed := -1.0) -> void:
	var h := {B.HEAD: 1.0}
	var ruv := region_uv(region)
	var pts := []
	var uvs := []
	var degs := PackedFloat32Array()
	for i in edge.size():
		var a: Array = edge[i]
		var b: Array = edge[mini(i + 1, edge.size() - 1)]
		var steps := maxi(1, ceili((b[0] - a[0]) / 4.0))
		for j in steps:
			var t := float(j) / steps
			var deg := lerpf(a[0], b[0], t)
			var end := lerpf(a[1], b[1], t)
			# 갈래의 끝(낮은 점)이면 1, 골(높은 점)이면 0
			var tuck := 0.05 # 끝이 안으로 감기는 정도. 뒤통수의 겉갈래는 감기지 않고 살짝 들린다
			if top >= HAIR_TOP:
				tuck *= smoothstep(138.0, 115.0, absf(wrapf(deg, -180.0, 180.0)))
			var tipness := lerpf(_tipness(edge, i), _tipness(edge, mini(i + 1, edge.size() - 1)), t)
			var col := PackedVector3Array()
			var cuv := PackedVector2Array()
			for r in rows + 1:
				var q := float(r) / rows
				var y := top - (top - end) * pow(q, 1.6 if top >= HAIR_TOP else 1.0)
				var puff := (smoothstep(0.0, 1.0, tipness) - 0.6) * bulge * smoothstep(0.4, 0.8, q) - tipness * tuck * smoothstep(0.75, 1.0, q)
				if a[1] == b[1] and i < edge.size() - 1:
					puff = 0.0 # 앞머리 갈래와 매끈하게 이어지는 구간
				col.append(_hair_point(deg, y, k + puff))
				cuv.append(ruv.position + ruv.size * Vector2((deg + u_shift if u_fixed < 0.0 else u_fixed) / 360.0, (HAIR_TOP - y) / HAIR_SPAN))
			pts.append(col)
			uvs.append(cuv)
			degs.append(deg)
	for c in pts.size() - 1:
		# 텍스처의 한 바퀴를 넘어간 칸은 처음으로 되돌린다
		var back := Vector2(ruv.size.x if degs[c] + u_shift >= 359.99 and u_fixed < 0.0 else 0.0, 0.0)
		for r in rows:
			m.tri(pts[c][r], pts[c][r + 1], pts[c + 1][r + 1], h, h, h, uvs[c][r] - back, uvs[c][r + 1] - back, uvs[c + 1][r + 1] - back)
			m.tri(pts[c][r], pts[c + 1][r + 1], pts[c + 1][r], h, h, h, uvs[c][r] - back, uvs[c + 1][r + 1] - back, uvs[c + 1][r] - back)


# ================================================================ 배낭 (가슴 뼈에 붙음, backpack.gd)

func _build_pack() -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "chest"
	skeleton.add_child(att)
	var mat := body_material
	if body_material is ShaderMaterial:
		mat = body_material.duplicate()
		mat.set_shader_parameter("atlas", Backpack.load_texture())
		mat.set_shader_parameter("shadow_tint", Color(0.8, 0.8, 0.88)) # 검은 천의 그늘은 푸르게
	# 어깨끈이 얹힐 표면: 몸통과 지금 입은 윗옷
	var faces := PackedVector3Array()
	faces.append_array(_body_zones[Zone.TORSO][Mesh.ARRAY_VERTEX])
	if worn.has("top"):
		var id: String = worn["top"]
		faces.append_array(_strap_faces[id] if _strap_faces.has(id) else (_clothes[id].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	pack_pivot = Backpack.new()
	pack_pivot.name = "Backpack"
	att.add_child(pack_pivot)
	pack_pivot.build(skeleton, faces, _shoulder_faces(), mat)


## 어깨 위쪽 표면 (어깨끈을 얹는 곳). 어깨 끝은 몸통이 아니라 팔에 속한다
func _shoulder_faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	for zone in _body_zones:
		var v: PackedVector3Array = _body_zones[zone][Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var c := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			if c.y > 0.78 and c.y < 0.975 and absf(c.x) < 0.09:
				out.append_array([v[i], v[i + 1], v[i + 2]])
	return out


# ================================================================ 도우미

## 단면 링. half는 오른쪽 절반(뒤→앞). has_center면 첫·끝 점이 중앙선(x=0) 위에 있다.
## side가 -1이면 좌우를 뒤집는다 (왼쪽 팔다리).
func _ring(y: float, cx: float, cz: float, half: Array, has_center: bool, w: Dictionary, side := 1.0) -> Ring:
	var pts: Array[Vector2] = []
	for p in half:
		pts.append(p)
	var a := 1 if has_center else 0
	var b := half.size() - 1 if has_center else half.size()
	for i in range(b - 1, a - 1, -1):
		pts.append(Vector2(-half[i].x, half[i].y))
	var r := Ring.new()
	r.w = w
	for p in pts:
		r.p.append(Vector3(cx + p.x * side, y, cz + p.y))
	if side < 0.0:
		r.p.reverse() # 좌우를 뒤집으면 감기는 방향도 바뀌므로 되돌린다
	return r


func _scaled_about(pts: Array, k: float, cz: float) -> Array:
	var out := []
	for p in pts:
		out.append(Vector2(p.x * k, cz + (p.y - cz) * k))
	return out


## 타원 단면. up 방향으로 뻗은 관의 한 토막 (up은 xy 평면 안). 점 순서는 _ring과 같다 (뒤 → +x → 앞 → -x).
func _oval(c: Vector3, up: Vector3, rx: float, rz_front: float, rz_back: float, n: int, w: Dictionary) -> Ring:
	var side := Vector3(up.y, -up.x, 0).normalized()
	var r := Ring.new()
	r.w = w
	for j in n:
		var a := TAU * j / n
		var rz := rz_back if cos(a) > 0.0 else rz_front
		r.p.append(c + side * sin(a) * rx + Vector3(0, 0, cos(a) * rz))
	return r


static func _mix_w(a: int, b: int, t: float) -> Dictionary:
	if t <= 0.0:
		return {a: 1.0}
	if t >= 1.0:
		return {b: 1.0}
	return {a: 1.0 - t, b: t}


## 링들을 곡면으로 잇는다 (Catmull-Rom). around: 둘레 분할 배수, along: 길이 분할 배수.
func _smooth(rings: Array, around: int, along: int) -> Array:
	var src := []
	for r: Ring in rings:
		var q := Ring.new()
		q.w = r.w
		q.v = r.v
		var n := r.p.size()
		for c in n:
			for k in around:
				q.p.append(r.p[c].cubic_interpolate(r.p[(c + 1) % n], r.p[(c + n - 1) % n], r.p[(c + 2) % n], float(k) / around))
		src.append(q)
	var out := []
	var last := src.size() - 1
	for i in last:
		var a: Ring = src[maxi(i - 1, 0)]
		var b: Ring = src[i]
		var c: Ring = src[i + 1]
		var d: Ring = src[mini(i + 2, last)]
		for k in along:
			var t := float(k) / along
			var q := Ring.new()
			for j in b.p.size():
				q.p.append(b.p[j].cubic_interpolate(c.p[j], a.p[j], d.p[j], t))
			if b.v >= 0.0:
				q.v = lerpf(b.v, c.v, t)
			for key in b.w:
				q.w[key] = b.w[key] * (1.0 - t)
			if t > 0.0:
				for key in c.w:
					q.w[key] = q.w.get(key, 0.0) + c.w[key] * t
			out.append(q)
	out.append(src[last])
	return out


class Ring:
	var p := PackedVector3Array()
	var w := {}
	var gaps := PackedInt32Array() ## 다음 링과의 사이에서 비워 둘 칸 (팔 구멍)
	var v := -1.0 ## 텍스처 세로 위치 (0 위, 1 아래). 음수면 높이로 계산한다.
	var pw := [] ## 점마다 다른 뼈 비중 (비어 있으면 모두 w)


class Mesher:
	var st := SurfaceTool.new()
	var flat := false ## true면 면마다 법선을 따로 (각진 느낌)
	var zones := [] ## 지금 만드는 부위의 구역 [[이 높이까지, 구역], ...]. 비어 있으면 SKIN
	var tri_zone := PackedInt32Array() ## 삼각형마다 구역
	var normal_fix := {} ## 위치 → 법선. 손가락 뿌리와 나시 천에서 쓴다
	var rest_pos := false ## true면 정점마다 차렷 자세 위치를 CUSTOM0에 담는다 (셰이더의 기모 결)
	var soft_jaw := false ## true면 귀 밑 턱과 목의 조명이 경계 없이 이어진다
	var side_plane := false ## true면 UV를 옆에서 투영으로 (신발용, SHOE_PLANE → R_SHOE)
	var planar := false ## true면 UV를 정면 투영으로 (얼굴용, FACE_PLANE → R_HEAD). 뒤쪽 면은 맨살 한 점.

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## 링들을 이어 관을 만든다. cap_bottom/cap_top: 끝을 닫을 중심점 (null이면 열어 둔다)
	func tube(rings: Array, cap_bottom, cap_top, region: Rect2) -> void:
		var ruv := CharacterModel.region_uv(region)
		var n: int = rings[0].p.size()
		var y0: float = rings[0].p[0].y
		var y1: float = rings[rings.size() - 1].p[0].y
		var uv := func(c: int, r: Ring) -> Vector2:
			var v := r.v if r.v >= 0.0 else clampf(1.0 - (r.p[0].y - y0) / (y1 - y0), 0.0, 1.0)
			return ruv.position + ruv.size * Vector2(float(c) / n, v)
		for i in rings.size() - 1:
			var r0: Ring = rings[i]
			var r1: Ring = rings[i + 1]
			for c in n:
				if c in r0.gaps:
					continue
				var c1 := (c + 1) % n
				var w00: Dictionary = r0.pw[c] if not r0.pw.is_empty() else r0.w
				var w01: Dictionary = r0.pw[c1] if not r0.pw.is_empty() else r0.w
				var w10: Dictionary = r1.pw[c] if not r1.pw.is_empty() else r1.w
				var w11: Dictionary = r1.pw[c1] if not r1.pw.is_empty() else r1.w
				tri(r0.p[c], r1.p[c], r1.p[c1], w00, w10, w11,
					uv.call(c, r0), uv.call(c, r1), uv.call(c + 1, r1))
				tri(r0.p[c], r1.p[c1], r0.p[c1], w00, w11, w01,
					uv.call(c, r0), uv.call(c + 1, r1), uv.call(c + 1, r0))
		if cap_bottom != null:
			var r: Ring = rings[0]
			var cuv := ruv.position + ruv.size * Vector2(0.5, 1.0)
			for c in n:
				tri(cap_bottom, r.p[c], r.p[(c + 1) % n], r.w, r.w, r.w, cuv, uv.call(c, r), uv.call(c + 1, r))
		if cap_top != null:
			var r: Ring = rings[rings.size() - 1]
			var cuv := ruv.position + ruv.size * Vector2(0.5, 0.0)
			for c in n:
				tri(cap_top, r.p[(c + 1) % n], r.p[c], r.w, r.w, r.w, cuv, uv.call(c + 1, r), uv.call(c, r))

	## 열린 띠 (머리카락 판). rows: 위→아래 순서의 점 배열들 (개수 같음)
	func strip(rows: Array, w: Dictionary, region: Rect2) -> void:
		var ruv := CharacterModel.region_uv(region)
		var cols: int = rows[0].size()
		var uv := func(c: int, r: int) -> Vector2:
			return ruv.position + ruv.size * Vector2(float(c) / (cols - 1), float(r) / (rows.size() - 1))
		for i in rows.size() - 1:
			var a: PackedVector3Array = rows[i]
			var b: PackedVector3Array = rows[i + 1]
			for c in cols - 1:
				tri(a[c], b[c], b[c + 1], w, w, w, uv.call(c, i), uv.call(c, i + 1), uv.call(c + 1, i + 1))
				tri(a[c], b[c + 1], a[c + 1], w, w, w, uv.call(c, i), uv.call(c + 1, i + 1), uv.call(c + 1, i))

	## 바깥쪽(out)을 향하도록 점 순서를 알아서 맞추는 삼각형
	func tri_out(a: Vector3, b: Vector3, c: Vector3, w: Dictionary, ua: Vector2, ub: Vector2, uc: Vector2, out: Vector3) -> void:
		if (c - a).cross(b - a).dot(out) >= 0.0:
			tri(a, b, c, w, w, w, ua, ub, uc)
		else:
			tri(a, c, b, w, w, w, ua, uc, ub)

	func tri(a: Vector3, b: Vector3, c: Vector3, wa: Dictionary, wb: Dictionary, wc: Dictionary,
			ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		if a.is_equal_approx(b) or b.is_equal_approx(c) or a.is_equal_approx(c):
			return # 뾰족한 끝에서 생기는 넓이 0 삼각형은 건너뛴다
		if side_plane:
			var sole := maxf(a.y, maxf(b.y, c.y)) < 0.0005 # 바닥면은 텍스처 맨 아래의 밑창 홈 무늬를 쓴다
			ua = _side_uv(a, sole)
			ub = _side_uv(b, sole)
			uc = _side_uv(c, sole)
		if planar:
			var ruv := CharacterModel.region_uv(CharacterModel.R_HEAD)
			var sg := signf(a.x + b.x + c.x)
			ua = _plane_uv(a, sg, ruv)
			ub = _plane_uv(b, sg, ruv)
			uc = _plane_uv(c, sg, ruv)
		var zone := 0
		for z in zones:
			if (a.y + b.y + c.y) / 3.0 < z[0]:
				zone = z[1]
				break
		tri_zone.append(zone)
		_vert(a, wa, ua)
		_vert(b, wb, ub)
		_vert(c, wc, uc)

	func _side_uv(p: Vector3, sole: bool) -> Vector2:
		var ruv := CharacterModel.region_uv(CharacterModel.R_SHOE)
		var sp := CharacterModel.SHOE_PLANE
		var y := -0.005 if sole else p.y
		return ruv.position + ruv.size * Vector2((p.z - sp.position.x) / sp.size.x, (sp.position.y - y) / sp.size.y).clamp(Vector2.ZERO, Vector2.ONE)

	## 옆과 뒤로 갈수록 이목구비가 없는 얼굴 가장자리(x 0.1)의 색으로 이어진다
	func _plane_uv(p: Vector3, sg: float, ruv: Rect2) -> Vector2:
		# 귀 밑에서 턱으로 비스듬히 내려오는 턱선. 그 앞은 밝은 볼, 뒤는 목의 그늘로 부드럽게 바뀐다
		var jaw := 0.006 + (p.y - 1.031) * 0.68
		var side := smoothstep(1.045, 1.028, p.y)
		var under := smoothstep(1.016, 0.993, p.y) # 턱 밑면은 턱 끝부터 목까지 천천히 바뀌어서 목과 만나는 곳에 경계가 없다
		var from := lerpf(lerpf(-0.045, jaw - 0.026, side), -0.054, under)
		var to := lerpf(lerpf(-0.005, jaw + 0.02, side), -0.002, under)
		p.x = lerpf(p.x, sg * 0.1, smoothstep(from, to, p.z))
		var fp := CharacterModel.FACE_PLANE
		var t := Vector2((p.x - fp.position.x) / fp.size.x, (fp.position.y - p.y) / fp.size.y)
		return ruv.position + ruv.size * t.clamp(Vector2.ZERO, Vector2.ONE)

	func _vert(p: Vector3, w: Dictionary, uv: Vector2) -> void:
		var bones := PackedInt32Array([0, 0, 0, 0])
		var weights := PackedFloat32Array([0, 0, 0, 0])
		var i := 0
		for k in w:
			if i < 4:
				bones[i] = k
				weights[i] = w[k]
				i += 1
		st.set_smooth_group(-1 if flat else 0)
		if rest_pos:
			st.set_custom(0, Color(p.x, p.y, p.z))
		st.set_uv(uv)
		st.set_bones(bones)
		st.set_weights(weights)
		st.add_vertex(p)

	func commit(mat: Material) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var flags := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if rest_pos else 0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, commit_arrays(), [], {}, flags)
		mesh.surface_set_material(0, mat)
		return mesh

	## 구역별로 나눈 정점 배열 {구역: 배열들}. 법선은 나누기 전에 구해서 구역 경계에서 조명이 끊기지 않는다
	func commit_zones() -> Dictionary:
		var arrays := commit_arrays()
		var picks := {}
		for t in tri_zone.size():
			if not picks.has(tri_zone[t]):
				picks[tri_zone[t]] = PackedInt32Array()
			picks[tri_zone[t]].append(t)
		var out := {}
		for zone in picks:
			var part := []
			part.resize(Mesh.ARRAY_MAX)
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				var step: int = 12 if k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] else 3
				var src = arrays[k]
				var dst = src.slice(0, 0)
				for t: int in picks[zone]:
					dst.append_array(src.slice(t * step, t * step + step))
				part[k] = dst
			out[zone] = part
		return out

	func commit_arrays() -> Array:
		st.generate_normals()
		if not soft_jaw and normal_fix.is_empty():
			return st.commit_to_arrays()
		# 귀 밑 턱: 밑면이 꺾여도 목처럼 옆을 보는 면으로 조명을 받게 법선을 눕힌다
		var arrays := st.commit_to_arrays()
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in pos.size():
			var p := pos[i]
			if normal_fix.has(p):
				nrm[i] = normal_fix[p]
				continue
			if not soft_jaw or p.y < 0.95 or p.y > 1.045 or absf(p.x) > 0.07:
				continue
			# 볼 모서리에서 꺾이는 자리의 가로 경계를 흐린다
			var cheek := smoothstep(0.984, 0.995, p.y) * smoothstep(1.035, 1.016, p.y) * smoothstep(0.008, 0.022, absf(p.x))
			nrm[i].y *= 1.0 - 0.85 * cheek
			nrm[i] = nrm[i].normalized()
			var from := lerpf(-0.034, -0.014, smoothstep(0.993, 0.984, p.y)) # 목은 앞쪽을 그대로 둔다
			var t := smoothstep(from, from + 0.022, p.z) * smoothstep(1.045, 1.015, p.y) * smoothstep(0.95, 0.965, p.y)
			var side := Vector3(p.x, 0.0, (p.z - 0.002) * 0.2)
			if t > 0.0 and side.length() > 0.004:
				nrm[i] = nrm[i].lerp(side.normalized(), t).normalized()
		arrays[Mesh.ARRAY_NORMAL] = nrm
		return arrays
