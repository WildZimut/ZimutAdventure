class_name DomesticAnimal
extends PassiveAnimal
## Animal domestique : vache, mouton, chèvre, poule, cheval, chien.
## On les apprivoise en les nourrissant (quelques fois). Ensuite :
##  - bétail (vache, mouton, chèvre, poule) : reste près de son enclos et produit du lait,
##    de la laine ou des œufs, à récolter ;
##  - cheval : se monte (déplacement bien plus rapide) ;
##  - chien : suit le joueur (ou reste sur place) et améliore la chasse.

signal state_changed(animal)

const DOMESTIC := {
	"cow": {"scale": 1.3, "fur": Color(0.94, 0.92, 0.88), "belly": Color(0.86, 0.8, 0.74),
			"ear": 0.12, "neck": 0.2, "hop": 0.0, "speed": 0.7,
			"tail_len": 0.55, "tail_color": Color(0.2, 0.17, 0.15)},
	"sheep": {"scale": 0.8, "fur": Color(0.93, 0.92, 0.86), "belly": Color(0.22, 0.18, 0.16),
			"ear": 0.1, "neck": 0.2, "hop": 0.0, "speed": 0.8,
			"tail_len": 0.16, "tail_color": Color(0.93, 0.92, 0.86)},
	"goat": {"scale": 0.8, "fur": Color(0.58, 0.52, 0.45), "belly": Color(0.86, 0.82, 0.74),
			"ear": 0.14, "neck": 0.26, "hop": 0.05, "speed": 1.0,
			"tail_len": 0.2},
	"chicken": {"scale": 0.3, "fur": Color(0.96, 0.95, 0.9), "belly": Color(0.85, 0.5, 0.2),
			"ear": 0.0, "neck": 0.12, "hop": 0.02, "speed": 0.8},
	"horse": {"scale": 1.5, "fur": Color(0.47, 0.29, 0.15), "belly": Color(0.3, 0.19, 0.1),
			"ear": 0.14, "neck": 0.52, "hop": 0.0, "speed": 1.6,
			"tail_len": 0.8, "tail_color": Color(0.12, 0.08, 0.05)},
	"dog": {"scale": 0.62, "fur": Color(0.62, 0.45, 0.27), "belly": Color(0.92, 0.86, 0.74),
			"ear": 0.13, "neck": 0.22, "hop": 0.04, "speed": 1.8,
			"tail_len": 0.5},
}

const LIVESTOCK := ["cow", "sheep", "goat", "chicken"]
## Nourriture acceptée (la première disponible dans le sac est utilisée).
const FOOD := {
	"cow": ["item_wheat", "item_vegetables", "item_berries"],
	"sheep": ["item_wheat", "item_vegetables", "item_berries"],
	"goat": ["item_wheat", "item_vegetables", "item_berries"],
	"chicken": ["item_grain_seeds", "item_seeds"],
	"horse": ["item_vegetables", "item_berries"],
	"dog": ["item_cooked_meat", "item_raw_meat"],
}
## Nombre de repas pour gagner la confiance de l'animal.
const TRUST_NEEDED := {"cow": 3, "sheep": 3, "goat": 3, "chicken": 2, "horse": 4, "dog": 2}
## Niveau du personnage requis pour apprivoiser.
const TAME_LEVEL := {"cow": 1, "sheep": 1, "goat": 1, "chicken": 1, "horse": 5, "dog": 3}
## Production : objet, délai (s), quantité, invite, outil équipé éventuel.
const PRODUCTS := {
	"cow": {"item": "item_milk", "seconds": 150.0, "amount": 2, "prompt": "ACTION_MILK", "tool": ""},
	"goat": {"item": "item_milk", "seconds": 120.0, "amount": 1, "prompt": "ACTION_MILK", "tool": ""},
	"sheep": {"item": "item_wool", "seconds": 180.0, "amount": 2, "prompt": "ACTION_SHEAR", "tool": "tool_sickle"},
	"chicken": {"item": "item_egg", "seconds": 90.0, "amount": 1, "prompt": "ACTION_EGGS", "tool": ""},
}

## En enclos : l'animal reste dans la clôture et produit plus vite.
const PEN_PRODUCTION_FACTOR := 0.6
## L'animal mange ce qu'on lui tend : court délai avant le repas suivant.
const EAT_SECONDS := 1.3
## Un animal sauvage ne fuit que si l'on arrive en courant (distance en mètres).
const SPOOK_DISTANCE := 4.0
const SPOOK_DISTANCE_SHY := 6.0
## Distance à laquelle il s'arrête et regarde le joueur qui lui apporte à manger.
const CURIOUS_DISTANCE := 4.5
const PIPS_VISIBLE_DISTANCE := 8.0

var tamed: bool = false
var penned: bool = false
var is_livestock: bool = false
var trust: int = 0
var spawn_key: String = ""
var following: bool = true
var mounted: bool = false
## Appelé au sifflet : le cheval galope vers le joueur, puis reprend sa vie normale.
var summoned: bool = false
var _summon_left: float = 0.0
const SUMMON_SECONDS := 40.0
const SUMMON_MAX_DISTANCE := 120.0
var ready_at: float = 0.0
## Ranch : enclos vers lequel la bête est menée, et trajet (points de passage) en cours.
var herd_pen: Node3D = null
## Enclos où vit la bête (quand elle est « penned »).
var _home_pen: Node3D = null
var _fence_time: float = 0.0
const PEN_INNER_MARGIN := 1.4
const FENCE_RESCUE_SECONDS := 1.5
## Chien de garde : posté près de l'enclos (ou là où on l'a laissé), il chasse les prédateurs.
var guarding: bool = false
## Enclos gardé (identifiant), vide si le chien garde un endroit quelconque.
var guard_pen_id: String = ""
## Rentrée du soir : bête menée à l'enclos par la routine du ranch (elle ressort à l'aube).
var auto_penned: bool = false
var _guard_cd: float = 0.0
const GUARD_RADIUS := 16.0
const GUARD_BITE_RANGE := 2.2
const GUARD_PEN_DISTANCE := 60.0
var _route: Array = []
var _route_left: float = 0.0
var _route_pen_on_arrival: bool = false
const ROUTE_SECONDS := 90.0
const ROUTE_STUCK_SECONDS := 1.5
var _sidestep_left: float = 0.0
var _sidestep_sign: float = 1.0

var _interaction: Area3D
var _indicator: MeshInstance3D
var _time_offset: float = 0.0
var _indicator_time: float = 0.0
var _eat_left: float = 0.0
var _curious: bool = false
var _pips: Array[MeshInstance3D] = []
var _pip_root: Node3D
var _pip_full: StandardMaterial3D
var _pip_empty: StandardMaterial3D

func _species_config() -> Dictionary:
	return DOMESTIC.get(species, DOMESTIC["cow"])

func _ready() -> void:
	super._ready()
	add_to_group("domestic")
	wander_radius = 12.0 if species == "horse" else 8.0
	_interaction = AnimalInteraction.create(self)
	add_child(_interaction)
	_build_indicator()
	_build_pips()
	_refresh_tamed_state()

## Les animaux domestiques ne sont jamais des cibles pour l'arc.
func is_huntable() -> bool:
	return false

# --- Temps ------------------------------------------------------------------------

func _now() -> float:
	return Time.get_unix_time_from_system() + _time_offset

## API de test : fait avancer l'horloge de production.
func advance_time(seconds: float) -> void:
	_time_offset += seconds
	_update_indicator()

func is_product_ready() -> bool:
	return tamed and PRODUCTS.has(species) and _now() >= ready_at

# --- Interaction --------------------------------------------------------------------

## Toujours disponible, sauf pendant que l'animal mange ce qu'on vient de lui donner.
func can_interact_now() -> bool:
	return mounted or _eat_left <= 0.0

func _level_locked() -> bool:
	var progression := InteractionManager.get_progression()
	return progression != null and not bool(progression.call("meets_level", int(TAME_LEVEL.get(species, 1))))

func get_prompt_key() -> String:
	if mounted:
		return "ACTION_DISMOUNT"
	if not tamed:
		if _level_locked():
			return "ACTION_TAME_LEVEL"
		return "ACTION_TAME_WITH_FOOD" if _food_item() != "" else "ACTION_NEED_FOOD_LIST"
	match species:
		"horse":
			return "ACTION_MOUNT"
		"dog":
			if following:
				return "ACTION_DOG_STAY"
			return "ACTION_DOG_FOLLOW" if guarding else "ACTION_DOG_GUARD"
	if PRODUCTS.has(species):
		return String(PRODUCTS[species]["prompt"]) if is_product_ready() else "ACTION_PET"
	return "ACTION_INTERACT"

func interact_with(interactor: Node3D) -> void:
	if mounted:
		dismount(interactor)
	elif not tamed:
		_feed()
	elif species == "horse":
		mount(interactor)
	elif species == "dog":
		_cycle_dog_order()
	elif is_product_ready():
		_voice()
		_collect_product()
	else:
		_pet()

## Caresse : l'animal répond, et l'on apprend dans combien de temps il produira.
func _pet() -> void:
	_voice()
	if is_on_floor():
		velocity.y = 2.2
	if not PRODUCTS.has(species):
		return
	var product: Dictionary = PRODUCTS[species]
	var remaining := maxf(0.0, ready_at - _now())
	_toast(tr("TOAST_PRODUCT_WAIT") % [tr("ANIMAL_" + species.to_upper()), tr("ITEM_" + String(product["item"]).to_upper()), format_wait(remaining)])

## « 45 s » ou « 2 min 10 ».
static func format_wait(seconds: float) -> String:
	var total := int(ceilf(seconds))
	if total < 60:
		return "%d s" % total
	return "%d min %02d" % [total / 60, total % 60]

## Cri de chaque espèce : événement sonore, volume (dB), hauteur min / max.
const VOICES := {
	"chicken": ["cluck", -6.0, 0.9, 1.15],
	"cow": ["moo", -2.0, 0.92, 1.05],
	"sheep": ["baa", -4.0, 0.92, 1.08],
	"goat": ["baa", -4.0, 1.2, 1.38],
	"horse": ["neigh", -4.0, 0.92, 1.05],
	"dog": ["bark", -3.0, 0.92, 1.1],
}
## De temps en temps, l'animal se fait entendre tout seul (si le joueur est assez près).
const IDLE_VOICE_MIN := 25.0
const IDLE_VOICE_MAX := 70.0
const IDLE_VOICE_RANGE := 35.0
var _idle_voice_left: float = -1.0

## Cri de l'animal (poule, vache, chien...), placé sur lui dans l'espace.
func _voice() -> void:
	var sfx := InteractionManager.get_sfx()
	if sfx == null or not VOICES.has(species):
		return
	var voice: Array = VOICES[species]
	if sfx.has_method("play_event_at") and is_inside_tree():
		sfx.call("play_event_at", voice[0], global_position + Vector3(0.0, 1.0, 0.0), float(voice[1]),
				randf_range(float(voice[2]), float(voice[3])))
	elif sfx.has_method("play_event"):
		sfx.call("play_event", voice[0], float(voice[1]) - 4.0, randf_range(float(voice[2]), float(voice[3])))

func _update_idle_voice(delta: float) -> void:
	if _idle_voice_left < 0.0:
		_idle_voice_left = _rng.randf_range(IDLE_VOICE_MIN * 0.3, IDLE_VOICE_MAX)
	_idle_voice_left -= delta
	if _idle_voice_left > 0.0:
		return
	_idle_voice_left = _rng.randf_range(IDLE_VOICE_MIN, IDLE_VOICE_MAX)
	if _player != null and is_instance_valid(_player) and not mounted \
			and _player.global_position.distance_to(global_position) < IDLE_VOICE_RANGE:
		_voice()

## Nourriture affichée dans l'invite d'apprivoisement : l'item disponible dans le
## sac, sinon la liste des nourritures acceptées (noms localisés).
func get_prompt_args() -> Array:
	if mounted or tamed:
		return []
	if _level_locked():
		return [int(TAME_LEVEL.get(species, 1))]
	var inventory := InteractionManager.get_inventory()
	for item_id in FOOD.get(species, []):
		if inventory != null and inventory.has_item(item_id, 1):
			# Nourriture disponible et progression de la confiance (repas donnés / requis).
			return [tr("ITEM_" + String(item_id).to_upper()), trust, int(TRUST_NEEDED.get(species, 3))]
	var names: PackedStringArray = []
	for item_id in FOOD.get(species, []):
		names.append(tr("ITEM_" + String(item_id).to_upper()))
	return [" / ".join(names)] if not names.is_empty() else []

func _food_item() -> String:
	var inventory := InteractionManager.get_inventory()
	if inventory == null:
		return ""
	for item_id in FOOD.get(species, []):
		if inventory.has_item(item_id, 1):
			return item_id
	return ""

func _feed() -> void:
	var progression := InteractionManager.get_progression()
	var required: int = TAME_LEVEL.get(species, 1)
	if progression != null and not bool(progression.call("meets_level", required)):
		_toast(tr("TOAST_TAME_LEVEL") % [tr("ANIMAL_" + species.to_upper()), required])
		return
	var food := _food_item()
	if food == "":
		var names: PackedStringArray = []
		for item_id in FOOD.get(species, []):
			names.append(tr("ITEM_" + String(item_id).to_upper()))
		_toast(tr("TOAST_NEED_FOOD") % [tr("ANIMAL_" + species.to_upper()), " / ".join(names)])
		return
	InteractionManager.get_inventory().call("remove_item", food, 1)
	trust += 1
	# L'animal baisse la tête et mange : un court instant avant le repas suivant.
	_eat_left = EAT_SECONDS
	_mode = Mode.GRAZE
	_mode_left = EAT_SECONDS
	_voice()
	if PlatformInfo.is_touch():
		Input.vibrate_handheld(25)
	var needed: int = TRUST_NEEDED.get(species, 3)
	_update_pips()
	if trust >= needed:
		tame()
	else:
		_toast(tr("TOAST_TRUST") % [tr("ANIMAL_" + species.to_upper()), trust, needed])

## L'animal est apprivoisé : il adopte son emplacement actuel comme territoire.
func tame() -> void:
	tamed = true
	trust = int(TRUST_NEEDED.get(species, 3))
	_center = global_position
	ready_at = _now() + float(PRODUCTS[species]["seconds"]) if PRODUCTS.has(species) else 0.0
	_refresh_tamed_state()
	_try_join_pen()
	var progression := InteractionManager.get_progression()
	if progression != null:
		progression.call("add_stat", "stat_tamed", 1)
		progression.call("add_stat", "stat_tamed_" + species, 1)
		if LIVESTOCK.has(species):
			progression.call("add_stat", "stat_tamed_livestock", 1)
		elif species == "dog":
			progression.call("add_stat", "stat_dog", 1)
		elif species == "horse":
			progression.call("add_stat", "stat_horse", 1)
		progression.call("add_xp_for", "tame")
	# Annonce avec ce que l'animal apporte désormais (lait, monture, aide à la chasse...).
	_toast(tr("TOAST_TAMED") % tr("ANIMAL_" + species.to_upper()) + " " + tr("HINT_TAMED_" + species.to_upper()), 4.0)
	var sfx := InteractionManager.get_sfx()
	if sfx != null and sfx.has_method("play_event"):
		sfx.call("play_event", "chime")
	_update_pips()
	state_changed.emit(self)

func _collect_product() -> void:
	var product: Dictionary = PRODUCTS[species]
	var tool_id := String(product["tool"])
	var inventory := InteractionManager.get_inventory()
	if inventory == null:
		return
	if tool_id != "" and not inventory.is_equipped(tool_id):
		_toast(tr("TOAST_NEED_SICKLE_SHEAR"))
		return
	harvest()

## Ordres du chien, un clic à chaque fois : suit → reste ici → monte la garde → suit...
func _cycle_dog_order() -> void:
	_voice()
	if following:
		stay_here()
		_toast(tr("TOAST_DOG_STAY"))
	elif not guarding:
		order_guard()
	else:
		follow_player()
		_toast(tr("TOAST_DOG_FOLLOW"))
	state_changed.emit(self)

func stay_here() -> void:
	following = false
	guarding = false
	guard_pen_id = ""
	_route.clear()
	_center = global_position
	state_changed.emit(self)

func follow_player() -> void:
	guarding = false
	guard_pen_id = ""
	following = true
	_route.clear()
	state_changed.emit(self)

## Poste le chien de garde : à l'enclos le plus proche s'il y en a un, sinon sur place.
func order_guard(pen: Node3D = null) -> void:
	following = false
	guarding = true
	var post: Node3D = pen
	var best := GUARD_PEN_DISTANCE
	if post == null and is_inside_tree():
		for candidate in get_tree().get_nodes_in_group("pens"):
			var distance := global_position.distance_to(candidate.global_position)
			if distance < best:
				best = distance
				post = candidate
	wander_radius = 4.0
	guard_pen_id = String(post.get("pen_id")) if post != null else ""
	if post != null and post.global_position.distance_to(global_position) > 150.0:
		global_position = post.call("gate_outside") + Vector3(0.0, 0.5, 0.0)
	state_changed.emit(self)
	if post != null:
		_set_route([post.call("gate_outside"), post.call("gate_inside"), post.global_position], false)
		_toast(tr("TOAST_DOG_GUARD_PEN"))
	else:
		_center = global_position
		_toast(tr("TOAST_DOG_GUARD"))

## Garde : le chien fonce sur le prédateur le plus proche du poste et le mord. Vrai s'il agit.
func _guard_tick(delta: float) -> bool:
	_guard_cd = maxf(0.0, _guard_cd - delta)
	var target: Node3D = null
	var best := GUARD_RADIUS
	for predator in get_tree().get_nodes_in_group("predators"):
		if not is_instance_valid(predator) or bool(predator.get("_dead")):
			continue
		var distance: float = _center.distance_to(predator.global_position)
		if distance < best:
			best = distance
			target = predator
	if target == null:
		return false
	var offset := target.global_position - global_position
	offset.y = 0.0
	var gap := offset.length()
	if gap <= GUARD_BITE_RANGE:
		if _guard_cd <= 0.0 and target.has_method("hit"):
			_guard_cd = 1.2
			_voice()
			target.call("hit", 1, global_position)
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		_face_direction(offset.normalized(), delta)
		return true
	var wanted: Vector3 = offset / gap * FLEE_SPEED * 0.9 * float(_config["speed"])
	_track_stuck(wanted, delta)
	velocity.x = move_toward(velocity.x, wanted.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, wanted.z, 30.0 * delta)
	_face_direction(wanted.normalized(), delta)
	return true

## Récolte le produit de la bête (lait, œufs, laine) sans message : renvoie {"item", "amount"},
## ou {} si rien n'est prêt ou si l'outil manque (faucille pour la laine).
func harvest() -> Dictionary:
	if not tamed or not PRODUCTS.has(species) or not is_product_ready():
		return {}
	var product: Dictionary = PRODUCTS[species]
	var tool_id := String(product["tool"])
	var inventory := InteractionManager.get_inventory()
	if inventory == null:
		return {}
	if tool_id != "" and not inventory.is_equipped(tool_id):
		return {}
	var amount := int(product["amount"])
	# Faucille en fer : une laine de plus.
	if tool_id != "" and bool(inventory.call("is_iron_tool", tool_id)):
		amount += 1
	var progression := InteractionManager.get_progression()
	if progression != null:
		amount = int(progression.call("roll_loot", amount))
		progression.call("add_stat", "stat_products", 1)
		progression.call("add_xp_for", "product")
	inventory.call("add_item", String(product["item"]), amount)
	ready_at = _now() + _production_seconds()
	_update_indicator()
	state_changed.emit(self)
	return {"item": String(product["item"]), "amount": amount}

## Vrai si la récolte demanderait la faucille, que le joueur n'a pas en main.
func needs_missing_tool() -> bool:
	if not tamed or not PRODUCTS.has(species) or not is_product_ready():
		return false
	var tool_id := String(PRODUCTS[species]["tool"])
	if tool_id == "":
		return false
	var inventory := InteractionManager.get_inventory()
	return inventory == null or not inventory.is_equipped(tool_id)

## Un prédateur est passé : la bête, effrayée, produit avec retard.
func scare_by_predator() -> void:
	if not tamed:
		return
	if PRODUCTS.has(species):
		ready_at = maxf(ready_at, _now()) + 120.0
		_update_indicator()
	_toast(tr("TOAST_RAIDED") % tr("ANIMAL_" + species.to_upper()))
	state_changed.emit(self)

func _production_seconds() -> float:
	var seconds := float(PRODUCTS[species]["seconds"])
	return seconds * pen_production_factor()

## Un enclos accélère la production, d'autant plus qu'il est amélioré (niveau 1 : 0,6 ; 2 : 0,5 ; 3 : 0,4).
func pen_production_factor() -> float:
	if not penned:
		return 1.0
	var level := 1
	if is_inside_tree():
		for pen in get_tree().get_nodes_in_group("pens"):
			if bool(pen.call("contains", global_position)):
				level = int(pen.get("level"))
				break
	return maxf(0.3, PEN_PRODUCTION_FACTOR - 0.1 * float(level - 1))

## Entre dans un enclos : l'animal s'y installe et ne quitte plus ses abords.
func enter_pen(spot: Vector3, radius: float) -> void:
	penned = true
	_home_pen = _pen_at(spot)
	global_position = spot + Vector3(0.0, 0.5, 0.0)
	velocity = Vector3.ZERO
	_center = spot
	wander_radius = radius
	_start_walk()
	state_changed.emit(self)

## Enclos qui contient ce point (null sinon).
func _pen_at(point: Vector3) -> Node3D:
	if not is_inside_tree():
		return null
	for pen in get_tree().get_nodes_in_group("pens"):
		if bool(pen.call("contains", point)):
			return pen
	return null

## En enclos, la bête choisit ses buts à l'intérieur de la clôture (sinon elle pousse contre
## la barrière et finit par s'y coincer).
func _start_walk() -> void:
	super._start_walk()
	if penned and _home_pen != null and is_instance_valid(_home_pen):
		var limit := float(_home_pen.call("half")) - PEN_INNER_MARGIN
		var local: Vector3 = _home_pen.to_local(_target)
		local.x = clampf(local.x, -limit, limit)
		local.z = clampf(local.z, -limit, limit)
		_target = _home_pen.to_global(local)

## Coincée sur la clôture (ou passée par-dessus) : au bout d'un instant, on la remet dedans.
func _keep_inside_pen(delta: float) -> void:
	if not penned or not _route.is_empty() or mounted:
		_fence_time = 0.0
		return
	if _home_pen == null or not is_instance_valid(_home_pen):
		_home_pen = _pen_at(global_position)
		if _home_pen == null:
			return
	var half := float(_home_pen.call("half"))
	var local: Vector3 = _home_pen.to_local(global_position)
	if absf(local.x) < half - 0.55 and absf(local.z) < half - 0.55:
		_fence_time = 0.0
		return
	_fence_time += delta
	if _fence_time < FENCE_RESCUE_SECONDS:
		return
	_fence_time = 0.0
	var limit := half - PEN_INNER_MARGIN
	local.x = clampf(local.x, -limit, limit)
	local.z = clampf(local.z, -limit, limit)
	local.y = 0.0
	var spot: Vector3 = _home_pen.to_global(local)
	global_position = Vector3(spot.x, _home_pen.global_position.y + 0.6, spot.z)
	velocity = Vector3.ZERO
	_center = _home_pen.global_position
	_start_walk()

## Cherche un enclos de la région pour y installer l'animal qui vient d'être apprivoisé.
func _try_join_pen() -> void:
	if not is_inside_tree() or not is_livestock or penned:
		return
	for pen in get_tree().get_nodes_in_group("pens"):
		if pen.global_position.distance_to(global_position) <= 40.0 and pen.admit(self):
			_toast(tr("TOAST_PENNED"))
			return

func answers_whistle() -> bool:
	if species == "horse":
		return not penned and herd_pen == null
	if species == "dog":
		return not guarding
	return false

## Bêtes qu'on peut mettre en enclos : le bétail, et les chevaux (par la fenêtre Ranch).
func can_be_penned() -> bool:
	return is_livestock or species == "horse"

func _refresh_tamed_state() -> void:
	is_livestock = LIVESTOCK.has(species)
	if tamed:
		add_to_group("tamed")
		# Un chien apprivoisé remue joyeusement la queue.
		if species == "dog":
			_tail_speed = 11.0
			_tail_amp = 0.6
	wander_radius = (12.0 if species == "horse" else 8.0)

## Il mange aussi ce qu'on vient de lui tendre.
func _is_grazing() -> bool:
	return super._is_grazing() or _eat_left > 0.0

# --- Monture ----------------------------------------------------------------------------

func mount(rider: Node3D) -> void:
	if rider == null or not rider.has_method("mount"):
		return
	# Monter un cheval de l'enclos le fait sortir de l'enclos.
	if penned:
		penned = false
		auto_penned = false
		_home_pen = null
		state_changed.emit(self)
	mounted = true
	_player = rider
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	rider.call("mount", self)
	InteractionManager.set_forced_target(_interaction)
	_toast(tr("TOAST_MOUNTED"))

func dismount(rider: Node3D) -> void:
	mounted = false
	collision_layer = 1
	collision_mask = 1
	if rider != null:
		var side := rider.global_transform.basis.x.normalized()
		var spot := rider.global_position + side * 1.4
		# Pas à l'intérieur d'un abri : on essaie l'autre côté, puis l'arrière.
		for candidate in [side * 1.4, -side * 1.4, rider.global_transform.basis.z.normalized() * 2.2]:
			spot = rider.global_position + candidate
			if not _inside_shelter(spot):
				break
		global_position = spot
		if rider.has_method("dismount"):
			rider.call("dismount")
	_center = global_position
	velocity = Vector3.ZERO
	state_changed.emit(self)

func _inside_shelter(point: Vector3) -> bool:
	if not is_inside_tree():
		return false
	for structure in get_tree().get_nodes_in_group("structures"):
		if structure.has_method("contains_point") and bool(structure.call("contains_point", point)):
			return true
	return false

func _physics_process(delta: float) -> void:
	if mounted and _player != null and is_instance_valid(_player):
		global_position = _player.global_position
		var rider_velocity: Vector3 = _player.get("velocity") if _player.get("velocity") != null else Vector3.ZERO
		var flat := Vector3(rider_velocity.x, 0.0, rider_velocity.z)
		if flat.length() > 0.4:
			rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), minf(1.0, 10.0 * delta))
		else:
			# À l'arrêt, le cheval s'aligne sur le regard du cavalier (qui regarde vers -Z) :
			# sinon on resterait assis en travers après être monté.
			rotation.y = lerp_angle(rotation.y, _player.rotation.y + PI, minf(1.0, 8.0 * delta))
		velocity = flat
		_fleeing = flat.length() > 6.5
		_animate(delta)
		return
	_eat_left = maxf(0.0, _eat_left - delta)
	_update_idle_voice(delta)
	_face_pips_to_camera()
	super._physics_process(delta)
	_keep_inside_pen(delta)
	_indicator_time += delta
	if _indicator_time > 0.5:
		_indicator_time = 0.0
		_update_indicator()
		_update_curiosity()

# --- Comportement ---------------------------------------------------------------------

## Un animal pas encore apprivoisé se laisse approcher au pas : il ne détale que si
## l'on arrive en courant (cheval et chien sont un peu plus craintifs).
func _scare_direction() -> Vector3:
	if tamed or _eat_left > 0.0 or _player == null or not is_instance_valid(_player):
		return Vector3.ZERO
	if not _player.has_method("is_sprinting") or not bool(_player.call("is_sprinting")):
		return Vector3.ZERO
	var away := global_position - _player.global_position
	away.y = 0.0
	var limit := SPOOK_DISTANCE_SHY if (species == "horse" or species == "dog") else SPOOK_DISTANCE
	var distance := away.length()
	if distance >= limit or distance < 0.001:
		return Vector3.ZERO
	return away / distance

## Le joueur approche avec de quoi le nourrir : l'animal s'arrête et le regarde.
func _update_curiosity() -> void:
	_curious = false
	var near := false
	if not tamed and _player != null and is_instance_valid(_player) and _player.is_inside_tree() and is_inside_tree():
		var distance := _player.global_position.distance_to(global_position)
		near = distance <= PIPS_VISIBLE_DISTANCE
		_curious = distance <= CURIOUS_DISTANCE and _food_item() != "" and not _level_locked()
	for pip in _pips:
		pip.visible = near and not tamed

func _update_behavior(delta: float) -> void:
	if (_player == null or not is_instance_valid(_player)) and is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not _route.is_empty() and not mounted:
		if _follow_route(delta):
			return
	if species == "dog" and tamed and guarding and _route.is_empty() and _guard_tick(delta):
		return
	if species == "dog" and tamed and following and _player != null and is_instance_valid(_player):
		_follow_player(delta)
		return
	if summoned and tamed and not mounted and _player != null and is_instance_valid(_player):
		_summon_left -= delta
		var gap := _player.global_position - global_position
		gap.y = 0.0
		if gap.length() <= 3.2 or _summon_left <= 0.0:
			summoned = false
			_center = global_position
		else:
			_follow_player(delta)
			return
	if not tamed and (_curious or _eat_left > 0.0) and _scare_direction() == Vector3.ZERO and _player != null and is_instance_valid(_player):
		_wait_for_player(delta)
		return
	super._update_behavior(delta)

## Immobile, tourné vers le joueur (tête baissée pendant qu'il mange).
func _wait_for_player(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	_fleeing = false
	_mode = Mode.GRAZE if _eat_left > 0.0 else Mode.WALK
	_mode_left = maxf(_mode_left, 0.5)
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		_face_direction(to_player.normalized(), delta)

func _follow_player(delta: float) -> void:
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	if distance > 45.0 and species != "horse":
		global_position = _player.global_position + Vector3(2.0, 1.0, 2.0)
		return
	var wanted := Vector3.ZERO
	var speed_scale: float = _config["speed"]
	if distance > 3.0:
		wanted = to_player / distance * (WANDER_SPEED if distance < 7.0 else FLEE_SPEED * 0.9) * speed_scale
	_fleeing = distance > 7.0
	_track_stuck(wanted, delta)
	velocity.x = move_toward(velocity.x, wanted.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, wanted.z, 30.0 * delta)
	if wanted.length_squared() > 0.01:
		_face_direction(wanted.normalized(), delta)

## Les animaux domestiques ne se chassent pas : la flèche les effraie, sans les blesser.
func take_arrow_hit(from_position: Vector3) -> void:
	var away := global_position - from_position
	away.y = 0.0
	if away.length_squared() > 0.001:
		_target = global_position + away.normalized() * wander_radius
	_mode = Mode.WALK
	_mode_left = 4.0

# --- Persistance --------------------------------------------------------------------------

func get_state() -> Dictionary:
	return {"key": spawn_key, "species": species, "pos": _center if not mounted else global_position,
			"ready_at": ready_at, "following": following, "penned": penned, "guarding": guarding, "auto": auto_penned, "guard_pen": guard_pen_id}

func apply_state(state: Dictionary) -> void:
	tamed = true
	trust = int(TRUST_NEEDED.get(species, 3))
	ready_at = float(state.get("ready_at", 0.0))
	following = bool(state.get("following", true))
	guarding = bool(state.get("guarding", false)) and not following
	guard_pen_id = String(state.get("guard_pen", "")) if guarding else ""
	penned = bool(state.get("penned", false))
	auto_penned = penned and bool(state.get("auto", false))
	if penned:
		wander_radius = 3.0
	spawn_key = String(state.get("key", spawn_key))
	if is_inside_tree():
		_center = global_position
		_refresh_tamed_state()
		_update_indicator()

# --- Indicateur de production ----------------------------------------------------------------

func _build_indicator() -> void:
	_indicator = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	sphere.radial_segments = 8
	sphere.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.92, 0.35)
	sphere.material = material
	_indicator.mesh = sphere
	_indicator.position = Vector3(0.0, 1.3 * float(_config["scale"]) + 0.5, 0.0)
	_indicator.visible = false
	add_child(_indicator)

func _update_indicator() -> void:
	if _indicator != null:
		_indicator.visible = is_product_ready()

# --- Confiance : une pastille par repas, au-dessus de l'animal -------------------------------

func _build_pips() -> void:
	_pip_full = StandardMaterial3D.new()
	_pip_full.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pip_full.albedo_color = Color(1.0, 0.42, 0.55)
	_pip_empty = StandardMaterial3D.new()
	_pip_empty.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pip_empty.albedo_color = Color(0.16, 0.14, 0.14)
	var needed := int(TRUST_NEEDED.get(species, 3))
	var top := 1.3 * float(_config["scale"]) + 0.55
	_pip_root = Node3D.new()
	_pip_root.position = Vector3(0.0, top, 0.0)
	add_child(_pip_root)
	for i in needed:
		var pip := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.1
		sphere.height = 0.2
		sphere.radial_segments = 8
		sphere.rings = 4
		pip.mesh = sphere
		pip.position = Vector3((float(i) - float(needed - 1) * 0.5) * 0.3, 0.0, 0.0)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pip.visible = false
		_pip_root.add_child(pip)
		_pips.append(pip)
	_update_pips()

## La rangée de pastilles reste de face, quel que soit l'angle de vue.
func _face_pips_to_camera() -> void:
	if tamed or _pip_root == null or _pips.is_empty() or not _pips[0].visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_pip_root.global_rotation = Vector3(0.0, camera.global_rotation.y, 0.0)

func _update_pips() -> void:
	for i in _pips.size():
		_pips[i].material_override = _pip_full if i < trust else _pip_empty
		if tamed:
			_pips[i].visible = false

func _toast(message: String, duration: float = 2.2) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var hud := tree.get_first_node_in_group("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast(message, duration)

# --- Modèle ---------------------------------------------------------------------------------

func _build_model() -> void:
	if species == "chicken":
		_build_chicken()
		return
	super._build_model()
	# Les vrais modèles animés ont déjà cornes, crinière, laine…
	if _rig == null:
		_decorate()

## Détails propres à chaque espèce, ajoutés au modèle de base à quatre pattes.
func _decorate() -> void:
	var dark := _material(Color(0.14, 0.1, 0.08))
	match species:
		"cow":
			var patch := _material(Color(0.16, 0.13, 0.12))
			for spot in [Vector3(0.22, 0.95, 0.15), Vector3(-0.2, 0.88, -0.2), Vector3(0.18, 0.82, -0.3), Vector3(-0.24, 1.0, 0.3)]:
				_add_mesh(_model, _sphere(0.13), patch, spot, Vector3.ZERO, Vector3(0.8, 1.0, 1.1))
			var horn := _material(Color(0.9, 0.86, 0.75))
			for side in [-1.0, 1.0]:
				_add_mesh(_head, _cone(0.03, 0.16), horn, Vector3(0.09 * side, 0.17, 0.0), Vector3(0.0, 0.0, -50.0 * side))
			_add_mesh(_model, _sphere(0.12), _material(Color(0.95, 0.7, 0.68)), Vector3(0.0, 0.62, -0.18), Vector3.ZERO, Vector3(1.2, 0.8, 1.0))
		"sheep":
			var wool := _material(Color(0.95, 0.94, 0.9))
			for puff in [Vector3(0, 1.0, 0.18), Vector3(0, 1.02, -0.2), Vector3(0.2, 0.92, 0.0), Vector3(-0.2, 0.92, 0.0),
					Vector3(0.12, 1.06, 0.0), Vector3(-0.12, 1.06, 0.0), Vector3(0, 0.82, 0.3), Vector3(0, 0.82, -0.32)]:
				_add_mesh(_model, _sphere(0.2), wool, puff, Vector3.ZERO)
			_add_mesh(_head, _sphere(0.1), dark, Vector3(0.0, 0.02, 0.1), Vector3.ZERO, Vector3(0.95, 0.9, 1.2))
		"goat":
			var horn := _material(Color(0.25, 0.2, 0.16))
			for side in [-1.0, 1.0]:
				_add_mesh(_head, _cylinder(0.022, 0.039, 0.15), horn, Vector3(0.06 * side, 0.17, -0.03), Vector3(-25, 0, -12 * side))
				_add_mesh(_head, _cone(0.023, 0.14), horn, Vector3(0.083 * side, 0.269, -0.115), Vector3(-56, 0, -12 * side))
				_add_mesh(_head, _sphere(0.026), dark, Vector3(0.068 * side, 0.05, 0.11), Vector3(25, 0, 0), Vector3(0.8, 1.8, 0.8))
			_add_mesh(_head, _cone(0.03, 0.12), _material(Color(0.88, 0.84, 0.76)), Vector3(0.0, -0.1, 0.18), Vector3(160.0, 0.0, 0.0))
		"horse":
			var mane := _material(Color(0.12, 0.08, 0.05))
			_add_mesh(_neck, _capsule(0.07, 0.6), mane, Vector3(0.0, 0.3, -0.1), Vector3.ZERO)
			_add_mesh(_model, _capsule(0.07, 0.8), mane, Vector3(0.0, 0.62, -0.62), Vector3(20.0, 0.0, 0.0))
			_add_mesh(_head, _sphere(0.1), mane, Vector3(0.0, 0.0, 0.16), Vector3.ZERO, Vector3(0.9, 0.9, 1.5))
			_add_mesh(_model, _sphere(0.2), _material(Color(0.45, 0.3, 0.18)), Vector3(0.0, 1.17, -0.02), Vector3.ZERO, Vector3(1.4, 0.3, 1.8))
		"dog":
			_add_mesh(_head, _sphere(0.05), dark, Vector3(0.0, 0.0, 0.3), Vector3.ZERO)

func _build_chicken() -> void:
	var s: float = _config["scale"]
	var white := _material(_config["fur"])
	var red := _material(Color(0.8, 0.12, 0.1))
	var orange := _material(Color(0.95, 0.65, 0.15))
	var dark := _material(Color(0.1, 0.08, 0.06))
	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * s * 2.2
	_scenic_neck_rest = 20.0
	_scenic_head_rest = -20.0
	add_child(_model)
	_add_mesh(_model, _sphere(0.28), white, Vector3(0.0, 0.52, 0.0), Vector3.ZERO, Vector3(0.85, 0.95, 1.25))
	_add_mesh(_model, _sphere(0.14), white, Vector3(0.0, 0.72, -0.3), Vector3(-30.0, 0.0, 0.0), Vector3(0.5, 1.4, 1.0))
	_neck = Node3D.new()
	_neck.position = Vector3(0.0, 0.62, 0.22)
	_neck.rotation_degrees = Vector3(20.0, 0.0, 0.0)
	_model.add_child(_neck)
	_add_mesh(_neck, _capsule(0.07, 0.3), white, Vector3(0.0, 0.14, 0.0), Vector3.ZERO)
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.3, 0.0)
	_head.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
	_neck.add_child(_head)
	_add_mesh(_head, _sphere(0.09), white, Vector3(0.0, 0.0, 0.03), Vector3.ZERO)
	_add_mesh(_head, _cone(0.04, 0.12), orange, Vector3(0.0, -0.01, 0.13), Vector3(90.0, 0.0, 0.0))
	_add_mesh(_head, _sphere(0.04), red, Vector3(0.0, 0.09, 0.03), Vector3.ZERO, Vector3(0.4, 1.0, 1.2))
	_add_mesh(_head, _sphere(0.02), dark, Vector3(0.06, 0.02, 0.07), Vector3.ZERO)
	_add_mesh(_head, _sphere(0.02), dark, Vector3(-0.06, 0.02, 0.07), Vector3.ZERO)
	_add_mesh(_head, _sphere(0.028), red, Vector3(0, -0.066, 0.101), Vector3.ZERO, Vector3(0.7, 1.5, 0.9))
	var feather := _material(Color(0.73, 0.56, 0.39))
	for side in [-1, 1]:
		_add_mesh(_model, _sphere(0.16), feather, Vector3(0.19 * side, 0.53, -0.04), Vector3(-17, 0, 0), Vector3(0.49, 0.88, 1.54))
		for row in 3:
			_add_mesh(_model, _sphere(0.074), white, Vector3(0.23 * side, 0.46 + row * 0.06, -0.1 + row * 0.03), Vector3(-18, 0, 0), Vector3(0.6, 0.72, 2.45))
		_add_mesh(_model, _sphere(0.067), feather, Vector3(0.08 * side, 0.71, -0.31), Vector3(-41, 0, -20 * side), Vector3(0.78, 2.9, 0.88))
	for x in [-0.09, 0.09]:
		var hip := Node3D.new()
		hip.position = Vector3(x, 0.3, 0.0)
		_model.add_child(hip)
		_add_mesh(hip, _cylinder(0.014, 0.018, 0.3), orange, Vector3(0.0, -0.15, 0.0), Vector3.ZERO)
		_add_mesh(hip, _sphere(0.04), orange, Vector3(0.0, -0.3, 0.04), Vector3.ZERO, Vector3(1.0, 0.4, 1.6))
		_legs.append(hip)

## Sifflet du joueur : un cheval apprivoisé (et non monté) accourt. Renvoie vrai s'il entend.
func call_to_player(player: Node3D) -> bool:
	if (species != "horse" and species != "dog") or not tamed or mounted or player == null:
		return false
	# Un cheval en enclos ou un chien de garde ne répondent pas : il faut d'abord les libérer.
	if not answers_whistle():
		return false
	var gap := player.global_position - global_position
	gap.y = 0.0
	if gap.length() > SUMMON_MAX_DISTANCE:
		return false
	_player = player
	_route.clear()
	herd_pen = null
	if species == "dog":
		following = true
		guarding = false
		guard_pen_id = ""
		state_changed.emit(self)
	else:
		summoned = true
		_summon_left = SUMMON_SECONDS
	_stuck_time = 0.0
	_voice()
	return true

# --- Ranch : trajets vers / hors de l'enclos -----------------------------------------------------

## Mène la bête jusqu'à l'enclos : elle contourne jusqu'à la barrière, entre, puis s'installe.
func herd_to(pen: Node3D, automatic: bool = false, via: Array = []) -> bool:
	if not tamed or not can_be_penned() or mounted or penned or pen == null:
		return false
	herd_pen = pen
	auto_penned = automatic
	var route: Array = via.duplicate()
	if not bool(pen.call("contains", global_position)):
		route.append(pen.call("gate_outside"))
	route.append(pen.call("gate_inside"))
	_set_route(route, true)
	return true

## Sort de l'enclos : la bête passe la barrière et reprend sa vie dehors.
func leave_pen(outside: Vector3) -> void:
	if not penned:
		return
	penned = false
	auto_penned = false
	herd_pen = null
	var gate: Vector3 = outside
	if get_tree() != null:
		for pen in get_tree().get_nodes_in_group("pens"):
			if pen.call("contains", global_position):
				gate = pen.call("gate_inside")
				break
	wander_radius = 8.0
	_set_route([gate, outside], false)
	state_changed.emit(self)

func _set_route(route: Array, enter_pen_at_end: bool) -> void:
	_route = route
	_route_left = ROUTE_SECONDS
	_route_pen_on_arrival = enter_pen_at_end
	_stuck_time = 0.0

func is_on_route() -> bool:
	return not _route.is_empty()

## Avance vers le prochain point du trajet. Renvoie vrai tant que le trajet n'est pas fini.
func _follow_route(delta: float) -> bool:
	_route_left -= delta
	if _route_left <= 0.0:
		_end_route(false)
		return false
	var point: Vector3 = _route[0]
	var to_point := point - global_position
	to_point.y = 0.0
	var distance := to_point.length()
	if distance < 1.2:
		_route.pop_front()
		if _route.is_empty():
			_end_route(true)
			return false
		return true
	var wanted: Vector3 = to_point / distance * FLEE_SPEED * 0.5 * float(_config["speed"])
	_fleeing = false
	_track_stuck(wanted, delta)
	# Bloquée (un autre animal sur le point de passage, un obstacle) : on passe au point suivant
	# s'il reste proche, sinon on contourne en glissant de côté un instant.
	# Le dernier point (dedans ou dehors de l'enclos) n'est jamais sauté : la bête finirait
	# du mauvais côté de la barrière.
	if _stuck_time > ROUTE_STUCK_SECONDS:
		_stuck_time = 0.0
		if distance < 2.5 and _route.size() > 1:
			_route.pop_front()
			return true
		_sidestep_left = 0.6
		_sidestep_sign = 1.0 if randf() < 0.5 else -1.0
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		wanted = wanted.rotated(Vector3.UP, PI * 0.5 * _sidestep_sign)
	velocity.x = move_toward(velocity.x, wanted.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, wanted.z, 30.0 * delta)
	_face_direction(wanted.normalized(), delta)
	return true

func _end_route(arrived: bool) -> void:
	var pen := herd_pen
	var enter := _route_pen_on_arrival
	_route.clear()
	herd_pen = null
	_route_pen_on_arrival = false
	_center = global_position
	if enter and pen != null and is_instance_valid(pen):
		# Arrivée (ou trajet bloqué) : s'il reste de la place, la bête s'installe dans l'enclos.
		if arrived or bool(pen.call("contains", global_position)):
			pen.call("admit", self)
		else:
			_toast(tr("TOAST_HERD_STUCK"))
