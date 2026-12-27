extends SceneTree

func _init() -> void:
	var land = load("res://scripts/world/landscape_manager.gd")
	var mat := StandardMaterial3D.new()
	mat.resource_name = "leafsGreen"
	var west := GlbPropLibrary.adapt_material(mat) as StandardMaterial3D
	var canada := GlbPropLibrary.adapt_material(mat, false, "canada") as StandardMaterial3D
	var aus := GlbPropLibrary.adapt_material(mat, false, "outback") as StandardMaterial3D
	var ok := west.albedo_color != canada.albedo_color and canada.albedo_color != aus.albedo_color
	ok = ok and mat.albedo_color == Color.WHITE and canada.metallic == 0.0
	ok = ok and land.river_visual_profile("western") != land.river_visual_profile("canada")
	ok = ok and land.river_visual_profile("canada") != land.river_visual_profile("outback")
	var a := GlbPropLibrary.get_variant_meshes("pine", "western")
	var b := GlbPropLibrary.get_variant_meshes("pine", "canada")
	ok = ok and not a.is_empty() and a.size() == b.size()
	if ok:
		ok = a[0] != b[0] and a[0].get_aabb() == b[0].get_aabb()
	print("TEST_REGIONAL_MATERIALS: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
