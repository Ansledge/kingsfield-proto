@tool
extends StaticBody3D

# Un coffre fermé, avec un couvercle qui s'ouvre. On le regarde de près et on appuie sur la touche
# d'interaction : il s'ouvre une seule fois et donne son contenu au joueur : potions, équipement
# (qui débloque une compétence), paquet de carreaux ou clé. Tout ce qu'on peut ramasser dans le niveau
# peut être mis dans un coffre.

# Doit rester dans le même ordre que dans objet_soin.gd et joueur.gd.
enum TypeObjet { PETITE_POTION, GRANDE_POTION, POTION_MAGIE }
enum Contenu { POTION, EQUIPEMENT, CARREAUX, CLE, PIECE, BUTIN, MONNAIE }

## Ce que contient le coffre : une potion, un équipement (débloque une compétence), un paquet de carreaux ou une clé.
@export var contenu: Contenu = Contenu.POTION:
    set(valeur):
        contenu = valeur
        _mettre_a_jour_etiquette()
        notify_property_list_changed()
## Quel équipement le coffre contient (si le contenu est un équipement).
@export_enum("Épée", "Couteau", "Arbalète", "Grappin", "Lunettes de vision", "Bottes de sept lieues", "Planeur", "Double saut", "Pickpocket") var type_equipement := 0:
    set(valeur):
        type_equipement = valeur
        _mettre_a_jour_etiquette()
## Places ajoutées au carquois (si le contenu est un paquet de carreaux).
@export_range(1, 10, 1) var places_carquois := 1:
    set(valeur):
        places_carquois = valeur
        _mettre_a_jour_etiquette()
## Identifiant de la clé (si le contenu est une clé) : rouge, bleu, vert ou jaune, comme la porte à ouvrir.
@export var identifiant_cle := "rouge":
    set(valeur):
        identifiant_cle = valeur
        _mettre_a_jour_etiquette()

## La pièce d'équipement que contient le coffre (si le contenu est une pièce). Elle entre dans le sac du joueur.
@export var piece: PieceEquipement:
    set(valeur):
        piece = valeur
        _mettre_a_jour_etiquette()

## Butin : tout ce que contient le coffre (si le contenu est un butin). Plusieurs lignes possibles : objets ou argent.
@export var lot: Array[LigneButin] = []:
    set(valeur):
        lot = valeur
        _mettre_a_jour_etiquette()
## Argent : la somme en francs (si le contenu est de l'argent).
@export_range(1, 10000, 1) var argent_montant := 20:
    set(valeur):
        argent_montant = valeur
        _mettre_a_jour_etiquette()

@export var type_objet: TypeObjet = TypeObjet.PETITE_POTION:
    set(valeur):
        type_objet = valeur
        _mettre_a_jour_etiquette()
@export_range(1, 10, 1) var quantite := 1:
    set(valeur):
        quantite = valeur
        _mettre_a_jour_etiquette()
@export_range(0.1, 3.0, 0.05) var duree_ouverture := 0.7
## Coché : au lancement, le coffre descend jusqu'au sol sous lui (pratique pour poser un coffre sans régler sa hauteur).
@export var poser_au_sol := false

const NOMS := ["petite potion", "grande potion", "potion de magie"]
const NOMS_EQUIPEMENTS := ["épée", "couteau", "arbalète", "grappin", "lunettes de vision", "bottes de sept lieues", "planeur", "double saut", "pickpocket"]
const ANGLE_OUVERT := 110.0

var _ouvert := false
var _pret := false
var _restant := 0
var _visuels_lot: Array[Node3D] = []
var _prise_en_cours := false
var _objet_visible: Node3D
var _pivot_couvercle := Node3D.new()
var _etiquette: Label3D


func _ready() -> void:
    if not Engine.is_editor_hint():
        add_to_group(&"interactif")
        if poser_au_sol:
            _descendre_au_sol.call_deferred()

    _construire_visuel()

    # Dans l'éditeur seulement : un texte au-dessus du coffre rappelle son contenu.
    if Engine.is_editor_hint():
        _etiquette = Label3D.new()
        _etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
        _etiquette.pixel_size = 0.006
        _etiquette.position = Vector3(0.0, _hauteur_etiquette(), 0.0)
        _etiquette.modulate = Color(1.0, 0.9, 0.5)
        _etiquette.outline_size = 10
        add_child(_etiquette)
        _mettre_a_jour_etiquette()


# Les petits morceaux qui changent selon le meuble (le meuble.gd les remplace).
func _hauteur_etiquette() -> float:
    return 0.8


func _titre_etiquette() -> String:
    return "Coffre"


func _texte_ouvrir() -> String:
    return "Ouvrir le coffre"


# Distance entre le centre du coffre et le sol.
func _decalage_sol() -> float:
    return 0.3


# Où apparaissent les objets du lot, au-dessus du coffre ouvert.
func _centre_lot() -> Vector3:
    return Vector3(0.0, 0.3, 0.0)


# Construit ce qu'on voit du coffre et sa forme de collision.
func _construire_visuel() -> void:
    var forme := CollisionShape3D.new()
    var boite := BoxShape3D.new()
    boite.size = Vector3(1.0, 0.6, 0.6)
    forme.shape = boite
    add_child(forme)

    var bois := _materiau(Color(0.45, 0.28, 0.12))
    var metal := _materiau(Color(0.2, 0.2, 0.22))
    var or_ := _materiau(Color(0.85, 0.7, 0.2))

    # Le bas du coffre.
    _ajouter_boite(self, Vector3(1.0, 0.4, 0.6), Vector3(0.0, -0.1, 0.0), bois)
    _ajouter_boite(self, Vector3(1.04, 0.08, 0.64), Vector3(0.0, -0.2, 0.0), metal)

    # Le couvercle tourne autour d'une charnière à l'arrière, en haut du bas du coffre.
    _pivot_couvercle.position = Vector3(0.0, 0.1, 0.3)
    add_child(_pivot_couvercle)
    _ajouter_boite(_pivot_couvercle, Vector3(1.0, 0.2, 0.6), Vector3(0.0, 0.1, -0.3), bois)
    _ajouter_boite(_pivot_couvercle, Vector3(1.04, 0.06, 0.64), Vector3(0.0, 0.1, -0.3), metal)

    # Serrure dorée sur la face avant.
    _ajouter_boite(self, Vector3(0.14, 0.16, 0.05), Vector3(0.0, 0.08, -0.31), or_)


func _descendre_au_sol() -> void:
    await get_tree().physics_frame
    if not is_inside_tree():
        return
    var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 6.0)
    requete.collide_with_areas = false
    requete.exclude = [get_rid()]
    var touche := get_world_3d().direct_space_state.intersect_ray(requete)
    if not touche.is_empty():
        global_position.y = touche.position.y + _decalage_sol()


# N'affiche dans l'inspecteur que les réglages du contenu choisi.
func _validate_property(propriete: Dictionary) -> void:
    var visible_ := true
    match propriete.name:
        &"type_objet", &"quantite":
            visible_ = contenu == Contenu.POTION
        &"type_equipement":
            visible_ = contenu == Contenu.EQUIPEMENT
        &"places_carquois":
            visible_ = contenu == Contenu.CARREAUX
        &"identifiant_cle":
            visible_ = contenu == Contenu.CLE
        &"piece":
            visible_ = contenu == Contenu.PIECE
        &"lot":
            visible_ = contenu == Contenu.BUTIN
        &"argent_montant":
            visible_ = contenu == Contenu.MONNAIE
    if not visible_:
        propriete.usage = PROPERTY_USAGE_NO_EDITOR


func _nom_contenu() -> String:
    match contenu:
        Contenu.EQUIPEMENT:
            return NOMS_EQUIPEMENTS[type_equipement]
        Contenu.CARREAUX:
            return "carreaux"
        Contenu.CLE:
            return "clé %s" % identifiant_cle
        Contenu.PIECE:
            return "pièce" if piece == null else piece.nom
        Contenu.BUTIN:
            if lot.size() == 1 and lot[0] != null:
                return ("%d F" % lot[0].argent) if lot[0].argent > 0 else lot[0].nom
            return "%d objets" % lot.size()
        Contenu.MONNAIE:
            return "%d F" % argent_montant
    return NOMS[type_objet]


func _mettre_a_jour_etiquette() -> void:
    if _etiquette == null:
        return
    var texte := _nom_contenu()
    if contenu == Contenu.POTION:
        texte = "%s x%d" % [texte, quantite]
    elif contenu == Contenu.CARREAUX:
        texte = "%s +%d" % [texte, places_carquois]
    _etiquette.text = "%s : %s" % [_titre_etiquette(), texte]


func _materiau(couleur: Color) -> StandardMaterial3D:
    var materiau := StandardMaterial3D.new()
    materiau.albedo_color = couleur
    return materiau


func _ajouter_boite(parent: Node, taille: Vector3, position_boite: Vector3, materiau: Material) -> void:
    var boite := CSGBox3D.new()
    boite.size = taille
    boite.position = position_boite
    boite.material = materiau
    parent.add_child(boite)


func texte_interaction() -> String:
    if not _ouvert:
        return _texte_ouvrir()
    if not _pret or _prise_en_cours:
        return ""
    if _reste_a_prendre():
        if contenu == Contenu.BUTIN:
            return "Prendre : %s" % _texte_lot()
        return "Prendre : %s" % _nom_contenu()
    return ""


# Première fois : le coffre s'ouvre et on voit son contenu à l'intérieur.
# Ensuite : on prend le contenu avec la même touche.
func interagir(joueur: Node) -> void:
    if not _ouvert:
        _ouvrir()
        if joueur.has_method(&"gagner_xp_action"):
            joueur.call(&"gagner_xp_action", &"xp_coffre")
    elif _pret and not _prise_en_cours and _reste_a_prendre():
        if contenu == Contenu.BUTIN:
            _prendre_lot(joueur)
        elif joueur.has_method(&"ouvrir_focus") and not _instantane():
            joueur.call(&"ouvrir_focus", self)
        else:
            _prendre(joueur)


# Une somme d'argent est prise tout de suite, sans montrer l'objet en grand.
func _instantane() -> bool:
    return contenu == Contenu.MONNAIE


func _ouvrir() -> void:
    _ouvert = true
    _restant = quantite if contenu == Contenu.POTION else 1
    var tween := _animer_ouverture()
    # L'objet apparaît quand le coffre a fini de s'ouvrir.
    tween.finished.connect(_faire_apparaitre_objet)


# Le couvercle se soulève. Renvoie l'animation (le meuble.gd la remplace par ses portes et ses tiroirs).
func _animer_ouverture() -> Tween:
    var tween := create_tween()
    tween.tween_property(_pivot_couvercle, "rotation_degrees:x", ANGLE_OUVERT, duree_ouverture) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    return tween


func _faire_apparaitre_objet() -> void:
    _pret = true
    if contenu == Contenu.BUTIN:
        _faire_apparaitre_lot()
        return
    _objet_visible = _creer_objet_visuel()
    _objet_visible.position = Vector3(0.0, 0.12, 0.0)
    add_child(_objet_visible)
    var echelle := 1.0
    if contenu == Contenu.EQUIPEMENT:
        echelle = 0.6
    elif contenu == Contenu.CARREAUX:
        echelle = 0.8
    # Petit effet de pop : l'objet grossit rapidement.
    _objet_visible.scale = Vector3.ONE * 0.01
    create_tween().tween_property(_objet_visible, "scale", Vector3.ONE * echelle, 0.25) \
            .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Butin à plusieurs lignes : tout apparaît d'un coup au-dessus du coffre, objet après objet. ---

# Construit l'objet décor d'une ligne du lot : un objet de valeur ou une pile de pièces.
func _visuel_ligne(ligne: LigneButin) -> Node3D:
    var objet: Node3D
    if ligne.argent > 0:
        objet = load("res://scripts/monnaie.gd").new()
        objet.montant = ligne.argent
    else:
        objet = load("res://scripts/butin.gd").new()
        objet.nom = ligne.nom
        objet.categorie = ligne.categorie
        objet.rarete = ligne.rarete
        objet.valeur_perso = ligne.valeur
    objet.decor = true
    objet.collision_layer = 0
    objet.collision_mask = 0
    return objet


func _faire_apparaitre_lot() -> void:
    var lignes: Array[LigneButin] = []
    for ligne in lot:
        if ligne != null:
            lignes.append(ligne)
    for i in lignes.size():
        var visuel := _visuel_ligne(lignes[i])
        visuel.position = _centre_lot() + Vector3((i - (lignes.size() - 1) / 2.0) * 0.32, 0.0, 0.0)
        add_child(visuel)
        _visuels_lot.append(visuel)
        visuel.scale = Vector3.ONE * 0.01
        var tween := create_tween()
        tween.tween_interval(0.14 * i)
        tween.tween_property(visuel, "scale", Vector3.ONE * 0.8, 0.25) \
                .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Les objets du lot qui sont encore dans le coffre.
func _restants_lot() -> Array[Node3D]:
    var restants: Array[Node3D] = []
    for visuel in _visuels_lot:
        if is_instance_valid(visuel) and not visuel.is_queued_for_deletion():
            restants.append(visuel)
    return restants


func _reste_a_prendre() -> bool:
    if contenu == Contenu.BUTIN:
        return not _restants_lot().is_empty()
    return _restant > 0


func _texte_lot() -> String:
    var restants := _restants_lot()
    if restants.size() == 1:
        return str(restants[0].call(&"nom_focus"))
    return "le butin (%d objets)" % restants.size()


# Tout ce qui se prend tout de suite (objets ordinaires, argent) part d'un coup, un par un.
# Un objet unique reste pour la fois suivante : il est montré en grand.
func _prendre_lot(joueur: Node) -> void:
    var ordinaires: Array[Node3D] = []
    var unique: Node3D = null
    for visuel in _restants_lot():
        if bool(visuel.call(&"est_instantane")):
            ordinaires.append(visuel)
        elif unique == null:
            unique = visuel
    if ordinaires.is_empty():
        if unique != null:
            if joueur.has_method(&"ouvrir_focus"):
                joueur.call(&"ouvrir_focus", unique)
            else:
                unique.call(&"confirmer_focus", joueur)
        return
    _prise_en_cours = true
    for visuel in ordinaires:
        if is_instance_valid(visuel):
            visuel.call(&"confirmer_focus", joueur)
        await get_tree().create_timer(0.3).timeout
    _prise_en_cours = false


# Construit l'objet que le coffre contient : un simple décor, pas ramassable tout seul.
func _creer_objet_visuel() -> Node3D:
    var objet: Node3D
    match contenu:
        Contenu.EQUIPEMENT:
            objet = load("res://scripts/equipement.gd").new()
            objet.type_equipement = type_equipement
        Contenu.CARREAUX:
            objet = load("res://scripts/carreaux.gd").new()
        Contenu.CLE:
            objet = load("res://scripts/cle.gd").new()
            objet.identifiant = identifiant_cle
        Contenu.PIECE:
            objet = load("res://scripts/piece_au_sol.gd").new()
            objet.piece = piece
        Contenu.MONNAIE:
            objet = load("res://scripts/monnaie.gd").new()
            objet.montant = argent_montant
        _:
            var script_objet: GDScript = load("res://scripts/objet_soin.gd")
            objet = script_objet.new()
            objet.visuel_seulement = true
            objet.type_objet = int(type_objet)
    if contenu != Contenu.POTION:
        objet.decor = true
        objet.collision_layer = 0
        objet.collision_mask = 0
    return objet


# --- Focus : l'objet est montré au centre de l'écran (jeu en pause) avant d'être pris. ---
func nom_focus() -> String:
    var nom := _nom_contenu()
    nom = nom.substr(0, 1).to_upper() + nom.substr(1)
    if contenu == Contenu.POTION and quantite > 1:
        nom += " x%d" % quantite
    return nom


func taille_focus() -> float:
    match contenu:
        Contenu.EQUIPEMENT:
            return [0.95, 0.4, 0.55, 0.5, 0.35, 0.6, 0.5, 0.5, 0.4][type_equipement]
        Contenu.CARREAUX:
            return 0.42
        Contenu.CLE:
            return 0.4
        Contenu.PIECE:
            return 0.4
        Contenu.MONNAIE:
            return 0.4
    return [0.38, 0.55, 0.44][type_objet]


func focus_cacher(cache: bool) -> void:
    if _objet_visible != null:
        _objet_visible.visible = not cache


func position_focus() -> Vector3:
    if _objet_visible != null:
        return _objet_visible.global_position
    return global_position + Vector3.UP * 0.3


func creer_visuel_focus() -> Node3D:
    return _creer_objet_visuel()


func confirmer_focus(joueur: Node) -> void:
    _prendre(joueur)


func _prendre(joueur: Node) -> void:
    if contenu != Contenu.POTION:
        _prendre_autre(joueur)
        return
    if not joueur.has_method(&"ramasser_objet"):
        return
    var recu := 0
    for i in _restant:
        if joueur.call(&"ramasser_objet", int(type_objet)):
            recu += 1
        else:
            break
    # Sac plein : le contenu reste dans le coffre.
    if recu == 0:
        if joueur.has_method(&"annoncer"):
            joueur.call(&"annoncer", "Sac plein")
        return
    _restant -= recu
    if _restant <= 0 and _objet_visible != null:
        _objet_visible.queue_free()
        _objet_visible = null
    var texte := "Obtenu : %s x%d" % [NOMS[type_objet].substr(0, 1).to_upper() + NOMS[type_objet].substr(1), recu]
    if joueur.has_method(&"notifier"):
        joueur.call(&"notifier", texte)
    elif joueur.has_method(&"annoncer"):
        joueur.call(&"annoncer", texte)


# Équipement, carreaux ou clé : un seul objet, pris d'un coup. Le joueur annonce lui-même ce qu'il obtient.
func _prendre_autre(joueur: Node) -> void:
    var pris := false
    match contenu:
        Contenu.EQUIPEMENT:
            pris = joueur.has_method(&"recuperer_equipement") and joueur.call(&"recuperer_equipement", type_equipement)
        Contenu.CARREAUX:
            pris = joueur.has_method(&"agrandir_carquois") and joueur.call(&"agrandir_carquois", places_carquois)
        Contenu.PIECE:
            pris = joueur.has_method(&"ramasser_piece") and joueur.call(&"ramasser_piece", piece)
        Contenu.MONNAIE:
            pris = joueur.has_method(&"gagner_argent")
            if pris:
                joueur.call(&"gagner_argent", argent_montant)
        Contenu.CLE:
            pris = joueur.has_method(&"ramasser_cle") and joueur.call(&"ramasser_cle", identifiant_cle)
            if not pris and joueur.has_method(&"annoncer"):
                joueur.call(&"annoncer", "Tu as déjà cette clé")
    if not pris:
        return
    _restant = 0
    if _objet_visible != null:
        _objet_visible.queue_free()
        _objet_visible = null
