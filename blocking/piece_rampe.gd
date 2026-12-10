@tool
extends "res://blocking/piece_base.gd"

# Rampe : une pente simple, qui monte vers -Z (le bas est côté Z positif). Se marche comme un sol incliné.
# La pente la plus raide qu'on peut marcher est celle de Godot par défaut (45 degrés), à confirmer en jeu.

enum Pente { DOUCE, MOYENNE, LIMITE, RAIDE, PERSONNALISE }

const ANGLES := [20.0, 30.0, 45.0, 60.0]

var _synchro := false

## Douce = 20 degrés, Moyenne = 30, Limite = 45 (la plus raide qu'on marche, à confirmer), Raide = 60 (on glisse).
## Si tu changes l'angle à la main, ce menu passe en Personnalisé. Vert = facile, jaune = limite, rouge = trop raide.
@export var pente := Pente.MOYENNE:
    set(valeur):
        pente = valeur
        if _pret:
            _appliquer_pente()
        _reconstruire()

## Angle de la pente, en degrés.
@export_range(5.0, 80.0, 1.0, "suffix:°") var angle := 30.0:
    set(valeur):
        angle = valeur
        if _pret and not _synchro and pente != Pente.PERSONNALISE \
                and not is_equal_approx(valeur, _angle_du_preset()):
            pente = Pente.PERSONNALISE
        _reconstruire()

## Largeur, dans le sens de l'axe rouge (X).
@export_range(0.5, 100.0, 0.5, "suffix:m") var largeur := 2.0:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Hauteur gagnée entre le bas et le haut de la rampe. La longueur se déduit de la hauteur et de l'angle.
@export_range(0.25, 100.0, 0.25, "suffix:m") var hauteur := 2.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()


func _ready() -> void:
    _appliquer_pente()
    super()


func _angle_du_preset() -> float:
    if pente == Pente.PERSONNALISE:
        return -1.0
    return ANGLES[pente]


func _appliquer_pente() -> void:
    var a := _angle_du_preset()
    if a > 0.0:
        _synchro = true
        angle = a
        _synchro = false


# Longueur de la rampe vue du dessus (dans le sens de Z).
func longueur_rampe() -> float:
    return hauteur / tan(deg_to_rad(angle))


func _empreinte() -> Vector2:
    return Vector2(largeur, longueur_rampe())


func _construire() -> void:
    var longueur := longueur_rampe()
    var materiau := MAT_FACILE
    if angle > 45.5:
        materiau = MAT_ROUGE
    elif angle > 30.5:
        materiau = MAT_LIMITE
    var prisme := CSGPolygon3D.new()
    prisme.name = "Rampe"
    prisme.use_collision = true
    # Triangle rectangle vu de côté (x = avancée, y = hauteur), dans le sens des aiguilles d'une montre.
    prisme.polygon = PackedVector2Array([Vector2(0.0, 0.0), Vector2(longueur, hauteur), Vector2(longueur, 0.0)])
    prisme.mode = CSGPolygon3D.MODE_DEPTH
    prisme.depth = largeur
    # Quart de tour : l'avancée du triangle devient l'axe -Z (le haut est côté Z négatif), l'épaisseur s'étire sur X.
    prisme.rotation_degrees = Vector3(0.0, 90.0, 0.0)
    prisme.position = Vector3(largeur * 0.5, 0.0, longueur * 0.5)
    prisme.material = materiau
    _formes.add_child(prisme)
