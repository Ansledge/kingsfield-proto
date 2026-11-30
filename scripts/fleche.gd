extends Node3D

# Une flèche en vol. Elle avance, tombe un peu (gravité), et touche ce qui est sur son chemin.
# Contre un ennemi ou un mannequin : elle fait des dégâts et disparaît.
# Contre un mur ou le sol : elle se plante, puis disparaît au bout de quelques secondes.

const DUREE_PLANTEE := 8.0
const DUREE_MAX_VOL := 6.0

var gravite := 9.0
# Point faible : zone de tête (mètres, en haut d'un corps de 1,8 m) et multiplicateurs de dégâts.
var zone_tete := 0.0
var multiplicateur_tete := 1.0
var multiplicateur_discretion := 1.0
# Bruit fait quand la flèche se plante dans une surface.
var rayon_bruit_impact := 0.0
# Flèche tirée par un ennemi : elle ne blesse pas les autres ennemis (elle se plante dedans).
var ignore_ennemis := false

var _vitesse := Vector3.ZERO
var _degats := 0
var _tireur: CollisionObject3D
var _plantee := false
var _temps := 0.0


func _ready() -> void:
    # L'origine de la flèche est sa pointe, le reste du corps est derrière.
    _ajouter_morceau(Vector3(0.018, 0.018, 0.7), Vector3(0.0, 0.0, 0.35), Color(0.55, 0.38, 0.2))
    _ajouter_morceau(Vector3(0.035, 0.035, 0.08), Vector3(0.0, 0.0, 0.02), Color(0.7, 0.7, 0.75))
    _ajouter_morceau(Vector3(0.05, 0.012, 0.12), Vector3(0.0, 0.0, 0.66), Color(0.8, 0.15, 0.15))


func _ajouter_morceau(taille: Vector3, position_morceau: Vector3, couleur: Color) -> void:
    var morceau := CSGBox3D.new()
    morceau.size = taille
    morceau.position = position_morceau
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    morceau.material = materiau
    add_child(morceau)


func lancer(direction: Vector3, vitesse: float, degats: int, tireur: CollisionObject3D) -> void:
    _vitesse = direction.normalized() * vitesse
    _degats = degats
    _tireur = tireur
    _orienter()


func _orienter() -> void:
    if _vitesse.length() > 0.1 and absf(_vitesse.normalized().dot(Vector3.UP)) < 0.99:
        look_at(global_position + _vitesse, Vector3.UP)


func _physics_process(delta: float) -> void:
    _temps += delta
    if _plantee:
        if _temps >= DUREE_PLANTEE:
            queue_free()
        return
    if _temps >= DUREE_MAX_VOL:
        queue_free()
        return

    var depart := global_position
    _vitesse.y -= gravite * delta
    var arrivee := depart + _vitesse * delta
    var requete := PhysicsRayQueryParameters3D.create(depart, arrivee)
    if _tireur != null:
        requete.exclude = [_tireur.get_rid()]
    var impact := get_world_3d().direct_space_state.intersect_ray(requete)
    if impact.is_empty():
        global_position = arrivee
        _orienter()
        return

    global_position = impact["position"]
    var corps: Object = impact["collider"]
    if corps != null and corps.has_method(&"prendre_coup") and not (ignore_ennemis and corps is Node and (corps as Node).is_in_group(&"ennemi")):
        var direction := _vitesse
        direction.y = 0.0
        var degats := float(_degats)
        var message := ""
        # Tir à la tête : le corps fait 1,8 m, son origine est au centre.
        if zone_tete > 0.0 and corps is Node3D \
                and impact["position"].y - (corps as Node3D).global_position.y >= 0.9 - zone_tete:
            degats *= multiplicateur_tete
            message = "Tir à la tête !"
        # Ennemi qui n'a pas repéré le joueur : bonus de discrétion.
        if corps.has_method(&"peut_etre_neutralise") and corps.call(&"peut_etre_neutralise"):
            degats *= multiplicateur_discretion
            message = "Tir discret !" if message == "" else message + " Discret !"
        if message != "" and _tireur != null and _tireur.has_method(&"annoncer"):
            _tireur.call(&"annoncer", message)
        corps.call(&"prendre_coup", direction.normalized(), roundi(degats))
        queue_free()
    else:
        # Un mécanisme (levier, bouton d'ascenseur) touché par un carreau du joueur s'actionne à distance.
        if corps != null and not ignore_ennemis and _tireur != null and corps.has_method(&"activer_a_distance"):
            corps.call(&"activer_a_distance", _tireur)
        _plantee = true
        _temps = 0.0
        if rayon_bruit_impact > 0.0 and _tireur != null and _tireur.has_method(&"bruit_en"):
            _tireur.call(&"bruit_en", impact["position"], rayon_bruit_impact, "impact de flèche")
