@tool
extends Area3D

# Un paquet de carreaux posé dans le niveau. On le vise et on appuie sur la touche d'interaction :
# le carquois du joueur gagne des places et se remplit d'autant.

## Nombre de places ajoutées au carquois (et de carreaux donnés tout de suite).
@export_range(1, 10, 1) var places_carquois := 1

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


# Trois carreaux liés ensemble.
func _construire_visuel() -> void:
    _visuel = Node3D.new()
    add_child(_visuel)
    _visuel.position.y = 0.045
    var bois := StandardMaterial3D.new()
    bois.albedo_color = Color(0.5, 0.35, 0.18)
    var acier := StandardMaterial3D.new()
    acier.albedo_color = Color(0.75, 0.78, 0.82)
    var lien := StandardMaterial3D.new()
    lien.albedo_color = Color(0.85, 0.6, 0.3)
    for decalage in [Vector3(-0.05, 0.0, 0.0), Vector3(0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.07)]:
        var tige := CSGBox3D.new()
        tige.size = Vector3(0.03, 0.03, 0.4)
        tige.position = decalage
        tige.material = bois
        _visuel.add_child(tige)
        var pointe := CSGBox3D.new()
        pointe.size = Vector3(0.05, 0.05, 0.08)
        pointe.position = decalage + Vector3(0.0, 0.0, -0.24)
        pointe.material = acier
        _visuel.add_child(pointe)
    var corde := CSGBox3D.new()
    corde.size = Vector3(0.2, 0.12, 0.04)
    corde.position = Vector3(0.0, 0.02, 0.0)
    corde.material = lien
    _visuel.add_child(corde)
    if Engine.is_editor_hint():
        var etiquette := Label3D.new()
        etiquette.text = "Carreaux : +%d" % places_carquois
        etiquette.pixel_size = 0.004
        etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        etiquette.position = Vector3(0.0, 0.5, 0.0)
        _visuel.add_child(etiquette)



func texte_interaction() -> String:
    return "Ramasser : carreaux"


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    return "Carreaux (carquois +%d)" % places_carquois


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return 0.42


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"agrandir_carquois") and joueur.call(&"agrandir_carquois", places_carquois):
        queue_free()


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
