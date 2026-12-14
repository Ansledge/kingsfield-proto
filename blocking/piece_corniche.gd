@tool
extends "res://blocking/piece_base.gd"


func _init() -> void:
    decoupable = false   # les trous des maisons et des passages ne la coupent pas
    rotation_tous_axes = true   # la corniche peut être inclinée sur tous les axes

# Corniche : une étroite saillie le long d'une façade, pour marcher en hauteur ou atteindre un rebord.
# L'origine de la pièce est au centre du dessous de la dalle (la base). Colle le côté arrière (Z positif) à la façade.

## Longueur de la corniche, dans le sens de l'axe rouge (X).
@export_range(0.5, 100.0, 0.5, "suffix:m") var longueur := 4.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Profondeur de la saillie, dans le sens de l'axe bleu (Z). La capsule du joueur fait 0,8 m de large.
@export_range(0.5, 10.0, 0.1, "suffix:m") var profondeur := 1.0:
    set(valeur):
        profondeur = valeur
        _reconstruire()

## Épaisseur de la dalle. Elle compte pour se hisser dessus.
@export_range(0.1, 5.0, 0.1, "suffix:m") var epaisseur := 0.3:
    set(valeur):
        epaisseur = valeur
        _reconstruire()


func _empreinte() -> Vector2:
    return Vector2(longueur, profondeur)


func _construire() -> void:
    _boite(_formes, "Dalle", Vector3(0.0, epaisseur * 0.5, 0.0), Vector3(longueur, epaisseur, profondeur), MAT_MUR)


# Poignées de taille (lues par l'outil) : longueur, épaisseur, profondeur.
func taille_poignees() -> Vector3:
    return Vector3(longueur, epaisseur, profondeur)


func fixer_taille_poignees(t: Vector3) -> void:
    longueur = t.x
    epaisseur = t.y
    profondeur = t.z
