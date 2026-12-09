@tool
extends Area3D

# Un receleur : un personnage qui rachète le butin de certaines catégories. On le vise de près et on appuie
# sur la touche d'interaction : le bandeau de dialogue s'ouvre avec l'offre « Tout vendre ». Il ne bouge pas.
# Les autres catégories restent dans le sac. Sa collection (quête) viendra dans une brique suivante.

## Nom affiché dans le bandeau.
@export var nom := "Le receleur"
## Catégories de butin qu'il rachète (voir l'onglet Familles du Sheet : Bijoux, Valeurs et métaux, Objets personnels, Vaisselle et argenterie, Décoration, Religieux, Jeux et loisirs, Livres et art, Textiles de luxe, Honneurs).
@export var categories_achetees := PackedStringArray(["Bijoux", "Valeurs et métaux"])
## Part de la valeur qu'il paie (1.0 = la valeur entière, 0.7 = 70 %).
@export_range(0.1, 2.0, 0.05) var taux := 1.0
## Ce qu'il dit en t'accueillant. Vide = il va directement à l'offre.
@export_multiline var accueil := "Montre-moi ce que tu as. Pas de questions."
## Ce qu'il dit quand tu pars.
@export var au_revoir := "Reviens quand tu veux."

const COULEUR_MANTEAU := Color(0.2, 0.15, 0.12)
const COULEUR_PEAU := Color(0.85, 0.7, 0.58)


func _ready() -> void:
    if not Engine.is_editor_hint():
        add_to_group(&"interactif")
        _poser_au_sol.call_deferred()
    var forme := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.4
    capsule.height = 1.7
    forme.shape = capsule
    forme.position.y = 0.85
    add_child(forme)
    _construire_visuel()


# Une silhouette simple : un long manteau, une tête et un chapeau haut de forme (en attendant un vrai modèle).
func _construire_visuel() -> void:
    var manteau_materiau := StandardMaterial3D.new()
    manteau_materiau.albedo_color = COULEUR_MANTEAU
    var peau_materiau := StandardMaterial3D.new()
    peau_materiau.albedo_color = COULEUR_PEAU
    var manteau := CSGCylinder3D.new()
    manteau.radius = 0.3
    manteau.height = 1.4
    manteau.position.y = 0.7
    manteau.material = manteau_materiau
    add_child(manteau)
    var tete := CSGSphere3D.new()
    tete.radius = 0.17
    tete.position.y = 1.55
    tete.material = peau_materiau
    add_child(tete)
    var bord := CSGCylinder3D.new()
    bord.radius = 0.26
    bord.height = 0.03
    bord.position.y = 1.7
    bord.material = manteau_materiau
    add_child(bord)
    var haut := CSGCylinder3D.new()
    haut.radius = 0.15
    haut.height = 0.25
    haut.position.y = 1.83
    haut.material = manteau_materiau
    add_child(haut)


func texte_interaction() -> String:
    return "Parler : %s" % nom


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_commerce"):
        joueur.call(&"ouvrir_commerce", self, nom, accueil, categories_achetees, taux, au_revoir)


# Le bandeau de dialogue vérifie que le personnage est toujours là.
func est_vivant() -> bool:
    return true


func fin_dialogue() -> void:
    pass


# Il est posé sur le sol, immobile : au lancement, il descend jusqu'au sol sous lui.
func _poser_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y
