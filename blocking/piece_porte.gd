@tool
extends "res://blocking/piece_base.gd"

# Porte de maison : perce un trou dans le mur (comme l'arche) et contient la vraie porte du jeu (scripts/porte.gd),
# avec ses quatre sortes : normale, interrupteur, clé, secrète. Cinquième choix : « Passage libre », sans porte (juste le trou).
# L'origine de la pièce est au centre du bas de l'ouverture. La porte pivote sur sa charnière, à gauche.

const PORTE := preload("res://scripts/porte.gd")

## Largeur de l'ouverture et de la porte.
@export_range(0.5, 6.0, 0.1, "suffix:m") var largeur := 2.0:
	set(valeur):
		largeur = valeur
		_reconstruire()

## Hauteur de l'ouverture et de la porte.
@export_range(1.0, 8.0, 0.1, "suffix:m") var hauteur := 2.9:
	set(valeur):
		hauteur = valeur
		_reconstruire()

## Épaisseur de mur traversée par le trou. Un peu plus que le mur, pour bien l'ouvrir de part en part.
@export_range(0.1, 5.0, 0.05, "suffix:m") var epaisseur_mur := 0.5:
	set(valeur):
		epaisseur_mur = valeur
		_reconstruire()

## Sorte de porte : normale (touche d'action), interrupteur (ouverte par un interrupteur), clé, secrète (s'enfonce dans le sol),
## ou passage libre (aucune porte : juste le trou, de la taille réglée ci-dessus).
@export_enum("Normale", "Interrupteur", "Clé", "Secrète", "Passage libre") var type_porte := 0:
	set(valeur):
		type_porte = valeur
		_reconstruire()

## Pour les portes interrupteur et clé : le mot qui les relie à leur interrupteur ou à leur clé.
@export var identifiant := "rouge":
	set(valeur):
		identifiant = valeur
		_reconstruire()

## Coche pour que la porte perce un trou dans les blocs qu'elle traverse. Décoché : pas de trou.
@export var creuse_les_blocs := true:
	set(valeur):
		creuse_les_blocs = valeur
		_maj_groupe_percage()
		_reconstruire()


# Aimantation : la pièce se cale sur le pas le long du mur (côté et hauteur), mais pas dans l'épaisseur,
# pour rester dans le mur (dont la surface peut ne pas être sur la grille).
func _aimanter() -> void:
	var pas := float(Engine.get_meta("blocking_pas", PAS_GRILLE))
	if pas <= 0.0:
		return   # aimantation "Libre"
	var cible := position
	cible.y = roundf(position.y / pas) * pas
	var s := sin(rotation.y)
	var c := cos(rotation.y)
	if absf(s) > 0.99:
		cible.z = roundf(position.z / pas) * pas
	elif absf(c) > 0.99:
		cible.x = roundf(position.x / pas) * pas
	if not position.is_equal_approx(cible):
		_occupe = true
		position = cible
		_occupe = false


func _empreinte() -> Vector2:
	return Vector2(largeur, epaisseur_mur)


# Volume creusé dans un bloc : l'ouverture, sur toute l'épaisseur du mur.
func _trous_locaux() -> Array:
	return [{"centre": Vector3(0.0, (hauteur + 0.01) * 0.5, 0.0),
			"taille": Vector3(largeur, hauteur + 0.03, epaisseur_mur + 0.04), "rot": Vector3.ZERO, "cyl": false}]


func _construire() -> void:
	if type_porte < 4:
		var porte := PORTE.new()
		porte.name = "Porte"
		porte.largeur = largeur
		porte.hauteur = hauteur
		porte.type_porte = type_porte as PORTE.TypePorte
		porte.identifiant = identifiant
		# Le point d'origine de la porte est sa charnière, à mi-hauteur.
		porte.position = Vector3(-largeur * 0.5, hauteur * 0.5, 0.0)
		_formes.add_child(porte)
	if Engine.is_editor_hint():
		# Une boite transparente, seulement dans l'éditeur : elle permet de cliquer sur la pièce pour la sélectionner.
		var materiau := StandardMaterial3D.new()
		materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materiau.albedo_color = Color(0.25, 0.85, 1.0, 0.18)
		materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var selection := CSGBox3D.new()
		selection.name = "Selection"
		selection.size = Vector3(largeur, hauteur, epaisseur_mur)
		selection.position = Vector3(0.0, hauteur * 0.5, 0.0)
		selection.material = materiau
		selection.set_meta("selectionnable", true)
		_formes.add_child(selection)
