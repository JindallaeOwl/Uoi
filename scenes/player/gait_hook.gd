class_name GaitHook
extends SkeletonModifier3D
## AnimationTree가 뼈에 키프레임 자세를 넣은 뒤에 불린다.
## puppet.gd가 그 위에 바닥 높이 맞추기(발 IK)와 몸 기울기 같은 연출을 덧입힌다.

var puppet: Node


func _process_modification() -> void:
	if puppet:
		puppet.after_animation()
