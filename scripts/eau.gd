@tool
class_name Eau
extends Area3D

# Une zone d'eau : le joueur qui y entre nage (dans la direction de sa vue, sans gravité).
# Posez le nœud au centre de la SURFACE de l'eau : la zone s'étend vers le bas.
# L'eau est visible en bleu transparent, dans l'éditeur comme en jeu.

## Taille de l'eau (mètres) : largeur, profondeur sous la surface, longueur. Le nœud est au centre de la surface.
@export var taille := Vector3(12.0, 3.0, 10.0):
	set(valeur):
		taille = valeur
		_mettre_a_jour_forme()

var _forme: CollisionShape3D
var _visuel: MeshInstance3D


func _ready() -> void:
	_forme = CollisionShape3D.new()
	_forme.shape = BoxShape3D.new()
	add_child(_forme)
	_visuel = MeshInstance3D.new()
	_visuel.mesh = BoxMesh.new()
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(0.1, 0.4, 0.7, 0.35)
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.cull_mode = BaseMaterial3D.CULL_DISABLED
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_visuel.material_override = materiau
	add_child(_visuel)
	_mettre_a_jour_forme()


func _mettre_a_jour_forme() -> void:
	if _forme == null:
		return
	(_forme.shape as BoxShape3D).size = taille
	_forme.position = Vector3(0.0, -taille.y * 0.5, 0.0)
	(_visuel.mesh as BoxMesh).size = taille
	_visuel.position = _forme.position


# Tant que le joueur est dans la zone, on le lui dit à chaque image, avec la hauteur de la surface. C'est lui qui décide de nager.
func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for corps in get_overlapping_bodies():
		if corps.is_in_group(&"joueur") and corps.has_method(&"dans_eau"):
			corps.call(&"dans_eau", global_position.y)
