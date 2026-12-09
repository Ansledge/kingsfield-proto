@tool
extends Area3D

# Un objet de valeur posé dans le niveau (bijou, argenterie, tableau...). On le ramasse vite, sans pause :
# il rejoint le sac de butin du joueur, qui pourra le vendre à un receleur. Les objets uniques sont
# montrés en grand avant d'être pris. Peut aussi être mis dans un coffre ou dans la poche d'un ennemi.

enum Rarete { CAMELOTE, BON_MARCHE, PRECIEUX, INESTIMABLE, UNIQUE }

## Nom affiché (par exemple « Collier en argent »).
@export var nom := "Collier en argent":
    set(valeur):
        nom = valeur
        _construire_visuel()
## Catégorie (Bijoux, Vaisselle et argenterie, Livres et art, Religieux...). Sert à choisir le receleur.
@export var categorie := "Bijoux":
    set(valeur):
        categorie = valeur
        _construire_visuel()
## Rareté : donne la couleur et la valeur de base.
@export var rarete: Rarete = Rarete.BON_MARCHE:
    set(valeur):
        rarete = valeur
        _construire_visuel()
## Valeur en francs. 0 = la valeur de base de la rareté.
@export var valeur_perso := 0

## Valeurs de base par rareté (provisoires, voir l'onglet Barème du Sheet).
const VALEURS := [6, 30, 120, 600, 6000]
const NOMS_RARETE := ["Camelote", "Bon marché", "Précieux", "Inestimable", "Unique"]
const COULEURS := [
    Color(0.62, 0.6, 0.58), Color(0.85, 0.88, 0.92), Color(0.95, 0.75, 0.2),
    Color(0.45, 0.85, 1.0), Color(0.85, 0.4, 1.0),
]

## Sert aux coffres et aux corps : l'objet est juste montré (pas de pose au sol).
var decor := false
## Sert aux coffres et aux meubles : l'objet est sorti du contenant, il se ramasse sur place (pas de pose au sol, petite zone).
var sur_place := false

var _visuel: Node3D


func _ready() -> void:
    if not Engine.is_editor_hint() and not decor:
        add_to_group(&"interactif")
    var forme := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.16 if sur_place else 0.4
    forme.shape = sphere
    forme.position.y = 0.15
    add_child(forme)
    if not Engine.is_editor_hint() and not decor:
        if not sur_place:
            _poser_au_sol.call_deferred()
        load("res://scripts/lueur_objet.gd").ajouter(self, COULEURS[rarete])
    _construire_visuel()


# Les objets uniques sont montrés en grand ; les autres se prennent tout de suite.
func est_instantane() -> bool:
    return rarete != Rarete.UNIQUE


func valeur() -> int:
    return valeur_perso if valeur_perso > 0 else int(VALEURS[rarete])


# Une petite forme colorée selon la rareté (en attendant de vrais modèles) : anneau pour les bijoux,
# bol pour la vaisselle, plaque pour les livres et l'art, petit coffret pour le reste.
func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    _visuel = Node3D.new()
    add_child(_visuel)
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = COULEURS[rarete]
    materiau.metallic = 0.7
    materiau.roughness = 0.35
    var forme: CSGPrimitive3D
    if categorie == "Bijoux":
        var anneau := CSGTorus3D.new()
        anneau.inner_radius = 0.05
        anneau.outer_radius = 0.1
        anneau.position.y = 0.1
        anneau.rotation_degrees.x = 90.0
        forme = anneau
    elif categorie == "Vaisselle et argenterie":
        var bol := CSGCylinder3D.new()
        bol.radius = 0.12
        bol.height = 0.1
        bol.position.y = 0.05
        forme = bol
    elif categorie == "Livres et art":
        var plaque := CSGBox3D.new()
        plaque.size = Vector3(0.28, 0.04, 0.2)
        plaque.position.y = 0.02
        forme = plaque
    else:
        var coffret := CSGBox3D.new()
        coffret.size = Vector3(0.16, 0.14, 0.12)
        coffret.position.y = 0.07
        forme = coffret
    forme.material = materiau
    _visuel.add_child(forme)


func texte_interaction() -> String:
    return "Ramasser : %s" % nom


func interagir(joueur: Node) -> void:
    # Un objet unique est montré en grand ; les autres se ramassent tout de suite.
    if rarete == Rarete.UNIQUE and joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    return nom


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return 0.45


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.nom = nom
    copie.categorie = categorie
    copie.rarete = rarete
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"ramasser_butin"):
        joueur.call(&"ramasser_butin", nom, categorie, int(rarete), valeur())
    queue_free()


# L'objet est posé sur le sol, immobile : au lancement, il descend jusqu'au sol sous lui.
func _poser_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y
