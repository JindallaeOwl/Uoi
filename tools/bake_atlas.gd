extends SceneTree
## 캐릭터 텍스처 아틀라스를 구워 res://art/character_atlas.png 로 저장한다.
## 실행: <console.exe> --headless --path . -s res://tools/bake_atlas.gd
## 배낭만: 끝에 -- --pack
## character_paint.gd나 backpack_paint.gd를 고친 뒤에는 꼭 다시 굽는다 (게임은 저장된 파일을 읽음).

func _initialize() -> void:
	var t := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art"))
	BackpackPaint.new().bake().save_png(ProjectSettings.globalize_path(Backpack.TEX_PATH))
	print("backpack saved (%d ms)" % (Time.get_ticks_msec() - t))
	if "--pack" in OS.get_cmdline_user_args():
		quit()
		return
	var img: Image = CharacterPaint.new().bake()
	img.save_png(ProjectSettings.globalize_path(CharacterModel.ATLAS_PATH))
	FileAccess.open(CharacterModel.STAMP_PATH, FileAccess.WRITE).store_string(CharacterPaint.stamp())
	print("atlas saved (%d ms)" % (Time.get_ticks_msec() - t))
	quit()