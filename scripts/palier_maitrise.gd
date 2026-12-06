class_name PalierMaitrise
extends Resource

# Un palier de maîtrise d'une pièce d'équipement.
# Palier 1 : le bonus permanent se débloque et la passive apparaît (active tant que la pièce est portée).
# Dernier palier : la passive devient permanente.
# Pour l'instant, ces valeurs ne font rien en jeu (brique 1).

## Points de compétences à gagner, en portant la pièce, pour atteindre ce palier depuis le précédent. Valeur d'essai à régler.
@export var points_requis: int = 100
## Bonus de stats permanent débloqué à ce palier : il reste même quand la pièce n'est plus portée.
@export var bonus_permanent: BonusStats
