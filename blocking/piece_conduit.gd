@tool
extends "res://blocking/piece_base.gd"

# Conduit horizontal à passer accroupi : deux murs, un toit et (au choix) un sol.
# L'origine de la pièce est au centre du sol du passage (le niveau où marche le joueur).
# Le sol, s'il est coché, descend sous cette origine.

enum Passage { STANDARD, MINIMUM, PERSONNALISE }

var _synchro := false

## Standard = 1,2 x 1,2 m (confortable, validé en jeu). Minimum = 1,1 x 1,1 m (passe en jeu, serré).
## Personnalisé : les chiffres restent libres. Si tu les changes à la main, ce menu passe en Personnalisé.
## Couleur : gris-bleu = standard, jaune = minimum, rouge = trop petit (testé : 1,0 de haut ou moins ne passe pas).
@export var passage := Passage.STANDARD:
    set(valeur):
        passage = valeur
        if _pret:
            _appliquer_passage()
        _reconstruire()

## Longueur du conduit, dans le sens de l'axe bleu (Z).
@export_range(1.0, 100.0, 0.5, "suffix:m") var longueur := 6.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Largeur libre du passage (entre les murs).
@export_range(0.5, 10.0, 0.1, "suffix:m") var largeur_libre := 1.2:
    set(valeur):
        largeur_libre = valeur
        _taille_changee()

## Hauteur libre du passage (sol au plafond).
@export_range(0.5, 10.0, 0.1, "suffix:m") var hauteur_libre := 1.2:
    set(valeur):
        hauteur_libre = valeur
        _taille_changee()

## Épaisseur des murs et du toit.
@export_range(0.1, 5.0, 0.1, "suffix:m") var epaisseur := 0.5:
    set(valeur):
        epaisseur = valeur
        _reconstruire()

## Coche pour ajouter un sol sous le passage (utile si le conduit est dans le vide).
@export var avec_sol := true:
    set(valeur):
        avec_sol = valeur
        _reconstruire()

## Coche pour que la pièce creuse les blocs pleins qu'elle traverse (caisses, dalles, murs). Elle n'affiche alors que son contour transparent.
## Décoché : la pièce est solide, comme avant.
@export var creuse_les_blocs := false:
    set(valeur):
        creuse_les_blocs = valeur
        _maj_groupe_percage()
        _reconstruire()


## Coche (avec « Creuser les blocs ») pour enlever les murs de la pièce : seul le trou est creusé, et la pièce n'apparaît
## qu'en contour bleu transparent dans l'éditeur (invisible en jeu). Utile pour percer un bloc sans rien ajouter dedans.
@export var sans_murs := false:
    set(valeur):
        sans_murs = valeur
        _reconstruire()


func _taille_du_passage() -> Vector2:
    match passage:
        Passage.STANDARD:
            return Vector2(1.2, 1.2)
        Passage.MINIMUM:
            return Vector2(1.1, 1.1)
    return Vector2(-1.0, -1.0)


func _appliquer_passage() -> void:
    var t := _taille_du_passage()
    if t.x > 0.0:
        _synchro = true
        largeur_libre = t.x
        hauteur_libre = t.y
        _synchro = false


func _taille_changee() -> void:
    if _pret and not _synchro and passage != Passage.PERSONNALISE:
        var t := _taille_du_passage()
        if not is_equal_approx(largeur_libre, t.x) or not is_equal_approx(hauteur_libre, t.y):
            passage = Passage.PERSONNALISE
    _reconstruire()


func _empreinte() -> Vector2:
    if sans_murs:
        return Vector2(largeur_libre, longueur)
    return Vector2(largeur_libre + 2.0 * epaisseur, longueur)


# Volume creusé dans un bloc : le passage lui-même, sur toute la longueur.
func _trous_locaux() -> Array:
    return [{"centre": Vector3(0.0, (hauteur_libre - 0.05) * 0.5, 0.0),
            "taille": Vector3(largeur_libre, hauteur_libre + 0.05, longueur + 0.04), "rot": Vector3.ZERO, "cyl": false}]


func _construire() -> void:
    if sans_murs:
        _construire_contour()
        return
    var materiau := MAT_MUR
    if hauteur_libre < 1.1 - 0.001 or largeur_libre < 1.0 - 0.001:
        materiau = MAT_ROUGE
    elif hauteur_libre < 1.2 - 0.001 or largeur_libre < 1.2 - 0.001:
        materiau = MAT_LIMITE
    var decalage := largeur_libre * 0.5 + epaisseur * 0.5
    var haut_murs := hauteur_libre + epaisseur
    _boite(_formes, "MurGauche", Vector3(-decalage, haut_murs * 0.5, 0.0), Vector3(epaisseur, haut_murs, longueur), materiau)
    _boite(_formes, "MurDroit", Vector3(decalage, haut_murs * 0.5, 0.0), Vector3(epaisseur, haut_murs, longueur), materiau)
    _boite(_formes, "Toit", Vector3(0.0, hauteur_libre + epaisseur * 0.5, 0.0), Vector3(largeur_libre, epaisseur, longueur), materiau)
    if avec_sol:
        _boite(_formes, "Sol", Vector3(0.0, -epaisseur * 0.5, 0.0), Vector3(largeur_libre + 2.0 * epaisseur, epaisseur, longueur), MAT_MUR)
