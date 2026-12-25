@tool
extends Node3D

# Une lampe posée sous la ville par « Importer un quartier » : accrochée au mur, ou pendue au plafond.
# Le dos de la pièce (axe bleu négatif) est contre le mur. Le globe brille toujours.
# La vraie lumière est allumée par le nœud « SousSol » quand le joueur est près : Godot n'éclaire
# un même mur qu'avec 8 lampes au plus.

const GROUPE := &"lampe_sous_sol"
const CHAUDE := Color(1.0, 0.76, 0.48)
const FROIDE := Color(0.62, 0.86, 1.0)

## Lumière froide (quartiers riches) au lieu d'une flamme.
@export var froide := false:
	set(valeur):
		froide = valeur
		_construire()
## Pendue au plafond au lieu d'être accrochée au mur.
@export var suspendue := false:
	set(valeur):
		suspendue = valeur
		_construire()
## Longueur de la chaîne, pour une lampe pendue.
@export_range(0.0, 5.0, 0.05, "suffix:m") var chaine := 0.3:
	set(valeur):
		chaine = valeur
		_construire()
## Jusqu'où elle éclaire.
@export_range(2.0, 20.0, 0.5, "suffix:m") var portee := 9.0:
	set(valeur):
		portee = valeur
		_construire()
@export_range(0.0, 8.0, 0.1) var puissance := 2.0

var _formes: Node3D
var _lumiere: OmniLight3D
var _voulu := 0.0

static var _maillages := {}
static var _matieres := {}


func _ready() -> void:
	add_to_group(GROUPE)
	_construire()


# Allume ou éteint en douceur. Dans l'éditeur, la lampe reste éteinte : seul le globe brille.
func regler(allumee: bool) -> void:
	_voulu = puissance if allumee else 0.0


func avancer(delta: float) -> void:
	if _lumiere == null or is_equal_approx(_lumiere.light_energy, _voulu):
		return
	_lumiere.light_energy = move_toward(_lumiere.light_energy, _voulu, delta * puissance / 0.35)
	_lumiere.visible = _lumiere.light_energy > 0.01


func centre() -> Vector3:
	return global_position if suspendue else global_position + global_basis.z * 0.3


func _construire() -> void:
	if not is_inside_tree():
		return
	if _formes != null:
		_formes.free()
	_formes = Node3D.new()
	add_child(_formes, false, Node.INTERNAL_MODE_BACK)
	var fer := _matiere(Color(0.14, 0.16, 0.17), false)
	var globe := _matiere(FROIDE.lerp(Color.WHITE, 0.45) if froide else CHAUDE.lerp(Color(1.0, 0.95, 0.75), 0.5), true)
	if suspendue:
		if chaine > 0.05:
			_boite(Vector3(0.03, chaine, 0.03), Vector3(0.0, 0.13 + chaine * 0.5, 0.0), fer)
		_boite(Vector3(0.26, 0.04, 0.26), Vector3(0.0, 0.15, 0.0), fer)
		_boite(Vector3(0.2, 0.26, 0.2), Vector3.ZERO, globe)
	else:
		_boite(Vector3(0.12, 0.32, 0.05), Vector3(0.0, 0.0, 0.025), fer)
		_boite(Vector3(0.18, 0.04, 0.2), Vector3(0.0, 0.15, 0.15), fer)
		_boite(Vector3(0.14, 0.23, 0.14), Vector3(0.0, 0.015, 0.15), globe)
	_lumiere = OmniLight3D.new()
	_lumiere.position = Vector3.ZERO if suspendue else Vector3(0.0, 0.0, 0.3)
	_lumiere.light_color = FROIDE if froide else CHAUDE
	_lumiere.omni_range = portee
	_lumiere.omni_attenuation = 1.0
	_lumiere.light_specular = 0.0
	_lumiere.light_energy = 0.0
	_lumiere.visible = false
	_formes.add_child(_lumiere)


func _boite(taille: Vector3, ou: Vector3, matiere: Material) -> void:
	var cle := taille.snapped(Vector3.ONE * 0.001)
	if not _maillages.has(cle):
		var maillage := BoxMesh.new()
		maillage.size = taille
		_maillages[cle] = maillage
	var forme := MeshInstance3D.new()
	forme.mesh = _maillages[cle]
	forme.material_override = matiere
	forme.position = ou
	forme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forme.visibility_range_end = 90.0
	_formes.add_child(forme)


func _matiere(couleur: Color, brille: bool) -> StandardMaterial3D:
	var cle := [couleur, brille]
	if not _matieres.has(cle):
		var matiere := StandardMaterial3D.new()
		matiere.albedo_color = couleur
		if brille:
			matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_matieres[cle] = matiere
	return _matieres[cle]
