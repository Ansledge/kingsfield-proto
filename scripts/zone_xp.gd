@tool
extends Area3D

# Une zone d'obstacle : un passage difficile (escalade, grappin, saut) qui mène quelque part.
# Quand le joueur y entre, il gagne de l'XP, une seule fois. Posez-la là où le joueur arrive
# après avoir franchi l'obstacle (en haut de l'escalade, sur la plateforme atteinte au grappin...).

## XP gagnée quand le joueur atteint cette zone (une seule fois).
@export_range(1, 500, 1) var xp := 40
## Taille de la zone (mètres). Elle est visible dans l'éditeur seulement.
@export var taille := Vector3(2.0, 2.0, 2.0):
    set(valeur):
        taille = valeur
        _mettre_a_jour_forme()

var _forme: CollisionShape3D
var _boite: CSGBox3D
var _donnee := false


func _ready() -> void:
    _forme = CollisionShape3D.new()
    _forme.shape = BoxShape3D.new()
    add_child(_forme)
    if Engine.is_editor_hint():
        _boite = CSGBox3D.new()
        var materiau := StandardMaterial3D.new()
        materiau.albedo_color = Color(1.0, 0.85, 0.3, 0.25)
        materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _boite.material = materiau
        add_child(_boite)
    else:
        body_entered.connect(_sur_entree)
    _mettre_a_jour_forme()


func _mettre_a_jour_forme() -> void:
    if _forme == null:
        return
    (_forme.shape as BoxShape3D).size = taille
    if _boite != null:
        _boite.size = taille


func _sur_entree(corps: Node3D) -> void:
    if _donnee or not corps.is_in_group(&"joueur"):
        return
    _donnee = true
    if corps.has_method(&"gagner_xp"):
        corps.call(&"gagner_xp", xp)
