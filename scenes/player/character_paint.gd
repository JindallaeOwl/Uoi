@tool
class_name CharacterPaint
extends RefCounted
## 캐릭터 텍스처 아틀라스를 코드로 칠한다 (1024px). 영역은 CharacterModel.R_*.
## 각 함수는 영역 안의 (u, v)를 받는다. 관 모양 부위는 u 0.5가 정면, v 0이 위.
## 명암의 큰 흐름은 셰이더(보랏빛 그늘)가 맡고, 여기서는 색·선·작은 그늘을 그린다.

const SKIN := Color("f6dcd2")
const SKIN_SH := Color("d9a9a8")
const BLUSH := Color("f2a3a3")
const LEG := Color("f2c4c2")
const LEG_SH := Color("c99098")
const HAIR := Color("dcd6cc")
const HAIR_SH := Color("9e968f")
const HAIR_HI := Color("f6f3ec")
const WHITE := Color("f4f3ef")
const WHITE_SH := Color("b9b8c4")
const LINE := Color("3a2a2a")
const EYE_L := Color("6fbf8a")
const EYE_D := Color("1f4a35")
const SCLERA := Color("fbf9f8")
const CHOKER := Color("1c1a1e")
const PACK := Color("8a5a3e")
const PACK_SH := Color("5a3a2c")


func bake() -> Image:
	var img := Image.create(int(CharacterModel.ATLAS_SIZE.x), int(CharacterModel.ATLAS_SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5))
	_fill(img, CharacterModel.R_HEAD, face)
	_fill(img, CharacterModel.R_HAIR_SHELL, hair_shell)
	_fill(img, CharacterModel.R_HAIR_CLUMP, hair_clump)
	_fill(img, CharacterModel.R_TANK, tank)
	_fill(img, CharacterModel.R_SHORTS, shorts)
	_fill(img, CharacterModel.R_NECK, neck)
	_fill(img, CharacterModel.R_LEG, leg)
	_fill(img, CharacterModel.R_ARM, arm)
	_fill(img, CharacterModel.R_SHOE, shoe)
	_fill(img, CharacterModel.R_PACK, pack)
	return img


func _fill(img: Image, r: Rect2, fn: Callable) -> void:
	var w := int(r.size.x)
	var h := int(r.size.y)
	for py in h:
		for px in w:
			img.set_pixel(int(r.position.x) + px, int(r.position.y) + py, fn.call((px + 0.5) / w, (py + 0.5) / h))


# ================================================================ 얼굴

const EYE_Y := 1.02 # 눈 중심 높이
const EYE_X := 0.032

## 얼굴: 정면 투영 (CharacterModel.FACE_PLANE). x, y는 모델 좌표 (m).
func face(u: float, v: float) -> Color:
	var fp := CharacterModel.FACE_PLANE
	var x := fp.position.x + u * fp.size.x
	var y := fp.position.y - v * fp.size.y
	var ax := absf(x)
	var px := fp.size.x / CharacterModel.R_HEAD.size.x # 텍셀 하나의 크기
	var c := SKIN
	c = c.lerp(SKIN_SH, smoothstep(0.05, 0.088, ax) * 0.35) # 볼 옆 그늘
	c = c.lerp(SKIN_SH, smoothstep(1.045, 1.085, y) * 0.5) # 앞머리 그늘
	c = c.lerp(SKIN_SH, smoothstep(0.99, 0.965, y) * smoothstep(0.05, 0.02, ax) * 0.4) # 턱 밑
	if ax > 0.08:
		return c

	for s in [-1.0, 1.0]:
		# 볼 홍조: 부드러운 타원 + 짧은 빗금 3줄
		var bx: float = s * 0.048
		var bd := _ell(x, y, bx, 0.998, 0.02, 0.008)
		c = c.lerp(BLUSH, clampf(1.0 - bd, 0.0, 1.0) * 0.5)
		if bd < 0.5:
			var q: float = (x - bx) * s + (y - 0.998) * 1.4 # 비스듬한 선
			var k := fposmod(q / 0.0055 + 0.5, 1.0)
			if absf(q) < 0.008 and k < 0.22:
				c = c.lerp(Color("df7f86"), 0.5 * (1.0 - bd * 1.6))
		if absf(y - EYE_Y) < 0.022 and absf(x - s * EYE_X) < 0.026: # 눈 근처만 (굽는 시간 절약)
			c = _eye(c, x, y, s, px)

	# 코 (작은 그림자), 입
	c = c.lerp(SKIN_SH, _soft(_ell(x, y, 0.0015, 0.998, 0.0022, 0.0012), px / 0.002) * 0.55)
	c = c.lerp(Color("c46f6f"), _soft(_ell(x, y, 0.0, 0.982, 0.0055, 0.0009), px / 0.001) * 0.9)
	return c


## 반쯤 감긴 나른한 눈 (지토메): 윗눈꺼풀이 거의 수평으로 눌려 홍채 윗부분을 가린다.
func _eye(c: Color, x: float, y: float, s: float, px: float) -> Color:
	var ex := s * EYE_X
	var ey := EYE_Y
	var rx := 0.0165
	var ry := 0.0135
	var lx := (x - ex) * s # 바깥쪽이 +
	# 윗눈꺼풀: 거의 수평, 바깥 끝이 살짝 처진다
	var lid := ey + 0.0042 - maxf(lx - 0.006, 0.0) * 0.18 + lx * 0.02
	var oval := _ell(x, y, ex, ey, rx, ry)
	var op := _soft(oval, px / ry) * clampf((lid - y) / px, 0.0, 1.0)

	if op > 0.0:
		var e := SCLERA
		var ix := ex - s * 0.001
		var iy := ey - 0.001
		var di := _ell(x, y, ix, iy, 0.0105, 0.0135)
		var t := clampf((lid - y) / 0.02, 0.0, 1.0) # 0 = 눈꺼풀 바로 아래
		var iris := EYE_D.lerp(EYE_L, smoothstep(0.2, 0.95, t))
		iris = iris.lerp(EYE_D, smoothstep(0.7, 1.0, di) * 0.7) # 홍채 테두리
		e = e.lerp(iris, _soft(di, px / 0.0105))
		e = e.lerp(EYE_D.darkened(0.55), _soft(_ell(x, y, ix, iy + 0.001, 0.0045, 0.0068), px / 0.0045)) # 동공
		e = e.lerp(EYE_D.darkened(0.3), (1.0 - smoothstep(0.0, 0.004, lid - y)) * 0.55) # 눈꺼풀 그늘
		e = e.lerp(Color.WHITE, _soft(_ell(x, y, ix - 0.0035, iy + 0.0005, 0.0028, 0.0024), px / 0.0024)) # 큰 하이라이트
		e = e.lerp(Color.WHITE, _soft(_ell(x, y, ix + 0.004, iy - 0.0065, 0.0013, 0.0013), px / 0.0013) * 0.85)
		c = c.lerp(e, op)

	# 윗눈꺼풀 선: 굵은 일자, 바깥 끝 꼬리
	var span := absf(x - ex) / (rx + 0.0015)
	if span < 1.0:
		var thick := 0.0026 * (1.0 - span * span * 0.5)
		var d := y - lid
		c = c.lerp(LINE, clampf((d + 0.0004) / px, 0.0, 1.0) * clampf((thick - d) / px, 0.0, 1.0) * clampf((1.0 - span) / 0.06, 0.0, 1.0))
	c = c.lerp(LINE, _soft(_ell(x, y, ex + s * 0.0175, lid - 0.0012, 0.004, 0.0013), px / 0.0013))
	# 쌍꺼풀: 눈꺼풀 위로 나란한 가는 선
	var span2 := absf(x - ex - s * 0.002) / 0.014
	if span2 < 1.0:
		var d2 := absf(y - (lid + 0.0058 - span2 * span2 * 0.001))
		c = c.lerp(LINE, clampf((0.0005 - d2) / px + 0.5, 0.0, 1.0) * (1.0 - span2) * 0.45)
	# 아래 속눈썹: 눈 아래 테두리를 따라 옅게
	if y < ey - 0.004:
		var ring := absf(sqrt(oval) - 1.0) * ry
		c = c.lerp(LINE, clampf((0.0006 - ring) / px + 0.5, 0.0, 1.0) * clampf((ey - 0.004 - y) / 0.004, 0.0, 1.0) * 0.4)
	return c


## 타원 거리(1 = 테두리)를 부드러운 덮임 비율로. edge는 테두리 폭 (타원 반지름 대비)
func _soft(d: float, edge: float) -> float:
	return clampf((1.0 - sqrt(d)) / maxf(edge, 0.0001) + 0.5, 0.0, 1.0)


# ================================================================ 머리카락

func _strand_lines(q: float, strength: float) -> float:
	var f := fposmod(q, 1.0)
	return (1.0 - smoothstep(0.0, 0.1, minf(f, 1.0 - f))) * strength


func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


## 두피·안쪽 커튼: 다발 틈으로만 보이는 그늘진 바탕
func hair_shell(u: float, _v: float) -> Color:
	var q := u * 30.0
	return HAIR_SH.lerp(HAIR, 0.35 + (_hash(floor(q)) - 0.5) * 0.15)


## 가닥 다발 하나. u 0~1 가로질러 (0.5가 마루), v 0 뿌리 → 1 끝.
## 행이 [정수리, 0.62, 1.05, 귀 높이, 중간, 끝] 6줄이라 v 0.2~0.6이 머리 곡면 부분.
func hair_clump(u: float, v: float) -> Color:
	var e := absf(u - 0.5) * 2.0 # 0 마루, 1 가장자리
	var c := HAIR
	c = c.lerp(HAIR_SH, smoothstep(0.15, 0.0, v) * 0.45) # 정수리 가르마 쪽 그늘
	c = c.lerp(HAIR_SH, e * e * 0.45) # 가장자리로 갈수록 어둡게 (덩어리 입체감)
	# 가닥 결: 마루와 나란한 가는 선 몇 줄
	var q := u * 7.0 + 0.15 * sin(v * 9.0)
	c = c.lerp(HAIR_SH, _strand_lines(q, 0.25) * (1.0 - e))
	# 윤기 띠 (천사의 고리): 귀보다 조금 위, 가운데가 아래로 처진 지그재그
	var ring := 0.43 + 0.035 * e + 0.02 * sin(u * 20.0)
	c = c.lerp(HAIR_HI, (1.0 - smoothstep(0.02, 0.05, absf(v - ring))) * (1.0 - e * 0.7) * 0.75)
	c = c.lerp(HAIR_SH, smoothstep(0.7, 1.0, v) * 0.35) # 끝은 어둡게
	c = c.lerp(HAIR_SH.darkened(0.25), smoothstep(0.88, 1.0, e) * 0.7) # 테두리 선
	return c


# ================================================================ 옷

func tank(u: float, v: float) -> Color:
	var y := 0.925 - v * 0.26
	var fd := absf(u - 0.5) # 0 정면, 0.5 뒤
	var edge: float
	var over := smoothstep(0.88, 0.925, y) * 0.12 # 끈이 목으로 모이지 않고 어깨 위로 넘어가게
	if absf(fd - 0.115 - over) < 0.024 or absf(fd - 0.385 + over) < 0.024:
		edge = 0.93 # 어깨끈
	elif fd < 0.105:
		edge = 0.858 + 0.03 * (fd / 0.105) # 앞 목선 (U자)
	elif fd > 0.395:
		edge = 0.885
	else:
		edge = 0.87 # 겨드랑이
	if y > edge:
		return SKIN.lerp(SKIN_SH, (1.0 - smoothstep(0.0, 0.012, y - edge)) * 0.3)
	var c := WHITE
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.004, edge - y)) * 0.5) # 테두리
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.012, absf(y - 0.813))) * (1.0 - smoothstep(0.05, 0.2, fd)) * 0.18) # 가슴 아래
	if y < 0.8 and absf(fposmod(u * 10.0 + y * 3.0, 1.0) - 0.5) < 0.03:
		c = c.lerp(WHITE_SH, 0.22) # 주름
	c = c.lerp(WHITE_SH, smoothstep(0.73, 0.67, y) * 0.2)
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.01, y - 0.665)) * 0.6) # 밑단 (반바지와 구분되게)
	return c


func shorts(u: float, v: float) -> Color:
	var y := 0.68 - v * 0.115
	var fd := absf(u - 0.5)
	var c := WHITE
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.008, y - 0.565)) * 0.45) # 밑단 테두리
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.003, absf(y - 0.583))) * 0.3) # 밑단 박음질
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.004, absf(y - 0.668))) * 0.35) # 허리 밴드
	if fd < 0.15 and y < 0.62 and absf(fposmod(fd * 6.0 - y * 8.0, 1.0) - 0.5) < 0.04:
		c = c.lerp(WHITE_SH, 0.22) # 가랑이 주름
	c = c.lerp(WHITE_SH, smoothstep(0.64, 0.57, y) * 0.15)
	return c


func neck(u: float, v: float) -> Color:
	var y := 0.975 - v * 0.065
	var fd := absf(u - 0.5)
	var c := SKIN.lerp(SKIN_SH, smoothstep(0.955, 0.972, y) * 0.4)
	if y > 0.932 and y < 0.946:
		c = CHOKER
	if fd < 0.05 and y > 0.925 and y < 0.934:
		c = Color(0.82, 0.82, 0.85) # 초커 고리
	return c


# ================================================================ 팔다리

func leg(u: float, v: float) -> Color:
	var y := 0.64 - v * 0.48
	var c := LEG
	var fd := absf(u - 0.5) # 0 앞, 0.5 뒤
	c = c.lerp(LEG_SH, smoothstep(0.5, 0.56, y) * 0.5) # 반바지 그늘
	c = c.lerp(LEG_SH, smoothstep(0.12, 0.34, fd) * 0.28) # 옆과 뒤로 돌아가는 그늘
	c = c.lerp(Color("fbe0da"), (1.0 - smoothstep(0.0, 0.09, fd)) * 0.45) # 정강이와 허벅지 앞의 밝은 줄
	c = c.lerp(Color("e88f97"), clampf(1.0 - _ell(fd, y, 0.0, 0.365, 0.2, 0.03), 0.0, 1.0) * 0.45) # 무릎 홍조
	c = c.lerp(LEG_SH, clampf(1.0 - _ell(fd, y, 0.0, 0.34, 0.13, 0.006), 0.0, 1.0) * 0.4) # 무릎뼈 아래 그늘
	c = c.lerp(LEG_SH, clampf(1.0 - _ell(fd, y, 0.5, 0.355, 0.15, 0.008), 0.0, 1.0) * 0.6) # 오금
	if y < 0.2:
		c = WHITE # 양말
		if fposmod(u * 24.0, 1.0) < 0.25:
			c = c.lerp(WHITE_SH, 0.15)
		c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.006, 0.2 - y)) * 0.3)
	return c


func arm(u: float, v: float) -> Color:
	var y := 0.905 - v * 0.455
	var c := SKIN
	c = c.lerp(BLUSH, (1.0 - smoothstep(0.0, 0.045, absf(y - 0.685))) * 0.12) # 팔꿈치
	c = c.lerp(BLUSH, smoothstep(0.52, 0.455, y) * 0.28) # 손끝으로 갈수록 붉게
	return c


func shoe(u: float, v: float) -> Color:
	var y := 0.17 - v * 0.17
	var fd := absf(u - 0.5) # 0 앞코, 0.5 뒤꿈치
	var c := Color("f7f7f5")
	if y < 0.045:
		c = Color("c9c9cf") # 밑창
		if y < 0.012:
			c = c.darkened(0.2)
		c = c.lerp(Color("6b6b75"), (1.0 - smoothstep(0.0, 0.003, 0.045 - y)) * 0.8)
		return c
	if fd < 0.12 and y < 0.09:
		c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.006, minf(0.12 - fd, 0.09 - y) * 4.0)) * 0.4) # 앞코 덮개
	for band in [0.1, 0.123]:
		if y > band and y < band + 0.015 and fd < 0.28:
			c = Color("e2e2e8") # 벨크로 끈
			if y < band + 0.002 or y > band + 0.013 or fd > 0.265:
				c = c.lerp(Color("8a8a96"), 0.6)
	if y > 0.16:
		c = Color("4a4a55") # 안감
	if fd > 0.45 and y > 0.12 and y < 0.16:
		c = Color("c3c8da") # 뒤꿈치 고리
	return c


# ================================================================ 배낭

func pack(u: float, v: float) -> Color:
	var o := minf(u, 1.0 - u) # 0 = 바깥면 중앙, 0.5 = 등에 닿는 면
	var c := PACK
	if v < 0.32 and o < 0.38:
		c = c.lerp(PACK_SH, 0.15) # 덮개
		c = c.lerp(PACK_SH, (1.0 - smoothstep(0.0, 0.012, 0.32 - v)) * 0.6)
	if o < 0.04 and v > 0.28 and v < 0.37:
		c = Color("c8c2b0") # 버클
	if o < 0.2 and v > 0.5 and v < 0.85:
		c = c.lerp(PACK_SH, 0.12) # 앞주머니
		if absf(o - 0.2) < 0.01 or absf(v - 0.5) < 0.01 or absf(v - 0.85) < 0.01:
			c = c.lerp(PACK_SH, 0.6)
	if absf(v - 0.35) < 0.004 and fposmod(u * 60.0, 1.0) < 0.5:
		c = c.lightened(0.25) # 박음질
	c = c.lerp(PACK_SH, (smoothstep(0.04, 0.0, v) + smoothstep(0.96, 1.0, v)) * 0.4)
	if o > 0.4:
		c = c.lerp(PACK_SH, 0.3) # 등판
	return c


# ================================================================ 도우미

func _ell(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var dx := (x - cx) / rx
	var dy := (y - cy) / ry
	return dx * dx + dy * dy


func _aa(d: float) -> float:
	return clampf((1.0 - d) * 8.0, 0.0, 1.0)
