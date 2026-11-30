extends CanvasLayer

const Touches := preload("res://scripts/touches.gd")

# Le journal du joueur : les notes ramassées, à relire quand on veut. Il s'ouvre avec la touche
# « journal » (J au clavier, Select sur la manette). Le jeu est en pause pendant qu'il est ouvert.
# Pour l'instant il n'a qu'une page, « Notes » ; d'autres pages (objectifs, pouvoirs...) pourront
# s'ajouter plus tard.

var _joueur: Node
var _notes: Array = []  # chaque note : {"titre": String, "texte": String}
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
    var delta_choix := 0
    if Input.is_action_just_pressed(&"ui_down") or Input.is_action_just_pressed(&"reculer"):
        delta_choix += 1
    if Input.is_action_just_pressed(&"ui_up") or Input.is_action_just_pressed(&"avancer"):
        delta_choix -= 1
    if delta_choix != 0 and not _notes.is_empty():
        _choix = clampi(_choix + delta_choix, 0, _notes.size() - 1)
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
    _choix = clampi(_choix, 0, maxi(_notes.size() - 1, 0))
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
    for i in _notes.size():
        var ligne := Label.new()
        ligne.text = ("> " if i == _choix else "   ") + str(_notes[i]["titre"])
        ligne.add_theme_font_size_override(&"font_size", 24)
        ligne.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75) if i == _choix else Color(0.6, 0.6, 0.62))
        _liste.add_child(ligne)
    _vide.visible = _notes.is_empty()
    if _notes.is_empty():
        _titre.text = ""
        _texte.text = ""
    else:
        _titre.text = str(_notes[_choix]["titre"])
        _texte.text = Touches.remplacer(str(_notes[_choix]["texte"]))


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
    var entete := Label.new()
    entete.text = "NOTES"
    entete.add_theme_font_size_override(&"font_size", 40)
    entete.add_theme_color_override(&"font_color", Color(1, 0.95, 0.75))
    colonne.add_child(entete)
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
