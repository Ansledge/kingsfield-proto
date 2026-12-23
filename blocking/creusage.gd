@tool
extends RefCounted

# Creusage : les pièces « passage » (arche, conduit, cheminée) et les blocs transformés en maison
# percent leurs trous dans les formes pleines qu'ils traversent (blocs, toits, murs de maison...).
# Les trous sont des formes en soustraction ajoutées à la forme visée (jamais enregistrées dans la scène).
# Le calcul est demandé de partout mais fait une seule fois, juste après, pour ne rien reconstruire pendant un mouvement.

static var _demande := false
static var _dernier := 0   # moment (ms) du dernier calcul
const INTERVALLE_MS := 120   # pendant un geste continu (poignées, déplacement), au plus un calcul par intervalle


static func demander(arbre: SceneTree) -> void:
    if _demande or arbre == null:
        return
    _demande = true
    var attente := INTERVALLE_MS - (Time.get_ticks_msec() - _dernier)
    if attente > 10:
        arbre.create_timer(attente / 1000.0).timeout.connect(_executer.bind(arbre))
    else:
        _executer.call_deferred(arbre)


static func _executer(arbre: SceneTree) -> void:
    _demande = false
    _dernier = Time.get_ticks_msec()
    if arbre == null or not is_instance_valid(arbre):
        return
    # Les pièces d'eau « au niveau du sol » se calent d'abord, pour que leurs trous soient au bon endroit.
    for eau in arbre.get_nodes_in_group("blocking_eau"):
        if eau.has_method("ajuster_niveau"):
            eau.call("ajuster_niveau")
    var coupes: Array = []
    for passage in arbre.get_nodes_in_group("blocking_percage"):
        if passage is Node3D and passage.is_inside_tree() and passage.is_visible_in_tree() \
                and not passage.has_meta("fantome") and passage.has_method("boites_de_percage"):
            for b in passage.call("boites_de_percage"):
                b["src"] = passage
                b["interieur"] = false
                coupes.append(b)
    var cibles := arbre.get_nodes_in_group("blocking_creusable")
    # Blocs transformés en maison : leur intérieur est un volume à creuser, pour eux et pour ce qui dépasse dedans.
    for cible in cibles:
        if cible is Node3D and cible.is_inside_tree() and not cible.has_meta("fantome") \
                and cible.has_method("epaisseur_creux") and cible.has_method("racine_csg"):
            var epaisseur := float(cible.call("epaisseur_creux"))
            var forme := cible.call("racine_csg") as CSGBox3D
            if epaisseur > 0.0 and forme != null and forme.is_inside_tree():
                var interieur := forme.size - Vector3.ONE * 2.0 * epaisseur
                var transfo := forme.global_transform
                if cible.has_method("sans_sol") and bool(cible.call("sans_sol")):
                    # Pas de sol : le creux descend jusqu'au bas du bloc (un peu en dessous, pour ne pas avoir deux faces au même endroit).
                    interieur.y += epaisseur + 0.05
                    transfo = transfo * Transform3D(Basis.IDENTITY, Vector3(0.0, -(epaisseur + 0.05) * 0.5, 0.0))
                if interieur.x > 0.1 and interieur.y > 0.1 and interieur.z > 0.1:
                    coupes.append({"t": transfo, "taille": interieur, "cyl": false,
                            "src": cible, "interieur": true})
    # Sol auto (dalle qui couvre tout) puis fondations des blocs (colonnes pleines jusqu'au sol).
    var niveau_sol := NAN
    for sol in arbre.get_nodes_in_group("blocking_sol_auto"):
        if sol is Node3D and sol.is_inside_tree() and not sol.has_meta("fantome"):
            sol.call("recalculer")
            niveau_sol = float(sol.call("niveau_sol"))
    for cible in cibles:
        if cible is Node3D and cible.is_inside_tree() and cible.has_method("maj_couleur_niveau"):
            cible.call("maj_couleur_niveau", niveau_sol)
    for cible in cibles:
        if cible is Node3D and cible.is_inside_tree() and "fondation_auto" in cible:
            _fondation(cible as Node3D, niveau_sol)
    for cible in cibles:
        if cible is Node3D and cible.is_inside_tree() and not cible.has_meta("fantome"):
            var formes: Array[CSGShape3D] = []
            _racines(cible, formes)
            for forme in formes:
                _creuser(forme, coupes, cible)


# Les formes de base d'une pièce (celles qui ne sont pas elles-mêmes dans une autre forme).
static func _racines(noeud: Node, liste: Array[CSGShape3D]) -> void:
    for enfant in noeud.get_children():
        if enfant is CSGShape3D:
            if not String(enfant.name).begins_with("Trou"):
                liste.append(enfant)
        elif not enfant.has_method("_reconstruire"):
            _racines(enfant, liste)   # (une pièce enfant, comme l'escalier auto, a ses propres formes : on ne les prend pas)


# Boite autour d'une forme, dans son propre repère (calculée à partir de ses réglages, sans attendre l'éditeur).
static func _boite_locale(forme: CSGShape3D) -> AABB:
    if forme is CSGBox3D:
        var taille := (forme as CSGBox3D).size
        return AABB(-taille * 0.5, taille)
    if forme is CSGCylinder3D:
        var cylindre := forme as CSGCylinder3D
        return AABB(Vector3(-cylindre.radius, -cylindre.height * 0.5, -cylindre.radius),
                Vector3(cylindre.radius * 2.0, cylindre.height, cylindre.radius * 2.0))
    if forme is CSGPolygon3D:
        var polygone := forme as CSGPolygon3D
        if polygone.polygon.size() > 0 and polygone.mode == CSGPolygon3D.MODE_DEPTH:
            var petit := polygone.polygon[0]
            var grand := polygone.polygon[0]
            for point in polygone.polygon:
                petit = petit.min(point)
                grand = grand.max(point)
            return AABB(Vector3(petit.x, petit.y, -polygone.depth), Vector3(grand.x - petit.x, grand.y - petit.y, polygone.depth))
    return forme.get_aabb()


static func _creuser(forme: CSGShape3D, coupes: Array, cible: Node) -> void:
    if forme == null or not is_instance_valid(forme) or not forme.is_inside_tree():
        return
    var locale := _boite_locale(forme)
    var zone: AABB = forme.global_transform * locale
    var utiles: Array = []
    var cle := str(forme.global_transform) + str(locale) + ";"
    var ignore_passages := cible.has_method("ignore_les_passages") and bool(cible.call("ignore_les_passages"))
    for c in coupes:
        if c["src"] == cible and not c["interieur"]:
            continue   # une pièce ne se perce pas elle-même
        if ignore_passages and not c["interieur"]:
            continue   # une simple caisse n'est pas creusée par les passages
        if c["interieur"] and "garde_dans_maison" in cible and bool(cible.get("garde_dans_maison")):
            continue   # cloison : le creux de la maison ne la coupe pas (les passages, oui)
        if c["interieur"] and "sans_murs" in cible:
            continue   # le creux d'une maison ne coupe pas les arches
        if c["interieur"] and "avec_murs" in cible:
            continue   # le creux d'une maison ne coupe pas les conduits ni les cheminées (seuls les autres passages les creusent)
        if cible.has_method("est_escalier") and (c["interieur"] or not ("avec_murs" in c["src"])):
            continue   # un escalier n'est creusé que par les conduits et les cheminées
        var t: Transform3D = c["t"]
        var taille: Vector3 = c["taille"]
        var zone_trou: AABB = t * AABB(-taille * 0.5, taille)
        if not zone.grow(0.001).intersects(zone_trou):
            continue
        if c["interieur"] and c["src"] != cible and zone_trou.grow(0.01).encloses(zone):
            continue   # entièrement dans la maison (meuble, cloison) : on le garde, seul ce qui dépasse est coupé
        utiles.append(c)
        cle += str(t) + str(taille) + str(c["cyl"]) + ";"
    # Rien n'a changé depuis la dernière fois : on ne touche à rien (sauf le matériau des faces creusées, qui suit le bloc).
    if forme.has_meta("creusage_cle") and forme.get_meta("creusage_cle") == cle:
        _materiau_des_trous(forme)
        return
    forme.set_meta("creusage_cle", cle)
    var anciens: Array[Node] = []
    for enfant in forme.get_children():
        if String(enfant.name).begins_with("Trou"):
            anciens.append(enfant)
    for ancien in anciens:
        forme.remove_child(ancien)
        ancien.queue_free()
    var numero := 0
    for c in utiles:
        var trou: CSGShape3D
        var taille: Vector3 = c["taille"]
        if c["cyl"]:
            var cylindre := CSGCylinder3D.new()
            cylindre.radius = taille.x * 0.5
            cylindre.height = taille.y
            cylindre.sides = 24
            trou = cylindre
        else:
            var boite := CSGBox3D.new()
            boite.size = taille
            trou = boite
        trou.name = "Trou" + str(numero)
        trou.operation = CSGShape3D.OPERATION_SUBTRACTION
        forme.add_child(trou)   # pas de propriétaire : jamais enregistré dans la scène
        trou.global_transform = c["t"]
        numero += 1
    _materiau_des_trous(forme)


# Les faces creusées prennent le matériau du trou : on lui donne celui du bloc, avec sa couleur et son quadrillage.
static func _materiau_des_trous(forme: CSGShape3D) -> void:
    var materiau: Variant = forme.get("material")
    if materiau == null:
        materiau = preload("res://blocking/mat_mur.tres")
    for enfant in forme.get_children():
        if String(enfant.name).begins_with("Trou") and enfant is CSGShape3D and "material" in enfant:
            if enfant.get("material") != materiau:
                enfant.set("material", materiau)


# Palier plat en haut des escaliers automatiques, contre le mur : on arrive dessus, puis on sort sur le côté.
const PALIER_ESCALIER := 1.0


# Escalier automatique d'une maison : un « Escalier maison » ajouté en enfant du bloc, contre le mur du fond,
# de l'étage creusé jusqu'au sol de l'étage du dessus. Il est enregistré dans la scène, donc tu peux le bouger à la main.
# `taille` = taille du bloc (X, hauteur, Z), `epaisseur` = épaisseur des murs.
static func ajouter_escalier(piece: Node3D, taille: Vector3, epaisseur: float, avec_sol := true) -> void:
    if not Engine.is_editor_hint() or not piece.is_inside_tree() or piece.has_meta("fantome"):
        return
    var racine := EditorInterface.get_edited_scene_root()
    if racine == null or piece.get_node_or_null("EscalierAuto") != null:
        return
    var scene := load("res://blocking/escalier_maison.tscn") as PackedScene
    if scene == null:
        return
    var escalier := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
    escalier.name = "EscalierAuto"
    var interieur := taille - Vector3.ONE * 2.0 * epaisseur
    piece.add_child(escalier)
    escalier.owner = racine
    escalier.set("aimanter", false)
    escalier.set("largeur", clampf(minf(1.5, interieur.x), 0.5, 50.0))
    # L'escalier monte du sol de la maison jusqu'au plafond (le dessous de la dalle du haut), sans le dépasser.
    var hauteur_utile := taille.y - epaisseur * (2.0 if avec_sol else 1.0)
    escalier.set("hauteur", clampf(hauteur_utile, 0.5, 100.0))
    var nombre := maxi(1, roundi(hauteur_utile / float(escalier.get("hauteur_marche"))))
    # Si l'escalier est trop long pour la pièce, on raccourcit ses marches.
    var longueur: float = nombre * float(escalier.get("profondeur_marche"))
    if longueur > interieur.z:
        escalier.set("profondeur_marche", clampf(interieur.z / nombre, 0.2, 3.0))
        longueur = nombre * float(escalier.get("profondeur_marche"))
    # Le palier, si la pièce est assez longue. L'escalier monte alors jusqu'au sol du dessus, et on garde de la place au pied.
    var hautes := maxi(1, roundi((hauteur_utile + epaisseur) / float(escalier.get("hauteur_marche"))))
    var palier := minf(PALIER_ESCALIER, interieur.z - 0.7 - hautes * 0.26)
    if palier >= 0.6:
        palier = snappedf(palier - 0.049, 0.1)
        escalier.set("palier", palier)
        escalier.set("profondeur_marche", clampf(floorf((interieur.z - 0.9 - palier) / hautes * 100.0) / 100.0, 0.26, 0.3))
        longueur = nombre * float(escalier.get("profondeur_marche"))
    var largeur: float = escalier.get("largeur")
    # Contre le mur du fond (côté Z négatif), dans le coin à gauche. L'escalier monte vers ce mur.
    escalier.position = Vector3(-interieur.x * 0.5 + largeur * 0.5, epaisseur if avec_sol else 0.0, -interieur.z * 0.5 + longueur * 0.5)
    escalier.set("aimanter", true)
    EditorInterface.mark_scene_as_unsaved()


static func retirer_escalier(piece: Node3D) -> void:
    var escalier := piece.get_node_or_null("EscalierAuto")
    if escalier != null:
        piece.remove_child(escalier)
        escalier.queue_free()
        if Engine.is_editor_hint():
            EditorInterface.mark_scene_as_unsaved()


# Porte automatique d'une maison : une « Porte maison » ajoutée en enfant du bloc, au centre du mur avant (côté Z négatif),
# avec un trou dans le mur. Enregistrée dans la scène : tu peux la bouger à la main.
static func ajouter_porte(piece: Node3D, taille: Vector3, epaisseur: float, avec_sol := true) -> void:
    if not Engine.is_editor_hint() or not piece.is_inside_tree() or piece.has_meta("fantome"):
        return
    var racine := EditorInterface.get_edited_scene_root()
    if racine == null or piece.get_node_or_null("PorteAuto") != null:
        return
    var scene := load("res://blocking/porte_maison.tscn") as PackedScene
    if scene == null:
        return
    var porte := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
    porte.name = "PorteAuto"
    var interieur := taille - Vector3.ONE * 2.0 * epaisseur
    if not avec_sol:
        interieur.y += epaisseur
    piece.add_child(porte)
    porte.owner = racine
    porte.set("aimanter", false)
    porte.set("largeur", clampf(minf(2.0, interieur.x - 0.4), 0.5, 6.0))
    porte.set("hauteur", clampf(minf(2.9, interieur.y - 0.1), 1.0, 8.0))
    porte.set("epaisseur_mur", epaisseur + 0.2)
    porte.position = Vector3(0.0, epaisseur if avec_sol else 0.0, -taille.z * 0.5 + epaisseur * 0.5)
    porte.set("aimanter", true)
    EditorInterface.mark_scene_as_unsaved()


static func retirer_porte(piece: Node3D) -> void:
    var porte := piece.get_node_or_null("PorteAuto")
    if porte != null:
        piece.remove_child(porte)
        porte.queue_free()
        if Engine.is_editor_hint():
            EditorInterface.mark_scene_as_unsaved()


# Fenêtres automatiques d'une maison : une « Fenêtre maison » sur chacun des 4 murs, à 1 m du sol (centrée sur les murs
# du fond, de gauche et de droite ; sur le mur de la porte, à côté de la porte). Enregistrées dans la scène : tu peux les bouger ou les supprimer à la main.
static func ajouter_fenetres(piece: Node3D, taille: Vector3, epaisseur: float, avec_porte := true, avec_sol := true) -> void:
    if not Engine.is_editor_hint() or not piece.is_inside_tree() or piece.has_meta("fantome"):
        return
    var racine := EditorInterface.get_edited_scene_root()
    var scene := load("res://blocking/fenetre_maison.tscn") as PackedScene
    if racine == null or scene == null:
        return
    var interieur := taille - Vector3.ONE * 2.0 * epaisseur
    if not avec_sol:
        interieur.y += epaisseur
    var e_sol := epaisseur if avec_sol else 0.0
    var appui := minf(1.0, maxf(interieur.y - 1.0, 0.0))
    var haut := clampf(minf(1.4, interieur.y - appui - 0.3), 0.3, 10.0)
    # Mur de la porte (avant) : la fenêtre se met dans la moitié gauche, entre la porte et le coin.
    var porte_demi := minf(2.0, interieur.x - 0.4) * 0.5 if avec_porte else 0.0
    var libre_avant := interieur.x * 0.5 - porte_demi
    var x_avant := -(interieur.x * 0.5 + porte_demi) * 0.5 if avec_porte else 0.0
    var long_avant := libre_avant * 2.0 if avec_porte else interieur.x
    # Chaque mur : nom, position, rotation (le côté +Z de la fenêtre regarde l'intérieur), longueur intérieure du mur.
    var murs := [
        ["FenetreAuto4", Vector3(x_avant, e_sol + appui, -taille.z * 0.5 + epaisseur * 0.5), 0.0, long_avant],
        ["FenetreAuto1", Vector3(0.0, e_sol + appui, taille.z * 0.5 - epaisseur * 0.5), 180.0, interieur.x],
        ["FenetreAuto2", Vector3(-taille.x * 0.5 + epaisseur * 0.5, e_sol + appui, 0.0), 90.0, interieur.z],
        ["FenetreAuto3", Vector3(taille.x * 0.5 - epaisseur * 0.5, e_sol + appui, 0.0), -90.0, interieur.z],
    ]
    for mur in murs:
        if piece.get_node_or_null(mur[0]) != null or float(mur[3]) - 0.8 < 0.3:
            continue   # déjà là, ou mur trop court
        var fenetre := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
        fenetre.name = mur[0]
        piece.add_child(fenetre)
        fenetre.owner = racine
        fenetre.set("aimanter", false)
        fenetre.set("largeur", clampf(minf(1.2, float(mur[3]) - 0.8), 0.3, 10.0))
        fenetre.set("hauteur", haut)
        fenetre.set("epaisseur_mur", epaisseur + 0.2)
        fenetre.position = mur[1]
        fenetre.rotation_degrees = Vector3(0.0, float(mur[2]), 0.0)
        fenetre.set("aimanter", true)
    EditorInterface.mark_scene_as_unsaved()


static func retirer_fenetres(piece: Node3D) -> void:
    for nom in ["FenetreAuto1", "FenetreAuto2", "FenetreAuto3", "FenetreAuto4"]:
        var fenetre := piece.get_node_or_null(nom)
        if fenetre != null:
            piece.remove_child(fenetre)
            fenetre.queue_free()
    if Engine.is_editor_hint():
        EditorInterface.mark_scene_as_unsaved()


# Zone (X et Z) couverte par toutes les formes pleines sous `parent`, sans `ignorer` ni les fantômes. Renvoie un Rect2, ou null.
static func etendue(parent: Node, ignorer: Node) -> Variant:
    var etat: Array = [Vector2(INF, INF), Vector2(-INF, -INF)]
    _etendre(parent, ignorer, etat)
    if (etat[0] as Vector2).x == INF:
        return null
    return Rect2(etat[0], (etat[1] as Vector2) - (etat[0] as Vector2))


static func _etendre(noeud: Node, ignorer: Node, etat: Array) -> void:
    for enfant in noeud.get_children():
        if enfant == ignorer or enfant.has_meta("fantome"):
            continue
        if enfant is Node3D and not (enfant as Node3D).visible:
            continue
        if enfant is CSGShape3D:
            var forme := enfant as CSGShape3D
            if forme.operation != CSGShape3D.OPERATION_UNION or not forme.is_inside_tree() or forme.has_meta("eau"):
                continue
            var zone: AABB = forme.global_transform * _boite_locale(forme)
            etat[0] = (etat[0] as Vector2).min(Vector2(zone.position.x, zone.position.z))
            etat[1] = (etat[1] as Vector2).max(Vector2(zone.end.x, zone.end.z))
        else:
            _etendre(enfant, ignorer, etat)


# Fondation d'un bloc : une colonne pleine, de la base du bloc jusqu'au niveau du sol (plateaux surélevés).
# Pas de Sol auto dans la scène (niveau_sol vaut NAN) : pas de fondation.
static func _fondation(cible: Node3D, niveau_sol: float) -> void:
    var existante := cible.get_node_or_null("Fondation") as CSGBox3D
    var hauteur := cible.global_position.y - niveau_sol
    var voulue: bool = bool(cible.get("fondation_auto")) and not is_nan(niveau_sol) and hauteur > 0.02 \
            and not cible.has_meta("fantome") and cible.has_method("empreinte_fondation")
    if not voulue:
        if existante != null:
            cible.remove_child(existante)
            existante.queue_free()
        return
    var empreinte: Vector2 = cible.call("empreinte_fondation")
    if existante == null:
        existante = CSGBox3D.new()
        existante.name = "Fondation"
        existante.use_collision = true
        existante.material = preload("res://blocking/mat_mur.tres")
        cible.add_child(existante)   # pas de propriétaire : jamais enregistré dans la scène
    var taille := Vector3(empreinte.x, hauteur, empreinte.y)
    if not existante.size.is_equal_approx(taille):
        existante.size = taille
    var position_voulue := Vector3(0.0, -hauteur * 0.5, 0.0)
    if not existante.position.is_equal_approx(position_voulue):
        existante.position = position_voulue


# Boite (dans le monde) autour des formes pleines d'une pièce, sans ses pièces enfants. Renvoie un AABB, ou null.
static func boite_monde(noeud: Node, sans_fondation := false) -> Variant:
    var formes: Array[CSGShape3D] = []
    _racines(noeud, formes)
    var boite := AABB()
    var premiere := true
    for forme in formes:
        if not forme.is_inside_tree() or (sans_fondation and forme.name == "Fondation"):
            continue
        var zone: AABB = forme.global_transform * _boite_locale(forme)
        boite = zone if premiere else boite.merge(zone)
        premiere = false
    if premiere:
        return null
    return boite
