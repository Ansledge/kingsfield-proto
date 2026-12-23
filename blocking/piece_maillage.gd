@tool
extends "res://blocking/piece_base.gd"

# Terrain ou volée de marches d'un quartier importé : une forme libre, faite de triangles.
# Créée par « Importer un quartier », pas à la main : la forme vient du générateur web.
# Le terrain est solide. Les marches ne sont qu'un habillage : on marche sur la pente du terrain, juste dessous,
# pour monter sans à-coups (comme la rampe cachée d'un escalier).

const MAT_TERRAIN := preload("res://blocking/mat_terrain.tres")
const GROUPE_NAVIGATION := &"terrain_de_marche"

## La forme : les points (x, y, z), puis les triangles (numéros de points). Donnés par le générateur.
@export var sommets := PackedFloat32Array():
	set(valeur):
		sommets = valeur
		_reconstruire()
@export var faces := PackedInt32Array():
	set(valeur):
		faces = valeur
		_reconstruire()

## Coché : le joueur et les gardes marchent dessus. Décoché : simple habillage.
@export var solide := true:
	set(valeur):
		solide = valeur
		_reconstruire()

var _maillage: ArrayMesh
var _rayons: TriangleMesh


func _empreinte() -> Vector2:
	if _maillage == null:
		return Vector2.ONE
	var zone := _maillage.get_aabb()
	return Vector2(zone.size.x, zone.size.z)


func _construire() -> void:
	_maillage = null
	_rayons = null
	if faces.size() < 3 or sommets.size() < 9:
		return
	var points := PackedVector3Array()
	points.resize(faces.size())
	for i in range(0, faces.size() - 2, 3):
		# Godot voit les faces dans le sens des aiguilles d'une montre : on inverse deux points.
		for k in 3:
			var n: int = faces[i + [0, 2, 1][k]] * 3
			points[i + k] = Vector3(sommets[n], sommets[n + 1], sommets[n + 2])
	var normales := PackedVector3Array()
	normales.resize(points.size())
	for i in range(0, points.size() - 2, 3):
		var normale := (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized()
		for k in 3:
			normales[i + k] = normale
	var donnees := []
	donnees.resize(Mesh.ARRAY_MAX)
	donnees[Mesh.ARRAY_VERTEX] = points
	donnees[Mesh.ARRAY_NORMAL] = normales
	_maillage = ArrayMesh.new()
	_maillage.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, donnees)
	var forme := MeshInstance3D.new()
	forme.name = "Forme"
	forme.mesh = _maillage
	forme.material_override = MAT_TERRAIN if solide else MAT_FACILE
	_formes.add_child(forme)
	if solide:
		var corps := StaticBody3D.new()
		corps.name = "Corps"
		var collision := CollisionShape3D.new()
		var triangles := ConcavePolygonShape3D.new()
		triangles.set_faces(points)
		triangles.backface_collision = true
		collision.shape = triangles
		corps.add_child(collision)
		_formes.add_child(corps)
		add_to_group(GROUPE_NAVIGATION)
	elif is_in_group(GROUPE_NAVIGATION):
		remove_from_group(GROUPE_NAVIGATION)


# Lu par la carte de marche des gardes (navigation_niveau.gd).
func faces_de_marche() -> PackedVector3Array:
	return _maillage.get_faces() if _maillage != null else PackedVector3Array()


# Lu par l'outil : distance à laquelle ce rayon touche la forme, ou -1.
func toucher_rayon(origine: Vector3, direction: Vector3) -> float:
	if _maillage == null:
		return -1.0
	if _rayons == null:
		_rayons = _maillage.generate_triangle_mesh()
	var inverse := global_transform.affine_inverse()
	var touche := _rayons.intersect_ray(inverse * origine, inverse.basis * direction)
	return -1.0 if touche.is_empty() else (global_transform * (touche["position"] as Vector3) - origine).dot(direction)
