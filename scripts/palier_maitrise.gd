class_name PalierMaitrise
extends Resource

# Un niveau de maîtrise d'une pièce d'équipement.
# Quand sa jauge est pleine, le joueur dépense 1 point de compétence : la passive devient permanente et le niveau suivant s'ouvre
# (la passive est alors plus forte : niveau 1 = sa valeur, niveau 2 = le double, etc.).

## Points de maîtrise à gagner, en portant la pièce, pour remplir la jauge de ce niveau. Valeur d'essai à régler.
@export var points_requis: int = 100
