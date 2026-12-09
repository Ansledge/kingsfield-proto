extends Area3D

# Le corps d'un ennemi mort qui porte un butin. On le vise de près et on appuie sur la touche d'interaction
# pour le fouiller : l'objet s'affiche en grand (focus) puis rejoint le joueur. Le vrai objet est caché dans le
# corps (un objet ramassable normal, mais invisible et sans collision) : c'est lui qui sait comment être pris.
# Créé par ennemi.gd à la mort de l'ennemi.

var _objet: Node3D
var _note: Node3D
# L'ennemi qui porte encore l'objet dans sa poche (vol à la tire). Vide pour un corps.
var proprietaire: Node3D


# L'objet doit être configuré (decor = true, etc.) AVANT cet appel.
func preparer(objet: Node3D) -> void:
	_objet = objet
	_objet.visible = false
	add_child(_objet)
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(1.1, 1.9, 1.1)
	forme.shape = boite
	add_child(forme)
	add_to_group(&"interactif")


# Variante : le corps porte une note. La note est un vrai objet « note » (en décor : invisible, sans collision).
func preparer_note(titre: String, texte: String) -> void:
	_note = load("res://scripts/note.gd").new()
	_note.set("decor", true)
	_note.set("titre", titre)
	_note.set("texte", texte)
	add_child(_note)
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(1.1, 1.9, 1.1)
	forme.shape = boite
	add_child(forme)
	add_to_group(&"interactif")


# Vrai tant que l'ennemi qui porte l'objet est debout.
func _vivant() -> bool:
	return proprietaire != null and is_instance_valid(proprietaire) and proprietaire.call(&"est_vivant")


# Vol : l'ennemi ne doit pas avoir repéré le joueur, et le joueur doit être tout près.
func _vol_possible() -> bool:
	if not proprietaire.call(&"peut_etre_vole"):
		return false
	var joueur := get_tree().get_first_node_in_group(&"joueur") as Node3D
	if joueur == null or not bool(joueur.get(&"possede_pickpocket")):
		return false
	var distance := float(joueur.get(&"distance_vol"))
	return joueur.global_position.distance_to(proprietaire.global_position) <= distance


# Temps de maintien de la touche pour prendre l'objet : seulement pour un vol possible sur un ennemi debout.
func duree_maintien() -> float:
	if not _vivant() or not _vol_possible():
		return 0.0
	var joueur := get_tree().get_first_node_in_group(&"joueur")
	if joueur == null:
		return 0.0
	return float(joueur.get(&"duree_vol_reelle"))


# Un PNJ qu'on peut voler ET à qui on peut parler : appui court = parler, appui maintenu = voler.
func peut_parler_au_tap() -> bool:
	return _vivant() and _vol_possible() and proprietaire.has_method(&"peut_parler") and proprietaire.call(&"peut_parler")


func parler(joueur: Node) -> void:
	if _vivant() and proprietaire.has_method(&"parler"):
		proprietaire.call(&"parler", joueur)


func texte_interaction() -> String:
	if _vivant():
		if _vol_possible():
			return "Voler"
		if proprietaire.has_method(&"peut_parler") and proprietaire.call(&"peut_parler"):
			return "Parler"
		return ""
	return "Fouiller"


func interagir(joueur: Node) -> void:
	if _vivant() and not _vol_possible():
		# On ne peut pas le voler : on peut peut-être lui parler.
		parler(joueur)
		return
	if _note != null:
		_note.call(&"interagir", joueur)
		if _vivant():
			proprietaire.call(&"butin_pris")
		return
	if joueur.has_method(&"ouvrir_focus") and not _instantane():
		joueur.call(&"ouvrir_focus", self)
	else:
		confirmer_focus(joueur)


# Butin ordinaire et argent : pris tout de suite, sans montrer l'objet en grand.
func _instantane() -> bool:
	return _objet != null and _objet.has_method(&"est_instantane") and bool(_objet.call(&"est_instantane"))


func nom_focus() -> String:
	return str(_objet.call(&"nom_focus"))


func taille_focus() -> float:
	return float(_objet.call(&"taille_focus"))


func creer_visuel_focus() -> Node3D:
	return _objet.call(&"creer_visuel_focus")


# Le corps ne bouge pas : rien à cacher.
func focus_cacher(_cache: bool) -> void:
	pass


# L'objet est au niveau du corps.
func position_focus() -> Vector3:
	return global_position


func confirmer_focus(joueur: Node) -> void:
	var etait_vivant := _vivant()
	_objet.call(&"confirmer_focus", joueur)
	# Pris : l'objet s'est supprimé, le corps n'a plus rien à donner.
	if _objet.is_queued_for_deletion():
		if joueur.has_method(&"tenter_butin_bonus"):
			joueur.call(&"tenter_butin_bonus")
		if joueur.has_method(&"gagner_xp_action"):
			joueur.call(&"gagner_xp_action", &"xp_vol" if etait_vivant else &"xp_fouille")
		if _vivant():
			proprietaire.call(&"butin_pris")
		queue_free()
