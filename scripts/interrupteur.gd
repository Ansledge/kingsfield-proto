@tool
extends StaticBody3D

# Un levier posé sur un mur. On le vise et on appuie sur la touche d'interaction : il s'abaisse
# et ouvre les portes « interrupteur » de même identifiant. Le levier regarde vers +Z (la face
# avec le levier est celle qui est tournée vers le bleu dans l'éditeur).

@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _construire_visuel()

var _actif := false
var _levier: Node3D


func _ready() -> void:
    var forme := CollisionShape3D.new()
    var boite := BoxShape3D.new()
    boite.size = Vector3(0.5, 0.6, 0.3)
    forme.shape = boite
    forme.position = Vector3(0.0, 0.0, 0.1)
    add_child(forme)
    _construire_visuel()


static func couleur_pour(id: String) -> Color:
    match id:
        "rouge":
            return Color(0.85, 0.15, 0.15)
        "bleu":
            return Color(0.2, 0.4, 0.9)
        "vert":
            return Color(0.2, 0.75, 0.3)
        "jaune":
            return Color(0.95, 0.8, 0.2)
    return Color(0.7, 0.7, 0.7)


func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    for enfant in get_children():
        if enfant is CSGShape3D or enfant is Node3D and not enfant is CollisionShape3D:
            enfant.queue_free()
    var plaque := CSGBox3D.new()
    plaque.size = Vector3(0.4, 0.5, 0.06)
    plaque.position = Vector3(0.0, 0.0, 0.03)
    plaque.material = _materiau(Color(0.25, 0.25, 0.28))
    add_child(plaque)
    var socle := CSGSphere3D.new()
    socle.radius = 0.05
    socle.position = Vector3(0.0, 0.0, 0.08)
    socle.material = _materiau(Color(0.5, 0.5, 0.55))
    add_child(socle)
    # Le levier pivote autour de son socle : vers le haut au départ, vers le bas une fois actionné.
    _levier = Node3D.new()
    _levier.position = Vector3(0.0, 0.0, 0.08)
    _levier.rotation_degrees.x = 50.0 if not _actif else 130.0
    add_child(_levier)
    var tige := CSGBox3D.new()
    tige.size = Vector3(0.04, 0.26, 0.04)
    tige.position = Vector3(0.0, 0.13, 0.0)
    tige.material = _materiau(Color(0.6, 0.6, 0.65))
    _levier.add_child(tige)
    var poignee := CSGSphere3D.new()
    poignee.radius = 0.07
    poignee.position = Vector3(0.0, 0.28, 0.0)
    poignee.material = _materiau(couleur_pour(identifiant))
    _levier.add_child(poignee)


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau


func texte_interaction() -> String:
    return "" if _actif else "Actionner le levier"


func interagir(joueur: Node) -> void:
    if _actif:
        return
    _actif = true
    var tween := create_tween()
    tween.tween_property(_levier, "rotation_degrees:x", 130.0, 0.35) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    var ouvertes := 0
    for porte in get_tree().get_nodes_in_group(&"portes"):
        if porte.has_method(&"ouvrir_par_interrupteur") and porte.call(&"ouvrir_par_interrupteur", identifiant):
            ouvertes += 1
    if joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", "Un mécanisme s'est enclenché" if ouvertes > 0 else "Rien ne se passe")
    # Première activation : le joueur gagne de l'XP (même si le mécanisme est actionné à distance, au carreau).
    var joueur_xp := get_tree().get_first_node_in_group(&"joueur")
    if joueur_xp != null and joueur_xp.has_method(&"gagner_xp_action"):
        joueur_xp.call(&"gagner_xp_action", &"xp_mecanisme")


# Un carreau d'arbalète qui touche le mécanisme l'actionne à distance, comme si on appuyait dessus.
func activer_a_distance(tireur: Node) -> void:
    interagir(tireur)
