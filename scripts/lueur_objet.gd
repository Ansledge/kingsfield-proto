extends Node3D

# Léger halo posé sur un objet ramassable, pour le repérer de loin.
# Il s'efface quand le joueur s'approche. Ajouté par chaque objet posé dans le monde.

## Distance (m) en dessous de laquelle le halo a totalement disparu.
const DISTANCE_PROCHE := 3.0
## Distance (m) à partir de laquelle le halo est à pleine force.
const DISTANCE_LOIN := 9.0
## Taille du halo (m) vu de près ; il grossit un peu avec la distance pour rester visible.
const TAILLE := 1.0
## Force maximale du halo (0 à 1).
const FORCE := 0.55

var _sprite: Sprite3D
var _temps := 0.0


static func ajouter(parent: Node3D, couleur := Color(1.0, 0.85, 0.45)) -> void:
    var lueur: Node3D = load("res://scripts/lueur_objet.gd").new()
    lueur.set_meta(&"couleur", couleur)
    parent.add_child(lueur)


func _ready() -> void:
    var couleur: Color = get_meta(&"couleur", Color(1.0, 0.85, 0.45))
    var degrade := Gradient.new()
    degrade.offsets = PackedFloat32Array([0.0, 1.0])
    degrade.colors = PackedColorArray([Color(couleur, 1.0), Color(couleur, 0.0)])
    var texture := GradientTexture2D.new()
    texture.gradient = degrade
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    texture.width = 128
    texture.height = 128
    _sprite = Sprite3D.new()
    _sprite.texture = texture
    _sprite.pixel_size = TAILLE / 128.0
    _sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    _sprite.shaded = false
    _sprite.double_sided = true
    _sprite.position.y = 0.25
    add_child(_sprite)
    visible = false


func _process(delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if camera == null:
        return
    _temps += delta
    var distance := global_position.distance_to(camera.global_position)
    var part := clampf(inverse_lerp(DISTANCE_PROCHE, DISTANCE_LOIN, distance), 0.0, 1.0)
    visible = part > 0.01
    if not visible:
        return
    var pulsation := 0.85 + 0.15 * sin(_temps * 2.5)
    _sprite.modulate.a = part * FORCE * pulsation
    _sprite.scale = Vector3.ONE * (1.0 + minf(distance, 40.0) * 0.06)
