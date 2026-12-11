@tool
extends "res://blocking/piece_base.gd"

# Sol auto : une seule dalle qui se calcule toute seule pour couvrir tout ce qui est posé dans Decor, avec une marge.
# On la pose une fois, à la hauteur du sol voulue (la base de la pièce), et on n'y touche plus : elle se met à jour quand on
# ajoute, déplace ou supprime des pièces. Elle donne aussi le niveau du sol aux « Fondation auto » des blocs.
# Si une ancienne grande dalle de sol existe dans la scène, il faut la supprimer, sinon le Sol auto la recouvrirait.

const MAT_SOL := preload("res://blocking/mat_sol.tres")

enum Taille { AUCUNE, PETIT, MOYEN, GRAND, TRES_GRAND, PERSONNALISE }

# Côté du carré de base de chaque preset (en mètres). Aucune : le sol suit seulement les pièces.
const COTES := [0.0, 50.0, 100.0, 200.0, 400.0]

var _synchro := false

## Taille de base du sol : il couvre au moins ce carré, centré sur la pièce Sol auto, même s'il y a peu de pièces.
## Aucune = le sol suit seulement les pièces. Si tu changes les tailles à la main, ce menu passe en Personnalisé.
@export var taille_base := Taille.AUCUNE:
	set(valeur):
		taille_base = valeur
		if _pret and valeur != Taille.PERSONNALISE:
			_synchro = true
			base_largeur = COTES[valeur]
			base_profondeur = COTES[valeur]
			_synchro = false
		_redemander()

## Largeur de la base, dans le sens de l'axe rouge (X). 0 = pas de base.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var base_largeur := 0.0:
	set(valeur):
		base_largeur = valeur
		_base_modifiee()

## Profondeur de la base, dans le sens de l'axe bleu (Z). 0 = pas de base.
@export_range(0.0, 2000.0, 1.0, "suffix:m") var base_profondeur := 0.0:
	set(valeur):
		base_profondeur = valeur
		_base_modifiee()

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


func _redemander() -> void:
	if is_inside_tree():
		Creusage.demander(get_tree())


# Les tailles ont changé : si elles ne correspondent plus au preset, le menu passe en Personnalisé.
func _base_modifiee() -> void:
	if _pret and not _synchro and taille_base != Taille.PERSONNALISE:
		var cote: float = COTES[taille_base]
		if not is_equal_approx(base_largeur, cote) or not is_equal_approx(base_profondeur, cote):
			taille_base = Taille.PERSONNALISE
	_redemander()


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
	var rect := Rect2()
	if etendue != null:
		rect = (etendue as Rect2).grow(marge)
	if base_largeur > 0.0 and base_profondeur > 0.0:
		var base := Rect2(global_position.x - base_largeur * 0.5, global_position.z - base_profondeur * 0.5, base_largeur, base_profondeur)
		rect = base if etendue == null else rect.merge(base)
	elif etendue == null:
		return
	var taille := Vector3(rect.size.x, epaisseur, rect.size.y)
	if not forme.size.is_equal_approx(taille):
		forme.size = taille
	var centre := Vector3(rect.get_center().x, global_position.y + epaisseur * 0.5, rect.get_center().y)
	if not forme.global_position.is_equal_approx(centre):
		forme.global_position = centre
	if not forme.global_rotation.is_equal_approx(Vector3.ZERO):
		forme.global_rotation = Vector3.ZERO
