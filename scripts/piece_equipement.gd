class_name PieceEquipement
extends Resource

# Une pièce d'équipement : ce que le joueur peut porter. Elle donne une passive, active dès qu'elle est portée.
# Pour créer une nouvelle pièce : dupliquer une pièce d'essai dans le dossier « pieces », puis changer ses valeurs.

## Les 6 emplacements où une pièce peut être portée.
enum Emplacement { ARME_DOMINANTE, ARME_GAUCHE, ARMURE, TETE, POIGNET, ACCESSOIRE }

const NOMS_EMPLACEMENTS := ["Arme dominante", "Arme main gauche", "Armure", "Tête", "Poignet", "Accessoire"]

## Nom de la pièce, tel que le joueur le verra.
@export var nom: String = ""
## Courte description de la pièce.
@export_multiline var description: String = ""
## L'emplacement où la pièce se porte. Une seule pièce par emplacement à la fois.
@export var emplacement: Emplacement = Emplacement.TETE

@export_group("Maîtrise")
## Les paliers de maîtrise, dans l'ordre. Le nombre de paliers de la pièce est le nombre d'éléments de cette liste (1 palier = tout se débloque d'un coup, plus pour une pièce rare).
@export var paliers: Array[PalierMaitrise] = []

@export_group("Passive")
## Nom de la passive. Active dès que la pièce est portée, et permanente dès qu'on débloque un niveau de maîtrise avec un point de compétence. Vide = pas de passive.
@export var passive_nom: String = ""
## Ce que fait la passive, affiché au joueur.
@export_multiline var passive_description: String = ""
## L'effet de la passive en jeu. Active quand la pièce est portée, ou en permanence une fois un niveau de maîtrise débloqué. Le niveau 2 double la valeur, le niveau 3 la triple, etc. Les effets de plusieurs passives s'additionnent.
@export_enum("Aucun", "Dégâts du coup d'épée", "Bruit des déplacements", "Efficacité des soins", "Régénération d'endurance", "Vie maximale", "Endurance maximale", "Magie maximale", "Vitesse de déplacement", "Distance du dash", "Hauteur des sauts", "Vitesse de charge", "Dégâts de l'arbalète", "Bruit des chutes", "Vitesse de repérage par les ennemis", "Bruit de la marche", "Bruit de la course", "Repérage du joueur debout", "Repérage du joueur accroupi", "Vitesse de marche", "Vitesse de course", "Vitesse accroupi", "Coût du sprint en endurance", "Efficacité des potions de magie", "Dégâts de chute", "Ralenti en l'air à l'arbalète", "Ralenti en l'air au grappin", "Propulsion de l'arbalète en l'air", "Propulsion du grappin sur un rebord", "Sprint accroupi", "Bruit accroupi", "Vitesse du vol à la tire", "Chance de butin en plus", "Options de dialogue coopératives", "Options de dialogue rationnelles", "Options de dialogue coercitives", "Options de dialogue trompeuses", "Options de dialogue neutres") var passive_effet := 0
## Force de l'effet. En pourcentage pour la plupart des effets (20 = +20 % de dégâts, ou -20 % de bruit). En points pour les barres : 10 d'endurance maximale = 1 charge de plus.
@export_range(0.0, 100.0, 1.0) var passive_valeur := 10.0

# Les numéros des effets de passive (même ordre que la liste ci-dessus).
const EFFET_DEGATS_EPEE := 1
const EFFET_BRUIT := 2
const EFFET_SOINS := 3
const EFFET_REGEN_ENDURANCE := 4
const EFFET_VIE_MAX := 5
const EFFET_ENDURANCE_MAX := 6
const EFFET_MAGIE_MAX := 7
const EFFET_VITESSE := 8
const EFFET_DASH := 9
const EFFET_SAUT := 10
const EFFET_CHARGE := 11
const EFFET_DEGATS_ARBALETE := 12
const EFFET_BRUIT_CHUTE := 13
const EFFET_REPERAGE := 14
const EFFET_BRUIT_MARCHE := 15
const EFFET_BRUIT_COURSE := 16
const EFFET_REPERAGE_DEBOUT := 17
const EFFET_REPERAGE_ACCROUPI := 18
const EFFET_VITESSE_MARCHE := 19
const EFFET_VITESSE_COURSE := 20
const EFFET_VITESSE_ACCROUPI := 21
const EFFET_COUT_SPRINT := 22
const EFFET_POTION_MAGIE := 23
const EFFET_DEGATS_CHUTE := 24
const EFFET_RALENTI_ARBALETE := 25  # effet « drapeau » : actif dès que la valeur est au-dessus de 0
const EFFET_RALENTI_GRAPPIN := 26
const EFFET_BOND_ARBALETE := 27  # effet « drapeau » aussi
const EFFET_ELAN_GRAPPIN := 28  # idem
const EFFET_SPRINT_ACCROUPI := 29  # idem
const EFFET_BRUIT_ACCROUPI := 30
const EFFET_VITESSE_VOL := 31
const EFFET_CHANCE_BUTIN := 32
# Effets « drapeau » : débloquent les réponses réservées (écrites avec un « + » dans le fichier de conversation) de chaque ton.
const EFFET_OPTIONS_COOPERATIF := 33
const EFFET_OPTIONS_TRANSACTIONNEL := 34
const EFFET_OPTIONS_COERCITIF := 35
const EFFET_OPTIONS_TROMPEUR := 36
const EFFET_OPTIONS_NEUTRE := 37


func nombre_paliers() -> int:
	return paliers.size()
