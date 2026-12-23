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


# Dans l'éditeur : la lettre de l'étape (B, C, D...). Le point de départ de la patrouille est A.
var _lettre: Label3D


func montrer_rang(rang: int) -> void:
	if not Engine.is_editor_hint():
		return
	if _lettre == null:
		_lettre = Label3D.new()
		_lettre.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_lettre.no_depth_test = true
		_lettre.pixel_size = 0.01
		_lettre.font_size = 64
		_lettre.outline_size = 14
		_lettre.modulate = Color(1.0, 0.7, 0.3)
		_lettre.position = Vector3(0.0, 0.7, 0.0)
		add_child(_lettre)
	var texte := String.chr(65 + rang) if rang < 26 else str(rang + 1)
	if _lettre.text != texte:
		_lettre.text = texte
