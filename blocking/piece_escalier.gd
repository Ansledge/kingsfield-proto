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
const EPAISSEUR_PALIER := 0.3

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

## Palier d'arrivée : un bloc plat en haut des marches, pour ne pas finir dans le mur. C'est sa longueur (0 = pas de palier).
## Le haut de l'escalier ne bouge pas : ce sont les marches qui reculent.
@export_range(0.0, 10.0, 0.1, "suffix:m") var palier := 0.0:
    set(valeur):
        palier = maxf(valeur, 0.0)
        _reconstruire()

## Rampe invisible qui adoucit la montée (plus de sensation de crantage). Elle n'existe que si la pente des marches
## est de 45 degrés ou moins (hauteur de marche plus petite que sa profondeur), sinon on ne pourrait pas la marcher.
@export var rampe_invisible := true:
    set(valeur):
        rampe_invisible = valeur
        _reconstruire()

## Rallonge la rampe invisible au dessus de la dernière marche, en gardant la même pente. Sert quand le plafond fait la dernière marche
## (escalier de maison) : mets l'épaisseur de la dalle du haut. 0 = la rampe s'arrête à la dernière marche.
## -1 (par défaut) = automatique : un escalier auto de maison prend l'épaisseur des murs de son bâtiment, les autres 0.
@export_range(-1.0, 2.0, 0.05, "suffix:m") var prolongement_rampe := -1.0:
    set(valeur):
        prolongement_rampe = valeur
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


# Poignées sur les faces (lues par l'outil) : largeur (X), hauteur, longueur (Z).
# La longueur change la profondeur des marches ; le nombre de marches suit la hauteur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, hauteur, _nombre_de_marches() * profondeur_marche + _rallonge_au_pied())


# Avec un palier, les marches reculent : le milieu de l'escalier n'est plus son origine (lu par les poignées).
func centre_poignees() -> Vector3:
    return Vector3(0.0, 0.0, _rallonge_au_pied() * 0.5)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = maxf(t.x, 0.5)
    hauteur = maxf(t.y, 0.5)
    profondeur_marche = clampf((t.z - palier) / float(_marches_reelles()), 0.2, 3.0)


func _init() -> void:
    decoupable = true   # les conduits et les cheminées peuvent creuser l'escalier (marches et rampe)


# Lu par Creusage : l'escalier n'est coupé que par les conduits et cheminées (pas par le creux d'une maison, ni par un autre escalier).
func est_escalier() -> bool:
    return true


func _prolongement_reel() -> float:
    if prolongement_rampe >= 0.0:
        return prolongement_rampe
    var parent := get_parent()
    if parent != null and name == &"EscalierAuto" and "epaisseur_murs" in parent:
        return float(parent.get("epaisseur_murs"))
    return 0.0


func _nombre_de_marches() -> int:
    return maxi(1, roundi(hauteur / hauteur_marche))


# Hauteur où l'on arrive. Avec un palier, un escalier auto de maison monte jusqu'au sol de l'étage (la dalle comprise).
func _hauteur_arrivee() -> float:
    return hauteur + (_prolongement_reel() if palier > 0.0 else 0.0)


func _marches_reelles() -> int:
    return maxi(1, roundi(_hauteur_arrivee() / hauteur_marche))


# De combien l'escalier dépasse, côté départ, à cause du palier.
func _rallonge_au_pied() -> float:
    if palier <= 0.0:
        return 0.0
    return palier + (_marches_reelles() - _nombre_de_marches()) * profondeur_marche


func _empreinte() -> Vector2:
    return Vector2(largeur, _nombre_de_marches() * profondeur_marche)


# Trou dans le plancher du dessus : toute l'emprise de l'escalier, depuis 1,5 m sous son niveau d'arrivée jusqu'à 1 m au dessus.
func _trous_locaux() -> Array:
    if not perce_l_etage:
        return []
    var arrivee := _hauteur_arrivee()
    var bas := maxf(arrivee - 1.5, 0.0)
    var haut := arrivee + HAUTEUR_TROU_AU_DESSUS
    var longueur := _marches_reelles() * profondeur_marche
    var fond := -_nombre_de_marches() * profondeur_marche * 0.5   # le bout de l'escalier, côté arrivée
    var trous := [{"centre": Vector3(0.0, (bas + haut) * 0.5, fond + palier + longueur * 0.5),
            "taille": Vector3(largeur, haut - bas, longueur),
            "rot": Vector3.ZERO, "cyl": false}]
    if palier > 0.0:
        # Le palier remplace le plancher à cet endroit : on enlève juste sa place.
        bas = maxf(arrivee - EPAISSEUR_PALIER, 0.0)
        trous.append({"centre": Vector3(0.0, (bas + haut) * 0.5, fond + palier * 0.5),
                "taille": Vector3(largeur, haut - bas, palier), "rot": Vector3.ZERO, "cyl": false})
    return trous


func _construire() -> void:
    var nombre := _marches_reelles()
    var haut_reelle := _hauteur_arrivee() / nombre
    var longueur := nombre * profondeur_marche
    var recul := _rallonge_au_pied() - (longueur - _nombre_de_marches() * profondeur_marche) * 0.5   # milieu des marches
    for k in range(1, nombre + 1):
        var haut := haut_reelle * k
        var z := recul + longueur * 0.5 - (k - 0.5) * profondeur_marche
        _boite(_formes, "Marche%d" % k, Vector3(0.0, haut * 0.5, z), Vector3(largeur, haut, profondeur_marche), MAT_MUR)

    if palier > 0.0:
        var bas := maxf(_hauteur_arrivee() - EPAISSEUR_PALIER, 0.0)
        _boite(_formes, "Palier", Vector3(0.0, (bas + _hauteur_arrivee()) * 0.5, (palier - _nombre_de_marches() * profondeur_marche) * 0.5),
                Vector3(largeur, _hauteur_arrivee() - bas, palier), MAT_MUR)

    if rampe_invisible and haut_reelle <= profondeur_marche + 0.001:
        # La surface de la rampe passe par le bord avant de chaque marche : du pied de l'escalier (hauteur 0,
        # une marche en avant) jusqu'au bord avant de la dernière marche.
        var haut_totale := haut_reelle * nombre
        var angle := atan2(haut_totale, longueur)
        var rampe := CSGBox3D.new()
        rampe.name = "Rampe"
        rampe.use_collision = true
        var rallonge := _prolongement_reel() if palier <= 0.0 else 0.0
        rampe.size = Vector3(largeur, EPAISSEUR_RAMPE, sqrt(longueur * longueur + haut_totale * haut_totale) * (haut_totale + rallonge) / haut_totale)
        rampe.rotation = Vector3(angle, 0.0, 0.0)
        # Milieu de la surface : à mi hauteur et à une profondeur de marche de l'origine. On descend d'une demi épaisseur.
        rampe.position = Vector3(0.0, (haut_totale + rallonge) * 0.5 - EPAISSEUR_RAMPE * 0.5 * cos(angle),
                recul + profondeur_marche - rallonge * longueur / (2.0 * haut_totale) - EPAISSEUR_RAMPE * 0.5 * sin(angle))
        rampe.material = MAT_RAMPE_VISIBLE if montrer_rampe else MAT_INVISIBLE
        _formes.add_child(rampe)
