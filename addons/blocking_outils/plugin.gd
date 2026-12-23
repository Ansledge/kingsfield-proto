@tool
extends EditorPlugin

# Palette de pièces (onglet "Pièces" à côté de Scène).
# On choisit une pièce, puis on clique dans la vue 3D : elle est posée là où on clique, sous le noeud "Decor".
# Une pièce fantôme suit la souris et montre où elle sera posée. R la tourne de 90 degrés.
# Échap (ou re-cliquer sur le bouton) arrête la pose.

const MODES_PAS := [["Libre", 0.0], ["0,1 m", 0.1], ["0,5 m", 0.5], ["1 m", 1.0]]
const MODES_ROT := [["90°", 90.0], ["45°", 45.0], ["15°", 15.0], ["Libre", 0.0]]
# Les 20 premières sont les pièces de la macro et de la circulation moyenne (palette courte). Les suivantes sont repliées dans « Détails ».
# Une entrée peut avoir un 3e élément : le preset de la pièce choisi d'office (ex. Conduit = format Conduit du Passage).
const NB_PRINCIPALES := 20
# Le bouton « Placer le joueur » n'est pas une pièce : un clic déplace le nœud Joueur de la scène à l'endroit visé.
const NOM_PLACER_JOUEUR := "Placer le joueur"
# Le bouton « Tracer une ronde » : chaque clic ajoute une étape à la patrouille du garde sélectionné.
const NOM_RONDE := "Tracer une ronde"
const PIECES := [
	["Sol auto", "res://blocking/sol_auto.tscn"],
	["Plateau", "res://blocking/plateau.tscn"],
	["Bâtiment", "res://blocking/batiment.tscn"],
	["Toit", "res://blocking/toit.tscn"],
	["Escalier", "res://blocking/escalier.tscn"],
	["Rampe", "res://blocking/rampe.tscn"],
	["Arche", "res://blocking/arche.tscn"],
	["Passage", "res://blocking/passage.tscn"],
	["Conduit", "res://blocking/passage.tscn", 4],
	["Cheminée", "res://blocking/passage.tscn", 5],
	["Pont", "res://blocking/pont.tscn"],
	["Échelle", "res://blocking/echelle.tscn"],
	["Corniche", "res://blocking/corniche.tscn"],
	["Balcon", "res://blocking/balcon.tscn"],
	["Eau", "res://blocking/eau.tscn"],
	["Coffre", "res://blocking/coffre_equipement.tscn"],
	["Garde", "res://scenes/garde.tscn"],
	["PNJ", "res://scenes/pnj.tscn"],
	["Tracer une ronde", "@ronde"],
	["Placer le joueur", "@joueur"],
	["Mur", "res://blocking/mur.tscn"],
	["Muret", "res://blocking/muret.tscn"],
	["Cloison", "res://blocking/cloison.tscn"],
	["Caisse", "res://blocking/caisse.tscn"],
	["Colonne", "res://blocking/colonne.tscn"],
	["Arbre", "res://blocking/arbre.tscn"],
	["Levier", "res://blocking/levier.tscn"],
]

var _panneau: VBoxContainer
var _defilement: ScrollContainer
var _aide: Label
var _statut: Label
var _groupe := ButtonGroup.new()
var _scene_choisie: PackedScene = null
var _nom_choisi := ""
var _fantome: Node3D = null
var _lacet := 0.0
const CURSEUR_AU_COIN := false
var _toit_quart := 0   # toit calé sur un bloc : quarts de tour choisis avec R (0 à 3)
var _toit_point := Vector3.ZERO
var _dernier_point := Vector3.ZERO
var _boite_touchee: Node = null
var _boite_eau: CSGBox3D = null   # meilleure boite d'eau touchée par le rayon (à part des autres blocs)
var _t_eau := INF
# Vision rayons X : les blocs de la première couche autour de la souris deviennent transparents.
const XRAY_ALPHA := 0.12   # opacité d'un bloc rendu transparent
var _xray_materiaux := {}   # matériau d'origine -> sa version transparente
var _xray := false
var _xray_rayon := 140.0   # rayon du cercle, en pixels
var _xray_fantomes := {}   # bloc devenu transparent -> liste de [forme, matériau d'origine]
var _xray_clic := false    # vrai : les blocs transparents sont ignorés (on clique à travers)
var _xray_cercle: Control
var _xray_bouton: Button
var _xray_temps := 0
var _xray_etat := {}
var _xray_derniere := Vector4(INF, INF, INF, INF)
var _preset_valeur := -1   # preset choisi avec T (-1 = celui par défaut de la pièce)
var _preset_nom := ""
var _modele := {}   # réglages copiés par la pipette (Ctrl + clic sur une pièce)
var _boutons_pieces: Array[Button] = []
var _menu_tailles: OptionButton
var _poignees: EditorNode3DGizmoPlugin
const POIGNEES := preload("res://addons/blocking_outils/poignees.gd")
const CREUSAGE := preload("res://blocking/creusage.gd")
var _y_support := 0.0   # hauteur du dessus du sol ou du plateau visé (outil Plateau)
# Étirement : clic gauche maintenu après la pose (la pièce grandit vers la souris).
var _etire: Node3D = null
var _etire_regle := {}
var _etire_centre := Vector3.ZERO
var _etire_ancre := Vector3.ZERO   # coin de départ de la pièce (le point cliqué)
var _etire_lacet := 0.0
var _etire_e0 := Vector2.ZERO
var _etire_dernier := Vector2(-1.0, -1.0)
var _etire_maj := false
# Redimensionnement d'une pièce déjà posée (Maj + clic maintenu).
var _red_piece: Node3D = null
var _red_regle := {}
var _red_e0 := Vector2.ZERO
var _red_centre := Vector3.ZERO
var _red_basis := Basis.IDENTITY
var _red_signe := Vector2.ONE
var _red_fixe := Vector2.ZERO
var _red_ecran0 := Vector2.ZERO
var _red_actif := false
var _red_avant := {}
var _red_dernier := Vector2(-1.0, -1.0)
var _mode_pas := 2   # 0 libre, 1 = 0,1 m, 2 = 0,5 m, 3 = 1 m
var _groupe_pas := ButtonGroup.new()
var _boutons_pas: Array[Button] = []
var _mode_rot := 0   # 0 = 90 degrés, 1 = 45, 2 = 15, 3 = libre
var _groupe_rot := ButtonGroup.new()
var _boutons_rot: Array[Button] = []
var _etire_aligne := true
var _lasso_actif := false   # un clic dans la vue 3D est en cours : simple clic ou rectangle de sélection
var _lasso_debut := Vector2.ZERO
var _lasso_piece: Node = null
var _lasso_maj := false


func _enter_tree() -> void:
	_groupe.allow_unpress = true
	_panneau = VBoxContainer.new()
	_panneau.name = "Pièces"
	_aide = Label.new()
	_aide.text = "Choisis une pièce, puis clique dans la vue 3D. R tourne la pièce, T change son preset. Ctrl + clic sur une pièce posée : la reprendre comme modèle. Sélectionne un bloc et tire sur ses poignées pour l'étirer. On pose en continu : Échap arrête, Maj + clic pose une dernière pièce puis arrête."
	_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aide.custom_minimum_size = Vector2(160, 0)
	_panneau.add_child(_aide)
	_statut = Label.new()
	_statut.text = "Aucune pièce choisie : la vue 3D est normale."
	_statut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_statut.custom_minimum_size = Vector2(160, 0)
	_panneau.add_child(_statut)
	var arret := Button.new()
	arret.text = "Arrêter la pose (Échap)"
	arret.pressed.connect(_arreter)
	_panneau.add_child(arret)
	var titre_pas := Label.new()
	titre_pas.text = "Aimantation (touche G pour changer) :"
	titre_pas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre_pas.custom_minimum_size = Vector2(160, 0)
	_panneau.add_child(titre_pas)
	var ligne_pas := HBoxContainer.new()
	_panneau.add_child(ligne_pas)
	for i in range(MODES_PAS.size()):
		var bouton_pas := Button.new()
		bouton_pas.text = MODES_PAS[i][0]
		bouton_pas.toggle_mode = true
		bouton_pas.button_group = _groupe_pas
		bouton_pas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton_pas.pressed.connect(_choisir_pas.bind(i))
		ligne_pas.add_child(bouton_pas)
		_boutons_pas.append(bouton_pas)
	var titre_rot := Label.new()
	titre_rot.text = "Rotation (R tourne, Maj + R dans l'autre sens) :"
	titre_rot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre_rot.custom_minimum_size = Vector2(160, 0)
	_panneau.add_child(titre_rot)
	var ligne_rot := HBoxContainer.new()
	_panneau.add_child(ligne_rot)
	for i in range(MODES_ROT.size()):
		var bouton_rot := Button.new()
		bouton_rot.text = MODES_ROT[i][0]
		bouton_rot.toggle_mode = true
		bouton_rot.button_group = _groupe_rot
		bouton_rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton_rot.pressed.connect(_choisir_rot.bind(i))
		ligne_rot.add_child(bouton_rot)
		_boutons_rot.append(bouton_rot)
	var case_grille := CheckBox.new()
	case_grille.text = "Quadrillage 1 m"
	case_grille.tooltip_text = "Affiche un quadrillage de mesures sur les blocs : trait fin tous les 1 m, trait marqué tous les 5 m. Visible aussi en jeu."
	var mat_grille := load("res://blocking/mat_grille.tres") as ShaderMaterial
	if mat_grille != null:
		case_grille.button_pressed = bool(mat_grille.get_shader_parameter("actif"))
	case_grille.toggled.connect(_basculer_grille)
	_panneau.add_child(case_grille)
	var nettoyer := Button.new()
	nettoyer.text = "Arrondir les positions"
	nettoyer.tooltip_text = "Recale sur le pas d'aimantation (0,1 m au minimum) les pièces sélectionnées, ou toutes les pièces si rien n'est sélectionné."
	nettoyer.pressed.connect(_arrondir_pieces)
	_panneau.add_child(nettoyer)
	var importer := Button.new()
	importer.text = "Importer un quartier"
	importer.tooltip_text = "Ouvre un fichier .json du Générateur de quartiers et en fait une nouvelle scène dans le dossier scenes. Aucune scène existante n'est modifiée."
	importer.pressed.connect(_choisir_quartier)
	_panneau.add_child(importer)
	_xray_bouton = Button.new()
	_xray_bouton.text = "Vision rayons X (touche X)"
	_xray_bouton.toggle_mode = true
	_xray_bouton.tooltip_text = "Rend transparente la première couche de blocs autour de la souris, pour voir et cliquer à l'intérieur. X pour activer ou couper."
	_xray_bouton.toggled.connect(_xray_regler)
	_panneau.add_child(_xray_bouton)
	var ligne_xray := HBoxContainer.new()
	_panneau.add_child(ligne_xray)
	var titre_xray := Label.new()
	titre_xray.text = "Taille du cercle"
	ligne_xray.add_child(titre_xray)
	var curseur_xray := HSlider.new()
	curseur_xray.min_value = 40.0
	curseur_xray.max_value = 400.0
	curseur_xray.step = 10.0
	var enregistre_xray: Variant = EditorInterface.get_editor_settings().get_project_metadata("blocking_outils", "xray_rayon", 140.0)
	_xray_rayon = clampf(float(enregistre_xray), 40.0, 400.0)
	curseur_xray.value = _xray_rayon
	curseur_xray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curseur_xray.custom_minimum_size = Vector2(80, 0)
	curseur_xray.value_changed.connect(func(v: float) -> void:
		_xray_rayon = v
		EditorInterface.get_editor_settings().set_project_metadata("blocking_outils", "xray_rayon", v))
	ligne_xray.add_child(curseur_xray)
	scene_changed.connect(_scene_changee)
	var enregistre: Variant = EditorInterface.get_editor_settings().get_project_metadata("blocking_outils", "mode_pas", 2)
	_mode_pas = clampi(int(enregistre), 0, MODES_PAS.size() - 1)
	_choisir_pas(_mode_pas)
	var enregistre_rot: Variant = EditorInterface.get_editor_settings().get_project_metadata("blocking_outils", "mode_rot", 0)
	_mode_rot = clampi(int(enregistre_rot), 0, MODES_ROT.size() - 1)
	_choisir_rot(_mode_rot)
	var grille := GridContainer.new()
	grille.columns = 2
	_panneau.add_child(grille)
	_menu_tailles = OptionButton.new()
	_menu_tailles.tooltip_text = "Taille toute faite de la pièce choisie (comme la touche T)."
	_menu_tailles.item_selected.connect(_menu_taille_choisie)
	_menu_tailles.visible = false
	_panneau.add_child(_menu_tailles)
	var bouton_details := Button.new()
	bouton_details.text = "Détails (autres pièces)"
	bouton_details.toggle_mode = true
	_panneau.add_child(bouton_details)
	var grille_details := GridContainer.new()
	grille_details.columns = 2
	grille_details.visible = false
	_panneau.add_child(grille_details)
	bouton_details.toggled.connect(func(ouvert: bool) -> void: grille_details.visible = ouvert)
	for i in range(PIECES.size()):
		var p: Array = PIECES[i]
		var bouton := Button.new()
		bouton.text = p[0]
		bouton.toggle_mode = true
		bouton.button_group = _groupe
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton.toggled.connect(_bouton_change.bind(p[0], p[1], int(p[2]) if p.size() > 2 else -1))
		(grille if i < NB_PRINCIPALES else grille_details).add_child(bouton)
		_boutons_pieces.append(bouton)
	# Le panneau est dans une zone qui défile : un ascenseur apparaît quand les boutons dépassent.
	_panneau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defilement = ScrollContainer.new()
	_defilement.name = "Pièces"
	_defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_defilement.add_child(_panneau)
	add_control_to_dock(DOCK_SLOT_LEFT_UL, _defilement)
	_poignees = POIGNEES.new()
	_poignees.editeur = self
	add_node_3d_gizmo_plugin(_poignees)


# Allume ou éteint le quadrillage (matériau commun, enregistré pour que le jeu suive aussi).
func _basculer_grille(actif: bool) -> void:
	var mat := load("res://blocking/mat_grille.tres") as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("actif", actif)
	ResourceSaver.save(mat, "res://blocking/mat_grille.tres")


func _exit_tree() -> void:
	if _fenetre_import != null and is_instance_valid(_fenetre_import):
		_fenetre_import.queue_free()
		_fenetre_import = null
	if _poignees != null:
		remove_node_3d_gizmo_plugin(_poignees)
		_poignees = null
	if Engine.has_meta("blocking_pas"):
		Engine.remove_meta("blocking_pas")
	_supprimer_fantome()
	_xray_regler(false)
	if _defilement != null:
		remove_control_from_docks(_defilement)
		_defilement.queue_free()
		_defilement = null
		_panneau = null


func _trouver_decor() -> Node:
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return null
	var decor := racine.find_child("Decor", true, false)
	return decor if decor != null else racine


func _montrer_statut() -> void:
	if _statut == null:
		return
	if _scene_choisie != null and _nom_choisi == NOM_RONDE and is_instance_valid(_ronde_point):
		_statut.text = "RONDE DE " + String(_ronde_garde.name) + (" (en boucle)" if _ronde_point.boucle else " (aller-retour)") \
				+ ". Clique les étapes au sol, dans l'ordre. T change entre aller-retour et boucle. Ctrl+Z enlève la dernière étape. Échap termine."
	elif _scene_choisie != null and _nom_choisi == NOM_PLACER_JOUEUR:
		_statut.text = "PLACER LE JOUEUR : clique à l'endroit où tu veux le mettre. Échap annule."
	elif _scene_choisie != null:
		var detail: String = (" (" + _preset_nom + ")") if _preset_nom != "" else ""
		_statut.text = "POSE EN COURS : " + _nom_choisi + detail + ". Clique pour poser en continu, Échap pour arrêter. R tourne, T change le preset."
	else:
		_statut.text = "Aucune pièce choisie : la vue 3D est normale."


func _bouton_change(actif: bool, nom: String, chemin: String, preset: int = -1) -> void:
	if actif:
		if chemin == "@ronde" and not _choisir_garde_ronde():
			EditorInterface.get_editor_toaster().push_toast("Sélectionne d'abord un garde ou un PNJ, puis clique sur « Tracer une ronde ».", EditorToaster.SEVERITY_WARNING)
			_arreter.call_deferred()
			return
		_supprimer_fantome()
		_preset_valeur = preset
		_preset_nom = nom if preset >= 0 else ""
		_modele.clear()
		if chemin == "@joueur":
			_scene_choisie = _scene_marqueur_joueur()
		elif chemin == "@ronde":
			_scene_choisie = _scene_marqueur_etape()
		else:
			_scene_choisie = load(chemin)
		_nom_choisi = nom
		_remplir_menu_tailles()
		# Il faut qu'un noeud soit sélectionné pour que la vue 3D nous envoie les clics.
		var decor: Node = _ronde_garde if chemin == "@ronde" else _trouver_decor()
		if decor != null:
			EditorInterface.get_selection().clear()
			EditorInterface.get_selection().add_node(decor)
	elif _nom_choisi == nom:
		_supprimer_fantome()
		_scene_choisie = null
		_nom_choisi = ""
		_menu_tailles.visible = false
	_montrer_statut()


# ---- Tracer une ronde ----

var _ronde_garde: Node3D = null
var _ronde_point: PointRoutine = null


# Le garde sélectionné (ou un de ses points) et son point de patrouille. Faux si aucun garde n'est sélectionné.
func _choisir_garde_ronde() -> bool:
	_ronde_garde = null
	_ronde_point = null
	var racine := EditorInterface.get_edited_scene_root()
	for noeud in EditorInterface.get_selection().get_selected_nodes():
		var n: Node = noeud
		var point_choisi: PointRoutine = null
		while n != null and n != racine:
			if n is PointRoutine:
				point_choisi = n as PointRoutine
			if n is CharacterBody3D and "apparence" in n:
				var points: Array[PointRoutine] = []
				for enfant in n.get_children():
					if enfant is PointRoutine:
						points.append(enfant as PointRoutine)
				if points.is_empty():
					return false
				if point_choisi == null:
					# Une patrouille existante est continuée. Sinon on transforme le premier point (son poste).
					point_choisi = points[0]
					for p in points:
						if p.comportement == PointRoutine.Comportement.PATROUILLE:
							point_choisi = p
							break
				_ronde_garde = n as Node3D
				_ronde_point = point_choisi
				return true
			n = n.get_parent()
	return false


func _scene_marqueur_etape() -> PackedScene:
	var racine := Node3D.new()
	racine.name = "MarqueurEtape"
	var forme := MeshInstance3D.new()
	var disque := CylinderMesh.new()
	disque.top_radius = 0.45
	disque.bottom_radius = 0.45
	disque.height = 0.06
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(1.0, 0.7, 0.3, 0.7)
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disque.material = materiau
	forme.mesh = disque
	forme.position.y = 0.05
	racine.add_child(forme)
	forme.owner = racine
	var scene := PackedScene.new()
	scene.pack(racine)
	racine.free()
	return scene


# Un clic : une étape de plus. Une seule action d'annulation par étape.
func _ajouter_etape(point: Vector3) -> void:
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null or not is_instance_valid(_ronde_garde) or not is_instance_valid(_ronde_point) or not _ronde_point.is_inside_tree():
		_arreter.call_deferred()
		return
	var etape := EtapePatrouille.new()
	etape.name = "Etape"
	etape.position = _ronde_point.global_transform.affine_inverse() * (point + Vector3.UP * 0.05)
	var annuler := get_undo_redo()
	annuler.create_action("Ajouter une étape à la ronde")
	if _ronde_garde != racine and not racine.is_editable_instance(_ronde_garde):
		# Sans cela, Godot n'enregistre pas ce qu'on change à l'intérieur du garde.
		annuler.add_do_method(racine, "set_editable_instance", _ronde_garde, true)
	if _ronde_point.comportement != PointRoutine.Comportement.PATROUILLE:
		annuler.add_do_property(_ronde_point, "comportement", PointRoutine.Comportement.PATROUILLE)
		annuler.add_undo_property(_ronde_point, "comportement", _ronde_point.comportement)
	annuler.add_do_method(_ronde_point, "add_child", etape, true)
	annuler.add_do_method(etape, "set_owner", racine)
	annuler.add_do_reference(etape)
	annuler.add_undo_method(_ronde_point, "remove_child", etape)
	annuler.commit_action()
	EditorInterface.mark_scene_as_unsaved()


func _changer_boucle() -> void:
	if not is_instance_valid(_ronde_point):
		return
	var racine := EditorInterface.get_edited_scene_root()
	var annuler := get_undo_redo()
	annuler.create_action("Ronde : aller-retour ou boucle")
	if racine != null and _ronde_garde != racine and not racine.is_editable_instance(_ronde_garde):
		annuler.add_do_method(racine, "set_editable_instance", _ronde_garde, true)
	annuler.add_do_property(_ronde_point, "boucle", not _ronde_point.boucle)
	annuler.add_undo_property(_ronde_point, "boucle", _ronde_point.boucle)
	annuler.commit_action()
	EditorInterface.mark_scene_as_unsaved()
	_montrer_statut()


# Le « fantôme » du bouton Placer le joueur : une capsule bleue transparente de la taille du joueur (origine aux pieds).
func _scene_marqueur_joueur() -> PackedScene:
	var racine := Node3D.new()
	racine.name = "MarqueurJoueur"
	var forme := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(0.2, 0.6, 1.0, 0.5)
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	capsule.material = materiau
	forme.mesh = capsule
	forme.position.y = 0.9
	racine.add_child(forme)
	forme.owner = racine
	var scene := PackedScene.new()
	scene.pack(racine)
	racine.free()
	return scene


# Déplace le joueur de la scène sur le point visé (ses pieds sur le point). Annulable avec Ctrl+Z.
func _placer_joueur(point: Vector3) -> void:
	var racine := EditorInterface.get_edited_scene_root()
	var joueur: Node3D = null
	if racine != null:
		joueur = racine.find_child("Joueur", true, false) as Node3D
	if joueur == null:
		EditorInterface.get_editor_toaster().push_toast("Il n'y a pas de nœud « Joueur » dans cette scène.", EditorToaster.SEVERITY_WARNING)
		return
	var hauteur := 1.8
	var valeur: Variant = joueur.get("hauteur_debout")
	if valeur != null:
		hauteur = float(valeur)
	var voulue := point + Vector3.UP * (hauteur * 0.5 + 0.02)
	var annuler := get_undo_redo()
	annuler.create_action("Placer le joueur")
	annuler.add_do_property(joueur, "global_position", voulue)
	annuler.add_undo_property(joueur, "global_position", joueur.global_position)
	annuler.commit_action()
	EditorInterface.mark_scene_as_unsaved()
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(joueur)


# On passe à une autre scène : la pose en cours s'arrête. Sinon le fantôme, resté dans l'ancienne scène,
# provoquait une erreur « !is_inside_tree() » à chaque mouvement de souris.
func _scene_changee(_racine: Node) -> void:
	_xray_fantomes.clear()
	_xray_etat.clear()
	_red_piece = null
	_red_actif = false
	_etire = null
	_lasso_actif = false
	_lasso_piece = null
	_ronde_garde = null
	_ronde_point = null
	_arreter()


func _arreter() -> void:
	_finir_etirement(false)
	_supprimer_fantome()
	var pressed := _groupe.get_pressed_button()
	if pressed != null:
		pressed.button_pressed = false
	_scene_choisie = null
	_nom_choisi = ""
	_menu_tailles.visible = false
	_montrer_statut()


func _handles(_objet: Object) -> bool:
	return _scene_choisie != null


# Rayon contre une boite droite : renvoie la distance, ou -1.
func _rayon_boite(origine: Vector3, direction: Vector3, zone: AABB) -> float:
	var t_min := 0.0
	var t_max := INF
	for axe in 3:
		var o := origine[axe]
		var d := direction[axe]
		var debut := zone.position[axe]
		var fin := zone.end[axe]
		if absf(d) < 0.00001:
			if o < debut or o > fin:
				return -1.0
		else:
			var t1 := (debut - o) / d
			var t2 := (fin - o) / d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return -1.0
	return t_min


# Intervalle [entrée, sortie] du rayon dans une boite (x = entrée, y = sortie, peut être négatif). Vide : x > y.
func _intervalle_boite(origine: Vector3, direction: Vector3, zone: AABB) -> Vector2:
	var t_min := -INF
	var t_max := INF
	for axe in 3:
		var o := origine[axe]
		var d := direction[axe]
		var debut := zone.position[axe]
		var fin := zone.end[axe]
		if absf(d) < 0.00001:
			if o < debut or o > fin:
				return Vector2(INF, -INF)
		else:
			var t1 := (debut - o) / d
			var t2 := (fin - o) / d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return Vector2(INF, -INF)
	return Vector2(t_min, t_max)


# Premier point plein du rayon dans un bloc creusé : on saute les creux (enfants « Trou »). -1 s'il n'y a que du vide.
func _t_hors_trous(boite: CSGBox3D, origine: Vector3, direction: Vector3, t_entree: float, t_sortie: float) -> float:
	var trous: Array[Vector2] = []
	for enfant in boite.get_children():
		if not String(enfant.name).begins_with("Trou") or not (enfant is CSGShape3D) or not enfant.is_inside_tree():
			continue
		var taille := Vector3.ZERO
		if enfant is CSGBox3D:
			taille = (enfant as CSGBox3D).size
		elif enfant is CSGCylinder3D:
			var cylindre := enfant as CSGCylinder3D
			taille = Vector3(cylindre.radius * 2.0, cylindre.height, cylindre.radius * 2.0)
		else:
			continue
		var inv := (enfant as Node3D).global_transform.affine_inverse()
		var intervalle := _intervalle_boite(inv * origine, inv.basis * direction, AABB(-taille * 0.5, taille))
		if intervalle.x <= intervalle.y:
			trous.append(intervalle)
	if trous.is_empty():
		return t_entree
	var courant := t_entree
	for _i in range(trous.size() + 1):
		var dedans := false
		for intervalle in trous:
			if intervalle.x <= courant + 0.0005 and courant < intervalle.y - 0.0005:
				courant = intervalle.y
				dedans = true
		if not dedans:
			break
	if courant >= t_sortie - 0.0005:
		return -1.0
	return courant


# Clic sur de l'eau : choisit entre l'eau et le bloc touché par le même rayon (pour que le bloc reste facile à cliquer).
# - Rien d'autre touché, ou seulement le Sol auto : l'eau.
# - Bloc dans la zone creusée par l'eau (si « Creuser les blocs ») : l'eau.
# - Bloc plongé dans l'eau (sous la surface) : le bloc.
# - Sinon : le plus proche des deux.
func _eau_gagne(t_bloc: float, origine: Vector3, direction: Vector3) -> bool:
	if t_bloc == INF or _boite_touchee == null:
		return true
	var n: Node = _boite_touchee
	while n != null:
		if n.is_in_group("blocking_sol_auto"):
			return true
		n = n.get_parent()
	var piece_eau: Node = _boite_eau.get_parent()
	while piece_eau != null and not piece_eau.is_in_group("blocking_eau"):
		piece_eau = piece_eau.get_parent()
	var point := origine + direction * t_bloc
	var local := _boite_eau.global_transform.affine_inverse() * point
	var taille := _boite_eau.size
	var zone := AABB(-taille * 0.5, taille).grow(0.02)
	if piece_eau != null and bool(piece_eau.get("creuse_les_blocs")):
		var plus := float(piece_eau.get("creusage_au_dessus"))
		zone = AABB(-taille * 0.5, Vector3(taille.x, taille.y + plus, taille.z)).grow(0.02)
		if zone.has_point(local):
			return true
	elif zone.has_point(local):
		return false
	return _t_eau < t_bloc


func _meilleur_rayon(noeud: Node, origine: Vector3, direction: Vector3, meilleur: float) -> float:
	if noeud == _fantome or noeud.has_meta("fantome"):
		return meilleur
	if noeud is CSGBox3D:
		var boite := noeud as CSGBox3D
		if _xray_clic and _xray_fantomes.has(_xray_racine(boite)):
			return meilleur   # bloc transparent : on clique à travers
		if boite.has_meta("eau"):
			# L'eau est gardée à part : en pose on la traverse, en sélection elle ne passe devant un bloc que si c'est voulu.
			if _scene_choisie == null and boite.is_visible_in_tree():
				var inv := boite.global_transform.affine_inverse()
				var t_eau := _rayon_boite(inv * origine, inv.basis * direction, AABB(-boite.size * 0.5, boite.size))
				if t_eau >= 0.0 and t_eau < _t_eau:
					_t_eau = t_eau
					_boite_eau = boite
			return meilleur
		# En pose, les volumes « de sélection » (contour d'un passage, boite d'une porte...) sont transparents au rayon :
		# on peut viser et poser dans l'espace creusé. Seules les vraies formes pleines (avec collision) arrêtent le rayon.
		if (boite.use_collision or (_scene_choisie == null and boite.has_meta("selectionnable"))) \
				and boite.operation == CSGShape3D.OPERATION_UNION and boite.is_visible_in_tree():
			# On teste le rayon dans le repère de la boite : marche aussi pour une boite penchée ou tournée.
			var inverse := boite.global_transform.affine_inverse()
			var zone := AABB(-boite.size * 0.5, boite.size)
			if _scene_choisie == null and boite.has_meta("selection_large"):
				# Pièce fine (pont) : zone de clic élargie pour la sélectionner facilement.
				var marge: Vector3 = boite.get_meta("selection_large")
				zone = AABB(-(boite.size * 0.5 + marge), boite.size + marge * 2.0)
			var t := _rayon_boite(inverse * origine, inverse.basis * direction, zone)
			if t >= 0.0:
				# Bloc creusé (maison, passage, fenêtre...) : le rayon traverse les creux et touche le vrai plein, même vu de l'intérieur.
				var sortie := _intervalle_boite(inverse * origine, inverse.basis * direction, zone).y
				t = _t_hors_trous(boite, origine, direction, t, sortie)
			if t >= 0.0 and t < meilleur:
				meilleur = t
				_boite_touchee = boite
	elif noeud.has_method("toucher_rayon") and (noeud as Node3D).is_visible_in_tree():
		# Terrain et marches d'un quartier importé : la pièce teste elle-même le rayon sur ses triangles.
		var t_forme := float(noeud.call("toucher_rayon", origine, direction))
		if t_forme >= 0.0 and t_forme < meilleur:
			meilleur = t_forme
			_boite_touchee = noeud
		return meilleur
	elif noeud is CSGPolygon3D or noeud is CSGCylinder3D or noeud is CSGMesh3D:
		# Formes non droites (toit en pente, cylindre) : on teste le rayon sur les vrais triangles.
		var forme := noeud as CSGShape3D
		if forme.use_collision and forme.operation == CSGShape3D.OPERATION_UNION and forme.is_visible_in_tree():
			var maillages: Array = forme.get_meshes()
			if maillages.size() >= 2 and maillages[1] is Mesh:
				var transformation: Transform3D = forme.global_transform * (maillages[0] as Transform3D)
				var sommets: PackedVector3Array = (maillages[1] as Mesh).get_faces()
				for i in range(0, sommets.size() - 2, 3):
					var touche: Variant = Geometry3D.ray_intersects_triangle(origine, direction,
							transformation * sommets[i], transformation * sommets[i + 1], transformation * sommets[i + 2])
					if touche != null:
						var t: float = ((touche as Vector3) - origine).dot(direction)
						if t >= 0.0 and t < meilleur:
							meilleur = t
							_boite_touchee = forme
	for enfant in noeud.get_children():
		meilleur = _meilleur_rayon(enfant, origine, direction, meilleur)
	return meilleur


# Nom de la propriété "preset" de la pièce (gabarit, passage ou pente), ou "".
func _propriete_preset(objet: Object) -> String:
	for p in objet.get_property_list():
		if p["name"] in ["format", "gabarit", "passage", "pente", "taille_base", "mode", "type_equipement", "apparence"] and (int(p["usage"]) & PROPERTY_USAGE_EDITOR) != 0:
			if p["name"] == "apparence" and objet.get("fichier_dialogue") != null and int(objet.get("apparence")) == 3:
				return ""   # un PNJ reste un civil : T ne le change pas en garde
			return p["name"]
	return ""


# Les presets proposés (sans "Personnalisé") : liste de [nom, valeur].
func _liste_presets(objet: Object, propriete: String) -> Array:
	var resultat := []
	for p in objet.get_property_list():
		if p["name"] != propriete:
			continue
		var index := 0
		for element in String(p["hint_string"]).split(","):
			var morceaux := element.split(":")
			var valeur: int = int(morceaux[1]) if morceaux.size() > 1 else index
			index = valeur + 1
			if morceaux[0].to_upper().begins_with("PERSONNALIS"):
				continue
			if propriete == "apparence" and morceaux[0].to_upper() == "CIVIL":
				continue   # les civils ne sont pas des gardes
			resultat.append([morceaux[0].capitalize(), valeur])
	return resultat


func _appliquer_preset(piece: Object) -> void:
	if not _modele.is_empty():
		for nom in _modele:
			piece.set(nom, _modele[nom])
		return
	if _preset_valeur < 0:
		return
	var propriete := _propriete_preset(piece)
	if propriete != "":
		piece.set(propriete, _preset_valeur)


# Remplit le menu de tailles de la palette avec les presets de la pièce choisie (caché s'il n'y en a pas).
func _remplir_menu_tailles() -> void:
	_menu_tailles.clear()
	_menu_tailles.visible = false
	if _scene_choisie == null:
		return
	var essai := _scene_choisie.instantiate()
	var propriete := _propriete_preset(essai)
	if propriete != "":
		for element in _liste_presets(essai, propriete):
			_menu_tailles.add_item(element[0], int(element[1]))
	essai.free()
	if _menu_tailles.item_count > 0:
		_menu_tailles.selected = -1
		_menu_tailles.visible = true


# Un preset choisi dans le menu : même effet que la touche T.
func _menu_taille_choisie(index: int) -> void:
	_modele.clear()
	_preset_valeur = _menu_tailles.get_item_id(index)
	_preset_nom = _menu_tailles.get_item_text(index)
	if _fantome != null and is_instance_valid(_fantome):
		var propriete := _propriete_preset(_fantome)
		if propriete != "":
			_fantome.set(propriete, _preset_valeur)
			if _fantome.has_method("_aimanter"):
				_fantome.call("_aimanter")
	_montrer_statut()


func _changer_preset() -> void:
	if _nom_choisi == NOM_RONDE:
		_changer_boucle()
		return
	if _fantome == null or not is_instance_valid(_fantome):
		return
	_modele.clear()
	var propriete := _propriete_preset(_fantome)
	if propriete == "":
		_preset_nom = "pas de preset pour cette pièce"
		_montrer_statut()
		return
	var presets := _liste_presets(_fantome, propriete)
	if presets.is_empty():
		return
	var courant := int(_fantome.get(propriete))
	var suivant := 0
	for i in range(presets.size()):
		if presets[i][1] == courant:
			suivant = (i + 1) % presets.size()
			break
	_preset_valeur = presets[suivant][1]
	_preset_nom = presets[suivant][0]
	for i in range(_menu_tailles.item_count):
		if _menu_tailles.get_item_id(i) == _preset_valeur:
			_menu_tailles.selected = i
	_fantome.set(propriete, _preset_valeur)
	if _fantome.has_method("_aimanter"):
		_fantome.call("_aimanter")
	_montrer_statut()


# Choisit le pas d'aimantation (lu par les pièces) : Libre, 0,1, 0,5 ou 1 m.
func _choisir_pas(index: int) -> void:
	_mode_pas = index
	Engine.set_meta("blocking_pas", float(MODES_PAS[index][1]))
	EditorInterface.get_editor_settings().set_project_metadata("blocking_outils", "mode_pas", index)
	for i in range(_boutons_pas.size()):
		_boutons_pas[i].set_pressed_no_signal(i == index)
	# Le fantôme se recale tout de suite avec le nouveau pas.
	if _fantome != null and is_instance_valid(_fantome) and _fantome.has_method("_aimanter"):
		_dernier_point = Vector3(INF, INF, INF)
		_fantome.call("_aimanter")


# Choisit le pas de rotation (lu par les pièces et par la touche R) : 90, 45, 15 degrés ou libre.
func _choisir_rot(index: int) -> void:
	_mode_rot = index
	Engine.set_meta("blocking_rot", float(MODES_ROT[index][1]))
	EditorInterface.get_editor_settings().set_project_metadata("blocking_outils", "mode_rot", index)
	for i in range(_boutons_rot.size()):
		_boutons_rot[i].set_pressed_no_signal(i == index)
	var pas_rot := float(MODES_ROT[index][1])
	if pas_rot > 0.0:
		_lacet = snappedf(_lacet, deg_to_rad(pas_rot))
	if _fantome != null and is_instance_valid(_fantome):
		_fantome.global_rotation.y = _lacet
		_dernier_point = Vector3(INF, INF, INF)
		if _fantome.has_method("_aimanter"):
			_fantome.call("_aimanter")


func _pas_suivant() -> void:
	_choisir_pas((_mode_pas + 1) % MODES_PAS.size())


# Vrai si la souris est sur la vue 3D elle-même (pas sur un bouton ou un menu).
func _souris_sur_vue() -> bool:
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var conteneur := vue.get_parent() as Control
	if conteneur == null or not conteneur.is_visible_in_tree():
		return false
	if not conteneur.get_global_rect().has_point(conteneur.get_global_mouse_position()):
		return false
	var survole := conteneur.get_viewport().gui_get_hovered_control()
	return survole != null and survole.get_class() == "Control" and survole.get_parent() == conteneur.get_parent()


# Recale les pièces sur le pas d'aimantation (au moins 0,1 m), pour supprimer les positions à trois décimales.
# Photographie des réglages et de la position d'une pièce (pour l'annulation Ctrl+Z).
func _etat_de(piece: Node3D) -> Dictionary:
	var etat := {}
	for p in piece.get_property_list():
		var usage := int(p["usage"])
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_EDITOR) != 0 \
				and (usage & PROPERTY_USAGE_STORAGE) != 0 and typeof(piece.get(p["name"])) != TYPE_CALLABLE:
			etat[p["name"]] = piece.get(p["name"])
	etat["@position"] = piece.position
	etat["@rotation"] = piece.rotation
	return etat


# Remet une pièce dans l'état photographié. Le menu de preset est remis en dernier pour ne pas écraser les chiffres.
func _appliquer_etat(piece: Node3D, etat: Dictionary) -> void:
	if piece == null or not is_instance_valid(piece):
		return
	var preset := _propriete_preset(piece)
	for nom in etat:
		if str(nom).begins_with("@") or nom == preset:
			continue
		piece.set(nom, etat[nom])
	if preset != "" and etat.has(preset):
		piece.set(preset, etat[preset])
	piece.position = etat["@position"]
	piece.rotation = etat["@rotation"]


# Enregistre dans l'historique de Godot un changement déjà fait (Ctrl+Z le défait, Ctrl+Y le refait).
func _enregistrer_annulation(titre: String, pieces: Array, avant: Array, apres: Array) -> void:
	var change := false
	for i in range(pieces.size()):
		if avant[i] != apres[i]:
			change = true
	if not change:
		return
	var annuler := get_undo_redo()
	annuler.create_action(titre)
	for i in range(pieces.size()):
		annuler.add_do_method(self, "_appliquer_etat", pieces[i], apres[i])
		annuler.add_undo_method(self, "_appliquer_etat", pieces[i], avant[i])
	annuler.commit_action(false)


# ---- Importer un quartier du générateur web ----

const IMPORTEUR := "res://addons/blocking_outils/importeur.gd"
var _fenetre_import: EditorFileDialog = null


func _choisir_quartier() -> void:
	_arreter()
	if _fenetre_import == null:
		_fenetre_import = EditorFileDialog.new()
		_fenetre_import.title = "Choisir un quartier (.json)"
		_fenetre_import.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		_fenetre_import.access = EditorFileDialog.ACCESS_FILESYSTEM
		_fenetre_import.add_filter("*.json", "Quartier du générateur")
		_fenetre_import.file_selected.connect(_importer_quartier)
		EditorInterface.get_base_control().add_child(_fenetre_import)
		if DirAccess.dir_exists_absolute("res://ExportLevel"):
			_fenetre_import.current_dir = ProjectSettings.globalize_path("res://ExportLevel")
	_fenetre_import.popup_file_dialog()


# Fabrique la nouvelle scène, puis l'ouvre.
func _importer_quartier(chemin: String) -> void:
	var importeur: RefCounted = load(IMPORTEUR).new()
	var scene: String = importeur.call("importer", chemin)
	if scene == "":
		EditorInterface.get_editor_toaster().push_toast("Import impossible : " + str(importeur.get("erreur")), EditorToaster.SEVERITY_ERROR)
		return
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.open_scene_from_path(scene)
	print("[Import] %s pièces placées dans %s" % [importeur.get("nombre"), scene])
	EditorInterface.get_editor_toaster().push_toast("Quartier importé : " + scene.get_file())


# Une pièce posée dans une autre (porte, fenêtre, escalier d'une maison) ne se cale pas sur la grille : elle se décollerait du mur.
func _est_dans_une_piece(piece: Node) -> bool:
	return piece.has_method("_dans_une_piece") and bool(piece.call("_dans_une_piece"))


func _arrondir_pieces() -> void:
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return
	var pieces: Array[Node3D] = []
	for noeud in EditorInterface.get_selection().get_selected_nodes():
		if noeud is Node3D and noeud.has_method("_aimanter"):
			pieces.append(noeud)
	if pieces.is_empty():
		var decor := _trouver_decor()
		for enfant in decor.get_children():
			if enfant is Node3D and enfant != _fantome and enfant.has_method("_aimanter"):
				pieces.append(enfant)
	if pieces.is_empty():
		return
	var pas_avant: Variant = Engine.get_meta("blocking_pas", 0.5)
	if float(pas_avant) < 0.1:
		Engine.set_meta("blocking_pas", 0.1)
	var avant: Array = []
	for piece in pieces:
		avant.append(_etat_de(piece))
	for piece in pieces:
		if not _est_dans_une_piece(piece):
			piece.call("_aimanter")
	Engine.set_meta("blocking_pas", pas_avant)
	var apres: Array = []
	for piece in pieces:
		apres.append(_etat_de(piece))
	_enregistrer_annulation("Arrondir les positions", pieces, avant, apres)
	EditorInterface.mark_scene_as_unsaved()


# Pipette : choisit dans la palette le même type de pièce que celle cliquée, avec ses réglages et son orientation.
func _pipette(piece: Node) -> void:
	var index := -1
	for i in range(PIECES.size()):
		if PIECES[i][1] == piece.scene_file_path:
			index = i
			break
	if index < 0:
		EditorInterface.get_editor_toaster().push_toast("Pipette : je ne reconnais pas cette pièce dans la palette.", EditorToaster.SEVERITY_WARNING)
		return
	var modele := {}
	for p in piece.get_property_list():
		var usage := int(p["usage"])
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_EDITOR) != 0 \
				and (usage & PROPERTY_USAGE_STORAGE) != 0 and typeof(piece.get(p["name"])) != TYPE_CALLABLE:
			modele[p["name"]] = piece.get(p["name"])
	var lacet := (piece as Node3D).global_rotation.y
	# On choisit la pièce dans la palette (cela efface les anciens réglages), puis on y remet ceux de la pièce cliquée.
	_boutons_pieces[index].button_pressed = true
	_modele = modele
	_lacet = lacet
	var propriete := _propriete_preset(piece)
	_preset_nom = "Personnalisé"
	if propriete != "":
		for element in _liste_presets(piece, propriete):
			if element[1] == int(piece.get(propriete)):
				_preset_nom = element[0]
	else:
		_preset_nom = ""
	_montrer_statut()


# Réglages d'étirement par pièce : x et z = [propriété, marge à retirer de l'empreinte]. "ligne" = une seule direction (longueur).
func _regle_etirement(piece: Node) -> Dictionary:
	var nom := piece.scene_file_path.get_file().get_basename()
	match nom:
		"dalle", "plateau", "mur", "muret", "cloison":
			if nom == "dalle" or nom == "plateau" or int(piece.get("type_piece")) == 0:
				return {"mode": "rect", "x": ["longueur", 0.0], "z": ["largeur", 0.0]}
			return {"mode": "ligne", "x": ["longueur", 0.0]}
		"arche", "corniche":
			if nom == "arche" and piece.get("sans_murs"):
				return {"mode": "ligne", "x": ["ouverture_largeur", 0.0]}
			return {"mode": "ligne", "x": ["longueur", 0.0]}
		"conduit":
			return {"mode": "ligne", "z": ["longueur", 0.0]}
		"toit":
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["longueur", 0.0]}
		"maison", "balcon":
			return {"mode": "rect", "x": ["longueur", 0.0], "z": ["profondeur", 0.0]}
		"escalier", "escalier_maison":
			# La longueur d'un escalier dépend du nombre de marches : on l'étire en changeant sa hauteur.
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["@marches", 0.0]}
		"caisse", "batiment":
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["profondeur", 0.0]}
		"rampe":
			# La longueur d'une rampe dépend de sa hauteur et de son angle : on l'étire en changeant sa hauteur.
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["@rampe", 0.0]}
		"cheminee":
			var marge := 2.0 * float(piece.get("epaisseur_murs"))
			if piece.get("sans_murs"):
				marge = 0.0
			return {"mode": "rect", "x": ["largeur_libre", marge], "z": ["profondeur_libre", marge]}
	return {}


func _commencer_etirement(piece: Node3D) -> bool:
	var regle := _regle_etirement(piece)
	if regle.is_empty():
		return false
	_etire = piece
	_etire_regle = regle
	_etire_centre = piece.global_position
	_etire_lacet = piece.global_rotation.y
	var e0 := Vector2.ZERO
	if regle.has("x"):
		e0.x = float(piece.get(regle["x"][0])) + float(regle["x"][1])
	if regle.has("z"):
		if regle["z"][0] == "@marches":
			e0.y = float(piece.call("_nombre_de_marches")) * float(piece.get("profondeur_marche"))
		elif regle["z"][0] == "@rampe":
			e0.y = float(piece.call("longueur_rampe"))
		else:
			e0.y = float(piece.get(regle["z"][0])) + float(regle["z"][1])
	_etire_e0 = e0
	_etire_aligne = absf(sin(piece.global_rotation.y * 2.0)) < 0.002
	if _etire_aligne:
		var ew0 := _etendue_monde(piece.global_basis, e0)
		_etire_ancre = piece.global_position - Vector3(ew0.x * 0.5, 0.0, ew0.y * 0.5)
	else:
		# Angle libre : on garde le coin de la pièce elle-même comme point d'ancrage.
		_etire_ancre = piece.global_position + piece.global_basis * Vector3(-e0.x * 0.5, 0.0, -e0.y * 0.5)
	_etire_dernier = Vector2(-1.0, -1.0)
	if "aimanter" in piece:
		piece.aimanter = false   # on cale nous-mêmes pendant l'étirement
	if _fantome != null and is_instance_valid(_fantome):
		_fantome.visible = false
	return true


# Étend une direction : renvoie [centre, étendue]. Le bord opposé à la souris reste fixe, la pièce ne rétrécit jamais.
func _etendre_axe(m: float, e0: float, pas: float) -> Array:
	var bas := -e0 * 0.5
	var haut := e0 * 0.5
	var lo := bas
	var hi := haut
	if m >= 0.0:
		hi = maxf(haut, m)
	else:
		lo = minf(bas, m)
	var n := maxf(e0, snappedf(hi - lo, pas if pas > 0.0 else 0.01))
	if m >= 0.0:
		hi = bas + n
	else:
		lo = haut - n
	return [(lo + hi) * 0.5, n]


# Étire une pièce depuis son coin d'ancrage (le point cliqué). Renvoie [centre, étendue] sur l'axe.
# Sans pipette, la pièce ne rétrécit pas sous sa taille de départ. Après une pipette, elle peut être plus petite.
# Taille de la pièce vue de dessus dans le repère du monde (X, Z), quelle que soit sa rotation.
func _etendue_monde(b: Basis, e: Vector2) -> Vector2:
	return Vector2(absf(b.x.x) * e.x + absf(b.z.x) * e.y, absf(b.x.z) * e.x + absf(b.z.z) * e.y)


func _axe_etire(m: float, e0: float, pas: float, petit: bool, positif: bool) -> Array:
	if petit:
		return [e0 * 0.5, e0]
	var p := pas if pas > 0.0 else 0.01
	var n := snappedf(absf(m), p)
	if _modele.is_empty():
		n = maxf(e0, n)
	else:
		n = maxf(maxf(p, 0.25), n)
	var s := 1.0 if (positif or m >= 0.0) else -1.0
	return [s * n * 0.5, n]


func _etirer(camera: Camera3D, position_ecran: Vector2) -> void:
	if _etire == null or not is_instance_valid(_etire):
		_etire = null
		return
	var origine := camera.project_ray_origin(position_ecran)
	var direction := camera.project_ray_normal(position_ecran)
	if absf(direction.y) < 0.0001:
		return
	var t := (_etire_centre.y - origine.y) / direction.y
	if t <= 0.0:
		return
	var delta := origine + direction * t - _etire_ancre
	delta.y = 0.0
	var pas := float(Engine.get_meta("blocking_pas", 0.5))
	var lacet := _etire_lacet
	var petit := delta.length() < 0.3
	var ligne := String(_etire_regle["mode"]) == "ligne"
	var long_z := ligne and _etire_regle.has("z")
	var utilise_x: bool = _etire_regle.has("x")
	var utilise_z: bool = _etire_regle.has("z")
	if ligne and not petit:
		# Une ligne (mur, conduit...) se tourne vers la direction du glissement, depuis son point de départ.
		var meilleur := -2.0
		for k in range(4):
			var b := Basis(Vector3.UP, _etire_lacet + k * PI * 0.5)
			var axe := b.z if long_z else b.x
			var score := axe.dot(delta.normalized())
			if score > meilleur + 0.0001:
				meilleur = score
				lacet = _etire_lacet + k * PI * 0.5
	var base := Basis(Vector3.UP, lacet)
	var cx := 0.0
	var cz := 0.0
	var etendue := _etire_e0
	var sgx := 1.0
	var sgz := 1.0
	if _etire_aligne and not (ligne and not petit):
		# La pièce grandit vers le bas et la droite de l'écran (vers +X et +Z du monde), loin du coin d'ancrage.
		sgx = 1.0 if base.x.x + base.x.z >= -0.0001 else -1.0
		sgz = 1.0 if base.z.x + base.z.z >= -0.0001 else -1.0
	if utilise_x:
		var rx := _axe_etire(sgx * base.x.dot(delta), _etire_e0.x, pas, petit, ligne)
		cx = sgx * rx[0]
		etendue.x = rx[1]
	if utilise_z:
		var pas_z := pas
		if _etire_regle["z"][0] == "@marches":
			pas_z = float(_etire.get("profondeur_marche"))   # l'escalier grandit marche par marche
		var rz := _axe_etire(sgz * base.z.dot(delta), _etire_e0.y, pas_z, petit, ligne)
		cz = sgz * rz[0]
		etendue.y = rz[1]
	if etendue != _etire_dernier:
		_etire_dernier = etendue
		if utilise_x:
			_etire.set(_etire_regle["x"][0], etendue.x - float(_etire_regle["x"][1]))
		if utilise_z:
			if _etire_regle["z"][0] == "@rampe":
				var hauteur_rampe := etendue.y * tan(deg_to_rad(float(_etire.get("angle"))))
				_etire.set("hauteur", maxf(0.25, snappedf(hauteur_rampe, 0.05)))
			elif _etire_regle["z"][0] == "@marches":
				var marches := maxi(1, roundi(etendue.y / float(_etire.get("profondeur_marche"))))
				_etire.set("hauteur", marches * float(_etire.get("hauteur_marche")))
			else:
				_etire.set(_etire_regle["z"][0], etendue.y - float(_etire_regle["z"][1]))
	_etire.global_rotation.y = lacet
	_etire.global_position = Vector3(_etire_ancre.x, _etire_centre.y, _etire_ancre.z) + base * Vector3(cx, 0.0, cz)


# Relâchement du clic : la pièce reprend l'aimantation normale. La pose s'arrête, sauf si Maj était maintenu.
func _finir_etirement(arreter_apres := true) -> void:
	if _etire == null:
		return
	var piece := _etire
	_etire = null
	if is_instance_valid(piece):
		if "aimanter" in piece:
			piece.aimanter = true
		if piece.has_method("_aimanter") and not _est_dans_une_piece(piece):
			piece.call("_aimanter")
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(piece)
	if _fantome != null and is_instance_valid(_fantome):
		_fantome.visible = true
		_dernier_point = Vector3(INF, INF, INF)
	if arreter_apres and not _etire_maj:
		_arreter()


# Taille actuelle d'une pièce, dans les mêmes unités que les règles d'étirement (X, Z).
func _etendue_de(piece: Node, regle: Dictionary) -> Vector2:
	var e := Vector2.ZERO
	if regle.has("x"):
		e.x = float(piece.get(regle["x"][0])) + float(regle["x"][1])
	if regle.has("z"):
		if regle["z"][0] == "@marches":
			e.y = float(piece.call("_nombre_de_marches")) * float(piece.get("profondeur_marche"))
		elif regle["z"][0] == "@rampe":
			e.y = float(piece.call("longueur_rampe"))
		else:
			e.y = float(piece.get(regle["z"][0])) + float(regle["z"][1])
	return e


func _appliquer_etendue(piece: Node, regle: Dictionary, e: Vector2) -> void:
	if regle.has("x"):
		piece.set(regle["x"][0], e.x - float(regle["x"][1]))
	if regle.has("z"):
		var nom: String = regle["z"][0]
		if nom == "@rampe":
			piece.set("hauteur", maxf(0.25, snappedf(e.y * tan(deg_to_rad(float(piece.get("angle")))), 0.05)))
		elif nom == "@marches":
			var marches := maxi(1, roundi(e.y / float(piece.get("profondeur_marche"))))
			piece.set("hauteur", marches * float(piece.get("hauteur_marche")))
		else:
			piece.set(nom, e.y - float(regle["z"][1]))


# Point du plan horizontal (à la hauteur donnée) visé par la souris, ou null.
func _point_sur_plan(camera: Camera3D, ecran: Vector2, hauteur_plan: float) -> Variant:
	var origine := camera.project_ray_origin(ecran)
	var direction := camera.project_ray_normal(ecran)
	if absf(direction.y) < 0.0001:
		return null
	var t := (hauteur_plan - origine.y) / direction.y
	if t <= 0.0:
		return null
	return origine + direction * t


# Maj + clic sur une pièce posée : si on glisse, on redimensionne (le coin visé suit la souris, le coin opposé reste fixe).
# Sans glissement, c'est un simple ajout à la sélection.
func _debut_redim(piece: Node3D, camera: Camera3D, ecran: Vector2) -> bool:
	var regle := _regle_etirement(piece)
	if regle.is_empty():
		return false
	var point: Variant = _point_sur_plan(camera, ecran, piece.global_position.y)
	if point == null:
		return false
	var locale: Vector3 = piece.global_basis.inverse() * ((point as Vector3) - piece.global_position)
	_red_piece = piece
	_red_avant = _etat_de(piece)
	_red_regle = regle
	_red_e0 = _etendue_de(piece, regle)
	_red_centre = piece.global_position
	_red_basis = piece.global_basis
	_red_signe = Vector2(1.0 if locale.x >= 0.0 else -1.0, 1.0 if locale.z >= 0.0 else -1.0)
	_red_fixe = Vector2(-_red_signe.x * _red_e0.x * 0.5, -_red_signe.y * _red_e0.y * 0.5)
	_red_ecran0 = ecran
	_red_actif = false
	_red_dernier = Vector2(-1.0, -1.0)
	return true


func _redimensionner(camera: Camera3D, ecran: Vector2) -> void:
	if _red_piece == null or not is_instance_valid(_red_piece):
		_red_piece = null
		return
	var point: Variant = _point_sur_plan(camera, ecran, _red_centre.y)
	if point == null:
		return
	var m: Vector3 = _red_basis.inverse() * ((point as Vector3) - _red_centre)
	var pas := float(Engine.get_meta("blocking_pas", 0.5))
	var pas_x := pas if pas > 0.0 else 0.01
	var e := _red_e0
	var cx := 0.0
	var cz := 0.0
	if _red_regle.has("x"):
		var ext := maxf(maxf(pas_x, 0.25), snappedf((m.x - _red_fixe.x) * _red_signe.x, pas_x))
		e.x = ext
		cx = _red_fixe.x + _red_signe.x * ext * 0.5
	if _red_regle.has("z"):
		var pas_z := pas_x
		var minimum := maxf(pas_x, 0.25)
		if _red_regle["z"][0] == "@marches":
			pas_z = float(_red_piece.get("profondeur_marche"))
			minimum = pas_z
		var ext_z := maxf(minimum, snappedf((m.z - _red_fixe.y) * _red_signe.y, pas_z))
		e.y = ext_z
		cz = _red_fixe.y + _red_signe.y * ext_z * 0.5
	if e != _red_dernier:
		_red_dernier = e
		_appliquer_etendue(_red_piece, _red_regle, e)
	_red_piece.global_position = _red_centre + _red_basis * Vector3(cx, 0.0, cz)


func _fin_redim(relache: bool) -> void:
	var piece := _red_piece
	var avait_glisse := _red_actif
	_red_piece = null
	_red_actif = false
	if piece == null or not is_instance_valid(piece):
		return
	if avait_glisse:
		if "aimanter" in piece:
			piece.aimanter = true
		if piece.has_method("_aimanter") and not _est_dans_une_piece(piece):
			piece.call("_aimanter")
		_enregistrer_annulation("Redimensionner " + piece.name, [piece], [_red_avant], [_etat_de(piece)])
		EditorInterface.mark_scene_as_unsaved()
	elif relache:
		EditorInterface.get_selection().clear()   # simple Espace + clic : on sélectionne la pièce
		EditorInterface.get_selection().add_node(piece)


func _supprimer_fantome() -> void:
	if _fantome != null and is_instance_valid(_fantome):
		_fantome.queue_free()
	_fantome = null


# Point du décor visé par la souris (ou null).
func _point_vise(camera: Camera3D, position_ecran: Vector2) -> Variant:
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return null
	var origine := camera.project_ray_origin(position_ecran)
	var direction := camera.project_ray_normal(position_ecran)
	_boite_touchee = null
	var t := _meilleur_rayon(racine, origine, direction, INF)
	if t == INF:
		# Rien touché : on vise le plan du sol (y = 0).
		if direction.y >= -0.0001:
			return null
		t = -origine.y / direction.y
	return origine + direction * t


# Outil Maison : le bloc visé (s'il est assez haut) peut être creusé en maison. Renvoie la pièce, ou null.
func _bloc_creusable_vise() -> Node:
	var noeud := _boite_touchee
	while noeud != null and not ("maison_creuse" in noeud):
		noeud = noeud.get_parent()
	if noeud == null or float(noeud.get("hauteur")) < 2.0:
		return null
	return noeud


func _basculer_maison(bloc: Node) -> void:
	var actuel: bool = bloc.get("maison_creuse")
	var annuler := get_undo_redo()
	annuler.create_action("Creuser le bloc en maison" if not actuel else "Reboucher la maison")
	annuler.add_do_property(bloc, "maison_creuse", not actuel)
	annuler.add_undo_property(bloc, "maison_creuse", actuel)
	annuler.commit_action()
	EditorInterface.mark_scene_as_unsaved()


# Outil Plateau : on ne vise que le Sol auto et les autres plateaux. Le plateau se pose sur leur dessus.
# Si on ne touche ni l'un ni l'autre (en dehors du sol), on vise le plan du dessus du sol.
func _point_plateau(camera: Camera3D, position_ecran: Vector2) -> Variant:
	var racine := EditorInterface.get_edited_scene_root()
	var decor := _trouver_decor()
	if racine == null or decor == null:
		return null
	var origine := camera.project_ray_origin(position_ecran)
	var direction := camera.project_ray_normal(position_ecran)
	var niveau_sol := 0.0
	var supports: Array[Node] = []
	for enfant in decor.get_children():
		if enfant.has_meta("fantome"):
			continue
		if enfant.is_in_group("blocking_sol_auto"):
			niveau_sol = float(enfant.call("niveau_sol"))
			supports.append(enfant)
		elif enfant.scene_file_path.get_file() == "plateau.tscn":
			supports.append(enfant)
	var meilleur := INF
	var boite_haute: CSGBox3D = null
	for support in supports:
		_boite_touchee = null
		var t := _meilleur_rayon(support, origine, direction, meilleur)
		if t < meilleur and _boite_touchee is CSGBox3D:
			meilleur = t
			boite_haute = _boite_touchee as CSGBox3D
	if boite_haute != null:
		var point := origine + direction * meilleur
		_y_support = boite_haute.global_position.y + boite_haute.size.y * boite_haute.global_basis.get_scale().y * 0.5
		return Vector3(point.x, _y_support, point.z)
	# Rien touché : plan du dessus du sol.
	if direction.y >= -0.0001:
		return null
	_y_support = niveau_sol
	var t_plan := (niveau_sol - origine.y) / direction.y
	return origine + direction * t_plan


func _mettre_a_jour_fantome(camera: Camera3D, position_ecran: Vector2) -> void:
	var decor := _trouver_decor()
	if decor == null:
		return
	if _fantome != null and not is_instance_valid(_fantome):
		_fantome = null
	if _fantome != null and not _fantome.is_inside_tree():
		_supprimer_fantome()
	var est_plateau := _nom_choisi.to_lower() == "plateau"
	var point: Variant = _point_plateau(camera, position_ecran) if est_plateau else _point_vise(camera, position_ecran)
	if point == null:
		if _fantome != null:
			_fantome.visible = false
		return
	if _nom_choisi.to_lower() == "maison" and _bloc_creusable_vise() != null:
		# On vise un bloc : un clic le creusera, il n'y a pas de maison à poser.
		if _fantome != null:
			_fantome.visible = false
		_dernier_point = Vector3(INF, INF, INF)
		return
	if _fantome == null:
		_fantome = _scene_choisie.instantiate() as Node3D
		if "aimanter" in _fantome:
			_fantome.aimanter = false   # on cale le fantôme nous-mêmes, plus bas
		_appliquer_preset(_fantome)
		if _modele.is_empty() and _fantome.has_method("sans_sol"):
			_fantome.avec_sol = false   # les bâtiments neufs n'ont pas de sol par défaut
		if "afficher_cone_vision" in _fantome:
			_fantome.afficher_cone_vision = true   # garde : on voit sa zone de vue pendant la pose
		_fantome.set_meta("fantome", true)   # le fantôme ne creuse pas les blocs
		if _modele.is_empty() and "creuse_les_blocs" in _fantome:
			_fantome.creuse_les_blocs = true
		decor.add_child(_fantome)   # pas de propriétaire : jamais enregistré dans la scène
		_fantome.global_rotation.y = _lacet
		_dernier_point = Vector3(INF, INF, INF)
	_fantome.visible = true
	if (point as Vector3).is_equal_approx(_dernier_point):
		return
	_dernier_point = point
	# Toit : si on vise le dessus d'un bloc, il prend sa taille et se pose dessus.
	if _nom_choisi.to_lower() == "toit" and _caler_toit(point as Vector3):
		return
	# Escalier / rampe : si on vise la face d'un mur, ils se posent au pied du mur et montent jusqu'en haut du bloc.
	if _nom_choisi.to_lower() in ["escalier", "rampe"] and _caler_escalier(point as Vector3):
		return
	# Pont : si on vise le dessus d'un bloc près d'un rebord, il s'y accroche et rejoint le rebord d'en face.
	if _nom_choisi.to_lower() == "pont" and _caler_pont(point as Vector3):
		return
	# Levier : si on vise la face d'un mur, il se colle dessus, tourné vers l'extérieur.
	if _nom_choisi.to_lower() == "levier" and _caler_levier(point as Vector3):
		return
	# Corniche et balcon : si on vise la face d'un mur (dehors ou dedans une maison creuse), ils se posent contre, sans entrer dedans.
	if _nom_choisi.to_lower() in ["corniche", "balcon"] and _caler_corniche(point as Vector3):
		return
	# Passage : il se colle à la face d'un mur et s'enfonce dedans de toute son épaisseur de trou.
	if _nom_choisi.to_lower() == "passage" and not bool(_fantome.get("vertical")) \
			and _caler_levier(point as Vector3, float(_fantome.get("longueur")) * 0.5 - 0.02):
		return
	# Le curseur tient le centre de la pièce. (Mettre CURSEUR_AU_COIN à true pour tenir le coin « haut gauche ».)
	var decalage := Vector3.ZERO
	var regle_fantome := _regle_etirement(_fantome)
	if CURSEUR_AU_COIN and not regle_fantome.is_empty():
		var ef := _etendue_de(_fantome, regle_fantome)
		if absf(sin(_fantome.global_rotation.y * 2.0)) < 0.002:
			var ew := _etendue_monde(_fantome.global_basis, ef)
			decalage = Vector3(ew.x * 0.5, 0.0, ew.y * 0.5)
		else:
			decalage = _fantome.global_basis * Vector3(ef.x * 0.5, 0.0, ef.y * 0.5)
	_fantome.global_position = (point as Vector3) + decalage
	if _nom_choisi == NOM_RONDE:
		# Étape de ronde : calée sur la grille, posée sur le sol visé.
		var pas_etape := float(Engine.get_meta("blocking_pas", 0.5))
		if pas_etape > 0.0:
			_fantome.global_position.x = snappedf(_fantome.global_position.x, pas_etape)
			_fantome.global_position.z = snappedf(_fantome.global_position.z, pas_etape)
		return
	if _fantome.has_method("_aimanter"):
		_fantome.call("_aimanter")
	# Coffre et garde (objets du jeu, origine en leur centre) : calé sur la grille, et sa base posée sur le point visé.
	if _fantome.has_method("_decalage_sol"):
		var pas_coffre := float(Engine.get_meta("blocking_pas", 0.5))
		var p_coffre := _fantome.global_position
		if pas_coffre > 0.0:
			p_coffre.x = snappedf(p_coffre.x, pas_coffre)
			p_coffre.z = snappedf(p_coffre.z, pas_coffre)
		p_coffre.y = (point as Vector3).y + float(_fantome.call("_decalage_sol"))
		_fantome.global_position = p_coffre
	if est_plateau:
		_fantome.global_position.y = _y_support   # le plateau repose exactement sur le sol ou sur le plateau visé
	# Eau « au niveau du sol » : le fantôme se cale sur le dessus du Sol auto.
	if _nom_choisi.to_lower() == "eau" and bool(_fantome.get("au_niveau_du_sol")):
		for enfant in decor.get_children():
			if enfant.is_in_group("blocking_sol_auto") and not enfant.has_meta("fantome"):
				_fantome.global_position.y = float(enfant.call("niveau_sol"))
				break


# Pont : vise-t-on le dessus d'un bloc près d'un rebord (bord du bloc ou bord d'un creusage) ? Si oui le pont part de
# ce rebord, perpendiculairement, et prend la longueur et le dénivelé qui le font arriver au rebord d'en face (renvoie vrai).
# Rien en face (à moins de PONT_PORTEE_MAX m) : il garde sa longueur normale, à plat.
const PONT_PRES_DU_REBORD := 1.5
const PONT_PORTEE_MAX := 30.0
const PONT_DENIVELE_MAX := 8.0


func _pont_exclu(boite: CSGBox3D) -> bool:
	if boite.name == "Fondation" or boite.has_meta("eau") or boite.global_basis.y.y < 0.999:
		return true
	var n: Node = boite
	while n != null:
		if n.is_in_group("blocking_sol_auto") or n.is_in_group("blocking_eau"):
			return true
		n = n.get_parent()
	return false


# Liste des blocs droits de la scène, avec leurs creusages (volumes « Trou »), pour savoir où il y a du plein.
func _pont_collecter(noeud: Node, liste: Array) -> void:
	if noeud == _fantome:
		return
	if noeud is CSGBox3D:
		var b := noeud as CSGBox3D
		if (b.use_collision or b.has_meta("selectionnable")) and b.operation == CSGShape3D.OPERATION_UNION \
				and b.is_visible_in_tree() and not _pont_exclu(b):
			var demi := b.size * 0.5
			var trous: Array = []
			for e in b.get_children():
				if String(e.name).begins_with("Trou"):
					if e is CSGBox3D:
						trous.append([(e as CSGBox3D).global_transform.affine_inverse(), (e as CSGBox3D).size * 0.5, false])
					elif e is CSGCylinder3D:
						var r := (e as CSGCylinder3D).radius
						trous.append([(e as CSGCylinder3D).global_transform.affine_inverse(), Vector3(r, (e as CSGCylinder3D).height * 0.5, r), true])
			liste.append({"inv": b.global_transform.affine_inverse(), "demi": demi, "top": (b.global_transform * Vector3(0.0, demi.y, 0.0)).y, "trous": trous})
	for enfant in noeud.get_children():
		_pont_collecter(enfant, liste)


# Hauteur du dessus plein le plus haut sous ce point (vu du dessus), ou NAN s'il n'y a rien.
# strict : seulement un dessus à la hauteur haut_ref. Sinon : tout dessus à moins de PONT_DENIVELE_MAX.
func _pont_plein(blocs: Array, p: Vector3, haut_ref: float, strict: bool) -> float:
	var meilleur := NAN
	for bl in blocs:
		var top: float = bl["top"]
		if strict:
			if absf(top - haut_ref) > 0.03:
				continue
		elif absf(top - haut_ref) > PONT_DENIVELE_MAX:
			continue
		if not is_nan(meilleur) and top <= meilleur:
			continue
		var point := Vector3(p.x, top, p.z)
		var l: Vector3 = (bl["inv"] as Transform3D) * point
		var demi: Vector3 = bl["demi"]
		if absf(l.x) > demi.x or absf(l.z) > demi.z:
			continue
		var creuse := false
		for tr in bl["trous"]:
			var lt: Vector3 = (tr[0] as Transform3D) * point
			var th: Vector3 = tr[1]
			if absf(lt.y) > th.y + 0.02:
				continue
			if bool(tr[2]):
				creuse = Vector2(lt.x, lt.z).length() < th.x - 0.001
			else:
				creuse = absf(lt.x) < th.x - 0.001 and absf(lt.z) < th.z - 0.001
			if creuse:
				break
		if not creuse:
			meilleur = top
	return meilleur


# Cherche, dans les 4 directions, le rebord le plus proche du point visé. Renvoie [point du rebord côté plein, direction du pont]
# ou un tableau vide. Le point visé peut être sur du plein (rebord devant lui) ou dans un creusage (rebord à côté).
func _pont_rebord(blocs: Array, p: Vector3, haut: float, axes: Array) -> Array:
	var sur_plein := not is_nan(_pont_plein(blocs, p, haut, true))
	var meilleur: Array = []
	var meilleur_t := INF
	for axe in axes:
		var d: Vector3 = axe
		var t := 0.0
		var trouve := false
		while t < PONT_PRES_DU_REBORD:
			t += 0.1
			var plein := not is_nan(_pont_plein(blocs, p + d * t, haut, true))
			if plein != sur_plein:
				trouve = true
				break
		if not trouve or t >= meilleur_t:
			continue
		# Affine la position du rebord entre t - 0.1 et t.
		var bas := t - 0.1
		var haut_t := t
		for i in range(7):
			var milieu := (bas + haut_t) * 0.5
			var plein_m := not is_nan(_pont_plein(blocs, p + d * milieu, haut, true))
			if plein_m == sur_plein:
				bas = milieu
			else:
				haut_t = milieu
		meilleur_t = t
		if sur_plein:
			meilleur = [p + d * bas, d]       # le plein s'arrête là, le pont part vers l'extérieur
		else:
			meilleur = [p + d * haut_t, -d]   # le plein commence là, le pont part vers le creusage
	return meilleur


func _caler_pont(point: Vector3) -> bool:
	var boite := _boite_touchee as CSGBox3D
	if boite != null and is_instance_valid(boite) and boite.is_inside_tree() and not _pont_exclu(boite):
		var local := boite.global_transform.affine_inverse() * point
		var demi := boite.size * 0.5
		if absf(local.y - demi.y) < 0.03:
			var haut := (boite.global_transform * Vector3(0.0, demi.y, 0.0)).y
			var blocs: Array = []
			_pont_collecter(EditorInterface.get_edited_scene_root(), blocs)
			var axes := [boite.global_basis.x.normalized(), -boite.global_basis.x.normalized(), boite.global_basis.z.normalized(), -boite.global_basis.z.normalized()]
			var rebord := _pont_rebord(blocs, point, haut, axes)
			if not rebord.is_empty():
				var depart: Vector3 = rebord[0]
				var sens: Vector3 = (rebord[1] as Vector3)
				sens.y = 0.0
				sens = sens.normalized()
				if not _fantome.has_meta("pont_orig"):
					_fantome.set_meta("pont_orig", [_fantome.get("longueur"), _fantome.get("denivele")])
				var origine: Array = _fantome.get_meta("pont_orig")
				var epaisseur := float(_fantome.get("epaisseur"))
				# Le long du rebord, le pont se cale sur le pas d'aimantation (si le rebord est aligné sur les axes).
				var pas := float(Engine.get_meta("blocking_pas", 0.5))
				if pas > 0.0:
					var cale := depart
					if absf(sens.x) > 0.99:
						cale.z = snappedf(depart.z, pas)
					elif absf(sens.z) > 0.99:
						cale.x = snappedf(depart.x, pas)
					if not is_nan(_pont_plein(blocs, cale - sens * 0.02, haut, true)):
						depart = cale
				depart.y = haut
				# Le rebord d'en face : on traverse un vide, puis le premier plein rencontré.
				var longueur := float(origine[0])
				var denivele := 0.0
				var en_vide := false
				var t := 0.0
				while t < PONT_PORTEE_MAX:
					t += 0.25
					var hauteur_ici := _pont_plein(blocs, depart + sens * t, haut, false)
					if is_nan(hauteur_ici):
						en_vide = true
						continue
					if not en_vide:
						break   # pas de vide devant le rebord : rien à relier
					var bas_t := t - 0.25
					var haut_t := t
					for i in range(7):
						var milieu := (bas_t + haut_t) * 0.5
						if is_nan(_pont_plein(blocs, depart + sens * milieu, haut, false)):
							bas_t = milieu
						else:
							haut_t = milieu
					longueur = snappedf(haut_t, 0.01)
					denivele = snappedf(_pont_plein(blocs, depart + sens * haut_t, haut, false) - haut, 0.01)
					break
				longueur = clampf(longueur, 0.5, 100.0)
				if not is_equal_approx(float(_fantome.get("longueur")), longueur):
					_fantome.set("longueur", longueur)
				if not is_equal_approx(float(_fantome.get("denivele")), denivele):
					_fantome.set("denivele", denivele)
				_fantome.global_rotation.y = atan2(sens.x, sens.z)
				_fantome.global_position = Vector3(depart.x, haut - epaisseur, depart.z) + sens * (longueur * 0.5)
				_fantome.set_meta("auto_pont", true)
				return true
	if _fantome.has_meta("auto_pont"):
		var avant: Array = _fantome.get_meta("pont_orig", [])
		if avant.size() == 2:
			_fantome.set("longueur", avant[0])
			_fantome.set("denivele", avant[1])
		_fantome.remove_meta("auto_pont")
		_fantome.remove_meta("pont_orig")
		_fantome.global_rotation.y = _lacet
	return false


# Toit : vise-t-on le dessus d'un bloc ? Si oui le fantôme prend l'aire de ce dessus et s'y pose (renvoie vrai).
# Sinon le fantôme retrouve sa taille normale (renvoie faux).
func _caler_toit(point: Vector3) -> bool:
	var boite := _boite_touchee as CSGBox3D
	if boite != null and is_instance_valid(boite) and boite.is_inside_tree() and boite.global_basis.y.y > 0.999:
		var taille := boite.size * boite.global_basis.get_scale()
		var haut := boite.global_position.y + taille.y * 0.5
		# Seulement le dessus d'un vrai bloc (pas une dalle ou le sol, trop plats).
		if taille.y > 1.0 and absf(point.y - haut) < 0.03:
			if not _fantome.has_meta("toit_orig"):
				_fantome.set_meta("toit_orig", [_fantome.get("largeur"), _fantome.get("longueur")])
			_toit_point = point
			var yaw := boite.global_rotation.y
			# Par défaut le faîte suit le grand côté du bloc. R ajoute des quarts de tour (90 degrés).
			var quart := 1 if taille.x > taille.z + 0.001 else 0
			quart = (quart + _toit_quart) % 4
			var largeur := taille.x
			var longueur := taille.z
			if quart % 2 == 1:
				largeur = taille.z
				longueur = taille.x
			yaw += PI * 0.5 * quart
			largeur = clampf(largeur, 1.0, 100.0)
			longueur = clampf(longueur, 1.0, 100.0)
			if not is_equal_approx(float(_fantome.get("largeur")), largeur):
				_fantome.set("largeur", largeur)
			if not is_equal_approx(float(_fantome.get("longueur")), longueur):
				_fantome.set("longueur", longueur)
			_fantome.global_rotation.y = yaw
			_fantome.global_position = Vector3(boite.global_position.x, haut, boite.global_position.z)
			_fantome.set_meta("auto_toit", true)
			return true
	if _fantome.has_meta("auto_toit"):
		var origine: Array = _fantome.get_meta("toit_orig", [])
		if origine.size() == 2:
			_fantome.set("largeur", origine[0])
			_fantome.set("longueur", origine[1])
		_fantome.remove_meta("auto_toit")
		_fantome.remove_meta("toit_orig")
		_fantome.global_rotation.y = _lacet
	return false


# Dessus du bloc le plus haut qui se trouve sous ce point (vu du dessus) sans dépasser « haut_max ». Sinon « defaut ».
func _niveau_sous(noeud: Node, point: Vector3, haut_max: float, defaut: float) -> float:
	var meilleur := defaut
	if noeud == null or noeud == _fantome:
		return meilleur
	if noeud is CSGBox3D:
		var b := noeud as CSGBox3D
		if b.name != "Fondation" and not b.has_meta("eau") and b.operation == CSGShape3D.OPERATION_UNION \
				and b.is_visible_in_tree() and b.global_basis.y.y > 0.999 and (b.use_collision or b.has_meta("selectionnable")):
			var local := b.global_transform.affine_inverse() * point
			var demi := b.size * 0.5
			var dessus := b.global_position.y + demi.y
			if absf(local.x) <= demi.x and absf(local.z) <= demi.z and dessus <= haut_max and dessus > meilleur:
				meilleur = dessus
	for enfant in noeud.get_children():
		meilleur = _niveau_sous(enfant, point, haut_max, meilleur)
	return meilleur


# Escalier / rampe : vise-t-on la face verticale d'un bloc haut ? Si oui la pièce se pose au sol, face au mur, et sa hauteur
# devient celle du bloc : elle arrive pile en haut. Le long du mur, elle suit le curseur (calé sur le pas d'aimantation).
func _caler_escalier(point: Vector3) -> bool:
	var boite := _boite_touchee as CSGBox3D
	if boite != null and is_instance_valid(boite) and boite.is_inside_tree() and boite.name != "Fondation" \
			and boite.global_basis.y.y > 0.999 and boite.size.y > 1.0:
		var local := boite.global_transform.affine_inverse() * point
		var demi := boite.size * 0.5
		var ecart_x := absf(absf(local.x) - demi.x)
		var ecart_y := absf(absf(local.y) - demi.y)
		var ecart_z := absf(absf(local.z) - demi.z)
		var ecart_mur := minf(ecart_x, ecart_z)
		if ecart_mur < 0.03 and ecart_mur <= ecart_y:
			var sur_x := ecart_x < ecart_z
			var normale := boite.global_basis * (Vector3(signf(local.x), 0.0, 0.0) if sur_x else Vector3(0.0, 0.0, signf(local.z)))
			normale.y = 0.0
			if normale.length() > 0.001:
				normale = normale.normalized()
				var tangente := (boite.global_basis.z if sur_x else boite.global_basis.x).normalized()
				var demi_mur := demi.z if sur_x else demi.x
				var demi_face := demi.x if sur_x else demi.z
				if not _fantome.has_meta("esc_orig"):
					_fantome.set_meta("esc_orig", _fantome.get("hauteur"))
				var haut_mur := boite.global_position.y + demi.y
				var bas := boite.global_position.y - demi.y
				# Au pied du mur, un autre bloc plus bas (ex. un plateau voisin) sert de départ : l'escalier ne monte que la différence.
				var pied_sonde := boite.global_position + normale * (demi_face + 0.25) + tangente * (point - boite.global_position).dot(tangente)
				bas = maxf(bas, _niveau_sous(EditorInterface.get_edited_scene_root(), pied_sonde, haut_mur - 0.25, bas))
				var hauteur_voulue := haut_mur - bas
				if _nom_choisi.to_lower() == "rampe":
					hauteur_voulue = maxf(0.25, snappedf(hauteur_voulue, 0.25))
				_fantome.set("hauteur", clampf(hauteur_voulue, 0.5, 100.0))
				var longueur := float((_fantome.call("_empreinte") as Vector2).y)
				var largeur := float(_fantome.get("largeur"))
				var pas := float(Engine.get_meta("blocking_pas", 0.5))
				var lateral := (point - boite.global_position).dot(tangente)
				if pas > 0.0:
					lateral = snappedf(lateral, pas)
				var marge := demi_mur - largeur * 0.5
				lateral = clampf(lateral, -marge, marge) if marge > 0.0 else 0.0
				var pied := boite.global_position + normale * demi_face + tangente * lateral
				_fantome.global_rotation.y = atan2(normale.x, normale.z)
				_fantome.global_position = Vector3(pied.x, bas, pied.z) + normale * (longueur * 0.5)
				_fantome.set_meta("auto_escalier", true)
				return true
	if _fantome.has_meta("auto_escalier"):
		_fantome.remove_meta("auto_escalier")
		if _fantome.has_meta("esc_orig"):
			_fantome.set("hauteur", _fantome.get_meta("esc_orig"))
			_fantome.remove_meta("esc_orig")
		_fantome.global_rotation.y = _lacet
	return false


# Levier : vise-t-on la face verticale d'un bloc ? Si oui le fantôme s'y colle (renvoie vrai). Sinon il reprend sa rotation normale.
func _caler_levier(point: Vector3, enfoncement := 0.0) -> bool:
	var boite := _boite_touchee as CSGBox3D
	if boite != null and is_instance_valid(boite) and boite.is_inside_tree():
		var local := boite.global_transform.affine_inverse() * point
		var demi := boite.size * 0.5
		var ecart_x := absf(absf(local.x) - demi.x)
		var ecart_y := absf(absf(local.y) - demi.y)
		var ecart_z := absf(absf(local.z) - demi.z)
		var ecart_mur := minf(ecart_x, ecart_z)
		if ecart_mur < 0.03 and ecart_mur <= ecart_y:
			var normale_locale := Vector3(signf(local.x), 0.0, 0.0) if ecart_x < ecart_z else Vector3(0.0, 0.0, signf(local.z))
			var normale := boite.global_basis * normale_locale
			normale.y = 0.0
			if normale.length() > 0.001:
				normale = normale.normalized()
				_fantome.global_rotation.y = atan2(normale.x, normale.z)
				_fantome.global_position = point - normale * enfoncement
				_fantome.set_meta("auto_levier", true)
				if _fantome.has_method("_aimanter"):
					_fantome.call("_aimanter")   # cale le long du mur, sans le décoller
				return true
	if _fantome.has_meta("auto_levier"):
		_fantome.remove_meta("auto_levier")
		_fantome.global_rotation.y = _lacet
	return false


# Corniche : vise-t-on la face verticale d'un bloc ? Si oui, le côté arrière de la corniche se colle au mur (pile à la limite).
# Marche aussi sur les parois intérieures d'une maison creuse (faces des trous).
func _caler_corniche(point: Vector3) -> bool:
	var boite := _boite_touchee as CSGBox3D
	if boite != null and is_instance_valid(boite) and boite.is_inside_tree():
		var candidats: Array = [[boite, 1.0]]
		for enfant in boite.get_children():
			if String(enfant.name).begins_with("Trou") and enfant is CSGBox3D and enfant.is_inside_tree():
				candidats.append([enfant, -1.0])   # face intérieure d'un trou : le mur regarde vers l'intérieur
		for c in candidats:
			var forme := c[0] as CSGBox3D
			var signe := float(c[1])
			if forme.global_basis.y.y < 0.999:
				continue
			var local := forme.global_transform.affine_inverse() * point
			var demi := forme.size * 0.5
			var ecart_x := absf(absf(local.x) - demi.x)
			var ecart_y := absf(absf(local.y) - demi.y)
			var ecart_z := absf(absf(local.z) - demi.z)
			var ecart_mur := minf(ecart_x, ecart_z)
			if ecart_mur >= 0.03 or ecart_mur > ecart_y or absf(local.x) > demi.x + 0.03 or absf(local.z) > demi.z + 0.03:
				continue
			var sur_x := ecart_x < ecart_z
			var normale := forme.global_basis * (Vector3(signf(local.x), 0.0, 0.0) if sur_x else Vector3(0.0, 0.0, signf(local.z)))
			normale.y = 0.0
			if normale.length() < 0.001:
				continue
			normale = normale.normalized() * signe   # vers l'extérieur du mur
			var tangente := Vector3.UP.cross(normale).normalized()
			var pas := float(Engine.get_meta("blocking_pas", 0.5))
			var lateral := point.dot(tangente)
			var hauteur := point.y
			if pas > 0.0:
				lateral = snappedf(lateral, pas)
				hauteur = snappedf(hauteur, pas)
			# Le long du mur on suit le curseur ; la profondeur est exacte : le dos de la corniche touche la paroi.
			var face := point - tangente * point.dot(tangente)   # point du mur, sans la composante le long du mur
			var profondeur := float(_fantome.get("profondeur"))
			var centre := face + tangente * lateral + normale * (profondeur * 0.5)
			_fantome.global_rotation = Vector3(0.0, atan2(-normale.x, -normale.z), 0.0)   # son côté +Z (arrière) regarde le mur
			_fantome.global_position = Vector3(centre.x, hauteur, centre.z)
			_fantome.set_meta("auto_corniche", true)
			return true
	if _fantome.has_meta("auto_corniche"):
		_fantome.remove_meta("auto_corniche")
		_fantome.global_rotation = Vector3(0.0, _lacet, 0.0)
	return false


const CARTE_DE_MARCHE := "res://scripts/navigation_niveau.gd"


# La scène a-t-elle déjà sa carte de marche (nœud « Navigation ») ?
func _a_carte_de_marche(noeud: Node) -> bool:
	var script := noeud.get_script() as Script
	if script != null and script.resource_path == CARTE_DE_MARCHE:
		return true
	for enfant in noeud.get_children():
		if enfant.owner != null and _a_carte_de_marche(enfant):
			return true
	return false


func _poser() -> Node3D:
	var racine := EditorInterface.get_edited_scene_root()
	var decor := _trouver_decor()
	if racine == null or decor == null or _fantome == null or not is_instance_valid(_fantome) or not _fantome.visible:
		return null
	# Comme un glisser-déposer de Godot : la pièce reste liée à sa scène, sans copie du script dans le fichier de la ville.
	var piece := _scene_choisie.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	_appliquer_preset(piece)
	if _modele.is_empty() and piece.has_method("sans_sol"):
		piece.set("avec_sol", false)   # les bâtiments neufs n'ont pas de sol par défaut (réglable dans l'Inspecteur)
	if _modele.is_empty() and "creuse_les_blocs" in piece:
		piece.creuse_les_blocs = true   # arche, conduit, cheminée : creusent les blocs qu'elles traversent
	var annuler := get_undo_redo()
	annuler.create_action("Poser " + _nom_choisi)
	annuler.add_do_method(decor, "add_child", piece, true)
	annuler.add_do_method(piece, "set_owner", racine)
	annuler.add_do_reference(piece)
	annuler.add_undo_method(decor, "remove_child", piece)
	if _nom_choisi in ["Garde", "PNJ"] and not _a_carte_de_marche(racine):
		# Premier garde ou PNJ de la scène : on ajoute la carte de marche, sans laquelle il ne contourne pas les murs.
		var carte := Node.new()
		carte.name = "Navigation"
		carte.set_script(load(CARTE_DE_MARCHE))
		annuler.add_do_method(racine, "add_child", carte, true)
		annuler.add_do_method(carte, "set_owner", racine)
		annuler.add_do_reference(carte)
		annuler.add_undo_method(racine, "remove_child", carte)
	annuler.commit_action()
	# Le preset est réappliqué maintenant que la pièce est prête, pour que le menu remplisse bien les chiffres.
	if _modele.is_empty() and _preset_valeur >= 0:
		var propriete_preset := _propriete_preset(piece)
		if propriete_preset != "":
			piece.set(propriete_preset, _preset_valeur)
	# Cheminée neuve : son âtre (un passage enfant) est ajouté, une fois la pièce prête.
	if _modele.is_empty() and _nom_choisi.to_lower() == "cheminée" and "atre" in piece:
		piece.set("atre", true)
	# Même position que le fantôme (déjà calée sur la grille).
	var toit_cale := _fantome.has_meta("auto_toit")
	if toit_cale:
		# Toit calé sur un bloc : même taille que le fantôme, et on n'y touche pas avec l'aimantation.
		piece.set("aimanter", false)
		piece.set("largeur", _fantome.get("largeur"))
		piece.set("longueur", _fantome.get("longueur"))
	if _fantome.has_meta("auto_pont"):
		# Pont accroché à un rebord : même longueur et même dénivelé que le fantôme.
		piece.set("aimanter", false)
		piece.set("longueur", _fantome.get("longueur"))
		piece.set("denivele", _fantome.get("denivele"))
	if _fantome.has_meta("auto_escalier"):
		# Escalier / rampe calés sur un mur : même hauteur que le fantôme, sans aimantation qui les décollerait du mur.
		piece.set("aimanter", false)
		piece.set("hauteur", _fantome.get("hauteur"))
	var est_plateau := _nom_choisi.to_lower() == "plateau"
	if est_plateau:
		piece.set("aimanter", false)
	var corniche_calee := _fantome.has_meta("auto_corniche")
	if corniche_calee:
		piece.set("aimanter", false)   # collée au mur : l'aimantation ne doit pas la décaler
	piece.global_rotation.y = _fantome.global_rotation.y
	piece.global_position = _fantome.global_position
	if toit_cale or est_plateau or corniche_calee or _fantome.has_meta("auto_escalier") or _fantome.has_meta("auto_pont"):
		piece.set("aimanter", true)   # posée au bon endroit, puis l'aimantation reprend quand on la déplace
	if est_plateau:
		_remonter_blocs(piece)
	# La pièce posée devient la sélection (visible dans la liste Scène et dans l'Inspecteur).
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(piece)
	EditorInterface.mark_scene_as_unsaved()
	return piece


# Le plateau « petit » est-il entièrement dans l'empreinte du plateau « grand » (vue de dessus) ?
func _plateau_inclus_dans(grand: Node3D, petit: Node3D) -> bool:
	if grand == petit:
		return false
	var inverse := grand.global_transform.affine_inverse()
	var demi_l := float(petit.get("longueur")) * 0.5
	var demi_w := float(petit.get("largeur")) * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var coin: Vector3 = inverse * (petit.global_transform * Vector3(sx * demi_l, 0.0, sz * demi_w))
			if absf(coin.x) > float(grand.get("longueur")) * 0.5 + 0.05 or absf(coin.z) > float(grand.get("largeur")) * 0.5 + 0.05:
				return false
	return true


# Tout ce qui suit un plateau quand son dessus monte ou descend : les blocs posés dessus, les plateaux qu'il englobe
# entièrement, et (de proche en proche) ce qui est posé sur ces plateaux.
func _suiveurs(plateau: Node3D) -> Array:
	var resultat: Array = []
	var vus := {plateau: true}
	var file: Array = [plateau]
	var decor := plateau.get_parent()
	while not file.is_empty() and decor != null:
		var courant: Node3D = file.pop_front()
		for d in (_poses_sur(courant)["poses"] as Array):
			var bloc := d[0] as Node3D
			if not vus.has(bloc):
				vus[bloc] = true
				resultat.append(bloc)
		for enfant in decor.get_children():
			if enfant is Node3D and not vus.has(enfant) and not enfant.has_meta("fantome") \
					and enfant.scene_file_path.get_file() == "plateau.tscn" and _plateau_inclus_dans(courant, enfant):
				vus[enfant] = true
				resultat.append(enfant)
				file.append(enfant)
	return resultat


# Le centre d'un bloc est-il au dessus de l'empreinte du plateau ? Marche aussi quand le plateau est tourné.
func _centre_sur_plateau(plateau: Node3D, centre: Vector3) -> bool:
	var local := plateau.global_transform.affine_inverse() * centre
	return absf(local.x) <= float(plateau.get("longueur")) * 0.5 and absf(local.z) <= float(plateau.get("largeur")) * 0.5


# Les blocs qui reposent sur un plateau (base au niveau de son dessus, avec les étages empilés au dessus).
# Renvoie {"haut": dessus du plateau, "poses": [[noeud, boite], ...]}.
func _poses_sur(plateau: Node3D) -> Dictionary:
	var resultat := {"haut": 0.0, "poses": []}
	var decor := plateau.get_parent()
	var zone_variant: Variant = CREUSAGE.boite_monde(plateau, true)
	if decor == null or zone_variant == null:
		return resultat
	var zone := zone_variant as AABB
	resultat["haut"] = zone.end.y
	var candidats: Array = []
	for enfant in decor.get_children():
		if enfant == plateau or not (enfant is Node3D) or enfant.has_meta("fantome") \
				or enfant.is_in_group("blocking_sol_auto") or enfant.is_in_group("blocking_eau") or enfant.scene_file_path.get_file() == "plateau.tscn":
			continue
		var boite_variant: Variant = CREUSAGE.boite_monde(enfant, true)
		if boite_variant == null:
			continue
		var boite := boite_variant as AABB
		var centre := boite.get_center()
		if _centre_sur_plateau(plateau, centre):
			candidats.append([enfant, boite])
	candidats.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as AABB).position.y < (b[1] as AABB).position.y)
	var poses: Array = []
	for c in candidats:
		var boite := c[1] as AABB
		var repose := absf(boite.position.y - zone.end.y) < 0.2
		if not repose:
			for d in poses:
				var autre := d[1] as AABB
				if boite.position.x < autre.end.x and boite.end.x > autre.position.x \
						and boite.position.z < autre.end.z and boite.end.z > autre.position.z \
						and absf(boite.position.y - autre.end.y) < 0.05:
					repose = true
					break
		if repose:
			poses.append(c)
	resultat["poses"] = poses
	return resultat


var _poses_notees := {}   # plateau -> blocs qui reposaient dessus au début de l'étirement


# Début d'un étirement par les poignées : si c'est un plateau, on note les blocs posés dessus.
func _trace(texte: String) -> void:
	EditorInterface.get_editor_toaster().push_toast("[poignées] " + texte, EditorToaster.SEVERITY_INFO)


func _noter_poses(noeud: Node3D) -> void:
	if noeud.scene_file_path.get_file() != "plateau.tscn":
		return
	var maintenant := Time.get_ticks_msec()
	# Godot relance parfois le geste à chaque mouvement : on garde la liste de départ tant que le geste continue.
	if _poses_notees.has(noeud) and maintenant - int(_poses_notees[noeud]["t"]) < 2000 and not (_poses_notees[noeud]["origines"] as Dictionary).is_empty():
		_poses_notees[noeud]["t"] = maintenant
		return
	var info := _poses_sur(noeud)
	var origines := {}
	for bloc in _suiveurs(noeud):
		origines[bloc] = (bloc as Node3D).global_position
	info["origines"] = origines
	info["t"] = maintenant
	print("[poignees] plateau ", noeud.name, " : dessus ", info["haut"], ", blocs posés dessus : ", origines.size())
	_poses_notees[noeud] = info


# Pendant l'étirement : les blocs posés sur le plateau suivent son dessus en direct.
func _suivre_direct(noeud: Node3D) -> void:
	if not _poses_notees.has(noeud):
		return
	var info: Dictionary = _poses_notees[noeud]
	var zone_variant: Variant = CREUSAGE.boite_monde(noeud, true)
	if zone_variant == null:
		return
	info["t"] = Time.get_ticks_msec()
	var ecart := (zone_variant as AABB).end.y - float(info["haut"])
	for bloc in (info["origines"] as Dictionary):
		if is_instance_valid(bloc):
			(bloc as Node3D).global_position = (info["origines"][bloc] as Vector3) + Vector3(0.0, ecart, 0.0)


# Étirement annulé en cours de geste : les blocs posés reprennent leur place de départ.
func _annuler_suivi(noeud: Node3D) -> void:
	if not _poses_notees.has(noeud):
		return
	var origines: Dictionary = _poses_notees[noeud]["origines"]
	for bloc in origines:
		if is_instance_valid(bloc):
			(bloc as Node3D).global_position = origines[bloc]
	_poses_notees.erase(noeud)


var _id_etirement := 0
var _dernier_etirement := 0


# Fin d'un étirement par les poignées : une seule action annulable (Ctrl+Z / Ctrl+Y) pour la taille du bloc,
# les blocs posés dessus qui le suivent, et ceux d'en dessous qui remontent.
func _enregistrer_etirement(noeud: Node3D, taille0: Vector3, origine0: Vector3, taille1: Vector3, position1: Vector3) -> void:
	var maintenant := Time.get_ticks_msec()
	if maintenant - _dernier_etirement > 1500:
		_id_etirement += 1
	_dernier_etirement = maintenant
	var annuler := get_undo_redo()
	annuler.create_action("Étirer une face " + str(_id_etirement), UndoRedo.MERGE_ALL)
	annuler.add_do_method(noeud, "fixer_taille_poignees", taille1)
	annuler.add_do_property(noeud, "global_position", position1)
	annuler.add_undo_method(noeud, "fixer_taille_poignees", taille0)
	annuler.add_undo_property(noeud, "global_position", origine0)
	if _poses_notees.has(noeud):
		var info: Dictionary = _poses_notees[noeud]
		_poses_notees.erase(noeud)
		var zone_variant: Variant = CREUSAGE.boite_monde(noeud, true)
		if zone_variant != null:
			var ecart := (zone_variant as AABB).end.y - float(info["haut"])
			if absf(ecart) >= 0.01:
				for bloc in (info["origines"] as Dictionary):
					if is_instance_valid(bloc):
						annuler.add_do_property(bloc, "global_position", (info["origines"][bloc] as Vector3) + Vector3(0.0, ecart, 0.0))
						annuler.add_undo_property(bloc, "global_position", info["origines"][bloc])
		if noeud.scene_file_path.get_file() == "plateau.tscn":
			_remonter_blocs(noeud, annuler)
	annuler.commit_action()
	print("[poignees] annulation enregistrée : ", noeud.name, ", taille ", taille0, " -> ", taille1)


# Après un étirement de plateau : les blocs qui reposaient dessus suivent son dessus, en haut comme en bas.
func _suivre_plateau(plateau: Node3D, avant: Dictionary) -> void:
	var zone_variant: Variant = CREUSAGE.boite_monde(plateau, true)
	if zone_variant == null:
		return
	var ecart := (zone_variant as AABB).end.y - float(avant["haut"])
	if absf(ecart) < 0.01 or (avant["poses"] as Array).is_empty():
		return
	var annuler := get_undo_redo()
	annuler.create_action("Les blocs suivent le plateau", UndoRedo.MERGE_ALL)
	for d in avant["poses"]:
		var noeud := d[0] as Node3D
		if noeud == null or not is_instance_valid(noeud):
			continue
		var depart := noeud.global_position
		annuler.add_do_property(noeud, "global_position", depart + Vector3(0.0, ecart, 0.0))
		annuler.add_undo_property(noeud, "global_position", depart)
	annuler.commit_action()
	EditorInterface.get_editor_toaster().push_toast(str((avant["poses"] as Array).size()) + " bloc(s) suivent le plateau.", EditorToaster.SEVERITY_INFO)


# Après la pose d'un plateau : les blocs dont le centre est sous le plateau et dont la base est plus basse que son dessus
# remontent à son sommet. Un bloc posé sur un bloc remonté (étage) monte du même écart. Annulable avec la pose (Ctrl+Z).
func _remonter_blocs(plateau: Node3D, action_commune: Object = null) -> void:
	var decor := plateau.get_parent()
	var zone_variant: Variant = CREUSAGE.boite_monde(plateau, true)
	if decor == null or zone_variant == null:
		return
	var zone := zone_variant as AABB
	var haut := zone.end.y
	var candidats: Array = []
	for enfant in decor.get_children():
		if enfant == plateau or not (enfant is Node3D) or enfant.has_meta("fantome") \
				or enfant.is_in_group("blocking_sol_auto") or enfant.is_in_group("blocking_eau"):
			continue
		var est_plateau_voisin: bool = enfant.scene_file_path.get_file() == "plateau.tscn"
		if est_plateau_voisin and not _plateau_inclus_dans(plateau, enfant):
			continue   # un plateau ne monte avec un autre que s'il est entièrement dedans
		var boite_variant: Variant = CREUSAGE.boite_monde(enfant, true)
		if boite_variant == null:
			continue
		var boite := boite_variant as AABB
		var centre := boite.get_center()
		if est_plateau_voisin or _centre_sur_plateau(plateau, centre):
			candidats.append([enfant, boite])
	candidats.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as AABB).position.y < (b[1] as AABB).position.y)
	var decales: Array = []   # [noeud, boite avant, écart]
	for c in candidats:
		var boite := c[1] as AABB
		var ecart := 0.0
		if boite.position.y < haut - 0.02:
			ecart = haut - boite.position.y
		else:
			for d in decales:
				var autre := d[1] as AABB
				var recouvre := boite.position.x < autre.end.x and boite.end.x > autre.position.x \
						and boite.position.z < autre.end.z and boite.end.z > autre.position.z
				if recouvre and absf(boite.position.y - autre.end.y) < 0.05:
					ecart = float(d[2])
					break
		if ecart > 0.0:
			decales.append([c[0], boite, ecart])
	if decales.is_empty():
		return
	var annuler: Object = action_commune
	if annuler == null:
		annuler = get_undo_redo()
		annuler.create_action("Remonter les blocs sous le plateau", UndoRedo.MERGE_ALL)
	for d in decales:
		var noeud := d[0] as Node3D
		var avant := noeud.global_position
		annuler.add_do_property(noeud, "global_position", avant + Vector3(0.0, float(d[2]), 0.0))
		annuler.add_undo_property(noeud, "global_position", avant)
	if action_commune == null:
		annuler.commit_action()
	EditorInterface.get_editor_toaster().push_toast(str(decales.size()) + " bloc(s) remonté(s) sur le plateau.", EditorToaster.SEVERITY_INFO)


# Cherche les boutons Sélection / Déplacement / Rotation / Échelle de la barre d'outils 3D (par leurs touches Q, W, E, R).
func _chercher_boutons_mode(noeud: Node, resultat: Dictionary) -> void:
	if noeud is Button and (noeud as Button).toggle_mode and (noeud as Button).shortcut != null \
			and (noeud as Button).is_visible_in_tree():
		for evenement in (noeud as Button).shortcut.events:
			if evenement is InputEventKey and not (evenement as InputEventKey).ctrl_pressed \
					and not (evenement as InputEventKey).shift_pressed and not (evenement as InputEventKey).alt_pressed:
				var touche := int((evenement as InputEventKey).keycode)
				if touche == 0:
					touche = int((evenement as InputEventKey).physical_keycode)
				var index := [KEY_Q, KEY_W, KEY_E, KEY_R].find(touche)
				if index >= 0 and not resultat.has(index):
					resultat[index] = noeud
	for enfant in noeud.get_children():
		_chercher_boutons_mode(enfant, resultat)


# Mode actuel du gizmo : 0 sélection, 1 déplacement, 2 rotation, 3 échelle, -1 si on ne le trouve pas.
func _mode_gizmo() -> int:
	var boutons := {}
	_chercher_boutons_mode(EditorInterface.get_editor_main_screen(), boutons)
	if boutons.size() < 4:
		return -1
	for index in boutons:
		if (boutons[index] as Button).button_pressed:
			return int(index)
	return -1


# Vrai si le point de l'écran est sur une poignée de face d'un bloc sélectionné (c'est Godot qui la gère).
func _sur_poignee(camera: Camera3D, noeud: Node3D, ecran: Vector2, echelle: float) -> bool:
	if not noeud.has_method("taille_poignees"):
		return false
	var positions: Array = POIGNEES.positions_locales(noeud.call("taille_poignees"))
	for id in POIGNEES.ids_poignees():
		var monde: Vector3 = noeud.global_transform * ((positions[id] as Vector3) + POIGNEES.centre_de(noeud))
		if camera.is_position_behind(monde):
			continue
		if camera.unproject_position(monde).distance_to(ecran) < 18.0 * echelle:
			return true
	return false


# Vrai si le point de l'écran est sur les flèches de déplacement (ou les carrés de plan) de la pièce.
func _sur_fleches(camera: Camera3D, noeud: Node3D, ecran: Vector2, echelle: float, mode := -1) -> bool:
	if mode == 0:
		return false   # mode Sélection : pas de gizmo
	var origine := noeud.global_position
	if camera.is_position_behind(origine):
		return false
	var p0: Vector2 = camera.unproject_position(origine)
	if mode != 2 and p0.distance_to(ecran) < (45.0 if mode > 0 else 60.0) * echelle:
		return true
	var longueur := 170.0 * echelle
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK,
			noeud.global_basis.x.normalized(), noeud.global_basis.y.normalized(), noeud.global_basis.z.normalized()]
	var axes_utiles: Array[Vector3] = []
	if mode != 2:
		axes_utiles = axes   # en mode rotation, ce ne sont pas les flèches qu'on protège mais les cercles
	for axe in axes_utiles:
		var p1: Vector2 = camera.unproject_position(origine + axe)
		var direction := p1 - p0
		if direction.length() < 0.001:
			continue
		var bout := p0 + direction.normalized() * longueur
		var proche := Geometry2D.get_closest_point_to_segment(ecran, p0, bout)
		if proche.distance_to(ecran) < 22.0 * echelle:
			return true
	# Cercles du mode rotation : trois plans (repère du monde et de la pièce) et le cercle face à la caméra.
	var px_par_unite := p0.distance_to(camera.unproject_position(origine + camera.global_basis.x.normalized()))
	if px_par_unite > 0.001 and (mode == 2 or mode < 0):
		var plans: Array = [
			[Vector3.RIGHT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.RIGHT, Vector3.BACK],
			[noeud.global_basis.x.normalized(), noeud.global_basis.y.normalized()],
			[noeud.global_basis.y.normalized(), noeud.global_basis.z.normalized()],
			[noeud.global_basis.x.normalized(), noeud.global_basis.z.normalized()],
			[camera.global_basis.x.normalized(), camera.global_basis.y.normalized()]]
		for rayon_px in [117.0, 135.0]:
			var rayon_monde: float = float(rayon_px) * echelle / px_par_unite
			for plan in plans:
				var precedent := Vector2.ZERO
				var a_precedent := false
				for i in range(41):
					var angle := TAU * float(i) / 40.0
					var point3d: Vector3 = origine + (plan[0] * cos(angle) + plan[1] * sin(angle)) * rayon_monde
					if camera.is_position_behind(point3d):
						a_precedent = false
						continue
					var point2d: Vector2 = camera.unproject_position(point3d)
					if a_precedent:
						var proche_cercle := Geometry2D.get_closest_point_to_segment(ecran, precedent, point2d)
						if proche_cercle.distance_to(ecran) < 18.0 * echelle:
							return true
					precedent = point2d
					a_precedent = true
	return false


# Touche + : ajoute, juste au-dessus de chaque pièce sélectionnée, une pièce identique (mêmes réglages, même rotation).
func _empiler() -> void:
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return
	var pieces: Array[Node3D] = []
	for noeud in EditorInterface.get_selection().get_selected_nodes():
		if noeud is Node3D and noeud.has_method("_aimanter") and noeud.owner == racine and noeud.scene_file_path != "" \
				and noeud != _fantome and noeud.get_parent() != null:
			pieces.append(noeud as Node3D)
	if pieces.is_empty():
		return
	var copies: Array[Node3D] = []
	var annuler := get_undo_redo()
	annuler.create_action("Empiler une pièce identique")
	for piece in pieces:
		var copie := (load(piece.scene_file_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		if "aimanter" in copie:
			copie.aimanter = false   # on place la copie nous-mêmes, sans la recaler
		annuler.add_do_method(piece.get_parent(), "add_child", copie, true)
		annuler.add_do_method(copie, "set_owner", racine)
		annuler.add_do_reference(copie)
		annuler.add_undo_method(piece.get_parent(), "remove_child", copie)
		copies.append(copie)
	annuler.commit_action()
	for i in range(pieces.size()):
		var piece := pieces[i]
		var copie := copies[i]
		_appliquer_etat(copie, _etat_de(piece))
		var zones: Array[AABB] = []
		_aabb_pieces(piece, zones)
		var haut := piece.global_position.y + 1.0
		if not zones.is_empty():
			var boite := zones[0]
			for z in zones:
				boite = boite.merge(z)
			haut = boite.end.y
		copie.global_position = Vector3(piece.global_position.x, haut, piece.global_position.z)
		if "aimanter" in copie:
			copie.aimanter = true
		if "fondation_auto" in copie:
			copie.fondation_auto = false   # une copie empilée repose sur la pièce du dessous : pas de colonne jusqu'au sol
		if "sol_automatique" in copie and copie.has_method("_reconstruire"):
			copie.call_deferred("_reconstruire")   # le sol automatique d'une maison dépend de ce qu'il y a dessous
	var selection := EditorInterface.get_selection()
	selection.clear()
	for copie in copies:
		selection.add_node(copie)
	EditorInterface.mark_scene_as_unsaved()


# Convertit une position de souris (fenêtre) en position dans la vue 3D.
func _ecran_depuis(position: Vector2) -> Vector2:
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var conteneur := vue.get_parent() as Control
	if conteneur == null:
		return position
	return (position - conteneur.get_global_rect().position) * (Vector2(vue.size) / conteneur.size)


# Liste les pièces de la scène (celles qui ont un script de pièce), sans entrer dans les pièces elles-mêmes.
func _collecter_pieces(noeud: Node, racine: Node, liste: Array[Node3D]) -> void:
	for enfant in noeud.get_children():
		if enfant == _fantome:
			continue
		if enfant is Node3D and (enfant.has_method("_aimanter") or enfant.has_method("_decalage_sol")) and enfant.owner == racine:
			liste.append(enfant as Node3D)
		elif enfant.owner == racine or enfant == racine:
			_collecter_pieces(enfant, racine, liste)


func _aabb_pieces(noeud: Node, zones: Array[AABB]) -> void:
	if noeud is CSGShape3D and (noeud as CSGShape3D).is_visible_in_tree():
		var forme := noeud as CSGShape3D
		var zone := forme.global_transform * forme.get_aabb()
		if zone.size != Vector3.ZERO:
			zones.append(zone)
	for enfant in noeud.get_children():
		_aabb_pieces(enfant, zones)


# Fin d'un clic ou d'un glissement dans la vue 3D : sélectionne la pièce cliquée, ou toutes celles du rectangle.
func _finir_lasso(fin: Vector2, debut: Vector2, piece: Node, maj: bool) -> void:
	var selection := EditorInterface.get_selection()
	if debut.distance_to(fin) < 6.0:
		if piece != null and is_instance_valid(piece):
			if not maj:
				selection.clear()
			selection.add_node(piece)
		return
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var camera := vue.get_camera_3d()
	var racine := EditorInterface.get_edited_scene_root()
	if camera == null or racine == null:
		return
	var rectangle := Rect2(debut, Vector2.ZERO).expand(fin)
	var pieces: Array[Node3D] = []
	_collecter_pieces(racine, racine, pieces)
	var trouvees: Array[Node3D] = []
	for p in pieces:
		if not p.is_visible_in_tree():
			continue
		var zones: Array[AABB] = []
		_aabb_pieces(p, zones)
		if zones.is_empty():
			continue
		var boite := zones[0]
		for z in zones:
			boite = boite.merge(z)
		if camera.is_position_behind(boite.get_center()):
			continue
		var coins := Rect2(camera.unproject_position(boite.get_center()), Vector2.ZERO)
		var tous := Rect2()
		var premier := true
		for i in range(8):
			var coin3d := boite.get_endpoint(i)
			if camera.is_position_behind(coin3d):
				continue
			var coin2d := camera.unproject_position(coin3d)
			if premier:
				tous = Rect2(coin2d, Vector2.ZERO)
				premier = false
			else:
				tous = tous.expand(coin2d)
		# Une pièce est prise si son centre est dans le rectangle, ou si elle y tient en entier.
		if rectangle.has_point(coins.position) or (not premier and rectangle.encloses(tous)):
			trouvees.append(p)
	if trouvees.is_empty():
		return
	if not maj:
		selection.clear()
	for p in trouvees:
		selection.add_node(p)


# Clic sur une pièce dans la vue 3D, quand aucune pièce n'est en cours de pose.
# Godot ne propose pas au clic les formes des pièces (elles ne sont pas enregistrées dans la scène) : on s'en charge ici.
func _input(event: InputEvent) -> void:
	if _red_piece != null:
		if event is InputEventMouseMotion or (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			var vue_redim := EditorInterface.get_editor_viewport_3d(0)
			var conteneur_redim := vue_redim.get_parent() as Control
			var camera_redim := vue_redim.get_camera_3d()
			if conteneur_redim != null and camera_redim != null:
				var echelle_redim := Vector2(vue_redim.size) / conteneur_redim.size
				var ecran_redim: Vector2 = (event.position - conteneur_redim.get_global_rect().position) * echelle_redim
				if event is InputEventMouseMotion:
					if not _red_actif and ecran_redim.distance_to(_red_ecran0) > 6.0:
						_red_actif = true
						if "aimanter" in _red_piece:
							_red_piece.aimanter = false
					if _red_actif:
						_redimensionner(camera_redim, ecran_redim)
					return
			if event is InputEventMouseButton:
				_fin_redim(true)
				get_viewport().set_input_as_handled()
				return
	if _etire != null and event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_finir_etirement()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G \
			and not (event.ctrl_pressed or event.alt_pressed or event.shift_pressed or event.meta_pressed):
		var focus := get_viewport().gui_get_focus_owner()
		if not (focus is LineEdit or focus is TextEdit) and _souris_sur_vue():
			_pas_suivant()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X \
			and not (event.ctrl_pressed or event.alt_pressed or event.shift_pressed or event.meta_pressed):
		var focus_x := get_viewport().gui_get_focus_owner()
		if not (focus_x is LineEdit or focus_x is TextEdit) and _souris_sur_vue():
			_xray_regler(not _xray)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and _scene_choisie == null \
			and (event.keycode == KEY_KP_ADD or event.keycode == KEY_PLUS or event.unicode == 43) \
			and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		var focus_plus := get_viewport().gui_get_focus_owner()
		if not (focus_plus is LineEdit or focus_plus is TextEdit) and _souris_sur_vue():
			_empiler()
			get_viewport().set_input_as_handled()
			return
	if _lasso_actif and event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_lasso_actif = false
		# Après Godot : il traite lui-même le relâchement, puis on fixe la sélection.
		_finir_lasso.call_deferred(_ecran_depuis(event.position), _lasso_debut, _lasso_piece, _lasso_maj)
		return
	if _scene_choisie != null:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var conteneur := vue.get_parent() as Control
	if conteneur == null or not conteneur.is_visible_in_tree():
		return
	if not conteneur.get_global_rect().has_point(event.position):
		return
	# On ne réagit que si la souris est sur la vue elle-même, pas sur un bouton ou un menu posé dessus.
	var survole := conteneur.get_viewport().gui_get_hovered_control()
	if survole == null or survole.get_class() != "Control" or survole.get_parent() != conteneur.get_parent():
		return
	var camera := vue.get_camera_3d()
	if camera == null:
		return
	var echelle: Vector2 = Vector2(vue.size) / conteneur.size
	var ecran: Vector2 = (event.position - conteneur.get_global_rect().position) * echelle
	# Si le clic tombe sur les flèches de déplacement d'une pièce sélectionnée, on laisse Godot faire.
	var selection := EditorInterface.get_selection()
	var mode_gizmo := _mode_gizmo()
	# Avec Maj on veut choisir des pièces : les flèches et les poignées des pièces déjà choisies ne doivent pas bloquer le clic.
	if not event.shift_pressed:
		for noeud in selection.get_selected_nodes():
			if noeud is Node3D and _sur_fleches(camera, noeud as Node3D, ecran, echelle.x, mode_gizmo):
				return
			if noeud is Node3D and _sur_poignee(camera, noeud as Node3D, ecran, echelle.x):
				return
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return
	_boite_touchee = null
	_boite_eau = null
	_t_eau = INF
	var rayon_o := camera.project_ray_origin(ecran)
	var rayon_d := camera.project_ray_normal(ecran)
	_xray_clic = _xray
	var t := _meilleur_rayon(racine, rayon_o, rayon_d, INF)
	_xray_clic = false
	if t == INF and _xray and not _xray_fantomes.is_empty():
		# Rien derrière la couche transparente : on prend la couche elle-même.
		_boite_touchee = null
		_boite_eau = null
		_t_eau = INF
		t = _meilleur_rayon(racine, rayon_o, rayon_d, INF)
	if _boite_eau != null and _eau_gagne(t, rayon_o, rayon_d):
		_boite_touchee = _boite_eau
		t = _t_eau
	var piece: Node = null
	if t != INF and _boite_touchee != null:
		piece = _boite_touchee
		while piece != null and piece.owner != racine:
			piece = piece.get_parent()
		if piece == racine:
			piece = null
	if piece == null:
		# Aucune de nos pièces sous la souris : un glissement dessinera un rectangle de sélection (Godot le dessine).
		if not (event.ctrl_pressed or Input.is_key_pressed(KEY_SPACE)):
			_lasso_actif = true
			_lasso_debut = ecran
			_lasso_piece = null
			_lasso_maj = event.shift_pressed
		return
	if event.ctrl_pressed:
		_pipette(piece)
		get_viewport().set_input_as_handled()
		return
	if event.shift_pressed:
		# Maj + clic : ajoute la pièce à la sélection (ou la retire si elle y était déjà).
		if piece in selection.get_selected_nodes():
			selection.remove_node(piece)
		else:
			selection.add_node(piece)
		get_viewport().set_input_as_handled()
		return
	# Clic simple sur une pièce : on la sélectionne au relâchement. Un glissement fait un rectangle de sélection.
	_lasso_actif = true
	_lasso_debut = ecran
	_lasso_piece = piece
	_lasso_maj = false


# ---- Vision rayons X -------------------------------------------------------------------------------------------

# Le bloc « entier » (racine de la forme) auquel appartient une boite : c'est lui qu'on rend transparent.
func _xray_racine(boite: Node) -> Node:
	var n: Node = boite
	while n.get_parent() is CSGShape3D:
		n = n.get_parent()
	return n


func _xray_regler(actif: bool) -> void:
	_xray = actif
	if _xray_bouton != null and is_instance_valid(_xray_bouton):
		_xray_bouton.set_pressed_no_signal(actif)
	set_process(actif)
	if actif:
		if _xray_cercle == null or not is_instance_valid(_xray_cercle):
			var vue := EditorInterface.get_editor_viewport_3d(0)
			var hote := vue.get_parent().get_parent() as Control
			if hote != null:
				_xray_cercle = Control.new()
				_xray_cercle.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hote.add_child(_xray_cercle)
				_xray_cercle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				_xray_cercle.draw.connect(_xray_dessiner)
		_xray_derniere = Vector4(INF, INF, INF, INF)
		_xray_etat = {}
	else:
		_xray_restaurer()
		if _xray_cercle != null and is_instance_valid(_xray_cercle):
			_xray_cercle.queue_free()
		_xray_cercle = null


func _xray_dessiner() -> void:
	if _xray_cercle == null or not _souris_sur_vue():
		return
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var conteneur := vue.get_parent() as Control
	var echelle := Vector2(vue.size) / conteneur.size
	var centre := _xray_cercle.get_local_mouse_position()
	_xray_cercle.draw_arc(centre, _xray_rayon / echelle.x, 0.0, TAU, 72, Color(1, 1, 1, 0.55), 1.5, true)


func _xray_restaurer() -> void:
	for bloc in _xray_fantomes.keys():
		_xray_rendre_opaque(bloc)
	_xray_fantomes.clear()


# Oublie les blocs supprimés ou reconstruits entre temps (ex. après un redimensionnement).
func _xray_purger() -> void:
	for bloc in _xray_fantomes.keys():
		if not is_instance_valid(bloc):
			_xray_fantomes.erase(bloc)


# Toutes les formes d'un bloc qui ont un matériau (la racine et ses enfants).
func _xray_formes(noeud: Node, liste: Array) -> void:
	if noeud is CSGShape3D and "material" in noeud:
		liste.append(noeud)
	for enfant in noeud.get_children():
		_xray_formes(enfant, liste)


func _xray_materiau_clair(original: Material) -> Material:
	if _xray_materiaux.has(original) and is_instance_valid(_xray_materiaux[original]):
		return _xray_materiaux[original]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var couleur := Color(0.7, 0.7, 0.7)
	if original is StandardMaterial3D:
		couleur = (original as StandardMaterial3D).albedo_color
	couleur.a = XRAY_ALPHA
	m.albedo_color = couleur
	_xray_materiaux[original] = m
	return m


func _xray_rendre_clair(bloc: Node) -> void:
	var formes: Array = []
	_xray_formes(bloc, formes)
	var sauvegarde: Array = []
	for forme in formes:
		sauvegarde.append([forme, forme.material])
		forme.material = _xray_materiau_clair(forme.material)
	_xray_fantomes[bloc] = sauvegarde


func _xray_rendre_opaque(bloc: Variant) -> void:
	if not _xray_fantomes.has(bloc):
		return
	for paire in _xray_fantomes[bloc]:
		if is_instance_valid(paire[0]):
			paire[0].material = paire[1]


# Avant l'enregistrement de la scène : on remet tout opaque pour ne rien écrire de transparent dans le fichier.
func _save_external_data() -> void:
	_xray_restaurer()
	_xray_derniere = Vector4(INF, INF, INF, INF)


# Position et taille des blocs sélectionnés : si l'un change, c'est qu'on le déplace ou le redimensionne.
func _xray_selection_bouge() -> bool:
	var bouge := false
	var nouveau := {}
	for noeud in EditorInterface.get_selection().get_selected_nodes():
		if not (noeud is Node3D) or not is_instance_valid(noeud) or not noeud.is_inside_tree():
			continue
		var etat: Array = [noeud.global_transform, noeud.taille_poignees() if noeud.has_method("taille_poignees") else Vector3.ZERO]
		nouveau[noeud.get_instance_id()] = etat
		if _xray_etat.has(noeud.get_instance_id()) and _xray_etat[noeud.get_instance_id()] != etat:
			bouge = true
	_xray_etat = nouveau
	return bouge


func _process(_delta: float) -> void:
	if not _xray or _xray_cercle == null or not is_instance_valid(_xray_cercle):
		return
	# Déplacer ou redimensionner un bloc coupe la vision rayons X (elle gênait ces gestes).
	if _scene_choisie == null and _xray_selection_bouge():
		_xray_regler(false)
		return
	if not _souris_sur_vue():
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant - _xray_temps < 50:
		return
	var vue := EditorInterface.get_editor_viewport_3d(0)
	var camera := vue.get_camera_3d()
	var racine := EditorInterface.get_edited_scene_root()
	if camera == null or racine == null:
		return
	var ecran := _ecran_depuis(get_viewport().get_mouse_position())
	var signature := Vector4(ecran.x, ecran.y, camera.global_position.x + camera.global_position.y + camera.global_position.z, camera.global_basis.z.x + camera.global_basis.z.y * 3.0)
	_xray_cercle.queue_redraw()
	_xray_purger()
	if signature == _xray_derniere:
		return
	_xray_derniere = signature
	_xray_temps = maintenant
	# Plusieurs rayons dans le cercle : la première boite touchée par chacun devient transparente.
	var points: Array[Vector2] = [Vector2.ZERO]
	for i in range(8):
		points.append(Vector2.from_angle(i * TAU / 8.0) * _xray_rayon)
		points.append(Vector2.from_angle((i + 0.5) * TAU / 8.0) * _xray_rayon * 0.5)
	var nouveaux := {}
	_xray_clic = false
	for decalage in points:
		var p: Vector2 = ecran + decalage
		_boite_touchee = null
		_boite_eau = null
		_t_eau = INF
		var t := _meilleur_rayon(racine, camera.project_ray_origin(p), camera.project_ray_normal(p), INF)
		if t == INF or _boite_touchee == null:
			continue
		var bloc := _xray_racine(_boite_touchee)
		var sol := false
		var n: Node = bloc
		while n != null:
			if n.is_in_group("blocking_sol_auto"):
				sol = true
				break
			n = n.get_parent()
		# La vision rayons X ne touche que les pièces déjà posées, jamais celle qu'on s'apprête à poser (le fantôme).
		var apercu := false
		n = bloc
		while n != null:
			if n == _fantome or n.has_meta("fantome"):
				apercu = true
				break
			n = n.get_parent()
		if not sol and not apercu:
			nouveaux[bloc] = true
	_boite_touchee = null
	for bloc in _xray_fantomes.keys():
		if not nouveaux.has(bloc):
			_xray_rendre_opaque(bloc)
			_xray_fantomes.erase(bloc)
	for bloc in nouveaux.keys():
		if not _xray_fantomes.has(bloc):
			_xray_rendre_clair(bloc)


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if _scene_choisie == null:
		return AFTER_GUI_INPUT_PASS
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			_arreter()
			return AFTER_GUI_INPUT_STOP
		if event.keycode == KEY_T and not event.echo:
			_changer_preset()
			return AFTER_GUI_INPUT_STOP
		if event.keycode == KEY_R and not event.echo and _fantome != null and is_instance_valid(_fantome) and _fantome.has_meta("auto_toit"):
			# Toit posé sur un bloc : R le tourne par quarts de tour (90 degrés), Maj + R dans l'autre sens.
			_toit_quart = (_toit_quart + (3 if event.shift_pressed else 1)) % 4
			_caler_toit(_toit_point)
			return AFTER_GUI_INPUT_STOP
		if event.keycode == KEY_R and not event.echo:
			var pas_rot_deg := float(MODES_ROT[_mode_rot][1])
			if pas_rot_deg <= 0.0:
				pas_rot_deg = 15.0   # en rotation libre, R tourne par 15 degrés
			else:
				_lacet = snappedf(_lacet, deg_to_rad(pas_rot_deg))
			_lacet += deg_to_rad(pas_rot_deg) * (-1.0 if event.shift_pressed else 1.0)
			if _fantome != null and is_instance_valid(_fantome):
				_fantome.global_rotation.y = _lacet
				if _fantome.has_method("_aimanter"):
					_fantome.call("_aimanter")
			return AFTER_GUI_INPUT_STOP
	if event is InputEventMouseMotion:
		if _etire != null:
			_etirer(camera, event.position)
		else:
			_mettre_a_jour_fantome(camera, event.position)
		return AFTER_GUI_INPUT_PASS
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _nom_choisi == NOM_RONDE:
				_mettre_a_jour_fantome(camera, event.position)
				if _fantome != null and is_instance_valid(_fantome) and _fantome.visible:
					_ajouter_etape(_fantome.global_position)
				return AFTER_GUI_INPUT_STOP
			if _nom_choisi == NOM_PLACER_JOUEUR:
				# Un seul clic : le joueur est déplacé là, puis le bouton se relâche.
				_mettre_a_jour_fantome(camera, event.position)
				if _fantome != null and is_instance_valid(_fantome) and _fantome.visible:
					_placer_joueur(_fantome.global_position)
				_arreter.call_deferred()
				return AFTER_GUI_INPUT_STOP
			if _nom_choisi.to_lower() == "maison":
				_point_vise(camera, event.position)
				var bloc := _bloc_creusable_vise()
				if bloc != null:
					_basculer_maison(bloc)
					return AFTER_GUI_INPUT_STOP
			_mettre_a_jour_fantome(camera, event.position)
			_poser()
			# Pose successive par défaut : on continue à poser jusqu'à Échap. Maj + clic pose la pièce puis s'arrête.
			if event.shift_pressed:
				_arreter.call_deferred()
		return AFTER_GUI_INPUT_STOP
	return AFTER_GUI_INPUT_PASS
