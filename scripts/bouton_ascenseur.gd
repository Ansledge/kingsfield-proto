@tool
extends StaticBody3D

# Une borne avec un bouton pour un ascenseur. Le bouton est sur la face +Z (bleue dans l'éditeur).
# Rôle : appel à l'étage bas, appel à l'étage haut, ou bouton à bord (à placer comme enfant
# de l'ascenseur, pour qu'il se déplace avec lui). Couleur : vert = disponible, rouge = bloqué,
# orange = en mouvement, gris = l'ascenseur est déjà là.

enum Role { APPEL_BAS, APPEL_HAUT, A_BORD }

@export var role: Role = Role.APPEL_BAS
# Chemin vers l'ascenseur. Vide = le parent (pour le bouton à bord).
@export var ascenseur: NodePath

var _materiau_bouton := StandardMaterial3D.new()


func _ready() -> void:
    var forme := CollisionShape3D.new()
    var boite := BoxShape3D.new()
    boite.size = Vector3(0.3, 1.2, 0.3)
    forme.shape = boite
    forme.position = Vector3(0.0, 0.6, 0.0)
    add_child(forme)
    var poteau := CSGBox3D.new()
    poteau.size = Vector3(0.2, 1.1, 0.2)
    poteau.position = Vector3(0.0, 0.55, 0.0)
    poteau.material = _materiau(Color(0.3, 0.3, 0.34))
    add_child(poteau)
    var plaque := CSGBox3D.new()
    plaque.size = Vector3(0.34, 0.34, 0.05)
    plaque.position = Vector3(0.0, 0.85, 0.12)
    plaque.material = _materiau(Color(0.2, 0.2, 0.22))
    add_child(plaque)
    var bouton := CSGBox3D.new()
    bouton.size = Vector3(0.14, 0.14, 0.05)
    bouton.position = Vector3(0.0, 0.85, 0.16)
    bouton.material = _materiau_bouton
    add_child(bouton)
    _materiau_bouton.albedo_color = Color(0.3, 0.8, 0.35)


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau


func _trouver() -> Node:
    if not ascenseur.is_empty():
        return get_node_or_null(ascenseur)
    return get_parent()


func _process(_delta: float) -> void:
    if Engine.is_editor_hint():
        return
    var lift := _trouver()
    if lift == null or not lift.has_method(&"etat_bouton"):
        return
    match int(lift.call(&"etat_bouton", int(role))):
        0:
            _materiau_bouton.albedo_color = Color(0.3, 0.8, 0.35)
        1:
            _materiau_bouton.albedo_color = Color(0.85, 0.2, 0.2)
        2:
            _materiau_bouton.albedo_color = Color(0.95, 0.6, 0.15)
        _:
            _materiau_bouton.albedo_color = Color(0.45, 0.45, 0.45)


func texte_interaction() -> String:
    if Engine.is_editor_hint():
        return ""
    var lift := _trouver()
    if lift == null or not lift.has_method(&"texte_bouton"):
        return ""
    return str(lift.call(&"texte_bouton", int(role)))


func interagir(joueur: Node) -> void:
    var lift := _trouver()
    if lift != null and lift.has_method(&"actionner"):
        lift.call(&"actionner", int(role), joueur)


# Un carreau d'arbalète qui touche le mécanisme l'actionne à distance, comme si on appuyait dessus.
func activer_a_distance(tireur: Node) -> void:
    interagir(tireur)
