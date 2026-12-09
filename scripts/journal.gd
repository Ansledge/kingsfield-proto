extends CanvasLayer

const Touches := preload("res://scripts/touches.gd")

# Le journal du joueur : les notes ramassées, à relire quand on veut. Il s'ouvre avec la touche
# « journal » (J au clavier, Select sur la manette). Le jeu est en pause pendant qu'il est ouvert.
# Cinq pages : « Notes », « Infos et rumeurs » (ce que les PNJ ont appris au joueur), « Équipement », « Passives » et « Butin » (le sac de butin). On change de page
# avec gauche / droite ; d'autres pages (objectifs, pouvoirs...) pourront s'ajouter plus tard.

var _joueur: Node
var _notes: Array = []  # chaque note : {"titre": String, "texte": String}
var _infos: Array = []  # même format : les informations et rumeurs obtenues en conversation
var _page := 0  # 0 = Notes, 1 = Infos et rumeurs, 2 = Équipement, 3 = Passives, 4 = Butin
var _choix_pages := [0, 0, 0, 0, 0]
var _equip_mode := 0  # page Équipement : 0 = on choisit un emplacement, 1 = on choisit une pièce pour cet emplacement
var _equip_slot := 0
var _equip_option := 0
var _sens_cran := [0, 0]  # sens du stick (vertical, horizontal) : -1, 1, 0 au centre, 2 = attendre que le stick revienne au centre
var _attente_cran := [0.0, 0.0]
const SEUIL_CRAN := 0.6  # le stick doit être poussé à ce point pour faire un cran
const SEUIL_RETOUR := 0.3  # et revenir sous ce point pour repartir d'un nouveau cran
var _onglets: Array[Label] = []
var _ouvert := false
var _choix := 0
var _manette_vue := false
var _fond: ColorRect
var _liste: VBoxContainer
var _defil: ScrollContainer  # la colonne de gauche défile quand il y a trop de lignes
var _titre: Label
var _texte: Label
var _vide: Label
var _equip_liste: VBoxContainer  # page Équipement, colonne de droite : emplacements, ou pièces disponibles
var _equip_cadre: PanelContainer  # cadre sous la liste des pièces : nom et description de la pièce survolée
var _cadre_nom: Label
var _cadre_texte: Label
var _equip_aide: Label
var _tri_aide: Label  # page Butin, sous la liste : le tri actuel
var _butin_tri := 0  # page Butin : 0 = par type, 1 = par prix, 2 = par moment du vol
const NOMS_TRI := ["type", "prix", "moment du vol"]


func _init() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS


func initialiser(joueur: Node) -> void:
	_joueur = joueur
	_construire()
	_fond.visible = false


func ajouter_note(titre: String, texte: String) -> void:
	_notes.append({"titre": titre if titre != "" else "Note", "texte": texte})


func ajouter_info(titre: String, texte: String) -> void:
	_infos.append({"titre": titre if titre != "" else "Info", "texte": texte})


# Les entrées de la page affichée.
func _entrees() -> Array:
	if _page == 3:
		return _joueur.call(&"passives_actives")
	if _page == 4:
		return _joueur.call(&"butin_entrees", _butin_tri)
	return _infos if _page == 1 else _notes


func est_ouvert() -> bool:
	return _ouvert


func _process(delta: float) -> void:
	if _joueur == null:
		return
	if Input.is_action_just_pressed(&"journal"):
		if _ouvert:
			_fermer()
		elif _peut_ouvrir():
			_ouvrir()
		return
	if not _ouvert:
		return
	# Les touches indiquées dans les textes suivent le périphérique utilisé (clavier ou manette).
	if Touches.manette != _manette_vue:
		_rafraichir()
	# Colonne de gauche : défile avec le stick droit (manette) ou PageHaut / PageBas (clavier). La molette marche aussi.
	var defile := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(defile) < 0.25:
		defile = 0.0
	if Input.is_physical_key_pressed(KEY_PAGEDOWN):
		defile = 1.0
	if Input.is_physical_key_pressed(KEY_PAGEUP):
		defile = -1.0
	if defile != 0.0:
		_defil.scroll_vertical += int(defile * 600.0 * delta)
	var crans := _lire_crans(delta)
	# Page Équipement, choix d'une pièce : gauche / droite ne changent pas de page.
	if _page == 2 and _equip_mode == 1:
		_gerer_choix_piece(crans.y)
		return
	# Gauche / droite : changer de page.
	var delta_page := crans.x
	if delta_page != 0:
		var nouvelle := clampi(_page + delta_page, 0, 4)
		if nouvelle != _page:
			_choix_pages[_page] = _choix
			_page = nouvelle
			_defil.scroll_vertical = 0
			_choix = int(_choix_pages[_page])
			_rafraichir()
		return
	if _page == 2:
		_gerer_emplacements(crans.y)
		return
	# Page Butin : la touche de validation change le tri (type, prix, moment du vol).
	if _page == 4 and _valider_presse():
		_butin_tri = (_butin_tri + 1) % NOMS_TRI.size()
		_choix = 0
		_defil.scroll_vertical = 0
		_rafraichir()
		return
	var delta_choix := crans.y
	if delta_choix != 0 and not _entrees().is_empty():
		_choix = clampi(_choix + delta_choix, 0, _entrees().size() - 1)
		_rafraichir()


# La navigation avance par crans, comme dans les dialogues : un cran dès qu'on pousse le stick (ou la croix),
# puis, si on le maintient, un autre cran après un délai. Il faut ramener le stick vers le centre pour repartir
# d'un nouveau cran. Retourne (cran horizontal, cran vertical), chacun -1, 0 ou 1. Un seul axe à la fois (le plus poussé).
func _lire_crans(delta: float) -> Vector2i:
	var vertical := Input.get_axis(&"avancer", &"reculer")
	var axe_ui := Input.get_axis(&"ui_up", &"ui_down")
	if absf(axe_ui) > absf(vertical):
		vertical = axe_ui
	var horizontal := Input.get_axis(&"gauche", &"droite")
	axe_ui = Input.get_axis(&"ui_left", &"ui_right")
	if absf(axe_ui) > absf(horizontal):
		horizontal = axe_ui
	if absf(horizontal) > absf(vertical):
		vertical = 0.0
	else:
		horizontal = 0.0
	return Vector2i(_cran(1, horizontal, delta), _cran(0, vertical, delta))


func _cran(i: int, axe: float, delta: float) -> int:
	if absf(axe) < SEUIL_RETOUR:
		_sens_cran[i] = 0
		return 0
	if absf(axe) < SEUIL_CRAN:
		return 0
	var sens := 1 if axe > 0.0 else -1
	if sens != int(_sens_cran[i]):
		# Premier cran, ou nouveau sens (sauf juste après l'ouverture : il faut d'abord lâcher le stick).
		var attendre := int(_sens_cran[i]) == 2
		if not attendre:
			_sens_cran[i] = sens
			_attente_cran[i] = float(_reglage(&"delai_premier_cran_dialogue", 0.5))
		return 0 if attendre else sens
	if int(_sens_cran[i]) != 2:
		_attente_cran[i] = float(_attente_cran[i]) - delta
		if float(_attente_cran[i]) <= 0.0:
			_attente_cran[i] = float(_reglage(&"delai_cran_dialogue", 0.35))
			return sens
	return 0


func _reglage(nom: StringName, defaut: Variant) -> Variant:
	var valeur: Variant = _joueur.get(nom)
	return defaut if valeur == null else valeur


# Pas de journal pendant une lecture de note, un focus sur un objet ou la roue de sélection.
func _peut_ouvrir() -> bool:
	if bool(_joueur.get(&"lecture_active")):
		return false
	if bool(_joueur.get(&"_focus_actif")) or bool(_joueur.get(&"_roue_ouverte")):
		return false
	return true


func _ouvrir() -> void:
	_ouvert = true
	_sens_cran = [2, 2]  # si le stick est déjà poussé à l'ouverture, on attend qu'il revienne au centre
	_choix = clampi(_choix, 0, maxi(_entrees().size() - 1, 0))
	_rafraichir()
	_fond.visible = true
	get_tree().paused = true
	_joueur.set(&"lecture_active", true)


func _fermer() -> void:
	_ouvert = false
	_equip_mode = 0
	_fond.visible = false
	get_tree().paused = false
	_joueur.set(&"lecture_active", false)


func _rafraichir() -> void:
	_manette_vue = Touches.manette
	# On retire les anciennes lignes tout de suite (sinon elles restent une image de plus et la liste défile vers le bas).
	for enfant in _liste.get_children():
		_liste.remove_child(enfant)
		enfant.queue_free()
	var entrees := _entrees()
	_choix = clampi(_choix, 0, maxi(entrees.size() - 1, 0))
	var page_equipement := _page == 2
	_titre.visible = not page_equipement
	_texte.visible = not page_equipement
	_equip_liste.visible = page_equipement
	_equip_aide.visible = page_equipement
	_tri_aide.visible = _page == 4
	_tri_aide.text = Touches.remplacer("Tri : %s   Changer le tri : {sauter}" % NOMS_TRI[_butin_tri])
	_equip_cadre.visible = page_equipement and _equip_mode == 1
	for i in _onglets.size():
		_onglets[i].add_theme_color_override(&"font_color", Color(1, 0.95, 0.75) if i == _page else Color(0.45, 0.45, 0.48))
	if _page == 2:
		_rafraichir_equipement()
		return
	_vide.text = "Aucune information pour l'instant." if _page == 1 else ("Aucune passive pour l'instant." if _page == 3 else ("Le sac est vide." if _page == 4 else "Aucune note pour l'instant."))
	for i in entrees.size():
		var ligne := Label.new()
		ligne.text = ("> " if i == _choix else "   ") + str(entrees[i]["titre"])
		ligne.add_theme_font_size_override(&"font_size", 24)
		var couleur_ligne := Color(1, 0.95, 0.75) if i == _choix else Color(0.6, 0.6, 0.62)
		if entrees[i].has("couleur"):
			couleur_ligne = Color(entrees[i]["couleur"]) if i == _choix else Color(entrees[i]["couleur"]).darkened(0.35)
		ligne.add_theme_color_override(&"font_color", couleur_ligne)
		_liste.add_child(ligne)
		if i == _choix:
			_defil.ensure_control_visible.call_deferred(ligne)
	_vide.visible = entrees.is_empty()
	if entrees.is_empty():
		_titre.text = ""
		_texte.text = ""
	else:
		_titre.text = str(entrees[_choix]["titre"])
		_titre.add_theme_color_override(&"font_color", Color(entrees[_choix]["couleur"]) if entrees[_choix].has("couleur") else Color(1, 0.95, 0.75))
		_texte.text = Touches.remplacer(str(entrees[_choix]["texte"]))


func _construire() -> void:
	_fond = ColorRect.new()
	_fond.color = Color(0.04, 0.05, 0.06, 0.94)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fond)
	var marge := MarginContainer.new()
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 36)
	_fond.add_child(marge)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override(&"separation", 14)
	marge.add_child(colonne)
	var entete := HBoxContainer.new()
	entete.add_theme_constant_override(&"separation", 32)
	colonne.add_child(entete)
	for nom_page in ["NOTES", "INFOS ET RUMEURS", "ÉQUIPEMENT", "PASSIVES", "BUTIN"]:
		var onglet := Label.new()
		onglet.text = nom_page
		onglet.add_theme_font_size_override(&"font_size", 32)
		entete.add_child(onglet)
		_onglets.append(onglet)
	var corps := HBoxContainer.new()
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override(&"separation", 30)
	colonne.add_child(corps)
	var gauche := VBoxContainer.new()
	gauche.custom_minimum_size = Vector2(440.0, 0.0)
	corps.add_child(gauche)
	_defil = ScrollContainer.new()
	_defil.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gauche.add_child(_defil)
	_liste = VBoxContainer.new()
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defil.add_child(_liste)
	_vide = Label.new()
	_vide.text = "Aucune note pour l'instant."
	_vide.add_theme_font_size_override(&"font_size", 22)
	_vide.add_theme_color_override(&"font_color", Color(0.6, 0.6, 0.62))
	gauche.add_child(_vide)
	_tri_aide = Label.new()
	_tri_aide.add_theme_font_size_override(&"font_size", 20)
	_tri_aide.add_theme_color_override(&"font_color", Color(0.6, 0.6, 0.62))
	gauche.add_child(_tri_aide)
	var droite := VBoxContainer.new()
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.add_theme_constant_override(&"separation", 10)
	corps.add_child(droite)
	_titre = Label.new()
	_titre.add_theme_font_size_override(&"font_size", 32)
	_titre.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75))
	droite.add_child(_titre)
	_texte = Label.new()
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texte.add_theme_font_size_override(&"font_size", 24)
	_texte.add_theme_color_override(&"font_color", Color(0.92, 0.92, 0.88))
	droite.add_child(_texte)
	# Page Équipement (colonne de droite) : la liste, le cadre de la pièce survolée, l'aide des touches.
	_equip_liste = VBoxContainer.new()
	droite.add_child(_equip_liste)
	_equip_cadre = PanelContainer.new()
	_equip_cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.add_child(_equip_cadre)
	var marge_cadre := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge_cadre.add_theme_constant_override("margin_" + cote, 10)
	_equip_cadre.add_child(marge_cadre)
	var contenu_cadre := VBoxContainer.new()
	contenu_cadre.add_theme_constant_override(&"separation", 6)
	marge_cadre.add_child(contenu_cadre)
	_cadre_nom = Label.new()
	_cadre_nom.add_theme_font_size_override(&"font_size", 26)
	_cadre_nom.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75))
	contenu_cadre.add_child(_cadre_nom)
	_cadre_texte = Label.new()
	_cadre_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cadre_texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cadre_texte.add_theme_font_size_override(&"font_size", 20)
	_cadre_texte.add_theme_color_override(&"font_color", Color(0.92, 0.92, 0.88))
	contenu_cadre.add_child(_cadre_texte)
	_equip_aide = Label.new()
	_equip_aide.add_theme_font_size_override(&"font_size", 20)
	_equip_aide.add_theme_color_override(&"font_color", Color(0.6, 0.6, 0.62))
	droite.add_child(_equip_aide)


# ---- Page Équipement ----

# Les choix possibles pour un emplacement : la pièce portée en premier (pour voir ses bonus et sa passive), puis les pièces du sac
# qui vont dedans, puis « Retirer » (null) si une pièce est portée. Les armes ne se retirent jamais (on les échange seulement).
func _options_emplacement(slot: int) -> Array:
	var options: Array = []
	var portee_ici = _joueur.get(&"pieces_portees")[slot]
	if portee_ici != null:
		options.append(portee_ici)
	for piece in _joueur.get(&"pieces_sac"):
		if piece != null and int(piece.emplacement) == slot:
			options.append(piece)
	var portee = _joueur.get(&"pieces_portees")[slot]
	if portee != null and slot >= 2:
		options.append(null)
	return options


func _valider_presse() -> bool:
	return Input.is_action_just_pressed(&"sauter") or Input.is_action_just_pressed(&"interagir")


func _gerer_emplacements(delta: int) -> void:
	if delta != 0:
		_equip_slot = clampi(_equip_slot + delta, 0, 5)
		_rafraichir()
	elif Input.is_action_just_pressed(&"pencher"):
		var portee = _joueur.get(&"pieces_portees")[_equip_slot]
		if portee != null and bool(_joueur.call(&"debloquer_maitrise", portee)):
			_rafraichir()
	elif _valider_presse():
		if not _options_emplacement(_equip_slot).is_empty():
			_equip_mode = 1
			_equip_option = 0
			_rafraichir()


func _gerer_choix_piece(delta: int) -> void:
	var options := _options_emplacement(_equip_slot)
	if delta != 0 and not options.is_empty():
		_equip_option = clampi(_equip_option + delta, 0, options.size() - 1)
		_rafraichir()
	elif Input.is_action_just_pressed(&"pencher") and not options.is_empty():
		var choisie = options[clampi(_equip_option, 0, options.size() - 1)]
		if choisie != null and bool(_joueur.call(&"debloquer_maitrise", choisie)):
			_rafraichir()
	elif Input.is_action_just_pressed(&"ui_cancel") or Input.is_action_just_pressed(&"esquiver"):
		_equip_mode = 0
		_rafraichir()
	elif _valider_presse() and not options.is_empty():
		var choix = options[clampi(_equip_option, 0, options.size() - 1)]
		if choix == null:
			_joueur.call(&"retirer_piece", _equip_slot)
		else:
			_joueur.call(&"equiper_depuis_sac", choix)
		_equip_mode = 0
		_rafraichir()


# « 60 / 100 » : la jauge du palier en cours, ou « maîtrisée » quand tous les paliers sont atteints.
func _jauge_courte(piece) -> String:
	if int(_joueur.call(&"palier_atteint", piece)) >= piece.paliers.size():
		return "maîtrisée"
	if bool(_joueur.call(&"jauge_pleine", piece)):
		return "PLEINE"
	var jauge: Vector2i = _joueur.call(&"jauge_maitrise", piece)
	return "%d / %d" % [jauge.x, jauge.y]


# Description, maîtrise (jauge, paliers et leurs bonus permanents) et passive d'une pièce.
func _texte_cadre_piece(piece) -> String:
	var lignes: Array[String] = []
	if str(piece.description) != "":
		lignes.append(str(piece.description))
	if not piece.paliers.is_empty():
		var atteint := int(_joueur.call(&"palier_atteint", piece))
		lignes.append("")
		lignes.append("Maîtrise : " + _jauge_courte(piece))
		if bool(_joueur.call(&"jauge_pleine", piece)):
			if int(_joueur.get(&"points_competence")) > 0:
				lignes.append(Touches.remplacer("Appuie sur {pencher} pour débloquer (1 point de compétence)."))
			else:
				lignes.append("Jauge pleine : il te faut 1 point de compétence pour débloquer.")
		for i in piece.paliers.size():
			var palier = piece.paliers[i]
			var ligne := "Palier %d (%d pts)" % [i + 1, int(palier.points_requis)]
			if i < atteint:
				ligne += "  (débloqué)"
			lignes.append(ligne)
	if str(piece.passive_nom) != "":
		var suite := "permanente" if int(_joueur.call(&"palier_atteint", piece)) >= 1 else "active quand portée"
		lignes.append("")
		lignes.append("Passive : %s (%s)" % [piece.passive_nom, suite])
		lignes.append(str(piece.passive_description))
	return "\n".join(lignes)


# Un nombre sans décimale inutile : 100 ou 12,5.
func _aide_defilement() -> String:
	return "   Défiler les caractéristiques : " + ("stick droit" if Touches.manette else "PageHaut / PageBas")


func _nombre(valeur: float) -> String:
	if absf(valeur - roundf(valeur)) < 0.05:
		return str(int(roundf(valeur)))
	return ("%.1f" % valeur).replace(".", ",")


func _ligne_titre(texte: String, actif: bool) -> Label:
	var ligne := Label.new()
	ligne.text = ("> " if actif else "   ") + texte
	ligne.add_theme_font_size_override(&"font_size", 24)
	ligne.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75) if actif else Color(0.6, 0.6, 0.62))
	return ligne


func _rafraichir_equipement() -> void:
	_vide.visible = false
	var portees: Array = _joueur.get(&"pieces_portees")
	var noms: Array = PieceEquipement.NOMS_EMPLACEMENTS
	for enfant in _equip_liste.get_children():
		enfant.queue_free()
	var survol = null  # la pièce survolée dans la liste de choix (null = « Retirer »)
	var apercu := false
	if _equip_mode == 0:
		# Colonne de droite : les 6 emplacements et ce qui est porté.
		for i in 6:
			var portee = portees[i]
			var texte: String = str(noms[i]) + " : " + (portee.nom if portee != null else "vide")
			if portee != null and not portee.paliers.is_empty():
				texte += "   " + _jauge_courte(portee)
			_equip_liste.add_child(_ligne_titre(texte, i == _equip_slot))
	else:
		# La liste des emplacements est remplacée par les pièces disponibles pour l'emplacement choisi.
		var options := _options_emplacement(_equip_slot)
		_equip_option = clampi(_equip_option, 0, maxi(options.size() - 1, 0))
		var entete := Label.new()
		entete.text = str(noms[_equip_slot])
		entete.add_theme_font_size_override(&"font_size", 26)
		_equip_liste.add_child(entete)
		for i in options.size():
			var nom_option: String = "Retirer" if options[i] == null else str(options[i].nom)
			if options[i] != null and options[i] == portees[_equip_slot]:
				nom_option += " (portée)"
			_equip_liste.add_child(_ligne_titre(nom_option, i == _equip_option))
		if not options.is_empty():
			survol = options[_equip_option]
			apercu = true
			if survol == null:
				_cadre_nom.text = "Retirer"
				_cadre_texte.text = "Laisser l'emplacement vide. La pièce retourne dans le sac."
			else:
				_cadre_nom.text = str(survol.nom)
				_cadre_texte.text = _texte_cadre_piece(survol)
	# Colonne de gauche : le niveau et les points de compétence (plus de stats).
	var niveau_ligne := _ligne_titre("Niveau %d" % int(_joueur.get(&"niveau")), false)
	niveau_ligne.text = "Niveau %d   (XP %d / %d)" % [int(_joueur.get(&"niveau")), int(_joueur.get(&"xp")), int(_joueur.call(&"xp_pour_niveau_suivant"))]
	niveau_ligne.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.35))
	_liste.add_child(niveau_ligne)
	var points_ligne := _ligne_titre("", false)
	points_ligne.text = "Points de compétence : %d" % int(_joueur.get(&"points_competence"))
	points_ligne.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.35))
	_liste.add_child(points_ligne)
	# Les caractéristiques du joueur, avec l'aperçu du changement quand on survole une pièce (vert = mieux, rouge = moins bien).
	var actuelles: Array = _joueur.call(&"valeurs_stats")
	var apres_liste: Array = actuelles
	if apercu:
		apres_liste = _joueur.call(&"valeurs_stats", true, _equip_slot, survol)
	# Seules les caractéristiques de base sont affichées ici (vie, endurance, magie, puissance et vitesse d'attaque) ; le reste est dans PASSIVES.
	for i in mini(actuelles.size(), 5):
		var avant: float = actuelles[i][1]
		var apres: float = apres_liste[i][1]
		var unite: String = actuelles[i][2]
		var ligne := "%s : %s%s" % [actuelles[i][0], _nombre(avant), unite]
		if absf(apres - avant) > 0.04:
			ligne += "  >  %s%s" % [_nombre(apres), unite]
		var etiquette := _ligne_titre(ligne, false)
		etiquette.text = ligne
		var couleur := Color(0.92, 0.92, 0.88)
		if absf(apres - avant) > 0.04:
			var mieux: bool = (apres > avant) == bool(actuelles[i][3])
			couleur = Color(0.55, 0.9, 0.55) if mieux else Color(0.95, 0.5, 0.45)
		etiquette.add_theme_color_override(&"font_color", couleur)
		_liste.add_child(etiquette)
	if _equip_mode == 0:
		_equip_aide.text = Touches.remplacer("Choisir : {sauter}") + _aide_defilement()
	else:
		_equip_aide.text = Touches.remplacer("Équiper : {sauter}   Retour : ") + ("B" if Touches.manette else "Échap") + _aide_defilement()
