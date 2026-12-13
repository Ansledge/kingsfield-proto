@tool
extends "res://blocking/piece_base.gd"

# Passage : un trou qu'on perce dans les blocs, avec ou sans murs autour.
# Sans murs : seul le trou est creusé (contour bleu transparent dans l'éditeur). Avec murs : un conduit (horizontal) ou
# une cheminée (vertical) est ajouté autour du trou.
# L'origine de la pièce est au centre du bas de l'ouverture (le niveau où marche le joueur).

const LARGE := 0
const STANDARD := 1
const ETROIT := 2
const ACCROUPI := 3
const CONDUIT := 4
const CHEMINEE := 5
const PERSONNALISE := 6

# Presets : [largeur, hauteur, longueur, vertical, avec_murs, epaisseur, avec_sol]
const FORMATS := [
    [4.0, 3.5, 0.5, false, false, 0.5, false],
    [2.0, 2.9, 0.5, false, false, 0.5, false],
    [1.4, 2.3, 0.5, false, false, 0.5, false],
    [1.2, 1.2, 0.5, false, false, 0.5, false],
    [1.2, 1.2, 6.0, false, true, 0.5, true],
    [2.0, 6.0, 2.0, true, true, 1.0, false],
]

var _synchro := false

## Large (rue) 4 x 3,5 m, Standard 2 x 2,9 m, Étroit 1,4 x 2,3 m, Accroupi 1,2 x 1,2 m : des trous sans murs.
## Conduit : passage accroupi avec murs, toit et sol. Cheminée : puits vertical fermé sur quatre côtés.
## Si tu changes un chiffre à la main, ce menu passe en Personnalisé.
@export_enum("Large", "Standard", "Étroit", "Accroupi", "Conduit", "Cheminée", "Personnalisé") var format := 1:
    set(valeur):
        format = valeur
        if _pret and valeur != PERSONNALISE:
            _appliquer_format()
        _reconstruire()

## Largeur libre du passage, dans le sens de l'axe rouge (X).
@export_range(0.5, 20.0, 0.1, "suffix:m") var largeur := 2.0:
    set(valeur):
        largeur = valeur
        _modifie()

## Hauteur libre (horizontal : du sol au plafond ; vertical : hauteur du puits).
@export_range(0.5, 100.0, 0.1, "suffix:m") var hauteur := 2.9:
    set(valeur):
        hauteur = valeur
        _modifie()

## Longueur dans le sens de l'axe bleu (Z) : l'épaisseur de mur traversée (passage horizontal) ou la profondeur libre du puits.
@export_range(0.1, 100.0, 0.1, "suffix:m") var longueur := 0.5:
    set(valeur):
        longueur = valeur
        _modifie()

## Coche pour un puits vertical (cheminée) au lieu d'un passage horizontal.
@export var vertical := false:
    set(valeur):
        vertical = valeur
        _modifie()

## Coche pour ajouter des murs autour du trou (conduit, cheminée). Décoché : seul le trou est creusé.
@export var avec_murs := false:
    set(valeur):
        avec_murs = valeur
        _modifie()

## Épaisseur des murs ajoutés (si « Avec murs »).
@export_range(0.1, 5.0, 0.1, "suffix:m") var epaisseur := 0.5:
    set(valeur):
        epaisseur = valeur
        _modifie()

## Coche pour ajouter un sol sous un conduit (utile s'il est dans le vide).
@export var avec_sol := false:
    set(valeur):
        avec_sol = valeur
        _modifie()

## Coche pour que la pièce creuse les blocs pleins qu'elle traverse. Décoché : pas de trou.
@export var creuse_les_blocs := true:
    set(valeur):
        creuse_les_blocs = valeur
        _maj_groupe_percage()
        _reconstruire()


func _ready() -> void:
    if format != PERSONNALISE:
        _appliquer_format()
    super()


func _appliquer_format() -> void:
    var f: Array = FORMATS[format]
    _synchro = true
    largeur = f[0]
    hauteur = f[1]
    longueur = f[2]
    vertical = f[3]
    avec_murs = f[4]
    epaisseur = f[5]
    avec_sol = f[6]
    _synchro = false


func _modifie() -> void:
    if _pret and not _synchro and format != PERSONNALISE:
        var f: Array = FORMATS[format]
        if not (is_equal_approx(largeur, f[0]) and is_equal_approx(hauteur, f[1]) and is_equal_approx(longueur, f[2]) \
                and vertical == f[3] and avec_murs == f[4] and is_equal_approx(epaisseur, f[5]) and avec_sol == f[6]):
            format = PERSONNALISE
    _reconstruire()


func _empreinte() -> Vector2:
    if not avec_murs:
        return Vector2(largeur, longueur)
    if vertical:
        return Vector2(largeur + 2.0 * epaisseur, longueur + 2.0 * epaisseur)
    return Vector2(largeur + 2.0 * epaisseur, longueur)


# Volume creusé dans un bloc : l'ouverture sur toute sa longueur (ou toute la hauteur du puits).
func _trous_locaux() -> Array:
    if vertical:
        return [{"centre": Vector3(0.0, (hauteur - 0.05) * 0.5, 0.0),
                "taille": Vector3(largeur, hauteur + 0.05, longueur), "rot": Vector3.ZERO, "cyl": false}]
    return [{"centre": Vector3(0.0, (hauteur + 0.01) * 0.5, 0.0),
            "taille": Vector3(largeur, hauteur + 0.03, longueur + 0.04), "rot": Vector3.ZERO, "cyl": false}]


# Sans murs et horizontal : la pièce se cale sur le pas le long du mur (côté et hauteur), mais pas dans l'épaisseur,
# pour rester dans le mur dont la surface peut ne pas être sur la grille.
func _aimanter() -> void:
    if vertical or avec_murs:
        super()
        return
    var pas := float(Engine.get_meta("blocking_pas", PAS_GRILLE))
    if pas <= 0.0:
        return
    var cible := position
    cible.y = roundf(position.y / pas) * pas
    var s := sin(rotation.y)
    var c := cos(rotation.y)
    # Le long du mur : on cale le centre. Dans l'épaisseur du mur : on cale la face de la pièce sur la grille.
    var demi_long := longueur * 0.5
    if absf(s) > 0.99:
        cible.z = roundf(position.z / pas) * pas
        cible.x = roundf((position.x - demi_long) / pas) * pas + demi_long
    elif absf(c) > 0.99:
        cible.x = roundf(position.x / pas) * pas
        cible.z = roundf((position.z - demi_long) / pas) * pas + demi_long
    if not position.is_equal_approx(cible):
        _occupe = true
        position = cible
        _occupe = false


func _construire() -> void:
    if not avec_murs:
        _construire_contour()
        return
    if vertical:
        _construire_puits()
    else:
        _construire_conduit()


func _construire_conduit() -> void:
    var materiau := MAT_MUR
    if hauteur < 1.1 - 0.001 or largeur < 1.0 - 0.001:
        materiau = MAT_ROUGE
    elif hauteur < 1.2 - 0.001 or largeur < 1.2 - 0.001:
        materiau = MAT_LIMITE
    var decalage := largeur * 0.5 + epaisseur * 0.5
    var haut_murs := hauteur + epaisseur
    _boite(_formes, "MurGauche", Vector3(-decalage, haut_murs * 0.5, 0.0), Vector3(epaisseur, haut_murs, longueur), materiau)
    _boite(_formes, "MurDroit", Vector3(decalage, haut_murs * 0.5, 0.0), Vector3(epaisseur, haut_murs, longueur), materiau)
    _boite(_formes, "Toit", Vector3(0.0, hauteur + epaisseur * 0.5, 0.0), Vector3(largeur, epaisseur, longueur), materiau)
    if avec_sol:
        _boite(_formes, "Sol", Vector3(0.0, -epaisseur * 0.5, 0.0), Vector3(largeur + 2.0 * epaisseur, epaisseur, longueur), MAT_MUR)


func _construire_puits() -> void:
    var materiau := MAT_FACILE
    if hauteur > 8.001:
        materiau = MAT_ROUGE
    elif hauteur > 6.001:
        materiau = MAT_LIMITE
    var decalage_x := largeur * 0.5 + epaisseur * 0.5
    var decalage_z := longueur * 0.5 + epaisseur * 0.5
    _boite(_formes, "MurGauche", Vector3(-decalage_x, hauteur * 0.5, 0.0), Vector3(epaisseur, hauteur, longueur + 2.0 * epaisseur), materiau)
    _boite(_formes, "MurDroit", Vector3(decalage_x, hauteur * 0.5, 0.0), Vector3(epaisseur, hauteur, longueur + 2.0 * epaisseur), materiau)
    _boite(_formes, "MurArriere", Vector3(0.0, hauteur * 0.5, decalage_z), Vector3(largeur, hauteur, epaisseur), materiau)
    _boite(_formes, "MurAvant", Vector3(0.0, hauteur * 0.5, -decalage_z), Vector3(largeur, hauteur, epaisseur), materiau)


# Poignées de taille (lues par l'outil) : la taille libre du trou, dans l'ordre largeur, hauteur, longueur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, hauteur, longueur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    hauteur = t.y
    longueur = t.z
