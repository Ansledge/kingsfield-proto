extends CanvasLayer

const Touches := preload("res://scripts/touches.gd")

# Le journal du joueur : les notes ramassées, à relire quand on veut. Il s'ouvre avec la touche
# « journal » (J au clavier, Select sur la manette). Le jeu est en pause pendant qu'il est ouvert.
# Deux pages : « Notes » et « Infos et rumeurs » (ce que les PNJ ont appris au joueur). On change de page
# avec gauche / droite ; d'autres pages (objectifs, pouvoirs...) pourront s'ajouter plus tard.

var _joueur: Node
var _notes: Array = []  # chaque note : {"titre": String, "texte": String}
var _infos: Array = []  # même format : les informations et rumeurs obtenues en conversation
var _page := 0  # 0 = Notes, 1 = Infos et rumeurs
var _choix_pages := [0, 0]
var _onglets: Array[Label] = []
var _ouvert := false
var _choix := 0
var _manette_vue := false
var _fond: ColorRect
var _liste: VBoxContainer
var _titre: Label
var _texte: Label
var _vide: Label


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
    return _infos if _page == 1 else _notes


func est_ouvert() -> bool:
    return _ouvert


func _process(_delta: float) -> void:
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
    # Gauche / droite : changer de page.
    var delta_page := 0
    if Input.is_action_just_pressed(&"ui_right") or Input.is_action_just_pressed(&"droite"):
        delta_page += 1
    if Input.is_action_just_pressed(&"ui_left") or Input.is_action_just_pressed(&"gauche"):
        delta_page -= 1
    if delta_page != 0:
        var nouvelle := clampi(_page + delta_page, 0, 1)
        if nouvelle != _page:
            _choix_pages[_page] = _choix
            _page = nouvelle
            _choix = int(_choix_pages[_page])
            _rafraichir()
        return
    var delta_choix := 0
    if Input.is_action_just_pressed(&"ui_down") or Input.is_action_just_pressed(&"reculer"):
        delta_choix += 1
    if Input.is_action_just_pressed(&"ui_up") or Input.is_action_just_pressed(&"avancer"):
        delta_choix -= 1
    if delta_choix != 0 and not _entrees().is_empty():
        _choix = clampi(_choix + delta_choix, 0, _entrees().size() - 1)
        _rafraichir()


# Pas de journal pendant une lecture de note, un focus sur un objet ou la roue de sélection.
func _peut_ouvrir() -> bool:
    if bool(_joueur.get(&"lecture_active")):
        return false
    if bool(_joueur.get(&"_focus_actif")) or bool(_joueur.get(&"_roue_ouverte")):
        return false
    return true


func _ouvrir() -> void:
    _ouvert = true
    _choix = clampi(_choix, 0, maxi(_entrees().size() - 1, 0))
    _rafraichir()
    _fond.visible = true
    get_tree().paused = true
    _joueur.set(&"lecture_active", true)


func _fermer() -> void:
    _ouvert = false
    _fond.visible = false
    get_tree().paused = false
    _joueur.set(&"lecture_active", false)


func _rafraichir() -> void:
    _manette_vue = Touches.manette
    for enfant in _liste.get_children():
        enfant.queue_free()
    var entrees := _entrees()
    for i in _onglets.size():
        _onglets[i].add_theme_color_override(&"font_color", Color(1, 0.95, 0.75) if i == _page else Color(0.45, 0.45, 0.48))
    _vide.text = "Aucune information pour l'instant." if _page == 1 else "Aucune note pour l'instant."
    for i in entrees.size():
        var ligne := Label.new()
        ligne.text = ("> " if i == _choix else "   ") + str(entrees[i]["titre"])
        ligne.add_theme_font_size_override(&"font_size", 24)
        ligne.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75) if i == _choix else Color(0.6, 0.6, 0.62))
        _liste.add_child(ligne)
    _vide.visible = entrees.is_empty()
    if entrees.is_empty():
        _titre.text = ""
        _texte.text = ""
    else:
        _titre.text = str(entrees[_choix]["titre"])
        _texte.text = Touches.remplacer(str(entrees[_choix]["texte"]))


func _construire() -> void:
    _fond = ColorRect.new()
    _fond.color = Color(0.04, 0.05, 0.06, 0.94)
    _fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_fond)
    var marge := MarginContainer.new()
    marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for cote in ["left", "right", "top", "bottom"]:
        marge.add_theme_constant_override("margin_" + cote, 70)
    _fond.add_child(marge)
    var colonne := VBoxContainer.new()
    colonne.add_theme_constant_override(&"separation", 30)
    marge.add_child(colonne)
    var entete := HBoxContainer.new()
    entete.add_theme_constant_override(&"separation", 50)
    colonne.add_child(entete)
    for nom_page in ["NOTES", "INFOS ET RUMEURS"]:
        var onglet := Label.new()
        onglet.text = nom_page
        onglet.add_theme_font_size_override(&"font_size", 40)
        entete.add_child(onglet)
        _onglets.append(onglet)
    var corps := HBoxContainer.new()
    corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
    corps.add_theme_constant_override(&"separation", 60)
    colonne.add_child(corps)
    var gauche := VBoxContainer.new()
    gauche.custom_minimum_size = Vector2(520.0, 0.0)
    corps.add_child(gauche)
    _liste = VBoxContainer.new()
    gauche.add_child(_liste)
    _vide = Label.new()
    _vide.text = "Aucune note pour l'instant."
    _vide.add_theme_font_size_override(&"font_size", 22)
    _vide.add_theme_color_override(&"font_color", Color(0.6, 0.6, 0.62))
    gauche.add_child(_vide)
    var droite := VBoxContainer.new()
    droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    droite.add_theme_constant_override(&"separation", 20)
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
