@tool
extends "res://blocking/piece_caisse.gd"

# Bloc bâtiment : le gros bloc plein qui sert à poser les masses de la ville (12 x 6 x 3,5 m par défaut, un étage).
# Les formats se changent avec T ou le menu de la palette. Les poignées sur les faces (étape suivante) l'étirent.
# Il garde toutes les options de la caisse (maison creuse, escalier, porte, fenêtres).

enum Format { BATIMENT, PETIT, LONG, CARRE, TOUR, PERSONNALISE }

# Largeur (X), profondeur (Z), hauteur pour chaque format.
const FORMATS := [
    Vector3(12.0, 6.0, 3.5),
    Vector3(8.0, 6.0, 3.5),
    Vector3(20.0, 6.0, 3.5),
    Vector3(10.0, 10.0, 3.5),
    Vector3(6.0, 6.0, 10.5),
]

var _synchro_format := false

## Taille toute faite : Bâtiment 12 x 6 x 3,5, Petit 8 x 6, Long 20 x 6, Carré 10 x 10, Tour 6 x 6 x 10,5.
## Si tu changes une taille à la main, ce menu passe en Personnalisé.
@export var format := Format.BATIMENT:
    set(valeur):
        format = valeur
        if _pret and valeur != Format.PERSONNALISE:
            _appliquer_format()


func _init() -> void:
    gabarit = Gabarit.PERSONNALISE   # la hauteur vient du format, pas du menu des caisses


# Le bâtiment, lui, reste creusé par les passages (portes, fenêtres, arches...).
func ignore_les_passages() -> bool:
    return false


func _validate_property(propriete: Dictionary) -> void:
    if propriete["name"] == "gabarit":
        propriete["usage"] = PROPERTY_USAGE_STORAGE   # menu des caisses caché : le format le remplace


func _ready() -> void:
    super()


func _appliquer_format() -> void:
    var taille: Vector3 = FORMATS[format]
    _synchro_format = true
    largeur = taille.x
    profondeur = taille.y
    hauteur = taille.z
    _synchro_format = false


func _reconstruire() -> void:
    if _pret and not _synchro_format and format != Format.PERSONNALISE:
        var taille: Vector3 = FORMATS[format]
        if not is_equal_approx(largeur, taille.x) or not is_equal_approx(profondeur, taille.y) \
                or not is_equal_approx(hauteur, taille.z):
            format = Format.PERSONNALISE
    super()


# Une couleur par format, pour reconnaître d'un coup d'oeil les petits, les longs et les tours. Personnalisé : gris-bleu habituel.
const COULEURS := [
    Color(0.45, 0.5, 0.62),    # Bâtiment : gris-bleu
    Color(0.78, 0.62, 0.4),    # Petit : sable
    Color(0.3, 0.6, 0.62),     # Long : turquoise
    Color(0.6, 0.45, 0.68),    # Carré : violet
    Color(0.75, 0.42, 0.35),   # Tour : terre cuite
]

static var _materiaux := {}


func _materiau_du_format() -> Material:
    if format == Format.PERSONNALISE:
        return MAT_MUR
    if not _materiaux.has(format) or not is_instance_valid(_materiaux[format]):
        var mat := MAT_MUR.duplicate() as StandardMaterial3D
        mat.albedo_color = COULEURS[format]
        _materiaux[format] = mat
    return _materiaux[format]


func _construire() -> void:
    _boite(_formes, "Caisse", Vector3(0.0, hauteur * 0.5, 0.0), Vector3(largeur, hauteur, profondeur), _materiau_du_format())
