@tool
extends Node3D

# Pièce de blocking : un bloc gris posé sur une grille de 0,5 m, à la bonne taille pour les 3C.
# L'origine de la pièce est au CENTRE DE SA BASE : poser la pièce au sol = la poser à la hauteur du sol.
# Le bloc visible (forme CSG avec collision) est construit par ce script, il n'est pas enregistré dans la scène.
# Il compte donc pour la carte de marche des gardes comme les autres décors.

enum TypePiece { DALLE, MUR, MURET }
enum Gabarit { PERSONNALISE, FACILE, LIMITE }

const PAS_GRILLE := 0.5
const MAT_DALLE := preload("res://blocking/mat_dalle.tres")
const MAT_MUR := preload("res://blocking/mat_mur.tres")
const MAT_FACILE := preload("res://blocking/mat_facile.tres")
const MAT_LIMITE := preload("res://blocking/mat_limite.tres")
const Creusage := preload("res://blocking/creusage.gd")

## Dalle (sol, plateforme), mur ou muret. Change la couleur et le sens du menu Facile / Limite.
@export var type_piece := TypePiece.MUR:
    set(valeur):
        type_piece = valeur
        _appliquer()

## Remplit la hauteur avec les mesures validées en jeu.
## Muret : Facile = 1 m, Limite = 1,5 m (les deux se sautent).
## Mur : Facile = 2,5 m, Limite = 3 m (se hisse depuis le sol). Plus haut, il faut une aide (caisse, griffe, grappin).
## Personnalisé : les chiffres restent libres. Vert = facile, jaune = limite, gris-bleu = personnalisé.
@export var gabarit := Gabarit.PERSONNALISE:
    set(valeur):
        gabarit = valeur
        _appliquer()

## Longueur, dans le sens de l'axe rouge (X).
@export_range(0.5, 200.0, 0.5, "suffix:m") var longueur := 4.0:
    set(valeur):
        longueur = valeur
        _appliquer()

## Largeur (ou épaisseur pour un mur), dans le sens de l'axe bleu (Z).
@export_range(0.1, 200.0, 0.1, "suffix:m") var largeur := 0.4:
    set(valeur):
        largeur = valeur
        _appliquer()

## Hauteur, de la base vers le haut. Si tu la changes à la main, le gabarit passe en Personnalisé.
@export_range(0.5, 100.0, 0.5, "suffix:m") var hauteur := 3.0:
    set(valeur):
        hauteur = valeur
        if _pret and not _occupe and gabarit != Gabarit.PERSONNALISE \
                and not is_equal_approx(valeur, _hauteur_du_gabarit()):
            gabarit = Gabarit.PERSONNALISE
        _appliquer()

## Pas d'aimantation choisi dans la palette (Libre, 0,1, 0,5 ou 1 m). Le plugin le range dans Engine.
## Mis à false par la palette pour le fantôme, qui se cale lui-même.
var aimanter := true:
    set(valeur):
        aimanter = valeur
        _position_connue = position   # posée ou étirée par l'outil : c'est sa place, on ne la recale pas

## Plateau : l'angle reste libre (pas de calage sur 90, 45 ou 15 degrés), la position reste calée sur la grille.
@export var rotation_libre := false

## Coche pour que le creux d'une maison creuse ne coupe pas ce bloc (cloison à l'intérieur d'une maison). Les passages, portes et fenêtres le creusent toujours.
## La pièce « Cloison » de la palette l'a déjà cochée.
@export var garde_dans_maison := false:
    set(valeur):
        garde_dans_maison = valeur
        if _pret and is_inside_tree():
            Creusage.demander(get_tree())

var _forme: CSGBox3D
var _pret := false
var _occupe := false

## Coche pour transformer ce bloc en maison : l'intérieur est creusé. Pose ensuite des arches (portes), des fenêtres et des escaliers.
## Avec l'outil Maison de la palette, un clic sur le bloc fait la même chose.
@export var maison_creuse := false:
    set(valeur):
        maison_creuse = valeur
        _appliquer()
        _maj_escalier_auto()
        _maj_porte_auto()
        _maj_fenetres_auto()

## Épaisseur des murs, du sol et du plafond quand le bloc est une maison.
@export_range(0.1, 2.0, 0.05, "suffix:m") var epaisseur_murs := 0.3:
    set(valeur):
        epaisseur_murs = valeur
        _appliquer()


## Coche (avec « Maison creuse ») pour ajouter automatiquement un escalier dans la maison, contre le mur du fond.
## Il est enfant de ce bloc : tu peux ensuite le déplacer à la main. Décocher le retire.
@export var escalier_auto := false:
    set(valeur):
        escalier_auto = valeur
        _maj_escalier_auto()


func _maj_escalier_auto() -> void:
    if not _pret or not Engine.is_editor_hint():
        return
    if escalier_auto and maison_creuse:
        Creusage.ajouter_escalier(self, Vector3(longueur, hauteur, largeur), epaisseur_murs)
    else:
        Creusage.retirer_escalier(self)


## Coche (avec « Maison creuse ») pour ajouter automatiquement une porte au centre du mur avant, avec son trou dans le mur.
## C'est la vraie porte du jeu (normale, interrupteur, clé ou secrète : réglable sur la porte). Tu peux la déplacer à la main.
@export var porte_auto := false:
    set(valeur):
        porte_auto = valeur
        _maj_porte_auto()


func _maj_porte_auto() -> void:
    if not _pret or not Engine.is_editor_hint():
        return
    if porte_auto and maison_creuse:
        Creusage.ajouter_porte(self, Vector3(longueur, hauteur, largeur), epaisseur_murs)
    else:
        Creusage.retirer_porte(self)


## Coche (avec « Maison creuse ») pour ajouter des fenêtres sur les 4 murs (à côté de la porte sur le mur de la porte), avec leur trou dans le mur.
## Ce sont des enfants de ce bloc : tu peux les déplacer ou les supprimer à la main. Décocher les retire toutes.
@export var fenetres_auto := false:
    set(valeur):
        fenetres_auto = valeur
        _maj_fenetres_auto()


func _maj_fenetres_auto() -> void:
    if not _pret or not Engine.is_editor_hint():
        return
    if fenetres_auto and maison_creuse:
        Creusage.ajouter_fenetres(self, Vector3(longueur, hauteur, largeur), epaisseur_murs, porte_auto)
    else:
        Creusage.retirer_fenetres(self)


## Coche pour remplir le vide sous ce bloc avec une colonne pleine, jusqu'au sol (le dessus du « Sol auto »).
## Sert à faire des plateaux surélevés : pose le bloc à la hauteur voulue, la fondation descend toute seule.
## À réserver aux blocs posés sur le sol ou un plateau (pas à un bloc empilé sur un autre, dont l'intérieur serait rempli).
@export var fondation_auto := false:
    set(valeur):
        fondation_auto = valeur
        if is_inside_tree():
            Creusage.demander(get_tree())


## Pour un plateau : hauteur du DESSUS du bloc au-dessus du sol (le dessus du « Sol auto »).
## Change le chiffre et le plateau monte ou descend tout seul. Il ne descend jamais sous le sol.
## Les bâtiments posés dessus et les rues entre eux sont donc au même niveau.
@export_range(0.0, 200.0, 0.5, "suffix:m") var niveau := 0.0:
    get:
        var sol := _niveau_du_sol()
        if is_nan(sol) or not is_inside_tree():
            return niveau
        return snappedf(global_position.y + hauteur - sol, 0.01)
    set(valeur):
        niveau = valeur
        if not _pret or not is_inside_tree() or not Engine.is_editor_hint():
            return
        var sol := _niveau_du_sol()
        if is_nan(sol):
            return
        var y := sol + maxf(valeur, hauteur) - hauteur
        if not is_equal_approx(global_position.y, y):
            global_position.y = y


# Dessus du Sol auto (NAN s'il n'y en a pas dans la scène).
func _niveau_du_sol() -> float:
    if not is_inside_tree():
        return NAN
    for sol in get_tree().get_nodes_in_group("blocking_sol_auto"):
        if sol is Node3D and not sol.has_meta("fantome"):
            return float(sol.call("niveau_sol"))
    return NAN


# Taille de la fondation vue du dessus.
func empreinte_fondation() -> Vector2:
    return Vector2(longueur, largeur)


# Épaisseur à creuser (0 = bloc plein). Lue par Creusage.
func epaisseur_creux() -> float:
    return epaisseur_murs if maison_creuse else 0.0


func _ready() -> void:
    _forme = get_node_or_null("Forme") as CSGBox3D
    if _forme == null:
        _forme = CSGBox3D.new()
        _forme.name = "Forme"
        # Pas de propriétaire : la forme n'est pas enregistrée dans la scène, elle est refaite à chaque ouverture.
        add_child(_forme)
    _forme.use_collision = true
    _pret = true
    _memoriser_place()
    add_to_group("blocking_creusable")   # bloc plein qui peut être percé par un passage
    _appliquer()
    if Engine.is_editor_hint():
        set_notify_transform(true)


func _hauteur_du_gabarit() -> float:
    if gabarit == Gabarit.PERSONNALISE:
        return -1.0
    match type_piece:
        TypePiece.MURET:
            return 1.0 if gabarit == Gabarit.FACILE else 1.5
        TypePiece.MUR:
            return 2.5 if gabarit == Gabarit.FACILE else 3.0
    return -1.0


# Une couleur par hauteur de dalle (dessus au-dessus du Sol auto, par pas de 0,5 m). Sans Sol auto : le gris habituel.
static var _couleurs_niveau := {}

## Coche pour qu'un plateau garde la couleur des murs, au lieu d'une couleur par hauteur (socles des maisons d'un quartier importé).
@export var couleur_de_mur := false:
    set(valeur):
        couleur_de_mur = valeur
        _appliquer()


func maj_couleur_niveau(niveau_sol: float) -> void:
    if not _pret or type_piece != TypePiece.DALLE or _forme == null:
        return
    var voulu: Material = MAT_DALLE
    if couleur_de_mur:
        voulu = MAT_MUR
    elif not is_nan(niveau_sol):
        var cran := int(roundf((global_position.y + hauteur - niveau_sol) * 2.0))
        if not _couleurs_niveau.has(cran) or not is_instance_valid(_couleurs_niveau[cran]):
            var mat := MAT_DALLE.duplicate() as StandardMaterial3D
            mat.albedo_color = Color.from_hsv(fposmod(float(cran) * 0.381966 + 0.1, 1.0), 0.45, 0.62)
            _couleurs_niveau[cran] = mat
        voulu = _couleurs_niveau[cran]
    if _forme.material != voulu:
        _forme.material = voulu


func _materiau() -> Material:
    if type_piece == TypePiece.DALLE:
        return MAT_MUR if couleur_de_mur else MAT_DALLE
    match gabarit:
        Gabarit.FACILE:
            return MAT_FACILE
        Gabarit.LIMITE:
            return MAT_LIMITE
    return MAT_MUR


func _appliquer() -> void:
    if not _pret or _occupe:
        return
    _occupe = true
    var h := _hauteur_du_gabarit()
    if h > 0.0:
        hauteur = h
    _forme.size = Vector3(longueur, hauteur, largeur)
    _forme.position = Vector3(0.0, hauteur * 0.5, 0.0)
    _forme.material = _materiau()
    _occupe = false
    if Engine.is_editor_hint():
        update_gizmos()
    Creusage.demander(get_tree())


# Poignées sur les faces (voir addons/blocking_outils/poignees.gd) : taille X, hauteur, Z.
func taille_poignees() -> Vector3:
    return Vector3(longueur, hauteur, largeur)


func fixer_taille_poignees(t: Vector3) -> void:
    longueur = t.x
    hauteur = t.y
    largeur = t.z


func racine_csg() -> CSGShape3D:
    return _forme


func _exit_tree() -> void:
    Creusage.demander(get_tree())


func _notification(quoi: int) -> void:
    if quoi == NOTIFICATION_TRANSFORM_CHANGED and _pret:
        Creusage.demander(get_tree())
    if quoi == NOTIFICATION_TRANSFORM_CHANGED and aimanter and _pret and not _occupe \
            and Engine.is_editor_hint() and _a_bouge():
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


# Dernière rotation vue par l'aimantation (pour ne caler que quand on tourne vraiment).
var _rotation_connue := Vector3(INF, INF, INF)


func _aimanter() -> void:
    var pas := float(Engine.get_meta("blocking_pas", 0.0))
    if pas <= 0.0:
        return   # aimantation "Libre"
    _occupe = true
    # Rotation : par pas réglable depuis la palette (90, 45, 15 degrés, ou libre = on n'y touche pas).
    var pas_rot := float(Engine.get_meta("blocking_rot", 90.0))
    var angle := rotation_degrees.y
    # On ne cale la rotation que si elle vient de changer : un simple déplacement garde l'angle (45, 30...) tel qu'il est.
    var tourne := not rotation_degrees.is_equal_approx(_rotation_connue)
    if pas_rot > 0.0 and tourne and not rotation_libre:
        angle = roundf(angle / pas_rot) * pas_rot
    var rotation_cible := Vector3(0.0, angle, 0.0) if tourne else rotation_degrees
    var cos_a := absf(cos(deg_to_rad(angle)))
    var sin_a := absf(sin(deg_to_rad(angle)))
    # Taille de la pièce vue du dessus : elle s'échange après un quart de tour.
    var demi := Vector2(longueur, largeur) * 0.5
    demi = Vector2(cos_a * demi.x + sin_a * demi.y, sin_a * demi.x + cos_a * demi.y)   # emprise vue du dessus
    var coin := Vector2(position.x, position.z) - demi
    coin = (coin / pas).round() * pas
    var position_cible := Vector3(coin.x + demi.x, roundf(position.y / pas) * pas, coin.y + demi.y)
    # On n'écrit que si quelque chose change, sinon l'éditeur croit que la pièce bouge sans arrêt.
    if not rotation_degrees.is_equal_approx(rotation_cible):
        rotation_degrees = rotation_cible
    if not position.is_equal_approx(position_cible):
        position = position_cible
    _rotation_connue = rotation_degrees
    _occupe = false
