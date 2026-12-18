@tool
extends Area3D

# Un équipement posé dans le niveau. On le vise et on appuie sur la touche d'interaction pour le
# ramasser : la compétence correspondante se débloque (voir « Équipements » dans le joueur).

enum Type { EPEE, GRIFFE, ARBALETE, GRAPPIN, LUNETTES, BOTTES, PLANEUR, DOUBLE_SAUT, PICKPOCKET }

const NOMS := ["Épée", "Griffe", "Arbalète", "Grappin", "Lunettes de vision", "Bottes de sept lieues", "Planeur", "Double saut", "Pickpocket"]

## Quel équipement est posé ici. Le joueur débloque la compétence correspondante en le ramassant.
@export var type_equipement := Type.EPEE:
    set(valeur):
        type_equipement = valeur
        _construire_visuel()

## Épée et griffe seulement : la pièce d'arme donnée avec la compétence. Vide = la pièce de base du joueur. Elle s'équipe toute seule si l'emplacement d'arme est vide.
@export var piece: PieceEquipement = null

## Une note de tutoriel peut s'afficher juste après avoir ramassé l'équipement, sans que le joueur reprenne la main entre les deux. Vide = pas de note.
@export_group("Note liée")
@export var note_titre := ""
@export_multiline var note_texte := ""
@export_group("")

var _visuel: Node3D


func _ready() -> void:
    if not Engine.is_editor_hint() and not decor:
        add_to_group(&"interactif")
    var forme := CollisionShape3D.new()
    var sphere := SphereShape3D.new()
    sphere.radius = 0.5
    forme.shape = sphere
    forme.position.y = 0.15
    add_child(forme)
    if not Engine.is_editor_hint() and not decor:
        _poser_au_sol.call_deferred()
        load("res://scripts/lueur_objet.gd").ajouter(self)
    _construire_visuel()


func _construire_visuel() -> void:
    if not is_inside_tree():
        return
    if _visuel != null:
        _visuel.queue_free()
    _visuel = Node3D.new()
    add_child(_visuel)
    var acier := _materiau(Color(0.75, 0.78, 0.82))
    var bois := _materiau(Color(0.45, 0.3, 0.15))
    var sombre := _materiau(Color(0.25, 0.25, 0.28))
    # Posé à plat sur le sol (épée, griffe, grappin, lunettes : couchés ; l'arbalète l'est déjà).
    var hauteur_pose := 0.04
    match type_equipement:
        Type.EPEE:
            _visuel.rotation_degrees.x = 90.0
            hauteur_pose = 0.03
        Type.GRIFFE:
            _visuel.rotation_degrees.x = 90.0
            hauteur_pose = 0.025
        Type.GRAPPIN:
            hauteur_pose = 0.07
        Type.LUNETTES:
            _visuel.rotation_degrees.x = 90.0
            hauteur_pose = 0.02
        Type.BOTTES:
            hauteur_pose = 0.1
        Type.PLANEUR:
            hauteur_pose = 0.05
        Type.DOUBLE_SAUT:
            hauteur_pose = 0.05
        Type.PICKPOCKET:
            hauteur_pose = 0.05
    _visuel.position.y = hauteur_pose
    match type_equipement:
        Type.EPEE:
            _boite(Vector3(0.07, 0.75, 0.02), Vector3(0.0, 0.1, 0.0), acier)
            _boite(Vector3(0.3, 0.05, 0.05), Vector3(0.0, -0.28, 0.0), sombre)
            _boite(Vector3(0.06, 0.2, 0.06), Vector3(0.0, -0.4, 0.0), bois)
        Type.GRIFFE:
            # Gant à lames : quatre lames d'acier fines et courbes sur des plaques de cuir, dos de gant en toile.
            var lame := _materiau(Color(0.72, 0.74, 0.8))
            var cuir := _materiau(Color(0.33, 0.19, 0.1))
            var xs := [-0.066, -0.022, 0.022, 0.066]
            for i in 4:
                var xt: float = xs[i]
                var xb := xt * 0.7
                var yt := 0.22 if (i == 1 or i == 2) else 0.19
                var precedent := Vector3(xt, yt, 0.07)
                for etape in range(1, 5):
                    var t := etape / 4.0
                    var p := Vector3(lerpf(xt, xb, t), lerpf(yt, 0.04, t), 0.07 * (1.0 - pow(t, 0.6)))
                    _segment(precedent, p, lerpf(0.009, 0.02, t), lame)
                    precedent = p
                _boite(Vector3(0.036, 0.11, 0.014), Vector3(xb, -0.02, 0.0), cuir)
        Type.ARBALETE:
            _boite(Vector3(0.07, 0.08, 0.55), Vector3(0.0, 0.0, 0.0), bois)
            _boite(Vector3(0.55, 0.04, 0.05), Vector3(0.0, 0.03, -0.2), sombre)
            _boite(Vector3(0.03, 0.03, 0.4), Vector3(0.0, 0.07, -0.05), acier)
        Type.GRAPPIN:
            var corps := CSGCylinder3D.new()
            corps.radius = 0.07
            corps.height = 0.3
            corps.rotation_degrees.x = 90.0
            corps.material = sombre
            _visuel.add_child(corps)
            _boite(Vector3(0.05, 0.05, 0.18), Vector3(0.0, 0.0, -0.22), acier)
            _boite(Vector3(0.12, 0.04, 0.04), Vector3(0.0, 0.0, -0.32), acier)
        Type.LUNETTES:
            var verre := _materiau(Color(0.55, 0.4, 1.0))
            for cote in [-1.0, 1.0]:
                var anneau := CSGTorus3D.new()
                anneau.inner_radius = 0.07
                anneau.outer_radius = 0.11
                anneau.rotation_degrees.x = 90.0
                anneau.position = Vector3(cote * 0.13, 0.0, 0.0)
                anneau.material = verre
                _visuel.add_child(anneau)
            _boite(Vector3(0.1, 0.03, 0.03), Vector3(0.0, 0.0, 0.0), sombre)
        Type.BOTTES:
            var cuir := _materiau(Color(0.5, 0.3, 0.15))
            var or_ := _materiau(Color(0.9, 0.75, 0.25))
            for cote in [-1.0, 1.0]:
                _boite(Vector3(0.12, 0.2, 0.12), Vector3(cote * 0.12, 0.1, 0.03), cuir)
                _boite(Vector3(0.13, 0.07, 0.28), Vector3(cote * 0.12, 0.0, -0.04), cuir)
                _boite(Vector3(0.14, 0.03, 0.14), Vector3(cote * 0.12, 0.2, 0.03), or_)
        Type.PLANEUR:
            # Une voile de toile tendue sur deux baguettes en bois, posée à plat.
            var toile := _materiau(Color(0.85, 0.8, 0.65))
            _boite(Vector3(0.7, 0.01, 0.4), Vector3(0.0, 0.0, 0.0), toile)
            _boite(Vector3(0.72, 0.03, 0.03), Vector3(0.0, 0.015, -0.2), bois)
            _boite(Vector3(0.03, 0.03, 0.42), Vector3(0.0, 0.015, 0.0), bois)
        Type.DOUBLE_SAUT:
            # Un ressort : une pile de petits anneaux métalliques, avec un plateau en haut.
            var metal := _materiau(Color(0.8, 0.82, 0.88))
            var or_ := _materiau(Color(0.9, 0.75, 0.25))
            for i in 5:
                _boite(Vector3(0.2, 0.03, 0.2), Vector3(0.0, 0.03 + i * 0.07, 0.0), metal)
            _boite(Vector3(0.28, 0.04, 0.28), Vector3(0.0, 0.4, 0.0), or_)
        Type.PICKPOCKET:
            # Une petite bourse de cuir fermée par un lien, avec une pièce à côté.
            var cuir := _materiau(Color(0.4, 0.27, 0.15))
            var or_ := _materiau(Color(0.9, 0.75, 0.25))
            _boite(Vector3(0.22, 0.2, 0.18), Vector3(0.0, 0.1, 0.0), cuir)
            _boite(Vector3(0.12, 0.05, 0.1), Vector3(0.0, 0.225, 0.0), cuir)
            _boite(Vector3(0.14, 0.02, 0.02), Vector3(0.0, 0.19, 0.095), bois)
            _boite(Vector3(0.06, 0.01, 0.06), Vector3(0.2, 0.005, 0.05), or_)
    if Engine.is_editor_hint():
        var etiquette := Label3D.new()
        etiquette.text = "Équipement : %s" % NOMS[type_equipement]
        etiquette.pixel_size = 0.004
        etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        etiquette.position = Vector3(0.0, 0.7, 0.0)
        _visuel.add_child(etiquette)


func _boite(taille: Vector3, position_: Vector3, materiau: StandardMaterial3D) -> void:
    var boite := CSGBox3D.new()
    boite.size = taille
    boite.position = position_
    boite.material = materiau
    _visuel.add_child(boite)


# Une boîte fine qui relie deux points : sert à dessiner une serre courbe en deux morceaux.
func _segment(a: Vector3, b: Vector3, epaisseur: float, materiau: StandardMaterial3D) -> void:
    var boite := CSGBox3D.new()
    boite.size = Vector3(epaisseur, a.distance_to(b), epaisseur)
    boite.position = (a + b) * 0.5
    # La boîte est longue sur Y : on aligne son axe Y sur la direction a > b.
    var direction := (b - a).normalized()
    var axe := Vector3.UP.cross(direction)
    if axe.length() > 0.0001:
        boite.basis = Basis(axe.normalized(), Vector3.UP.angle_to(direction))
    boite.material = materiau
    _visuel.add_child(boite)


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau



func texte_interaction() -> String:
    return "Ramasser : %s" % NOMS[type_equipement]


func interagir(joueur: Node) -> void:
    if joueur.has_method(&"ouvrir_focus"):
        joueur.call(&"ouvrir_focus", self)
    else:
        confirmer_focus(joueur)


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    return NOMS[type_equipement]


func focus_cacher(cache: bool) -> void:
    visible = not cache


func taille_focus() -> float:
    return [0.95, 0.4, 0.55, 0.5, 0.35, 0.6, 0.8][type_equipement]


func creer_visuel_focus() -> Node3D:
    var script: GDScript = get_script()
    var copie = script.new()
    copie.decor = true
    copie.type_equipement = type_equipement
    return copie


func confirmer_focus(joueur: Node) -> void:
    if joueur.has_method(&"recuperer_equipement") and joueur.call(&"recuperer_equipement", int(type_equipement), piece):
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
