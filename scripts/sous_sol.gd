extends Node

# Sous la ville, il fait sombre : quand le joueur descend dans les égouts ou les catacombes, la lumière du jour
# baisse en douceur, et les lampes les plus proches s'allument.
# Les gardes voient moins loin un joueur qui est dans le noir, comme la nuit (voir ennemi.gd).

## Les volumes sous terre, donnés par le générateur : x, y (le sol), z, angle, largeur, hauteur, longueur.
@export var volumes := PackedFloat32Array()
## Lumière du soleil (ou de la lune) qui reste sous terre.
@export_range(0.0, 1.0, 0.01) var soleil_dessous := 0.02
## Lumière d'ambiance sous terre, loin des lampes. Plus petit = plus noir.
@export_range(0.0, 1.0, 0.01) var ambiance_dessous := 0.1
## Durée du passage du jour au noir.
@export_range(0.1, 5.0, 0.1, "suffix:s") var duree := 0.9
## Dans l'ombre, un garde voit comme la nuit. À moins de cette distance d'une lampe, il voit comme en plein jour.
@export_range(1.0, 12.0, 0.5, "suffix:m") var rayon_eclaire := 5.0

const LAMPES_ALLUMEES := 8   # le maximum que Godot sait mettre sur un même mur
const CASE := 16.0

var _cases := {}
var _lampes: Array[Node] = []
var _allumees: Array[Node] = []
var _noir := 0.0
var _voulu := 0.0
var _attente := 0.0
var _joueur: Node3D
var _env: Environment
var _soleils: Array[DirectionalLight3D] = []


func _ready() -> void:
	add_to_group(&"sous_sol")
	process_priority = 100   # après l'horloge, qui règle la lumière du jour à chaque image
	for i in floori(volumes.size() / 7.0):
		var r := Vector2(volumes[i * 7 + 4], volumes[i * 7 + 6]).length() * 0.5
		for a in range(floori((volumes[i * 7] - r) / CASE), floori((volumes[i * 7] + r) / CASE) + 1):
			for b in range(floori((volumes[i * 7 + 2] - r) / CASE), floori((volumes[i * 7 + 2] + r) / CASE) + 1):
				var cle := Vector2i(a, b)
				if not _cases.has(cle):
					_cases[cle] = PackedInt32Array()
				var liste: PackedInt32Array = _cases[cle]
				liste.append(i)
				_cases[cle] = liste
	_preparer.call_deferred()


func _preparer() -> void:
	_joueur = get_tree().get_first_node_in_group(&"joueur") as Node3D
	_lampes.assign(get_tree().get_nodes_in_group(&"lampe_sous_sol"))
	for noeud in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_env = (noeud as WorldEnvironment).environment
		break
	for noeud in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_soleils.append(noeud as DirectionalLight3D)


# Ce point est-il sous terre ?
func est_dessous(p: Vector3) -> bool:
	for i: int in _cases.get(Vector2i(floori(p.x / CASE), floori(p.z / CASE)), PackedInt32Array()):
		var k := i * 7
		if p.y < volumes[k + 1] - 0.3 or p.y > volumes[k + 1] + volumes[k + 5] + 0.3:
			continue
		var dx := p.x - volumes[k]
		var dz := p.z - volumes[k + 2]
		var c := cos(volumes[k + 3])
		var s := sin(volumes[k + 3])
		if absf(dx * c - dz * s) <= volumes[k + 4] * 0.5 and absf(dx * s + dz * c) <= volumes[k + 6] * 0.5:
			return true
	return false


# Pour les gardes : 0 = le joueur est dans le noir, 1 = il est en pleine lumière. -1 = il n'est pas sous terre.
func luminosite_du_joueur() -> float:
	if _voulu < 0.5 or _joueur == null:
		return -1.0
	var proche := INF
	for lampe in _allumees:
		proche = minf(proche, (lampe.call(&"centre") as Vector3).distance_to(_joueur.global_position))
	return 1.0 - smoothstep(rayon_eclaire * 0.6, rayon_eclaire * 1.2, proche)


func _process(delta: float) -> void:
	_attente -= delta
	if _attente <= 0.0:
		_attente = 0.12
		_choisir()
	for lampe in _lampes:
		lampe.call(&"avancer", delta)
	_noir = move_toward(_noir, _voulu, delta / duree)
	if _noir <= 0.0:
		return
	var n := smoothstep(0.0, 1.0, _noir)
	for soleil in _soleils:
		if is_instance_valid(soleil):
			soleil.light_energy *= lerpf(1.0, soleil_dessous, n)
	if _env != null:
		_env.ambient_light_energy = lerpf(_env.ambient_light_energy, minf(_env.ambient_light_energy, ambiance_dessous), n)


# Les lampes les plus proches de l'œil. Une lampe d'un autre étage compte moins.
func _choisir() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var oeil := camera.global_position
	_voulu = 1.0 if est_dessous(oeil) else 0.0
	var liste := []
	for lampe in _lampes:
		var ecart: Vector3 = (lampe as Node3D).global_position - oeil
		# Vue d'en haut, une lampe sous terre éclairerait les murs de la rue à travers le sol.
		if ecart.y < -2.6 or ecart.y > 5.0:
			continue
		var d := Vector3(ecart.x, ecart.y * 2.5, ecart.z).length()
		if d < 45.0:
			liste.append([d, lampe])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var choisies: Array[Node] = []
	for i in mini(LAMPES_ALLUMEES, liste.size()):
		choisies.append(liste[i][1])
	for lampe in _allumees:
		if not lampe in choisies:
			lampe.call(&"regler", false)
	for lampe in choisies:
		lampe.call(&"regler", true)
	_allumees = choisies
