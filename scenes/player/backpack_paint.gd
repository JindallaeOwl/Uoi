@tool
class_name BackpackPaint
extends RefCounted
## 배낭 텍스처를 코드로 칠한다 (Backpack.R_* 영역). 고친 뒤에는 tools/bake_atlas.gd로 다시 굽는다.
## 앞면·옆면의 좌표는 모델 좌표(m) 그대로다.

const CLOTH := Color("35353b")
const CLOTH_HI := Color("56565e")
const CLOTH_SH := Color("1d1d21")
const WEB := Color("2b2b30")
const THREAD := Color("6a6a73")
const PLASTIC := Color("232327")
const PLATE := Color("4b4038") # 이름표
const GOLD := Color("b79a6a")
const FUR := Color("6f4d38")
const CREAM := Color("dcc3a0")


func bake() -> Image:
	var img := Image.create(int(Backpack.TEX_SIZE.x), int(Backpack.TEX_SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(CLOTH_SH)
	_fill(img, Backpack.R_FRONT, _front_at)
	_fill(img, Backpack.R_SIDE, _side_at)
	_fill(img, Backpack.R_WEB, web)
	_fill(img, Backpack.R_PAD, pad)
	_fill(img, Backpack.R_PLASTIC, plastic)
	_fill(img, Backpack.R_CORD, cord)
	_fill(img, Backpack.R_FUR, fur.bind(FUR))
	_fill(img, Backpack.R_CREAM, fur.bind(CREAM))
	return img


func _fill(img: Image, r: Rect2, fn: Callable) -> void:
	for py in int(r.size.y):
		for px in int(r.size.x):
			var c: Color = fn.call((px + 0.5 - 2.0) / (r.size.x - 4.0), (py + 0.5 - 2.0) / (r.size.y - 4.0))
			c.a = 1.0
			img.set_pixel(int(r.position.x) + px, int(r.position.y) + py, c)


func _front_at(u: float, v: float) -> Color:
	return front((u - 0.5) * Backpack.PLANE_X, Backpack.PLANE_TOP - v * Backpack.PLANE_H)


func _side_at(u: float, v: float) -> Color:
	return side(Backpack.PLANE_Z + u * Backpack.PLANE_D, Backpack.PLANE_TOP - v * Backpack.PLANE_H)


static func _hash(x: float, y: float) -> float:
	return fposmod(sin(x * 127.1 + y * 311.7) * 43758.5453, 1.0)


static func _noise(x: float, y: float) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := smoothstep(0.0, 1.0, x - ix)
	var fy := smoothstep(0.0, 1.0, y - iy)
	return lerpf(lerpf(_hash(ix, iy), _hash(ix + 1, iy), fx), lerpf(_hash(ix, iy + 1), _hash(ix + 1, iy + 1), fx), fy)


## 거친 캔버스 천: 굵은 점 무늬 + 붓으로 칠한 듯한 넓은 얼룩
func cloth(a: float, y: float) -> Color:
	var c := CLOTH
	var wide := _noise(a * 38.0 + 3.0, y * 26.0) * 0.65 + _noise(a * 90.0, y * 60.0 + 7.0) * 0.35
	c = c.lerp(CLOTH_HI, smoothstep(0.5, 0.95, wide) * 0.4)
	c = c.lerp(CLOTH_SH, smoothstep(0.5, 0.1, wide) * 0.4)
	var dot := _hash(floorf(a * 700.0), floorf(y * 700.0)) - 0.5 # 1.4mm 점
	return c.lerp(CLOTH_HI if dot > 0.0 else CLOTH_SH, absf(dot) * 0.6)


## 접힌 주름: 선 한쪽은 밝고 다른 쪽은 어둡다. from→to, 폭 wide
func _fold(c: Color, p: Vector2, from: Vector2, to: Vector2, wide: float, power: float) -> Color:
	var d := to - from
	var t := clampf((p - from).dot(d) / d.length_squared(), 0.0, 1.0)
	var off := (p - from - d * t).dot(Vector2(-d.y, d.x).normalized())
	var near := sin(PI * t) * power
	c = c.lerp(CLOTH_HI, smoothstep(wide, 0.0, absf(off - wide * 0.7)) * near)
	return c.lerp(CLOTH_SH, smoothstep(wide, 0.0, absf(off + wide * 0.6)) * near)


func _stitch(c: Color, off: float, along: float) -> Color:
	return c.lerp(THREAD, 0.75) if absf(off) < 0.00055 and fposmod(along * 330.0, 1.0) < 0.6 else c


## 둥근 네모 안쪽이면 + (가장자리까지의 거리)
static func _inside(x: float, y: float, hw: float, y0: float, y1: float, r: float) -> float:
	var q := Vector2(absf(x) - hw + r, absf(y - (y0 + y1) * 0.5) - (y1 - y0) * 0.5 + r)
	return r - Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() - minf(maxf(q.x, q.y), 0.0)


func _zipper(c: Color, off: float, x: float) -> Color:
	if absf(off) < 0.0022:
		c = CLOTH_SH.lerp(THREAD, 0.5 if absf(off) < 0.0011 and fposmod(x * 420.0, 1.0) < 0.5 else 0.08)
	return c


func front(x: float, y: float) -> Color:
	var p := Vector2(x, y)
	var ax := absf(x)
	var c := cloth(x, y)
	# 위에서 빛을 받아 윗부분이 밝고 아래로 갈수록 어둡다
	c = c.lerp(CLOTH_HI, smoothstep(0.8, 0.88, y) * 0.35)
	c = c.lerp(CLOTH_SH, smoothstep(0.615, 0.575, y) * 0.55)
	if ax < 0.1035 and y > 0.6935 and y < 0.7125: # 주머니 덮개: 위가 밝고 아래에 박음질
		c = c.lerp(CLOTH_HI, 0.2 + 0.5 * smoothstep(0.6985, 0.709, y))
		c = c.lerp(CLOTH_SH, smoothstep(0.697, 0.6935, y) * 0.6)
		return _stitch(c, y - 0.6985, x)
	var d := _inside(x, y, 0.104, 0.583, 0.703, 0.022)
	if d > 0.0: # 앞주머니
		c = _fold(c, p, Vector2(-0.092, 0.678), Vector2(-0.038, 0.6), 0.008, 0.65)
		c = _fold(c, p, Vector2(0.09, 0.672), Vector2(0.046, 0.598), 0.008, 0.6)
		c = _fold(c, p, Vector2(-0.03, 0.682), Vector2(-0.012, 0.62), 0.006, 0.4)
		c = _fold(c, p, Vector2(0.03, 0.684), Vector2(0.016, 0.634), 0.006, 0.4)
		c = _fold(c, p, Vector2(-0.055, 0.597), Vector2(0.05, 0.605), 0.006, 0.45)
		c = c.lerp(CLOTH_HI, smoothstep(0.018, 0.011, d) * smoothstep(0.004, 0.011, d) * 0.4) # 볼록한 모서리의 빛
		c = c.lerp(CLOTH_SH, smoothstep(0.006, 0.0, d) * 0.75)
		return c.lerp(CLOTH_SH, smoothstep(0.674, 0.6935, y) * 0.7) # 덮개 밑 그늘
	c = c.lerp(CLOTH_SH, smoothstep(0.735, 0.7125, y) * 0.6) # 덮개 위 골
	# 뒤 칸의 주름: 지퍼에서 당겨진다
	c = _fold(c, p, Vector2(-0.082, 0.785), Vector2(-0.042, 0.742), 0.007, 0.55)
	c = _fold(c, p, Vector2(0.084, 0.78), Vector2(0.04, 0.748), 0.007, 0.55)
	c = _fold(c, p, Vector2(-0.058, 0.838), Vector2(-0.03, 0.818), 0.006, 0.45)
	c = _fold(c, p, Vector2(0.05, 0.842), Vector2(0.022, 0.822), 0.006, 0.4)
	c = _fold(c, p, Vector2(-0.03, 0.745), Vector2(0.035, 0.738), 0.006, 0.35)
	# 금색 테를 두른 이름표. 글자 대신 두 줄
	var tag := _inside(x, y, 0.0275, 0.7815, 0.8065, 0.0022)
	if tag > 0.0:
		c = PLATE.lerp(CLOTH_SH, 0.25 * _noise(x * 700.0, y * 700.0))
		if tag > 0.0016 and tag < 0.0032:
			c = GOLD
		elif (absf(y - 0.7968) < 0.0012 and ax < 0.0165) or (absf(y - 0.7912) < 0.0009 and ax < 0.011):
			c = GOLD.lerp(PLATE, 0.2)
		return c
	return c.lerp(CLOTH_SH, smoothstep(0.004, 0.0, -tag) * 0.55)


func side(z: float, y: float) -> Color:
	var p := Vector2(z, y)
	var c := cloth(z + 4.0, y)
	c = c.lerp(CLOTH_HI, smoothstep(0.8, 0.88, y) * 0.35)
	c = c.lerp(CLOTH_SH, smoothstep(0.615, 0.575, y) * 0.55)
	c = c.lerp(CLOTH_SH, smoothstep(0.08, 0.062, z) * 0.5) # 등 쪽 그늘
	if y < 0.673 and z < 0.152: # 옆주머니
		if y > 0.66: # 오므린 고무줄
			return WEB.lerp(CLOTH_HI, 0.75 if fposmod(z * 330.0, 1.0) < 0.55 else 0.3)
		c = _fold(c, p, Vector2(0.085, 0.655), Vector2(0.095, 0.612), 0.005, 0.55)
		c = _fold(c, p, Vector2(0.112, 0.656), Vector2(0.108, 0.605), 0.005, 0.5)
		c = _fold(c, p, Vector2(0.134, 0.655), Vector2(0.122, 0.615), 0.005, 0.55)
		return c.lerp(CLOTH_SH, smoothstep(0.65, 0.66, y) * 0.6)
	c = c.lerp(CLOTH_SH, smoothstep(0.69, 0.673, y) * 0.55 * smoothstep(0.165, 0.15, z)) # 주머니 위 그늘
	c = c.lerp(CLOTH_SH, smoothstep(0.009, 0.001, absf(z - 0.118)) * 0.8 * smoothstep(0.86, 0.83, y)) # 두 칸 사이의 골
	if y < 0.84:
		c = _stitch(c, z - 0.105, y)
	c = _fold(c, p, Vector2(0.075, 0.79), Vector2(0.1, 0.75), 0.005, 0.45)
	c = _fold(c, p, Vector2(0.16, 0.785), Vector2(0.132, 0.745), 0.005, 0.45)
	return c.lerp(CLOTH_SH, smoothstep(0.165, 0.17, z) * smoothstep(0.72, 0.71, y) * 0.5) # 앞주머니 옆벽


func web(u: float, v: float) -> Color:
	var e := minf(v, 1.0 - v)
	var c := WEB.lerp(CLOTH_HI, 0.3 + 0.16 * sin(v * 60.0) + (0.1 if fposmod(u * 110.0, 1.0) < 0.5 else 0.0))
	return c.lerp(CLOTH_SH, smoothstep(0.16, 0.0, e) * 0.6)


## 어깨끈: 가운데는 누빔, 가장자리는 테이프로 감싼다
func pad(u: float, v: float) -> Color:
	var e := minf(v, 1.0 - v)
	var c := cloth(u * 0.42, v * 0.03 + 9.0)
	var rib := fposmod(u * 25.0, 1.0)
	c = c.lerp(CLOTH_HI, smoothstep(0.1, 0.45, rib) * smoothstep(0.95, 0.6, rib) * 0.5)
	c = c.lerp(CLOTH_SH, smoothstep(0.1, 0.0, minf(rib, 1.0 - rib)) * 0.6)
	if e < 0.2:
		c = WEB.lerp(CLOTH_HI, 0.35 + 0.15 * sin(v * 130.0))
		if absf(e - 0.15) < 0.018 and fposmod(u * 130.0, 1.0) < 0.6:
			c = c.lerp(THREAD, 0.6)
	return c.lerp(CLOTH_SH, smoothstep(0.23, 0.2, e) * smoothstep(0.17, 0.2, e) * 0.6)


func plastic(_u: float, v: float) -> Color:
	return PLASTIC.lerp(Color("4c4c54"), smoothstep(0.6, 0.0, v) * 0.6)


func cord(u: float, _v: float) -> Color:
	return WEB.lerp(THREAD, 0.35 if fposmod(u * 22.0, 1.0) < 0.5 else 0.1)


## 인형의 털: 위에서 빛을 받아 위가 밝다
func fur(u: float, v: float, base: Color) -> Color:
	var c := base.lerp(Color.WHITE, 0.12 * (1.0 - v)).lerp(base.darkened(0.45), smoothstep(0.45, 1.0, v) * 0.6)
	return c.darkened(0.12 * _hash(floorf(u * 30.0), floorf(v * 40.0)))
