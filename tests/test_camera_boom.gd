extends SceneTree

func _init() -> void:
	await process_frame
	var player = load("res://scripts/player/player.gd")
	var ok: bool = is_equal_approx(player.camera_boom_step(5.0, 0.2, 0.016), 0.2)
	var recovery: float = player.camera_boom_step(0.2, 5.0, 0.016)
	ok = ok and recovery > 0.2 and recovery < 1.0
	ok = ok and is_equal_approx(player.camera_boom_step(0.2, 5.0, 0.0), 0.2)
	print("TEST_CAMERA_BOOM: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
