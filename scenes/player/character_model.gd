@tool
class_name CharacterModel
extends Node3D
## 로우폴리 캐릭터 모델 — 하나로 이어진 메시 + 뼈대(스키닝).
## 설계: docs/character-art.md
##
## 정점은 아래 _build_* 함수에 좌표로 직접 적는다 (공식으로 만들지 않음).
## 단면(ring)은 오른쪽 절반만 뒤→앞 순서로 적으면 왼쪽은 자동으로 대칭된다.
## 좌표: 미터, 발바닥 중심이 원점, 캐릭터는 -Z(앞)를 본다. 캐릭터의 왼쪽 = -X.
## 키 1.22m(머리카락 포함) — 턱 0.95, 어깨 0.905, 가랑이 0.59, 무릎 0.36, 신발 위 0.17
##
## 텍스처: 1024px 아틀라스 한 장 (CharacterPaint가 그림). 부위별 영역은 R_* 상수.
## 관 모양 부위의 UV: u = 둘레 위치(뒤 중앙 0 → 정면 0.5), v = 높이(위가 0).

enum B { ROOT, HIPS, SPINE, CHEST, NECK, HEAD,
	UARM_L, FARM_L, HAND_L, UARM_R, FARM_R, HAND_R,
	THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }

## [이름, 부모, 전역 위치]
const BONES := [
	["root", -1, Vector3(0, 0, 0)],
	["hips", B.ROOT, Vector3(0, 0.62, 0)],
	["spine", B.HIPS, Vector3(0, 0.7, 0)],
	["chest", B.SPINE, Vector3(0, 0.8, 0)],
	["neck", B.CHEST, Vector3(0, 0.91, 0)],
	["head", B.NECK, Vector3(0, 0.95, 0)],
	["upper_arm.L", B.CHEST, Vector3(-0.105, 0.885, 0)],
	["forearm.L", B.UARM_L, Vector3(-0.115, 0.685, 0)],
	["hand.L", B.FARM_L, Vector3(-0.118, 0.51, 0)],
	["upper_arm.R", B.CHEST, Vector3(0.105, 0.885, 0)],
	["forearm.R", B.UARM_R, Vector3(0.115, 0.685, 0)],
	["hand.R", B.FARM_R, Vector3(0.118, 0.51, 0)],
	["thigh.L", B.HIPS, Vector3(-0.056, 0.6, 0)],
	["shin.L", B.THIGH_L, Vector3(-0.05, 0.36, 0)],
	["foot.L", B.SHIN_L, Vector3(-0.05, 0.11, 0)],
	["thigh.R", B.HIPS, Vector3(0.056, 0.6, 0)],
	["shin.R", B.THIGH_R, Vector3(0.05, 0.36, 0)],
	["foot.R", B.SHIN_R, Vector3(0.05, 0.11, 0)],
]

const ATLAS_SIZE := Vector2(1024, 2048)
const ATLAS_PATH := "res://art/character_atlas.png"
# 아틀라스 영역 (픽셀)
const R_HEAD := Rect2(0, 1024, 1024, 1024) # 얼굴: 정면에서 평면으로 펼친다 (FACE_PLANE)
const FACE_PLANE := Rect2(-0.125, 1.19, 0.25, 0.25) # x 시작, 위쪽 y, 폭, 높이 (모델 좌표)
const R_HAIR_SHELL := Rect2(512, 0, 512, 192)
const R_HAIR_CURTAIN := Rect2(512, 192, 512, 128)
const R_HAIR_LOCK := Rect2(512, 320, 256, 64) # 좌우 128씩
const R_HAIR_BANG := Rect2(768, 320, 256, 64) # 5갈래, 51씩
const R_TANK := Rect2(0, 384, 512, 256)
const R_SHORTS := Rect2(512, 384, 256, 128)
const R_NECK := Rect2(768, 384, 128, 64)
const R_LEG := Rect2(0, 640, 256, 384)
const R_ARM := Rect2(256, 640, 256, 384)
const R_SHOE := Rect2(512, 640, 256, 192)
const R_PACK := Rect2(768, 640, 256, 256)

@export var body_material: Material
@export var hair_material: Material
@export var show_body := true
@export var show_hair := true
@export var show_pack := true

var skeleton: Skeleton3D
var pack_pivot: Node3D ## 배낭 흔들림 축 (가슴 뼈에 붙어 있음)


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

	if show_body:
		var body := Mesher.new()
		_build_legs(body)
		_build_torso(body)
		_build_arms(body)
		_build_head(body)
		_add_skinned(body.commit(body_material), "Body")

	if show_hair:
		var hair := Mesher.new()
		hair.flat = true
		_build_hair(hair)
		_add_skinned(hair.commit(hair_material), "Hair")

	_build_pack()
	pack_pivot.visible = show_pack


func _add_skinned(mesh: ArrayMesh, n: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skeleton.create_skin_from_rest_transforms()


# ================================================================ 재질

const SHADER_CODE := """
shader_type spatial;
render_mode specular_disabled%s;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 shadow_tint : source_color = vec3(0.6, 0.55, 0.78);
uniform float wrap = 0.4;

void fragment() {
	ALBEDO = texture(atlas, UV).rgb;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}

// 손칠 느낌: 그늘을 검게 하지 않고 보랏빛으로 옮긴다
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-wrap, 0.9, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += mix(shadow_tint * 0.3, vec3(1.0), lit) * LIGHT_COLOR / PI;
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
	return Rect2(r.position / ATLAS_SIZE, r.size / ATLAS_SIZE)


# ================================================================ 다리 + 신발

func _build_legs(m: Mesher) -> void:
	for s in [-1.0, 1.0]:
		var thigh := B.THIGH_L if s < 0 else B.THIGH_R
		var shin := B.SHIN_L if s < 0 else B.SHIN_R
		var foot := B.FOOT_L if s < 0 else B.FOOT_R
		# 다리: 6각 단면, 앞면이 평평하다. [뒤-바깥, 바깥, 앞-바깥]
		m.tube([
			_ring(0.64, s * 0.058, 0.0, [Vector2(0.022, 0.036), Vector2(0.036, 0.0), Vector2(0.022, -0.036)], false, {thigh: 1.0}, s),
			_ring(0.5, s * 0.054, 0.0, [Vector2(0.018, 0.028), Vector2(0.03, 0.0), Vector2(0.018, -0.03)], false, {thigh: 1.0}, s),
			_ring(0.37, s * 0.05, 0.0, [Vector2(0.015, 0.022), Vector2(0.024, 0.0), Vector2(0.016, -0.024)], false, {thigh: 0.5, shin: 0.5}, s),
			_ring(0.3, s * 0.05, 0.004, [Vector2(0.017, 0.027), Vector2(0.025, 0.002), Vector2(0.016, -0.022)], false, {shin: 1.0}, s),
			_ring(0.22, s * 0.049, 0.0, [Vector2(0.014, 0.022), Vector2(0.022, 0.0), Vector2(0.015, -0.02)], false, {shin: 1.0}, s),
			_ring(0.16, s * 0.048, 0.0, [Vector2(0.012, 0.016), Vector2(0.018, 0.0), Vector2(0.012, -0.017)], false, {shin: 1.0}, s),
		], Vector3(s * 0.048, 0.15, 0.0), Vector3(s * 0.058, 0.66, 0.0), R_LEG)

		# 신발: 위에서 본 윤곽을 높이별로 쌓는다. [뒤꿈치 … 앞코]. 폭은 1.3배로 두툼하게, 면은 각지게.
		var w := {foot: 1.0}
		var sole := [Vector2(0, 0.045), Vector2(0.03, 0.04), Vector2(0.036, 0.0), Vector2(0.034, -0.05), Vector2(0.022, -0.078), Vector2(0, -0.085)]
		m.flat = true
		m.tube(_widen([
			_ring(0.0, s * 0.05, 0.0, sole, true, w, s),
			_ring(0.03, s * 0.05, 0.0, _scaled(sole, 1.05), true, w, s), # 밑창 테두리
			_ring(0.045, s * 0.05, 0.0, _scaled(sole, 0.97), true, w, s), # 밑창과 갑피 경계
			_ring(0.09, s * 0.05, 0.0, [Vector2(0, 0.045), Vector2(0.03, 0.035), Vector2(0.034, 0.0), Vector2(0.03, -0.045), Vector2(0.018, -0.065), Vector2(0, -0.07)], true, w, s),
			_ring(0.14, s * 0.05, 0.0, [Vector2(0, 0.04), Vector2(0.028, 0.03), Vector2(0.03, 0.0), Vector2(0.024, -0.025), Vector2(0.014, -0.035), Vector2(0, -0.04)], true, w, s),
			_ring(0.17, s * 0.05, 0.0, [Vector2(0, 0.032), Vector2(0.022, 0.025), Vector2(0.022, 0.0), Vector2(0.018, -0.016), Vector2(0.01, -0.024), Vector2(0, -0.028)], true, w, s),
		], s * 0.05, 1.3), Vector3(s * 0.05, 0.0, -0.01), Vector3(s * 0.05, 0.168, 0.0), R_SHOE)
		m.flat = false


# ================================================================ 몸통 (반바지 + 나시 + 목)

func _build_torso(m: Mesher) -> void:
	var hips := {B.HIPS: 1.0}
	# 반바지: 밑단이 넓고, 가랑이 쪽은 안으로 말려 올라간다. [뒤 중앙 … 앞 중앙]
	m.tube([
		_ring(0.565, 0, 0, [Vector2(0, 0.07), Vector2(0.075, 0.06), Vector2(0.105, 0.0), Vector2(0.075, -0.058), Vector2(0, -0.065)], true, hips),
		_ring(0.62, 0, 0, [Vector2(0, 0.075), Vector2(0.075, 0.062), Vector2(0.098, 0.0), Vector2(0.07, -0.06), Vector2(0, -0.066)], true, hips),
		_ring(0.68, 0, 0, [Vector2(0, 0.06), Vector2(0.06, 0.05), Vector2(0.075, 0.0), Vector2(0.055, -0.05), Vector2(0, -0.055)], true, {B.HIPS: 0.6, B.SPINE: 0.4}),
	], Vector3(0, 0.6, 0.0), null, R_SHORTS)

	# 나시: 밑단이 반바지 위로 살짝 덮인다
	m.tube([
		_ring(0.665, 0, 0, [Vector2(0, 0.063), Vector2(0.063, 0.053), Vector2(0.079, 0.0), Vector2(0.059, -0.053), Vector2(0, -0.058)], true, {B.HIPS: 0.5, B.SPINE: 0.5}),
		_ring(0.74, 0, 0, [Vector2(0, 0.055), Vector2(0.055, 0.047), Vector2(0.068, 0.0), Vector2(0.052, -0.05), Vector2(0, -0.055)], true, {B.SPINE: 1.0}),
		_ring(0.8, 0, 0, [Vector2(0, 0.055), Vector2(0.06, 0.05), Vector2(0.078, 0.0), Vector2(0.062, -0.058), Vector2(0, -0.062)], true, {B.SPINE: 0.5, B.CHEST: 0.5}),
		_ring(0.835, 0, 0, [Vector2(0, 0.055), Vector2(0.062, 0.05), Vector2(0.082, 0.0), Vector2(0.064, -0.066), Vector2(0, -0.06)], true, {B.CHEST: 1.0}),
		_ring(0.88, 0, 0, [Vector2(0, 0.05), Vector2(0.06, 0.045), Vector2(0.088, 0.0), Vector2(0.06, -0.05), Vector2(0, -0.052)], true, {B.CHEST: 1.0}),
		_ring(0.905, 0, 0, [Vector2(0, 0.04), Vector2(0.07, 0.035), Vector2(0.1, 0.0), Vector2(0.07, -0.035), Vector2(0, -0.04)], true, {B.CHEST: 1.0}),
		_ring(0.925, 0, 0, [Vector2(0, 0.03), Vector2(0.03, 0.022), Vector2(0.035, 0.0), Vector2(0.03, -0.022), Vector2(0, -0.028)], true, {B.CHEST: 0.5, B.NECK: 0.5}),
	], null, null, R_TANK)

	# 목
	var neck := [Vector2(0.014, 0.02), Vector2(0.024, 0.0), Vector2(0.014, -0.02)]
	m.tube([
		_ring(0.91, 0, 0, neck, false, {B.CHEST: 0.5, B.NECK: 0.5}),
		_ring(0.975, 0, -0.003, neck, false, {B.NECK: 0.5, B.HEAD: 0.5}),
	], null, null, R_NECK)


# ================================================================ 팔

func _build_arms(m: Mesher) -> void:
	for s in [-1.0, 1.0]:
		var ua := B.UARM_L if s < 0 else B.UARM_R
		var fa := B.FARM_L if s < 0 else B.FARM_R
		var hd := B.HAND_L if s < 0 else B.HAND_R
		# 6각 단면 [뒤-바깥, 바깥, 앞-바깥]
		m.tube([
			_ring(0.905, s * 0.1, 0, [Vector2(0.022, 0.022), Vector2(0.028, 0.0), Vector2(0.022, -0.022)], false, {B.CHEST: 0.3, ua: 0.7}, s),
			_ring(0.86, s * 0.11, 0, [Vector2(0.02, 0.022), Vector2(0.027, 0.0), Vector2(0.02, -0.022)], false, {ua: 1.0}, s),
			_ring(0.77, s * 0.112, 0, [Vector2(0.017, 0.019), Vector2(0.023, 0.0), Vector2(0.017, -0.019)], false, {ua: 1.0}, s),
			_ring(0.685, s * 0.115, 0, [Vector2(0.015, 0.016), Vector2(0.02, 0.0), Vector2(0.015, -0.016)], false, {ua: 0.5, fa: 0.5}, s),
			_ring(0.62, s * 0.117, 0, [Vector2(0.016, 0.017), Vector2(0.021, 0.0), Vector2(0.016, -0.017)], false, {fa: 1.0}, s),
			_ring(0.51, s * 0.118, 0, [Vector2(0.011, 0.012), Vector2(0.015, 0.0), Vector2(0.011, -0.012)], false, {fa: 0.6, hd: 0.4}, s),
			# 손: 손바닥이 몸쪽을 향하는 납작한 덩어리
			_ring(0.49, s * 0.119, 0, [Vector2(0.008, 0.016), Vector2(0.012, 0.0), Vector2(0.008, -0.02)], false, {hd: 1.0}, s),
			_ring(0.45, s * 0.12, 0, [Vector2(0.007, 0.015), Vector2(0.01, 0.0), Vector2(0.007, -0.02)], false, {hd: 1.0}, s),
		], Vector3(s * 0.12, 0.425, -0.003), Vector3(s * 0.1, 0.915, 0.0), R_ARM)


# ================================================================ 머리

func _build_head(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	# 8각 단면 [뒤 중앙, 뒤-옆, 옆, 앞-옆, 앞 중앙].
	# 어린 얼굴: 턱이 짧고, 볼이 넓고 통통하다. 볼 아래에서 짧게 좁아져 작은 턱에 모인다.
	m.planar = true
	m.tube([
		_ring(0.972, 0, 0, [Vector2(0, 0.02), Vector2(0.03, 0.018), Vector2(0.042, -0.012), Vector2(0.03, -0.045), Vector2(0, -0.054)], true, h),
		_ring(1.0, 0, 0, [Vector2(0, 0.06), Vector2(0.056, 0.048), Vector2(0.075, 0.0), Vector2(0.063, -0.05), Vector2(0, -0.068)], true, h),
		_ring(1.03, 0, 0, [Vector2(0, 0.078), Vector2(0.068, 0.058), Vector2(0.088, 0.0), Vector2(0.074, -0.057), Vector2(0, -0.072)], true, h),
		_ring(1.08, 0, 0, [Vector2(0, 0.085), Vector2(0.07, 0.06), Vector2(0.088, 0.0), Vector2(0.07, -0.055), Vector2(0, -0.07)], true, h),
		_ring(1.13, 0, 0, [Vector2(0, 0.072), Vector2(0.057, 0.052), Vector2(0.074, 0.0), Vector2(0.053, -0.047), Vector2(0, -0.057)], true, h),
		_ring(1.162, 0, 0, [Vector2(0, 0.035), Vector2(0.03, 0.025), Vector2(0.04, 0.0), Vector2(0.028, -0.025), Vector2(0, -0.03)], true, h),
	], Vector3(0, 0.962, -0.046), Vector3(0, 1.172, 0.005), R_HEAD)
	m.planar = false


# ================================================================ 머리카락 (각진 면)

func _build_hair(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	# 1) 두피 덩어리: 위가 좁고 아래가 넓은 사다리꼴. 정수리는 낮게, 앞쪽은 이마에 붙게.
	m.tube([
		_ring(1.055, 0, 0, [Vector2(0, 0.12), Vector2(0.108, 0.098), Vector2(0.132, 0.0), Vector2(0.098, -0.06), Vector2(0, -0.07)], true, h),
		_ring(1.11, 0, 0, [Vector2(0, 0.122), Vector2(0.11, 0.098), Vector2(0.134, 0.0), Vector2(0.104, -0.072), Vector2(0, -0.082)], true, h),
		_ring(1.155, 0, 0, [Vector2(0, 0.1), Vector2(0.09, 0.08), Vector2(0.11, 0.0), Vector2(0.086, -0.066), Vector2(0, -0.078)], true, h),
		_ring(1.188, 0, 0, [Vector2(0, 0.055), Vector2(0.05, 0.045), Vector2(0.066, 0.0), Vector2(0.048, -0.04), Vector2(0, -0.046)], true, h),
	], null, Vector3(0, 1.2, 0.01), R_HAIR_SHELL)

	# 2) 뒷머리: 옆-앞에서 뒤를 돌아 반대편까지 이어진 커튼. 어깨에 닿고 끝이 지그재그.
	var rows := []
	var shapes := [
		[1.06, [Vector2(0, 0.118), Vector2(0.106, 0.096), Vector2(0.132, 0.0), Vector2(0.118, -0.055)]],
		[0.98, [Vector2(0, 0.122), Vector2(0.11, 0.1), Vector2(0.138, 0.0), Vector2(0.122, -0.06)]],
		[0.91, [Vector2(0, 0.115), Vector2(0.104, 0.095), Vector2(0.13, 0.0), Vector2(0.116, -0.058)]],
	]
	for sh in shapes:
		var y: float = sh[0]
		var half: Array = sh[1]
		var pts := PackedVector3Array()
		for i in range(half.size() - 1, 0, -1): # 왼쪽 (앞 → 뒤)
			pts.append(Vector3(-half[i].x, y, half[i].y))
		for i in half.size(): # 뒤 중앙 → 오른쪽 앞
			pts.append(Vector3(half[i].x, y, half[i].y))
		if y < 0.95:
			for i in pts.size():
				if i % 2 == 1:
					pts[i].y -= 0.035 # 머리끝 갈라짐
		rows.append(pts)
	m.strip(rows, h, R_HAIR_CURTAIN)

	# 3) 옆머리: 얼굴 양옆을 안쪽으로 감싸며 내려온다 (볼 가장자리를 살짝 덮음). [안, 마루, 바깥]
	for s in [-1.0, 1.0]:
		var r := Rect2(R_HAIR_LOCK.position + Vector2(0 if s < 0 else 128, 0), Vector2(128, 64))
		m.strip([
			PackedVector3Array([Vector3(s * 0.086, 1.06, -0.07), Vector3(s * 0.103, 1.06, -0.08), Vector3(s * 0.122, 1.06, -0.06)]),
			PackedVector3Array([Vector3(s * 0.08, 0.99, -0.062), Vector3(s * 0.097, 0.99, -0.072), Vector3(s * 0.114, 0.99, -0.055)]),
			PackedVector3Array([Vector3(s * 0.085, 0.93, -0.055), Vector3(s * 0.097, 0.93, -0.062), Vector3(s * 0.108, 0.93, -0.05)]),
			PackedVector3Array([Vector3(s * 0.097, 0.885, -0.055), Vector3(s * 0.097, 0.885, -0.055), Vector3(s * 0.097, 0.885, -0.055)]),
		], h, r)

	# 4) 앞머리 5갈래: 이마에 붙은 납작한 판, 끝은 뭉툭하게. 눈 위 갈래가 윗눈꺼풀을 살짝 덮는다.
	# [가운데 x, 반폭, 끝 높이]
	var bangs := [[-0.078, 0.03, 0.995], [-0.04, 0.026, 1.028], [0.0, 0.018, 1.022], [0.04, 0.026, 1.028], [0.078, 0.03, 0.995]]
	var z := func(x: float, y: float) -> float: # 이마 곡면을 따라간다 (아래로 갈수록 얼굴에 붙음)
		return -0.08 - (y - 1.03) * 0.08 + 2.2 * x * x
	for i in bangs.size():
		var cx: float = bangs[i][0]
		var hw: float = bangs[i][1]
		var tip: float = bangs[i][2]
		var mid := (1.14 + tip) * 0.5
		var r := Rect2(R_HAIR_BANG.position + Vector2(i * 51, 0), Vector2(51, 64))
		var row := func(y: float, w: float, dz: float, push: float, dip: float) -> PackedVector3Array:
			return PackedVector3Array([
				Vector3(cx - w, y, z.call(cx - w, y) + push),
				Vector3(cx, y - dip, z.call(cx, y) + dz + push),
				Vector3(cx + w, y, z.call(cx + w, y) + push),
			])
		# 뿌리는 두피 속에 묻는다 (튀어나온 턱이 안 보이게)
		m.strip([row.call(1.14, hw, -0.003, 0.012, 0.0), row.call(mid, hw * 0.92, -0.005, 0.0, 0.0), row.call(tip, hw * 0.6, -0.002, 0.0, 0.006)], h, r)


# ================================================================ 배낭 (가슴 뼈에 붙음)

func _build_pack() -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "chest"
	skeleton.add_child(att)
	pack_pivot = Node3D.new()
	pack_pivot.name = "PackPivot"
	pack_pivot.position = Vector3(0, 0.07, 0.11) # 가슴 뼈(0.8) 기준, 배낭 윗부분
	att.add_child(pack_pivot)
	var m := Mesher.new()
	m.flat = true
	var w := {0: 1.0}
	var o := Vector3(0, -0.87, -0.11) # 모델 좌표 → 축 기준 좌표
	var outline := [Vector2(0, 0.185), Vector2(0.11, 0.18), Vector2(0.13, 0.15), Vector2(0.13, 0.08), Vector2(0.11, 0.065), Vector2(0, 0.065)]
	var rings := []
	for r in [[0.58, 0.92], [0.6, 1.0], [0.84, 1.0], [0.87, 0.9]]:
		rings.append(_ring(r[0], 0, 0, _scaled_about(outline, r[1], 0.125), true, w))
	for r in rings:
		for i in r.p.size():
			r.p[i] += o
	m.tube(rings, Vector3(0, 0.575, 0.125) + o, Vector3(0, 0.875, 0.125) + o, R_PACK)
	var mi := MeshInstance3D.new()
	mi.name = "Pack"
	mi.mesh = m.commit(body_material)
	pack_pivot.add_child(mi)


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


## 링들을 중심(cx) 기준으로 좌우 폭만 k배
func _widen(rings: Array, cx: float, k: float) -> Array:
	for r in rings:
		for i in r.p.size():
			r.p[i].x = cx + (r.p[i].x - cx) * k
	return rings


func _scaled(pts: Array, k: float) -> Array:
	var out := []
	for p in pts:
		out.append(p * k)
	return out


func _scaled_about(pts: Array, k: float, cz: float) -> Array:
	var out := []
	for p in pts:
		out.append(Vector2(p.x * k, cz + (p.y - cz) * k))
	return out


class Ring:
	var p := PackedVector3Array()
	var w := {}


class Mesher:
	var st := SurfaceTool.new()
	var flat := false ## true면 면마다 법선을 따로 (각진 느낌)
	var planar := false ## true면 UV를 정면 투영으로 (얼굴용, FACE_PLANE → R_HEAD). 뒤쪽 면은 맨살 한 점.

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## 링들을 이어 관을 만든다. cap_bottom/cap_top: 끝을 닫을 중심점 (null이면 열어 둔다)
	func tube(rings: Array, cap_bottom, cap_top, region: Rect2) -> void:
		var ruv := CharacterModel.region_uv(region)
		var n: int = rings[0].p.size()
		var y0: float = rings[0].p[0].y
		var y1: float = rings[rings.size() - 1].p[0].y
		var uv := func(c: int, y: float) -> Vector2:
			return ruv.position + ruv.size * Vector2(float(c) / n, clampf(1.0 - (y - y0) / (y1 - y0), 0.0, 1.0))
		for i in rings.size() - 1:
			var r0: Ring = rings[i]
			var r1: Ring = rings[i + 1]
			for c in n:
				var c1 := (c + 1) % n
				tri(r0.p[c], r1.p[c], r1.p[c1], r0.w, r1.w, r1.w,
					uv.call(c, r0.p[c].y), uv.call(c, r1.p[c].y), uv.call(c + 1, r1.p[c1].y))
				tri(r0.p[c], r1.p[c1], r0.p[c1], r0.w, r1.w, r0.w,
					uv.call(c, r0.p[c].y), uv.call(c + 1, r1.p[c1].y), uv.call(c + 1, r0.p[c1].y))
		if cap_bottom != null:
			var r: Ring = rings[0]
			var cuv := ruv.position + ruv.size * Vector2(0.5, 1.0)
			for c in n:
				tri(cap_bottom, r.p[c], r.p[(c + 1) % n], r.w, r.w, r.w, cuv, uv.call(c, r.p[c].y), uv.call(c + 1, r.p[c].y))
		if cap_top != null:
			var r: Ring = rings[rings.size() - 1]
			var cuv := ruv.position + ruv.size * Vector2(0.5, 0.0)
			for c in n:
				tri(cap_top, r.p[(c + 1) % n], r.p[c], r.w, r.w, r.w, cuv, uv.call(c + 1, r.p[c].y), uv.call(c, r.p[c].y))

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

	func tri(a: Vector3, b: Vector3, c: Vector3, wa: Dictionary, wb: Dictionary, wc: Dictionary,
			ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		if a.is_equal_approx(b) or b.is_equal_approx(c) or a.is_equal_approx(c):
			return # 뾰족한 끝에서 생기는 넓이 0 삼각형은 건너뛴다
		if planar:
			var ruv := CharacterModel.region_uv(CharacterModel.R_HEAD)
			if (a.z + b.z + c.z) / 3.0 > 0.0:
				ua = ruv.position + ruv.size * Vector2(0.02, 0.6) # 뒤통수: 무늬 없는 맨살
				ub = ua
				uc = ua
			else:
				ua = _plane_uv(a, ruv)
				ub = _plane_uv(b, ruv)
				uc = _plane_uv(c, ruv)
		_vert(a, wa, ua)
		_vert(b, wb, ub)
		_vert(c, wc, uc)

	func _plane_uv(p: Vector3, ruv: Rect2) -> Vector2:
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
		st.set_uv(uv)
		st.set_bones(bones)
		st.set_weights(weights)
		st.add_vertex(p)

	func commit(mat: Material) -> ArrayMesh:
		st.generate_normals()
		if mat:
			st.set_material(mat)
		return st.commit()
