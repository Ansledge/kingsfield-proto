@tool
extends "res://blocking/piece_base.gd"

# Caisse : un bloc plein de taille variable, pour tester les sauts, les hissages et les empilements.
# L'origine de la pièce est au centre de sa base.
# La couleur suit la hauteur : vert = facile, jaune = limite, rouge = infranchissable sans aide.

enum Gabarit { PETITE, MOYENNE, GRANDE, HAUTE, TRES_HAUTE, ENORME, INFRANCHISSABLE, PERSONNALISE }

const HAUTEURS := [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]

var _synchro := false

## Remplit la hauteur. Petite = 0,5 m, Moyenne = 1 m (se saute facilement), Grande = 1,5 m (limite du saut),
## Haute = 2 m, Très haute = 2,5 m (se hisse facilement), Énorme = 3 m (limite du hissage),
## Infranchissable = 3,5 m (impossible sans aide). Si tu changes la hauteur à la main, ce menu passe en Personnalisé.
@export var gabarit := Gabarit.MOYENNE:
    set(valeur):
        gabarit = valeur
        if _pret:
            _appliquer_gabarit()
        _reconstruire()

## Largeur, dans le sens de l'axe rouge (X).
@export_range(0.25, 100.0, 0.25, "suffix:m") var largeur := 1.0:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Profondeur, dans le sens de l'axe bleu (Z).
@export_range(0.25, 100.0, 0.25, "suffix:m") var profondeur := 1.0:
    set(valeur):
        profondeur = valeur
        _reconstruire()

## Hauteur, de la base vers le haut.
@export_range(0.25, 100.0, 0.25, "suffix:m") var hauteur := 1.0:
    set(valeur):
        hauteur = valeur
        if _pret and not _synchro and gabarit != Gabarit.PERSONNALISE \
                and not is_equal_approx(valeur, _hauteur_du_gabarit()):
            gabarit = Gabarit.PERSONNALISE
        _reconstruire()


func _ready() -> void:
    # Si le menu a été réglé avant que la pièce soit prête (palette, pipette), on remplit la hauteur maintenant.
    _appliquer_gabarit()
    super()


func _hauteur_du_gabarit() -> float:
    if gabarit == Gabarit.PERSONNALISE:
        return -1.0
    return HAUTEURS[gabarit]


func _appliquer_gabarit() -> void:
    var h := _hauteur_du_gabarit()
    if h > 0.0:
        _synchro = true
        hauteur = h
        _synchro = false


func _empreinte() -> Vector2:
    return Vector2(largeur, profondeur)


func racine_csg() -> CSGShape3D:
    return get_node_or_null("Formes/Caisse") as CSGShape3D


func _construire() -> void:
    var materiau := MAT_MUR
    if hauteur > 3.0 + 0.01:
        materiau = MAT_ROUGE
    elif hauteur > 2.5 + 0.01:
        materiau = MAT_LIMITE
    elif hauteur > 1.5 + 0.01:
        materiau = MAT_FACILE
    elif hauteur > 1.0 + 0.01:
        materiau = MAT_LIMITE
    else:
        materiau = MAT_FACILE
    _boite(_formes, "Caisse", Vector3(0.0, hauteur * 0.5, 0.0), Vector3(largeur, hauteur, profondeur), materiau)
