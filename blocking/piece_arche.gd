@tool
extends "res://blocking/piece_base.gd"

# Arche : un mur percé d'un passage. Le haut du mur reste praticable (on peut passer par dessus).

enum Passage { DEBOUT, ACCROUPI, PERSONNALISE }

const GRILLE := preload("res://scripts/grille.gd")

var _synchro := false


func _init() -> void:
    decoupable = true   # les passages, portes et fenêtres creusent le mur de l'arche (par exemple une porte sur le côté, à l'intérieur)

## Debout = 1,4 x 2,3 m (une porte). Accroupi = 1,2 x 1,2 m (minimum confirmé en jeu).
## Personnalisé : les chiffres d'ouverture restent libres. Si tu les changes à la main, ce menu passe en Personnalisé.
@export var passage := Passage.DEBOUT:
    set(valeur):
        passage = valeur
        if _pret:
            _appliquer_passage()
        _reconstruire()

## Longueur totale du mur, dans le sens de l'axe rouge (X).
@export_range(1.0, 100.0, 0.5, "suffix:m") var longueur := 4.0:
    set(valeur):
        longueur = valeur
        _reconstruire()

## Hauteur totale du mur, de la base vers le haut.
@export_range(1.0, 100.0, 0.5, "suffix:m") var hauteur := 4.0:
    set(valeur):
        hauteur = valeur
        _reconstruire()

## Épaisseur du mur, dans le sens de l'axe bleu (Z). Plus c'est épais, plus le dessus est facile à marcher.
@export_range(0.1, 20.0, 0.1, "suffix:m") var epaisseur := 1.0:
    set(valeur):
        epaisseur = valeur
        _reconstruire()

## Largeur libre du passage.
@export_range(0.5, 50.0, 0.1, "suffix:m") var ouverture_largeur := 1.4:
    set(valeur):
        ouverture_largeur = valeur
        _ouverture_changee()

## Hauteur libre du passage (au point le plus haut).
@export_range(0.5, 50.0, 0.1, "suffix:m") var ouverture_hauteur := 2.3:
    set(valeur):
        ouverture_hauteur = valeur
        _ouverture_changee()

## Coche pour arrondir le haut du passage (demi-cercle).
@export var arrondie := false:
    set(valeur):
        arrondie = valeur
        _reconstruire()

## Grille à barreaux dans le passage (vraie grille du jeu). Fixe : elle ne s'ouvre jamais. Interrupteur : elle se lève quand on actionne
## le levier de même identifiant. Clé : elle se lève avec la clé de même identifiant. On voit à travers, les carreaux passent entre les barreaux.
@export_enum("Aucune", "Fixe", "Interrupteur", "Clé") var grille := 0:
    set(valeur):
        grille = valeur
        _reconstruire()

## Pour les grilles interrupteur et clé : le mot qui les relie à leur levier ou à leur clé (par exemple « rouge »).
@export var identifiant := "rouge":
    set(valeur):
        identifiant = valeur
        _reconstruire()

## Coche pour que la pièce creuse les blocs pleins qu'elle traverse (caisses, dalles, murs). Elle n'affiche alors que son contour transparent.
## Décoché : la pièce est solide, comme avant.
@export var creuse_les_blocs := false:
    set(valeur):
        creuse_les_blocs = valeur
        _maj_groupe_percage()
        _reconstruire()


## Coche (avec « Creuser les blocs ») pour enlever les murs de la pièce : seul le trou est creusé, et la pièce n'apparaît
## qu'en contour bleu transparent dans l'éditeur (invisible en jeu). Utile pour percer un bloc sans rien ajouter dedans.
@export var sans_murs := false:
    set(valeur):
        sans_murs = valeur
        _reconstruire()


func _ouverture_du_passage() -> Vector2:
    match passage:
        Passage.DEBOUT:
            return Vector2(1.4, 2.3)
        Passage.ACCROUPI:
            return Vector2(1.2, 1.2)
    return Vector2(-1.0, -1.0)


func _appliquer_passage() -> void:
    var o := _ouverture_du_passage()
    if o.x > 0.0:
        _synchro = true
        ouverture_largeur = o.x
        ouverture_hauteur = o.y
        _synchro = false


func _ouverture_changee() -> void:
    if _pret and not _synchro and passage != Passage.PERSONNALISE:
        var o := _ouverture_du_passage()
        if not is_equal_approx(ouverture_largeur, o.x) or not is_equal_approx(ouverture_hauteur, o.y):
            passage = Passage.PERSONNALISE
    _reconstruire()


func _empreinte() -> Vector2:
    if sans_murs:
        return Vector2(ouverture_largeur, epaisseur)
    return Vector2(longueur, epaisseur)


# Volume creusé dans un bloc : l'ouverture de l'arche, sur toute l'épaisseur.
func _trous_locaux() -> Array:
    var rayon := ouverture_largeur * 0.5 if arrondie else 0.0
    var hauteur_rect := maxf(ouverture_hauteur - rayon, 0.1)
    var profondeur := epaisseur + 0.04
    var resultat: Array = [{"centre": Vector3(0.0, (hauteur_rect - 0.05) * 0.5, 0.0),
            "taille": Vector3(ouverture_largeur, hauteur_rect + 0.05, profondeur), "rot": Vector3.ZERO, "cyl": false}]
    if arrondie:
        resultat.append({"centre": Vector3(0.0, hauteur_rect, 0.0), "taille": Vector3(rayon * 2.0, profondeur, rayon * 2.0),
                "rot": Vector3(90.0, 0.0, 0.0), "cyl": true})
    return resultat


func _construire() -> void:
    if sans_murs:
        _construire_contour()
        _ajouter_grille(ouverture_largeur, ouverture_hauteur)   # la grille reste, même sans les murs
        return
    var largeur_o := minf(ouverture_largeur, longueur - 0.8)
    var hauteur_o := minf(ouverture_hauteur, hauteur - 0.4)
    var rayon := largeur_o * 0.5 if arrondie else 0.0
    var hauteur_rect := maxf(hauteur_o - rayon, 0.1)

    var mur := _boite(_formes, "Mur", Vector3(0.0, hauteur * 0.5, 0.0), Vector3(longueur, hauteur, epaisseur), MAT_MUR)

    # Les formes en soustraction sont des enfants du mur, positionnées par rapport à son centre.
    var trou := CSGBox3D.new()
    trou.name = "Passage"
    trou.operation = CSGShape3D.OPERATION_SUBTRACTION
    trou.size = Vector3(largeur_o, hauteur_rect + 0.1, epaisseur + 0.2)
    trou.position = Vector3(0.0, (hauteur_rect - 0.1) * 0.5 - hauteur * 0.5, 0.0)
    mur.add_child(trou)

    if arrondie:
        var voute := CSGCylinder3D.new()
        voute.name = "Voute"
        voute.operation = CSGShape3D.OPERATION_SUBTRACTION
        voute.radius = rayon
        voute.height = epaisseur + 0.2
        voute.sides = 24
        voute.rotation_degrees = Vector3(90.0, 0.0, 0.0)
        voute.position = Vector3(0.0, hauteur_rect - hauteur * 0.5, 0.0)
        mur.add_child(voute)

    _ajouter_grille(largeur_o, hauteur_o)


func _ajouter_grille(largeur_o: float, hauteur_o: float) -> void:
    if grille <= 0:
        return
    var barreaux := GRILLE.new()
    barreaux.name = "Grille"
    barreaux.largeur = largeur_o
    barreaux.hauteur = hauteur_o
    barreaux.arrondie = arrondie
    barreaux.type_grille = (grille - 1) as GRILLE.TypeGrille
    barreaux.identifiant = identifiant
    _formes.add_child(barreaux)


# Poignées de taille (lues par l'outil) : le massif de l'arche (longueur, hauteur, épaisseur),
# ou l'ouverture elle-même quand l'arche est « sans murs » (seul le trou existe alors).
func taille_poignees() -> Vector3:
    if sans_murs:
        return Vector3(ouverture_largeur, ouverture_hauteur, epaisseur)
    return Vector3(longueur, hauteur, epaisseur)


func fixer_taille_poignees(t: Vector3) -> void:
    if sans_murs:
        ouverture_largeur = t.x
        ouverture_hauteur = t.y
    else:
        longueur = t.x
        hauteur = t.y
    epaisseur = t.z
