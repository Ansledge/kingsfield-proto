@tool
extends "res://blocking/piece_base.gd"

# Arbre (blocking) : un tronc, des grosses branches qui tournent autour comme un escalier, et une cime tout en haut.
# Le joueur monte en sautant de branche en branche (ou en se hissant), sans échelle.
# L'origine de la pièce est au centre de la base du tronc.
# Les branches sont plus longues en bas, plus courtes en haut. Les touffes vertes au bout des branches sont décoratives (sans collision).

enum Format { PETIT, MOYEN, GRAND, PERSONNALISE }

# Pour chaque format : hauteur totale, longueur des branches du bas, écart entre deux branches, demi-largeur du tronc.
const FORMATS := [
    [8.0, 2.5, 1.6, 0.5],
    [11.0, 3.0, 1.6, 0.7],
    [16.0, 4.0, 1.8, 1.0],
]

const EPAISSEUR_BRANCHE := 0.5
const LARGEUR_BRANCHE := 1.2
const PLACE_POUR_LE_JOUEUR := 2.4   # hauteur libre au dessus de la dernière branche, avant la cime
const TOUR_ENTRE_BRANCHES := 110.0   # degrés entre une branche et la suivante
const INCLINAISON := 6.0   # les branches montent légèrement vers leur bout

static var _mat_tronc: StandardMaterial3D = null
static var _mat_feuillage: StandardMaterial3D = null

var _synchro := false

## Taille toute faite : Petit 8 m, Moyen 11 m, Grand 16 m de haut. Si tu changes une taille à la main, ce menu passe en Personnalisé.
@export var format := Format.MOYEN:
    set(valeur):
        format = valeur
        if _pret and valeur != Format.PERSONNALISE:
            _appliquer_format()
        else:
            _reconstruire()

## Hauteur totale : du sol au dessus de la cime.
@export_range(4.0, 40.0, 0.5, "suffix:m") var hauteur := 11.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()

## Longueur des branches du bas, mesurée depuis le tronc. Les branches du haut sont plus courtes.
@export_range(1.5, 8.0, 0.25, "suffix:m") var longueur_branches := 3.0:
    set(valeur):
        longueur_branches = valeur
        _reconstruire()

## Hauteur du dessus de la première branche. 3 m = il faut se hisser (limite du hissage). Plus bas, ça se saute.
@export_range(1.0, 6.0, 0.25, "suffix:m") var premiere_branche := 3.0:
    set(valeur):
        premiere_branche = valeur
        _reconstruire()

## Hauteur entre deux branches. 1,5 m = se saute (limite du saut) ; plus haut, il faut se hisser.
@export_range(1.0, 2.5, 0.1, "suffix:m") var ecart_branches := 1.6:
    set(valeur):
        ecart_branches = valeur
        _reconstruire()

## Demi-largeur du tronc (0,7 = tronc de 1,4 m de côté).
@export_range(0.3, 3.0, 0.1, "suffix:m") var rayon_tronc := 0.7:
    set(valeur):
        rayon_tronc = valeur
        _reconstruire()


func _ready() -> void:
    if format != Format.PERSONNALISE:
        _appliquer_format()
    if Engine.is_editor_hint():
        call_deferred("_retirer_ancienne_echelle")
    super()


# La première version de l'arbre avait une échelle : on la retire des arbres déjà posés.
func _retirer_ancienne_echelle() -> void:
    var ancienne := get_node_or_null("EchelleArbre")
    if ancienne != null and is_inside_tree() and not has_meta("fantome"):
        remove_child(ancienne)
        ancienne.queue_free()
        EditorInterface.mark_scene_as_unsaved()


func _appliquer_format() -> void:
    var f: Array = FORMATS[format]
    _synchro = true
    hauteur = f[0]
    longueur_branches = f[1]
    ecart_branches = f[2]
    rayon_tronc = f[3]
    _synchro = false
    _reconstruire()


func _correspond_au_format() -> bool:
    var f: Array = FORMATS[format]
    return is_equal_approx(hauteur, f[0]) and is_equal_approx(longueur_branches, f[1]) \
            and is_equal_approx(ecart_branches, f[2]) and is_equal_approx(rayon_tronc, f[3])


func _reconstruire() -> void:
    if _pret and not _synchro and format != Format.PERSONNALISE and not _correspond_au_format():
        format = Format.PERSONNALISE
    super()


# La cime : sa largeur dépend des branches, sa hauteur aussi.
func _largeur_cime() -> float:
    return longueur_branches * 1.1


func _hauteur_cime() -> float:
    return _largeur_cime() * 0.6


# Hauteur réellement utilisée : assez pour une cime et une branche.
func _hauteur_utile() -> float:
    return maxf(hauteur, _hauteur_cime() + premiere_branche + PLACE_POUR_LE_JOUEUR + 0.5)


# Seul le tronc compte pour l'aimantation : il se cale sur la grille.
func _empreinte() -> Vector2:
    return Vector2(rayon_tronc * 2.0, rayon_tronc * 2.0)


# Poignées de taille (lues par l'outil) : envergure des branches, hauteur totale, envergure.
func taille_poignees() -> Vector3:
    var envergure := 2.0 * (longueur_branches + rayon_tronc)
    return Vector3(envergure, hauteur, envergure)


func fixer_taille_poignees(t: Vector3) -> void:
    var actuelle := 2.0 * (longueur_branches + rayon_tronc)
    var voulue := actuelle
    if not is_equal_approx(t.x, actuelle):
        voulue = t.x
    elif not is_equal_approx(t.z, actuelle):
        voulue = t.z
    longueur_branches = maxf(1.5, voulue * 0.5 - rayon_tronc)
    hauteur = t.y


func _construire() -> void:
    if _mat_tronc == null or not is_instance_valid(_mat_tronc):
        _mat_tronc = StandardMaterial3D.new()
        _mat_tronc.albedo_color = Color(0.42, 0.28, 0.17)
    if _mat_feuillage == null or not is_instance_valid(_mat_feuillage):
        _mat_feuillage = StandardMaterial3D.new()
        _mat_feuillage.albedo_color = Color(0.3, 0.55, 0.25)
    var r := rayon_tronc
    var h := _hauteur_utile()
    var c := _largeur_cime()
    var hc := _hauteur_cime()
    var bas_cime := h - hc
    # Tronc : un pied un peu plus large (racines), puis le fût jusqu'au milieu de la cime.
    var haut_tronc := bas_cime + hc * 0.5
    _boite(_formes, "Tronc", Vector3(0.0, haut_tronc * 0.5, 0.0), Vector3(r * 2.0, haut_tronc, r * 2.0), _mat_tronc)
    _boite(_formes, "Racines", Vector3(0.0, 0.5, 0.0), Vector3(r * 2.5, 1.0, r * 2.5), _mat_tronc)
    # Branches : en spirale autour du tronc, de plus en plus courtes vers le haut.
    var dernier := bas_cime - PLACE_POUR_LE_JOUEUR
    var nombre := 0
    if dernier >= premiere_branche:
        nombre = int(floor((dernier - premiere_branche) / ecart_branches)) + 1
    for i in range(nombre):
        var t := 0.0 if nombre <= 1 else float(i) / float(nombre - 1)
        var libre := lerpf(longueur_branches, longueur_branches * 0.55, t)   # partie qui dépasse du tronc
        var longueur := libre + r
        var dessus := premiere_branche + i * ecart_branches
        var base := Vector3(0.0, dessus - EPAISSEUR_BRANCHE * 0.5, 0.0)
        var rotation_branche := Basis(Vector3.UP, deg_to_rad(i * TOUR_ENTRE_BRANCHES)) \
                * Basis(Vector3.BACK, deg_to_rad(INCLINAISON))
        var branche := _boite(_formes, "Branche" + str(i), base, Vector3(longueur, EPAISSEUR_BRANCHE, LARGEUR_BRANCHE), _mat_tronc)
        branche.basis = rotation_branche
        branche.position = base + rotation_branche * Vector3(longueur * 0.5, 0.0, 0.0)
        # Touffe de feuilles au bout (décor, sans collision).
        var touffe := _boite(_formes, "Touffe" + str(i), base, Vector3(1.4, 0.9, 1.4), _mat_feuillage)
        touffe.use_collision = false
        touffe.basis = Basis(Vector3.UP, deg_to_rad(i * TOUR_ENTRE_BRANCHES + 20.0))
        touffe.position = base + rotation_branche * Vector3(longueur, EPAISSEUR_BRANCHE * 0.5 + 0.15, 0.0)
    # Cime : un gros bloc et deux blocs plus petits, tournés, pour casser la forme carrée.
    _boite(_formes, "Cime", Vector3(0.0, bas_cime + hc * 0.5, 0.0), Vector3(c, hc, c), _mat_feuillage)
    var cime2 := _boite(_formes, "Cime2", Vector3(c * 0.35, bas_cime + hc * 0.35, -c * 0.25), Vector3(c * 0.7, hc * 0.8, c * 0.7), _mat_feuillage)
    cime2.rotation_degrees = Vector3(0.0, 30.0, 0.0)
    var cime3 := _boite(_formes, "Cime3", Vector3(-c * 0.3, bas_cime + hc * 0.6, c * 0.3), Vector3(c * 0.65, hc * 0.9, c * 0.65), _mat_feuillage)
    cime3.rotation_degrees = Vector3(0.0, 55.0, 0.0)
