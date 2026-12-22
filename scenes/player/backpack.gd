@tool
class_name Backpack
extends Node3D
## 배낭 — 몸체(등판 칸·뒤 칸·앞주머니·옆주머니) + 어깨끈 + 늘어진 끈들 + 원숭이 인형. 텍스처는 backpack_paint.gd가 칠한다.
##
## 구조
## - 이 노드는 가슴 뼈에 매달려 있고(BoneAttachment3D), 몸체는 이 노드와 함께 돈다. 흔들림 각도는 puppet.gd가 정한다.
## - 어깨끈과 늘어진 끈은 캐릭터 뼈대에 뼈를 더 달아(가슴 뼈의 자식) 스키닝한다.
##   늘어진 끈: 점들을 줄로 이은 사슬. 중력·공기 저항을 받고 몸과 배낭에 부딪힌다 (_step_chain)
##   어깨끈: 몸에 붙어 있다가, 떨어질 때 들뜨고 착지하면 다시 조여진다 (_step_straps)
## 좌표는 모델 좌표 (character_model.gd와 같음). 배낭의 바깥면이 +Z.

const AT := Vector3(0, 0.87, 0.06) ## 매달린 곳: 어깨 높이의 등 표면
const CHEST := Vector3(0, 0.8, 0) ## 가슴 뼈의 처음 위치
const BACK := 0.062 ## 등에 닿는 면
## 몸체 단면 [높이, 좌우 반폭, 두께]. 두께는 등에서 뒤 칸 바깥면까지
const ROWS := [
	[0.572, 0.082, 0.062], [0.576, 0.104, 0.086], [0.587, 0.1165, 0.101], [0.615, 0.122, 0.107], [0.69, 0.1225, 0.108],
	[0.755, 0.1195, 0.105], [0.803, 0.1125, 0.099], [0.841, 0.099, 0.09], [0.868, 0.08, 0.078],
	[0.886, 0.056, 0.063], [0.895, 0.033, 0.049], [0.898, 0.013, 0.036],
]
const INNER := 0.55 ## 등판 칸이 차지하는 두께의 비율
const OUTER_BACK := 0.03 ## 뒤 칸이 시작하는 깊이 (등판 칸 속에 묻힌다)
const OUTER_W := 0.95 ## 뒤 칸은 등판 칸보다 조금 좁고 낮다
const OUTER_H := 0.95

const TEX_PATH := "res://art/backpack.png"
const TEX_SIZE := Vector2(1024, 1024)
const PLANE_X := 0.3 ## 앞면 텍스처가 덮는 폭 (가운데가 x 0)
const PLANE_TOP := 0.92
const PLANE_H := 0.38
const PLANE_Z := 0.05 ## 옆면 텍스처가 시작하는 z
const PLANE_D := 0.156
const R_FRONT := Rect2(0, 0, 640, 936)
const R_SIDE := Rect2(640, 0, 384, 936)
const R_WEB := Rect2(0, 940, 340, 80) ## 얇은 끈 (u: 길이 0.3m, v: 폭)
const R_PAD := Rect2(500, 940, 260, 80) ## 두툼한 어깨끈
const R_PLASTIC := Rect2(780, 940, 110, 80)
const R_CORD := Rect2(910, 940, 110, 80)

const R_FUR := Rect2(350, 940, 60, 80) ## 원숭이 인형의 털
const R_CREAM := Rect2(420, 940, 60, 80) ## 얼굴과 손발

const GRAVITY := 13.0

## 어깨끈이 지나는 자리 (오른쪽). 양 끝을 뺀 점은 몸 표면에 맞춰 붙인다.
## OVER_END까지 어깨를 넘고, 그 뒤로 옆구리를 감아 돈다. PAD_END까지 두툼하고 그 뒤는 얇은 끈이다
const STRAP := [
	Vector3(0.04, 0.868, 0.064), Vector3(0.046, 0.915, 0.06), Vector3(0.05, 0.95, 0.03), Vector3(0.053, 0.957, 0.0),
	Vector3(0.0545, 0.945, -0.035), Vector3(0.055, 0.905, -0.055), Vector3(0.057, 0.868, -0.07), Vector3(0.062, 0.832, -0.062),
	Vector3(0.072, 0.797, -0.045), Vector3(0.082, 0.764, -0.02), Vector3(0.086, 0.732, 0.01), Vector3(0.088, 0.685, 0.042),
	Vector3(0.098, 0.615, 0.072),
]
const OVER_END := 6
const PAD_END := 10
const PAD_LENGTH := 0.42 ## 두툼한 끈 텍스처 한 장이 덮는 길이
const STRAP_LIFT := 0.028 ## 어깨끈이 몸에서 들뜨는 최대 폭


class Chain:
	var bones := PackedInt32Array()
	var rest := PackedVector3Array() # 모델 좌표
	var pos := PackedVector3Array() # 월드
	var prev := PackedVector3Array()
	var seg := 0.0
	var width := Vector3.RIGHT # 끈의 폭 방향 (배낭 기준)
	var wall := Vector3.ZERO # 배낭의 이 면 안으로 들어가지 않는다 (배낭 기준 바깥 방향)
	var body := false # 엉덩이·허벅지와 부딪힌다
	var drag := 1.4 # 공기 저항 (나아가면 뒤로 날린다)
	var calm := 0.0 # 매단 자리를 기준으로 흔들림이 멎는 정도 (무거운 것)
	var from := Vector3.ZERO # 지난 프레임의 매단 자리


class Strap:
	var bones := PackedInt32Array()
	var rest := PackedVector3Array()
	var out := PackedVector3Array() # 몸에서 바깥 방향
	var follow := PackedFloat32Array() # 1이면 배낭을, 0이면 몸을 따라간다
	var lift := PackedFloat32Array()
	var vel := PackedFloat32Array()


var skeleton: Skeleton3D
var strap_mesh: MeshInstance3D

var _chains: Array[Chain] = []
var _straps: Array[Strap] = []
var _mesher # 끈 메시를 모으는 곳
var _last_h := 0.0
var _chest_pos := Vector3.ZERO
var _chest_vel := Vector3.ZERO
var _ready_sim := false


## 어깨끈을 맞춰 붙일 표면. body: 몸통·윗옷, shoulder: 어깨의 삼각형들
func build(sk: Skeleton3D, body: PackedVector3Array, shoulder: PackedVector3Array, material: Material) -> void:
	skeleton = sk
	position = AT - CHEST
	var m := CharacterModel.Mesher.new()
	_build_shell(m)
	_build_front(m)
	_build_sides(m)
	_build_handle(m)
	var mi := MeshInstance3D.new()
	mi.name = "Pack"
	mi.mesh = m.commit(material)
	mi.position = -AT
	add_child(mi)

	_mesher = CharacterModel.Mesher.new()
	var low := TriangleMesh.new()
	low.create_from_faces(body)
	shoulder.append_array(body)
	var high := TriangleMesh.new()
	high.create_from_faces(shoulder)
	for s in [-1.0, 1.0]:
		_build_strap(s, high, low)
		# 아래로 길게 늘어진 끈
		_add_chain(Vector3(s * 0.062, 0.578, 0.112), 0.105, 6, Vector3.RIGHT, 0.0058, 0.0012, Vector3.ZERO, true)
	# 지퍼 손잡이: 뒤 칸 지퍼의 왼쪽 끝, 앞주머니 덮개 밑
	_add_chain(_zip_at(0.12) + Vector3(0, 0, 0.005), 0.034, 3, Vector3.RIGHT, 0.0016, 0.0016, Vector3.BACK, false, Vector3(0.0032, 0.007, 0.0018))
	_add_chain(Vector3(0.07, 0.698, _front(0.07, 0.698) + 0.036), 0.034, 3, Vector3.RIGHT, 0.0016, 0.0016, Vector3.BACK, false, Vector3(0.0032, 0.007, 0.0018))
	_build_monkey(_add_chain(Vector3(-0.1165, 0.8, 0.142), 0.09, 3, Vector3.BACK, 0.0013, 0.0013, Vector3.LEFT, false, Vector3.ONE * 0.002))
	strap_mesh = MeshInstance3D.new()
	strap_mesh.name = "PackStraps"
	strap_mesh.mesh = _mesher.commit(material)
	skeleton.add_child(strap_mesh)
	strap_mesh.skeleton = NodePath("..")
	strap_mesh.skin = skeleton.create_skin_from_rest_transforms()
	_mesher = null


static func load_texture() -> Texture2D:
	var img: Image
	if FileAccess.file_exists(TEX_PATH):
		img = Image.load_from_file(ProjectSettings.globalize_path(TEX_PATH))
	else:
		img = load("res://scenes/player/backpack_paint.gd").new().bake()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ================================================================ 몸체

## 그 높이의 [반폭, 두께]
static func _row(y: float) -> Vector2:
	var last := ROWS.size() - 1
	if y <= ROWS[0][0]:
		return Vector2(ROWS[0][1], ROWS[0][2])
	for i in last:
		var b: Array = ROWS[i]
		var c: Array = ROWS[i + 1]
		if y <= c[0]:
			var a: Array = ROWS[maxi(i - 1, 0)]
			var d: Array = ROWS[mini(i + 2, last)]
			var t := inverse_lerp(b[0], c[0], y)
			var p := Vector2(b[1], b[2])
			var q := Vector2(c[1], c[2])
			return p.cubic_interpolate(q, Vector2(a[1], a[2]), Vector2(d[1], d[2]), t)
	return Vector2(ROWS[last][1], ROWS[last][2])


## 뒤 칸 바깥면의 z (앞주머니를 빼고). 가운데가 평평하고 모서리가 둥근 네모
static func _front(x: float, y: float) -> float:
	var r := _outer_row(y)
	var t := pow(1.0 - pow(minf(absf(x) / r.x, 1.0), 3.6), 1.0 / 3.6)
	return BACK + OUTER_BACK + (r.y - OUTER_BACK) * (0.5 + 0.5 * t)


## 뒤 칸의 그 높이의 [반폭, 등에서 바깥면까지]
static func _outer_row(y: float) -> Vector2:
	var r := _row(ROWS[0][0] + (y - ROWS[0][0]) / OUTER_H)
	return Vector2(r.x * OUTER_W, r.y)


static func _uv(r: Rect2, u: float, v: float) -> Vector2:
	var q := r.grow(-2.0)
	return (q.position + q.size * Vector2(clampf(u, 0, 1), clampf(v, 0, 1))) / TEX_SIZE


static func _front_uv(p: Vector3) -> Vector2:
	return _uv(R_FRONT, p.x / PLANE_X + 0.5, (PLANE_TOP - p.y) / PLANE_H)


static func _side_uv(p: Vector3) -> Vector2:
	return _uv(R_SIDE, (p.z - PLANE_Z) / PLANE_D, (PLANE_TOP - p.y) / PLANE_H)


const W0 := {0: 1.0}


func _tri(m, a: Vector3, b: Vector3, c: Vector3, out: Vector3, front: bool) -> void:
	if front:
		m.tri_out(a, b, c, W0, _front_uv(a), _front_uv(b), _front_uv(c), out)
	else:
		m.tri_out(a, b, c, W0, _side_uv(a), _side_uv(b), _side_uv(c), out)


## 둥근 네모 고리. z0~z1 사이, 가운데 x0. front_e·back_e가 클수록 그쪽 모서리가 각지다
static func _ring(x0: float, y: float, hw: float, z0: float, z1: float, front_e: float, back_e: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for j in RING_N:
		var a := TAU * j / RING_N
		var e := 2.0 / (front_e if cos(a) > 0.0 else back_e)
		ring.append(Vector3(x0 + hw * signf(sin(a)) * pow(absf(sin(a)), e), y, lerpf(z0, z1, 0.5 + 0.5 * signf(cos(a)) * pow(absf(cos(a)), e))))
	return ring


const RING_N := 40


## 고리들을 아래에서 위로 이어 닫힌 덩어리를 만든다
func _loft(m, rings: Array) -> void:
	for i in rings.size() - 1:
		var low := _center(rings[i])
		var high := _center(rings[i + 1])
		var mid := (low + high) * 0.5
		mid.y = clampf(mid.y, lerpf(rings[0][0].y, rings[-1][0].y, 0.15), lerpf(rings[0][0].y, rings[-1][0].y, 0.75))
		for j in RING_N:
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i + 1][j]
			var c: Vector3 = rings[i + 1][(j + 1) % RING_N]
			var d: Vector3 = rings[i][(j + 1) % RING_N]
			var nrm := (c - a).cross(d - b).normalized()
			var out := (a + b + c + d) * 0.25 - mid
			var front := nrm.z * signf(nrm.dot(out)) > 0.5
			_tri(m, a, b, c, out, front)
			_tri(m, a, c, d, out, front)
	for top in [false, true]:
		var ring: PackedVector3Array = rings[-1] if top else rings[0]
		var mid := _center(ring) + Vector3(0, 0.001 if top else -0.001, 0)
		for j in RING_N:
			_tri(m, mid, ring[j], ring[(j + 1) % RING_N], Vector3.UP if top else Vector3.DOWN, false)


static func _center(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in ring:
		sum += p
	return sum / ring.size()


## 등판 칸과 그 위에 겹친 뒤 칸. 둘 사이가 골이 져서 층이 보인다
func _build_shell(m) -> void:
	var inner := []
	var outer := []
	for i in ROWS.size():
		for k in (2 if i < ROWS.size() - 1 else 1):
			var y: float = ROWS[i][0] if k == 0 else (ROWS[i][0] + ROWS[i + 1][0]) * 0.5
			var r := _row(y)
			inner.append(_ring(0.0, y, r.x, BACK, BACK + r.y * INNER, 3.0, 7.0))
			var oy: float = ROWS[0][0] + (y - ROWS[0][0]) * OUTER_H
			outer.append(_ring(0.0, oy, r.x * OUTER_W, BACK + OUTER_BACK, BACK + r.y, 3.6, 3.0))
	_loft(m, inner)
	_loft(m, outer)
	# 뒤 칸을 여는 지퍼: 앞주머니 위에서 꼭대기를 넘어 반대쪽까지
	var line := PackedVector3Array()
	var nrm := PackedVector3Array()
	for i in 37:
		line.append(_zip_at(i / 36.0))
		nrm.append(Vector3(line[i].x * 2.0, maxf(line[i].y - 0.78, 0.0) * 3.0, 1.0).normalized())
	_ribbon(m, line, nrm, 0.0046, 0.0016, R_PLASTIC, [])


## 뒤 칸 지퍼가 지나는 자리 (0 왼쪽 아래 ~ 1 오른쪽 아래)
static func _zip_at(t: float) -> Vector3:
	var a := PI * t
	var y := lerpf(0.7, 0.858, pow(sin(a), 0.62))
	var x := -signf(cos(a)) * pow(absf(cos(a)), 0.62) * 0.098
	x = clampf(x, -_outer_row(y).x * 0.86, _outer_row(y).x * 0.86)
	return Vector3(x, y, _front(x, y) + 0.0008)


## 앞면 위로 도드라진 조각. 가장자리 edge 폭만큼 둥글게 솟는다. bottom: 아래쪽 반폭을 따로 줄 때
func _patch(m, half_w: float, y0: float, y1: float, high: float, edge: float, corner: float, nx: int, ny: int, bottom := 0.0) -> void:
	var grid := []
	for j in ny + 1:
		var row := PackedVector3Array()
		var y := lerpf(y0, y1, 0.5 - 0.5 * cos(PI * j / ny))
		var hw := lerpf(bottom if bottom > 0.0 else half_w, half_w, float(j) / ny)
		for i in nx + 1:
			var x := -hw * cos(PI * i / nx)
			var q := Vector2(absf(x) - hw + corner, absf(y - (y0 + y1) * 0.5) - (y1 - y0) * 0.5 + corner)
			var d := corner - Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() - minf(maxf(q.x, q.y), 0.0)
			var t := clampf(d / edge, 0.0, 1.0)
			var z := _front(x, y) + (high * sqrt(1.0 - (1.0 - t) * (1.0 - t)) if d > 0.0 else -0.004) - 0.0006
			row.append(Vector3(x, y, z))
		grid.append(row)
	for j in ny:
		for i in nx:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j + 1][i]
			var c: Vector3 = grid[j + 1][i + 1]
			var d: Vector3 = grid[j][i + 1]
			var front := absf((c - a).cross(d - b).normalized().x) < 0.75 # 가파른 옆벽은 옆면 그림을 쓴다 (결이 늘어지지 않게)
			_tri(m, a, b, c, Vector3.BACK, front)
			_tri(m, a, c, d, Vector3.BACK, front)


func _build_front(m) -> void:
	_patch(m, 0.101, 0.583, 0.703, 0.031, 0.02, 0.022, 22, 16, 0.104) # 넓은 앞주머니
	_patch(m, 0.1035, 0.6935, 0.7125, 0.036, 0.0075, 0.0075, 22, 6) # 주머니 덮개
	_patch(m, 0.0275, 0.7815, 0.8065, 0.0034, 0.0016, 0.0022, 8, 4) # 금색 이름표


func _build_sides(m) -> void:
	for s: float in [-1.0, 1.0]:
		var rings := []
		# [높이, 바깥으로 나온 폭, 앞뒤 반폭]. 위 끝은 고무줄로 오므린다
		for r: Array in [[0.578, 0.008, 0.026], [0.582, 0.015, 0.035], [0.594, 0.0195, 0.041], [0.63, 0.0215, 0.043], [0.655, 0.02, 0.042],
				[0.661, 0.0175, 0.04], [0.665, 0.0195, 0.0415], [0.67, 0.0185, 0.041], [0.672, 0.0155, 0.038]]:
			rings.append(_ring(s * 0.1165, r[0], r[1], 0.108 - r[2], 0.108 + r[2], 4.0, 4.0))
		_loft(m, rings)


## 원숭이 인형. 줄의 가운데 마디가 머리, 끝 마디가 배 아래다. 몸은 가운데 뼈에 통째로 매달린다
## (줄 끝에 매달면 가벼운 끈처럼 휘날린다)
func _build_monkey(c: Chain) -> void:
	c.drag = 0.7
	c.calm = 7.0
	var w := {c.bones[1]: 1.0}
	var o := c.rest[1] + Vector3(-0.017, 0.012, 0) # 배낭에 박히지 않게 바깥으로 내어 단다
	var turn := Basis(Vector3.UP, deg_to_rad(-52.0)) # 얼굴이 뒤쪽 바깥을 본다
	var put := func(at: Vector3, r: Vector3, region: Rect2, tilt := Basis.IDENTITY) -> void:
		_blob(_mesher, o + turn * at, r, region, w, turn * tilt)
	put.call(Vector3(0, -0.02, 0), Vector3(0.0205, 0.0195, 0.0175), R_FUR) # 머리
	put.call(Vector3(0, -0.0235, 0.0105), Vector3(0.0145, 0.0125, 0.0095), R_CREAM)
	put.call(Vector3(0, -0.0275, 0.0185), Vector3(0.0072, 0.005, 0.0045), R_CREAM) # 주둥이
	put.call(Vector3(0, -0.055, 0), Vector3(0.0155, 0.0195, 0.0135), R_FUR) # 몸
	put.call(Vector3(0, -0.056, 0.0065), Vector3(0.0095, 0.0135, 0.0082), R_CREAM) # 배
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(s * 0.0205, -0.019, -0.001), Vector3(0.0075, 0.0085, 0.0042), R_CREAM) # 귀
		put.call(Vector3(s * 0.0058, -0.02, 0.0192), Vector3(0.0022, 0.0029, 0.0018), R_PLASTIC) # 눈
		var arm := Basis(Vector3.BACK, s * deg_to_rad(48.0))
		put.call(Vector3(s * 0.0195, -0.055, 0.002), Vector3(0.0058, 0.0145, 0.0058), R_FUR, arm)
		put.call(Vector3(s * 0.0295, -0.0645, 0.002), Vector3(0.0058, 0.0058, 0.0056), R_CREAM)
		var leg := Basis(Vector3.BACK, s * deg_to_rad(20.0))
		put.call(Vector3(s * 0.0095, -0.0775, 0.002), Vector3(0.0064, 0.0135, 0.0064), R_FUR, leg)
		put.call(Vector3(s * 0.0135, -0.0895, 0.0045), Vector3(0.0066, 0.0056, 0.0078), R_CREAM)


## 둥근 덩어리. r: 축마다 반지름
func _blob(m, c: Vector3, r: Vector3, region: Rect2, w: Dictionary, turn := Basis.IDENTITY) -> void:
	const ROWS_N := 7
	const COLS_N := 10
	var at := func(i: int, j: int) -> Vector3:
		var a := PI * i / ROWS_N
		var b := TAU * j / COLS_N
		return c + turn * (Vector3(sin(a) * sin(b), cos(a), sin(a) * cos(b)) * r)
	for i in ROWS_N:
		for j in COLS_N:
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, (j + 1) % COLS_N), at.call(i, (j + 1) % COLS_N)]
			var uv := []
			for k in 4:
				uv.append(_uv(region, 0.15 + 0.7 * absf(2.0 * (j + (1 if k > 1 else 0)) / COLS_N - 1.0), float(i + (1 if k in [1, 2] else 0)) / ROWS_N))
			var out: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25 - c
			m.tri_out(p[0], p[1], p[2], w, uv[0], uv[1], uv[2], out)
			m.tri_out(p[0], p[2], p[3], w, uv[0], uv[2], uv[3], out)


func _build_handle(m) -> void:
	var line := PackedVector3Array()
	var nrm := PackedVector3Array()
	for i in 13:
		var a := PI * i / 12.0
		line.append(Vector3(-cos(a) * 0.027, 0.883 + pow(sin(a), 0.75) * 0.036, 0.077))
		nrm.append(Vector3(-cos(a), sin(a) + 0.2, 0).normalized())
	_ribbon(m, line, nrm, 0.0075, 0.0022, R_PAD, [])


# ================================================================ 끈 모양

## 납작한 끈. nrm: 점마다 납작한 면의 바깥 방향. w: 점마다 뼈 무게 (비우면 몸체에 붙은 것)
func _ribbon(m, line: PackedVector3Array, nrm: PackedVector3Array, half_w: float, half_t: float, region: Rect2, w: Array) -> void:
	var sec: Array[Vector2] = [Vector2(-1, -0.4), Vector2(-1, 0.4), Vector2(-0.82, 1), Vector2(0, 1.12), Vector2(0.82, 1), Vector2(1, 0.4), Vector2(1, -0.4), Vector2(0.82, -1), Vector2(-0.82, -1)]
	var n := sec.size()
	var rings: Array[PackedVector3Array] = []
	var along := 0.0
	var us := PackedFloat32Array()
	for i in line.size():
		var t := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := t.cross(nrm[i]).normalized()
		var up := side.cross(t)
		if i > 0:
			along += line[i].distance_to(line[i - 1])
		us.append(along / (PAD_LENGTH if region == R_PAD else 0.3))
		var ring := PackedVector3Array()
		for q in sec:
			ring.append(line[i] + side * q.x * half_w + up * q.y * half_t)
		rings.append(ring)
	for i in line.size() - 1:
		var wa: Dictionary = w[i] if w else W0
		var wb: Dictionary = w[i + 1] if w else W0
		var mid := (line[i] + line[i + 1]) * 0.5
		for j in n:
			var k := (j + 1) % n
			var a := rings[i][j]
			var b := rings[i + 1][j]
			var c := rings[i + 1][k]
			var d := rings[i][k]
			var va := sec[j].x * 0.5 + 0.5
			var vb := sec[k].x * 0.5 + 0.5
			_quad(m, [a, b, c, d], (a + b + c + d) * 0.25 - mid, wa, wb,
				[_uv(region, us[i], va), _uv(region, us[i + 1], va), _uv(region, us[i + 1], vb), _uv(region, us[i], vb)])
	for e in [0, line.size() - 1]:
		var wt: Dictionary = w[e] if w else W0
		var out := line[e] - line[1 if e == 0 else e - 1]
		var uv := _uv(region, us[e], 0.5)
		for j in n:
			m.tri_out(line[e], rings[e][j], rings[e][(j + 1) % n], wt, uv, uv, uv, out)


## p: 네 점 (0·3번은 무게 wa, 1·2번은 wb)
func _quad(m, p: Array, out: Vector3, wa: Dictionary, wb: Dictionary, uv: Array) -> void:
	if (p[2] - p[0]).cross(p[1] - p[0]).dot(out) >= 0.0:
		m.tri(p[0], p[1], p[2], wa, wb, wb, uv[0], uv[1], uv[2])
		m.tri(p[0], p[2], p[3], wa, wb, wa, uv[0], uv[2], uv[3])
	else:
		m.tri(p[0], p[2], p[1], wa, wb, wb, uv[0], uv[2], uv[1])
		m.tri(p[0], p[3], p[2], wa, wa, wb, uv[0], uv[3], uv[2])


## 둥근 줄
func _cord(m, line: PackedVector3Array, radius: float, region: Rect2, hub: Vector3) -> void:
	var nrm := PackedVector3Array()
	for p in line:
		nrm.append((p - hub).normalized())
	_ribbon(m, line, nrm, radius, radius, region, [])


## 모서리를 깎은 상자. c: 가운데, h: 크기의 반
func _box(m, c: Vector3, h: Vector3, region: Rect2, bevel: float, w := W0, turn := Basis.IDENTITY) -> void:
	var pts := PackedVector3Array()
	for i in 8:
		var s := Vector3(1 if i & 4 else -1, 1 if i & 2 else -1, 1 if i & 1 else -1)
		for k in 3: # 꼭짓점마다 세 점으로 깎는다 (k축 면 위의 점)
			var q := h - Vector3.ONE * bevel
			q[k] = h[k]
			pts.append(c + s * q)
	var faces := []
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var f := []
			for i in 8:
				if signf(pts[i * 3 + k][k] - c[k]) == s:
					f.append(pts[i * 3 + k])
			faces.append([f[0], f[1], f[3], f[2]])
	for i in 8:
		faces.append([pts[i * 3], pts[i * 3 + 1], pts[i * 3 + 2]])
		for axis in 3:
			var bit: int = [4, 2, 1][axis]
			if i & bit:
				continue
			var j := i | bit
			var k0 := (axis + 1) % 3
			var k1 := (axis + 2) % 3
			faces.append([pts[i * 3 + k0], pts[j * 3 + k0], pts[j * 3 + k1], pts[i * 3 + k1]])
	for f: Array in faces:
		var mid := Vector3.ZERO
		for p: Vector3 in f:
			mid += p / f.size()
		var uv := _uv(region, 0.5, 0.5 - 0.35 * clampf((mid.y - c.y) / h.y, -1.0, 1.0)) # 위를 보는 면이 밝다
		for i in f.size() - 2:
			m.tri_out(c + turn * (f[0] - c), c + turn * (f[i + 1] - c), c + turn * (f[i + 2] - c), w, uv, uv, uv, turn * (mid - c))


# ================================================================ 흔들리는 끈 만들기

func _add_bone(at: Vector3, basis := Basis.IDENTITY) -> int:
	var i := skeleton.get_bone_count()
	skeleton.add_bone("pack_%d" % i)
	skeleton.set_bone_parent(i, CharacterModel.B.CHEST)
	var rest := Transform3D(basis, at - CHEST)
	skeleton.set_bone_rest(i, rest)
	skeleton.set_bone_pose(i, rest)
	return i


## 매단 자리에서 아래로 늘어지는 끈. tip: 끝에 달린 조각의 크기 (반)
func _add_chain(at: Vector3, length: float, nodes: int, width: Vector3, half_w: float, half_t: float, wall := Vector3.ZERO, body := false, tip := Vector3.ZERO) -> Chain:
	var c := Chain.new()
	c.seg = length / (nodes - 1)
	c.width = width
	c.wall = wall
	c.body = body
	var basis := _hang_basis(Vector3.UP, width)
	for i in nodes:
		c.rest.append(at + Vector3.DOWN * c.seg * i)
		c.bones.append(_add_bone(c.rest[i], basis))
	c.pos = c.rest.duplicate()
	c.prev = c.rest.duplicate()
	_chains.append(c)
	var line := PackedVector3Array()
	var nrm := PackedVector3Array()
	var w := []
	for i in nodes:
		for k in (3 if i < nodes - 1 else 1):
			line.append(c.rest[i] + Vector3.DOWN * c.seg * k / 3.0)
			nrm.append(basis.z)
			w.append({c.bones[i]: 1.0} if k == 0 else {c.bones[i]: 1.0 - k / 3.0, c.bones[i + 1]: k / 3.0})
	_ribbon(_mesher, line, nrm, half_w, half_t, R_WEB if half_w > half_t else R_CORD, w)
	_mesher.flat = true
	var end := {c.bones[nodes - 1]: 1.0}
	if tip != Vector3.ZERO:
		_box(_mesher, c.rest[nodes - 1], tip, R_PLASTIC, 0.0011, end)
	else: # 접어 박은 끝
		var h := Vector3(half_w, 0.0045, half_t * 2.0) if absf(width.x) > 0.5 else Vector3(half_t * 2.0, 0.0045, half_w)
		_box(_mesher, c.rest[nodes - 1], h * Vector3(1.06, 1, 1.06), R_WEB, 0.0007, end)
	_mesher.flat = false
	return c


static func _hang_basis(up: Vector3, width: Vector3) -> Basis:
	var x := (width - up * width.dot(up)).normalized()
	return Basis(x, up, x.cross(up))


func _build_strap(side: float, high: TriangleMesh, low: TriangleMesh) -> void:
	var st := Strap.new()
	var last := STRAP.size() - 1
	for i in last + 1:
		var p: Vector3 = STRAP[i]
		var n := Vector3(0, 0.3, 1.0).normalized() if i == 0 else Vector3(1, 0, 0)
		if i > 0 and i < last:
			# 몸속의 한 점에서 바깥으로 나가는 선이 몸 표면과 만나는 곳
			var hub := Vector3(p.x, 0.88, 0.0) if i <= OVER_END else Vector3(0, p.y, 0.012)
			var dir := (p - hub).normalized()
			var begin := hub + dir * 0.25
			var hit := (high if i <= OVER_END else low).intersect_ray(Vector3(begin.x * side, begin.y, begin.z), Vector3(-dir.x * side, -dir.y, -dir.z))
			if hit:
				dir = (dir + Vector3(hit.normal.x * side, hit.normal.y, hit.normal.z) * signf(hit.normal.dot(Vector3(dir.x * side, dir.y, dir.z)))).normalized()
				p = Vector3(hit.position.x * side, hit.position.y, hit.position.z)
			n = dir
			p += dir * (0.0058 if i <= PAD_END else 0.003)
		st.rest.append(Vector3(p.x * side, p.y, p.z))
		st.out.append(Vector3(n.x * side, n.y, n.z))
		st.follow.append({0: 1.0, 1: 0.35, last: 1.0, last - 1: 0.5, last - 2: 0.15}.get(i, 0.0))
		st.bones.append(_add_bone(st.rest[i]))
	var smooth := st.out.duplicate() # 이웃과 고르게 해서 끈이 비틀리지 않게
	for i in range(1, last):
		smooth[i] = (st.out[i - 1] + st.out[i] * 2.0 + st.out[i + 1]).normalized()
	st.out = smooth
	st.lift.resize(last + 1)
	st.vel.resize(last + 1)
	_straps.append(st)

	for part in [[0, PAD_END, 0.0135, 0.0042, R_PAD], [PAD_END, last, 0.0055, 0.0012, R_WEB]]:
		var line := PackedVector3Array()
		var nrm := PackedVector3Array()
		var w := []
		for i in range(part[0], part[1] + 1):
			for k in (4 if i < part[1] else 1):
				var t := k / 4.0
				var j := mini(i + 1, last)
				line.append(st.rest[i].cubic_interpolate(st.rest[j], st.rest[maxi(i - 1, 0)], st.rest[mini(i + 2, last)], t))
				nrm.append(st.out[i].lerp(st.out[j], t).normalized())
				w.append({st.bones[i]: 1.0} if k == 0 else {st.bones[i]: 1.0 - t, st.bones[j]: t})
		_ribbon(_mesher, line, nrm, part[2], part[3], part[4], w)
	# 길이 조절 고리
	_mesher.flat = true
	var along := (st.rest[PAD_END - 1] - st.rest[PAD_END + 1]).normalized()
	var face := (st.out[PAD_END] - along * along.dot(st.out[PAD_END])).normalized()
	_box(_mesher, st.rest[PAD_END], Vector3(0.0115, 0.0055, 0.0046), R_PLASTIC, 0.0016, {st.bones[PAD_END]: 1.0}, Basis(along.cross(face), along, face))
	_mesher.flat = false


# ================================================================ 흔들림 (화면 프레임마다)

## puppet.gd가 자세를 적용한 바로 뒤에 부른다
func simulate(delta: float) -> void:
	if delta <= 0.0 or not visible:
		return
	var base := skeleton.get_global_transform_interpolated()
	var chest := base * skeleton.get_bone_global_pose(CharacterModel.B.CHEST)
	var pack := chest * transform # 배낭 기준 좌표 → 월드
	delta = minf(delta, 0.05)
	if not _ready_sim or chest.origin.distance_to(_chest_pos) > 0.8: # 처음이거나 순간이동
		_ready_sim = true
		_chest_pos = chest.origin
		_chest_vel = Vector3.ZERO
		for c in _chains:
			for i in c.rest.size():
				c.pos[i] = pack * (c.rest[i] - AT)
			c.prev = c.pos.duplicate()
			c.from = c.pos[0]
	var vel := (chest.origin - _chest_pos) / delta
	_chest_pos = chest.origin
	# 빠르기를 한 번 부드럽게 해서 가속도를 얻는다 (물리 틱과 화면 프레임이 어긋나도 튀지 않게)
	var accel := (vel - _chest_vel) / (0.03 + delta)
	_chest_vel += accel * delta
	var steps := clampi(ceili(delta * 120.0 - 0.1), 1, 5)
	var h := delta / steps
	for k in steps:
		_step_straps(h, accel, chest.basis)
	var solids := _solids(base)
	var inv := pack.affine_inverse()
	var ratio := h / _last_h if _last_h > 0.0 else 1.0 # 프레임 길이가 달라져도 빠르기가 이어지게
	for c in _chains:
		var to := pack * (c.rest[0] - AT)
		for k in steps:
			_step_chain(c, c.from.lerp(to, float(k + 1) / steps), h, ratio if k == 0 else 1.0, pack, inv, solids)
		c.from = to
	_last_h = h
	_pose_bones(chest, pack)


## 부딪히는 몸 [한쪽 끝, 다른 끝, 반지름]
func _solids(base: Transform3D) -> Array:
	var b := CharacterModel.B
	var hips := base * skeleton.get_bone_global_pose(b.HIPS)
	var out := [[hips * Vector3(0.03, 0.02, -0.005), hips * Vector3(-0.03, 0.02, -0.005), 0.079]]
	for leg in [[b.THIGH_L, b.SHIN_L], [b.THIGH_R, b.SHIN_R]]:
		out.append([base * skeleton.get_bone_global_pose(leg[0]).origin, base * skeleton.get_bone_global_pose(leg[1]).origin, 0.056])
	return out


func _step_chain(c: Chain, anchor: Vector3, h: float, ratio: float, pack: Transform3D, inv: Transform3D, solids: Array) -> void:
	var n := c.pos.size()
	var keep := exp(-c.drag * h) * ratio
	var carry := anchor - c.pos[0]
	var settle := 1.0 - exp(-c.calm * h)
	for i in range(1, n):
		var p := c.pos[i]
		var step := ((p - c.prev[i]) * keep).lerp(carry, settle).limit_length(0.12)
		c.prev[i] = p
		c.pos[i] = p + step + Vector3.DOWN * GRAVITY * h * h
	c.pos[0] = anchor
	for it in 3:
		for i in range(1, n):
			var d := c.pos[i] - c.pos[i - 1]
			var fix := d * (1.0 - c.seg / maxf(d.length(), 1e-5))
			if i == 1:
				c.pos[i] -= fix
			else:
				c.pos[i] -= fix * 0.5
				c.pos[i - 1] += fix * 0.5
			if i >= 2: # 너무 날카롭게 접히지 않게 편다
				var e := c.pos[i] - c.pos[i - 2]
				var l := e.length()
				if l < c.seg * 1.75 and l > 1e-5:
					c.pos[i] += e * (c.seg * 1.75 / l - 1.0) * 0.4
	for i in range(1, n):
		if c.wall != Vector3.ZERO:
			var q := inv * c.pos[i]
			var deep := (c.rest[0] - AT).dot(c.wall) - q.dot(c.wall)
			if deep > 0.0:
				c.pos[i] = pack * (q + c.wall * deep)
				c.prev[i] = c.prev[i].lerp(c.pos[i] - carry, 0.3) # 스치며 배낭과 같은 빠르기가 된다
		if c.body:
			# 배낭 속으로 들어가면 바닥·앞면·옆면 중 가까운 쪽으로 밀어낸다
			var q := inv * c.pos[i] + AT
			var r := _row(q.y)
			var low := q.y - ROWS[0][0] as float
			var front := BACK + r.y - q.z
			var flank := r.x - absf(q.x)
			if low > 0.0 and front > 0.0 and flank > 0.0 and q.z > BACK and q.y < 0.89:
				if low <= front and low <= flank:
					q.y -= low
				elif front <= flank:
					q.z += front
				else:
					q.x += flank * signf(q.x)
				c.pos[i] = pack * (q - AT)
				c.prev[i] = c.prev[i].lerp(c.pos[i], 0.3)
			for s: Array in solids:
				var away := c.pos[i] - Geometry3D.get_closest_point_to_segment(c.pos[i], s[0], s[1])
				if away.length() < s[2]:
					c.pos[i] += away.normalized() * (s[2] - away.length())
					c.prev[i] = c.prev[i].lerp(c.pos[i], 0.3)


## 몸이 아래로 떨어지면 어깨끈은 떠오르고, 착지하면 눌려 붙는다. 점마다 따로 출렁이고 이웃에게 끌린다
func _step_straps(h: float, accel: Vector3, basis: Basis) -> void:
	var force := -accel + Vector3.DOWN * 9.8
	var slack := maxf(position.y - (AT.y - CHEST.y), 0.0) # 배낭이 떠오른 만큼 끈이 남는다
	for st in _straps:
		var last := st.lift.size() - 1
		for i in range(1, last):
			var loose := sin(PI * i / last) # 가운데로 갈수록 자유롭다
			var pull := (st.lift[i - 1] + st.lift[i + 1]) * 0.5 - st.lift[i]
			var push := force.dot(basis * st.out[i]) * 0.75 + slack * 420.0 * loose
			st.vel[i] += (push + pull * 900.0 - st.lift[i] * 420.0 - st.vel[i] * 13.0) * h
			st.lift[i] += st.vel[i] * h
			if st.lift[i] < 0.0: # 몸에 닿았다
				st.lift[i] = 0.0
				st.vel[i] = maxf(st.vel[i], -st.vel[i] * 0.2)


func _pose_bones(chest: Transform3D, pack: Transform3D) -> void:
	var inv := chest.affine_inverse()
	var rot := chest.basis.get_rotation_quaternion().inverse()
	for c in _chains:
		var n := c.pos.size()
		var width := pack.basis * c.width
		for i in n:
			var up := (c.pos[maxi(i - 1, 0)] - c.pos[mini(i + 1, n - 1)]).normalized()
			skeleton.set_bone_pose_position(c.bones[i], inv * c.pos[i])
			skeleton.set_bone_pose_rotation(c.bones[i], rot * _hang_basis(up, width).get_rotation_quaternion())
	for st in _straps:
		var last := st.rest.size() - 1
		for i in last + 1:
			var on_body := st.rest[i] - CHEST
			var on_pack := transform * (st.rest[i] - AT)
			var lift := STRAP_LIFT * tanh(st.lift[i] / STRAP_LIFT) * sin(PI * i / last)
			skeleton.set_bone_pose_position(st.bones[i], on_body.lerp(on_pack, st.follow[i]) + st.out[i] * lift)
