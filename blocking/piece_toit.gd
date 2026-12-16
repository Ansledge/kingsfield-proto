@tool
extends "res://blocking/piece_base.gd"


func _init() -> void:
    decoupable = true   # ce qui dépasse dans une maison creusée est coupé

# Toit en pente à deux pans : un prisme triangulaire. Il se pose sur le haut d'un mur ou d'un bâtiment.
# La pente la plus raide qu'on peut marcher est celle de Godot par défaut (45 degrés), à confirmer en jeu.

enum Pente { DOUCE, MOYENNE, LIMITE, RAIDE, PERSONNALISE }

const ANGLES := [20.0, 30.0, 45.0, 60.0]

var _synchro := false

## Douce = 20 degrés, Moyenne = 30, Limite = 45 (la plus raide qu'on marche, à confirmer), Raide = 60 (on glisse).
## Personnalisé : l'angle reste libre. Si tu changes l'angle à la main, ce menu passe en Personnalisé.
## Couleur : vert = marchable facile, jaune = limite, rouge = trop raide.
@export var pente := Pente.MOYENNE:
    set(valeur):
        pente = valeur
        if _pret:
            _appliquer_pente()
        _reconstruire()

## Angle des pans, en degrés.
@export_range(5.0, 80.0, 1.0, "suffix:°") var angle := 30.0:
    set(valeur):
        angle = valeur
        if _pret and not _synchro and pente != Pente.PERSONNALISE \
                and not is_equal_approx(valeur, _angle_du_preset()):
            pente = Pente.PERSONNALISE
        _reconstruire()

## Largeur du toit d'un bord à l'autre, dans le sens de l'axe rouge (X).
@export_range(1.0, 100.0, 0.5, "suffix:m") var largeur := 6.0:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Longueur du faîte (la crête), dans le sens de l'axe bleu (Z).
@export_range(1.0, 100.0, 0.5, "suffix:m") var longueur := 8.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Hauteur du toit au faîte (calculée avec la largeur et l'angle, en lecture seule).
@export_custom(PROPERTY_HINT_NONE, "suffix:m", PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY) var hauteur_au_faite := 0.0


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


# Poignées sur les faces (lues par l'outil) : largeur (X), hauteur au faîte, longueur (Z).
# Largeur et longueur gardent l'angle. La poignée du dessus change l'angle (le menu passe alors en Personnalisé,
# sauf si on retombe pile sur une pente du menu).
var _y_recu := -1.0
var _t_recu := 0


func _hauteur_exacte() -> float:
    return largeur * 0.5 * tan(deg_to_rad(angle))


func taille_poignees() -> Vector3:
    return Vector3(largeur, _hauteur_exacte(), longueur)


func fixer_taille_poignees(t: Vector3) -> void:
    var maintenant := Time.get_ticks_msec()
    var hauteur_changee := false
    if _y_recu >= 0.0 and maintenant - _t_recu < 3000:
        hauteur_changee = absf(t.y - _y_recu) > 0.001   # même geste : seule la valeur qui bouge compte
    else:
        hauteur_changee = absf(t.y - _hauteur_exacte()) > 0.005
    _y_recu = t.y
    _t_recu = maintenant
    largeur = maxf(t.x, 1.0)
    longueur = maxf(t.z, 1.0)
    if hauteur_changee:
        var nouvel_angle := rad_to_deg(atan(2.0 * maxf(t.y, 0.1) / largeur))
        for preset in ANGLES:
            if absf(nouvel_angle - preset) < 0.2:
                nouvel_angle = preset
        angle = clampf(nouvel_angle, 5.0, 80.0)


func _empreinte() -> Vector2:
    return Vector2(largeur, longueur)


func _construire() -> void:
    var hauteur := largeur * 0.5 * tan(deg_to_rad(angle))
    hauteur_au_faite = snappedf(hauteur, 0.01)
    if Engine.is_editor_hint():
        notify_property_list_changed()
    var materiau := MAT_FACILE
    if angle > 45.5:
        materiau = MAT_ROUGE
    elif angle > 30.5:
        materiau = MAT_LIMITE
    var prisme := CSGPolygon3D.new()
    prisme.name = "Toit"
    prisme.use_collision = true
    prisme.polygon = PackedVector2Array([Vector2(-largeur * 0.5, 0.0), Vector2(0.0, hauteur), Vector2(largeur * 0.5, 0.0)])
    prisme.mode = CSGPolygon3D.MODE_DEPTH
    prisme.depth = longueur
    # Le prisme s'étire vers l'arrière (axe Z négatif) : on le recule de la moitié pour centrer la pièce.
    prisme.position = Vector3(0.0, 0.0, longueur * 0.5)
    prisme.material = materiau
    _formes.add_child(prisme)
