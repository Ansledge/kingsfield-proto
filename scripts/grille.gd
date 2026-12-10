@tool
extends AnimatableBody3D

# Grille à barreaux, pour fermer une arche : on voit à travers, les carreaux passent entre les barreaux,
# mais ni le joueur ni les gardes ne passent. Le point d'origine est au centre du bas de l'ouverture.
# Trois sortes (réglage « Type Grille ») :
# - Fixe : elle ne s'ouvre jamais.
# - Interrupteur : elle se lève quand on actionne un interrupteur (levier) de même identifiant.
# - Clé : elle se lève si on possède la clé de même identifiant et qu'on appuie sur la touche d'interaction.

enum TypeGrille { FIXE, INTERRUPTEUR, CLE }

const EPAISSEUR_BARREAU := 0.05
const ECART_MAX := 0.25

@export var type_grille: TypeGrille = TypeGrille.FIXE:
    set(valeur):
        type_grille = valeur
        _mettre_a_jour_etiquette()
## Relie la grille à son interrupteur ou à sa clé (par exemple « rouge »).
@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _mettre_a_jour_etiquette()
@export_range(0.5, 50.0, 0.1) var largeur := 1.4:
    set(valeur):
        largeur = valeur
        _construire()
@export_range(0.5, 50.0, 0.1) var hauteur := 2.3:
    set(valeur):
        hauteur = valeur
        _construire()
## Haut en demi cercle (comme l'arche arrondie).
@export var arrondie := false:
    set(valeur):
        arrondie = valeur
        _construire()
@export_range(0.2, 6.0, 0.1) var duree_ouverture := 1.2

var _ouverte := false
var _etiquette: Label3D


func _ready() -> void:
    _construire()
    _mettre_a_jour_etiquette()
    if Engine.is_editor_hint():
        return
    # Comme les portes : l'interrupteur de même identifiant les trouve dans ce groupe.
    add_to_group(&"portes")


# Les barreaux (visuel + collision) et deux traverses sont créés ici à partir de la taille.
func _construire() -> void:
    if not is_inside_tree():
        return
    for enfant in get_children():
        if enfant is Label3D:
            continue
        remove_child(enfant)
        enfant.queue_free()
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = Color(0.18, 0.18, 0.2)
    materiau.metallic = 0.6
    var rayon := largeur * 0.5 if arrondie else 0.0
    var hauteur_rect := maxf(hauteur - rayon, 0.1)
    var nombre := maxi(2, ceili(largeur / ECART_MAX))
    var pas := (largeur - EPAISSEUR_BARREAU) / float(nombre - 1)
    for i in nombre:
        var x := -largeur * 0.5 + EPAISSEUR_BARREAU * 0.5 + pas * i
        var haut := hauteur - 0.02
        if arrondie:
            haut = minf(hauteur, hauteur_rect + sqrt(maxf(rayon * rayon - x * x, 0.0))) - 0.02
        _ajouter_barre(Vector3(x, haut * 0.5, 0.0), Vector3(EPAISSEUR_BARREAU, haut, EPAISSEUR_BARREAU), materiau)
    # Deux traverses horizontales qui relient les barreaux.
    for y in [0.4, maxf(hauteur_rect - 0.2, 0.6)]:
        _ajouter_barre(Vector3(0.0, y, 0.0), Vector3(largeur, EPAISSEUR_BARREAU, EPAISSEUR_BARREAU), materiau)


func _ajouter_barre(centre: Vector3, taille: Vector3, materiau: Material) -> void:
    var forme := CollisionShape3D.new()
    var boite := BoxShape3D.new()
    boite.size = taille
    forme.shape = boite
    forme.position = centre
    add_child(forme)
    var maillage := MeshInstance3D.new()
    var boite_visuelle := BoxMesh.new()
    boite_visuelle.size = taille
    maillage.mesh = boite_visuelle
    maillage.material_override = materiau
    maillage.position = centre
    add_child(maillage)


# Dans l'éditeur seulement : une étiquette rappelle le type de grille.
func _mettre_a_jour_etiquette() -> void:
    if not Engine.is_editor_hint() or not is_inside_tree():
        return
    if _etiquette == null:
        _etiquette = Label3D.new()
        _etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        _etiquette.no_depth_test = true
        _etiquette.font_size = 40
        _etiquette.pixel_size = 0.01
        _etiquette.position = Vector3(0.0, hauteur + 0.3, 0.0)
        add_child(_etiquette)
    match type_grille:
        TypeGrille.FIXE:
            _etiquette.text = ""
        TypeGrille.INTERRUPTEUR:
            _etiquette.text = "Grille interrupteur : %s" % identifiant
        TypeGrille.CLE:
            _etiquette.text = "Grille clé : %s" % identifiant


# Texte affiché au joueur quand il la regarde. Vide = pas d'interaction possible.
func texte_interaction() -> String:
    if _ouverte:
        return ""
    match type_grille:
        TypeGrille.INTERRUPTEUR:
            return "Grille fermée"
        TypeGrille.CLE:
            var joueur := get_tree().get_first_node_in_group(&"joueur")
            if joueur != null and joueur.has_method(&"possede_cle") and joueur.call(&"possede_cle", identifiant):
                return "Ouvrir avec la clé %s" % identifiant
            return "Grille verrouillée"
    return ""


func message_interaction() -> String:
    if _ouverte:
        return ""
    match type_grille:
        TypeGrille.INTERRUPTEUR:
            return "Bloquée par un mécanisme"
        TypeGrille.CLE:
            var joueur := get_tree().get_first_node_in_group(&"joueur")
            if joueur != null and joueur.has_method(&"possede_cle") and joueur.call(&"possede_cle", identifiant):
                return ""
            return "Verrouillée par une clé"
    return ""


func interagir(joueur: Node) -> void:
    if _ouverte:
        return
    match type_grille:
        TypeGrille.INTERRUPTEUR:
            _dire(joueur, "Rien ne bouge. Un mécanisme doit l'ouvrir.")
        TypeGrille.CLE:
            if joueur.has_method(&"utiliser_cle") and joueur.call(&"utiliser_cle", identifiant):
                _dire(joueur, "Clé %s utilisée" % identifiant)
                _ouvrir()
            else:
                _dire(joueur, "Verrouillée. Il faut la clé %s." % identifiant)


# Appelée par l'interrupteur de même identifiant (comme pour les portes).
func ouvrir_par_interrupteur(id_interrupteur: String) -> bool:
    if type_grille != TypeGrille.INTERRUPTEUR or id_interrupteur != identifiant or _ouverte:
        return false
    _ouvrir()
    return true


func _dire(joueur: Node, texte: String) -> void:
    if joueur != null and joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", texte)


# La grille se lève dans le mur au dessus d'elle. Dès qu'elle bouge, plus de collision : on passe en dessous.
func _ouvrir() -> void:
    _ouverte = true
    for enfant in get_children():
        if enfant is CollisionShape3D:
            (enfant as CollisionShape3D).set_deferred("disabled", true)
    var tween := create_tween()
    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(self, "position:y", position.y + hauteur, duree_ouverture)
