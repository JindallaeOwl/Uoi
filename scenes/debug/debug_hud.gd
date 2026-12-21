extends CanvasLayer
## 개발용 화면 정보. F1로 켜고 끈다.
## GPU ms가 실제 그래픽 부담이다 (수직동기화가 켜져 있으면 FPS는 모니터 주사율에 묶임).

const UPDATE_INTERVAL := 0.25

var _label: Label
var _accum := 0.0
var _frames := 0
var _worst := 0.0


func _ready() -> void:
	layer = 10
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_hud"):
		visible = not visible
	_accum += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _accum < UPDATE_INTERVAL:
		return

	var rid := get_viewport().get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	var avg_ms := _accum / _frames * 1000.0
	var lines := PackedStringArray()
	lines.append("FPS %d   프레임 %.1fms (최악 %.1fms)   GPU %.2fms   렌더 CPU %.2fms" % [
		Engine.get_frames_per_second(), avg_ms, _worst * 1000.0, gpu, cpu])

	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		lines.append("상태 %s   속력 %.2f m/s   배낭 %d%%   마지막 착지 %.1f m/s" % [
			p.state, p.ground_speed, int(round(p.backpack_load * 100.0)), p.last_impact_speed])
		var pup := p.get_node_or_null("Visual/Lean/Puppet")
		if pup:
			lines.append("걸음 방식: %s (G로 바꾸기)" % ("키프레임" if pup.use_keyframes else "예전 (발 딛기 계산)"))
	lines.append("WASD 이동 · Shift 달리기 (톡 누르고 다시 꾹 = 전력질주) · Space 점프 · Q/E 배낭 무게 · R 처음 위치 · 휠 확대 · 클릭 마우스 잡기 · Esc 풀기 · F1 정보 · F11 전체화면")
	_label.text = "\n".join(lines)

	_accum = 0.0
	_frames = 0
	_worst = 0.0
