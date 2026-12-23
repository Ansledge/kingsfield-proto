@tool
class_name PointRoutine
extends Marker3D

# Un point de comportement d'un ennemi. À poser comme ENFANT de l'ennemi.
# Il a une heure et un comportement (liste "Comportement") : à partir de cette heure, l'ennemi va à ce
# point et fait ce que dit le comportement, jusqu'à l'heure du point suivant.
# Les réglages propres à chaque comportement apparaissent seulement quand il est choisi.
# Pour ajouter un comportement : une entrée dans la liste "Comportement", ses réglages, et son bloc
# dans commencer(), agir() et liberer(). Le corps de l'ennemi (marcher, se coucher...) est dans ennemi.gd.
#
# Dans l'éditeur, une étiquette montre l'heure et le comportement, et une flèche montre le sens
# dans lequel l'ennemi regardera (tourne le point pour la changer).

enum Comportement { POSTE, PATROUILLE, SOMMEIL }

@export_range(0.0, 24.0, 0.25) var heure := 8.0:
	set(valeur):
		heure = valeur
		_mettre_a_jour_aides()
@export var comportement: Comportement = Comportement.POSTE:
	set(valeur):
		comportement = valeur
		notify_property_list_changed()
		_mettre_a_jour_aides()
# Vitesse de marche (mètres par seconde) pour aller à ce point et le long d'une patrouille.
@export_range(0.2, 6.0, 0.1) var vitesse := 1.2

# Poste : il regarde dans le sens de la flèche, puis tourne la tête de chaque côté (degrés), à cet intervalle (secondes).
# Seule la tête pivote, dans la limite de ses réglages ("Limite Tete" de l'ennemi, 70 degrés par défaut).
@export_range(0.0, 180.0, 5.0) var angle_poste := 60.0
@export_range(1.0, 20.0, 0.5) var intervalle_poste := 4.0

# Patrouille : ce point est la première étape, ses enfants (des Marker3D, dans l'ordre) sont les suivantes.
# Aller-retour (A, B, C, B, A...) avec cette pause (secondes) à chaque étape, ou en boucle (A, B, C, A...) si "Boucle" est coché.
@export_range(0.0, 20.0, 0.5) var pause_patrouille := 2.0
## Décoché : aller-retour (A, B, C, B, A...). Coché : il tourne en boucle (A, B, C, A, B, C...), sans demi-tour.
@export var boucle := false:
	set(valeur):
		boucle = valeur
		_mettre_a_jour_aides()
# Si coché, il se tourne dans le sens de la flèche de ce point pendant sa pause (première étape).
@export var regarder_fleche_patrouille := false
# Les étapes suivantes peuvent avoir leur propre pause et leur propre sens (nœud EtapePatrouille).
# Un simple Marker3D marche aussi : il prend la pause de ce point et ne tourne pas.

# Sommeil : temps pour se coucher ou se lever (secondes), et distance d'écoute une fois endormi
# (multipliée par ce chiffre : 0.4 = il n'entend que les bruits très proches).
@export_range(0.2, 3.0, 0.1) var duree_coucher := 0.8
@export_range(0.0, 1.0, 0.05) var ecoute_endormi := 0.4

var _temps := 0.0
var _phase := 0
var _etapes: Array[Vector3] = []
var _pauses: Array[float] = []
var _regards: Array[bool] = []
var _yaws: Array[float] = []
var _etape_attente := 0
var _index := 0
var _sens := 1
var _attente := 0.0

var _etiquette: Label3D
var _materiau_fleche: StandardMaterial3D
var _lignes: MeshInstance3D


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint():
		_creer_aides_editeur()


# Cache dans l'inspecteur les réglages qui ne concernent pas le comportement choisi.
func _validate_property(propriete: Dictionary) -> void:
	var nom: String = propriete["name"]
	var cache := false
	if nom in ["angle_poste", "intervalle_poste"]:
		cache = comportement != Comportement.POSTE
	elif nom in ["pause_patrouille", "regarder_fleche_patrouille", "boucle"]:
		cache = comportement != Comportement.PATROUILLE
	elif nom in ["duree_coucher", "ecoute_endormi"]:
		cache = comportement != Comportement.SOMMEIL
	if cache:
		propriete["usage"] = PROPERTY_USAGE_NO_EDITOR


func nom_comportement() -> String:
	return ["Poste", "Patrouille", "Sommeil"][comportement]


func couleur_editeur() -> Color:
	return [Color(0.45, 0.8, 1.0), Color(1.0, 0.7, 0.3), Color(0.65, 0.55, 1.0)][comportement]


# --- Le comportement, appelé par l'ennemi ---

# L'ennemi arrive sur ce comportement (début).
func commencer(_ennemi) -> void:
	_temps = 0.0
	_phase = 0
	_index = 0
	_sens = 1
	_attente = 0.0
	if comportement == Comportement.PATROUILLE:
		_etapes.clear()
		_pauses.clear()
		_regards.clear()
		_yaws.clear()
		_etape_attente = 0
		_etapes.append(global_position)
		_pauses.append(pause_patrouille)
		_regards.append(regarder_fleche_patrouille)
		_yaws.append(global_transform.basis.get_euler().y)
		for enfant in get_children():
			if enfant is Marker3D:
				var marqueur := enfant as Marker3D
				_etapes.append(marqueur.global_position)
				if marqueur is EtapePatrouille:
					var etape := marqueur as EtapePatrouille
					_pauses.append(etape.pause)
					_regards.append(etape.regarder_dans_le_sens_de_la_fleche)
				else:
					_pauses.append(pause_patrouille)
					_regards.append(false)
				_yaws.append(marqueur.global_transform.basis.get_euler().y)


# Appelé à chaque image tant que ce comportement est actif.
func agir(ennemi, delta: float) -> void:
	match comportement:
		Comportement.POSTE:
			_agir_poste(ennemi, delta)
		Comportement.PATROUILLE:
			_agir_patrouille(ennemi, delta)
		Comportement.SOMMEIL:
			_agir_sommeil(ennemi, delta)


# Appelé quand l'heure du point suivant est arrivée : l'ennemi termine ce qu'il fait.
# Renvoie vrai quand il peut partir.
func liberer(ennemi, delta: float) -> bool:
	match comportement:
		Comportement.PATROUILLE:
			# Il va jusqu'à la dernière étape de son parcours.
			if _etapes.is_empty():
				return true
			return ennemi.aller_vers(_etapes[_etapes.size() - 1], vitesse, delta)
		Comportement.SOMMEIL:
			# Il se réveille et se lève.
			ennemi.reveiller()
			return not ennemi.est_couche()
	return true


func _agir_poste(ennemi, delta: float) -> void:
	if not ennemi.aller_vers(global_position, vitesse, delta):
		return
	_temps += delta
	if _temps >= intervalle_poste:
		_temps = 0.0
		_phase = (_phase + 1) % 4
	var cote := [0.0, 1.0, 0.0, -1.0][_phase] as float
	var yaw_poste := global_transform.basis.get_euler().y
	var angle := deg_to_rad(angle_poste) * cote
	if float(ennemi.get(&"limite_tete")) > 0.0:
		# Le corps reste dans le sens de la flèche, seule la tête pivote.
		ennemi.tourner_vers(yaw_poste, delta)
		ennemi.regarder_avec_la_tete(angle)
	else:
		ennemi.tourner_vers(yaw_poste + angle, delta)


func _agir_patrouille(ennemi, delta: float) -> void:
	if _etapes.is_empty():
		return
	if _attente > 0.0:
		_attente -= delta
		ennemi.immobiliser()
		if _regards[_etape_attente]:
			ennemi.tourner_vers(_yaws[_etape_attente], delta)
		return
	if not ennemi.aller_vers(_etapes[_index], vitesse, delta):
		return
	_etape_attente = _index
	_attente = _pauses[_index]
	if _etapes.size() < 2:
		return
	if boucle:
		_index = (_index + 1) % _etapes.size()
		return
	var suivant := _index + _sens
	if suivant < 0 or suivant >= _etapes.size():
		_sens = -_sens
		suivant = _index + _sens
	_index = suivant


func _agir_sommeil(ennemi, delta: float) -> void:
	if ennemi.aller_vers(global_position, vitesse, delta):
		ennemi.dormir(global_transform.basis.get_euler().y, delta, duree_coucher, ecoute_endormi)


# --- Aides dans l'éditeur ---

func texte_heure() -> String:
	return "%02d:%02d" % [int(heure), int((heure - floorf(heure)) * 60.0)]


func _mettre_a_jour_aides() -> void:
	if _etiquette != null:
		_etiquette.text = "%s  %s" % [texte_heure(), nom_comportement()]
		if comportement == Comportement.PATROUILLE:
			_etiquette.text += " en boucle (A)" if boucle else " (A)"
		_etiquette.modulate = couleur_editeur()
	if _materiau_fleche != null:
		_materiau_fleche.albedo_color = couleur_editeur()
	if _lignes != null and _lignes.material_override != null:
		(_lignes.material_override as StandardMaterial3D).albedo_color = couleur_editeur()


func _creer_aides_editeur() -> void:
	_etiquette = Label3D.new()
	_etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiquette.no_depth_test = true
	_etiquette.pixel_size = 0.008
	_etiquette.font_size = 48
	_etiquette.outline_size = 12
	_etiquette.position = Vector3(0.0, 0.6, 0.0)
	add_child(_etiquette)

	_materiau_fleche = StandardMaterial3D.new()
	_materiau_fleche.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var fleche := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(0.08, 0.08, 0.8)
	fleche.mesh = boite
	fleche.position = Vector3(0.0, 0.0, -0.4)
	fleche.material_override = _materiau_fleche
	add_child(fleche)

	_lignes = MeshInstance3D.new()
	_lignes.mesh = ImmediateMesh.new()
	var materiau_lignes := StandardMaterial3D.new()
	materiau_lignes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau_lignes.no_depth_test = true   # visible même à travers le décor
	_lignes.material_override = materiau_lignes
	add_child(_lignes)
	_mettre_a_jour_aides()


# Patrouille : une ligne relie les étapes.
func _process(_delta: float) -> void:
	if _lignes == null:
		return
	var maillage := _lignes.mesh as ImmediateMesh
	maillage.clear_surfaces()
	if comportement != Comportement.PATROUILLE:
		return
	var points: Array[Vector3] = [Vector3.ZERO]
	for enfant in get_children():
		if enfant is Marker3D:
			if enfant is EtapePatrouille:
				(enfant as EtapePatrouille).montrer_rang(points.size())
			points.append((enfant as Marker3D).position)
	if points.size() < 2:
		return
	if boucle and points.size() > 2:
		points.append(Vector3.ZERO)   # la ligne revient au départ
	maillage.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point in points:
		maillage.surface_add_vertex(point + Vector3.UP * 0.25)
	maillage.surface_end()
