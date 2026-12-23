@tool
extends "res://blocking/piece_base.gd"

# Caisse : un bloc plein de taille variable, pour tester les sauts, les hissages et les empilements.
# L'origine de la pièce est au centre de sa base.
# La couleur suit la hauteur : vert = facile, jaune = limite, rouge = infranchissable sans aide.

enum Gabarit { PETITE, MOYENNE, GRANDE, HAUTE, TRES_HAUTE, ENORME, INFRANCHISSABLE, PERSONNALISE }

const HAUTEURS := [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]

var _synchro := false

## Coche pour transformer ce bloc en maison : l'intérieur est creusé. Pose ensuite des arches (portes), des fenêtres et des escaliers.
## Avec l'outil Maison de la palette, un clic sur le bloc fait la même chose.
@export var maison_creuse := false:
    set(valeur):
        maison_creuse = valeur
        _reconstruire()
        _maj_escalier_auto()
        _maj_porte_auto()
        _maj_fenetres_auto()

## Épaisseur des murs, du sol et du plafond quand le bloc est une maison.
@export_range(0.1, 2.0, 0.05, "suffix:m") var epaisseur_murs := 0.3:
    set(valeur):
        epaisseur_murs = valeur
        _reconstruire()


## Avec « Maison creuse » : décoche pour supprimer le sol de la maison. L'intérieur descend alors jusqu'au bas du bloc.
## Utile quand le bloc est posé sur un plateau ou sur le sol : plus de marche à l'intérieur. Les escalier, porte et fenêtres automatiques descendent d'autant.
@export var avec_sol := true:
    set(valeur):
        if valeur == avec_sol:
            return
        avec_sol = valeur
        # Les éléments automatiques déjà posés suivent le changement de niveau du sol (sans perdre leurs réglages à la main).
        if _pret and Engine.is_editor_hint():
            var decalage := epaisseur_murs if valeur else -epaisseur_murs
            for enfant in get_children():
                var nom := String(enfant.name)
                if enfant is Node3D and (nom == "EscalierAuto" or nom == "PorteAuto" or nom.begins_with("FenetreAuto")):
                    (enfant as Node3D).position.y += decalage
                    if enfant.has_method("_noter_place"):
                        enfant.call("_noter_place")   # nouvelle place de référence pour l'aimantation
        _reconstruire()
        if is_inside_tree():
            Creusage.demander(get_tree())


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
        Creusage.ajouter_escalier(self, Vector3(largeur, hauteur, profondeur), epaisseur_murs, avec_sol)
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
        Creusage.ajouter_porte(self, Vector3(largeur, hauteur, profondeur), epaisseur_murs, avec_sol)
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
        Creusage.ajouter_fenetres(self, Vector3(largeur, hauteur, profondeur), epaisseur_murs, porte_auto, avec_sol)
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


# Taille de la fondation vue du dessus.
func empreinte_fondation() -> Vector2:
    return Vector2(largeur, profondeur)


# Vrai : la maison n'a pas de sol, son creux descend jusqu'au bas du bloc. Lu par Creusage.
func sans_sol() -> bool:
    return maison_creuse and not avec_sol


# Vrai : les passages (portes, fenêtres, arches, conduits, eau...) ne creusent pas ce bloc. Lue par Creusage.
# Une simple caisse n'est pas creusée. Une caisse transformée en maison l'est (pour ses portes et ses fenêtres).
func ignore_les_passages() -> bool:
    return not maison_creuse


# Épaisseur à creuser (0 = bloc plein). Lue par Creusage.
func epaisseur_creux() -> float:
    return epaisseur_murs if maison_creuse else 0.0

## Cubes tout faits (même taille dans les 3 sens). Petite = 0,5 m, Moyenne = 1 m (se saute facilement), Grande = 1,5 m (limite du saut),
## Haute = 2 m, Très haute = 2,5 m (se hisse facilement), Énorme = 3 m (limite du hissage),
## Infranchissable = 3,5 m (impossible sans aide). Si tu changes une taille à la main (poignées), ce menu passe en Personnalisé.
@export var gabarit := Gabarit.MOYENNE:
    set(valeur):
        gabarit = valeur
        if _pret:
            _appliquer_gabarit()
        _reconstruire()

## Largeur, dans le sens de l'axe rouge (X).
@export_range(0.25, 100.0, 0.25, "suffix:m") var largeur := 1.0:
    set(valeur):
        largeur = valeur
        _sortir_du_gabarit(valeur)
        _reconstruire()

## Profondeur, dans le sens de l'axe bleu (Z).
@export_range(0.25, 100.0, 0.25, "suffix:m") var profondeur := 1.0:
    set(valeur):
        profondeur = valeur
        _sortir_du_gabarit(valeur)
        _reconstruire()

## Hauteur, de la base vers le haut.
@export_range(0.25, 100.0, 0.25, "suffix:m") var hauteur := 1.0:
    set(valeur):
        hauteur = valeur
        _sortir_du_gabarit(valeur)
        _reconstruire()


func _ready() -> void:
    # Si le menu a été réglé avant que la pièce soit prête (palette, pipette), on remplit la taille maintenant.
    _appliquer_gabarit()
    super()


func _hauteur_du_gabarit() -> float:
    if gabarit == Gabarit.PERSONNALISE:
        return -1.0
    return HAUTEURS[gabarit]


func _appliquer_gabarit() -> void:
    var h := _hauteur_du_gabarit()
    if h > 0.0:
        _synchro = true
        largeur = h
        profondeur = h
        hauteur = h
        _synchro = false


# Une taille changée à la main (poignées, inspecteur) : le menu passe en Personnalisé.
func _sortir_du_gabarit(valeur: float) -> void:
    if _pret and not _synchro and gabarit != Gabarit.PERSONNALISE \
            and not is_equal_approx(valeur, _hauteur_du_gabarit()):
        gabarit = Gabarit.PERSONNALISE


func _empreinte() -> Vector2:
    return Vector2(largeur, profondeur)


# Poignées sur les faces (voir addons/blocking_outils/poignees.gd) : largeur, hauteur, profondeur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, hauteur, profondeur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    hauteur = t.y
    profondeur = t.z


func racine_csg() -> CSGShape3D:
    return get_node_or_null("Formes/Caisse") as CSGShape3D


func _construire() -> void:
    var materiau := MAT_MUR
    if hauteur > 3.0 + 0.01:
        materiau = MAT_ROUGE
    elif hauteur > 2.5 + 0.01:
        materiau = MAT_LIMITE
    elif hauteur > 1.5 + 0.01:
        materiau = MAT_FACILE
    elif hauteur > 1.0 + 0.01:
        materiau = MAT_LIMITE
    else:
        materiau = MAT_FACILE
    _boite(_formes, "Caisse", Vector3(0.0, hauteur * 0.5, 0.0), Vector3(largeur, hauteur, profondeur), materiau)
