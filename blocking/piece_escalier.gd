@tool
extends "res://blocking/piece_base.gd"

# Escalier droit, plein dessous. On monte en allant vers l'avant (axe Z négatif, la flèche bleue vers l'arrière).
# Une rampe invisible passe au dessus des marches, en touchant leur bord avant : elle supprime le crantage à la montée.
# Même méthode que les escaliers de niveau1 (forme inclinée avec une matière transparente).

const MAT_INVISIBLE := preload("res://blocking/mat_invisible.tres")
const MAT_RAMPE_VISIBLE := preload("res://blocking/mat_rampe_visible.tres")
const EPAISSEUR_RAMPE := 0.4
# Le trou dans le plancher dépasse d'autant le niveau d'arrivée de l'escalier (pour traverser un sol épais).
const HAUTEUR_TROU_AU_DESSUS := 1.0

## Largeur de l'escalier, dans le sens de l'axe rouge (X).
@export_range(0.5, 50.0, 0.5, "suffix:m") var largeur := 2.0:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Hauteur totale à monter.
@export_range(0.5, 100.0, 0.5, "suffix:m") var hauteur := 3.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()

## Hauteur d'une marche (0,5 m au plus, sinon le joueur ne la monte plus comme une pente). Le nombre de marches s'ajuste.
@export_range(0.1, 0.5, 0.05, "suffix:m") var hauteur_marche := 0.25:
    set(valeur):
        hauteur_marche = valeur
        _reconstruire()

## Profondeur d'une marche. Elle fixe la longueur de l'escalier.
@export_range(0.2, 3.0, 0.05, "suffix:m") var profondeur_marche := 0.3:
    set(valeur):
        profondeur_marche = valeur
        _reconstruire()

## Rampe invisible qui adoucit la montée (plus de sensation de crantage). Elle n'existe que si la pente des marches
## est de 45 degrés ou moins (hauteur de marche plus petite que sa profondeur), sinon on ne pourrait pas la marcher.
@export var rampe_invisible := true:
    set(valeur):
        rampe_invisible = valeur
        _reconstruire()

## Coche pour voir la rampe en jaune transparent, afin de vérifier qu'elle est bien placée.
@export var montrer_rampe := false:
    set(valeur):
        montrer_rampe = valeur
        _reconstruire()

## Coche pour que l'escalier perce un trou dans le plancher de l'étage au-dessus (blocs, murs, toits) afin de pouvoir monter.
## La pièce "Escalier maison" de la palette l'a déjà cochée. Les marches ne sont jamais percées.
@export var perce_l_etage := false:
    set(valeur):
        perce_l_etage = valeur
        _maj_groupe_percage()
        _reconstruire()


func _nombre_de_marches() -> int:
    return maxi(1, roundi(hauteur / hauteur_marche))


func _empreinte() -> Vector2:
    return Vector2(largeur, _nombre_de_marches() * profondeur_marche)


# Trou dans le plancher du dessus : toute l'emprise de l'escalier, depuis 1,5 m sous son niveau d'arrivée jusqu'à 1 m au dessus.
func _trous_locaux() -> Array:
    if not perce_l_etage:
        return []
    var bas := maxf(hauteur - 1.5, 0.0)
    var haut := hauteur + HAUTEUR_TROU_AU_DESSUS
    return [{"centre": Vector3(0.0, (bas + haut) * 0.5, 0.0),
            "taille": Vector3(largeur, haut - bas, _nombre_de_marches() * profondeur_marche),
            "rot": Vector3.ZERO, "cyl": false}]


func _construire() -> void:
    var nombre := _nombre_de_marches()
    var haut_reelle := hauteur / nombre
    var longueur := nombre * profondeur_marche
    for k in range(1, nombre + 1):
        var haut := haut_reelle * k
        var z := longueur * 0.5 - (k - 0.5) * profondeur_marche
        _boite(_formes, "Marche%d" % k, Vector3(0.0, haut * 0.5, z), Vector3(largeur, haut, profondeur_marche), MAT_MUR)

    if rampe_invisible and haut_reelle <= profondeur_marche + 0.001:
        # La surface de la rampe passe par le bord avant de chaque marche : du pied de l'escalier (hauteur 0,
        # une marche en avant) jusqu'au bord avant de la dernière marche.
        var haut_totale := haut_reelle * nombre
        var angle := atan2(haut_totale, longueur)
        var rampe := CSGBox3D.new()
        rampe.name = "Rampe"
        rampe.use_collision = true
        rampe.size = Vector3(largeur, EPAISSEUR_RAMPE, sqrt(longueur * longueur + haut_totale * haut_totale))
        rampe.rotation = Vector3(angle, 0.0, 0.0)
        # Milieu de la surface : à mi hauteur et à une profondeur de marche de l'origine. On descend d'une demi épaisseur.
        rampe.position = Vector3(0.0, haut_totale * 0.5 - EPAISSEUR_RAMPE * 0.5 * cos(angle), profondeur_marche - EPAISSEUR_RAMPE * 0.5 * sin(angle))
        rampe.material = MAT_RAMPE_VISIBLE if montrer_rampe else MAT_INVISIBLE
        _formes.add_child(rampe)
