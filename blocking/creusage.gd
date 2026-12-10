@tool
extends RefCounted

# Creusage : les pièces « passage » (arche, conduit, cheminée) percent leur trou dans les blocs pleins qu'elles traversent.
# Les trous sont des formes en soustraction ajoutées au bloc (jamais enregistrées dans la scène).
# Le calcul est demandé de partout mais fait une seule fois, juste après, pour ne rien reconstruire pendant un mouvement.

static var _demande := false


static func demander(arbre: SceneTree) -> void:
    if _demande or arbre == null:
        return
    _demande = true
    _executer.call_deferred(arbre)


static func _executer(arbre: SceneTree) -> void:
    _demande = false
    if arbre == null or not is_instance_valid(arbre):
        return
    var boites: Array = []
    for passage in arbre.get_nodes_in_group("blocking_percage"):
        if passage is Node3D and passage.is_inside_tree() and passage.is_visible_in_tree() \
                and not passage.has_meta("fantome") and passage.has_method("boites_de_percage"):
            boites.append_array(passage.call("boites_de_percage"))
    for cible in arbre.get_nodes_in_group("blocking_creusable"):
        if cible is Node3D and cible.is_inside_tree() and cible.has_method("racine_csg"):
            _creuser(cible.call("racine_csg") as CSGShape3D, boites)


static func _creuser(racine: CSGShape3D, boites: Array) -> void:
    if racine == null or not is_instance_valid(racine) or not racine.is_inside_tree() or not (racine is CSGBox3D):
        return
    var taille_racine: Vector3 = (racine as CSGBox3D).size
    var zone: AABB = racine.global_transform * AABB(-taille_racine * 0.5, taille_racine)
    var utiles: Array = []
    var cle := str(racine.global_transform) + str(taille_racine) + ";"
    for b in boites:
        var t: Transform3D = b["t"]
        var taille: Vector3 = b["taille"]
        var zone_trou: AABB = t * AABB(-taille * 0.5, taille)
        if zone.grow(0.001).intersects(zone_trou):
            utiles.append(b)
            cle += str(t) + str(taille) + str(b["cyl"]) + ";"
    # Rien n'a changé depuis la dernière fois : on ne touche à rien.
    if racine.has_meta("creusage_cle") and racine.get_meta("creusage_cle") == cle:
        return
    racine.set_meta("creusage_cle", cle)
    var anciens: Array[Node] = []
    for enfant in racine.get_children():
        if String(enfant.name).begins_with("Trou"):
            anciens.append(enfant)
    for ancien in anciens:
        racine.remove_child(ancien)
        ancien.queue_free()
    var numero := 0
    for b in utiles:
        var forme: CSGShape3D
        var taille: Vector3 = b["taille"]
        if b["cyl"]:
            var cylindre := CSGCylinder3D.new()
            cylindre.radius = taille.x * 0.5
            cylindre.height = taille.y
            cylindre.sides = 24
            forme = cylindre
        else:
            var boite := CSGBox3D.new()
            boite.size = taille
            forme = boite
        forme.name = "Trou" + str(numero)
        forme.operation = CSGShape3D.OPERATION_SUBTRACTION
        racine.add_child(forme)   # pas de propriétaire : jamais enregistré dans la scène
        forme.global_transform = b["t"]
        numero += 1
