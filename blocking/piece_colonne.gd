@tool
extends "res://blocking/piece_base.gd"

# Colonne : un pilier rond ou carré, pour se cacher derrière, contourner ou s'en servir d'appui.
# L'origine de la pièce est au centre de sa base.

enum Forme { RONDE, CARREE }
enum Gabarit { FINE, MOYENNE, LARGE, MASSIVE, PERSONNALISE }

const DIAMETRES := [0.4, 0.8, 1.2, 1.6]

var _synchro := false

## Ronde (cylindre) ou carrée (pilier).
@export var forme := Forme.RONDE:
    set(valeur):
        forme = valeur
        _reconstruire()

## Remplit le diamètre. Fine = 0,4 m, Moyenne = 0,8 m (la largeur du joueur), Large = 1,2 m, Massive = 1,6 m.
## Si tu changes le diamètre à la main, ce menu passe en Personnalisé.
@export var gabarit := Gabarit.MOYENNE:
    set(valeur):
        gabarit = valeur
        if _pret:
            _appliquer_gabarit()
        _reconstruire()

## Diamètre (ou côté pour une colonne carrée).
@export_range(0.2, 20.0, 0.1, "suffix:m") var diametre := 0.8:
    set(valeur):
        diametre = valeur
        if _pret and not _synchro and gabarit != Gabarit.PERSONNALISE \
                and not is_equal_approx(valeur, _diametre_du_gabarit()):
            gabarit = Gabarit.PERSONNALISE
        _reconstruire()

## Hauteur, de la base vers le haut.
@export_range(0.5, 100.0, 0.5, "suffix:m") var hauteur := 4.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()


func _ready() -> void:
    _appliquer_gabarit()
    super()


func _diametre_du_gabarit() -> float:
    if gabarit == Gabarit.PERSONNALISE:
        return -1.0
    return DIAMETRES[gabarit]


func _appliquer_gabarit() -> void:
    var d := _diametre_du_gabarit()
    if d > 0.0:
        _synchro = true
        diametre = d
        _synchro = false


func _empreinte() -> Vector2:
    return Vector2(diametre, diametre)


func _construire() -> void:
    if forme == Forme.CARREE:
        _boite(_formes, "Colonne", Vector3(0.0, hauteur * 0.5, 0.0), Vector3(diametre, hauteur, diametre), MAT_MUR)
        return
    var cylindre := CSGCylinder3D.new()
    cylindre.name = "Colonne"
    cylindre.use_collision = true
    cylindre.radius = diametre * 0.5
    cylindre.height = hauteur
    cylindre.sides = 24
    cylindre.position = Vector3(0.0, hauteur * 0.5, 0.0)
    cylindre.material = MAT_MUR
    _formes.add_child(cylindre)
