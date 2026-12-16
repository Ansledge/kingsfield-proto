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


## Coche pour que le fond de l'eau se cale tout seul sur le dessus du Sol auto (comme un plateau). Décoché : tu la poses où tu veux.
@export var au_niveau_du_sol := true:
    set(valeur):
        au_niveau_du_sol = valeur
        ajuster_niveau()

## Coche pour que l'eau creuse les blocs pleins qu'elle traverse (dalles, plateaux, bâtiments), du fond jusqu'au dessus du trou réglé plus bas.
## Pratique pour faire un canal ou une rivière. Décoché : l'eau ne creuse rien.
@export var creuse_les_blocs := false:
    set(valeur):
        creuse_les_blocs = valeur
        _maj_groupe_percage()
        _reconstruire()

## Hauteur creusée au dessus de la surface de l'eau (si « Creuser les blocs »). 0 = seulement le volume de l'eau.
## Avec 8 m, le canal est ouvert au dessus de l'eau dans les blocs qu'il traverse.
@export_range(0.0, 50.0, 0.05, "suffix:m") var creusage_au_dessus := 8.0:
    set(valeur):
        creusage_au_dessus = valeur
        _reconstruire()


func _ready() -> void:
    add_to_group("blocking_eau")
    super()
    ajuster_niveau()


# Cale le fond de l'eau sur le dessus du Sol auto (appelée aussi par Creusage quand la scène change).
func ajuster_niveau() -> void:
    if not au_niveau_du_sol or not _pret or not is_inside_tree() or has_meta("fantome"):
        return
    for sol in get_tree().get_nodes_in_group("blocking_sol_auto"):
        if sol is Node3D and sol.is_inside_tree() and not sol.has_meta("fantome"):
            var niveau := float(sol.call("niveau_sol"))
            if absf(global_position.y - niveau) > 0.001:
                _occupe = true
                global_position.y = niveau
                _occupe = false
            return


func _aimanter() -> void:
    super()
    ajuster_niveau()


# Volume creusé dans un bloc : le volume de l'eau, plus la hauteur réglée au dessus de la surface.
func _trous_locaux() -> Array:
    if not creuse_les_blocs:
        return []
    var haut := hauteur + creusage_au_dessus
    return [{"centre": Vector3(0.0, (haut - 0.05) * 0.5, 0.0),
            "taille": Vector3(largeur, haut + 0.05, longueur), "rot": Vector3.ZERO, "cyl": false}]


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
