@tool
extends "res://blocking/piece_base.gd"

# Échelle : deux montants et des barreaux, pour monter et descendre à la verticale.
# L'origine de la pièce est au centre de sa base. L'échelle monte sur l'axe Y, sa face avant (côté d'où on grimpe) regarde l'axe bleu (+Z).
# Elle n'a pas de collision : on passe à travers. Le comportement de grimpe est dans le joueur (groupe "echelle").

const ESPACEMENT := 0.3   # distance entre deux barreaux
const MONTANT := 0.06

static var _mat_bois: StandardMaterial3D = null

## Hauteur de l'échelle, du bas au sommet.
@export_range(0.5, 50.0, 0.25, "suffix:m") var longueur := 4.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Largeur de l'échelle, dans le sens de l'axe rouge (X).
@export_range(0.4, 2.0, 0.05, "suffix:m") var largeur := 0.8:
    set(valeur):
        largeur = valeur
        _reconstruire()

## Épaisseur de la zone où le joueur s'accroche, dans le sens de l'axe bleu (Z).
@export_range(0.1, 1.0, 0.05, "suffix:m") var profondeur := 0.3:
    set(valeur):
        profondeur = valeur
        _reconstruire()


func _ready() -> void:
    add_to_group("echelle")
    super()


func _empreinte() -> Vector2:
    return Vector2(largeur, profondeur)


func _materiau() -> Material:
    if _mat_bois == null or not is_instance_valid(_mat_bois):
        _mat_bois = StandardMaterial3D.new()
        _mat_bois.albedo_color = Color(0.62, 0.42, 0.22)
    return _mat_bois


func _construire() -> void:
    var materiau := _materiau()
    var decalage := largeur * 0.5 - MONTANT * 0.5
    for cote in [-1.0, 1.0]:
        var montant := _boite(_formes, "MontantG" if cote < 0.0 else "MontantD", Vector3(cote * decalage, longueur * 0.5, 0.0),
                Vector3(MONTANT, longueur, MONTANT), materiau)
        montant.use_collision = false
    var nombre := int(floor((longueur - 0.3) / ESPACEMENT)) + 1
    for i in range(maxi(nombre, 0)):
        var barreau := _boite(_formes, "Barreau" + str(i), Vector3(0.0, 0.25 + i * ESPACEMENT, 0.0),
                Vector3(largeur - MONTANT * 2.0, 0.04, 0.04), materiau)
        barreau.use_collision = false
    if Engine.is_editor_hint():
        # Zone bleue transparente (éditeur seulement) : elle montre où le joueur s'accroche, et facilite le clic de sélection.
        var matiere := StandardMaterial3D.new()
        matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        matiere.albedo_color = Color(0.25, 0.85, 1.0, 0.2)
        matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        var zone := CSGBox3D.new()
        zone.name = "Zone"
        zone.size = Vector3(largeur, longueur, profondeur)
        zone.position = Vector3(0.0, longueur * 0.5, 0.0)
        zone.material = matiere
        zone.set_meta("selectionnable", true)
        _formes.add_child(zone)


# Poignées de taille (lues par l'outil) : largeur, hauteur de l'échelle, profondeur de la zone.
func taille_poignees() -> Vector3:
    return Vector3(largeur, longueur, profondeur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    longueur = t.y
    profondeur = t.z
