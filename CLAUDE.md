# Uoi

작은 방랑자의 폐허 회수 탐험 게임. Godot 4.7.1, 3인칭. 기획은 [docs/concept.md](docs/concept.md).

## 현재 단계: M0 — 캐릭터 조작감

맵은 미루고 캐릭터 움직임부터 완성도를 올린다. 레퍼런스는 리틀 나이트메어의 "작지만 묵직한" 움직임.
사용자는 엔진(Godot)이 처음이다. 에디터 조작이 필요한 일은 단계별로 설명한다.

## 실행

- Godot: `D:\Download\Godot\Godot_v4.7.1-stable_win64.exe\` 폴더 안 (폴더 이름이 .exe로 끝남)
  - 에디터: `Godot_v4.7.1-stable_win64.exe`
  - 명령줄: `Godot_v4.7.1-stable_win64_console.exe`
- 이동 테스트: `<console.exe> --headless --path . -s res://tests/movement_test.gd` (종료 코드 0 = 모두 통과)
- **Claude가 실행할 때는 창을 숨긴다** (사용자 요청): PowerShell에서 `. tools/run_hidden.ps1; Run-Godot "<인자>"`. Git Bash로 부르면 경로가 깨져 멈춤
- 걸음 점검 (화면에 나오는 최종 걸음): `<console.exe> --path . --fixed-fps 60 -s res://tools/gait_check.gd -- [--old] [--only=walk,flick_walk] [--out=C:/경로/폴더]` — 동작별(곧게·돌기·확 돌기·출발·점프·급정거·계단·경사) 디딘 발 미끄러짐과 예전 방식에 넘긴 정도
- 예전 방식 점검: `<console.exe> --path . --fixed-fps 60 -s res://tools/motion_check.gd -- --out=C:/경로/폴더 [--only=walk,run] [--zoom=0.8]` — 예전 방식(발 딛기 계산)의 동작별 연속 장면(png)과 초당 걸음·디딘 발 미끄러짐·바닥 뚫림 수치. 넘겨주기와 걸음 녹화의 원본이라 계속 쓴다
- 스크린샷 확인: `<console.exe> --path . -- --screenshot=C:/경로/shot.png` (90프레임 뒤 저장하고 종료). `--hold=move_left,run`을 더하면 입력을 누른 채로 시작

## 구조

- `scripts/game.gd` — autoload `Game`. 입력 액션은 코드로 등록한다 (project.godot의 [input]을 쓰지 않음)
- `scenes/main.tscn` — 테스트장 + 플레이어 + 카메라 + 디버그 HUD
- `scenes/player/` — CharacterBody3D. 충돌은 원기둥(계단 오르기 때문), 연출은 `Visual/Lean`에만
  - 속도 3단계: 걷기 / 달리기(Shift) / 전력질주(Shift 톡 누르고 다시 꾹, `_read_sprint()`). 전력질주는 배낭이 절반 미만이고 평지일 때만
  - `puppet.gd` — 캐릭터 움직임. **걸음은 하이브리드**: 곧게·돌며 걷고 달리는 것은 키프레임 애니메이션(예전 걸음을 녹화한 것), 출발·멈춤·가속·감속·제자리에서 돌아서기·점프·착지·급정거·계단·경사는 예전 방식(발 딛기 계산)에 넘겨준다. 퍼펫의 `use_keyframes`(기본 켜짐, 게임 중 G 키)를 끄면 모두 예전 방식
    - 예전 방식: 디딘 발을 땅에 고정하고 다리를 발에 맞춰 굽힌다(IK). 물리 틱에서 자세를 계산하고 `_proc_pose()`가 화면 프레임마다 이어서 그린다. 키프레임일 때도 뒤에서 늘 계산하고 있어 언제든 넘겨줄 수 있다. 보폭은 `player.gd`의 `step_length()`. 달릴 때 공중에 뜬 다리만은 각도 곡선(`RUN_THIGH`, `RUN_KNEE`)으로 휘두른다(`_swing_run()`). 계단은 아래 "계단 걸음". 점프는 다리를 펴며 차고(`_kick_off()`) 접는다. 벽에 부딪히면 `player.bump`
    - 계단 걸음: `player.gd`의 `_read_stairs()`가 계단을 알아보고(`stair`), 몸은 단들을 잇는 비탈을 따라간다. 발은 평지와 따로 `_stair_feet()`가 맡는다. **박자는 몸이 나아간 거리로만 정한다**: 발을 뗄 때 디딜 단을 고르고(`_tread_ahead()`), 넘어갈 길을 미리 훑고(`_plan_swing()`), 몸이 그 단 앞에 왔을 때 꼭 닿게 옮긴다(`_stair_swing()`). 한 걸음에 한 단, 낮은 단을 달릴 때는 두 단. 골반은 내려갈 때 버티다 늦게 내려가고 오를 때 먼저 밀어 올린다(`stair_hold`). 값은 퍼펫의 "계단" 그룹. 낮은 단은 걷는 속도를 늦춘다(player.gd의 `stair_walk_speed`·`stair_up_slowdown`, 내려갈 때 `stair_down_walk_speed`). 0.1~0.2m를 걸어 내려갈 때는 발을 낮게 가져간다(`stair_down_low`, `_stair_low()`). 멈추면 나가던 발은 그 단에 딛고 선다. 옮기는 도중에 디딜 단이나 길이 바뀌면 그 차이를 `f.skip`에 담아 서서히 푼다 (바로 바꾸면 발이 한 틱에 건너뛰어 다리가 꺾인다)
    - 계단에서 틀기: 걸으며 확 틀 때(`steer_on`)만 `_steer_feet()`가 맡는다. 발이 단 위의 한 점이 아니라 몸을 기준으로 움직여 몸과 함께 돈다. 똑바로 갈 때, 달릴 때, 아예 뒤로 돌 때는 `_stair_feet()` 그대로(뒤로 돌 때 맡기면 신발이 윗단에 박힌다). 정하는 곳은 `_read_steer()`, 값은 퍼펫의 "계단에서 틀기" 그룹, `stair_turn`으로 끔
    - 넘겨주기: `_drive_gait()`가 정하고 `after_animation()`이 `_proc_w`만큼 섞는다. 기준은 퍼펫의 `gait_handoff_*`, `gait_turn_keep`(걷던 중 확 돌면 키프레임이 계속 맡음), `gait_pivot_turn`. 넘겨주는 동안 박자를 예전 방식에 맞춘다
    - 좁게 계속 돌 때: 보폭을 줄여 다리가 꼬이지 않게 한다(player.gd의 `turn_step_k`). 한 번 꺾는 것과 계속 도는 것은 최근에 돈 각도로 가른다(`player.spin`)
    - 돌 때 상체: 고개 → 가슴 → 허리 순으로 가려는 쪽을 먼저 돌아보고(`player.turn_ahead`), 몸 전체 기울기(player.gd의 `Visual/Lean`)만큼 고개를 되세운다. 두 방식 모두 마지막에 `_turn_look()`
    - 서 있기 몸짓: 무게 옮기기·둘러보기·어깨끈 고쳐 메기. 두 방식 모두 `_turn_look()` 다음에 `_idle_layer()`가 완성된 자세 위에 덧입힌다(걸음 계산에는 영향 없음, `idle_gestures`로 끔). 녹화할 때는 끈다
    - 애니메이션은 **예전 걸음을 녹화한 것**이다: `tools/bake_gait.gd`가 예전 방식으로 서기와 곧게 나아가는 걸음 9가지(느린 걷기~전력질주, `Gait.MOVES`)를 녹화해 `scenes/player/gait/*.tres`로 저장한다. **예전 걸음 값(걸음·뒤뚱거림·상체 등)을 바꾸면 다시 녹화**: `<console.exe> --headless --path . --fixed-fps 60 -s res://tools/bake_gait.gd`
    - `gait.gd` — 녹화한 애니메이션 불러오기, 다리 맞추기(IK) 계산. 걸음은 빠르기로 이웃한 둘을 섞고(BlendSpace1D. 걷기와 달리기는 디딤 비율이 달라 사이 빠르기도 녹화해 둠), 박자는 섞은 걸음의 한 주기 거리만큼 나아갈 때 한 바퀴 돈다. 배낭 무게(낮춤·뒤뚱거림·숙임)는 짐 없이 녹화한 위에 `after_animation()`이 더한다
    - 재생: 퍼펫이 AnimationTree(서기·걸음 섞기, 걸음은 박자를 직접 정함)를 차린다. `gait_hook.gd`(SkeletonModifier3D)가 애니메이션 뒤에 `puppet.after_animation()`을 불러 바닥 맞추기·배낭 무게·숙임·넘겨주기를 덧입힌다. 수정자가 바꾼 자세는 그 프레임에만 쓰이므로, 점검 도구는 마지막 수정자에서 뼈를 읽는다 (`gait_check.gd`의 Probe)
  - `character_model.gd` — 몸·머리카락 메시와 뼈대를 코드로 생성. 수치는 `ref/` 레퍼런스에서 픽셀로 잰 값 (1px = 0.0013825m)
    - 소체(기본 속옷 차림) + 옷(별도 메시, 같은 뼈대). 옷 목록은 `CLOTHES`, 입기 `wear(이름)` / 벗기 `take_off(자리)`. 옷이 가리는 소체 구역(`Zone`)은 그리지 않는다
  - `character_paint.gd` — 텍스처를 코드로 칠함. **고치면 `tools/bake_atlas.gd`로 다시 굽기**
  - `backpack.gd` — 배낭 몸체(등판 칸·뒤 칸·앞주머니·옆주머니. Vo 웹게임 가방 스타일)·어깨끈·늘어진 끈·원숭이 인형. 끈은 캐릭터 뼈대에 뼈를 더해 스키닝하고 `simulate()`가 화면 프레임마다 흔든다 (`puppet.gd`가 호출). 텍스처는 `backpack_paint.gd` — 고치면 `bake_atlas.gd -- --pack`
- `tools/character_viewer.tscn` — 에디터에서 캐릭터 실시간 확인. `tools/compare.tscn` — 레퍼런스와 나란히 비교한 이미지 (`--pack`, `--head`, `--body`, `--torso`, `--shoulder`, `--joint`(어깨 확대, `--pitch=도`로 내려다보기, `--no-hair`), `--chin`, `--skull`, `--hand`, `--shoe`, `--shoe-front`, 옷 고르기 `--outfit=tank,shorts`)
- `scenes/camera/` — 3인칭 카메라 (SpringArm3D)
- `scenes/test_ground/test_ground.gd` — @tool 스크립트로 소품을 코드 생성 (씬에 저장 안 됨)
- `scenes/debug/debug_hud.gd` — FPS, GPU ms, 캐릭터 상태

## 원칙

- 성능 목표: GTX 1060에서 1080p 60fps 여유 있게. HUD의 GPU ms를 기능 추가마다 확인한다
- 무거운 실시간 GI(SDFGI 등) 쓰지 않기. 조명은 라이트맵 위주
- 물리 엔진 Jolt, 물리 보간 켜짐 → `_process`에서 움직이는 노드는 보간을 끄고, 대상 위치는 `get_global_transform_interpolated()`로 읽는다
- 조정 값은 `@export`로 노출해 사용자가 인스펙터에서 만질 수 있게 한다
- push는 사용자가 한다
