extends RefCounted
## Détails en pose de repos, intégrés à la surface existante et à son squelette.
const CAPS := ["Hair_Short", "Hair_Long_Male", "Hair_Tied", "Hair_Swept_Male",
	"Hair_Topknot_Male", "Female_Hair_Bob", "Female_Hair_Long_Cap"]

static func _bind(skin: Skin, suffix: String) -> int:
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)).ends_with("_" + suffix):
			return i
	return -1

static func sculpt(arr: Array, part: String, skin: Skin) -> void:
	if skin == null or arr[Mesh.ARRAY_INDEX] == null:
		return
	if part in ["Tunic", "Female_Dress_Sleeves"]:
		_elbows(arr,skin)
	if part == "Body_Hands":
		_hands(arr, skin)
	elif part == "Shoes":
		_shoes(arr, skin)
	elif part in CAPS:
		_fringe(arr, skin, part)

# Anneaux successifs. Les directions des deux axes donnent le sens du parcours.
static func _ring(arr: Array, center: Vector3, u: Vector3, v: Vector3, tint: Color,
		bone: int, connect: bool, count: int, shoe := false) -> void:
	var start: int = arr[Mesh.ARRAY_VERTEX].size()
	for i in count:
		var theta := TAU * float(i) / count
		var x := cos(theta)
		var y := sin(theta)
		var normal := (u.normalized() * x + v.normalized() * y).normalized()
		if normal.is_zero_approx():
			normal = Vector3.UP if connect else Vector3.DOWN
		if shoe:
			x = signf(x) * pow(absf(x), 0.76)
			y = signf(y) * pow(absf(y), 0.76)
		var p := center + u * x + v * y
		arr[Mesh.ARRAY_VERTEX].append(p)
		arr[Mesh.ARRAY_NORMAL].append(normal)
		arr[Mesh.ARRAY_COLOR].append(tint)
		arr[Mesh.ARRAY_TEX_UV].append(Vector2(p.x + p.z * 0.7, p.y) * 5.0)
		var toe := smoothstep(0.10, 0.21, p.z) if shoe else 0.0
		arr[Mesh.ARRAY_BONES].append_array(PackedInt32Array([bone, bone + 1 if shoe else bone, 0, 0]))
		arr[Mesh.ARRAY_WEIGHTS].append_array(PackedFloat32Array([1.0 - toe, toe, 0, 0]))
		if connect:
			var a := start + i
			var b := start + (i + 1) % count
			arr[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([a-count,a,b,a-count,b,b-count]))

static func _shoes(arr: Array, skin: Skin) -> void:
	var left := _bind(skin, "LeftFoot")
	var right := _bind(skin, "RightFoot")
	if left < 0 or right < 0 or _bind(skin,"LeftToeBase") != left + 1 or _bind(skin,"RightToeBase") != right + 1:
		return
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		arr[slot].clear()
	# Hauteur, centre longitudinal, demi-largeur, demi-longueur et valeur du cuir.
	var sections := [
		[0.011,0.085,0.0,0.0,0.32], [0.011,0.085,0.075,0.142,0.32],
		[0.018,0.085,0.079,0.147,0.38], [0.037,0.085,0.079,0.147,0.43],
		[0.040,0.085,0.079,0.147,1.8], [0.046,0.085,0.077,0.145,1.65],
		[0.050,0.085,0.075,0.143,0.93], [0.079,0.082,0.073,0.14,1.14],
		[0.097,0.067,0.070,0.121,1.21], [0.121,0.033,0.068,0.089,0.94],
		[0.14,0.021,0.069,0.077,0.81], [0.155,0.018,0.074,0.079,1.35],
		[0.169,0.018,0.074,0.079,1.26], [0.17,0.018,0.0,0.0,0.5]]
	for bone: int in [left,right]:
		var origin := skin.get_bind_pose(bone).affine_inverse().origin
		for i in sections.size():
			var s: Array = sections[i]
			var center := Vector3(origin.x, s[0] * origin.y / 0.07778, s[1])
			_ring(arr,center,Vector3.RIGHT * s[2],Vector3.FORWARD * s[3],
				Color(s[4],s[4],s[4]),bone,i>0,16,true)

		# Trois brides bombées traversent le cou-de-pied.
		for row in 3:
			for j in 9:
				var x := float(j - 4) / 4.0
				var y := (0.117 - 0.008 * row - 0.021 * x * x) * origin.y / 0.07778
				var center := Vector3(origin.x + x * 0.057, y, 0.134 + 0.025 * row)
				_ring(arr,center,Vector3.UP * 0.004,Vector3.BACK * 0.006,
					Color(2.4,2.0,1.58),bone,j>0,6,true)

static func _fringe(arr: Array, skin: Skin, part: String) -> void:
	var head := _bind(skin, "Head")
	if head < 0:
		return
	var origin := skin.get_bind_pose(head).affine_inverse().origin
	var scale_y := origin.y / 1.575
	var flip := -1.0 if part in ["Hair_Swept_Male","Female_Hair_Bob"] else 1.0
	# Un épi central, une frange de côté puis deux mèches aux tempes.
	for spec: Vector4 in [Vector4(-0.062,-0.102,0.018,0.026),Vector4(-0.066,-0.099,0.058,0.022),Vector4(-0.043,-0.071,0.108,0.03),
			Vector4(-0.017,-0.046,0.096,0.029),Vector4(0.001,-0.017,0.115,0.022),
			Vector4(0.022,0.057,0.106,0.031),Vector4(0.048,0.084,0.086,0.027),
			Vector4(0.067,0.104,0.018,0.029)]:
		for j in 7:
			var t := float(j) / 6.0
			var x := flip * lerpf(spec.x,spec.y,smoothstep(0.0,1.0,t))
			x += flip * 0.012 * sin(t * PI) * cos(spec.x * 30.0)
			var y := lerpf(0.174, spec.z + 0.009 * sin(spec.x * 77.0), t)
			var z := 0.026 + 0.089 * sin(t * 1.94) - 0.046 * pow(x / 0.105,2)
			var center := origin + Vector3(x,y,z) * scale_y
			var width := spec.w * scale_y * (1.0 - pow(t,2)) * (0.22 + 1.04 * sin(t * PI))
			var tone := 0.78 + 0.33 * sin(t * PI) + spec.x
			_ring(arr,center,Vector3.RIGHT * width,Vector3.BACK * width * 0.63,
				Color(tone,tone,tone),head,j>0,8)

# Paumes, doigts fléchis et pouces opposés. Les os de prise restent à leur place.
static func _hands(arr: Array, skin: Skin) -> void:
	var left := _bind(skin, "LeftHand")
	var right := _bind(skin, "RightHand")
	if left < 0 or right < 0:
		return
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		arr[slot].clear()
	for bone: int in [left, right]:
		var origin := skin.get_bind_pose(bone).affine_inverse().origin
		var side := signf(origin.x)
		var unit := absf(origin.x) / 0.55
		var palm := [Vector3(-0.027,0.034,0.035),Vector3(0.027,0.036,0.045),
			Vector3(0.065,0.033,0.05),Vector3(0.093,0.026,0.044),Vector3(0.102,0.001,0.001)]
		for j in palm.size():
			var section: Vector3 = palm[j]
			var center := origin + Vector3(side * section.x, -0.005, 0) * unit
			_ring(arr,center,Vector3.UP * section.y * unit,Vector3.BACK * side * section.z * unit,
				Color(0.98,0.92,0.88),bone,j>0,12)
		for digit in 5:
			var length: float = [0.062,0.076,0.071,0.056,0.055][digit]
			for j in 6:
				var t := float(j) / 5.0
				var radius := (0.015 if digit == 4 else 0.0118) * (1.0 - 0.23 * t - 0.75 * pow(t,8))
				var p := Vector3(0.077 + length * t, -0.004 - 0.029 * t*t, 0.033 - 0.022 * digit)
				if digit == 4:
					p = Vector3(0.03 + length * t, -0.012 - 0.029 * t, 0.029 + 0.027 * sin(t*2.1))
				p.x *= side
				var up := Vector3(side * t * 0.65, 1, 0).normalized()
				_ring(arr,origin + p * unit,up * radius * unit,Vector3.BACK * side * radius * unit,
					Color(1.0,0.93-0.045*t,0.89-0.04*t),bone,j>0,8)

# Les deux bords du pli doivent suivre le même mélange bras/avant-bras.
static func _elbows(arr: Array, skin: Skin) -> void:
	for side in ["Left","Right"]:
		var arm := _bind(skin,side + "Arm")
		var forearm := _bind(skin,side + "ForeArm")
		if arm < 0 or forearm < 0:
			continue
		var joint := skin.get_bind_pose(forearm).affine_inverse().origin
		for i in arr[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
			var along := (p.x - joint.x) * signf(joint.x)
			if absf(along) > 0.095 or absf(p.y - joint.y) > 0.16:
				continue
			var w := smoothstep(-0.085,0.085,along)
			arr[Mesh.ARRAY_BONES][4*i] = arm
			arr[Mesh.ARRAY_BONES][4*i+1] = forearm
			arr[Mesh.ARRAY_WEIGHTS][4*i] = 1.0 - w
			arr[Mesh.ARRAY_WEIGHTS][4*i+1] = w
			arr[Mesh.ARRAY_WEIGHTS][4*i+2] = 0.0
			arr[Mesh.ARRAY_WEIGHTS][4*i+3] = 0.0
