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
		if _fleche != null:
			_fleche.visible = valeur

var _fleche: MeshInstance3D


func _ready() -> void:
	if Engine.is_editor_hint():
		var materiau := StandardMaterial3D.new()
		materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materiau.albedo_color = Color(1.0, 0.7, 0.3)
		var boite := BoxMesh.new()
		boite.size = Vector3(0.08, 0.08, 0.8)
		_fleche = MeshInstance3D.new()
		_fleche.mesh = boite
		_fleche.position = Vector3(0.0, 0.0, -0.4)
		_fleche.material_override = materiau
		_fleche.visible = regarder_dans_le_sens_de_la_fleche
		add_child(_fleche)
