@tool
extends "res://blocking/piece_base.gd"

# Pont : une passerelle plate (ou en pente) qui relie deux rebords.
# L'origine de la pièce est au centre de sa base, au niveau du départ. Elle s'étend dans le sens de l'axe bleu (Z).
# Le dénivelé donne la hauteur d'arrivée par rapport au départ : 0 = plat, sinon le pont monte (ou descend) d'un bout à l'autre.

const ETROIT := 0
const STANDARD := 1
const LARGE := 2
const PERSONNALISE := 3

# Largeur de chaque format.
const LARGEURS := [1.2, 2.0, 4.0]

## Largeur toute faite : Étroit 1,2 m, Standard 2 m, Large 4 m.
## Si tu changes la largeur à la main, ce menu passe en Personnalisé.
@export_enum("Étroit", "Standard", "Large", "Personnalisé") var format := 1:
    set(valeur):
        format = valeur
        if _pret and valeur != PERSONNALISE:
            largeur = LARGEURS[valeur]
        _reconstruire()

## Largeur du pont, dans le sens de l'axe rouge (X).
@export_range(0.5, 50.0, 0.1, "suffix:m") var largeur := 2.0:
    set(valeur):
        largeur = valeur
        if _pret and format != PERSONNALISE and not is_equal_approx(largeur, LARGEURS[format]):
            format = PERSONNALISE
        _reconstruire()

## Longueur du pont vue du dessus, dans le sens de l'axe bleu (Z) : la distance entre les deux rebords.
@export_range(0.5, 100.0, 0.25, "suffix:m") var longueur := 6.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Épaisseur de la passerelle.
@export_range(0.1, 3.0, 0.05, "suffix:m") var epaisseur := 0.3:
    set(valeur):
        epaisseur = valeur
        _reconstruire()

## Dénivelé : hauteur de l'arrivée par rapport au départ. 0 = pont plat. Positif = le pont monte, négatif = il descend.
@export_range(-50.0, 50.0, 0.05, "suffix:m") var denivele := 0.0:
    set(valeur):
        denivele = valeur
        _reconstruire()


func _empreinte() -> Vector2:
    return Vector2(largeur, longueur)


func _construire() -> void:
    var longueur_dalle := sqrt(longueur * longueur + denivele * denivele)
    var dalle := _boite(_formes, "Pont", Vector3(0.0, epaisseur * 0.5 + denivele * 0.5, 0.0),
            Vector3(largeur, epaisseur, longueur_dalle), MAT_DALLE)
    dalle.rotation.x = -atan2(denivele, longueur)
    dalle.set_meta("selection_large", Vector3(0.25, 0.6, 0.25))   # zone de clic plus large que la passerelle fine


# Le dessus du pont (pas sa base) se cale sur la grille : il reste à fleur du rebord qu'il rejoint.
func _aimanter() -> void:
    var dessus := position.y + epaisseur
    super()
    var pas := float(Engine.get_meta("blocking_pas", PAS_GRILLE))
    if pas <= 0.0:
        return
    var cible := roundf(dessus / pas) * pas - epaisseur
    if not is_equal_approx(position.y, cible):
        _occupe = true
        position.y = cible
        _occupe = false


# Poignées de taille (lues par l'outil) : largeur, épaisseur, longueur.
func taille_poignees() -> Vector3:
    return Vector3(largeur, epaisseur, longueur)


func fixer_taille_poignees(t: Vector3) -> void:
    largeur = t.x
    epaisseur = t.y
    longueur = t.z
