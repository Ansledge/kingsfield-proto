@tool
extends Area3D

# Une clé posée dans le niveau. On la vise et on appuie sur la touche d'interaction pour la
# ramasser. Elle ouvre les portes « clé » de même identifiant (et elle est utilisée à ce moment-là).

@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _construire_visuel()

var _visuel: Node3D


func _ready() -> void:
    if not Engine.is_editor_hint() and not decor:
        add_to_group(&"interactif")
    var forme := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.4
    forme.shape = sphere
    forme.position.y = 0.15
    add_child(forme)
    if not Engine.is_editor_hint() and not decor:
        _poser_au_sol.call_deferred()
        load("res://scripts/lueur_objet.gd").ajouter(self)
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
    return Color(0.95, 0.8, 0.2)


# Une clé : un anneau coloré, une tige dorée et deux dents. Visible aussi dans l'éditeur.
func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    _visuel = Node3D.new()
    add_child(_visuel)
    # La clé est couchée à plat sur le sol.
    _visuel.rotation_degrees.x = 90.0
    _visuel.position.y = 0.035
    var or_ := _materiau(Color(0.9, 0.75, 0.2))
    var anneau := CSGTorus3D.new()
    anneau.inner_radius = 0.06
    anneau.outer_radius = 0.12
    anneau.rotation_degrees.x = 90.0
    anneau.position = Vector3(0.0, 0.16, 0.0)
    anneau.material = _materiau(couleur_pour(identifiant))
    _visuel.add_child(anneau)
    var tige := CSGBox3D.new()
    tige.size = Vector3(0.05, 0.3, 0.05)
    tige.position = Vector3(0.0, -0.06, 0.0)
    tige.material = or_
    _visuel.add_child(tige)
    for i in 2:
        var dent := CSGBox3D.new()
        dent.size = Vector3(0.1, 0.045, 0.05)
        dent.position = Vector3(0.07, -0.14 - i * 0.07, 0.0)
        dent.material = or_
        _visuel.add_child(dent)


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau



func texte_interaction() -> String:
    return "Ramasser : clé %s" % identifiant


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    return "Clé %s" % identifiant


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return 0.4


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.identifiant = identifiant
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"ramasser_cle") and joueur.call(&"ramasser_cle", identifiant):
        queue_free()
    elif joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", "Tu as déjà cette clé")


## Sert aux coffres : l'objet est juste montré dans le coffre (pas de pose au sol).
var decor := false


# L'objet est posé sur le sol, immobile : au lancement, il descend jusqu'au sol sous lui.
func _poser_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y
