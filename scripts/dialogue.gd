extends Node

const Touches := preload("res://scripts/touches.gd")
const Conversation := preload("res://scripts/conversation.gd")

# Dialogue avec un PNJ : un bandeau en bas de l'écran, façon Wind Waker. Le texte s'écrit lettre par lettre ;
# A (ou la touche d'interaction) complète la réplique, puis passe à la suivante.
# Le jeu ne se met PAS en pause : le monde continue, seul le joueur est figé le temps de la conversation.
# Créé par joueur.gd. Le PNJ qui parle doit avoir est_vivant() et fin_dialogue().
#
# Deux façons de parler :
# - ouvrir() : une suite de répliques, sans choix.
# - ouvrir_conversation() : un PNJ qui a des thèmes (fichier de conversation) : accueil, thèmes, tons, récompense.
#   Maintenir B quitte la conversation sans pénalité ; la conversation repart de son début, mais l'état des thèmes est gardé.
#   Pas de hasard : un ton réussit ou non selon le profil du PNJ (dialogues/profils.txt).
#   Croix haut (touche V) : lire les pensées du PNJ. Elles dépendent de l'endroit de la conversation (indice sur la bonne réponse) et coûtent de la magie.

const VITESSE_TEXTE := 45.0  # lettres par seconde
const DELAI_AVANT_VALIDATION := 0.2
const DUREE_QUITTER := 0.6  # temps de maintien de B pour quitter
const FICHIER_PROFILS := "res://dialogues/profils.txt"
const COULEUR_TEXTE := Color(0.97, 0.94, 0.85)
const SEUIL_STICK_CRAN := 0.6  # le stick doit être poussé à ce point pour faire un cran
const SEUIL_STICK_RETOUR := 0.3  # et revenir sous ce point pour repartir d'un nouveau cran
const COULEUR_PENSEE := Color(0.62, 0.8, 1.0)

enum Phase { TEXTE, MENU }

var joueur: Node

var _couche: CanvasLayer
var _nom: Label
var _texte: Label
var _menu: VBoxContainer
var _suite: Label
var _repliques: Array[String] = []
var _indice := 0
var _affichees := 0.0
var _pnj: Node
var _ouvert := false
var _delai := 0.0
var _temps := 0.0
var _phase := Phase.TEXTE
var _apres_texte: Callable
var _options: Array[Dictionary] = []
var _reponses_visibles: Array[int] = []  # indices (dans le fichier) des réponses affichées à ce tour
var _choix := 0
var _au_choix: Callable
# Conversation à thèmes.
var _en_conversation := false
var _donnees: Dictionary = {}
var _etat: Dictionary = {}
var _memoire: Dictionary = {}  # l'état de la conversation de chaque PNJ (pour la reprendre plus tard)
var _temps_quitter := 0.0
var _profils: Dictionary = {}
var _en_pensee := false
var _sens_menu := 0  # sens du stick dans la liste : -1 haut, 1 bas, 0 au centre, 2 = attendre que le stick revienne au centre
var _attente_cran := 0.0
var _police_pensee: Font


func _ready() -> void:
	# Si le menu pause s'ouvre, la conversation s'arrête avec le reste du jeu.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_construire()


func est_ouvert() -> bool:
	return _ouvert


# --- Une suite de répliques (PNJ sans thèmes) ---

func ouvrir(pnj: Node, nom: String, repliques: Array[String]) -> void:
	if _ouvert or repliques.is_empty() or joueur == null:
		return
	_en_conversation = false
	_repliques = repliques
	_indice = 0
	_commencer(pnj, nom)
	_afficher_texte(_repliques[0], _replique_suivante)


func _replique_suivante() -> void:
	_indice += 1
	if _indice >= _repliques.size():
		_fermer()
	else:
		_afficher_texte(_repliques[_indice], _replique_suivante)


# --- Une conversation à thèmes ---

func ouvrir_conversation(pnj: Node, nom: String, donnees: Dictionary) -> void:
	if _ouvert or donnees.is_empty() or joueur == null:
		return
	_donnees = donnees
	var cle := pnj.get_instance_id()
	if not _memoire.has(cle):
		var etats: Array = []
		for _theme in donnees["themes"]:
			etats.append("libre")
		_memoire[cle] = {"visite": false, "themes": etats, "theme": -1, "tour": "", "pensees": []}
	_etat = _memoire[cle]
	_en_conversation = true
	var nom_affiche := String(donnees.get("nom", ""))
	_commencer(pnj, nom_affiche if nom_affiche != "" else nom)
	if not bool(_etat["visite"]):
		_etat["visite"] = true
		var accueil := String(donnees.get("accueil", ""))
		if accueil != "":
			_afficher_texte(accueil, _montrer_etape)
			return
	_montrer_etape()


# Reprend là où la conversation s'était arrêtée : dans un thème, ou au choix des thèmes.
func _montrer_etape() -> void:
	if int(_etat["theme"]) >= 0:
		_montrer_tour()
	else:
		_montrer_themes()


func _montrer_themes() -> void:
	var themes: Array = _donnees["themes"]
	var options: Array[Dictionary] = []
	for i in themes.size():
		var etat := String(_etat["themes"][i])
		options.append({"libelle": String(themes[i]["titre"]), "actif": etat != "ferme", "coche": etat == "fait"})
	options.append({"libelle": "Partir", "actif": true, "coche": false})
	_afficher_menu(options, _theme_choisi, "")


func _theme_choisi(indice: int) -> void:
	var themes: Array = _donnees["themes"]
	if indice >= themes.size():
		_partir()
		return
	var theme: Dictionary = themes[indice]
	if String(_etat["themes"][indice]) == "fait":
		# Thème déjà réussi : le PNJ répète son information.
		var recompense: Dictionary = theme.get("recompense", {})
		var texte := String(recompense.get("texte", ""))
		_afficher_texte(texte if texte != "" else "Je vous ai déjà tout dit là-dessus.", _montrer_themes)
		return
	_etat["theme"] = indice
	_etat["tour"] = String(theme["premier"])
	_montrer_tour()


func _montrer_tour() -> void:
	var theme: Dictionary = _donnees["themes"][int(_etat["theme"])]
	var tour: Dictionary = theme["tours"].get(String(_etat["tour"]), {})
	if tour.is_empty():
		push_warning("Conversation : le tour « %s » n'existe pas." % String(_etat["tour"]))
		_terminer_theme(false)
		return
	_afficher_texte(String(tour["texte"]), _montrer_tons)


func _montrer_tons() -> void:
	var theme: Dictionary = _donnees["themes"][int(_etat["theme"])]
	var tour: Dictionary = theme["tours"][String(_etat["tour"])]
	var reponses: Array = tour["reponses"]
	if reponses.is_empty():
		_terminer_theme(true)
		return
	# Les réponses réservées (« ton+ » dans le fichier) sont cachées tant qu'aucune pièce ne débloque leur ton.
	_reponses_visibles.clear()
	var options: Array[Dictionary] = []
	for i in reponses.size():
		var reponse: Dictionary = reponses[i]
		if bool(reponse.get("reservee", false)) and not (joueur.has_method(&"options_dialogue_debloquees") and bool(joueur.call(&"options_dialogue_debloquees", String(reponse["ton"])))):
			continue
		_reponses_visibles.append(i)
		options.append({"libelle": String(reponse["texte"]), "actif": true, "coche": false})
	if options.is_empty():
		_terminer_theme(false)
		return
	_afficher_menu(options, _ton_choisi, _texte.text)


func _ton_choisi(indice: int) -> void:
	var theme: Dictionary = _donnees["themes"][int(_etat["theme"])]
	var tour: Dictionary = theme["tours"][String(_etat["tour"])]
	var reponse: Dictionary = tour["reponses"][int(_reponses_visibles[indice])]
	var cible := String(reponse["cible"])
	# Pas de hasard : le ton marche ou non selon le profil du PNJ.
	if cible != "echec" and not _ton_reussit(String(reponse["ton"])):
		cible = "echec"
	# Le PNJ réagit à la réponse : une réplique différente si le ton marche ou non (facultative dans le fichier).
	var reaction := String(reponse.get("echec" if cible == "echec" else "reussite", ""))
	match cible:
		"tour":
			var suivant := String(reponse["tour"])
			var aller := func() -> void:
				_etat["tour"] = suivant
				_montrer_tour()
			if reaction != "":
				_afficher_texte(reaction, aller)
			else:
				aller.call()
		"echec":
			_terminer_theme(false, reaction)
		_:
			if reaction != "":
				_afficher_texte(reaction, _terminer_theme.bind(true))
			else:
				_terminer_theme(true)


# Total = bonus du statut + de la probité + du trait du PNJ. Le ton réussit à 0 ou plus.
func _ton_reussit(ton: String) -> bool:
	if _profils.is_empty():
		_profils = Conversation.charger_profils(FICHIER_PROFILS)
	var total := 0
	for categorie in ["statut", "probite", "trait"]:
		var nom := String(_donnees.get(categorie, ""))
		var table: Dictionary = (_profils[categorie] as Dictionary).get(nom, {})
		total += int(table.get(ton, 0))
	return total >= 0


func _terminer_theme(reussi: bool, reaction: String = "") -> void:
	var indice := int(_etat["theme"])
	var theme: Dictionary = _donnees["themes"][indice]
	_etat["theme"] = -1
	_etat["tour"] = ""
	if reussi:
		_etat["themes"][indice] = "fait"
		var recompense: Dictionary = theme.get("recompense", {})
		var texte := String(recompense.get("texte", ""))
		if texte != "":
			_donner_recompense(String(recompense.get("type", "information")), texte)
			_afficher_texte(texte, _montrer_themes)
		else:
			_montrer_themes()
	else:
		_etat["themes"][indice] = "ferme"
		# Le PNJ réagit à la réponse ratée ; sinon, il dit sa phrase de refus.
		var refus := reaction if reaction != "" else String(theme.get("refus", ""))
		_afficher_texte(refus if refus != "" else "Je n'ai plus rien à dire là-dessus.", _montrer_themes)


func _donner_recompense(genre: String, texte: String) -> void:
	var etiquette := "Information"
	if genre == "rumeur":
		etiquette = "Rumeur"
	elif genre == "objet":
		etiquette = "Objet"
	if joueur.has_method(&"notifier"):
		joueur.call(&"notifier", "%s : %s" % [etiquette, texte])
	# La récompense entre aussi dans la page « Infos et rumeurs » du journal, pour pouvoir la relire (titre : « Aldric : information »).
	if joueur.has_method(&"ajouter_info"):
		joueur.call(&"ajouter_info", "%s : %s" % [_nom.text, etiquette.to_lower()], texte)


# Lecture de pensées : la pensée dépend de l'endroit de la conversation où se trouve le joueur (un indice sur la bonne réponse).
# La première lecture de chaque pensée coûte de la magie ; la relire est gratuit. La pensée s'affiche, puis on revient à l'écran d'avant.
func _lire_pensee() -> void:
	var cle := "general"
	var pensee := String(_donnees.get("pensee", ""))
	if int(_etat["theme"]) >= 0:
		var theme: Dictionary = _donnees["themes"][int(_etat["theme"])]
		var tour: Dictionary = theme["tours"].get(String(_etat["tour"]), {})
		var du_tour := String(tour.get("pensee", ""))
		if du_tour != "":
			pensee = du_tour
			cle = "%d:%s" % [int(_etat["theme"]), String(_etat["tour"])]
	if pensee == "":
		return
	var lues: Array = _etat["pensees"]
	if not lues.has(cle):
		# Une pensée jamais lue : elle coûte de la magie.
		if joueur.has_method(&"depenser_magie") and not bool(joueur.call(&"depenser_magie", float(_reglage(&"cout_lecture_pensee", 10.0)))):
			return
		lues.append(cle)
	# On garde l'écran actuel pour y revenir.
	var etait_menu := _phase == Phase.MENU
	var texte_avant := _texte.text
	var texte_visible := _texte.visible
	var apres_avant := _apres_texte
	var options_avant := _options
	var au_choix_avant := _au_choix
	var choix_avant := _choix
	var retour := func() -> void:
		_en_pensee = false
		if etait_menu:
			_afficher_menu(options_avant, au_choix_avant, texte_avant if texte_visible else "")
			_choix = choix_avant
			_dessiner_menu()
		else:
			_afficher_texte(texte_avant, apres_avant)
			_affichees = float(_texte.get_total_character_count())
			_texte.visible_characters = -1
	_en_pensee = true
	_delai = 0.0
	_afficher_texte(pensee, retour, true)


func _reglage(nom: StringName, defaut: Variant) -> Variant:
	if joueur == null:
		return defaut
	var valeur: Variant = joueur.get(nom)
	return defaut if valeur == null else valeur


# Le joueur quitte (en maintenant B, ou avec « Partir ») : le PNJ dit au revoir.
# On garde les thèmes réussis ou fermés ; la prochaine fois, la conversation repart de son début (accueil, thèmes).
func _partir() -> void:
	_en_conversation = false
	_temps_quitter = 0.0
	_etat["theme"] = -1
	_etat["tour"] = ""
	_etat["visite"] = false
	var au_revoir := String(_donnees.get("au_revoir", ""))
	_afficher_texte(au_revoir if au_revoir != "" else "À bientôt.", _fermer)


# --- Commerce : un receleur rachète le butin de certaines catégories ---

var _commerce := {}


func ouvrir_commerce(pnj: Node, nom: String, accueil: String, categories: PackedStringArray, taux: float, au_revoir: String) -> void:
	if _ouvert or joueur == null:
		return
	_en_conversation = false
	_commerce = {"categories": categories, "taux": taux, "au_revoir": au_revoir}
	_commencer(pnj, nom)
	if accueil != "":
		_afficher_texte(accueil, _montrer_commerce)
	else:
		_montrer_commerce()


func _montrer_commerce() -> void:
	var categories: PackedStringArray = _commerce["categories"]
	var offre: Dictionary = joueur.call(&"butin_a_vendre", categories, _commerce["taux"])
	var options: Array[Dictionary] = []
	options.append({"libelle": "Tout vendre  (%d objets, %d F)" % [int(offre["nombre"]), int(offre["valeur"])], "actif": int(offre["nombre"]) > 0, "coche": false})
	options.append({"libelle": "Partir", "actif": true, "coche": false})
	_afficher_menu(options, _commerce_choisi, "Il rachète : %s" % ", ".join(categories))


func _commerce_choisi(indice: int) -> void:
	if indice == 0:
		var categories: PackedStringArray = _commerce["categories"]
		var gain := int(joueur.call(&"vendre_butin", categories, _commerce["taux"]))
		_afficher_texte("Marché conclu : %d francs." % gain, _montrer_commerce)
	else:
		var au_revoir := String(_commerce["au_revoir"])
		_afficher_texte(au_revoir if au_revoir != "" else "À bientôt.", _fermer)


# --- Affichage ---

func _commencer(pnj: Node, nom: String) -> void:
	_pnj = pnj
	_ouvert = true
	_delai = 0.0
	_temps = 0.0
	_temps_quitter = 0.0
	_en_pensee = false
	_nom.text = nom
	_nom.visible = nom != ""
	_couche.visible = true
	joueur.set(&"lecture_active", true)


func _construire() -> void:
	_couche = CanvasLayer.new()
	_couche.layer = 20
	_couche.visible = false
	add_child(_couche)

	var racine := Control.new()
	racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_couche.add_child(racine)

	# Le bandeau : il grandit vers le haut quand il y a plus à afficher (les choix).
	var bandeau := PanelContainer.new()
	bandeau.anchor_left = 0.15
	bandeau.anchor_right = 0.85
	bandeau.anchor_top = 1.0
	bandeau.anchor_bottom = 1.0
	bandeau.offset_top = -40.0
	bandeau.offset_bottom = -40.0
	bandeau.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bandeau.custom_minimum_size = Vector2(0.0, 150.0)
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.09, 0.9)
	style.border_color = Color(0.85, 0.72, 0.35)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	bandeau.add_theme_stylebox_override(&"panel", style)
	racine.add_child(bandeau)

	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override(&"separation", 8)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(colonne)

	_nom = Label.new()
	_nom.add_theme_font_size_override(&"font_size", 24)
	_nom.add_theme_color_override(&"font_color", Color(0.85, 0.72, 0.35))
	_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(_nom)

	var police := SystemFont.new()
	police.font_italic = true
	_police_pensee = police

	_texte = Label.new()
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.add_theme_font_size_override(&"font_size", 26)
	_texte.add_theme_color_override(&"font_color", Color(0.97, 0.94, 0.85))
	_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(_texte)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override(&"separation", 4)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.visible = false
	colonne.add_child(_menu)

	# La flèche qui clignote quand la réplique est entièrement écrite.
	_suite = Label.new()
	_suite.text = "▼"
	_suite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_suite.add_theme_font_size_override(&"font_size", 28)
	_suite.add_theme_color_override(&"font_color", Color(0.85, 0.72, 0.35))
	_suite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_suite.modulate.a = 0.0
	colonne.add_child(_suite)


# Le texte d'une pensée a une autre couleur et une police penchée.
func _style_texte(pensee: bool) -> void:
	_texte.add_theme_color_override(&"font_color", COULEUR_PENSEE if pensee else COULEUR_TEXTE)
	if pensee and _police_pensee != null:
		_texte.add_theme_font_override(&"font", _police_pensee)
	else:
		_texte.remove_theme_font_override(&"font")


func _afficher_texte(texte: String, suite: Callable, pensee: bool = false) -> void:
	_style_texte(pensee)
	_phase = Phase.TEXTE
	_apres_texte = suite
	_menu.visible = false
	_texte.visible = true
	_texte.text = Touches.remplacer(texte)
	_texte.visible_characters = 0
	_affichees = 0.0
	_suite.modulate.a = 0.0


# Les choix s'affichent sous le texte (titre) ; ceux qui sont grisés ne se choisissent pas.
func _afficher_menu(options: Array[Dictionary], au_choix: Callable, titre: String) -> void:
	_style_texte(false)
	_phase = Phase.MENU
	_sens_menu = 2  # si le stick est déjà poussé à l'ouverture, on attend qu'il revienne au centre
	_options = options
	_au_choix = au_choix
	_choix = 0
	while _choix < _options.size() - 1 and not bool(_options[_choix]["actif"]):
		_choix += 1
	_texte.visible = titre != ""
	_texte.text = titre
	_texte.visible_characters = -1
	_suite.modulate.a = 0.0
	_menu.visible = true
	_dessiner_menu()


func _dessiner_menu() -> void:
	for enfant in _menu.get_children():
		_menu.remove_child(enfant)
		enfant.queue_free()
	for i in _options.size():
		var option := _options[i]
		var ligne := Label.new()
		var marque := "▶  " if i == _choix else "     "
		var coche := "✓ " if bool(option["coche"]) else ""
		ligne.text = marque + coche + String(option["libelle"])
		ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ligne.add_theme_font_size_override(&"font_size", 24)
		var couleur := Color(0.97, 0.94, 0.85)
		if not bool(option["actif"]):
			couleur = Color(0.45, 0.45, 0.45)
		elif i == _choix:
			couleur = Color(1.0, 0.85, 0.35)
		ligne.add_theme_color_override(&"font_color", couleur)
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu.add_child(ligne)


func _process(delta: float) -> void:
	if not _ouvert or _phase != Phase.TEXTE:
		return
	_temps += delta
	var total := _texte.get_total_character_count()
	if _affichees < total:
		_affichees = minf(_affichees + VITESSE_TEXTE * delta, float(total))
		_texte.visible_characters = int(_affichees)
		_suite.modulate.a = 0.0
	else:
		_texte.visible_characters = -1
		# Clignote doucement.
		_suite.modulate.a = 1.0 if fmod(_temps, 0.9) < 0.6 else 0.0


func _physics_process(delta: float) -> void:
	if not _ouvert:
		return
	_delai += delta
	# Le joueur reste figé tant que le bandeau est ouvert (même après un passage par le menu pause).
	joueur.set(&"lecture_active", true)
	# Le PNJ a disparu, est mort ou s'est enfui : la conversation s'arrête.
	if _pnj == null or not is_instance_valid(_pnj) or not bool(_pnj.call(&"est_vivant")) \
			or _pnj.get(&"_en_dialogue") == false:
		_fermer()
		return
	# Maintenir B : quitter la conversation, sans pénalité.
	if _en_conversation:
		if Input.is_action_pressed(&"esquiver"):
			_temps_quitter += delta
			if _temps_quitter >= DUREE_QUITTER:
				_partir()
				return
		else:
			_temps_quitter = 0.0
	if _delai < DELAI_AVANT_VALIDATION:
		return
	# Croix haut : lire les pensées du PNJ, à tout moment de la conversation.
	if _en_conversation and not _en_pensee and Input.is_action_just_pressed(&"vision"):
		_lire_pensee()
		return
	if _phase == Phase.MENU:
		_gerer_menu(delta)
		return
	if not (Input.is_action_just_pressed(&"sauter") or Input.is_action_just_pressed(&"interagir")):
		return
	var total := _texte.get_total_character_count()
	if _affichees < total:
		# Un premier appui écrit tout le texte d'un coup.
		_affichees = float(total)
		return
	_apres_texte.call()


# La sélection avance par crans : un cran dès qu'on pousse le stick (ou la croix), puis, si on le maintient,
# un autre cran après un délai (un peu long, pour pouvoir s'arrêter sur un choix précis). Il faut ramener
# le stick vers le centre pour repartir d'un nouveau cran.
func _gerer_menu(delta: float) -> void:
	var axe := Input.get_axis(&"avancer", &"reculer")
	var axe_ui := Input.get_axis(&"ui_up", &"ui_down")
	if absf(axe_ui) > absf(axe):
		axe = axe_ui
	if absf(axe) < SEUIL_STICK_RETOUR:
		_sens_menu = 0
	elif absf(axe) >= SEUIL_STICK_CRAN:
		var sens := 1 if axe > 0.0 else -1
		var faire_un_cran := false
		if sens != _sens_menu:
			# Premier cran, ou nouveau sens (sauf juste après l'ouverture de la liste : il faut d'abord lâcher le stick).
			faire_un_cran = _sens_menu != 2
			_sens_menu = sens if _sens_menu != 2 else 2
			_attente_cran = float(_reglage(&"delai_premier_cran_dialogue", 0.5))
		elif _sens_menu != 2:
			_attente_cran -= delta
			if _attente_cran <= 0.0:
				faire_un_cran = true
				_attente_cran = float(_reglage(&"delai_cran_dialogue", 0.35))
		if faire_un_cran:
			for _i in _options.size():
				_choix = wrapi(_choix + sens, 0, _options.size())
				if bool(_options[_choix]["actif"]):
					break
			_dessiner_menu()
	if Input.is_action_just_pressed(&"sauter") or Input.is_action_just_pressed(&"interagir"):
		if bool(_options[_choix]["actif"]):
			_au_choix.call(_choix)


func _fermer() -> void:
	_ouvert = false
	_en_conversation = false
	_couche.visible = false
	if joueur != null and is_instance_valid(joueur):
		# L'appui qui ferme le bandeau ne doit pas faire sauter le joueur.
		joueur.set(&"_image_hissage_au_saut", Engine.get_physics_frames())
		joueur.set(&"lecture_active", false)
	if _pnj != null and is_instance_valid(_pnj) and _pnj.has_method(&"fin_dialogue"):
		_pnj.call(&"fin_dialogue")
	_pnj = null
