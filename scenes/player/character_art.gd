class_name CharacterArt
extends RefCounted
## 캐릭터 외형을 코드로 만든다 (PS2풍 핸드페인팅 로우폴리).
## - 메시: 단면 링을 이어 붙이는 로프트 방식. 부위마다 100~250 삼각형.
## - 텍스처: 픽셀마다 함수로 칠한다 (명암·주름·얼굴을 텍스처에 그려 넣음).
## 좌표: 부위의 축은 y. θ=0이 +Z(뒤), θ=π가 -Z(앞). UV u = θ/TAU → u 0.5가 정면.

const HEAD_Y0 := -0.015
const HEAD_Y1 := 0.26
const TORSO_Y0 := 0.04
const TORSO_Y1 := 0.345
const NECK_Y0 := 0.3
const NECK_Y1 := 0.41

const SKIN := Color(0.97, 0.85, 0.8)
const SKIN_PINK := Color(0.94, 0.72, 0.72)
const HAIR := Color(0.86, 0.84, 0.8)
const TANK := Color(0.95, 0.95, 0.93)
const SHORTS := Color(0.22, 0.22, 0.26)
const SHOE := Color(0.95, 0.95, 0.95)
const PACK := Color(0.5, 0.32, 0.22)
const STRAP := Color(0.25, 0.18, 0.14)

var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.seed = 7
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE # 잔노이즈 없이 부드럽게


# ================================================================ 메시

## rings: [y, rx, rz, cz] 배열을 아래에서 위 순서로. 양 끝 링의 반지름을 0으로 하면 닫힌다.
## v_range: 텍스처 v를 높이로 계산할 범위 (위쪽이 v=0).
func loft(rings: Array, cols: int, mat: Material, v_range := Vector2.ZERO) -> ArrayMesh:
	var y0: float = rings[0][0]
	var y1: float = rings[rings.size() - 1][0]
	if v_range != Vector2.ZERO:
		y0 = v_range.x
		y1 = v_range.y
	var pos := func(c: int, r: int) -> Vector3:
		var ring: Array = rings[r]
		var th := float(c) / cols * TAU
		return Vector3(sin(th) * ring[1], ring[0], ring[3] + cos(th) * ring[2])
	var uv := func(c: int, r: int) -> Vector2:
		return Vector2(float(c) / cols, 1.0 - (float(rings[r][0]) - y0) / (y1 - y0))
	return surface(cols, rings.size() - 1, pos, uv, mat)


## 단발머리 껍질. 앞은 눈썹 위(앞머리), 옆·뒤는 턱선까지. 끝이 지그재그로 갈라진다.
func hair_shell(mat: Material) -> ArrayMesh:
	var cols := 28
	var rows := 7
	var profile := [Vector2(0.10, 0.128), Vector2(0.14, 0.132), Vector2(0.19, 0.13),
		Vector2(0.23, 0.105), Vector2(0.26, 0.06), Vector2(0.275, 0.0)]
	var pos := func(c: int, r: int) -> Vector3:
		var th := float(c % cols) / cols * TAU
		var from_front := absf(angle_difference(th, PI))
		var bottom := lerpf(0.152, -0.005, smoothstep(0.55, 0.95, from_front))
		bottom -= 0.018 if c % 2 == 1 else 0.0 # 머리끝 갈라짐
		var t := pow(float(r) / rows, 0.85)
		var y := lerpf(bottom, 0.275, t)
		var rad := _profile_at(profile, y)
		return Vector3(sin(th) * rad, y, 0.005 + cos(th) * rad * 1.04)
	return surface(cols, rows, pos, Callable(), mat)


## 격자 면 생성. pos(c, r) → 위치 (r=0이 아래). uv가 없으면 격자 인덱스로.
func surface(cols: int, rows: int, pos: Callable, uv: Callable, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows:
		for c in cols:
			for q in [[c, r], [c, r + 1], [c + 1, r + 1], [c, r], [c + 1, r + 1], [c + 1, r]]:
				var uvv: Vector2 = uv.call(q[0], q[1]) if uv.is_valid() else Vector2(float(q[0]) / cols, 1.0 - float(q[1]) / rows)
				st.set_uv(uvv)
				st.add_vertex(pos.call(q[0], q[1]))
	st.generate_normals()
	st.set_material(mat)
	return st.commit()


func _profile_at(profile: Array, y: float) -> float:
	if y <= profile[0].x:
		return profile[0].y
	for i in range(1, profile.size()):
		if y <= profile[i].x:
			var a: Vector2 = profile[i - 1]
			var b: Vector2 = profile[i]
			return lerpf(a.y, b.y, (y - a.x) / (b.x - a.x))
	return 0.0


# ================================================================ 재질

func material(tex: Texture2D, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func paint(w: int, h: int, fn: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, fn.call((x + 0.5) / w, (y + 0.5) / h))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ================================================================ 텍스처 그리기

func face(u: float, v: float) -> Color:
	var y := (1.0 - v) * (HEAD_Y1 - HEAD_Y0) + HEAD_Y0
	var ang := (u - 0.5) * TAU
	var c := _shade(SKIN, ang, 0.1)
	c = _mul(c, lerpf(0.9, 1.0, smoothstep(-0.01, 0.05, y))) # 턱 밑 그늘
	if absf(ang) > 1.3:
		return c
	var x := sin(ang) * 0.11
	for s in [-1.0, 1.0]:
		# 볼 홍조
		c = c.lerp(Color(0.96, 0.62, 0.62), 0.35 * clampf(1.0 - _ell(x, y, s * 0.058, 0.072, 0.022, 0.011), 0.0, 1.0))
		# 눈 (흰자 → 홍채 → 동공 → 하이라이트 → 위 속눈썹)
		var ex: float = s * 0.042
		var ey := 0.11
		c = c.lerp(Color(0.98, 0.97, 0.96), _aa(_ell(x, y, ex, ey, 0.02, 0.019)))
		var iris := Color(0.1, 0.3, 0.2).lerp(Color(0.4, 0.72, 0.5), clampf((ey - y) / 0.02 * 0.5 + 0.5, 0.0, 1.0))
		c = c.lerp(iris, _aa(_ell(x, y, ex, ey - 0.001, 0.015, 0.019)))
		c = c.lerp(Color(0.06, 0.12, 0.09), _aa(_ell(x, y, ex, ey + 0.001, 0.007, 0.01)))
		c = c.lerp(Color.WHITE, _aa(_ell(x, y, ex + 0.006, ey + 0.007, 0.0045, 0.005)))
		if y > ey - 0.002:
			var lash := _aa(_ell(x, y, ex, ey + 0.002, 0.025, 0.023)) * (1.0 - _aa(_ell(x, y, ex, ey - 0.001, 0.021, 0.019)))
			c = c.lerp(Color(0.2, 0.13, 0.13), lash)
	# 입
	c = c.lerp(Color(0.72, 0.42, 0.42), _aa(_ell(x, y, 0.0, 0.038, 0.009, 0.0025)))
	return c


func hair(u: float, v: float) -> Color:
	var n := _noise.get_noise_2d(u * 6.0, v * 1.5)
	# 머리카락 결: 세로로 흐르는 어두운 선 (노이즈로 살짝 휘게)
	var strand := pow(absf(sin((u * 22.0 + n * 0.6) * TAU)), 0.45)
	var c := _mul(HAIR, lerpf(0.74, 1.0, strand))
	var ring := exp(-pow((v - 0.38) / 0.07, 2.0)) * strand # 윤기 띠
	c = c.lerp(Color(1, 1, 0.98), ring * 0.4)
	c = _mul(c, lerpf(1.0, 0.78, smoothstep(0.5, 1.0, v))) # 머리끝 쪽 그늘
	return c


func tank(u: float, v: float) -> Color:
	var y := TORSO_Y1 - v * (TORSO_Y1 - TORSO_Y0)
	var ang := (u - 0.5) * TAU
	var fd := absf(ang) # 정면에서 떨어진 각
	var bd := PI - fd # 뒤에서 떨어진 각
	var edge: float
	if absf(fd - 0.64) < 0.12 or absf(bd - 0.64) < 0.12:
		edge = 0.35 # 어깨끈
	elif fd < 0.64:
		edge = 0.245 + 0.03 * (fd / 0.64) # 앞 목선 (U자)
	elif bd < 0.64:
		edge = 0.29
	else:
		edge = 0.232 # 겨드랑이 쪽
	if y > edge:
		return _shade(SKIN, ang, 0.12)
	var c := _shade(TANK, ang, 0.16)
	c = _mul(c, lerpf(0.88, 1.0, smoothstep(0.04, 0.16, y))) # 허리 쪽 그늘
	c = _mul(c, 1.0 - 0.07 * exp(-pow((y - 0.17) / 0.015, 2.0)) * (1.0 - smoothstep(0.5, 1.2, fd))) # 가슴 아래 그늘
	var fold := sin((u * 9.0 + y * 14.0) * TAU) * _noise.get_noise_2d(u * 4.0, y * 6.0)
	c = _mul(c, 1.0 - maxf(fold, 0.0) * 0.1) # 옷 주름
	c = _mul(c, lerpf(0.82, 1.0, smoothstep(0.0, 0.008, edge - y))) # 밑단 테두리
	return c


func neck(u: float, v: float) -> Color:
	var y := NECK_Y1 - v * (NECK_Y1 - NECK_Y0)
	var c := _shade(SKIN, (u - 0.5) * TAU, 0.1)
	c = _mul(c, lerpf(0.85, 1.0, smoothstep(0.37, 0.33, y))) # 머리 아래 그늘
	if y > 0.343 and y < 0.362:
		c = Color(0.1, 0.09, 0.1) # 초커
	return c


func skin(u: float, _v: float) -> Color:
	var c := SKIN.lerp(SKIN_PINK, 0.3) # 부위끼리 이어지는 곳에서 색이 튀지 않게 일정하게
	return _shade(c, (u - 0.5) * TAU, 0.12)


func shorts(u: float, v: float) -> Color:
	var ang := (u - 0.5) * TAU
	var c := _shade(SHORTS, ang, 0.15)
	c = _mul(c, 1.0 + _noise.get_noise_2d(u * 40.0, v * 40.0) * 0.06)
	if v > 0.86 and v < 0.9:
		c = _mul(c, 1.35) # 밑단 박음질
	if absf(ang) < 0.03 and v < 0.6:
		c = _mul(c, 0.7) # 앞 솔기
	return c


func shoe(u: float, v: float) -> Color:
	var ang := (u - 0.5) * TAU
	var c := _shade(SHOE, ang, 0.1)
	if v > 0.72:
		c = Color(0.78, 0.78, 0.8) if v > 0.76 else Color(0.55, 0.55, 0.58) # 밑창
	elif absf(ang) < 1.0 and ((v > 0.28 and v < 0.37) or (v > 0.45 and v < 0.54)):
		c = _mul(c, 0.86) # 벨크로 끈
		if absf(absf(ang) - 0.98) < 0.04:
			c = _mul(c, 0.8)
	return c


func pack(u: float, v: float) -> Color:
	var ang := (u - 0.5) * TAU
	var c := _mul(PACK, 1.0 + _noise.get_noise_2d(u * 60.0, v * 60.0) * 0.1)
	c = _shade(c, ang + PI, 0.12)
	if v < 0.32:
		c = _mul(c, 0.88) # 덮개
	if absf(v - 0.32) < 0.012:
		c = _mul(c, 0.7)
	var bd := PI - absf(ang)
	if bd < 0.9 and v > 0.5 and v < 0.85:
		c = _mul(c, 0.92) # 앞주머니
		if bd > 0.84 or v < 0.52 or v > 0.83:
			c = _mul(c, 0.75)
	if absf(v - 0.36) < 0.006 and int(u * 80.0) % 2 == 0:
		c = _mul(c, 1.25) # 박음질
	return c


# ================================================================ 도우미

func _shade(c: Color, ang: float, side_dark: float) -> Color:
	return _mul(c, 1.0 - side_dark * pow(absf(sin(ang)), 2.0))


func _mul(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


func _ell(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var dx := (x - cx) / rx
	var dy := (y - cy) / ry
	return dx * dx + dy * dy


func _aa(d: float) -> float:
	return clampf((1.0 - d) * 8.0, 0.0, 1.0)
