@tool
extends "res://blocking/piece_base.gd"

# Cheminée : un conduit vertical, fermé sur ses quatre côtés. On y entre par une ouverture en bas (côté avant),
# on monte par sauts de mur à la griffe, et on sort en haut en se hissant sur le bord du tube.
# Mesures validées (deux murs face à face, 2 m d'écart) : 8 m passent sans palier, 12 m ne passent pas.
# Le tube fermé sur quatre côtés n'est pas encore testé en jeu.

enum Gabarit { FACILE, LIMITE, PERSONNALISE }
enum Entree { AUCUNE, DEBOUT, ACCROUPI }

var _synchro := false

## Facile = 6 m, Limite = 8 m (le plus haut validé sans palier). Personnalisé : la hauteur reste libre.
## Si tu changes la hauteur à la main, ce menu passe en Personnalisé.
## Couleur : vert = facile, jaune = limite, rouge = plus haut que 8 m sans palier.
@export var gabarit := Gabarit.FACILE:
    set(valeur):
        gabarit = valeur
        if _pret:
            _appliquer_gabarit()
        _reconstruire()

## Hauteur de la cheminée, de la base vers le haut.
@export_range(2.0, 100.0, 0.5, "suffix:m") var hauteur := 6.0:
    set(valeur):
        hauteur = valeur
        if _pret and not _synchro and gabarit != Gabarit.PERSONNALISE \
                and not is_equal_approx(valeur, _hauteur_du_gabarit()):
            gabarit = Gabarit.PERSONNALISE
        _reconstruire()

## Largeur libre à l'intérieur, dans le sens de l'axe rouge (X). 2 m est le standard (1,5 à 3 m testés sur 8 m).
@export_range(1.0, 4.0, 0.1, "suffix:m") var largeur_libre := 2.0:
    set(valeur):
        largeur_libre = valeur
        _reconstruire()

## Profondeur libre à l'intérieur, dans le sens de l'axe bleu (Z).
@export_range(1.0, 4.0, 0.1, "suffix:m") var profondeur_libre := 2.0:
    set(valeur):
        profondeur_libre = valeur
        _reconstruire()

## Épaisseur des murs. En haut, c'est le bord où l'on se hisse pour sortir : il lui faut de la place.
@export_range(0.4, 5.0, 0.1, "suffix:m") var epaisseur_murs := 1.0:
    set(valeur):
        epaisseur_murs = valeur
        _reconstruire()

## Ouverture au pied du mur avant (côté Z négatif). Debout = 1,4 x 2,3 m. Accroupi = 1,2 x 1,2 m (comme le conduit).
## Aucune : le tube est fermé, on y entre par un autre moyen (un conduit, par exemple).
@export var entree := Entree.DEBOUT:
    set(valeur):
        entree = valeur
        _reconstruire()

## Hauteur d'un palier de repos (une petite étagère de 0,8 m collée au mur gauche). 0 = pas de palier.
## Pas encore testé en jeu : sert à chercher si un palier permet de dépasser 8 m.
@export_range(0.0, 100.0, 0.5, "suffix:m") var palier_hauteur := 0.0:
    set(valeur):
        palier_hauteur = valeur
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


func _hauteur_du_gabarit() -> float:
    match gabarit:
        Gabarit.FACILE:
            return 6.0
        Gabarit.LIMITE:
            return 8.0
    return -1.0


func _appliquer_gabarit() -> void:
    var h := _hauteur_du_gabarit()
    if h > 0.0:
        _synchro = true
        hauteur = h
        _synchro = false


func _empreinte() -> Vector2:
    if sans_murs:
        return Vector2(largeur_libre, profondeur_libre)
    return Vector2(largeur_libre + 2.0 * epaisseur_murs, profondeur_libre + 2.0 * epaisseur_murs)


# Volumes creusés dans un bloc : le tube vertical, et l'entrée au pied (à travers l'épaisseur du mur avant).
# Le palier de repos n'est pas pris en compte quand la pièce creuse.
func _trous_locaux() -> Array:
    var resultat: Array = [{"centre": Vector3(0.0, (hauteur - 0.05) * 0.5, 0.0),
            "taille": Vector3(largeur_libre, hauteur + 0.05, profondeur_libre), "rot": Vector3.ZERO, "cyl": false}]
    if entree != Entree.AUCUNE:
        var taille := Vector2(1.4, 2.3) if entree == Entree.DEBOUT else Vector2(1.2, 1.2)
        var largeur_trou := minf(taille.x, largeur_libre - 0.2)
        var hauteur_trou := minf(taille.y, hauteur - 0.4)
        resultat.append({"centre": Vector3(0.0, (hauteur_trou - 0.05) * 0.5, -(profondeur_libre * 0.5 + epaisseur_murs * 0.5)),
                "taille": Vector3(largeur_trou, hauteur_trou + 0.05, epaisseur_murs + 0.04), "rot": Vector3.ZERO, "cyl": false})
    return resultat


func _construire() -> void:
    if sans_murs:
        _construire_contour()
        return
    # Plus longue montée sans repos : la hauteur entière, ou le plus grand des deux morceaux s'il y a un palier.
    var montee := hauteur
    if palier_hauteur > 0.0 and palier_hauteur < hauteur:
        montee = maxf(palier_hauteur, hauteur - palier_hauteur)
    var materiau := MAT_FACILE
    if montee > 8.001:
        materiau = MAT_ROUGE
    elif montee > 6.001:
        materiau = MAT_LIMITE
    var e := epaisseur_murs
    var decalage_x := largeur_libre * 0.5 + e * 0.5
    var decalage_z := profondeur_libre * 0.5 + e * 0.5
    _boite(_formes, "MurGauche", Vector3(-decalage_x, hauteur * 0.5, 0.0), Vector3(e, hauteur, profondeur_libre + 2.0 * e), materiau)
    _boite(_formes, "MurDroit", Vector3(decalage_x, hauteur * 0.5, 0.0), Vector3(e, hauteur, profondeur_libre + 2.0 * e), materiau)
    _boite(_formes, "MurArriere", Vector3(0.0, hauteur * 0.5, decalage_z), Vector3(largeur_libre, hauteur, e), materiau)
    var avant := _boite(_formes, "MurAvant", Vector3(0.0, hauteur * 0.5, -decalage_z), Vector3(largeur_libre, hauteur, e), materiau)

    # Entrée : un trou dans le mur avant, au ras du sol (même méthode que l'arche).
    if entree != Entree.AUCUNE:
        var taille := Vector2(1.4, 2.3) if entree == Entree.DEBOUT else Vector2(1.2, 1.2)
        var largeur_trou := minf(taille.x, largeur_libre - 0.2)
        var hauteur_trou := minf(taille.y, hauteur - 0.4)
        var trou := CSGBox3D.new()
        trou.name = "Entree"
        trou.operation = CSGShape3D.OPERATION_SUBTRACTION
        trou.size = Vector3(largeur_trou, hauteur_trou + 0.1, e + 0.2)
        trou.position = Vector3(0.0, (hauteur_trou - 0.1) * 0.5 - hauteur * 0.5, 0.0)
        avant.add_child(trou)

    if palier_hauteur > 0.0 and palier_hauteur < hauteur:
        _boite(_formes, "Palier", Vector3(-largeur_libre * 0.5 + 0.4, palier_hauteur - 0.2, 0.0), Vector3(0.8, 0.4, profondeur_libre), MAT_LIMITE)
