@tool
extends AnimatableBody3D

# Ascenseur à deux étages (bas et haut). Il se déplace seul quand on l'appelle ou qu'on actionne
# le bouton à bord. Place-le dans l'éditeur à l'étage BAS : la zone transparente montre où il ira.
# Raccourci : « blocage » interdit de l'appeler depuis un étage tant qu'il n'y est pas arrivé
# une première fois (grâce au bouton à bord, utilisé depuis l'autre côté).

enum Etage { BAS, HAUT }
enum Blocage { AUCUN, BAS, HAUT }

const EPAISSEUR := 0.3
const ACCELERATION := 3.0

# Distance entre l'étage bas et l'étage haut (mètres).
@export_range(1.0, 20.0, 0.1) var hauteur := 4.0:
    set(valeur):
        hauteur = valeur
        _construire()
# Taille de la plateforme (largeur, profondeur).
@export var taille := Vector2(2.4, 2.4):
    set(valeur):
        taille = valeur
        _construire()
@export_range(0.5, 10.0, 0.1) var vitesse := 2.5
# Vrai si l'ascenseur est à l'étage haut au départ.
@export var commence_en_haut := false
# Étage depuis lequel on ne peut pas l'appeler avant de l'avoir utilisé depuis l'autre côté.
@export var blocage: Blocage = Blocage.AUCUN

var _y_bas := 0.0
var _etage := Etage.BAS
var _en_mouvement := false
var _debloque := false
var _vitesse_actuelle := 0.0
var _forme: CollisionShape3D
var _visuel: CSGBox3D
var _guide: CSGBox3D


func _ready() -> void:
    sync_to_physics = true
    _construire()
    if Engine.is_editor_hint():
        return
    add_to_group(&"ascenseurs")
    _y_bas = position.y
    if commence_en_haut:
        _etage = Etage.HAUT
        position.y = _y_bas + hauteur


func _construire() -> void:
    if not is_inside_tree():
        return
    var taille_3d := Vector3(taille.x, EPAISSEUR, taille.y)
    if _forme == null:
        _forme = CollisionShape3D.new()
        _forme.shape = BoxShape3D.new()
        add_child(_forme)
        _visuel = CSGBox3D.new()
        var materiau := StandardMaterial3D.new()
        materiau.albedo_color = Color(0.4, 0.34, 0.28)
        _visuel.material = materiau
        add_child(_visuel)
    (_forme.shape as BoxShape3D).size = taille_3d
    _visuel.size = taille_3d
    # Dans l'éditeur seulement : une zone transparente à l'étage haut.
    if Engine.is_editor_hint():
        if _guide == null:
            _guide = CSGBox3D.new()
            var transparent := StandardMaterial3D.new()
            transparent.albedo_color = Color(0.3, 0.8, 1.0, 0.25)
            transparent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            _guide.material = transparent
            add_child(_guide)
        _guide.size = taille_3d
        _guide.position = Vector3(0.0, hauteur, 0.0)


func _physics_process(delta: float) -> void:
    if Engine.is_editor_hint() or not _en_mouvement:
        return
    var cible_y := _y_bas + (hauteur if _etage == Etage.HAUT else 0.0)
    var reste := cible_y - position.y
    var distance := absf(reste)
    # On accélère doucement, on ralentit avant d'arriver.
    var vitesse_max := minf(vitesse, sqrt(2.0 * ACCELERATION * distance))
    _vitesse_actuelle = move_toward(_vitesse_actuelle, vitesse_max, ACCELERATION * delta)
    var pas := maxf(_vitesse_actuelle, 0.15) * delta
    # Si on descend sur le joueur, on le prévient avant qu'il passe sous le sol.
    if reste < 0.0:
        _verifier_ecrasement()
    if pas >= distance:
        position.y = cible_y
        _arriver()
    else:
        position.y += signf(reste) * pas


func _verifier_ecrasement() -> void:
    var joueur := get_tree().get_first_node_in_group(&"joueur")
    if joueur == null or not joueur.has_method(&"ecraser"):
        return
    var p: Vector3 = joueur.global_position
    # Le joueur est sous la plateforme (pas dessus) et sa tête touche presque le dessous.
    if p.y > global_position.y or not est_dans_emprise(p, 0.3):
        return
    var dessous := global_position.y - EPAISSEUR * 0.5
    if p.y + 0.9 >= dessous - 0.05:
        joueur.call(&"ecraser")


# Vrai si le point est dans la zone de l'ascenseur (vue de dessus), avec une marge.
func est_dans_emprise(point: Vector3, marge: float) -> bool:
    return absf(point.x - global_position.x) < taille.x * 0.5 + marge \
            and absf(point.z - global_position.z) < taille.y * 0.5 + marge


func _arriver() -> void:
    _en_mouvement = false
    _vitesse_actuelle = 0.0
    if not _debloque and _est_etage_bloque(_etage):
        _debloque = true
        _annoncer(null, "Raccourci débloqué")


func _est_etage_bloque(etage: int) -> bool:
    if _debloque:
        return false
    return (blocage == Blocage.BAS and etage == Etage.BAS) \
            or (blocage == Blocage.HAUT and etage == Etage.HAUT)


func _aller_a(etage: int) -> void:
    _etage = etage as Etage
    _en_mouvement = true
    _vitesse_actuelle = 0.0


func _annoncer(joueur: Node, texte: String) -> void:
    if joueur == null:
        joueur = get_tree().get_first_node_in_group(&"joueur")
    if joueur != null and joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", texte)


# Rôles des boutons : 0 = appel à l'étage bas, 1 = appel à l'étage haut, 2 = bouton à bord.

func texte_bouton(role: int) -> String:
    if _en_mouvement:
        return ""
    if role == 2:
        return "Monter" if _etage == Etage.BAS else "Descendre"
    if role == _etage:
        return ""
    return "Appeler l'ascenseur"


# 0 = disponible (vert), 1 = bloqué (rouge), 2 = en mouvement (orange), 3 = déjà là (gris).
func etat_bouton(role: int) -> int:
    if _en_mouvement:
        return 2
    if role == 2:
        return 0
    if role == _etage:
        return 3
    if _est_etage_bloque(role):
        return 1
    return 0


func actionner(role: int, joueur: Node) -> void:
    if _en_mouvement:
        return
    if role == 2:
        _aller_a(Etage.HAUT if _etage == Etage.BAS else Etage.BAS)
        return
    if role == _etage:
        return
    if _est_etage_bloque(role):
        _annoncer(joueur, "Bloqué de ce côté : à débloquer depuis l'autre côté")
        return
    _aller_a(role)
    _annoncer(joueur, "L'ascenseur arrive")
