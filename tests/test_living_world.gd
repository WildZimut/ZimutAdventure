extends SceneTree

func _init() -> void:
	await process_frame
	var flock_script = load("res://scripts/vfx/scenic_flock.gd")
	var flock := flock_script.new() as Node3D
	root.add_child(flock)
	var ok: bool = flock.get_child_count() == 5 and flock_script.is_flight_weather(12.0, "clear")
	ok = ok and not flock_script.is_flight_weather(1.0, "clear") and not flock_script.is_flight_weather(12.0, "snow")
	flock.call("set_fx_level", 2)
	ok = ok and flock.get("_allowed") == 0
	var marks := Footprints.new()
	root.add_child(marks)
	marks.try_spawn(Vector3.ZERO, 0.0, true, 1.0)
	marks.try_spawn(Vector3(0, 0, 1), 0.0, true, 1.0)
	ok = ok and marks.mark_count() == 1
	marks.try_spawn(Vector3(0, 0, 50), 0.0, true, 1.0)
	ok = ok and marks.mark_count() == 1
	marks.set_fx_level(2)
	ok = ok and marks.mark_count() == 0
	print("TEST_LIVING_WORLD: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
