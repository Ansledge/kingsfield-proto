@tool
class_name CourantAscendant
extends Area3D

# Un courant ascendant : tant que le joueur plane dans cette zone (planeur ouvert), il monte au lieu de descendre.
# Posez le nœud au sol, là où l'air doit monter : la zone s'étend vers le haut à partir de lui.
# Dans l'éditeur, la zone est visible en bleu clair. En jeu, une fumée légère qui monte la montre au joueur.

## Vitesse (m/s) à laquelle le joueur monte dans le courant quand il plane. Elle doit dépasser sa vitesse de descente de planeur pour qu'il monte vraiment.
@export_range(0.5, 15.0, 0.1) var vitesse := 3.0
## Taille de la zone (mètres) : largeur, hauteur, profondeur. Le nœud est au centre du bas de la zone.
@export var taille := Vector3(3.0, 10.0, 3.0):
    set(valeur):
        taille = valeur
        _mettre_a_jour_forme()

var _forme: CollisionShape3D
var _boite: CSGBox3D
var _fumee: CPUParticles3D


func _ready() -> void:
    _forme = CollisionShape3D.new()
    _forme.shape = BoxShape3D.new()
    add_child(_forme)
    if Engine.is_editor_hint():
        _boite = CSGBox3D.new()
        var materiau := StandardMaterial3D.new()
        materiau.albedo_color = Color(0.6, 0.85, 1.0, 0.25)
        materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _boite.material = materiau
        add_child(_boite)
    else:
        _creer_fumee()
    _mettre_a_jour_forme()


func _mettre_a_jour_forme() -> void:
    if _forme == null:
        return
    (_forme.shape as BoxShape3D).size = taille
    _forme.position = Vector3(0.0, taille.y * 0.5, 0.0)
    if _boite != null:
        _boite.size = taille
        _boite.position = _forme.position
    if _fumee != null:
        _regler_fumee()


# Petits nuages clairs qui montent dans la zone, pour que le joueur voie où il peut prendre de la hauteur.
func _creer_fumee() -> void:
    _fumee = CPUParticles3D.new()
    var maillage := QuadMesh.new()
    maillage.size = Vector2(0.35, 0.35)
    var materiau := StandardMaterial3D.new()
    materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    materiau.vertex_color_use_as_albedo = true
    materiau.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    maillage.material = materiau
    _fumee.mesh = maillage
    var degrade := Gradient.new()
    degrade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
    degrade.colors = PackedColorArray([
        Color(0.85, 0.95, 1.0, 0.0),
        Color(0.85, 0.95, 1.0, 0.35),
        Color(0.85, 0.95, 1.0, 0.25),
        Color(0.85, 0.95, 1.0, 0.0),
    ])
    _fumee.color_ramp = degrade
    _fumee.local_coords = false
    _fumee.direction = Vector3.UP
    _fumee.spread = 8.0
    _fumee.gravity = Vector3.ZERO
    _fumee.scale_amount_min = 0.8
    _fumee.scale_amount_max = 1.6
    _fumee.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    add_child(_fumee)


func _regler_fumee() -> void:
    var duree := taille.y / maxf(vitesse, 0.1)
    _fumee.amount = clampi(int(taille.x * taille.z * 4.0), 8, 120)
    _fumee.lifetime = duree
    _fumee.preprocess = duree
    _fumee.initial_velocity_min = vitesse * 0.9
    _fumee.initial_velocity_max = vitesse * 1.1
    _fumee.emission_box_extents = Vector3(taille.x * 0.5, 0.05, taille.z * 0.5)


# Tant que le joueur est dans la zone, on le lui dit à chaque image. C'est lui qui décide s'il monte (planeur ouvert).
func _physics_process(_delta: float) -> void:
    if Engine.is_editor_hint():
        return
    for corps in get_overlapping_bodies():
        if corps.is_in_group(&"joueur") and corps.has_method(&"dans_courant_ascendant"):
            corps.call(&"dans_courant_ascendant", vitesse)
