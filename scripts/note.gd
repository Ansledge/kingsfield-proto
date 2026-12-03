@tool
extends StaticBody3D

const Touches := preload("res://scripts/touches.gd")

# Une note posée sur le sol ou sur une table. On la vise, on appuie sur la touche d'interaction :
# le jeu se met en pause et son texte s'affiche au milieu de l'écran. On la referme avec la touche
# d'interaction (ou la touche de saut).

## Le texte de la note. On écrit comme on veut, avec des retours à la ligne.
@export_multiline var texte := "Une note.":
	set(valeur):
		texte = valeur
		if _etiquette != null:
			_etiquette.text = Touches.remplacer(texte)
## Titre de la note (vide = pas de titre).
@export var titre := "":
	set(valeur):
		titre = valeur
		if _titre_label != null:
			_titre_label.text = titre
			_titre_label.visible = titre != ""
@export_group("Ramassage")
## Temps (secondes) que met la feuille pour venir au centre de l'écran.
@export_range(0.1, 3.0, 0.05) var duree_voyage_feuille := 0.25
## Temps (secondes) où la feuille reste au centre avant que le texte s'ouvre.
@export_range(0.0, 3.0, 0.05) var pause_feuille := 0.1
@export_group("Collision")
## Décoché : le joueur peut traverser la note (la zone ne bloque plus le passage), mais on peut toujours la viser et la lire.
@export var bloque_le_passage := true:
	set(valeur):
		bloque_le_passage = valeur
		_appliquer_blocage()
## Taille de la zone de collision (mètres), indépendante de la petite feuille visible. Sert à viser la note, et à bloquer le passage si on l'agrandit (par exemple pour barrer une porte jusqu'à ce qu'on l'ait lue).
@export var taille_collision := Vector3(0.45, 0.25, 0.55):
	set(valeur):
		taille_collision = valeur
		_mettre_a_jour_collision()
## Position de la zone de collision par rapport à la note (par exemple 1,5 en hauteur pour une zone qui monte du sol).
@export var decalage_collision := Vector3(0.0, 0.1, 0.0):
	set(valeur):
		decalage_collision = valeur
		_mettre_a_jour_collision()
@export_group("")

var _forme: CollisionShape3D
var _zone_editeur: MeshInstance3D
## Vrai quand la note est portée par un corps (voir depouille.gd) : pas de feuille au sol, pas de collision.
var decor := false
## Vrai pour une note créée par un équipement (voir equipement.gd) : elle se supprime seule après lecture.
var autonome := false
var _couche: CanvasLayer
var _etiquette: Label
var _titre_label: Label
var _joueur: Node3D
var _ouverte := false
var _delai := 0.0
var _manette_vue := false


func _ready() -> void:
	if decor:
		process_mode = Node.PROCESS_MODE_ALWAYS
		return
	_appliquer_blocage()
	_forme = CollisionShape3D.new()
	_forme.shape = BoxShape3D.new()
	add_child(_forme)
	if Engine.is_editor_hint():
		# Dans l'éditeur seulement : une boîte orange transparente montre la zone de collision.
		_zone_editeur = MeshInstance3D.new()
		_zone_editeur.mesh = BoxMesh.new()
		var materiau_zone := StandardMaterial3D.new()
		materiau_zone.albedo_color = Color(1.0, 0.5, 0.1, 0.3)
		materiau_zone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materiau_zone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_zone_editeur.material_override = materiau_zone
		add_child(_zone_editeur)
	_mettre_a_jour_collision()
	var feuille := CSGBox3D.new()
	feuille.size = Vector3(0.3, 0.015, 0.4)
	feuille.position = Vector3(0.0, 0.01, 0.0)
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(0.9, 0.84, 0.66)
	feuille.material = materiau
	add_child(feuille)
	if not Engine.is_editor_hint():
		add_to_group(&"interactif")
		# La note doit continuer à réagir quand le jeu est en pause (pour pouvoir se refermer).
		process_mode = Node.PROCESS_MODE_ALWAYS


# Couche 1 = bloque le joueur. Couche 20 = ne bloque personne, mais le viseur du joueur la voit.
func _appliquer_blocage() -> void:
	collision_layer = 1 if bloque_le_passage else (1 << 19)


func _mettre_a_jour_collision() -> void:
	if _forme == null:
		return
	(_forme.shape as BoxShape3D).size = taille_collision
	_forme.position = decalage_collision
	if _zone_editeur != null:
		(_zone_editeur.mesh as BoxMesh).size = taille_collision
		_zone_editeur.position = decalage_collision


func texte_interaction() -> String:
	return "Fermer la note" if _ouverte else "Lire la note"


func interagir(joueur: Node) -> void:
	if _ouverte:
		_fermer()
		return
	_joueur = joueur as Node3D
	# On prend la note : elle vient vers l'écran, puis son texte s'affiche tout seul.
	if joueur.has_method(&"ouvrir_focus"):
		joueur.call(&"ouvrir_focus", self)
	else:
		_ouvrir()


# --- Focus : la feuille voyage jusqu'au centre de l'écran, puis le texte s'ouvre sans autre appui. ---
func nom_focus() -> String:
	return ""


func focus_cacher(cache: bool) -> void:
	# Une fois ramassée, la feuille ne revient pas au sol (elle disparaît à la fermeture).
	if cache:
		visible = false


func taille_focus() -> float:
	return 0.5


func focus_auto() -> bool:
	return true


func duree_focus() -> float:
	return duree_voyage_feuille


func pause_focus() -> float:
	return pause_feuille


func creer_visuel_focus() -> Node3D:
	var feuille := CSGBox3D.new()
	feuille.size = Vector3(0.3, 0.015, 0.4)
	var materiau := StandardMaterial3D.new()
	materiau.albedo_color = Color(0.9, 0.84, 0.66)
	feuille.material = materiau
	return feuille


func confirmer_focus(joueur: Node) -> void:
	_joueur = joueur as Node3D
	_ouvrir()


# Lecture directe, sans le voyage de la feuille (le joueur a déjà vu venir l'équipement).
func lire_directement(joueur: Node) -> void:
	_joueur = joueur as Node3D
	_ouvrir()


func _ouvrir() -> void:
	if _couche == null:
		_construire_affichage()
	_couche.visible = true
	_ouverte = true
	_delai = 0.0
	get_tree().paused = true
	if _joueur != null:
		_joueur.set(&"lecture_active", true)
	# On cache l'invite « Lire la note » pendant la lecture.
	var hud = _joueur.get(&"_hud") if _joueur != null else null
	if hud != null and hud.has_method(&"afficher_invite"):
		hud.call(&"afficher_invite", "")


func _fermer() -> void:
	_ouverte = false
	if _couche != null:
		_couche.visible = false
	get_tree().paused = false
	if _joueur != null and is_instance_valid(_joueur):
		_joueur.set(&"lecture_active", false)
		# Première lecture : la note quitte le monde et entre dans le journal du joueur.
		if _joueur.has_method(&"ajouter_note"):
			_joueur.call(&"ajouter_note", titre, texte)
			if _joueur.has_method(&"notifier"):
				_joueur.call(&"notifier", "Obtenu : %s" % (titre if titre != "" else "Note"))
			# Une note portée par un corps : le corps n'a plus rien à donner.
			if autonome:
				queue_free()
			elif decor and get_parent() != null:
				get_parent().queue_free()
			else:
				queue_free()


func _process(delta: float) -> void:
	if not _ouverte or Engine.is_editor_hint():
		return
	_delai += delta
	# Les touches indiquées dans le texte suivent le périphérique utilisé (clavier ou manette).
	if Touches.manette != _manette_vue:
		_manette_vue = Touches.manette
		_etiquette.text = Touches.remplacer(texte)
	# Un petit délai pour ne pas refermer avec l'appui qui vient de l'ouvrir.
	if _delai > 0.2 and (Input.is_action_just_pressed(&"interagir") or Input.is_action_just_pressed(&"sauter")):
		_fermer()


func _construire_affichage() -> void:
	_couche = CanvasLayer.new()
	_couche.layer = 20
	add_child(_couche)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_couche.add_child(centre)
	var cadre := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.9, 0.84, 0.66, 0.97)
	style.border_color = Color(0.35, 0.25, 0.12)
	style.set_border_width_all(3)
	style.set_content_margin_all(24)
	cadre.add_theme_stylebox_override(&"panel", style)
	centre.add_child(cadre)
	var colonne := VBoxContainer.new()
	cadre.add_child(colonne)
	_titre_label = Label.new()
	_titre_label.text = titre
	_titre_label.visible = titre != ""
	_titre_label.add_theme_color_override(&"font_color", Color(0.25, 0.15, 0.05))
	_titre_label.add_theme_font_size_override(&"font_size", 22)
	colonne.add_child(_titre_label)
	_etiquette = Label.new()
	_manette_vue = Touches.manette
	_etiquette.text = Touches.remplacer(texte)
	_etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_etiquette.custom_minimum_size = Vector2(480.0, 0.0)
	_etiquette.add_theme_color_override(&"font_color", Color(0.15, 0.1, 0.05))
	_etiquette.add_theme_font_size_override(&"font_size", 20)
	colonne.add_child(_etiquette)
