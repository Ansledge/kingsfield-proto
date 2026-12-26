@tool
extends CharacterBody3D

# Ennemi simple. Tant qu'il n'a pas repéré le joueur, il reste immobile et ne fait rien.
# Une fois le joueur repéré, il avance vers lui, s'arrête, lève le bras (on le voit venir),
# frappe, puis reprend son souffle. Pendant son coup il ne peut plus tourner :
# on peut l'esquiver en se décalant.

enum Etat { MARCHE, ELAN, IMPACT, RECUPERATION, MORT }

# Angles du bras (en degrés) : repos, bras levé, bras abattu.
const ANGLE_REPOS := -15.0
const ANGLE_ELAN := 70.0
const ANGLE_IMPACT := -55.0

@export_group("Vie")
## Points de vie de l'ennemi. Plus grand = il faut plus de coups pour le tuer.
@export_range(1, 500, 1) var points_de_vie_max := 40
## Coché = l'ennemi réapparaît à son point de départ après sa chute. Décoché = il reste au sol pour de bon.
@export var reapparait := true
## Secondes avant qu'il réapparaisse à son point de départ une fois tombé (si « Reapparait » est coché). 0 = il reste au sol.
@export_range(0.0, 30.0, 0.5) var delai_reapparition := 5.0

@export_group("Butin")
## Objet que porte l'ennemi. À sa mort, on peut fouiller son corps pour le prendre (une seule fois).
@export_enum("Rien", "Petite potion", "Grande potion", "Potion de magie", "Clé", "Équipement", "Paquet de carreaux", "Note", "Pièce", "Butin", "Argent") var butin := 0:
	set(valeur):
		butin = valeur
		notify_property_list_changed()
## Clé lâchée : son identifiant (la porte à clé de même identifiant s'ouvre avec).
@export var butin_identifiant_cle := "rouge"
## Équipement lâché : lequel.
@export_enum("Épée", "Griffe", "Arbalète", "Grappin", "Lunettes de vision", "Bottes de sept lieues", "Planeur", "Double saut", "Pickpocket") var butin_equipement := 0
## Paquet de carreaux lâché : nombre de places ajoutées au carquois.
@export_range(1, 10, 1) var butin_places_carquois := 1
## Note lâchée : son titre (affiché dans le journal).
@export var butin_note_titre := ""
## Note lâchée : son texte.
@export_multiline var butin_note_texte := ""
## Pièce d'équipement lâchée : laquelle. Elle entre dans le sac du joueur.
@export var butin_piece: PieceEquipement
## Butin lâché : nom de l'objet (par exemple « Montre de poche »).
@export var butin_nom := "Montre de poche"
## Butin lâché : catégorie (Bijoux, Objets personnels, Vaisselle et argenterie...). Sert à choisir le receleur.
@export var butin_categorie := "Objets personnels"
## Butin lâché : rareté. Un objet unique est montré en grand avant d'être pris.
@export_enum("Camelote", "Bon marché", "Précieux", "Inestimable", "Unique") var butin_rarete := 1
## Butin lâché : valeur en francs. 0 = la valeur de base de la rareté.
@export var butin_valeur := 0
## Argent lâché : la somme en francs.
@export_range(1, 10000, 1) var butin_argent := 20

@export_group("Déplacement")
## Vitesse de marche normale (m/s) : routine, patrouille. Sert aussi de vitesse de fin de ralentissement quand il arrive sur le joueur.
@export_range(0.2, 10.0, 0.1) var vitesse_marche := 1.6
## Plus haute marche qu'il peut monter en marchant (mètres). 0 = aucune. La carte de marche en autorise 0,5.
@export_range(0.0, 1.0, 0.05) var hauteur_marche := 0.5
## Vitesse à laquelle il s'élève pour monter une marche (m/s). Plus grand = montée plus sèche, plus petit = plus fluide mais plus lente.
@export_range(1.0, 10.0, 0.5) var vitesse_montee_marche := 4.0
## Force de la gravité qui le tire vers le sol. Plus grand = il retombe plus vite.
@export_range(0.0, 50.0, 0.5) var gravite := 20.0
## Vitesse à laquelle il se tourne (vers sa direction de marche ou vers le joueur). Plus petit = plus lourd et plus lent à pivoter.
@export_range(1.0, 20.0, 0.5) var vitesse_rotation := 5.0

@export_group("Ouïe")
## Un mur entre le bruit et lui réduit la distance à laquelle il l'entend à travers le mur. 0.5 = la moitié, 1 = les murs ne changent rien, 0 = un mur étouffe tout. Le son contourne aussi les obstacles : il entend si le chemin de marche jusqu'au bruit reste dans la portée.
@export_range(0.0, 1.0, 0.05) var facteur_bruit_mur := 0.5

@export_group("Vue")
## Distance de vue (mètres), devant lui. Il voit le joueur seulement s'il est dans cette portée, dans son angle de vue et sans mur entre eux. Plus grand = il voit de plus loin.
@export_range(1.0, 50.0, 0.5) var portee_vision := 12.0:
	set(valeur):
		portee_vision = valeur
		_mettre_a_jour_cone()
## Demi-angle de vue (degrés) de chaque côté de son regard. 70 = un champ de 140 degrés au total. Plus grand = il voit plus sur les côtés.
@export_range(10.0, 180.0, 1.0) var angle_vision := 70.0:
	set(valeur):
		angle_vision = valeur
		_mettre_a_jour_cone()
## Vue de côté, de près (mètres) : en plus de sa vue de loin, il voit aussi sur les côtés les choses proches. 0 = pas de vue de côté. Il voit le joueur s'il est dans cette distance ET dans l'angle de côté, sans mur entre eux.
@export_range(0.0, 20.0, 0.5) var portee_peripherique := 5.0:
	set(valeur):
		portee_peripherique = valeur
		_mettre_a_jour_cone()
## Demi-angle de la vue de côté (degrés), de chaque côté de son regard. 100 = il voit un peu derrière ses épaules, de près. Plus grand = il voit plus loin sur les côtés.
@export_range(10.0, 180.0, 1.0) var angle_peripherique := 100.0:
	set(valeur):
		angle_peripherique = valeur
		_mettre_a_jour_cone()
## Angle de vue vers le haut (degrés au-dessus de l'horizontale). Un joueur plus haut que cet angle n'est pas vu, même tout près (sauf si l'ennemi l'a déjà repéré). 40 = un joueur sur une corniche juste au-dessus est vu, un joueur au plafond ne l'est pas. 90 = pas de limite en hauteur.
@export_range(5.0, 90.0, 1.0) var angle_vision_haut := 40.0:
	set(valeur):
		angle_vision_haut = valeur
		_mettre_a_jour_cone()
## Angle de vue vers le bas (degrés sous l'horizontale). Un joueur plus bas que cet angle n'est pas vu (sauf si l'ennemi l'a déjà repéré). 90 = pas de limite.
@export_range(5.0, 90.0, 1.0) var angle_vision_bas := 60.0:
	set(valeur):
		angle_vision_bas = valeur
		_mettre_a_jour_cone()
## Dessine aussi les limites de sa vue en hauteur (angle haut et angle bas), en bleu. Pratique pour régler "Angle Vision Haut" et "Angle Vision Bas".
@export var afficher_cone_hauteur := true:
	set(valeur):
		afficher_cone_hauteur = valeur
		_mettre_a_jour_cone()
## Méfiant ou alerté, sa tête suit le joueur indépendamment de son corps, jusqu'à cet angle (degrés) de chaque côté. Au-delà, son corps pivote. 0 = la tête ne bouge pas (il regarde toujours là où va son corps).
@export_range(0.0, 120.0, 5.0) var limite_tete := 70.0
## Vitesse de rotation de la tête (degrés par seconde).
@export_range(30.0, 720.0, 10.0) var vitesse_tete := 240.0
## Méfiant, en recherche ou alerté, sa tête se lève ou se baisse aussi pour garder le joueur en face, jusqu'à cet angle (degrés) vers le haut et vers le bas. Les limites de vue en hauteur suivent la tête. 0 = la tête ne s'incline pas.
@export_range(0.0, 60.0, 5.0) var limite_tete_verticale := 25.0
## Vitesse à laquelle la tête se lève ou se baisse (degrés par seconde).
@export_range(30.0, 360.0, 10.0) var vitesse_tete_verticale := 120.0
## Avec les lunettes de vision du joueur, la zone de vue s'affiche raccourcie à cette longueur (mètres) et s'estompe en bout, pour ne pas remplir l'écran. L'angle et la direction restent fidèles. La touche L et l'éditeur montrent toujours la vraie portée.
@export_range(2.0, 30.0, 0.5) var portee_cone_lunettes := 6.0
## Multiplicateur de la portée de vue en pleine nuit (1 = la nuit ne change rien, 0.5 = moitié moins loin). La transition suit le coucher et le lever du soleil.
@export_range(0.1, 1.0, 0.05) var portee_nuit := 0.5
## Multiplicateur de l'angle de vue en pleine nuit (1 = pas de changement, 0.8 = champ réduit de 20 %).
@export_range(0.1, 1.0, 0.05) var angle_nuit := 0.8
## Dessine au sol la zone que l'ennemi voit (visible aussi dans l'éditeur, pratique pour placer les ennemis).
@export var afficher_cone_vision := true:
	set(valeur):
		afficher_cone_vision = valeur
		_mettre_a_jour_cone()
## Temps de base (secondes) pour qu'il repère le joueur : joueur debout, immobile, tout près. La jauge de méfiance passe de 0 à 100 % en ce temps. Plus petit = repérage plus rapide. Les autres réglages de repérage multiplient ce temps.
@export_range(0.05, 5.0, 0.05) var duree_reperage := 0.6
## Vitesse de repérage quand le joueur est tout au bout de la portée de vue (1 = pareil que de près, 0.25 = quatre fois plus lent). Entre les deux, ça change progressivement avec la distance.
@export_range(0.05, 1.0, 0.05) var reperage_lointain := 0.25
## Forme de l'effet de la distance sur le repérage. 1 = en ligne droite, 2 = courbe douce (très lent de loin, ça s'accélère surtout quand le joueur s'approche), 3 = courbe forte.
@export_range(1.0, 5.0, 0.1) var courbe_reperage := 2.0
## Vitesse de repérage quand le joueur est accroupi (1 = pareil que debout, 0.5 = deux fois plus lent).
@export_range(0.05, 1.0, 0.05) var facteur_reperage_accroupi := 0.5
## Plus le joueur va vite, plus il est repéré vite : x1 immobile, ce chiffre à la vitesse de course (et au-delà : glissade, grappin...). Entre les deux, progressif. 1 = la vitesse du joueur ne change rien.
@export_range(1.0, 4.0, 0.1) var reperage_course := 1.6
## Hauteur (mètres) au-dessus de sa tête jusqu'à laquelle un joueur surélevé se repère normalement. Au-delà, le repérage ralentit progressivement.
@export_range(0.0, 10.0, 0.1) var hauteur_sans_effet := 1.0
## Hauteur (mètres) au-dessus de lui à partir de laquelle il ne voit plus du tout le joueur. Entre "Hauteur Sans Effet" et ce chiffre, le repérage ralentit progressivement.
@export_range(0.5, 30.0, 0.5) var hauteur_invisible := 5.0

@export_group("Méfiance")
## Vitesse de marche (m/s) quand il va voir un bruit, ou la dernière position où il a vu le joueur pendant une recherche.
@export_range(0.2, 8.0, 0.1) var vitesse_enquete := 1.8
## Secondes passées à regarder autour de lui après être allé voir un bruit (ou après une vérification), avant de reprendre sa routine.
@export_range(0.0, 20.0, 0.5) var duree_regard_enquete := 4.0
## Niveau de la jauge de méfiance (0.25 = 25 %) à partir duquel il s'arrête et se tourne vers l'endroit où il a vu le joueur. Si le joueur reste visible la jauge continue de monter ; sinon elle redescend et, sous ce niveau, il reprend sa routine. 1 = pas de regard.
@export_range(0.05, 1.0, 0.05) var seuil_regard := 0.25
## Niveau de la jauge (0.5 = 50 %) à partir duquel il marche vers l'endroit où il a vu le joueur pour vérifier. Même si le joueur disparaît, il va jusque-là, regarde autour, puis reprend sa routine. 1 = pas de vérification.
@export_range(0.05, 1.0, 0.05) var seuil_verification := 0.5
## Durée (secondes) pendant laquelle le point d'exclamation rouge reste affiché au-dessus de sa tête après qu'il a repéré le joueur. Ensuite il disparaît (l'ennemi reste alerté). 0 = il reste affiché tout le long de l'alerte.
@export_range(0.0, 10.0, 0.5) var duree_affichage_alerte := 2.0
## Si coché, les icônes d'état (?, ?!, !) restent visibles à travers les murs pour montrer au joueur d'où vient la menace.
@export var icone_a_travers_murs := true
## Si coché, quand l'ennemi est hors de l'écran (sur les côtés ou derrière), son icône d'état est affichée au bord de l'écran, dans sa direction.
@export var icone_sur_les_bords := true
## Secondes pendant lesquelles l'icône d'état reste visible quand un mur te sépare de l'ennemi, puis elle disparaît. Elle revient dès que plus aucun mur ne vous sépare, ou quand l'état change (par exemple « ? » devient « ?! »). 0 = elle reste toujours visible.
@export_range(0.0, 10.0, 0.5) var duree_icone_derriere_mur := 3.0
## Si coché, quand il voit un autre ennemi alerté (dans sa zone de vue, sans mur), il se tourne dans la direction où cet ennemi regarde et va vers un point devant lui, à sa vitesse d'enquête. Il n'est pas alerté pour autant : il doit repérer le joueur lui-même. Décoché = il ignore les alertes des autres qu'il voit.
@export var suit_les_alertes := true
## Distance (mètres) devant l'ennemi alerté, dans la direction où il regarde, du point que le voisin va voir. Plus grand = il va plus loin devant l'alerté.
@export_range(2.0, 20.0, 0.5) var distance_suivi_alerte := 8.0
## Ralentissement quand il se méfie : sa vitesse passe progressivement de 100 % (jauge à 0) à ce chiffre (jauge à 100 %). 1 = il ne ralentit pas, 0.4 = il marche à 40 % tout en haut, 0 = il s'arrête. Évite l'arrêt net quand le joueur entre et sort de sa vue.
@export_range(0.0, 1.0, 0.05) var facteur_vitesse_mefiant := 0.4
## Vitesse à laquelle la jauge de méfiance redescend quand il ne voit plus le joueur (1 = 100 % par seconde, 0.3 = environ 3 s pour tout vider). Plus petit = il reste méfiant plus longtemps.
@export_range(0.0, 5.0, 0.1) var vitesse_oubli := 1.0
## Après sa réapparition, temps (secondes) pendant lequel il "reprend ses esprits" : il ne voit ni n'entend rien.
@export_range(0.0, 10.0, 0.1) var delai_calme_reapparition := 3.0

@export_group("Alerte")
## Distance (mètres) à laquelle les autres ennemis entendent son cri quand il repère le joueur (une seule fois). Ils viennent voir à l'endroit où il se trouve, mais doivent repérer le joueur eux-mêmes. Un mur divise la distance, un dormeur n'entend que de très près. 0 = pas de cri.
@export_range(0.0, 60.0, 1.0) var rayon_cri_alerte := 24.0
## Distance (mètres) à laquelle les autres ennemis entendent chacun de ses coups (corps à corps ou tir à l'arbalète). Même effet que le cri. 0 = coups silencieux.
@export_range(0.0, 60.0, 1.0) var rayon_bruit_combat := 12.0
## Vitesse de course (m/s) quand il est alerté et qu'il voit le joueur. À régler un peu en dessous de la course du joueur (5,5) pour qu'il puisse le distancer en courant mais pas en marchant.
@export_range(0.5, 15.0, 0.1) var vitesse_poursuite := 4.5
## Vitesse (m/s) quand il est alerté mais ne voit plus le joueur : il suit sa trace, puis va au dernier point vu.
@export_range(0.5, 15.0, 0.1) var vitesse_trace := 3.5
## Distance (mètres) du joueur à partir de laquelle il ralentit en douceur, de sa vitesse de poursuite vers sa vitesse de marche, jusqu'à portée de coup. Plus grand = il ralentit plus tôt.
@export_range(1.0, 20.0, 0.5) var distance_ralentissement := 6.0
## Alerté, temps (secondes) passé sur place au dernier point vu, sans voir le joueur, avant d'abandonner et de passer en recherche. Le décompte démarre à son arrivée sur le point. Plus grand = plus acharné. Un joueur à moins de 2,5 m reste "senti" même dans son dos.
@export_range(0.5, 10.0, 0.1) var delai_perte_joueur := 5.0
## Secondes de déplacements du joueur qu'il retient quand il est alerté (0 = pas de trace). S'il perd le joueur de vue, il suit ce chemin (il contourne donc un poteau derrière lui) avant d'aller au dernier point vu.
@export_range(0.0, 10.0, 0.5) var duree_trace := 4.0
## Anticipation : quand il perd le joueur de vue, il devine où il est allé. S'il l'a vu tirer son grappin, il vise la zone d'atterrissage estimée ; s'il l'a vu courir, il prolonge sa direction de course. Décoché = il va seulement au dernier point vu.
@export var anticipation := true
## Pour une direction de course : nombre de secondes de course qu'il prolonge (distance = vitesse du joueur x ce chiffre, 12 m maximum). Plus grand = il devine plus loin.
@export_range(0.5, 10.0, 0.5) var duree_anticipation := 3.0
## Imprécision de l'estimation (mètres) : le point deviné est décalé au hasard dans ce rayon. 0 = estimation exacte. Plus grand = il se trompe plus.
@export_range(0.0, 10.0, 0.5) var marge_anticipation := 3.0
## Sixième sens : distance (mètres) à laquelle il devine le joueur sans le voir. Alerté, il le garde en tête ; pendant sa recherche, il se dirige vers lui. 0 = désactivé.
@export_range(0.0, 10.0, 0.5) var rayon_sixieme_sens := 4.0
## Le rayon du sixième sens est multiplié par ce chiffre quand le joueur est accroupi (0.75 = 25 % de moins). 1 = l'accroupi ne change rien.
@export_range(0.1, 1.0, 0.05) var facteur_sixieme_sens_accroupi := 0.75

@export_group("Recherche")
## Durée de la recherche sur place (secondes) une fois arrivé au point supposé : la jauge de méfiance met ce temps à descendre jusqu'à 0, et la recherche finit à 0. Plus grand = il fouille plus longtemps.
@export_range(1.0, 30.0, 0.5) var duree_recherche := 8.0
## Pendant la recherche, rayon (mètres) de la zone où il se balade autour du point où il suppose que le joueur a disparu. Plus grand = il ratisse plus large.
@export_range(1.0, 30.0, 0.5) var rayon_balade_recherche := 10.0
## Niveau de la jauge de méfiance (0.6 = 60 %) quand il perd le joueur. Elle attend à ce niveau pendant le trajet, puis descend à 0 pendant "Duree Recherche". Plus haut = il est plus tendu : il repasse en alerte plus vite s'il revoit le joueur.
@export_range(0.1, 0.95, 0.05) var jauge_depart_recherche := 0.6
## Durée moyenne (secondes) de chaque pause, où il regarde autour, entre deux points de balade. Varie au hasard de 60 % à 140 %.
@export_range(0.5, 10.0, 0.5) var pause_balade := 2.0
## Angle (degrés) du regard qu'il jette sur le côté à chaque pause de la recherche. Un seul regard lent, d'un côté au hasard, qui revient doucement. Plus grand = il tourne plus la tête, 0 = il ne tourne pas la tête.
@export_range(0.0, 120.0, 5.0) var angle_regard_balade := 55.0
## Pendant la recherche, multiplicateur de sa vitesse de repérage du joueur (1 = comme d'habitude, 3 = trois fois plus vite).
@export_range(1.0, 10.0, 0.5) var facteur_reperage_recherche := 3.0

@export_group("Attaque")
## Il ne frappe que si le joueur est à moins de cet angle (degrés) devant lui. Plus petit = plus facile à esquiver en se décalant.
@export_range(5.0, 90.0, 1.0) var angle_attaque := 25.0
## Distance (mètres) à laquelle il s'arrête et lève le bras pour frapper. Plus grand = il attaque de plus loin.
@export_range(0.5, 4.0, 0.1) var distance_attaque := 1.6
## Coché = quand plusieurs ennemis te poursuivent, chacun vise une place différente autour de toi (écartée de celle des autres) au lieu de te suivre tous par le même chemin. Décoché = ils foncent tous droit sur toi.
@export var encerclement := true
## Quand plusieurs ennemis te poursuivent, chacun garde au moins cette distance (mètres) avec les autres pendant qu'il court vers toi, pour ne pas former un paquet. Dans un couloir étroit, il passe quand même. 0 = pas de distance de sécurité.
@export_range(0.0, 4.0, 0.1) var distance_securite := 1.8
## Affiche au-dessus de l'ennemi le détail de son attaque : phase, temps écoulé sur temps total, attente, et ce qui l'empêche de frapper (distance, angle, hauteur). Pour régler le rythme.
@export var afficher_timers := true
## Distance maximale (mètres) à laquelle son coup touche, au moment de l'impact. Si le joueur recule au-delà pendant l'élan, le coup rate.
@export_range(0.5, 4.0, 0.1) var portee_coup := 1.9
## Différence de hauteur maximale (mètres) pour toucher le joueur. Plus petit = le joueur se met à l'abri plus facilement en montant ou en descendant.
@export_range(0.5, 4.0, 0.1) var portee_verticale := 1.5
## Temps (secondes) où il lève le bras avant de frapper : c'est ce qui laisse au joueur le temps d'esquiver. Plus grand = coup plus lisible et plus facile à éviter.
@export_range(0.1, 3.0, 0.05) var duree_elan := 0.8
## Vitesse (m/s) à laquelle il continue d'avancer tout droit pendant qu'il lève le bras, au lieu de rester planté. 0 = il s'arrête pour frapper. Plus grand = il couvre plus de terrain pendant l'élan, donc plus dur à fuir.
@export_range(0.0, 6.0, 0.1) var vitesse_avance_elan := 1.2
## Temps (secondes) que dure le geste du coup, de bras levé à bras abattu. Très court = coup sec.
@export_range(0.02, 1.0, 0.01) var duree_impact := 0.12
## Distance (mètres) dont il se projette vers l'avant pendant le geste du coup (un petit bond sur le joueur). 0 = il frappe sur place. Plus grand = il couvre plus de terrain, donc plus dur à fuir en reculant.
@export_range(0.0, 3.0, 0.05) var projection_coup := 0.8
## Temps (secondes) de récupération après le coup, pendant lequel il est vulnérable et ne peut pas frapper. Plus grand = plus facile de le contre-attaquer.
@export_range(0.1, 4.0, 0.05) var duree_recuperation := 1.0
## Temps d'attente (secondes) APRÈS la récupération, avant qu'il puisse relever le bras pour un nouveau coup. Il n'est plus vulnérable : il se remet en garde, face au joueur, sans frapper. Plus grand = les coups sont plus espacés, donc plus faciles à anticiper. 0 = il enchaîne dès la fin de la récupération.
@export_range(0.0, 5.0, 0.05) var delai_entre_attaques := 1.0
## Dégâts d'un coup sur le joueur.
@export_range(1, 200, 1) var degats_coup := 15

@export_group("Tir à distance")
## Si coché, quand le joueur est hors d'atteinte à pied (en haut d'une tour, d'un rebord, sur une poutre), l'ennemi alerté se place au sol avec une vue dégagée et lui tire dessus à l'arbalète, au lieu de foncer dans le mur. Décoché = il fonce.
@export var tir_a_distance := true
## Temps (secondes) pendant lequel le joueur doit rester hors d'atteinte avant que l'ennemi sorte l'arbalète. Pendant ce temps il s'arrête et le regarde, comme s'il hésitait. Plus grand = il met plus de temps à réagir.
@export_range(0.0, 5.0, 0.1) var delai_inaccessible := 2.0
## Hauteur (mètres) au dessus du sol atteignable à partir de laquelle le joueur est jugé hors d'atteinte. Un saut normal fait environ 1,2 m. Plus petit = il tire plus facilement, plus grand = il tente d'abord la mêlée.
@export_range(1.0, 6.0, 0.1) var hauteur_inaccessible := 2.0
# Conduit : si le joueur est à plus de cette distance (à plat) du point de marche le plus proche, il est dans un passage trop étroit pour le garde.
@export_range(0.5, 3.0, 0.1) var ecart_conduit := 1.0
## Distance idéale (mètres) à laquelle il se place du joueur pour tirer. Plus grand = il tire de plus loin.
@export_range(3.0, 20.0, 0.5) var distance_tir := 9.0
## Distance minimale (mètres, à plat) entre lui et le joueur pour tirer. En dessous, il recule : trop près d'une tour ou d'un mur, le carreau finirait dans la paroi. Plus grand = il tire de plus loin.
@export_range(1.0, 15.0, 0.5) var distance_tir_min := 5.0
## Angle de tir maximal (degrés vers le haut). Plus le joueur est haut, plus l'ennemi doit reculer pour rester sous cet angle : à 55 degrés, un joueur à 10 m de haut le fait tirer d'au moins 7 m. Plus petit = il recule plus.
@export_range(20.0, 80.0, 1.0) var angle_tir_max := 55.0
## Temps (secondes) qu'il reste planté sur place, à te suivre du regard, quand il ne peut plus tirer d'où il est (tu as bougé), avant de se déplacer vers un nouveau point. Plus grand = il réagit plus lentement, moins collé à tes mouvements.
@export_range(0.0, 5.0, 0.1) var delai_reaction_tir := 1.0
## Vitesse à laquelle il se tourne vers toi en mode tir, en proportion de sa vitesse de rotation normale (1 = pareil). Plus petit = il te suit du regard avec retard.
@export_range(0.1, 1.0, 0.05) var facteur_rotation_tir := 0.4
## Vitesse de déplacement en mode tir, en proportion de sa vitesse de poursuite (1 = il court comme en mêlée). Plus petit = il se replace plus lentement.
@export_range(0.2, 1.0, 0.05) var facteur_vitesse_tir := 0.7
## Vitesse (mètres par seconde) à laquelle son point de visée rattrape le joueur. Il tire là où il t'a vu un instant avant : plus petit = il vise avec plus de retard, tu le fais rater plus facilement en bougeant.
@export_range(1.0, 30.0, 0.5) var vitesse_suivi_visee := 4.0
## Distance maximale (mètres) à laquelle il tire. Au delà, il se rapproche.
@export_range(3.0, 30.0, 0.5) var portee_tir := 14.0
## Temps (secondes) où il lève le bras et vise avant de tirer : c'est le temps laissé au joueur pour se mettre à couvert ou esquiver. Plus grand = tir plus lisible.
@export_range(0.1, 3.0, 0.05) var duree_visee := 0.9
## Temps (secondes) entre deux tirs. Plus grand = tirs plus rares.
@export_range(0.5, 10.0, 0.1) var delai_entre_tirs := 3.0
## Dégâts d'un tir sur le joueur.
@export_range(1, 100, 1) var degats_tir := 12
## Vitesse du carreau (mètres par seconde). Plus petit = plus lent, il tombe plus et se laisse mieux esquiver.
@export_range(5.0, 60.0, 1.0) var vitesse_tir := 28.0
## Imprécision du tir (degrés, au hasard autour de la cible). Il ne devine pas où le joueur va : un joueur qui bouge peut toujours le faire rater. 0 = tir parfaitement droit.
@export_range(0.0, 15.0, 0.5) var dispersion_tir := 3.0

@export_group("Couleurs")
## Couleur du corps au repos.
@export var couleur_repos := Color(0.35, 0.45, 0.35)
## Couleur du corps pendant l'élan (quand il lève le bras pour frapper).
@export var couleur_alerte := Color(0.9, 0.55, 0.1)
## Couleur du corps quand il est touché.
@export var couleur_touche := Color(0.9, 0.15, 0.1)

@export_group("Apparence")
enum Apparence { GARDE, CAPITAINE, GARDIEN_FINAL, CIVIL }
## Le type de garde : change son casque, sa cape et ses épaulettes. La couleur du corps reste réservée à son état (repos, élan, touché). Civil = un PNJ sans arme : il ne combat pas, se tourne vers le joueur s'il le repère de près (ou entend un bruit près de lui), continue sa vie s'il le repère de loin, et se tue à la griffe même s'il t'a repéré. Il a la même vue, la même ouïe, les mêmes routines et les mêmes points de vie qu'un garde.
@export var apparence := Apparence.GARDE:
	set(valeur):
		apparence = valeur
		_rhabiller()

@export_group("Civil")
## (Apparence Civil seulement) Distance (mètres) en dessous de laquelle il sursaute : s'il découvre le joueur (le voit ou l'entend) seulement quand celui-ci est déjà aussi près, il s'arrête et le regarde. S'il le repère de plus loin, il ne réagit pas et continue sa vie.
@export_range(1.0, 30.0, 0.5) var distance_surprise := 7.0
## (Apparence Civil seulement) Temps (secondes) pendant lequel il s'arrête et regarde le joueur après avoir sursauté. Ensuite il reprend sa vie et ne sursaute plus pendant 5 secondes.
@export_range(0.5, 10.0, 0.5) var duree_surprise := 3.0
## (Apparence Civil seulement) Son nom, affiché sur le bandeau de dialogue.
@export var nom_pnj := "Passant"
## (Apparence Civil seulement) Distance en mètres à laquelle il tourne la tête vers le joueur qu'il a repéré. Plus loin, il ne le regarde pas.
@export_range(1.0, 30.0, 0.5) var distance_regard := 8.0
## (Apparence Civil seulement) Vitesse à laquelle il fuit quand le joueur l'a frappé.
@export_range(0.5, 15.0, 0.1) var vitesse_fuite := 4.0
## (Apparence Civil seulement) Distance maximale à laquelle il repère un garde pour courir vers lui quand il fuit.
@export_range(2.0, 60.0, 1.0) var distance_fuite_garde := 20.0
## (Apparence Civil seulement) Coché : s'il surprend le joueur chez lui, il lui dit de partir. Si le joueur reste, revient, ou vole sous ses yeux, il crie et court chercher un garde. Décoché : il sursaute seulement.
@export var donne_l_alerte := false
## (Apparence Civil seulement) Temps (secondes) que le joueur peut rester sous ses yeux, après qu'il lui a dit de partir, avant qu'il crie.
@export_range(1.0, 30.0, 0.5) var delai_depart := 8.0
## (Apparence Civil seulement) Distance (mètres) à laquelle son cri s'entend. Les gardes qui l'entendent viennent voir.
@export_range(0.0, 60.0, 1.0) var rayon_cri_civil := 18.0
## (Apparence Civil seulement) Jusqu'où (mètres) il va chercher un garde quand il donne l'alerte.
@export_range(5.0, 150.0, 5.0) var distance_course_garde := 70.0
## (Apparence Civil seulement) Son logis : le centre au sol, la taille et l'angle. Il ne donne l'alerte que si le joueur est dedans. Taille à 0 = il la donne partout, s'il est tout près.
@export var logis_centre := Vector3.ZERO
@export var logis_taille := Vector2.ZERO
@export var logis_angle := 0.0
## (Apparence Civil seulement) Quand il fuit : si le joueur s'approche à moins de cette distance, ou se retrouve devant lui, il choisit un nouveau point de fuite.
@export_range(2.0, 20.0, 0.5) var distance_relance_fuite := 6.0
## (Apparence Civil seulement) Ce qu'il dit quand on lui parle (touche d'interaction, de près) : une réplique par ligne, qui défile avec A. Vide = on ne peut pas lui parler. Il ne parle plus à un joueur qui l'a frappé.
@export_multiline var repliques := ""
## (Apparence Civil seulement) Fichier de conversation à thèmes (par exemple res://dialogues/aldric.txt). S'il est rempli, il remplace les répliques ci-dessus. Le format est décrit dans le document de projet « dialogues-spec ».
@export_file("*.txt") var fichier_dialogue := ""

@onready var forme: CollisionShape3D = $Forme

var points_de_vie := 0

var _etat := Etat.MARCHE
var _temps_etat := 0.0
var _position_depart := Vector3.ZERO
var _orientation_depart := Basis.IDENTITY
var _materiau := StandardMaterial3D.new()
var _pivot_bras := Node3D.new()
var _etiquette := Label3D.new()
var _etiquette_timer := Label3D.new()
var _signal := Label3D.new()
var _bord_couche := CanvasLayer.new()
var _bord_label := Label.new()
var _texte_icone_precedent := ""
var _derriere_mur_depuis_ms := -1
var _bord_fleche_fond := Polygon2D.new()
var _bord_fleche := Polygon2D.new()
var _temps_signal_alerte := 0.0
var _delai_suivi_alerte := 0.0
var _suit_alerte := false
var _cone: MeshInstance3D
var _cone_debug := false
var _cone2: MeshInstance3D
var _cone3: MeshInstance3D
var _tete: Node3D  # la tête (bloc clair + visière), qui peut se tourner seule
var _tete_yaw := 0.0  # rotation de la tête par rapport au corps (radians)
var _tete_pitch := 0.0  # inclinaison de la tête, positive = elle regarde vers le haut (radians)
var _regard_poste := 0.0  # angle que la tête doit prendre à son poste (radians)
var _regard_poste_actif := false
var _surprise_restante := 0.0  # civil : temps restant à regarder le joueur après un sursaut
var _civil_a_vu := false  # civil : il a déjà repéré le joueur (il ne sursautera plus tant qu'il ne l'a pas oublié)
var _en_dialogue := false  # civil : il est en train de parler au joueur
var _maltraite := false  # civil : le joueur l'a frappé, il ne lui parle plus
var _fuite := false  # civil : il fuit le joueur
var _fuite_but := Vector3.ZERO
var _fuite_garde_attente := 0.0
var _fuite_coince := 0.0  # civil : temps restant à filer derrière le joueur (il était coincé)
var _fuite_pos_attente := 0.0
var _fuite_but_ok := false  # civil : il a un but de fuite qu'il garde tant qu'il est bon
var _fuite_recalcul := 0.0
var _fuite_loin := 0.0
var _garde_vise: Node3D
var _a_prevenu := false  # civil : il a déjà donné l'alerte à un garde
var _surprise_verrouillee := false  # civil : déjà surpris, plus de sursaut tant que le joueur n'a pas disparu un moment
var _oubli_surprise := 0.0
var _civil_prevenu := 0.0  # civil : temps restant pendant lequel il sait que quelqu'un approche (bruit ou vue de loin)
const DUREE_PREVENU := 10.0
const DISTANCE_FIN_FUITE := 25.0  # civil : au delà, il se calme au bout de DUREE_FIN_FUITE
const DUREE_FIN_FUITE := 6.0
var _temps_sous_yeux := 0.0  # habitant : temps total passé par le joueur sous ses yeux, chez lui, depuis l'avertissement
var _revu := 0.0  # habitant : la même chose, depuis qu'il l'a aperçu cette fois
var _averti := -1.0  # habitant : temps écoulé depuis qu'il a dit au joueur de partir (-1 = pas encore)
var _sorti := false  # habitant : le joueur averti est sorti de chez lui
var _menace := false  # habitant : il a prévenu qu'il allait appeler la garde
const DUREE_POUR_SORTIR := 20.0  # après l'avertissement : passé ce temps, revoir le joueur chez lui le fait crier
const DUREE_RANCUNE := 90.0  # il oublie l'avertissement au bout de ce temps
const PHRASES_PARTIR: Array[String] = ["Qui êtes-vous ? Sortez de chez moi !", "Dehors ! Tout de suite !", "Vous n'avez rien à faire ici. Partez !", "Sortez d'ici !"]
const PHRASES_MENACE: Array[String] = ["Partez, ou j'appelle la garde !", "Dernière fois : dehors, ou je crie !"]
const PHRASES_ENCORE: Array[String] = ["Encore vous !", "Je vous avais dit de partir !"]
const PHRASES_VOLEUR: Array[String] = ["Au voleur ! À la garde !", "Il me vole ! À la garde !"]
var _cri_ms := -100000  # civil : moment de son dernier cri
var _voleur_vu := Vector3.ZERO  # civil : où il a vu le joueur pour la dernière fois
var _course_temps := 0.0  # civil : depuis combien de temps il cherche un garde
var _apres_alerte := 0.0  # civil : temps restant à attendre près du garde prévenu, avant de rentrer
var _appele := false  # garde : un habitant est venu le chercher, il y va en courant
const VITESSE_APPELE := 3.4
const DUREE_APPELE := 60.0
const DISTANCE_PREVENIR := 2.5  # civil : à cette distance d'un garde, il lui donne l'alerte
const DUREE_OUBLI_SURPRISE := 6.0  # civil : temps sans voir le joueur avant de pouvoir être surpris à nouveau
var _silhouette: MeshInstance3D
var _vision_active := false  # mode vision du joueur : on le voit à travers les murs, avec sa zone de vue
var _repere := false
var _suspicion := 0.0
var _ralentissement := 1.0
var _point_regard := Vector3.ZERO
var _verifie := false
var _trace: Array[Vector3] = []
var _trace_suivie: Array[Vector3] = []
var _suit_trace := false
var _temps_trace := 0.0
var _temps_fin_trace := 0.0
var _prochain_sens_ms := 0
var _chemin: PackedVector3Array = PackedVector3Array()
var _chemin_index := 0
var _chemin_cible := Vector3.ZERO
var _chemin_ms := 0
var _chemin_fini := false
var _alerte_sans_voir := false
var _arrive_au_point := false
var _arrivee_signalee := false
var _butin_lache := false
var _xp_donnee := false
var _depouille: Area3D
var _poche_visuel: CSGBox3D
var _attente_attaque := 0.0
var _estimation := Vector3.ZERO
var _estimation_grappin := false
var _estimation_ms := -100000
var _voyait_joueur := false
var _vitesse_vue := Vector3.ZERO
var _destination_grappin := Vector3.ZERO
var _destination_grappin_ms := -100000
var _montee := 0.0
var _depart_sans_voir_ms := 0
var _temps_journal_alerte := 0.0
var _alerte_pct_prec := 100.0
var _temps_journal_jauge := 0.0
var _depart_jauge_ms := 0
var _calme_jusqua_ms := 0
var _tween: Tween
var _inaccessible := false  # le joueur est hors d'atteinte à pied : il tire au lieu de frapper
var _inacc_brut := false
var _inacc_conduit := false
var _test_conduit_ms := -100000
var _point_en_conduit := false
var _inacc_depuis := 0.0
var _test_inacc_ms := -100000
var _vise := false
var _cible_tir := Vector3.ZERO
var _cible_tir_ok := false
var _hors_position := 0.0
var _arbalete: Node3D
var _carreau: Node3D
var _epee_visuel: Node3D
var _angle_tir := -15.0
var _temps_visee := 0.0
var _recharge_tir := 0.0
var _point_tir := Vector3.ZERO
var _point_tir_ok := false
var _point_tir_ms := -100000
var _point_tir_joueur := Vector3.ZERO
var _joueur: Node3D
var _debut_combat_ms := -1
var _coups_recus := 0
var _horloge: Node
var _sous_sol: Node
var _enquete := 0  # 0 = rien, 1 = il va voir, 2 = il regarde autour
var _dort := false
var _lum_cone := 1.0
var _duree_coucher := 0.8
var _ecoute_sommeil := 0.4
var _pose := 0.0  # 0 = debout, 1 = couché
var _recherche := false  # vrai quand l'enquête est une recherche après avoir perdu le joueur
var _dernier_point_vu := Vector3.ZERO
var _temps_sans_voir := 0.0
var _enquete_cible := Vector3.ZERO
var _temps_enquete := 0.0
var _yaw_enquete := 0.0
var _centre_recherche := Vector3.ZERO
var _balade_cible := Vector3.ZERO
var _balade_phase := 0  # 0 = il marche vers un point, 1 = il regarde autour
var _balade_pause := 2.0
var _balade_cote := 1.0  # côté vers lequel il jette un regard pendant une pause (-1 ou 1)
var _depart_balade_ms := 0
var _temps_journal_recherche := 0.0
var _points_routine: Array[PointRoutine] = []
var _courant: PointRoutine
var _temps_liberation := 0.0


func _ready() -> void:
	_construire_corps()
	_creer_cone()
	# Dans l'éditeur, on montre juste le corps, son sens (la visière est devant) et sa zone de vue.
	if Engine.is_editor_hint():
		return
	add_to_group(&"ennemi")
	_position_depart = global_position
	# On garde l'orientation donnée dans l'éditeur, pour la retrouver à chaque réapparition.
	_orientation_depart = global_transform.basis
	_lire_points()
	_reinitialiser()


func _construire_corps() -> void:
	var corps := CSGBox3D.new()
	# Le corps s'arrête sous la tête (la tête occupe le haut : de 0.55 à 0.9), la taille totale reste 1,8 m.
	corps.size = Vector3(0.8, 1.45, 0.8)
	corps.position = Vector3(0.0, -0.175, 0.0)
	corps.material = _materiau
	add_child(corps)
	# Outil de blocking : ce bloc permet de cliquer sur l'ennemi dans la vue 3D de l'éditeur.
	corps.set_meta("selectionnable", true)

	var materiau_bras := StandardMaterial3D.new()
	materiau_bras.albedo_color = Color(0.2, 0.2, 0.2)
	_pivot_bras.position = Vector3(0.5, 0.4, -0.3)
	add_child(_pivot_bras)
	# Pas de bras visible : l'épée flotte à sa main, le pivot sert seulement à la faire bouger.

	# Épée au bout du bras (même visuel que l'équipement du joueur) : visible quand il frappe, rangée quand il tire.
	_epee_visuel = Node3D.new()
	_pivot_bras.add_child(_epee_visuel)
	var acier_epee := StandardMaterial3D.new()
	acier_epee.albedo_color = Color(0.75, 0.78, 0.82)
	var sombre_epee := StandardMaterial3D.new()
	sombre_epee.albedo_color = Color(0.25, 0.25, 0.28)
	var bois_epee := StandardMaterial3D.new()
	bois_epee.albedo_color = Color(0.45, 0.3, 0.15)
	var poignee_epee := CSGBox3D.new()
	poignee_epee.size = Vector3(0.06, 0.06, 0.2)
	poignee_epee.position = Vector3(0.0, 0.0, -0.1)
	poignee_epee.material = bois_epee
	_epee_visuel.add_child(poignee_epee)
	var garde_epee := CSGBox3D.new()
	garde_epee.size = Vector3(0.05, 0.24, 0.05)
	garde_epee.position = Vector3(0.0, 0.0, -0.22)
	garde_epee.material = sombre_epee
	_epee_visuel.add_child(garde_epee)
	var lame_epee := CSGBox3D.new()
	lame_epee.size = Vector3(0.03, 0.1, 0.8)
	lame_epee.position = Vector3(0.0, 0.0, -0.64)
	lame_epee.material = acier_epee
	_epee_visuel.add_child(lame_epee)

	# Arbalète tenue au bout du bras : visible seulement quand il tire à distance.
	_arbalete = Node3D.new()
	_arbalete.visible = false
	_pivot_bras.add_child(_arbalete)
	var bois := StandardMaterial3D.new()
	bois.albedo_color = Color(0.45, 0.3, 0.15)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.12, 0.12, 0.14)
	var cordage := StandardMaterial3D.new()
	cordage.albedo_color = Color(0.85, 0.85, 0.8)
	var crosse := CSGBox3D.new()
	crosse.size = Vector3(0.1, 0.1, 0.7)
	crosse.position = Vector3(0.0, 0.1, -0.85)
	crosse.material = bois
	_arbalete.add_child(crosse)
	var arc := CSGBox3D.new()
	arc.size = Vector3(0.8, 0.06, 0.06)
	arc.position = Vector3(0.0, 0.1, -1.1)
	arc.material = metal
	_arbalete.add_child(arc)
	var corde := CSGBox3D.new()
	corde.size = Vector3(0.78, 0.02, 0.02)
	corde.position = Vector3(0.0, 0.1, -0.98)
	corde.material = cordage
	_arbalete.add_child(corde)
	_carreau = Node3D.new()
	_arbalete.add_child(_carreau)
	var tige := CSGBox3D.new()
	tige.size = Vector3(0.03, 0.03, 0.55)
	tige.position = Vector3(0.0, 0.17, -0.9)
	tige.material = bois
	_carreau.add_child(tige)
	var pointe := CSGBox3D.new()
	pointe.size = Vector3(0.05, 0.05, 0.09)
	pointe.position = Vector3(0.0, 0.17, -1.2)
	pointe.material = metal
	_carreau.add_child(pointe)

	_etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette.pixel_size = 0.006
	_etiquette.position = Vector3(0.0, 1.3, 0.0)
	add_child(_etiquette)
	_etiquette_timer.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette_timer.pixel_size = 0.005
	_etiquette_timer.position = Vector3(0.0, 2.2, 0.0)
	_etiquette_timer.no_depth_test = true
	_etiquette_timer.modulate = Color(0.4, 1.0, 0.6)
	_etiquette_timer.visible = false
	add_child(_etiquette_timer)

	# Signe au-dessus de la tête : "?" quand il se méfie, "!" quand il a repéré le joueur.
	_signal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_signal.pixel_size = 0.012
	_signal.position = Vector3(0.0, 1.75, 0.0)
	_signal.outline_size = 12
	_signal.no_depth_test = false
	add_child(_signal)

	# Même icône, affichée au bord de l'écran quand l'ennemi est hors champ.
	_bord_couche.layer = 5
	add_child(_bord_couche)
	_bord_label.size = Vector2(80.0, 60.0)
	_bord_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bord_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bord_label.add_theme_font_size_override("font_size", 44)
	_bord_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_bord_label.add_theme_constant_override("outline_size", 10)
	_bord_label.visible = false
	_bord_couche.add_child(_bord_label)
	_bord_fleche_fond.polygon = PackedVector2Array([Vector2(11, 0), Vector2(-5, -7), Vector2(-5, 7)])
	_bord_fleche_fond.color = Color.BLACK
	_bord_fleche_fond.visible = false
	_bord_couche.add_child(_bord_fleche_fond)
	_bord_fleche.polygon = PackedVector2Array([Vector2(8, 0), Vector2(-3, -4.5), Vector2(-3, 4.5)])
	_bord_fleche.visible = false
	_bord_couche.add_child(_bord_fleche)

	# La tête (point faible des tirs) : un bloc clair en haut du corps.
	var materiau_tete := StandardMaterial3D.new()
	materiau_tete.albedo_color = Color(0.85, 0.7, 0.55)
	_tete = Node3D.new()
	_tete.position = Vector3(0.0, 0.725, 0.0)
	add_child(_tete)
	var tete := CSGBox3D.new()
	tete.size = Vector3(0.84, 0.35, 0.84)
	tete.material = materiau_tete
	_tete.add_child(tete)

	# Visière sombre sur la face avant : c'est le sens dans lequel il regarde.
	var materiau_visiere := StandardMaterial3D.new()
	materiau_visiere.albedo_color = Color(0.05, 0.05, 0.08)
	var visiere := CSGBox3D.new()
	visiere.size = Vector3(0.6, 0.18, 0.06)
	visiere.position = Vector3(0.0, -0.005, -0.4)
	visiere.material = materiau_visiere
	_tete.add_child(visiere)

	_habiller_garde()
	_creer_poche()
	_materiau.albedo_color = couleur_repos


# Petite poche sur le flanc : visible tant qu'il porte un butin qu'on ne lui a pas pris (même s'il est en alerte).
func _creer_poche() -> void:
	_poche_visuel = CSGBox3D.new()
	_poche_visuel.size = Vector3(0.16, 0.26, 0.22)
	_poche_visuel.position = Vector3(0.46, -0.25, 0.05)
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(0.62, 0.42, 0.18)
	_poche_visuel.material = materiau
	_poche_visuel.visible = false
	add_child(_poche_visuel)


func _mettre_a_jour_poche() -> void:
	if _poche_visuel == null:
		return
	_poche_visuel.visible = is_instance_valid(_depouille) and not _depouille.is_queued_for_deletion()


# Vol à la tire : possible seulement s'il marche tranquille, sans méfiance ni alerte.
func peut_etre_vole() -> bool:
	return _etat == Etat.MARCHE and not _repere and _suspicion <= 0.0 and not _recherche and _surprise_restante <= 0.0 \
			and not _en_dialogue and not _fuite


func est_vivant() -> bool:
	return _etat != Etat.MORT


# --- Dialogue (civil) ---

# On peut lui parler s'il a quelque chose à dire et que le joueur ne l'a pas frappé.
func peut_parler() -> bool:
	# Un habitant qui vient de dire au joueur de partir ne bavarde plus.
	if _averti >= 0.0:
		return false
	return _est_civil() and (repliques.strip_edges() != "" or fichier_dialogue != "") and _etat == Etat.MARCHE and not _maltraite \
			and not _en_dialogue and not _repere and not _fuite


func parler(joueur: Node) -> void:
	if not peut_parler() or not joueur.has_method(&"ouvrir_dialogue"):
		return
	# Une conversation à thèmes (fichier) remplace les simples répliques.
	if fichier_dialogue != "" and joueur.has_method(&"ouvrir_conversation"):
		var donnees: Dictionary = load("res://scripts/conversation.gd").charger(fichier_dialogue)
		if not donnees.is_empty():
			_en_dialogue = true
			_surprise_restante = 0.0
			_suspicion = 0.0
			joueur.call(&"ouvrir_conversation", self, nom_pnj, donnees)
			return
	var liste: Array[String] = []
	for ligne in repliques.replace("\r", "").split("\n"):
		if ligne.strip_edges() != "":
			liste.append(ligne.strip_edges())
	if liste.is_empty():
		return
	_en_dialogue = true
	_surprise_restante = 0.0
	_suspicion = 0.0
	joueur.call(&"ouvrir_dialogue", self, nom_pnj, liste)


func fin_dialogue() -> void:
	_en_dialogue = false
	# Un court moment de calme : il ne sursaute pas au moment où le joueur reprend la main.
	_calme_jusqua_ms = Time.get_ticks_msec() + 3000


# Le viseur du joueur s'allume sur lui quand on peut lui parler.
func texte_interaction() -> String:
	return "Parler" if peut_parler() else ""


func interagir(joueur: Node) -> void:
	parler(joueur)


# Le butin a été pris dans sa poche : il n'y aura plus rien à fouiller sur son corps.
func butin_pris() -> void:
	_butin_lache = true


# Casque, épaulettes, ceinture, bottes et cape : de simples blocs, sans collision. Ils donnent une silhouette
# et un rôle lisibles sans toucher à la couleur du corps (réservée à l'état de l'ennemi).
func _est_civil() -> bool:
	return apparence == Apparence.CIVIL


func _habiller_civil() -> void:
	# Un civil : une ceinture de corde et un bonnet, ni casque, ni épaulettes, ni cape.
	# Il n'a pas d'épée.
	_epee_visuel.visible = false
	_ajouter_bloc(self, Vector3(0.84, 0.1, 0.84), Vector3(0.0, -0.1, 0.0), Color(0.45, 0.35, 0.22))
	_ajouter_bloc(_tete, Vector3(0.86, 0.16, 0.86), Vector3(0.0, 0.2, 0.0), Color(0.5, 0.2, 0.2))


func _habiller_garde() -> void:
	if _est_civil():
		_habiller_civil()
		return
	var cuir := Color(0.2, 0.14, 0.1)
	var casque := Color(0.5, 0.52, 0.56)
	var epaulettes := Color(0.45, 0.47, 0.52)
	var cape := Color(0.3, 0.33, 0.45)
	var accent := Color(0.7, 0.7, 0.75)
	match apparence:
		Apparence.CAPITAINE:
			casque = Color(0.6, 0.5, 0.2)
			epaulettes = Color(0.85, 0.7, 0.25)
			cape = Color(0.6, 0.1, 0.12)
			accent = Color(0.75, 0.1, 0.1)
		Apparence.GARDIEN_FINAL:
			casque = Color(0.1, 0.1, 0.14)
			epaulettes = Color(0.12, 0.12, 0.16)
			cape = Color(0.25, 0.1, 0.4)
			accent = Color(0.55, 0.3, 0.9)
	# Bottes et ceinture.
	_ajouter_bloc(self, Vector3(0.86, 0.28, 0.86), Vector3(0.0, -0.76, 0.0), cuir)
	_ajouter_bloc(self, Vector3(0.84, 0.1, 0.84), Vector3(0.0, -0.1, 0.0), cuir)
	_ajouter_bloc(self, Vector3(0.12, 0.12, 0.04), Vector3(0.0, -0.1, -0.43), accent)
	# Épaulettes et cape (la cape se voit surtout de dos).
	for cote in [-1.0, 1.0]:
		_ajouter_bloc(self, Vector3(0.3, 0.18, 0.5), Vector3(cote * 0.5, 0.45, 0.0), epaulettes)
	_ajouter_bloc(self, Vector3(0.7, 1.1, 0.06), Vector3(0.0, -0.1, 0.43), cape)
	# Casque, porté par la tête (il tourne avec elle).
	_ajouter_bloc(_tete, Vector3(0.92, 0.14, 0.92), Vector3(0.0, 0.19, 0.0), casque)
	match apparence:
		Apparence.CAPITAINE:
			_ajouter_bloc(_tete, Vector3(0.1, 0.22, 0.6), Vector3(0.0, 0.36, 0.0), accent)
		Apparence.GARDIEN_FINAL:
			for cote in [-1.0, 1.0]:
				_ajouter_bloc(_tete, Vector3(0.1, 0.32, 0.1), Vector3(cote * 0.36, 0.4, 0.0), accent)
		_:
			_ajouter_bloc(_tete, Vector3(0.1, 0.1, 0.5), Vector3(0.0, 0.3, 0.0), accent)


# Dans l'éditeur seulement : la tenue suit tout de suite le type choisi (outil de placement, Inspecteur).
var _tenue: Array[Node] = []


func _rhabiller() -> void:
	if not Engine.is_editor_hint() or _tete == null or _epee_visuel == null:
		return
	for bloc in _tenue:
		if is_instance_valid(bloc):
			bloc.queue_free()
	_tenue.clear()
	_epee_visuel.visible = true
	_habiller_garde()


# Outil de blocking : hauteur de l'origine au-dessus du sol (le centre du corps, pieds à 0,9 m dessous).
func _decalage_sol() -> float:
	return 0.92


func _ajouter_bloc(parent: Node3D, taille: Vector3, position_: Vector3, couleur: Color) -> void:
	var bloc := CSGBox3D.new()
	bloc.size = taille
	bloc.position = position_
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = couleur
	bloc.material = materiau
	parent.add_child(bloc)
	_tenue.append(bloc)


func _creer_cone() -> void:
	_cone = MeshInstance3D.new()
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(1.0, 0.85, 0.2, 0.22)
	materiau.vertex_color_use_as_albedo = true
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone.material_override = materiau
	add_child(_cone)
	# Deuxième zone : la vue de côté, de près (plus orangée).
	_cone2 = MeshInstance3D.new()
	var materiau2 := StandardMaterial3D.new()
	materiau2.albedo_color = Color(1.0, 0.5, 0.15, 0.25)
	materiau2.vertex_color_use_as_albedo = true
	materiau2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau2.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone2.material_override = materiau2
	add_child(_cone2)
	# Troisième zone : les limites de vue en hauteur (angle haut et angle bas), en bleu.
	_cone3 = MeshInstance3D.new()
	var materiau3 := StandardMaterial3D.new()
	materiau3.albedo_color = Color(0.3, 0.6, 1.0, 0.14)
	materiau3.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau3.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone3.material_override = materiau3
	# Placée à hauteur des yeux : elle s'incline avec la tête autour des yeux.
	_cone3.position = Vector3(0.0, 0.6, 0.0)
	add_child(_cone3)
	_mettre_a_jour_cone()


# Un éventail posé au sol, devant lui : sa zone de vue (angle et portée).
# --- Vue : elle baisse la nuit ---

func _luminosite() -> float:
	if Engine.is_editor_hint() or not is_inside_tree():
		return 1.0
	if _horloge == null or not is_instance_valid(_horloge):
		_horloge = get_tree().get_first_node_in_group(&"horloge")
	if _horloge == null:
		return _dans_le_noir(1.0)
	return _dans_le_noir(_horloge.call(&"luminosite"))


# Sous la ville, l'heure ne compte plus : c'est la lampe la plus proche du joueur qui décide.
func _dans_le_noir(jour: float) -> float:
	if _sous_sol == null or not is_instance_valid(_sous_sol):
		_sous_sol = get_tree().get_first_node_in_group(&"sous_sol")
	if _sous_sol == null:
		return jour
	var clarte: float = _sous_sol.call(&"luminosite_du_joueur")
	return jour if clarte < 0.0 else clarte


func _portee_actuelle() -> float:
	return portee_vision * lerpf(portee_nuit, 1.0, _luminosite())


func _angle_actuel() -> float:
	return angle_vision * lerpf(angle_nuit, 1.0, _luminosite())


func _portee_peripherique_actuelle() -> float:
	return portee_peripherique * lerpf(portee_nuit, 1.0, _luminosite())


func _angle_peripherique_actuel() -> float:
	return angle_peripherique * lerpf(angle_nuit, 1.0, _luminosite())


# Un éventail posé au sol devant lui (demi-angle en degrés, portée en mètres).
func _eventail(angle_degres: float, portee: float, estompe := false) -> ArrayMesh:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hauteur := -0.85
	var demi_angle := deg_to_rad(angle_degres)
	var segments := 16
	for i in segments:
		var a1 := lerpf(-demi_angle, demi_angle, float(i) / segments)
		var a2 := lerpf(-demi_angle, demi_angle, float(i + 1) / segments)
		# Estompé : la zone est pleine près de lui et disparaît à son extrémité.
		var bout := Color(1.0, 1.0, 1.0, 0.0 if estompe else 1.0)
		outil.set_color(Color.WHITE)
		outil.add_vertex(Vector3(0.0, hauteur, 0.0))
		outil.set_color(bout)
		outil.add_vertex(Vector3(sin(a1), 0.0, -cos(a1)) * portee + Vector3(0.0, hauteur, 0.0))
		outil.set_color(bout)
		outil.add_vertex(Vector3(sin(a2), 0.0, -cos(a2)) * portee + Vector3(0.0, hauteur, 0.0))
	return outil.commit()


# Les deux limites de vue en hauteur : une nappe vers le haut et une vers le bas, depuis ses yeux, dans l'angle de vue.
func _limites_hauteur(angle_degres: float, portee: float) -> ArrayMesh:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var demi_angle := deg_to_rad(angle_degres)
	var yeux := Vector3.ZERO
	var segments := 16
	for elevation in [deg_to_rad(angle_vision_haut), -deg_to_rad(angle_vision_bas)]:
		for i in segments:
			var a1 := lerpf(-demi_angle, demi_angle, float(i) / segments)
			var a2 := lerpf(-demi_angle, demi_angle, float(i + 1) / segments)
			outil.add_vertex(yeux)
			outil.add_vertex(yeux + Vector3(sin(a1) * cos(elevation), sin(elevation), -cos(a1) * cos(elevation)) * portee)
			outil.add_vertex(yeux + Vector3(sin(a2) * cos(elevation), sin(elevation), -cos(a2) * cos(elevation)) * portee)
	return outil.commit()


func _mettre_a_jour_cone() -> void:
	if _cone == null:
		return
	# Avec les lunettes (hors touche L), la zone dessinée est raccourcie et estompée.
	var factice := _vision_active and not _cone_debug
	_cone.mesh = _eventail(_angle_actuel(), minf(_portee_actuelle(), portee_cone_lunettes) if factice else _portee_actuelle(), factice)
	if _cone2 != null:
		_cone2.mesh = _eventail(_angle_peripherique_actuel(), minf(_portee_peripherique_actuelle(), portee_cone_lunettes) if factice else _portee_peripherique_actuelle(), factice)
	_cone.visible = afficher_cone_vision and (Engine.is_editor_hint() or (not _repere and _etat != Etat.MORT and not _dort))
	if _cone_debug:
		# Débug : la zone de vue reste affichée tant qu'il peut voir (même alerté), quel que soit le réglage.
		_cone.visible = _etat != Etat.MORT and not _dort
	if _vision_active:
		# Mode vision : sa zone de vue reste visible tant qu'il peut voir (même alerté), à travers les murs.
		_cone.visible = _etat != Etat.MORT and not _dort
	if _cone2 != null:
		_cone2.visible = _cone.visible and portee_peripherique > 0.0
	if _cone3 != null:
		_cone3.mesh = _limites_hauteur(_angle_actuel(), _portee_actuelle())
		_cone3.visible = _cone.visible and afficher_cone_hauteur and not factice
	if _silhouette != null:
		_silhouette.visible = _vision_active and _etat != Etat.MORT


# Touche de débug (L en jeu) : affiche ou masque la zone de vue de l'ennemi.
func afficher_cone_debug(actif: bool) -> void:
	_cone_debug = actif
	_mettre_a_jour_cone()


# Mode vision du joueur (croix haut) : l'ennemi apparaît en silhouette à travers les murs, avec sa zone de vue.
func afficher_vision(actif: bool) -> void:
	_vision_active = actif
	if _silhouette == null:
		_silhouette = MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.45
		capsule.height = 1.8
		_silhouette.mesh = capsule
		var materiau := StandardMaterial3D.new()
		materiau.albedo_color = Color(1.0, 0.3, 0.2, 0.4)
		materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materiau.no_depth_test = true
		_silhouette.material_override = materiau
		_silhouette.visible = false
		add_child(_silhouette)
	# Avec les lunettes, l'ennemi et sa zone de vue sont dessinés dans le calque des lunettes (en couleur, par-dessus le monde en noir et blanc).
	for piece in [_cone, _cone2, _cone3, _silhouette]:
		if piece != null:
			piece.layers = (1 << 19) if actif else 1
	(_cone.material_override as StandardMaterial3D).no_depth_test = actif
	(_cone2.material_override as StandardMaterial3D).no_depth_test = actif
	(_cone3.material_override as StandardMaterial3D).no_depth_test = actif
	_mettre_a_jour_cone()


func _reinitialiser() -> void:
	# S'il n'a pas été fouillé, le butin retourne avec lui et retombera à sa prochaine mort.
	if is_instance_valid(_depouille):
		_depouille.queue_free()
		_butin_lache = false
	# Il porte son butin dans une poche tant qu'on ne le lui a pas pris.
	if butin != 0 and not _butin_lache:
		_creer_depouille(true)
	_montee = 0.0
	_etat = Etat.MARCHE
	_temps_etat = 0.0
	global_position = _position_depart
	global_transform.basis = _orientation_depart
	velocity = Vector3.ZERO
	forme.set_deferred("disabled", false)
	points_de_vie = points_de_vie_max
	_debut_combat_ms = -1
	_coups_recus = 0
	_repere = false
	_alerte_sans_voir = false
	_suspicion = 0.0
	_surprise_restante = 0.0
	_surprise_verrouillee = false
	_fuite = false
	_garde_vise = null
	_a_prevenu = false
	_appele = false
	_apres_alerte = 0.0
	_cri_ms = -100000
	_oublier_l_intrus()
	_civil_a_vu = false
	_civil_prevenu = 0.0
	_en_dialogue = false
	_maltraite = false
	_courant = null
	_temps_liberation = 0.0
	_enquete = 0
	_recherche = false
	_temps_sans_voir = 0.0
	_trace.clear()
	_trace_suivie.clear()
	_suit_trace = false
	_dort = false
	_pose = 0.0
	rotation.x = 0.0
	_calme_jusqua_ms = Time.get_ticks_msec() + int(delai_calme_reapparition * 1000.0)
	_inaccessible = false
	_inacc_brut = false
	_inacc_depuis = 0.0
	_vise = false
	_recharge_tir = 0.0
	_point_tir_ok = false
	_cible_tir_ok = false
	_hors_position = 0.0
	_materiau.albedo_color = couleur_repos
	_etiquette.visible = true
	_mettre_a_jour_signal()
	_mettre_a_jour_etiquette()


func _mettre_a_jour_etiquette() -> void:
	_etiquette.text = "PV %d / %d" % [points_de_vie, points_de_vie_max]


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_poser_bras()
	_mettre_a_jour_timers()


func _mettre_a_jour_timers() -> void:
	var afficher := afficher_timers and _repere and _etat != Etat.MORT and _joueur != null
	_etiquette_timer.visible = afficher
	if not afficher:
		return
	match _etat:
		Etat.ELAN:
			_etiquette_timer.text = "ELAN %.2f / %.2f" % [_temps_etat, duree_elan]
		Etat.IMPACT:
			_etiquette_timer.text = "IMPACT %.2f / %.2f" % [_temps_etat, duree_impact]
		Etat.RECUPERATION:
			_etiquette_timer.text = "RECUP %.2f / %.2f" % [_temps_etat, duree_recuperation]
		_:
			var vers := _joueur.global_position - global_position
			var distance_plate := Vector2(vers.x, vers.z).length()
			var avant := -global_transform.basis.z
			avant.y = 0.0
			var angle := rad_to_deg(avant.normalized().angle_to(Vector3(vers.x, 0.0, vers.z).normalized())) if distance_plate > 0.01 else 0.0
			var texte := ""
			if _attente_attaque > 0.0:
				texte = "ATTENTE %.2f / %.2f\n" % [delai_entre_attaques - _attente_attaque, delai_entre_attaques]
			else:
				texte = "PRET\n"
			texte += "dist %.2f / %.2f %s\n" % [distance_plate, distance_attaque, "OK" if distance_plate <= distance_attaque else "loin"]
			texte += "angle %.0f / %.0f %s\n" % [angle, angle_attaque, "OK" if angle <= angle_attaque else "pas en face"]
			texte += "haut %.2f / %.2f %s" % [absf(vers.y), portee_verticale, "OK" if absf(vers.y) <= portee_verticale else "trop haut"]
			_etiquette_timer.text = texte


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _etat == Etat.MORT:
		return

	# Le délai entre deux coups s'écoule en continu, où que soit le joueur.
	_attente_attaque = maxf(_attente_attaque - delta, 0.0)
	_civil_prevenu = maxf(_civil_prevenu - delta, 0.0)
	if _averti >= 0.0:
		_averti += delta
		if not _sorti and not _joueur_dans_le_logis():
			_sorti = true
		if _averti > DUREE_RANCUNE and not _fuite:
			_oublier_l_intrus()
	# Civil déjà surpris : il ne sursaute de nouveau qu'après avoir perdu le joueur de vue un moment.
	if _surprise_verrouillee and _surprise_restante <= 0.0:
		var proche := _joueur != null and is_instance_valid(_joueur) \
				and _joueur.global_position.distance_to(global_position) <= distance_surprise
		if _suspicion > 0.0 or proche:
			_oubli_surprise = DUREE_OUBLI_SURPRISE
		else:
			_oubli_surprise -= delta
			if _oubli_surprise <= 0.0:
				_surprise_verrouillee = false
	# L'icône suit la jauge (paliers) et le point d'exclamation s'efface après un moment.
	if _repere:
		_temps_signal_alerte += delta
	_rafraichir_icone()
	_mettre_a_jour_poche()

	if _joueur == null or not is_instance_valid(_joueur):
		_joueur = get_tree().get_first_node_in_group(&"joueur")

	if not is_on_floor():
		velocity.y -= gravite * delta

	# Couché (sommeil) ou debout : la pose change doucement.
	_pose = move_toward(_pose, 1.0 if _dort else 0.0, delta / maxf(_duree_coucher, 0.05))
	rotation.x = _pose * PI / 2.0
	# La zone de vue dessinée au sol suit la luminosité.
	var luminosite := _luminosite()
	if absf(luminosite - _lum_cone) > 0.02:
		_lum_cone = luminosite
		_mettre_a_jour_cone()

	var vers := Vector3.ZERO
	if _joueur != null:
		vers = _joueur.global_position - global_position
		vers.y = 0.0

	_mettre_a_jour_tete(delta)
	# Tant qu'il n'a pas repéré le joueur, il suit sa routine (il s'arrête s'il commence à se méfier).
	if not _repere:
		# Civil frappé : il fuit.
		if _est_civil() and _fuite:
			_fuir(vers, delta)
			return
		# Civil en conversation : il s'arrête et se tourne vers le joueur.
		if _est_civil() and _en_dialogue:
			_arreter()
			_calme_jusqua_ms = maxi(_calme_jusqua_ms, Time.get_ticks_msec() + 1000)
			if vers.length() > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(-vers.x, -vers.z), vitesse_rotation * delta)
			_deplacer(delta)
			return
		# Civil qui vient de sursauter : il reste immobile et regarde le joueur, puis reprend sa vie.
		if _est_civil() and _surprise_restante > 0.0:
			_surprise_restante -= delta
			if donne_l_alerte and _surveiller_l_intrus(vers, delta):
				return
			if _surprise_restante <= 0.0:
				_mettre_a_jour_signal()
			_arreter()
			if vers.length() > 0.1:
				_point_regard = _joueur.global_position
				rotation.y = lerp_angle(rotation.y, atan2(-vers.x, -vers.z), vitesse_rotation * delta)
			_deplacer(delta)
			return
		_suivre_alertes_vues(delta)
		_mettre_a_jour_vigilance(vers, delta)
		if not _repere:
			# Méfiant : il ralentit au lieu de s'arrêter (plus de saccade quand le joueur entre et sort de sa vue).
			_ralentissement = 1.0 if _est_civil() else lerpf(1.0, facteur_vitesse_mefiant, clampf(_suspicion, 0.0, 1.0))
			if _enquete == 0:
				_verifie = false
			if _recherche and _enquete != 0:
				# Il cherche le joueur après l'avoir perdu : il se balade, la jauge ne le fait pas changer de comportement.
				_ralentissement = 1.0
				_verifie = false
				_enqueter(delta)
			elif _suspicion >= seuil_verification and seuil_verification < 1.0 and not _est_civil():
				# Très méfiant : il va vérifier l'endroit où il a vu le joueur (le point suit le joueur tant qu'il le voit).
				_verifie = true
				_ralentissement = 1.0
				_enquete = 1
				_enquete_cible = _cible_prudente(_point_regard)
				_temps_enquete = 0.0
				_enqueter(delta)
			elif _verifie and _enquete != 0:
				# Il a commencé à vérifier : il va jusqu'au bout (puis regarde autour et reprend sa routine).
				_ralentissement = 1.0
				_enqueter(delta)
			elif _suspicion >= seuil_regard and seuil_regard < 1.0 and not _est_civil():
				# Assez méfiant : il s'arrête et se tourne vers l'endroit où il a vu le joueur, pour regarder de plus près.
				_arreter()
				var vers_regard := _point_regard - global_position
				vers_regard.y = 0.0
				if vers_regard.length() > 0.1:
					rotation.y = lerp_angle(rotation.y, atan2(-vers_regard.x, -vers_regard.z), vitesse_rotation * delta)
			elif _enquete != 0:
				_enqueter(delta)
			else:
				_suivre_routine(delta)
			_deplacer(delta)
			return

	_ralentissement = 1.0
	_temps_etat += delta
	# Voit-il (ou sent-il) le joueur ? Sinon il garde en mémoire le dernier endroit où il l'a vu.
	var voit_brut := _voit_le_joueur(vers)
	if voit_brut:
		_mettre_a_jour_inaccessible(delta)
	elif not _inaccessible:
		_inacc_brut = false
		_inacc_depuis = 0.0
	# Alerté, il continue de voir un joueur hors d'atteinte (en hauteur) pour pouvoir lui tirer dessus.
	var voit := (voit_brut and (_facteur_hauteur() > 0.0 or _inacc_brut or _inaccessible)) or _joueur_tout_pres()
	_recharge_tir = maxf(_recharge_tir - delta, 0.0)
	_voyait_joueur = voit
	if voit and _joueur != null:
		_vitesse_vue = _joueur.velocity
	if voit and _joueur != null:
		_dernier_point_vu = _joueur.global_position
		_temps_sans_voir = 0.0
		_noter_trace(delta)
		_suit_trace = false
		_trace_suivie.clear()
		_temps_fin_trace = 0.0
	else:
		_temps_sans_voir += delta
		if not _suit_trace:
			_commencer_a_suivre_la_trace()
	if _repere and _etat == Etat.MARCHE:
		_journaliser_alerte(voit, delta)
	match _etat:
		Etat.MARCHE:
			if voit and _inaccessible:
				_tirer_a_distance(vers, delta)
			elif voit:
				_annuler_visee()
				_cible_tir_ok = false
				if _inacc_brut:
					# Le joueur vient de passer hors d'atteinte : il s'arrête et le regarde avant de décider.
					_arreter()
					rotation.y = lerp_angle(rotation.y, atan2(-vers.x, -vers.z), vitesse_rotation * delta)
				else:
					_marcher(vers, delta)
			else:
				_annuler_visee()
				_cible_tir_ok = false
				# Il ne sait plus où est le joueur : il va au dernier endroit où il l'a vu.
				# D'abord il suit le chemin que le joueur a pris (sa trace), puis il va au dernier point vu.
				if _inaccessible and (_dernier_point_vu.y - global_position.y > 1.2 or _inacc_conduit):
					# Le joueur était hors d'atteinte (en hauteur) : il ne court pas vers un point qu'il ne peut pas atteindre.
					# Il s'approche lentement et prudemment du dernier endroit où il l'a vu, sans se coller aux murs (il s'arrête à 4 m),
					# puis, après le délai de perte, passe en recherche autour de là où il est arrivé.
					_trace_suivie.clear()
					var depuis_point := global_position - _dernier_point_vu
					depuis_point.y = 0.0
					var arrive_prudent := depuis_point.length() <= 4.0
					if not arrive_prudent:
						var but_prudent := _dernier_point_vu + depuis_point.normalized() * 4.0
						if aller_vers(but_prudent, vitesse_enquete * 0.6, delta):
							arrive_prudent = true
					if arrive_prudent:
						_arreter()
						var vers_dernier := _dernier_point_vu - global_position
						vers_dernier.y = 0.0
						if vers_dernier.length() > 0.1:
							rotation.y = lerp_angle(rotation.y, atan2(-vers_dernier.x, -vers_dernier.z), vitesse_rotation * facteur_rotation_tir * delta)
						_temps_fin_trace += delta
						if _temps_fin_trace >= delai_perte_joueur:
							_dernier_point_vu = global_position
				elif not _trace_suivie.is_empty():
					var etape_trace := _trace_suivie[0]
					var ecart_trace := etape_trace - global_position
					ecart_trace.y = 0.0
					if ecart_trace.length() < 0.6:
						_trace_suivie.pop_front()
					elif aller_vers(etape_trace, vitesse_trace, delta):
						# Ce point de la trace est inaccessible (le joueur était en hauteur) : il est allé aussi près que possible, il passe au suivant.
						_trace_suivie.pop_front()
				else:
					# Le décompte de perte ne démarre qu'une fois arrivé au point (le trajet ne compte pas).
					if aller_vers(_dernier_point_vu, vitesse_trace, delta):
						_arrive_au_point = true
						_temps_fin_trace += delta
				if _temps_fin_trace >= delai_perte_joueur or _temps_sans_voir >= delai_perte_joueur + duree_trace * 2.0 + 4.0:
					_perdre_le_joueur()
		Etat.ELAN:
			_arreter()
			# Il n'a pas besoin d'être immobile : il continue d'avancer sur le joueur (sans tourner) en levant le bras.
			if vitesse_avance_elan > 0.0:
				var plat := Vector3(vers.x, 0.0, vers.z)
				var devant_elan := -global_transform.basis.z
				devant_elan.y = 0.0
				if plat.length() > 0.9:
					velocity.x = devant_elan.normalized().x * vitesse_avance_elan
					velocity.z = devant_elan.normalized().z * vitesse_avance_elan
			if _temps_etat >= duree_elan:
				_changer_etat(Etat.IMPACT)
				_frapper(vers)
		Etat.IMPACT:
			_arreter()
			if projection_coup > 0.0:
				var devant := -global_transform.basis.z
				devant.y = 0.0
				var vitesse_bond := projection_coup / maxf(duree_impact, 0.05)
				velocity.x = devant.normalized().x * vitesse_bond
				velocity.z = devant.normalized().z * vitesse_bond
			if _temps_etat >= duree_impact:
				_changer_etat(Etat.RECUPERATION)
		Etat.RECUPERATION:
			_arreter()
			if _temps_etat >= duree_recuperation:
				_attente_attaque = delai_entre_attaques
				_changer_etat(Etat.MARCHE)

	_deplacer(delta)


# --- Il voit un autre ennemi alerté : il regarde où il regarde et va voir (sans être alerté lui-même) ---

func _suivre_alertes_vues(delta: float) -> void:
	if not suit_les_alertes or _dort or _pose > 0.3 or _etat == Etat.MORT or _est_civil():
		return
	_delai_suivi_alerte -= delta
	if _delai_suivi_alerte > 0.0:
		return
	_delai_suivi_alerte = 0.3
	# S'il commence déjà à repérer le joueur lui-même, il ne change pas de but.
	if _suspicion >= seuil_regard and not _recherche:
		return
	var avant := -global_transform.basis.z
	avant.y = 0.0
	avant = avant.normalized()
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not (autre is Node3D) or autre.get(&"_repere") != true or autre.get(&"_etat") == Etat.MORT:
			continue
		var vers_autre: Vector3 = (autre as Node3D).global_position - global_position
		vers_autre.y = 0.0
		var distance := vers_autre.length()
		if distance < 0.5:
			continue
		var cosinus := avant.dot(vers_autre / distance)
		var dans_loin := distance <= _portee_actuelle() and cosinus >= cos(deg_to_rad(_angle_actuel()))
		var dans_cote := portee_peripherique > 0.0 and distance <= _portee_peripherique_actuelle() \
				and cosinus >= cos(deg_to_rad(_angle_peripherique_actuel()))
		if not dans_loin and not dans_cote:
			continue
		var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.6, 0.0), (autre as Node3D).global_position + Vector3(0.0, 0.6, 0.0))
		requete.exclude = _corps_transparents()
		if not get_world_3d().direct_space_state.intersect_ray(requete).is_empty():
			continue
		# Il va vers un point devant l'alerté, dans la direction où il regarde.
		var regard: Vector3 = -(autre as Node3D).global_transform.basis.z
		regard.y = 0.0
		if regard.length() < 0.1:
			continue
		_enquete_cible = (autre as Node3D).global_position + regard.normalized() * distance_suivi_alerte
		_enquete = 1
		_temps_enquete = 0.0
		if not _suit_alerte:
			print("[%s] voit %s alerté : il va voir dans la direction où il regarde" % [name, autre.name])
		_suit_alerte = true
		_mettre_a_jour_signal()
		return
	_suit_alerte = false


# --- Bruit : il va voir d'où il vient ---

# Appelé par le joueur quand il fait du bruit. "source" est l'endroit du bruit.
func entendre(source: Vector3, rayon: float) -> void:
	if _etat == Etat.MORT or _repere or Time.get_ticks_msec() < _calme_jusqua_ms:
		return
	var distance := global_position.distance_to(source)
	# Endormi, il n'entend que les bruits très proches.
	if _dort:
		rayon *= _ecoute_sommeil
	if distance > rayon:
		return
	# Un mur entre le bruit et lui réduit la distance à laquelle il entend.
	if _joueur == null or not is_instance_valid(_joueur):
		_joueur = get_tree().get_first_node_in_group(&"joueur")
	var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.6, 0.0), source + Vector3(0.0, 0.4, 0.0))
	requete.exclude = _corps_transparents()
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	# (Un bruit fait contre une surface : l'impact lui-même n'est pas un mur entre eux.)
	var bloque: bool = not impact.is_empty() and impact["collider"] != _joueur \
			and (impact["position"] as Vector3).distance_to(source + Vector3(0.0, 0.4, 0.0)) > 0.8
	if bloque and distance > rayon * facteur_bruit_mur:
		# Le son contourne les obstacles : il entend quand même si le chemin de marche jusqu'au bruit reste dans la portée.
		var longueur := _longueur_chemin_du_son(source)
		if longueur < 0.0 or longueur > rayon:
			return
	# Un civil n'enquête pas. Un bruit tout près, qu'il n'avait pas vu venir, le fait sursauter.
	# Un bruit entendu de plus loin le prévient seulement : il ne sursautera pas en voyant le joueur arriver.
	if _est_civil():
		if distance > distance_surprise:
			_civil_prevenu = DUREE_PREVENU
		elif _suspicion <= 0.0 and _surprise_restante <= 0.0 and _civil_prevenu <= 0.0:
			_surprendre()
		return
	print("[%s] entend un bruit à %.1f m%s" % [name, distance, " (il se réveille)" if _dort else ""])
	_dort = false
	_enquete_cible = source
	_enquete = 1
	_temps_enquete = 0.0
	_mettre_a_jour_signal()


# Longueur du chemin que le son suivrait en contournant les murs (chemin de marche entre le bruit et lui).
# Renvoie -1 si la carte n'est pas prête ou si aucun chemin n'existe.
func _longueur_chemin_du_son(source: Vector3) -> float:
	if not get_tree().has_meta(&"navmesh_pret"):
		return -1.0
	var carte := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(carte) == 0:
		return -1.0
	var depart: Vector3 = NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
	var arrivee: Vector3 = NavigationServer3D.map_get_closest_point_to_segment(carte, source + Vector3.UP * 0.3, source + Vector3.DOWN * 1.4)
	var chemin := NavigationServer3D.map_get_path(carte, depart, arrivee, true)
	if chemin.is_empty():
		return -1.0
	var longueur := global_position.distance_to(depart) + source.distance_to(arrivee)
	for i in range(1, chemin.size()):
		longueur += chemin[i - 1].distance_to(chemin[i])
	# Le chemin doit vraiment mener jusqu'au bruit (sinon il s'arrête devant un obstacle).
	if chemin[chemin.size() - 1].distance_to(arrivee) > 1.0:
		return -1.0
	return longueur


# Il marche vers l'endroit du bruit, puis regarde autour, puis abandonne.
func _enqueter(delta: float) -> void:
	# S'il était couché, il se lève d'abord.
	if _pose > 0.3:
		_arreter()
		return
	_temps_enquete += delta
	if _recherche:
		_journaliser_recherche(delta)
	if _enquete == 1:
		# Sécurité : s'il n'arrive pas à y aller au bout de 15 s, il abandonne.
		if aller_vers(_enquete_cible, VITESSE_APPELE if _appele else vitesse_enquete, delta):
			_appele = false
			_enquete = 2
			_temps_enquete = 0.0
			_yaw_enquete = rotation.y
			if _recherche:
				# Arrivé : la jauge commence à descendre, et il regarde autour avant de se balader.
				_centre_recherche = _enquete_cible
				_balade_phase = 1
				_balade_pause = pause_balade
				_balade_cote = [-1.0, 1.0].pick_random()
				_depart_balade_ms = Time.get_ticks_msec()
				print("[%s] recherche : arrivé, il se balade dans %.0f m autour (jauge %d %%)" % [name, rayon_balade_recherche, roundi(_suspicion * 100.0)])
		elif _temps_enquete > (DUREE_APPELE if _appele else 15.0):
			_appele = false
			_enquete = 0
			if _recherche:
				_suspicion = 0.0
			_recherche = false
			_mettre_a_jour_signal()
	elif _recherche:
		# Recherche : il se balade autour du point supposé, jusqu'à ce que la jauge soit à zéro.
		if _suspicion <= 0.0:
			print("[%s] recherche finie : jauge à zéro après %.1f s de balade, il reprend sa routine" % [name, (Time.get_ticks_msec() - _depart_balade_ms) / 1000.0])
			_enquete = 0
			_recherche = false
			_mettre_a_jour_signal()
			return
		if _balade_phase == 0:
			if aller_vers(_balade_cible, vitesse_enquete, delta) or _temps_enquete > 8.0:
				_arreter()
				_balade_phase = 1
				_temps_enquete = 0.0
				_yaw_enquete = rotation.y
				_balade_pause = pause_balade * randf_range(0.6, 1.4)
				_balade_cote = [-1.0, 1.0].pick_random()
		else:
			_arreter()
			var pause := maxf(_balade_pause, 0.1)
			# Un seul regard lent d'un côté, qui revient doucement (au lieu d'un balayage gauche-droite rapide).
			var avancement := clampf(_temps_enquete / pause, 0.0, 1.0)
			rotation.y = _yaw_enquete + deg_to_rad(angle_regard_balade) * _balade_cote * sin(avancement * PI)
			if _temps_enquete >= pause:
				_choisir_point_balade()
				_balade_phase = 0
				_temps_enquete = 0.0
	else:
		_arreter()
		var duree := maxf(duree_recherche if _recherche else duree_regard_enquete, 0.1)
		rotation.y = _yaw_enquete + deg_to_rad(80.0) * sin(_temps_enquete / duree * TAU)
		if _temps_enquete >= duree:
			_enquete = 0
			_recherche = false
			_mettre_a_jour_signal()


# Journal de la recherche : une ligne toutes les 0,5 s (où il en est, jauge, distance à son but).
func _journaliser_recherche(delta: float) -> void:
	_temps_journal_recherche += delta
	if _temps_journal_recherche < 0.5:
		return
	_temps_journal_recherche = 0.0
	var but := _enquete_cible if _enquete == 1 else _balade_cible
	var ecart := but - global_position
	ecart.y = 0.0
	var etat := "en route vers le point supposé (jauge tenue)"
	if _enquete == 2:
		etat = "marche vers un point de balade" if _balade_phase == 0 else "regarde autour (pause %.1f s)" % _balade_pause
	var depuis := (Time.get_ticks_msec() - _depart_balade_ms) / 1000.0 if _enquete == 2 else 0.0
	print("[%s] recherche | %s | jauge %d %% | but à %.1f m | balade depuis %.1f s / %.1f s" % [name, etat, roundi(_suspicion * 100.0), ecart.length(), depuis, duree_recherche])


# Un point au hasard autour du centre de la recherche, atteignable à pied et pas trop près de lui.
func _choisir_point_balade() -> void:
	var carte := get_world_3d().navigation_map
	var pret := get_tree().has_meta(&"navmesh_pret") and NavigationServer3D.map_get_iteration_id(carte) != 0
	var choisi := _centre_recherche
	for essai in 10:
		var angle := randf() * TAU
		var rayon := sqrt(randf()) * rayon_balade_recherche
		var point := _centre_recherche + Vector3(cos(angle) * rayon, 0.0, sin(angle) * rayon)
		if pret:
			point = NavigationServer3D.map_get_closest_point(carte, point)
			var ecart := point - _centre_recherche
			ecart.y = 0.0
			if ecart.length() > rayon_balade_recherche + 1.0:
				continue
			var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
			var chemin := NavigationServer3D.map_get_path(carte, depart, point, true)
			if chemin.is_empty() or chemin[chemin.size() - 1].distance_to(point) > 1.0:
				continue
		var loin := point - global_position
		loin.y = 0.0
		if loin.length() < 3.0:
			continue
		choisi = point
		break
	_balade_cible = choisi
	print("[%s] recherche : va voir plus loin (%.1f m du centre)" % [name, Vector2(choisi.x - _centre_recherche.x, choisi.z - _centre_recherche.z).length()])


# --- Routine : il suit ses points de comportement selon l'heure ---

# Les points sont des enfants de l'ennemi. On les détache (sans les déplacer) pour qu'ils
# restent en place quand l'ennemi bouge.
func _lire_points() -> void:
	_points_routine.clear()
	for enfant in get_children():
		var point := enfant as PointRoutine
		if point != null:
			var transformation := point.global_transform
			point.top_level = true
			point.global_transform = transformation
			_points_routine.append(point)
	_points_routine.sort_custom(func(a: PointRoutine, b: PointRoutine) -> bool: return a.heure < b.heure)


# Le point voulu à l'heure actuelle : le dernier dont l'heure est passée (après minuit, celui de la veille).
func _point_voulu() -> PointRoutine:
	var voulu := _points_routine[_points_routine.size() - 1]
	if _horloge == null or not is_instance_valid(_horloge):
		_horloge = get_tree().get_first_node_in_group(&"horloge")
	if _horloge == null:
		return _points_routine[0]
	var heure: float = _horloge.get("heure")
	for point in _points_routine:
		if point.heure <= heure:
			voulu = point
	return voulu


func _suivre_routine(delta: float) -> void:
	if _points_routine.is_empty():
		_arreter()
		return
	var voulu := _point_voulu()
	if _courant == null:
		_courant = voulu
		_courant.commencer(self)
		_temps_liberation = 0.0
	elif voulu != _courant:
		# Il termine d'abord son comportement en cours (sans dépasser 10 s, au cas où il serait coincé).
		_temps_liberation += delta
		if not _courant.liberer(self, delta) and _temps_liberation < 10.0:
			return
		_courant = voulu
		_courant.commencer(self)
		_temps_liberation = 0.0
	else:
		_temps_liberation = 0.0
	_courant.agir(self, delta)


# Marche vers un point (en ignorant la hauteur). Renvoie vrai quand il est arrivé.
# Sommeil : l'ennemi se couche (appelé à chaque image par un point de sommeil) et se réveille.
func dormir(yaw: float, delta: float, duree: float, ecoute: float) -> void:
	_dort = true
	_duree_coucher = duree
	_ecoute_sommeil = ecoute
	_arreter()
	tourner_vers(yaw, delta)


func reveiller() -> void:
	_dort = false


func est_couche() -> bool:
	return _pose > 0.05


func aller_vers(cible: Vector3, vitesse: float, delta: float) -> bool:
	var ecart := cible - global_position
	ecart.y = 0.0
	var distance := ecart.length()
	# Juste en dessous ou au dessus (un autre étage), il n'est pas arrivé.
	var meme_etage := absf(global_position.y - 0.9 - cible.y) < 1.8
	if distance < 0.25 and meme_etage:
		_arreter()
		return true
	# Quelqu'un est déjà à cette place : il s'arrête à côté.
	if distance < 1.9 and meme_etage and _place_prise(cible):
		_arreter()
		return true
	# Il suit le chemin de la carte de marche (il contourne les obstacles) ; sans carte, il va tout droit.
	var but := _prochaine_etape(cible)
	var vers_but := but - global_position
	vers_but.y = 0.0
	if _chemin_fini and vers_but.length() < 0.3:
		# Le point est inaccessible : il est allé aussi près que possible, on considère qu'il est arrivé.
		_arreter()
		return true
	var direction := vers_but.normalized() if vers_but.length() > 0.01 else ecart / distance
	direction = _contourner(direction, cible)
	direction = _se_decoincer(direction, delta)
	velocity.x = direction.x * vitesse * _ralentissement
	velocity.z = direction.z * vitesse * _ralentissement
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), vitesse_rotation * delta)
	return false


var _coince_ou := Vector3.ZERO
var _coince_temps := 0.0
var _coince_sortie := 0.0
var _coince_sens := Vector3.ZERO


# Il pousse contre un coin de meuble ou un poteau sans avancer : il recule un peu de côté, puis reprend son chemin.
func _se_decoincer(direction: Vector3, delta: float) -> Vector3:
	if _coince_sortie > 0.0:
		_coince_sortie -= delta
		_coince_temps = 0.0
		_coince_ou = global_position
		return _coince_sens
	if Vector2(global_position.x - _coince_ou.x, global_position.z - _coince_ou.z).length() > 0.15:
		_coince_ou = global_position
		_coince_temps = 0.0
		return direction
	_coince_temps += delta
	if _coince_temps < 1.0:
		return direction
	if not is_on_wall():
		# Ses pieds accrochent une couture du sol : on le soulève d'un rien.
		if velocity.length() > 0.3 and is_on_floor():
			global_position.y += 0.04
			_coince_temps = 0.5
		return direction
	var normale := get_wall_normal()
	normale.y = 0.0
	if normale.length() < 0.1:
		return direction
	normale = normale.normalized()
	var cote := normale.cross(Vector3.UP)
	if cote.dot(direction) < 0.0:
		cote = -cote
	_coince_sens = (normale + cote * 0.8).normalized()
	_coince_sortie = 0.4
	return _coince_sens


# Le prochain point du chemin vers "cible" (recalculé de temps en temps ou si la cible bouge).
# Quand la cible est hors de la carte (un joueur collé à un mur), le point de la carte le plus proche peut être de l'autre
# côté d'un mur fin, ou impossible à rejoindre. On cherche alors, autour de la cible, les points de la carte d'où on la voit
# (sans mur entre les deux), et on garde celui qu'il peut VRAIMENT rejoindre à pied par le chemin le plus court
# (par exemple en contournant par l'entrée d'une salle).
func _arrivee_avec_vue_sur(carte: RID, depart: Vector3, arrivee: Vector3, cible: Vector3) -> Vector3:
	var ecart_plat := Vector2(arrivee.x - cible.x, arrivee.z - cible.z).length()
	if ecart_plat < 0.25 or absf(cible.y - arrivee.y) > 2.5:
		return arrivee
	var espace := get_world_3d().direct_space_state
	var exclus := _corps_transparents()
	if _vue_libre_entre(espace, exclus, arrivee, cible):
		var chemin_direct := NavigationServer3D.map_get_path(carte, depart, arrivee, true)
		if not chemin_direct.is_empty() and chemin_direct[chemin_direct.size() - 1].distance_to(arrivee) < 0.6:
			return arrivee
	var candidats: Array[Vector3] = []
	for rayon in [0.7, 1.1, 1.6, 2.2, 3.0]:
		for i in 16:
			var angle := TAU * i / 16.0
			var p := Vector3(cible.x + cos(angle) * float(rayon), arrivee.y + 1.0, cible.z + sin(angle) * float(rayon))
			var sol := NavigationServer3D.map_get_closest_point_to_segment(carte, p + Vector3.UP * 0.3, p + Vector3.DOWN * 2.5)
			if Vector2(sol.x - p.x, sol.z - p.z).length() > 0.4:
				continue
			if _vue_libre_entre(espace, exclus, sol, cible):
				candidats.append(sol)
	if candidats.is_empty():
		return arrivee
	# Les plus proches de lui d'abord : on vérifie le chemin réel sur les premiers seulement.
	candidats.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(depart) < b.distance_to(depart))
	var meilleur := arrivee
	var meilleure_longueur := 100000.0
	var essais := 0
	for c in candidats:
		essais += 1
		if essais > 10:
			break
		var chemin := NavigationServer3D.map_get_path(carte, depart, c, true)
		if chemin.is_empty() or chemin[chemin.size() - 1].distance_to(c) > 0.6:
			continue
		var longueur := 0.0
		for k in range(1, chemin.size()):
			longueur += chemin[k].distance_to(chemin[k - 1])
		# À longueur égale, il préfère un point proche de la cible.
		longueur += Vector2(c.x - cible.x, c.z - cible.z).length() * 0.5
		if longueur < meilleure_longueur:
			meilleure_longueur = longueur
			meilleur = c
	return meilleur


func _vue_libre_entre(espace: PhysicsDirectSpaceState3D, exclus: Array[RID], sol: Vector3, cible: Vector3) -> bool:
	var requete := PhysicsRayQueryParameters3D.create(sol + Vector3.UP * 0.9, Vector3(cible.x, sol.y + 0.9, cible.z))
	requete.exclude = exclus
	var impact := espace.intersect_ray(requete)
	return impact.is_empty() or impact["collider"] == _joueur


func _prochaine_etape(cible: Vector3) -> Vector3:
	_chemin_fini = false
	if not get_tree().has_meta(&"navmesh_pret"):
		return cible
	# La carte doit avoir fini sa première mise à jour, sinon le serveur refuse les questions.
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return cible
	var maintenant := Time.get_ticks_msec()
	if _chemin.is_empty() or maintenant - _chemin_ms > 400 \
			or Vector2(cible.x - _chemin_cible.x, cible.z - _chemin_cible.z).length() > 0.5:
		var carte := get_world_3d().navigation_map
		# On pose le départ et l'arrivée sur le sol de la carte (sous eux). Sans ça, depuis le centre du corps,
		# la carte « accroche » la marche d'au dessus et le chemin part dans le mauvais sens dans un escalier.
		var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
		var arrivee := NavigationServer3D.map_get_closest_point_to_segment(carte, cible + Vector3.UP * 0.3, cible + Vector3.DOWN * 1.4)
		arrivee = _arrivee_avec_vue_sur(carte, depart, arrivee, cible)
		_chemin = NavigationServer3D.map_get_path(carte, depart, arrivee, true)
		_chemin_cible = cible
		_chemin_ms = maintenant
		_chemin_index = 0
	if _chemin.is_empty():
		return cible
	# On saute les points déjà atteints.
	while _chemin_index < _chemin.size() - 1:
		var ecart := _chemin[_chemin_index] - global_position
		ecart.y = 0.0
		# Seuil court : il va jusqu'au bout de chaque angle au lieu de couper le coin.
		if ecart.length() < 0.2:
			_chemin_index += 1
		else:
			break
	_chemin_fini = _chemin_index >= _chemin.size() - 1
	return _chemin[_chemin_index]


# --- Se croiser : gardes et passants ---

var _croisements := {}
var _traverses: Array[Node3D] = []
var _temps_contact := 0.0
var _depart_contact := Vector3.ZERO


# Quelqu'un arrive en face, ou se tient sur son chemin : il s'écarte d'un pas, s'il y a la place.
# Le côté est choisi une seule fois pour les deux (chacun le sien), sinon ils hésitent face à face.
func _contourner(direction: Vector3, cible: Vector3) -> Vector3:
	var gene: Node3D = null
	var pres := 4.0
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not (autre is CharacterBody3D) or not autre.call(&"est_vivant") or autre in _traverses:
			continue
		var vers: Vector3 = autre.global_position - global_position
		if absf(vers.y) > 1.2:
			continue
		vers.y = 0.0
		var d := vers.length()
		# Il n'est gênant que s'il est devant, sur sa ligne, et s'ils se rapprochent.
		if d >= pres or d < 0.05 or vers.dot(direction) <= 0.0 or absf(vers.dot(direction.cross(Vector3.UP))) > 1.05:
			continue
		if d > 1.1 and (velocity - (autre as CharacterBody3D).velocity).dot(vers) <= 0.1:
			continue
		# Il est pile à l'endroit où il doit aller : inutile de tourner autour.
		if Vector2(cible.x - autre.global_position.x, cible.z - autre.global_position.z).length() < 0.9:
			continue
		gene = autre
		pres = d
	if gene == null:
		return direction
	# Un petit coude de son chemin est sous les pieds de l'autre : il vise le coude suivant.
	while _chemin_index < _chemin.size() - 1 and Vector2(_chemin[_chemin_index].x - gene.global_position.x, _chemin[_chemin_index].z - gene.global_position.z).length() < 0.9:
		_chemin_index += 1
	var image := Engine.get_physics_frames()
	var accord: Array = _croisements.get(gene, [])
	if accord.is_empty() or int(accord[1]) < image:
		var droite := direction.cross(Vector3.UP).normalized()
		var decalage := (gene.global_position - global_position).dot(droite)
		var choix := Vector3.ZERO
		var note_max := 0.0
		for cote: Vector3 in [droite, -droite]:
			if not _place_libre(cote):
				continue
			var note := 2.0 + (1.0 if bool(gene.call(&"_place_libre", -cote)) else 0.0)
			# De préférence du côté où il est déjà le plus dégagé, sinon à droite.
			if absf(decalage) > 0.2 and cote.dot(droite) * decalage < 0.0:
				note += 1.5
			elif cote == droite:
				note += 0.5
			if note > note_max:
				note_max = note
				choix = cote
		accord = [choix, 0]
		(gene.get(&"_croisements") as Dictionary)[self] = [-choix, image + 90]
	accord[1] = image + 90
	_croisements[gene] = accord
	var ecart: Vector3 = accord[0]
	if ecart == Vector3.ZERO or not _place_libre(ecart):
		return direction
	return (direction + ecart * lerpf(1.6, 0.5, clampf((pres - 1.0) / 2.5, 0.0, 1.0))).normalized()


func _place_prise(cible: Vector3) -> bool:
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre != self and autre is CharacterBody3D and autre.call(&"est_vivant"):
			var vers: Vector3 = autre.global_position - cible
			if Vector2(vers.x, vers.z).length() < 0.8 and absf(vers.y) < 1.8:
				return true
	return false


# Y a-t-il du sol où marcher, un pas de ce côté ?
func _place_libre(cote: Vector3) -> bool:
	if not get_tree().has_meta(&"navmesh_pret"):
		return true
	var carte := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(carte) == 0:
		return true
	var point := global_position + cote * 0.35
	var sol := NavigationServer3D.map_get_closest_point_to_segment(carte, point + Vector3.UP * 0.3, point + Vector3.DOWN * 1.6)
	return Vector2(sol.x - point.x, sol.z - point.z).length() < 0.12


# Trop étroit pour s'écarter : au bout d'un moment, ils passent l'un à travers l'autre au lieu de rester bloqués.
# Jamais entre deux ennemis en chasse, et jamais avec le joueur.
func _debloquer(voulu: Vector3, delta: float) -> void:
	for i in range(_traverses.size() - 1, -1, -1):
		var autre := _traverses[i]
		if is_instance_valid(autre):
			var vers := autre.global_position - global_position
			if Vector2(vers.x, vers.z).length() < 1.1 and absf(vers.y) < 1.9:
				continue
			remove_collision_exception_with(autre)
			(autre as CharacterBody3D).remove_collision_exception_with(self)
		_traverses.remove_at(i)
	var bloque_par: Node3D = null
	if voulu.length() > 0.2:
		for i in get_slide_collision_count():
			var corps := get_slide_collision(i).get_collider() as Node3D
			if corps is CharacterBody3D and corps.is_in_group(&"ennemi") and not (est_en_chasse() and bool(corps.call(&"est_en_chasse"))):
				bloque_par = corps
	if bloque_par == null:
		_temps_contact = maxf(_temps_contact - delta * 0.5, 0.0)
		return
	if _temps_contact <= 0.0 or global_position.distance_to(_depart_contact) > 1.0:
		_depart_contact = global_position
		_temps_contact = 0.0
	_temps_contact += delta
	if _temps_contact >= 1.5:
		_temps_contact = 0.0
		_traverses.append(bloque_par)
		add_collision_exception_with(bloque_par)
		(bloque_par as CharacterBody3D).add_collision_exception_with(self)


# Déplacement avec montée de marche : s'il est bloqué par un obstacle bas (une marche, une petite caisse),
# il s'élève doucement jusqu'au dessus de l'obstacle, comme le dit la carte de marche.
# À la descente, il reste collé au sol (pas de petits sauts d'une marche à l'autre).
func _deplacer(delta: float) -> void:
	var voulu := Vector3(velocity.x, 0.0, velocity.z)
	if _montee > 0.0:
		# Montée en cours : il s'élève un peu à chaque image.
		var pas := minf(_montee, vitesse_montee_marche * delta)
		var contact := move_and_collide(Vector3.UP * pas)
		_montee -= pas if contact == null else _montee
		velocity.y = 0.0
	floor_snap_length = hauteur_marche if _montee <= 0.0 else 0.0
	move_and_slide()
	_debloquer(voulu, delta)
	if hauteur_marche <= 0.0 or _montee > 0.0 or voulu.length() < 0.2 or not is_on_floor():
		return
	var direction := voulu.normalized()
	# Bloqué au sol ?
	if not test_move(global_transform, direction * 0.15):
		return
	# Hauteur de l'obstacle : on regarde le dessus juste devant lui.
	var pieds := global_position.y - 0.9
	var devant := global_position + direction * 0.6
	var requete := PhysicsRayQueryParameters3D.create(
			Vector3(devant.x, pieds + hauteur_marche + 0.05, devant.z), Vector3(devant.x, pieds - 0.05, devant.z))
	requete.exclude = _corps_transparents()
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	if impact.is_empty() or (impact["normal"] as Vector3).y < 0.7:
		return
	var hauteur: float = (impact["position"] as Vector3).y - pieds
	if hauteur <= 0.02 or hauteur > hauteur_marche:
		return
	# Il faut de la place au dessus pour se hisser.
	if test_move(global_transform, Vector3.UP * (hauteur + 0.02)):
		return
	_montee = hauteur + 0.02


func tourner_vers(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 2.0 * delta)


func immobiliser() -> void:
	_arreter()


# Voit-il le joueur ? Il faut être devant lui, assez près, et sans mur entre eux.
func _voit_le_joueur(vers: Vector3) -> bool:
	if _joueur == null or _dort or _pose > 0.3:
		return false
	# Au fond d'un conduit, le joueur est invisible (aux entrées, il reste visible).
	if _joueur.get(&"cache_dans_conduit") == true:
		return false
	var distance := vers.length()
	if distance < 0.001:
		return true
	var avant := (-global_transform.basis.z).rotated(Vector3.UP, _tete_yaw)
	avant.y = 0.0
	var cosinus := avant.normalized().dot(vers / distance)
	# Vue de loin (zone étroite) OU vue de côté (zone large mais courte).
	var dans_loin := distance <= _portee_actuelle() and cosinus >= cos(deg_to_rad(_angle_actuel()))
	var dans_cote := portee_peripherique > 0.0 and distance <= _portee_peripherique_actuelle() \
			and cosinus >= cos(deg_to_rad(_angle_peripherique_actuel()))
	if not dans_loin and not dans_cote:
		return false
	var origine := global_position + Vector3(0.0, 0.6, 0.0)
	var cible := _point_vise_joueur()
	# Angle en hauteur : trop haut ou trop bas par rapport à son regard, il ne voit pas (sauf s'il a déjà repéré le joueur).
	if not _repere:
		var ecart := cible - origine
		var plat := Vector2(ecart.x, ecart.z).length()
		# La tête inclinée déplace les limites : on compte l'angle par rapport à son regard.
		var elevation := rad_to_deg(atan2(ecart.y, maxf(plat, 0.001)) - _tete_pitch)
		if elevation > angle_vision_haut or -elevation > angle_vision_bas:
			return false
	var requete := PhysicsRayQueryParameters3D.create(origine, cible)
	requete.exclude = _corps_transparents()
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	return impact.is_empty() or impact["collider"] == _joueur


# Le point du joueur que l'ennemi essaie de voir : 0,5 m sous le haut de sa capsule de collision
# (debout comme avant ; accroupi, ça suit la capsule qui raccourcit, donc il ne dépasse pas d'un obstacle).
func _point_vise_joueur() -> Vector3:
	var position_joueur := _joueur.global_position
	# Penché, le joueur sort la tête de sa cachette : le point visé suit sa tête (il peut alors être vu).
	var decalage = _joueur.get(&"decalage_penche")
	var tete_penchee: Vector3 = decalage if decalage is Vector3 else Vector3.ZERO
	var forme_j := _joueur.get(&"forme_joueur") as CollisionShape3D
	if forme_j != null and forme_j.shape is CapsuleShape3D:
		var haut := forme_j.global_position.y + (forme_j.shape as CapsuleShape3D).height / 2.0
		return Vector3(position_joueur.x, haut - 0.5, position_joueur.z) + tete_penchee
	return position_joueur + Vector3(0.0, 0.4, 0.0) + tete_penchee


# Les ennemis ne se cachent pas la vue ni le bruit entre eux : leurs corps sont ignorés par les rayons.
func _corps_transparents() -> Array[RID]:
	var liste: Array[RID] = [get_rid()]
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre is CollisionObject3D and autre != self:
			liste.append((autre as CollisionObject3D).get_rid())
	return liste


# 1 = il voit normalement le joueur, 0 = le joueur est trop haut pour qu'il le remarque.
func _facteur_hauteur() -> float:
	if _joueur == null:
		return 1.0
	var ecart := _joueur.global_position.y - global_position.y
	var plage := maxf(hauteur_invisible - hauteur_sans_effet, 0.01)
	return 1.0 - clampf((ecart - hauteur_sans_effet) / plage, 0.0, 1.0)


func _mettre_a_jour_vigilance(vers: Vector3, delta: float) -> void:
	var avant := _suspicion
	var detail := ""
	var tenue := false
	# Pendant sa recherche, il devine le joueur tout près même sans le voir : il se dirige vers lui.
	if _recherche and _joueur != null and _joueur_tout_pres() \
			and Time.get_ticks_msec() >= _prochain_sens_ms:
		_prochain_sens_ms = Time.get_ticks_msec() + 700
		_enquete = 1
		_enquete_cible = _joueur.global_position
		_temps_enquete = 0.0
		print("[%s] devine le joueur tout près (%.1f m)" % [name, vers.length()])
	if Time.get_ticks_msec() < _calme_jusqua_ms:
		_suspicion = 0.0
	elif _voit_le_joueur(vers) and _facteur_hauteur() > 0.0:
		var facteur := facteur_reperage_recherche if _recherche else 1.0
		# Plus le joueur est loin, plus la méfiance monte lentement (1 tout près, "Reperage Lointain" à la portée maximale).
		var fraction := clampf(vers.length() / maxf(_portee_actuelle(), 0.1), 0.0, 1.0)
		var f_distance := lerpf(reperage_lointain, 1.0, pow(1.0 - fraction, courbe_reperage))
		facteur *= f_distance
		# Accroupi, le joueur est plus discret : le repérage est plus lent.
		var f_accroupi := 1.0
		if _joueur != null and _joueur.get(&"_accroupi") == true:
			f_accroupi = facteur_reperage_accroupi
		facteur *= f_accroupi
		# Plus le joueur bouge vite, plus il est facile à repérer : x1 immobile, "Reperage Course" à la vitesse de course.
		var f_vitesse := 1.0
		if _joueur != null:
			var vitesse_joueur := Vector2(_joueur.velocity.x, _joueur.velocity.z).length()
			var reference := maxf(float(_joueur.get(&"vitesse_course")), 0.1)
			f_vitesse = lerpf(1.0, reperage_course, clampf(vitesse_joueur / reference, 0.0, 1.0))
		facteur *= f_vitesse
		# Passive de discrétion du joueur : il est repéré plus lentement.
		if _joueur != null and _joueur.get(&"facteur_reperage_ennemis") != null:
			facteur *= float(_joueur.get(&"facteur_reperage_ennemis"))
		var f_hauteur := _facteur_hauteur()
		if _joueur != null:
			_point_regard = _joueur.global_position
		_suspicion = minf(_suspicion + delta / duree_reperage * f_hauteur * facteur, 1.0)
		detail = "monte | %.1f m (x%.2f distance) (x%.2f accroupi) (x%.2f vitesse) (x%.2f hauteur)%s" % [
				vers.length(), f_distance, f_accroupi, f_vitesse, f_hauteur, " (x%.1f recherche)" % facteur_reperage_recherche if _recherche else ""]
	else:
		if _recherche:
			if _enquete == 2:
				# Il cherche sur place : la jauge descend pour que la recherche dure "Duree Recherche".
				_suspicion = maxf(_suspicion - delta * jauge_depart_recherche / maxf(duree_recherche, 0.1), 0.0)
				detail = "descend (recherche)"
			else:
				# En route vers le point : la jauge attend son arrivée.
				tenue = true
		else:
			_suspicion = maxf(_suspicion - delta * vitesse_oubli, 0.0)
			detail = "descend"
	# Un civil ne passe jamais en alerte. S'il découvre le joueur alors qu'il est déjà tout près, il sursaute ;
	# s'il le repère de plus loin, il ne réagit pas.
	if _est_civil():
		# Il a remarqué le joueur de loin : il est prévenu, il ne sursautera pas en le voyant arriver.
		if _suspicion > 0.0 and vers.length() > distance_surprise:
			_civil_prevenu = DUREE_PREVENU
		if _suspicion <= 0.0:
			_civil_a_vu = false
		elif _suspicion >= 1.0:
			_suspicion = 0.99
			if donne_l_alerte and _joueur_chez_lui():
				_surprendre(true)
			elif not _civil_a_vu:
				_civil_a_vu = true
				if vers.length() <= distance_surprise and _civil_prevenu <= 0.0:
					_surprendre()
	# Chrono : temps écoulé depuis que la jauge a quitté 0.
	if avant <= 0.0 and _suspicion > 0.0:
		_depart_jauge_ms = Time.get_ticks_msec()
	var temps_jauge := (Time.get_ticks_msec() - _depart_jauge_ms) / 1000.0
	# Journal : la jauge de méfiance, 4 fois par seconde tant qu'elle bouge.
	if (_suspicion > 0.0 or avant > 0.0) and not tenue:
		_temps_journal_jauge += delta
		var vient_de_finir := _suspicion <= 0.0 and avant > 0.0
		if _temps_journal_jauge >= 0.25 or vient_de_finir or _suspicion >= 1.0:
			var vitesse_jauge := (_suspicion - avant) / maxf(delta, 0.0001) * 100.0
			print("[%s] jauge %3d %% (%+.0f %%/s) depuis %.2f s%s %s" % [name, roundi(_suspicion * 100.0), vitesse_jauge, temps_jauge, (" VERIFIE" if _suspicion >= seuil_verification and seuil_verification < 1.0 else (" REGARDE" if _suspicion >= seuil_regard and seuil_regard < 1.0 else "")), detail])
			if _suspicion >= 1.0:
				print("[%s] ALERTE : 100 %% atteint en %.2f s" % [name, temps_jauge])
			_temps_journal_jauge = 0.0
	else:
		_temps_journal_jauge = 0.25
	if _suspicion >= 1.0:
		_etre_alerte()
	_mettre_a_jour_signal()


# Civil : il sursaute, s'arrête et regarde le joueur quelques secondes, puis reprend sa vie.
func _surprendre(force := false) -> void:
	if _surprise_verrouillee and not force:
		return
	_surprise_verrouillee = true
	_oubli_surprise = DUREE_OUBLI_SURPRISE
	_surprise_restante = duree_surprise
	_revu = 0.0
	_calme_jusqua_ms = Time.get_ticks_msec() + int((duree_surprise + 5.0) * 1000.0)
	# Un habitant reste sur ses gardes : il ne se laisse pas surprendre deux fois sans réagir.
	if donne_l_alerte:
		_calme_jusqua_ms = Time.get_ticks_msec()
		_dort = false
	_suspicion = 0.0
	_civil_a_vu = false
	if _joueur != null and is_instance_valid(_joueur):
		_point_regard = _joueur.global_position
	_mettre_a_jour_signal()


# --- Fuite (civil) ---

# Le civil frappé s'enfuit. S'il voit un garde, il court vers lui pour l'alerter ; sinon il s'éloigne du joueur.
func _commencer_fuite() -> void:
	if _fuite:
		return
	_fuite = true
	_en_dialogue = false
	_surprise_restante = 0.0
	_suspicion = 0.0
	_fuite_loin = 0.0
	_fuite_recalcul = 0.0
	_fuite_but_ok = false
	_fuite_garde_attente = 0.0
	_fuite_coince = 0.0
	_fuite_pos_attente = 0.0
	_a_prevenu = false
	_garde_vise = null
	_course_temps = 0.0
	_apres_alerte = 0.0
	if donne_l_alerte:
		if _joueur != null and is_instance_valid(_joueur):
			_voleur_vu = _joueur.global_position
		_crier()
	_mettre_a_jour_signal()


# --- Alerte donnée par un habitant ---

# Il regarde le joueur entré chez lui. D'abord il lui dit de partir, puis il menace, puis il crie.
# Renvoie vrai quand il vient de donner l'alerte.
func _surveiller_l_intrus(vers: Vector3, delta: float) -> bool:
	if not _joueur_chez_lui():
		# Le joueur est parti : il se calme vite.
		_surprise_restante = minf(_surprise_restante, 1.0)
		return false
	if not _voit_le_joueur(vers):
		return false
	_surprise_restante = maxf(_surprise_restante, 2.0)
	_voleur_vu = _joueur.global_position
	_revu += delta
	if _averti < 0.0:
		# Un court instant de surprise, puis il parle.
		if _revu >= 0.5:
			_averti = 0.0
			_sorti = false
			_menace = false
			_temps_sous_yeux = 0.0
			_dire(PHRASES_PARTIR.pick_random())
		return false
	_temps_sous_yeux += delta
	# Averti, il est revenu, ou il traîne encore là : plus de deuxième chance.
	var deja_dit := _sorti or _averti > DUREE_POUR_SORTIR
	if (deja_dit and _revu >= 1.0 and _revu < _averti - 0.5) or _temps_sous_yeux >= delai_depart:
		_dire(PHRASES_ENCORE.pick_random() if deja_dit and _revu < _averti - 0.5 else "À la garde !")
		_commencer_fuite()
		return true
	if not _menace and _temps_sous_yeux >= delai_depart * 0.5:
		_menace = true
		_dire(PHRASES_MENACE.pick_random())
	return false


func _oublier_l_intrus() -> void:
	_averti = -1.0
	_sorti = false
	_menace = false
	_temps_sous_yeux = 0.0


# Appelé quand le joueur vole (il ouvre un meuble, prend un objet, fait une poche) : s'il le voit faire, il crie tout de suite.
func voir_voler() -> void:
	if not donne_l_alerte or not _est_civil() or _etat == Etat.MORT or _fuite or _dort or not _joueur_chez_lui():
		return
	var vers := _joueur.global_position - global_position
	vers.y = 0.0
	if not _voit_le_joueur(vers):
		return
	_dire(PHRASES_VOLEUR.pick_random())
	_commencer_fuite()


# Sa phrase s'affiche en bas de l'écran, même si le joueur lui tourne le dos.
func _dire(phrase: String) -> void:
	if _joueur != null and _joueur.has_method(&"annoncer"):
		_joueur.call(&"annoncer", "%s : « %s »" % [nom_pnj, phrase])


# Le joueur est-il dans son logis, au même étage ou presque ? (Sans logis réglé : tout près de lui.)
func _joueur_chez_lui() -> bool:
	return _joueur_dans_le_logis() and absf(_joueur.global_position.y - global_position.y) <= 4.0


func _joueur_dans_le_logis() -> bool:
	if _joueur == null or not is_instance_valid(_joueur):
		return false
	var ecart := _joueur.global_position - global_position
	if logis_taille == Vector2.ZERO:
		return ecart.length() <= distance_surprise
	var local := (_joueur.global_position - logis_centre).rotated(Vector3.UP, -logis_angle)
	return absf(local.x) <= logis_taille.x * 0.5 and absf(local.z) <= logis_taille.y * 0.5


func _crier() -> void:
	_cri_ms = Time.get_ticks_msec()
	_bruit_ennemi(rayon_cri_civil, "À la garde !")


# Le garde qu'il peut rejoindre le plus vite à pied, sans passer tout près du joueur. Il n'a pas besoin de le voir : il connaît son quartier.
func _trouver_garde_a_pied() -> Node3D:
	var carte := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(carte) == 0:
		return null
	var candidats: Array[Node3D] = []
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not (autre is Node3D) or not autre.has_method(&"appeler") or not autre.call(&"est_vivant") or autre.call(&"_est_civil"):
			continue
		if (autre as Node3D).global_position.distance_to(global_position) <= distance_course_garde:
			candidats.append(autre)
	candidats.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
	var meilleur: Node3D = null
	var meilleure_longueur := distance_course_garde * 1.6
	for garde in candidats.slice(0, 8):
		if garde.global_position.distance_to(global_position) >= meilleure_longueur:
			break
		var chemin := NavigationServer3D.map_get_path(carte, depart, garde.global_position + Vector3.DOWN * 0.9, true)
		if chemin.is_empty() or chemin[-1].distance_to(garde.global_position + Vector3.DOWN * 0.9) > 2.0:
			continue
		var longueur := 0.0
		var libre := true
		for i in range(1, chemin.size()):
			longueur += chemin[i].distance_to(chemin[i - 1])
			if _joueur != null and is_instance_valid(_joueur) and longueur < 25.0:
				var pieds := _joueur.global_position + Vector3.DOWN * 0.9
				if Geometry3D.get_closest_point_to_segment(pieds, chemin[i - 1], chemin[i]).distance_to(pieds) < 1.6:
					libre = false
					break
		if libre and longueur < meilleure_longueur:
			meilleur = garde
			meilleure_longueur = longueur
	return meilleur


# Garde : un habitant vient de lui dire où il a vu le voleur. Il y court et il cherche, mais il doit le repérer lui-même.
func appeler(point: Vector3) -> void:
	if _etat == Etat.MORT or _repere or _est_civil():
		return
	print("[%s] appelé par un habitant : il va voir à %.0f m" % [name, global_position.distance_to(point)])
	_dort = false
	_appele = true
	_suspicion = jauge_depart_recherche
	_recherche = true
	_enquete = 1
	_enquete_cible = point
	_temps_enquete = 0.0
	_mettre_a_jour_signal()


# L'habitant est arrivé près du garde : il l'envoie chez lui, avec les gardes tout proches.
func _prevenir(garde: Node3D) -> void:
	_cri_ms = Time.get_ticks_msec()
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre is Node3D and autre.has_method(&"appeler") \
				and (autre == garde or (autre as Node3D).global_position.distance_to(garde.global_position) < 10.0):
			autre.call(&"appeler", _voleur_vu)


func _fuir(vers: Vector3, delta: float) -> void:
	_ralentissement = 1.0
	if donne_l_alerte:
		_course_temps += delta
		# Il a prévenu un garde : il reste là un moment, puis il rentre chez lui.
		if _apres_alerte > 0.0 and vers.length() > distance_relance_fuite:
			_apres_alerte -= delta
			if _apres_alerte <= 0.0:
				_fuite = false
				_oublier_l_intrus()
				_calme_jusqua_ms = Time.get_ticks_msec() + 3000
				_mettre_a_jour_signal()
			_arreter()
			_deplacer(delta)
			return
		if not _a_prevenu:
			if _voit_le_joueur(vers):
				_voleur_vu = _joueur.global_position
			# Tant qu'il n'a trouvé personne, il continue d'appeler.
			if Time.get_ticks_msec() - _cri_ms > 4000:
				_crier()
			if _course_temps > 60.0:
				_a_prevenu = true
				_garde_vise = null
				_fuite_but_ok = false
	# Il se calme quand le joueur est loin depuis un moment.
	if vers.length() > DISTANCE_FIN_FUITE and not (donne_l_alerte and _garde_vise != null):
		_fuite_loin += delta
		if _fuite_loin >= DUREE_FIN_FUITE:
			_fuite = false
			_oublier_l_intrus()
			_garde_vise = null
			_arreter()
			_deplacer(delta)
			_mettre_a_jour_signal()
			return
	else:
		_fuite_loin = 0.0
	_fuite_recalcul = maxf(_fuite_recalcul - delta, 0.0)
	_fuite_garde_attente = maxf(_fuite_garde_attente - delta, 0.0)
	_fuite_coince = maxf(_fuite_coince - delta, 0.0)
	# Vraiment coincé : il veut courir mais il est presque à l'arrêt (mur, coin) depuis un moment, et le joueur est près.
	var vitesse_reelle := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if _fuite_but_ok and vitesse_reelle < 0.5 and vers.length() < distance_relance_fuite:
		_fuite_pos_attente += delta
	else:
		_fuite_pos_attente = 0.0
	if _fuite_pos_attente >= 0.8 and _fuite_coince <= 0.0 and _garde_vise == null:
		_fuite_pos_attente = 0.0
		_filer_derriere_le_joueur(vers)
	# Tant qu'il n'a pas prévenu de garde, il regarde de temps en temps s'il en voit un.
	if not _a_prevenu and _garde_vise == null and _fuite_garde_attente <= 0.0:
		_fuite_garde_attente = 1.0
		var garde := _trouver_garde_a_pied() if donne_l_alerte else _trouver_garde()
		if garde != null:
			_garde_vise = garde
			_fuite_but_ok = true
	if _garde_vise != null:
		if is_instance_valid(_garde_vise) and _garde_vise.call(&"est_vivant"):
			_fuite_but = _garde_vise.global_position
			var ecart := _fuite_but - global_position
			ecart.y = 0.0
			# Arrivé près du garde : il lui donne l'alerte, puis continue de fuir le joueur.
			if ecart.length() <= DISTANCE_PREVENIR and absf(_fuite_but.y - global_position.y) < 2.0:
				_a_prevenu = true
				if donne_l_alerte:
					_prevenir(_garde_vise)
					_apres_alerte = 12.0
				else:
					_garde_vise.call(&"_etre_alerte")
				_garde_vise = null
				_fuite_but_ok = false
		else:
			_garde_vise = null
			_fuite_but_ok = false
	elif _fuite_but_ok and _fuite_recalcul <= 0.0 and _fuite_coince <= 0.0:
		# Le joueur est trop près, ou devant lui : nouveau point de fuite.
		var distance_joueur := vers.length()
		var vers_but := _fuite_but - global_position
		vers_but.y = 0.0
		# Son but doit toujours l'éloigner du joueur : si le joueur approche et que le but n'est plus nettement
		# du côté opposé (ou que le joueur est devant lui), il en tire tout de suite un autre.
		if distance_joueur < distance_relance_fuite * 2.0 and distance_joueur > 0.1 and vers_but.length() > 0.1:
			var oppose := vers_but.normalized().dot(vers.normalized())
			var limite := -0.3 if distance_joueur < distance_relance_fuite else 0.0
			if oppose > limite:
				_fuite_but_ok = false
	if not _fuite_but_ok and _garde_vise == null and _fuite_recalcul <= 0.0 and _fuite_coince <= 0.0:
		_fuite_recalcul = 0.3
		_choisir_point_de_fuite(vers)
	# Arrivé à son but : il en tirera un nouveau.
	if aller_vers(_fuite_but, vitesse_fuite, delta) and _garde_vise == null:
		_fuite_but_ok = false
		_fuite_coince = 0.0
	_deplacer(delta)


# Le garde vivant le plus proche qu'il voit (sans mur entre les deux).
func _trouver_garde() -> Node3D:
	var meilleur: Node3D = null
	var meilleure_distance := distance_fuite_garde
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not (autre is Node3D) or not autre.has_method(&"est_vivant") or not autre.call(&"est_vivant"):
			continue
		if autre.has_method(&"_est_civil") and autre.call(&"_est_civil"):
			continue
		var distance := (autre as Node3D).global_position.distance_to(global_position)
		if distance >= meilleure_distance:
			continue
		# Il ne court pas vers un garde qui se trouve du côté du joueur.
		if _joueur != null and is_instance_valid(_joueur):
			var vers_garde: Vector3 = (autre as Node3D).global_position - global_position
			var vers_joueur: Vector3 = _joueur.global_position - global_position
			vers_garde.y = 0.0
			vers_joueur.y = 0.0
			if vers_garde.length() > 0.1 and vers_joueur.length() > 0.1 and vers_garde.normalized().dot(vers_joueur.normalized()) > 0.3:
				continue
		var requete := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.6, 0.0), (autre as Node3D).global_position + Vector3(0.0, 0.6, 0.0))
		requete.exclude = _corps_transparents()
		if not get_world_3d().direct_space_state.intersect_ray(requete).is_empty():
			continue
		meilleur = autre
		meilleure_distance = distance
	return meilleur


# Tire des points au hasard sur la carte de marche et garde le meilleur : un point qu'il peut vraiment atteindre à pied,
# plus loin du joueur que lui, avec un chemin qui ne passe pas près du joueur.
func _choisir_point_de_fuite(vers: Vector3) -> void:
	var position_joueur := global_position - vers
	var carte := get_world_3d().navigation_map
	var carte_prete := get_tree().has_meta(&"navmesh_pret") and NavigationServer3D.map_get_iteration_id(carte) != 0
	var loin := -vers
	loin.y = 0.0
	loin = loin.normalized() if loin.length() > 0.1 else Vector3.FORWARD
	if not carte_prete:
		_fuite_but = global_position + loin * 10.0
		_fuite_but_ok = true
		return
	var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
	var ma_distance := Vector2(global_position.x - position_joueur.x, global_position.z - position_joueur.z).length()
	var meilleur_point := Vector3.ZERO
	var meilleur_score := -INF
	var trouve := false
	for essai in 16:
		# Plutôt du côté opposé au joueur, mais pas toujours : un mur peut barrer cette direction.
		var angle := randf_range(-100.0, 100.0) if essai < 12 else randf_range(-180.0, 180.0)
		var longueur := randf_range(8.0, 18.0)
		var candidat: Vector3 = global_position + loin.rotated(Vector3.UP, deg_to_rad(angle)) * longueur
		candidat = NavigationServer3D.map_get_closest_point(carte, candidat)
		var ecart := Vector2(candidat.x - position_joueur.x, candidat.z - position_joueur.z).length()
		if ecart < ma_distance + 4.0:
			continue
		var chemin := NavigationServer3D.map_get_path(carte, depart, candidat, true)
		if chemin.size() < 2 or chemin[chemin.size() - 1].distance_to(candidat) > 1.5:
			continue
		var longueur_chemin := 0.0
		var trop_pres := false
		for i in chemin.size():
			if i > 0:
				longueur_chemin += chemin[i].distance_to(chemin[i - 1])
			# Le chemin ne doit jamais le rapprocher du joueur (à 1 m près), ni passer à moins de 3 m de lui.
			var d := Vector2(chemin[i].x - position_joueur.x, chemin[i].z - position_joueur.z).length()
			if d < 3.0 or d < ma_distance - 1.0:
				trop_pres = true
		if trop_pres or longueur_chemin > 40.0:
			continue
		# Plus il est loin du joueur et plus le chemin est direct, mieux c'est.
		var score := ecart - longueur_chemin * 0.3
		if score > meilleur_score:
			meilleur_score = score
			meilleur_point = candidat
			trouve = true
	if trouve:
		_fuite_but = meilleur_point
		_fuite_but_ok = true
	else:
		# Aucun point ne l'éloigne du joueur : il fonce au plus loin dans la direction opposée.
		# (Il ne file derrière le joueur que s'il est vraiment bloqué, voir _fuir.)
		_fuite_but = NavigationServer3D.map_get_closest_point(carte, global_position + loin * 10.0)
		_fuite_but_ok = true


# Coincé (coin, impasse) : il passe à côté du joueur et file dans la direction qui est derrière lui.
func _filer_derriere_le_joueur(vers: Vector3) -> void:
	var carte := get_world_3d().navigation_map
	var carte_prete := get_tree().has_meta(&"navmesh_pret") and NavigationServer3D.map_get_iteration_id(carte) != 0
	var direction := vers
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.1 else Vector3.FORWARD
	var derriere: Vector3 = global_position + vers + direction * 8.0
	derriere.y = global_position.y
	if carte_prete:
		derriere = NavigationServer3D.map_get_closest_point(carte, derriere)
	_fuite_but = derriere
	_fuite_but_ok = true
	_fuite_coince = 3.0


func _etre_alerte() -> void:
	# Un civil touché ne donne pas l'alerte : il sursaute et regarde le joueur (la fuite viendra plus tard).
	if _est_civil():
		_maltraite = true
		_commencer_fuite()
		return
	if not _repere:
		_bruit_ennemi(rayon_cri_alerte, "cri d'alerte")
	_repere = true
	_appele = false
	_temps_signal_alerte = 0.0
	_dort = false
	_enquete = 0
	_recherche = false
	_temps_sans_voir = 0.0
	_trace.clear()
	_trace_suivie.clear()
	_suit_trace = false
	_temps_fin_trace = 0.0
	if _joueur != null and is_instance_valid(_joueur):
		_dernier_point_vu = _joueur.global_position
	_suspicion = 1.0
	_alerte_sans_voir = false
	_arrive_au_point = false
	_arrivee_signalee = false
	_estimation_ms = -100000
	_destination_grappin_ms = -100000
	_mettre_a_jour_signal()


# Journal de l'alerte : quand il ne voit plus le joueur, l'alerte "descend" de 100 % à 0 %.
# À 0 % il perd le joueur et repasse en méfiance (il cherche). Il la regagne d'un coup s'il le revoit.
func _journaliser_alerte(voit: bool, delta: float) -> void:
	if voit:
		if _alerte_sans_voir:
			_alerte_sans_voir = false
			print("[%s] alerte : revoit le joueur après %.2f s, l'alerte remonte à 100 %%" % [name, (Time.get_ticks_msec() - _depart_sans_voir_ms) / 1000.0])
		return
	if not _alerte_sans_voir:
		_alerte_sans_voir = true
		_depart_sans_voir_ms = Time.get_ticks_msec()
		_temps_journal_alerte = 0.25
		_alerte_pct_prec = 100.0
		_arrive_au_point = false
		_arrivee_signalee = false
		print("[%s] alerte : ne voit plus le joueur" % name)
	_temps_journal_alerte += delta
	if _temps_journal_alerte < 0.25:
		return
	var avancement := maxf(_temps_fin_trace / maxf(delai_perte_joueur, 0.01), \
			_temps_sans_voir / maxf(delai_perte_joueur + duree_trace * 2.0 + 4.0, 0.01))
	var pct := (1.0 - clampf(avancement, 0.0, 1.0)) * 100.0
	var vitesse_alerte := (pct - _alerte_pct_prec) / maxf(_temps_journal_alerte, 0.0001)
	if _arrive_au_point and not _arrivee_signalee:
		_arrivee_signalee = true
		print("[%s] alerte : arrivé au point après %.2f s de trajet, il cherche sur place" % [name, (Time.get_ticks_msec() - _depart_sans_voir_ms) / 1000.0])
	var phase := "suit la trace (%d points restants)" % _trace_suivie.size() if not _trace_suivie.is_empty() \
			else ("cherche sur place (%.1f / %.1f s)" % [_temps_fin_trace, delai_perte_joueur] if _arrive_au_point \
			else "en route vers le dernier point vu")
	print("[%s] alerte %3d %% (%+.0f %%/s) sans voir depuis %.2f s | %s" % [name, roundi(pct), vitesse_alerte, (Time.get_ticks_msec() - _depart_sans_voir_ms) / 1000.0, phase])
	_alerte_pct_prec = pct
	_temps_journal_alerte = 0.0


# Il a perdu le joueur : il repasse en "méfiant" et va chercher au dernier endroit où il l'a vu.
# Distance à laquelle il devine le joueur, même sans le voir (un souffle, un pas). Plus courte si le joueur est accroupi.
# Le joueur est-il assez près pour être deviné sans être vu ? La distance compte aussi la hauteur :
# un joueur perché au dessus de lui n'est pas « senti » comme s'il était au même niveau.
func _joueur_tout_pres() -> bool:
	if _joueur == null or not is_instance_valid(_joueur):
		return false
	return (_joueur.global_position - global_position).length() < _rayon_sixieme_sens()


func _rayon_sixieme_sens() -> float:
	var rayon := rayon_sixieme_sens
	if _joueur != null and _joueur.get(&"_accroupi") == true:
		rayon *= facteur_sixieme_sens_accroupi
	return rayon


# Tant qu'il voit le joueur (alerté), il note sa position à intervalles réguliers : c'est sa trace.
func _noter_trace(delta: float) -> void:
	if duree_trace <= 0.0 or _joueur == null:
		return
	_temps_trace += delta
	if _temps_trace < 0.2:
		return
	_temps_trace = 0.0
	_trace.append(_joueur.global_position)
	while _trace.size() > int(duree_trace / 0.2):
		_trace.pop_front()


# Il vient de perdre le joueur de vue : il suivra sa trace, à partir du point de la trace le plus proche de lui.
func _commencer_a_suivre_la_trace() -> void:
	_suit_trace = true
	_temps_fin_trace = 0.0
	_trace_suivie.clear()
	_estimer_destination()
	if _trace.is_empty():
		return
	var plus_proche := 0
	var meilleure := INF
	for i in _trace.size():
		var ecart := _trace[i] - global_position
		ecart.y = 0.0
		if ecart.length() < meilleure:
			meilleure = ecart.length()
			plus_proche = i
	for i in range(plus_proche + 1, _trace.size()):
		_trace_suivie.append(_trace[i])
	_trace.clear()


# Appelé par le joueur quand il tire son grappin. Alerté et le voyant, il retient où la corde s'accroche.
# Alerté sans le voir mais à portée du bruit, il sait au moins d'où le bruit est parti.
func reperer_grappin(source: Vector3, destination: Vector3, rayon: float) -> void:
	if _etat == Etat.MORT or not _repere or not anticipation:
		return
	if _voyait_joueur:
		_destination_grappin = destination
		_destination_grappin_ms = Time.get_ticks_msec()
	elif global_position.distance_to(source) <= rayon:
		_dernier_point_vu = source
		print("[%s] alerte : entend le grappin, il va voir d'où ça vient" % name)


# Il vient de perdre le joueur de vue : il devine où il est allé (grappin vu, ou direction de course).
func _estimer_destination() -> void:
	if not anticipation or _joueur == null:
		return
	# Il vient d'estimer : si le joueur ressort un instant de sa vue puis disparaît, il garde cette estimation.
	if Time.get_ticks_msec() - _estimation_ms < 2500:
		_dernier_point_vu = _estimation
		if _estimation_grappin:
			_trace.clear()
		return
	var cible := Vector3.ZERO
	var origine := ""
	if Time.get_ticks_msec() - _destination_grappin_ms < 6000:
		cible = _destination_grappin
		origine = "grappin"
		_trace.clear()
	else:
		var v := Vector3(_vitesse_vue.x, 0.0, _vitesse_vue.z)
		if v.length() >= 2.0:
			cible = _dernier_point_vu + v.normalized() * minf(v.length() * duree_anticipation, 8.0)
			origine = "course"
			# La direction de course est coupée par le premier mur : le joueur n'a pas pu passer à travers.
			var requete := PhysicsRayQueryParameters3D.create(_dernier_point_vu + Vector3(0.0, 0.6, 0.0), cible + Vector3(0.0, 0.6, 0.0))
			requete.exclude = _corps_transparents()
			var impact := get_world_3d().direct_space_state.intersect_ray(requete)
			if not impact.is_empty() and impact["collider"] != _joueur:
				var arret: Vector3 = impact["position"]
				cible = Vector3(arret.x, _dernier_point_vu.y, arret.z) - v.normalized() * 0.6
	_destination_grappin_ms = -100000
	if origine == "":
		return
	if marge_anticipation > 0.0:
		var angle := randf() * TAU
		var rayon := sqrt(randf()) * marge_anticipation
		cible += Vector3(cos(angle) * rayon, 0.0, sin(angle) * rayon)
	print("[%s] alerte : devine la destination du joueur (%s), à %.1f m du dernier point vu" % [name, origine, cible.distance_to(_dernier_point_vu)])
	_dernier_point_vu = cible
	_estimation = cible
	_estimation_grappin = origine == "grappin"
	_estimation_ms = Time.get_ticks_msec()


func _perdre_le_joueur() -> void:
	print("[%s] ALERTE FINIE : %.2f s sans voir le joueur, il repasse en méfiance et cherche" % [name, (Time.get_ticks_msec() - _depart_sans_voir_ms) / 1000.0])
	_alerte_sans_voir = false
	_repere = false
	_suspicion = jauge_depart_recherche
	_recherche = true
	_enquete = 1
	_enquete_cible = _dernier_point_vu
	_temps_enquete = 0.0
	_mettre_a_jour_signal()


func _mettre_a_jour_signal() -> void:
	_mettre_a_jour_cone()
	_rafraichir_icone()


# Icône au-dessus de la tête : rien sous le seuil de regard, "?" jaune au regard, "?!" orange à la vérification,
# "!" rouge à l'alerte (affiché un moment seulement). La recherche garde son "?" orange.
func _rafraichir_icone() -> void:
	var texte := ""
	var couleur := Color(1.0, 0.85, 0.2, 1.0)
	if _etat == Etat.MORT:
		texte = ""
	elif _est_civil():
		# Un civil n'affiche un signe que lorsqu'il est surpris ; sinon il regarde le joueur tranquillement.
		if _fuite and _apres_alerte <= 0.0:
			texte = "À la garde !" if Time.get_ticks_msec() - _cri_ms < 1800 else "!"
			couleur = Color(1.0, 0.2, 0.15)
		elif _surprise_restante > 0.0:
			texte = "?!"
			couleur = Color(1.0, 0.55, 0.15, 1.0)
	elif _repere:
		if duree_affichage_alerte <= 0.0 or _temps_signal_alerte < duree_affichage_alerte:
			texte = "!"
			couleur = Color(1.0, 0.2, 0.15)
	elif _recherche and _enquete != 0:
		texte = "?"
		couleur = Color(1.0, 0.55, 0.15, 1.0)
	elif _suspicion >= seuil_verification and seuil_verification < 1.0:
		texte = "?!"
		couleur = Color(1.0, 0.55, 0.15, 1.0)
	elif _suspicion >= seuil_regard and seuil_regard < 1.0:
		texte = "?"
	elif _dort and _pose > 0.5:
		texte = "z z"
		couleur = Color(0.6, 0.7, 1.0, 1.0)
	elif _enquete != 0:
		texte = "?"
	# Derrière un mur depuis trop longtemps : l'icône disparaît (elle revient avec un nouvel état ou une vue dégagée).
	if texte != "" and duree_icone_derriere_mur > 0.0:
		var maintenant := Time.get_ticks_msec()
		var derriere_mur := _derriere_un_mur()
		if texte != _texte_icone_precedent:
			_derriere_mur_depuis_ms = maintenant if derriere_mur else -1
		elif not derriere_mur:
			_derriere_mur_depuis_ms = -1
		elif _derriere_mur_depuis_ms < 0:
			_derriere_mur_depuis_ms = maintenant
		if derriere_mur and _derriere_mur_depuis_ms >= 0 and maintenant - _derriere_mur_depuis_ms > int(duree_icone_derriere_mur * 1000.0):
			_texte_icone_precedent = texte
			texte = ""
		else:
			_texte_icone_precedent = texte
	else:
		_texte_icone_precedent = texte
		_derriere_mur_depuis_ms = -1
	_signal.visible = texte != ""
	if texte != "":
		_signal.text = texte
		_signal.modulate = couleur
		_signal.no_depth_test = icone_a_travers_murs and texte != "z z"
	_mettre_a_jour_icone_bord("!" if texte == "À la garde !" else texte, couleur)


# Vrai si un mur se trouve entre la caméra du joueur et la tête de l'ennemi (les ennemis ne comptent pas).
func _derriere_un_mur() -> bool:
	if Engine.is_editor_hint():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var requete := PhysicsRayQueryParameters3D.create(camera.global_position, _signal.global_position)
	var exclus := _corps_transparents()
	if _joueur != null and is_instance_valid(_joueur) and _joueur is CollisionObject3D:
		exclus.append((_joueur as CollisionObject3D).get_rid())
	requete.exclude = exclus
	return not get_world_3d().direct_space_state.intersect_ray(requete).is_empty()


func _mettre_a_jour_icone_bord(texte: String, couleur: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	if not icone_sur_les_bords or texte == "" or texte == "z z" or camera == null:
		_bord_label.visible = false
		_bord_fleche.visible = false
		_bord_fleche_fond.visible = false
		return
	var taille: Vector2 = get_viewport().get_visible_rect().size
	var centre: Vector2 = taille * 0.5
	var marge := 85.0
	var point: Vector3 = _signal.global_position
	var derriere := camera.is_position_behind(point)
	var ecran: Vector2 = camera.unproject_position(point)
	if not derriere and Rect2(Vector2(marge, marge), taille - Vector2(marge, marge) * 2.0).has_point(ecran):
		_bord_label.visible = false
		_bord_fleche.visible = false
		_bord_fleche_fond.visible = false
		return
	var dir: Vector2 = ecran - centre
	if derriere:
		dir = -dir
	if dir.length() < 1.0:
		dir = Vector2(0.0, 1.0)
	var facteur := minf((centre.x - marge) / maxf(absf(dir.x), 0.001), (centre.y - marge) / maxf(absf(dir.y), 0.001))
	var place: Vector2 = centre + dir * facteur
	_bord_label.text = texte
	_bord_label.add_theme_color_override("font_color", couleur)
	_bord_label.position = place - _bord_label.size * 0.5
	_bord_label.visible = true
	var pos_fleche: Vector2 = place + dir.normalized() * 36.0
	for f in [_bord_fleche, _bord_fleche_fond]:
		var fleche: Polygon2D = f
		fleche.position = pos_fleche
		fleche.rotation = dir.angle()
		fleche.visible = true
	_bord_fleche.color = couleur


# Rien ne bloque sa route en ligne droite (un coin de mur, une caisse) ? Testé avec trois traits, au milieu et de chaque côté de son corps.
func _ligne_libre_vers(cible: Vector3) -> bool:
	var plat := Vector3(cible.x - global_position.x, 0.0, cible.z - global_position.z)
	if plat.length() < 0.1:
		return true
	var cote := plat.normalized().cross(Vector3.UP) * 0.4
	var espace := get_world_3d().direct_space_state
	var exclus := _corps_transparents()
	for decalage in [-1.0, 0.0, 1.0]:
		var depart: Vector3 = global_position + cote * float(decalage)
		var arrivee: Vector3 = Vector3(cible.x, global_position.y, cible.z) + cote * float(decalage)
		var requete := PhysicsRayQueryParameters3D.create(depart, arrivee)
		requete.exclude = exclus
		var impact := espace.intersect_ray(requete)
		if not impact.is_empty() and impact["collider"] != _joueur:
			return false
	return true


func _marcher(vers: Vector3, delta: float) -> void:
	var distance := vers.length()
	if _joueur == null or distance > portee_vision:
		_arreter()
		return

	# Il se tourne vers le joueur.
	rotation.y = lerp_angle(rotation.y, atan2(-vers.x, -vers.z), vitesse_rotation * delta)

	# Il ne frappe et ne garde le contact que s'il a une ligne libre sur le joueur (pas de coup à travers un coin de mur).
	var ligne_libre := _ligne_libre_vers(_joueur.global_position)
	if distance > distance_attaque or not ligne_libre:
		# Il suit le chemin de la carte de marche (en ligne droite quand rien n'est sur sa route).
		# Sans ligne libre sur le joueur, il vise le joueur lui-même (pas son point d'encerclement, qui peut être dans un mur).
		var but_vise := _point_encerclement() if encerclement and ligne_libre else _joueur.global_position
		# De près, il va droit sur son point : le chemin de la carte de marche a des bords qui le font zigzaguer.
		var but := but_vise if distance < 3.0 and ligne_libre and _ligne_libre_vers(but_vise) else _prochaine_etape(but_vise)
		var vers_but := but - global_position
		vers_but.y = 0.0
		var direction := vers_but.normalized() if vers_but.length() > 0.05 else vers / distance
		# Il s'écarte des autres ennemis en chasse pour ne pas former un paquet.
		var ecart_securite := _ecart_de_securite()
		if ecart_securite != Vector3.ZERO:
			var melange := direction + ecart_securite
			if melange.length() > 0.1:
				direction = melange.normalized()
		# Loin il court, puis il ralentit en douceur en approchant du joueur.
		var approche := clampf((distance - distance_attaque) / maxf(distance_ralentissement - distance_attaque, 0.1), 0.0, 1.0)
		var vitesse_course_ennemi := lerpf(vitesse_marche, vitesse_poursuite, smoothstep(0.0, 1.0, approche))
		velocity.x = lerpf(velocity.x, direction.x * vitesse_course_ennemi, minf(12.0 * delta, 1.0))
		velocity.z = lerpf(velocity.z, direction.z * vitesse_course_ennemi, minf(12.0 * delta, 1.0))
	else:
		# À portée : il ne s'arrête pas net. Il garde le contact en suivant doucement un joueur qui recule
		# (vitesse proportionnelle à l'écart, donc pas de saccades entre « avance » et « stop »).
		var vers_plat := Vector3(vers.x, 0.0, vers.z)
		var direction_contact := vers_plat.normalized() if vers_plat.length() > 0.001 else Vector3.ZERO
		var vitesse_contact := clampf((vers_plat.length() - distance_attaque * 0.8) * 4.0, 0.0, vitesse_marche)
		velocity.x = lerpf(velocity.x, direction_contact.x * vitesse_contact, minf(12.0 * delta, 1.0))
		velocity.z = lerpf(velocity.z, direction_contact.z * vitesse_contact, minf(12.0 * delta, 1.0))
		# Délai entre deux coups : il reste face au joueur sans frapper.
		if _attente_attaque > 0.0:
			return
		# Il ne lève pas le bras si le joueur est trop haut ou trop bas pour être touché.
		if absf(_joueur.global_position.y - global_position.y) > portee_verticale:
			return
		# Il ne lève le bras que s'il fait face au joueur.
		var avant := -global_transform.basis.z
		avant.y = 0.0
		if avant.normalized().dot(vers / maxf(distance, 0.001)) >= cos(deg_to_rad(angle_attaque)):
			_changer_etat(Etat.ELAN)


# Pousse l'ennemi loin des autres ennemis en chasse trop proches (plus ils sont près, plus la poussée est forte).
func _ecart_de_securite() -> Vector3:
	if distance_securite <= 0.0:
		return Vector3.ZERO
	var poussee := Vector3.ZERO
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not is_instance_valid(autre) or not autre.has_method(&"est_en_chasse"):
			continue
		if not autre.call(&"est_en_chasse"):
			continue
		var depuis: Vector3 = global_position - autre.global_position
		if absf(depuis.y) > 2.0:
			continue
		depuis.y = 0.0
		var d := depuis.length()
		if d >= distance_securite:
			continue
		if d < 0.05:
			# Pile au même endroit : chacun part d'un côté différent.
			depuis = global_transform.basis.x * (1.0 if get_instance_id() % 2 == 0 else -1.0)
			d = 0.05
		poussee += depuis.normalized() * (1.0 - d / distance_securite) * 1.5
	return poussee


# Un ennemi en pleine chasse (joueur repéré, vivant) : sert aux autres ennemis pour se répartir autour du joueur.
func est_en_chasse() -> bool:
	return _repere and _etat != Etat.MORT


# Point où il vise pour te rejoindre : sur un cercle autour du joueur, à un angle écarté de celui du voisin
# en chasse le plus proche (à deux : on cherche à être de part et d'autre, à trois : à 120 degrés...).
# Si aucun autre n'est en chasse, c'est simplement le côté d'où il vient.
func _point_encerclement() -> Vector3:
	var joueur_pos := _joueur.global_position
	var moi := global_position - joueur_pos
	moi.y = 0.0
	if moi.length() < 0.05:
		return joueur_pos
	var mon_angle := atan2(moi.x, moi.z)
	var voisins: Array[float] = []
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre == self or not is_instance_valid(autre) or not autre.has_method(&"est_en_chasse"):
			continue
		if not autre.call(&"est_en_chasse"):
			continue
		var decalage: Vector3 = autre.global_position - joueur_pos
		decalage.y = 0.0
		if decalage.length() > 15.0 or decalage.length() < 0.05:
			continue
		voisins.append(atan2(decalage.x, decalage.z))
	var angle_voulu := mon_angle
	if not voisins.is_empty():
		var espacement := minf(TAU / float(voisins.size() + 1), deg_to_rad(120.0))
		var plus_proche: float = voisins[0]
		for angle_voisin in voisins:
			if absf(angle_difference(mon_angle, angle_voisin)) < absf(angle_difference(mon_angle, plus_proche)):
				plus_proche = angle_voisin
		var ecart := angle_difference(plus_proche, mon_angle)
		if absf(ecart) < espacement:
			var sens := 1.0 if ecart >= 0.0 else -1.0
			if absf(ecart) < 0.05:
				sens = 1.0 if get_instance_id() % 2 == 0 else -1.0
			angle_voulu = plus_proche + sens * espacement
	var rayon := distance_attaque * 0.9
	return joueur_pos + Vector3(sin(angle_voulu), 0.0, cos(angle_voulu)) * rayon


# --- Joueur hors d'atteinte (en hauteur) : il tire à l'arbalète ---

# Le joueur est-il hors d'atteinte à pied ? Test toutes les 0,4 s sur la carte de marche : le chemin le plus proche
# ne mène pas sous lui, ou le sol atteignable est bien plus bas que ses pieds. Le passage au tir n'a lieu
# qu'après "Delai Inaccessible" ; le retour à la chasse au corps à corps est immédiat.
func _mettre_a_jour_inaccessible(delta: float) -> void:
	var maintenant := Time.get_ticks_msec()
	if tir_a_distance and _joueur != null and maintenant - _test_inacc_ms >= 400 \
			and get_tree().has_meta(&"navmesh_pret") \
			and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) != 0:
		_test_inacc_ms = maintenant
		var carte := get_world_3d().navigation_map
		var cible := _joueur.global_position
		var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
		var arrivee := NavigationServer3D.map_get_closest_point_to_segment(carte, cible + Vector3.UP * 0.3, cible + Vector3.DOWN * 1.4)
		var chemin := NavigationServer3D.map_get_path(carte, depart, arrivee, true)
		_inacc_brut = false
		_inacc_conduit = false
		if not chemin.is_empty():
			var fin := chemin[chemin.size() - 1]
			var ecart_h := Vector2(fin.x - cible.x, fin.z - cible.z).length()
			var ecart_v := (cible.y - 0.9) - fin.y
			_inacc_conduit = ecart_h > ecart_conduit and ecart_v <= hauteur_inaccessible
			_inacc_brut = ecart_h > 2.0 or ecart_v > hauteur_inaccessible or _inacc_conduit
	elif not tir_a_distance:
		_inacc_brut = false
		_inacc_conduit = false
	if _inacc_brut:
		_inacc_depuis += delta
	else:
		_inacc_depuis = 0.0
	var nouveau := _inacc_brut and _inacc_depuis >= delai_inaccessible
	if nouveau != _inaccessible:
		_inaccessible = nouveau
		if nouveau:
			print("[%s] tir : le joueur est hors d'atteinte (%s), il passe au tir à distance" % [name, "dans un conduit trop étroit" if _inacc_conduit else "%.1f m plus haut" % (_joueur.global_position.y - global_position.y)])
		else:
			print("[%s] tir : le joueur est de nouveau accessible, il reprend la chasse au corps à corps" % name)
			_annuler_visee()


# Méfiant, il va vérifier le dernier endroit où il a vu le joueur. Si c'est un passage trop étroit pour lui (conduit),
# il ne va pas s'y coller : il s'arrête à 4 m, comme quand il est alerté, et regarde.
func _cible_prudente(point: Vector3) -> Vector3:
	var maintenant := Time.get_ticks_msec()
	if maintenant - _test_conduit_ms >= 400 and get_tree().has_meta(&"navmesh_pret") \
			and NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) != 0:
		_test_conduit_ms = maintenant
		var carte := get_world_3d().navigation_map
		var depart := NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4)
		var arrivee := NavigationServer3D.map_get_closest_point_to_segment(carte, point + Vector3.UP * 0.3, point + Vector3.DOWN * 1.4)
		var chemin := NavigationServer3D.map_get_path(carte, depart, arrivee, true)
		_point_en_conduit = false
		if not chemin.is_empty():
			var fin := chemin[chemin.size() - 1]
			var ecart_h := Vector2(fin.x - point.x, fin.z - point.z).length()
			var ecart_v := (point.y - 0.9) - fin.y
			_point_en_conduit = ecart_h > ecart_conduit and ecart_v <= hauteur_inaccessible
	if not _point_en_conduit:
		return point
	var depuis := global_position - point
	depuis.y = 0.0
	if depuis.length() <= 4.0:
		return global_position
	return point + depuis.normalized() * 4.0


# La tête garde le contact visuel avec le joueur quand le garde est méfiant ou alerté (dans ses limites physiques).
# Elle tourne plus vite que le corps ; au-delà de la limite, c'est le corps qui pivote (voir plus haut).
# À son poste, le corps reste dans le sens du point et seule la tête balaie (dans ses limites).
# Appelé à chaque image par le point de comportement tant que l'ennemi est à son poste.
func regarder_avec_la_tete(angle: float) -> void:
	_regard_poste = angle
	_regard_poste_actif = true


func _mettre_a_jour_tete(delta: float) -> void:
	var cible := 0.0
	var suit_joueur := false
	if _joueur != null and _etat != Etat.MORT and not _dort and _pose < 0.3 and limite_tete > 0.0 \
			and (_repere or _suspicion > 0.0 or _surprise_restante > 0.0) \
			and (not _est_civil() or _surprise_restante > 0.0 \
					or global_position.distance_to(_joueur.global_position) <= distance_regard):
		suit_joueur = true
		var point := _dernier_point_vu if _repere else _point_regard
		var vers_point := point - global_position
		vers_point.y = 0.0
		if vers_point.length() > 0.3:
			var angle := wrapf(atan2(-vers_point.x, -vers_point.z) - rotation.y, -PI, PI)
			var limite := deg_to_rad(limite_tete)
			cible = clampf(angle, -limite, limite)
			# Un civil qui n'est pas surpris ne se tord pas le cou : si le joueur est derrière lui, il ne le regarde pas.
			if _est_civil() and _surprise_restante <= 0.0 and absf(angle) > limite:
				suit_joueur = false
				cible = 0.0
	# Inclinaison : seulement s'il s'intéresse au joueur, jamais en routine (les limites de vue en hauteur restent alors celles du réglage).
	var cible_pitch := 0.0
	if suit_joueur and limite_tete_verticale > 0.0:
		var point_haut := _point_vise_joueur() if _repere else _point_regard
		var ecart_v := point_haut - (global_position + Vector3(0.0, 0.6, 0.0))
		var plat_v := Vector2(ecart_v.x, ecart_v.z).length()
		var limite_v := deg_to_rad(limite_tete_verticale)
		cible_pitch = clampf(atan2(ecart_v.y, maxf(plat_v, 0.001)), -limite_v, limite_v)
	var avant_pitch := _tete_pitch
	_tete_pitch = move_toward(_tete_pitch, cible_pitch, deg_to_rad(vitesse_tete_verticale) * delta)
	if _tete_pitch != avant_pitch:
		if _tete != null:
			_tete.rotation.x = _tete_pitch
		if _cone3 != null:
			_cone3.rotation.x = _tete_pitch
	var avant := _tete_yaw
	if not suit_joueur and _regard_poste_actif and limite_tete > 0.0:
		# Balayage tranquille de la tête, avec le même adoucissement que le pivot du corps.
		var limite_poste := deg_to_rad(limite_tete)
		_tete_yaw = lerpf(_tete_yaw, clampf(_regard_poste, -limite_poste, limite_poste), minf(2.0 * delta, 1.0))
	else:
		_tete_yaw = move_toward(_tete_yaw, cible, deg_to_rad(vitesse_tete) * delta)
	_regard_poste_actif = false
	if _tete_yaw != avant:
		if _tete != null:
			_tete.rotation.y = _tete_yaw
		for zone in [_cone, _cone2, _cone3]:
			if zone != null:
				zone.rotation.y = _tete_yaw


func _annuler_visee() -> void:
	if _vise:
		_vise = false
		_materiau.albedo_color = couleur_repos


# Distance à plat minimale pour tirer : "Distance Tir Min", et plus loin encore si le joueur est haut (angle de tir maximal).
func _distance_tir_minimale() -> float:
	var haut := maxf(_joueur.global_position.y - global_position.y, 0.0)
	return maxf(distance_tir_min, haut / tan(deg_to_rad(clampf(angle_tir_max, 20.0, 80.0))))


func _ligne_de_tir_libre(depuis: Vector3) -> bool:
	var requete := PhysicsRayQueryParameters3D.create(depuis, _point_vise_joueur())
	requete.exclude = _corps_transparents()
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	return impact.is_empty() or impact["collider"] == _joueur


# Le carreau peut-il partir de ce point (pieds de l'ennemi) et arriver sur le joueur ? On teste le bras (pas dans un mur),
# puis la vraie trajectoire du carreau, avec sa chute, par petits segments : un rebord, un coin ou un toit sur le chemin le bloque.
func _tir_libre_depuis(pied: Vector3) -> bool:
	var cible := _point_vise_joueur()
	var vers_h := Vector3(cible.x - pied.x, 0.0, cible.z - pied.z)
	if vers_h.length() < 0.1:
		return false
	vers_h = vers_h.normalized()
	var epaule := pied + Vector3(0.0, 1.3, 0.0)
	var bras := epaule + vers_h * 1.0
	var espace := get_world_3d().direct_space_state
	var exclus := _corps_transparents()
	var requete := PhysicsRayQueryParameters3D.create(epaule, bras)
	requete.exclude = exclus
	if not espace.intersect_ray(requete).is_empty():
		return false
	var temps := bras.distance_to(cible) / maxf(vitesse_tir, 1.0)
	var visee := cible + Vector3.UP * 0.5 * 9.0 * temps * temps
	var vitesse := (visee - bras).normalized() * vitesse_tir
	var pos := bras
	var dt := 0.04
	var t := 0.0
	while t < temps + 0.1:
		vitesse.y -= 9.0 * dt
		var suivant := pos + vitesse * dt
		var req := PhysicsRayQueryParameters3D.create(pos, suivant)
		req.exclude = exclus
		var impact := espace.intersect_ray(req)
		if not impact.is_empty():
			return impact["collider"] == _joueur
		pos = suivant
		t += dt
	return true


func _tirer_a_distance(vers: Vector3, delta: float) -> void:
	# Son point de visée rattrape le joueur avec retard : il tire là où tu étais, pas là où tu vas.
	if not _cible_tir_ok:
		_cible_tir = _point_vise_joueur()
		_cible_tir_ok = true
	_cible_tir = _cible_tir.move_toward(_point_vise_joueur(), vitesse_suivi_visee * delta)
	var vers_cible := _cible_tir - global_position
	vers_cible.y = 0.0
	if vers_cible.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-vers_cible.x, -vers_cible.z), vitesse_rotation * facteur_rotation_tir * delta)
	var origine := global_position + Vector3(0.0, 0.6, 0.0)
	var distance_mini := _distance_tir_minimale()
	var main := _pivot_bras.global_position + (-global_transform.basis.z) * 1.0
	var en_place := vers.length() <= portee_tir and vers.length() >= distance_mini \
			and _ligne_de_tir_libre(origine) and _ligne_de_tir_libre(main) \
			and _tir_libre_depuis(global_position - Vector3(0.0, 0.9, 0.0))
	if en_place:
		_hors_position = 0.0
		_arreter()
		if not _vise and _recharge_tir <= 0.0:
			_vise = true
			_temps_visee = 0.0
			_materiau.albedo_color = couleur_alerte
		if _vise:
			_temps_visee += delta
			# Il tire seulement quand il fait face à sa cible.
			var avant := -global_transform.basis.z
			avant.y = 0.0
			if _temps_visee >= duree_visee and vers_cible.length() > 0.1 and avant.normalized().dot(vers_cible.normalized()) > 0.9:
				_lancer_fleche()
				_vise = false
				_recharge_tir = delai_entre_tirs
				_materiau.albedo_color = couleur_repos
		return
	# Il ne peut plus tirer d'ici : il reste d'abord planté un instant (réaction), puis il va à un point avec une vue dégagée.
	_annuler_visee()
	_hors_position += delta
	if _hors_position < delai_reaction_tir:
		_arreter()
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - _point_tir_ms > 800:
		var arrive := _point_tir_ok and Vector2(_point_tir.x - global_position.x, _point_tir.z - global_position.z).length() < 0.5
		if not _point_tir_ok or arrive or not _point_tir_valide():
			_choisir_point_tir()
		else:
			_point_tir_ms = maintenant
	if not _point_tir_ok:
		_marcher(vers, delta)
		return
	var but := _prochaine_etape(_point_tir)
	var vers_but := but - global_position
	vers_but.y = 0.0
	if vers_but.length() > 0.1:
		var direction := vers_but.normalized()
		velocity.x = direction.x * vitesse_poursuite * facteur_vitesse_tir
		velocity.z = direction.z * vitesse_poursuite * facteur_vitesse_tir
	else:
		_arreter()


# Le point de tir choisi est-il encore bon (distance et vue dégagée sur le joueur) ?
func _point_tir_valide() -> bool:
	var h := Vector2(_point_tir.x - _joueur.global_position.x, _point_tir.z - _joueur.global_position.z).length()
	return h >= _distance_tir_minimale() and h <= portee_tir and _ligne_de_tir_libre(_point_tir + Vector3(0.0, 1.5, 0.0)) and _tir_libre_depuis(_point_tir)


# Cherche, sur des cercles autour du joueur, les points de la carte de marche d'où on le voit,
# et garde le plus proche de l'ennemi qu'il peut atteindre.
func _choisir_point_tir() -> void:
	_point_tir_ms = Time.get_ticks_msec()
	_point_tir_joueur = _joueur.global_position
	_point_tir_ok = false
	if not get_tree().has_meta(&"navmesh_pret"):
		return
	var carte := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(carte) == 0:
		return
	var rayon := minf(distance_tir, minf(_portee_actuelle() * 0.85, portee_tir))
	var distance_mini := _distance_tir_minimale() + 0.5
	var candidats: Array[Vector3] = []
	for facteur in [1.0, 0.6, 1.4, 0.8, 1.2]:
		var r := minf(maxf(rayon * facteur, distance_mini), portee_tir)
		if r < distance_mini:
			continue
		for i in 24:
			var angle := TAU * i / 24.0
			var p := _joueur.global_position + Vector3(sin(angle), 0.0, cos(angle)) * r
			var sol := NavigationServer3D.map_get_closest_point_to_segment(carte, Vector3(p.x, global_position.y + 2.0, p.z), Vector3(p.x, global_position.y - 3.0, p.z))
			if Vector2(sol.x - p.x, sol.z - p.z).length() > 0.8:
				continue
			if _ligne_de_tir_libre(sol + Vector3(0.0, 1.5, 0.0)):
				candidats.append(sol)
	candidats.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(global_position) < b.distance_to(global_position))
	var essais := 0
	var verifies := 0
	for c in candidats:
		# La trajectoire du carreau est testée seulement sur les points les plus proches (coûteux).
		verifies += 1
		if verifies > 14:
			break
		if not _tir_libre_depuis(c):
			continue
		essais += 1
		if essais > 4:
			break
		var chemin := NavigationServer3D.map_get_path(carte, NavigationServer3D.map_get_closest_point_to_segment(carte, global_position, global_position + Vector3.DOWN * 1.4), c, true)
		if chemin.is_empty():
			continue
		if chemin[chemin.size() - 1].distance_to(c) < 0.6:
			_point_tir = c
			_point_tir_ok = true
			print("[%s] tir : va se placer à %.1f m du joueur (vue dégagée)" % [name, Vector2(c.x - _joueur.global_position.x, c.z - _joueur.global_position.z).length()])
			return
	print("[%s] tir : aucun point de tir trouvé, il va au pied du joueur" % name)


# Un bruit fait par l'ennemi (cri, coup) : les autres ennemis alentour viennent voir, sans être alertés.
func _bruit_ennemi(rayon: float, nom: String) -> void:
	if rayon <= 0.0:
		return
	print("[%s] bruit : %s (rayon %.1f m)" % [name, nom, rayon])
	for autre in get_tree().get_nodes_in_group(&"ennemi"):
		if autre != self and autre.has_method(&"entendre"):
			autre.call(&"entendre", global_position, rayon)


func _lancer_fleche() -> void:
	_bruit_ennemi(rayon_bruit_combat, "tir")
	# Le carreau part de l'arbalète, au bout de son bras.
	var origine := _pivot_bras.global_position + (-global_transform.basis.z) * 1.0
	var cible := _cible_tir if _cible_tir_ok else _point_vise_joueur()
	var temps := origine.distance_to(cible) / maxf(vitesse_tir, 1.0)
	# Il compense la chute du carreau, mais pas le déplacement du joueur.
	var visee := cible + Vector3.UP * 0.5 * 9.0 * temps * temps
	var direction := (visee - origine).normalized()
	var ecart := deg_to_rad(dispersion_tir)
	direction = direction.rotated(Vector3.UP, randf_range(-ecart, ecart))
	var axe := direction.cross(Vector3.UP)
	if axe.length() > 0.01:
		direction = direction.rotated(axe.normalized(), randf_range(-ecart, ecart))
	var fleche := Node3D.new()
	fleche.set_script(preload("res://scripts/fleche.gd"))
	fleche.set(&"gravite", 9.0)
	fleche.set(&"ignore_ennemis", true)
	get_tree().current_scene.add_child(fleche)
	fleche.global_position = origine
	fleche.call(&"lancer", direction, vitesse_tir, degats_tir, self)
	print("[%s] tir : flèche à %.1f m" % [name, origine.distance_to(cible)])


func _arreter() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _changer_etat(nouvel_etat: Etat) -> void:
	_etat = nouvel_etat
	_temps_etat = 0.0
	if nouvel_etat == Etat.ELAN:
		if _tween:
			_tween.kill()
		_materiau.albedo_color = couleur_alerte
	elif nouvel_etat == Etat.MARCHE:
		if _tween:
			_tween.kill()
		_materiau.albedo_color = couleur_repos


func _frapper(vers: Vector3) -> void:
	_bruit_ennemi(rayon_bruit_combat, "coup")
	if _joueur == null or not _joueur.has_method(&"prendre_coup"):
		return
	var avant := -global_transform.basis.z
	avant.y = 0.0
	avant = avant.normalized()
	var distance := vers.length()
	if distance > portee_coup or distance < 0.001:
		return
	if absf(_joueur.global_position.y - global_position.y) > portee_verticale:
		return
	# Le joueur doit être devant lui, sinon le coup frappe dans le vide.
	if avant.dot(vers / distance) < cos(deg_to_rad(angle_attaque)):
		return
	# Le coup ne passe pas à travers un mur ou un coin.
	if not _ligne_libre_vers(_joueur.global_position):
		return
	_joueur.call(&"prendre_coup", avant, degats_coup)


func _poser_bras() -> void:
	var angle := ANGLE_REPOS
	# Arbalète sortie tant que le joueur est hors d'atteinte : le bras la pointe vers lui, le carreau est en place si l'arme est rechargée.
	var arme_sortie := _inaccessible and _etat != Etat.MORT and not _dort
	_arbalete.visible = arme_sortie
	_epee_visuel.visible = not arme_sortie and not _est_civil()
	_carreau.visible = _recharge_tir <= 0.0
	if arme_sortie:
		var cible_angle := 0.0
		if _joueur != null:
			var ecart := _joueur.global_position - global_position
			cible_angle = clampf(rad_to_deg(atan2(ecart.y, maxf(Vector2(ecart.x, ecart.z).length(), 0.1))), -25.0, 60.0)
		_angle_tir = move_toward(_angle_tir, cible_angle, 240.0 * get_process_delta_time())
		_pivot_bras.rotation_degrees.x = _angle_tir
		return
	_angle_tir = ANGLE_REPOS
	match _etat:
		Etat.ELAN:
			angle = lerpf(ANGLE_REPOS, ANGLE_ELAN, clampf(_temps_etat / duree_elan, 0.0, 1.0))
		Etat.IMPACT:
			angle = lerpf(ANGLE_ELAN, ANGLE_IMPACT, clampf(_temps_etat / duree_impact, 0.0, 1.0))
		Etat.RECUPERATION:
			angle = lerpf(ANGLE_IMPACT, ANGLE_REPOS, clampf(_temps_etat / duree_recuperation, 0.0, 1.0))
	_pivot_bras.rotation_degrees.x = angle


# --- Quand le joueur le frappe ---

# Neutralisation furtive : possible seulement tant qu'il n'a pas repéré le joueur.
func peut_etre_neutralise() -> bool:
	return _etat != Etat.MORT and (not _repere or _est_civil())


# Gros dégâts, sans l'alerter avant le coup. S'il survit, il est alerté.
func neutraliser(direction: Vector3, degats: int) -> void:
	if not peut_etre_neutralise():
		return
	print("[%s] neutralisé en douce" % name)
	# Un civil meurt d'un coup de griffe, même s'il a repéré le joueur.
	if _est_civil():
		degats = maxi(degats, points_de_vie)
	prendre_coup(direction, degats, false)
	if _etat != Etat.MORT:
		_etre_alerte()


func prendre_coup(direction: Vector3, degats: int = 1, alerter: bool = true) -> void:
	if _etat == Etat.MORT:
		return

	# Chronomètre : il démarre au premier coup reçu et s'arrête à la mort (affiché dans le log).
	if _debut_combat_ms < 0:
		_debut_combat_ms = Time.get_ticks_msec()
	_coups_recus += 1
	print("[%s] coup : -%d PV (reste %d)" % [name, degats, maxi(points_de_vie - degats, 0)])
	# Se faire toucher le met en alerte tout de suite.
	if alerter and not _repere:
		_etre_alerte()

	points_de_vie = maxi(points_de_vie - degats, 0)
	_mettre_a_jour_etiquette()

	if _tween:
		_tween.kill()

	if points_de_vie == 0:
		var duree := (Time.get_ticks_msec() - _debut_combat_ms) / 1000.0
		print("[%s] tué en %.2f s (%d coups)" % [name, duree, _coups_recus])
		_mourir(direction)
		return

	_materiau.albedo_color = couleur_touche
	var retour := couleur_alerte if _etat == Etat.ELAN else couleur_repos
	_tween = create_tween()
	_tween.tween_property(_materiau, "albedo_color", retour, 0.25)


# N'affiche dans l'inspecteur que les réglages du butin choisi.
func _validate_property(propriete: Dictionary) -> void:
	var visible_ := true
	match propriete.name:
		&"butin_identifiant_cle":
			visible_ = butin == 4
		&"butin_equipement":
			visible_ = butin == 5
		&"butin_places_carquois":
			visible_ = butin == 6
		&"butin_note_titre", &"butin_note_texte":
			visible_ = butin == 7
		&"butin_piece":
			visible_ = butin == 8
		&"butin_nom", &"butin_categorie", &"butin_rarete", &"butin_valeur":
			visible_ = butin == 9
		&"butin_argent":
			visible_ = butin == 10
	if not visible_:
		propriete.usage = PROPERTY_USAGE_NO_EDITOR


# Laisse tomber le butin au sol, à l'endroit de la mort. Une seule fois.
func _lacher_butin() -> void:
	if butin == 0 or _butin_lache:
		return
	_butin_lache = true
	# Déjà dans sa poche : le même objet devient fouillable sur le corps.
	if is_instance_valid(_depouille):
		return
	_creer_depouille(false)


# Crée la zone qui contient le butin : poche d'un ennemi debout (vivant = true) ou corps à fouiller.
func _creer_depouille(vivant: bool) -> void:
	if butin == 0:
		return
	if butin == 7:
		# Une note : le corps se fouille et la note s'ouvre en lecture, puis elle entre dans le journal.
		_depouille = load("res://scripts/depouille.gd").new()
		_depouille.preparer_note(butin_note_titre, butin_note_texte)
		if vivant:
			_depouille.set("proprietaire", self)
		add_child.call_deferred(_depouille)
		return
	var objet: Node3D
	match butin:
		1, 2, 3:
			var script_objet: GDScript = load("res://scripts/objet_soin.gd")
			objet = script_objet.new()
			objet.type_objet = butin - 1
		4:
			objet = load("res://scripts/cle.gd").new()
			objet.identifiant = butin_identifiant_cle
		5:
			objet = load("res://scripts/equipement.gd").new()
			objet.type_equipement = butin_equipement
		6:
			objet = load("res://scripts/carreaux.gd").new()
			objet.places_carquois = butin_places_carquois
		8:
			objet = load("res://scripts/piece_au_sol.gd").new()
			objet.piece = butin_piece
		9:
			objet = load("res://scripts/butin.gd").new()
			objet.nom = butin_nom
			objet.categorie = butin_categorie
			objet.rarete = butin_rarete
			objet.valeur_perso = butin_valeur
		10:
			objet = load("res://scripts/monnaie.gd").new()
			objet.montant = butin_argent
	if objet == null:
		return
	# L'objet reste dans le corps : un faux objet invisible, sans collision, dans une zone qu'on peut fouiller.
	objet.set("decor", true)
	if butin >= 1 and butin <= 3:
		objet.set("visuel_seulement", true)
	_depouille = load("res://scripts/depouille.gd").new()
	_depouille.preparer(objet)
	if vivant:
		_depouille.set("proprietaire", self)
	add_child.call_deferred(_depouille)


func _mourir(direction: Vector3) -> void:
	_etat = Etat.MORT
	# Le joueur gagne de l'XP la première fois que cet ennemi est neutralisé.
	if not _xp_donnee:
		_xp_donnee = true
		var joueur_xp := get_tree().get_first_node_in_group(&"joueur")
		if joueur_xp != null and joueur_xp.has_method(&"gagner_xp_action"):
			joueur_xp.call(&"gagner_xp_action", &"xp_neutralisation")
	_lacher_butin()
	velocity = Vector3.ZERO
	forme.set_deferred("disabled", true)
	_materiau.albedo_color = couleur_touche
	_etiquette.visible = false
	_signal.visible = false
	_poche_visuel.visible = false
	# L'icône du bord de l'écran disparaît aussi (sinon elle reste affichée pour un ennemi mort).
	_bord_label.visible = false
	_bord_fleche.visible = false
	_bord_fleche_fond.visible = false

	var axe := Vector3.UP.cross(direction).normalized()
	if axe.length() < 0.001:
		axe = Vector3.RIGHT

	var debut := global_position
	_tween = create_tween()
	_tween.tween_method(_tomber.bind(axe, debut), 0.0, 1.0, 0.5)
	if reapparait and delai_reapparition > 0.0:
		_tween.tween_interval(delai_reapparition)
		_tween.tween_callback(_reinitialiser)


func _tomber(avancement: float, axe: Vector3, debut: Vector3) -> void:
	global_transform = Transform3D(Basis(axe, avancement * PI / 2.0), debut + Vector3(0.0, -0.45 * avancement, 0.0))
