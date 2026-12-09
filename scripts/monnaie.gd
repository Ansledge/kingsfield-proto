@tool
extends Area3D

# De l'argent posé dans le niveau (une pile de pièces d'or). On s'en approche et on appuie sur la touche
# d'interaction : le montant rejoint tout de suite la bourse du joueur, sans pause ni fenêtre
# (on ramasse vite et souvent). Peut aussi être mis dans un coffre ou dans la poche d'un ennemi.

## Montant en francs. Plus la somme est grosse, plus la pile de pièces est haute.
@export var montant := 20:
    set(valeur):
        montant = maxi(1, valeur)
        _construire_visuel()

## Sert aux coffres et aux corps : l'argent est juste montré (pas de pose au sol).
var decor := false
## Sert aux coffres et aux meubles : l'objet est sorti du contenant, il se ramasse sur place (pas de pose au sol, petite zone).
var sur_place := false

const COULEUR_OR := Color(0.95, 0.75, 0.2)

var _visuel: Node3D


func _ready() -> void:
    if not Engine.is_editor_hint() and not decor:
        add_to_group(&"interactif")
    var forme := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.16 if sur_place else 0.4
    forme.shape = sphere
    forme.position.y = 0.15
    add_child(forme)
    if not Engine.is_editor_hint() and not decor:
        if not sur_place:
            _poser_au_sol.call_deferred()
        load("res://scripts/lueur_objet.gd").ajouter(self)
    _construire_visuel()


# Une pile de pièces : une pièce par tranche de 20 francs (de 1 à 6 pièces).
func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    _visuel = Node3D.new()
    add_child(_visuel)
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = COULEUR_OR
    materiau.metallic = 0.8
    materiau.roughness = 0.35
    var nombre := clampi(int(ceil(montant / 20.0)), 1, 6)
    for i in nombre:
        var piece := CSGCylinder3D.new()
        piece.radius = 0.07
        piece.height = 0.018
        piece.position.y = 0.01 + i * 0.02
        piece.material = materiau
        _visuel.add_child(piece)


func est_instantane() -> bool:
    return true


func texte_interaction() -> String:
    return "Ramasser : %d F" % montant


func interagir(joueur: Node) -> void:
    confirmer_focus(joueur)


# --- Compatibilité avec les coffres et les corps, qui montrent l'objet avant de le donner. ---
func nom_focus() -> String:
    return "%d francs" % montant


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return 0.3


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.montant = montant
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"gagner_argent"):
        joueur.call(&"gagner_argent", montant)
    queue_free()


# L'argent est posé sur le sol, immobile : au lancement, il descend jusqu'au sol sous lui.
func _poser_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y
