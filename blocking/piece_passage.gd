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
    [1.2, 6.0, 1.2, true, true, 0.5, false],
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
        _maj_creusable()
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

## Conduit : coche pour boucher le bout « entrée » (côté Z négatif, derrière la pièce) par un mur. Sert à faire un cul-de-sac ou un coude.
## Cheminée : bouche le bas du puits. Décoché, le bout est ouvert : s'il rencontre un autre conduit ou une autre cheminée, il s'ouvre dedans tout seul.
@export var ferme_entree := false:
    set(valeur):
        ferme_entree = valeur
        _reconstruire()

## Conduit : coche pour boucher le bout « sortie » (côté Z positif, devant la pièce) par un mur. Cheminée : bouche le haut du puits.
@export var ferme_sortie := false:
    set(valeur):
        ferme_sortie = valeur
        _reconstruire()

## Cheminée : coche pour ajouter un âtre, un passage dans le mur avant, au bas du puits. C'est un vrai « Passage » enfant de la cheminée :
## tu peux le déplacer, le tourner et le redimensionner (poignées) à la main. Décocher le retire.
@export var atre := false:
    set(valeur):
        atre = valeur
        _maj_atre()

## Coche pour que la pièce creuse les blocs pleins qu'elle traverse. Décoché : pas de trou.
@export var creuse_les_blocs := true:
    set(valeur):
        creuse_les_blocs = valeur
        _maj_groupe_percage()
        _reconstruire()


func _ready() -> void:
    if format != PERSONNALISE:
        _appliquer_format()
    _maj_creusable()
    super()


# Une pièce avec murs (conduit, cheminée) peut être percée par les autres passages : deux conduits qui se touchent s'ouvrent l'un dans l'autre.
# Son propre trou ne perce pas ses propres murs.
func _maj_creusable() -> void:
    decoupable = avec_murs
    if not is_inside_tree():
        return
    if avec_murs:
        add_to_group("blocking_creusable")
    else:
        remove_from_group("blocking_creusable")


func _maj_atre() -> void:
    if not _pret or not Engine.is_editor_hint() or not is_inside_tree() or has_meta("fantome"):
        return
    var ancien := get_node_or_null("AtreAuto")
    if not (atre and vertical and avec_murs):
        if ancien != null:
            remove_child(ancien)
            ancien.queue_free()
            EditorInterface.mark_scene_as_unsaved()
        return
    var racine := EditorInterface.get_edited_scene_root()
    var scene := load("res://blocking/passage.tscn") as PackedScene
    if ancien != null or racine == null or scene == null:
        return
    var passage := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
    passage.name = "AtreAuto"
    add_child(passage)
    passage.owner = racine
    passage.set("aimanter", false)
    passage.set("largeur", minf(1.0, largeur))
    passage.set("hauteur", minf(1.2, hauteur))
    passage.set("longueur", epaisseur + 0.2)
    # Au bas du mur avant (côté Z négatif), au milieu du mur : le trou traverse toute son épaisseur.
    passage.position = Vector3(0.0, 0.0, -(longueur * 0.5 + epaisseur * 0.5))
    passage.set("aimanter", true)
    EditorInterface.mark_scene_as_unsaved()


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
    _aimanter_dans_mur(longueur)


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
    # Bouts bouchés (cul-de-sac, coude) : un mur en travers, juste après le bout de l'ouverture.
    var bas := -epaisseur if avec_sol else 0.0
    var haut_bouche := hauteur + epaisseur - bas
    var centre_y := bas + haut_bouche * 0.5
    var decalage_z := longueur * 0.5 + epaisseur * 0.5
    if ferme_entree:
        _boite(_formes, "BoucheEntree", Vector3(0.0, centre_y, -decalage_z), Vector3(largeur + 2.0 * epaisseur, haut_bouche, epaisseur), materiau)
    if ferme_sortie:
        _boite(_formes, "BoucheSortie", Vector3(0.0, centre_y, decalage_z), Vector3(largeur + 2.0 * epaisseur, haut_bouche, epaisseur), materiau)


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
    # Bouts bouchés : un fond sous le puits (entrée) et un couvercle dessus (sortie).
    var taille_bouche := Vector3(largeur + 2.0 * epaisseur, epaisseur, longueur + 2.0 * epaisseur)
    if ferme_entree:
        _boite(_formes, "BoucheEntree", Vector3(0.0, -epaisseur * 0.5, 0.0), taille_bouche, materiau)
    if ferme_sortie:
        _boite(_formes, "BoucheSortie", Vector3(0.0, hauteur + epaisseur * 0.5, 0.0), taille_bouche, materiau)


# Poignées de taille (lues par l'outil) : la taille libre du trou, dans l'ordre largeur, hauteur, longueur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, hauteur, longueur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    hauteur = t.y
    longueur = t.z
