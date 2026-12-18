@tool
extends Node3D
## 캐릭터 테스트장. 평지 위에 캐릭터 시험용 소품을 놓는다.
## 코드로 만들기 때문에 에디터에서도 보이지만 씬 파일에는 저장되지 않는다.
## 소품 배치를 바꾸려면 _build()를 고치면 된다.
##
## 배치 (플레이어는 원점에서 -Z, 즉 화면 안쪽을 바라보고 시작)
##   앞쪽 왼편   경사로 15° / 30° / 40° / 50°(못 오름)
##   앞쪽 오른편 계단 0.1 / 0.2 / 0.3 / 0.4m(점프 필요)
##   오른쪽      턱 0.5 / 0.8 / 1.0 / 1.3m
##   왼쪽 멀리   낙하 테라스 8m → 4m → 2m → 1m (긴 경사로로 올라감)
##   뒤쪽 오른편 좁은 통로 (폭 0.9m)
##   멀리        거대 구조물 (스케일감, 안개 확인용)

const GRID_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.5);
uniform vec3 line_color : source_color = vec3(0.35);
varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid(vec2 uv) {
	vec2 g = abs(fract(uv - 0.5) - 0.5) / fwidth(uv);
	return 1.0 - min(min(g.x, g.y), 1.0);
}

void fragment() {
	vec3 n = abs(world_nrm);
	vec2 uv = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	float l = max(grid(uv) * 0.45, grid(uv / 5.0));
	ALBEDO = mix(base_color, line_color, l);
	ROUGHNESS = 0.95;
}
"""

var _shader: Shader
var _floor_mat: ShaderMaterial
var _prop_mat: ShaderMaterial
var _accent_mat: ShaderMaterial
var _mono_mat: ShaderMaterial


func _ready() -> void:
	for c in get_children():
		c.queue_free()
	_shader = Shader.new()
	_shader.code = GRID_SHADER
	_floor_mat = _make_mat(Color(0.42, 0.43, 0.44), Color(0.31, 0.32, 0.33))
	_prop_mat = _make_mat(Color(0.58, 0.58, 0.56), Color(0.42, 0.42, 0.41))
	_accent_mat = _make_mat(Color(0.62, 0.45, 0.36), Color(0.45, 0.32, 0.26))
	_mono_mat = _make_mat(Color(0.36, 0.37, 0.38), Color(0.3, 0.31, 0.32))
	_build()


func _build() -> void:
	_box("Floor", Vector3(0, -0.5, 0), Vector3(160, 1, 160), _floor_mat)

	# 크기 기준 큐브 (캐릭터 키 약 1.2m)
	_box("Cube_0.5", Vector3(3, 0.25, -3), Vector3.ONE * 0.5, _accent_mat)
	_box("Cube_1", Vector3(4.5, 0.5, -3), Vector3.ONE, _accent_mat)
	_box("Cube_2", Vector3(7, 1, -3), Vector3.ONE * 2, _accent_mat)
	_label("0.5m · 1m · 2m", Vector3(5, 2.6, -3))

	# 경사로
	var angles := [15.0, 30.0, 40.0, 50.0]
	for i in angles.size():
		_ramp("Ramp_%d" % int(angles[i]), Vector3(-16.0 + i * 4.0, 0, -10), angles[i], 5.0, 3.0, 3.0)

	# 계단 (step_height 0.32 → 0.4는 점프해야 함)
	var steps := [0.1, 0.2, 0.3, 0.4]
	for i in steps.size():
		_stairs(Vector3(4.0 + i * 3.5, 0, -10), steps[i], 6, 0.35, 2.5)

	# 턱 (점프 높이 0.85)
	var ledges := [0.5, 0.8, 1.0, 1.3]
	for i in ledges.size():
		var h: float = ledges[i]
		_box("Ledge_%.1f" % h, Vector3(20 + i * 3.0, h * 0.5, 0), Vector3(2, h, 2), _prop_mat)
		_label("턱 %.1fm" % h, Vector3(20 + i * 3.0, h + 0.7, 0))

	# 낙하 테라스: 25° 경사로로 8m까지 올라간 뒤 4 → 2 → 1m로 뛰어내림
	var ramp_len := 8.0 / sin(deg_to_rad(25.0))
	var top_z := _ramp("Ramp_Terrace", Vector3(-26, 0, -18), 25.0, ramp_len, 3.0, 0.0)
	var tz := top_z - 2.0
	_box("Terrace_8", Vector3(-26, 4, tz), Vector3(3, 8, 4), _prop_mat)
	_box("Terrace_4", Vector3(-22.5, 2, tz), Vector3(4, 4, 4), _prop_mat)
	_box("Terrace_2", Vector3(-18.5, 1, tz), Vector3(4, 2, 4), _prop_mat)
	_box("Terrace_1", Vector3(-14.5, 0.5, tz), Vector3(4, 1, 4), _prop_mat)
	_label("8m", Vector3(-26, 9, tz))
	_label("4m", Vector3(-22.5, 5, tz))
	_label("2m", Vector3(-18.5, 3, tz))
	_label("1m", Vector3(-14.5, 2, tz))

	# 좁은 통로 (폭 0.9m, 길이 8m)
	_box("Corridor_L", Vector3(9.3, 1.5, 9), Vector3(0.5, 3, 8), _prop_mat)
	_box("Corridor_R", Vector3(10.7, 1.5, 9), Vector3(0.5, 3, 8), _prop_mat)
	_label("통로 0.9m", Vector3(10, 3.6, 4.6))

	# 거대 구조물 (스케일감·안개 확인)
	_box("Mono_1", Vector3(0, 15, -70), Vector3(8, 30, 8), _mono_mat)
	_box("Mono_2", Vector3(-45, 20, -40), Vector3(10, 40, 10), _mono_mat)
	_box("Mono_3", Vector3(50, 12, -30), Vector3(6, 24, 14), _mono_mat)
	_box("Mono_4", Vector3(30, 18, 60), Vector3(12, 36, 8), _mono_mat)
	_box("Mono_5", Vector3(-40, 10, 50), Vector3(20, 20, 6), _mono_mat)


## 경사로 + (선택) 꼭대기 받침. origin은 경사 아래쪽 끝, -Z 방향으로 올라간다.
## 경사 위쪽 끝의 z 좌표를 돌려준다.
func _ramp(n: String, origin: Vector3, angle_deg: float, length: float, width: float, top_depth: float) -> float:
	var a := deg_to_rad(angle_deg)
	var h := length * sin(a)
	var run := length * cos(a)
	var t := 0.3
	var center := origin + Vector3(0, h * 0.5, -run * 0.5) - Vector3(0, cos(a), sin(a)) * t * 0.5
	var r := _box(n, center, Vector3(width, t, length), _prop_mat)
	r.rotation.x = a
	if top_depth > 0.0:
		_box(n + "_Top", Vector3(origin.x, h * 0.5, origin.z - run - top_depth * 0.5), Vector3(width, h, top_depth), _prop_mat)
		_label("경사 %d°" % int(angle_deg), Vector3(origin.x, h + 0.8, origin.z - run))
	return origin.z - run


func _stairs(origin: Vector3, step_h: float, count: int, depth: float, width: float) -> void:
	for i in count:
		var h := step_h * (i + 1)
		_box("Step_%.1f_%d" % [step_h, i], Vector3(origin.x, h * 0.5, origin.z - depth * (i + 0.5)), Vector3(width, h, depth), _prop_mat)
	var top := step_h * count
	_box("Step_%.1f_Top" % step_h, Vector3(origin.x, top * 0.5, origin.z - depth * count - 1.0), Vector3(width, top, 2.0), _prop_mat)
	_label("계단 %.1fm" % step_h, Vector3(origin.x, top + 0.8, origin.z - depth * count))


func _box(n: String, pos: Vector3, size: Vector3, mat: Material) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.name = n.validate_node_name()
	b.size = size
	b.position = pos
	b.material = mat
	b.use_collision = true
	add_child(b, true)
	return b


func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.006
	l.outline_size = 10
	l.modulate = Color(1, 1, 1, 0.9)
	add_child(l, true)


func _make_mat(base: Color, line: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("line_color", line)
	return m
