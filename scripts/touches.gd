extends Node

# Les noms des touches affichés dans les textes (notes, journal), selon ce que le joueur utilise :
# clavier et souris, ou manette. Dans un texte, on écrit le nom de l'action entre accolades,
# par exemple {interagir}, et il est remplacé par la bonne touche. Un petit suivi (ce noeud, créé
# par le joueur) retient le dernier périphérique utilisé.
# Actions utilisables : interagir, sauter, esquiver, attaquer, accrocher, grappin, roue, vision, journal,
# pencher, changer_arme, favori_gauche, favori_bas, s_accroupir, courir... Raccourcis : {deplacer}, {regard}.

static var manette := false


func _init() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
    if event is InputEventJoypadButton:
        manette = true
    elif event is InputEventJoypadMotion:
        if absf(event.axis_value) > 0.5:
            manette = true
    elif event is InputEventKey or event is InputEventMouseButton:
        manette = false
    elif event is InputEventMouseMotion and event.relative.length() > 3.0:
        manette = false


# Remplace chaque {action} du texte par le nom de la touche (ou du bouton) correspondant.
static func remplacer(texte: String) -> String:
    var resultat := texte
    var debut := resultat.find("{")
    while debut != -1:
        var fin := resultat.find("}", debut)
        if fin == -1:
            break
        var nom := resultat.substr(debut + 1, fin - debut - 1)
        var remplacement := _nom_pour(nom)
        if remplacement == "":
            debut = resultat.find("{", fin)
            continue
        resultat = resultat.substr(0, debut) + remplacement + resultat.substr(fin + 1)
        debut = resultat.find("{", debut + remplacement.length())
    return resultat


static func _nom_pour(nom: String) -> String:
    match nom:
        "deplacer":
            return "Stick gauche" if manette else "Z Q S D"
        "regard":
            return "Stick droit" if manette else "Souris"
    if not InputMap.has_action(nom):
        return ""
    var evenements := InputMap.action_get_events(nom)
    var choix: InputEvent = null
    for evenement in evenements:
        var est_manette: bool = evenement is InputEventJoypadButton or evenement is InputEventJoypadMotion
        if est_manette == manette:
            choix = evenement
            break
    if choix == null and not evenements.is_empty():
        choix = evenements[0]
    if choix == null:
        return ""
    return _nom_evenement(choix)


static func _nom_evenement(evenement: InputEvent) -> String:
    if evenement is InputEventKey:
        var code: Key = evenement.keycode
        if evenement.physical_keycode != KEY_NONE:
            code = DisplayServer.keyboard_get_keycode_from_physical(evenement.physical_keycode)
        var nom := OS.get_keycode_string(code)
        return "Espace" if nom == "Space" else nom
    if evenement is InputEventMouseButton:
        match evenement.button_index:
            MOUSE_BUTTON_LEFT:
                return "Clic gauche"
            MOUSE_BUTTON_RIGHT:
                return "Clic droit"
            MOUSE_BUTTON_MIDDLE:
                return "Clic molette"
        return "Souris"
    if evenement is InputEventJoypadButton:
        match evenement.button_index:
            JOY_BUTTON_A:
                return "A"
            JOY_BUTTON_B:
                return "B"
            JOY_BUTTON_X:
                return "X"
            JOY_BUTTON_Y:
                return "Y"
            JOY_BUTTON_BACK:
                return "Select"
            JOY_BUTTON_START:
                return "Start"
            JOY_BUTTON_LEFT_SHOULDER:
                return "LB"
            JOY_BUTTON_RIGHT_SHOULDER:
                return "RB"
            JOY_BUTTON_LEFT_STICK:
                return "L3"
            JOY_BUTTON_RIGHT_STICK:
                return "R3"
            JOY_BUTTON_DPAD_UP:
                return "Croix haut"
            JOY_BUTTON_DPAD_DOWN:
                return "Croix bas"
            JOY_BUTTON_DPAD_LEFT:
                return "Croix gauche"
            JOY_BUTTON_DPAD_RIGHT:
                return "Croix droite"
        return "Bouton"
    if evenement is InputEventJoypadMotion:
        match evenement.axis:
            JOY_AXIS_TRIGGER_LEFT:
                return "LT"
            JOY_AXIS_TRIGGER_RIGHT:
                return "RT"
            JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
                return "Stick gauche"
            JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
                return "Stick droit"
    return ""
