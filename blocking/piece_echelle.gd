@tool
extends "res://blocking/piece_base.gd"

# Échelle : deux montants et des barreaux, pour monter et descendre à la verticale.
# L'origine de la pièce est au centre de sa base. L'échelle monte sur l'axe Y, sa face avant (côté d'où on grimpe) regarde l'axe bleu (+Z).
# Elle n'a pas de collision : on passe à travers. En jeu, une zone invisible prévient le joueur à chaque image (comme l'eau),
# et c'est lui qui s'accroche (voir `dans_echelle` dans joueur.gd). Deux zones : devant l'échelle, et derrière le sommet (pour la descendre).

const ESPACEMENT := 0.3   # distance entre deux barreaux
const MONTANT := 0.06
const EPAISSEUR := 0.1   # épaisseur de l'échelle elle-même (sa zone d'accroche est devant)

static var _mat_bois: StandardMaterial3D = null

var _zone: Area3D = null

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

## Distance devant l'échelle (sens de l'axe bleu Z) où le joueur s'accroche en avançant vers elle. Doit couvrir la capsule du joueur.
@export_range(0.5, 3.0, 0.05, "suffix:m") var profondeur := 1.0:
    set(valeur):
        profondeur = valeur
        _reconstruire()


## Coche pour ajouter un passage qui creuse le sol au sommet de l'échelle (devant elle, sur 1,5 m de haut), pour sortir par un trou.
## C'est un vrai « Passage » enfant de l'échelle : tu peux le déplacer et le redimensionner à la main. Décocher le retire.
## Il ne suit pas la longueur de l'échelle si tu la changes ensuite.
@export var passage_sommet := false:
    set(valeur):
        passage_sommet = valeur
        _maj_passage_sommet()


func _maj_passage_sommet() -> void:
    if not _pret or not Engine.is_editor_hint() or not is_inside_tree() or has_meta("fantome"):
        return
    var ancien := get_node_or_null("PassageSommet")
    if not passage_sommet:
        if ancien != null:
            remove_child(ancien)
            ancien.queue_free()
            EditorInterface.mark_scene_as_unsaved()
        return
    var racine := EditorInterface.get_edited_scene_root()
    var scene := load("res://blocking/passage.tscn") as PackedScene
    if ancien != null or racine == null or scene == null:
        return
    var passage := scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
    passage.name = "PassageSommet"
    add_child(passage)
    passage.owner = racine
    passage.set("aimanter", false)
    passage.set("vertical", true)
    passage.set("largeur", largeur + 0.2)
    passage.set("hauteur", 1.5)
    passage.set("longueur", profondeur)
    # Le trou est devant l'échelle (de son axe jusqu'à la profondeur d'accroche), du haut du sol jusqu'au dessus du sommet.
    # Le sol derrière l'échelle reste plein : c'est là que le joueur sort.
    passage.position = Vector3(0.0, longueur - 1.2, profondeur * 0.5)
    passage.set("aimanter", true)
    EditorInterface.mark_scene_as_unsaved()


func _ready() -> void:
    add_to_group("echelle")
    super()


func _empreinte() -> Vector2:
    return Vector2(largeur, EPAISSEUR)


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
    # Zones d'accroche : devant l'échelle sur toute sa hauteur, et derrière le sommet (pour la descendre depuis le toit).
    var zones := [
        ["Zone", Vector3(largeur + 0.2, longueur, profondeur), Vector3(0.0, longueur * 0.5, EPAISSEUR * 0.5 + profondeur * 0.5)],
        ["ZoneHaut", Vector3(largeur + 0.2, 1.2, 0.9), Vector3(0.0, longueur + 0.3, -EPAISSEUR * 0.5 - 0.45)],
    ]
    if Engine.is_editor_hint():
        # Zones bleues transparentes (éditeur seulement) : elles montrent où le joueur s'accroche, et facilitent le clic de sélection.
        var matiere := StandardMaterial3D.new()
        matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        matiere.albedo_color = Color(0.25, 0.85, 1.0, 0.2)
        matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        for z in zones:
            var zone := CSGBox3D.new()
            zone.name = z[0]
            zone.size = z[1]
            zone.position = z[2]
            zone.material = matiere
            zone.set_meta("selectionnable", true)
            _formes.add_child(zone)
    else:
        _zone = Area3D.new()
        _zone.name = "ZoneGrimpe"
        for z in zones:
            var forme := CollisionShape3D.new()
            var boite := BoxShape3D.new()
            boite.size = z[1]
            forme.shape = boite
            forme.position = z[2]
            _zone.add_child(forme)
        _formes.add_child(_zone)


# En jeu : tant que le joueur est dans une zone, on le lui dit à chaque image. C'est lui qui décide de s'accrocher.
func _physics_process(_delta: float) -> void:
    if Engine.is_editor_hint() or _zone == null or not is_instance_valid(_zone) or not _zone.is_inside_tree():
        return
    for corps in _zone.get_overlapping_bodies():
        if corps.is_in_group(&"joueur") and corps.has_method(&"dans_echelle"):
            corps.call(&"dans_echelle", self)


# Poignées de taille (lues par l'outil) : largeur et hauteur de l'échelle. La profondeur de la zone se règle dans le panneau.
func taille_poignees() -> Vector3:
    return Vector3(largeur, longueur, EPAISSEUR)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    longueur = t.y
