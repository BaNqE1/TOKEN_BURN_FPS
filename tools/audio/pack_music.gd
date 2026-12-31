extends SceneTree
## WAV を圧縮して、繰り返しの設定を付けた .res にする。music.py から呼ばれる


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://audio/music")
	for title: String in ["calm", "tense", "wind", "drive", "clash"]:
		var stream := AudioStreamWAV.load_from_file(OS.get_cmdline_user_args()[0].path_join(title + ".wav"), {"compress/mode": 2})
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(roundf(stream.get_length() * stream.mix_rate))
		var file := "res://audio/music/%s.res" % title
		print(file, " ", error_string(ResourceSaver.save(stream, file)), " %.1f秒 形式%d" % [stream.get_length(), stream.format])
	quit()
