@tool
extends AnimatableBody3D

# Porte à charnière. Le point d'origine du nœud est la charnière.
# Cinq sortes de portes (réglage « Type Porte ») :
# - Normale : on appuie sur la touche d'interaction, elle s'ouvre.
# - Interrupteur : elle ne s'ouvre que si on actionne un interrupteur de même identifiant.
# - Clé : elle ne s'ouvre que si on possède la clé de même identifiant.
# - Secrète : aucun indice (pas de texte à l'écran), mais en appuyant sur la touche
#   d'interaction face à elle, elle s'enfonce dans le sol.
# - Fermée de l'intérieur : elle ne s'ouvre que depuis son côté +Z (l'intérieur). Une fois ouverte, elle le reste : c'est un raccourci.

enum TypePorte { NORMALE, INTERRUPTEUR, CLE, SECRETE, FERMEE_INTERIEUR }

@export var type_porte: TypePorte = TypePorte.NORMALE:
    set(valeur):
        type_porte = valeur
        _mettre_a_jour_etiquette()
        _construire()
## Relie la porte à son interrupteur ou à sa clé (par exemple « rouge »).
@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _mettre_a_jour_etiquette()
## Taille de la porte (mètres) : la charnière est à gauche, la porte s'étend vers sa droite.
## Le point d'origine est à mi-hauteur : pose-le à (hauteur / 2 + hauteur du sol).
@export_range(0.5, 6.0, 0.1) var largeur := 2.0:
    set(valeur):
        largeur = valeur
        _construire()
@export_range(1.0, 8.0, 0.1) var hauteur := 2.9:
    set(valeur):
        hauteur = valeur
        _construire()
@export_range(0.05, 1.0, 0.05) var epaisseur := 0.2:
    set(valeur):
        epaisseur = valeur
        _construire()
@export_range(10.0, 170.0, 1.0) var angle_ouverture := 100.0
@export_range(0.1, 5.0, 0.1) var duree_ouverture := 0.9
## Porte normale seulement : à quelle distance (mètres) d'un bout de la porte un ennemi réveillé et vivant l'ouvre en passant. 0 = les ennemis ne l'ouvrent pas.
@export_range(0.0, 4.0, 0.1) var distance_ouverture_ennemi := 1.5
## Porte secrète : de combien elle s'enfonce dans le sol (en mètres) et en combien de temps.
@export_range(0.5, 6.0, 0.1) var profondeur_secrete := 3.2
@export_range(0.2, 6.0, 0.1) var duree_secrete := 2.5
## Porte secrète : le matériau du mur dans lequel elle est cachée (même couleur, même aspect). Vide = couleur par défaut.
@export var materiau_secrete: Material:
    set(valeur):
        materiau_secrete = valeur
        _construire()

var _ouverte := false
var _etiquette: Label3D
var _forme: CollisionShape3D
var _visuel: CSGBox3D


func _ready() -> void:
    _construire()
    _mettre_a_jour_etiquette()
    if Engine.is_editor_hint():
        return
    add_to_group(&"portes")


# Une porte normale fermée s'ouvre quand un ennemi (réveillé, vivant) arrive près d'elle.
# Les portes à interrupteur, à clé, secrètes et fermées de l'intérieur restent fermées pour eux.
func _physics_process(_delta: float) -> void:
    var de_l_interieur := type_porte == TypePorte.FERMEE_INTERIEUR
    if Engine.is_editor_hint() or _ouverte or (type_porte != TypePorte.NORMALE and not de_l_interieur) or distance_ouverture_ennemi <= 0.0:
        return
    var a := to_global(Vector3.ZERO)
    var b := to_global(Vector3(largeur, 0.0, 0.0))
    for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
        if ennemi.get(&"_etat") == 4 or ennemi.get(&"_dort") == true:
            continue
        var pos: Vector3 = ennemi.global_position
        # Fermée de l'intérieur : seul un habitant qui court donner l'alerte l'ouvre, et seulement depuis le dedans.
        if de_l_interieur and (ennemi.get(&"_fuite") != true or to_local(pos).z < 0.0):
            continue
        if absf(pos.y - global_position.y) > hauteur * 0.5 + 0.5:
            continue
        var plat := Vector2(pos.x, pos.z)
        var proche := Geometry2D.get_closest_point_to_segment(plat, Vector2(a.x, a.z), Vector2(b.x, b.z))
        if plat.distance_to(proche) <= distance_ouverture_ennemi:
            _ouvrir()
            return


# La forme (collision) et le visuel sont créés ici à partir de la taille : un seul réglage.
# La porte secrète est un peu plus grande et plus épaisse pour cacher le contour dans le mur,
# et n'a pas de couleur propre (même aspect que le mur).
func _construire() -> void:
    if not is_inside_tree():
        return
    var secrete := type_porte == TypePorte.SECRETE
    var taille := Vector3(largeur, hauteur, epaisseur)
    var decalage_y := 0.0
    if secrete:
        taille = Vector3(largeur + 0.02, hauteur + 0.04, maxf(epaisseur, 0.3))
        decalage_y = 0.02
    if _forme == null:
        _forme = CollisionShape3D.new()
        _forme.shape = BoxShape3D.new()
        add_child(_forme)
        _visuel = CSGBox3D.new()
        add_child(_visuel)
    (_forme.shape as BoxShape3D).size = taille
    _forme.position = Vector3(largeur * 0.5, decalage_y, 0.0)
    _visuel.size = taille
    _visuel.position = Vector3(largeur * 0.5, decalage_y, 0.0)
    if secrete:
        _visuel.material = materiau_secrete
    else:
        var materiau := StandardMaterial3D.new()
        materiau.albedo_color = Color(0.45, 0.28, 0.14)
        _visuel.material = materiau
    if _etiquette != null:
        _placer_etiquette()


# L'étiquette est au-dessus de la porte. Fermée de l'intérieur : à hauteur des yeux, du côté d'où elle s'ouvre.
func _placer_etiquette() -> void:
    if type_porte == TypePorte.FERMEE_INTERIEUR:
        _etiquette.position = Vector3(largeur * 0.5, 0.0, 1.0)
    else:
        _etiquette.position = Vector3(largeur * 0.5, hauteur * 0.5 + 0.35, 0.0)


# Dans l'éditeur seulement : une étiquette au-dessus de la porte rappelle son type.
func _mettre_a_jour_etiquette() -> void:
    if not Engine.is_editor_hint() or not is_inside_tree():
        return
    if _etiquette == null:
        _etiquette = Label3D.new()
        _etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        _etiquette.no_depth_test = true
        _etiquette.font_size = 48
        _etiquette.pixel_size = 0.01
        add_child(_etiquette)
    _placer_etiquette()
    match type_porte:
        TypePorte.NORMALE:
            _etiquette.text = ""
        TypePorte.INTERRUPTEUR:
            _etiquette.text = "Porte interrupteur : %s" % identifiant
        TypePorte.CLE:
            _etiquette.text = "Porte clé : %s" % identifiant
        TypePorte.SECRETE:
            _etiquette.text = "Porte secrète"
        TypePorte.FERMEE_INTERIEUR:
            _etiquette.text = "S'ouvre d'ici"


# Porte fermée de l'intérieur : le joueur est-il du bon côté (+Z de la porte) ?
func _joueur_dedans() -> bool:
    var joueur := get_tree().get_first_node_in_group(&"joueur") as Node3D
    return joueur != null and to_local(joueur.global_position).z > 0.0


# Texte affiché au joueur quand il la regarde. Vide = pas d'interaction possible.
func texte_interaction() -> String:
    if _ouverte:
        return ""
    match type_porte:
        TypePorte.NORMALE:
            return "Ouvrir la porte"
        TypePorte.INTERRUPTEUR:
            return "Porte fermée"
        TypePorte.CLE:
            var joueur := get_tree().get_first_node_in_group(&"joueur")
            if joueur != null and joueur.has_method(&"possede_cle") and joueur.call(&"possede_cle", identifiant):
                return "Ouvrir avec la clé %s" % identifiant
            return "Porte verrouillée"
        TypePorte.FERMEE_INTERIEUR:
            return "Ouvrir la porte" if _joueur_dedans() else "Porte fermée"
    return ""


# Message affiché à l'écran quand on regarde la porte : seulement pour dire pourquoi elle ne s'ouvre pas à la main.
func message_interaction() -> String:
    if _ouverte:
        return ""
    match type_porte:
        TypePorte.INTERRUPTEUR:
            return "Bloqué par un mécanisme"
        TypePorte.CLE:
            var joueur := get_tree().get_first_node_in_group(&"joueur")
            if joueur != null and joueur.has_method(&"possede_cle") and joueur.call(&"possede_cle", identifiant):
                return ""
            return "Verrouillée par une clé"
        TypePorte.FERMEE_INTERIEUR:
            return "" if _joueur_dedans() else "Fermée de l'intérieur"
    return ""


# La porte secrète n'affiche rien, mais réagit quand même à la touche d'interaction.
func interaction_cachee() -> bool:
    return type_porte == TypePorte.SECRETE and not _ouverte


func interagir(joueur: Node) -> void:
    if _ouverte:
        return
    match type_porte:
        TypePorte.NORMALE:
            _ouvrir()
        TypePorte.INTERRUPTEUR:
            _dire(joueur, "Rien ne bouge. Un mécanisme doit l'ouvrir.")
        TypePorte.CLE:
            if joueur.has_method(&"utiliser_cle") and joueur.call(&"utiliser_cle", identifiant):
                _dire(joueur, "Clé %s utilisée" % identifiant)
                _ouvrir()
                if joueur.has_method(&"gagner_xp_action"):
                    joueur.call(&"gagner_xp_action", &"xp_porte")
            else:
                _dire(joueur, "Verrouillée. Il faut la clé %s." % identifiant)
        TypePorte.SECRETE:
            _dire(joueur, "Un passage s'ouvre...")
            _ouvrir()
            if joueur.has_method(&"gagner_xp_action"):
                joueur.call(&"gagner_xp_action", &"xp_porte_secrete")
        TypePorte.FERMEE_INTERIEUR:
            if _joueur_dedans():
                _ouvrir()
            else:
                _dire(joueur, "Fermée de l'intérieur. Il faut passer par l'autre côté.")


# Appelée par l'interrupteur de même identifiant.
func ouvrir_par_interrupteur(id_interrupteur: String) -> bool:
    if type_porte != TypePorte.INTERRUPTEUR or id_interrupteur != identifiant or _ouverte:
        return false
    _ouvrir()
    return true


func _dire(joueur: Node, texte: String) -> void:
    if joueur != null and joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", texte)


func _ouvrir() -> void:
    _ouverte = true
    # Ouverte, la porte n'a plus de collision : elle ne gêne ni le joueur ni les ennemis (ni leur vue).
    # La porte secrète garde la sienne pendant qu'elle s'enfonce.
    if type_porte != TypePorte.SECRETE and _forme != null:
        _forme.set_deferred("disabled", true)
    var tween := create_tween()
    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)
    if type_porte == TypePorte.SECRETE:
        tween.tween_property(self, "position:y", position.y - profondeur_secrete, duree_secrete)
    else:
        # L'angle s'ajoute à l'orientation de la porte (une porte tournée dans le niveau s'ouvre bien de tout son angle).
        tween.tween_property(self, "rotation_degrees:y", rotation_degrees.y + angle_ouverture, duree_ouverture)
