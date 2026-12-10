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

## Pas d'aimantation choisi dans la palette (Libre, 0,1, 0,5 ou 1 m). Le plugin le range dans Engine.
## Mis à false par la palette pour le fantôme, qui se cale lui-même.
var aimanter := true

var _formes: Node3D
var _pret := false
var _occupe := false


func _ready() -> void:
    _pret = true
    _reconstruire()
    if Engine.is_editor_hint():
        set_notify_transform(true)


func _reconstruire() -> void:
    if not _pret or _occupe:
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
    if quoi == NOTIFICATION_TRANSFORM_CHANGED and aimanter and _pret and not _occupe \
            and Engine.is_editor_hint():
        _aimanter()


func _aimanter() -> void:
    var pas := float(Engine.get_meta("blocking_pas", PAS_GRILLE))
    if pas <= 0.0:
        return   # aimantation "Libre"
    _occupe = true
    var quarts := roundi(rotation_degrees.y / 90.0)
    var rotation_cible := Vector3(0.0, quarts * 90.0, 0.0)
    var demi := _empreinte() * 0.5
    if posmod(quarts, 2) == 1:
        demi = Vector2(demi.y, demi.x)
    var coin := Vector2(position.x, position.z) - demi
    coin = (coin / pas).round() * pas
    var position_cible := Vector3(coin.x + demi.x, roundf(position.y / pas) * pas, coin.y + demi.y)
    # On n'écrit que si quelque chose change, sinon l'éditeur croit que la pièce bouge sans arrêt.
    if not rotation_degrees.is_equal_approx(rotation_cible):
        rotation_degrees = rotation_cible
    if not position.is_equal_approx(position_cible):
        position = position_cible
    _occupe = false
