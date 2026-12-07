class_name PieceEquipement
extends Resource

# Une pièce d'équipement : ce que le joueur peut porter pour modifier ses stats.
# Pour créer une nouvelle pièce : dupliquer une pièce d'essai dans le dossier « pieces », puis changer ses valeurs.
# Pour l'instant, ces valeurs ne font rien en jeu (brique 1) : elles servent à poser le modèle.

## Les 6 emplacements où une pièce peut être portée.
enum Emplacement { ARME_DOMINANTE, ARME_GAUCHE, ARMURE, TETE, POIGNET, ACCESSOIRE }

const NOMS_EMPLACEMENTS := ["Arme dominante", "Arme main gauche", "Armure", "Tête", "Poignet", "Accessoire"]

## Nom de la pièce, tel que le joueur le verra.
@export var nom: String = ""
## Courte description de la pièce.
@export_multiline var description: String = ""
## L'emplacement où la pièce se porte. Une seule pièce par emplacement à la fois.
@export var emplacement: Emplacement = Emplacement.TETE

@export_group("Bonus de base")
## Bonus de stats appliqué dès que la pièce est portée. Il disparaît quand on la retire.
@export var bonus_base: BonusStats

@export_group("Maîtrise")
## Les paliers de maîtrise, dans l'ordre. Le nombre de paliers de la pièce est le nombre d'éléments de cette liste (1 palier = tout se débloque d'un coup, plus pour une pièce rare).
@export var paliers: Array[PalierMaitrise] = []

@export_group("Passive")
## Nom de la passive. Elle apparaît au palier 1, active tant que la pièce est portée, et devient permanente au dernier palier. Vide = pas de passive.
@export var passive_nom: String = ""
## Ce que fait la passive, affiché au joueur.
@export_multiline var passive_description: String = ""
## L'effet de la passive en jeu. Active quand le palier 1 est atteint et que la pièce est portée, ou en permanence quand tous les paliers sont atteints. Les effets de plusieurs passives s'additionnent.
@export_enum("Aucun", "Dégâts du coup d'épée", "Bruit des déplacements", "Efficacité des soins", "Régénération d'endurance") var passive_effet := 0
## Force de l'effet en pourcentage (par exemple 20 = +20 % de dégâts, ou -20 % de bruit).
@export_range(0.0, 100.0, 1.0) var passive_valeur := 10.0

# Les numéros des effets de passive (même ordre que la liste ci-dessus).
const EFFET_DEGATS_EPEE := 1
const EFFET_BRUIT := 2
const EFFET_SOINS := 3
const EFFET_REGEN_ENDURANCE := 4


func nombre_paliers() -> int:
    return paliers.size()
