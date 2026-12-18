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
	var img := Image.create(CharacterModel.ATLAS_SIZE, CharacterModel.ATLAS_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5))
	_fill(img, CharacterModel.R_HEAD, face)
	_fill(img, CharacterModel.R_HAIR_SHELL, hair_shell)
	_fill(img, CharacterModel.R_HAIR_CURTAIN, hair_curtain)
	_fill(img, CharacterModel.R_HAIR_LOCK, func(u, v): return hair_strand(fposmod(u * 2.0, 1.0), v))
	_fill(img, CharacterModel.R_HAIR_BANG, func(u, v): return hair_strand(fposmod(u * 5.0, 1.0), v))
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

func face(u: float, v: float) -> Color:
	var y := 1.175 - v * 0.21
	var x := (u - 0.5) * 0.56 # 앞-옆 꼭짓점(u 0.375)이 x 0.07
	var side := absf(u - 0.5)
	var c := SKIN
	c = c.lerp(SKIN_SH, smoothstep(0.12, 0.3, side) * 0.3)
	c = c.lerp(SKIN_SH, smoothstep(1.06, 1.1, y) * 0.45) # 앞머리 그늘
	c = c.lerp(SKIN_SH, smoothstep(0.99, 0.965, y) * 0.3) # 턱 밑
	if side > 0.16:
		return c

	for s in [-1.0, 1.0]:
		# 볼 홍조 + 빗금
		var bx: float = s * 0.043
		var bd := _ell(x, y, bx, 1.006, 0.016, 0.006)
		c = c.lerp(BLUSH, clampf(1.0 - bd, 0.0, 1.0) * 0.45)
		if bd < 0.75 and fposmod((x * s + (y - 1.006) * 0.9) * 170.0, 1.0) < 0.22:
			c = c.lerp(Color("e07f86"), 0.45)

		# 눈
		var ex: float = s * 0.033
		var ey := 1.035
		var opening := _ell(x, y, ex, ey, 0.0155, 0.0145)
		if opening < 1.6:
			c = c.lerp(SCLERA, _aa(opening))
			var di := _ell(x, y, ex - s * 0.0015, ey, 0.0105, 0.0145)
			var t := clampf((ey + 0.0145 - y) / 0.029, 0.0, 1.0)
			var iris := EYE_D.lerp(EYE_L, smoothstep(0.15, 0.95, t))
			iris = iris.lerp(EYE_D, smoothstep(0.65, 1.0, di) * 0.75) # 홍채 테두리
			c = c.lerp(iris, _aa(di) * _aa(opening))
			c = c.lerp(EYE_D.darkened(0.5), _aa(_ell(x, y, ex - s * 0.0015, ey + 0.001, 0.0045, 0.0075)) * _aa(opening))
			c = c.lerp(Color.WHITE, _aa(_ell(x, y, ex - 0.004, ey + 0.006, 0.003, 0.0035)))
			c = c.lerp(Color.WHITE, _aa(_ell(x, y, ex + 0.004, ey - 0.006, 0.0015, 0.0015)) * 0.9)
		# 위 속눈썹 (굵게) + 바깥 끝 꼬리
		if y > ey + 0.003:
			c = c.lerp(LINE, _aa(_ell(x, y, ex, ey + 0.0005, 0.0175, 0.0168)) * (1.0 - _aa(opening)))
		c = c.lerp(LINE, _aa(_ell(x, y, ex + s * 0.0165, ey + 0.0065, 0.0045, 0.0017)))
		# 아래 속눈썹 (가늘게)
		if y < ey - 0.008 and absf(x - ex) < 0.011:
			c = c.lerp(LINE, _aa(_ell(x, y, ex, ey - 0.0005, 0.016, 0.0153)) * (1.0 - _aa(opening)) * 0.55)
		# 쌍꺼풀 선
		if y > ey + 0.013:
			c = c.lerp(LINE, _aa(_ell(x, y, ex, ey + 0.002, 0.0175, 0.019)) * (1.0 - _aa(_ell(x, y, ex, ey + 0.002, 0.0165, 0.018))) * 0.35)

	# 코 그림자, 입
	c = c.lerp(SKIN_SH, _aa(_ell(x, y, 0.002, 1.0, 0.0022, 0.0011)) * 0.6)
	c = c.lerp(Color("c46f6f"), _aa(_ell(x, y, 0.0, 0.976, 0.006, 0.0011)))
	return c


# ================================================================ 머리카락

func _strand_lines(q: float, strength: float) -> float:
	var f := fposmod(q, 1.0)
	return (1.0 - smoothstep(0.0, 0.1, minf(f, 1.0 - f))) * strength


func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


func hair_shell(u: float, v: float) -> Color:
	var q := u * 24.0 + 0.25 * sin(v * 4.0 + u * 30.0)
	var c := HAIR.lerp(HAIR_SH, (_hash(floor(q)) - 0.5) * 0.25 + 0.1)
	c = c.lerp(HAIR_SH, _strand_lines(q, 0.6))
	var band := 1.0 - smoothstep(0.0, 0.025, absf(v - 0.42 - 0.04 * sin(u * 24.0 * TAU)))
	c = c.lerp(HAIR_HI, band * 0.25 * _hash(floor(q) + 7.0)) # 윤기 띠 (갈래마다 세기가 다름)
	c = c.lerp(HAIR_SH, smoothstep(0.6, 1.0, v) * 0.25)
	return c


func hair_curtain(u: float, v: float) -> Color:
	var q := u * 18.0 + 0.2 * sin(v * 3.0 + u * 20.0)
	var c := HAIR.lerp(HAIR_SH, 0.18 + (_hash(floor(q)) - 0.5) * 0.2)
	c = c.lerp(HAIR_SH, _strand_lines(q, 0.55))
	c = c.lerp(HAIR_SH, smoothstep(0.5, 1.0, v) * 0.3)
	return c


## 갈래 하나 (앞머리·옆머리): 가운데 마루가 밝고, 가장자리와 끝이 어둡다
func hair_strand(u: float, v: float) -> Color:
	var e := absf(u - 0.5) * 2.0
	var c := HAIR.lerp(HAIR_SH, e * e * 0.55)
	c = c.lerp(HAIR_SH.darkened(0.15), smoothstep(0.82, 0.98, e) * 0.8) # 테두리 선
	c = c.lerp(HAIR_HI, (1.0 - smoothstep(0.0, 0.08, absf(u - 0.4))) * (1.0 - smoothstep(0.1, 0.5, absf(v - 0.3))) * 0.5)
	c = c.lerp(HAIR_SH, smoothstep(0.6, 1.0, v) * 0.3)
	return c


# ================================================================ 옷

func tank(u: float, v: float) -> Color:
	var y := 0.925 - v * 0.26
	var fd := absf(u - 0.5) # 0 정면, 0.5 뒤
	var edge: float
	if absf(fd - 0.105) < 0.022 or absf(fd - 0.395) < 0.022:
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
	c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.012, absf(y - 0.813))) * (1.0 - smoothstep(0.1, 0.2, fd)) * 0.35) # 가슴 아래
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
	if fd < 0.008 and y > 0.6:
		c = c.lerp(WHITE_SH, 0.35) # 앞 솔기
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
	c = c.lerp(LEG_SH, smoothstep(0.58, 0.63, y) * 0.4) # 반바지 그늘
	c = c.lerp(Color("eea3a8"), (1.0 - smoothstep(0.0, 0.04, absf(y - 0.37))) * 0.3) # 무릎 홍조
	if y < 0.2:
		c = WHITE # 양말
		if fposmod(u * 24.0, 1.0) < 0.25:
			c = c.lerp(WHITE_SH, 0.15)
		c = c.lerp(WHITE_SH, (1.0 - smoothstep(0.0, 0.006, 0.2 - y)) * 0.3)
	return c


func arm(u: float, v: float) -> Color:
	var y := 0.905 - v * 0.455
	var c := SKIN
	c = c.lerp(BLUSH, (1.0 - smoothstep(0.0, 0.02, absf(y - 0.685))) * 0.2) # 팔꿈치
	if y < 0.51:
		c = c.lerp(BLUSH, 0.18) # 손
		if y < 0.475 and fposmod(u * 8.0, 1.0) < 0.12:
			c = c.lerp(SKIN_SH, 0.35) # 손가락 사이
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
