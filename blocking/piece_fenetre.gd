@tool
extends "res://blocking/piece_base.gd"

# Fenêtre de maison : un trou dans le mur (comme l'arche) fermé par la vraie fenêtre du jeu (scripts/fenetre.gd).
# Elle s'ouvre ; en mode verrouillé, elle ne s'ouvre que de l'intérieur ; on peut la casser (coup d'épée, carreau).
# L'origine de la pièce est au centre du bas de l'ouverture. Pose-la à la hauteur de l'appui (environ 1 m au dessus du sol).
# Le côté +Z de la pièce (flèche bleue) est l'INTÉRIEUR de la maison.

const FENETRE := preload("res://scripts/fenetre.gd")

## Largeur de l'ouverture.
@export_range(0.3, 10.0, 0.1, "suffix:m") var largeur := 1.2:
	set(valeur):
		largeur = valeur
		_reconstruire()

## Hauteur de l'ouverture.
@export_range(0.3, 10.0, 0.1, "suffix:m") var hauteur := 1.4:
	set(valeur):
		hauteur = valeur
		_reconstruire()

## Épaisseur de mur traversée par le trou. Un peu plus que le mur, pour bien l'ouvrir de part en part.
@export_range(0.1, 5.0, 0.05, "suffix:m") var epaisseur_mur := 0.5:
	set(valeur):
		epaisseur_mur = valeur
		_reconstruire()

## Simple : on l'ouvre de partout. Verrouillée de l'intérieur : on ne l'ouvre que depuis l'intérieur, sinon il faut la casser.
## Barreaux indestructibles : on voit à travers, mais on ne passe pas et on ne peut rien casser (pour guider le joueur vers une pièce).
@export_enum("Simple", "Verrouillée de l'intérieur", "Barreaux indestructibles") var mode := 0:
	set(valeur):
		mode = valeur
		_reconstruire()

## Distance à laquelle les ennemis entendent la vitre se briser.
@export_range(0.0, 40.0, 0.5, "suffix:m") var rayon_bruit_casse := 16.0:
	set(valeur):
		rayon_bruit_casse = valeur
		_reconstruire()

## Coche pour que la fenêtre perce un trou dans les blocs qu'elle traverse. Décoché : pas de trou.
@export var creuse_les_blocs := true:
	set(valeur):
		creuse_les_blocs = valeur
		_maj_groupe_percage()
		_reconstruire()


func _empreinte() -> Vector2:
	return Vector2(largeur, epaisseur_mur)


# Volume creusé dans un bloc : l'ouverture, sur toute l'épaisseur du mur.
func _trous_locaux() -> Array:
	return [{"centre": Vector3(0.0, hauteur * 0.5, 0.0),
			"taille": Vector3(largeur, hauteur, epaisseur_mur + 0.04), "rot": Vector3.ZERO, "cyl": false}]


func _construire() -> void:
	var fenetre := FENETRE.new()
	fenetre.name = "Fenetre"
	fenetre.largeur = largeur
	fenetre.hauteur = hauteur
	fenetre.mode = mode as FENETRE.Mode
	fenetre.rayon_bruit_casse = rayon_bruit_casse
	# Le point d'origine de la fenêtre est sa charnière, à mi-hauteur.
	fenetre.position = Vector3(-largeur * 0.5, hauteur * 0.5, 0.0)
	_formes.add_child(fenetre)
	if not Engine.is_editor_hint():
		return
	# Une boite transparente, seulement dans l'éditeur : elle montre la fenêtre et permet de cliquer dessus pour la sélectionner.
	var materiau := StandardMaterial3D.new()
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.albedo_color = Color(0.4, 0.6, 1.0, 0.12)
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var selection := CSGBox3D.new()
	selection.name = "Selection"
	selection.size = Vector3(largeur, hauteur, epaisseur_mur)
	selection.position = Vector3(0.0, hauteur * 0.5, 0.0)
	selection.material = materiau
	selection.set_meta("selectionnable", true)
	_formes.add_child(selection)
