@tool
extends "res://blocking/piece_base.gd"


func _init() -> void:
    decoupable = true   # ce qui dépasse dans une maison creusée est coupé

# Maison creuse : une coque avec un intérieur praticable, une pièce par étage, une porte au rez-de-chaussée,
# des fenêtres et un dessus plat (qu'on peut parcourir) ou un toit en pente.
# L'origine de la pièce est au centre de sa base, au niveau du sol. La porte est dans le mur avant (côté Z négatif).
# Il n'y a pas d'escalier intérieur : tu poses la pièce escalier toi-même. L'option "Trémie" perce les planchers pour ça.

enum Toit { PLAT, PENTE }

const EPAISSEUR_PLANCHER := 0.3
const LARGEUR_PORTE := 1.4
const HAUTEUR_PORTE := 2.3

var _sol_courant: Array[Rect2] = []

## Longueur de la maison, dans le sens de l'axe rouge (X).
@export_range(3.0, 100.0, 0.5, "suffix:m") var longueur := 8.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Profondeur de la maison, dans le sens de l'axe bleu (Z).
@export_range(3.0, 100.0, 0.5, "suffix:m") var profondeur := 8.0:
    set(valeur):
        profondeur = valeur
        _reconstruire()

## Nombre d'étages.
@export_range(1, 10, 1) var etages := 1:
    set(valeur):
        etages = valeur
        _reconstruire()

## Hauteur d'un étage, d'un plancher au suivant. 3 m est la hauteur qu'on se hisse depuis le sol (limite validée) :
## avec un seul étage de 3 m, le toit plat se rejoint en se hissant.
@export_range(2.5, 10.0, 0.5, "suffix:m") var hauteur_etage := 3.0:
    set(valeur):
        hauteur_etage = valeur
        _reconstruire()

## Épaisseur des murs extérieurs.
@export_range(0.2, 2.0, 0.1, "suffix:m") var epaisseur_murs := 0.4:
    set(valeur):
        epaisseur_murs = valeur
        _reconstruire()

## Coche pour percer une porte (1,4 x 2,3 m) au centre du mur avant, au rez-de-chaussée.
@export var porte := true:
    set(valeur):
        porte = valeur
        _reconstruire()

## Nombre de fenêtres par façade et par étage, réparties régulièrement.
@export_range(0, 6, 1) var fenetres_par_facade := 1:
    set(valeur):
        fenetres_par_facade = valeur
        _reconstruire()

## Largeur d'une fenêtre.
@export_range(0.5, 3.0, 0.1, "suffix:m") var fenetre_largeur := 1.2:
    set(valeur):
        fenetre_largeur = valeur
        _reconstruire()

## Hauteur d'une fenêtre. 1,2 m se passe accroupi (comme le conduit minimum).
@export_range(0.5, 2.5, 0.1, "suffix:m") var fenetre_hauteur := 1.2:
    set(valeur):
        fenetre_hauteur = valeur
        _reconstruire()

## Hauteur du bas de la fenêtre au dessus du plancher. 1 m se saute facilement (muret facile).
@export_range(0.0, 2.0, 0.1, "suffix:m") var fenetre_appui := 1.0:
    set(valeur):
        fenetre_appui = valeur
        _reconstruire()

## Coche pour percer une trémie dans les planchers (coin arrière gauche), pour y poser un escalier.
@export var tremie := false:
    set(valeur):
        tremie = valeur
        _reconstruire()

## Largeur de la trémie. L'escalier standard fait 2 m de large.
@export_range(1.0, 10.0, 0.5, "suffix:m") var tremie_largeur := 2.5:
    set(valeur):
        tremie_largeur = valeur
        _reconstruire()

## Longueur de la trémie. Un escalier de 3 m de haut (marches de 0,25 x 0,3 m) fait 3,6 m de long.
@export_range(1.0, 10.0, 0.5, "suffix:m") var tremie_longueur := 4.0:
    set(valeur):
        tremie_longueur = valeur
        _reconstruire()

## Plat : le dessus est une dalle qu'on peut parcourir. Pente : un toit à deux pans, faîte dans le sens de l'axe bleu (Z).
@export var toit := Toit.PLAT:
    set(valeur):
        toit = valeur
        _reconstruire()

## Angle du toit en pente. Vert = 30 degrés ou moins, jaune jusqu'à 45 (la limite qu'on marche, à confirmer), rouge au dessus.
@export_range(10.0, 60.0, 1.0, "suffix:°") var angle_toit := 30.0:
    set(valeur):
        angle_toit = valeur
        _reconstruire()

## Coche pour que la maison ajoute une dalle sous ses parties qui ne reposent sur rien. Elle regarde les autres pièces :
## si leur haut est au niveau de la base de la maison (sol, toit d'une autre bâtisse...), il n'y a pas de dalle.
## Utile pour superposer des bâtisses décalées. Se met à jour quand tu déplaces la maison.
@export var sol_automatique := true:
    set(valeur):
        sol_automatique = valeur
        _reconstruire()

## Bouton : recalcule le sol. À utiliser si tu as déplacé ou changé une autre pièce sous la maison.
@export_tool_button("Recalculer le sol") var recalculer_sol = _reconstruire


func _empreinte() -> Vector2:
    return Vector2(longueur, profondeur)

func _ready() -> void:
    super()
    # Les autres pièces ne sont pas toutes construites au premier passage : on recalcule le sol juste après.
    call_deferred("_reconstruire")


var _reconstruction_demandee := false


func _aimanter() -> void:
    super()
    if sol_automatique and _pret and not _occupe and not _reconstruction_demandee and _calculer_sol() != _sol_courant:
        # Pas de reconstruction pendant le mouvement : on la fait juste après, sinon Godot affiche des erreurs.
        _reconstruction_demandee = true
        call_deferred("_reconstruction_differee")


func _reconstruction_differee() -> void:
    _reconstruction_demandee = false
    _reconstruire()


func _racine_scene() -> Node:
    var arbre := get_tree()
    if arbre == null:
        return null
    if Engine.is_editor_hint():
        return arbre.edited_scene_root
    return arbre.current_scene


# Cherche les blocs pleins dont le haut touche (ou traverse) le niveau de la base de la maison.
func _collecter_supports(noeud: Node, base_y: float, resultat: Array[AABB]) -> void:
    if noeud == self:
        return
    if noeud is CSGBox3D:
        var boite := noeud as CSGBox3D
        if boite.use_collision and boite.operation == CSGShape3D.OPERATION_UNION and boite.is_visible_in_tree():
            # Seuls les blocs droits comptent (pas une rampe inclinée).
            if absf(boite.global_transform.basis.y.y) > 0.999:
                var zone: AABB = boite.global_transform * AABB(-boite.size * 0.5, boite.size)
                if zone.position.y <= base_y + 0.05 and zone.end.y >= base_y - 0.05:
                    resultat.append(zone)
    for enfant in noeud.get_children():
        _collecter_supports(enfant, base_y, resultat)


func _cellule_soutenue(supports: Array[AABB], x: float, z: float) -> bool:
    var point := to_global(Vector3(x, 0.0, z))
    for zone in supports:
        if point.x >= zone.position.x and point.x <= zone.end.x and point.z >= zone.position.z and point.z <= zone.end.z:
            return true
    return false


# Rectangles (repère de la maison, vue du dessus) où il n'y a rien dessous, par cases de 0,5 m.
func _calculer_sol() -> Array[Rect2]:
    var resultat: Array[Rect2] = []
    if not sol_automatique or not is_inside_tree():
        return resultat
    var racine := _racine_scene()
    if racine == null:
        return resultat
    var supports: Array[AABB] = []
    _collecter_supports(racine, global_position.y, supports)
    var pas := PAS_GRILLE
    var nombre_x := roundi(longueur / pas)
    var nombre_z := roundi(profondeur / pas)
    var bandes: Array[Rect2] = []
    for j in range(nombre_z):
        var z0 := -profondeur * 0.5 + j * pas
        var debut := -1
        for i in range(nombre_x + 1):
            var libre := i < nombre_x and not _cellule_soutenue(supports, -longueur * 0.5 + (i + 0.5) * pas, z0 + pas * 0.5)
            if libre and debut < 0:
                debut = i
            elif not libre and debut >= 0:
                bandes.append(Rect2(Vector2(-longueur * 0.5 + debut * pas, z0), Vector2((i - debut) * pas, pas)))
                debut = -1
    # On regroupe les bandes voisines de même largeur pour limiter le nombre de dalles.
    for bande in bandes:
        var fusionnee := false
        for n in range(resultat.size()):
            var existante := resultat[n]
            if is_equal_approx(existante.position.x, bande.position.x) and is_equal_approx(existante.size.x, bande.size.x) \
                    and is_equal_approx(existante.end.y, bande.position.y):
                resultat[n] = Rect2(existante.position, Vector2(existante.size.x, existante.size.y + bande.size.y))
                fusionnee = true
                break
        if not fusionnee:
            resultat.append(bande)
    return resultat


# Creuse un trou dans la coque. "centre" est donné dans le repère de la pièce, la coque a son centre à mi hauteur.
func _creuser(coque: CSGBox3D, nom: String, centre: Vector3, taille: Vector3) -> void:
    var trou := CSGBox3D.new()
    trou.name = nom
    trou.operation = CSGShape3D.OPERATION_SUBTRACTION
    trou.size = taille
    trou.position = centre - Vector3(0.0, coque.size.y * 0.5, 0.0)
    coque.add_child(trou)


func _construire() -> void:
    var e := epaisseur_murs
    var ep := EPAISSEUR_PLANCHER
    var total := etages * hauteur_etage
    var interieur_x := longueur - 2.0 * e
    var interieur_z := profondeur - 2.0 * e

    var coque := _boite(_formes, "Coque", Vector3(0.0, total * 0.5, 0.0), Vector3(longueur, total, profondeur), MAT_MUR)
    # Vide intérieur : du sol jusque sous la dalle du dessus.
    _creuser(coque, "Interieur", Vector3(0.0, (total - ep - 0.1) * 0.5, 0.0), Vector3(interieur_x, total - ep + 0.1, interieur_z))

    if porte:
        var largeur_porte := minf(LARGEUR_PORTE, interieur_x - 0.4)
        _creuser(coque, "Porte", Vector3(0.0, (HAUTEUR_PORTE - 0.1) * 0.5, -(profondeur * 0.5 - e * 0.5)),
                Vector3(largeur_porte, HAUTEUR_PORTE + 0.1, e + 0.4))

    var numero := 0
    var haut_fenetre := minf(fenetre_hauteur, hauteur_etage - ep - fenetre_appui - 0.2)
    if fenetres_par_facade > 0 and haut_fenetre >= 0.5:
        for k in range(etages):
            var y := k * hauteur_etage + fenetre_appui + haut_fenetre * 0.5
            for i in range(fenetres_par_facade):
                var t := (i + 1.0) / (fenetres_par_facade + 1.0) - 0.5
                for cote in [-1.0, 1.0]:
                    # Façades avant et arrière (on évite la porte).
                    var x: float = t * longueur
                    var sur_la_porte: bool = porte and k == 0 and cote < 0.0 and absf(x) < (LARGEUR_PORTE + fenetre_largeur) * 0.5 + 0.1
                    if not sur_la_porte:
                        numero += 1
                        _creuser(coque, "Fenetre%d" % numero, Vector3(x, y, cote * (profondeur * 0.5 - e * 0.5)),
                                Vector3(fenetre_largeur, haut_fenetre, e + 0.4))
                    # Façades gauche et droite.
                    numero += 1
                    _creuser(coque, "Fenetre%d" % numero, Vector3(cote * (longueur * 0.5 - e * 0.5), y, t * profondeur),
                            Vector3(e + 0.4, haut_fenetre, fenetre_largeur))

    # Planchers entre les étages.
    for k in range(1, etages):
        var plancher := _boite(_formes, "Plancher%d" % k, Vector3(0.0, k * hauteur_etage - ep * 0.5, 0.0),
                Vector3(interieur_x, ep, interieur_z), MAT_DALLE)
        if tremie:
            var largeur_t := minf(tremie_largeur, interieur_x - 0.4)
            var longueur_t := minf(tremie_longueur, interieur_z - 0.4)
            var trou := CSGBox3D.new()
            trou.name = "Tremie"
            trou.operation = CSGShape3D.OPERATION_SUBTRACTION
            trou.size = Vector3(largeur_t, ep + 0.2, longueur_t)
            trou.position = Vector3(-interieur_x * 0.5 + largeur_t * 0.5, 0.0, interieur_z * 0.5 - longueur_t * 0.5)
            plancher.add_child(trou)

    # Sol automatique : une dalle sous les parties de la maison qui ne reposent sur rien.
    _sol_courant = _calculer_sol()
    for n in range(_sol_courant.size()):
        var zone := _sol_courant[n]
        var centre := zone.get_center()
        _boite(_formes, "Fondation%d" % (n + 1), Vector3(centre.x, -EPAISSEUR_PLANCHER * 0.5, centre.y),
                Vector3(zone.size.x, EPAISSEUR_PLANCHER, zone.size.y), MAT_DALLE)

    # Toit en pente : un prisme posé sur le haut de la coque.
    if toit == Toit.PENTE:
        var haut_toit := longueur * 0.5 * tan(deg_to_rad(angle_toit))
        var materiau := MAT_FACILE
        if angle_toit > 45.5:
            materiau = MAT_ROUGE
        elif angle_toit > 30.5:
            materiau = MAT_LIMITE
        var prisme := CSGPolygon3D.new()
        prisme.name = "Toit"
        prisme.use_collision = true
        prisme.polygon = PackedVector2Array([Vector2(-longueur * 0.5, 0.0), Vector2(0.0, haut_toit), Vector2(longueur * 0.5, 0.0)])
        prisme.mode = CSGPolygon3D.MODE_DEPTH
        prisme.depth = profondeur
        prisme.position = Vector3(0.0, total, profondeur * 0.5)
        prisme.material = materiau
        _formes.add_child(prisme)
