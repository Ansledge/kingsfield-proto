@tool
extends Node3D

# Une marque peinte sur un mur, sous la ville : une flèche vers la sortie la plus proche, et parfois un nom.
# Posée par « Importer un quartier ». Le dos de la pièce (axe bleu négatif) est contre le mur.

enum Fleche { AUCUNE, DROITE, GAUCHE, HAUT }

const PEINTURE := Color(0.94, 0.9, 0.81)
const POINTS := [[-0.36, -0.05], [0.1, -0.05], [0.1, 0.05], [-0.36, 0.05], [0.08, -0.17], [0.36, 0.0], [0.08, 0.17]]

## De quel côté montre la flèche, quand on regarde le mur.
@export var fleche := Fleche.DROITE:
	set(valeur):
		fleche = valeur
		_construire()
## Un nom écrit avec la flèche. Vide : la flèche seule.
@export var texte := "":
	set(valeur):
		texte = valeur
		_construire()
## Couleur de la plaque derrière le nom. Transparente : le nom est peint sur le mur.
@export var couleur_plaque := Color(0, 0, 0, 0):
	set(valeur):
		couleur_plaque = valeur
		_construire()

var _formes: Node3D
static var _matieres := {}


func _ready() -> void:
	_construire()


func _construire() -> void:
	if not is_inside_tree():
		return
	if _formes != null:
		_formes.free()
	_formes = Node3D.new()
	add_child(_formes, false, Node.INTERNAL_MODE_BACK)
	var plaque := couleur_plaque.a > 0.01
	if fleche != Fleche.AUCUNE:
		var angle: float = [0.0, 0.0, PI, PI * 0.5][fleche]
		var decalage := 0.0 if texte == "" else (0.12 if plaque else -0.28)
		_forme(_dessin(angle, 0.8 if texte != "" and not plaque else 1.0), PEINTURE, Vector3(0.0, decalage, 0.012))
	if texte == "":
		return
	var nom := Label3D.new()
	nom.text = texte
	nom.shaded = true
	nom.double_sided = false
	nom.outline_size = 0
	nom.font_size = 64
	var largeur_max := 0.66 if plaque else 1.9
	var largeur := maxf(ThemeDB.fallback_font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x, 1.0)
	nom.pixel_size = minf(0.13 / 64.0 if plaque else 0.24 / 64.0, largeur_max / largeur)
	nom.modulate = Color.WHITE if plaque else PEINTURE
	nom.position = Vector3(0.0, -0.4 if plaque else 0.12, 0.03)
	_formes.add_child(nom)
	if plaque:
		var fond := BoxMesh.new()
		fond.size = Vector3(largeur * nom.pixel_size + 0.08, 0.2, 0.02)
		_forme(fond, couleur_plaque, Vector3(0.0, -0.4, 0.01))


func _dessin(angle: float, taille: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normales := PackedVector3Array()
	# Godot voit les faces dans le sens des aiguilles d'une montre.
	for i in [0, 2, 1, 0, 3, 2, 4, 6, 5]:
		var p := Vector2(POINTS[i][0], POINTS[i][1]).rotated(angle) * taille
		points.append(Vector3(p.x, p.y, 0.0))
		normales.append(Vector3.BACK)
	var donnees := []
	donnees.resize(Mesh.ARRAY_MAX)
	donnees[Mesh.ARRAY_VERTEX] = points
	donnees[Mesh.ARRAY_NORMAL] = normales
	var maillage := ArrayMesh.new()
	maillage.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, donnees)
	return maillage


func _forme(maillage: Mesh, couleur: Color, ou: Vector3) -> void:
	if not _matieres.has(couleur):
		var matiere := StandardMaterial3D.new()
		matiere.albedo_color = couleur
		_matieres[couleur] = matiere
	var forme := MeshInstance3D.new()
	forme.mesh = maillage
	forme.material_override = _matieres[couleur]
	forme.position = ou
	forme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forme.visibility_range_end = 60.0
	_formes.add_child(forme)
