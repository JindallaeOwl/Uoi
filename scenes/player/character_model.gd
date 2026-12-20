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
const R_HAIR_CLUMP := Rect2(512, 192, 512, 192) # 가닥 다발 (u: 가로질러, v: 뿌리→끝)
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
uniform float shadow_lift = 0.45; // 그늘 밝기 (명암은 텍스처가 주로 맡으므로 조명 그늘은 얕게)

void fragment() {
	ALBEDO = texture(atlas, UV).rgb;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}

// 손칠 느낌: 그늘을 검게 하지 않고 보랏빛으로 옮긴다
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-wrap, 0.9, ndl) * ATTENUATION;
	vec3 shade = mix(shadow_tint, vec3(1.0), shadow_lift);
	DIFFUSE_LIGHT += mix(shade * 0.55, vec3(1.0), lit) * LIGHT_COLOR / PI;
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
	var q := r.grow(-3.0) # 가장자리에서 옆 영역 색이 번져 이음선이 생기지 않게
	return Rect2(q.position / ATLAS_SIZE, q.size / ATLAS_SIZE)


# ================================================================ 다리 + 신발
# 모든 관은 아래 → 위 순서로 쌓는다 (반대로 쌓으면 면이 안팎으로 뒤집힌다).

func _build_legs(m: Mesher) -> void:
	for s: float in [-1.0, 1.0]:
		var thigh := B.THIGH_L if s < 0 else B.THIGH_R
		var shin := B.SHIN_L if s < 0 else B.SHIN_R
		var foot := B.FOOT_L if s < 0 else B.FOOT_R
		# [높이, 중심 x, 중심 z, 옆 반지름, 앞 반지름, 뒤 반지름, 허벅지 뼈 비중]
		var keys := [
			[0.15, 0.048, 0.002, 0.0175, 0.018, 0.019, 0.0],
			[0.2, 0.048, 0.002, 0.0205, 0.019, 0.025, 0.0],
			[0.26, 0.0485, 0.002, 0.0265, 0.021, 0.033, 0.0],
			[0.31, 0.048, 0.0, 0.0265, 0.023, 0.03, 0.05],
			[0.345, 0.047, -0.001, 0.0245, 0.026, 0.023, 0.3],
			[0.375, 0.047, -0.001, 0.0255, 0.028, 0.023, 0.7],
			[0.42, 0.048, 0.0, 0.0285, 0.03, 0.027, 0.95],
			[0.5, 0.051, 0.0, 0.035, 0.037, 0.034, 1.0],
			[0.57, 0.052, 0.0, 0.039, 0.041, 0.04, 1.0],
			[0.61, 0.047, 0.0, 0.034, 0.036, 0.04, 1.0],
		]
		var rings := []
		for k in keys:
			var r := _oval(Vector3(s * k[1], k[0], k[2]), Vector3.UP, k[3], k[4], k[5], 16, _mix_w(shin, thigh, k[6]))
			r.v = clampf((0.64 - k[0]) / 0.48, 0.0, 1.0)
			rings.append(r)
		m.tube(_smooth(rings, 1, 3), null, null, R_LEG)

		# 신발: 위에서 본 윤곽을 높이별로 쌓는다. [뒤꿈치 … 앞코]
		var w := {foot: 1.0}
		var sole := [Vector2(0, 0.045), Vector2(0.026, 0.038), Vector2(0.033, 0.0), Vector2(0.036, -0.045), Vector2(0.025, -0.077), Vector2(0, -0.086)]
		m.tube(_smooth(_widen([
			_ring(0.0, s * 0.05, 0.0, _scaled(sole, 0.95), true, w),
			_ring(0.008, s * 0.05, 0.0, _scaled(sole, 1.03), true, w),
			_ring(0.034, s * 0.05, 0.0, _scaled(sole, 1.04), true, w), # 밑창 테두리
			_ring(0.043, s * 0.05, 0.0, _scaled(sole, 0.97), true, w), # 밑창과 갑피 경계
			_ring(0.066, s * 0.05, 0.0, [Vector2(0, 0.045), Vector2(0.026, 0.037), Vector2(0.032, 0.0), Vector2(0.033, -0.043), Vector2(0.022, -0.071), Vector2(0, -0.079)], true, w),
			_ring(0.09, s * 0.05, 0.0, [Vector2(0, 0.044), Vector2(0.026, 0.035), Vector2(0.03, 0.0), Vector2(0.027, -0.037), Vector2(0.016, -0.056), Vector2(0, -0.062)], true, w),
			_ring(0.125, s * 0.05, 0.0, [Vector2(0, 0.041), Vector2(0.023, 0.031), Vector2(0.026, 0.0), Vector2(0.021, -0.024), Vector2(0.012, -0.035), Vector2(0, -0.039)], true, w),
			_ring(0.17, s * 0.05, 0.0, [Vector2(0, 0.037), Vector2(0.02, 0.028), Vector2(0.023, 0.002), Vector2(0.018, -0.018), Vector2(0.01, -0.026), Vector2(0, -0.029)], true, w),
		], s * 0.05, 1.25), 3, 2), Vector3(s * 0.05, 0.0, -0.01), Vector3(s * 0.049, 0.16, 0.002), R_SHOE)


# ================================================================ 몸통 (반바지 + 나시 + 목)

func _build_torso(m: Mesher) -> void:
	var hips := {B.HIPS: 1.0}
	# 반바지 1) 골반: 허리에서 엉덩이로 넓어지고 가랑이에서 닫힌다
	var pelvis := [
		_ring(0.592, 0, 0, [Vector2(0, 0.045), Vector2(0.04, 0.04), Vector2(0.06, 0.0), Vector2(0.04, -0.02), Vector2(0, -0.018)], true, hips),
		_ring(0.612, 0, 0, [Vector2(0, 0.05), Vector2(0.055, 0.048), Vector2(0.08, 0.0), Vector2(0.05, -0.032), Vector2(0, -0.032)], true, hips),
		_ring(0.64, 0, 0, [Vector2(0, 0.058), Vector2(0.06, 0.053), Vector2(0.086, 0.0), Vector2(0.055, -0.038), Vector2(0, -0.038)], true, hips),
		_ring(0.685, 0, 0, [Vector2(0, 0.054), Vector2(0.054, 0.046), Vector2(0.072, 0.0), Vector2(0.052, -0.046), Vector2(0, -0.051)], true, {B.HIPS: 0.6, B.SPINE: 0.4}),
	]
	for r in pelvis:
		r.v = clampf((0.68 - r.p[0].y) / 0.115, 0.0, 1.0)
	m.tube(_smooth(pelvis, 3, 3), Vector3(0, 0.585, 0), null, R_SHORTS)
	# 반바지 2) 가랑이 양쪽 통: 다리를 따라 움직인다. 첫 링은 밑단 안쪽으로 접힌 부분.
	for s: float in [-1.0, 1.0]:
		var thigh := B.THIGH_L if s < 0 else B.THIGH_R
		var legs := []
		for k in [[0.572, 0.054, 0.044, 0.046, 0.7], [0.553, 0.055, 0.053, 0.058, 0.7], [0.558, 0.055, 0.055, 0.06, 0.7], [0.6, 0.046, 0.056, 0.061, 0.4], [0.64, 0.038, 0.054, 0.058, 0.1], [0.675, 0.032, 0.044, 0.048, 0.0]]:
			var r := _oval(Vector3(s * k[1], k[0], 0.002), Vector3.UP, k[2], k[3] - 0.002, k[3] + 0.002, 20, _mix_w(B.HIPS, thigh, k[4]))
			r.v = clampf((0.68 - k[0]) / 0.115, 0.0, 1.0)
			legs.append(r)
		m.tube(_smooth(legs, 1, 2), null, null, R_SHORTS)

	# 나시 + 어깨 윗부분: 허리가 들어가고, 어깨에서 목으로 비스듬히 이어진다
	var tank := [
		_ring(0.662, 0, 0, [Vector2(0, 0.066), Vector2(0.064, 0.056), Vector2(0.086, 0.0), Vector2(0.061, -0.055), Vector2(0, -0.061)], true, {B.HIPS: 0.5, B.SPINE: 0.5}),
		_ring(0.7, 0, 0, [Vector2(0, 0.056), Vector2(0.055, 0.049), Vector2(0.073, 0.0), Vector2(0.054, -0.05), Vector2(0, -0.056)], true, {B.HIPS: 0.2, B.SPINE: 0.8}),
		_ring(0.745, 0, 0, [Vector2(0, 0.051), Vector2(0.05, 0.045), Vector2(0.066, 0.0), Vector2(0.051, -0.048), Vector2(0, -0.053)], true, {B.SPINE: 1.0}),
		_ring(0.795, 0, 0, [Vector2(0, 0.053), Vector2(0.056, 0.048), Vector2(0.074, 0.0), Vector2(0.058, -0.056), Vector2(0, -0.059)], true, {B.SPINE: 0.5, B.CHEST: 0.5}),
		_ring(0.83, 0, 0, [Vector2(0, 0.054), Vector2(0.06, 0.05), Vector2(0.079, 0.0), Vector2(0.06, -0.062), Vector2(0, -0.06)], true, {B.CHEST: 1.0}),
		_ring(0.87, 0, 0, [Vector2(0, 0.05), Vector2(0.06, 0.045), Vector2(0.083, 0.0), Vector2(0.058, -0.048), Vector2(0, -0.051)], true, {B.CHEST: 1.0}),
		_ring(0.9, 0, 0, [Vector2(0, 0.04), Vector2(0.05, 0.034), Vector2(0.074, 0.0), Vector2(0.048, -0.034), Vector2(0, -0.038)], true, {B.CHEST: 1.0}),
		_ring(0.92, 0, 0, [Vector2(0, 0.029), Vector2(0.029, 0.023), Vector2(0.041, 0.0), Vector2(0.028, -0.023), Vector2(0, -0.027)], true, {B.CHEST: 0.8, B.NECK: 0.2}),
		_ring(0.935, 0, 0, [Vector2(0, 0.022), Vector2(0.016, 0.017), Vector2(0.023, 0.0), Vector2(0.016, -0.017), Vector2(0, -0.021)], true, {B.CHEST: 0.4, B.NECK: 0.6}),
	]
	for r in tank:
		r.v = clampf((0.925 - r.p[0].y) / 0.26, 0.0, 1.0)
	m.tube(_smooth(tank, 4, 3), null, null, R_TANK)

	# 목
	var neck := [
		_oval(Vector3(0, 0.91, 0), Vector3.UP, 0.024, 0.023, 0.023, 16, {B.CHEST: 0.5, B.NECK: 0.5}),
		_oval(Vector3(0, 0.94, -0.001), Vector3.UP, 0.0225, 0.022, 0.022, 16, {B.NECK: 1.0}),
		_oval(Vector3(0, 0.985, -0.003), Vector3.UP, 0.024, 0.022, 0.024, 16, {B.NECK: 0.5, B.HEAD: 0.5}),
	]
	for r in neck:
		r.v = clampf((0.975 - r.p[0].y) / 0.065, 0.0, 1.0)
	m.tube(_smooth(neck, 1, 3), null, null, R_NECK)


# ================================================================ 팔

func _build_arms(m: Mesher) -> void:
	for s: float in [-1.0, 1.0]:
		var ua := B.UARM_L if s < 0 else B.UARM_R
		var fa := B.FARM_L if s < 0 else B.FARM_R
		var hd := B.HAND_L if s < 0 else B.HAND_R
		# 손끝 쪽에서 올라와 어깨에서 안쪽으로 휘어 쇄골 밑 몸통 속으로 들어간다.
		# [x, 높이, 두께 반지름, 앞뒤 반지름, 뼈 비중]
		var keys := [
			[0.1185, 0.457, 0.0065, 0.0165, {hd: 1.0}],
			[0.119, 0.465, 0.0085, 0.019, {hd: 1.0}],
			[0.119, 0.485, 0.0095, 0.018, {hd: 1.0}],
			[0.118, 0.507, 0.0112, 0.0128, {fa: 0.5, hd: 0.5}],
			[0.118, 0.535, 0.0122, 0.0138, {fa: 1.0}],
			[0.1175, 0.6, 0.0168, 0.0182, {fa: 1.0}],
			[0.1165, 0.65, 0.0182, 0.0192, {fa: 0.9, ua: 0.1}],
			[0.115, 0.685, 0.0172, 0.0185, {fa: 0.5, ua: 0.5}],
			[0.114, 0.725, 0.0182, 0.0192, {fa: 0.1, ua: 0.9}],
			[0.111, 0.8, 0.0198, 0.021, {ua: 1.0}],
			[0.106, 0.85, 0.0218, 0.0238, {ua: 0.9, B.CHEST: 0.1}],
			[0.094, 0.882, 0.0238, 0.0272, {ua: 0.65, B.CHEST: 0.35}],
			[0.073, 0.894, 0.023, 0.029, {ua: 0.25, B.CHEST: 0.75}],
			[0.045, 0.898, 0.017, 0.026, {B.CHEST: 1.0}],
		]
		var rings := []
		for i in keys.size():
			var k: Array = keys[i]
			var a: Array = keys[maxi(i - 1, 0)]
			var b: Array = keys[mini(i + 1, keys.size() - 1)]
			var up := Vector3(s * (b[0] - a[0]), b[1] - a[1], 0).normalized() # 팔이 뻗은 방향에 단면을 맞춘다
			var r := _oval(Vector3(s * k[0], k[1], 0), up, k[2], k[3], k[3], 14, k[4])
			r.v = clampf((0.905 - k[1]) / 0.455, 0.0, 1.0)
			rings.append(r)
		m.tube(_smooth(rings, 1, 3), Vector3(s * 0.1185, 0.455, 0), null, R_ARM)
		# 손가락: 살짝 안쪽으로 굽힌다. [시작 z, 길이]
		for f in [[-0.0128, 0.034], [-0.0043, 0.039], [0.0043, 0.036], [0.0125, 0.028]]:
			_finger(m, Vector3(s * 0.1188, 0.466, f[0]), Vector3(s * 0.1175, 0.466 - f[1] * 0.55, f[0] * 1.05), Vector3(s * 0.1125, 0.466 - f[1], f[0] * 1.02), 0.0047, hd)
		_finger(m, Vector3(s * 0.1175, 0.492, -0.01), Vector3(s * 0.1145, 0.474, -0.0215), Vector3(s * 0.1115, 0.455, -0.0235), 0.0054, hd)


func _finger(m: Mesher, root: Vector3, mid: Vector3, tip: Vector3, r: float, bone: int) -> void:
	var w := {bone: 1.0}
	var up := (root - tip).normalized()
	var rings := [
		_oval(tip, up, r * 0.5, r * 0.5, r * 0.5, 8, w),
		_oval(tip.lerp(mid, 0.25), up, r * 0.85, r * 0.85, r * 0.85, 8, w),
		_oval(mid, up, r, r, r, 8, w),
		_oval(root, up, r * 1.05, r * 1.05, r * 1.05, 8, w),
	]
	for k in rings:
		k.v = 0.97
	m.tube(_smooth(rings, 1, 2), tip - up * r * 0.4, null, R_ARM)


# ================================================================ 머리

func _build_head(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	# 8각 조절점 [뒤 중앙, 뒤-옆, 옆, 앞-옆, 앞 중앙]을 곡면으로 잇는다.
	# 어린 얼굴: 턱이 짧고, 볼이 넓고 통통하다. 볼 아래에서 짧게 좁아져 작은 턱에 모인다.
	m.planar = true
	m.tube(_smooth([
		_ring(0.966, 0, 0, [Vector2(0, 0.0), Vector2(0.012, -0.008), Vector2(0.018, -0.026), Vector2(0.012, -0.044), Vector2(0, -0.05)], true, h),
		_ring(0.976, 0, 0, [Vector2(0, 0.028), Vector2(0.033, 0.02), Vector2(0.045, -0.012), Vector2(0.031, -0.046), Vector2(0, -0.057)], true, h),
		_ring(1.0, 0, 0, [Vector2(0, 0.06), Vector2(0.056, 0.048), Vector2(0.074, 0.0), Vector2(0.057, -0.05), Vector2(0, -0.067)], true, h),
		_ring(1.03, 0, 0, [Vector2(0, 0.078), Vector2(0.068, 0.058), Vector2(0.087, 0.0), Vector2(0.067, -0.056), Vector2(0, -0.07)], true, h),
		_ring(1.08, 0, 0, [Vector2(0, 0.085), Vector2(0.07, 0.06), Vector2(0.088, 0.0), Vector2(0.067, -0.055), Vector2(0, -0.07)], true, h),
		_ring(1.13, 0, 0, [Vector2(0, 0.072), Vector2(0.057, 0.052), Vector2(0.074, 0.0), Vector2(0.053, -0.047), Vector2(0, -0.057)], true, h),
		_ring(1.162, 0, 0, [Vector2(0, 0.035), Vector2(0.03, 0.025), Vector2(0.04, 0.0), Vector2(0.028, -0.025), Vector2(0, -0.03)], true, h),
	], 3, 3), Vector3(0, 0.9635, -0.03), Vector3(0, 1.172, 0.005), R_HEAD)
	m.planar = false


# ================================================================ 머리카락 (각진 면)

const HAIR_C := Vector3(0, 1.07, 0.0) ## 머리카락 덩어리의 중심
const HAIR_RX := 0.112 ## 옆 반지름
const HAIR_RY := 0.12 ## 위 반지름
const HAIR_RZ_FRONT := 0.085 ## 앞 반지름 (이마에 붙게 납작)
const HAIR_RZ_BACK := 0.12 ## 뒤 반지름 (뒤통수 볼륨)
const HAIR_LOCKS := 20 ## 가닥 다발 개수
const HAIR_PHIS := [0.04, 0.62, 1.05, PI * 0.5] ## 정수리 → 귀 높이까지 (모든 다발이 같아서 윤기 띠가 이어진다)


## 머리 곡면 위의 점. theta 0 = 정면, PI = 뒤. phi 0 = 정수리, PI/2 = 귀 높이. k는 크기 배율.
static func _hair_surface(theta: float, phi: float, k := 1.0) -> Vector3:
	var rz := HAIR_RZ_FRONT if cos(theta) > 0.0 else HAIR_RZ_BACK
	return HAIR_C + Vector3(sin(theta) * sin(phi) * HAIR_RX, cos(phi) * HAIR_RY, -cos(theta) * sin(phi) * rz) * k


## 다발 끝 높이: 앞머리는 눈 위, 얼굴 옆은 길게, 어깨 위는 짧게, 뒤는 어깨 길이
static func _lock_tip(theta: float, i: int) -> float:
	var a := absf(wrapf(theta, -PI, PI))
	var jitter := (fposmod(sin(i * 12.9898) * 43758.5453, 1.0) - 0.5) * 0.025
	if a < 0.15:
		return 1.022 # 미간
	if a < 0.45:
		return 1.03 # 눈 위: 윗눈꺼풀에 닿을락 말락
	if a < 0.75:
		return 0.97 + jitter * 0.5 # 얼굴 테두리
	if a < 1.1:
		return 0.885 + jitter # 옆머리 (얼굴 옆으로 길게)
	if a < 2.0:
		return 0.94 + jitter # 어깨 위
	return 0.905 + jitter # 뒷머리


func _build_hair(m: Mesher) -> void:
	var h := {B.HEAD: 1.0}
	# 1) 두피: 다발 안쪽을 메우는 어두운 바탕 (다발 사이 틈으로만 보인다)
	var scalp := []
	for phi in [PI * 0.5, 1.05, 0.62, 0.2]:
		var r := Ring.new()
		r.w = h
		for j in 16:
			r.p.append(_hair_surface(PI - TAU * j / 16.0, phi, 0.95))
		scalp.append(r)
	m.tube(scalp, null, HAIR_C + Vector3(0, HAIR_RY * 0.95, 0), R_HAIR_SHELL)

	# 2) 안쪽 커튼: 옆~뒤로 늘어진 다발 사이 틈을 메운다
	var curtain := []
	for y in [1.07, 0.93]:
		var pts := PackedVector3Array()
		for j in 41:
			var th := 0.8 + (TAU - 1.6) * j / 40.0
			var e := _hair_surface(th, PI * 0.5, 0.94)
			var jag := 0.03 if y < 1.0 and j % 2 == 1 else 0.0 # 끝이 일자로 잘려 보이지 않게
			pts.append(Vector3(e.x, y + jag, e.z))
		curtain.append(pts)
	m.strip(curtain, h, R_HAIR_SHELL)

	# 3) 가닥 다발: 정수리에서 머리 곡면을 따라 내려와 늘어진다. 단면은 [왼 가장자리, 마루, 오른 가장자리].
	# 이웃과 1.4배 겹쳐 틈이 없고, 끝은 뾰족하게 좁아져 들쭉날쭉한 머리끝이 된다.
	var half := PI / HAIR_LOCKS * 1.4
	for i in HAIR_LOCKS:
		var th := TAU * i / HAIR_LOCKS
		var tip := _lock_tip(th, i)
		var cos_t := cos(th)
		var flare := lerpf(-0.1, 0.06, (1.0 - cos_t) * 0.5) # 앞은 얼굴 쪽으로 붙고, 뒤는 살짝 퍼진다
		var thick := 0.011
		var rows := []
		for phi: float in HAIR_PHIS:
			var ridge := _hair_surface(th, phi)
			ridge += (ridge - HAIR_C).normalized() * thick * clampf(phi / 0.6, 0.0, 1.0) # 정수리에서는 납작하게 모인다
			rows.append(PackedVector3Array([_hair_surface(th - half, phi, 0.97), ridge, _hair_surface(th + half, phi, 0.97)]))
		for t: float in [0.5, 1.0]:
			var w := half * lerpf(1.0, 0.3, t)
			var y := lerpf(HAIR_C.y, tip, t)
			var s := 1.0 + flare * t
			var hang := func(a: float, k: float) -> Vector3:
				var e := _hair_surface(a, PI * 0.5, k)
				return Vector3(e.x * s, y, e.z * s)
			var mid: Vector3 = hang.call(th, 1.0)
			mid += Vector3(mid.x, 0, mid.z).normalized() * thick * (1.0 - t)
			mid.y -= 0.015 * t # 끝은 가운데가 뾰족하게
			rows.append(PackedVector3Array([hang.call(th - w, 0.97), mid, hang.call(th + w, 0.97)]))
		m.strip(_smooth_rows(rows, 2, 3), h, R_HAIR_CLUMP)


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


## 열린 띠(머리카락)를 곡면으로 잇는다. rows의 점 개수는 모두 같다.
func _smooth_rows(rows: Array, across: int, along: int) -> Array:
	var wide := []
	for r: PackedVector3Array in rows:
		wide.append(_curve(r, across))
	var cols := []
	for c in wide[0].size():
		var line := PackedVector3Array()
		for r in wide:
			line.append(r[c])
		cols.append(_curve(line, along))
	var out := []
	for i in cols[0].size():
		var row := PackedVector3Array()
		for c in cols:
			row.append(c[i])
		out.append(row)
	return out


func _curve(p: PackedVector3Array, k: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var last := p.size() - 1
	for i in last:
		for j in k:
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, last)], float(j) / k))
	out.append(p[last])
	return out


class Ring:
	var p := PackedVector3Array()
	var w := {}
	var v := -1.0 ## 텍스처 세로 위치 (0 위, 1 아래). 음수면 높이로 계산한다.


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
		var uv := func(c: int, r: Ring) -> Vector2:
			var v := r.v if r.v >= 0.0 else clampf(1.0 - (r.p[0].y - y0) / (y1 - y0), 0.0, 1.0)
			return ruv.position + ruv.size * Vector2(float(c) / n, v)
		for i in rings.size() - 1:
			var r0: Ring = rings[i]
			var r1: Ring = rings[i + 1]
			for c in n:
				var c1 := (c + 1) % n
				tri(r0.p[c], r1.p[c], r1.p[c1], r0.w, r1.w, r1.w,
					uv.call(c, r0), uv.call(c, r1), uv.call(c + 1, r1))
				tri(r0.p[c], r1.p[c1], r0.p[c1], r0.w, r1.w, r0.w,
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
