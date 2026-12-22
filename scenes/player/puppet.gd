extends Node3D
## 캐릭터 움직임 — CharacterModel의 뼈를 코드로 움직인다.
##
## 걸음은 발이 이끈다
## - 디딘 발은 땅 위의 한 점에 고정하고(미끄러지지 않음), 다른 발은 다음 디딜 곳으로 옮긴다.
## - 골반은 발 위에서 오르내리고 좌우로 실린다. 다리는 골반과 발 사이에 맞춰 굽힌다 (_solve_leg).
## - 상체·팔·머리는 걸음 박자에 맞춘 각도를 부위마다 다른 빠르기로 따라간다.
##
## 계산은 물리 틱마다 하고(_physics_process), 화면에는 앞뒤 틱 사이를 이어서 그린다(apply_pose).
##
## 각도 규칙: x 회전 + = 앞으로 (다리·팔·팔꿈치), 위로 선 몸통·머리는 x - = 앞으로 숙임.

const HIP_H := 0.62 # 모델의 골반 뼈 높이
const ANKLE_H := 0.18 # 발목 높이 (신발 바닥에서)
const ANKLE_Z := 0.013
const SOLE_TIP := 0.178 # 발목에서 밑창 앞코까지
const SOLE_HEEL := 0.04 # 발목에서 뒤꿈치까지
const STAIR_LANE := 0.047 # 계단에서 틀 때 발이 몸 가운데서 벌어진 거리
const LEG_LEN := 0.414 # 무릎이 다 펴지기 직전의 다리 길이
const FOOT_X := 0.057 # 서 있을 때 발의 좌우 위치
const ARM_REST_OUT := 5.0 # 모델이 이미 A포즈라 팔을 벌리는 각도에서 이만큼 뺀다 (도)

## 달릴 때 공중에 뜬 다리의 각도 (도). x = 뗀 때(0)부터 디딜 때(1)까지
## 떼자마자 뒤에서 접고, 앞으로 휘두른 뒤 멈추지 않고 내려 디딘다
static var RUN_THIGH := PackedVector2Array([Vector2(0, -22), Vector2(0.12, -18), Vector2(0.3, 6), Vector2(0.5, 34), Vector2(0.68, 48), Vector2(0.84, 44), Vector2(1, 30)])
static var RUN_KNEE := PackedVector2Array([Vector2(0, 25), Vector2(0.12, 55), Vector2(0.3, 98), Vector2(0.45, 108), Vector2(0.6, 80), Vector2(0.77, 38), Vector2(0.9, 22), Vector2(1, 24)])
## 30도 경사에서 위 각도에 더하는 값. 오르막은 무릎을 끌어올려 굽힌 채 딛고, 내리막은 낮고 짧게 휘두른다
static var UP_THIGH := PackedVector2Array([Vector2(0, 4), Vector2(0.3, 12), Vector2(0.5, 18), Vector2(0.68, 18), Vector2(0.84, 22), Vector2(1, 30)])
static var UP_KNEE := PackedVector2Array([Vector2(0, 0), Vector2(0.45, 0), Vector2(0.6, 10), Vector2(0.77, 46), Vector2(0.9, 60), Vector2(1, 54)])
static var DOWN_THIGH := PackedVector2Array([Vector2(0, 10), Vector2(0.3, 4), Vector2(0.5, -4), Vector2(0.68, -10), Vector2(0.84, -10), Vector2(1, -6)])
static var DOWN_KNEE := PackedVector2Array([Vector2(0, 20), Vector2(0.3, 0), Vector2(0.45, -8), Vector2(0.6, -10), Vector2(0.77, 0), Vector2(1, 0)])

@export_group("돌 때 상체")
@export var turn_look_max_deg := 45.0 ## 돌 때 가려는 쪽을 먼저 돌아보는 최대 각도 (사람은 고개 → 가슴 → 골반 순으로 돈다)
@export var turn_look_head := 0.5 ## 그중 고개가 돌리는 몫
@export var turn_look_chest := 0.3 ## 가슴이 돌리는 몫
@export var turn_look_spine := 0.15 ## 허리가 돌리는 몫
@export var turn_look_sharpness := 14.0 ## 돌아보는 빠르기
@export var head_level := 0.6 ## 몸 전체가 옆으로 기운 만큼 고개를 되세우는 정도 (1 = 늘 수평)

@export_group("서 있기 몸짓")
@export var idle_gestures := true ## 서 있을 때 무게를 옮겨 싣고, 둘러보고, 어깨끈을 고쳐 멘다 (걷기 시작하면 바로 사라진다)
@export var idle_shift := 0.026 ## 무게를 실은 발 쪽으로 골반이 옮겨 가는 거리 (m)
@export var idle_hip_roll_deg := 4.5 ## 무게를 실은 쪽 골반이 올라가는 각도. 어깨는 반대로 기운다
@export var idle_shift_every := Vector2(3.5, 6.5) ## 무게를 옮기는 간격 (초, 최소~최대)
@export var idle_gesture_every := Vector2(4.5, 8.0) ## 둘러보거나 어깨끈을 고쳐 메는 간격 (초, 최소~최대)
@export var idle_look_deg := 52.0 ## 둘러볼 때 돌아보는 최대 각도 (고개·가슴·허리를 합쳐)

@export_group("키프레임 걸음")
@export var use_keyframes := true: ## 켜면 걷기를 키프레임 애니메이션(gait.gd)으로 하고 전환 동작·계단·경사만 예전 방식에 넘겨준다. 끄면 모두 예전 방식(발을 하나씩 딛는 계산). 게임 중에는 G 키로 바꾼다
	set(v):
		use_keyframes = v
		_apply_gait_mode()
@export var gait_handoff_from := 0.45 ## 이 빠르기 아래에서는 예전 방식(발 딛기 계산)이 출발·멈춤을 맡는다
@export var gait_handoff_to := 0.8 ## 이 빠르기 위에서는 키프레임이 맡는다 (사이는 섞는다). 점프·낙하·착지·급정거도 예전 방식이 맡는다
@export var gait_handoff_accel := Vector2(0.15, 0.45) ## 가속·감속하는 정도(최대 가속의 비율)가 이 사이면 예전 방식으로 넘겨준다
@export var gait_turn_keep := Vector2(1.0, 2.0) ## 이 빠르기(라디안/초)로 돌면 (그리고 돈 뒤 잠깐) 느려져도 키프레임이 맡는다. 예전 방식의 잔걸음을 피한다
@export var gait_handoff_slope := 0.04 ## 경사(높이/거리)가 이보다 크거나 계단이면 예전 방식으로 넘겨준다
@export var gait_pivot_turn := Vector2(3.0, 4.5) ## 걷던 중이 아닌데 이 빠르기(라디안/초)로 돌면 (서 있다가 돌아서기) 예전 방식으로 넘겨준다
@export var gait_handoff_rate := 7.0 ## 두 방식을 넘겨주는 빠르기 (1/초)
@export var gait_slow_speed := 0.8 ## 느린 걸음을 녹화할 빠르기. 이보다 느리면 느린 걸음, 걷기 빠르기면 보통 걸음을 쓴다
## 걸음 애니메이션은 예전 걸음을 녹화한 것이다. 아래 "걸음"·"뒤뚱거림"·"상체" 값을 바꾸면 tools/bake_gait.gd를 다시 돌린다

@export_group("걸음")
@export var foot_reach := 0.21 ## 발을 몸 앞으로 얼마나 내디디나 (m)
@export var run_reach := 0.16 ## 달릴 때 (몸 가까이 디뎌야 바로 밀고 나간다)
@export var ground_travel := 0.62 ## 발이 땅에 붙어 있는 동안 몸이 나아가는 거리 (m)
@export var walk_lift := 0.03 ## 걸을 때 발을 드는 높이
@export var run_lift := 0.06
@export var walk_crouch := 0.031 ## 걸을 때 골반을 낮추는 정도
@export var run_crouch := 0.027
@export var walk_bob := 0.018 ## 걸음마다 오르내리는 폭 (m)
@export var run_bob := 0.038
@export var walk_sway := 0.012 ## 디딘 발 쪽으로 몸이 실리는 폭 (m)
@export var run_sway := 0.014

@export_group("뒤뚱거림")
@export var walk_roll_deg := 2.5 ## 빈 배낭으로 걸을 때 상체가 좌우로 기우는 각도
@export var walk_hip_roll_deg := 1.5
@export var heavy_sway := 0.042 ## 배낭이 가득 찼을 때 (배낭 무게에 따라 이 값으로 커진다)
@export var heavy_roll_deg := 10.0
@export var heavy_hip_roll_deg := 4.0

@export_group("돌기")
@export var foot_open_deg := 75.0 ## 한 걸음에 발을 새 방향으로 여는 최대 각도
@export var shoe_gap := 0.09 ## 돌 때 두 신발 가운데 줄이 떨어져 있어야 하는 거리 (m). 작으면 신발이 파고든다
@export_range(0.0, 1.0) var turn_outside := 0.3 ## 돌 때 발을 미리 바깥쪽에 딛는 정도. 크면 다리가 옆으로 삐져나온다
@export_range(0.0, 1.0) var pelvis_follow := 0.8 ## 걸으며 돌 때 골반이 디딘 발 방향에 남는 정도. 사람은 디딘 발 위에서 거의 돌지 않고, 새 발을 디딜 때 돈다
@export var pelvis_follow_max_deg := 25.0 ## 골반이 몸 방향보다 늦을 수 있는 최대 각도 (상체가 그만큼 반대로 비틀린다)
@export_range(0.0, 1.0) var path_follow := 1.0 ## 돌 때 바깥 발을 디딘 동안 몸이 돌 만큼 미리 바깥에 딛는 정도. 0이면 예전처럼 딛는 순간의 몸 방향 기준
@export var foot_twist_deg := 35.0 ## 디딘 발과 몸이 이보다 비틀리면 앞코로 따라 돈다

@export_group("경사")
@export var floor_rate := 20.0 ## 경사에서 몸이 바닥 높이를 따라가는 빠르기. 낮을수록 경사가 시작되는 곳을 둥글게 넘는다
@export var downhill_reach := 0.8 ## 내리막에서 발을 몸 가까이 딛는 정도. 발이 기울어 발목이 앞으로 나가는 만큼 당긴다 (1 = 전부)
@export var downhill_rise := 0.14 ## 내리막에서 골반을 높이는 정도 (45도에서, m). 다리를 펴서 받친다. 작으면 앉은 자세로 보인다
@export var uphill_rise := 0.18 ## 오르막에서 골반을 높이는 정도 (45도에서, m)
@export var uphill_run_rise := 0.18 ## 달려 오를 때
@export var uphill_push := 0.05 ## 걸어 오를 때 걸음마다 다리를 펴서 몸을 밀어 올리는 폭 (45도에서, m)
@export var uphill_push_at := 0.12 ## 밀어 올리기 시작하는 박자 (0 = 앞발이 닿을 때)
@export var uphill_travel_cut := 0.6 ## 달려 오를 때 디딘 발이 지나가는 거리를 줄이는 비율
@export var uphill_reach := 0.8 ## 오르막에서 발을 더 앞에 딛는 정도
@export var ankle_limit_deg := 35.0 ## 발목이 발등 쪽으로 접히는 한계. 넘으면 뒤꿈치가 들린다
@export var stair_heel_deg := 50.0 ## 계단을 오를 때 뒤꿈치를 드는 한계. 크면 발끝이 너무 펴진다
@export var swing_ankle_deg := 42.0 ## 든 발의 발목이 발등 쪽으로 접히는 한계. 넘으면 발끝이 처진다
@export var swing_ankle_steep_deg := 25.0 ## 계단과 경사에서 뒤로 든 발
@export var swing_ankle_side_deg := 18.0 ## 든 발의 발목이 옆으로 꺾이는 한계
@export var stand_slack := 0.17 ## 멈춰 섰을 때 발이 이만큼까지 어긋나도 그대로 선다 (m). 작으면 멈춘 뒤 발을 자꾸 고쳐 딛는다
@export var stand_open_deg := 22.0 ## 경사에 서 있을 때 발끝을 바깥으로 벌리는 각도
@export var stand_stagger := 0.2 ## 내리막을 보고 설 때 두 발을 앞뒤로 엇갈리는 거리 (45도에서, m)
@export var look_up_deg := 9.0 ## 오르막에서 고개를 드는 각도 (45도에서)
@export var look_down_deg := 31.0 ## 내리막에서 고개를 숙이는 각도 (45도에서)
@export var uphill_tilt_deg := 22.0 ## 오를 때 골반부터 몸 전체가 곧게 기우는 각도 (45도에서)
@export var uphill_shift := 0.04 ## 오를 때 골반을 앞으로 내미는 거리 (45도에서, m). 디딘 발이 빨리 뒤로 가서 다리를 펴며 민다
@export var uphill_lean_deg := 3.0 ## 오를 때 허리를 더 숙이는 각도. 크면 등이 굽어 보인다
@export var downhill_lean_deg := 6.0 ## 내려갈 때 뒤로 버티는 각도

@export_group("계단")
## 발을 뗄 때 디딜 단을 정하고, 몸이 거기까지 나아간 거리만큼 발을 옮긴다. 그래서 박자가 고르다
@export var stair_up_reach := 0.17 ## 오를 때 발이 몸보다 이만큼 앞에 있을 때 닿는다 (m)
@export var stair_down_reach := 0.11 ## 내려갈 때 (낮은 단)
@export var stair_down_reach_high := 0.1 ## 0.3m 단을 내려갈 때. 다리가 짧아 몸 가까이 딛는다
@export var stair_run_reach := 0.2 ## 두 단씩 달릴 때
@export_range(0.5, 0.65) var stair_walk_duty := 0.53 ## 걸을 때 한 발이 땅에 붙어 있는 비율. 크면 두 발로 오래 버틴다
@export_range(0.25, 0.5) var stair_run_duty := 0.4 ## 달릴 때
@export var stair_clear := 0.02 ## 단 모서리를 이만큼 넘긴다 (m)
@export var stair_toe_deg := 25.0 ## 내려갈 때 발끝을 내려 딛는 각도 (0.3m 단에서. 낮은 단은 덜)
@export_range(0.0, 1.0) var stair_hold := 0.3 ## 내려갈 때 디딘 다리로 버티다 늦게 내려가고, 오를 때 앞다리로 먼저 밀어 올리는 정도. 0이면 비탈을 미끄러지듯
@export var stair_down_rise := 0.1 ## 내려갈 때 골반을 높이는 정도 (45도에서, m)
@export_range(0.0, 1.0) var stair_down_low := 1.0 ## 걸어 내려갈 때 발을 낮게 가져가는 정도. 0이면 무릎을 들어 먼저 내밀고 나서 내린다
@export_range(0.0, 30.0) var stair_knee_deg := 20.0 ## 계단에서 디딘 무릎을 이만큼은 굽혀 둔다. 0이면 다리가 막대처럼 다 펴진다
@export var stair_settle := 5.0 ## 낮은 단을 걸어 내려갈 때 낮췄던 골반이 다시 올라오는 빠르기. 크면 걸음마다 출렁인다

@export_group("계단에서 틀기")
## 걸으며 확 틀 때만 쓴다. 발이 단 위의 한 점이 아니라 몸을 기준으로 움직여, 몸이 돌면 발도 함께 돈다
@export var stair_turn := true ## 끄면 틀 때도 똑바로 갈 때와 같은 계단 걸음을 쓴다
@export var steer_on := 1.2 ## 몸이 이보다 빠르게 돌면 바꾼다 (초당 라디안)
@export var steer_hold := 0.4 ## 다 돌고 나서 이만큼은 이어 간다 (초)
@export_range(0.2, 0.8) var stair_front_up := 0.52 ## 오를 때 한 걸음 가운데 몸 앞에서 딛는 비율. 크면 멀리 딛는다
@export_range(0.2, 0.8) var stair_front_down := 0.36 ## 내려갈 때
@export var stair_loose := 0.13 ## 확 돌아서 디딘 발이 제자리에서 이만큼 벗어나면 박자를 당겨 뗀다 (m)
@export var stair_drag := 0.17 ## 그래도 못 떼고 이만큼 벗어나면 발이 끌려온다 (m)
@export var stair_place := 0.04 ## 오를 때 단보다 이만큼 높이 들었다가 내려놓는다 (m). 0이면 단에 붙듯이 밀고 들어간다
@export var stair_jolt := 0.02 ## 발이 한 틱에 이보다 더 갑자기 튀면 부드럽게 잇는다 (m)
@export var stair_soft := 14.0 ## 그렇게 이은 만큼을 푸는 빠르기
@export var stair_back := 0.36 ## 디딘 발이 몸 뒤로 이만큼 남으면 박자보다 먼저 뗀다 (m)
@export var stair_match := 9.0 ## 걸음 박자를 단 간격에 맞추는 빠르기. 0이면 맞추지 않는다
@export var stair_stand := 0.07 ## 디딘 다리를 펴서 몸을 이만큼까지 더 높이 받친다 (m). 0이면 앉은 자세가 된다
@export_range(0.0, 0.5) var stair_lift_first := 0.22 ## 오를 때 내밀기 전에 먼저 드는 정도. 작으면 앞코가 단에 걸린다
@export var stair_lift_accel := 80.0 ## 든 발이 오르내리는 빠르기를 바꾸는 한계. 작으면 부드럽고 크면 재빠르다
@export var stair_weight := 1.8 ## 걸음마다 체중을 옮겨 싣는 정도 (평지의 몇 배)

@export_group("점프")
@export var jump_push_time := 0.1 ## 뛰어오르며 다리를 펴고 차는 시간 (초). 그 뒤에 다리를 접는다

@export_group("착지")
@export var land_crouch := 0.023 ## 착지 속도 1m/s마다 무릎을 굽히는 깊이 (m)
@export var land_crouch_max := 0.2
@export var land_recover := 10.0 ## 굽혔다 일어나는 빠르기 (클수록 가볍게)
@export var land_bow_deg := 26.0 ## 깊게 앉았을 때 상체를 숙이는 각도

@export_group("상체")
@export var walk_lean_deg := 6.0 ## 앞으로 숙이는 각도
@export var run_lean_deg := 4.0 ## 골반 위로 더 숙이는 각도 (몸 전체는 run_tilt_deg로 기운다)
@export var run_tilt_deg := 9.0 ## 달릴 때 골반부터 곧게 기우는 각도
@export var sprint_lean_deg := 13.0 ## 전력질주할 때 등을 말아 숙이는 각도
@export var sprint_tilt_deg := 13.0
@export var start_lean_deg := 11.0 ## 박차고 나갈 때 허리를 더 숙이는 각도
@export var stop_crouch := 0.04 ## 멈출 때 무릎을 굽혀 버티는 깊이 (m)
@export var walk_twist_deg := 12.0 ## 어깨가 좌우로 돌아가는 각도
@export var run_twist_deg := 13.0
@export var walk_arm_deg := 22.0 ## 팔을 흔드는 각도
@export var run_arm_deg := 56.0
@export var sprint_arm_deg := 78.0
@export var walk_bow_deg := 4.0 ## 발이 닿을 때마다 상체가 숙었다 펴지는 폭
@export var run_bow_deg := 4.0
@export var shoulder_bounce := 0.009 ## 걸음마다 어깨가 오르내리는 폭 (m)
@export var hand_curl_deg := 22.0 ## 평소에 손가락이 굽은 정도
@export var run_curl_deg := 62.0 ## 달릴 때 (가볍게 쥔 주먹)

@export_group("따라가는 빠르기")
@export var torso_sharpness := 20.0
@export var arm_sharpness := 16.0 ## 팔은 조금 늦게 (끌려오는 느낌)
@export var head_sharpness := 10.0

@export_group("배낭")
@export var pack_speed_light := 17.0 ## 빈 배낭이 흔들리는 빠르기 (작을수록 늦게 따라온다)
@export var pack_speed_heavy := 10.0 ## 가득 찼을 때
@export var pack_bounce := 0.45 ## 흔들림이 빨리 멎는 정도 (작을수록 오래 출렁인다)
@export var pack_open_deg := 11.0 ## 배낭 아래쪽이 등에서 뜨는 최대 각도
@export var pack_side_deg := 6.0 ## 좌우로 기우는 최대 각도
@export var pack_drop := 0.022 ## 위아래로 출렁이는 최대 폭 (m)

@onready var player: Player = owner

## 퍼펫 관절 이름 → 모델 뼈
const JOINT_BONES := {
	"armL": CharacterModel.B.UARM_L, "armR": CharacterModel.B.UARM_R,
	"elbowL": CharacterModel.B.FARM_L, "elbowR": CharacterModel.B.FARM_R,
	"spine": CharacterModel.B.SPINE, "chest": CharacterModel.B.CHEST, "head": CharacterModel.B.HEAD,
}
const BLEND_BONES := [ # 키프레임과 예전 방식을 섞을 때 섞는 뼈
	CharacterModel.B.HIPS, CharacterModel.B.THIGH_L, CharacterModel.B.SHIN_L, CharacterModel.B.FOOT_L,
	CharacterModel.B.THIGH_R, CharacterModel.B.SHIN_R, CharacterModel.B.FOOT_R,
	CharacterModel.B.SPINE, CharacterModel.B.CHEST, CharacterModel.B.HEAD,
	CharacterModel.B.UARM_L, CharacterModel.B.UARM_R, CharacterModel.B.FARM_L, CharacterModel.B.FARM_R,
	CharacterModel.B.KNUCKLE_L, CharacterModel.B.FINGER_L, CharacterModel.B.KNUCKLE_R, CharacterModel.B.FINGER_R,
]
const LEGS := [
	[CharacterModel.B.THIGH_L, CharacterModel.B.SHIN_L, CharacterModel.B.FOOT_L],
	[CharacterModel.B.THIGH_R, CharacterModel.B.SHIN_R, CharacterModel.B.FOOT_R],
]


class Foot:
	var side := -1.0 # 왼발 -1, 오른발 +1
	var pos := Vector3.ZERO # 발목 바로 아래의 땅 위 점 (월드). 들렸을 때는 그만큼 떠 있다
	var yaw := 0.0
	var pitch := 0.0 # + 뒤꿈치 들림, - 발끝 들림
	var heel := 0.0 # 발목이 더 접히지 않아 뒤꿈치가 들린 각도 (pitch에 더한다)
	var short := false # 오르막에서 뒤꿈치를 다 들어도 다리가 모자란다. 뗄 때다
	var push := 0.0 # 밀고 나가려고 뒤꿈치를 들 각도 (목표)
	var normal := Vector3.UP
	var planted := true
	var from := Vector3.ZERO # 이번에 발을 뗀 자리
	var from_yaw := 0.0
	var from_pitch := 0.0
	var from_thigh := 0.0 # 뗄 때의 허벅지·무릎 각도
	var from_knee := 0.0
	var land := Vector3.ZERO # 디딜 자리
	var spot := Vector3.ZERO # 계단에서 고른 단 위의 자리
	var droop := 0.0 # 든 발이 정강이를 따라 처진 각도
	var side_in := 0.0 # 든 발이 벌어진 정강이를 따라 옆으로 기운 각도
	var around := Vector3.ZERO # 틀어진 디딘 발을 피해 바깥으로 비켜 간 거리
	var over := 0.0 # 비켜 가지 못한 만큼 디딘 신발 위로 넘어가려고 더 든 높이
	var guard := 0.0 # 계단에서 신발이 단에 박히지 않게 더 든 높이
	var eta := 0.0 # 디딜 때까지 남은 시간 (초)
	var on_stairs := false # 계단 걸음으로 옮기는 중인가 (닿을 때까지 유지)
	var was := Vector3.ZERO # 지난 틱의 위치
	var last := Vector3.ZERO # 그 앞 틱
	var trod := 0.0 # 디딘 뒤 몸이 나아간 거리
	var glide := Vector3.ZERO # 평지 걸음에서 이어받은 빠르기. 새 길로 서서히 옮겨 탄다
	var from_phase := 0.0 # 뗀 순간의 박자
	var arch := 0.0 # 단을 넘으려고 발을 더 드는 높이
	var wait := 0.0 # 단에 걸리지 않게 먼저 들고 나서 내미는 정도
	var want_arch := 0.0
	var want_wait := 0.0
	var up := false # 올라가는 걸음인가
	var spot_yaw := 0.0 # 디딜 자리를 고를 때 몸이 보던 방향
	var low := 0.0 # 계단을 낮게 내려가는 걸음인가 (뗄 때 정한다)
	var off := Vector3.ZERO # 몸 기준 제자리에서 벗어난 거리. 옮기는 동안 서서히 푼다
	var nudge := 0.0 # 단에 맞추려고 앞뒤로 비킨 거리
	var guard_v := 0.0
	var shown := Vector3.ZERO # 실제로 보인 발목
	var shown_was := Vector3.ZERO
	var ease_off := Vector3.ZERO
	var toe_up := 0.0 # 처진 발끝이 단에 닿지 않게 든 만큼
	var off_v := Vector3.ZERO
	var tilt := 0.0 # 걸음을 이어받을 때 어긋난 발 각도. 서서히 푼다
	var vy := 0.0 # 든 발이 오르내리는 빠르기
	var skip := Vector3.ZERO # 옮기는 도중 계단 걸음으로 바뀌며 어긋난 거리 (조금씩 없앤다)
	var swing := 0.0 # 뗀 발이 옮겨진 정도 (0~1)
	var power := 0.0 # 이번 걸음의 크기 (0~1)
	var due := false # 박자가 되어 뗄 차례
	var phase := 0.0 # 지난 틱의 박자


## 한 틱의 자세. 화면에는 두 틱 사이를 이어서 그린다
class Pose:
	var bones := {} # 관절 이름 → Quaternion
	var hips := Vector3.ZERO
	var hips_rot := Quaternion.IDENTITY
	var ankle := [Vector3.ZERO, Vector3.ZERO] # 월드
	var foot_rot := [Quaternion.IDENTITY, Quaternion.IDENTITY] # 월드
	var pack := Vector3.ZERO # 회전: x 앞뒤, y 비틀림, z 좌우
	var pack_y := 0.0
	var shoulders := 0.0 # 어깨가 오르내린 높이


var model: CharacterModel
var _feet: Array[Foot] = []
var _cur := {} # 관절 이름 → 현재 회전 (Vector3)
var _now := Pose.new()
var _before := Pose.new()
var _floor_y := 0.0 # 골반이 따라가는 바닥 높이 (월드)
var _float := 0.0 # 경사에서 충돌 원기둥이 바닥 위로 떠 있는 높이
var _tilt := 0.0 # 발밑 바닥이 기운 정도 (어느 쪽이든, 1m 갈 때 높이)
var _look := 0.0 # 몇 걸음 앞 바닥의 경사 (+ 오르막). 고개가 따라간다
var _drop := 0.0 # 골반을 낮춘 정도
var _reach := 0.0 # 다리가 발에 닿도록 골반을 더 낮춘 정도
var _reach_step := 0.0 # 지난 틱에 _reach가 커진 정도
var _push := 0.0 # 속도 변화를 부드럽게 따라간 값. + 박차고 나감, - 버티며 멈춤
var _yaw_rate := 0.0
var _turn := 0.0 # 도는 빠르기를 부드럽게 따라간 값 (+ 왼쪽)
var _hips_xz := Vector2.ZERO
var _hips_euler := Vector3.ZERO
var _tread := 0.35 # 계단 한 단의 깊이 (재어 둔 값)
var _pelvis_turn := 0.0 ## 골반이 디딘 발을 따라 몸 방향보다 늦은 각도 (라디안)
var _land := 0.0 # 착지 충격으로 무릎을 굽힌 깊이 (m)
var _land_vel := 0.0
var _fall_time := 0.0
var _curl := 0.0 # 손가락이 굽은 각도 (라디안)
var _air := 0.0 # 0 = 땅, 1 = 공중 자세
var _air_time := 0.0 # 땅에서 떨어진 뒤 지난 시간
var _air_lead := -1.0 # 공중에서 앞에 두는 발 (-1 = 왼발)
var _moving := false
var _time := 0.0
var _prev_speed := 0.0
var _sprint := 0.0 # 0 = 달리기, 1 = 전력질주
var _prev_vy := 0.0
var _prev_yaw := 0.0
var _pack := Vector4.ZERO # 배낭 흔들림: x 앞뒤, y 비틀림, z 좌우 (라디안), w 높이 (m)
var _pack_vel := Vector4.ZERO
var _body_y := 0.0 # 지난 틱의 골반 높이와 빠르기 (월드)
var _body_vy := 0.0
var _gait_points := [] # 녹화한 걸음마다 (빠르기, 한 주기 거리, 디딤 비율), 빠르기 순
var _gait_speed := 0.0 # 섞는 데 쓰는 빠르기 (부드럽게 따라간다)
var _proc_w := 0.0 # 예전 방식(발 딛기 계산)에 넘겨준 정도
var _accel_hold := 0.0 # 최근 가속·감속 정도 (최대 가속 = 1)
var _turn_hold := 0.0 # 최근에 빠르게 돈 정도 (1 = 빠르게 도는 중)
var _steer := false # 계단에서 틀고 있어 몸을 기준으로 발을 옮기는 중인가
var _steer_block := 0.0 # 이만큼은 그 걸음으로 바꾸지 않는다 (초)
var _steer_t := 0.0 # 그 걸음을 더 이어 갈 시간
var _stair_duty := 0.6
var _brake_hold := 0.0 # 최근에 급정거한 정도
var _look_ahead := 0.0 # 돌 때 먼저 돌아보는 각도 (도)
var _cruise := 0.0 # 빠르게 돌기 시작하기 전의 빠르기
var _tree: AnimationTree
var _hook: GaitHook
var _gait_phase := 0.0 # 걷기 박자 (0~1)
var _walk_w := 0.0 # 서기 → 걷기로 섞은 정도
var _gait_delta := 0.0
var _idle_w := 0.0 # 서 있기 몸짓을 덧입힌 정도
var _shift := 0.0 # 무게가 실린 쪽 (-1 = 왼발, +1 = 오른발)
var _shift_vel := 0.0
var _shift_to := 0.0
var _shift_wait := 0.0 # 다음에 무게를 옮길 때까지 남은 시간
var _gesture := "" # "look" 둘러보기, "strap" 어깨끈 고쳐 메기, "" 쉬는 중
var _gesture_time := 0.0
var _gesture_wait := 0.0
var _strap_last := false # 어깨끈을 두 번 잇달아 고쳐 메지 않는다
var _gaze := [Vector2.ZERO, Vector2.ZERO] # 둘러볼 두 곳 (x 옆, y 위. 도)


func _ready() -> void:
	model = CharacterModel.new()
	add_child(model)
	# 배낭은 _process에서 직접 이어 움직이므로 보간을 끈다
	model.pack_pivot.get_parent().physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for k in JOINT_BONES:
		_cur[k] = Vector3.ZERO
	for s in [-1.0, 1.0]:
		var f := Foot.new()
		f.side = s
		_feet.append(f)
	_reset_feet.call_deferred()
	_setup_gait()


## 키프레임 걸음: 녹화한 애니메이션을 불러 AnimationTree를 차린다
func _setup_gait() -> void:
	var lib := Gait.load_library()
	if lib == null:
		use_keyframes = false
		return
	# 빠르기 순서로 늘어놓고 빠르기에 따라 이웃한 둘을 섞는다 (모두 박자가 같다: 0 = 왼발이 닿음)
	var space := AnimationNodeBlendSpace1D.new()
	_gait_points.clear()
	for move in Gait.MOVES:
		var k: String = move[0]
		var a := lib.get_animation(k)
		var node := AnimationNodeAnimation.new()
		node.animation = k
		space.add_blend_point(node, float(a.get_meta("speed")), -1, k)
		_gait_points.append(Vector3(a.get_meta("speed"), a.get_meta("cycle"), a.get_meta("duty")))
	_gait_points.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.x < y.x)
	space.min_space = 0.0
	space.max_space = _gait_points[-1].x + 1.0
	var anim := AnimationPlayer.new()
	anim.name = "GaitPlayer"
	anim.add_animation_library("", lib)
	model.add_child(anim)
	var bt := AnimationNodeBlendTree.new()
	var idle := AnimationNodeAnimation.new()
	idle.animation = "idle"
	bt.add_node("idle", idle)
	bt.add_node("move", space)
	bt.add_node("seek", AnimationNodeTimeSeek.new()) # 걷기·달리기는 박자를 직접 정한다 (발이 미끄러지지 않게)
	bt.add_node("blend", AnimationNodeBlend2.new())
	bt.connect_node("seek", 0, "move")
	bt.connect_node("blend", 0, "idle")
	bt.connect_node("blend", 1, "seek")
	bt.connect_node("output", 0, "blend")
	_tree = AnimationTree.new()
	_tree.name = "GaitTree"
	_tree.tree_root = bt
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(anim)
	_hook = GaitHook.new()
	_hook.puppet = self
	model.skeleton.add_child(_hook)
	_apply_gait_mode()


func _apply_gait_mode() -> void:
	if _tree == null:
		return
	_tree.active = use_keyframes
	_hook.active = use_keyframes


## 키프레임 걸음: 박자를 몸이 나아간 거리에 맞춰 넘기고, 서기와 걷기를 섞는다
func _drive_gait(delta: float) -> void:
	var p := player
	var grounded := p.state != "jump" and p.state != "fall"
	var speed := p.flat_speed if grounded else 0.0
	_gait_delta = delta
	# 빠르기에 맞는 걸음을 섞는다 (느린 걸음 · 걷기 · 달리기 · 전력질주). 박자는 섞은 걸음의 한 주기 거리만큼 나아갈 때 한 바퀴
	if speed > 0.05:
		# 멈출 때는 마지막 걸음을 둔다. 벽에 막혀 한 번에 멈추면 걸음이 한 프레임에 바뀌지 않게 따라간다 (급정거보다는 빠르게)
		_gait_speed = move_toward(_gait_speed, speed, 20.0 * delta)
	_tree.set("parameters/move/blend_position", _gait_speed)
	_gait_phase = fposmod(_gait_phase + speed * delta / _gait_mix().y, 1.0)
	# 출발·멈춤·공중·착지·급정거는 예전 방식이 맡는다 (뒤에서 늘 계산하고 있다)
	var handoff := p.state in ["windup", "jump", "fall", "hard_landing", "brake"] or _land > 0.005 or p.bump > 0.0
	# 계단·경사도 (예전 방식이 단마다 딛고 경사에 맞춰 보폭과 자세를 바꾼다. 녹화는 평지만 했다)
	handoff = handoff or p.stair != 0.0 or _steer or absf(p.slope) > gait_handoff_slope
	# 빠르게 돌고 있거나 막 돌았으면 키프레임이 계속 맡는다: 돌 때 느려지는 것을 멈춤·감속으로 보면
	# 예전 방식의 잔걸음이 나온다. 거의 멈춘 채 도는 것(제자리 돌기)은 예전 방식이 맡는다
	# 급정거하고 뒤로 도는 것은 예전 방식이 끝까지 맡는다 (발을 버티고 돌아서 다시 출발한다)
	_brake_hold = 1.0 if p.state == "brake" else maxf(_brake_hold - 1.0 * delta, 0.0)
	# 돌기 전에 이미 걷고 있었을 때만 (멈춰 있다가 돌아서 출발하는 것은 예전 방식이 맡는다)
	if absf(_yaw_rate) < gait_turn_keep.x:
		_cruise = p.flat_speed
	elif p.flat_speed > 0.6 and _brake_hold <= 0.0: # 서 있다가 돌며 출발했어도, 한동안 돌며 걷고 있으면 걷는 것으로 본다. 예전 방식이 계속 맡으면 종종걸음이 된다
		_cruise = maxf(_cruise, move_toward(_cruise, 1.0, 2.5 * delta)) # 올리기만 한다. 조금이라도 모자라면 예전 방식의 빠른 박자에 끌려간다
	var turning := smoothstep(gait_turn_keep.x, gait_turn_keep.y, absf(_yaw_rate)) * smoothstep(0.6, 1.0, _cruise)
	_turn_hold = maxf(turning, _turn_hold - 1.5 * delta) * (1.0 - smoothstep(0.0, 0.5, _brake_hold))
	var slow := 1.0 - smoothstep(gait_handoff_from, gait_handoff_to, p.flat_speed)
	slow = lerpf(slow, 1.0 - smoothstep(0.1, 0.3, p.flat_speed), _turn_hold)
	var target := 1.0 if handoff else slow
	# 빨라지거나 느려지는 동안도 (빠르기별 녹화를 섞으면 보폭이 바뀌면서 디딘 발이 밀린다. 예전 방식은 발을 붙잡고 있다)
	target = maxf(target, smoothstep(gait_handoff_accel.x, gait_handoff_accel.y, _accel_hold) * (1.0 - smoothstep(0.0, 0.3, _turn_hold)))
	# 걷던 중이 아닌데 빠르게 돌면 (서 있다가 돌아서기) 예전 방식이 디딘 발을 축으로 돈다
	target = maxf(target, smoothstep(gait_pivot_turn.x, gait_pivot_turn.y, absf(_yaw_rate)) * (1.0 - _turn_hold))
	# 점프와 부딪힘은 짧아서 천천히 넘기면 동작이 묻힌다
	var quick := p.state in ["windup", "jump"] or p.bump > 0.0
	_proc_w = move_toward(_proc_w, target, (18.0 if quick else gait_handoff_rate) * delta)
	# 넘겨주는 동안 박자를 예전 방식에 맞춘다 (다리가 엇갈리지 않게). 키프레임만 쓸 때는 맞추지 않는다:
	# 예전 방식은 돌 때 종종걸음으로 박자가 빨라져서, 따라가면 땅보다 빨리 걷는다
	var lag := wrapf(p.stride_phase / TAU - _gait_phase, -0.5, 0.5)
	_gait_phase = fposmod(_gait_phase + lag * _proc_w, 1.0)
	_tree.set("parameters/seek/seek_request", _gait_phase)
	_walk_w = lerpf(_walk_w, smoothstep(0.05, 0.6, speed), 1.0 - exp(-10.0 * delta))
	_tree.set("parameters/blend/blend_amount", _walk_w)


## 지금 섞은 걸음의 (빠르기, 한 주기 거리, 디딤 비율). 블렌드 스페이스처럼 이웃한 둘을 잇는다
func _gait_mix() -> Vector3:
	var pts := _gait_points
	if _gait_speed <= pts[0].x:
		return pts[0]
	for i in range(1, pts.size()):
		if _gait_speed <= pts[i].x:
			return pts[i - 1].lerp(pts[i], inverse_lerp(pts[i - 1].x, pts[i].x, _gait_speed))
	return pts[-1]


## 키프레임 걸음: 애니메이션이 뼈를 놓은 뒤 (GaitHook이 부른다).
## 발밑 바닥 높이에 발을 맞추고, 돌 때 기울기·숙임·착지 충격을 덧입힌 다음 다리를 다시 맞춘다
func after_animation() -> void:
	var sk := model.skeleton
	var p := player
	var hips := sk.get_bone_pose(CharacterModel.B.HIPS)
	var ankles := []
	var feet := []
	for i in 2:
		var g := sk.get_bone_global_pose(LEGS[i][2])
		ankles.append(g.origin)
		feet.append(g.basis.get_rotation_quaternion())
	# 바닥: 애니메이션은 높이 0을 딛는다. 발밑 실제 바닥만큼 발을 옮기고, 낮은 쪽에 닿도록 골반을 내린다
	var to_world := sk.get_global_transform_interpolated()
	var lower := INF
	for i in 2:
		var hit := _probe(to_world * (ankles[i] as Vector3))
		if hit:
			var d := clampf(hit.position.y - to_world.origin.y, -0.3, 0.3)
			ankles[i].y += d
			lower = minf(lower, d)
	if lower < INF:
		hips.origin.y += lower
	hips.origin.y -= maxf(_land, 0.0)
	# 배낭이 무거우면 낮게 걷고, 디딘 발 쪽으로 더 크게 실리며 뒤뚱거린다 (짐 없이 녹화한 걸음 위에 더한다. 예전 방식과 같은 박자)
	# 달릴수록 줄인다 (예전 방식도 달릴 때는 짐과 상관없는 달리기 값으로 옮겨 간다)
	var walking := 1.0 - clampf(inverse_lerp(p.walk_speed, p.run_speed, _gait_speed), 0.0, 1.0)
	var side := cos(TAU * (_gait_phase - _gait_mix().z * 0.5)) * _walk_w * walking * p.backpack_load # +1 = 왼발에 실림
	hips.origin.y -= p.backpack_load * 0.02
	hips.origin.x -= (heavy_sway - walk_sway) * side
	var lean := -(heavy_hip_roll_deg - walk_hip_roll_deg) * side # 돌 때 기우는 것은 몸 전체(player.gd의 Visual/Lean)가 한다
	hips.basis = Basis(Vector3.BACK, deg_to_rad(lean)) * hips.basis
	sk.set_bone_pose_position(CharacterModel.B.HIPS, hips.origin)
	sk.set_bone_pose_rotation(CharacterModel.B.HIPS, hips.basis.get_rotation_quaternion())
	for i in 2:
		_solve_leg(LEGS[i], hips, ankles[i], feet[i])
	# 짐 무게·경사·박차기만큼 숙이고, 착지하면 상체를 숙인다
	var bow := clampf(_land / land_crouch_max, 0.0, 1.0)
	var bend := p.backpack_load * 8.0 + maxf(p.slope, 0.0) * uphill_lean_deg - maxf(-p.slope, 0.0) * downhill_lean_deg + maxf(_push, 0.0) * start_lean_deg
	var roll := (heavy_roll_deg - walk_roll_deg) * side
	var add := {
		CharacterModel.B.SPINE: Vector3(-bend * 0.55 - land_bow_deg * 0.6 * bow, 0, roll * 0.6),
		CharacterModel.B.CHEST: Vector3(-bend * 0.45 - land_bow_deg * 0.4 * bow, 0, roll * 0.5),
		CharacterModel.B.HEAD: Vector3(bend * 0.5 + land_bow_deg * 0.5 * bow, 0, -roll * 0.6),
	}
	for b in add:
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion.from_euler(add[b] * (PI / 180.0)))
	for k in 2:
		var curl := Quaternion(Vector3.BACK, _curl * (1.0 if k == 0 else -1.0))
		sk.set_bone_pose_rotation(CharacterModel.B.KNUCKLE_L + k * 2, curl)
		sk.set_bone_pose_rotation(CharacterModel.B.FINGER_L + k * 2, curl)
	model.pack_pivot.scale = Vector3.ONE + Vector3(0.14, 0.1, 0.65) * p.backpack_load # 기울기·높이는 애니메이션이 놓는다
	if _proc_w > 0.001:
		_blend_proc(smoothstep(0.0, 1.0, _proc_w))
	_turn_look(_gait_delta)
	_idle_layer(_gait_delta)
	model.pack_pivot.simulate(_gait_delta)


## 돌 때 고개 → 가슴 → 허리 순으로 가려는 쪽을 먼저 돌아보고, 몸 전체가 옆으로 기운 만큼 고개를 되세운다 (두 방식 모두 마지막에)
func _turn_look(delta: float) -> void:
	var p := player
	var want := clampf(rad_to_deg(p.turn_ahead), -turn_look_max_deg, turn_look_max_deg)
	_look_ahead = lerpf(_look_ahead, want, 1.0 - exp(-turn_look_sharpness * delta))
	var sk := model.skeleton
	var parts := [[CharacterModel.B.SPINE, turn_look_spine, 0.0], [CharacterModel.B.CHEST, turn_look_chest, 0.0],
		[CharacterModel.B.HEAD, turn_look_head, -p._lean_val.y * head_level]]
	for part in parts:
		var add := Quaternion.from_euler(Vector3(0.0, deg_to_rad(_look_ahead * part[1]), deg_to_rad(part[2])))
		sk.set_bone_pose_rotation(part[0], sk.get_bone_pose_rotation(part[0]) * add)


# ---------------------------------------------------------------- 서 있기 몸짓

const LOOK_TIME := 4.6 # 둘러보는 시간 (초)
const STRAP_TIME := 2.7 # 어깨끈을 고쳐 메는 시간
const GRIP := Vector3(0.062, 0.848, -0.06) # 어깨끈을 쥐는 곳 (오른쪽, 모델 좌표. backpack.gd의 STRAP)
const GRIP_WRIST := Vector3(0.088, 0.79, -0.095) # 그때의 손목


## 서 있을 때만 완성된 자세 위에 덧입힌다. 발은 그대로 두고 다리를 다시 맞춘다. 걸음 계산에는 영향을 주지 않는다
func _idle_layer(delta: float) -> void:
	var p := player
	var still := idle_gestures and p.state == "idle" and p.flat_speed < 0.05 and p.bump <= 0.0 and _land < 0.005 \
		and absf(_yaw_rate) < 0.3 and absf(p.turn_ahead) < 0.1
	_idle_w = move_toward(_idle_w, 1.0 if still else 0.0, delta * (1.6 if still else 6.0))
	var sk := model.skeleton
	if _idle_w <= 0.0:
		_shift = 0.0
		_shift_vel = 0.0
		_shift_to = 0.0
		_shift_wait = 0.8
		_gesture = ""
		_gesture_wait = randf_range(idle_gesture_every.x, idle_gesture_every.y)
		for hand in [CharacterModel.B.HAND_L, CharacterModel.B.HAND_R]:
			sk.set_bone_pose_rotation(hand, Quaternion.IDENTITY)
		return
	_idle_clock(delta)
	var w := smoothstep(0.0, 1.0, _idle_w)
	var look := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] # 고개, 가슴, 허리. 고개가 먼저 돌고 몸이 따라온다
	var grip := 0.0 # 어깨끈을 쥔 정도
	var hitch := 0.0 # 배낭을 추켜올린 정도
	var dip := 0.0 # 추켜올리려고 무릎을 굽힌 정도
	var t := _gesture_time
	match _gesture:
		"look":
			for i in 3:
				look[i] = _gaze_at(t - 0.13 * i) * w
		"strap":
			grip = smoothstep(0.0, 0.6, t) * (1.0 - smoothstep(STRAP_TIME - 0.75, STRAP_TIME, t)) * w
			dip = smoothstep(0.7, 0.95, t) * (1.0 - smoothstep(0.95, 1.15, t)) * w
			hitch = smoothstep(0.95, 1.13, t) * (1.0 - smoothstep(1.2, 1.65, t)) * w
	var side := _shift * w

	# 골반을 무게 실은 발 위로 옮긴다. 발은 있던 자리에 둔다
	var hips := sk.get_bone_pose(CharacterModel.B.HIPS)
	var ankles := []
	var feet := []
	for leg in LEGS:
		var g := sk.get_bone_global_pose(leg[2])
		ankles.append(g.origin)
		feet.append(g.basis.get_rotation_quaternion())
	hips.origin += Vector3(side * idle_shift, -0.016 * dip - 0.003 * minf(absf(_shift_vel), 1.5) * w, 0)
	hips.basis = Basis.from_euler(Vector3(0, deg_to_rad(3.0 * side), deg_to_rad(idle_hip_roll_deg * side))) * hips.basis
	var lower := 0.0 # 다리가 발에 닿을 만큼 골반을 낮춘다
	for i in 2:
		var hip: Vector3 = hips * sk.get_bone_rest(LEGS[i][0]).origin
		var reach := (sk.get_bone_rest(LEGS[i][1]).origin.length() + sk.get_bone_rest(LEGS[i][2]).origin.length()) * 0.996
		var flat := Vector2(hip.x - ankles[i].x, hip.z - ankles[i].z).length()
		lower = maxf(lower, hip.y - ankles[i].y - sqrt(maxf(reach * reach - flat * flat, 0.0)))
	hips.origin.y -= lower
	sk.set_bone_pose_position(CharacterModel.B.HIPS, hips.origin)
	sk.set_bone_pose_rotation(CharacterModel.B.HIPS, hips.basis.get_rotation_quaternion())
	for i in 2:
		_solve_leg(LEGS[i], hips, ankles[i], feet[i])

	# 상체는 골반과 반대로 기울어 균형을 잡는다
	var roll := idle_hip_roll_deg * side
	var add := {
		CharacterModel.B.SPINE: Vector3(-3.0 * grip - 3.0 * dip, look[2].x * 0.12, -roll * 0.9),
		CharacterModel.B.CHEST: Vector3(-3.0 * dip + 5.0 * hitch, look[1].x * 0.26 - side * 3.0, -roll * 0.6),
		CharacterModel.B.HEAD: Vector3(look[0].y - 7.0 * grip + 4.0 * hitch, look[0].x * 0.62, roll * 0.3),
	}
	for b in add:
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion.from_euler(add[b] * (PI / 180.0)))
	model.pack_pivot.position.y += 0.016 * hitch - 0.004 * dip
	for i in 2:
		_grab_strap(i, grip, hitch)


## 무게를 옮기고 몸짓을 고르는 시계
func _idle_clock(delta: float) -> void:
	_shift_wait -= delta
	if _shift_wait <= 0.0:
		_shift_wait = randf_range(idle_shift_every.x, idle_shift_every.y)
		var from := signf(_shift_to) if absf(_shift_to) > 0.3 else (-1.0 if randf() < 0.5 else 1.0)
		_shift_to = -from * randf_range(0.7, 1.0) if randf() < 0.8 else from * 0.1 # 가끔은 두 발에 고루 싣는다
	const RATE := 3.4
	_shift_vel += ((_shift_to - _shift) * RATE * RATE - _shift_vel * 2.0 * RATE) * delta
	_shift += _shift_vel * delta
	if _gesture == "":
		_gesture_wait -= delta
		if _gesture_wait <= 0.0:
			_start_gesture("strap" if randf() < 0.35 and not _strap_last else "look")
	else:
		_gesture_time += delta
		if _gesture_time > (LOOK_TIME if _gesture == "look" else STRAP_TIME):
			_gesture = ""
			_gesture_wait = randf_range(idle_gesture_every.x, idle_gesture_every.y)


func _start_gesture(what: String) -> void:
	_gesture = what
	_gesture_time = 0.0
	_strap_last = what == "strap"
	var s := -1.0 if randf() < 0.5 else 1.0
	_gaze = [Vector2(s * randf_range(0.65, 1.0) * idle_look_deg, randf_range(-6.0, 12.0)),
		Vector2(-s * randf_range(0.45, 0.9) * idle_look_deg, randf_range(-8.0, 10.0))]


## 둘러보는 동안 t초에 보는 쪽: 한쪽을 보고 머물다가, 반대쪽을 보고, 앞으로 돌아온다
func _gaze_at(t: float) -> Vector2:
	var a: Vector2 = _gaze[0]
	var b: Vector2 = _gaze[1]
	return (a * smoothstep(0.0, 0.55, t)).lerp(b, smoothstep(1.7, 2.45, t)) * (1.0 - smoothstep(3.6, 4.3, t))


## 손으로 가슴 앞의 어깨끈을 쥔다 (k: 0 왼손, 1 오른손)
func _grab_strap(k: int, w: float, hitch: float) -> void:
	var sk := model.skeleton
	var upper: int = [CharacterModel.B.UARM_L, CharacterModel.B.UARM_R][k]
	var fore: int = [CharacterModel.B.FARM_L, CharacterModel.B.FARM_R][k]
	var hand: int = [CharacterModel.B.HAND_L, CharacterModel.B.HAND_R][k]
	if w <= 0.0:
		sk.set_bone_pose_rotation(hand, Quaternion.IDENTITY)
		return
	var s := -1.0 if k == 0 else 1.0
	var flip := Vector3(s, 1, 1)
	var v1 := sk.get_bone_rest(fore).origin
	var v2 := sk.get_bone_rest(hand).origin
	var v3 := sk.get_bone_rest(CharacterModel.B.KNUCKLE_L + k * 2).origin
	var up := Vector3.UP * 0.012 * hitch
	sk.set_bone_pose_position(upper, sk.get_bone_pose_position(upper) + up * 0.6)
	# 가슴 뼈 기준으로 푼다
	var chest: Vector3 = CharacterModel.BONES[CharacterModel.B.CHEST][2]
	var shoulder := sk.get_bone_pose_position(upper)
	var wrist := GRIP_WRIST * flip - chest + up
	var to := wrist - shoulder
	var l1 := v1.length()
	var l2 := v2.length()
	var dist := clampf(to.length(), absf(l1 - l2) + 0.005, (l1 + l2) * 0.995)
	var dir := to.normalized()
	var pole := Vector3(s * 0.55, -1.0, 0.35) # 팔꿈치는 아래, 조금 바깥
	pole = (pole - dir * pole.dot(dir)).normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var elbow := dir * along + pole * sqrt(maxf(l1 * l1 - along * along, 0.0))
	var palm := Vector3(0, 0, -s) # 손바닥이 가슴을 보게 돈 손의 +X
	var q1 := Gait.aim(elbow, Vector3.RIGHT) * Gait.aim(v1, Vector3.RIGHT).inverse()
	var q2 := Gait.aim(dir * dist - elbow, (Vector3.RIGHT + palm).normalized()) * Gait.aim(v2, Vector3.RIGHT).inverse()
	var q3 := Gait.aim(GRIP * flip - chest + up - wrist, palm) * Gait.aim(v3, Vector3.RIGHT).inverse()
	sk.set_bone_pose_rotation(upper, sk.get_bone_pose_rotation(upper).slerp(q1, w))
	sk.set_bone_pose_rotation(fore, sk.get_bone_pose_rotation(fore).slerp(q1.inverse() * q2, w))
	sk.set_bone_pose_rotation(hand, Quaternion.IDENTITY.slerp(q2.inverse() * q3, w))
	var curl := Quaternion(Vector3.BACK, deg_to_rad(62.0) * -s)
	for b in [CharacterModel.B.KNUCKLE_L + k * 2, CharacterModel.B.FINGER_L + k * 2]:
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(curl, smoothstep(0.5, 1.0, w)))


## 키프레임 자세를 예전 방식의 자세 쪽으로 w만큼 섞는다
func _blend_proc(w: float) -> void:
	var sk := model.skeleton
	var bones := BLEND_BONES
	var rot := []
	var pos := []
	for b in bones:
		rot.append(sk.get_bone_pose_rotation(b))
		pos.append(sk.get_bone_pose_position(b))
	var pack := model.pack_pivot
	var pr := pack.rotation
	var pp := pack.position
	_proc_pose(Engine.get_physics_interpolation_fraction() if is_physics_interpolated_and_enabled() else 1.0)
	for i in bones.size():
		sk.set_bone_pose_rotation(bones[i], (rot[i] as Quaternion).slerp(sk.get_bone_pose_rotation(bones[i]), w))
		sk.set_bone_pose_position(bones[i], (pos[i] as Vector3).lerp(sk.get_bone_pose_position(bones[i]), w))
	pack.rotation = pr.lerp(pack.rotation, w)
	pack.position = pp.lerp(pack.position, w)


func _reset_feet() -> void:
	for f in _feet:
		f.pos = _rest_spot(f)
		f.yaw = player.facing_yaw
		f.pitch = 0.0
		f.heel = 0.0
		f.planted = true
		f.due = false


## 몸 기준 (좌우, 앞) 위치를 월드로
func _body_point(x: float, forward: float) -> Vector3:
	return player.global_position + Basis(Vector3.UP, player.facing_yaw) * Vector3(x, 0, -forward)


func _rest_spot(f: Foot) -> Vector3:
	return _landing(_rest_point(f), f) if player.stair != 0.0 else _ground(_rest_point(f), f)


## 서 있을 때 발의 자리. 경사에서는 내리막을 볼 때는 한 발을 앞에 둔다 (오르막은 발목이 모자라 나란히)
func _rest_point(f: Foot) -> Vector3:
	var s := player.slope
	var ahead := -f.side * 0.5 * stand_stagger * clampf(-s, 0.0, 0.8)
	ahead += ANKLE_H * s / sqrt(1.0 + s * s) * (1.2 if s > 0.0 else 0.4) # 발이 기울면 발목이 아래쪽으로 밀린다. 다시 엉덩이 밑에 오게
	return _body_point(f.side * (FOOT_X + absf(s) * 0.012), ahead - ANKLE_Z)


## 서 있을 때 발끝이 향하는 쪽. 경사에서는 바깥으로 벌린다
func _rest_yaw(f: Foot) -> float:
	return player.facing_yaw - f.side * deg_to_rad(stand_open_deg) * smoothstep(0.15, 0.55, absf(player.slope))


## 몇 걸음 앞의 경사. 두 칸을 재서 둘 다 오르거나 내릴 때만 친다 (상자나 턱 하나는 무시, 계단은 경사로 본다)
func _grade_ahead(speed: float) -> float:
	var from := 0.1 + speed * 0.2
	var y := [0.0, 0.0, 0.0]
	for i in 3:
		var p := _body_point(0.0, from + i * 0.45)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.6, p + Vector3.DOWN * 2.2, player.collision_mask, [player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit or hit.normal.y < 0.7:
			return 0.0
		y[i] = hit.position.y
	var a: float = (y[1] - y[0]) / 0.45
	var b: float = (y[2] - y[1]) / 0.45
	return clampf(signf(a) * minf(absf(a), absf(b)), -0.84, 0.84) if a * b > 0.0 else 0.0


## 그 자리의 바닥 (계단·경사). 없으면 캐릭터 발밑 높이
func _ground(p: Vector3, f: Foot) -> Vector3:
	var hit := _probe(p)
	f.normal = f.normal.lerp(hit.normal if hit else Vector3.UP, 0.3).normalized()
	return hit.position if hit else Vector3(p.x, player.global_position.y, p.z)


func _probe(p: Vector3) -> Dictionary:
	p.y = player.global_position.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.7, p + Vector3.DOWN * 0.7, player.collision_mask, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit if hit and hit.normal.y > 0.7 else {}


## 발을 디딜 자리. 앞코가 다음 단에 박히면 그만큼 뒤로 물린다
func _landing(p: Vector3, f: Foot) -> Vector3:
	var fwd := _body_point(0, 1) - player.global_position
	for i in 5:
		var here := _probe(p)
		var tip := _probe(p + fwd * SOLE_TIP)
		if not here or not tip or tip.normal.y < 0.99 or tip.position.y < here.position.y + 0.06:
			break
		p -= fwd * 0.045
	for i in 2: # 내려서는 첫 단: 뒤꿈치가 윗단에 박히면 그만큼 앞으로 딛는다
		var here := _probe(p)
		var back := _probe(p - fwd * (SOLE_HEEL + 0.01))
		if not here or not back or back.normal.y < 0.99 or back.position.y < here.position.y + 0.06:
			break
		p += fwd * 0.03
	return _ground(p, f)


## 계단에서 디딜 자리. 다른 발이 있는 단에서 다음 단 (낮은 단을 달릴 때는 두 단 앞까지) 가운데 밑창이 온전히 올라가는 곳.
## 계단이 시작되기 전이나 끝난 뒤의 넓은 바닥에서는 보통 걸음만큼 간다
func _tread_ahead(f: Foot, other: Foot) -> Vector3:
	const GAP := 0.03
	const N := 42
	var fwd := _body_point(0, 1) - player.global_position
	var base := other.pos if other.planted else ((other.spot if other.on_stairs else other.land) if _progress(other) > _progress(f) else other.from) # 둘 다 떴으면 먼저 닿을 발이 기준
	var bend := Basis(Vector3.UP, clampf(_yaw_rate * (f.eta if f.swing > 0.05 else 0.25), -0.7, 0.7) * 0.5) # 돌면서 오를 때는 닿을 때까지 더 돌 만큼 미리 본다
	fwd = bend * fwd
	var line := player.global_position + bend * (_body_point(f.side * 0.05, 0.0) - player.global_position)
	line += fwd * (base - line).dot(fwd)
	var skip_one := player.stair_rise < 0.15 and _stair_run() > 0.5
	var step := _stair_step()
	var best := Vector3.ZERO
	var cost := INF
	var level := 0
	var start := -4
	var h := INF
	for i in range(-4, N + 1):
		var hit := _probe(line + fwd * (i * GAP)) if i < N else {}
		var y: float = hit.position.y if hit else INF
		if absf(y - h) < 0.02:
			continue
		if h < INF: # 한 단이 끝났다 (start ~ i)
			var wide := (i - start) * GAP
			if start > -4 and i < N and wide < 0.6:
				_tread = lerpf(_tread, wide, 0.3)
			var from := start * GAP + SOLE_HEEL
			var to := (i - 1) * GAP - SOLE_TIP + (-0.01 if y > h else 0.02) # 앞코가 다음 단에 닿지 않게. 내려가는 끝은 조금 걸쳐도 된다
			if to > from - 0.04:
				to = maxf(to, from)
				var here := absf(h - base.y) < 0.02
				var d := clampf(step if wide < 0.6 else maxf(step, 0.4), from, to)
				if wide < 0.6: # 짧은 단은 가운데로 조금씩 모은다
					d = lerpf(d, (from + to) * 0.5, 0.3)
				var c := absf(d - step)
				if here: # 넓은 바닥에 더 갈 자리가 있을 때만 같은 높이에 딛는다
					c = 0.12 if d > 0.24 else 9.0
				elif level > (2 if skip_one else 1):
					c += 1.0
				if d < 0.08:
					c += 9.0
				if c < cost:
					cost = c
					best = line + fwd * d
					best.y = h
		if h < INF and start * GAP <= 0.0 and i * GAP > 0.0:
			level = 0
		h = y
		start = i
		if i * GAP > 0.0:
			level += 1
	return best if cost < INF else _landing(line + fwd * step, f)


## 계단에서 한 걸음의 길이. 재어 둔 단의 깊이를 쓴다
func _stair_step() -> float:
	return _tread * (2.0 if player.stair_rise < 0.15 and _stair_run() > 0.5 else 1.0)


## 뗀 발이 디딜 때까지 얼마나 갔나 (박자 기준)
func _progress(f: Foot) -> float:
	return lerpf(f.from_phase, 1.0, f.swing)


# ---------------------------------------------------------------- 움직임 (물리 틱)

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	var last := _before
	_before = _now
	_now = last # 두 개를 번갈아 쓴다
	var p := player
	var speed := p.flat_speed
	var walk_t := clampf(speed / p.walk_speed, 0.0, 1.0)
	var run_t := clampf((speed - p.walk_speed) / maxf(p.run_speed - p.walk_speed, 0.01), 0.0, 1.0)
	run_t = maxf(run_t, _climb_run() * 0.8) # 오르막에서는 느려도 달리는 폼으로
	# 계단에서 한두 틱 뜨는 것은 낙하로 치지 않는다
	_fall_time = _fall_time + delta if p.state == "fall" else 0.0
	var grounded := p.state != "jump" and (p.state != "fall" or (_air == 0.0 and _fall_time < 0.1))

	var under := _probe(p.global_position)
	var tilt: float = sqrt(1.0 - minf(under.normal.y * under.normal.y, 1.0)) / under.normal.y if grounded and under else 0.0
	_tilt = lerpf(_tilt, tilt, 1.0 - exp(-12.0 * delta))
	_follow_floor(delta, speed, grounded)

	_yaw_rate = angle_difference(_prev_yaw, p.facing_yaw) / delta
	_turn = lerpf(_turn, _yaw_rate, 1.0 - exp(-10.0 * delta))
	var accel := clampf((speed - _prev_speed) / delta / p.acceleration, -1.0, 1.0) if grounded else 0.0
	_sprint = clampf((speed - p.run_speed) / maxf(p.sprint_speed - p.run_speed, 0.01), 0.0, 1.0)
	_push = lerpf(_push, accel, 1.0 - exp(-9.0 * delta))
	_accel_hold = maxf(absf(accel), _accel_hold - 4.0 * delta) # 키프레임 걸음이 넘겨줄 때 쓴다 (감속에서 가속으로 바뀌어도 끊기지 않게 잠깐 붙잡는다)

	_now.hips = _before.hips + Vector3.UP * _reach # 발을 정할 때 쓸 어림값 (지난 틱)
	_now.hips_rot = _before.hips_rot
	_update_feet(delta, speed, run_t, grounded)
	_update_hips(delta, walk_t, run_t)
	_update_upper(delta, walk_t, run_t)
	_update_pack(delta)
	_place_ankles()
	_reach_feet(delta, grounded)
	_bend_ankles(delta, walk_t, run_t, grounded)
	_place_ankles()
	_clear_hips()
	_relax_feet(delta, grounded)
	_guard_steps(delta, grounded)
	_soften(delta)


func _place_ankles() -> void:
	for i in 2:
		var pose := _foot_pose(_feet[i])
		_now.ankle[i] = pose.origin
		_now.foot_rot[i] = pose.basis.get_rotation_quaternion()


## 계단에서 발이 한 틱에 갑자기 튀면, 튄 만큼을 따로 떼어 두었다가 짧은 시간에 푼다
func _soften(delta: float) -> void:
	for i in 2:
		var f := _feet[i]
		var at: Vector3 = _now.ankle[i]
		var v := f.shown - f.shown_was # 지난 틱에 움직인 만큼
		f.ease_off *= exp(-stair_soft * delta)
		if _steer and f.shown != Vector3.ZERO and at.distance_to(f.shown) < 0.4:
			var jump := at + f.ease_off - (f.shown + v)
			var most := stair_jolt + 0.01 * player.ground_speed
			if jump.length() > most:
				f.ease_off -= jump * (1.0 - most / jump.length())
			f.ease_off = f.ease_off.limit_length(0.12)
		elif not _steer:
			f.ease_off = f.ease_off if f.ease_off.length() > 0.002 else Vector3.ZERO
		else:
			f.ease_off = Vector3.ZERO
		f.shown_was = f.shown
		f.shown = at + f.ease_off
		_now.ankle[i] = f.shown


## 든 발이 엉덩이 관절에 너무 가까우면 그 밑으로 돌아가게 한다. 계단을 달려 내려갈 때 골반이 낮아진 채로
## 뒷발이 넘어오면 다리 방향이 정해지지 않아 앞뒤로 휙 뒤집힌다
func _clear_hips() -> void:
	const NEAR := 0.22
	for i in 2:
		if _feet[i].planted or not _feet[i].on_stairs:
			continue
		var hip := _hip_joint(_feet[i])
		var to: Vector3 = _now.ankle[i] - hip
		var flat := Vector2(to.x, to.z).length_squared()
		if flat < NEAR * NEAR:
			_now.ankle[i].y = minf(_now.ankle[i].y, hip.y - sqrt(NEAR * NEAR - flat))


## 계단에서 옮기는 신발의 밑창이 단이나 꼭대기 바닥보다 낮으면 그만큼 든다.
## 디딜 단이 낮으면 발이 아직 모서리를 지나기 전에 먼저 내려가고, 발끝까지 숙여 모서리를 뚫는다
func _guard_steps(delta: float, grounded: bool) -> void:
	for i in 2:
		var f := _feet[i]
		var sunk := 0.0
		if grounded and not f.planted and (player.stair != 0.0 or (_steer and f.on_stairs)):
			for z: float in [-SOLE_TIP, -0.12, -0.06, 0.0, SOLE_HEEL]:
				var sole: Vector3 = _now.ankle[i] + (_now.foot_rot[i] as Quaternion) * Vector3(0, -ANKLE_H, z)
				var under := _probe(sole)
				if under:
					sunk = maxf(sunk, under.position.y + 0.005 - sole.y)
		if _steer: # 툭 밀려 오르지 않게 서서히
			f.guard_v = clampf((minf(sunk, 0.2) - f.guard) * 22.0, f.guard_v - 60.0 * delta, f.guard_v + 60.0 * delta)
			f.guard = maxf(f.guard + f.guard_v * delta, 0.0)
		else:
			f.guard_v = 0.0
			f.guard = move_toward(f.guard, minf(sunk, 0.2), delta * (3.5 if sunk > f.guard else 1.5))
		if f.guard > 0.0:
			_now.ankle[i] += Vector3.UP * f.guard


## 든 발은 힘이 빠져 정강이를 따라간다. 발목이 한계보다 꺾이지 않게 발목을 축으로 돌린다 (다리는 그대로)
func _relax_feet(delta: float, grounded: bool) -> void:
	var steep := maxf(smoothstep(0.08, 0.3, absf(player.slope)), 1.0 if player.stair != 0.0 else 0.0)
	for i in 2:
		var f := _feet[i]
		var free := 0.0 if f.planted or not grounded else smoothstep(1.0, 0.75, f.swing)
		var to := (_hip_joint(f) - _now.ankle[i] as Vector3)
		var limit := deg_to_rad(lerpf(swing_ankle_deg, lerpf(swing_ankle_steep_deg, swing_ankle_deg, smoothstep(0.45, 0.8, f.swing)), steep))
		var droop := maxf(_ankle_bend(f, _hip_joint(f)) - limit, 0.0) * free
		f.droop = lerpf(f.droop, droop, 1.0 - exp(-25.0 * delta))
		var rot: Quaternion = _now.foot_rot[i]
		var local := rot.inverse() * to
		var lean := atan2(local.x, Vector2(local.y, local.z).length())
		var side_limit := deg_to_rad(swing_ankle_side_deg)
		f.side_in = lerpf(f.side_in, (lean - clampf(lean, -side_limit, side_limit)) * free, 1.0 - exp(-25.0 * delta))
		if f.droop < 0.001 and absf(f.side_in) < 0.001:
			continue
		rot = rot * Quaternion(Vector3.BACK, -f.side_in) * Quaternion(Vector3.RIGHT, -f.droop)
		_now.foot_rot[i] = rot
		# 처진 발끝이 바닥이나 단에 박히면 그만큼 발을 든다
		var toe: Vector3 = _now.ankle[i] + rot * Vector3(0, -ANKLE_H, -SOLE_TIP)
		var under := _probe(toe)
		var up := clampf(under.position.y + 0.01 - toe.y, 0.0, 0.12) * smoothstep(0.0, 0.2, f.droop) if under else 0.0
		f.toe_up = lerpf(f.toe_up, up, 1.0 - exp(-25.0 * delta)) if _steer and f.on_stairs else up
		_now.ankle[i] += Vector3.UP * f.toe_up


## 정강이가 발등 쪽으로 한계보다 더 접히면 앞코로 서며 뒤꿈치를 든다
func _bend_ankles(delta: float, walk_t: float, run_t: float, grounded: bool) -> void:
	# 평지와 계단에서는 원래 걸음대로 두고, 경사가 질수록 한계를 건다
	var limit := deg_to_rad(lerpf(90.0, ankle_limit_deg + 6.0 * run_t, smoothstep(0.08, 0.3, absf(player.slope))))
	for f in _feet:
		var want := 0.0
		if grounded:
			var now := f.heel
			var hip := _hip_joint(f)
			f.heel = 0.0
			var soft := maxf(_ankle_bend(f, hip) - limit, 0.0)
			for k in 24:
				f.heel = want
				var over := _ankle_bend(f, hip) - limit
				if over <= 0.0 or f.pitch + want > deg_to_rad(65.0) or hip.distance_to(_foot_pose(f).origin) < 0.15: # 엉덩이에 붙도록 들지는 않는다
					break
				want += minf(over, deg_to_rad(4.0))
			want = lerpf(minf(soft, deg_to_rad(40.0)), want, walk_t) # 서 있을 때는 넘은 만큼만 든다 (떨지 않게)
			f.heel = now
		var before := f.heel
		f.heel = lerpf(f.heel, want, 1.0 - exp(-30.0 * delta))
		if f.planted: # 발목이 풀려도 밀고 나갈 각도가 남았으면 이어받는다. 뒤꿈치가 내려갔다 다시 들리지 않게
			f.pitch = maxf(f.pitch, minf(f.pitch + before - f.heel, f.push))


## 정강이가 발바닥에 수직인 데서 발등 쪽으로 기운 각도
func _ankle_bend(f: Foot, hip: Vector3) -> float:
	var foot := _foot_pose(f)
	var sk := model.skeleton
	var leg: Array = LEGS[0 if f.side < 0.0 else 1]
	var l1 := sk.get_bone_rest(leg[1]).origin.length()
	var l2 := sk.get_bone_rest(leg[2]).origin.length()
	var up := hip - foot.origin
	var dist := clampf(up.length(), 0.12, (l1 + l2) * 0.998)
	var knee := acos(clampf((l2 * l2 + dist * dist - l1 * l1) / (2.0 * l2 * dist), -1.0, 1.0)) # 엉덩이-발목 선에서 정강이가 앞으로 나온 각도
	var local := foot.basis.inverse() * up
	return atan2(-local.z, local.y) + knee


## 경사에서 충돌 원기둥은 모서리로 걸쳐 떠 있고, 경사가 시작되고 끝나는 곳에서 갑자기 오르내린다.
## 골반은 원기둥 대신 발밑 바닥 높이를 매끈하게 따라간다. 늦는 만큼은 앞쪽 바닥을 미리 본다
func _follow_floor(delta: float, speed: float, grounded: bool) -> void:
	var stairs := player.stair != 0.0 and grounded
	var k := 1.0 - exp(-(floor_rate * 0.5 if stairs else floor_rate) * delta)
	var lead := speed * delta * (1.0 - k) / k
	var floor_y := NAN
	if stairs: # 계단은 단들을 잇는 비탈을 따라간다
		floor_y = player.stair_floor + player.stair * lead
	elif grounded:
		floor_y = _floor_ahead(lead)
	var body_y: float = player.global_position.y + player.get_node("Visual").position.y # player.gd가 이미 매끈하게 한 만큼은 뺀다
	if is_nan(floor_y):
		_float = lerpf(_float, 0.0, k)
	else:
		_float = clampf(body_y - lerpf(_floor_y, floor_y, k), -0.35 if stairs else -0.05, 0.35)
	_floor_y = body_y - _float


## lead만큼 앞의 바닥 높이. 둘레가 모두 평평하면 NAN (계단에서 몸이 오르내리는 것은 player.gd가 맡는다)
func _floor_ahead(lead: float) -> float:
	var sloped := false
	for z in [-0.2, 0.0, 0.2 + lead]:
		var hit := _probe(_body_point(0.0, z))
		if not hit:
			return NAN
		sloped = sloped or hit.normal.y < 0.999
	var ahead := _probe(_body_point(0.0, lead))
	return ahead.position.y if sloped and ahead else NAN


## 왼발 박자 (0~1). 0에서 왼발이 땅에 닿고, _duty까지 디딘다. 오른발은 반 박자 뒤
func _phase(f: Foot) -> float:
	return fposmod(player.stride_phase / TAU + (0.0 if f.side < 0.0 else 0.5), 1.0)


## 디딘 발이 몸 앞에서 뒤까지 지나가는 거리. 오를 때는 뒤로, 내려갈 때는 앞으로 다리가 닿지 않아 짧아진다
func _travel() -> float:
	var short := lerpf(0.5, uphill_travel_cut, _climb_run()) if player.slope > 0.0 else lerpf(0.5, 0.75, smoothstep(player.walk_speed, player.run_speed * 0.8, player.ground_speed))
	return ground_travel * lerpf(1.0, 0.77, smoothstep(player.walk_speed, player.run_speed, player.ground_speed)) * (1.0 - minf(absf(player.slope), 0.8) * short)


## 오르막을 달리는 정도 (0 = 걷기, 1 = 달리기)
func _climb_run() -> float:
	return player.climb_run() * smoothstep(0.05, 0.3, player.slope)


## 오르막에서 골반을 높이는 거리
func _climb_rise() -> float:
	return clampf(player.slope, 0.0, 0.8) * lerpf(uphill_rise, uphill_run_rise, _climb_run())


## 경사에서 몸을 낮추는 거리: 원기둥이 떠 있는 만큼 + 오르내릴 때 다리를 펴서 높이는 만큼
func _slope_drop() -> float:
	var go := clampf(player.flat_speed / player.walk_speed, 0.0, 1.0)
	if player.stair < 0.0: # 계단은 앞다리를 펴서 발끝부터 딛는다. 몸을 낮추면 뒷다리가 접힐 자리가 없다
		return _float - maxf(-player.slope, 0.0) * stair_down_rise * go
	return _float - maxf(-player.slope, 0.0) * downhill_rise * go


## 한 바퀴(두 걸음) 중 한 발이 땅에 붙어 있는 비율. 빨라지면 줄어들어 두 발이 다 뜨는 순간이 생긴다
func _duty() -> float:
	if player.stair != 0.0:
		return lerpf(lerpf(stair_walk_duty, 0.52, smoothstep(0.15, 0.3, player.stair_rise)), stair_run_duty, _stair_run())
	return clampf(_travel() / (2.0 * player.step_length()), 0.2, 0.6)


func _update_feet(delta: float, speed: float, run_t: float, grounded: bool) -> void:
	if not grounded:
		_moving = false
		_steer = false
		_steer_t = 0.0
		_air_feet(delta)
		return
	if _air > 0.0: # 막 착지했다: 발을 그 자리에 디딘다
		_air = 0.0
		# 떨어지던 빠르기 그대로 무릎이 굽기 시작한다 (감쇠 스프링이 이 깊이에서 되돌아오는 첫 속도)
		var light := lerpf(1.0, 0.6, clampf(speed / player.run_speed, 0.0, 1.0)) # 달리며 내릴 때는 흘려보낸다
		_land_vel = maxf(_land_vel, minf(player.last_impact_speed * land_crouch, land_crouch_max) * light * land_recover * 2.718)
		for f in _feet:
			f.due = false
			if speed > player.walk_speed * 0.6 and f.side != _air_lead: # 나아가며 내리면 뒷발은 딛지 않고 바로 다음 걸음으로
				_lift_foot(f, speed)
				continue
			f.pos = _ground(f.pos, f)
			f.planted = true
	_land_vel += (-_land * land_recover * land_recover - 2.0 * land_recover * _land_vel) * delta
	_land += _land_vel * delta
	for f in _feet:
		if f.pos.distance_to(player.global_position) > 0.9: # 순간이동
			_reset_feet()
	var was := _moving
	_moving = speed > (0.12 if _moving else 0.25) or absf(_yaw_rate) > 2.0
	if _moving and not was:
		_start_walking()

	var duty := _duty()
	for f in _feet:
		f.last = f.was
		f.was = f.pos
	_read_steer(delta)
	_stair_duty = lerpf(_stair_duty, duty, 1.0 - exp(-10.0 * delta)) if _steer else duty # 돌면서 비탈이 달라져도 박자가 툭 바뀌지 않게
	if _steer:
		_steer_feet(delta, speed, run_t, _stair_duty)
		return
	if player.stair != 0.0 and _moving:
		_stair_feet(delta, speed, run_t, duty)
		return
	for i in 2:
		var f := _feet[i]
		var other := _feet[1 - i]
		var ph := _phase(f)
		if _moving and f.planted and f.phase < duty and ph >= duty and ph - f.phase < 0.5:
			f.due = true
		f.phase = ph
		if f.planted:
			f.trod += speed * delta
			_hold_foot(f, delta, run_t)
			if _moving:
				# 박자가 됐거나 너무 뒤로 처지면 뗀다. 걸을 때는 다른 발이 닿기를 기다린다
				var late := _stretched(f, 0.0 if duty > 0.45 else lerpf(-0.015, 0.04, _sprint)) # 빠르면 한 틱에 많이 나아가니 미리 뗀다
				late = late or (f.short and duty < 0.45) or _twist(f) > deg_to_rad(foot_twist_deg * 0.8) or (duty > 0.45 and _crossed(f))
				if duty > 0.45 and (_behind(f) > 0.485 or _stretched(f, 0.0)) and other.swing > 0.5: # 더는 못 버틴다. 끌지 않고 뗀다
					_lift_foot(f, speed)
				elif (f.due or late) and (other.planted or other.swing > ((0.0 if late else 0.35) if duty < 0.45 else 0.8)):
					_lift_foot(f, speed)
					if late and not f.due:
						_sync_phase(f)
			elif other.planted and _off_rest(f) >= _off_rest(other) and (f.push > deg_to_rad(25.0) or _off_rest(f) > lerpf(stand_slack, 0.012, smoothstep(0.1, 0.4, absf(player.slope))) or absf(angle_difference(f.yaw, _rest_yaw(f))) > 0.5):
				_lift_foot(f, speed) # 멈춰 서면 벌어진 발을 한 발씩 모은다
		if not f.planted:
			if f.on_stairs:
				_stair_swing(f, other, delta, speed)
			else:
				_swing_foot(f, delta, speed, run_t, duty)


## 계단을 걸으며 확 트는 중인지 본다. 넘겨주고 받을 때 든 발은 있던 자리에서 이어 간다
func _read_steer(delta: float) -> void:
	_steer_block = maxf(_steer_block - delta, 0.0)
	if player.running or absf(player.turn_ahead) > 2.0: # 달릴 때와 아예 뒤로 돌 때는 맡지 않는다. 뒤로 돌며 디디면 신발이 윗단에 박힌다
		_steer_block = 0.7
	var can := stair_turn and _moving and _steer_block == 0.0
	if can and player.stair != 0.0 and absf(_yaw_rate) > steer_on:
		_steer_t = steer_hold
	else:
		_steer_t = maxf(_steer_t - delta, 0.0)
	var on := can and (_steer_t > 0.0 or (_steer and not (_feet[0].planted and _feet[1].planted) and player.stair != 0.0)) # 든 발은 내려놓고 돌려준다
	if on == _steer:
		return
	_steer = on
	for f in _feet:
		if f.planted:
			continue
		if not on and player.stair == 0.0: # 평지 걸음에 돌려줄 때는 지금 자리에서 새로 옮긴다
			_lift_foot(f, player.flat_speed)
		f.on_stairs = false


## 계단 걸음. 발은 늘 몸을 기준으로 움직인다: 박자마다 몸 앞뒤 어디쯤 있어야 하는지가 정해져 있고(_stride_at),
## 거기서 벗어난 거리(f.off)만 서서히 푼다. 그래서 도중에 확 돌아도 든 발이 몸과 함께 돌고, 자리를 다시 고르느라 튀지 않는다.
## 단에는 신발이 박히거나 빠지지 않을 만큼만 앞뒤로 비켜 딛는다(_fit_tread)
func _steer_feet(delta: float, speed: float, run_t: float, duty: float) -> void:
	for i in 2: # 평지 걸음으로 옮기던 발을 이어받는다
		var f := _feet[i]
		if not f.planted and not f.on_stairs:
			f.on_stairs = true
			f.from = Vector3(f.pos.x, f.from.y, f.pos.z)
			f.off = _flat(f.pos - _stride_at(f, f.swing, duty))
			f.vy = (f.was.y - f.last.y) / delta
			f.off_v = Vector3.ZERO
			f.nudge = 0.0
			f.spot = Vector3.ZERO
			f.tilt = f.pitch - _stair_pitch(f, f.swing, deg_to_rad(30.0), 0.0)
			if _feet[1 - i].planted or f.swing >= _feet[1 - i].swing:
				_sync_phase(f)
	for i in 2:
		var f := _feet[i]
		var other := _feet[1 - i]
		var ph := _phase(f)
		f.phase = ph
		if f.planted:
			f.trod += speed * delta
			_hold_foot(f, delta, run_t)
			_drag_foot(f, ph, duty, delta)
			var free := other.planted or (duty < 0.5 and other.swing > 0.35) or other.swing > 0.85
			var early := false
			if free and other.planted: # 몸이 돌아 멀어진 발은 박자를 당겨 먼저 뗀다. 더 어긋난 발부터
				var gap := f.off.length()
				early = gap > stair_loose and gap > other.off.length() and absf(_yaw_rate) > 0.8
			if other.planted and not early: # 몸이 내려와 엉덩이에 붙은 발은 무릎이 다 접히기 전에 뗀다
				early = _cramp(f) < 0.24 and _cramp(f) < _cramp(other) and (ph > duty * 0.5 or absf(_yaw_rate) > 0.8)
			if other.planted or other.swing > 0.7: # 뒤에 남은 발에 끌려 주저앉지 않게, 다리가 닿는 데까지만 버틴다
				early = early or (_left_behind(f) > stair_back and _stair_run() < 0.5 and absf(player.slope) < 0.25)
			if early or (free and ph >= duty and ph < 0.92):
				_lift_foot(f, speed)
				f.on_stairs = true
				f.off = _flat(f.pos - _stride_at(f, 0.0, duty))
				f.vy = 0.0
				if early:
					_sync_phase(f)
		if not f.planted:
			_steer_swing(f, delta, speed, duty)


## 디딘 발은 땅에 붙어 있다. 몸이 확 돌아 제자리에서 너무 멀어졌을 때만 부드럽게 끌려온다
func _drag_foot(f: Foot, ph: float, duty: float, delta: float) -> void:
	var stride := 2.0 * player.step_length()
	var was := f.off
	var ahead := duty * stride * _stair_front() - (ph if ph < 0.92 else ph - 1.0) * stride
	f.off = _flat(f.pos - _body_point(f.side * STAIR_LANE, ahead))
	var far := f.off.length()
	if far > stair_drag:
		var pull := f.off * (1.0 - stair_drag / far) * (1.0 - exp(-14.0 * delta))
		f.pos -= pull
		f.off -= pull
	f.off_v = ((f.off - was) / delta).limit_length(1.5)
	var under := _probe(f.pos)
	if under and absf(under.position.y - f.pos.y) < 0.35:
		f.pos.y = lerpf(f.pos.y, under.position.y, 1.0 - exp(-25.0 * delta))


## 한 걸음의 s(0~1)에서 든 발이 있어야 할 자리 (몸 기준. 높이는 뺀다). 뗄 때와 디딜 때 땅에 대해 멈춰 있게 이어진다
func _stride_at(f: Foot, s: float, duty: float) -> Vector3:
	var stride := 2.0 * player.step_length()
	var front := duty * stride * _stair_front()
	var wait := stair_lift_first * smoothstep(0.1, 0.5, player.slope) # 오를 때는 먼저 들고 나서 내민다
	return _body_point(f.side * STAIR_LANE, front - duty * stride + stride * smoothstep(wait, 1.0, s) - (1.0 - duty) * stride * s)


## 디딘 발이 몸 뒤로 얼마나 남았나
func _left_behind(f: Foot) -> float:
	var to := f.pos - player.global_position
	var drop := maxf(-to.y - 0.05, 0.0) # 몸보다 낮은 단에 있으면 더 일찍
	return to.dot(Basis(Vector3.UP, player.facing_yaw).z) + drop * 0.5 * smoothstep(0.3, 0.1, player.slope) # 오를 때는 뒷발이 낮은 것이 당연하다


## 발목에서 엉덩이까지의 거리
func _cramp(f: Foot) -> float:
	return _hip_joint(f).distance_to(_foot_pose(f).origin)


## 한 걸음 가운데 몸 앞에서 딛는 비율. 오를 때는 앞에, 내려갈 때는 몸 가까이 딛는다
func _stair_front() -> float:
	return lerpf(stair_front_down, stair_front_up, smoothstep(-0.25, 0.25, player.slope))


## 계단에서 뗀 발을 옮긴다
func _steer_swing(f: Foot, delta: float, speed: float, duty: float) -> void:
	var run := _stair_run()
	var stride := 2.0 * player.step_length()
	var left := (1.0 - f.phase) * stride / maxf(speed, 0.3) if f.phase > duty * 0.8 else 0.0 # 박자대로면 닿을 때까지 남은 시간
	var rate := clampf((1.0 - f.swing) / maxf(left, 0.01), 1.0 / 0.55, lerpf(5.0, 6.5, run))
	var other := _feet[0] if f.side > 0.0 else _feet[1]
	if other.planted and run < 0.5 and absf(player.slope) < 0.25: # 옆으로 빠지며 빨라지면, 받치는 발이 너무 뒤처지기 전에 서둘러 내려놓는다
		var time := maxf(stair_back - _left_behind(other), 0.02) / maxf(speed, 0.3)
		var hurry := clampf((1.0 - f.swing) / time, rate, maxf(rate, 6.0))
		player.stride_phase += (hurry - rate) * delta * (1.0 - duty) * TAU
		rate = hurry
	f.eta = (1.0 - f.swing) / rate
	f.swing = minf(f.swing + rate * delta, 1.0)
	var s := f.swing
	# 어긋난 거리를 푼다. 서서히 빨라졌다 서서히 멈춘다
	var w := lerpf(12.0, 20.0, run) * (0.7 + 1.3 * s) + 14.0 * smoothstep(0.6, 1.0, s)
	var j := (f.off_v + f.off * w) * delta
	f.off = (f.off + j) * exp(-w * delta)
	f.off_v = (f.off_v - j * w) * exp(-w * delta)

	# 디딜 자리: 그때까지 몸이 나아가고 도는 만큼 미리 본다
	var bend := Basis(Vector3.UP, clampf(_yaw_rate * f.eta, -0.8, 0.8) * 0.5)
	var fwd := bend * (_body_point(0, 1) - player.global_position)
	var land := player.global_position + bend * (_stride_at(f, 1.0, duty) - player.global_position) + fwd * speed * f.eta
	var want := (f.spot - land).dot(fwd) if f.spot != Vector3.ZERO else 0.0
	if s < 0.75 or absf(_yaw_rate) > 1.0: # 그 뒤로는 고른 자리에 그대로 딛는다
		want = _fit_tread(land, fwd, want, other.pos.y if other.planted else other.land.y)
	f.spot = land + fwd * want
	f.nudge = want if s < 0.12 else lerpf(f.nudge, want, 1.0 - exp(-(16.0 + 60.0 * smoothstep(0.6, 0.95, s)) * delta))
	land = f.spot
	# 멀리(가까이) 비켜 디뎌야 하면 그만큼 박자를 늦춘다(당긴다). 몇 걸음 안에 걸음이 단에 맞아 다리를 무리하게 뻗지 않는다
	if s < 0.85 and absf(_yaw_rate) < 1.0:
		player.stride_phase -= clampf(want / stride, -0.3, 0.3) * TAU * (1.0 - exp(-stair_match * delta))
	var hit := _probe(land)
	land.y = hit.position.y if hit else player.global_position.y
	f.land = land
	f.normal = f.normal.lerp(Vector3.UP, 0.3).normalized()
	f.up = land.y > f.from.y - 0.02

	var here := _body_point(0, 1) - player.global_position
	var at := _stride_at(f, s, duty) + f.off + here * f.nudge * smoothstep(0.0, 0.9, s)
	# 발끝: 밀고 난 뒤꿈치가 들렸다가, 오를 때는 발끝을 살짝 들고, 내려갈 때는 발끝부터 닿는다
	var high := smoothstep(0.1, 0.3, player.stair_rise)
	var step_y := smoothstep(0.02, 0.08, f.from.y - land.y)
	var kick := lerpf(maxf(deg_to_rad(lerpf(30.0, 50.0, run)), f.from_pitch), deg_to_rad(lerpf(16.0, 30.0, run)), step_y)
	var touch := lerpf(deg_to_rad(-5.0), deg_to_rad(stair_toe_deg) * lerpf(0.55, 1.0, high), step_y)
	f.tilt *= exp(-14.0 * delta)
	f.pitch = _stair_pitch(f, s, kick, touch) + f.tilt
	f.yaw = lerp_angle(f.from_yaw, player.facing_yaw + clampf(_yaw_rate * f.eta, -0.5, 0.5), smoothstep(0.0, 0.85, s))

	# 높이: 지금부터 디딜 때까지의 길을 훑어 모서리를 넘을 만큼만 든다
	var arch := lerpf(0.02, 0.045, run)
	f.pos = Vector3(at.x, 0.0, at.z)
	var pitch := f.pitch
	for k in 7:
		var t := lerpf(s, 0.96, k / 6.0)
		var u := smoothstep(0.0, 1.0, k / 6.0)
		f.pos = Vector3(lerpf(at.x, land.x, u), _stair_height(f, t), lerpf(at.z, land.z, u))
		f.pitch = _stair_pitch(f, t, kick, touch)
		var foot := _foot_pose(f)
		for z: float in [-SOLE_TIP, -0.08, SOLE_HEEL]:
			var sole := foot * Vector3(0, -ANKLE_H, z)
			var under := _probe(sole)
			if under and under.position.y < maxf(land.y, f.from.y) + 0.03:
				arch = maxf(arch, (under.position.y + stair_clear - sole.y) / maxf(sin(PI * pow(t, 0.85)), 0.35))
	f.pitch = pitch
	f.arch = lerpf(f.arch, minf(arch, 0.16), 1.0 - exp(-20.0 * delta))
	var y := _stair_height(f, s) + f.arch * sin(PI * pow(s, 0.85))
	# 발은 무게가 있다. 오르내리는 빠르기가 한 번에 바뀌지 않는다
	# 엉덩이에 너무 붙으면 다리 방향이 정해지지 않아 무릎이 휙 뒤집힌다
	var hip := _hip_joint(f)
	var gap := Vector2(hip.x - at.x, hip.z - at.z).length()
	y = minf(y, hip.y - ANKLE_H - sin(maxf(f.pitch, 0.0)) * SOLE_TIP - sqrt(maxf(0.2 * 0.2 - gap * gap, 0.0025)))
	var vy := clampf((y - f.was.y) / delta, f.vy - stair_lift_accel * delta, f.vy + stair_lift_accel * delta)
	f.vy = vy
	at.y = f.was.y + vy * delta
	f.pos = at
	if s >= 1.0:
		f.planted = true
		f.on_stairs = false


## 뗀 높이에서 디딜 높이까지. 오를 때는 단보다 조금 높이 들었다가 위에서 내려놓는다
func _stair_height(f: Foot, s: float) -> float:
	var rise := f.land.y - f.from.y
	if rise > 0.0:
		return f.from.y + rise * smoothstep(0.0, 0.62, s) + minf(rise * 0.3, stair_place) * sin(PI * clampf((s - 0.35) / 0.65, 0.0, 1.0))
	return f.from.y + rise * smoothstep(lerpf(0.1, 0.22, smoothstep(0.1, 0.2, -rise)), 1.0, s)


## 디딜 자리를 앞뒤로 얼마나 비켜야 신발이 단에 제대로 얹히나. 이미 괜찮으면 0
func _fit_tread(land: Vector3, fwd: Vector3, now: float, base: float) -> float:
	const GAP := 0.03
	const N := 11
	var y := PackedFloat32Array()
	for i in range(-N - 2, N + 7):
		var hit := _probe(land + fwd * (i * GAP))
		y.append(hit.position.y if hit else -INF)
	var best := now
	var cost := INF
	var most := player.stair_rise * (2.5 if player.stair_rise < 0.15 and _stair_run() > 0.5 else 1.5) # 한 번에 오르내릴 높이
	for i in range(-N, N + 1):
		var k := i + N + 2
		var h := y[k]
		if h == -INF:
			continue
		var c := absf(i * GAP) + 0.5 * absf(i * GAP - now)
		c += 0.6 if absf(h - base) > most else 0.0
		for j in range(1, 7): # 앞코가 윗단에 박히지 않게
			c += 0.5 if y[k + j] > h + 0.03 else 0.0
		c += 0.5 if y[k - 2] > h + 0.03 else 0.0 # 뒤꿈치가 윗단에 박히지 않게
		for j in range(1, 4): # 발볼까지는 단 위에
			c += 0.3 if y[k + j] < h - 0.03 else 0.0
		if c < cost:
			cost = c
			best = i * GAP
	return best


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## 계단에서 디딘 다리를 펼 수 있는 길이 비율. 무릎을 조금 굽혀 받친다
func _stair_leg() -> float:
	return cos(deg_to_rad(stair_knee_deg) * 0.5 * smoothstep(0.3, 0.2, player.stair_rise) * (1.0 - _stair_run())) if player.stair != 0.0 and _moving else 1.0


## 낮은 계단(0.1~0.2m)을 걸어 내려가는 정도 (0~1). 발을 낮게 가져가고 골반을 고르게 낮춘다
func _stair_low() -> float:
	return (1.0 - _stair_run()) * smoothstep(0.3, 0.2, player.stair_rise) if player.stair < 0.0 else 0.0


## 계단을 달리는 정도 (0 = 걷기, 1 = 달리기)
func _stair_run() -> float:
	return smoothstep(player.walk_speed * 0.95, player.walk_speed * 1.3, player.ground_speed)


## 계단 걸음. 박자는 몸이 나아간 거리로만 정한다: 앞발이 닿고 정해진 만큼 나아가면 뒷발을 떼고,
## 뗀 발은 몸이 디딜 단 앞에 왔을 때 꼭 닿는다
func _stair_feet(delta: float, speed: float, run_t: float, duty: float) -> void:
	var step := _stair_step()
	var first := 0 if _feet[1].planted or (not _feet[0].planted and _progress(_feet[0]) >= _progress(_feet[1])) else 1 # 먼저 닿을 발부터 자리를 고른다
	for i: int in [first, 1 - first]:
		var f := _feet[i]
		var other := _feet[1 - i]
		f.phase = _phase(f)
		if f.planted:
			f.trod += speed * delta
			_hold_foot(f, delta, run_t)
			var go := false
			if not other.planted or f.trod > other.trod or (f.trod == other.trod and i == first): # 먼저 디딘 발부터 뗀다
				if duty >= 0.5:
					go = other.planted and other.trod >= (duty * 2.0 - 1.0) * step
				else:
					go = f.trod >= duty * 2.0 * step and (other.planted or other.swing > 0.35)
				go = go or (absf(_yaw_rate) > 1.0 and _stretched(f, 0.02) and (other.planted or other.swing > 0.8)) # 몸이 옆으로 틀어 다리가 모자라면 끌려가기 전에 뗀다
				go = go or (_behind(f) > 0.45 and (other.planted or other.swing > 0.7))
			if go:
				_lift_foot(f, speed)
		if not f.planted:
			if not f.on_stairs and f.swing > 0.6 and absf(f.land.y - f.from.y) < 0.05: # 거의 다 내려온 발은 그대로 딛는다
				_swing_foot(f, delta, speed, run_t, duty)
				continue
			if not f.on_stairs: # 평지 걸음으로 떼어 옮기던 발: 있던 자리에서 이어 간다
				var beat := clampf(f.phase, duty, 0.9)
				var glide := (f.was - f.last) / delta
				var aim := f.land
				var leads := not other.planted and i == first
				_lift_foot(f, speed)
				if leads: # 다른 발도 떠 있으면 가던 자리에 그대로 딛는다. 새로 고르면 뒤로 되돌아가 두 발이 함께 떨어진다
					f.spot = aim
					f.spot_yaw = player.facing_yaw
					f.want_arch = -1.0
				f.from_phase = beat
				f.glide = glide
			_stair_swing(f, other, delta, speed)
	# 골반과 상체의 박자를 발에 맞춘다
	var lead := _feet[0]
	for f in _feet:
		if f.planted != lead.planted:
			lead = f if not f.planted else lead
		elif (_progress(f) > _progress(lead)) if not f.planted else (f.trod < lead.trod):
			lead = f
	var ph := _progress(lead) if not lead.planted else minf(lead.trod / (2.0 * step), duty)
	var off := angle_difference(_phase(lead) * TAU, ph * TAU)
	player.stride_phase += off * (1.0 - exp(-20.0 * delta))


## 계단에서 뗀 발을 옮긴다
func _stair_swing(f: Foot, other: Foot, delta: float, speed: float) -> void:
	var run := _stair_run()
	var fwd := _body_point(0, 1) - player.global_position
	var high := smoothstep(0.1, 0.3, player.stair_rise)
	var before := _stair_arc(f, f.swing, f.up)
	var veered := _moving and f.swing < 0.9 and absf(angle_difference(f.spot_yaw, player.facing_yaw)) > 0.4 # 몸이 크게 돌았으면 다시 고른다. 옆을 볼 때 고른 자리에 딛으면 앞코가 윗단에 박힌다
	if f.spot == Vector3.ZERO or veered or (f.swing < 0.5 and _moving and other.planted): # 멈춰도 나가던 발은 가던 자리에 딛는다
		var spot := _tread_ahead(f, other) if _moving else _rest_spot(f) # 멈춰 서면 몸 밑으로 모은다
		if _moving and player.stop_left < INF: # 멈추는 중이면 몸이 설 자리에 딛는다. 이미 그보다 나간 발은 가던 자리에 그대로
			var stop := _landing(_rest_point(f) + fwd * player.stop_left, f)
			if (spot - stop).dot(fwd) > 0.0:
				spot = stop if f.spot == Vector3.ZERO or veered or (stop - f.pos).dot(fwd) > 0.0 else f.spot
		f.spot_yaw = player.facing_yaw
		if f.spot == Vector3.ZERO or spot.distance_to(f.spot) > 0.04: # 고른 자리를 자꾸 바꾸지 않는다
			f.spot = spot
			f.want_arch = -1.0
	f.land = f.spot
	var up := f.land.y > f.from.y + 0.02 or (player.stair > 0.0 and f.land.y > f.from.y - 0.02)
	var reach := stair_up_reach if up else lerpf(stair_down_reach, stair_down_reach_high, high)
	reach = lerpf(reach, stair_run_reach if _stair_step() > 0.5 else reach * 0.8, run)
	var left := (f.land - player.global_position).dot(fwd) - reach # 닿을 때까지 몸이 더 나아갈 거리
	var rate := (1.0 - f.swing) * speed / maxf(left, 0.01)
	rate = clampf(rate, 1.0 / 0.6 if _moving else 4.0, 7.5)
	f.eta = (1.0 - f.swing) / rate
	var s := minf(f.swing + rate * delta, 1.0)

	# 발 각도: 밀고 난 뒤꿈치가 들렸다가, 오를 때는 발바닥 전체로, 내려갈 때는 앞꿈치부터 닿는다
	var kick := maxf(deg_to_rad(lerpf(30.0, 55.0, run)), f.from_pitch)
	if not up: # 높은 단을 내려가는 뒷발은 발바닥을 펴고 모서리를 넘는다. 발끝이 처지면 발목이 엉덩이에 붙어 무릎이 확 꺾인다
		kick = lerpf(kick, deg_to_rad(5.0), maxf(smoothstep(0.2, 0.3, player.stair_rise), stair_down_low * f.low * 0.7) * (1.0 - run))
	var touch := 0.0 if up else deg_to_rad(stair_toe_deg) * lerpf(0.55, 1.0, high)
	f.yaw = lerp_angle(f.from_yaw, player.facing_yaw, smoothstep(0.0, 0.85, s))
	f.normal = f.normal.lerp(Vector3.UP, 0.3).normalized()

	if f.want_arch < 0.0:
		_plan_swing(f, up, kick, touch, lerpf(0.015, 0.04, run))
	f.arch = f.want_arch
	f.wait = f.want_wait
	f.up = up
	f.skip += before - _stair_arc(f, f.swing, up) # 가던 길이 바뀌었으면 지금 자리에서 부드럽게 이어 간다
	f.swing = s
	f.pitch = _stair_pitch(f, s, kick, touch)
	f.pos = _stair_arc(f, s, up)
	f.skip = (f.skip + f.glide * delta) * exp(-11.0 * delta)
	f.glide *= exp(-20.0 * delta)
	f.pos += f.skip * smoothstep(1.0, 0.7, s)
	# 몸이 돌아도 든 발은 제 쪽으로 지나간다
	var right := Basis(Vector3.UP, player.facing_yaw).x
	var out := (f.pos - player.global_position).dot(right) * f.side
	f.pos += right * f.side * maxf(0.035 - out, 0.0) * smoothstep(0.0, 0.4, s) * smoothstep(1.0, 0.7, s)
	# 다리가 닿지 않으면 엉덩이 쪽으로 당긴다. 뗀 순간에 한 번에 끌려오지 않게 조금씩
	var leg := _foot_pose(f).origin - _hip_joint(f)
	var over := leg.length() - LEG_LEN
	if over > 0.0:
		f.pos -= leg.normalized() * over * smoothstep(1.0, 0.8, s) * smoothstep(0.0, 0.3, s)
	if s >= 1.0:
		f.planted = true
		f.on_stairs = false


## 지나갈 길을 미리 훑어, 모서리를 모두 넘을 만큼만 든다. 드는 것만으로 모자라면 오를 때는 먼저 들고 나서 내밀고, 내려갈 때는 더 내민 다음에 내린다
func _plan_swing(f: Foot, up: bool, kick: float, touch: float, least: float) -> void:
	var land := f.land
	f.land = f.spot
	var best := INF
	var hurry := lerpf(0.25, 0.12, _stair_run()) # 걸을 때는 조금 더 들더라도 바로 내민다. 달릴 때는 무릎이 치솟지 않게
	for w: float in [0.0, 0.12, 0.24, 0.36, 0.48]:
		f.wait = w
		var arch := least
		for k in range(1, 12):
			var t := k / 12.0
			if t < f.swing:
				continue
			f.pitch = _stair_pitch(f, t, kick, touch)
			f.pos = _stair_path(f, t, up)
			var foot := _foot_pose(f)
			for z: float in [-SOLE_TIP, -0.09, SOLE_HEEL]:
				var sole := foot * Vector3(0, -ANKLE_H, z)
				var under := _probe(sole)
				if under and under.position.y < maxf(f.land.y, f.from.y) + 0.03:
					arch = maxf(arch, (under.position.y + stair_clear - sole.y) / maxf(sin(PI * pow(t, 0.8)), 0.3))
		if arch + w * hurry < best: # 되도록 멈칫하지 않고 바로 내미는 길을 고른다
			best = arch + w * hurry
			f.want_arch = minf(arch, 0.2 if up else lerpf(0.2, 0.09, smoothstep(0.1, 0.3, player.stair_rise))) # 높은 단을 내려갈 때 너무 들면 발이 엉덩이에 붙어 무릎이 확 꺾인다
			f.want_wait = w
	f.wait = f.want_wait
	f.land = land


## 드는 것까지 더한 길
func _stair_arc(f: Foot, s: float, up: bool) -> Vector3:
	return _stair_path(f, s, up) + Vector3.UP * f.arch * sin(PI * pow(s, 0.8))


## 뗀 자리에서 디딜 자리까지의 길 (활 모양으로 드는 것은 빼고)
func _stair_path(f: Foot, s: float, up: bool) -> Vector3:
	var go := smoothstep(f.wait, 1.0, s) if up else smoothstep(0.0, 0.94, s)
	var low := stair_down_low * f.low
	var start := lerpf(0.18, 0.05, low) + f.wait * 0.8
	var x := clampf((s - start) / (1.0 - start), 0.0, 1.0)
	# 내려갈 때는 내미는 동안 함께 내려 무릎이 치솟지 않게 하고, 끝에서 다리를 아래로 뻗으며 닿는다
	var rise := smoothstep(0.0, lerpf(lerpf(0.6, 0.75, _stair_run()), lerpf(0.45, 0.5, _stair_run()), f.wait * 2.0), s) if up else lerpf(x * x * (1.6 - 0.6 * x), smoothstep(0.0, 1.0, x), low * 0.7)
	var at := f.from.lerp(f.land, go)
	at.y = lerpf(f.from.y, f.land.y, rise)
	return at


func _stair_pitch(f: Foot, s: float, kick: float, touch: float) -> float:
	return lerpf(f.from_pitch, kick, smoothstep(0.0, 0.25, s)) if s < 0.25 else lerpf(kick, touch, smoothstep(0.25, 0.85, s))


## 다시 움직이기 시작할 때: 이미 옮기던 발이 있으면 이어 가고, 없으면 더 뒤에 있는 발부터 뗀다
func _start_walking() -> void:
	for f in _feet:
		f.due = false
		if not f.planted:
			_sync_phase(f)
			return
	var first := _feet[0] if _behind(_feet[0]) >= _behind(_feet[1]) - 0.005 else _feet[1]
	if absf(_yaw_rate) > 1.0: # 돌면서 출발하면 도는 쪽 발을 먼저 열어 딛는다
		first = _feet[0] if _yaw_rate > 0.0 else _feet[1]
	_lift_foot(first, player.ground_speed)
	_sync_phase(first)


## 걸음 박자를 이 발이 옮겨지고 있는 정도에 맞춘다
func _sync_phase(f: Foot) -> void:
	var ph := lerpf(_duty(), 1.0, f.swing) - (0.0 if f.side < 0.0 else 0.5)
	player.stride_phase = TAU * fposmod(ph, 1.0)
	for g in _feet:
		g.phase = _phase(g)


## 발이 몸보다 얼마나 뒤에 있나 (m)
func _behind(f: Foot) -> float:
	var to := player.global_position - f.pos
	return to.dot(_body_point(0, 1) - player.global_position)


## 디딘 발이 다리가 닿는 한계에 왔는가 (margin만큼 미리)
func _stretched(f: Foot, margin: float) -> bool:
	var hip: Vector3 = player.global_position + Vector3.UP * (player.get_node("Visual").position.y + 0.55 - _slope_drop())
	return _behind(f) > 0.48 - margin or hip.distance_to(_foot_pose(f).origin) > 0.47 - margin


## 발이 몸이 향한 쪽과 얼마나 비틀려 있나
func _twist(f: Foot) -> float:
	return absf(angle_difference(f.yaw, player.facing_yaw))


## 몸이 돌아서 디딘 발이 반대쪽 다리 자리까지 넘어갔나. 걸을 때만 서둘러 옮긴다 (달릴 때는 오히려 꼬인다)
func _crossed(f: Foot) -> bool:
	return (f.pos - player.global_position).dot(Basis(Vector3.UP, player.facing_yaw).x) * f.side < -0.05


func _off_rest(f: Foot) -> float:
	var rest := _landing(_rest_point(f), f) if player.stair != 0.0 else _rest_point(f)
	var off := (f.pos - rest) * Vector3(1, 0, 1)
	if player.stair != 0.0: # 계단에서는 한 발을 다음 단에 딛고 선다. 내민 발을 도로 거두지 않게
		var fwd := _body_point(0, 1) - player.global_position
		var ahead := off.dot(fwd)
		off -= fwd * clampf(ahead, -0.12, 0.26)
	return off.length()


## 디딘 발. 몸이 지나가면 뒤꿈치가 들리면서 앞코로 민다
func _hold_foot(f: Foot, delta: float, run_t: float) -> void:
	var push := deg_to_rad(lerpf(30.0, 46.0, run_t)) * smoothstep(lerpf(0.1, -0.05, _climb_run()), lerpf(0.42, 0.25, _climb_run()), _behind(f))
	f.short = false
	if _behind(f) > lerpf(0.1, -0.12, maxf(_climb_run(), smoothstep(0.2, 0.6, player.slope))): # 다리가 모자라면 주저앉는 대신 뒤꿈치를 더 든다
		var hip := _hip_joint(f)
		var was := f.pitch
		var heel := f.heel
		var reach := LEG_LEN * _stair_leg() - 0.03 * smoothstep(0.2, 0.6, player.slope) # 오르막은 몸이 빨리 멀어지니 한 박자 먼저 든다
		f.heel = 0.0 # 발목 때문에 든 만큼은 곧 풀린다. 그것을 믿고 있으면 다리가 펴질 때 발이 바닥으로 툭 떨어진다
		var over_by := 0.0
		var most := deg_to_rad(62.0 if player.stair <= 0.0 else stair_heel_deg) # 계단을 오를 때 발끝이 너무 펴지지 않게
		while push < most:
			f.pitch = push
			if hip.distance_to(_foot_pose(f).origin) < reach:
				break
			push += deg_to_rad(3.0)
			over_by = deg_to_rad(3.0)
		for k in 5: # 3도씩 끊기면 뻗은 다리의 무릎이 떨린다. 딱 닿는 각도까지 좁힌다
			over_by *= 0.5
			f.pitch = push - over_by
			if hip.distance_to(_foot_pose(f).origin) < reach:
				push -= over_by
		f.pitch = push
		f.short = push >= most - 0.01 and player.slope > 0.1 and hip.distance_to(_foot_pose(f).origin) > LEG_LEN
		f.pitch = was
		f.heel = heel
	# 몸이 돌면 앞코를 축으로 조금씩 따라 돈다. 그동안 뒤꿈치를 들어 바닥에 쓸리지 않는다
	var over := angle_difference(f.yaw, player.facing_yaw)
	var limit := deg_to_rad(foot_twist_deg)
	var near := absf(over) / limit if over * _yaw_rate > 0.0 else 0.0
	var pivot := smoothstep(0.8, 1.05, near)
	# 내리막에서 뒤에 남은 발은 엉덩이에 가까워서 뒤꿈치를 들 자리가 없다
	push *= smoothstep(0.02, 0.16, _hip_joint(f).y - f.pos.y - ANKLE_H)
	push = maxf(push, deg_to_rad(20.0) * smoothstep(0.5, 0.85, near))
	f.push = push
	f.pitch = move_toward(f.pitch, push, delta * (5.0 if f.pitch < 0.0 else lerpf(9.0, 15.0, _climb_run())))
	var turn := _yaw_rate * delta * pivot
	turn += over - turn - clampf(over - turn, -limit, limit)
	if turn != 0.0:
		var tip := f.pos + Basis(Vector3.UP, f.yaw) * Vector3(0, 0, -SOLE_TIP)
		f.yaw += turn
		f.pos = tip - Basis(Vector3.UP, f.yaw) * Vector3(0, 0, -SOLE_TIP)
	# 디딜 단이 막판에 바뀌면 발이 조금 낮은 채로 닿는다. 단 위로 바로 올린다
	if player.stair != 0.0:
		var under := _probe(f.pos)
		if under and under.normal.y > 0.999:
			var low: float = under.position.y - f.pos.y
			if low > 0.0 and low < 0.08:
				f.pos.y += low * (1.0 - exp(-20.0 * delta))
			# 돌면서 비스듬히 디뎌 앞코가 윗단 옆면을 파고들면, 닿지 않을 때까지 조금 뺀다
			var ahead := Basis(Vector3.UP, f.yaw) * Vector3.FORWARD
			var wall := _probe(f.pos + ahead * SOLE_TIP)
			if wall and wall.position.y > under.position.y + 0.06:
				f.pos -= ahead * 0.8 * delta
	# 급히 꺾어서 다리가 닿지 않을 만큼 멀어졌을 때만 끌려온다
	var away := f.pos - player.global_position
	away.y = 0.0
	if away.length() > 0.5:
		f.pos -= away.normalized() * (away.length() - 0.5)


func _lift_foot(f: Foot, speed: float) -> void:
	f.planted = false
	f.due = false
	f.swing = 0.0
	f.from = f.pos
	f.from_yaw = f.yaw
	f.from_pitch = f.pitch
	var leg := _leg_angles(f)
	f.from_thigh = leg.x
	f.from_knee = leg.y
	f.land = f.pos
	f.spot = Vector3.ZERO
	f.around = Vector3.ZERO
	f.over = 0.0
	f.on_stairs = player.stair != 0.0
	f.low = _stair_low()
	f.trod = 0.0
	f.arch = 0.0
	f.glide = Vector3.ZERO
	f.from_phase = _duty()
	f.skip = Vector3.ZERO
	f.nudge = 0.0
	f.tilt = 0.0
	f.power = clampf(speed / player.walk_speed, 0.3, 1.0)


## 뗀 발을 디딜 자리로 옮긴다. 키를 놓아도 멈추지 않고 끝까지 내려놓는다
func _swing_foot(f: Foot, delta: float, speed: float, run_t: float, duty: float) -> void:
	var turning := clampf(absf(_yaw_rate) / 5.0, 0.0, 1.0) # 돌 때는 잔걸음으로 빠르게 옮긴다
	var rate := 1.0 / (lerpf(lerpf(0.43, 0.52, run_t), 0.25, turning) if _moving else 0.24) # 아무리 느려도 이 시간 안에 내려놓는다
	if _moving:
		# 박자에 맞춰 닿도록 빠르기를 고른다. 어긋나도 몇 걸음 안에 제자리를 찾는다
		var ph := _phase(f)
		var beat_left := (1.0 - ph) * 2.0 * player.step_length() / maxf(speed, 0.3) if ph > duty * 0.8 else 0.0
		rate = clampf((1.0 - f.swing) / maxf(beat_left, 0.01), rate, 6.0)
		var other := _feet[0] if f.side > 0.0 else _feet[1]
		if other.planted and (_stretched(other, 0.0 if duty > 0.45 else -0.015) or _twist(other) > deg_to_rad(foot_twist_deg * 0.8) or (duty > 0.45 and _crossed(other))): # 뒷발이 한계면 서둘러 디딘다
			rate = maxf(rate, 5.0)
		if other.planted and duty > 0.45: # 걸을 때: 뒷발이 끌려가기 전에 따라잡는다
			rate = maxf(rate, lerpf(0.0, 9.0, smoothstep(0.42, 0.48, _behind(other))))
	f.swing = minf(f.swing + rate * delta, 1.0)
	var s := f.swing
	f.eta = (1.0 - s) / rate
	f.power = maxf(f.power, clampf(speed / player.walk_speed, 0.3, 1.0))
	var want: Vector3
	var face := player.facing_yaw
	if _moving:
		var left := speed * (1.0 - s) / rate # 닿을 때까지 몸이 나아갈 거리
		var reach := lerpf(foot_reach, run_reach, smoothstep(0.1, 0.5, run_t)) * clampf(speed / player.walk_speed, 0.25, 1.0)
		reach *= (1.0 - player.turning * player.turn_step_cut) * player.turn_step_k # 돌 때 줄인 보폭만큼 가까이 딛는다
		reach *= 1.0 - clampf(-player.slope, 0.0, 0.8) * 0.8 # 내리막에서는 몸 가까이 딛는다
		reach *= 1.0 - clampf(player.slope, 0.0, 0.8) * 0.8 * _climb_run() # 달려 오를 때도. 멀리 디디면 무릎이 가슴까지 올라온다
		# 오르막에서는 발이 기울어 발목이 뒤로 밀린다. 그만큼 앞에 디뎌야 뒷다리가 모자라 주저앉지 않는다
		if player.stair == 0.0:
			reach -= ANKLE_H * maxf(-player.slope, 0.0) / sqrt(1.0 + player.slope * player.slope) * downhill_reach
			reach += ANKLE_H * maxf(player.slope, 0.0) / sqrt(1.0 + player.slope * player.slope) * uphill_reach * (1.0 - run_t * 0.5)
		# 급하게 돌면(sharp) 새 방향으로 발을 열어 딛고, 완만하게 돌면 몸이 지나갈 곡선을 따라 딛는다
		var sharp := smoothstep(3.2, 5.5, absf(_yaw_rate)) * (1.0 - player.spin) # 한 번 꺾을 때만. 계속 빠르게 도는 것은 아래의 곡선으로
		var until := (1.0 - s) / rate
		var ahead := clampf(_yaw_rate * until, -1.2, 1.2)
		var flat := 1.0 if player.stair == 0.0 else 0.0
		face += ahead
		var body := _body_point(0.0, 0.0) + Basis(Vector3.UP, player.facing_yaw + ahead * lerpf(0.5, 0.2, run_t * sharp)) * Vector3(0, 0, -left)
		var stand := _feet[0] if f.side > 0.0 else _feet[1]
		var open := deg_to_rad(foot_open_deg) # 디딘 발에서 벌릴 수 있는 만큼만
		face = stand.yaw + clampf(angle_difference(stand.yaw, face), -open, open)
		var to := Basis(Vector3.UP, player.facing_yaw + ahead)
		# 디딘 발은 도는 안쪽으로 흘러가 보인다. 그만큼 미리 바깥쪽에 디뎌 두 발이 몸 밑에 고르게 놓이게 한다
		var drift := clampf(_turn * 0.03 / maxf(speed, 1.0), -0.04, 0.04) * turn_outside * (1.0 - sharp)
		var wide := clampf(absf(_turn) / maxf(speed, 0.8), 0.0, 2.0) * 0.012 * flat # 돌 때는 발을 조금 벌려 딛는다. 디딘 동안 몸이 돌아 뒷발이 안쪽으로 쓸려 와도 꼬이지 않게
		# 도는 길 기준: 몸은 원을 따라 돌고 디딘 발은 땅에 남는다. 바깥 발은 뗄 때 몸 밑으로 쓸려 들어와 있으므로
		# 그때도 제 쪽에 남도록 원의 바깥쪽에 딛는다. 안쪽 발은 디딘 동안 저절로 벌어진다
		var lane_w := lerpf(0.05, 0.034, run_t)
		var outer := 0.0
		var steady := smoothstep(0.5, 0.2, absf(_turn - _yaw_rate) / maxf(absf(_yaw_rate), 0.5)) * smoothstep(0.2, 0.6, absf(_yaw_rate)) # 같은 빠르기로 계속 돌 때만. 꺾기 시작하거나 멎을 때는 예측이 맞지 않는다
		drift *= 1.0 - path_follow * steady
		if f.side * _yaw_rate > 0.0 and path_follow > 0.0:
			var radius := speed / maxf(absf(_yaw_rate), 0.01)
			var back := maxf(duty * 2.0 * player.step_length() - reach, 0.0) # 이 발 옆을 지난 뒤 뗄 때까지 몸이 나아갈 거리
			var th := minf(back / radius, 0.9)
			outer = clampf((radius + lane_w * 0.5) / cos(th) - radius - lane_w, 0.0, lerpf(0.1, 0.05, run_t)) * path_follow * (1.0 - sharp) * flat * steady
			wide *= 1.0 - path_follow * steady # 예전 방식(두 발을 함께 벌리기) 대신
		want = body + to * Vector3(f.side * (lane_w + wide + outer) + drift, 0, -reach)
		var apart_k := maxf(sharp, player.turning)
		if stand.planted and apart_k > 0.0: # 디딘 발을 넘어가 다리가 꼬이지 않게
			var apart := (want - stand.pos).dot(to.x) * f.side
			want += to.x * f.side * clampf(0.09 - apart, 0.0, 0.14) * (1.0 - run_t * 0.5) * apart_k
		if _in_way(stand) and player.stair == 0.0: # 디딘 발의 발끝이 틀어져 있으면 그 위에 딛지 않는다
			want += _around(f, stand, want, face, run_t)
		if player.stop_left < INF and player.stair == 0.0: # 멈추는 중이면 몸이 설 자리에 맞춰 딛는다. 닿고 나서 고쳐 딛지 않게
			var fwd := _body_point(0, 1) - player.global_position
			var rest := _rest_point(f) + fwd * player.stop_left
			if (want - rest).dot(fwd) > 0.0:
				want = rest
				face = _rest_yaw(f)
		want = _landing(want, f)
	else:
		want = _rest_spot(f)
		face = _rest_yaw(f)
		f.power = minf(f.power, lerpf(0.1, 1.0, smoothstep(0.0, 0.3, f.from.distance_to(want)))) # 조금 옮길 때는 낮게
	f.land = want if s < 0.1 else f.land.lerp(want, 1.0 - exp(-(25.0 if player.stair == 0.0 else 40.0) * delta)) # 갑자기 멈춰도 발이 튀지 않게
	f.pos = f.from.lerp(f.land, lerpf(s, smoothstep(0.0, 1.0, s), lerpf(1.0, 0.75, smoothstep(0.0, 0.3, s))))
	if f.land.y > f.from.y: # 턱은 먼저 들고 나서 내민다. 경사는 바닥을 따라 낮게 지나간다
		f.pos.y = lerpf(lerpf(f.from.y, f.land.y, smoothstep(0.0, 0.6, s)), f.pos.y, smoothstep(0.08, 0.2, _tilt))
	elif f.land.y < f.from.y - 0.05: # 턱을 내려설 때는 내민 다음에 내린다. 비스듬히 내려가면 끝을 넘기 전에 바닥을 뚫는다
		f.pos.y = lerpf(lerpf(f.from.y, f.land.y, smoothstep(0.55, 1.0, s)), f.pos.y, smoothstep(0.08, 0.2, _tilt))
	# 발은 엉덩이 뒤에 있을 때 가장 높이 접히고, 앞으로 나갈 때는 낮게 지나간다 (무릎이 앞으로 치솟지 않게)
	var hump := sin(PI * pow(s, lerpf(0.75, 0.6, run_t)))
	hump *= smoothstep(-0.02, 0.2, s) # 첫 순간에 툭 뜨지 않게
	f.pos.y += lerpf(hump, hump * hump, run_t * 0.7) * lerpf(walk_lift, run_lift, run_t) * f.power
	# 도는 동안 뗀 발은 바깥으로 돌지 않고 골반 밑을 지나간다
	var right := Basis(Vector3.UP, player.facing_yaw).x
	var out := (f.pos - player.global_position).dot(right)
	f.pos += right * (f.side * 0.055 - out) * sin(PI * s) * 0.75 * clampf(absf(_turn), 0.0, 1.0)
	# 몸이 돌면서 가운데 선을 넘어간 뒷발은 떼자마자 제 쪽으로 빼낸다 (X자로 꼬이지 않게)
	out = (f.pos - player.global_position).dot(right) * f.side
	var keep := lerpf(0.035, 0.025, run_t)
	if _moving and out < keep:
		f.pos += right * f.side * (keep - out) * smoothstep(0.0, 0.25, s) * smoothstep(1.0, 0.8, s) * (1.0 - smoothstep(3.2, 5.5, absf(_yaw_rate)) * (1.0 - player.spin)) # 급히 꺾을 때는 비켜 가기가 맡는다
	var beside := _feet[0] if f.side > 0.0 else _feet[1]
	f.yaw = lerp_angle(f.from_yaw, face, smoothstep(0.0, 0.85, s))
	# 몸이 돌면 디딘 발의 발끝이 지나갈 길을 막는다. 곧 닿을 곳까지 보고 신발 바깥으로 돌아간다
	var need := Vector3.ZERO
	if _in_way(beside):
		var pass_side := right * f.side
		for k in 3:
			var at := f.pos + (f.land - f.from) * 0.1 * k
			var gap := (at - beside.pos) * Vector3(1, 0, 1)
			var near := smoothstep(0.26, 0.1, absf(gap.dot(right.cross(Vector3.UP)))) * smoothstep(0.0, 0.2, s) * smoothstep(1.0, 0.8, s)
			var shift := pass_side * maxf(0.066 - gap.dot(pass_side), 0.0) * near # 발을 높이 들었어도 정강이끼리는 비켜 간다
			if shift.length() > need.length():
				need = shift
			shift = _around(f, beside, at, f.yaw, run_t) * smoothstep(0.17, 0.1, f.pos.y - beside.pos.y)
			if shift.length() > need.length():
				need = shift
	f.around = f.around.move_toward(need, delta * lerpf(2.0, 3.0, run_t))
	f.pos += f.around
	var hit := _around(f, beside, f.pos, f.yaw, run_t).length() if _in_way(beside) else 0.0
	f.over = move_toward(f.over, minf(hit * 2.0, 0.1), delta * 3.0)
	f.pos.y += f.over * smoothstep(1.0, 0.85, s)
	# 발끝이 늦게 따라온다: 뒤꿈치가 더 들렸다가, 닿기 전에 발끝을 든다
	var kick := deg_to_rad(lerpf(34.0, 66.0, run_t)) * f.power
	# 내리막은 뒤꿈치부터, 오르막은 발바닥 전체로 딛는다
	var toe_up := deg_to_rad(lerpf(-14.0, -7.0, run_t) * clampf(1.0 - player.slope * 1.4, 0.0, 1.8)) * clampf(speed / player.walk_speed, 0.0, 1.0)
	if _moving and _tilt < 0.1: # 평지: 밀면서 든 뒤꿈치가 떼자마자 도로 내려가지 않게
		kick = maxf(kick, f.from_pitch)
	# 앞코를 축으로 돌아서 뒤꿈치를 들수록 발목도 올라간다. 엉덩이 밑을 지나기 전에 발바닥을 편다
	var top := lerpf(0.2, 0.26, run_t)
	f.pitch = lerpf(f.from_pitch, kick, smoothstep(0.0, top, s)) if s < top else lerpf(kick, toe_up, smoothstep(top, lerpf(0.72, 0.68, run_t), s))
	_swing_run(f, s, run_t)
	# 계단에서 몸보다 먼저 올라간 발이 엉덩이에 붙지 않게 (다리가 접힐 자리를 남긴다)
	f.pos.y -= maxf(_foot_pose(f).origin.y - (_hip_joint(f).y - 0.15), 0.0)
	if _foot_tilt(f) > 0.08: # 경사가 시작하거나 끝나는 곳에서 앞코나 뒤꿈치가 바닥에 박히지 않게
		var foot := _foot_pose(f)
		var sunk := 0.0
		for z in [-SOLE_TIP, SOLE_HEEL]:
			var sole := foot * Vector3(0, -ANKLE_H, z)
			var under := _probe(sole)
			if under:
				sunk = maxf(sunk, under.position.y + 0.012 * run_t * sin(PI * s) - sole.y)
		f.pos.y += minf(sunk, 0.12) * smoothstep(1.0, 0.9, s)
	# 막 뗀 발이 다리 길이보다 멀면 뻗은 다리로 바닥을 끌게 된다. 엉덩이 쪽으로 당겨 무릎이 굽기 시작하게 한다
	var leg := _foot_pose(f).origin - _hip_joint(f)
	var over := leg.length() - LEG_LEN * lerpf(1.0, 0.96, smoothstep(0.0, 0.3, s))
	if over > 0.0:
		f.pos -= leg.normalized() * over * smoothstep(1.0, 0.8, s) * smoothstep(0.1, 0.3, player.slope)
	if s >= 1.0:
		f.planted = true


## 디딘 발이거나 막 떨어져 아직 그 자리에 있는 발인가
func _in_way(f: Foot) -> bool:
	return f.planted or f.swing < 0.35


## 발을 at에 yaw로 놓으면 디딘 발의 신발과 겹치는가. 겹치지 않으려면 디딘 신발 옆으로 얼마나 옮겨야 하나
func _around(f: Foot, stand: Foot, at: Vector3, yaw: float, run_t: float) -> Vector3:
	var gap := lerpf(shoe_gap, shoe_gap * 0.8, run_t)
	var mine := _sole_line(at, yaw)
	var other := _sole_line(stand.pos, stand.yaw)
	var right := Basis(Vector3.UP, stand.yaw).x
	var out := Vector2(right.x, right.z) * f.side
	var moved := 0.0
	for k in 5:
		var near := Geometry2D.get_closest_points_between_segments(mine[0] + out * moved, mine[1] + out * moved, other[0], other[1])
		var short := gap - near[0].distance_to(near[1])
		if short < 0.002:
			break
		moved += short
	# 조금 틀어진 것은 그냥 지나간다. 시점을 천천히 돌리며 걸을 때 발이 떨리지 않게
	return right * f.side * minf(moved, 0.2) * smoothstep(deg_to_rad(lerpf(12.0, 4.0, run_t)), deg_to_rad(lerpf(22.0, 10.0, run_t)), absf(angle_difference(stand.yaw, yaw)))


## 위에서 본 신발 가운데 줄 (뒤꿈치, 앞코). 코와 굽이 둥글어 조금 짧게 잡는다
func _sole_line(at: Vector3, yaw: float) -> PackedVector2Array:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var p := Vector2(at.x, at.z)
	return [p - fwd * (SOLE_HEEL - 0.02), p + fwd * (SOLE_TIP - 0.04)]


## 달리기: 공중에 뜬 다리를 허벅지와 무릎 각도로 휘두른다. 좌우 위치와 디딜 자리는 걸음과 같고, 계단·급회전에서는 걸음 쪽으로 돌아간다
func _swing_run(f: Foot, s: float, run_t: float) -> void:
	var w := smoothstep(0.1, 0.5, run_t) * (1.0 - smoothstep(2.0, 4.5, absf(_yaw_rate)))
	var level := smoothstep(0.2, 0.08, _foot_tilt(f)) # 1 = 평지
	w *= 1.0 - smoothstep(0.03, 0.1, absf(f.land.y - f.from.y)) * level # 바닥이 평평한데 높이가 다르면 계단
	w *= 1.0 - smoothstep(0.86, 1.0, s)
	if w <= 0.0 or player.stair != 0.0:
		return
	var ease := 1.0 - smoothstep(0.0, 0.3, s) # 뗄 때의 실제 각도에서 이어 간다
	var thigh := deg_to_rad(_curve(RUN_THIGH, s)) + (f.from_thigh - deg_to_rad(RUN_THIGH[0].y)) * ease
	var knee := deg_to_rad(_curve(RUN_KNEE, s)) + (f.from_knee - deg_to_rad(RUN_KNEE[0].y)) * ease
	var up := clampf(player.slope, -0.84, 0.84) / 0.577
	thigh += deg_to_rad(_curve(UP_THIGH, s) * up if up > 0.0 else _curve(DOWN_THIGH, s) * -up) * (1.0 - ease)
	knee += deg_to_rad(_curve(UP_KNEE, s) * up if up > 0.0 else _curve(DOWN_KNEE, s) * -up) * (1.0 - ease)
	var shin := thigh - knee
	# 발은 정강이를 따라간다. 떼고 나서는 발끝이 조금 처지고, 앞으로 나갈 때는 바닥에 걸리지 않게 발끝을 당긴다
	var pitch := clampf(-shin + deg_to_rad(14.0 - 36.0 * smoothstep(0.2, 0.55, s) + 22.0 * smoothstep(0.65, 1.0, s)), deg_to_rad(-15.0) - atan(player.slope), deg_to_rad(84.0))
	pitch += atan(player.slope) # 발 각도는 바닥을 기준으로 잰다
	f.pitch = lerpf(f.pitch, lerpf(pitch, f.from_pitch, 1.0 - smoothstep(0.0, 0.2, s)), w)
	var legs := _leg_bones(f)
	var fwd := Basis(Vector3.UP, player.facing_yaw) * Vector3.FORWARD
	var ankle := _hip_joint(f) + fwd * (sin(thigh) * legs.x + sin(shin) * legs.y) - Vector3.UP * (cos(thigh) * legs.x + cos(shin) * legs.y)
	var off := ankle - _foot_pose(f).origin
	f.pos += (fwd * off.dot(fwd) + Vector3.UP * off.y) * w
	# 그래도 낮으면 다리를 더 접어 바닥 위로 지나간다
	var foot := _foot_pose(f)
	var low := minf((foot * Vector3(0, -ANKLE_H, -SOLE_TIP)).y, (foot * Vector3(0, -ANKLE_H, SOLE_HEEL)).y) - lerpf(f.from.y, f.land.y, s)
	f.pos.y += maxf(0.015 * sin(PI * s) - low, 0.0) * level # 경사는 부른 쪽에서 실제 바닥을 재어 막는다


## 발밑이나 디딜 곳 바닥이 기운 정도. 경사에 막 들어설 때는 디딜 곳이 먼저 기운다
func _foot_tilt(f: Foot) -> float:
	return maxf(_tilt, sqrt(maxf(1.0 - f.normal.y * f.normal.y, 0.0)) / maxf(f.normal.y, 0.5))


## 허벅지와 정강이의 길이
func _leg_bones(f: Foot) -> Vector2:
	var leg: Array = LEGS[0 if f.side < 0.0 else 1]
	return Vector2(model.skeleton.get_bone_rest(leg[1]).origin.length(), model.skeleton.get_bone_rest(leg[2]).origin.length())


## 지금 허벅지가 앞으로 나간 각도와 무릎이 굽은 각도
func _leg_angles(f: Foot) -> Vector2:
	var legs := _leg_bones(f)
	var to := _foot_pose(f).origin - _hip_joint(f)
	var d := clampf(to.length(), 0.12, (legs.x + legs.y) * 0.998)
	var lead := to.dot(Basis(Vector3.UP, player.facing_yaw) * Vector3.FORWARD)
	var bend := acos(clampf((legs.x * legs.x + d * d - legs.y * legs.y) / (2.0 * legs.x * d), -1.0, 1.0))
	var knee := PI - acos(clampf((legs.x * legs.x + legs.y * legs.y - d * d) / (2.0 * legs.x * legs.y), -1.0, 1.0))
	return Vector2(atan2(lead, -to.y) + bend, knee)


static func _curve(keys: PackedVector2Array, x: float) -> float:
	var i := 0
	while i < keys.size() - 2 and x > keys[i + 1].x:
		i += 1
	var a := keys[i]
	var b := keys[i + 1]
	var pre := keys[i - 1] if i > 0 else a * 2.0 - b
	var post := keys[i + 2] if i + 2 < keys.size() else b * 2.0 - a
	return cubic_interpolate_in_time(a.y, b.y, pre.y, post.y, (x - a.x) / (b.x - a.x), b.x - a.x, pre.x - a.x, post.x - a.x)


## 뛰어오른 직후 다리를 펴고 차는 정도 (1 → 0)
func _kick_off() -> float:
	return 1.0 - smoothstep(jump_push_time * 0.55, jump_push_time * 1.6, _air_time) if player.state == "jump" else 0.0


## 공중: 다리를 쭉 펴며 차고 나간 뒤 접고, 떨어질 때는 앞뒤로 벌려 착지를 준비한다
func _air_feet(delta: float) -> void:
	if _air == 0.0:
		_air_time = 0.0
		_air_lead = -1.0
		if player.ground_speed > player.walk_speed * 0.5 and _behind(_feet[1]) < _behind(_feet[0]): # 나아가는 중이면 앞에 나온 발이 무릎을 든다
			_air_lead = 1.0
	_air = minf(_air + delta * 8.0, 1.0)
	_air_time += delta
	var falling := player.velocity.y < 0.0
	var push := _kick_off()
	for f in _feet:
		var lead := f.side == _air_lead
		var go := lerpf(0.35, 1.0, clampf(player.ground_speed / player.walk_speed, 0.0, 1.0))
		var ahead := ((0.14 if lead else -0.12) if falling else (0.12 if lead else -0.12)) * go
		# 떨어질 때는 다리를 뻗어 땅을 찾는다. 나아가는 중이면 뒷발은 들고 있다
		var up := (0.0 if lead else lerpf(0.0, 0.1, go * go)) if falling else (0.13 if lead else 0.07)
		var pitch := deg_to_rad((10.0 if lead else lerpf(10.0, 34.0, go)) if falling else 38.0)
		if push > 0.0: # 발끝까지 펴서 민다. 나아가는 중이면 뒷발로 차고 앞발은 무릎을 든다
			var run := smoothstep(0.35, 1.0, go)
			ahead = lerpf(ahead, lerpf(-0.13, 0.14 if lead else -0.34, run), push)
			up = lerpf(up, lerpf(-0.12, 0.16 if lead else -0.03, run), push)
			pitch = lerpf(pitch, deg_to_rad(lerpf(62.0, 20.0 if lead else 68.0, run)), push)
		var rate := lerpf(13.0, 34.0, push)
		var want := _body_point(f.side * 0.055, ahead) + Vector3.UP * up
		# 몸과 함께 움직이면서 목표 자세로 (월드에 남겨 두면 몸에 끌려간다)
		f.pos += player.velocity * delta
		f.pos = f.pos.lerp(want, 1.0 - exp(-rate * delta))
		var below := _probe(f.pos)
		if falling and below: # 땅에 먼저 닿은 발은 파고들지 않고 무릎이 굽는다
			f.pos.y = maxf(f.pos.y, below.position.y)
		f.yaw = lerp_angle(f.yaw, player.facing_yaw, 1.0 - exp(-13.0 * delta))
		f.pitch = lerpf(f.pitch, pitch, 1.0 - exp(-maxf(rate, 12.0) * delta))
		f.normal = Vector3.UP
		f.planted = false
		f.on_stairs = false


## 발목의 월드 위치와 발 방향. 뒤꿈치가 들리면 앞코를, 발끝이 들리면 뒤꿈치를 축으로 돈다
func _foot_pose(f: Foot) -> Transform3D:
	var tilt := Basis(Quaternion(Vector3.UP, f.normal)) * Basis(Vector3.UP, f.yaw)
	var pitch := f.pitch + f.heel
	var pivot := Vector3(0, 0, -SOLE_TIP if pitch > 0.0 else SOLE_HEEL)
	var turn := Basis(Vector3.RIGHT, -pitch)
	return Transform3D(tilt * turn, f.pos + tilt * (pivot + turn * (Vector3(0, ANKLE_H, 0) - pivot)))


# ---------------------------------------------------------------- 골반

func _update_hips(delta: float, walk_t: float, run_t: float) -> void:
	var p := player
	var duty := _duty()
	var beat := _phase(_feet[0]) # 왼발 박자
	var step := fposmod(beat * 2.0, 1.0) # 걸음 박자: 0에서 발이 닿는다
	var drop := lerpf(0.0, lerpf(walk_crouch, run_crouch, run_t), walk_t)
	var go := walk_t if _moving else 0.0
	# 닿은 직후에 가장 낮고, 달릴 때는 다리를 펴며 밀어 올려 두 발이 뜬 동안 가장 높다 (따라가는 데 걸리는 시간만큼 앞당긴 값)
	drop += cos(TAU * (step - lerpf(0.12, 0.08, run_t))) * lerpf(walk_bob, run_bob, run_t) * go
	drop += p.backpack_load * 0.02 + _slope_drop() - _float
	# 걸어 오를 때는 앞다리를 펴며 한 걸음마다 몸을 크게 밀어 올린다. 뒷발을 떼는 순간의 높이는 그대로 둔다 (다리가 닿아야 한다)
	drop -= (1.0 - cos(TAU * (step - uphill_push_at))) * maxf(p.slope, 0.0) * uphill_push * (1.0 - _climb_run()) * go * (1.0 if p.stair == 0.0 else 0.0)
	if p.stair != 0.0: # 내려갈 때는 버티다 늦게 내려가고, 오를 때는 앞다리로 먼저 밀어 올린다. 비탈을 고르게 따라가는 데서 벗어나는 만큼
		var climb := p.stair_rise * (2.0 if _stair_step() > 0.5 else 1.0) * stair_hold * (1.0 - 0.7 * _stair_run()) * go * smoothstep(0.05, 0.25, absf(p.slope))
		drop -= climb * (step - smoothstep(0.15, 1.0, step) if p.stair < 0.0 else smoothstep(0.0, 0.8, step) - step)
	drop -= _climb_rise() * go # 오르막은 앞발이 높다. 몸을 세워야 무릎이 덜 올라온다
	# 나갈 때는 낮췄다 밀고, 멈출 때는 무릎을 굽혀 버틴다
	drop += maxf(_push, 0.0) * 0.015 + maxf(-_push, 0.0) * stop_crouch
	drop += 0.02 * smoothstep(1.5, 5.0, absf(_yaw_rate)) # 급히 돌 때는 발이 벌어지니 미리 낮춘다
	match p.state:
		"windup": drop = 0.12
		"hard_landing": drop = 0.07
		"brake": drop += 0.03
		"jump", "fall": drop = 0.0
	_drop = lerpf(_drop, drop, 1.0 - exp(-24.0 * delta))

	var side := cos(TAU * (beat - duty * 0.5)) * _waddle() * (stair_weight if p.stair != 0.0 else 1.0) # +1 = 왼발에 실림
	var sway := -side * lerpf(lerpf(walk_sway, heavy_sway, p.backpack_load), run_sway, run_t)
	_hips_xz = _hips_xz.lerp(Vector2(sway, maxf(-_push, 0.0) * 0.03 - maxf(p.slope, 0.0) * uphill_shift * go), 1.0 - exp(-24.0 * delta))
	var yaw := -cos(TAU * (beat + 0.15 * run_t)) * deg_to_rad(lerpf(6.0, 7.0, run_t)) * go
	var roll := -side * deg_to_rad(lerpf(lerpf(walk_hip_roll_deg, heavy_hip_roll_deg, p.backpack_load), 5.0, run_t))
	# 골반은 디딘 발 방향에 남았다가 새 발을 디디면 따라 돈다
	var lag := 0.0
	var planted := 0
	for f in _feet:
		if f.planted:
			lag += angle_difference(p.facing_yaw, f.yaw)
			planted += 1
	if planted > 0: # 공중에서는 그대로 둔다
		var limit := deg_to_rad(pelvis_follow_max_deg)
		var want := clampf(lag / planted * pelvis_follow * lerpf(1.0, 0.1, run_t), -limit, limit) # 달릴 때는 디딘 시간이 짧아 덜 남는다
		_pelvis_turn = lerpf(_pelvis_turn, want, 1.0 - exp(-10.0 * delta)) # 뒷발을 뗄 때 골반이 홱 돌지 않게
	yaw += _pelvis_turn
	_hips_euler = _hips_euler.lerp(Vector3(-deg_to_rad(_run_tilt() * run_t + maxf(p.slope, 0.0) * uphill_tilt_deg * go), yaw, roll), 1.0 - exp(-24.0 * delta))
	_now.hips = Vector3(_hips_xz.x, HIP_H - _float - minf(_drop + maxf(_land, 0.0), 0.27 + _slope_drop() - _float), _hips_xz.y - _land * 0.25)
	_now.hips_rot = Quaternion.from_euler(_hips_euler)


## 이번 틱의 엉덩이 관절 위치 (월드). 골반을 더 낮추기 전 기준
func _hip_joint(f: Foot) -> Vector3:
	var sk := model.skeleton
	var i := 0 if f.side < 0.0 else 1
	return sk.global_transform * (Transform3D(Basis(_now.hips_rot), _now.hips) * sk.get_bone_rest(LEGS[i][0]).origin)


## 두 발에 다리가 닿도록 골반을 더 낮춘다. 발을 떼는 순간에도 튀지 않게 이어서 움직인다
func _reach_feet(delta: float, grounded: bool) -> void:
	var need := 0.0
	var spare_leg := -1.0
	var stand_need := -1.0 # 디딘 다리를 다 펴도 닿으려면 골반을 낮춰야 하는 만큼
	var down := smoothstep(0.05, 0.25, -player.slope) if _moving else 0.0
	if grounded:
		for i in 2:
			var hip := _hip_joint(_feet[i])
			var to: Vector3 = _now.ankle[i] - hip
			var leg := LEG_LEN * _stair_leg()
			var up := sqrt(maxf(leg * leg - to.x * to.x - to.z * to.z, 0.04))
			# 옮기는 중인 발은 다리에 끌려오면 되니 골반을 낮추지 않는다. 디딜 때가 되면 맞춘다
			var carry := 1.0 if _feet[i].planted else smoothstep(0.35, 0.95, _feet[i].swing)
			if _feet[i].on_stairs: # 디딘 다리로 버티다가, 닿기 전에 골반을 낮춘다
				carry = smoothstep(0.25, 0.9, _feet[i].swing) if _steer else smoothstep(lerpf(0.55, 0.3, _stair_low()), 1.0, _feet[i].swing)
			var low := -to.y
			if down > 0.0 and not _feet[i].planted: # 내리막은 디딜 곳이 낮다. 닿고 나서 덜컥 내려앉지 않게, 내려올 발을 미리 기다린다
				var left := (_feet[i].land - _feet[i].pos) * Vector3(1, 0, 1)
				var land := hip.y + player.slope * left.length() - _feet[i].land.y - ANKLE_H * _feet[i].normal.y
				if player.stair < 0.0: # 발끝부터 딛는 만큼 발목이 높다
					land -= SOLE_TIP * sin(deg_to_rad(stair_toe_deg))
				low = lerpf(low, maxf(low, land), down)
			var miss := clampf(low - up, 0.0, 0.12 + maxf(absf(player.slope), _tilt) * (0.08 if player.stair == 0.0 else 0.15) + (player.stair_rise if _steer else 0.0)) * carry
			need = maxf(need, miss)
			if _feet[i].planted:
				stand_need = maxf(stand_need, low - sqrt(maxf(LEG_LEN * LEG_LEN - to.x * to.x - to.z * to.z, 0.04)))
			spare_leg = maxf(spare_leg, lerpf(-stair_stand, low - up, carry))
		if _steer and _moving and need <= 0.0: # 디딘 다리가 남으면 펴서 몸을 받친다. 앉은 자세로 버티면 든 발이 지나갈 자리가 없다
			need = clampf(spare_leg, -stair_stand, 0.0) * smoothstep(0.05, 0.3, absf(player.slope))
		# 오르막에 설 때는 다리를 편다. 무릎을 굽히면 발목이 모자라 뒤꿈치가 뜬다
		var stand := smoothstep(0.1, 0.4, player.slope) * (1.0 - clampf(player.flat_speed / player.walk_speed, 0.0, 1.0))
		if stand > 0.0 and need <= 0.0:
			var spare := 0.1
			for f in _feet:
				var heel := f.heel
				f.heel = 0.0
				var to := _foot_pose(f).origin - _hip_joint(f)
				f.heel = heel
				if f.planted:
					spare = minf(spare, sqrt(maxf(LEG_LEN * LEG_LEN - to.x * to.x - to.z * to.z, 0.04)) + to.y)
			need = -maxf(spare, 0.0) * stand
	if _steer and _moving: # 골반이 디딘 발에 너무 붙으면 무릎이 다 접혀 다리가 뒤집힌다
		for i in 2:
			var to: Vector3 = _hip_joint(_feet[i]) - _now.ankle[i]
			if _feet[i].planted:
				need = minf(need, maxf(maxf(to.y - sqrt(maxf(0.21 * 0.21 - to.x * to.x - to.z * to.z, 0.0)), -0.12), stand_need)) # 그래도 디딘 발이 닿는 것이 먼저다
	var last := _reach
	_reach = lerpf(_reach, need, 1.0 - exp(-(lerpf(22.0, 45.0, maxf(_climb_run(), _stair_low())) if need > _reach else lerpf(12.0, stair_settle, _stair_low())) * delta))
	# 내리막에 들어설 때 덜컥 내려앉지 않게, 낮아지는 빠르기를 조금씩 키운다
	if player.slope < -0.1 and _reach > last:
		_reach = minf(_reach, last + maxf(_reach_step, 0.0) + (0.012 if _steer and stand_need > 0.0 else 0.006))
	# 오르막에서 뒷발을 떼면 낮췄던 몸이 한 번에 튀어 오르지 않게, 풀리는 빠르기도 조금씩 바꾼다
	elif player.slope > 0.1 and _moving:
		_reach = maxf(_reach, last + _reach_step - 0.01)
	_reach_step = _reach - last
	_now.hips.y -= _reach


## 달릴 때 골반부터 기우는 각도 (도)
func _run_tilt() -> float:
	return lerpf(run_tilt_deg, sprint_tilt_deg, _sprint)


## 좌우로 실리는 정도 (0~1). 짐 때문에 느려진 걸음도 제 속도로 걷는 것으로 친다
func _waddle() -> float:
	var full := player.walk_speed * (1.0 - player.backpack_load * player.load_speed_penalty)
	return clampf(player.ground_speed / full, 0.0, 1.0) if _moving else 0.0


# ---------------------------------------------------------------- 상체·팔·머리

## 걸음마다 한 번 치는 충격 (-0.5~0.5). 발이 닿으면 빠르게 커지고 천천히 풀린다
static func _jolt(step: float) -> float:
	var x := fposmod(step, 1.0)
	return (smoothstep(0.0, 0.35, x) if x < 0.35 else 1.0 - smoothstep(0.35, 1.0, x)) - 0.5


func _update_upper(delta: float, walk_t: float, run_t: float) -> void:
	var p := player
	var go := walk_t if _moving else 0.0
	var beat := TAU * _phase(_feet[0])
	# 달릴 때는 무릎이 가장 높이 나온 순간(발이 닿기 전)에 반대쪽 팔이 가장 앞에 온다. 부위마다 늦게 따라오는 만큼 더 앞당긴다
	var swing := cos(beat + TAU * 0.17 * run_t) # +1 = 왼발이 앞, 오른쪽 어깨가 앞
	var arm_swing := cos(beat + TAU * 0.24 * run_t)
	var weight := stair_weight if p.stair != 0.0 else 1.0
	var side := cos(beat - PI * _duty()) * _waddle() * weight
	var breath := sin(_time * 2.2) * (1.0 - walk_t)
	var twist := swing * go * lerpf(walk_twist_deg, run_twist_deg, run_t)
	var lean := walk_t * lerpf(walk_lean_deg, lerpf(run_lean_deg, sprint_lean_deg, _sprint), run_t) + p.backpack_load * 8.0
	var slope_lean := maxf(p.slope, 0.0) * uphill_lean_deg - maxf(-p.slope, 0.0) * downhill_lean_deg * walk_t
	slope_lean *= 1.0 - 0.4 * run_t # 달릴 때는 이미 골반부터 기울어 있다
	lean += slope_lean
	# 고개는 올라갈 곳·디딜 곳을 본다. 몸보다 먼저 움직이고, 짐이 무거우면 덜 든다
	_look = lerpf(_look, _grade_ahead(p.flat_speed), 1.0 - exp(-7.0 * delta))
	var look := maxf(_look, 0.0) * look_up_deg * (1.0 - p.backpack_load * 0.7) - maxf(-_look, 0.0) * look_down_deg * lerpf(1.0, 0.75, run_t)
	look *= lerpf(0.45, 1.0, walk_t)
	lean += maxf(_push, 0.0) * start_lean_deg + maxf(-_push, 0.0) * 5.0
	var roll := side * lerpf(lerpf(walk_roll_deg, heavy_roll_deg, p.backpack_load), 7.0, run_t) # 골반과 반대로 기울어 디딘 발 위에 선다

	# 발이 닿으면 충격이 허리 → 가슴 → 고개 순으로 조금씩 늦게 올라온다. 고개는 거꾸로 움직여 눈높이를 지킨다
	var step := beat / PI
	var nod := lerpf(walk_bow_deg, run_bow_deg, run_t) * go * weight
	var late := cos(beat + TAU * (0.17 * run_t - 0.05)) # 가슴은 허리보다 늦게 돈다
	var t := {} # 도
	t["spine"] = Vector3(-lean * 0.55 - breath - nod * 0.5 * _jolt(step), twist * 0.5 + lerpf(6.0, 7.0, run_t) * swing * go, roll * 0.6)
	t["chest"] = Vector3(-lean * 0.45 - breath - nod * 0.5 * _jolt(step - 0.1), late * go * lerpf(walk_twist_deg, run_twist_deg, run_t) * 0.6, roll * 0.5)
	t["head"] = Vector3(lean * 0.75 + _run_tilt() * 0.7 * run_t + maxf(p.slope, 0.0) * uphill_tilt_deg * go * 0.85 + slope_lean * 0.25 + look + nod * 0.9 * _jolt(step - 0.05), -twist * 0.85, -roll * 0.6)
	_now.shoulders = -shoulder_bounce * go * lerpf(0.7, 1.0, run_t) * _jolt(step - 0.2) + breath * 0.0015
	# 골반이 덜 돈 만큼 허리와 가슴이 먼저 돌아 새 방향을 본다
	var ahead := -rad_to_deg(_pelvis_turn) # 골반이 디딘 발에 남은 만큼 상체는 거꾸로 돌아 몸 방향을 본다
	t["spine"].y += ahead * 0.5
	t["chest"].y += ahead * 0.4
	t["head"].y += clampf(rad_to_deg(_yaw_rate) * 0.05, -20.0, 20.0)
	var arm := lerpf(walk_arm_deg, lerpf(run_arm_deg, sprint_arm_deg, _sprint), run_t) * go
	if p.stair != 0.0 and _moving: # 계단에서는 느려져도 팔을 평지만큼 흔든다
		arm *= smoothstep(0.1, 0.5, walk_t) / maxf(walk_t, 0.1)
	var elbow := 8.0 + walk_t * 10.0 + run_t * lerpf(80.0, 72.0, _sprint)
	var out := 5.0 - run_t * 4.0 + breath * 1.5
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var fwd := arm_swing * s # 같은 쪽 발과 반대로
		# 팔꿈치는 몸 옆을 스치고, 손은 앞에서 가슴 쪽으로 모이고 뒤에서 허리 옆에 온다. 숙인 몸통에서 팔은 아래로 늘어진다
		t["arm" + "LR"[k]] = Vector3(fwd * arm + lean * lerpf(0.9, 0.35, run_t), s * run_t * (20.0 + 8.0 * fwd), s * out)
		t["elbow" + "LR"[k]] = Vector3(elbow + fwd * go * lerpf(7.0, lerpf(14.0, 20.0, _sprint), run_t), 0, 0)

	# 착지: 무릎이 굽는 만큼 상체를 숙이고 팔을 벌려 균형을 잡는다
	var bow := clampf(_land / land_crouch_max, 0.0, 1.0)
	t["spine"].x -= land_bow_deg * 0.6 * bow
	t["chest"].x -= land_bow_deg * 0.4 * bow
	t["head"].x += land_bow_deg * 0.5 * bow
	for k in 2:
		t["arm" + "LR"[k]] += Vector3(14.0, 0, (-1.0 if k == 0 else 1.0) * 22.0) * bow
		t["elbow" + "LR"[k]].x += 25.0 * bow

	match p.state:
		"jump":
			# 팔을 앞으로 휘둘러 올리며 몸을 펴고, 다리를 접을 때 상체도 웅크린다
			var push := _kick_off()
			_set_arms(t, lerpf(30.0, 105.0, push), lerpf(30.0, 14.0, push), lerpf(40.0, 30.0, push))
			var stride := push * clampf(p.ground_speed / p.run_speed, 0.0, 1.0) # 달리며 뛸 때는 무릎을 든 쪽 팔을 뒤로
			t["arm" + ("L" if _air_lead < 0.0 else "R")].x -= 110.0 * stride
			t["elbowL"].x += 35.0 * stride
			t["elbowR"].x += 35.0 * stride
			t["spine"] = Vector3(lerpf(-12.0, 5.0, push), 0, 0)
			t["chest"] = Vector3(lerpf(-6.0, 4.0, push), 0, 0)
			t["head"] = Vector3(lerpf(8.0, 6.0, push), 0, 0)
		"fall":
			var flail := sin(_time * 14.0) * 10.0 if p.velocity.y < -8.0 else 0.0
			_set_arms(t, 30 + flail, 55 - flail, 25)
			t["spine"] = Vector3(-6, 0, 0)
		"windup":
			_set_arms(t, -30, 15, 20)
			t["spine"] = Vector3(-14, 0, 0)
			t["chest"] = Vector3(-10, 0, 0)
			t["head"] = Vector3(16, 0, 0)
		"hard_landing":
			_set_arms(t, 35, 25, 35)
			t["spine"] = Vector3(-20, 0, 0)
			t["chest"] = Vector3(-14, 0, 0)
			t["head"] = Vector3(10, 0, 0)
		"brake":
			_set_arms(t, 20, 32, 35)
			t["spine"] = Vector3(4, 0, 0)
			t["chest"] = Vector3(0, 0, 0)

	if p.bump > 0.0: # 벽에 부딪혔다: 두 손으로 막고 고개가 앞으로 쏠린다
		var hit := smoothstep(0.0, 0.5, p.bump)
		for k in 2:
			var s := -1.0 if k == 0 else 1.0
			t["arm" + "LR"[k]] = (t["arm" + "LR"[k]] as Vector3).lerp(Vector3(62, 0, s * 12.0), hit)
			t["elbow" + "LR"[k]] = (t["elbow" + "LR"[k]] as Vector3).lerp(Vector3(70, 0, 0), hit)
		t["head"].x -= 14.0 * hit

	var curl := hand_curl_deg if p.state in ["jump", "fall", "hard_landing"] else lerpf(hand_curl_deg, run_curl_deg, run_t)
	_curl = lerpf(_curl, deg_to_rad(curl), 1.0 - exp(-10.0 * delta))
	for k in t:
		var sharp := torso_sharpness
		var goal: Vector3 = t[k]
		if k.begins_with("arm") or k.begins_with("elbow"):
			sharp = arm_sharpness
			if k.begins_with("arm"):
				goal.z -= ARM_REST_OUT * signf(goal.z)
		elif k == "head":
			sharp = head_sharpness
		_cur[k] = (_cur[k] as Vector3).lerp(goal * (PI / 180.0), 1.0 - exp(-sharp * delta))
		_now.bones[k] = Quaternion.from_euler(_cur[k])


func _set_arms(t: Dictionary, forward: float, out: float, elbow: float) -> void:
	t["armL"] = Vector3(forward, 0, -out)
	t["armR"] = Vector3(forward, 0, out)
	t["elbowL"] = Vector3(elbow, 0, 0)
	t["elbowR"] = Vector3(elbow, 0, 0)


# ---------------------------------------------------------------- 배낭

## 어깨에 매달린 추처럼 늦게 따라온다. 등이 막고 있어 뒤로만 뜨고, 닿으면 멈춘다
func _update_pack(delta: float) -> void:
	var p := player
	var load := p.backpack_load
	var accel := clampf((p.ground_speed - _prev_speed) / delta, -16.0, 16.0)
	_prev_speed = p.ground_speed
	_prev_yaw = p.facing_yaw
	var y: float = p.global_position.y + p.get_node("Visual").position.y + _now.hips.y
	var vy := clampf((y - _body_y) / delta, -12.0, 12.0)
	var lift := clampf((vy - _body_vy) / delta, -22.0, 30.0) # 몸이 위로 밀리는 정도. 걸음마다, 착지 때 커진다
	_body_y = y
	_body_vy = vy

	# 힘: 박차면 뒤로 뜨고, 돌면 바깥으로 쏠리고, 몸이 솟으면 처진다. 무거울수록 크게
	var w := lerpf(pack_speed_light, pack_speed_heavy, load)
	var pull := Vector4(
		-accel * 3.6 + minf(lift, 0.0) * 1.6,
		-_yaw_rate * 11.0,
		clampf(-_yaw_rate * p.ground_speed, -12.0, 12.0) * 2.4 - _cur["chest"].z * 60.0,
		-lift * 0.28) * lerpf(0.8, 1.2, load)
	_pack_vel += (pull - _pack * w * w - _pack_vel * 2.0 * w * pack_bounce) * delta
	_pack += _pack_vel * delta
	if _pack.x > 0.0: # 등에 닿았다
		_pack.x = 0.0
		_pack_vel.x = minf(_pack_vel.x, 0.0) - maxf(_pack_vel.x, 0.0) * 0.15
	var side := deg_to_rad(pack_side_deg)
	_now.pack = Vector3(_soft(_pack.x, deg_to_rad(pack_open_deg)), _soft(_pack.y, side), _soft(_pack.z, side))
	_now.pack_y = _soft(_pack.w, pack_drop)


## limit에 가까워질수록 천천히 다가가고 넘지 않는다
static func _soft(x: float, limit: float) -> float:
	return limit * tanh(x / limit)


# ---------------------------------------------------------------- 그리기 (화면 프레임)

func _process(delta: float) -> void:
	if InputMap.has_action("toggle_gait") and Input.is_action_just_pressed("toggle_gait"):
		use_keyframes = not use_keyframes and _tree != null
	if use_keyframes and _tree != null:
		_drive_gait(delta) # 그리기와 배낭은 after_animation이 맡는다
		return
	if is_physics_interpolated_and_enabled():
		apply_pose(Engine.get_physics_interpolation_fraction())
	else:
		apply_pose(1.0)
	_turn_look(delta)
	_idle_layer(delta)
	model.pack_pivot.simulate(delta)


## 이전 틱과 지금 틱 사이의 자세를 뼈에 적용한다. 발은 월드 위치에 맞춘다
func apply_pose(f: float) -> void:
	if not use_keyframes:
		_proc_pose(f)


func _proc_pose(f: float) -> void:
	if _before.bones.is_empty() or _now.bones.is_empty():
		return
	var sk := model.skeleton
	for k in JOINT_BONES:
		sk.set_bone_pose_rotation(JOINT_BONES[k], (_before.bones[k] as Quaternion).slerp(_now.bones[k], f))
	for k in 2:
		var arm: int = [CharacterModel.B.UARM_L, CharacterModel.B.UARM_R][k]
		sk.set_bone_pose_position(arm, sk.get_bone_rest(arm).origin + Vector3.UP * lerpf(_before.shoulders, _now.shoulders, f))
		var bend := Quaternion(Vector3.BACK, _curl * (1.0 if k == 0 else -1.0)) # 손바닥 쪽으로
		sk.set_bone_pose_rotation(CharacterModel.B.KNUCKLE_L + k * 2, bend)
		sk.set_bone_pose_rotation(CharacterModel.B.FINGER_L + k * 2, bend)
	var hips := Transform3D(Basis(_before.hips_rot.slerp(_now.hips_rot, f)), _before.hips.lerp(_now.hips, f))
	var to_local := sk.get_global_transform_interpolated().affine_inverse()
	var turn := to_local.basis.get_rotation_quaternion()
	var ankles := []
	for i in 2:
		ankles.append(to_local * (_before.ankle[i] as Vector3).lerp(_now.ankle[i], f))
	sk.set_bone_pose_position(CharacterModel.B.HIPS, hips.origin)
	sk.set_bone_pose_rotation(CharacterModel.B.HIPS, hips.basis.get_rotation_quaternion())
	for i in 2:
		_solve_leg(LEGS[i], hips, ankles[i], turn * (_before.foot_rot[i] as Quaternion).slerp(_now.foot_rot[i], f))
	model.pack_pivot.rotation = _before.pack.lerp(_now.pack, f)
	model.pack_pivot.position.y = Backpack.AT.y - Backpack.CHEST.y + lerpf(_before.pack_y, _now.pack_y, f)
	model.pack_pivot.scale = Vector3.ONE + Vector3(0.14, 0.1, 0.65) * player.backpack_load # 채울수록 불룩해진다


## 골반과 발목 사이에 허벅지와 정강이를 맞춘다. 무릎은 몸과 발이 향한 쪽으로 굽는다 (계산은 gait.gd)
func _solve_leg(leg: Array, hips: Transform3D, ankle: Vector3, foot: Quaternion) -> void:
	var q := Gait.solve_leg(model.skeleton, leg, hips, ankle, foot)
	for j in 3:
		model.skeleton.set_bone_pose_rotation(leg[j], q[j])
