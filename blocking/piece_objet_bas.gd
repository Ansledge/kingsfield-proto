@tool
extends StaticBody3D

# Un objet de quartier, sous la ville : tonneaux sous le port, tombes sous le quartier religieux...
# Posé par « Importer un quartier ». Il est fait de boîtes et de cylindres, donnés par le générateur web.
# Il est solide : on peut se cacher derrière ou grimper dessus.

const GROUPE_NAVIGATION := &"terrain_de_marche"

## Par forme : sorte (0 boîte, 1 cylindre), x, y (le bas), z, largeur, hauteur, profondeur.
@export var formes := PackedFloat32Array():
	set(valeur):
		formes = valeur
		_construire()
@export var teintes := PackedStringArray():
	set(valeur):
		teintes = valeur
		_construire()

var _enfants: Array[Node] = []
static var _matieres := {}


func _ready() -> void:
	add_to_group(GROUPE_NAVIGATION)
	_construire()


func _construire() -> void:
	if not is_inside_tree():
		return
	for enfant in _enfants:
		enfant.free()
	_enfants.clear()
	for i in floori(formes.size() / 7.0):
		var f := formes.slice(i * 7, i * 7 + 7)
		var taille := Vector3(f[4], f[5], f[6])
		var ou := Vector3(f[1], f[2] + f[5] * 0.5, f[3])
		var forme := MeshInstance3D.new()
		if f[0] > 0.5:
			var cylindre := CylinderMesh.new()
			cylindre.top_radius = 0.5
			cylindre.bottom_radius = 0.5
			cylindre.height = 1.0
			cylindre.radial_segments = 14
			cylindre.rings = 1
			forme.mesh = cylindre
			forme.scale = taille
		else:
			var boite := BoxMesh.new()
			boite.size = taille
			forme.mesh = boite
		forme.position = ou
		forme.material_override = _matiere(Color.from_string(teintes[i] if i < teintes.size() else "", Color.GRAY))
		forme.visibility_range_end = 80.0
		_ajouter(forme)
		# Les petits détails ne bloquent pas.
		if (taille.x < 0.2 and taille.z < 0.2) or taille.y < 0.1:
			continue
		var collision := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = taille
		collision.shape = volume
		collision.position = ou
		_ajouter(collision)


func _ajouter(noeud: Node) -> void:
	add_child(noeud, false, Node.INTERNAL_MODE_BACK)
	_enfants.append(noeud)


# Pour la carte de marche des gardes (voir navigation_niveau.gd).
func faces_de_marche() -> PackedVector3Array:
	var resultat := PackedVector3Array()
	for enfant in _enfants:
		var collision := enfant as CollisionShape3D
		if collision == null:
			continue
		var maillage := BoxMesh.new()
		maillage.size = (collision.shape as BoxShape3D).size
		for point in maillage.get_faces():
			resultat.append(point + collision.position)
	return resultat


func _matiere(couleur: Color) -> StandardMaterial3D:
	if not _matieres.has(couleur):
		var matiere := StandardMaterial3D.new()
		matiere.albedo_color = couleur
		# Les flammes et les braises brillent dans le noir.
		if couleur.is_equal_approx(Color("#ffb545")) or couleur.is_equal_approx(Color("#ff7a1c")):
			matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_matieres[couleur] = matiere
	return _matieres[couleur]
