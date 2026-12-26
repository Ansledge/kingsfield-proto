extends CharacterBody3D

# Marche lente et lourde, vue à la première personne, coup d'épée en trois temps.
# Souris + clavier (ZQSD) et manette fonctionnent en même temps.
# Tous les réglages sont visibles et modifiables dans l'inspecteur de Godot.

enum Etat { REPOS, ELAN, CHARGE, IMPACT, RECUPERATION }

# Angles de l'épée (en degrés) : repos, épée levée, épée abattue.
const ANGLE_REPOS := -15.0
const ANGLE_ELAN := 70.0
const ANGLE_IMPACT := -55.0
# Vitesse à laquelle l'épée revient à sa place quand la récupération est coupée (plus grand = plus vite).
const VITESSE_RETOUR_EPEE := 12.0
# Distance entre le haut de la tête et les yeux.
const DECALAGE_YEUX := 0.1
# Escalade : hauteur (au-dessus du centre du joueur) du rayon qui détecte le haut d'un mur,
# et durée / vitesse du mouvement qui nous hisse par-dessus le rebord.
const HAUTEUR_RAYON_HAUT := 0.9
const NOMS_OBJETS := ["Petite potion", "Grande potion", "Potion de magie"]
const VITESSE_HISSAGE := 2.0
# Après le hissage, on continue d'avancer au plus ce temps (secondes) tant qu'on n'est pas posé sur le rebord.
const DUREE_POUSSEE_HISSAGE := 0.3
# Le joueur vise un point à cette distance (mètres) au delà du bord du rebord, vers l'intérieur : assez pour être bien posé dessus.
const DISTANCE_AU_DELA_REBORD := 0.125
const VITESSE_MAX_HISSAGE := 3.0
const VITESSE_GLISSADE_ENNEMI := 4.0
# Planeur : vitesse (m/s par seconde) à laquelle on entre dans un courant ascendant, ou on en sort.
const ACCELERATION_COURANT := 8.0

@export_group("Équipements")
## Si coché, le joueur a l'épée dès le départ. Sinon, le coup d'épée n'est débloqué qu'en ramassant l'épée dans le niveau.
@export var possede_epee := true
## Si coché, le joueur a la griffe dès le départ. Sinon, pas d'accroche au mur, de hissage à la griffe ni de neutralisation avant de le ramasser.
@export var possede_griffe := true
## Si coché, le joueur a l'arbalète dès le départ. Sinon, pas de tir ni de changement d'arme avant de la ramasser.
@export var possede_arbalete := true
## Si coché, le joueur a le grappin dès le départ. Sinon, il ne peut pas l'utiliser avant de le ramasser.
@export var possede_grappin := true
## Si coché, le joueur a les lunettes de vision dès le départ. Sinon, pas de mode vision avant de les ramasser.
@export var possede_lunettes := true
## Si coché, le joueur a les bottes de sept lieues dès le départ. Sinon, pas d'esquive (au sol comme en l'air) avant de les ramasser.
@export var possede_bottes := true
## Si coché, le joueur a le planeur dès le départ. Sinon, il ne peut pas planer avant de l'obtenir.
@export var possede_planeur := true
## Si coché, le joueur a le double saut dès le départ. Sinon, il ne l'a qu'après avoir ramassé l'équipement « Double saut ». En l'air, un deuxième appui sur saut donne un second saut (même force que le premier), une seule fois par envol. Il coûte de l'endurance (groupe Endurance) et revient au sol ou en s'accrochant à un mur.
@export var double_saut := false
## Si coché, le joueur sait voler à la tire dès le départ (maintenir la touche d'interaction près d'un ennemi qui ne l'a pas repéré). Sinon, il ne le peut qu'après avoir ramassé l'équipement « Pickpocket ». Fouiller un cadavre reste toujours possible.
@export var possede_pickpocket := true

@export_group("Focus objet")
## Taille (mètres) de l'objet ramassé quand il est montré au centre de l'écran. Plus petit = l'objet paraît plus petit et plus loin. 0,5 prend environ 45 % de la hauteur de l'écran.
@export_range(0.1, 1.2, 0.05) var focus_taille_objet := 0.5

@export_group("Marche")
## Vitesse de marche normale (m/s).
@export_range(0.5, 10.0, 0.1) var vitesse_marche := 3.0
## Vitesse de course (m/s). Maj à maintenir au clavier, un appui sur le joystick gauche à la manette. Elle coûte de l'endurance en continu.
@export_range(0.5, 15.0, 0.1) var vitesse_course := 5.5
## Vitesse de mise en mouvement quand on avance. Plus grand = démarrage plus vif, plus petit = plus lourd.
@export_range(1.0, 50.0, 0.5) var acceleration := 10.0
## Vitesse d'arrêt quand on lâche le déplacement. Plus grand = on s'arrête plus vite, plus petit = on glisse plus longtemps.
@export_range(1.0, 50.0, 0.5) var freinage := 14.0
## Accélération quand on change de direction ou qu'on fait demi-tour. Plus grand = virages et demi-tours plus vifs.
@export_range(1.0, 100.0, 0.5) var acceleration_virage := 35.0
## Force de la gravité du joueur. Plus grand = on retombe plus vite et les sauts sont plus secs.
@export_range(0.0, 50.0, 0.5) var gravite := 20.0
## Hauteur maximale (mètres) d'une marche qu'on monte toute seule en avançant, sans sauter. 0 = coupé. Au-delà, il faut sauter ou escalader.
@export_range(0.0, 1.0, 0.05) var hauteur_petite_marche := 0.5
## Vitesse (m/s) à laquelle le joueur s'élève en montant une petite marche, comme sur une pente. Plus grand = la marche est montée plus sèchement, plus petit = plus doux mais plus lent.
@export_range(0.5, 10.0, 0.5) var vitesse_montee_petite_marche := 3.0

@export_group("Esquive")
## Durée totale du déplacement de l'esquive (secondes).
@export_range(0.1, 1.5, 0.05) var duree_esquive := 0.35
## Vitesse de départ de l'esquive (m/s). Elle retombe ensuite jusqu'à la vitesse de fin.
@export_range(1.0, 30.0, 0.5) var vitesse_esquive := 10.0
## Part de la vitesse gardée à la fin de l'esquive. 0 = arrêt complet, 0.3 = on repart presque à vitesse de marche, ce qui évite un temps mort.
@export_range(0.0, 1.0, 0.05) var vitesse_fin_esquive := 0.3
## Temps (secondes), depuis le début de l'esquive, pendant lequel les coups ne te touchent pas. Plus grand = esquive plus protectrice.
@export_range(0.0, 1.5, 0.05) var duree_invincibilite := 0.2
## Temps (secondes) après le début d'une esquive à partir duquel on peut en relancer une autre sans attendre la fin. 0 = tout de suite. Chaque esquive coûte quand même de l'endurance.
@export_range(0.0, 1.0, 0.05) var delai_relance_esquive := 0.1
## Quand on esquive en l'air, on bondit un peu vers le haut : part de la force du saut normal. 0.5 = moitié, 0 = pas de bond.
@export_range(0.0, 1.0, 0.05) var force_bond_esquive_aerienne := 0.5

@export_group("Pencher")
## Distance (mètres) dont la caméra se décale sur le côté quand on se penche à gauche ou à droite à fond.
@export_range(0.1, 1.2, 0.05) var penche_distance := 0.55
## Hauteur (mètres) dont la caméra monte quand on se penche vers le haut à fond (pour regarder par-dessus une caisse).
@export_range(0.0, 0.8, 0.05) var penche_hauteur := 0.3
## Inclinaison de la caméra (degrés) quand on se penche sur le côté à fond. 0 = pas d'inclinaison.
@export_range(0.0, 45.0, 1.0) var penche_angle := 15.0
## Vitesse du mouvement quand on se penche et qu'on revient. Plus grand = plus vif.
@export_range(1.0, 30.0, 0.5) var vitesse_penche := 10.0

@export_group("Accroupi")
## Hauteur du joueur debout (mètres). Doit correspondre à la capsule de la scène.
@export_range(1.0, 3.0, 0.05) var hauteur_debout := 1.8
## Hauteur du joueur accroupi (mètres). Plus petit = il passe sous des obstacles plus bas et la caméra descend plus.
@export_range(0.8, 1.6, 0.05) var hauteur_accroupie := 1.0
## Vitesse de marche accroupi, en part de la marche normale (0.5 = moitié moins vite).
@export_range(0.1, 1.0, 0.05) var facteur_vitesse_accroupi := 0.5
## Si coché, on peut courir accroupi dès le départ (maintenir la touche de course en restant accroupi). Sinon, il faut une pièce portée avec la passive « Sprint accroupi ».
@export var sprint_accroupi := false
## Vitesse du sprint accroupi, en part de la course normale (0.6 = 40 % moins vite). Il coûte autant d'endurance que la course.
@export_range(0.1, 1.0, 0.05) var facteur_vitesse_sprint_accroupi := 0.6
## Bruit du sprint accroupi, en part du bruit de la course normale (0.5 = moitié moins loin).
@export_range(0.0, 1.0, 0.05) var facteur_bruit_sprint_accroupi := 0.5
## Vitesse à laquelle on s'abaisse et on se relève (mètres par seconde).
@export_range(1.0, 30.0, 0.5) var vitesse_accroupissement := 6.0
## Au fond d'un conduit, le joueur est invisible pour les ennemis : il faut être à plus de cette distance (mètres) de tout endroit où un ennemi peut marcher, et sous un plafond. Aux entrées, il reste visible. 0 = pas de protection.
@export_range(0.0, 10.0, 0.5) var profondeur_conduit_invisible := 3.0
## Durée de la glissade (secondes). On la lance en appuyant sur accroupi pendant la course. 0 = pas de glissade.
@export_range(0.0, 3.0, 0.1) var duree_glissade := 0.8
## Vitesse au début de la glissade (m/s).
@export_range(1.0, 20.0, 0.5) var vitesse_glissade := 7.0
## Vitesse à la fin de la glissade (m/s). Entre le début et la fin, elle ralentit progressivement.
@export_range(0.0, 10.0, 0.5) var vitesse_fin_glissade := 2.0
## Délai (secondes) avant de pouvoir glisser de nouveau.
@export_range(0.0, 3.0, 0.1) var delai_glissade := 0.4
## Intensité de l'effet de vitesse pendant la glissade : champ de vision plus large et caméra plus basse. 0 = coupé.
@export_range(0.0, 2.0, 0.1) var effet_glissade := 1.0

@export_group("Escalade")
## Contrôle simplifié (test manette). Coché : la griffe se plante toute seule en l'air dès qu'on pousse le stick vers un mur (sans tenir LT), à condition d'avoir appuyé sur saut depuis le sol (même en l'air) d'avoir esquivé ou utilisé le grappin, saut au sol face à un rebord = on se hisse, et après un grappin on se hisse sans élan sauf si on appuie sur saut. Maintenir LT empêche de s'accrocher ou décroche. Décoché : contrôle d'origine (LT à maintenir).
@export var controle_simplifie := true
## Distance (mètres) à partir du centre du joueur à laquelle un mur peut être agrippé avec la griffe. Plus grand = on s'accroche de plus loin.
@export_range(0.5, 2.0, 0.05) var distance_accroche := 0.9
## Direction du stick nécessaire pour planter la griffe en l'air ou se hisser depuis le sol : 0 = presque n'importe quelle direction, 1 = droit vers le mur. Plus grand = il faut pousser plus franchement vers le mur, donc on s'accroche moins quand on longe un mur.
@export_range(0.0, 1.0, 0.05) var seuil_direction_accroche := 0.6
## Écart donné avec le mur quand on saute depuis le mur (m/s). Plus grand = on s'éloigne plus du mur.
@export_range(0.0, 15.0, 0.5) var repulsion_saut_mur := 1.5
## Force du saut depuis le mur, en part du saut normal (1 = pareil).
@export_range(0.0, 1.5, 0.05) var force_saut_mur := 1.0
## Temps (secondes) pendant lequel on ne peut pas se raccrocher juste après avoir lâché le mur. Plus petit = réaccroche plus rapide.
@export_range(0.0, 2.0, 0.05) var delai_reaccroche := 0.1
## Hissage libre : en maintenant la touche d'escalade face à un rebord à portée (de la taille du joueur environ), on se hisse même sans la griffe, et même depuis le sol. Décoché : le hissage demande la griffe, en l'air.
@export var hissage_libre := true
## Hauteur gagnée (mètres) quand on se hisse en haut d'un mur.
@export_range(0.5, 4.0, 0.1) var hauteur_hissage := 1.6
## Durée totale du hissage (secondes). Plus long = plus lent. Le hissage ne coûte pas d'endurance.
@export_range(0.3, 3.0, 0.05) var duree_hissage := 1.2
## Pendant le hissage, on peut sauter pour finir plus vite (sans coût d'endurance) : force de ce saut en part du saut normal.
@export_range(0.5, 2.0, 0.05) var force_saut_hissage := 1.2
## Vitesse vers l'avant (m/s) donnée au saut fait pendant le hissage.
@export_range(0.0, 10.0, 0.5) var vitesse_avant_saut_hissage := 3.0

@export_group("Saut")
## Force du saut (m/s vers le haut). 6.0 permet de monter sur un bloc d'environ 0,9 m. Plus grand = saut plus haut.
@export_range(1.0, 15.0, 0.1) var vitesse_saut := 6.0
## Temps de grâce (secondes) : on peut encore sauter juste après avoir quitté un bord. 0 = pas de temps de grâce.
@export_range(0.0, 0.4, 0.01) var delai_coyote := 0.12

@export_group("Planeur")
## Vitesse de descente (m/s) quand le planeur est ouvert. Elle est constante : on descend lentement en permanence. Plus petit = on tient plus longtemps en l'air.
@export_range(0.1, 10.0, 0.1) var vitesse_descente_planeur := 1.5
## Endurance minimale pour ouvrir le planeur (Y en l'air). 10 = une charge. Une fois ouvert, il se ferme quand l'endurance est vide.
@export_range(1.0, 100.0, 1.0) var endurance_min_planeur := 10.0
## Vitesse maximale (m/s) du planeur. L'élan qu'on a en l'ouvrant est limité à cette valeur, puis le planeur accélère jusqu'à elle.
@export_range(1.0, 30.0, 0.5) var vitesse_max_planeur := 9.0
## Accélération (m/s par seconde) du planeur quand on pousse le stick gauche vers l'avant (à fond), jusqu'à la vitesse maximale. Sans stick, la vitesse ne change pas.
@export_range(0.0, 20.0, 0.1) var acceleration_planeur := 3.0
## Freinage (m/s par seconde) du planeur quand on pousse le stick gauche vers l'arrière (à fond). On peut aller jusqu'à l'arrêt, et on descend toujours lentement.
@export_range(0.0, 20.0, 0.1) var freinage_planeur := 4.0
## Vitesse de virage (degrés par seconde) du planeur : la direction tourne vers celle du stick gauche. Sans stick, la direction ne change pas.
@export_range(10.0, 360.0, 5.0) var virage_planeur := 90.0
## Planeur : quand on sort d'un courant ascendant, la montée ne s'arrête pas d'un coup. Ce nombre (m/s par seconde) dit à quelle vitesse elle s'éteint. Petit = on monte encore longtemps après la sortie. Grand = ça s'arrête vite.
@export_range(0.5, 20.0, 0.5) var inertie_courant := 2.0
## Planeur : vitesse maximale (m/s) en marche arrière, quand on garde le stick gauche vers l'arrière. Comme en marche avant, la vitesse monte petit à petit, et le stick gauche/droite permet de tourner. 0 = on s'arrête seulement, sans reculer.
@export_range(0.0, 15.0, 0.5) var vitesse_recul_planeur := 4.5

@export_group("Nage")
## Vitesse (m/s) de nage, dans la direction où regarde la caméra. La marche est à 3, la course à 5,5.
@export_range(0.5, 10.0, 0.1) var vitesse_nage := 2.5
## Vitesse à laquelle on atteint la vitesse de nage (m/s par seconde). Plus grand = départ plus vif.
@export_range(0.5, 30.0, 0.5) var acceleration_nage := 6.0
## Vitesse à laquelle on s'arrête quand on lâche le stick (m/s par seconde). Plus grand = on s'arrête plus vite.
@export_range(0.5, 30.0, 0.5) var freinage_nage := 5.0

## Hauteur du centre du joueur par rapport à la surface de l'eau quand il flotte. Négatif = enfoncé : à -0,4, seule la tête dépasse. Plus haut = plus de corps hors de l'eau.
@export_range(-1.0, 1.0, 0.05) var flottaison_nage := -0.4

@export_group("Interaction")
## Distance (mètres) à laquelle on peut interagir avec l'objet que le viseur pointe (porte, coffre, potion...).
@export_range(1.0, 6.0, 0.1) var portee_interaction := 2.5
## Distance (mètres) à laquelle on peut voler la poche d'un ennemi qui ne t'a pas repéré (du centre du joueur au centre de l'ennemi).
@export_range(0.8, 3.0, 0.1) var distance_vol := 1.5
## Temps (secondes) pendant lequel il faut maintenir la touche d'interaction pour voler la poche d'un ennemi. Si l'ennemi te repère, si tu t'éloignes ou si tu lâches, le vol est à refaire depuis le début. 0 = instantané.
@export_range(0.0, 3.0, 0.05) var duree_vol := 0.8

@export_group("Regard")
## Sensibilité de la souris pour regarder autour. Plus grand = la caméra tourne plus vite.
@export_range(0.0005, 0.01, 0.0001) var sensi_souris := 0.0022
## Vitesse de rotation de la caméra avec le stick droit. Plus grand = plus rapide.
@export_range(0.5, 6.0, 0.1) var vitesse_regard_manette := 2.4
## Angle maximal pour regarder vers le haut ou le bas (en radians, 1.4 = environ 80 degrés).
@export_range(0.5, 1.57, 0.01) var limite_haut_bas := 1.4

@export_group("Coup d'épée")
## Temps (secondes) où l'épée est levée avant de frapper. Plus long = coup plus lisible, mais plus lent.
@export_range(0.05, 2.0, 0.01) var duree_elan := 0.45
## Temps (secondes) que dure le geste du coup, de l'épée levée à l'épée abattue. Très court = coup sec.
@export_range(0.02, 1.0, 0.01) var duree_impact := 0.12
## Temps (secondes) de récupération après le coup. Un nouveau coup est mémorisé et part à la fin. Plus long = enchaînement plus lent.
@export_range(0.05, 2.0, 0.01) var duree_recuperation := 0.5
## Dégâts d'un coup d'épée sans charge (les passives des pièces les augmentent). La charge les multiplie.
@export_range(1, 200, 1) var degats_coup := 10
## Vitesse de marche pendant le coup. 1 = normale, 0 = immobile.
@export_range(0.0, 1.0, 0.05) var marche_pendant_coup := 1.0

@export_group("Charge")
## Durée (secondes) d'une charge complète quand toute l'endurance est vide. La charge dure cette durée multipliée par la part d'endurance qui manque (après le coût du coup) : avec 1 s, il manque la moitié de la barre = 0,5 s. Ne dépend pas de la taille de la barre : un grand maximum d'endurance rend donc la charge plus rapide.
@export_range(0.1, 5.0, 0.05) var duree_charge_pleine := 1.0
## Dégâts à charge pleine = dégâts de base x ce nombre.
@export_range(1.0, 6.0, 0.1) var multiplicateur_charge := 2.5
## Forme de la montée des dégâts. 1 = proportionnel à la charge, 2 et plus = les petites charges rapportent très peu et le gros des dégâts vient de la charge presque pleine.
@export_range(1.0, 5.0, 0.1) var courbe_charge := 2.5
## Vitesse de marche pendant la charge de l'épée. 1 = normale, 0 = immobile.
@export_range(0.0, 1.0, 0.05) var marche_pendant_charge := 0.5
## Couleur de l'épée au repos.
@export var couleur_epee := Color(0.75, 0.75, 0.8)
## Couleur de l'épée quand la charge est pleine.
@export var couleur_epee_chargee := Color(1.0, 0.45, 0.1)
## Durée (secondes) du flash blanc sur l'arme quand la charge de l'épée ou le bandage de l'arbalète arrive au maximum. 0 = pas de flash.
@export_range(0.0, 1.0, 0.05) var duree_flash_charge := 0.25

@export_group("Arbalète")
## Durée (secondes) d'un bandage complet quand toute l'endurance est vide, comme la charge de l'épée : plus on est fatigué (en proportion de la barre), plus c'est long.
@export_range(0.1, 5.0, 0.05) var duree_bandage_plein := 1.0
## Temps minimum de bandage (secondes), même si on relâche tout de suite.
@export_range(0.0, 1.5, 0.05) var duree_bandage_min := 0.3
## Vitesse du carreau (m/s) quand l'arbalète est à peine bandée.
@export_range(5.0, 100.0, 1.0) var vitesse_fleche_min := 18.0
## Vitesse du carreau (m/s) quand l'arbalète est bandée à fond.
@export_range(5.0, 100.0, 1.0) var vitesse_fleche_max := 45.0
## Dégâts de base du carreau. Bandé à fond, le même multiplicateur de charge que l'épée s'applique.
@export_range(1, 100, 1) var degats_fleche := 10
## Nombre de flèches en réserve. Sans flèche, on ne peut pas bander.
@export_range(1, 20, 1) var fleches_max := 5
## Temps (secondes) pour récupérer une flèche, même pendant qu'on bande.
@export_range(0.5, 30.0, 0.5) var delai_recharge_fleche := 4.0
## Vitesse de marche quand l'arbalète est bandée. 1 = normale, 0 = immobile.
@export_range(0.0, 1.0, 0.05) var marche_pendant_bandage := 0.4
## Petit délai (secondes) après un tir avant de pouvoir bander de nouveau.
@export_range(0.0, 2.0, 0.05) var delai_entre_tirs := 0.3
## Vitesse du temps pendant le ralenti de visée (quand on bande ou qu'on vise le grappin en l'air). 1 = pas de ralenti, 0.25 = quatre fois plus lent. La visée reste à vitesse normale.
@export_range(0.05, 1.0, 0.05) var ralenti_vitesse := 0.25
## Si coché, le ralenti en l'air marche dès le départ quand on bande l'arbalète. Sinon, il faut une pièce portée avec la passive « Ralenti en l'air à l'arbalète ».
@export var ralenti_arbalete := false
## Durée maximale du ralenti de visée (secondes réelles). 0 = pas de ralenti.
@export_range(0.0, 5.0, 0.1) var ralenti_duree := 1.5
## Bond de tir : quand on tire en l'air, impulsion vers le haut. 1 = aussi fort qu'un saut normal, 0 = pas de bond. Limité par les flèches et l'endurance.
@export_range(0.0, 1.5, 0.05) var force_bond_tir := 1.0
## Si coché, le bond de tir en l'air marche dès le départ. Sinon, il faut une pièce portée avec la passive « Propulsion de l'arbalète en l'air ».
@export var bond_tir_arbalete := false
## Gravité du carreau. Plus grand = il tombe plus vite en vol.
@export_range(0.0, 30.0, 0.5) var gravite_fleche := 9.0
## Hauteur (mètres) de la zone de tête, en haut du corps de l'ennemi : un carreau qui la touche multiplie ses dégâts. 0 = pas de point faible.
@export_range(0.0, 0.9, 0.05) var zone_tete := 0.35
## Multiplicateur de dégâts d'un tir à la tête.
@export_range(1.0, 10.0, 0.1) var multiplicateur_tir_tete := 3.0
## Multiplicateur de dégâts d'un tir sur un ennemi qui n'a pas repéré le joueur. Se cumule avec le tir à la tête.
@export_range(1.0, 10.0, 0.1) var multiplicateur_discretion_arc := 2.0

@export_group("Grappin")
## Si coché, le ralenti en l'air marche dès le départ quand on vise le grappin. Sinon, il faut une pièce portée avec la passive « Ralenti en l'air au grappin ».
@export var ralenti_grappin := false
## Si coché, l'élan du grappin sur un rebord marche dès le départ. Sinon, il faut une pièce portée avec la passive « Propulsion du grappin sur un rebord ».
@export var elan_grappin := false
## Distance maximale (mètres) à laquelle le grappin peut s'accrocher.
@export_range(3.0, 40.0, 0.5) var portee_grappin := 12.0
## Vitesse de traction du joueur vers le mur (m/s). Plus grand = traction plus brutale.
@export_range(5.0, 80.0, 1.0) var vitesse_grappin := 30.0
## Nombre de charges du grappin. Une charge est dépensée à chaque tir.
@export_range(1, 5, 1) var charges_grappin_max := 1
## Temps (secondes) pour récupérer une charge. La recharge se fait seulement au sol.
@export_range(0.0, 20.0, 0.5) var delai_recharge_grappin := 3.0
## Vitesse de la pointe quand elle part (m/s). On la voit voler jusqu'au mur.
@export_range(20.0, 200.0, 5.0) var vitesse_pointe_grappin := 90.0
## Moment suspendu (secondes) : une fois la pointe plantée, le joueur flotte ce temps avant d'être tiré. 0 = pas de pause.
@export_range(0.0, 1.0, 0.05) var pause_grappin := 0.25
## Effet de caméra : le champ de vision se resserre pendant la pause, puis s'élargit pendant la traction. 0 = pas d'effet, 1 = normal, 2 = double.
@export_range(0.0, 2.0, 0.1) var effet_fov_grappin := 1.0
## Élan sur un rebord : après la traction, on est projeté dans le prolongement du grappin en gardant cette part de sa vitesse (1 = toute la vitesse). Maintenir la griffe jusqu'à l'arrivée annule l'élan : on se hisse.
@export_range(0.1, 1.0, 0.05) var inertie_elan_grappin := 0.35

@export_group("Objets de soin")
## Vie rendue par une petite potion.
@export_range(1, 500, 1) var soin_petite_potion := 25
## Vie rendue par une grande potion.
@export_range(1, 500, 1) var soin_grande_potion := 60
## Nombre maximum de potions de chaque sorte qu'on peut porter.
@export_range(1, 50, 1) var stock_max_objets := 5

@export_group("Magie")
## Magie au départ et maximum de la jauge (les passives des pièces peuvent l'augmenter). La magie ne se recharge pas toute seule : il faut des potions de magie.
@export_range(10.0, 500.0, 5.0) var magie_max := 100.0
## Magie rendue par une potion de magie.
@export_range(1.0, 500.0, 1.0) var magie_potion := 50.0
## Magie dépensée par seconde pendant que le mode vision est actif. Plus grand = il dure moins longtemps (avec 100 de magie et 5 par seconde : 20 secondes en tout).
@export_range(1.0, 60.0, 1.0) var cout_vision := 5.0
## Magie minimale pour lancer le mode vision. Évite de l'allumer pour une fraction de seconde.
@export_range(0.0, 100.0, 1.0) var magie_min_vision := 5.0
## Magie dépensée à chaque lecture de pensées en dialogue (croix haut). 10 = un dixième de la jauge de départ.
@export_range(0.0, 100.0, 1.0) var cout_lecture_pensee := 10.0
## Si coché, le monde passe en noir et blanc quand les lunettes de vision sont allumées (les ennemis et leur zone de vue gardent leurs couleurs).
@export var vision_noir_et_blanc := true
## Portée des lunettes (mètres) : seuls les ennemis à moins de cette distance apparaissent en mode vision (silhouette et zone de vue).
@export_range(3.0, 60.0, 1.0) var portee_lunettes := 15.0

@export_group("Neutralisation")
## Dégâts de la neutralisation : griffe sortie, foncer sur un ennemi qui n'a pas repéré le joueur (ou lui tomber dessus).
@export_range(1, 500, 1) var degats_neutralisation := 80
## Distance (mètres) à laquelle la neutralisation se déclenche.
@export_range(0.5, 3.0, 0.1) var portee_neutralisation := 1.5
## Vitesse minimale vers l'ennemi pour que ça compte comme foncer (m/s). La marche, même accroupi, suffit à 1.
@export_range(0.0, 10.0, 0.1) var vitesse_min_neutralisation := 1.0
## Délai (secondes) avant de pouvoir neutraliser de nouveau.
@export_range(0.0, 5.0, 0.1) var delai_neutralisation := 0.8

@export_group("Bruit")
## Distance (mètres) à laquelle un ennemi calme entend un tir. 0 = silencieux. Un mur entre eux réduit cette distance (réglage dans l'ennemi).
@export_range(0.0, 40.0, 0.5) var rayon_bruit_tir := 14.0
## Distance (mètres) à laquelle un ennemi calme entend un coup d'épée. 0 = silencieux.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_epee := 10.0
## Distance (mètres) à laquelle un ennemi calme entend la course. 0 = silencieux.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_course := 8.0
## Distance (mètres) à laquelle un ennemi calme entend la marche. Ça dépend de la vitesse : accroupi ou très lent, c'est silencieux. 0 = silencieux.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_marche := 3.5
## Distance (mètres) à laquelle un ennemi calme entend un atterrissage, pour une chute à la vitesse « Vitesse Chute Maximale » ou plus. Plus la chute est courte, plus le bruit diminue. 0 = silencieux.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_chute := 8.0
## Part du rayon d'atterrissage gardée pour une petite chute (juste à la vitesse « Vitesse Chute Bruyante »). 0,3 = 30 % du rayon maximal. 1 = tous les atterrissages font le même bruit.
@export_range(0.0, 1.0, 0.05) var part_bruit_chute_min := 0.3
## Vitesse de chute (m/s) à partir de laquelle l'atterrissage fait le bruit maximal.
@export_range(5.0, 40.0, 0.5) var vitesse_chute_maximale := 20.0
## Multiplicateur du bruit d'atterrissage quand on est accroupi (on amortit la chute). 0,5 = deux fois moins loin. 1 = pas de différence.
@export_range(0.0, 1.0, 0.05) var facteur_bruit_chute_accroupi := 0.5
## Distance (mètres) à laquelle un ennemi calme entend la glissade. 0 = silencieux.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_glissade := 6.0
## Distance (mètres) à laquelle un ennemi calme entend le grappin. 0 = silencieux. Les ennemis alertés dans ce rayon devinent aussi où tu atterris.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_grappin := 6.0
## Distance (mètres) à laquelle un ennemi calme entend un carreau se planter dans un mur ou le sol, à l'endroit de l'impact.
@export_range(0.0, 40.0, 0.5) var rayon_bruit_impact_fleche := 7.0
## En courant, un bruit est fait toutes les ... secondes. Plus petit = plus de bruit.
@export_range(0.2, 3.0, 0.1) var intervalle_bruit_course := 0.6
## En marchant debout, un bruit est fait toutes les ... secondes. Accroupi, c'est silencieux.
@export_range(0.2, 3.0, 0.1) var intervalle_bruit_marche := 0.9
## Vitesse de chute (m/s) à partir de laquelle l'atterrissage fait du bruit.
@export_range(2.0, 20.0, 0.5) var vitesse_chute_bruyante := 8.0

@export_group("Pièces de départ")
## Pièces portées au début de la partie (une par emplacement : armure, tête, poignet, accessoire). Si deux pièces visent le même emplacement, la première est gardée. Leurs bonus s'ajoutent aux stats tout de suite.
@export var pieces_de_depart: Array[PieceEquipement] = []
## Pièces possédées au début mais pas portées (le « sac »). On les équipe depuis la page Équipement du journal.
@export var pieces_sac_depart: Array[PieceEquipement] = []
## Pièce d'arme dominante portée quand le joueur a l'épée mais aucune pièce dans cet emplacement (case « Possédé » cochée, ou épée ramassée).
@export var piece_epee_defaut: PieceEquipement = preload("res://pieces/epee_base.tres")
## Pièce d'arme main gauche portée quand le joueur a la griffe mais aucune pièce dans cet emplacement.
@export var piece_griffe_defaut: PieceEquipement = preload("res://pieces/griffe_base.tres")

# Le sac : les pièces possédées mais pas portées.
var pieces_sac: Array[PieceEquipement] = []

# Pièces portées en ce moment : une case par emplacement (dans l'ordre de PieceEquipement.Emplacement), null si vide.
var pieces_portees: Array[PieceEquipement] = [null, null, null, null, null, null]

@export_group("Niveaux")
## XP nécessaire pour passer du niveau 1 au niveau 2. Chaque niveau gagné donne 1 point de compétence (les stats ne montent plus avec le niveau).
@export_range(10, 2000, 10) var xp_niveau_2 := 100
## Chaque niveau demande cette fois plus d'XP que le précédent (1.0 = toujours pareil, 1.3 = 30 % de plus à chaque niveau).
@export_range(1.0, 3.0, 0.05) var croissance_xp_par_niveau := 1.3
## Niveau maximum. Au maximum, l'XP n'est plus gagnée.
@export_range(2, 99, 1) var niveau_max := 20
## Multiplie toute l'XP gagnée (pour tester vite : 5.0 ou 10.0).
@export_range(0.1, 20.0, 0.1) var multiplicateur_xp := 1.0
## Pour tester : la touche F9 donne cette quantité d'XP. 0 = désactivé.
@export_range(0, 1000, 10) var xp_touche_test := 50

## Multiplie les points de maîtrise gagnés (pour tester vite : 5.0 ou 10.0). Les points ont les mêmes sources et les mêmes valeurs que l'XP.
@export_range(0.1, 20.0, 0.1) var multiplicateur_points := 1.0

## XP gagnée pour chaque ennemi neutralisé (une fois par ennemi).
@export_range(0, 500, 5) var xp_neutralisation := 30
## XP gagnée en volant un objet dans la poche d'un ennemi debout.
@export_range(0, 500, 5) var xp_vol := 20
## XP gagnée en fouillant un corps.
@export_range(0, 500, 5) var xp_fouille := 10
## XP gagnée en lisant une note pour la première fois.
@export_range(0, 500, 5) var xp_note := 10
## XP gagnée en obtenant une info ou une rumeur en dialogue.
@export_range(0, 500, 5) var xp_info := 15
## XP gagnée en ouvrant un coffre.
@export_range(0, 500, 5) var xp_coffre := 10
## XP gagnée en ouvrant une porte à clé.
@export_range(0, 500, 5) var xp_porte := 10
## XP gagnée en activant un mécanisme (levier) pour la première fois.
@export_range(0, 500, 5) var xp_mecanisme := 15
## XP gagnée en ouvrant une porte secrète pour la première fois.
@export_range(0, 500, 5) var xp_porte_secrete := 25

var niveau := 1
## Points de compétence gagnés (1 par niveau). Ils se dépenseront plus tard pour débloquer les passives des pièces.
var points_competence := 0
var xp := 0
# Maîtrise : les points gagnés par chaque pièce (pièce -> points). Une pièce garde ses points même quand elle est retirée.
var maitrise: Dictionary = {}
## Niveaux de maîtrise débloqués (avec un point de compétence), par pièce. Un niveau débloqué rend la passive permanente et ouvre la jauge du niveau suivant.
var debloque: Dictionary = {}

# Maximums et valeurs réelles : le réglage de base, plus les passives des pièces.
var vie_max_reelle: int:
	get:
		return maxi(1, points_de_vie_max + roundi(_bonus_passive(PieceEquipement.EFFET_VIE_MAX)))
var endurance_max_reelle: float:
	get:
		return maxf(10.0, endurance_max + _bonus_passive(PieceEquipement.EFFET_ENDURANCE_MAX))
var magie_max_reelle: float:
	get:
		return maxf(10.0, magie_max + _bonus_passive(PieceEquipement.EFFET_MAGIE_MAX))
var degats_coup_reels: float:
	get:
		return float(degats_coup) * (1.0 + _bonus_passive(PieceEquipement.EFFET_DEGATS_EPEE) / 100.0)
# Vitesse de charge (coup d'épée et bandage de l'arbalète) : +50 % = la charge est 50 % plus rapide.
var _facteur_charge: float:
	get:
		return 1.0 + _bonus_passive(PieceEquipement.EFFET_CHARGE) / 100.0
var duree_charge_pleine_reelle: float:
	get:
		return duree_charge_pleine / _facteur_charge
var duree_bandage_plein_reelle: float:
	get:
		return duree_bandage_plein / _facteur_charge
# Dégâts de base du carreau, avec les passives.
var degats_fleche_reels: float:
	get:
		return float(degats_fleche) * (1.0 + _bonus_passive(PieceEquipement.EFFET_DEGATS_ARBALETE) / 100.0)
var delai_recharge_fleche_reel: float:
	get:
		return delai_recharge_fleche
var delai_recharge_grappin_reel: float:
	get:
		return delai_recharge_grappin
# Vitesse de déplacement (marche, course, accroupi) et distance du dash : en pourcentage, avec les passives.
var vitesse_marche_reelle: float:
	get:
		return vitesse_marche * (1.0 + (_bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_MARCHE)) / 100.0)
var vitesse_course_reelle: float:
	get:
		return vitesse_course * (1.0 + (_bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_COURSE)) / 100.0)
# Temps de maintien pour voler une poche, raccourci par la passive « Vitesse du vol à la tire » (+100 = deux fois plus vite).
var duree_vol_reelle: float:
	get:
		return duree_vol / (1.0 + _bonus_passive(PieceEquipement.EFFET_VITESSE_VOL) / 100.0)
# Part des dégâts de chute qu'on subit vraiment (1 = tous, 0 = aucun), avec la passive.
var degats_chute_reduits: float:
	get:
		return maxf(0.0, 1.0 - _bonus_passive(PieceEquipement.EFFET_DEGATS_CHUTE) / 100.0)
# Courir accroupi : autorisé par la case du groupe Accroupi ou par une pièce.
var _sprint_accroupi_autorise: bool:
	get:
		return sprint_accroupi or _bonus_passive(PieceEquipement.EFFET_SPRINT_ACCROUPI) > 0.0
# Bruit fait quand on est accroupi (sprint, atterrissage) : réduit par la passive « Bruit accroupi ».
var _facteur_bruit_accroupi: float:
	get:
		return maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT_ACCROUPI) / 100.0)
# Coût du sprint en endurance par seconde, réduit par la passive (jamais moins de 10 % du coût de base).
var cout_course_reel: float:
	get:
		return cout_course * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_COUT_SPRINT) / 100.0)
# Vitesse accroupi : la vitesse de marche de base réduite, avec la passive générale et celle de l'accroupi (pas celle de la marche).
var vitesse_accroupie_reelle: float:
	get:
		return vitesse_marche * facteur_vitesse_accroupi * (1.0 + (_bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_ACCROUPI)) / 100.0)
var vitesse_esquive_reelle: float:
	get:
		return vitesse_esquive * (1.0 + _bonus_passive(PieceEquipement.EFFET_DASH) / 100.0)
# Hauteur des sauts : la passive est en pourcentage de hauteur (la hauteur dépend du carré de la vitesse du saut).
var vitesse_saut_reelle: float:
	get:
		return vitesse_saut * sqrt(1.0 + _bonus_passive(PieceEquipement.EFFET_SAUT) / 100.0)
# Les ennemis te repèrent plus lentement avec la passive de discrétion (jamais moins de 10 % de la vitesse de base). Lu par les ennemis.
var facteur_reperage_ennemis: float:
	get:
		# La passive générale, puis celle de la posture (debout ou accroupi).
		var effet_posture: int = PieceEquipement.EFFET_REPERAGE_ACCROUPI if _accroupi else PieceEquipement.EFFET_REPERAGE_DEBOUT
		return maxf(0.1, 1.0 - (_bonus_passive(PieceEquipement.EFFET_REPERAGE) + _bonus_passive(effet_posture)) / 100.0)
# Les bruits du déplacement, corrigés par les passives de bruit (jamais moins de 10 % du rayon de base).
var _facteur_bruit: float:
	get:
		return maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT) / 100.0)
# Bruit de la marche et bruit de la course (la glissade compte comme de la course) : en plus de la passive « Bruit des déplacements ».
var _facteur_bruit_marche: float:
	get:
		return _facteur_bruit * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT_MARCHE) / 100.0)
var _facteur_bruit_course: float:
	get:
		return _facteur_bruit * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT_COURSE) / 100.0)
var rayon_bruit_glissade_reel: float:
	get:
		return rayon_bruit_glissade * _facteur_bruit_course
var rayon_bruit_course_reel: float:
	get:
		return rayon_bruit_course * _facteur_bruit_course
var rayon_bruit_marche_reel: float:
	get:
		return rayon_bruit_marche * _facteur_bruit_marche
var rayon_bruit_chute_reel: float:
	get:
		return rayon_bruit_chute * _facteur_bruit * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT_CHUTE) / 100.0)

@export_group("Dialogue")
## Choix dans les listes de dialogue, en maintenant le stick ou la croix : temps (secondes) avant que la sélection avance toute seule d'un cran. Plus grand = plus facile de s'arrêter sur un choix précis.
@export_range(0.1, 2.0, 0.05) var delai_premier_cran_dialogue := 0.5
## Choix dans les listes de dialogue, stick maintenu : temps (secondes) entre deux crans ensuite.
@export_range(0.1, 2.0, 0.05) var delai_cran_dialogue := 0.35

@export_group("Vie")
## Points de vie maximum du joueur (les passives des pièces peuvent l'augmenter).
@export_range(1, 500, 1) var points_de_vie_max := 100
## Vie perdue quand on est écrasé (ascenseur) ou qu'on tombe hors de la carte.
@export_range(0, 200, 1) var degats_reapparition := 30
## Dégâts de chute : hauteur de chute (mètres) à partir de laquelle on perd de la vie à l'atterrissage. En dessous, aucun dégât. Les passives peuvent réduire les dégâts.
@export_range(1.0, 60.0, 0.5) var hauteur_chute_sans_degats := 12.0
## Dégâts de chute : hauteur de chute (mètres) à partir de laquelle l'atterrissage enlève toute la vie (mortel). Entre les deux hauteurs, les dégâts montent progressivement.
@export_range(2.0, 100.0, 0.5) var hauteur_chute_mortelle := 30.0
## Dégâts de chute : vie perdue (points) quand on tombe juste à la hauteur sans dégâts.
@export_range(0, 200, 1) var degats_chute_minimum := 10
## Fondu au noir à la réapparition : temps (secondes) pour devenir noir. Le joueur est figé pendant ce temps.
@export_range(0.0, 3.0, 0.05) var duree_entree_noir_reapparition := 0.3
## Fondu au noir à la réapparition : temps (secondes) où l'écran reste noir.
@export_range(0.0, 3.0, 0.05) var duree_noir_reapparition := 0.25
## Fondu au noir à la réapparition : temps (secondes) pour que l'écran s'éclaircisse.
@export_range(0.0, 3.0, 0.05) var duree_fondu_reapparition := 0.45

@export_group("Endurance")
## Endurance maximale du joueur (les passives des pièces peuvent l'augmenter). 10 d'endurance = 1 charge.
@export_range(10.0, 500.0, 1.0) var endurance_max := 100.0
## Endurance perdue à chaque coup d'épée, au début du coup. La charge ne coûte rien de plus.
@export_range(0.0, 200.0, 1.0) var cout_coup := 25.0
## Endurance perdue par seconde de course. À vide, on peut continuer de courir, mais l'endurance ne remonte pas tant qu'on court.
@export_range(0.0, 100.0, 0.5) var cout_course := 15.0
## Endurance perdue à chaque esquive.
@export_range(0.0, 200.0, 1.0) var cout_esquive := 20.0
## Endurance perdue à chaque saut depuis le mur (rester accroché ne coûte rien).
@export_range(0.0, 100.0, 0.5) var cout_saut_mur := 20.0
## Endurance perdue à chaque double saut (le deuxième saut en l'air, voir la case Double saut du groupe Saut). Il faut avoir un peu d'endurance pour le faire.
@export_range(0.0, 100.0, 0.5) var cout_double_saut := 10.0
## Endurance perdue par seconde de planeur ouvert, comme la course. Quand l'endurance est vide, le planeur se ferme.
@export_range(0.0, 100.0, 0.5) var cout_planeur := 10.0
## Endurance perdue à chaque tir d'arbalète, payée dès qu'on commence à bander.
@export_range(0.0, 200.0, 1.0) var cout_tir := 25.0
## Temps d'attente (secondes) sans rien dépenser avant que l'endurance revienne.
@export_range(0.0, 5.0, 0.05) var delai_regeneration := 0.8
## Vitesse de récupération de l'endurance (points par seconde), au repos et au sol.
@export_range(1.0, 200.0, 1.0) var vitesse_regeneration := 30.0

@onready var tete: Node3D = $Tete
@onready var zone_coup: Area3D = $ZoneCoup
@onready var pivot_epee: Node3D = $Tete/Camera/PivotEpee
@onready var epee: CSGBox3D = $Tete/Camera/PivotEpee/Epee
@onready var camera: Camera3D = $Tete/Camera
@onready var forme_joueur: CollisionShape3D = $Forme

var points_de_vie := 0
var endurance := 0.0
var magie := 0.0

var _delai_regeneration := 0.0
var _temps_coyote := 0.0
var _etat := Etat.REPOS
var _charge := 0.0
var _flash_charge := 0.0
var _montee_marche := 0.0
var _charge_etait_pleine := false
var _temps_charge := 0.0
var _materiau_epee := StandardMaterial3D.new()
var _temps_etat := 0.0
var _position_depart := Vector3.ZERO
var _hud: CanvasLayer
var _rayon_interaction := RayCast3D.new()
var _course_manette := false
var _attaque_memorisee := false
var _accroche := false
var _double_saut_fait := false
var _planeur_actif := false
var _image_eau := -100  # dernière image où une zone d'eau a signalé le joueur
var _surface_eau := 0.0  # hauteur de la surface de cette eau
var _nage := false
# Échelle : echelle.gd prévient le joueur à chaque image où il est dans sa zone. Il décide lui-même de s'accrocher.
var _sur_echelle := false
var _echelle: Node3D = null
var _image_echelle := -100
var _delai_echelle := 0.0   # après avoir lâché une échelle, pas de réaccrochage tout de suite
var _echelle_par_le_haut := false
var _sens_echelle := 1.0   # 1 : avancer monte (face à l'échelle), -1 : avancer descend (dos à l'échelle)
var _stick_echelle := false   # le stick est tenu : le sens est gardé tant qu'on ne le relâche pas
var _sortie_echelle := -1.0   # >= 0 : on passe le sommet de l'échelle
var _depart_sortie_echelle := Vector3.ZERO
var _cible_sortie_echelle := Vector3.ZERO
const DUREE_SORTIE_ECHELLE := 0.45
var _saut_sortie_eau := false  # vrai entre le saut de sortie de l'eau et l'atterrissage
var _temps_saut_eau := 0.0  # après un saut hors de l'eau, la nage est coupée un court instant
var _vitesse_planeur := 0.0
var _direction_planeur := Vector3.FORWARD
var _image_courant := -100
var _vitesse_courant := 0.0
var _etait_dans_courant := false
var _exige_relache := false
var _image_hissage_au_saut := -1
var _cible_maintien: Object
var _dialogue: Node
const DELAI_APPUI_COURT := 0.25
var _temps_maintien := 0.0
var _attend_apex := true
var _arme_accroche := false
var _image_plantage := -1
var _normale_mur := Vector3.ZERO
var _delai_accroche := 0.0
var _temps_hissage := -1.0
## Temps restant de la poussée en avant qui suit la fin du hissage (voir DUREE_POUSSEE_HISSAGE).
var _poussee_hissage := 0.0
var _cible_hissage := Vector3.ZERO
var _vitesse_avance_hissage := 2.0
var _direction_hissage := Vector3.ZERO
var _capsule: CapsuleShape3D
var _arc_equipe := false
var _tension := 0.0
var _ralenti_actif := false
var _ralenti_epuise := false
var _temps_ralenti := 0.0
var _ticks_normaux := 60
var _temps_bandage := 0.0
var _fleches := 0
var _temps_changement := -1.0
var _echange_fait := false
var _decalage_arme := 0.0
var _position_epee_base := Vector3.ZERO
var _griffe: Node3D
var _delai_neutralisation := 0.0
var _chute_amortie := false  # vrai après être tombé sur un ennemi à la griffe : le prochain atterrissage ne fait pas de dégâts
var _temps_coup_griffe := 0.0
var _profondeur_mur := 0.6
var _griffe_plantee := false
var _esquive_depuis_mur := false  # vrai le temps d'une image quand on s'élance depuis le mur : l'esquive part à l'opposé du mur si on poussait vers lui
var _temps_plantage := 0.0
var _point_plante := Vector3.ZERO
var _normale_plante := Vector3.ZERO
var _depart_pos := Vector3.ZERO
var _depart_quat := Quaternion.IDENTITY
var _sac := [0, 0, 0]
# Clés possédées (une par identifiant, par exemple « rouge »).
var _cles: Array[String] = []
var _favori_gauche := 0  # type d'objet associé à la croix gauche (0 petite potion, 1 grande potion)
var _favori_bas := 1  # type d'objet associé à la croix bas
var _temps_recharge_fleche := 0.0
var _delai_tir := 0.0
var _arc: Node3D
var _corde: CSGBox3D
var _fleche_arc: CSGBox3D
var _accroupi := false
# Vrai si le hissage a démarré accroupi : on reste accroupi pendant et après.
var _hissage_accroupi := false
# Vrai si le dernier rebord trouvé n'est passable qu'accroupi : le hissage passe alors en accroupi tout seul.
var _hissage_bas := false
var _plafond_bas_au_rebord := false
var _haut_rebord := INF  # hauteur du dessus du rebord visé (INF = inconnue)
var _montee_hissage := 1.6  # de combien on monte pendant ce hissage
var _y_depart_hissage := 0.0  # hauteur du joueur au début du hissage (pour savoir de combien il est vraiment monté)
var _temps_glissade := -1.0
var _temps_bruit_course := 0.0
var _temps_bruit_marche := 0.0
var _direction_glissade := Vector3.ZERO
var _delai_glissade := 0.0
var _baisse_glissade := 0.0
var _charges_grappin := 0
var _temps_recharge_grappin := 0.0
var _vise_grappin := false
var _grappin_actif := false
var _point_grappin := Vector3.ZERO
var _temps_grappin := 0.0
var _temps_pause := 0.0
var _elan_possible := false
var _elan_actif := false
var _point_elan := Vector3.ZERO
var _point_mur_grappin := Vector3.ZERO
var _sens_grappin := Vector3.FORWARD
var _fov_base := 75.0
var _retour_arme := false
var _dernier_point_sur := Vector3.ZERO
var _temps_stable := 0.0
var _reapparition_en_cours := false
var _temps_max_grappin := 1.0
var _grappin_vol := false
var _temps_vol := 0.0
var _duree_vol := 0.1
var _point_impact := Vector3.ZERO
var _normale_impact := Vector3.UP
var _masque_normal := 1
var _corde_grappin: MeshInstance3D
var _pointe_grappin: MeshInstance3D
var _bouche_grappin: Node3D
var _accroupi_manette := false
var _penche := Vector2.ZERO  # x : -1 gauche, 1 droite ; y : 0 à 1 vers le haut
var _penche_actif := false
var _penche_annule := false  # Y rappuyé pendant la pose gardée : elle est coupée jusqu'à ce qu'on lâche Y
var _penche_verrou := false  # la pose penchée continue après avoir lâché Y, tant que le stick gauche n'est pas revenu au centre
var decalage_penche := Vector3.ZERO  # de combien la tête est décalée par la pose penchée (monde) : les ennemis la voient
var _vision_active := false
var cache_dans_conduit := false  # invisible au fond d'un conduit (lu par les ennemis)
var _test_conduit_ms := -100000
var _vision_calque: CanvasLayer
var _vision_sous_vue: SubViewport
var _vision_camera: Camera3D
var _env_monde: Environment
var _nb_vision := 0.0  # 0 = couleurs, 1 = noir et blanc
var _env_adj_origine := false
var _env_sat_origine := 1.0
var _roue_ouverte := false
var _roue_choix := -1
var _roue_souris := Vector2.ZERO
var _temps_esquive := -1.0
## Vrai pendant la lecture d'une note (le joueur est figé). Réglé par la note.
var lecture_active := false
var _journal: CanvasLayer


## Appelé par une note lue pour la première fois : elle entre dans le journal.
func ajouter_note(titre: String, texte: String) -> void:
	_journal.call(&"ajouter_note", titre, texte)
	gagner_xp(xp_note)


## Appelé par une conversation : une information ou une rumeur obtenue entre dans la page « Infos et rumeurs » du journal.
func ajouter_info(titre: String, texte: String) -> void:
	_journal.call(&"ajouter_info", titre, texte)
	gagner_xp(xp_info)
var _direction_esquive := Vector3.ZERO


func _ready() -> void:
	# Le joueur continue de tourner pendant la pause de la roue (tout le reste est figé).
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	add_to_group(&"joueur")
	_ticks_normaux = Engine.physics_ticks_per_second
	# La flèche d'orientation sert seulement à placer le joueur dans l'éditeur.
	if has_node("IndicateurSens"):
		get_node("IndicateurSens").visible = false
	epee.material = _materiau_epee
	_habiller_epee()
	_position_epee_base = pivot_epee.position

	# On travaille sur une copie de la capsule pour pouvoir la raccourcir quand on s'accroupit.
	_capsule = (forme_joueur.shape as CapsuleShape3D).duplicate()
	_capsule.height = hauteur_debout
	forme_joueur.shape = _capsule

	# Un rayon part de la caméra : il sert à savoir ce que le joueur regarde de près.
	_rayon_interaction.target_position = Vector3(0.0, 0.0, -portee_interaction)
	_rayon_interaction.add_exception(self)
	# Le viseur voit aussi la couche 20 : les objets qu'on peut viser sans qu'ils bloquent le passage (notes).
	_rayon_interaction.collision_mask = 1 | (1 << 19)
	camera.add_child(_rayon_interaction)
	_position_depart = global_position
	_dernier_point_sur = global_position
	_creer_actions()
	_creer_interface()
	add_child(preload("res://scripts/touches.gd").new())
	_journal = preload("res://scripts/journal.gd").new()
	add_child(_journal)
	_journal.call(&"initialiser", self)
	_creer_arc()
	_creer_grappin_visuel()
	_fov_base = camera.fov
	_masque_normal = collision_mask
	_creer_griffe()
	_fleches = fleches_max
	_charges_grappin = charges_grappin_max
	# Le rayon ignore la zone de l'épée (qui est devant nous) et voit les petits objets.
	_rayon_interaction.collide_with_areas = true
	_rayon_interaction.add_exception(zone_coup)
	_afficher_objet()
	_hud.mettre_a_jour_fleches(_fleches, fleches_max, 0.0)
	_equiper_pieces_de_depart()
	_equiper_armes_possedees()
	for piece in pieces_sac_depart:
		if piece != null:
			pieces_sac.append(piece)
	points_de_vie = vie_max_reelle
	endurance = endurance_max_reelle
	magie = magie_max_reelle
	_mettre_a_jour_vie()
	_hud.mettre_a_jour_endurance(endurance, endurance_max_reelle)
	_actualiser_barre_magie()
	_afficher_objet()
	_actualiser_arme_en_main()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Menu pause (Échap / Start) et réglage de l'affichage.
	var menu = load("res://scripts/menu_pause.gd").new()
	menu.joueur = self
	add_child(menu)
	# Dialogue avec les PNJ (bandeau de texte, le jeu continue pendant ce temps).
	_dialogue = load("res://scripts/dialogue.gd").new()
	_dialogue.joueur = self
	add_child(_dialogue)


func _creer_interface() -> void:
	# L'interface (barre de vie, flash rouge) vit dans scripts/hud.gd.
	var script_hud: GDScript = load("res://scripts/hud.gd")
	_hud = script_hud.new()
	add_child(_hud)


func _mettre_a_jour_vie() -> void:
	_hud.mettre_a_jour_vie(points_de_vie, vie_max_reelle)


# Appelé par les ennemis. Si les PV tombent à zéro, on repart du début.
func prendre_coup(_direction: Vector3, degats: int = 1) -> void:
	# Pendant le début de l'esquive, on est intouchable.
	if _temps_esquive >= 0.0 and _temps_esquive < duree_invincibilite:
		return
	_perdre_vie(degats)


func _perdre_vie(degats: int) -> void:
	points_de_vie = maxi(points_de_vie - degats, 0)
	_mettre_a_jour_vie()

	_hud.flash_degats()

	if points_de_vie == 0:
		global_position = _position_depart
		velocity = Vector3.ZERO
		_changer_etat(Etat.REPOS)
		points_de_vie = vie_max_reelle
		_mettre_a_jour_vie()
		endurance = endurance_max_reelle
		_hud.mettre_a_jour_endurance(endurance, endurance_max_reelle)
		magie = magie_max_reelle
		_actualiser_barre_magie()
		_afficher_objet()


# --- Point sûr : on réapparaît là (avec une perte de vie) si on est écrasé ou si on tombe. ---

# On retient la dernière position stable : pieds sur un vrai sol, pas sur une plateforme mobile,
# et pas dans la zone d'un ascenseur (sinon on réapparaîtrait sous lui).
func _mettre_a_jour_point_sur(delta: float) -> void:
	var stable := is_on_floor() and not _accroche and not _grappin_actif \
			and _temps_hissage < 0.0 and get_platform_velocity().length() < 0.05
	if not stable:
		_temps_stable = 0.0
		return
	_temps_stable += delta
	if _temps_stable < 0.4:
		return
	for ascenseur in get_tree().get_nodes_in_group(&"ascenseurs"):
		if ascenseur.call(&"est_dans_emprise", global_position, 0.6):
			return
	_dernier_point_sur = global_position


# Appelé par un ascenseur qui écraserait le joueur.
func ecraser() -> void:
	_reapparaitre("Écrasé !")


func _reapparaitre(raison: String) -> void:
	if _reapparition_en_cours:
		return
	_reapparition_en_cours = true
	if _grappin_actif or _grappin_vol:
		_grappin_actif = false
		_grappin_vol = false
		collision_mask = _masque_normal
		_cacher_corde()
	_vise_grappin = false
	if _accroche:
		_lacher_mur()
	_temps_hissage = -1.0
	_temps_esquive = -1.0
	_temps_stable = 0.0
	velocity = Vector3.ZERO
	_hud.fondu_noir(duree_entree_noir_reapparition, duree_noir_reapparition, duree_fondu_reapparition)
	# On attend que l'écran soit noir, puis on déplace le joueur.
	await get_tree().create_timer(duree_entree_noir_reapparition, true, false, true).timeout
	global_position = _dernier_point_sur
	velocity = Vector3.ZERO
	annoncer("%s -%d PV" % [raison, degats_reapparition])
	_perdre_vie(degats_reapparition)
	_reapparition_en_cours = false


# L'endurance revient seulement quand on est au repos, au sol, après un court délai.
# Pendant un saut, elle ne revient pas (mais le saut ne coûte rien).
func _regenerer_endurance(delta: float) -> void:
	if _etat != Etat.REPOS or endurance >= endurance_max_reelle or (not is_on_floor() and not _nage) or _temps_esquive >= 0.0 or _accroche or _tension > 0.0:
		return
	if _delai_regeneration > 0.0:
		_delai_regeneration -= delta
		return
	endurance = minf(endurance + vitesse_regeneration * (1.0 + _bonus_passive(PieceEquipement.EFFET_REGEN_ENDURANCE) / 100.0) * delta, endurance_max_reelle)
	_hud.mettre_a_jour_endurance(endurance, endurance_max_reelle)


# --- Escalade : en l'air, face à un mur, on maintient la touche pour planter la griffe. ---

# Lance un rayon horizontal depuis le joueur (à une hauteur donnée) et renvoie ce qu'il touche.
func _lancer_rayon_mur(hauteur: float, direction: Vector3) -> Dictionary:
	var origine := global_position + Vector3(0.0, hauteur, 0.0)
	var requete := PhysicsRayQueryParameters3D.create(origine, origine + direction * distance_accroche)
	requete.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(requete)


# Cherche un mur tout autour du joueur (devant, sur les côtés et dans le dos).
# Le mur le plus proche gagne, avec une petite préférence pour celui qui est devant.
func _chercher_mur_autour() -> Dictionary:
	var avant := -global_transform.basis.z
	avant.y = 0.0
	avant = avant.normalized()
	var meilleur := {}
	var meilleur_score := INF
	for angle: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var direction := avant.rotated(Vector3.UP, deg_to_rad(angle))
		var impact := _lancer_rayon_mur(0.0, direction)
		# On ne garde que les surfaces à peu près verticales, vues de face.
		if impact.is_empty() or absf(impact["normal"].y) > 0.3 or impact["normal"].dot(direction) > -0.5:
			continue
		var score := global_position.distance_to(impact["position"]) + absf(angle) / 180.0 * 0.15
		if score < meilleur_score:
			meilleur_score = score
			meilleur = impact
	return meilleur


# Vrai rebord : rien devant la tête ET un vrai dessus de mur juste sous le niveau de la tête.
# Sur le côté d'un mur (coin extérieur), il n'y a pas de dessus de mur : pas de hissage.
func _est_un_rebord(impact: Dictionary) -> bool:
	_hissage_bas = false
	if _est_un_rebord_debout(impact):
		# Le dessus du rebord est dégagé à hauteur de tête, mais un linteau ou un plafond peut empêcher de se tenir debout dessus
		# (fenêtre, conduit) : si on passe accroupi, on se baisse tout seul pour se hisser.
		var haut_debout := _haut_rebord
		if _plafond_au_dessus_du_rebord(impact, haut_debout, hauteur_debout) \
				and not _plafond_au_dessus_du_rebord(impact, haut_debout, hauteur_accroupie):
			_hissage_bas = true
		_haut_rebord = haut_debout
		return true
	# Trop bas pour passer debout : on regarde si on passe accroupi.
	if _est_un_rebord_accroupi(impact):
		# On ne se baisse que s'il n'y a vraiment pas la place pour passer debout au-dessus du rebord.
		_hissage_bas = _plafond_bas_au_rebord
		return true
	return false


# Rebord où l'espace au-dessus est trop bas pour passer debout, mais assez haut pour passer accroupi.
func _est_un_rebord_accroupi(impact: Dictionary) -> bool:
	var normale: Vector3 = impact["normal"]
	var dessus := {}
	for hauteur: float in [0.8, 0.6, 0.4, 0.2]:
		var depart: Vector3 = impact["position"] - normale * 0.1
		depart.y = global_position.y + hauteur
		var requete := PhysicsRayQueryParameters3D.create(depart, depart + Vector3.DOWN * 1.5)
		requete.exclude = [get_rid()]
		var touche := get_world_3d().direct_space_state.intersect_ray(requete)
		# Le dessus doit appartenir au rebord lui-même : sinon on touche le sol sous un mur trop haut.
		if not touche.is_empty() and touche["normal"].y > 0.7 and touche["collider"] == impact["collider"]:
			dessus = touche
			break
	if dessus.is_empty():
		return false
	var haut: float = dessus["position"].y
	# Le mur continue juste au-dessus (blocs empilés) : ce n'est pas le vrai haut du rebord.
	if _mur_continue_au_dessus(impact, haut):
		return false
	_haut_rebord = haut
	# Assez de place au-dessus du rebord pour un joueur accroupi, au bord et un peu plus loin.
	for decalage: float in [0.15, 0.6]:
		var point: Vector3 = impact["position"] - normale * decalage
		point.y = haut + 0.05
		var requete := PhysicsRayQueryParameters3D.create(point, point + Vector3.UP * hauteur_accroupie)
		requete.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(requete).is_empty():
			return false
	# Debout, y a-t-il la place au-dessus du rebord ?
	_plafond_bas_au_rebord = false
	for decalage: float in [0.15, 0.6]:
		var point_haut: Vector3 = impact["position"] - normale * decalage
		point_haut.y = haut + 0.05
		var requete_haut := PhysicsRayQueryParameters3D.create(point_haut, point_haut + Vector3.UP * hauteur_debout)
		requete_haut.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(requete_haut).is_empty():
			_plafond_bas_au_rebord = true
	return true


# Vrai si quelque chose bouche l'espace d'une certaine hauteur au-dessus du rebord (au bord et un peu plus loin).
func _plafond_au_dessus_du_rebord(impact: Dictionary, haut: float, hauteur: float) -> bool:
	var normale: Vector3 = impact["normal"]
	for decalage: float in [0.15, 0.6]:
		var point: Vector3 = impact["position"] - normale * decalage
		point.y = haut + 0.05
		var requete := PhysicsRayQueryParameters3D.create(point, point + Vector3.UP * hauteur)
		requete.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(requete).is_empty():
			return true
	return false


func _est_un_rebord_debout(impact: Dictionary) -> bool:
	var normale: Vector3 = impact["normal"]
	if not _lancer_rayon_mur(HAUTEUR_RAYON_HAUT, -normale).is_empty():
		return false
	var depart: Vector3 = impact["position"] - normale * 0.1
	depart.y = global_position.y + HAUTEUR_RAYON_HAUT + 0.2
	var requete := PhysicsRayQueryParameters3D.create(depart, depart + Vector3.DOWN * 1.5)
	requete.exclude = [get_rid()]
	var dessus := get_world_3d().direct_space_state.intersect_ray(requete)
	if not dessus.is_empty() and dessus["normal"].y > 0.7:
		# Le mur continue juste au-dessus (blocs empilés) : ce n'est pas le vrai haut du rebord.
		if _mur_continue_au_dessus(impact, dessus["position"].y):
			return false
		_haut_rebord = dessus["position"].y
		return true
	return false


# Vrai si, juste au-dessus de ce haut de bloc, la même paroi continue (deux blocs empilés qui forment un seul mur).
func _mur_continue_au_dessus(impact: Dictionary, haut: float) -> bool:
	var normale: Vector3 = impact["normal"]
	var plus_haut := _lancer_rayon_mur(haut + 0.1 - global_position.y, -normale)
	if plus_haut.is_empty():
		return false
	var ecart: float = ((plus_haut["position"] as Vector3) - (impact["position"] as Vector3)).dot(normale)
	return absf(ecart) < 0.2


# Se hisser sur un rebord proche en maintenant la touche d'escalade, même sans griffe.
# Avec la griffe en l'air, c'est l'escalade normale qui s'en charge.
func _essayer_hissage_libre() -> bool:
	if not hissage_libre or not Input.is_action_pressed(&"accrocher"):
		return false
	# Contrôle simplifié : griffe sortie (LT maintenu) = pas de hissage automatique.
	if controle_simplifie and possede_griffe:
		return false
	if possede_griffe and not is_on_floor():
		return false
	if _accroche or _temps_hissage >= 0.0 or _etat != Etat.REPOS or _delai_accroche > 0.0 \
			or _grappin_actif or _tension > 0.0:
		return false
	# Il faut pousser le stick vers le mur, pour ne pas grimper par accident.
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	if entree.length() < 0.5:
		return false
	var avant := global_transform.basis * Vector3(entree.x, 0.0, entree.y)
	avant.y = 0.0
	avant = avant.normalized()
	var cible := _lancer_rayon_mur(0.0, avant)
	if cible.is_empty():
		cible = _lancer_rayon_mur(-0.5, avant)
	if cible.is_empty() or absf(cible["normal"].y) > 0.3 or cible["normal"].dot(avant) > -seuil_direction_accroche:
		return false
	if not _est_un_rebord(cible):
		return false
	_temps_esquive = -1.0
	_lancer_hissage(-cible["normal"], cible)
	return true


# Contrôle simplifié : un appui sur saut au sol, face à un rebord à portée, hisse au lieu de sauter.
# Direction : le stick s'il est poussé, sinon le regard.
func _essayer_hissage_au_saut() -> bool:
	if not controle_simplifie or not is_on_floor() or not Input.is_action_just_pressed(&"sauter"):
		return false
	if _accroche or _temps_hissage >= 0.0 or _etat != Etat.REPOS or _delai_accroche > 0.0 \
			or _grappin_actif or _tension > 0.0:
		return false
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	var avant := -global_transform.basis.z
	if entree.length() >= 0.5:
		avant = global_transform.basis * Vector3(entree.x, 0.0, entree.y)
	avant.y = 0.0
	avant = avant.normalized()
	var cible := _lancer_rayon_mur(0.0, avant)
	if cible.is_empty():
		cible = _lancer_rayon_mur(-0.5, avant)
	if cible.is_empty() or absf(cible["normal"].y) > 0.3 or cible["normal"].dot(avant) > -seuil_direction_accroche:
		return false
	if not _est_un_rebord(cible):
		return false
	_temps_esquive = -1.0
	# Le même appui ne doit pas déclencher aussi le saut du hissage ou un saut normal.
	_image_hissage_au_saut = Engine.get_physics_frames()
	_lancer_hissage(-cible["normal"], cible)
	return true


func _lancer_hissage(direction: Vector3, impact := {}) -> void:
	# On ne monte que de ce qu'il faut pour être au-dessus du rebord (et au plus "Hauteur Hissage"), pour ne pas retomber ensuite.
	_montee_hissage = hauteur_hissage
	if _haut_rebord != INF:
		var pieds := global_position.y - hauteur_debout * 0.5
		# Pas de plafond à "Hauteur Hissage" ici : un rebord détecté plus haut que ça doit quand même être atteint d'un seul hissage.
		_montee_hissage = clampf(_haut_rebord - pieds + 0.15, 0.3, maxf(hauteur_hissage, 2.5))
	_haut_rebord = INF
	# Point d'arrivée sur le rebord : un peu au delà du bord, là où le rayon a touché. Le joueur y va tout droit,
	# même sur un coin ou si le stick est relâché (il ne glisse plus le long des deux faces).
	if impact.is_empty():
		_cible_hissage = global_position + direction * 0.9
	else:
		_cible_hissage = (impact["position"] as Vector3) - (impact["normal"] as Vector3) * DISTANCE_AU_DELA_REBORD
	_cible_hissage.y = global_position.y
	var vers_cible := _cible_hissage - global_position
	vers_cible.y = 0.0
	# Vitesse d'avance : celle qu'il faut pour arriver pile à la fin du hissage (jamais moins que la vitesse de base).
	_vitesse_avance_hissage = clampf(vers_cible.length() / maxf(duree_hissage * 0.55, 0.05), VITESSE_HISSAGE, VITESSE_MAX_HISSAGE)
	_hissage_accroupi = _accroupi or _hissage_bas
	if _accroupi and not Input.is_action_pressed(&"s_accroupir"):
		_accroupi_manette = true
	velocity = Vector3.ZERO
	_direction_hissage = direction
	_y_depart_hissage = global_position.y
	_temps_hissage = 0.0


# Vitesse horizontale pour aller vers le point d'arrivée du hissage, sans le dépasser. Zéro une fois arrivé.
func _vers_cible_hissage(delta: float, vitesse: float) -> Vector3:
	var vers := _cible_hissage - global_position
	vers.y = 0.0
	if vers.length() < 0.04 or vitesse <= 0.0:
		return Vector3.ZERO
	return vers.normalized() * minf(vitesse, vers.length() / maxf(delta, 0.001))


func _lacher_mur() -> void:
	_accroche = false
	_double_saut_fait = false
	_delai_accroche = delai_reaccroche


# Renvoie true tant qu'on est accroché (dans ce cas, le déplacement normal est ignoré).
func _mettre_a_jour_escalade(delta: float) -> bool:
	# Contrôle simplifié : on ne s'accroche ou ne se hisse en l'air qu'après un appui sur saut depuis le sol.
	if controle_simplifie:
		if is_on_floor():
			_arme_accroche = false
		if Input.is_action_just_pressed(&"sauter") or _temps_esquive >= 0.0:
			_arme_accroche = true
	if _delai_accroche > 0.0:
		_delai_accroche -= delta
	# Un hissage lancé va toujours jusqu'au bout : pas de nouvel accrochage au mur pendant qu'on se hisse
	# (sinon la griffe se replante, le hissage reste figé, et lâcher le bouton fait tomber).
	if _temps_hissage >= 0.0:
		return false
	# Contrôle simplifié : saut au sol face à un rebord = hissage.
	if _essayer_hissage_au_saut():
		return false
	# Hissage libre : touche maintenue face à un rebord à portée, avec ou sans griffe, au sol ou en l'air.
	if _essayer_hissage_libre():
		return false
	# Contrôle simplifié : la griffe se plante toute seule. Maintenir LT l'empêche, ou décroche si on est déjà accroché.
	var veut := _veut_griffe()
	if controle_simplifie:
		veut = possede_griffe and not Input.is_action_pressed(&"accrocher")
	# Contrôle simplifié : après un saut depuis le sol, la griffe ne se plante qu'une fois passé le haut du saut.
	if is_on_floor():
		_attend_apex = true
	elif velocity.y <= 0.0 or _temps_esquive >= 0.0:
		_attend_apex = false
	# Après un saut depuis le mur, il faut relâcher puis rappuyer pour se replanter.
	if not veut:
		_exige_relache = false

	if not _accroche:
		if not veut or _exige_relache or is_on_floor() or _delai_accroche > 0.0 \
				or _etat != Etat.REPOS:
			return false
		var avant := -global_transform.basis.z
		avant.y = 0.0
		var impact := _chercher_mur_autour()
		# Juste après un saut de mur, on cherche aussi vers le dernier mur : on se réaccroche
		# sans devoir relâcher puis rappuyer.
		if impact.is_empty() and _normale_mur != Vector3.ZERO:
			impact = _lancer_rayon_mur(0.0, -_normale_mur)
		# Rebord : si on est monté au niveau du haut du mur, on se hisse tout de suite,
		# sans attendre de redescendre.
		var bas := _lancer_rayon_mur(-0.5, avant.normalized())
		var cible: Dictionary = impact if not impact.is_empty() else bas
		# Il faut pousser le stick vers le mur, comme pour le hissage libre.
		var entree_mur := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
		var vers_cible := 0.0
		if not cible.is_empty():
			vers_cible = (global_transform.basis * Vector3(entree_mur.x, 0.0, entree_mur.y)).dot(-cible["normal"])
		if not cible.is_empty() and absf(cible["normal"].y) <= 0.3 and vers_cible > 0.1 \
				and _est_un_rebord(cible) and (not controle_simplifie or _arme_accroche):
			_temps_esquive = -1.0
			_lancer_hissage(-cible["normal"], cible)
			return false
		# Sans endurance, on ne peut plus planter la griffe (mais on peut encore se hisser).
		if endurance <= 0.0 or impact.is_empty():
			return false
		var normale: Vector3 = impact["normal"]
		# On ne s'accroche qu'à une surface à peu près verticale.
		if absf(normale.y) > 0.3:
			return false
		if controle_simplifie and (_attend_apex or not _arme_accroche):
			return false
		# Il faut pousser le stick vers le mur pour planter la griffe.
		if (global_transform.basis * Vector3(entree_mur.x, 0.0, entree_mur.y)).dot(-normale) <= seuil_direction_accroche:
			return false
		_accroche = true
		_image_plantage = Engine.get_physics_frames()
		# On peut planter la griffe pendant une esquive : elle s'arrête là.
		_temps_esquive = -1.0
		_normale_mur = normale
		velocity = Vector3.ZERO

	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	var contre_mur := _lancer_rayon_mur(0.0, -_normale_mur)
	if not veut or contre_mur.is_empty() or is_on_floor():
		_lacher_mur()
		return false
	_normale_mur = contre_mur["normal"]
	# Distance du mur vue de la caméra : c'est là que la griffe vient se planter.
	_profondeur_mur = maxf((contre_mur["position"] - camera.global_position).dot(-camera.global_transform.basis.z), 0.3)

	# Esquive depuis le mur (bottes) : on se détache, l'esquive normale part juste après (même coût, même bond).
	if possede_bottes and Input.is_action_just_pressed(&"esquiver") and endurance > 0.0 \
			and (_temps_esquive < 0.0 or _temps_esquive >= delai_relance_esquive):
		_esquive_depuis_mur = true
		_lacher_mur()
		return false

	# Saut depuis le mur : on se détache et on est projeté loin du mur et vers le haut.
	# Contrôle simplifié : l'appui sur saut qui vient de planter la griffe ne fait pas aussi sauter du mur.
	if Input.is_action_just_pressed(&"sauter") and endurance > 0.0 \
			and not (controle_simplifie and Engine.get_physics_frames() == _image_plantage):
		_depenser_endurance(cout_saut_mur)
		velocity = _normale_mur * repulsion_saut_mur + Vector3.UP * vitesse_saut * force_saut_mur
		_attend_apex = false
		_lacher_mur()
		return false

	# Haut du mur : plus rien devant la tête, on se hisse par-dessus le rebord.
	# On se hisse en poussant vers le mur, où qu'il soit par rapport au regard.
	var vers_mur := (global_transform.basis * Vector3(entree.x, 0.0, entree.y)).dot(-_normale_mur)
	if vers_mur > 0.1 and _est_un_rebord(contre_mur):
		_lancer_hissage(-_normale_mur, contre_mur)
		_lacher_mur()
		return false

	# Accroché : on reste en place, la griffe tient. On ne grimpe qu'en sautant de mur en mur.
	velocity = -_normale_mur
	return true


# Accroupi : la capsule de collision raccourcit (le bas reste au sol) et la caméra descend.
# On ne se relève que s'il y a assez de place au-dessus de la tête.
func _mettre_a_jour_accroupi(delta: float) -> void:
	if Input.is_action_just_pressed(&"accroupi_manette"):
		_accroupi_manette = not _accroupi_manette
	# Accroché au mur ou en train de se hisser : on ne peut pas être accroupi.
	if _accroche or _sur_echelle or (_temps_hissage >= 0.0 and not _hissage_accroupi):
		_accroupi_manette = false
	# Hissage dans un passage trop bas pour être debout : on se baisse tout seul, sans tenir la touche.
	var hissage_bas := _temps_hissage >= 0.0 and _hissage_bas
	var veut := (Input.is_action_pressed(&"s_accroupir") or _accroupi_manette or hissage_bas) \
			and not _accroche and not _sur_echelle and (_temps_hissage < 0.0 or _hissage_accroupi)
	if veut:
		_accroupi = true
	elif _accroupi:
		if not test_move(global_transform, Vector3.UP * (hauteur_debout - _capsule.height)):
			_accroupi = false

	var hauteur_cible := hauteur_accroupie if _accroupi else hauteur_debout
	var hauteur := move_toward(_capsule.height, hauteur_cible, vitesse_accroupissement * delta)
	_capsule.height = hauteur
	forme_joueur.position.y = -(hauteur_debout - hauteur) / 2.0
	_baisse_glissade = move_toward(_baisse_glissade, 0.15 * effet_glissade if _temps_glissade >= 0.0 else 0.0, 1.5 * delta)
	tete.position.y = forme_joueur.position.y + hauteur / 2.0 - DECALAGE_YEUX - _baisse_glissade


# Se pencher : on maintient Y (Alt au clavier) et on pousse le stick gauche vers la gauche, la droite ou le haut.
# Seule la caméra bouge (le corps reste caché, les ennemis ne te repèrent pas pour ça). Un mur arrête la tête.
func _mettre_a_jour_penche(delta: float) -> void:
	var autorise := _etat == Etat.REPOS and is_on_floor() and not _sur_echelle \
			and not _accroche and _temps_hissage < 0.0 and not _grappin_actif \
			and _temps_glissade < 0.0 and _temps_esquive < 0.0
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	# Y lance la pose. On peut ensuite lâcher Y : elle dure tant que le stick gauche n'est pas revenu au centre
	# (on peut alors orienter la caméra au stick droit, bander et tirer penché).
	# Rappuyer sur Y pendant la pose gardée la coupe : le joueur repart au stick (jusqu'à ce qu'on lâche Y).
	var y_presse := Input.is_action_pressed(&"pencher")
	if not y_presse:
		_penche_annule = false
	if not autorise:
		_penche_verrou = false
	elif Input.is_action_just_pressed(&"pencher") and _penche_verrou:
		_penche_verrou = false
		_penche_annule = true
	elif y_presse and not _penche_annule:
		_penche_verrou = true
	elif not y_presse and entree.length() < 0.1:
		_penche_verrou = false
	_penche_actif = autorise and not _penche_annule and (y_presse or _penche_verrou)
	var cible := Vector2.ZERO
	if _penche_actif:
		cible = Vector2(entree.x, maxf(-entree.y, 0.0))
	_penche = _penche.lerp(cible, 1.0 - exp(-vitesse_penche * delta))
	var lateral := _penche.x * penche_distance
	var haut := _penche.y * penche_hauteur
	var origine := tete.global_position
	var espace := get_world_3d().direct_space_state
	# Un mur ou un plafond arrête la tête (on garde un peu de marge pour ne pas traverser avec la caméra).
	if absf(lateral) > 0.001:
		var sens := global_transform.basis.x * signf(lateral)
		var requete := PhysicsRayQueryParameters3D.create(origine, origine + sens * (absf(lateral) + 0.25))
		requete.exclude = [get_rid()]
		var impact := espace.intersect_ray(requete)
		if not impact.is_empty():
			lateral = signf(lateral) * minf(absf(lateral), maxf(origine.distance_to(impact["position"]) - 0.25, 0.0))
	if haut > 0.001:
		var requete_haut := PhysicsRayQueryParameters3D.create(origine, origine + Vector3.UP * (haut + 0.15))
		requete_haut.exclude = [get_rid()]
		var impact_haut := espace.intersect_ray(requete_haut)
		if not impact_haut.is_empty():
			haut = minf(haut, maxf(origine.distance_to(impact_haut["position"]) - 0.15, 0.0))
	camera.position = Vector3(lateral, haut, 0.0)
	decalage_penche = global_transform.basis * Vector3(lateral, haut, 0.0)
	camera.rotation.z = -deg_to_rad(penche_angle) * clampf(lateral / maxf(penche_distance, 0.01), -1.0, 1.0)


# On interagit seulement avec ce que le viseur (centre de l'écran) pointe, de près.
# Appelé par un PNJ : ouvre le bandeau de dialogue.
func ouvrir_dialogue(pnj: Node, nom: String, repliques: Array[String]) -> void:
	if _dialogue != null:
		_dialogue.call(&"ouvrir", pnj, nom, repliques)


# Appelé par un PNJ qui a des thèmes de conversation (fichier de conversation).
func ouvrir_conversation(pnj: Node, nom: String, donnees: Dictionary) -> void:
	if _dialogue != null:
		_dialogue.call(&"ouvrir_conversation", pnj, nom, donnees)


# Appelé par un receleur : ouvre le bandeau de dialogue avec l'offre de rachat du butin.
func ouvrir_commerce(pnj: Node, nom: String, accueil: String, categories: PackedStringArray, taux: float, au_revoir: String) -> void:
	if _dialogue != null:
		_dialogue.call(&"ouvrir_commerce", pnj, nom, accueil, categories, taux, au_revoir)


func _arreter_maintien() -> void:
	if _temps_maintien > 0.0 or _cible_maintien != null:
		_hud.progression_interaction(0.0)
	_temps_maintien = 0.0
	_cible_maintien = null


func _gerer_interaction(delta: float) -> void:
	var cible := _rayon_interaction.get_collider()
	var texte := ""
	if cible != null and cible.has_method(&"texte_interaction"):
		texte = str(cible.call(&"texte_interaction"))
	# Une porte secrète n'affiche rien mais réagit quand même à la touche.
	var secret: bool = texte == "" and cible != null and cible.has_method(&"interaction_cachee") \
			and cible.call(&"interaction_cachee")
	# Rien à l'écran quand on survole : seul le viseur change.
	_hud.afficher_invite("")
	_hud.viser_interactif(texte != "")
	# Interaction à maintenir (vol à la tire) : il faut garder la touche enfoncée sur la même cible.
	var duree_maintien := 0.0
	if texte != "" and cible.has_method(&"duree_maintien"):
		duree_maintien = float(cible.call(&"duree_maintien"))
	if duree_maintien > 0.0:
		var meme_cible := is_instance_valid(_cible_maintien) and cible == _cible_maintien
		# Un PNJ qu'on peut aussi voler : un appui court lui parle, un appui maintenu lui vole sa poche.
		var parle_au_tap: bool = cible.has_method(&"peut_parler_au_tap") and cible.call(&"peut_parler_au_tap")
		if parle_au_tap and meme_cible and Input.is_action_just_released(&"interagir") \
				and _temps_maintien < DELAI_APPUI_COURT:
			_arreter_maintien()
			cible.call(&"parler", self)
			return
		if _etat == Etat.REPOS and Input.is_action_pressed(&"interagir") \
				and (meme_cible or Input.is_action_just_pressed(&"interagir")):
			_cible_maintien = cible
			_temps_maintien += delta
			# L'anneau n'apparaît qu'après l'appui court, pour ne pas clignoter quand on veut juste parler.
			var anneau_visible := not parle_au_tap or _temps_maintien >= DELAI_APPUI_COURT
			_hud.progression_interaction(_temps_maintien / duree_maintien if anneau_visible else 0.0)
			if _temps_maintien >= duree_maintien:
				_arreter_maintien()
				cible.call(&"interagir", self)
		else:
			_arreter_maintien()
		return
	_arreter_maintien()
	if (texte != "" or secret) and _etat == Etat.REPOS and Input.is_action_just_pressed(&"interagir"):
		# Un message explicatif s'affiche seulement quand on interagit (porte verrouillée...).
		if cible.has_method(&"message_interaction"):
			var message := str(cible.call(&"message_interaction"))
			if message != "":
				annoncer(message)
		cible.call(&"interagir", self)


func _depenser_endurance(quantite: float) -> void:
	endurance = maxf(endurance - quantite, 0.0)
	_delai_regeneration = delai_regeneration
	_hud.mettre_a_jour_endurance(endurance, endurance_max_reelle)


func _creer_actions() -> void:
	# Les touches sont physiques : W A S D correspondent à Z Q S D sur un clavier AZERTY.
	_ajouter_action(&"avancer", [_touche(KEY_W), _axe(JOY_AXIS_LEFT_Y, -1.0)])
	_ajouter_action(&"reculer", [_touche(KEY_S), _axe(JOY_AXIS_LEFT_Y, 1.0)])
	_ajouter_action(&"gauche", [_touche(KEY_A), _axe(JOY_AXIS_LEFT_X, -1.0)])
	_ajouter_action(&"droite", [_touche(KEY_D), _axe(JOY_AXIS_LEFT_X, 1.0)])
	_ajouter_action(&"regard_gauche", [_axe(JOY_AXIS_RIGHT_X, -1.0)])
	_ajouter_action(&"regard_droite", [_axe(JOY_AXIS_RIGHT_X, 1.0)])
	_ajouter_action(&"regard_haut", [_axe(JOY_AXIS_RIGHT_Y, -1.0)])
	_ajouter_action(&"regard_bas", [_axe(JOY_AXIS_RIGHT_Y, 1.0)])
	# Interaction : touche F ou bouton X de la manette.
	_ajouter_action(&"interagir", [_touche(KEY_F), _bouton_manette(JOY_BUTTON_X)])
	# Course : Maj gauche (à maintenir) au clavier.
	_ajouter_action(&"courir", [_touche(KEY_SHIFT)])
	# Course à la manette : un appui sur le joystick gauche, la course continue tant qu'on avance.
	_ajouter_action(&"courir_manette", [_bouton_manette(JOY_BUTTON_LEFT_STICK)])
	# Accrocher la griffe au mur (à maintenir) : clic droit ou gâchette gauche.
	_ajouter_action(&"accrocher", [_bouton_souris(MOUSE_BUTTON_RIGHT), _axe(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	# Se pencher (à maintenir) : Alt gauche ou bouton Y de la manette, puis gauche / droite / avancer.
	_ajouter_action(&"pencher", [_touche(KEY_ALT), _bouton_manette(JOY_BUTTON_Y)])
	# Accroupi : touche C (à maintenir) au clavier, un appui sur le joystick droit à la manette.
	_ajouter_action(&"s_accroupir", [_touche(KEY_C)])
	_ajouter_action(&"accroupi_manette", [_bouton_manette(JOY_BUTTON_RIGHT_STICK)])
	# Esquive : Ctrl gauche ou bouton B de la manette.
	_ajouter_action(&"esquiver", [_touche(KEY_CTRL), _bouton_manette(JOY_BUTTON_B)])
	# Saut : barre d'espace ou bouton A de la manette.
	_ajouter_action(&"sauter", [_touche(KEY_SPACE), _bouton_manette(JOY_BUTTON_A)])
	# Changer d'arme (épée / arc) : Tab ou croix directionnelle droite de la manette.
	_ajouter_action(&"journal", [_touche(KEY_J), _bouton_manette(JOY_BUTTON_BACK)])
	_ajouter_action(&"changer_arme", [_touche(KEY_TAB), _bouton_manette(JOY_BUTTON_DPAD_RIGHT)])
	# Grappin (à maintenir pour viser, relâcher pour tirer) : E ou bouton d'épaule droit (RB).
	_ajouter_action(&"grappin", [_touche(KEY_E), _bouton_manette(JOY_BUTTON_RIGHT_SHOULDER)])
	# Roue de sélection des objets (à maintenir) : G ou bouton d'épaule gauche (LB). Le jeu est en pause.
	_ajouter_action(&"roue", [_touche(KEY_G), _bouton_manette(JOY_BUTTON_LEFT_SHOULDER)])
	# Mode vision : V ou croix haut. Montre les ennemis à travers les murs, avec leur zone de vue. Coûte de la magie.
	_ajouter_action(&"vision", [_touche(KEY_V), _bouton_manette(JOY_BUTTON_DPAD_UP)])
	# Consommables favoris : 1 ou croix gauche (premier emplacement), 2 ou croix bas (deuxième emplacement).
	_ajouter_action(&"favori_gauche", [_touche(KEY_1), _bouton_manette(JOY_BUTTON_DPAD_LEFT)])
	_ajouter_action(&"favori_bas", [_touche(KEY_2), _bouton_manette(JOY_BUTTON_DPAD_DOWN)])
	# Attaque : clic gauche ou gâchette droite (RT) de la manette.
	_ajouter_action(&"attaquer", [_bouton_souris(MOUSE_BUTTON_LEFT), _axe(JOY_AXIS_TRIGGER_RIGHT, 1.0)])


func _ajouter_action(nom: StringName, evenements: Array) -> void:
	if not InputMap.has_action(nom):
		InputMap.add_action(nom, 0.2)
	for evenement in evenements:
		InputMap.action_add_event(nom, evenement)


func _touche(code: Key) -> InputEventKey:
	var evenement := InputEventKey.new()
	evenement.physical_keycode = code
	return evenement


func _axe(axe: JoyAxis, valeur: float) -> InputEventJoypadMotion:
	var evenement := InputEventJoypadMotion.new()
	evenement.axis = axe
	evenement.axis_value = valeur
	return evenement


func _bouton_souris(bouton: MouseButton) -> InputEventMouseButton:
	var evenement := InputEventMouseButton.new()
	evenement.button_index = bouton
	return evenement


func _bouton_manette(bouton: JoyButton) -> InputEventJoypadButton:
	var evenement := InputEventJoypadButton.new()
	evenement.button_index = bouton
	return evenement


func _exit_tree() -> void:
	_appliquer_ralenti(false)
	if get_tree() != null:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	# Test : F9 donne de l'XP.
	if xp_touche_test > 0 and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		gagner_xp(xp_touche_test)
		return
	# Test : F10 donne seulement des points de maîtrise.
	if xp_touche_test > 0 and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		gagner_points(xp_touche_test)
		return
	if lecture_active:
		# Une note est ouverte : le joueur ne regarde plus autour de lui.
		return
	if _focus_actif:
		# Focus ouvert : la souris fait tourner l'objet, pas la caméra.
		if event is InputEventMouseMotion:
			_focus_souris += event.relative
		return
	if _roue_ouverte:
		# Roue ouverte : la souris sert à choisir un objet, pas à tourner la caméra.
		if event is InputEventMouseMotion:
			_roue_souris = (_roue_souris + event.relative).limit_length(120.0)
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * sensi_souris)
		tete.rotation.x = clampf(tete.rotation.x - event.relative.y * sensi_souris, -limite_haut_bas, limite_haut_bas)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_synchroniser_camera_vision()
	if lecture_active:
		return
	_poser_epee(delta)
	_poser_griffe(delta)


func _physics_process(delta: float) -> void:
	# Une note est ouverte : le jeu est en pause, le joueur est figé et n'utilise aucune compétence.
	if lecture_active:
		velocity = Vector3.ZERO
		return
	# Sécurité : si on tombe hors du niveau, on repart du début.
	if global_position.y < -20.0:
		_reapparaitre("Chute hors de la carte")
	# Pendant l'assombrissement, le joueur est figé.
	if _reapparition_en_cours:
		velocity = Vector3.ZERO
		return
	# Roue de sélection ouverte (LB maintenu) : le jeu est en pause, seule la roue répond.
	if _gerer_roue():
		return
	# Focus sur un objet ramassé : le jeu est en pause, on fait tourner l'objet.
	if _gerer_focus(delta):
		return
	_mettre_a_jour_etat_nage(delta)
	_mettre_a_jour_point_sur(delta)
	_mettre_a_jour_coup(delta)
	_mettre_a_jour_arc(delta)
	_mettre_a_jour_grappin(delta)
	_mettre_a_jour_fov(delta)
	_mettre_a_jour_ralenti(delta)
	_gerer_objets()
	_gerer_vision(delta)
	_mettre_a_jour_cache_conduit()
	_gerer_neutralisation(delta)
	_regenerer_endurance(delta)
	_gerer_interaction(delta)
	_mettre_a_jour_accroupi(delta)
	_mettre_a_jour_penche(delta)
	_mettre_a_jour_planeur(delta)

	# Regarder à la manette
	var regard := Input.get_vector(&"regard_gauche", &"regard_droite", &"regard_haut", &"regard_bas")
	rotate_y(-regard.x * vitesse_regard_manette * delta / Engine.time_scale)
	tete.rotation.x = clampf(tete.rotation.x - regard.y * vitesse_regard_manette * delta / Engine.time_scale, -limite_haut_bas, limite_haut_bas)

	# Grappin lancé : on est tiré vers le mur, le reste est ignoré.
	if _grappin_actif:
		_deplacer_grappin(delta)
		return

	# Sur une échelle : on monte et on descend, le reste du déplacement à pied est ignoré.
	if _mettre_a_jour_echelle(delta):
		move_and_slide()
		return

	# Accroché à un mur : on grimpe, la marche normale est ignorée (pas de griffe plantée sous l'eau).
	if not _nage and _mettre_a_jour_escalade(delta):
		move_and_slide()
		return

	# Dans l'eau : on nage, le reste du déplacement à pied est ignoré.
	if _nage:
		_mouvement_nage(delta)
		return

	# Marcher : démarrage et arrêt un peu lents pour donner du poids
	var coefficient := marche_pendant_coup
	if _etat == Etat.REPOS:
		coefficient = 1.0
	elif _etat == Etat.CHARGE:
		coefficient = marche_pendant_charge
	if _tension > 0.0:
		coefficient = marche_pendant_bandage
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	# Penché (Y maintenu) : le stick sert à se pencher, on ne marche pas.
	if _penche_actif:
		entree = Vector2.ZERO
	var direction := transform.basis * Vector3(entree.x, 0.0, entree.y)
	# Manette : un appui sur le joystick gauche lance la course, qui dure tant qu'on se déplace.
	# Elle s'arrête quand on s'arrête ou quand on frappe (l'endurance vide ne l'arrête plus).
	var bouge := entree.length() > 0.01
	if Input.is_action_just_pressed(&"courir_manette") and bouge:
		_course_manette = true
	# (accroupi, la course à la manette ne s'arrête que si le sprint accroupi n'est pas autorisé)
	if not bouge or _etat != Etat.REPOS or (_accroupi and not _sprint_accroupi_autorise) or _tension > 0.0:
		_course_manette = false
	# Esquive : possible au repos ou pendant la récupération d'un coup (elle l'annule),
	# au sol comme en l'air. Sans direction, on recule.
	var peut_esquiver := _etat == Etat.REPOS or _etat == Etat.RECUPERATION
	var esquive_relancable := _temps_esquive < 0.0 or _temps_esquive >= delai_relance_esquive
	if possede_bottes and esquive_relancable and peut_esquiver \
			and Input.is_action_just_pressed(&"esquiver") and endurance > 0.0:
		if _etat == Etat.RECUPERATION:
			_changer_etat(Etat.REPOS)
		# En l'air, l'esquive donne un petit bond vers le haut, comme si on rebondissait sur l'air.
		if not is_on_floor():
			velocity.y = vitesse_saut * force_bond_esquive_aerienne
		_direction_esquive = direction.normalized() if bouge else transform.basis.z
		# Depuis le mur : jamais vers le mur, on s'élance à l'opposé.
		if _esquive_depuis_mur and _direction_esquive.dot(-_normale_mur) > 0.0:
			_direction_esquive = Vector3(_normale_mur.x, 0.0, _normale_mur.z).normalized()
		_temps_esquive = 0.0
		_planeur_actif = false
		_course_manette = false
		_depenser_endurance(cout_esquive)
	_esquive_depuis_mur = false
	# Glissade : appui sur accroupi pendant qu'on court, au sol.
	if _delai_glissade > 0.0:
		_delai_glissade -= delta
	var glisse_possible := is_on_floor() and _etat == Etat.REPOS and _temps_esquive < 0.0 \
			and not _accroche and _temps_hissage < 0.0 and not _grappin_actif and _tension <= 0.0
	if _temps_glissade < 0.0:
		var appui_accroupi := Input.is_action_just_pressed(&"s_accroupir") \
				or Input.is_action_just_pressed(&"accroupi_manette")
		if appui_accroupi and glisse_possible and duree_glissade > 0.0 and _delai_glissade <= 0.0 \
				and Vector2(velocity.x, velocity.z).length() >= vitesse_course_reelle * 0.9:
			_temps_glissade = 0.0
			_faire_du_bruit(rayon_bruit_glissade_reel, "glissade")
			_direction_glissade = Vector3(velocity.x, 0.0, velocity.z).normalized()
			_course_manette = false
	elif not glisse_possible or not _accroupi or _temps_glissade >= duree_glissade:
		_temps_glissade = -1.0
		_delai_glissade = delai_glissade
	# On ne court pas pendant un coup d'épée.
	var vitesse := vitesse_marche_reelle
	# Courir coûte de l'endurance en continu. À vide, on peut continuer de courir à la même vitesse,
	# mais l'endurance ne revient pas tant qu'on court (le coût remet le délai de récupération à zéro).
	var veut_courir := Input.is_action_pressed(&"courir") or _course_manette
	var court_accroupi := _accroupi and _temps_glissade < 0.0 and _sprint_accroupi_autorise
	var sprint_accroupi_en_cours := false
	if _etat == Etat.REPOS and _temps_esquive < 0.0 and _tension <= 0.0 and (not _accroupi or court_accroupi) and veut_courir and bouge:
		vitesse = vitesse_course_reelle
		if _accroupi:
			sprint_accroupi_en_cours = true
			vitesse *= facteur_vitesse_sprint_accroupi
		_depenser_endurance(cout_course_reel * delta)
		_delai_regeneration = delai_regeneration
		_temps_bruit_course += delta
		if _temps_bruit_course >= intervalle_bruit_course and is_on_floor() \
				and Vector2(velocity.x, velocity.z).length() > (vitesse_accroupie_reelle if _accroupi else vitesse_marche_reelle):
			_temps_bruit_course = 0.0
			if _accroupi:
				_faire_du_bruit(rayon_bruit_course_reel * facteur_bruit_sprint_accroupi * _facteur_bruit_accroupi, "course accroupi")
			else:
				_faire_du_bruit(rayon_bruit_course_reel, "course")
	elif bouge and not _accroupi and is_on_floor() and _temps_esquive < 0.0 and _temps_glissade < 0.0 \
			and Vector2(velocity.x, velocity.z).length() > vitesse_marche_reelle * 0.3:
		_temps_bruit_marche += delta
		if _temps_bruit_marche >= intervalle_bruit_marche:
			_temps_bruit_marche = 0.0
			# Plus on marche lentement, moins le bruit porte (pas de bruit en dessous de 30 % de la vitesse de marche).
			var allure := clampf(Vector2(velocity.x, velocity.z).length() / vitesse_marche_reelle, 0.0, 1.0)
			_faire_du_bruit(rayon_bruit_marche_reel * allure, "marche")
	# Accroupi : on avance lentement, et on ne court pas.
	if _accroupi and not sprint_accroupi_en_cours:
		vitesse = vitesse_accroupie_reelle
	var cible := direction * vitesse * coefficient
	var taux := freinage
	if bouge:
		taux = acceleration
		# Plus la nouvelle direction s'éloigne de la direction actuelle, plus on accélère vite.
		var vitesse_actuelle := Vector2(velocity.x, velocity.z)
		if vitesse_actuelle.length() > 0.1:
			var accord := vitesse_actuelle.normalized().dot(Vector2(cible.x, cible.z).normalized())
			taux = lerpf(acceleration_virage, acceleration, clampf((accord + 1.0) / 2.0, 0.0, 1.0))
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(cible.x, cible.z), taux * delta)
	# Planeur ouvert : la vitesse et la direction viennent du planeur (voir _mettre_a_jour_planeur).
	if _planeur_actif:
		horizontal = Vector2(_direction_planeur.x, _direction_planeur.z) * _vitesse_planeur
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	# Pendant l'esquive, la vitesse est imposée : rapide au début, puis elle retombe.
	if _temps_esquive >= 0.0:
		_temps_esquive += delta
		if _temps_esquive >= duree_esquive:
			_temps_esquive = -1.0
		else:
			var avancement := _temps_esquive / duree_esquive
			var facteur := lerpf(1.0, vitesse_fin_esquive, avancement * avancement)
			var vitesse_dash := _direction_esquive * vitesse_esquive_reelle * facteur
			velocity.x = vitesse_dash.x
			velocity.z = vitesse_dash.z

	# Pendant la glissade, la direction est imposée et la vitesse retombe doucement.
	if _temps_glissade >= 0.0:
		_temps_glissade += delta
		var avancement_glissade := clampf(_temps_glissade / maxf(duree_glissade, 0.01), 0.0, 1.0)
		var vitesse_glisse := lerpf(vitesse_glissade, vitesse_fin_glissade, avancement_glissade)
		velocity.x = _direction_glissade.x * vitesse_glisse
		velocity.z = _direction_glissade.z * vitesse_glisse

	# Hissage en haut d'un mur : on monte doucement, puis on passe par-dessus le rebord.
	var saut_hissage := false
	if _temps_hissage >= 0.0 and Input.is_action_just_pressed(&"sauter") \
			and Engine.get_physics_frames() != _image_hissage_au_saut:
		# Saut boosté : on abandonne le hissage et on est projeté vers le haut et l'avant.
		saut_hissage = true
		velocity.y = vitesse_saut * force_saut_hissage
		velocity.x = _direction_hissage.x * vitesse_avant_saut_hissage
		velocity.z = _direction_hissage.z * vitesse_avant_saut_hissage
		_temps_hissage = -1.0
	if _temps_hissage >= 0.0:
		_temps_hissage += delta
		if _temps_hissage >= duree_hissage:
			_temps_hissage = -1.0
			_poussee_hissage = DUREE_POUSSEE_HISSAGE
		else:
			var avancement := _temps_hissage / duree_hissage
			# On monte jusqu'à avoir vraiment gagné toute la hauteur (même si quelque chose nous retient un instant),
			# et on n'avance vers le rebord qu'une fois les pieds au niveau de son dessus : pas de poussée contre le mur
			# pendant qu'on est encore trop bas (sinon la montée peut se bloquer et il faut se hisser une seconde fois).
			var monte := global_position.y - _y_depart_hissage
			var reste := _montee_hissage - monte
			var vitesse_montee := _montee_hissage / (duree_hissage * 0.6)
			velocity.y = clampf(reste / maxf(delta, 0.001), 0.0, vitesse_montee)
			var pieds_au_niveau := monte >= _montee_hissage - 0.15
			var avance := _vitesse_avance_hissage if (avancement >= 0.45 and pieds_au_niveau) else 0.0
			var direction_avance := _vers_cible_hissage(delta, avance)
			velocity.x = direction_avance.x
			velocity.z = direction_avance.z

	# Fin du hissage : on continue d'avancer tant qu'on n'est pas posé sur le rebord, même si le stick est relâché.
	if _poussee_hissage > 0.0:
		_poussee_hissage -= delta
		var poussee := _vers_cible_hissage(delta, _vitesse_avance_hissage)
		if is_on_floor() or _accroche or _grappin_actif or poussee == Vector3.ZERO:
			_poussee_hissage = 0.0
		else:
			velocity.x = poussee.x
			velocity.z = poussee.z

	# Temps de grâce : juste après avoir quitté un bord, on peut encore sauter.
	var au_sol := is_on_floor()
	if au_sol:
		_temps_coyote = delai_coyote
	elif _temps_coyote > 0.0:
		_temps_coyote -= delta
	# Pas de saut pendant le coup d'épée ni l'esquive, mais on peut sauter en chargeant.
	var saut_possible := (_etat == Etat.REPOS or _etat == Etat.CHARGE) and _temps_esquive < 0.0 \
			and Input.is_action_just_pressed(&"sauter") and Engine.get_physics_frames() != _image_hissage_au_saut
	var saut_coyote := not au_sol and _temps_coyote > 0.0 and not saut_hissage \
			and _temps_hissage < 0.0 and velocity.y <= 0.1 and saut_possible
	# Double saut : un deuxième saut en l'air, une seule fois par envol.
	if au_sol:
		_double_saut_fait = false
	var saut_double := double_saut and saut_possible and not au_sol and not saut_coyote and not saut_hissage \
			and _temps_hissage < 0.0 and not _accroche and not _grappin_actif and not _double_saut_fait \
			and endurance > 0.0
	if saut_coyote:
		velocity.y = vitesse_saut_reelle
		_temps_coyote = 0.0
	elif au_sol and not saut_hissage:
		if saut_possible:
			velocity.y = vitesse_saut_reelle
			_temps_coyote = 0.0
	elif saut_double:
		_depenser_endurance(cout_double_saut)
		velocity.y = vitesse_saut_reelle
		_double_saut_fait = true
		# Sauter pendant qu'on plane ferme le planeur : c'est le deuxième saut du double saut.
		_planeur_actif = false
	elif _planeur_actif:
		# Planeur ouvert : on descend lentement, à vitesse constante. Dans un courant ascendant, on monte.
		# Tout en douceur à l'entrée et à la sortie du courant.
		var dans_courant := Engine.get_physics_frames() - _image_courant <= 2
		if dans_courant:
			# Plus le courant est fort, plus on le sent vite : la montée en vitesse suit la force du courant.
			velocity.y = move_toward(velocity.y, _vitesse_courant, ACCELERATION_COURANT * maxf(1.0, _vitesse_courant / 3.0) * delta)
		elif _etait_dans_courant and velocity.y > -vitesse_descente_planeur:
			velocity.y = move_toward(velocity.y, -vitesse_descente_planeur, inertie_courant * delta)
		else:
			velocity.y = -vitesse_descente_planeur
		# On se souvient du courant jusqu'à ce que la montée soit éteinte.
		if dans_courant:
			_etait_dans_courant = true
		elif velocity.y <= -vitesse_descente_planeur:
			_etait_dans_courant = false
	elif _temps_hissage < 0.0:
		velocity.y -= gravite * delta

	var vitesse_verticale_avant := velocity.y
	_monter_petite_marche(delta, au_sol)
	move_and_slide()
	_glisser_hors_des_ennemis()
	# Atterrissage après une chute assez rapide : bruit.
	if not au_sol and is_on_floor() and vitesse_verticale_avant < -vitesse_chute_bruyante:
		var force := inverse_lerp(vitesse_chute_bruyante, maxf(vitesse_chute_maximale, vitesse_chute_bruyante + 0.1), -vitesse_verticale_avant)
		var rayon_chute := rayon_bruit_chute_reel * lerpf(part_bruit_chute_min, 1.0, clampf(force, 0.0, 1.0))
		if _accroupi:
			rayon_chute *= facteur_bruit_chute_accroupi * _facteur_bruit_accroupi
		_faire_du_bruit(rayon_chute, "atterrissage (vitesse %.1f)" % -vitesse_verticale_avant)
	# Dégâts de chute : selon la hauteur dont on est tombé (déduite de la vitesse à l'impact).
	if not au_sol and is_on_floor() and vitesse_verticale_avant < 0.0 and not _reapparition_en_cours and not _chute_amortie:
		var hauteur_chute: float = vitesse_verticale_avant * vitesse_verticale_avant / (2.0 * maxf(gravite, 0.1))
		if hauteur_chute > hauteur_chute_sans_degats:
			var part: float = clampf((hauteur_chute - hauteur_chute_sans_degats) / maxf(hauteur_chute_mortelle - hauteur_chute_sans_degats, 0.1), 0.0, 1.0)
			var degats_chute: float = lerpf(float(degats_chute_minimum), float(vie_max_reelle), part) * degats_chute_reduits
			var degats_entiers: int = roundi(degats_chute)
			if degats_entiers > 0:
				annoncer("Chute -%d PV" % degats_entiers)
				_perdre_vie(degats_entiers)
	# L'ennemi a amorti la chute : on ne l'amortit qu'une fois, jusqu'à toucher le sol.
	if _chute_amortie and is_on_floor():
		_chute_amortie = false


# Planeur : en l'air, Y l'ouvre ou le ferme. Ouvert, on descend lentement et il consomme de l'endurance en continu.
# Il garde l'élan qu'on avait. Stick gauche vers l'avant : on accélère (jusqu'à une vitesse maximale). Vers l'arrière : on ralentit.
# Sur les côtés ou vers l'avant, le stick fait tourner la direction.
# Il se ferme au sol, quand l'endurance est vide, en s'accrochant à un mur, en se hissant, à l'esquive, en sautant
# (le saut est le deuxième saut du double saut), et quand on utilise l'arbalète, le grappin ou la griffe.
func _mettre_a_jour_planeur(delta: float) -> void:
	var au_sol := is_on_floor()
	var y_appuye := Input.is_action_just_pressed(&"pencher")
	var utilise_un_outil := _tension > 0.0 or _vise_grappin or _grappin_vol or _grappin_actif \
			or (possede_griffe and Input.is_action_pressed(&"accrocher"))
	if _planeur_actif:
		if au_sol or endurance <= 0.0 or _accroche or _sur_echelle or _temps_hissage >= 0.0 or _temps_esquive >= 0.0 or utilise_un_outil or y_appuye:
			_planeur_actif = false
			return
		_depenser_endurance(cout_planeur * delta)
		# Un obstacle nous ralentit : on reprend la vitesse et la direction réelles.
		var reel := Vector2(velocity.x, velocity.z)
		if is_on_wall():
			_vitesse_planeur = clampf(_vitesse_planeur, -reel.length(), reel.length())
			if reel.length() > 0.3 and _vitesse_planeur > 0.0:
				_direction_planeur = Vector3(reel.x, 0.0, reel.y).normalized()
		var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
		# Stick vers l'avant : on prend de la vitesse. Vers l'arrière : on ralentit. Sans stick : la vitesse ne change pas.
		if entree.y < -0.1:
			_vitesse_planeur = move_toward(_vitesse_planeur, vitesse_max_planeur, acceleration_planeur * -entree.y * delta)
		elif entree.y > 0.1:
			if _vitesse_planeur > 0.0:
				_vitesse_planeur = move_toward(_vitesse_planeur, 0.0, freinage_planeur * entree.y * delta)
			else:
				_vitesse_planeur = move_toward(_vitesse_planeur, -vitesse_recul_planeur, acceleration_planeur * entree.y * delta)
		# Le stick (sans sa partie arrière) fait tourner la direction, avec un virage limité.
		var virage := Vector2(entree.x, minf(entree.y, 0.0))
		var en_recul := _vitesse_planeur < 0.0
		if en_recul:
			# En marche arrière, on va à l'opposé de la direction du planeur : le stick garde son sens naturel.
			virage = entree
		if virage.length() > 0.1:
			var voulue := transform.basis * Vector3(virage.x, 0.0, virage.y)
			if en_recul:
				voulue = -voulue
			voulue.y = 0.0
			if voulue.length() > 0.01:
				var ecart := _direction_planeur.signed_angle_to(voulue.normalized(), Vector3.UP)
				var pas := deg_to_rad(virage_planeur) * delta
				_direction_planeur = _direction_planeur.rotated(Vector3.UP, clampf(ecart, -pas, pas))
	elif possede_planeur and y_appuye and not au_sol and not _nage and _etat == Etat.REPOS and _temps_esquive < 0.0 \
			and not _accroche and not _sur_echelle and _temps_hissage < 0.0 and not utilise_un_outil and endurance >= endurance_min_planeur:
		_planeur_actif = true
		_etait_dans_courant = false
		# On garde l'élan qu'on avait (limité à la vitesse maximale). À l'arrêt, on part droit devant.
		var horizontale := Vector2(velocity.x, velocity.z)
		_vitesse_planeur = minf(horizontale.length(), vitesse_max_planeur)
		if horizontale.length() > 0.5:
			_direction_planeur = Vector3(horizontale.x, 0.0, horizontale.y).normalized()
		else:
			var devant := -global_transform.basis.z
			devant.y = 0.0
			_direction_planeur = devant.normalized()


# --- Nage : une zone d'eau (eau.gd) prévient le joueur à chaque image. Sous la surface, il nage dans la direction de sa vue. ---



# Appelé par une zone d'eau à chaque image où le joueur est dans sa zone. « surface_y » : hauteur de la surface.
func dans_eau(surface_y: float) -> void:
	_image_eau = Engine.get_physics_frames()
	_surface_eau = surface_y


# --- Échelle : on s'accroche en avançant vers elle, on monte en avançant et on descend en reculant, à la vitesse de marche. ---

# Appelé par une échelle à chaque image où le joueur est dans sa zone.
func dans_echelle(echelle: Node3D) -> void:
	_echelle = echelle
	_image_echelle = Engine.get_physics_frames()


func _quitter_echelle(delai: float) -> void:
	_sur_echelle = false
	_sortie_echelle = -1.0
	_delai_echelle = delai


# Renvoie true tant qu'on est sur l'échelle (dans ce cas, le déplacement normal est ignoré).
func _mettre_a_jour_echelle(delta: float) -> bool:
	if _delai_echelle > 0.0:
		_delai_echelle -= delta
	# Passage du sommet : on glisse jusqu'au bord, au dessus du rebord.
	if _sortie_echelle >= 0.0:
		_sortie_echelle += delta
		var avancement := clampf(_sortie_echelle / DUREE_SORTIE_ECHELLE, 0.0, 1.0)
		global_position = _depart_sortie_echelle.lerp(_cible_sortie_echelle, smoothstep(0.0, 1.0, avancement))
		velocity = Vector3.ZERO
		if avancement >= 1.0:
			_quitter_echelle(0.4)
		return true
	var en_contact := _echelle != null and is_instance_valid(_echelle) and Engine.get_physics_frames() - _image_echelle <= 3
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	if not _sur_echelle:
		if not en_contact or _delai_echelle > 0.0 or _nage or _accroche or _temps_hissage >= 0.0 or _grappin_actif \
				or _grappin_vol or _vise_grappin or _tension > 0.0 or _etat != Etat.REPOS or _temps_esquive >= 0.0 \
				or _temps_glissade >= 0.0 or _temps_changement >= 0.0 or lecture_active:
			return false
		var vers := global_transform.basis * Vector3(entree.x, 0.0, entree.y)
		var devant: Vector3 = _echelle.global_transform.basis.z   # le côté d'où on monte
		devant.y = 0.0
		devant = devant.normalized()
		var local := _echelle.to_local(global_position)
		var longueur := float(_echelle.get("longueur"))
		var pieds := local.y - hauteur_debout * 0.5
		if local.z > 0.0:
			# Devant l'échelle : on avance vers elle.
			if vers.dot(-devant) < 0.3 or pieds > longueur - 0.4:
				return false
			_echelle_par_le_haut = false
		else:
			# Derrière le sommet : on avance vers le vide, du côté de l'échelle.
			if vers.dot(devant) < 0.3 or pieds < longueur - 0.6:
				return false
			_echelle_par_le_haut = true
		_sur_echelle = true
		_stick_echelle = false
		velocity = Vector3.ZERO
		_planeur_actif = false
		_course_manette = false
		_temps_glissade = -1.0
		_double_saut_fait = false
		_attaque_memorisee = false
	# Sur l'échelle.
	if not en_contact or _etat != Etat.REPOS or _nage or lecture_active:
		_quitter_echelle(0.3)
		return false
	var devant_echelle: Vector3 = _echelle.global_transform.basis.z
	devant_echelle.y = 0.0
	devant_echelle = devant_echelle.normalized()
	var local_joueur := _echelle.to_local(global_position)
	var longueur_echelle := float(_echelle.get("longueur"))
	var pieds_joueur := local_joueur.y - hauteur_debout * 0.5
	# Sens de la montée : décidé à chaque nouvel appui sur le stick, d'après le regard.
	# Face à l'échelle, avancer monte. Dos à l'échelle, avancer descend. De côté, le sens précédent est gardé.
	if absf(entree.y) <= 0.05:
		_stick_echelle = false
	elif not _stick_echelle:
		_stick_echelle = true
		var regard := -global_transform.basis.z
		regard.y = 0.0
		var face := regard.normalized().dot(-devant_echelle)
		if face > 0.2:
			_sens_echelle = 1.0
		elif face < -0.2:
			_sens_echelle = -1.0
	var monte := -entree.y * _sens_echelle   # positif : on veut monter
	# Lâcher en sautant : on est repoussé loin de l'échelle et un peu vers le haut.
	if Input.is_action_just_pressed(&"sauter"):
		velocity = devant_echelle * 3.0 + Vector3.UP * vitesse_saut * 0.6
		_quitter_echelle(0.4)
		return false
	# Lâcher en esquivant : le code normal de l'esquive prend le relais.
	if Input.is_action_just_pressed(&"esquiver") and possede_bottes and endurance > 0.0:
		_quitter_echelle(0.3)
		return false
	# Descendre tout en bas : on quitte l'échelle en touchant le sol (pas depuis le toit, où l'on est aussi « au sol »).
	if is_on_floor() and monte < -0.1 and pieds_joueur < 0.5:
		_quitter_echelle(0.3)
		return false
	# Avancer au sommet : on se hisse par dessus le rebord (là où l'échelle finit).
	if pieds_joueur >= longueur_echelle - 0.05 and monte > 0.1 and not _echelle_par_le_haut:
		_depart_sortie_echelle = global_position
		_cible_sortie_echelle = _echelle.to_global(Vector3(0.0, longueur_echelle + hauteur_debout * 0.5 + 0.02, -0.5))
		_sortie_echelle = 0.0
		velocity = Vector3.ZERO
		return true
	# On reste collé à l'échelle, au milieu d'elle.
	var point := _echelle.to_global(Vector3(0.0, local_joueur.y, 0.5))
	var vers_point := point - global_position
	vers_point.y = 0.0
	var ecart := vers_point.length()
	var horizontal := vers_point * 12.0
	horizontal = horizontal.limit_length(4.0)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	# On ne monte qu'une fois en place (en arrivant par le haut, on passe d'abord par dessus le rebord).
	if ecart > 0.12:
		velocity.y = 0.0
	elif absf(entree.y) > 0.05:
		velocity.y = monte * vitesse_marche_reelle
	else:
		velocity.y = 0.0
	# Arrivé par le haut : on ne remonte pas au dessus du sommet, il faut d'abord descendre un peu.
	if _echelle_par_le_haut:
		if pieds_joueur < longueur_echelle - 0.3:
			_echelle_par_le_haut = false
		elif velocity.y > 0.0:
			velocity.y = 0.0
	return true


func _mettre_a_jour_etat_nage(delta: float) -> void:
	if _temps_saut_eau > 0.0:
		_temps_saut_eau -= delta
	var dans_zone := Engine.get_physics_frames() - _image_eau <= 2
	_nage = dans_zone and _temps_saut_eau <= 0.0 and _temps_hissage < 0.0 and not _grappin_actif \
			and not _accroche and not _sur_echelle and global_position.y < _surface_eau + flottaison_nage + 0.15
	# Après le saut de sortie de l'eau : A maintenu + stick vers un rebord accessible = hissage, comme dans l'eau.
	if _saut_sortie_eau:
		if _nage or is_on_floor() or _accroche:
			_saut_sortie_eau = false
		elif _temps_hissage < 0.0 and Input.is_action_pressed(&"sauter"):
			var entree_sortie := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
			if _essayer_hissage_eau(entree_sortie):
				_saut_sortie_eau = false
	if _nage:
		# Pas de planeur, de course ni de glissade dans l'eau (l'esquive et le grappin marchent).
		_planeur_actif = false
		_course_manette = false
		_temps_glissade = -1.0
		_double_saut_fait = false


# Nage : le stick pousse dans la direction de la caméra (en haut, en bas, de côté). Pas de gravité.
# On ne saute pas, sauf avec le double saut (il sert à sortir de l'eau). Pousser vers un rebord accessible hisse hors de l'eau.
func _mouvement_nage(delta: float) -> void:
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	# Se hisser hors de l'eau : stick vers un rebord accessible + bouton de saut (A).
	if Input.is_action_pressed(&"sauter") and _essayer_hissage_eau(entree):
		return
	if double_saut and endurance > 0.0 and (_etat == Etat.REPOS or _etat == Etat.CHARGE) \
			and Input.is_action_just_pressed(&"sauter"):
		_depenser_endurance(cout_double_saut)
		velocity.y = vitesse_saut_reelle
		_temps_saut_eau = 0.4
		_saut_sortie_eau = true
		_double_saut_fait = true
		move_and_slide()
		return
	var coefficient := marche_pendant_coup
	if _etat == Etat.REPOS:
		coefficient = 1.0
	elif _etat == Etat.CHARGE:
		coefficient = marche_pendant_charge
	if _tension > 0.0:
		coefficient = marche_pendant_bandage
	var regard := -camera.global_transform.basis.z
	var voulu := regard * -entree.y + global_transform.basis.x * entree.x
	if voulu.length() > 1.0:
		voulu = voulu.normalized()
	var plafond := _surface_eau + flottaison_nage
	# Esquive dans l'eau : un élan dans la direction de nage (ou en arrière sans direction), comme à pied.
	var peut_esquiver := _etat == Etat.REPOS or _etat == Etat.RECUPERATION
	var esquive_relancable := _temps_esquive < 0.0 or _temps_esquive >= delai_relance_esquive
	if possede_bottes and esquive_relancable and peut_esquiver \
			and Input.is_action_just_pressed(&"esquiver") and endurance > 0.0:
		if _etat == Etat.RECUPERATION:
			_changer_etat(Etat.REPOS)
		_direction_esquive = voulu.normalized() if voulu.length() > 0.05 else global_transform.basis.z
		_temps_esquive = 0.0
		_depenser_endurance(cout_esquive)
	if _temps_esquive >= 0.0:
		_temps_esquive += delta
		if _temps_esquive >= duree_esquive:
			_temps_esquive = -1.0
		else:
			var avancement := _temps_esquive / duree_esquive
			var facteur := lerpf(1.0, vitesse_fin_esquive, avancement * avancement)
			velocity = _direction_esquive * vitesse_esquive_reelle * facteur
			if global_position.y >= plafond and velocity.y > 0.0:
				velocity.y = 0.0
			move_and_slide()
			if global_position.y > plafond:
				global_position.y = plafond
			return
	var taux := acceleration_nage if entree.length() > 0.05 else freinage_nage
	# Entrée dans l'eau à grande vitesse (chute) : l'eau freine fort.
	if velocity.length() > vitesse_nage * 1.3:
		taux = maxf(taux, 30.0)
	velocity = velocity.move_toward(voulu * vitesse_nage * coefficient, taux * delta)
	if global_position.y >= plafond and velocity.y > 0.0:
		velocity.y = 0.0
	move_and_slide()
	if global_position.y > plafond:
		global_position.y = plafond


# Dans l'eau, pousser le stick vers un rebord accessible et appuyer sur A hisse le joueur dessus.
func _essayer_hissage_eau(entree: Vector2) -> bool:
	if entree.length() < 0.5 or _etat != Etat.REPOS or _tension > 0.0:
		return false
	var avant := global_transform.basis * Vector3(entree.x, 0.0, entree.y)
	avant.y = 0.0
	avant = avant.normalized()
	var cible := _lancer_rayon_mur(0.0, avant)
	if cible.is_empty():
		cible = _lancer_rayon_mur(-0.5, avant)
	if cible.is_empty() or absf(cible["normal"].y) > 0.3 or cible["normal"].dot(avant) > -seuil_direction_accroche:
		return false
	if not _est_un_rebord(cible):
		return false
	_lancer_hissage(-cible["normal"], cible)
	return true


# Appelé par un courant ascendant à chaque image où le joueur est dans sa zone. Il ne fait monter que si le planeur est ouvert.
func dans_courant_ascendant(vitesse_montee: float) -> void:
	_image_courant = Engine.get_physics_frames()
	_vitesse_courant = vitesse_montee


# On ne peut pas se poser sur la tête d'un ennemi ou du mannequin : on glisse sur le côté.
func _glisser_hors_des_ennemis() -> void:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var corps := contact.get_collider() as Node3D
		if corps == null or not corps.has_method(&"prendre_coup") or contact.get_normal().y < 0.3:
			continue
		var ecart := global_position - corps.global_position
		ecart.y = 0.0
		if ecart.length() < 0.05:
			ecart = global_transform.basis.z
		ecart = ecart.normalized()
		velocity.x = ecart.x * VITESSE_GLISSADE_ENNEMI
		velocity.z = ecart.z * VITESSE_GLISSADE_ENNEMI


# --- Objets de soin : on les ramasse (touche d'interaction), on choisit, on utilise. ---

# Appelé par un objet ramassé. Renvoie false si on en porte déjà le maximum.
func ramasser_cle(identifiant: String) -> bool:
	if identifiant in _cles:
		return false
	_cles.append(identifiant)
	_hud.afficher_cles(", ".join(_cles))
	notifier("Obtenu : Clé %s" % identifiant)
	return true


func possede_cle(identifiant: String) -> bool:
	return identifiant in _cles


# La clé est consommée quand on ouvre la porte.
func utiliser_cle(identifiant: String) -> bool:
	if not identifiant in _cles:
		return false
	_cles.erase(identifiant)
	_hud.afficher_cles(", ".join(_cles))
	return true


# La barre de magie n'apparaît qu'au premier objet magique : lunettes ou potion de magie.
var _magie_connue := false
# Vrai dès qu'on a ramassé une première potion : les boutons de potion apparaissent sur la croix.
var _potions_connues := false


func _actualiser_barre_magie() -> void:
	_hud.mettre_a_jour_magie(magie, magie_max_reelle, possede_lunettes or _magie_connue)


func ramasser_objet(type_objet: int) -> bool:
	if _sac[type_objet] >= stock_max_objets:
		return false
	_sac[type_objet] += 1
	_potions_connues = true
	if type_objet == 2 and not _magie_connue:
		_magie_connue = true
		_actualiser_barre_magie()
	_afficher_objet()
	return true


# --- Bourse : l'argent du joueur, en francs. Elle apparaît à l'écran au premier gain. ---
var bourse := 0


func gagner_argent(montant: int) -> void:
	if montant <= 0:
		return
	bourse += montant
	_hud.afficher_bourse(bourse)
	notifier("+%d F" % montant)


# --- Sac de butin : les objets de valeur ramassés (sans limite). Clé : le nom de l'objet. ---
# Chaque entrée : { "nombre": int, "valeur": int (par objet), "rarete": int, "categorie": String, "ordre": int (le plus grand = ramassé en dernier) }.
var butin_sac := {}
var _butin_compteur := 0
const COULEURS_RARETE := [Color(0.62, 0.6, 0.58), Color(0.85, 0.88, 0.92), Color(0.95, 0.75, 0.2), Color(0.45, 0.85, 1.0), Color(0.85, 0.4, 1.0)]


func ramasser_butin(nom: String, categorie: String, rarete: int, valeur: int) -> void:
	get_tree().call_group(&"ennemi", &"voir_voler")
	_butin_compteur += 1
	if butin_sac.has(nom):
		butin_sac[nom]["nombre"] += 1
		butin_sac[nom]["ordre"] = _butin_compteur
	else:
		butin_sac[nom] = {"nombre": 1, "valeur": valeur, "rarete": rarete, "categorie": categorie, "ordre": _butin_compteur}
	_hud.afficher_butin(butin_nombre(), butin_valeur())
	notifier("%s  (%d F)" % [nom, valeur], COULEURS_RARETE[clampi(rarete, 0, 4)])


func butin_nombre() -> int:
	var total := 0
	for nom in butin_sac:
		total += int(butin_sac[nom]["nombre"])
	return total


func butin_valeur() -> int:
	var total := 0
	for nom in butin_sac:
		total += int(butin_sac[nom]["nombre"]) * int(butin_sac[nom]["valeur"])
	return total


# Pour la page « Butin » du journal : un résumé, puis chaque objet du sac.
# Tri : 0 = par catégorie (puis par valeur), 1 = par prix, 2 = du plus récemment volé au plus ancien.
# Chaque entrée : { "titre": String, "texte": String, "couleur": Color (la rareté, sauf pour le résumé) }.
func butin_entrees(tri := 0) -> Array:
	var noms_rarete: Array = load("res://scripts/butin.gd").NOMS_RARETE
	var noms := butin_sac.keys()
	noms.sort_custom(func(a, b):
		var ea: Dictionary = butin_sac[a]
		var eb: Dictionary = butin_sac[b]
		if tri == 2:
			return int(ea["ordre"]) > int(eb["ordre"])
		if tri == 0 and String(ea["categorie"]) != String(eb["categorie"]):
			return String(ea["categorie"]) < String(eb["categorie"])
		if int(ea["valeur"]) != int(eb["valeur"]):
			return int(ea["valeur"]) > int(eb["valeur"])
		return String(a) < String(b))
	var categories := {}
	for nom in noms:
		var e: Dictionary = butin_sac[nom]
		var c := String(e["categorie"])
		if not categories.has(c):
			categories[c] = [0, 0]
		categories[c][0] += int(e["nombre"])
		categories[c][1] += int(e["nombre"]) * int(e["valeur"])
	var resume := "Bourse : %d F\nButin : %d objets, %d F au total" % [bourse, butin_nombre(), butin_valeur()]
	if not categories.is_empty():
		resume += "\n"
		for c in categories:
			resume += "\n%s : %d objets, %d F" % [c, categories[c][0], categories[c][1]]
	var entrees: Array = [{"titre": "Résumé du sac", "texte": resume}]
	for nom in noms:
		var e: Dictionary = butin_sac[nom]
		var n := int(e["nombre"])
		var texte := "%s\nRareté : %s\nValeur : %d F pièce" % [e["categorie"], noms_rarete[clampi(int(e["rarete"]), 0, 4)], int(e["valeur"])]
		if n > 1:
			texte += "\nDans le sac : %d, soit %d F" % [n, n * int(e["valeur"])]
		entrees.append({"titre": "%s  ×%d" % [nom, n] if n > 1 else str(nom), "texte": texte, "couleur": COULEURS_RARETE[clampi(int(e["rarete"]), 0, 4)]})
	return entrees


# Ce qu'un receleur paierait pour le butin des catégories données : { "nombre": objets, "valeur": francs }.
func butin_a_vendre(categories: PackedStringArray, taux: float) -> Dictionary:
	var nombre := 0
	var valeur := 0.0
	for nom in butin_sac:
		var entree: Dictionary = butin_sac[nom]
		if categories.has(String(entree["categorie"])):
			nombre += int(entree["nombre"])
			valeur += float(int(entree["nombre"]) * int(entree["valeur"])) * taux
	return {"nombre": nombre, "valeur": int(round(valeur))}


# Vend tout le butin des catégories données : l'argent rejoint la bourse. Rend la somme gagnée.
func vendre_butin(categories: PackedStringArray, taux: float) -> int:
	var offre := butin_a_vendre(categories, taux)
	for nom in butin_sac.keys():
		if categories.has(String(butin_sac[nom]["categorie"])):
			butin_sac.erase(nom)
	var gain := int(offre["valeur"])
	if gain > 0:
		gagner_argent(gain)
	_hud.afficher_butin(butin_nombre(), butin_valeur())
	return gain


# Dialogue : vrai si une pièce débloque les réponses réservées de ce ton (cooperatif, transactionnel, coercitif, trompeur, neutre).
func options_dialogue_debloquees(ton: String) -> bool:
	var effets := {
		"cooperatif": PieceEquipement.EFFET_OPTIONS_COOPERATIF, "transactionnel": PieceEquipement.EFFET_OPTIONS_TRANSACTIONNEL,
		"coercitif": PieceEquipement.EFFET_OPTIONS_COERCITIF, "trompeur": PieceEquipement.EFFET_OPTIONS_TROMPEUR,
		"neutre": PieceEquipement.EFFET_OPTIONS_NEUTRE}
	return effets.has(ton) and _bonus_passive(int(effets[ton])) > 0.0


# Appelé quand on prend le butin d'un ennemi (vol à la tire ou fouille d'un cadavre) : la passive « Chance de butin en plus » donne une chance (en %) de recevoir une petite potion en plus.
func tenter_butin_bonus() -> void:
	var chance := clampf(_bonus_passive(PieceEquipement.EFFET_CHANCE_BUTIN), 0.0, 100.0)
	if chance <= 0.0 or randf() * 100.0 >= chance:
		return
	if ramasser_objet(0):
		notifier("Butin en plus : petite potion")


# --- Focus sur un objet ramassé (façon Queen's Domain) : l'objet vient au centre de l'écran avec son
# nom, le jeu est en pause, on le fait tourner, puis la touche d'interaction le prend. ---

const VITESSE_ROTATION_FOCUS := 3.0
var _focus_actif := false
var _focus_source: Node
var _focus_souris := Vector2.ZERO
var _focus_attente := 0.0
var _focus_pause := 0.15
var _focus_pop := false


# Appelé par un objet qu'on veut ramasser (potion, équipement, clé, carreaux, contenu de coffre).
func ouvrir_focus(source: Node) -> void:
	if _focus_actif:
		return
	var visuel: Node3D = source.call(&"creer_visuel_focus")
	if visuel == null:
		source.call(&"confirmer_focus", self)
		return
	_focus_actif = true
	_focus_source = source
	_focus_souris = Vector2.ZERO
	_focus_attente = 0.0
	_focus_pop = false
	get_tree().paused = true
	# L'objet part de l'endroit de l'écran où il se trouvait (en bas de l'écran s'il est derrière nous).
	var position_monde: Vector3 = source.global_position
	if source.has_method(&"position_focus"):
		position_monde = source.call(&"position_focus")
	var depart := get_viewport().get_visible_rect().size * Vector2(0.5, 0.85)
	if not camera.is_position_behind(position_monde):
		depart = camera.unproject_position(position_monde)
	if source.has_method(&"focus_cacher"):
		source.call(&"focus_cacher", true)
	var duree_voyage := 0.45
	if source.has_method(&"duree_focus"):
		duree_voyage = float(source.call(&"duree_focus"))
	_focus_pause = 0.15
	if source.has_method(&"pause_focus"):
		_focus_pause = float(source.call(&"pause_focus"))
	_hud.ouvrir_focus(visuel, str(source.call(&"nom_focus")), float(source.call(&"taille_focus")), depart, focus_taille_objet, duree_voyage)


func _gerer_focus(delta: float) -> bool:
	if not _focus_actif:
		return false
	# Les deux sticks (et les touches de déplacement) font tourner l'objet.
	var entree := Input.get_vector(&"regard_gauche", &"regard_droite", &"regard_haut", &"regard_bas") \
			+ Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	entree = entree.limit_length(1.0)
	_hud.tourner_focus(entree * VITESSE_ROTATION_FOCUS * delta + _focus_souris * 0.01)
	_focus_souris = Vector2.ZERO
	# Une note se ferme toute seule : la feuille arrive, reste un instant, disparaît en pop, puis le texte s'ouvre.
	var automatique: bool = is_instance_valid(_focus_source) and _focus_source.has_method(&"focus_auto")
	var terminer := false
	if automatique:
		if _focus_pop:
			_focus_attente += delta
			terminer = _focus_attente >= 0.22
		elif _hud.focus_pret():
			_focus_attente += delta
			if _focus_attente >= _focus_pause:
				_focus_pop = true
				_focus_attente = 0.0
				_hud.fermer_focus()
	elif (Input.is_action_just_pressed(&"interagir") or Input.is_action_just_pressed(&"sauter")) and _hud.focus_pret():
		terminer = true
	if terminer:
		var source := _focus_source
		_focus_actif = false
		_focus_source = null
		_hud.fermer_focus()
		get_tree().paused = false
		if is_instance_valid(source):
			source.call(&"confirmer_focus", self)
			# Rien n'a été pris (sac plein...) : l'objet reste dans le monde, on le remontre.
			if is_instance_valid(source) and not source.is_queued_for_deletion() and source.has_method(&"focus_cacher"):
				source.call(&"focus_cacher", false)
	return true


# --- Équipements : chaque compétence se débloque en ramassant l'objet correspondant. ---

const NOMS_EQUIPEMENTS := ["Épée", "Griffe", "Arbalète", "Grappin", "Lunettes de vision", "Bottes de sept lieues", "Planeur", "Double saut", "Pickpocket"]


# Le bouton de la griffe est maintenu ET le joueur a la griffe.
func _veut_griffe() -> bool:
	return possede_griffe and Input.is_action_pressed(&"accrocher")


# Appelé par un équipement ramassé (0 épée, 1 griffe, 2 arbalète, 3 grappin, 4 lunettes, 5 bottes, 6 planeur).
func recuperer_equipement(type_equipement: int, piece: PieceEquipement = null) -> bool:
	var deja := false
	match type_equipement:
		0:
			deja = possede_epee
			possede_epee = true
		1:
			deja = possede_griffe
			possede_griffe = true
		2:
			deja = possede_arbalete
			possede_arbalete = true
		3:
			deja = possede_grappin
			possede_grappin = true
		4:
			deja = possede_lunettes
			possede_lunettes = true
		5:
			deja = possede_bottes
			possede_bottes = true
		6:
			deja = possede_planeur
			possede_planeur = true
		7:
			deja = double_saut
			double_saut = true
		8:
			deja = possede_pickpocket
			possede_pickpocket = true
	var nom: String = NOMS_EQUIPEMENTS[type_equipement]
	# Épée et griffe : la pièce d'arme est livrée avec la compétence (la pièce de l'objet si elle est réglée, sinon la pièce de base).
	if type_equipement == 0 or type_equipement == 1:
		var livree := piece
		if livree == null and not deja:
			livree = piece_epee_defaut if type_equipement == 0 else piece_griffe_defaut
		var avant := livree != null and not (pieces_sac.has(livree) or pieces_portees.has(livree))
		_livrer_piece_arme(livree)
		if avant and pieces_portees.has(livree):
			nom += " (équipé)"
		elif avant:
			nom += " (dans le sac)"
	if deja and piece == null:
		annoncer("%s : tu l'as déjà" % nom)
	else:
		notifier("Obtenu : %s" % nom)
	_actualiser_arme_en_main()
	_actualiser_barre_magie()
	return true


# Appelé par un paquet de carreaux : le carquois gagne des places et se remplit d'autant.
func agrandir_carquois(places: int) -> bool:
	fleches_max += places
	_fleches += places
	_hud.mettre_a_jour_fleches(_fleches, fleches_max, 0.0)
	notifier("Carquois : %d carreaux max" % fleches_max)
	return true


# Met l'arme en main en accord avec ce que le joueur possède (rien, épée ou arbalète).
func _actualiser_arme_en_main() -> void:
	if _arc_equipe and not possede_arbalete:
		_arc_equipe = false
	if not _arc_equipe and not possede_epee and possede_arbalete:
		_arc_equipe = true
		_arc.position = POS_ARC_REPOS
	pivot_epee.visible = possede_epee and not _arc_equipe
	_arc.visible = possede_arbalete and _arc_equipe
	_hud.afficher_fleches(_arc_equipe)
	_afficher_objet()


# Message court au centre de l'écran (utilisé par les coffres).
# Notification d'objet obtenu, en bas à gauche de l'écran, au dessus de la croix directionnelle.
func notifier(texte: String, couleur := Color(1.0, 0.9, 0.55)) -> void:
	_hud.afficher_notification(texte, couleur)


func annoncer(texte: String) -> void:
	_hud.afficher_message(texte)


# Dépense de la magie d'un coup (lecture de pensées). Renvoie faux, avec un message, s'il n'y en a pas assez.
func depenser_magie(cout: float) -> bool:
	if magie < cout:
		_hud.afficher_message("Plus de magie")
		return false
	magie -= cout
	_actualiser_barre_magie()
	return true


# Un bruit : les ennemis calmes à portée viennent voir d'où il vient.
func _faire_du_bruit(rayon: float, nom: String) -> void:
	bruit_en(global_position, rayon, nom)


# Bruit à un endroit précis (utilisé aussi par les flèches qui se plantent).
func bruit_en(endroit: Vector3, rayon: float, nom: String) -> void:
	if rayon <= 0.0:
		return
	print("[Joueur] bruit : %s (rayon %.1f m)" % [nom, rayon])
	for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
		if ennemi.has_method(&"entendre"):
			ennemi.call(&"entendre", endroit, rayon)


# Heure du niveau (envoyée par l'horloge).
func afficher_heure(texte: String) -> void:
	_hud.afficher_heure(texte)


func _gerer_objets() -> void:
	if Input.is_action_just_pressed(&"favori_gauche"):
		_utiliser_objet(_favori_gauche)
	elif Input.is_action_just_pressed(&"favori_bas"):
		_utiliser_objet(_favori_bas)


# Roue de sélection : on maintient LB (G au clavier), le jeu se met en pause. On désigne un objet avec le stick droit
# (la souris au clavier), puis la croix gauche ou bas (1 ou 2 au clavier) l'associe à cet emplacement. Relâcher ferme la roue.
func _gerer_roue() -> bool:
	var veut := Input.is_action_pressed(&"roue") and not _reapparition_en_cours and points_de_vie > 0
	if veut and not _roue_ouverte:
		_roue_ouverte = true
		_roue_souris = Vector2.ZERO
		_roue_choix = -1
		get_tree().paused = true
		_hud.croix_mode_roue(true)
	elif not veut and _roue_ouverte:
		_roue_ouverte = false
		get_tree().paused = false
		_hud.croix_mode_roue(false)
		_hud.afficher_roue(false, [], [], -1, 0, 0)
		return false
	if not _roue_ouverte:
		return false
	var direction := Input.get_vector(&"regard_gauche", &"regard_droite", &"regard_haut", &"regard_bas")
	if direction.length() < 0.4:
		direction = _roue_souris / 100.0
	if direction.length() >= 0.4:
		var nombre := NOMS_OBJETS.size()
		var angle := fposmod(atan2(direction.x, -direction.y), TAU)
		_roue_choix = int(round(angle / (TAU / nombre))) % nombre
	if _roue_choix >= 0:
		if Input.is_action_just_pressed(&"favori_gauche"):
			if _favori_bas == _roue_choix:
				_favori_bas = _favori_gauche
			_favori_gauche = _roue_choix
			_afficher_objet()
		elif Input.is_action_just_pressed(&"favori_bas"):
			if _favori_gauche == _roue_choix:
				_favori_gauche = _favori_bas
			_favori_bas = _roue_choix
			_afficher_objet()
	_hud.afficher_roue(true, NOMS_OBJETS, _sac, _roue_choix, _favori_gauche, _favori_bas)
	return true


# Mode vision : un appui l'allume, un autre l'éteint. Il consomme de la magie (qui ne se recharge pas)
# et s'éteint tout seul quand la magie est vide.
func _gerer_vision(delta: float) -> void:
	if Input.is_action_just_pressed(&"vision"):
		if not possede_lunettes:
			pass  # pas de lunettes : rien ne se passe, pas de message
		elif _vision_active:
			_regler_vision(false)
		elif magie >= magie_min_vision and magie > 0.0:
			_regler_vision(true)
		else:
			_hud.afficher_message("Plus de magie")
	if _vision_active:
		_afficher_ennemis_a_portee()
		magie = maxf(magie - cout_vision * delta, 0.0)
		_actualiser_barre_magie()
		if magie <= 0.0:
			_regler_vision(false)
			_hud.afficher_message("Plus de magie")
	_mettre_a_jour_noir_et_blanc(delta)


# Le monde se désature doucement quand les lunettes s'allument, et retrouve ses couleurs quand elles s'éteignent.
func _mettre_a_jour_noir_et_blanc(delta: float) -> void:
	var voulu := 1.0 if (_vision_active and vision_noir_et_blanc) else 0.0
	if _nb_vision == voulu:
		return
	if _env_monde == null:
		for noeud in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var monde := noeud as WorldEnvironment
			if monde != null and monde.environment != null:
				_env_monde = monde.environment
				_env_adj_origine = _env_monde.adjustment_enabled
				_env_sat_origine = _env_monde.adjustment_saturation
				break
		if _env_monde == null:
			_nb_vision = voulu
			return
	_nb_vision = move_toward(_nb_vision, voulu, delta / 0.25)
	if _nb_vision <= 0.0:
		_env_monde.adjustment_enabled = _env_adj_origine
		_env_monde.adjustment_saturation = _env_sat_origine
	else:
		_env_monde.adjustment_enabled = true
		_env_monde.adjustment_saturation = lerpf(_env_sat_origine, 0.0, _nb_vision)


# Au fond d'un conduit : loin de tout sol où un ennemi peut marcher (carte de marche), et sous un plafond.
# Testé toutes les 0,25 s. Aux entrées du conduit, on reste visible.
func _mettre_a_jour_cache_conduit() -> void:
	var maintenant := Time.get_ticks_msec()
	if maintenant - _test_conduit_ms < 250:
		return
	_test_conduit_ms = maintenant
	var cache := false
	if profondeur_conduit_invisible > 0.0 and get_tree().has_meta(&"navmesh_pret"):
		var carte := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(carte) != 0:
			var pieds := global_position - Vector3.UP * (hauteur_debout * 0.5)
			var proche := NavigationServer3D.map_get_closest_point(carte, pieds)
			var ecart := Vector2(proche.x - pieds.x, proche.z - pieds.z).length()
			if ecart > profondeur_conduit_invisible:
				# Sous un plafond : un toit ou une plateforme à l'air libre n'est pas un conduit.
				var requete := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.UP * 3.0)
				requete.exclude = [get_rid()]
				cache = not get_world_3d().direct_space_state.intersect_ray(requete).is_empty()
	if cache != cache_dans_conduit:
		cache_dans_conduit = cache
		print("[joueur] %s" % ("invisible : au fond d'un conduit" if cache else "visible : sorti du fond du conduit"))


# Calque des lunettes : les ennemis et leurs zones de vue y sont dessinés en couleur, par-dessus le monde en noir et blanc.
# Une seconde caméra (qui voit seulement le calque 20) suit celle du joueur ; son image s'affiche sous l'interface.
func _creer_calque_vision() -> void:
	if _vision_calque != null:
		return
	_vision_calque = CanvasLayer.new()
	_vision_calque.layer = 0
	add_child(_vision_calque)
	var conteneur := SubViewportContainer.new()
	conteneur.stretch = true
	conteneur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vision_calque.add_child(conteneur)
	conteneur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vision_sous_vue = SubViewport.new()
	_vision_sous_vue.transparent_bg = true
	_vision_sous_vue.gui_disable_input = true
	conteneur.add_child(_vision_sous_vue)
	_vision_camera = Camera3D.new()
	_vision_camera.cull_mask = 1 << 19
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	_vision_camera.environment = env
	_vision_sous_vue.add_child(_vision_camera)
	# La caméra principale ne dessine pas ce calque (sinon les ennemis seraient dessinés deux fois).
	camera.cull_mask &= ~(1 << 19)


func _synchroniser_camera_vision() -> void:
	if _vision_camera == null or not _vision_active:
		return
	_vision_camera.global_transform = camera.global_transform
	_vision_camera.fov = camera.fov
	_vision_camera.near = camera.near
	_vision_camera.far = camera.far
	_vision_camera.keep_aspect = camera.keep_aspect


func _regler_vision(actif: bool) -> void:
	_vision_active = actif
	if actif:
		_creer_calque_vision()
	if _vision_calque != null:
		_vision_calque.visible = actif
		_vision_sous_vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS if actif else SubViewport.UPDATE_DISABLED
		_synchroniser_camera_vision()
	_afficher_objet()
	for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
		if ennemi.has_method(&"afficher_vision"):
			ennemi.call(&"afficher_vision", actif and _a_portee_de_lunettes(ennemi))


# Les ennemis qui entrent dans la portée des lunettes apparaissent, ceux qui en sortent disparaissent.
func _afficher_ennemis_a_portee() -> void:
	for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
		if not ennemi.has_method(&"afficher_vision"):
			continue
		var voulu := _a_portee_de_lunettes(ennemi)
		if ennemi.get(&"_vision_active") != voulu:
			ennemi.call(&"afficher_vision", voulu)


func _a_portee_de_lunettes(ennemi: Node) -> bool:
	return (ennemi as Node3D).global_position.distance_to(global_position) <= portee_lunettes


func _utiliser_objet(type_objet: int) -> void:
	# Potion de magie : rend de la magie (rien si la jauge est déjà pleine).
	if type_objet == 2:
		if _sac[2] <= 0 or magie >= magie_max_reelle:
			return
		_sac[2] -= 1
		magie = minf(magie + magie_potion * (1.0 + _bonus_passive(PieceEquipement.EFFET_POTION_MAGIE) / 100.0), magie_max_reelle)
		_actualiser_barre_magie()
		_hud.afficher_message("Magie rechargée")
		_afficher_objet()
		return
	# Rien à faire si le sac est vide ou si la vie est déjà pleine.
	if _sac[type_objet] <= 0 or points_de_vie >= vie_max_reelle:
		return
	_sac[type_objet] -= 1
	var soin := soin_petite_potion if type_objet == 0 else soin_grande_potion
	soin = roundi(soin * (1.0 + _bonus_passive(PieceEquipement.EFFET_SOINS) / 100.0))
	points_de_vie = mini(points_de_vie + soin, vie_max_reelle)
	_mettre_a_jour_vie()
	_hud.flash_soin()
	_afficher_objet()


func _afficher_objet() -> void:
	var gauche: int = _sac[_favori_gauche]
	var bas: int = _sac[_favori_bas]
	# Chaque bouton n'apparaît qu'une fois sa compétence obtenue : potions (première potion ramassée), vision (lunettes), arme (épée ou arbalète).
	var visibles := {"gauche": _potions_connues, "bas": _potions_connues, "haut": possede_lunettes, "droite": possede_epee or possede_arbalete}
	_hud.mettre_a_jour_croix(_favori_gauche, gauche, _favori_bas, bas, _vision_active, _arc_equipe, magie >= magie_min_vision and magie > 0.0, visibles)


# --- Neutralisation furtive : griffe sortie, on fonce sur un ennemi qui ne nous a pas repérés. ---

func _gerer_neutralisation(delta: float) -> void:
	if _delai_neutralisation > 0.0:
		_delai_neutralisation -= delta
	if _temps_coup_griffe > 0.0:
		_temps_coup_griffe -= delta
	if _delai_neutralisation > 0.0 or _accroche or _temps_hissage >= 0.0:
		return
	if not _veut_griffe():
		return
	var vitesse_horizontale := Vector3(velocity.x, 0.0, velocity.z)
	for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
		if not ennemi.has_method(&"peut_etre_neutralise") or not ennemi.call(&"peut_etre_neutralise"):
			continue
		var vers: Vector3 = ennemi.global_position - global_position
		var horizontal := Vector3(vers.x, 0.0, vers.z)
		var distance := horizontal.length()
		if distance > portee_neutralisation or distance < 0.001:
			continue
		# Cas 1 : on fonce vers lui, à peu près à la même hauteur.
		var fonce := absf(vers.y) <= 1.6 and vitesse_horizontale.length() >= vitesse_min_neutralisation \
				and vitesse_horizontale.normalized().dot(horizontal / distance) > 0.5
		# Cas 2 : on lui tombe dessus depuis plus haut.
		var tombe := velocity.y < -3.0 and vers.y < -0.5 and vers.y > -3.5
		if fonce or tombe:
			ennemi.call(&"neutraliser", horizontal / distance, degats_neutralisation)
			if tombe:
				_chute_amortie = true
			_delai_neutralisation = delai_neutralisation
			_temps_coup_griffe = 0.25
			return


# --- Griffe d'escalade : sortie quand on maintient le bouton, plantée dans le mur quand on est accroché. ---

const DUREE_SORTIE_ARME := 0.12
const DUREE_ENTREE_ARME := 0.25
const PROFONDEUR_ARME := 0.7

const GRIFFE_CACHEE := Vector3(-0.3, -0.7, -0.3)
const GRIFFE_EN_MAIN := Vector3(-0.2, -0.2, -0.65)
const DUREE_RECUL_GRIFFE := 0.09
const DUREE_COUP_GRIFFE := 0.05


func _creer_griffe() -> void:
	_griffe = Node3D.new()
	_griffe.position = GRIFFE_CACHEE
	_griffe.visible = false
	camera.add_child(_griffe)
	# Gant à lames : quatre lames d'acier fines et courbes, chacune sur une plaque de cuir de doigt,
	# et un dos de gant en toile. L'origine est la pointe des lames du milieu, le gant est derrière.
	var acier := StandardMaterial3D.new()
	acier.albedo_color = Color(0.72, 0.74, 0.8)
	var cuir := StandardMaterial3D.new()
	cuir.albedo_color = Color(0.33, 0.19, 0.1)
	var laiton := StandardMaterial3D.new()
	laiton.albedo_color = Color(0.7, 0.55, 0.2)
	var xs := [-0.066, -0.022, 0.022, 0.066]
	for i in 4:
		var xt: float = xs[i]
		var zt := 0.0 if (i == 1 or i == 2) else 0.04
		var xb := xt * 0.7
		var precedent := Vector3(xt, 0.0, zt)
		for etape in range(1, 5):
			var t := etape / 4.0
			var p := Vector3(lerpf(xt, xb, t), 0.075 * pow(t, 0.6), lerpf(zt, 0.17, t))
			_ajouter_segment_griffe(precedent, p, lerpf(0.009, 0.02, t), acier)
			precedent = p
		_ajouter_boite_griffe(Vector3(0.036, 0.014, 0.11), Vector3(xb, 0.09, 0.24), cuir)
		_ajouter_boite_griffe(Vector3(0.012, 0.018, 0.012), Vector3(xb, 0.097, 0.21), laiton)


func _ajouter_boite_griffe(taille: Vector3, pos: Vector3, materiau: StandardMaterial3D) -> void:
	var boite := CSGBox3D.new()
	boite.size = taille
	boite.position = pos
	boite.material = materiau
	_griffe.add_child(boite)


# Une boîte fine qui relie deux points : sert à dessiner une serre courbe en deux morceaux.
func _ajouter_segment_griffe(a: Vector3, b: Vector3, epaisseur: float, materiau: StandardMaterial3D) -> void:
	var boite := CSGBox3D.new()
	boite.size = Vector3(epaisseur, epaisseur, a.distance_to(b))
	boite.position = (a + b) * 0.5
	boite.basis = Basis.looking_at((b - a).normalized(), Vector3.UP)
	boite.material = materiau
	_griffe.add_child(boite)


func _poser_griffe(delta: float) -> void:
	if not _accroche:
		_griffe_plantee = false

	# Accroché : la griffe est plantée dans le mur et reste fixe dans le monde,
	# même quand on tourne la caméra. Geste en trois temps : recul, coup, vibration.
	if _accroche:
		if not _griffe_plantee:
			_preparer_plantage()
		_temps_plantage += delta
		var t := _temps_plantage
		var cible := _point_plante - _normale_plante * 0.03
		var recul := cible + _normale_plante * 0.3 + Vector3.UP * 0.08
		var orientation_finale := Basis.looking_at(-_normale_plante, Vector3.UP)
		var position_monde: Vector3
		if t < DUREE_RECUL_GRIFFE:
			var k := smoothstep(0.0, 1.0, t / DUREE_RECUL_GRIFFE)
			position_monde = _depart_pos.lerp(recul, k)
		elif t < DUREE_RECUL_GRIFFE + DUREE_COUP_GRIFFE:
			var k := (t - DUREE_RECUL_GRIFFE) / DUREE_COUP_GRIFFE
			position_monde = recul.lerp(cible, k * k)
		else:
			# Après l'impact, le manche vibre un instant.
			var dt := t - DUREE_RECUL_GRIFFE - DUREE_COUP_GRIFFE
			var secousse := sin(dt * 80.0) * exp(-dt * 16.0)
			position_monde = cible + Vector3.UP * secousse * 0.012 + _normale_plante * secousse * 0.01
		var rotation_monde := _depart_quat.slerp(Quaternion(orientation_finale), clampf(t / DUREE_RECUL_GRIFFE, 0.0, 1.0))
		_griffe.global_position = position_monde
		_griffe.global_basis = Basis(rotation_monde)
		_griffe.visible = true
		return

	var cible_locale := GRIFFE_CACHEE
	var angle := -30.0
	if _veut_griffe():
		cible_locale = GRIFFE_EN_MAIN
		angle = 15.0
	var facteur := 1.0 - exp(-14.0 * delta)
	# Coup de griffe de la neutralisation : il part vers l'avant, vite.
	if _temps_coup_griffe > 0.0:
		cible_locale = Vector3(-0.05, -0.05, -0.8)
		angle = 0.0
		facteur = 1.0 - exp(-40.0 * delta)
	_griffe.position = _griffe.position.lerp(cible_locale, facteur)
	_griffe.rotation = _griffe.rotation.lerp(Vector3(deg_to_rad(angle), 0.0, 0.0), facteur)
	_griffe.visible = _griffe.position.distance_to(GRIFFE_CACHEE) > 0.05


# Cherche le point du mur où la griffe va se planter (à hauteur des yeux, un peu à gauche).
func _preparer_plantage() -> void:
	_griffe_plantee = true
	_temps_plantage = 0.0
	_depart_pos = _griffe.global_position
	_depart_quat = Quaternion(_griffe.global_basis.orthonormalized())
	_normale_plante = _normale_mur
	var origine := camera.global_position - camera.global_transform.basis.x * 0.12 + Vector3.DOWN * 0.05
	var requete := PhysicsRayQueryParameters3D.create(origine, origine - _normale_mur * (distance_accroche + 0.6))
	requete.exclude = [get_rid()]
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	if impact.is_empty():
		_point_plante = origine - _normale_mur * _profondeur_mur
	else:
		_point_plante = impact["position"]
		_normale_plante = impact["normal"]


# --- Arc : Tab / croix droite pour changer d'arme, on maintient l'attaque pour bander, on relâche pour tirer. ---

func _mettre_a_jour_arc(delta: float) -> void:
	if _delai_tir > 0.0:
		_delai_tir -= delta
	# Les flèches reviennent une par une avec le temps.
	if _fleches < fleches_max:
		_temps_recharge_fleche += delta
		if _temps_recharge_fleche >= delai_recharge_fleche_reel:
			_temps_recharge_fleche = 0.0
			_fleches += 1
	else:
		_temps_recharge_fleche = 0.0
	_hud.mettre_a_jour_fleches(_fleches, fleches_max, _temps_recharge_fleche / delai_recharge_fleche_reel)
	# On peut bander et tirer accroché au mur (l'arbalète se tient d'une main).
	var libre := _etat == Etat.REPOS and _temps_esquive < 0.0 and _temps_hissage < 0.0 and not _sur_echelle

	# Changer d'arme : seulement au repos et sans arc bandé. L'arme en main descend hors de
	# l'écran, puis la nouvelle remonte.
	if Input.is_action_just_pressed(&"changer_arme") and not (possede_epee and possede_arbalete):
		annoncer("Une seule arme à ta disposition")
	if Input.is_action_just_pressed(&"changer_arme") and libre and _tension <= 0.0 and not _vise_grappin \
			and not _grappin_vol and not _grappin_actif and possede_epee and possede_arbalete \
			and _temps_changement < 0.0:
		_temps_changement = 0.0
		_echange_fait = false
	if _temps_changement >= 0.0:
		_temps_changement += delta / Engine.time_scale
		if not _echange_fait and _temps_changement >= DUREE_SORTIE_ARME:
			_echange_fait = true
			_arc_equipe = not _arc_equipe
			pivot_epee.visible = not _arc_equipe
			_arc.visible = _arc_equipe
			_arc.position = POS_ARC_REPOS + Vector3(0.0, -PROFONDEUR_ARME, 0.0)
			_hud.afficher_fleches(_arc_equipe)
			_afficher_objet()
		if _temps_changement >= DUREE_SORTIE_ARME + DUREE_ENTREE_ARME:
			_temps_changement = -1.0
			_decalage_arme = 0.0
		elif _temps_changement < DUREE_SORTIE_ARME:
			_decalage_arme = smoothstep(0.0, 1.0, _temps_changement / DUREE_SORTIE_ARME)
		else:
			_decalage_arme = pow(1.0 - (_temps_changement - DUREE_SORTIE_ARME) / DUREE_ENTREE_ARME, 3.0)
		_tension = 0.0
		return
	if not _arc_equipe:
		_tension = 0.0
		return

	var maintient := Input.is_action_pressed(&"attaquer")
	if _tension > 0.0:
		if not libre:
			# Esquive, escalade... : on abandonne le tir.
			_tension = 0.0
		elif maintient or _temps_bandage < duree_bandage_min:
			# Même sur un clic rapide, on bande un court instant avant que la flèche parte.
			# La jauge à remplir = l'endurance qui manque (comme la charge de l'épée).
			_temps_bandage += delta / Engine.time_scale
			var manque := clampf((endurance_max_reelle - endurance) / maxf(endurance_max_reelle, 1.0), 0.02, 1.0)
			_tension = clampf(_temps_bandage / (duree_bandage_plein_reelle * manque), 0.001, 1.0)
		else:
			_tirer()
			_tension = 0.0
	elif maintient and libre and endurance > 0.0 and _fleches > 0 and _delai_tir <= 0.0 \
			and not _vise_grappin and not _grappin_actif and not _grappin_vol:
		_depenser_endurance(cout_tir)
		_temps_bandage = 0.0
		_tension = 0.001


# Ralenti de visée : démarre quand on se met à bander l'arc en l'air, et dure au plus
# « ralenti_duree » secondes. Il s'arrête au tir, si on relâche ou si on touche le sol.
# Un nouveau bandage en l'air le relance (tant qu'on a des flèches et de l'endurance).
func _mettre_a_jour_ralenti(delta: float) -> void:
	var vise := _tension > 0.0 or _vise_grappin
	if not vise:
		_ralenti_epuise = false
	# Le ralenti n'existe que si une pièce l'active : une pour l'arbalète bandée, une pour la visée du grappin.
	var autorise := (_tension > 0.0 and (ralenti_arbalete or _bonus_passive(PieceEquipement.EFFET_RALENTI_ARBALETE) > 0.0)) \
			or (_vise_grappin and (ralenti_grappin or _bonus_passive(PieceEquipement.EFFET_RALENTI_GRAPPIN) > 0.0))
	var veut := ralenti_duree > 0.0 and vise and autorise and not is_on_floor() \
			and not _accroche and _temps_hissage < 0.0
	if veut and not _ralenti_actif and not _ralenti_epuise:
		_ralenti_actif = true
		_temps_ralenti = 0.0
	if _ralenti_actif:
		_temps_ralenti += delta / Engine.time_scale
		if not veut:
			_ralenti_actif = false
		elif _temps_ralenti >= ralenti_duree:
			_ralenti_actif = false
			_ralenti_epuise = true
	_appliquer_ralenti(_ralenti_actif)


# Le temps ralentit, mais on augmente le nombre de pas de physique pour que le mouvement
# reste fluide à l'écran.
func _appliquer_ralenti(actif: bool) -> void:
	var vitesse := ralenti_vitesse if actif else 1.0
	if is_equal_approx(Engine.time_scale, vitesse):
		return
	Engine.time_scale = vitesse
	Engine.physics_ticks_per_second = roundi(_ticks_normaux / vitesse)


# --- Grappin : on maintient pour viser (ralenti en l'air), on relâche pour tirer. ---

# Gadget sous l'arbalète, corde et pointe (la pointe et la corde sont libres dans le monde).
func _creer_grappin_visuel() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.25, 0.27, 0.3)
	var gadget := MeshInstance3D.new()
	var forme := BoxMesh.new()
	forme.size = Vector3(0.05, 0.05, 0.16)
	gadget.mesh = forme
	gadget.material_override = metal
	gadget.position = Vector3(0.0, -0.06, -0.18)
	_arc.add_child(gadget)
	_bouche_grappin = Node3D.new()
	_bouche_grappin.position = Vector3(0.0, -0.06, -0.27)
	_arc.add_child(_bouche_grappin)

	var matiere_corde := StandardMaterial3D.new()
	matiere_corde.albedo_color = Color(0.55, 0.42, 0.25)
	_corde_grappin = MeshInstance3D.new()
	var forme_corde := BoxMesh.new()
	forme_corde.size = Vector3(0.025, 0.025, 1.0)
	_corde_grappin.mesh = forme_corde
	_corde_grappin.material_override = matiere_corde
	_corde_grappin.top_level = true
	_corde_grappin.visible = false
	add_child(_corde_grappin)

	_pointe_grappin = MeshInstance3D.new()
	var forme_pointe := BoxMesh.new()
	forme_pointe.size = Vector3(0.07, 0.07, 0.18)
	_pointe_grappin.mesh = forme_pointe
	_pointe_grappin.material_override = metal
	_pointe_grappin.top_level = true
	_pointe_grappin.visible = false
	add_child(_pointe_grappin)


# Point d'où part la corde : le gadget sous l'arbalète (ou à la même place, arbalète rangée).
func _origine_grappin() -> Vector3:
	if _arc_equipe and _temps_changement < 0.0:
		return _bouche_grappin.global_position
	return camera.global_transform * (POS_ARC_REPOS + Vector3(0.0, -0.06, -0.27))


# Tend la corde entre le gadget et le bout (la pointe est posée au bout).
func _tendre_corde(bout: Vector3) -> void:
	var debut := _origine_grappin()
	var vers := bout - debut
	var longueur := vers.length()
	if longueur < 0.05:
		_cacher_corde()
		return
	var sens := vers / longueur
	var haut := Vector3.UP if absf(sens.y) < 0.99 else Vector3.RIGHT
	var base := Basis.looking_at(sens, haut)
	_corde_grappin.global_transform = Transform3D(base.scaled_local(Vector3(1.0, 1.0, longueur)), (debut + bout) * 0.5)
	_pointe_grappin.global_transform = Transform3D(base, bout - sens * 0.05)
	_corde_grappin.visible = true
	_pointe_grappin.visible = true


func _cacher_corde() -> void:
	_corde_grappin.visible = false
	_pointe_grappin.visible = false


func _mettre_a_jour_grappin(delta: float) -> void:
	# Recharge : seulement au sol, une charge à la fois.
	if _charges_grappin < charges_grappin_max:
		if is_on_floor() and not _accroche:
			_temps_recharge_grappin += delta
			if _temps_recharge_grappin >= delai_recharge_grappin_reel:
				_temps_recharge_grappin = 0.0
				_charges_grappin += 1
	else:
		_temps_recharge_grappin = 0.0
	var progression := 1.0
	if delai_recharge_grappin_reel > 0.0:
		progression = _temps_recharge_grappin / delai_recharge_grappin_reel
	_hud.mettre_a_jour_grappin(_charges_grappin, charges_grappin_max if possede_grappin else 0, progression)
	# Après le grappin, l'arme qu'on avait en main revient toute seule.
	if _retour_arme and not _vise_grappin and not _grappin_vol and not _grappin_actif \
			and _temps_changement < 0.0:
		_retour_arme = false
		if _arc_equipe:
			_demarrer_changement_arme()
	# La pointe vole jusqu'au mur : on la voit partir et s'accrocher, puis la traction commence.
	if _grappin_vol:
		_vise_grappin = false
		_temps_vol += delta
		var avancement := clampf(_temps_vol / _duree_vol, 0.0, 1.0)
		_tendre_corde(_origine_grappin().lerp(_point_impact, avancement))
		if avancement >= 1.0:
			_grappin_vol = false
			_grappin_actif = true
			_temps_grappin = 0.0
			# Accroché, on est immobile ; sinon on garde l'élan, qui s'éteint doucement pendant la pause.
			if _accroche:
				_lacher_mur()
				velocity = Vector3.ZERO
			_delai_accroche = 0.0
			_temps_hissage = -1.0
			_temps_pause = 0.0
			# Le grappin prend le relais d'une esquive en cours.
			_temps_esquive = -1.0
		return
	if _grappin_actif:
		_vise_grappin = false
		return
	# On peut sortir le grappin pendant une esquive (au sol ou en l'air).
	var libre := _etat == Etat.REPOS and _temps_hissage < 0.0 and not _sur_echelle
	if _vise_grappin:
		if not libre or _tension > 0.0:
			_vise_grappin = false
		elif not Input.is_action_pressed(&"grappin"):
			_vise_grappin = false
			_lancer_grappin()
	elif Input.is_action_just_pressed(&"grappin") and not possede_grappin:
		pass  # pas de grappin : rien ne se passe, pas de message
	elif Input.is_action_just_pressed(&"grappin") and libre and _tension <= 0.0 \
			and _temps_changement < 0.0 and _charges_grappin > 0:
		_vise_grappin = true
		# Le grappin est sous l'arbalète : elle remonte à l'écran le temps de l'utiliser.
		if not _arc_equipe:
			_retour_arme = true
			_demarrer_changement_arme()


# Le champ de vision se resserre pendant la pause du grappin, puis s'élargit pendant la traction.
func _mettre_a_jour_fov(delta: float) -> void:
	var cible := _fov_base
	if _grappin_actif and effet_fov_grappin > 0.0:
		if _temps_pause < pause_grappin:
			cible = _fov_base - 5.0 * effet_fov_grappin
		else:
			cible = _fov_base + 10.0 * effet_fov_grappin
	if _temps_glissade >= 0.0 and effet_glissade > 0.0:
		cible = _fov_base + 6.0 * effet_glissade
	camera.fov = lerpf(camera.fov, cible, 1.0 - exp(-10.0 * delta))


func _demarrer_changement_arme() -> void:
	_temps_changement = 0.0
	_echange_fait = false


func _lancer_grappin() -> void:
	var origine := camera.global_position
	var direction := -camera.global_transform.basis.z
	var requete := PhysicsRayQueryParameters3D.create(origine, origine + direction * portee_grappin)
	requete.exclude = [get_rid()]
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	var cible: Object = impact["collider"] if not impact.is_empty() else null
	# Rien à portée, ou un ennemi : le grappin ne part pas et la charge est gardée.
	if impact.is_empty() or cible.has_method("prendre_coup"):
		annoncer("Rien à portée")
		return
	_charges_grappin -= 1
	_faire_du_bruit(rayon_bruit_grappin, "grappin")
	_point_impact = impact["position"]
	_normale_impact = impact["normal"]
	# Point d'arrivée : devant le mur, ou au-dessus d'un sol (on s'y pose), ou sous un plafond.
	var decalage: Vector3 = _normale_impact * 0.5
	if absf(_normale_impact.y) > 0.7:
		decalage = Vector3.UP * signf(_normale_impact.y) * (hauteur_debout * 0.5 + 0.1)
	_point_grappin = _point_impact + decalage
	_point_mur_grappin = _point_grappin
	_temps_vol = 0.0
	_elan_actif = false
	_elan_possible = false
	# Si on vise le côté d'un mur dont le haut est un rebord libre, on prépare le point au-dessus
	# du rebord où mène l'élan (par défaut, sauf griffe maintenue).
	if absf(_normale_impact.y) <= 0.3:
		var base: Vector3 = _point_impact - _normale_impact * 0.1
		var haut_requete := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 1.6, base + Vector3.DOWN * 1.4)
		haut_requete.exclude = [get_rid()]
		var dessus := get_world_3d().direct_space_state.intersect_ray(haut_requete)
		if not dessus.is_empty() and dessus["normal"].y > 0.7:
			var sommet: Vector3 = dessus["position"]
			var degage := PhysicsRayQueryParameters3D.create(sommet + Vector3.UP * 0.1, sommet + Vector3.UP * hauteur_debout)
			degage.exclude = [get_rid()]
			# (l'élan sur un rebord n'existe qu'avec une pièce qui donne la propulsion du grappin)
			if get_world_3d().direct_space_state.intersect_ray(degage).is_empty() and (elan_grappin or _bonus_passive(PieceEquipement.EFFET_ELAN_GRAPPIN) > 0.0):
				_point_elan = sommet - _normale_impact * 0.4 + Vector3.UP * (hauteur_debout * 0.5 + 0.1)
				_elan_possible = true
	_duree_vol = maxf(origine.distance_to(_point_impact) / vitesse_pointe_grappin, 0.04)
	_temps_max_grappin = _point_grappin.distance_to(global_position) / vitesse_grappin + 0.6
	# Les ennemis alertés qui me voient devinent où je vais atterrir.
	var atterrissage := _point_grappin
	if _elan_possible:
		# Rebord libre : l'élan m'emporte au delà du rebord, dans la direction du grappin (environ 4 m), puis je retombe au sol.
		var sens := _point_elan - global_position
		sens.y = 0.0
		if sens.length() > 0.1:
			var loin: Vector3 = _point_elan + sens.normalized() * 4.0
			var requete_sol := PhysicsRayQueryParameters3D.create(loin + Vector3.UP * 2.0, loin + Vector3.DOWN * 20.0)
			requete_sol.exclude = [get_rid()]
			var sol := get_world_3d().direct_space_state.intersect_ray(requete_sol)
			if not sol.is_empty() and sol["normal"].y > 0.7:
				atterrissage = (sol["position"] as Vector3) + Vector3.UP * (hauteur_debout * 0.5)
			else:
				atterrissage = _point_elan
		else:
			atterrissage = _point_elan
	for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
		if ennemi.has_method(&"reperer_grappin"):
			ennemi.reperer_grappin(global_position, atterrissage, rayon_bruit_grappin)
	_grappin_vol = true


func _deplacer_grappin(delta: float) -> void:
	# Élan : si on maintient le bouton de la griffe pendant la pause ou le trajet, le trajet est
	# dévié vers le point au-dessus du rebord.
	if _elan_possible:
		var veut_elan := not _veut_griffe()
		# Contrôle simplifié : pas d'élan par défaut (on se hisse), un appui sur saut le déclenche.
		if controle_simplifie:
			veut_elan = _elan_actif or Input.is_action_just_pressed(&"sauter")
		if veut_elan != _elan_actif:
			_elan_actif = veut_elan
			_point_grappin = _point_elan if veut_elan else _point_mur_grappin
			_temps_max_grappin = _temps_grappin + global_position.distance_to(_point_grappin) / vitesse_grappin + 0.6
	# Moment suspendu : la pointe est plantée, la corde tendue. Le joueur flotte et son élan
	# s'éteint doucement (il n'est pas figé d'un coup, pas de gravité).
	if _temps_pause < pause_grappin:
		_temps_pause += delta
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		move_and_slide()
		_tendre_corde(_point_impact)
		return
	# Pendant la traction, plus aucune collision : un muret sur le chemin ne bloque pas.
	collision_mask = 0
	_temps_grappin += delta
	var vers := _point_grappin - global_position
	var distance := vers.length()
	if distance < 0.2 or _temps_grappin > _temps_max_grappin:
		_finir_grappin()
		return
	_sens_grappin = vers.normalized()
	velocity = _sens_grappin * minf(vitesse_grappin, distance / delta)
	move_and_slide()
	_tendre_corde(_point_impact)


func _finir_grappin() -> void:
	_grappin_actif = false
	collision_mask = _masque_normal
	_cacher_corde()
	_delai_accroche = 0.0
	# Contrôle simplifié : après le grappin on peut s'accrocher ou se hisser, comme après un saut.
	if controle_simplifie:
		_arme_accroche = true
		_attend_apex = false
	var elan := _elan_actif
	_elan_actif = false
	# Élan : on est arrivé au-dessus du rebord. Si on maintient la griffe, on est projeté dans le
	# prolongement du trajet en gardant une partie de la vitesse du grappin ; sinon on retombe
	# simplement sur le rebord.
	if elan:
		velocity = _sens_grappin * vitesse_grappin * inertie_elan_grappin
		_delai_accroche = 0.5
		return
	velocity = Vector3.ZERO
	# Visé par le dessus (sommet d'un mur, sol) ou par le dessous : on se pose, pas de hissage.
	if absf(_normale_impact.y) > 0.3:
		return
	# Arrivée contre un rebord : on se hisse tout seul. Sinon, si on maintient la griffe elle se
	# plante (voir l'escalade), et sinon on tombe.
	var mur := _lancer_rayon_mur(0.0, -_normale_impact)
	if mur.is_empty():
		mur = _chercher_mur_autour()
	if not mur.is_empty() and absf(mur["normal"].y) <= 0.3 and _est_un_rebord(mur):
		_lancer_hissage(-mur["normal"], mur)


func _tirer() -> void:
	_delai_tir = delai_entre_tirs
	_faire_du_bruit(rayon_bruit_tir, "tir")
	# Tir en l'air : petit saut gratuit vers le haut (la vitesse horizontale ne change pas).
	# (seulement si une pièce donne la propulsion de l'arbalète)
	if not is_on_floor() and not _accroche and force_bond_tir > 0.0 and (bond_tir_arbalete or _bonus_passive(PieceEquipement.EFFET_BOND_ARBALETE) > 0.0):
		velocity.y = vitesse_saut * force_bond_tir
	_fleches = maxi(_fleches - 1, 0)
	var direction := -camera.global_transform.basis.z
	var script_fleche: GDScript = load("res://scripts/fleche.gd")
	var fleche = script_fleche.new()
	fleche.gravite = gravite_fleche
	fleche.zone_tete = zone_tete
	fleche.rayon_bruit_impact = rayon_bruit_impact_fleche
	fleche.multiplicateur_tete = multiplicateur_tir_tete
	fleche.multiplicateur_discretion = multiplicateur_discretion_arc
	get_tree().current_scene.add_child(fleche)
	fleche.global_position = camera.global_position + direction * 0.6
	var vitesse := lerpf(vitesse_fleche_min, vitesse_fleche_max, _tension)
	var degats := roundi(degats_fleche_reels * lerpf(1.0, multiplicateur_charge, pow(_tension, courbe_charge)))
	fleche.lancer(direction, vitesse, degats, self)


# Arbalète : position au repos et position quand on vise (elle vient vers le centre).
const POS_ARC_REPOS := Vector3(0.25, -0.26, -0.5)
const POS_ARC_VISEE := Vector3(0.08, -0.17, -0.45)


# L'arme à distance est une arbalète : une main suffit, on peut s'en servir accroché au mur.
func _creer_arc() -> void:
	_arc = Node3D.new()
	_arc.visible = false
	camera.add_child(_arc)
	var bois := Color(0.4, 0.25, 0.12)
	var metal := Color(0.35, 0.35, 0.4)
	# Crosse et rail.
	_ajouter_morceau_arc(Vector3(0.06, 0.07, 0.5), Vector3(0.0, 0.0, 0.0), 0.0, bois)
	_ajouter_morceau_arc(Vector3(0.03, 0.02, 0.46), Vector3(0.0, 0.045, -0.02), 0.0, metal)
	# Arc horizontal à l'avant : un centre et deux branches qui reculent un peu.
	_ajouter_morceau_arc(Vector3(0.1, 0.04, 0.04), Vector3(0.0, 0.03, -0.22), 0.0, metal)
	var branche_g := _ajouter_morceau_arc(Vector3(0.32, 0.025, 0.025), Vector3(-0.15, 0.03, -0.18), 0.0, bois)
	branche_g.rotation_degrees.y = -15.0
	var branche_d := _ajouter_morceau_arc(Vector3(0.32, 0.025, 0.025), Vector3(0.15, 0.03, -0.18), 0.0, bois)
	branche_d.rotation_degrees.y = 15.0
	# Corde (elle recule quand on bande) et carreau posé sur le rail.
	_corde = _ajouter_morceau_arc(Vector3(0.6, 0.006, 0.006), Vector3(0.0, 0.05, -0.14), 0.0, Color(0.9, 0.9, 0.8))
	_fleche_arc = _ajouter_morceau_arc(Vector3(0.014, 0.014, 0.4), Vector3(0.0, 0.065, -0.34), 0.0, Color(0.55, 0.38, 0.2))
	_fleche_arc.visible = false
	_arc.position = POS_ARC_REPOS


func _ajouter_morceau_arc(taille: Vector3, position_morceau: Vector3, angle_x: float, couleur: Color) -> CSGBox3D:
	var morceau := CSGBox3D.new()
	morceau.size = taille
	morceau.position = position_morceau
	morceau.rotation_degrees.x = angle_x
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = couleur
	morceau.material = materiau
	_arc.add_child(morceau)
	return morceau


# Petites marches : une marche basse (jusqu'à « hauteur_petite_marche ») se monte comme une pente.
# Quand on avance contre elle, le joueur s'élève régulièrement (sans gravité) tout en continuant d'avancer,
# jusqu'à être posé dessus. Les coffres, les ennemis et les objets interactifs ne se montent pas.
func _monter_petite_marche(delta: float, au_sol: bool) -> void:
	if hauteur_petite_marche <= 0.0 or _accroche or _temps_hissage >= 0.0 or _grappin_actif:
		_montee_marche = 0.0
		return
	var entree := Input.get_vector(&"gauche", &"droite", &"avancer", &"reculer")
	var direction := global_transform.basis * Vector3(entree.x, 0.0, entree.y)
	direction.y = 0.0
	var veut_avancer := entree.length() >= 0.3 and direction.length() >= 0.1 and not _penche_actif
	var vitesse_horizontale := Vector2(velocity.x, velocity.z).length()
	# En train de monter : on s'élève et on continue d'avancer.
	if _montee_marche > 0.0:
		# Un saut ou l'arrêt du mouvement interrompt la montée.
		if not veut_avancer or velocity.y > 0.1:
			_montee_marche = 0.0
			return
		direction = direction.normalized()
		var pas := minf(_montee_marche, vitesse_montee_petite_marche * delta)
		global_position.y += pas
		_montee_marche -= pas
		var vitesse := maxf(vitesse_horizontale, vitesse_marche_reelle * 0.8)
		velocity.x = direction.x * vitesse
		velocity.z = direction.z * vitesse
		velocity.y = 0.0
		return
	if not au_sol or velocity.y > 0.1 or not veut_avancer:
		return
	direction = direction.normalized()
	var motion := direction * (0.12 + vitesse_horizontale * delta)
	# Rien devant : pas de marche à monter.
	var devant := KinematicCollision3D.new()
	if not test_move(global_transform, motion, devant):
		return
	var obstacle := devant.get_collider() as Node
	if obstacle != null and (obstacle.is_in_group(&"interactif") or obstacle.is_in_group(&"ennemi") or obstacle.has_method(&"prendre_coup")):
		return
	var h := hauteur_petite_marche
	# De la place au-dessus de la tête pour se lever.
	if test_move(global_transform, Vector3.UP * h):
		return
	# On vérifie que le dessus de la marche est libre et plat (sinon c'est un mur, pas une marche).
	var ecart := devant.get_travel().length()
	var avance := direction * (ecart + _capsule.radius + 0.05)
	var leve := global_transform.translated(Vector3.UP * h)
	if test_move(leve, avance):
		return
	var resultat := KinematicCollision3D.new()
	var apres := leve.translated(avance)
	if not test_move(apres, Vector3.DOWN * (h + 0.05), resultat):
		return
	if resultat.get_normal().y < 0.7:
		return
	var gain := h + resultat.get_travel().y
	if gain < 0.02 or gain > h:
		return
	_montee_marche = gain + 0.02


# Flash blanc sur toutes les pièces de l'arbalète (même principe que l'épée).
func _flasher_arc(intensite: float) -> void:
	if _arc == null:
		return
	for enfant in _arc.get_children():
		var piece := enfant as CSGPrimitive3D
		if piece == null:
			continue
		var matiere := piece.material as StandardMaterial3D
		if matiere == null:
			continue
		matiere.emission_enabled = intensite > 0.0
		matiere.emission = Color.WHITE
		matiere.emission_energy_multiplier = 2.5 * intensite


# Quand on bande, l'arc vient vers le centre, la corde recule et la flèche apparaît.
func _poser_arc() -> void:
	if not _arc_equipe:
		return
	var cible := POS_ARC_REPOS.lerp(POS_ARC_VISEE, clampf(_tension * 3.0, 0.0, 1.0))
	cible.y -= PROFONDEUR_ARME * _decalage_arme
	_arc.position = _arc.position.lerp(cible, 0.5 if _temps_changement >= 0.0 else 0.3)
	_corde.position.z = -0.14 + _tension * 0.22
	# Le carreau reste posé sur le rail tant qu'il en reste au moins un dans le carquois.
	_fleche_arc.visible = _tension > 0.0 or _fleches > 0
	# Toujours à la place du carreau armé (c'est la corde qui vient le chercher quand on bande).
	_fleche_arc.position.z = -0.12


# --- Coup d'épée : élan, charge (tant qu'on maintient), impact, récupération. ---
# On maintient le bouton pour charger, on le relâche pour frapper.
# Un simple clic frappe avec la force de base. Impossible à annuler.

func _mettre_a_jour_coup(delta: float) -> void:
	# Sur une échelle : pas d'arme.
	if _sur_echelle:
		_attaque_memorisee = false
		return
	# Avec l'arc en main, le clic sert à bander l'arc, pas à frapper.
	if (_arc_equipe or _temps_changement >= 0.0) and _etat == Etat.REPOS:
		_attaque_memorisee = false
		return
	# Un appui pendant l'impact ou la récupération est gardé en mémoire : le coup suivant
	# démarre dès la fin de la récupération, et si on maintient, la charge démarre aussi.
	# Pareil pendant une esquive : le coup part (ou la charge démarre) à la fin de l'esquive.
	var occupe := _etat == Etat.IMPACT or _etat == Etat.RECUPERATION or _temps_esquive >= 0.0
	if occupe and Input.is_action_just_pressed(&"attaquer"):
		_attaque_memorisee = true

	if _etat == Etat.REPOS:
		# Pendant l'esquive, on attend sa fin sans perdre l'appui.
		if _temps_esquive >= 0.0:
			return
		var demande := Input.is_action_just_pressed(&"attaquer") or _attaque_memorisee
		_attaque_memorisee = false
		# Il faut avoir un peu d'endurance pour frapper. Le coup peut la vider complètement.
		if demande and not possede_epee:
			return
		if demande and endurance > 0.0:
			_depenser_endurance(cout_coup)
			_changer_etat(Etat.ELAN)
		return

	_temps_etat += delta
	match _etat:
		Etat.ELAN:
			# La charge se remplit déjà pendant que l'épée se lève.
			if Input.is_action_pressed(&"attaquer"):
				_avancer_charge(delta)
			if _temps_etat >= duree_elan:
				if Input.is_action_pressed(&"attaquer"):
					_changer_etat(Etat.CHARGE)
				else:
					_changer_etat(Etat.IMPACT)
					_frapper()
		Etat.CHARGE:
			_avancer_charge(delta)
			if not Input.is_action_pressed(&"attaquer"):
				_changer_etat(Etat.IMPACT)
				_frapper()
		Etat.IMPACT:
			if _temps_etat >= duree_impact:
				_changer_etat(Etat.RECUPERATION)
		Etat.RECUPERATION:
			if _temps_etat >= duree_recuperation:
				_changer_etat(Etat.REPOS)


# La jauge à remplir = l'endurance qui manque. Plus on est fatigué,
# plus elle est grande, donc plus la charge est longue. Charger ne coûte rien.
func _avancer_charge(delta: float) -> void:
	_temps_charge += delta
	var manque := clampf((endurance_max_reelle - endurance) / maxf(endurance_max_reelle, 1.0), 0.02, 1.0)
	_charge = clampf(_temps_charge / (duree_charge_pleine_reelle * manque), 0.0, 1.0)


func _changer_etat(nouvel_etat: Etat) -> void:
	_etat = nouvel_etat
	_temps_etat = 0.0
	if nouvel_etat == Etat.REPOS or nouvel_etat == Etat.ELAN:
		_charge = 0.0
		_temps_charge = 0.0


func _frapper() -> void:
	_faire_du_bruit(rayon_bruit_epee, "coup d'épée")
	var direction := -global_transform.basis.z
	direction.y = 0.0
	direction = direction.normalized()
	# La force va de 1 fois les dégâts de base (sans charge) à "multiplicateur" fois (charge pleine).
	var force_charge := pow(_charge, courbe_charge)
	var degats := roundi(degats_coup_reels * lerpf(1.0, multiplicateur_charge, force_charge))
	for corps in zone_coup.get_overlapping_bodies():
		if corps != self and corps.has_method(&"prendre_coup"):
			corps.call(&"prendre_coup", direction, degats)


# Visuel de l'épée : le même que l'équipement posé dans le niveau (lame d'acier, garde sombre, poignée de bois).
# La boîte de la scène sert de lame (c'est elle qui change de couleur quand on charge le coup).
func _habiller_epee() -> void:
	# Le tranchant est de face (la lame est large de haut en bas), pas à plat : sinon elle ressemble à une tapette.
	epee.size = Vector3(0.04, 0.09, 0.62)
	epee.translate_object_local(Vector3(0.0, 0.0, -0.11))
	epee.rotate_object_local(Vector3(0.0, 0.0, 1.0), deg_to_rad(25.0))
	var sombre := StandardMaterial3D.new()
	sombre.albedo_color = Color(0.25, 0.25, 0.28)
	var bois := StandardMaterial3D.new()
	bois.albedo_color = Color(0.45, 0.3, 0.15)
	var garde := CSGBox3D.new()
	garde.size = Vector3(0.05, 0.24, 0.05)
	garde.position = Vector3(0.0, 0.0, 0.34)
	garde.material = sombre
	epee.add_child(garde)
	var poignee := CSGBox3D.new()
	poignee.size = Vector3(0.06, 0.06, 0.2)
	poignee.position = Vector3(0.0, 0.0, 0.46)
	poignee.material = bois
	epee.add_child(poignee)


func _poser_epee(delta: float) -> void:
	var angle := ANGLE_REPOS
	# Au repos, l'épée revient en douceur à sa place (utile quand une esquive coupe la récupération).
	if _etat == Etat.REPOS:
		angle = lerpf(pivot_epee.rotation_degrees.x, ANGLE_REPOS, 1.0 - exp(-VITESSE_RETOUR_EPEE * delta))
	match _etat:
		Etat.ELAN:
			angle = lerpf(ANGLE_REPOS, ANGLE_ELAN, clampf(_temps_etat / duree_elan, 0.0, 1.0))
		Etat.CHARGE:
			# L'épée reste levée et tremble de plus en plus.
			angle = ANGLE_ELAN + sin(_temps_etat * 45.0) * _charge * 2.5
		Etat.IMPACT:
			angle = lerpf(ANGLE_ELAN, ANGLE_IMPACT, clampf(_temps_etat / duree_impact, 0.0, 1.0))
		Etat.RECUPERATION:
			angle = lerpf(ANGLE_IMPACT, ANGLE_REPOS, clampf(_temps_etat / duree_recuperation, 0.0, 1.0))
	pivot_epee.rotation_degrees.x = angle
	pivot_epee.position = _position_epee_base + Vector3(0.0, -PROFONDEUR_ARME * _decalage_arme, 0.0)

	# L'épée change de couleur selon la charge (grise à vide, orange à pleine charge).
	var intensite := _charge if (_etat == Etat.ELAN or _etat == Etat.CHARGE or _etat == Etat.IMPACT) else 0.0
	_materiau_epee.albedo_color = couleur_epee.lerp(couleur_epee_chargee, intensite)

	# Flash blanc au moment où la charge (épée) ou le bandage (arbalète) arrive au maximum.
	var pleine := false
	if _arc_equipe:
		pleine = _tension >= 1.0
	else:
		pleine = _charge >= 1.0 and (_etat == Etat.ELAN or _etat == Etat.CHARGE)
	if pleine and not _charge_etait_pleine and duree_flash_charge > 0.0:
		_flash_charge = duree_flash_charge
	_charge_etait_pleine = pleine
	_flash_charge = maxf(_flash_charge - delta / maxf(Engine.time_scale, 0.01), 0.0)
	var flash := _flash_charge / duree_flash_charge if duree_flash_charge > 0.0 else 0.0
	_materiau_epee.albedo_color = _materiau_epee.albedo_color.lerp(Color.WHITE, flash)
	_materiau_epee.emission_enabled = flash > 0.0
	_materiau_epee.emission = Color.WHITE
	_materiau_epee.emission_energy_multiplier = 2.5 * flash
	_flasher_arc(flash)

	# La charge s'affiche aussi sur la barre d'endurance.
	if _arc_equipe:
		_hud.mettre_a_jour_charge(_tension)
	else:
		_hud.mettre_a_jour_charge(_charge if (_etat == Etat.ELAN or _etat == Etat.CHARGE) else 0.0)
	_poser_arc()

# Les passives du joueur, pour la page « Passives » du journal : celles des pièces portées et celles débloquées pour toujours.
# Chaque entrée : {"titre": nom de la passive, "texte": ce qu'elle fait et d'où elle vient}.
func passives_actives() -> Array:
	var noms_effets := ["", "dégâts du coup d'épée", "bruit des déplacements", "efficacité des soins", "régénération d'endurance", "vie maximale", "endurance maximale", "magie maximale", "vitesse de déplacement", "distance du dash", "hauteur des sauts", "vitesse de charge", "dégâts de l'arbalète", "bruit des chutes", "vitesse de repérage par les ennemis", "bruit de la marche", "bruit de la course", "vitesse de repérage quand tu es debout", "vitesse de repérage quand tu es accroupi", "vitesse de marche", "vitesse de course", "vitesse accroupi", "coût du sprint en endurance", "efficacité des potions de magie", "dégâts de chute", "ralenti en l'air à l'arbalète", "ralenti en l'air au grappin", "propulsion de l'arbalète en l'air", "propulsion du grappin sur un rebord", "sprint accroupi", "bruit quand tu es accroupi", "vitesse du vol à la tire", "chance de butin en plus", "options de dialogue coopératives", "options de dialogue rationnelles", "options de dialogue coercitives", "options de dialogue trompeuses", "options de dialogue neutres"]
	var pieces: Array = []
	for piece in pieces_portees:
		if piece != null and not pieces.has(piece):
			pieces.append(piece)
	for cle in debloque:
		if not pieces.has(cle):
			pieces.append(cle)
	var liste: Array = []
	for piece in pieces:
		if str(piece.passive_nom) == "" or not passive_active(piece):
			continue
		var niveau_maitrise := palier_atteint(piece)
		var force: float = piece.passive_valeur * float(maxi(1, niveau_maitrise))
		var lignes: Array[String] = [str(piece.passive_description)]
		if piece.passive_effet > 0 and piece.passive_effet < noms_effets.size():
			if piece.passive_effet == PieceEquipement.EFFET_RALENTI_ARBALETE or piece.passive_effet == PieceEquipement.EFFET_RALENTI_GRAPPIN or piece.passive_effet == PieceEquipement.EFFET_BOND_ARBALETE or piece.passive_effet == PieceEquipement.EFFET_ELAN_GRAPPIN or piece.passive_effet == PieceEquipement.EFFET_SPRINT_ACCROUPI or (piece.passive_effet >= PieceEquipement.EFFET_OPTIONS_COOPERATIF and piece.passive_effet <= PieceEquipement.EFFET_OPTIONS_NEUTRE):
				lignes.append("Effet : %s (activé)" % noms_effets[piece.passive_effet])
			elif piece.passive_effet >= PieceEquipement.EFFET_VIE_MAX and piece.passive_effet <= PieceEquipement.EFFET_MAGIE_MAX:
				lignes.append("Effet : +%d de %s" % [roundi(force), noms_effets[piece.passive_effet]])
			else:
				var effets_moins: Array = [PieceEquipement.EFFET_BRUIT, PieceEquipement.EFFET_BRUIT_CHUTE, PieceEquipement.EFFET_REPERAGE, PieceEquipement.EFFET_BRUIT_MARCHE, PieceEquipement.EFFET_BRUIT_COURSE, PieceEquipement.EFFET_REPERAGE_DEBOUT, PieceEquipement.EFFET_REPERAGE_ACCROUPI, PieceEquipement.EFFET_COUT_SPRINT, PieceEquipement.EFFET_DEGATS_CHUTE, PieceEquipement.EFFET_BRUIT_ACCROUPI]
				var signe := "-" if effets_moins.has(piece.passive_effet) else "+"
				lignes.append("Effet : %s%d %% de %s" % [signe, roundi(force), noms_effets[piece.passive_effet]])
		lignes.append("")
		lignes.append("Pièce : %s (%s)" % [piece.nom, "portée" if pieces_portees.has(piece) else "dans le sac"])
		if niveau_maitrise >= 1:
			lignes.append("Permanente : débloquée, niveau de maîtrise %d" % niveau_maitrise)
		else:
			lignes.append("Active tant que la pièce est portée")
		liste.append({"titre": str(piece.passive_nom), "texte": "\n".join(lignes)})
	return liste


# Les caractéristiques du joueur, pour le journal : [nom, valeur, unité, "plus haut = mieux"].
# Avec apercu = vrai, on calcule comme si l'emplacement portait cette pièce (null = vide), sans rien changer.
func valeurs_stats(apercu := false, emplacement := 0, piece: PieceEquipement = null) -> Array:
	var ancienne: PieceEquipement = null
	if apercu:
		ancienne = pieces_portees[emplacement]
		pieces_portees[emplacement] = piece
	var resultat: Array = [
		["Vie", float(vie_max_reelle), "", true],
		["Endurance", endurance_max_reelle, "", true],
		["Magie", magie_max_reelle, "", true],
		["Dégâts d'épée", degats_coup_reels, "", true],
		["Vitesse de charge", 100.0 * _facteur_charge, " %", true],
		["Dégâts de l'arbalète", 100.0 + _bonus_passive(PieceEquipement.EFFET_DEGATS_ARBALETE), " %", true],
		["Bruit des déplacements", 100.0 * _facteur_bruit, " %", false],
		["Efficacité des potions de magie", 100.0 + _bonus_passive(PieceEquipement.EFFET_POTION_MAGIE), " %", true],
		["Dégâts de chute", 100.0 * degats_chute_reduits, " %", false],
		["Efficacité des soins", 100.0 + _bonus_passive(PieceEquipement.EFFET_SOINS), " %", true],
		["Régénération d'endurance", 100.0 + _bonus_passive(PieceEquipement.EFFET_REGEN_ENDURANCE), " %", true],
		["Vitesse de déplacement", 100.0 + _bonus_passive(PieceEquipement.EFFET_VITESSE), " %", true],
		["Vitesse de marche", 100.0 + _bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_MARCHE), " %", true],
		["Vitesse de course", 100.0 + _bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_COURSE), " %", true],
		["Vitesse accroupi", 100.0 + _bonus_passive(PieceEquipement.EFFET_VITESSE) + _bonus_passive(PieceEquipement.EFFET_VITESSE_ACCROUPI), " %", true],
		["Coût du sprint en endurance", 100.0 * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_COUT_SPRINT) / 100.0), " %", false],
		["Distance du dash", 100.0 + _bonus_passive(PieceEquipement.EFFET_DASH), " %", true],
		["Hauteur des sauts", 100.0 + _bonus_passive(PieceEquipement.EFFET_SAUT), " %", true],
		["Bruit des chutes", 100.0 * maxf(0.1, 1.0 - _bonus_passive(PieceEquipement.EFFET_BRUIT_CHUTE) / 100.0), " %", false],
		["Bruit de la marche", 100.0 * _facteur_bruit_marche, " %", false],
		["Bruit de la course", 100.0 * _facteur_bruit_course, " %", false],
		["Vitesse de repérage par les ennemis", 100.0 * facteur_reperage_ennemis, " %", false],
	]
	if apercu:
		pieces_portees[emplacement] = ancienne
	return resultat


# Donne l'XP d'une action, d'après son réglage (par exemple &"xp_coffre").
func gagner_xp_action(reglage: StringName) -> void:
	gagner_xp(int(get(reglage)))


# XP nécessaire pour passer au niveau suivant.
func xp_pour_niveau_suivant() -> int:
	return roundi(xp_niveau_2 * pow(croissance_xp_par_niveau, niveau - 1))


# Donne de l'XP (multipliée par le réglage). Quand la jauge est pleine : un niveau de plus, donc 1 point de compétence.
func gagner_xp(quantite: int) -> void:
	# Les mêmes actions donnent aussi des points de maîtrise aux pièces portées.
	gagner_points(quantite)
	if niveau >= niveau_max or quantite <= 0:
		return
	xp += roundi(quantite * multiplicateur_xp)
	var monte := false
	var niveau_avant := niveau
	var vie_avant := vie_max_reelle
	var magie_avant := magie_max_reelle
	var endurance_avant := endurance_max_reelle
	while niveau < niveau_max and xp >= xp_pour_niveau_suivant():
		xp -= xp_pour_niveau_suivant()
		niveau += 1
		points_competence += 1
		monte = true
	if niveau >= niveau_max:
		xp = 0
	if monte:
		# Un niveau gagné remplit d'autant la vie, l'endurance et le mental (seulement le gain de maximum, pas un soin complet).
		points_de_vie = mini(points_de_vie + maxi(vie_max_reelle - vie_avant, 0), vie_max_reelle)
		magie = minf(magie + maxf(magie_max_reelle - magie_avant, 0.0), magie_max_reelle)
		endurance = minf(endurance + maxf(endurance_max_reelle - endurance_avant, 0.0), endurance_max_reelle)
		notifier("Niveau %d atteint : +%d point de compétence" % [niveau, niveau - niveau_avant], Color(0.55, 0.85, 1.0))
	_actualiser_barres()


# --- Maîtrise des pièces ---

func points_maitrise(piece: PieceEquipement) -> int:
	return int(maitrise.get(piece, 0))


# Nombre de niveaux de maîtrise débloqués (avec un point de compétence) pour une pièce.
func palier_atteint(piece: PieceEquipement) -> int:
	return int(debloque.get(piece, 0))


# Points de maîtrise qu'on peut atteindre pour l'instant : la jauge du niveau en cours (niveaux débloqués + 1).
func _plafond_points(piece: PieceEquipement) -> int:
	var total := 0
	for i in mini(palier_atteint(piece) + 1, piece.paliers.size()):
		total += piece.paliers[i].points_requis
	return total


# Vrai quand la jauge du niveau en cours est pleine : on peut dépenser un point de compétence pour la débloquer.
func jauge_pleine(piece: PieceEquipement) -> bool:
	if piece == null or piece.paliers.is_empty() or palier_atteint(piece) >= piece.paliers.size():
		return false
	return points_maitrise(piece) >= _plafond_points(piece)


# Dépense 1 point de compétence sur une jauge pleine : la passive devient permanente et le niveau de maîtrise suivant s'ouvre.
func debloquer_maitrise(piece: PieceEquipement) -> bool:
	if not jauge_pleine(piece):
		return false
	if points_competence <= 0:
		notifier("Il te faut 1 point de compétence", Color(1.0, 0.6, 0.5))
		return false
	points_competence -= 1
	debloque[piece] = palier_atteint(piece) + 1
	_actualiser_barres()
	var n := palier_atteint(piece)
	if n >= piece.paliers.size():
		notifier("Maîtrise complète : %s" % piece.nom, Color(1.0, 0.7, 0.95))
	else:
		notifier("Maîtrise débloquée : %s (niveau %d)" % [piece.nom, n], Color(1.0, 0.7, 0.95))
	return true


# La jauge du palier en cours : (points gagnés dans ce palier, points demandés). (0, 0) si tous les paliers sont atteints.
func jauge_maitrise(piece: PieceEquipement) -> Vector2i:
	var n := palier_atteint(piece)
	if n >= piece.paliers.size():
		return Vector2i(0, 0)
	var cumul := 0
	for i in n:
		cumul += piece.paliers[i].points_requis
	return Vector2i(mini(points_maitrise(piece) - cumul, piece.paliers[n].points_requis), piece.paliers[n].points_requis)


# Une passive est active dès que la pièce est portée, ou dès qu'un niveau de maîtrise est débloqué (permanente).
func passive_active(piece: PieceEquipement) -> bool:
	if piece == null:
		return false
	return pieces_portees.has(piece) or palier_atteint(piece) >= 1


# Donne des points de maîtrise à toutes les pièces portées. La jauge s'arrête quand elle est pleine : il faut alors dépenser un point de compétence pour la débloquer.
func gagner_points(quantite: int) -> void:
	if quantite <= 0:
		return
	var gain := roundi(quantite * multiplicateur_points)
	for piece in pieces_portees:
		if piece == null or piece.paliers.is_empty() or palier_atteint(piece) >= piece.paliers.size():
			continue
		var plafond := _plafond_points(piece)
		var avant := points_maitrise(piece)
		maitrise[piece] = mini(avant + gain, plafond)
		if avant < plafond and points_maitrise(piece) >= plafond:
			notifier("Maîtrise : %s, jauge pleine (journal : débloquer)" % piece.nom, Color(1.0, 0.7, 0.95))


# Somme (en pourcentage) des passives actives pour un effet donné : pièces portées,
# et pièces entièrement maîtrisées (même retirées).
func _bonus_passive(effet: int) -> float:
	var total := 0.0
	var vues: Array = []
	for piece in pieces_portees:
		if piece != null and not vues.has(piece):
			vues.append(piece)
	for cle in maitrise:
		if not vues.has(cle):
			vues.append(cle)
	for piece in vues:
		if piece.passive_effet == effet and passive_active(piece):
			# Chaque niveau de maîtrise débloqué renforce la passive : niveau 1 = valeur, niveau 2 = le double, etc.
			total += piece.passive_valeur * float(maxi(1, palier_atteint(piece)))
	return total


# Redessine les trois barres du HUD (longueur selon le maximum, remplissage selon la valeur actuelle).
func _actualiser_barres() -> void:
	if _hud == null:
		return
	_mettre_a_jour_vie()
	_hud.mettre_a_jour_endurance(endurance, endurance_max_reelle)
	_actualiser_barre_magie()


# Équipe une pièce du sac. L'ancienne pièce de cet emplacement retourne dans le sac.
func equiper_depuis_sac(piece: PieceEquipement) -> void:
	if piece == null or not pieces_sac.has(piece):
		return
	pieces_sac.erase(piece)
	var ancienne := pieces_portees[piece.emplacement]
	if ancienne != null:
		pieces_sac.append(ancienne)
	pieces_portees[piece.emplacement] = piece
	_recadrer_jauges()


# Retire la pièce d'un emplacement (elle retourne dans le sac). Les armes ne se retirent jamais : on les échange seulement.
func retirer_piece(emplacement: int) -> void:
	if emplacement == PieceEquipement.Emplacement.ARME_DOMINANTE or emplacement == PieceEquipement.Emplacement.ARME_GAUCHE:
		return
	var ancienne := pieces_portees[emplacement]
	if ancienne == null:
		return
	pieces_sac.append(ancienne)
	pieces_portees[emplacement] = null
	_recadrer_jauges()


# Une pièce ramassée dans le monde entre dans le sac (elle n'est pas équipée toute seule).
func ramasser_piece(piece: PieceEquipement) -> bool:
	if piece == null:
		return false
	# Une arme ramassée s'équipe toute seule si l'emplacement d'arme est vide (les autres pièces vont toujours dans le sac).
	if _est_emplacement_arme(piece.emplacement) and pieces_portees[piece.emplacement] == null:
		equiper_piece(piece)
		_recadrer_jauges()
		notifier("Obtenu : %s (équipée)" % piece.nom)
		return true
	pieces_sac.append(piece)
	notifier("Obtenu : %s (dans le sac)" % piece.nom)
	return true


func _est_emplacement_arme(emplacement: int) -> bool:
	return emplacement == PieceEquipement.Emplacement.ARME_DOMINANTE or emplacement == PieceEquipement.Emplacement.ARME_GAUCHE


# Au départ : si le joueur possède l'épée ou la griffe sans pièce dans l'emplacement, il porte la pièce de base.
func _equiper_armes_possedees() -> void:
	if possede_epee and pieces_portees[PieceEquipement.Emplacement.ARME_DOMINANTE] == null and piece_epee_defaut != null:
		equiper_piece(piece_epee_defaut)
	if possede_griffe and pieces_portees[PieceEquipement.Emplacement.ARME_GAUCHE] == null and piece_griffe_defaut != null:
		equiper_piece(piece_griffe_defaut)


# Livre la pièce d'arme liée à l'épée ou à la griffe ramassée : équipée si l'emplacement est vide, sinon dans le sac.
func _livrer_piece_arme(piece: PieceEquipement) -> void:
	if piece == null or pieces_sac.has(piece) or pieces_portees.has(piece):
		return
	if pieces_portees[piece.emplacement] == null:
		equiper_piece(piece)
		_recadrer_jauges()
	else:
		pieces_sac.append(piece)


# Si les maximums baissent, vie, endurance et magie ne dépassent pas le nouveau maximum. Ils ne montent pas tout seuls.
func _recadrer_jauges() -> void:
	points_de_vie = mini(points_de_vie, vie_max_reelle)
	endurance = minf(endurance, endurance_max_reelle)
	magie = minf(magie, magie_max_reelle)
	_actualiser_barres()


# Équipe une pièce dans son emplacement. Remplace la pièce déjà portée à cet emplacement.
func equiper_piece(piece: PieceEquipement) -> void:
	if piece == null:
		return
	pieces_portees[piece.emplacement] = piece


func _equiper_pieces_de_depart() -> void:
	for piece in pieces_de_depart:
		if piece != null and pieces_portees[piece.emplacement] == null:
			equiper_piece(piece)
