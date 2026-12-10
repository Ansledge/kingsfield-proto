@tool
extends EditorPlugin

# Palette de pièces (onglet "Pièces" à côté de Scène).
# On choisit une pièce, puis on clique dans la vue 3D : elle est posée là où on clique, sous le noeud "Decor".
# Une pièce fantôme suit la souris et montre où elle sera posée. R la tourne de 90 degrés.
# Échap (ou re-cliquer sur le bouton) arrête la pose.

const MODES_PAS := [["Libre", 0.0], ["0,1 m", 0.1], ["0,5 m", 0.5], ["1 m", 1.0]]
const PIECES := [
	["Dalle", "res://blocking/dalle.tscn"],
	["Mur", "res://blocking/mur.tscn"],
	["Muret", "res://blocking/muret.tscn"],
	["Arche", "res://blocking/arche.tscn"],
	["Toit", "res://blocking/toit.tscn"],
	["Escalier", "res://blocking/escalier.tscn"],
	["Conduit", "res://blocking/conduit.tscn"],
	["Cheminée", "res://blocking/cheminee.tscn"],
	["Corniche", "res://blocking/corniche.tscn"],
	["Balcon", "res://blocking/balcon.tscn"],
	["Maison", "res://blocking/maison.tscn"],
	["Caisse", "res://blocking/caisse.tscn"],
	["Colonne", "res://blocking/colonne.tscn"],
	["Rampe", "res://blocking/rampe.tscn"],
]

var _panneau: VBoxContainer
var _aide: Label
var _statut: Label
var _groupe := ButtonGroup.new()
var _scene_choisie: PackedScene = null
var _nom_choisi := ""
var _fantome: Node3D = null
var _lacet := 0.0
var _dernier_point := Vector3.ZERO
var _boite_touchee: Node = null
var _preset_valeur := -1   # preset choisi avec T (-1 = celui par défaut de la pièce)
var _preset_nom := ""
var _modele := {}   # réglages copiés par la pipette (Ctrl + clic sur une pièce)
var _boutons_pieces: Array[Button] = []
# Étirement : clic gauche maintenu après la pose (la pièce grandit vers la souris).
var _etire: Node3D = null
var _etire_regle := {}
var _etire_centre := Vector3.ZERO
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
var _red_dernier := Vector2(-1.0, -1.0)
var _mode_pas := 2   # 0 libre, 1 = 0,1 m, 2 = 0,5 m, 3 = 1 m
var _groupe_pas := ButtonGroup.new()
var _boutons_pas: Array[Button] = []


func _enter_tree() -> void:
	_groupe.allow_unpress = true
	_panneau = VBoxContainer.new()
	_panneau.name = "Pièces"
	_aide = Label.new()
	_aide.text = "Choisis une pièce, puis clique dans la vue 3D. R tourne la pièce, T change son preset. Ctrl + clic sur une pièce posée : la reprendre comme modèle. Clic maintenu : la pièce s'étire vers la souris. Maj + clic en pose plusieurs. Échap arrête."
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
	var nettoyer := Button.new()
	nettoyer.text = "Arrondir les positions"
	nettoyer.tooltip_text = "Recale sur le pas d'aimantation (0,1 m au minimum) les pièces sélectionnées, ou toutes les pièces si rien n'est sélectionné."
	nettoyer.pressed.connect(_arrondir_pieces)
	_panneau.add_child(nettoyer)
	var enregistre: Variant = EditorInterface.get_editor_settings().get_project_metadata("blocking_outils", "mode_pas", 2)
	_mode_pas = clampi(int(enregistre), 0, MODES_PAS.size() - 1)
	_choisir_pas(_mode_pas)
	var grille := GridContainer.new()
	grille.columns = 2
	_panneau.add_child(grille)
	for p in PIECES:
		var bouton := Button.new()
		bouton.text = p[0]
		bouton.toggle_mode = true
		bouton.button_group = _groupe
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton.toggled.connect(_bouton_change.bind(p[0], p[1]))
		grille.add_child(bouton)
		_boutons_pieces.append(bouton)
	add_control_to_dock(DOCK_SLOT_LEFT_UL, _panneau)


func _exit_tree() -> void:
	if Engine.has_meta("blocking_pas"):
		Engine.remove_meta("blocking_pas")
	_supprimer_fantome()
	if _panneau != null:
		remove_control_from_docks(_panneau)
		_panneau.queue_free()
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
	if _scene_choisie != null:
		var detail: String = (" (" + _preset_nom + ")") if _preset_nom != "" else ""
		_statut.text = "POSE EN COURS : " + _nom_choisi + detail + ". Clique dans la vue 3D pour la poser. R tourne, T change le preset."
	else:
		_statut.text = "Aucune pièce choisie : la vue 3D est normale."


func _bouton_change(actif: bool, nom: String, chemin: String) -> void:
	if actif:
		_supprimer_fantome()
		_preset_valeur = -1
		_preset_nom = ""
		_modele.clear()
		_scene_choisie = load(chemin)
		_nom_choisi = nom
		# Il faut qu'un noeud soit sélectionné pour que la vue 3D nous envoie les clics.
		var decor := _trouver_decor()
		if decor != null:
			EditorInterface.get_selection().clear()
			EditorInterface.get_selection().add_node(decor)
	elif _nom_choisi == nom:
		_supprimer_fantome()
		_scene_choisie = null
		_nom_choisi = ""
	_montrer_statut()


func _arreter() -> void:
	_finir_etirement(false)
	_supprimer_fantome()
	var pressed := _groupe.get_pressed_button()
	if pressed != null:
		pressed.button_pressed = false
	_scene_choisie = null
	_nom_choisi = ""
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


func _meilleur_rayon(noeud: Node, origine: Vector3, direction: Vector3, meilleur: float) -> float:
	if noeud == _fantome:
		return meilleur
	if noeud is CSGBox3D:
		var boite := noeud as CSGBox3D
		if boite.use_collision and boite.operation == CSGShape3D.OPERATION_UNION and boite.is_visible_in_tree() \
				and absf(boite.global_transform.basis.y.y) > 0.999:
			var zone: AABB = boite.global_transform * AABB(-boite.size * 0.5, boite.size)
			var t := _rayon_boite(origine, direction, zone)
			if t >= 0.0 and t < meilleur:
				meilleur = t
				_boite_touchee = boite
	elif noeud is CSGPolygon3D or noeud is CSGCylinder3D:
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
		if p["name"] in ["gabarit", "passage", "pente"] and (int(p["usage"]) & PROPERTY_USAGE_EDITOR) != 0:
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


func _changer_preset() -> void:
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
	for piece in pieces:
		piece.call("_aimanter")
	Engine.set_meta("blocking_pas", pas_avant)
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
		"dalle", "mur", "muret":
			if nom == "dalle" or int(piece.get("type_piece")) == 0:
				return {"mode": "rect", "x": ["longueur", 0.0], "z": ["largeur", 0.0]}
			return {"mode": "ligne", "x": ["longueur", 0.0]}
		"arche", "corniche":
			return {"mode": "ligne", "x": ["longueur", 0.0]}
		"conduit":
			return {"mode": "ligne", "z": ["longueur", 0.0]}
		"toit":
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["longueur", 0.0]}
		"maison", "balcon":
			return {"mode": "rect", "x": ["longueur", 0.0], "z": ["profondeur", 0.0]}
		"escalier":
			# La longueur d'un escalier dépend du nombre de marches : on l'étire en changeant sa hauteur.
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["@marches", 0.0]}
		"caisse":
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["profondeur", 0.0]}
		"rampe":
			# La longueur d'une rampe dépend de sa hauteur et de son angle : on l'étire en changeant sa hauteur.
			return {"mode": "rect", "x": ["largeur", 0.0], "z": ["@rampe", 0.0]}
		"cheminee":
			var marge := 2.0 * float(piece.get("epaisseur_murs"))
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
	var delta := origine + direction * t - _etire_centre
	delta.y = 0.0
	var pas := float(Engine.get_meta("blocking_pas", 0.5))
	var lacet := _etire_lacet
	var ligne := String(_etire_regle["mode"]) == "ligne"
	var long_z := ligne and _etire_regle.has("z")
	var utilise_x: bool = _etire_regle.has("x")
	var utilise_z: bool = _etire_regle.has("z")
	if ligne and delta.length() > 0.3:
		# Une ligne (mur, conduit...) se tourne vers la direction du glissement.
		var meilleur := -1.0
		for k in range(4):
			var b := Basis(Vector3.UP, _etire_lacet + k * PI * 0.5)
			var axe := b.z if long_z else b.x
			var score := absf(axe.dot(delta.normalized()))
			if score > meilleur + 0.0001:
				meilleur = score
				lacet = _etire_lacet + k * PI * 0.5
	var base := Basis(Vector3.UP, lacet)
	var cx := 0.0
	var cz := 0.0
	var etendue := _etire_e0
	if utilise_x:
		var rx := _etendre_axe(base.x.dot(delta), _etire_e0.x, pas)
		cx = rx[0]
		etendue.x = rx[1]
	if utilise_z:
		var pas_z := pas
		if _etire_regle["z"][0] == "@marches":
			pas_z = float(_etire.get("profondeur_marche"))   # l'escalier grandit marche par marche
		var rz := _etendre_axe(base.z.dot(delta), _etire_e0.y, pas_z)
		cz = rz[0]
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
	_etire.global_position = _etire_centre + base * Vector3(cx, 0.0, cz)


# Relâchement du clic : la pièce reprend l'aimantation normale. La pose s'arrête, sauf si Maj était maintenu.
func _finir_etirement(arreter_apres := true) -> void:
	if _etire == null:
		return
	var piece := _etire
	_etire = null
	if is_instance_valid(piece):
		if "aimanter" in piece:
			piece.aimanter = true
		if piece.has_method("_aimanter"):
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
		if piece.has_method("_aimanter"):
			piece.call("_aimanter")
		EditorInterface.mark_scene_as_unsaved()
	elif relache:
		EditorInterface.get_selection().add_node(piece)   # simple Maj + clic : ajout à la sélection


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
	var t := _meilleur_rayon(racine, origine, direction, INF)
	if t == INF:
		# Rien touché : on vise le plan du sol (y = 0).
		if direction.y >= -0.0001:
			return null
		t = -origine.y / direction.y
	return origine + direction * t


func _mettre_a_jour_fantome(camera: Camera3D, position_ecran: Vector2) -> void:
	var decor := _trouver_decor()
	if decor == null:
		return
	if _fantome != null and not is_instance_valid(_fantome):
		_fantome = null
	var point: Variant = _point_vise(camera, position_ecran)
	if point == null:
		if _fantome != null:
			_fantome.visible = false
		return
	if _fantome == null:
		_fantome = _scene_choisie.instantiate() as Node3D
		if "aimanter" in _fantome:
			_fantome.aimanter = false   # on cale le fantôme nous-mêmes, plus bas
		_appliquer_preset(_fantome)
		decor.add_child(_fantome)   # pas de propriétaire : jamais enregistré dans la scène
		_fantome.global_rotation.y = _lacet
		_dernier_point = Vector3(INF, INF, INF)
	_fantome.visible = true
	if (point as Vector3).is_equal_approx(_dernier_point):
		return
	_dernier_point = point
	_fantome.global_position = point
	if _fantome.has_method("_aimanter"):
		_fantome.call("_aimanter")


func _poser() -> Node3D:
	var racine := EditorInterface.get_edited_scene_root()
	var decor := _trouver_decor()
	if racine == null or decor == null or _fantome == null or not is_instance_valid(_fantome) or not _fantome.visible:
		return null
	var piece := _scene_choisie.instantiate() as Node3D
	_appliquer_preset(piece)
	var annuler := get_undo_redo()
	annuler.create_action("Poser " + _nom_choisi)
	annuler.add_do_method(decor, "add_child", piece, true)
	annuler.add_do_method(piece, "set_owner", racine)
	annuler.add_do_reference(piece)
	annuler.add_undo_method(decor, "remove_child", piece)
	annuler.commit_action()
	# Le preset est réappliqué maintenant que la pièce est prête, pour que le menu remplisse bien les chiffres.
	if _modele.is_empty() and _preset_valeur >= 0:
		var propriete_preset := _propriete_preset(piece)
		if propriete_preset != "":
			piece.set(propriete_preset, _preset_valeur)
	# Même position que le fantôme (déjà calée sur la grille).
	piece.global_rotation.y = _fantome.global_rotation.y
	piece.global_position = _fantome.global_position
	# La pièce posée devient la sélection (visible dans la liste Scène et dans l'Inspecteur).
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(piece)
	EditorInterface.mark_scene_as_unsaved()
	return piece


# Vrai si le point de l'écran est sur les flèches de déplacement (ou les carrés de plan) de la pièce.
func _sur_fleches(camera: Camera3D, noeud: Node3D, ecran: Vector2, echelle: float) -> bool:
	var origine := noeud.global_position
	if camera.is_position_behind(origine):
		return false
	var p0: Vector2 = camera.unproject_position(origine)
	if p0.distance_to(ecran) < 60.0 * echelle:
		return true
	var longueur := 170.0 * echelle
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK,
			noeud.global_basis.x.normalized(), noeud.global_basis.y.normalized(), noeud.global_basis.z.normalized()]
	for axe in axes:
		var p1: Vector2 = camera.unproject_position(origine + axe)
		var direction := p1 - p0
		if direction.length() < 0.001:
			continue
		var bout := p0 + direction.normalized() * longueur
		var proche := Geometry2D.get_closest_point_to_segment(ecran, p0, bout)
		if proche.distance_to(ecran) < 22.0 * echelle:
			return true
	return false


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
	if _scene_choisie != null:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.alt_pressed:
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
	for noeud in selection.get_selected_nodes():
		if noeud is Node3D and _sur_fleches(camera, noeud as Node3D, ecran, echelle.x):
			return
	var racine := EditorInterface.get_edited_scene_root()
	if racine == null:
		return
	_boite_touchee = null
	var t := _meilleur_rayon(racine, camera.project_ray_origin(ecran), camera.project_ray_normal(ecran), INF)
	if t == INF or _boite_touchee == null:
		return
	var piece: Node = _boite_touchee
	while piece != null and piece.owner != racine:
		piece = piece.get_parent()
	if piece == null or piece == racine:
		return
	if event.ctrl_pressed:
		_pipette(piece)
		get_viewport().set_input_as_handled()
		return
	if event.shift_pressed:
		if not _debut_redim(piece as Node3D, camera, ecran):
			selection.add_node(piece)   # pièce sans taille réglable : simple ajout à la sélection
		get_viewport().set_input_as_handled()
		return
	selection.clear()
	selection.add_node(piece)
	get_viewport().set_input_as_handled()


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
		if event.keycode == KEY_R and not event.echo:
			_lacet += PI * 0.5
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
			_mettre_a_jour_fantome(camera, event.position)
			var posee := _poser()
			if posee != null and _commencer_etirement(posee):
				_etire_maj = event.shift_pressed   # la pose s'arrête au relâchement
			elif not event.shift_pressed:
				_arreter.call_deferred()
		return AFTER_GUI_INPUT_STOP
	return AFTER_GUI_INPUT_PASS
