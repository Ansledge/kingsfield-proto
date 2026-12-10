extends Node

# Chargé au démarrage du jeu (autoload "JouerIci", ajouté par le plugin Blocking outils).
# Si le bouton "Jouer d'ici" vient d'écrire un point de départ, on y place le joueur dès qu'il entre dans la scène,
# avant qu'il ne démarre. Ne fait rien dans un jeu exporté, ni si le fichier est absent ou trop vieux.

const FICHIER_DEPART := "user://jouer_ici.json"
const SCRIPT_JOUEUR := "res://scripts/joueur.gd"
const DUREE_MAX := 20.0

var _depart := Vector3.ZERO
var _lacet := 0.0


func _enter_tree() -> void:
    if not OS.has_feature("editor") or not FileAccess.file_exists(FICHIER_DEPART):
        return
    var texte := FileAccess.get_file_as_string(FICHIER_DEPART)
    # Le fichier ne sert qu'une fois.
    DirAccess.remove_absolute(ProjectSettings.globalize_path(FICHIER_DEPART))
    var donnees: Variant = JSON.parse_string(texte)
    if not donnees is Dictionary:
        return
    if Time.get_unix_time_from_system() - float(donnees.get("heure", 0.0)) > DUREE_MAX:
        return
    _depart = Vector3(float(donnees.get("x", 0.0)), float(donnees.get("y", 0.0)), float(donnees.get("z", 0.0)))
    _lacet = float(donnees.get("lacet", 0.0))
    get_tree().node_added.connect(_noeud_ajoute)


func _noeud_ajoute(noeud: Node) -> void:
    var script := noeud.get_script() as Script
    if script == null or script.resource_path != SCRIPT_JOUEUR:
        return
    (noeud as Node3D).global_position = _depart
    (noeud as Node3D).rotation.y = _lacet
    get_tree().node_added.disconnect(_noeud_ajoute)
