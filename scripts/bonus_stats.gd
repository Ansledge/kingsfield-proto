class_name BonusStats
extends Resource

# Un lot de bonus sur les 8 stats du jeu. Sert à deux choses : le bonus de base d'une pièce
# (tant qu'elle est portée) et le bonus permanent d'un palier de maîtrise.
# Un bonus à 0 ne change rien. Pour l'instant, ces valeurs ne font rien en jeu (brique 1).

## Dégâts du joueur au corps à corps.
@export var force: int = 0
## Taille de la barre d'endurance.
@export var endurance: int = 0
## Taille de la barre de santé.
@export var vigueur: int = 0
## Taille de la barre de mental (la barre de magie), qui permet d'utiliser les pouvoirs de l'éther.
@export var intelligence: int = 0
## Vitesse d'attaque et de récupération des outils (grappin, arbalète).
@export var dexterite: int = 0
## Discrétion, distance de dash et vitesse de déplacement.
@export var agilite: int = 0
## Compétence de déguisement et choix de dialogues disponibles (pas encore d'effet en jeu).
@export var charisme: int = 0
## Taux de drop des objets dans les coffres ou sur les ennemis (pas encore d'effet en jeu).
@export var chance: int = 0
