@tool
extends "res://blocking/piece_base.gd"

# Eau : une zone où le joueur nage (script scripts/eau.gd, déjà utilisé dans la salle de nage de main.tscn).
# L'origine de la pièce est au centre du FOND de l'eau. La surface est à « hauteur » au dessus.
# Se pose et se dimensionne avec les poignées (le dessus de l'eau = la surface).

const EAU := preload("res://scripts/eau.gd")

## Largeur de l'eau, dans le sens de l'axe rouge (X).
@export_range(1.0, 1000.0, 0.5, "suffix:m") var largeur := 40.0:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Profondeur de l'eau : du fond à la surface.
@export_range(0.5, 100.0, 0.25, "suffix:m") var hauteur := 3.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()

## Longueur de l'eau, dans le sens de l'axe bleu (Z).
@export_range(1.0, 1000.0, 0.5, "suffix:m") var longueur := 40.0:
    set(valeur):
        longueur = valeur
        _reconstruire()


func _ready() -> void:
    add_to_group("blocking_eau")
    super()


func _empreinte() -> Vector2:
    return Vector2(largeur, longueur)


func _construire() -> void:
    var eau := EAU.new()
    eau.name = "Eau"
    eau.taille = Vector3(largeur, hauteur, longueur)
    eau.position = Vector3(0.0, hauteur, 0.0)   # le nœud d'eau est au centre de la surface
    _formes.add_child(eau)
    if Engine.is_editor_hint():
        # Une boite presque invisible, seulement dans l'éditeur : elle permet de cliquer sur l'eau pour la sélectionner.
        var materiau := StandardMaterial3D.new()
        materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        materiau.albedo_color = Color(0.1, 0.4, 0.7, 0.02)
        materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        var selection := CSGBox3D.new()
        selection.name = "Selection"
        selection.size = Vector3(largeur, hauteur, longueur)
        selection.position = Vector3(0.0, hauteur * 0.5, 0.0)
        selection.material = materiau
        selection.set_meta("selectionnable", true)
        selection.set_meta("eau", true)
        _formes.add_child(selection)


# Poignées de taille (lues par l'outil) : largeur, profondeur (dessus = surface), longueur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, hauteur, longueur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    hauteur = t.y
    longueur = t.z
