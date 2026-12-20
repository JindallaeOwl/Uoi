@tool
class_name BackpackPaint
extends RefCounted
## 배낭 텍스처를 코드로 칠한다 (Backpack.R_* 영역). 고친 뒤에는 tools/bake_atlas.gd로 다시 굽는다.
## 앞면·옆면의 좌표는 모델 좌표(m) 그대로다.

const CLOTH := Color("3b3b41")
const CLOTH_HI := Color("56565e")
const CLOTH_SH := Color("1d1d21")
const WEB := Color("2b2b30")
const THREAD := Color("6a6a73")
const PLASTIC := Color("232327")


func bake() -> Image:
	var img := Image.create(int(Backpack.TEX_SIZE.x), int(Backpack.TEX_SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(CLOTH_SH)
	_fill(img, Backpack.R_FRONT, _front_at)
	_fill(img, Backpack.R_SIDE, _side_at)
	_fill(img, Backpack.R_WEB, web)
	_fill(img, Backpack.R_PAD, pad)
	_fill(img, Backpack.R_PLASTIC, plastic)
	_fill(img, Backpack.R_CORD, cord)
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


## 튼튼한 나일론 천: 촘촘한 결 + 붓으로 칠한 듯한 넓은 얼룩
func cloth(a: float, y: float) -> Color:
	var c := CLOTH
	var wide := _noise(a * 38.0 + 3.0, y * 26.0) * 0.65 + _noise(a * 90.0, y * 60.0 + 7.0) * 0.35
	c = c.lerp(CLOTH_HI, smoothstep(0.5, 0.95, wide) * 0.5)
	c = c.lerp(CLOTH_SH, smoothstep(0.5, 0.1, wide) * 0.42)
	var weave := sin(a * 5200.0) * sin(y * 5200.0)
	return c.lerp(CLOTH_HI if weave > 0.0 else CLOTH_SH, absf(weave) * 0.07 + _hash(a * 9000.0, y * 9000.0) * 0.05)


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
	c = c.lerp(CLOTH_HI, smoothstep(0.83, 0.89, y) * 0.35)
	c = c.lerp(CLOTH_SH, smoothstep(0.6, 0.55, y) * 0.5)
	var hw := lerpf(0.082, 0.076, smoothstep(0.572, 0.7, y))
	var d := _inside(x, y, hw, 0.572, 0.7, 0.016) # 앞주머니
	if d > 0.0:
		c = _fold(c, p, Vector2(-0.07, 0.672), Vector2(-0.022, 0.6), 0.006, 0.6)
		c = _fold(c, p, Vector2(0.062, 0.68), Vector2(0.03, 0.606), 0.007, 0.5)
		c = _fold(c, p, Vector2(-0.035, 0.585), Vector2(0.05, 0.597), 0.005, 0.5)
		c = _fold(c, p, Vector2(-0.03, 0.684), Vector2(0.04, 0.668), 0.005, 0.35)
		c = c.lerp(CLOTH_HI, smoothstep(0.014, 0.008, d) * smoothstep(0.003, 0.008, d) * 0.45) # 볼록한 모서리의 빛
		c = c.lerp(CLOTH_SH, smoothstep(0.005, 0.0, d) * 0.75)
		c = _stitch(c, d - 0.0165, x + y)
		if y < 0.6935:
			c = c.lerp(CLOTH_SH, smoothstep(0.68, 0.6935, y) * 0.65) # 지퍼 덮개 밑 그늘
			c = _zipper(c, y - 0.6905, x) if ax < 0.072 else c
		else:
			c = c.lerp(CLOTH_HI, smoothstep(0.6935, 0.701, y) * 0.55)
			c = _stitch(c, y - 0.6962, x)
		return c
	c = c.lerp(CLOTH_SH, smoothstep(0.012, 0.0, -d) * 0.7) # 주머니 둘레 그늘
	# 앞판의 주름
	c = _fold(c, p, Vector2(-0.085, 0.75), Vector2(-0.05, 0.71), 0.005, 0.45)
	c = _fold(c, p, Vector2(0.02, 0.79), Vector2(0.075, 0.772), 0.005, 0.5)
	c = _fold(c, p, Vector2(-0.06, 0.86), Vector2(-0.01, 0.812), 0.007, 0.5)
	c = _fold(c, p, Vector2(0.065, 0.85), Vector2(0.03, 0.812), 0.006, 0.5)
	# 윗칸 지퍼 덮개
	if y > 0.793 and y < 0.807 and ax < 0.0935:
		c = c.lerp(CLOTH_HI, smoothstep(0.795, 0.805, y) * 0.5)
		c = _stitch(c, y - 0.7965, x)
	else:
		if y < 0.793:
			c = c.lerp(CLOTH_SH, smoothstep(0.777, 0.793, y) * 0.7)
		c = _zipper(c, y - 0.7895, x) if ax < 0.09 else c
		c = _stitch(c, y - 0.8115, x)
	# 가로 웨빙
	if y > 0.753 and y < 0.766 and ax < 0.098:
		c = WEB.lerp(CLOTH_HI, 0.25 + 0.2 * smoothstep(0.753, 0.766, y) + 0.12 * sin(y * 5200.0))
		var bar := absf(fposmod(x + 0.0135, 0.027) - 0.0135) # 일정 간격으로 박은 자리
		c = c.lerp(CLOTH_SH, smoothstep(0.0022, 0.0009, bar) * 0.85)
		if absf(bar - 0.0026) < 0.0004:
			c = c.lerp(THREAD, 0.5)
	elif y > 0.742 and y <= 0.753 and ax < 0.1:
		c = c.lerp(CLOTH_SH, smoothstep(0.743, 0.753, y) * 0.55)
	# 무늬 없는 패치
	var tag := _inside(x, y, 0.026, 0.8255, 0.8375, 0.002)
	if tag > 0.0:
		c = Color("29292d").lerp(CLOTH_HI, smoothstep(0.826, 0.838, y) * 0.35 + _noise(x * 900.0, y * 900.0) * 0.12)
		if absf(tag - 0.0019) < 0.0004:
			c = c.lerp(THREAD, 0.6)
	else:
		c = c.lerp(CLOTH_SH, smoothstep(0.004, 0.0, -tag) * 0.5)
	return c


func side(z: float, y: float) -> Color:
	var p := Vector2(z, y)
	var c := cloth(z + 4.0, y)
	c = c.lerp(CLOTH_HI, smoothstep(0.83, 0.89, y) * 0.35)
	c = c.lerp(CLOTH_SH, smoothstep(0.6, 0.55, y) * 0.5)
	c = c.lerp(CLOTH_SH, smoothstep(0.085, 0.062, z) * 0.5) # 등 쪽 그늘
	c = _fold(c, p, Vector2(0.09, 0.78), Vector2(0.13, 0.735), 0.005, 0.5)
	c = _fold(c, p, Vector2(0.14, 0.775), Vector2(0.1, 0.72), 0.005, 0.4)
	for at: float in [0.8, 0.602]: # 옆 끈 밑 그늘
		c = c.lerp(CLOTH_SH, smoothstep(0.013, 0.006, absf(y - at + 0.003)) * 0.65)
	# 그물 옆주머니: 앞쪽이 낮은 비스듬한 입구
	var top := 0.702 - (z - 0.11) * 0.25
	if y >= top:
		c = c.lerp(CLOTH_SH, smoothstep(0.01, 0.0, y - top) * 0.5)
		return _stitch(c, z - 0.079, y)
	if y > 0.56:
		var gx := fposmod((z + y) * 260.0, 1.0)
		var gy := fposmod((z - y) * 260.0, 1.0)
		var hole := maxf(absf(gx - 0.5), absf(gy - 0.5))
		c = Color("17171a").lerp(Color("4a4a52"), smoothstep(0.3, 0.42, hole) * 0.75)
		c = c.lerp(CLOTH_SH, smoothstep(0.6, 0.56, y) * 0.6)
		if y > top - 0.0075: # 고무 밴드
			c = WEB.lerp(CLOTH_HI, 0.6 if fposmod(z * 500.0, 1.0) < 0.5 else 0.35)
	return c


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
