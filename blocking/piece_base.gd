@tool
extends Node3D

# Base commune des pièces de blocking à plusieurs formes (arche, toit, escalier...).
# L'origine de la pièce est au CENTRE DE SA BASE. Les formes visibles sont construites par le script
# (dans un nœud "Formes" non enregistré dans la scène) : elles comptent pour la carte de marche des gardes.
# Chaque pièce remplace _construire() et _empreinte().

const PAS_GRILLE := 0.5
const MAT_DALLE := preload("res://blocking/mat_dalle.tres")
const MAT_MUR := preload("res://blocking/mat_mur.tres")
const MAT_FACILE := preload("res://blocking/mat_facile.tres")
const MAT_LIMITE := preload("res://blocking/mat_limite.tres")
const MAT_ROUGE := preload("res://blocking/mat_rouge.tres")
const Creusage := preload("res://blocking/creusage.gd")

## Vrai : la pièce garde sa rotation sur X et Z (sinon l'aimantation la remet à plat).
var rotation_tous_axes := false

## Vrai : les trous des passages et des maisons coupent aussi les formes de cette pièce (toit, maison, corniche).
var decoupable := false

## Pas d'aimantation choisi dans la palette (Libre, 0,1, 0,5 ou 1 m). Le plugin le range dans Engine.
## Mis à false par la palette pour le fantôme, qui se cale lui-même.
var aimanter := true:
    set(valeur):
        aimanter = valeur
        if _dans_une_piece():
            _noter_place()
        else:
            _position_connue = position   # posée ou étirée par l'outil : c'est sa place, on ne la recale pas

var _formes: Node3D
var _pret := false
var _occupe := false


func _ready() -> void:
    _pret = true
    _noter_place()
    if has_method("racine_csg") or decoupable:
        add_to_group("blocking_creusable")   # bloc plein qui peut être percé par un passage
    _maj_groupe_percage()
    _reconstruire()
    if Engine.is_editor_hint():
        set_notify_transform(true)


var _lot := false
var _lot_demande := false


# Poignées : change plusieurs tailles d'un coup, avec une seule reconstruction à la fin (au lieu d'une par taille).
func fixer_taille_poignees_en_lot(t: Vector3) -> void:
    _lot = true
    _lot_demande = false
    call("fixer_taille_poignees", t)
    _lot = false
    if _lot_demande:
        _reconstruire()


func _reconstruire() -> void:
    if not _pret or _occupe:
        return
    if _lot:
        _lot_demande = true
        return
    _occupe = true
    var ancien := get_node_or_null("Formes")
    if ancien != null:
        remove_child(ancien)
        ancien.queue_free()
    _formes = Node3D.new()
    _formes.name = "Formes"
    add_child(_formes)
    _construire()
    _occupe = false
    if Engine.is_editor_hint():
        update_gizmos()
    Creusage.demander(get_tree())


# À remplacer dans chaque pièce : construit les formes dans _formes.
func _construire() -> void:
    pass


# À remplacer dans chaque pièce : taille vue du dessus (X, Z), pour la grille.
func _empreinte() -> Vector2:
    return Vector2(1.0, 1.0)


func _boite(parent: Node, nom: String, centre: Vector3, taille: Vector3, materiau: Material) -> CSGBox3D:
    var boite := CSGBox3D.new()
    boite.name = nom
    boite.use_collision = true
    boite.size = taille
    boite.position = centre
    boite.material = materiau
    parent.add_child(boite)
    return boite


func _notification(quoi: int) -> void:
    if quoi == NOTIFICATION_TRANSFORM_CHANGED and _pret:
        Creusage.demander(get_tree())
    if quoi == NOTIFICATION_TRANSFORM_CHANGED and aimanter and _pret and not _occupe \
            and Engine.is_editor_hint():
        if not _a_bouge():
            _place_reference = position
            return
        if _dans_une_piece():
            _aimanter_enfant()
        else:
            _aimanter()
        _memoriser_place()


# L'aimantation ne doit agir que si la pièce a VRAIMENT été déplacée. Godot prévient d'un « mouvement » de toutes les
# pièces quand on change d'onglet de scène ou qu'on la rouvre : sans ce contrôle, toute la ville se recalait sur la grille.
# Les places déjà occupées sont gardées : un Ctrl+Z y ramène la pièce exactement, même hors de la grille.
var _position_connue := Vector3(INF, INF, INF)
var _places: Array = []


func _memoriser_place() -> void:
    _position_connue = position
    _rotation_connue = rotation_degrees
    for place in _places:
        if position.is_equal_approx(place[0]) and rotation_degrees.is_equal_approx(place[1]):
            return
    _places.append([position, rotation_degrees])
    if _places.size() > 64:
        _places.pop_front()


func _a_bouge() -> bool:
    if _position_connue.x == INF:
        _memoriser_place()   # première nouvelle de cette pièce (ouverture, script rechargé) : on note sa place, sans y toucher
        return false
    if position.is_equal_approx(_position_connue) and rotation_degrees.is_equal_approx(_rotation_connue):
        return false
    for place in _places:
        if position.is_equal_approx(place[0]) and rotation_degrees.is_equal_approx(place[1]):
            _memoriser_place()
            return false
    return true


func _dans_une_piece() -> bool:
    var parent := get_parent()
    return parent != null and parent.has_method("_aimanter")


# Place de référence d'une pièce posée DANS une autre (porte, fenêtre, escalier d'une maison).
var _place_reference := Vector3.ZERO
var _pas_connu := -1.0
var _taille_connue := Vector3.ZERO


func _taille_actuelle() -> Vector3:
    return call("taille_poignees") if has_method("taille_poignees") else Vector3.ZERO


func _noter_place() -> void:
    _place_reference = position
    _memoriser_place()
    if _pret:
        _taille_connue = _taille_actuelle()


# Aimantation d'une pièce posée dans une autre. Sa place est calculée sur la surface du mur, qui n'est pas sur la grille :
# on ne la cale donc pas sur la grille, on la fait avancer par pas entiers depuis sa place de référence.
# Un axe sur lequel on ne la bouge pas ne change jamais : elle reste collée dans l'épaisseur du mur.
# Si seule la maison bouge, la position dans la maison ne change pas : rien à faire.
func _aimanter_enfant() -> void:
    var tourne := not rotation_degrees.is_equal_approx(_rotation_connue)
    var pas := float(Engine.get_meta("blocking_pas", 0.0))
    if pas <= 0.0:
        _noter_place()   # aimantation "Libre"
        return
    if tourne:
        _aimanter_rotation()
        _noter_place()
        return
    # Taille changée avec les poignées : le centre se déplace d'une demi-mesure, c'est normal.
    if not _taille_actuelle().is_equal_approx(_taille_connue):
        _noter_place()
        return
    if not is_equal_approx(pas, _pas_connu):
        _pas_connu = pas
        _place_reference = _position_connue
    var cible := _place_reference + ((position - _place_reference) / pas).round() * pas
    if not position.is_equal_approx(cible):
        _occupe = true
        position = cible
        _occupe = false


func _exit_tree() -> void:
    Creusage.demander(get_tree())


# Les pièces « passage » (arche, conduit, cheminée) ont une case « Creuser les blocs » : si elle est cochée,
# la pièce perce les blocs pleins qu'elle traverse et n'affiche que son contour transparent.
func _maj_groupe_percage() -> void:
    if not is_inside_tree():
        return
    var perce: bool = ("creuse_les_blocs" in self and bool(get("creuse_les_blocs"))) \
            or ("perce_l_etage" in self and bool(get("perce_l_etage")))
    if perce:
        add_to_group("blocking_percage")
    else:
        remove_from_group("blocking_percage")


# À remplacer dans les pièces « passage » : liste des volumes à creuser, dans le repère de la pièce.
# Chaque élément : {"centre": Vector3, "taille": Vector3, "rot": Vector3 (degrés), "cyl": bool}.
func _trous_locaux() -> Array:
    return []


# Les volumes à creuser, dans le repère du monde (lus par Creusage).
func boites_de_percage() -> Array:
    var resultat: Array = []
    for d in _trous_locaux():
        var base := Basis.from_euler((d["rot"] as Vector3) * (PI / 180.0))
        resultat.append({"t": global_transform * Transform3D(base, d["centre"]), "taille": d["taille"], "cyl": d["cyl"]})
    return resultat


# Contour transparent des volumes à creuser (visible seulement dans l'éditeur).
func _construire_contour() -> void:
    if not Engine.is_editor_hint():
        return
    var materiau := StandardMaterial3D.new()
    materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    materiau.albedo_color = Color(0.25, 0.85, 1.0, 0.3)
    materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var i := 0
    for d in _trous_locaux():
        var taille: Vector3 = d["taille"]
        if not d["cyl"]:
            # Boite en CSG sans collision, marquée « selectionnable » : on peut cliquer dessus pour sélectionner la pièce.
            var boite_csg := CSGBox3D.new()
            boite_csg.name = "Contour" + str(i)
            boite_csg.size = taille
            boite_csg.material = materiau
            boite_csg.position = d["centre"]
            boite_csg.rotation_degrees = d["rot"]
            boite_csg.set_meta("selectionnable", true)
            _formes.add_child(boite_csg)
            i += 1
            continue
        var maillage := MeshInstance3D.new()
        maillage.name = "Contour" + str(i)
        if d["cyl"]:
            var cylindre := CylinderMesh.new()
            cylindre.top_radius = taille.x * 0.5
            cylindre.bottom_radius = taille.x * 0.5
            cylindre.height = taille.y
            cylindre.radial_segments = 24
            maillage.mesh = cylindre
        else:
            var boite := BoxMesh.new()
            boite.size = taille
            maillage.mesh = boite
        maillage.material_override = materiau
        maillage.position = d["centre"]
        maillage.rotation_degrees = d["rot"]
        _formes.add_child(maillage)
        i += 1


# Dernière rotation vue par l'aimantation (pour ne caler que quand on tourne vraiment).
var _rotation_connue := Vector3(INF, INF, INF)


# Pour les pièces qui ont leur propre aimantation de position (porte, passage) : cale seulement la rotation,
# par pas (90, 45, 15 degrés), et seulement si elle vient de changer.
func _aimanter_rotation() -> void:
    var pas_rot := float(Engine.get_meta("blocking_rot", 90.0))
    var tourne := not rotation_degrees.is_equal_approx(_rotation_connue)
    if pas_rot > 0.0 and tourne:
        var cible := Vector3(0.0, roundf(rotation_degrees.y / pas_rot) * pas_rot, 0.0)
        if not rotation_degrees.is_equal_approx(cible):
            _occupe = true
            rotation_degrees = cible
            _occupe = false
    _rotation_connue = rotation_degrees


# Aimantation des pièces posées dans un mur (porte, passage) : rotation par pas, puis position calée sur X, Y et Z,
# quelle que soit la rotation. Le long du mur on cale le centre ; dans l'épaisseur on cale la face de la pièce.
# Tourné en biais, on cale le centre sur X et Z.
func _aimanter_dans_mur(epaisseur_piece: float) -> void:
    var pas := float(Engine.get_meta("blocking_pas", 0.0))
    if pas <= 0.0:
        return   # aimantation "Libre"
    _aimanter_rotation()
    var cible := position
    cible.y = roundf(position.y / pas) * pas
    var s := sin(rotation.y)
    var c := cos(rotation.y)
    var demi := epaisseur_piece * 0.5
    if absf(s) > 0.99:
        cible.z = roundf(position.z / pas) * pas
        cible.x = roundf((position.x - demi) / pas) * pas + demi
    elif absf(c) > 0.99:
        cible.x = roundf(position.x / pas) * pas
        cible.z = roundf((position.z - demi) / pas) * pas + demi
    else:
        cible.x = roundf(position.x / pas) * pas
        cible.z = roundf(position.z / pas) * pas
    if not position.is_equal_approx(cible):
        _occupe = true
        position = cible
        _occupe = false


# Hauteur calée sur la grille. À remplacer si une autre partie de la pièce doit tomber sur la grille (dessus d'un pont).
func _caler_y(y: float, pas: float) -> float:
    return roundf(y / pas) * pas


func _aimanter() -> void:
    var pas := float(Engine.get_meta("blocking_pas", 0.0))
    if pas <= 0.0:
        return   # aimantation "Libre"
    _occupe = true
    # Rotation : par pas réglable depuis la palette (90, 45, 15 degrés, ou libre = on n'y touche pas).
    var pas_rot := float(Engine.get_meta("blocking_rot", 90.0))
    var angle := rotation_degrees.y
    # On ne cale la rotation que si elle vient de changer : un simple déplacement garde l'angle tel qu'il est.
    var tourne := not rotation_degrees.is_equal_approx(_rotation_connue)
    if pas_rot > 0.0 and tourne:
        angle = roundf(angle / pas_rot) * pas_rot
    var rotation_cible := Vector3(0.0, angle, 0.0)
    if not tourne:
        rotation_cible = rotation_degrees
    elif rotation_tous_axes:
        # Pièce inclinable (corniche) : on garde l'inclinaison, arrondie au même pas.
        var inclinaison := Vector2(rotation_degrees.x, rotation_degrees.z)
        if pas_rot > 0.0:
            inclinaison = (inclinaison / pas_rot).round() * pas_rot
        rotation_cible = Vector3(inclinaison.x, angle, inclinaison.y)
    var cos_a := absf(cos(deg_to_rad(angle)))
    var sin_a := absf(sin(deg_to_rad(angle)))
    var demi := _empreinte() * 0.5
    demi = Vector2(cos_a * demi.x + sin_a * demi.y, sin_a * demi.x + cos_a * demi.y)   # emprise vue du dessus
    var coin := Vector2(position.x, position.z) - demi
    coin = (coin / pas).round() * pas
    var position_cible := Vector3(coin.x + demi.x, _caler_y(position.y, pas), coin.y + demi.y)
    # On n'écrit que si quelque chose change, sinon l'éditeur croit que la pièce bouge sans arrêt.
    if not rotation_degrees.is_equal_approx(rotation_cible):
        rotation_degrees = rotation_cible
    if not position.is_equal_approx(position_cible):
        position = position_cible
    _rotation_connue = rotation_degrees
    _occupe = false
