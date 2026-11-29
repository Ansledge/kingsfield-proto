extends StaticBody3D

# Mannequin d'entraînement : il ne bouge pas, il réagit quand on le frappe,
# perd des points de vie, tombe à zéro, puis réapparaît (si le délai est supérieur à 0).

@export_group("Vie")
@export_range(1, 500, 1) var points_de_vie_max := 30
# 0 = le mannequin reste au sol une fois tombé.
@export_range(0.0, 10.0, 0.5) var delai_reapparition := 2.0

@export_group("Réaction")
@export var couleur_repos := Color(0.55, 0.5, 0.45)
@export var couleur_touche := Color(0.9, 0.15, 0.1)
@export_range(0.0, 1.0, 0.05) var recul := 0.3

@onready var visuel: CSGCylinder3D = $Visuel
@onready var forme: CollisionShape3D = $Forme

var points_de_vie := 0

var _materiau := StandardMaterial3D.new()
var _position_repos := Vector3.ZERO
var _tween: Tween
var _etiquette := Label3D.new()
var _mort := false
var _debut_combat_ms := -1
var _coups_recus := 0


func _ready() -> void:
    _position_repos = position
    visuel.material = _materiau
    # La tête (point faible des tirs) : un disque clair en haut du corps.
    var materiau_tete := StandardMaterial3D.new()
    materiau_tete.albedo_color = Color(0.85, 0.7, 0.55)
    var tete := CSGCylinder3D.new()
    tete.radius = 0.47
    tete.height = 0.35
    tete.position = Vector3(0.0, 0.725, 0.0)
    tete.material = materiau_tete
    add_child(tete)

    _etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    _etiquette.pixel_size = 0.006
    _etiquette.position = Vector3(0.0, 1.3, 0.0)
    add_child(_etiquette)

    _reinitialiser()


func _reinitialiser() -> void:
    _mort = false
    basis = Basis.IDENTITY
    position = _position_repos
    forme.set_deferred("disabled", false)
    points_de_vie = points_de_vie_max
    _debut_combat_ms = -1
    _coups_recus = 0
    _materiau.albedo_color = couleur_repos
    _etiquette.visible = true
    _mettre_a_jour_etiquette()


func _mettre_a_jour_etiquette() -> void:
    _etiquette.text = "PV %d / %d" % [points_de_vie, points_de_vie_max]


func prendre_coup(direction: Vector3, degats: int = 1) -> void:
    if _mort:
        return

    # Chronomètre : il démarre au premier coup reçu et s'arrête à la mort (affiché dans le log).
    if _debut_combat_ms < 0:
        _debut_combat_ms = Time.get_ticks_msec()
    _coups_recus += 1
    print("[%s] coup : -%d PV (reste %d)" % [name, degats, maxi(points_de_vie - degats, 0)])

    points_de_vie = maxi(points_de_vie - degats, 0)
    _mettre_a_jour_etiquette()

    if _tween:
        _tween.kill()

    if points_de_vie == 0:
        var duree := (Time.get_ticks_msec() - _debut_combat_ms) / 1000.0
        print("[%s] tué en %.2f s (%d coups)" % [name, duree, _coups_recus])
        _mourir(direction)
        return

    position = _position_repos
    _materiau.albedo_color = couleur_touche
    _tween = create_tween()
    _tween.tween_property(self, "position", _position_repos + direction * recul, 0.06)
    _tween.tween_property(self, "position", _position_repos, 0.25)
    _tween.parallel().tween_property(_materiau, "albedo_color", couleur_repos, 0.25)


func _mourir(direction: Vector3) -> void:
    _mort = true
    forme.set_deferred("disabled", true)
    _materiau.albedo_color = couleur_touche
    _etiquette.visible = false

    # Il tombe en arrière, dans le sens du coup.
    var axe := Vector3.UP.cross(direction).normalized()
    if axe.length() < 0.001:
        axe = Vector3.RIGHT

    _tween = create_tween()
    _tween.tween_method(_tomber.bind(axe), 0.0, 1.0, 0.4)
    if delai_reapparition > 0.0:
        _tween.tween_interval(delai_reapparition)
        _tween.tween_callback(_reinitialiser)


func _tomber(avancement: float, axe: Vector3) -> void:
    basis = Basis(axe, avancement * PI / 2.0)
    position = _position_repos + Vector3(0.0, -0.45 * avancement, 0.0)
