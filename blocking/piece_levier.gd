@tool
extends "res://blocking/piece_base.gd"

# Levier : le vrai interrupteur du jeu (scripts/interrupteur.gd). Il ouvre les grilles et les portes « interrupteur »
# de même identifiant. Dans la palette, on le vise sur la face d'un mur : il se colle dessus, tourné vers l'extérieur.
# Il est aimanté le long du mur (côté et hauteur).
# L'origine de la pièce est au centre de la plaque, sur la surface du mur ; la face du levier regarde +Z (flèche bleue).

const INTERRUPTEUR := preload("res://scripts/interrupteur.gd")


# Aimantation : le levier se cale sur le pas le long du mur (côté et hauteur), mais pas dans l'épaisseur,
# pour rester collé à la surface du mur (qui peut ne pas être sur la grille).
func _aimanter() -> void:
    var pas := float(Engine.get_meta("blocking_pas", PAS_GRILLE))
    if pas <= 0.0:
        return   # aimantation "Libre"
    var cible := position
    cible.y = roundf(position.y / pas) * pas
    var s := sin(rotation.y)
    var c := cos(rotation.y)
    if absf(s) > 0.99:
        cible.z = roundf(position.z / pas) * pas   # collé à un mur dirigé vers X : on cale le long de Z
    elif absf(c) > 0.99:
        cible.x = roundf(position.x / pas) * pas   # collé à un mur dirigé vers Z : on cale le long de X
    else:
        cible.x = roundf(position.x / pas) * pas   # en biais : calé sur X et Z
        cible.z = roundf(position.z / pas) * pas
    if not position.is_equal_approx(cible):
        _occupe = true
        position = cible
        _occupe = false


## Relie le levier aux grilles et aux portes « interrupteur » de même identifiant (par exemple « rouge »).
@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _reconstruire()


func _empreinte() -> Vector2:
    return Vector2(0.5, 0.3)


func _construire() -> void:
    var levier := INTERRUPTEUR.new()
    levier.name = "Levier"
    levier.identifiant = identifiant
    _formes.add_child(levier)
    if Engine.is_editor_hint():
        # Une boite transparente, seulement dans l'éditeur : elle permet de cliquer sur la pièce pour la sélectionner.
        var materiau := StandardMaterial3D.new()
        materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        materiau.albedo_color = Color(1.0, 0.8, 0.2, 0.2)
        materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        var selection := CSGBox3D.new()
        selection.name = "Selection"
        selection.size = Vector3(0.5, 0.6, 0.3)
        selection.position = Vector3(0.0, 0.0, 0.1)
        selection.material = materiau
        selection.set_meta("selectionnable", true)
        _formes.add_child(selection)
