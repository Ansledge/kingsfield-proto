@tool
extends Area3D

# Un objet de soin posé dans le niveau. On le regarde de près et on appuie sur la touche
# d'interaction pour le ramasser (il rejoint le sac du joueur).

# Doit rester dans le même ordre que les noms dans joueur.gd (NOMS_OBJETS).
enum TypeObjet { PETITE_POTION, GRANDE_POTION, POTION_MAGIE }

@export var type_objet: TypeObjet = TypeObjet.PETITE_POTION:
    set(valeur):
        type_objet = valeur
        _construire_visuel()
## Une note de tutoriel peut s'afficher juste après avoir ramassé la potion, sans que le joueur reprenne la main entre les deux. Vide = pas de note.
@export_group("Note liée")
@export var note_titre := ""
@export_multiline var note_texte := ""
@export_group("")
# Utilisé par les coffres : la fiole est juste montrée (pas ramassable toute seule).
var visuel_seulement := false

const NOMS := ["petite potion", "grande potion", "potion de magie"]
const COULEURS := [Color(0.9, 0.35, 0.4), Color(0.85, 0.1, 0.15), Color(0.5, 0.4, 1.0)]
const TAILLES := [0.14, 0.2, 0.16]

var _visuel: Node3D


func _ready() -> void:
    if not visuel_seulement:
        if not Engine.is_editor_hint():
            add_to_group(&"interactif")
        var forme := CollisionShape3D.new()
        var sphere := SphereShape3D.new()
        sphere.radius = 0.4
        forme.shape = sphere
        forme.position.y = 0.15
        add_child(forme)
        if not Engine.is_editor_hint() and not decor:
            _poser_au_sol.call_deferred()
            load("res://scripts/lueur_objet.gd").ajouter(self)
    _construire_visuel()


# La fiole est visible aussi dans l'éditeur, et change quand on change le type de potion.
func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    var taille: float = TAILLES[type_objet]
    _visuel = Node3D.new()
    add_child(_visuel)
    # La fiole est couchée sur le côté, posée sur le sol.
    _visuel.rotation_degrees.z = 90.0
    _visuel.position.y = taille
    # Une fiole : un corps rond et un petit goulot clair.
    var corps := CSGSphere3D.new()
    corps.radius = taille
    corps.material = _materiau(COULEURS[type_objet])
    _visuel.add_child(corps)
    var goulot := CSGCylinder3D.new()
    goulot.radius = taille * 0.35
    goulot.height = taille * 1.1
    goulot.position = Vector3(0.0, taille * 1.2, 0.0)
    goulot.material = _materiau(Color(0.85, 0.85, 0.9))
    _visuel.add_child(goulot)


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau



func texte_interaction() -> String:
    return "Ramasser : %s" % NOMS[type_objet]


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    return NOMS[type_objet].substr(0, 1).to_upper() + NOMS[type_objet].substr(1)


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return [0.38, 0.55, 0.44][type_objet]


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.visuel_seulement = true
    copie.type_objet = type_objet
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"ramasser_objet") and joueur.call(&"ramasser_objet", int(type_objet)):
        if joueur.has_method(&"notifier"):
            joueur.call(&"notifier", "Obtenu : %s" % nom_focus())
        # Une note est liée : elle s'ouvre tout de suite, le joueur ne reprend pas la main entre les deux.
        if note_texte.strip_edges() != "":
            var note = load("res://scripts/note.gd").new()
            note.decor = true
            note.autonome = true
            note.titre = note_titre
            note.texte = note_texte
            get_tree().current_scene.add_child(note)
            note.call(&"lire_directement", joueur)
        queue_free()
    elif joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", "Sac plein")


## Sert aux coffres : l'objet est juste montré dans le coffre (pas de pose au sol).
var decor := false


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
