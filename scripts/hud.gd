extends CanvasLayer

# Interface du joueur (HUD). Pour l'instant : la barre de vie et le flash rouge.
# Les réglages de taille et de couleur sont les constantes juste en dessous.

const POSITION := Vector2(24.0, 20.0)
const LARGEUR := 320.0
const HAUTEUR := 16.0
const EPAISSEUR_CADRE := 2.0

const COULEUR_CADRE := Color(0.75, 0.7, 0.6)
const COULEUR_FOND := Color(0.08, 0.06, 0.06, 0.9)
const COULEUR_VIE := Color(0.7, 0.1, 0.1)
const COULEUR_PERTE := Color(0.9, 0.75, 0.3)

# La traînée claire attend un peu, puis rattrape la vie restante.
const DELAI_PERTE := 0.4
const DUREE_PERTE := 0.4

# Barre d'endurance, juste sous la barre de vie.
const POSITION_ENDURANCE := Vector2(24.0, 46.0)
const LARGEUR_ENDURANCE := 320.0
const HAUTEUR_ENDURANCE := 16.0
const COULEUR_ENDURANCE := Color(0.25, 0.65, 0.3)

const COULEUR_CHARGE := Color(1.0, 0.45, 0.1)

# L'endurance s'affiche en cases : une case = 10 points d'endurance.
const ENDURANCE_PAR_CHARGE := 10.0
const ECART_CHARGES := 3.0

# Barre de magie, sous la barre d'endurance.
const LARGEUR_MAGIE := 320.0
const HAUTEUR_MAGIE := 16.0
const COULEUR_MAGIE := Color(0.5, 0.4, 1.0)

# Les barres s'allongent avec le maximum : une barre de 100 garde les largeurs ci dessus,
# 200 les double, etc. Limite pour ne pas sortir de l'écran.
const MAXIMUM_REFERENCE := 100.0
const LARGEUR_MAX_BARRE := 900.0

var _invite := Label.new()
var _viseur := ColorRect.new()
var _fleches_visibles := false
var _viseur_interactif := false
var _anneau_interaction := Control.new()
var _progression_interaction := 0.0
var _objet := Label.new()
var _roue := Control.new()
var _roue_donnees := {}
var _croix := Control.new()
var _croix_donnees := {}
var _croix_roue := false
var _message := Label.new()
var _cles := Label.new()
var _bourse := Label.new()
var _butin := Label.new()
var _niveau := Label.new()
var _fond_xp := ColorRect.new()
var _barre_xp := ColorRect.new()
var _heure := Label.new()
var _tween_message: Tween
var _conteneur_fleches := Control.new()
var _icones_fleches: Array[ColorRect] = []
var _icones_grappin: Array[ColorRect] = []
var _barre_charge := ColorRect.new()
var _barre_magie := ColorRect.new()
var _cadre_vie: ColorRect
var _texte_endurance := Label.new()
var _texte_magie := Label.new()
var _cadre_endurance: ColorRect
var _cadre_magie: ColorRect
var _fond_magie: ColorRect
var _largeur_vie := LARGEUR
var _largeur_endurance := LARGEUR_ENDURANCE
var _largeur_magie := LARGEUR_MAGIE
var _proportion_endurance := 1.0
var _charge := 0.0
var _endurance_actuelle := 0.0
var _endurance_maximum := 0.0
var _cases_fond: Array[ColorRect] = []
var _cases_remplissage: Array[ColorRect] = []
var _cases_charge: Array[ColorRect] = []
var _fond_endurance := ColorRect.new()
var _barre_endurance := ColorRect.new()
var _flash := ColorRect.new()
var _fondu: ColorRect
var _tween_fondu: Tween
var _fond := ColorRect.new()
var _perte := ColorRect.new()
var _vie := ColorRect.new()
var _texte := Label.new()
var _tween: Tween
var _proportion := 1.0


func _ready() -> void:
    # Flash rouge plein écran, derrière la barre.
    _flash.color = Color(0.8, 0.05, 0.05, 0.0)
    _flash.set_anchors_preset(Control.PRESET_FULL_RECT)
    _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_flash)

    var cadre := ColorRect.new()
    cadre.color = COULEUR_CADRE
    cadre.position = POSITION - Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE)
    cadre.size = Vector2(LARGEUR, HAUTEUR) + Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE) * 2.0
    cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(cadre)
    _cadre_vie = cadre

    _fond.color = COULEUR_FOND
    _perte.color = COULEUR_PERTE
    _vie.color = COULEUR_VIE
    for rectangle in [_fond, _perte, _vie]:
        rectangle.position = POSITION
        rectangle.size = Vector2(LARGEUR, HAUTEUR)
        rectangle.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(rectangle)

    _texte.position = POSITION
    _texte.size = Vector2(LARGEUR, HAUTEUR)
    _texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _texte.add_theme_font_size_override(&"font_size", 12)
    _texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_texte)

    var cadre_endurance := ColorRect.new()
    cadre_endurance.color = COULEUR_CADRE
    cadre_endurance.position = POSITION_ENDURANCE - Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE)
    cadre_endurance.size = Vector2(LARGEUR_ENDURANCE, HAUTEUR_ENDURANCE) + Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE) * 2.0
    cadre_endurance.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(cadre_endurance)
    _cadre_endurance = cadre_endurance

    _fond_endurance.color = COULEUR_FOND
    _barre_endurance.color = COULEUR_ENDURANCE
    for rectangle in [_fond_endurance, _barre_endurance]:
        rectangle.position = POSITION_ENDURANCE
        rectangle.size = Vector2(LARGEUR_ENDURANCE, HAUTEUR_ENDURANCE)
        rectangle.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(rectangle)

    # La charge remplit la partie vide de la barre d'endurance.
    _barre_charge.color = COULEUR_CHARGE
    _barre_charge.position = POSITION_ENDURANCE
    _barre_charge.size = Vector2(0.0, HAUTEUR_ENDURANCE)
    _barre_charge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_barre_charge)
    _preparer_texte_barre(_texte_endurance, POSITION_ENDURANCE, LARGEUR_ENDURANCE, HAUTEUR_ENDURANCE)
    # L'endurance s'affiche en cases (voir _dessiner_cases) : l'ancienne barre continue est cachée.
    _fond_endurance.visible = false
    _barre_endurance.visible = false
    _barre_charge.visible = false

    # Invite d'interaction, en bas au centre de l'écran.
    add_child(_invite)
    _invite.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    _invite.offset_top = -110.0
    _invite.offset_bottom = -70.0
    _invite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _invite.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _invite.add_theme_font_size_override(&"font_size", 22)
    _invite.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _invite.visible = false

    # Message court au centre de l'écran (objet obtenu, sac plein...).
    add_child(_message)
    _message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _message.offset_left = -300.0
    _message.offset_right = 300.0
    _message.offset_top = 90.0
    _message.offset_bottom = 140.0
    _message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _message.add_theme_font_size_override(&"font_size", 26)
    _message.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 1))
    _message.add_theme_constant_override(&"outline_size", 6)
    _message.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _message.modulate.a = 0.0

    # Objet de soin sélectionné, en bas à gauche.
    add_child(_objet)
    _objet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    _objet.offset_left = 24.0
    _objet.offset_top = -84.0
    _objet.offset_bottom = -20.0
    _objet.offset_right = 400.0
    _objet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _objet.add_theme_font_size_override(&"font_size", 20)
    _objet.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 1))
    _objet.add_theme_constant_override(&"outline_size", 4)
    _objet.mouse_filter = Control.MOUSE_FILTER_IGNORE

    # Petit point de visée au centre de l'écran (affiché quand l'arc est équipé).
    _viseur.color = Color(1.0, 1.0, 1.0, 0.85)
    _viseur.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _viseur.offset_left = -2.0
    _viseur.offset_right = 2.0
    _viseur.offset_top = -2.0
    _viseur.offset_bottom = 2.0
    _viseur.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_viseur)

    # Anneau autour du viseur : se remplit pendant une interaction à maintenir (vol à la tire).
    _anneau_interaction.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _anneau_interaction.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _anneau_interaction.visible = false
    _anneau_interaction.draw.connect(_dessiner_anneau_interaction)
    add_child(_anneau_interaction)


func afficher_fleches(visible_: bool) -> void:
    _fleches_visibles = visible_
    _conteneur_fleches.visible = visible_


# Le viseur change selon ce qu'il pointe : doré = objet interactif.
func viser_interactif(actif: bool) -> void:
    _viseur_interactif = actif
    _mettre_a_jour_viseur()


# 0 = rien d'affiché, de 0 à 1 = l'anneau se remplit.
func progression_interaction(progression: float) -> void:
    _progression_interaction = clampf(progression, 0.0, 1.0)
    _anneau_interaction.visible = _progression_interaction > 0.0
    _anneau_interaction.queue_redraw()


func _dessiner_anneau_interaction() -> void:
    _anneau_interaction.draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 32, Color(0.0, 0.0, 0.0, 0.5), 4.0)
    _anneau_interaction.draw_arc(Vector2.ZERO, 16.0, -PI / 2.0, -PI / 2.0 + TAU * _progression_interaction, 32, Color(1.0, 0.85, 0.3), 3.0)


func _mettre_a_jour_viseur() -> void:
    var taille := 2.0
    var couleur := Color(1.0, 1.0, 1.0, 0.85)
    if _viseur_interactif:
        taille = 5.0
        couleur = Color(1.0, 0.85, 0.3, 1.0)
    _viseur.offset_left = -taille
    _viseur.offset_right = taille
    _viseur.offset_top = -taille
    _viseur.offset_bottom = taille
    _viseur.color = couleur


# Une petite barre par flèche, sous la barre d'endurance. La flèche en train de se recharger
# se remplit peu à peu (progression de 0 à 1).
func mettre_a_jour_fleches(nombre: int, maximum: int, progression: float) -> void:
    if _conteneur_fleches.get_parent() == null:
        _conteneur_fleches.position = Vector2(24.0, 102.0)
        _conteneur_fleches.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _conteneur_fleches.visible = _fleches_visibles
        add_child(_conteneur_fleches)
    while _icones_fleches.size() < maximum:
        var icone := ColorRect.new()
        icone.size = Vector2(10.0, 22.0)
        icone.position = Vector2(_icones_fleches.size() * 16.0, 0.0)
        icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _conteneur_fleches.add_child(icone)
        _icones_fleches.append(icone)
    for i in _icones_fleches.size():
        var icone := _icones_fleches[i]
        icone.visible = i < maximum
        var couleur := Color(0.85, 0.6, 0.3)
        if i < nombre:
            couleur.a = 1.0
        elif i == nombre:
            couleur.a = 0.2 + 0.5 * clampf(progression, 0.0, 1.0)
        else:
            couleur.a = 0.15
        icone.color = couleur


func _placer_icones_grappin() -> void:
    for i in _icones_grappin.size():
        _icones_grappin[i].position.x = POSITION_ENDURANCE.x + _largeur_endurance + 12.0 + i * 20.0


# Charges du grappin : petits carrés bleus à droite de la barre d'endurance.
func mettre_a_jour_grappin(charges: int, maximum: int, progression: float) -> void:
    while _icones_grappin.size() < maximum:
        var icone := ColorRect.new()
        icone.size = Vector2(14.0, 14.0)
        icone.position = Vector2(POSITION_ENDURANCE.x + _largeur_endurance + 12.0 + _icones_grappin.size() * 20.0, POSITION_ENDURANCE.y + 1.0)
        icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(icone)
        _icones_grappin.append(icone)
    for i in _icones_grappin.size():
        var couleur := Color(0.4, 0.8, 1.0)
        if i < charges:
            couleur.a = 1.0
        elif i == charges:
            couleur.a = 0.2 + 0.5 * clampf(progression, 0.0, 1.0)
        else:
            couleur.a = 0.15
        _icones_grappin[i].color = couleur


# Barre de magie : fine, bleu violet, sous la barre d'endurance. Elle ne remonte qu'avec des potions.
func mettre_a_jour_magie(actuelle: float, maximum: float, affichee := true) -> void:
    if _barre_magie.get_parent() == null:
        var position_magie := Vector2(POSITION_ENDURANCE.x, POSITION_ENDURANCE.y + HAUTEUR_ENDURANCE + 10.0)
        var cadre := ColorRect.new()
        cadre.color = COULEUR_CADRE
        cadre.position = position_magie - Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE)
        cadre.size = Vector2(LARGEUR_MAGIE, HAUTEUR_MAGIE) + Vector2(EPAISSEUR_CADRE, EPAISSEUR_CADRE) * 2.0
        cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(cadre)
        _cadre_magie = cadre
        var fond := ColorRect.new()
        fond.color = COULEUR_FOND
        fond.position = position_magie
        fond.size = Vector2(LARGEUR_MAGIE, HAUTEUR_MAGIE)
        fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(fond)
        _fond_magie = fond
        _barre_magie.color = COULEUR_MAGIE
        _barre_magie.position = position_magie
        _barre_magie.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_barre_magie)
        _preparer_texte_barre(_texte_magie, position_magie, LARGEUR_MAGIE, HAUTEUR_MAGIE)
    var largeur := _largeur_selon_maximum(LARGEUR_MAGIE, maximum)
    if not is_equal_approx(largeur, _largeur_magie) or _fond_magie.size.x != largeur:
        _largeur_magie = largeur
        _fond_magie.size.x = largeur
        _cadre_magie.size.x = largeur + EPAISSEUR_CADRE * 2.0
        _texte_magie.size.x = largeur
    var proportion := clampf(actuelle / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
    _barre_magie.size = Vector2(_largeur_magie * proportion, HAUTEUR_MAGIE)
    _cadre_magie.visible = affichee
    _fond_magie.visible = affichee
    _barre_magie.visible = affichee
    _texte_magie.visible = affichee


# Texte « actuel / maximum » centré sur une barre (même style pour les trois barres).
func _preparer_texte_barre(texte: Label, position_: Vector2, largeur: float, hauteur: float) -> void:
    texte.position = position_
    texte.size = Vector2(largeur, hauteur)
    texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    texte.add_theme_font_size_override(&"font_size", 12)
    texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(texte)


# Largeur d'une barre selon son maximum (100 = largeur de référence).
func _largeur_selon_maximum(base: float, maximum: float) -> float:
    return clampf(base * maximum / MAXIMUM_REFERENCE, base * 0.1, LARGEUR_MAX_BARRE)


func mettre_a_jour_endurance(actuelle: float, maximum: float) -> void:
    var largeur := _largeur_selon_maximum(LARGEUR_ENDURANCE, maximum)
    if not is_equal_approx(largeur, _largeur_endurance) or _fond_endurance.size.x != largeur:
        _largeur_endurance = largeur
        _fond_endurance.size.x = largeur
        _cadre_endurance.size.x = largeur + EPAISSEUR_CADRE * 2.0
        _texte_endurance.size.x = largeur
        _placer_icones_grappin()
    _proportion_endurance = clampf(actuelle / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
    _endurance_actuelle = actuelle
    _endurance_maximum = maximum
    _dessiner_cases()


# charge va de 0 (rien) à 1 (charge pleine).
func mettre_a_jour_charge(charge: float) -> void:
    _charge = clampf(charge, 0.0, 1.0)
    _dessiner_charge()


func _dessiner_charge() -> void:
    _dessiner_cases()


# Une case = 10 points d'endurance. Une case se vide et se remplit peu à peu.
# Si le maximum n'est pas un multiple de 10, la dernière case est plus petite.
# La charge de l'épée ou de l'arbalète remplit la partie vide, comme avant.
func _dessiner_cases() -> void:
    if _endurance_maximum <= 0.0:
        return
    var nombre := int(ceil(_endurance_maximum / ENDURANCE_PAR_CHARGE))
    while _cases_fond.size() < nombre:
        var fond := ColorRect.new()
        fond.color = COULEUR_FOND
        var remplissage := ColorRect.new()
        remplissage.color = COULEUR_ENDURANCE
        var charge := ColorRect.new()
        charge.color = COULEUR_CHARGE
        for rectangle in [fond, remplissage, charge]:
            rectangle.mouse_filter = Control.MOUSE_FILTER_IGNORE
            add_child(rectangle)
        _cases_fond.append(fond)
        _cases_remplissage.append(remplissage)
        _cases_charge.append(charge)
    var largeur_utile := maxf(_largeur_endurance - ECART_CHARGES * float(nombre - 1), 1.0)
    var largeur_unite := largeur_utile / _endurance_maximum
    var fin_charge := _endurance_actuelle + (_endurance_maximum - _endurance_actuelle) * _charge
    for i in _cases_fond.size():
        var case_visible := i < nombre
        _cases_fond[i].visible = case_visible
        _cases_remplissage[i].visible = case_visible
        _cases_charge[i].visible = case_visible
        if not case_visible:
            continue
        var debut := float(i) * ENDURANCE_PAR_CHARGE
        var fin := minf(debut + ENDURANCE_PAR_CHARGE, _endurance_maximum)
        var x := POSITION_ENDURANCE.x + debut * largeur_unite + float(i) * ECART_CHARGES
        var y := POSITION_ENDURANCE.y
        var plein := clampf(_endurance_actuelle, debut, fin)
        var fin_case_charge := clampf(fin_charge, debut, fin)
        _cases_fond[i].position = Vector2(x, y)
        _cases_fond[i].size = Vector2((fin - debut) * largeur_unite, HAUTEUR_ENDURANCE)
        _cases_remplissage[i].position = Vector2(x, y)
        _cases_remplissage[i].size = Vector2((plein - debut) * largeur_unite, HAUTEUR_ENDURANCE)
        _cases_charge[i].position = Vector2(x + (plein - debut) * largeur_unite, y)
        _cases_charge[i].size = Vector2((fin_case_charge - plein) * largeur_unite, HAUTEUR_ENDURANCE)


func mettre_a_jour_vie(actuelle: int, maximum: int) -> void:
    var nouvelle := float(actuelle) / float(maximum) if maximum > 0 else 0.0
    var largeur := _largeur_selon_maximum(LARGEUR, float(maximum))
    if not is_equal_approx(largeur, _largeur_vie) or _fond.size.x != largeur:
        _largeur_vie = largeur
        _fond.size.x = largeur
        _texte.size.x = largeur
        _cadre_vie.size.x = largeur + EPAISSEUR_CADRE * 2.0
    _vie.size.x = _largeur_vie * nouvelle

    if _tween:
        _tween.kill()

    if nouvelle >= _proportion:
        # Soin ou retour à zéro : pas de traînée.
        _perte.size.x = _largeur_vie * nouvelle
    else:
        _tween = create_tween()
        _tween.tween_interval(DELAI_PERTE)
        _tween.tween_property(_perte, "size:x", _largeur_vie * nouvelle, DUREE_PERTE)

    _proportion = nouvelle


# Texte vide = on cache l'invite.
func afficher_invite(texte: String) -> void:
    # Seuls les messages explicatifs s'affichent (porte verrouillée...) ; le viseur change pour tout ce qui est interactif.
    _invite.visible = texte != ""
    _invite.text = texte


# L'écran s'assombrit peu à peu, reste noir un instant, puis s'éclaircit (réapparition du joueur).
func fondu_noir(duree_entree: float, duree_noir: float, duree_sortie: float) -> void:
    if _fondu == null:
        _fondu = ColorRect.new()
        _fondu.color = Color(0.0, 0.0, 0.0, 0.0)
        _fondu.set_anchors_preset(Control.PRESET_FULL_RECT)
        _fondu.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_fondu)
    if _tween_fondu != null:
        _tween_fondu.kill()
    _tween_fondu = create_tween()
    _tween_fondu.set_ignore_time_scale(true)
    _tween_fondu.tween_property(_fondu, "color:a", 1.0, duree_entree)
    _tween_fondu.tween_interval(duree_noir)
    _tween_fondu.tween_property(_fondu, "color:a", 0.0, duree_sortie)


func flash_degats() -> void:
    _flash.color.a = 0.4
    var tween := create_tween()
    tween.tween_property(_flash, "color:a", 0.0, 0.35)


# Affiche l'objet sélectionné et sa quantité. Texte vide = rien à afficher.
# Roue de sélection des objets, au centre de l'écran (le jeu est en pause pendant qu'elle est ouverte).
func afficher_roue(visible_: bool, noms: Array, quantites: Array, choix: int, fav_gauche: int, fav_bas: int) -> void:
    if _roue.get_parent() == null:
        _roue.set_anchors_preset(Control.PRESET_FULL_RECT)
        _roue.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _roue.draw.connect(_dessiner_roue)
        add_child(_roue)
    _roue_donnees = {"noms": noms, "quantites": quantites, "choix": choix, "gauche": fav_gauche, "bas": fav_bas}
    _roue.visible = visible_
    _roue.queue_redraw()


# La croix directionnelle, en bas à gauche : potions favorites (gauche et bas), vision (haut), arme en main (droite).
const COULEURS_POTIONS := [Color(0.9, 0.35, 0.4), Color(0.85, 0.1, 0.15), Color(0.5, 0.4, 1.0)]
const TAILLES_POTIONS := [0.55, 0.8, 0.65]


func mettre_a_jour_croix(fav_gauche: int, quantite_gauche: int, fav_bas: int, quantite_bas: int, vision: bool, arbalete: bool, magie_dispo: bool, visibles := {}) -> void:
    if _croix.get_parent() == null:
        _croix.anchor_left = 0.0
        _croix.anchor_right = 0.0
        _croix.anchor_top = 1.0
        _croix.anchor_bottom = 1.0
        _croix.offset_left = 24.0
        _croix.offset_right = 24.0 + 170.0
        _croix.offset_top = -190.0
        _croix.offset_bottom = -20.0
        _croix.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _croix.draw.connect(_dessiner_croix)
        add_child(_croix)
    _objet.visible = false
    _croix_donnees = {"gauche": fav_gauche, "q_gauche": quantite_gauche, "bas": fav_bas, "q_bas": quantite_bas,
            "vision": vision, "arbalete": arbalete, "magie": magie_dispo,
            "v_gauche": visibles.get("gauche", true), "v_bas": visibles.get("bas", true),
            "v_haut": visibles.get("haut", true), "v_droite": visibles.get("droite", true)}
    _croix.queue_redraw()


# Pendant que la roue est ouverte : seules la croix gauche et bas servent (elles s'allument), haut et droite sont grisées.
func croix_mode_roue(actif: bool) -> void:
    _croix_roue = actif
    _croix.queue_redraw()


func _dessiner_croix() -> void:
    if _croix_donnees.is_empty():
        return
    var police := ThemeDB.fallback_font
    var centre := Vector2(85.0, 85.0)
    var positions := {"gauche": centre + Vector2(-58.0, 0.0), "bas": centre + Vector2(0.0, 58.0),
            "haut": centre + Vector2(0.0, -58.0), "droite": centre + Vector2(58.0, 0.0)}
    # Chaque bouton n'apparaît qu'une fois sa compétence obtenue.
    var rien_a_voir := true
    for cle in positions:
        if _croix_donnees["v_" + cle]:
            rien_a_voir = false
    if rien_a_voir:
        return
    for cle in positions:
        if not _croix_donnees["v_" + cle]:
            continue
        _croix.draw_circle(positions[cle], 25.0, Color(0.05, 0.05, 0.07, 0.6))
        _croix.draw_arc(positions[cle], 25.0, 0.0, TAU, 32, Color(COULEUR_CADRE, 0.8), 2.0)
    # Potions favorites : une fiole de la couleur de la potion, et sa quantité.
    for cle in ["gauche", "bas"]:
        if not _croix_donnees["v_" + cle]:
            continue
        var type_objet: int = _croix_donnees[cle]
        var quantite: int = _croix_donnees["q_" + cle]
        var p: Vector2 = positions[cle]
        var alpha := 1.0 if quantite > 0 else 0.3
        var rayon := 5.0 + 8.0 * float(TAILLES_POTIONS[type_objet])
        _croix.draw_circle(p + Vector2(0.0, 3.0), rayon, Color(COULEURS_POTIONS[type_objet], alpha))
        _croix.draw_rect(Rect2(p + Vector2(-rayon * 0.3, 3.0 - rayon - rayon * 0.7), Vector2(rayon * 0.6, rayon * 0.8)), Color(0.85, 0.85, 0.9, alpha))
        var texte := "x%d" % quantite
        var coin := p + Vector2(-25.0, 40.0) if cle == "gauche" else p + Vector2(28.0, 8.0)
        var alignement := HORIZONTAL_ALIGNMENT_CENTER if cle == "gauche" else HORIZONTAL_ALIGNMENT_LEFT
        _croix.draw_string_outline(police, coin, texte, alignement, 50.0, 16, 4, Color(0, 0, 0, 1))
        _croix.draw_string(police, coin, texte, alignement, 50.0, 16, Color(1, 1, 1, alpha))
    # Vision : un œil, allumé en violet quand le mode est actif, grisé quand il n'y a plus de magie.
    var haut: Vector2 = positions["haut"]
    var actif: bool = _croix_donnees["vision"]
    var dispo: bool = _croix_donnees["magie"]
    if actif and _croix_donnees["v_haut"]:
        _croix.draw_circle(haut, 23.0, Color(0.5, 0.4, 1.0, 0.35))
    if _croix_donnees["v_haut"]:
        var couleur_oeil := Color(0.7, 0.6, 1.0, 1.0) if actif else (Color(0.85, 0.85, 0.9, 0.9) if dispo else Color(0.6, 0.6, 0.65, 0.3))
        var contour := PackedVector2Array()
        for i in 25:
            var a := TAU * i / 24.0
            contour.append(haut + Vector2(cos(a) * 15.0, sin(a) * 7.0))
        _croix.draw_polyline(contour, couleur_oeil, 2.0)
        _croix.draw_circle(haut, 4.5, couleur_oeil)
    # Arme en main : épée ou arbalète.
    var droite: Vector2 = positions["droite"]
    if _croix_donnees["v_droite"]:
        if _croix_donnees["arbalete"]:
            _croix.draw_line(droite + Vector2(-12.0, 2.0), droite + Vector2(10.0, 2.0), Color(0.55, 0.38, 0.2), 3.0)
            _croix.draw_line(droite + Vector2(6.0, -9.0), droite + Vector2(6.0, 13.0), Color(0.8, 0.8, 0.85), 3.0)
            _croix.draw_line(droite + Vector2(6.0, -9.0), droite + Vector2(-2.0, 2.0), Color(0.9, 0.9, 0.85), 1.0)
            _croix.draw_line(droite + Vector2(6.0, 13.0), droite + Vector2(-2.0, 2.0), Color(0.9, 0.9, 0.85), 1.0)
        else:
            _croix.draw_line(droite + Vector2(-5.0, 5.0), droite + Vector2(11.0, -11.0), Color(0.85, 0.85, 0.9), 3.0)
            _croix.draw_line(droite + Vector2(-9.0, -1.0), droite + Vector2(1.0, 9.0), Color(0.7, 0.55, 0.3), 3.0)
            _croix.draw_line(droite + Vector2(-5.0, 5.0), droite + Vector2(-11.0, 11.0), Color(0.55, 0.38, 0.2), 3.0)
    _croix.draw_circle(centre, 3.0, Color(COULEUR_CADRE, 0.8))
    if _croix_roue:
        # Haut et droite ne servent pas dans la roue : on les grise. Gauche et bas sont entourées en jaune.
        for cle in ["haut", "droite"]:
            if _croix_donnees["v_" + cle]:
                _croix.draw_circle(positions[cle], 26.0, Color(0.0, 0.0, 0.0, 0.7))
        for cle in ["gauche", "bas"]:
            if _croix_donnees["v_" + cle]:
                _croix.draw_arc(positions[cle], 28.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.3), 4.0)


func _dessiner_roue() -> void:
    if _roue_donnees.is_empty():
        return
    var centre := _roue.size / 2.0
    var police := ThemeDB.fallback_font
    var noms: Array = _roue_donnees["noms"]
    var nombre := noms.size()
    if nombre == 0:
        return
    _roue.draw_circle(centre, 200.0, Color(0.0, 0.0, 0.0, 0.65))
    _roue.draw_arc(centre, 200.0, 0.0, TAU, 64, Color(0.75, 0.7, 0.6), 3.0)
    for i in nombre:
        var angle := TAU * i / nombre
        var position := centre + Vector2(sin(angle), -cos(angle)) * 105.0
        var choisi: bool = i == _roue_donnees["choix"]
        var quantite := int(_roue_donnees["quantites"][i])
        # L'objet désigné : un grand disque jaune plein derrière lui, texte sombre. Les autres : disque sombre.
        if choisi:
            _roue.draw_circle(position, 68.0, Color(1.0, 0.8, 0.2, 0.95))
        else:
            _roue.draw_circle(position, 62.0, Color(0.12, 0.12, 0.16, 0.85))
            _roue.draw_arc(position, 62.0, 0.0, TAU, 40, Color(0.6, 0.58, 0.5), 2.0)
        var couleur_texte := Color(0.1, 0.08, 0.05) if choisi else Color(1, 1, 1)
        var alpha := 1.0 if quantite > 0 else 0.45
        # Fiole de la couleur de la potion.
        var rayon_fiole := 5.0 + 8.0 * float(TAILLES_POTIONS[i]) if i < TAILLES_POTIONS.size() else 10.0
        var couleur_fiole: Color = COULEURS_POTIONS[i] if i < COULEURS_POTIONS.size() else Color(0.8, 0.8, 0.8)
        _roue.draw_circle(position + Vector2(0.0, -24.0), rayon_fiole, Color(couleur_fiole, alpha))
        _roue.draw_rect(Rect2(position + Vector2(-rayon_fiole * 0.3, -24.0 - rayon_fiole - rayon_fiole * 0.7), Vector2(rayon_fiole * 0.6, rayon_fiole * 0.8)), Color(0.85, 0.85, 0.9, alpha))
        _roue.draw_string(police, position + Vector2(-60.0, 8.0), str(noms[i]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 17, Color(couleur_texte, alpha))
        _roue.draw_string(police, position + Vector2(-60.0, 32.0), "x%d" % quantite, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 22, Color(couleur_texte, alpha))
        # Flèche de la croix directionnelle quand l'objet y est associé (gauche : flèche vers la gauche, bas : vers le bas).
        var direction := Vector2.ZERO
        var place := Vector2.ZERO
        if i == _roue_donnees["gauche"]:
            direction = Vector2.LEFT
            place = position + Vector2(-86.0, 0.0)
        elif i == _roue_donnees["bas"]:
            direction = Vector2.DOWN
            place = position + Vector2(0.0, 88.0)
        if direction != Vector2.ZERO:
            _roue.draw_circle(place, 20.0, Color(0.05, 0.05, 0.08, 0.95))
            _roue.draw_arc(place, 20.0, 0.0, TAU, 24, Color(1.0, 0.8, 0.2), 3.0)
            var perpendiculaire := Vector2(-direction.y, direction.x)
            var triangle := PackedVector2Array([place + direction * 11.0, place - direction * 7.0 + perpendiculaire * 10.0, place - direction * 7.0 - perpendiculaire * 10.0])
            _roue.draw_colored_polygon(triangle, Color(1.0, 0.8, 0.2))
    _roue.draw_string(police, centre + Vector2(-90.0, 6.0), "Pause", HORIZONTAL_ALIGNMENT_CENTER, 180.0, 22, Color(1, 1, 1, 0.8))


func afficher_objet(texte: String, grise: bool) -> void:
    _objet.text = texte
    _objet.modulate = Color(1, 1, 1, 0.45) if grise else Color(1, 1, 1, 1)


# Petite ligne sous les flèches : les clés qu'on porte. Texte vide = rien à afficher.
# Heure du niveau, en haut à droite.
func afficher_heure(texte: String) -> void:
    if _heure.get_parent() == null:
        _heure.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _heure.add_theme_font_size_override(&"font_size", 20)
        _heure.add_theme_color_override(&"font_color", Color(0.9, 0.9, 1.0, 0.85))
        _heure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        add_child(_heure)
    _heure.text = texte
    _heure.size = Vector2(120.0, 30.0)
    _heure.position = Vector2(get_viewport().get_visible_rect().size.x - 144.0, 20.0)


# Niveau du joueur et petite jauge d'XP sous les barres.
func mettre_a_jour_xp(niveau: int, xp: int, requis: int, maximum: bool) -> void:
    if _niveau.get_parent() == null:
        _fond_xp.color = Color(0.08, 0.06, 0.06, 0.8)
        _fond_xp.position = Vector2(24.0, 94.0)
        _fond_xp.size = Vector2(320.0, 5.0)
        _fond_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_fond_xp)
        _barre_xp.color = Color(0.85, 0.75, 0.35)
        _barre_xp.position = Vector2(24.0, 94.0)
        _barre_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_barre_xp)
        _niveau.position = Vector2(24.0, 100.0)
        _niveau.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _niveau.add_theme_font_size_override(&"font_size", 16)
        _niveau.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.35))
        add_child(_niveau)
    _niveau.text = "Niveau %d" % niveau if maximum else "Niveau %d   %d / %d" % [niveau, xp, requis]
    var proportion := 1.0 if maximum else clampf(float(xp) / float(maxi(requis, 1)), 0.0, 1.0)
    _barre_xp.size = Vector2(320.0 * proportion, 5.0)


func afficher_cles(texte: String) -> void:
    if _cles.get_parent() == null:
        _cles.position = Vector2(24.0, 120.0)
        _cles.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _cles.add_theme_font_size_override(&"font_size", 18)
        _cles.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.3))
        add_child(_cles)
    _cles.text = "" if texte == "" else "Clés : %s" % texte


func afficher_bourse(montant: int) -> void:
    if _bourse.get_parent() == null:
        _bourse.position = Vector2(24.0, 144.0)
        _bourse.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _bourse.add_theme_font_size_override(&"font_size", 18)
        _bourse.add_theme_color_override(&"font_color", Color(0.95, 0.75, 0.2))
        add_child(_bourse)
    _bourse.text = "%d F" % montant


func afficher_butin(nombre: int, valeur: int) -> void:
    if _butin.get_parent() == null:
        _butin.position = Vector2(24.0, 166.0)
        _butin.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _butin.add_theme_font_size_override(&"font_size", 16)
        _butin.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.55))
        add_child(_butin)
    _butin.text = "Butin : %d objets (%d F)" % [nombre, valeur]


func flash_soin() -> void:
    _flash.color = Color(0.2, 0.8, 0.3, 0.3)
    var tween := create_tween()
    tween.tween_property(_flash, "color:a", 0.0, 0.4)


# Affiche un message au centre de l'écran, qui s'efface tout seul.
func afficher_message(texte: String) -> void:
    _message.text = texte
    if _tween_message:
        _tween_message.kill()
    _message.modulate.a = 1.0
    _tween_message = create_tween()
    _tween_message.tween_interval(1.8)
    _tween_message.tween_property(_message, "modulate:a", 0.0, 0.5)


# --- Focus sur un objet ramassé : il voyage jusqu'au centre, on peut le faire tourner, puis il disparaît en pop. ---
const DUREE_VOYAGE_FOCUS := 0.45
const DUREE_POP_FOCUS := 0.2
var _focus_racine: Control
var _focus_conteneur: Control
var _focus_pivot: Node3D
var _focus_pret := false


# depart_ecran : l'endroit de l'écran où se trouve l'objet ramassé, d'où il part.
func ouvrir_focus(visuel: Node3D, nom: String, taille: float, depart_ecran: Vector2, taille_affichee := 0.5, duree_voyage := DUREE_VOYAGE_FOCUS) -> void:
    if _focus_racine != null:
        _focus_racine.queue_free()
    afficher_invite("")
    viser_interactif(false)
    _focus_pret = false
    _focus_racine = Control.new()
    _focus_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _focus_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_focus_racine)

    var fond := ColorRect.new()
    fond.color = Color(0.0, 0.0, 0.0, 0.0)
    fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _focus_racine.add_child(fond)

    # L'objet est dessiné dans une petite scène 3D à part, transparente, par dessus le fond.
    var conteneur := SubViewportContainer.new()
    conteneur.stretch = true
    conteneur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    conteneur.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _focus_racine.add_child(conteneur)
    _focus_conteneur = conteneur
    var vue := SubViewport.new()
    vue.own_world_3d = true
    vue.transparent_bg = true
    vue.msaa_3d = Viewport.MSAA_4X
    conteneur.add_child(vue)

    var environnement := Environment.new()
    environnement.background_mode = Environment.BG_CLEAR_COLOR
    environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environnement.ambient_light_color = Color(0.7, 0.7, 0.78)
    environnement.ambient_light_energy = 0.8
    var camera := Camera3D.new()
    camera.fov = 40.0
    camera.environment = environnement
    camera.position = Vector3(0.0, 0.0, 1.6)
    vue.add_child(camera)
    var lumiere := DirectionalLight3D.new()
    lumiere.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
    lumiere.light_energy = 1.3
    vue.add_child(lumiere)

    var echelle := taille_affichee / maxf(taille, 0.05)
    _focus_pivot = Node3D.new()
    vue.add_child(_focus_pivot)
    _focus_pivot.add_child(visuel)
    _focus_pivot.rotation_degrees = Vector3(25.0, 35.0, 0.0)

    # Point de départ : l'endroit de l'écran où l'objet était, ramené dans la petite scène 3D.
    var taille_ecran := get_viewport().get_visible_rect().size
    var demi_hauteur := 1.6 * tan(deg_to_rad(camera.fov * 0.5))
    var nx := (depart_ecran.x / taille_ecran.x) * 2.0 - 1.0
    var ny := 1.0 - (depart_ecran.y / taille_ecran.y) * 2.0
    var depart := Vector3(nx * demi_hauteur * taille_ecran.x / taille_ecran.y, ny * demi_hauteur, 0.0)
    _focus_pivot.position = depart
    _focus_pivot.scale = Vector3.ONE * echelle * 0.3

    var etiquette := Label.new()
    etiquette.text = nom
    etiquette.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    etiquette.offset_left = -400.0
    etiquette.offset_right = 400.0
    etiquette.offset_top = 260.0
    etiquette.offset_bottom = 320.0
    etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    etiquette.add_theme_font_size_override(&"font_size", 34)
    etiquette.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 1))
    etiquette.add_theme_constant_override(&"outline_size", 8)
    etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    etiquette.modulate.a = 0.0
    _focus_racine.add_child(etiquette)

    # Le voyage : l'objet grossit en allant vers le centre, le fond s'assombrit, le nom apparaît.
    var tween := create_tween()
    tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tween.set_parallel(true)
    tween.tween_property(_focus_pivot, "position", Vector3.ZERO, duree_voyage) \
            .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(_focus_pivot, "scale", Vector3.ONE * echelle, duree_voyage) \
            .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(fond, "color:a", 0.7, duree_voyage)
    tween.tween_property(etiquette, "modulate:a", 1.0, duree_voyage)
    tween.chain().tween_callback(func() -> void: _focus_pret = true)


# L'objet est arrivé au centre : on peut le faire tourner et le prendre.
func focus_pret() -> bool:
    return _focus_pret


# Fait pivoter l'objet : x tourne autour de la verticale, y le bascule. Les axes sont ceux de l'écran.
func tourner_focus(rotation_: Vector2) -> void:
    if _focus_pivot == null or not _focus_pret:
        return
    _focus_pivot.basis = Basis(Vector3.UP, rotation_.x) * Basis(Vector3.RIGHT, rotation_.y) * _focus_pivot.basis


# L'objet disparaît avec un gonflement rapide (pop), en même temps que le fond et le nom.
func fermer_focus() -> void:
    if _focus_racine == null:
        return
    var racine := _focus_racine
    var conteneur := _focus_conteneur
    _focus_racine = null
    _focus_conteneur = null
    _focus_pivot = null
    _focus_pret = false
    conteneur.pivot_offset = racine.size * 0.5
    var tween := create_tween()
    tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tween.set_parallel(true)
    tween.tween_property(conteneur, "scale", Vector2.ONE * 1.5, DUREE_POP_FOCUS) \
            .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(racine, "modulate:a", 0.0, DUREE_POP_FOCUS)
    tween.chain().tween_callback(racine.queue_free)


# --- Notification d'objet obtenu : en bas à gauche, juste au dessus de la croix directionnelle. ---
var _notifications: VBoxContainer


func afficher_notification(texte: String, couleur := Color(1.0, 0.9, 0.55)) -> void:
    if _notifications == null:
        _notifications = VBoxContainer.new()
        _notifications.anchor_left = 0.0
        _notifications.anchor_right = 0.0
        _notifications.anchor_top = 1.0
        _notifications.anchor_bottom = 1.0
        _notifications.offset_left = 24.0
        _notifications.offset_right = 520.0
        _notifications.offset_top = -420.0
        _notifications.offset_bottom = -200.0
        _notifications.grow_vertical = Control.GROW_DIRECTION_BEGIN
        _notifications.alignment = BoxContainer.ALIGNMENT_END
        _notifications.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_notifications)
    var etiquette := Label.new()
    etiquette.text = texte
    etiquette.add_theme_font_size_override(&"font_size", 22)
    etiquette.add_theme_color_override(&"font_color", couleur)
    etiquette.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 1))
    etiquette.add_theme_constant_override(&"outline_size", 6)
    etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _notifications.add_child(etiquette)
    var tween := create_tween()
    tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tween.tween_interval(3.5)
    tween.tween_property(etiquette, "modulate:a", 0.0, 0.5)
    tween.tween_callback(etiquette.queue_free)
