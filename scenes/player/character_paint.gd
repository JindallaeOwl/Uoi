@tool
class_name CharacterPaint
extends RefCounted
## 캐릭터 텍스처 아틀라스를 코드로 칠한다. 영역은 CharacterModel.R_*.
## 각 함수는 영역 안의 (u, v)를 받는다. 관 모양 부위는 u 0.5가 정면, v 0이 위.
## 색은 레퍼런스(ref/char_front.png, char_side_back.png)에서 뽑았다.
## 고친 뒤에는 tools/bake_atlas.gd로 다시 굽는다.

const SKIN := Color("fdd6cc")
const SKIN_SH := Color("eba28a") # 그늘은 어둡게가 아니라 주황빛으로
const PEACH := Color("fac0a8")
const FACE_SH := Color("f7aa87")
const NECK_SH := Color("e8937a") # 턱 밑 목의 그늘
const LEG := Color("f2c9ca")
const LEG_SH := Color("e3a9a8")
const ANKLE := Color("e5a090")
const HAIR := Color("d5d0ca")
const HAIR_HI := Color("e1dfdb")
const HAIR_LOW := Color("d2b199")
const HAIR_IN := Color("d2ac8e")
const HAIR_IN_SH := Color("a4795a")
const STREAK := Color("7a5a52")
const WHITE := Color("fbfbfd")
const WHITE_SH := Color("c9ccd3")
const BASE := Color("e4ddd6") # 소체의 기본 속옷
const BASE_SH := Color("c2b6ad")
const SHORTS := Color("e6e0da")
const SHORTS_SH := Color("cdb9a9")
const LID := Color("744a30")
const IRIS := Color("94a968")
const IRIS_D := Color("727c4a")
const SCLERA := Color("f0cfc5")
const SHOE_GRAY := Color("c6c9ce")
const FLEECE := Color("c9cacd") # 후드티 연회색 플리스
const FLEECE_SH := Color("9fa0a8")
const FLEECE_HI := Color("d9dadc")
const ZIP := Color("4d4e54")


## 그림을 정하는 코드의 지문. 구울 때 함께 저장해 두고, 다르면 아틀라스가 옛것이다.
## 이 파일 전체와, 그림이 참조하는 character_model.gd의 상수·static 함수를 본다.
static func stamp() -> String:
	var text := FileAccess.get_file_as_string("res://scenes/player/character_paint.gd")
	var keep := false
	for line in FileAccess.get_file_as_string("res://scenes/player/character_model.gd").split("\n"):
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		if not line.begins_with("\t") and not line.begins_with("]"):
			keep = line.begins_with("const ") or line.begins_with("static func ")
		if keep:
			text += line + "\n"
	return text.replace("\r", "").md5_text()


func bake() -> Image:
	var img := Image.create(int(CharacterModel.ATLAS_SIZE.x), int(CharacterModel.ATLAS_SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5))
	_fill(img, CharacterModel.R_HEAD, face)
	_fill(img, CharacterModel.R_HAIR_OUTER, hair_outer)
	_fill(img, CharacterModel.R_HAIR_INNER, hair_inner)
	_fill(img, CharacterModel.R_HAIR_CAP, hair_cap)
	_fill(img, CharacterModel.R_TANK, tank, 3.0)
	_fill(img, CharacterModel.R_TORSO_UP, torso_up, 3.0)
	_fill(img, CharacterModel.R_TORSO_LOW, torso_low)
	_fill(img, CharacterModel.R_FOOT, foot)
	_fill(img, CharacterModel.R_SHORTS, shorts)
	_fill(img, CharacterModel.R_NECK, neck)
	_fill(img, CharacterModel.R_LEG, leg)
	_fill(img, CharacterModel.R_ARM, arm)
	_fill(img, CharacterModel.R_SHOE, shoe)
	_fill(img, CharacterModel.R_HOODIE, hoodie)
	_fill(img, CharacterModel.R_SLEEVE, sleeve)
	_fill(img, CharacterModel.R_HOOD, hood)
	return img


## inset: 메시가 쓰는 범위(region_uv)가 영역 끝에서 안쪽으로 들어온 폭 (px). 무늬를 메시에 정확히 맞춰야 할 때 준다
func _fill(img: Image, r: Rect2, fn: Callable, inset := 0.0) -> void:
	var w := int(r.size.x)
	var h := int(r.size.y)
	for py in h:
		for px in w:
			img.set_pixel(int(r.position.x) + px, int(r.position.y) + py, fn.call((px + 0.5 - inset) / (w - inset * 2.0), (py + 0.5 - inset) / (h - inset * 2.0)))


# ================================================================ 얼굴

const EYE_Y := 1.0555 # 눈 중심 높이
const EYE_X := 0.033

## 얼굴: 정면 투영 (CharacterModel.FACE_PLANE). x, y는 모델 좌표 (m).
func face(u: float, v: float) -> Color:
	var fp := CharacterModel.FACE_PLANE
	var x := fp.position.x + u * fp.size.x
	var y := fp.position.y - v * fp.size.y
	var ax := absf(x)
	# 콧등 둘레는 밝은 분홍, 볼로 갈수록 살구색, 이마와 턱은 따뜻한 주황빛
	var c := Color("ffd8d0")
	c = c.lerp(PEACH, smoothstep(0.35, 1.7, sqrt(_ell(x, y, 0.0, 1.041, 0.031, 0.021))))
	c = c.lerp(FACE_SH, smoothstep(1.014, 0.992, y + ax * 0.12) * 0.85)
	c = c.lerp(FACE_SH, smoothstep(0.045, 0.085, ax) * 0.4)
	c = _forehead(c, y)
	c = c.lerp(NECK_SH, smoothstep(0.052, 0.097, ax) * smoothstep(1.045, 1.012, y) * 0.95) # 귀 밑과 턱 밑에서 목 색으로 서서히 이어진다
	if ax > 0.08 or y > 1.085: # 이목구비가 없는 곳
		return c
	for s: float in [-1.0, 1.0]:
		c = c.lerp(Color("f4a697"), clampf(1.0 - _ell(x, y, s * 0.038, 1.027, 0.022, 0.013), 0.0, 1.0) * 0.35) # 볼
		if absf(y - EYE_Y) < 0.026 and absf(x - s * EYE_X) < 0.028:
			c = _eye(c, x, y, s)
	c = c.lerp(Color.WHITE, clampf(1.0 - _ell(x, y, 0.0, 1.031, 0.02, 0.016), 0.0, 1.0) * 0.25) # 콧등의 밝은 빛
	c = c.lerp(SKIN_SH, _soft(_ell(x, y, 0.0, 1.0262, 0.0036, 0.0016), 0.9) * 0.08) # 코 밑
	c = c.lerp(Color("b0603f"), _soft(_ell(x, y, 0.0, 1.0062, 0.0044, 0.0011), 0.6) * 0.9) # 입
	return c


## 이마: 앞머리 밑에 옅은 그늘만 남기고 정수리까지 고른 살색으로. 머리카락 속면의 끝도 이 색에서 시작한다
func _forehead(c: Color, y: float) -> Color:
	c = c.lerp(FACE_SH, smoothstep(1.04, 1.072, y) * 0.25)
	return c.lerp(SKIN, smoothstep(1.03, 1.105, y) * 0.85)


## 반쯤 감긴 멍한 눈. 색과 위치는 레퍼런스 정면 그림에서 잰 값.
## 굵고 흐린 갈색 윗눈꺼풀, 그 밑으로 잘린 올리브색 홍채, 살빛에 가까운 흰자.
func _eye(c: Color, x: float, y: float, s: float) -> Color:
	var ex := s * EYE_X
	var lx := (x - ex) * s # 바깥쪽이 +
	# 눈꺼풀 아랫선: 가운데가 높고 코 쪽 끝이 처진다
	var lid := EYE_Y + 0.0074 - 0.0018 * pow(maxf(-lx, 0.0) / 0.015, 3.0) - 0.0008 * pow(maxf(lx, 0.0) / 0.012, 2.0)
	var under := smoothstep(-0.0006, 0.0014, lid - y)
	# 눈두덩의 그늘과 눈 밑의 옅은 살구색 그늘
	c = c.lerp(Color("c98f70"), clampf(1.0 - _ell(x, y, ex + s * 0.002, lid + 0.0045, 0.019, 0.0058), 0.0, 1.0) * 0.6)
	c = c.lerp(Color("e09c84"), clampf(1.0 - _ell(x, y, ex + s * 0.002, EYE_Y - 0.0185, 0.0145, 0.0055), 0.0, 1.0) * 0.4)
	# 흰자
	c = c.lerp(SCLERA, _soft(_ell(x, y, ex - s * 0.001, EYE_Y - 0.001, 0.0158, 0.0138), 0.45) * under * 0.85)
	# 홍채: 아래로 갈수록 밝다. 테두리는 갈색이 도는 올리브
	var d := _ell(x, y, ex, EYE_Y, 0.0112, 0.0133)
	var iris := IRIS_D.lerp(IRIS, smoothstep(0.002, 0.014, lid - y))
	iris = iris.lerp(Color("a5b673"), clampf(1.0 - _ell(x, y, ex, EYE_Y - 0.0075, 0.0075, 0.005), 0.0, 1.0) * 0.6)
	iris = iris.lerp(Color("7f7448"), smoothstep(0.6, 1.0, d) * 0.75)
	iris = iris.lerp(Color("595d3b"), _soft(_ell(x, y, ex, EYE_Y + 0.0018, 0.0046, 0.0048), 0.45) * 0.8) # 동공
	iris = iris.lerp(LID, smoothstep(0.0045, 0.0, lid - y) * 0.45) # 눈꺼풀 그늘
	c = c.lerp(iris, _soft(d, 0.2) * under)
	# 윗눈꺼풀: 굵은 붓으로 그은 선. 위쪽은 흐리고 코 쪽 끝은 옅어진다
	var span := absf(lx + 0.001) / 0.0185
	if span < 1.0:
		var thick := 0.005 * (1.0 - pow(span, 4.0) * 0.45)
		var ink := smoothstep(-0.0012, 0.0006, y - lid) * smoothstep(0.0014, -0.0014, y - lid - thick) * (1.0 - smoothstep(0.86, 1.0, span))
		c = c.lerp(LID.lerp(Color("985f42"), smoothstep(0.002, -0.015, lx)), ink * 0.95)
	return c

# ================================================================ 머리카락

func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


## 붓 자국: 세로로 길고 폭이 제각각인 얼룩 (0~1)
func _brush(deg: float, y: float, width: float) -> float:
	var q := deg / width + sin(y * 38.0 + deg * 0.05) * 0.35
	var i := floorf(q)
	var f := smoothstep(0.0, 1.0, q - i)
	return lerpf(_hash(i), _hash(i + 1.0), f)


## 끝선 목록에서 이 각도의 [끝 높이, 가장 가까운 골까지의 각도, 그 골의 높이]
func _edge_info(edge: Array, deg: float) -> Array:
	var end := 1.0
	var near := 999.0
	var notch := 1.0
	var last := edge.size() - 1
	var closed: bool = edge[last][0] - edge[0][0] > 359.9 # 한 바퀴를 도는 목록 (양 끝이 같은 골)
	if closed and deg < edge[0][0]:
		deg += 360.0
	for i in edge.size():
		if i < edge.size() - 1 and deg >= edge[i][0] and deg <= edge[i + 1][0]:
			end = lerpf(edge[i][1], edge[i + 1][1], inverse_lerp(edge[i][0], edge[i + 1][0], deg))
		if (closed and (i == 0 or i == last)) or (i > 0 and i < last and edge[i][1] >= edge[i - 1][1] and edge[i][1] >= edge[i + 1][1]):
			var d := deg - float(edge[i][0])
			if absf(d) < absf(near):
				near = d
				notch = edge[i][1]
	return [end, near, notch]


## 앞머리에 그리는 가는 결 [정면 그림의 px 좌표들, 진하기]
const BANG_LINES := [
	[[Vector2(281, 170), Vector2(287, 186), Vector2(296, 203), Vector2(303, 218), Vector2(307, 231)], 0.6],
	[[Vector2(289, 160), Vector2(292, 168), Vector2(301, 184), Vector2(308, 202), Vector2(312, 220)], 0.28],
	[[Vector2(268, 178), Vector2(274, 194), Vector2(281, 210), Vector2(289, 226)], 0.25],
	[[Vector2(311, 186), Vector2(314, 195), Vector2(316, 206)], 0.5],
	[[Vector2(251, 178), Vector2(254, 188), Vector2(256, 196)], 0.5],
]


func hair_outer(u: float, v: float) -> Color:
	var deg := u * 360.0 - 180.0
	var y := CharacterModel.HAIR_TOP - v * CharacterModel.HAIR_SPAN
	var e := _edge_info(CharacterModel.HAIR_OUTER, deg)
	var front := 1.0 - smoothstep(30.0, 42.0, absf(deg))
	# 앞머리는 붓결이 오른쪽 아래로 쓸린다
	var sweep := deg + front * (1.17 - y) * 260.0
	var c := HAIR
	c = c.lerp(HAIR_HI, _brush(sweep, y, 9.0) * 0.6 * smoothstep(1.19, 1.15, y))
	c = c.lerp(HAIR_LOW, _brush(sweep + 500.0, y, 5.0) * lerpf(0.28, 0.16, front))
	c = c.lerp(HAIR_LOW, smoothstep(1.07, 0.985, y) * 0.95 * (1.0 - front * 0.6)) # 아래로 갈수록 갈색
	c = c.lerp(HAIR_HI, (1.0 - smoothstep(0.0, 0.014, absf(y - 1.125 - 0.008 * sin(deg * 0.16)))) * 0.35 * (1.0 - front)) # 은은한 윤기
	if front > 0.0:
		var p := Vector2(285.0 - CharacterModel.hair_x(deg, y) / 0.0013825, 1010.0 - y / 0.0013825)
		for l in BANG_LINES:
			var n: int = l[0].size()
			var ink := 0.0
			for i in n - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, l[0][i], l[0][i + 1])
				var along: float = (i + l[0][i].distance_to(q) / l[0][i].distance_to(l[0][i + 1])) / (n - 1) # 가운데가 굵고 양 끝이 가늘다
				ink = maxf(ink, (1.0 - smoothstep(0.0, 0.5 + 1.6 * sin(along * PI), p.distance_to(q))) * sin(along * PI))
			c = c.lerp(Color("9c8b80"), ink * float(l[1]))
		c = c.lerp(HAIR_LOW, smoothstep(222.0, 238.0, p.y) * 0.25)
	else:
		# 옆·뒤 갈래 사이의 골에서 위로 뻗는 어두운 붓선
		var t: float = (y - e[2]) / 0.035
		if t > -0.5 and t < 1.0 and absf(deg - e[1]) > 50.0:
			var w := 3.4 * (1.0 - maxf(t, 0.0))
			c = c.lerp(STREAK, (1.0 - smoothstep(w * 0.3, w, absf(e[1]))) * 0.2 * (1.0 - maxf(t, 0.0) * 0.5))
		# 뒤통수 가운데 갈래는 양옆 갈래 밑으로 들어가 있어 조금 어둡다
		if deg > 163.0 or deg < -161.0:
			c = c.lerp(HAIR_LOW, smoothstep(1.096, 1.078, y - 0.01 * absf(wrapf(deg - 180.0, -180.0, 180.0)) / 19.0) * 0.4)
		c = c.lerp(HAIR_LOW, (1.0 - smoothstep(0.0, 0.012, y - e[0])) * 0.35) # 끝자락
	return c

func hair_inner(u: float, v: float) -> Color:
	var deg := u * 360.0
	var y := CharacterModel.HAIR_TOP - v * CharacterModel.HAIR_SPAN
	var e := _edge_info(CharacterModel.HAIR_INNER, deg)
	if deg > 333.0: # 귀 뒤의 그늘진 속머리
		return HAIR_IN_SH.lerp(HAIR_IN, _brush(deg, y, 5.0) * 0.25)
	if deg < 80.0 or deg > 278.0:
		# 볼 옆 갈래: 앞쪽 것은 밝고, 귀 앞의 것은 그늘져 어둡다
		var lit := deg < 80.0
		var w := clampf((deg / 360.0 - (0.06 if lit else 0.78)) / 0.14, 0.0, 1.0)
		var k := (HAIR_LOW.lerp(HAIR, 0.3) if lit else HAIR_IN).lerp(HAIR_IN, _brush(deg, y, 7.0) * 0.45)
		k = k.lerp(HAIR_IN_SH, smoothstep(1.035, 1.07, y) * 0.35) # 겉머리 그늘
		k = k.lerp(HAIR_IN, smoothstep(1.0, 0.94, y) * 0.8)
		k = k.lerp(HAIR_IN_SH, smoothstep(0.6, 1.0, w) * 0.4) # 귀 쪽으로 어두워진다
		return k
	# 갈래마다 가운데는 밝고 가장자리와 골은 짙은 갈색
	var c := HAIR_IN.lerp(Color("d8bda9"), smoothstep(2.0, 10.0, absf(e[1])) * 0.95)
	c = c.lerp(HAIR_IN, _brush(deg, y, 6.0) * 0.25)
	c = c.lerp(HAIR_IN_SH, (1.0 - smoothstep(0.3, 4.0, absf(e[1]))) * smoothstep(1.05, 0.99, y) * 0.4) # 갈래 사이
	c = c.lerp(HAIR_IN, smoothstep(0.965, 0.935, y) * 0.5) # 끝
	# 겉갈래의 끝선을 따라 드리운 그늘
	var over: float = _edge_info(CharacterModel.HAIR_OUTER, wrapf(deg, -180.0, 180.0))[0]
	c = c.lerp(HAIR_IN_SH, (1.0 - smoothstep(0.0, 0.026, over - y)) * 0.6)
	return c


# ================================================================ 옷

## 머리카락 속면: 앞머리 틈으로 보이는 그늘진 이마에서 정수리의 어두운 갈색으로
func hair_cap(_u: float, v: float) -> Color:
	var y := 1.195 - v * 0.12
	var c := _forehead(PEACH, y).lerp(FACE_SH, smoothstep(1.077, 1.09, y) * 0.75)
	c = c.lerp(Color("b4705f"), smoothstep(1.08, 1.1, y) * 0.75)
	return c.lerp(Color("6a4a45"), smoothstep(1.092, 1.118, y))


func tank(u: float, v: float) -> Color:
	var row := clampf((1.0 - v) * 15.0, 0.0, 15.0)
	var p := CharacterModel.trunk_point(u, row)
	var ax := p.x
	var y := p.y
	var front := absf(u - 0.5) < 0.25
	var edge := CharacterModel.tank_edges(u, row)
	var inside := minf(edge.x, edge.y) # 천 가장자리까지의 거리. 바깥은 메시에서 잘려 있다
	var c := WHITE
	if front:
		c = c.lerp(WHITE_SH, smoothstep(0.85, 0.818, y + ax * ax * 4.0) * smoothstep(0.75, 0.818, y) * 0.5) # 가슴 아래로 넓게 번지는 그늘
	else:
		c = c.lerp(WHITE_SH, 0.08)
		c = c.lerp(WHITE_SH, clampf(1.0 - _ell(ax, y, 0.0, 0.84, 0.007, 0.06), 0.0, 1.0) * 0.4) # 등골
	c = c.lerp(WHITE_SH, smoothstep(0.045, 0.075, ax) * smoothstep(0.69, 0.76, y) * 0.5) # 옆구리
	# 허리에서 밑단으로 퍼지는 넓고 흐린 주름
	var fold := sin(u * TAU * 7.0 + sin(y * 30.0) * 0.6)
	c = c.lerp(WHITE_SH, smoothstep(0.2, 1.0, fold) * smoothstep(0.765, 0.7, y) * 0.32)
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.02, absf(y - 0.765))) * 0.18)
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.0025, inside)) * 0.45) # 테두리
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.005, y - 0.64)) * 0.5) # 밑단
	return c


## 소체 가슴·어깨. 기본 속옷은 나시보다 3mm 안쪽에서 끝나서, 나시를 입으면 보이지 않는다
func torso_up(u: float, v: float) -> Color:
	var row := 7.0 + clampf(1.0 - v, 0.0, 1.0) * 8.0
	var y := CharacterModel.trunk_point(u, row).y
	var edge := CharacterModel.tank_edges(u, row)
	var inside := minf(edge.x, edge.y)
	# 옷이 드리운 그늘. 팔 트임 쪽은 팔에 그늘이 없으므로, 팔에 닿기 전에 사라지게 속옷 바로 옆에만 얇게
	var shade := (1.0 - smoothstep(0.0, 0.005, -edge.x)) * 0.4 * smoothstep(-0.002, 0.004, edge.y)
	shade = maxf(shade, smoothstep(0.0, 0.0032, inside) * 0.22)
	var sk := SKIN.lerp(SKIN_SH, shade)
	sk = sk.lerp(NECK_SH, neck_shade(y))
	var c := BASE.lerp(BASE_SH, (1.0 - smoothstep(0.0, 0.0012, absf(inside - 0.0075))) * 0.35) # 가장자리 박음질
	return sk.lerp(c, smoothstep(0.0024, 0.0036, inside))


func torso_low(u: float, v: float) -> Color:
	var y := 0.835 - v * 0.27
	var fd := absf(u - 0.5)
	var c := BASE
	c = c.lerp(BASE_SH, smoothstep(0.14, 0.25, fd) * (1.0 - smoothstep(0.25, 0.4, fd)) * 0.3 * smoothstep(0.825, 0.78, y)) # 옆구리
	c = c.lerp(BASE_SH, (1.0 - smoothstep(0.0, 0.0025, absf(y - 0.672))) * 0.55) # 윗옷과 속바지의 경계
	return c


func shorts(u: float, v: float) -> Color:
	var y := 0.66 - v * 0.1
	var fd := absf(u - 0.5)
	var c := SHORTS
	c = c.lerp(SHORTS_SH, smoothstep(0.605, 0.638, y) * smoothstep(0.656, 0.646, y) * 0.65) # 나시가 드리운 그늘 (나시에 덮이는 허리는 원래 색)
	c = c.lerp(SHORTS_SH, clampf(1.0 - _ell(fd, y, 0.05, 0.6 , 0.17, 0.005), 0.0, 1.0) * 0.35) # 가로로 당겨진 주름
	c = c.lerp(SHORTS_SH, clampf(1.0 - _ell(fd, y, 0.42, 0.592, 0.1, 0.005), 0.0, 1.0) * 0.4)
	c = c.lerp(SHORTS_SH, (1.0 - smoothstep(0.0, 0.0014, absf(y - 0.573))) * 0.12) # 밑단 박음질
	c = c.lerp(SHORTS_SH, (1.0 - smoothstep(0.0, 0.004, y - 0.565)) * 0.5)
	return c


## 플리스의 보송한 결: 작은 얼룩이 밝거나 어둡게
## 값 잡음 (0~1). period > 0이면 x가 그 주기로 이어져 둘레 이음선이 생기지 않는다
func _vn(x: float, y: float, period := 0.0) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var ix1 := ix + 1.0
	if period > 0.0:
		ix = fposmod(ix, period)
		ix1 = fposmod(ix1, period)
	var a := _hash(ix + iy * 157.31)
	var b := _hash(ix1 + iy * 157.31)
	var c := _hash(ix + (iy + 1.0) * 157.31)
	var d := _hash(ix1 + (iy + 1.0) * 157.31)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## 회색 멜란지 기모. u: 둘레(0~1), y: 높이(m), around: 둘레 길이(m). wrap이면 u 0과 1이 이어진다
## 밝고 어두운 섬유가 세로로 짧게 섞인 결 + 넓고 옅은 얼룩 + 드문드문 일어난 보풀
func _fleece(c: Color, u: float, y: float, around: float, wrap := true) -> Color:
	var n1 := roundf(around * 900.0)
	var n2 := roundf(around * 1700.0)
	var n3 := maxf(roundf(around * 22.0), 1.0)
	var fib := _vn(u * n1, y * 170.0, n1 if wrap else 0.0) * 0.6 + _vn(u * n2 + 31.0, y * 320.0, n2 if wrap else 0.0) * 0.4
	var t := clampf((fib - 0.5) * 2.4, -1.0, 1.0)
	c = c.lerp(FLEECE_HI if t > 0.0 else FLEECE_SH, absf(t) * 0.2)
	var blot := _vn(u * n3 + 5.0, y * 22.0, n3 if wrap else 0.0) - 0.5 # 4cm 남짓한 옅은 얼룩
	c = c.lerp(FLEECE_SH if blot < 0.0 else FLEECE_HI, absf(blot) * 0.1)
	# 보풀: 4mm 칸마다 드물게 하나, 칸 안 아무 데나. 밝은 털뭉치 아래로 옅은 그늘
	var nc := roundf(around * 250.0)
	var gx := u * nc
	var gy := y * 250.0
	var cx := floorf(gx)
	var cy := floorf(gy)
	var h := _hash(cx + cy * 389.17 + 0.37)
	if h > 0.965:
		var px := cx + 0.25 + 0.5 * _hash(cx * 1.7 + cy * 91.3)
		var py := cy + 0.25 + 0.5 * _hash(cx * 3.1 + cy * 17.9)
		var d := Vector2((gx - px) * 1.0, gy - py)
		var r := 0.16 + 0.1 * _hash(cx + cy * 7.0)
		c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, r * 1.2, (d - Vector2(0.0, r * 0.6)).length())) * 0.18)
		c = c.lerp(FLEECE_HI.lightened(0.15), (1.0 - smoothstep(r * 0.4, r, d.length())) * 0.55)
	return c


## 박음질 이음선: 천이 맞물려 살짝 파인 골 + 양옆으로 솟은 가장자리. d: 선까지 거리(u), per_m: u 1이 몇 m인지의 역수
func _seam(c: Color, d: float, per_m: float) -> Color:
	var m := d / per_m # 선까지 거리 (m)
	c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0006, 0.0016, m)) * 0.45)
	c = c.lerp(FLEECE_HI, smoothstep(0.0012, 0.002, m) * (1.0 - smoothstep(0.002, 0.004, m)) * 0.35)
	return c


## 시보리 골 (세로 줄무늬)
func _rib(c: Color, u: float, count: float) -> Color:
	return c.lerp(FLEECE_SH, (0.5 + 0.5 * sin(u * TAU * count)) * 0.22)


## 후드티 몸판. u 0.5 = 정면(지퍼), 0.25 = 오른쪽 옆, 0.75 = 왼쪽 옆
func hoodie(u: float, v: float) -> Color:
	var y := 0.985 - v * 0.54
	var fd := absf(u - 0.5) # 0 앞 가운데, 0.5 뒤 가운데
	var c := _fleece(FLEECE, u, y, 0.8)
	c = c.lerp(FLEECE_SH, smoothstep(0.17, 0.25, fd) * (1.0 - smoothstep(0.25, 0.34, fd)) * 0.14) # 옆면
	c = c.lerp(FLEECE_SH, smoothstep(0.3, 0.4, fd) * 0.07) # 등
	if fd < 0.2: # 가슴 아래 그늘
		c = c.lerp(FLEECE_SH, smoothstep(0.85, 0.815, y) * smoothstep(0.76, 0.81, y) * 0.22 * smoothstep(0.2, 0.08, fd))
	c = _seam(c, absf(fd - 0.25), 1.0 / 0.8) # 옆선
	# 밑단 시보리 위로 부풀어 덮인 그늘
	c = c.lerp(FLEECE_SH, smoothstep(0.568, 0.541, y) * 0.3)
	# 밑단 시보리
	if y < 0.54:
		c = _rib(_fleece(FLEECE.lerp(FLEECE_SH, 0.12), u, y, 0.8), u, 160.0)
		c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, 0.005, y - 0.49)) * 0.4)
	c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, 0.0025, absf(y - 0.54))) * 0.35)
	# 양쪽 주머니: 지퍼 옆에서 옆구리 앞까지. 바깥 모서리가 비스듬한 입구
	var top := 0.665
	var outer := 0.15 - (y - 0.565) * 0.55
	if y > 0.562 and y < top + 0.004 and fd > 0.014 and fd < outer + 0.008:
		var e := minf(minf(top - y, fd - 0.018), outer - fd)
		c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, 0.0035, absf(e))) * 0.35) # 박음질
		if e > 0.0:
			c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, 0.012, outer - fd)) * 0.3) # 입구 안쪽 그늘
	# 왼쪽 가슴의 작은 흰 라벨
	if absf(u - 0.578) < 0.013 and absf(y - 0.872) < 0.004:
		c = Color("e9e7e3").lerp(WHITE_SH, 0.3 * (1.0 - smoothstep(0.0, 0.002, 0.004 - absf(y - 0.872))))
	# 지퍼: 양옆 천 박음질 + 가운데 이빨
	c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.004, 0.009, fd)) * 0.45)
	if fd < 0.0042:
		c = ZIP.lerp(Color("8c8d93"), (0.5 + 0.5 * sin(y * 2600.0)) * 0.35)
	if fd < 0.007 and y > 0.952 and y < 0.968: # 지퍼 손잡이
		c = Color("6a6b71")
	# 목둘레 안쪽
	c = c.lerp(FLEECE_SH, smoothstep(0.966, 0.976, y) * 0.35)
	return c


## 소매. v 0 = 어깨 위, 1 = 소매 끝. 주름은 메시 모양이 맡는다
func sleeve(u: float, v: float) -> Color:
	var y := 0.945 - v * 0.37
	var c := _fleece(FLEECE, u, y, 0.28)
	c = _seam(c, absf(y - 0.872), 1.0) # 내려앉은 어깨 이음선 (위팔 위쪽을 한 바퀴)
	c = c.lerp(FLEECE_SH, smoothstep(0.652, 0.638, y) * 0.3) # 시보리 위로 부풀어 덮인 그늘
	if y < 0.637:
		c = _rib(_fleece(FLEECE.lerp(FLEECE_SH, 0.12), u, y, 0.28), u, 56.0)
		c = c.lerp(FLEECE_SH, smoothstep(0.6, 0.588, y) * 0.25) # 끝에서 안쪽으로 접혀 들어간다
	return c


## 모자. u: 앞 왼쪽 0 → 뒤 0.5 → 앞 오른쪽 1, v: 단면 둘레 (0 바깥, 0.25 위, 0.5 목 쪽, 0.75 아래)
func hood(u: float, v: float) -> Color:
	var c := _fleece(FLEECE, u, v * 0.15, 0.4, false)
	var a := v * TAU
	c = c.lerp(FLEECE_SH, smoothstep(0.2, -0.9, cos(a)) * 0.5) # 목 쪽 안감 그늘
	c = c.lerp(FLEECE_SH, smoothstep(0.0, -1.0, sin(a)) * 0.3) # 바닥에 닿은 쪽
	c = c.lerp(FLEECE_SH, (1.0 - smoothstep(0.0, 0.01, absf(u - 0.5))) * smoothstep(-0.3, 0.3, cos(a)) * 0.4) # 가운데 솔기
	c = c.lerp(FLEECE_SH, smoothstep(0.08, 0.0, minf(u, 1.0 - u)) * 0.35) # 앞 끝
	return c


## 턱이 목에 드리운 그늘의 진하기. 목 중간에서 쇄골 쪽으로 옅어진다
func neck_shade(y: float) -> float:
	return smoothstep(0.96, 0.983, y) * 0.9


func neck(_u: float, v: float) -> Color:
	return SKIN.lerp(NECK_SH, neck_shade(0.995 - v * 0.065))

# ================================================================ 팔다리

func leg(u: float, v: float) -> Color:
	return _leg_at(u, 0.62 - v * 0.46)


func foot(u: float, v: float) -> Color:
	return _leg_at(u, 0.175 * (1.0 - v))


func _leg_at(u: float, y: float) -> Color:
	var fd := absf(u - 0.5) # 0 앞, 0.5 뒤
	var c := LEG
	c = c.lerp(LEG_SH, smoothstep(0.535, 0.572, y) * 0.65) # 반바지 그늘
	c = c.lerp(LEG_SH, smoothstep(0.14, 0.27, fd) * (1.0 - smoothstep(0.27, 0.45, fd)) * 0.35) # 옆면
	c = c.lerp(Color("fbdedd"), (1.0 - smoothstep(0.0, 0.1, fd)) * 0.4) # 앞의 밝은 면
	c = c.lerp(LEG_SH, clampf(1.0 - _ell(fd, y, 0.0, 0.383, 0.17, 0.022), 0.0, 1.0) * 0.4) # 무릎
	c = c.lerp(LEG_SH, clampf(1.0 - _ell(fd, y, 0.5, 0.385, 0.12, 0.009), 0.0, 1.0) * 0.55) # 오금
	c = c.lerp(ANKLE, smoothstep(0.25, 0.195, y) * lerpf(0.3, 0.8, smoothstep(0.05, 0.215, y))) # 발목의 짙은 붉은 기
	c = c.lerp(BASE, smoothstep(0.5735, 0.5755, y)) # 속바지 (반바지 밑단보다 위에서 끝난다)
	c = c.lerp(BASE_SH, (1.0 - smoothstep(0.0, 0.0015, absf(y - 0.581))) * 0.4)
	return c


func arm(u: float, v: float) -> Color:
	var y := 0.945 - v * 0.44
	var fd := absf(u - 0.5)
	var c := SKIN
	c = c.lerp(SKIN_SH, smoothstep(0.12, 0.27, fd) * (1.0 - smoothstep(0.27, 0.45, fd)) * 0.18 * smoothstep(0.885, 0.83, y) * smoothstep(0.59, 0.62, y)) # 어깨와 손가락 이음매에서는 양쪽 색이 같게
	c = c.lerp(SKIN_SH, (1.0 - smoothstep(0.0, 0.035, absf(y - 0.735))) * 0.16) # 팔꿈치
	c = c.lerp(SKIN_SH, smoothstep(0.572, 0.556, y) * 0.16 + smoothstep(0.55, 0.508, y) * 0.24) # 손가락은 손등보다 붉고 끝으로 갈수록 진하다
	return c


## 신발 무늬. 레퍼런스 옆 그림의 px 좌표로 그린 다각형들이다. 왼쪽(앞)은 윤곽 밖까지 넉넉히 뻗어
## 발등 위를 넘어가는 띠가 된다.
const SHOE_PANEL := [Vector2(200, 945), Vector2(224, 965), Vector2(212, 986), Vector2(252, 998), Vector2(273, 992), Vector2(290, 965), Vector2(308, 936), Vector2(335, 929), Vector2(330, 898), Vector2(311, 903), Vector2(290, 915), Vector2(277, 921), Vector2(270, 914), Vector2(271, 905), Vector2(275, 893), Vector2(266, 887), Vector2(240, 880)]
const SHOE_STRAPS := [
	[Vector2(240, 878), Vector2(254, 884), Vector2(267, 887), Vector2(258, 904), Vector2(247, 898.5), Vector2(228, 887.5)], # 혀 아랫부분
	[Vector2(228, 892), Vector2(247, 902), Vector2(264, 909), Vector2(258, 923), Vector2(241, 915), Vector2(222, 904)], # 위쪽 끈
	[Vector2(222, 908), Vector2(238, 919), Vector2(243, 923), Vector2(239, 929.5), Vector2(232, 924.5), Vector2(214, 911.5)], # 작은 고리
	[Vector2(212, 915), Vector2(232, 928), Vector2(251, 940), Vector2(239, 959), Vector2(233, 960), Vector2(215, 950), Vector2(194, 938)], # 큰 끈
]
const SHOE_CREASE := [Vector2(170, 976), Vector2(186, 981), Vector2(208, 986), Vector2(182, 993), Vector2(168, 994)]
const SHOE_WEDGE := [Vector2(192, 1026), Vector2(238, 998), Vector2(252, 1000), Vector2(262, 1002)]


## 다각형까지의 거리 (안쪽이 음수). 멀면 99
func _poly(p: Vector2, pts: Array) -> float:
	var d := 99.0
	for i in pts.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])))
	return -d if Geometry2D.is_point_in_polygon(p, PackedVector2Array(pts)) else d


func shoe(u: float, v: float) -> Color:
	var sp := CharacterModel.SHOE_PLANE
	var z := sp.position.x + u * sp.size.x
	var y := sp.position.y - v * sp.size.y
	if y < 0.0: # 밑창 바닥: 가로 홈
		return Color("6c6c6d").lerp(Color("474748"), smoothstep(0.35, 0.8, sin(z * 420.0)) * 0.8 + (0.5 if absf(z + 0.06) < 0.008 else 0.0))
	var p := CharacterModel.shoe_ref_point(z, y)
	if y < 0.0122:
		return Color("6f6f70").lerp(Color("565657"), smoothstep(0.0122, 0.009, y) * 0.5)
	var c := Color("fcfbf9")
	c = c.lerp(Color("dfe0e6"), smoothstep(305.0, 272.0, p.x) * smoothstep(936.0, 985.0, p.y) * smoothstep(262.0, 275.0, p.x) * 0.8) # 뒤꿈치 가죽의 옅은 그늘
	c = c.lerp(Color("f7dfcc"), smoothstep(3.0, -6.0, _poly(p, SHOE_CREASE)) * 0.7) # 앞코가 접히는 곳
	c = c.lerp(Color("c9c5c0"), smoothstep(1.0, -1.5, _poly(p, SHOE_WEDGE)) * 0.8)
	# 회색 천
	var panel := smoothstep(0.7, -0.7, _poly(p, SHOE_PANEL))
	var gray := SHOE_GRAY
	var near := 99.0
	var inside := 99.0
	for s in SHOE_STRAPS:
		near = minf(near, _poly(p, s))
	inside = near
	gray = gray.lerp(Color("a3a8b1"), (1.0 - smoothstep(0.5, 4.5, inside)) * 0.75) # 끈이 드리운 그늘
	gray = gray.lerp(Color("b0b4bc"), (1.0 - smoothstep(0.0, 4.0, -_poly(p, SHOE_PANEL))) * 0.5) # 가장자리 박음선
	c = c.lerp(gray, panel)
	# 흰 끈들
	var strap := Color("fdfcfb")
	strap = strap.lerp(Color("f3e2d4"), smoothstep(-0.2, 1.0, smoothstep(917.0, 921.0, p.y + (p.x - 250.0) * -0.15) * smoothstep(935.0, 930.0, p.y)) * 0.15) # 작은 고리
	strap = strap.lerp(Color("e9c9b2"), (1.0 - smoothstep(0.0, 2.0, absf(p.y - 914.0 - (p.x - 250.0) * 0.15))) * 0.25)
	strap = strap.lerp(Color("f6e6d8"), smoothstep(903.0, 886.0, p.y) * 0.6)
	c = c.lerp(strap, smoothstep(0.7, -0.7, inside))
	# 발목 쿠션 두 겹과 혀
	if p.x > 268.0:
		var fold := 895.0 - 9.0 * pow(clampf((p.x - 283.0) / 24.0, -0.4, 1.0), 2.0)
		c = c.lerp(Color("e6cdb8"), (1.0 - smoothstep(0.0, 3.5, absf(p.y - fold))) * 0.75 * smoothstep(0.5, 2.0, _poly(p, SHOE_PANEL)))
		var hem := 918.0 - 14.0 * clampf((p.x - 278.0) / 32.0, 0.0, 1.0)
		c = c.lerp(Color("ead6c6"), (1.0 - smoothstep(0.0, 5.0, absf(p.y - hem))) * 0.6 * (1.0 - panel))
	elif p.y < 886.0:
		c = c.lerp(Color("efd6bf"), smoothstep(868.0, 884.0, p.y) * 0.8) # 혀가 접혀 들어가는 곳
	return c

# ================================================================ 도우미

func _ell(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var dx := (x - cx) / rx
	var dy := (y - cy) / ry
	return dx * dx + dy * dy


## 타원 거리(1 = 테두리)를 부드러운 덮임 비율로. edge는 테두리 폭 (타원 반지름 대비)
func _soft(d: float, edge: float) -> float:
	return clampf((1.0 - sqrt(d)) / maxf(edge, 0.0001) + 0.5, 0.0, 1.0)
