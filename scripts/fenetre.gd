@tool
extends AnimatableBody3D

# Fenêtre à charnière. Le point d'origine du nœud est la charnière (à gauche), à mi-hauteur.
# Le côté +Z de la fenêtre est l'intérieur de la maison.
# Deux modes (réglage « Mode ») :
# - Simple : on appuie sur la touche d'interaction, elle s'ouvre (de l'intérieur comme de l'extérieur).
# - Verrouillée de l'intérieur : on ne peut l'ouvrir que depuis l'intérieur. De l'extérieur, il faut la casser.
# - Barreaux indestructibles : des barreaux fixes. On voit à travers mais on ne passe pas. Elle ne s'ouvre pas et ne se casse pas.
# On peut toujours casser les deux autres modes, d'un coup d'épée ou d'un carreau d'arbalète : la vitre éclate et ça fait du bruit
# (les ennemis calmes à portée viennent voir). Une fenêtre ouverte ou cassée ne gêne plus le passage.

enum Mode { SIMPLE, VERROUILLEE, BARREAUX }
enum Etat { FERMEE, OUVERTE, CASSEE }

@export var mode: Mode = Mode.SIMPLE:
    set(valeur):
        mode = valeur
        _construire()
        _mettre_a_jour_etiquette()
## Taille de la fenêtre (mètres) : la charnière est à gauche, la fenêtre s'étend vers sa droite.
@export_range(0.3, 10.0, 0.1) var largeur := 1.2:
    set(valeur):
        largeur = valeur
        _construire()
@export_range(0.3, 10.0, 0.1) var hauteur := 1.4:
    set(valeur):
        hauteur = valeur
        _construire()
@export_range(10.0, 170.0, 1.0) var angle_ouverture := 90.0
@export_range(0.1, 5.0, 0.1) var duree_ouverture := 0.7
## Distance (mètres) à laquelle les ennemis entendent la vitre se briser.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_casse := 16.0

var _etat := Etat.FERMEE
var _forme: CollisionShape3D
var _visuel: CSGBox3D
var _etiquette: Label3D


func _ready() -> void:
    _construire()
    _mettre_a_jour_etiquette()
    if Engine.is_editor_hint():
        return
    add_to_group(&"fenetres")


# La forme (collision) et le visuel (vitre bleutée) sont créés ici à partir de la taille.
func _construire() -> void:
    if not is_inside_tree():
        return
    var taille := Vector3(largeur, hauteur, 0.06)
    if _forme == null:
        _forme = CollisionShape3D.new()
        _forme.shape = BoxShape3D.new()
        add_child(_forme)
        _visuel = CSGBox3D.new()
        var materiau := StandardMaterial3D.new()
        materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        materiau.albedo_color = Color(0.6, 0.8, 1.0, 0.35)
        _visuel.material = materiau
        add_child(_visuel)
    (_forme.shape as BoxShape3D).size = taille
    _forme.position = Vector3(largeur * 0.5, 0.0, 0.0)
    _visuel.size = taille
    _visuel.position = Vector3(largeur * 0.5, 0.0, 0.0)
    # Barreaux : pas de vitre, mais des barreaux. La collision reste pleine : on voit à travers, on ne passe pas.
    if _etat != Etat.CASSEE:
        _visuel.visible = mode != Mode.BARREAUX
    _construire_barreaux(mode == Mode.BARREAUX)
    if _etiquette != null:
        _etiquette.position = Vector3(largeur * 0.5, hauteur * 0.5 + 0.3, 0.0)


# Les barreaux (visuel seulement) : des barres verticales serrées entre deux traverses.
func _construire_barreaux(actif: bool) -> void:
    var ancien := get_node_or_null("Barreaux")
    if ancien != null:
        remove_child(ancien)
        ancien.queue_free()
    if not actif:
        return
    var conteneur := Node3D.new()
    conteneur.name = "Barreaux"
    add_child(conteneur)
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = Color(0.16, 0.16, 0.18)
    materiau.metallic = 0.6
    materiau.roughness = 0.5
    var nombre := maxi(int(round(largeur / 0.16)), 1)
    for i in range(nombre):
        var barre := CSGBox3D.new()
        barre.size = Vector3(0.035, hauteur, 0.035)
        barre.position = Vector3(largeur * (i + 0.5) / nombre, 0.0, 0.0)
        barre.material = materiau
        conteneur.add_child(barre)
    for haut in [-1.0, 1.0]:
        var traverse := CSGBox3D.new()
        traverse.size = Vector3(largeur, 0.05, 0.05)
        traverse.position = Vector3(largeur * 0.5, haut * (hauteur * 0.5 - 0.025), 0.0)
        traverse.material = materiau
        conteneur.add_child(traverse)


# Dans l'éditeur seulement : une étiquette rappelle le mode quand la fenêtre est verrouillée ou à barreaux.
func _mettre_a_jour_etiquette() -> void:
    if not Engine.is_editor_hint() or not is_inside_tree():
        return
    if _etiquette == null:
        _etiquette = Label3D.new()
        _etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        _etiquette.no_depth_test = true
        _etiquette.font_size = 40
        _etiquette.pixel_size = 0.01
        _etiquette.position = Vector3(largeur * 0.5, hauteur * 0.5 + 0.3, 0.0)
        add_child(_etiquette)
    match mode:
        Mode.VERROUILLEE:
            _etiquette.text = "Fenêtre verrouillée"
        Mode.BARREAUX:
            _etiquette.text = ""   # pas de texte pour les barreaux
        _:
            _etiquette.text = ""


# Le joueur est-il du côté intérieur (+Z de la fenêtre) ?
func _joueur_dedans() -> bool:
    var joueur := get_tree().get_first_node_in_group(&"joueur") as Node3D
    return joueur != null and to_local(joueur.global_position).z > 0.0


# Texte affiché au joueur quand il la regarde. Vide = pas d'interaction possible.
func texte_interaction() -> String:
    if _etat != Etat.FERMEE or mode == Mode.BARREAUX:
        return ""
    if mode == Mode.VERROUILLEE and not _joueur_dedans():
        return "Fenêtre verrouillée"
    return "Ouvrir la fenêtre"


func message_interaction() -> String:
    if _etat == Etat.FERMEE and mode == Mode.VERROUILLEE and not _joueur_dedans():
        return "Verrouillée de l'intérieur"
    return ""


func interagir(joueur: Node) -> void:
    if _etat != Etat.FERMEE or mode == Mode.BARREAUX:
        return
    if mode == Mode.VERROUILLEE and not _joueur_dedans():
        if joueur != null and joueur.has_method(&"annoncer"):
            joueur.call(&"annoncer", "Verrouillée de l'intérieur. Il faut la briser.")
        return
    _ouvrir()


func _ouvrir() -> void:
    _etat = Etat.OUVERTE
    # Ouverte, la fenêtre n'a plus de collision : elle ne gêne ni le joueur ni les ennemis.
    if _forme != null:
        _forme.set_deferred("disabled", true)
    var tween := create_tween()
    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)
    # Elle s'ouvre vers l'intérieur de la maison.
    tween.tween_property(self, "rotation_degrees:y", rotation_degrees.y - angle_ouverture, duree_ouverture)


# Un coup d'épée ou un carreau d'arbalète casse la vitre (même appel que pour un ennemi).
func prendre_coup(_direction: Vector3, _degats: int = 1) -> void:
    if Engine.is_editor_hint() or _etat != Etat.FERMEE or mode == Mode.BARREAUX:
        return   # les barreaux sont indestructibles
    _etat = Etat.CASSEE
    if _forme != null:
        _forme.set_deferred("disabled", true)
    if _visuel != null:
        _visuel.visible = false
    var joueur := get_tree().get_first_node_in_group(&"joueur")
    if joueur != null and joueur.has_method(&"bruit_en"):
        joueur.call(&"bruit_en", to_global(Vector3(largeur * 0.5, 0.0, 0.0)), rayon_bruit_casse, "vitre brisée")
