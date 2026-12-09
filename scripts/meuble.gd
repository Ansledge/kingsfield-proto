@tool
extends "res://scripts/coffre.gd"

# Un meuble à fouiller : commode, tiroir, armoire ou coffre-fort. Il marche comme un coffre :
# on l'ouvre (portes qui s'ouvrent, tiroir qu'on tire) et on voit ce qu'il contient, puis on le prend.
# Son contenu se règle dans « Lot » : plusieurs objets et de l'argent possibles.

enum TypeMeuble { COMMODE, TIROIR, ARMOIRE, COFFRE_FORT }

## Quel meuble : une commode (3 tiroirs, on tire le haut), un tiroir (petit meuble à un tiroir), une armoire (deux portes) ou un coffre-fort.
@export var type_meuble: TypeMeuble = TypeMeuble.COMMODE:
    set(valeur):
        type_meuble = valeur
        if is_inside_tree():
            _construire_visuel()
            _mettre_a_jour_etiquette()

const NOMS_MEUBLES := ["commode", "tiroir", "armoire", "coffre-fort"]
const HAUTEURS := [0.9, 0.75, 2.0, 0.8]
const TIROIR_DEPLACEMENT := 0.4

var _racine: Node3D
var _forme: CollisionShape3D
var _tiroir: Node3D
var _portes: Array[Node3D] = []
var _angles_portes: Array[float] = []


func _init() -> void:
    contenu = Contenu.BUTIN


# Dans l'inspecteur, on ne garde que ce qui sert à un meuble.
func _validate_property(propriete: Dictionary) -> void:
    super(propriete)
    match propriete.name:
        &"contenu", &"type_equipement", &"places_carquois", &"identifiant_cle", &"piece", \
        &"type_objet", &"quantite", &"argent_montant":
            propriete.usage = PROPERTY_USAGE_NO_EDITOR


func _hauteur_etiquette() -> float:
    return HAUTEURS[type_meuble] + 0.4


func _titre_etiquette() -> String:
    var nom: String = NOMS_MEUBLES[type_meuble]
    return nom.substr(0, 1).to_upper() + nom.substr(1)


func _texte_ouvrir() -> String:
    match type_meuble:
        TypeMeuble.ARMOIRE:
            return "Ouvrir l'armoire"
        TypeMeuble.COFFRE_FORT:
            return "Ouvrir le coffre-fort"
        TypeMeuble.TIROIR:
            return "Ouvrir le tiroir"
    return "Ouvrir la commode"


# Les meubles se posent sur le sol : leur point d'origine est à leurs pieds.
func _decalage_sol() -> float:
    return 0.0


# Les objets apparaissent dans le tiroir tiré, dans l'armoire ouverte ou devant le coffre-fort.
func _centre_lot() -> Vector3:
    match type_meuble:
        TypeMeuble.ARMOIRE:
            return Vector3(0.0, 1.15, -0.45)
        TypeMeuble.COFFRE_FORT:
            return Vector3(0.0, 0.5, -0.5)
        TypeMeuble.TIROIR:
            return Vector3(0.0, 0.55, -0.425)
    return Vector3(0.0, 0.69, -0.475)


func _construire_visuel() -> void:
    if _racine != null:
        _racine.queue_free()
    if _forme != null:
        _forme.queue_free()
    _tiroir = null
    _portes.clear()
    _angles_portes.clear()
    _racine = Node3D.new()
    add_child(_racine)
    match type_meuble:
        TypeMeuble.COMMODE:
            _construire_commode(1.1, 0.9, 0.55, 3)
        TypeMeuble.TIROIR:
            _construire_commode(0.7, 0.75, 0.45, 1)
        TypeMeuble.ARMOIRE:
            _construire_armoire()
        TypeMeuble.COFFRE_FORT:
            _construire_coffre_fort()


func _construire_forme(taille: Vector3) -> void:
    _forme = CollisionShape3D.new()
    var boite := BoxShape3D.new()
    boite.size = taille
    _forme.shape = boite
    _forme.position = Vector3(0.0, taille.y / 2.0, 0.0)
    add_child(_forme)


# Commode ou petit meuble à tiroir : le tiroir du haut se tire vers l'avant.
func _construire_commode(largeur: float, hauteur: float, profondeur: float, nombre_tiroirs: int) -> void:
    var bois := _materiau(Color(0.45, 0.28, 0.12))
    var bois_clair := _materiau(Color(0.55, 0.36, 0.17))
    var or_ := _materiau(Color(0.85, 0.7, 0.2))
    _construire_forme(Vector3(largeur, hauteur, profondeur))
    _ajouter_boite(_racine, Vector3(largeur, hauteur, profondeur), Vector3(0.0, hauteur / 2.0, 0.0), bois)
    var avant := -profondeur / 2.0
    var pas := 0.25 if nombre_tiroirs == 1 else (hauteur - 0.1) / nombre_tiroirs
    for i in nombre_tiroirs:
        var y := hauteur - 0.05 - pas * (nombre_tiroirs - i - 0.5)
        var haut := i == nombre_tiroirs - 1
        var parent: Node3D = _racine
        var position_face := Vector3(0.0, y, avant - 0.015)
        if haut:
            # Le tiroir du haut : une façade et un bac, qui sortent ensemble.
            _tiroir = Node3D.new()
            _tiroir.position = Vector3(0.0, y, avant)
            _racine.add_child(_tiroir)
            parent = _tiroir
            position_face = Vector3(0.0, 0.0, -0.015)
            var bac := Vector3(largeur - 0.14, 0.06, TIROIR_DEPLACEMENT)
            _ajouter_boite(_tiroir, bac, Vector3(0.0, -pas / 2.0 + 0.06, TIROIR_DEPLACEMENT / 2.0), bois_clair)
            for cote in [-1.0, 1.0]:
                _ajouter_boite(_tiroir, Vector3(0.03, 0.1, TIROIR_DEPLACEMENT), Vector3(cote * (largeur - 0.14) / 2.0, -pas / 2.0 + 0.1, TIROIR_DEPLACEMENT / 2.0), bois_clair)
        _ajouter_boite(parent, Vector3(largeur - 0.08, pas - 0.04, 0.03), position_face, bois_clair)
        _ajouter_boite(parent, Vector3(0.1, 0.03, 0.04), position_face + Vector3(0.0, 0.0, -0.03), or_)


# Armoire : deux portes qui s'ouvrent vers l'avant.
func _construire_armoire() -> void:
    var bois := _materiau(Color(0.35, 0.2, 0.1))
    var bois_clair := _materiau(Color(0.45, 0.27, 0.13))
    var sombre := _materiau(Color(0.07, 0.05, 0.04))
    var or_ := _materiau(Color(0.85, 0.7, 0.2))
    _construire_forme(Vector3(1.1, 2.0, 0.6))
    _ajouter_boite(_racine, Vector3(1.1, 2.0, 0.6), Vector3(0.0, 1.0, 0.0), bois)
    _ajouter_boite(_racine, Vector3(1.0, 1.9, 0.02), Vector3(0.0, 1.0, -0.305), sombre)
    for cote in [-1.0, 1.0]:
        var porte := Node3D.new()
        porte.position = Vector3(cote * 0.55, 1.0, -0.3)
        _racine.add_child(porte)
        _ajouter_boite(porte, Vector3(0.54, 1.9, 0.04), Vector3(-cote * 0.27, 0.0, -0.02), bois_clair)
        _ajouter_boite(porte, Vector3(0.04, 0.16, 0.05), Vector3(-cote * 0.46, 0.0, -0.06), or_)
        _portes.append(porte)
        _angles_portes.append(cote * 105.0)


# Coffre-fort : un bloc de métal, avec une porte épaisse qui pivote.
func _construire_coffre_fort() -> void:
    var metal := _materiau(Color(0.3, 0.32, 0.35))
    var metal_clair := _materiau(Color(0.4, 0.42, 0.46))
    var sombre := _materiau(Color(0.07, 0.07, 0.08))
    var or_ := _materiau(Color(0.85, 0.7, 0.2))
    _construire_forme(Vector3(0.8, 0.8, 0.6))
    _ajouter_boite(_racine, Vector3(0.8, 0.8, 0.6), Vector3(0.0, 0.4, 0.0), metal)
    _ajouter_boite(_racine, Vector3(0.68, 0.64, 0.02), Vector3(0.0, 0.4, -0.305), sombre)
    var porte := Node3D.new()
    porte.position = Vector3(-0.4, 0.4, -0.3)
    _racine.add_child(porte)
    _ajouter_boite(porte, Vector3(0.78, 0.74, 0.08), Vector3(0.39, 0.0, -0.04), metal_clair)
    var roue := CSGCylinder3D.new()
    roue.radius = 0.1
    roue.height = 0.04
    roue.rotation_degrees.x = 90.0
    roue.position = Vector3(0.39, 0.0, -0.1)
    roue.material = or_
    porte.add_child(roue)
    _portes.append(porte)
    _angles_portes.append(110.0)


func _animer_ouverture() -> Tween:
    var tween := create_tween()
    tween.set_parallel(true)
    if _tiroir != null:
        tween.tween_property(_tiroir, "position:z", _tiroir.position.z - TIROIR_DEPLACEMENT, duree_ouverture) \
                .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    for i in _portes.size():
        tween.tween_property(_portes[i], "rotation_degrees:y", _angles_portes[i], duree_ouverture) \
                .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if _tiroir == null and _portes.is_empty():
        tween.tween_interval(duree_ouverture)
    return tween
