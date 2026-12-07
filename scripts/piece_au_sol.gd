@tool
extends Area3D

# Une pièce d'équipement posée dans le niveau. On la regarde de près et on appuie sur la touche
# d'interaction : elle entre dans le sac du joueur (elle n'est pas équipée toute seule : on l'équipe
# depuis la page Équipement du journal). Peut aussi être mise dans un coffre ou sur un ennemi.

## La pièce posée ici.
@export var piece: PieceEquipement:
    set(valeur):
        piece = valeur
        _construire_visuel()

## Sert aux coffres et aux corps : la pièce est juste montrée (pas de pose au sol).
var decor := false

const COULEURS := [
    Color(0.75, 0.78, 0.82), Color(0.75, 0.78, 0.82), Color(0.55, 0.5, 0.45),
    Color(0.6, 0.62, 0.7), Color(0.85, 0.7, 0.25), Color(0.5, 0.4, 1.0),
]

var _visuel: Node3D


func _ready() -> void:
    if not Engine.is_editor_hint() and not decor:
        add_to_group(&"interactif")
    var forme := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.5
    forme.shape = sphere
    forme.position.y = 0.15
    add_child(forme)
    if not Engine.is_editor_hint() and not decor:
        _poser_au_sol.call_deferred()
        load("res://scripts/lueur_objet.gd").ajouter(self)
    _construire_visuel()


func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    _visuel = Node3D.new()
    add_child(_visuel)
    var emplacement := 3 if piece == null else int(piece.emplacement)
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = COULEURS[emplacement]
    # Un petit coffret coloré selon l'emplacement (en attendant de vrais modèles).
    var boite := CSGBox3D.new()
    boite.size = Vector3(0.3, 0.16, 0.22)
    boite.position.y = 0.08
    boite.material = materiau
    _visuel.add_child(boite)
    if Engine.is_editor_hint():
        var etiquette := Label3D.new()
        etiquette.text = "Pièce : %s" % ("aucune" if piece == null else piece.nom)
        etiquette.pixel_size = 0.004
        etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        etiquette.position = Vector3(0.0, 0.6, 0.0)
        _visuel.add_child(etiquette)


func texte_interaction() -> String:
    return "Ramasser : %s" % ("pièce" if piece == null else piece.nom)


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : la pièce est montrée au centre de l'écran (jeu en pause) avant d'être prise. ---
func nom_focus() -> String:
    return "Pièce" if piece == null else piece.nom


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return 0.4


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.piece = piece
    return copie


func confirmer_focus(joueur: Node) -> void:
    if piece != null and joueur.has_method(&"ramasser_piece") and joueur.call(&"ramasser_piece", piece):
        queue_free()


# La pièce est posée sur le sol, immobile : au lancement, elle descend jusqu'au sol sous elle.
func _poser_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y
