@tool
extends "res://blocking/piece_base.gd"

# Sol auto : une seule dalle qui se calcule toute seule pour couvrir tout ce qui est posé dans Decor, avec une marge.
# On la pose une fois, à la hauteur du sol voulue (la base de la pièce), et on n'y touche plus : elle se met à jour quand on
# ajoute, déplace ou supprime des pièces. Elle donne aussi le niveau du sol aux « Fondation auto » des blocs.
# Si une ancienne grande dalle de sol existe dans la scène, il faut la supprimer, sinon le Sol auto la recouvrirait.

const MAT_SOL := preload("res://blocking/mat_sol.tres")

## Dépassement du sol autour des pièces, de chaque côté.
@export_range(0.0, 100.0, 0.5, "suffix:m") var marge := 3.0:
	set(valeur):
		marge = valeur
		if is_inside_tree():
			Creusage.demander(get_tree())

## Épaisseur de la dalle. Le dessus du sol est à la base de la pièce plus cette épaisseur.
@export_range(0.25, 20.0, 0.25, "suffix:m") var epaisseur := 1.0:
	set(valeur):
		epaisseur = valeur
		_reconstruire()


func _ready() -> void:
	add_to_group("blocking_sol_auto")
	super()


func _empreinte() -> Vector2:
	return Vector2(1.0, 1.0)


func _construire() -> void:
	_boite(_formes, "Sol", Vector3(0.0, epaisseur * 0.5, 0.0), Vector3(1.0, epaisseur, 1.0), MAT_SOL)


# Hauteur du dessus du sol dans le monde (lue par les fondations).
func niveau_sol() -> float:
	return global_position.y + epaisseur


# Recalcule la taille de la dalle pour couvrir toutes les pièces (appelée par Creusage, en différé).
func recalculer() -> void:
	var forme := get_node_or_null("Formes/Sol") as CSGBox3D
	if forme == null or not is_inside_tree() or get_parent() == null:
		return
	var etendue: Variant = Creusage.etendue(get_parent(), self)
	if etendue == null:
		return
	var rect := (etendue as Rect2).grow(marge)
	var taille := Vector3(rect.size.x, epaisseur, rect.size.y)
	if not forme.size.is_equal_approx(taille):
		forme.size = taille
	var centre := Vector3(rect.get_center().x, global_position.y + epaisseur * 0.5, rect.get_center().y)
	if not forme.global_position.is_equal_approx(centre):
		forme.global_position = centre
	if not forme.global_rotation.is_equal_approx(Vector3.ZERO):
		forme.global_rotation = Vector3.ZERO
