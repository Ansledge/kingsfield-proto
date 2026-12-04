extends Node

const Touches := preload("res://scripts/touches.gd")

# Dialogue avec un PNJ : un bandeau en bas de l'écran, façon Wind Waker. Le texte s'écrit lettre par lettre ;
# A (ou la touche d'interaction) complète la réplique, puis passe à la suivante.
# Le jeu ne se met PAS en pause : le monde continue, seul le joueur est figé le temps de la conversation.
# Créé par joueur.gd. Le PNJ qui parle doit avoir est_vivant() et fin_dialogue().

const VITESSE_TEXTE := 45.0  # lettres par seconde
const DELAI_AVANT_VALIDATION := 0.2

var joueur: Node

var _couche: CanvasLayer
var _plaque: PanelContainer
var _nom: Label
var _texte: Label
var _suite: Label
var _repliques: Array[String] = []
var _indice := 0
var _affichees := 0.0
var _pnj: Node
var _ouvert := false
var _delai := 0.0
var _temps := 0.0


func _ready() -> void:
	# Si le menu pause s'ouvre, la conversation s'arrête avec le reste du jeu.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_construire()


func est_ouvert() -> bool:
	return _ouvert


func ouvrir(pnj: Node, nom: String, repliques: Array[String]) -> void:
	if _ouvert or repliques.is_empty() or joueur == null:
		return
	_pnj = pnj
	_repliques = repliques
	_indice = 0
	_ouvert = true
	_delai = 0.0
	_temps = 0.0
	_nom.text = nom
	_plaque.visible = nom != ""
	_demarrer_replique()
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

	# Le bandeau.
	var bandeau := PanelContainer.new()
	bandeau.anchor_left = 0.15
	bandeau.anchor_right = 0.85
	bandeau.anchor_top = 1.0
	bandeau.anchor_bottom = 1.0
	bandeau.offset_top = -190.0
	bandeau.offset_bottom = -40.0
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.09, 0.9)
	style.border_color = Color(0.85, 0.72, 0.35)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	bandeau.add_theme_stylebox_override(&"panel", style)
	racine.add_child(bandeau)

	_texte = Label.new()
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.add_theme_font_size_override(&"font_size", 26)
	_texte.add_theme_color_override(&"font_color", Color(0.97, 0.94, 0.85))
	_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(_texte)

	# La plaque du nom, posée sur le coin haut gauche du bandeau.
	_plaque = PanelContainer.new()
	_plaque.anchor_left = 0.15
	_plaque.anchor_right = 0.15
	_plaque.anchor_top = 1.0
	_plaque.anchor_bottom = 1.0
	_plaque.offset_left = 24.0
	_plaque.offset_top = -224.0
	_plaque.offset_bottom = -180.0
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style_nom := StyleBoxFlat.new()
	style_nom.bg_color = Color(0.85, 0.72, 0.35)
	style_nom.set_corner_radius_all(10)
	style_nom.content_margin_left = 18.0
	style_nom.content_margin_right = 18.0
	style_nom.content_margin_top = 4.0
	style_nom.content_margin_bottom = 4.0
	_plaque.add_theme_stylebox_override(&"panel", style_nom)
	racine.add_child(_plaque)
	_nom = Label.new()
	_nom.add_theme_font_size_override(&"font_size", 24)
	_nom.add_theme_color_override(&"font_color", Color(0.12, 0.09, 0.05))
	_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_child(_nom)

	# La flèche qui clignote quand la réplique est entièrement écrite.
	_suite = Label.new()
	_suite.text = "▼"
	_suite.anchor_left = 0.85
	_suite.anchor_right = 0.85
	_suite.anchor_top = 1.0
	_suite.anchor_bottom = 1.0
	_suite.offset_left = -64.0
	_suite.offset_top = -86.0
	_suite.add_theme_font_size_override(&"font_size", 28)
	_suite.add_theme_color_override(&"font_color", Color(0.85, 0.72, 0.35))
	_suite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_suite.visible = false
	racine.add_child(_suite)


func _demarrer_replique() -> void:
	_texte.text = Touches.remplacer(_repliques[_indice])
	_texte.visible_characters = 0
	_affichees = 0.0
	_suite.visible = false


func _process(delta: float) -> void:
	if not _ouvert:
		return
	_temps += delta
	var total := _texte.get_total_character_count()
	if _affichees < total:
		_affichees = minf(_affichees + VITESSE_TEXTE * delta, float(total))
		_texte.visible_characters = int(_affichees)
		_suite.visible = false
	else:
		_texte.visible_characters = -1
		# Clignote doucement.
		_suite.visible = fmod(_temps, 0.9) < 0.6


func _physics_process(delta: float) -> void:
	if not _ouvert:
		return
	_delai += delta
	# Le joueur reste figé tant que le bandeau est ouvert (même après un passage par le menu pause).
	joueur.set(&"lecture_active", true)
	# Le PNJ a disparu ou est mort : la conversation s'arrête.
	if _pnj == null or not is_instance_valid(_pnj) or not bool(_pnj.call(&"est_vivant")):
		_fermer()
		return
	if _delai < DELAI_AVANT_VALIDATION:
		return
	if not (Input.is_action_just_pressed(&"sauter") or Input.is_action_just_pressed(&"interagir")):
		return
	var total := _texte.get_total_character_count()
	if _affichees < total:
		# Un premier appui écrit tout le texte d'un coup.
		_affichees = float(total)
		return
	_indice += 1
	if _indice >= _repliques.size():
		_fermer()
	else:
		_demarrer_replique()


func _fermer() -> void:
	_ouvert = false
	_couche.visible = false
	if joueur != null and is_instance_valid(joueur):
		# L'appui qui ferme le bandeau ne doit pas faire sauter le joueur.
		joueur.set(&"_image_hissage_au_saut", Engine.get_physics_frames())
		joueur.set(&"lecture_active", false)
	if _pnj != null and is_instance_valid(_pnj) and _pnj.has_method(&"fin_dialogue"):
		_pnj.call(&"fin_dialogue")
	_pnj = null
