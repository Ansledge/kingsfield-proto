@tool
class_name EtapePatrouille
extends Marker3D

# Une étape de patrouille. À poser comme ENFANT d'un point de comportement "Patrouille".
# L'ennemi va à cette étape (dans l'ordre des enfants), s'y arrête "Pause" secondes, puis repart.
# Si "Regarder Dans Le Sens De La Fleche" est coché, il se tourne dans le sens de la flèche
# pendant la pause (tourne l'étape pour changer le sens). Sinon il garde le sens de sa marche.

@export_range(0.0, 20.0, 0.5) var pause := 2.0
@export var regarder_dans_le_sens_de_la_fleche := false:
	set(valeur):
		regarder_dans_le_sens_de_la_fleche = valeur
		_assurer_fleche()

var _fleche: MeshInstance3D
var _materiau: StandardMaterial3D


# La flèche se crée toute seule dans l'éditeur, même si le script vient d'être ajouté au nœud.
func _enter_tree() -> void:
	_assurer_fleche()


# Dans l'éditeur, la flèche montre toujours le sens de l'étape : orange si le garde s'y tourne, grise sinon.
func _assurer_fleche() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _fleche == null:
		_materiau = StandardMaterial3D.new()
		_materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var boite := BoxMesh.new()
		boite.size = Vector3(0.08, 0.08, 0.8)
		_fleche = MeshInstance3D.new()
		_fleche.mesh = boite
		_fleche.position = Vector3(0.0, 0.0, -0.4)
		_fleche.material_override = _materiau
		add_child(_fleche)
	_materiau.albedo_color = Color(1.0, 0.7, 0.3) if regarder_dans_le_sens_de_la_fleche else Color(0.6, 0.6, 0.6)
