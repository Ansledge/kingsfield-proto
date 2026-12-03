extends CanvasLayer

# Menu pause : Échap au clavier, Start à la manette. Reprendre, Recommencer, Plein écran, Quitter.
# Ce script règle aussi l'affichage : l'image et l'interface s'adaptent à la taille de la fenêtre ou de l'écran,
# et la version exportée démarre en plein écran.

const TAILLE_BASE := Vector2i(1152, 648)
static var _plein_ecran_applique := false

## Le joueur (réglé par le joueur à la création du menu). Il est figé pendant que le menu est ouvert.
var joueur: Node
var _ouvert := false
var _fond: Control
var _boutons: Array[Button] = []
var _bouton_plein_ecran: Button
var _sens_stick := 0
var _reprise := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fenetre := get_window()
	fenetre.content_scale_size = TAILLE_BASE
	fenetre.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	fenetre.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if not OS.has_feature("editor") and not _plein_ecran_applique:
		_plein_ecran_applique = true
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_construire()


func _construire() -> void:
	_fond = Control.new()
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.visible = false
	add_child(_fond)
	var voile := ColorRect.new()
	voile.color = Color(0.0, 0.0, 0.0, 0.65)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.add_child(centre)
	var cadre := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.1, 0.95)
	style.border_color = Color(0.5, 0.45, 0.35)
	style.set_border_width_all(2)
	style.set_content_margin_all(28)
	cadre.add_theme_stylebox_override(&"panel", style)
	centre.add_child(cadre)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override(&"separation", 12)
	cadre.add_child(colonne)
	var titre := Label.new()
	titre.text = "Pause"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override(&"font_size", 34)
	colonne.add_child(titre)
	_ajouter_bouton(colonne, "Reprendre", _fermer)
	_ajouter_bouton(colonne, "Recommencer", _recommencer)
	_bouton_plein_ecran = _ajouter_bouton(colonne, "", _basculer_plein_ecran)
	_ajouter_bouton(colonne, "Quitter", _quitter)
	_mettre_a_jour_texte_plein_ecran()


func _ajouter_bouton(parent: Control, texte: String, action: Callable) -> Button:
	var bouton := Button.new()
	bouton.text = texte
	bouton.custom_minimum_size = Vector2(280.0, 48.0)
	bouton.add_theme_font_size_override(&"font_size", 22)
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	_boutons.append(bouton)
	return bouton


func _input(event: InputEvent) -> void:
	# On garde la fenêtre avant tout : « Recommencer » et « Quitter » retirent ce menu de la scène en plein milieu.
	var vue := get_viewport()
	if vue == null:
		return
	# Menu ouvert : la manette se pilote ici directement (croix ou stick gauche pour choisir, A pour valider).
	if _ouvert and _piloter_a_la_manette(event):
		vue.set_input_as_handled()
		return
	var demande := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		demande = true
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		demande = true
	elif _ouvert and event.is_action_pressed(&"ui_cancel"):
		demande = true
	if not demande:
		return
	vue.set_input_as_handled()
	if _ouvert:
		_fermer()
	elif not get_tree().paused:
		_ouvrir()


func _piloter_a_la_manette(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP:
				_deplacer_choix(-1)
				return true
			JOY_BUTTON_DPAD_DOWN:
				_deplacer_choix(1)
				return true
			JOY_BUTTON_A:
				_valider_choix()
				return true
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		var sens := 0
		if event.axis_value < -0.6:
			sens = -1
		elif event.axis_value > 0.6:
			sens = 1
		# Un seul déplacement par poussée du stick.
		if sens != _sens_stick:
			_sens_stick = sens
			if sens != 0:
				_deplacer_choix(sens)
		return true
	return false


func _indice_choix() -> int:
	var actuel := get_viewport().gui_get_focus_owner()
	for i in _boutons.size():
		if _boutons[i] == actuel:
			return i
	return 0


func _deplacer_choix(sens: int) -> void:
	_boutons[wrapi(_indice_choix() + sens, 0, _boutons.size())].grab_focus()


func _valider_choix() -> void:
	_boutons[_indice_choix()].pressed.emit()


func _ouvrir() -> void:
	_ouvert = true
	_fond.visible = true
	get_tree().paused = true
	if joueur != null:
		joueur.set(&"lecture_active", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mettre_a_jour_texte_plein_ecran()
	_sens_stick = 0
	_boutons[0].grab_focus()


func _fermer() -> void:
	_ouvert = false
	_fond.visible = false
	get_tree().paused = false
	# Le joueur reste figé jusqu'à ce que le bouton qui a validé soit relâché : sinon l'appui sur A le fait sauter.
	_reprise = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if not _reprise:
		return
	if Input.is_action_pressed(&"sauter") or Input.is_action_pressed(&"interagir") or Input.is_action_pressed(&"esquiver"):
		return
	_reprise = false
	if joueur != null and is_instance_valid(joueur):
		joueur.set(&"lecture_active", false)


func _recommencer() -> void:
	_ouvert = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _basculer_plein_ecran() -> void:
	var plein := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if plein else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_mettre_a_jour_texte_plein_ecran()


func _mettre_a_jour_texte_plein_ecran() -> void:
	var plein := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_bouton_plein_ecran.text = "Mode fenêtré" if plein else "Plein écran"


func _quitter() -> void:
	get_tree().quit()
