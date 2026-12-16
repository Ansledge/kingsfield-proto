@tool
extends "res://blocking/piece_base.gd"

# Balcon : une dalle qui sort d'une façade, avec un garde-corps sur trois côtés (devant et sur les côtés).
# L'origine de la pièce est au centre du dessous de la dalle. Colle le côté arrière (Z positif) à la façade.
# Le garde-corps se saute s'il fait 1,5 m ou moins (mesure validée).

const EPAISSEUR_GARDE_CORPS := 0.15

## Longueur du balcon, dans le sens de l'axe rouge (X).
@export_range(0.5, 100.0, 0.5, "suffix:m") var longueur := 3.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Profondeur de la saillie, dans le sens de l'axe bleu (Z).
@export_range(0.5, 20.0, 0.5, "suffix:m") var profondeur := 1.5:
    set(valeur):
        profondeur = valeur
        _reconstruire()

## Épaisseur de la dalle.
@export_range(0.1, 5.0, 0.1, "suffix:m") var epaisseur := 0.3:
    set(valeur):
        epaisseur = valeur
        _reconstruire()

## Coche pour mettre un garde-corps devant et sur les côtés.
@export var garde_corps := true:
    set(valeur):
        garde_corps = valeur
        _reconstruire()

## Hauteur du garde-corps. Vert = 1 m ou moins (se saute facilement), jaune = jusqu'à 1,5 m (se saute à la limite),
## gris-bleu = plus haut (ne se saute plus).
@export_range(0.3, 4.0, 0.1, "suffix:m") var hauteur_garde_corps := 1.0:
    set(valeur):
        hauteur_garde_corps = valeur
        _reconstruire()


func _empreinte() -> Vector2:
    return Vector2(longueur, profondeur)


func _construire() -> void:
    _boite(_formes, "Dalle", Vector3(0.0, epaisseur * 0.5, 0.0), Vector3(longueur, epaisseur, profondeur), MAT_MUR)
    if not garde_corps:
        return
    var materiau := MAT_MUR
    if hauteur_garde_corps <= 1.001:
        materiau = MAT_FACILE
    elif hauteur_garde_corps <= 1.501:
        materiau = MAT_LIMITE
    var g := EPAISSEUR_GARDE_CORPS
    var y := epaisseur + hauteur_garde_corps * 0.5
    _boite(_formes, "GardeCorpsAvant", Vector3(0.0, y, -profondeur * 0.5 + g * 0.5), Vector3(longueur, hauteur_garde_corps, g), materiau)
    var longueur_cote := maxf(profondeur - g, 0.1)
    _boite(_formes, "GardeCorpsGauche", Vector3(-longueur * 0.5 + g * 0.5, y, g * 0.5), Vector3(g, hauteur_garde_corps, longueur_cote), materiau)
    _boite(_formes, "GardeCorpsDroit", Vector3(longueur * 0.5 - g * 0.5, y, g * 0.5), Vector3(g, hauteur_garde_corps, longueur_cote), materiau)


# Poignées de taille (lues par l'outil) : longueur, épaisseur de la dalle, profondeur.
func taille_poignees() -> Vector3:
    return Vector3(longueur, epaisseur, profondeur)


func fixer_taille_poignees(t: Vector3) -> void:
    longueur = t.x
    epaisseur = t.y
    profondeur = t.z
