extends Node

# Horloge du niveau. L'heure avance toute seule (une journée dure quelques minutes de jeu),
# la lumière du soleil suit l'heure, et l'heure s'affiche en haut à droite de l'écran.
# D'autres scripts (les ennemis) pourront lire l'heure et savoir s'il fait nuit.
#
# Touches de test : Page haut = une heure de plus, Page bas = une heure de moins,
# Fin = arrêter / relancer l'horloge.

# Combien de secondes réelles dure une journée de 24 h.
@export_range(30.0, 3600.0, 10.0) var duree_journee := 300.0
# Heure au lancement du jeu (en heures, 14.5 = 14 h 30).
@export_range(0.0, 24.0, 0.25) var heure_depart := 9.0
# Décocher pour figer l'heure (utile pour tester une heure précise).
@export var horloge_active := true

@export_group("Jour et nuit")
# Heures du lever et du coucher du soleil.
@export_range(0.0, 12.0, 0.25) var heure_lever := 6.0
@export_range(12.0, 24.0, 0.25) var heure_coucher := 20.0
# Lumière restante la nuit, en part de la lumière du jour (0 = noir complet).
@export_range(0.0, 1.0, 0.05) var lumiere_nuit := 0.15
@export_range(0.0, 1.0, 0.05) var ambiance_nuit := 0.3

@export_group("Ciel")
# Affiche un vrai ciel avec le soleil le jour et la lune la nuit.
@export var afficher_ciel := true
# Taille apparente du soleil et de la lune dans le ciel (en degrés).
@export_range(0.5, 10.0, 0.5) var taille_astres := 4.0
# Inclinaison de la course du soleil : 0 = il passe pile au-dessus de la tête, plus = plus bas vers le sud.
@export_range(0.0, 60.0, 1.0) var inclinaison_soleil := 20.0

@export_group("Nœuds")
@export var soleil: NodePath = ^"../Lumiere"
@export var environnement: NodePath = ^"../Environnement"

var heure := 9.0

var _lumiere: DirectionalLight3D
var _env: Environment
var _energie_jour := 1.0
var _ambiance_jour := 0.6
var _couleur_ambiance_jour := Color(0.75, 0.78, 0.9)
var _minute_affichee := -1
var _lune: DirectionalLight3D
var _soleil_objet: MeshInstance3D
var _lune_objet: MeshInstance3D
var _ciel: ProceduralSkyMaterial
var _joueur: Node


func _ready() -> void:
	add_to_group(&"horloge")
	heure = heure_depart
	_lumiere = get_node_or_null(soleil) as DirectionalLight3D
	var monde := get_node_or_null(environnement) as WorldEnvironment
	if monde != null and monde.environment != null:
		_env = monde.environment
		_ambiance_jour = _env.ambient_light_energy
		_couleur_ambiance_jour = _env.ambient_light_color
	if _lumiere != null:
		_energie_jour = _lumiere.light_energy
	_joueur = get_tree().get_first_node_in_group(&"joueur")
	if afficher_ciel and _env != null and _lumiere != null:
		_creer_ciel()
	_mettre_a_jour_lumiere()
	_mettre_a_jour_affichage()


func _process(delta: float) -> void:
	if horloge_active:
		heure = fposmod(heure + delta * 24.0 / duree_journee, 24.0)
	_mettre_a_jour_lumiere()
	_mettre_a_jour_affichage()


var _cone_debug := false


func _unhandled_input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo:
		return
	if touche.keycode == KEY_PAGEUP:
		_forcer_heure(heure + 1.0)
	elif touche.keycode == KEY_PAGEDOWN:
		_forcer_heure(heure - 1.0)
	elif touche.keycode == KEY_END:
		horloge_active = not horloge_active
		_annoncer("Horloge relancée" if horloge_active else "Horloge arrêtée")
	elif touche.keycode == KEY_L:
		# Débug : affiche ou masque la zone de vue de tous les ennemis.
		_cone_debug = not _cone_debug
		for ennemi in get_tree().get_nodes_in_group(&"ennemi"):
			if ennemi.has_method(&"afficher_cone_debug"):
				ennemi.call(&"afficher_cone_debug", _cone_debug)
		_annoncer("Zones de vue affichées" if _cone_debug else "Zones de vue masquées")
	elif touche.keycode == KEY_K:
		# Test : recommence le niveau tout de suite (heure, ennemis, joueur, objets).
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _forcer_heure(nouvelle: float) -> void:
	heure = fposmod(floorf(nouvelle), 24.0)
	_annoncer("Heure : %s" % texte_heure())


func _annoncer(texte: String) -> void:
	if _joueur != null and _joueur.has_method(&"annoncer"):
		_joueur.call(&"annoncer", texte)


# --- Ce que les autres scripts peuvent demander ---

# Heure sous forme de texte, par exemple "09:30".
func texte_heure() -> String:
	var minutes := int(heure * 60.0)
	return "%02d:%02d" % [floori(minutes / 60.0) % 24, minutes % 60]


# 1 en plein jour, 0 en pleine nuit, avec une transition douce d'une heure au lever et au coucher.
func luminosite() -> float:
	var apres_lever := smoothstep(heure_lever - 1.0, heure_lever + 1.0, heure)
	var avant_coucher := 1.0 - smoothstep(heure_coucher - 1.0, heure_coucher + 1.0, heure)
	return apres_lever * avant_coucher


func est_nuit() -> bool:
	return luminosite() < 0.5


# --- Lumière et affichage ---

const DISTANCE_ASTRES := 800.0


# Ciel : on remplace le fond uni par un ciel simple, et on ajoute une deuxième lumière, la lune,
# à l'opposé du soleil. Le soleil et la lune sont de vrais objets (boules) qui suivent une course
# en arc de cercle autour du joueur, très loin, et que les murs peuvent cacher.
func _creer_ciel() -> void:
	_ciel = ProceduralSkyMaterial.new()
	var ciel := Sky.new()
	ciel.sky_material = _ciel
	_env.background_mode = Environment.BG_SKY
	_env.sky = ciel
	_lune = DirectionalLight3D.new()
	_lune.name = "Lune"
	_lune.shadow_enabled = _lumiere.shadow_enabled
	add_child(_lune)
	# Pas de disque dessiné par le ciel : on met de vrais objets à la place.
	_lumiere.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_lune.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_soleil_objet = _creer_astre(Color(1.0, 0.96, 0.75))
	_lune_objet = _creer_astre(Color(0.97, 0.98, 1.0))


func _creer_astre(couleur: Color) -> MeshInstance3D:
	var maillage := SphereMesh.new()
	maillage.radius = 1.0
	maillage.height = 2.0
	var astre := MeshInstance3D.new()
	astre.mesh = maillage
	astre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var materiau := StandardMaterial3D.new()
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.albedo_color = couleur
	astre.material_override = materiau
	var rayon := DISTANCE_ASTRES * tan(deg_to_rad(taille_astres) / 2.0)
	astre.scale = Vector3.ONE * rayon
	add_child(astre)
	return astre


func _mettre_a_jour_lumiere() -> void:
	var jour := luminosite()
	var duree_jour := maxf(heure_coucher - heure_lever, 0.1)
	# Avancement du soleil : de 0 (lever) à 1 (coucher), puis de 1 à 2 pendant la nuit (sous l'horizon).
	var avancement: float
	if heure >= heure_lever and heure <= heure_coucher:
		avancement = (heure - heure_lever) / duree_jour
	else:
		avancement = 1.0 + fposmod(heure - heure_coucher, 24.0) / maxf(24.0 - duree_jour, 0.1)
	# Direction du soleil : un vrai cercle dans le ciel, de l'est (lever) à l'ouest (coucher).
	var angle := PI * avancement
	var inclinaison := deg_to_rad(inclinaison_soleil)
	var vers_soleil := Vector3(cos(angle), sin(angle) * cos(inclinaison), sin(angle) * sin(inclinaison)).normalized()
	var hauteur_soleil := rad_to_deg(asin(clampf(vers_soleil.y, -1.0, 1.0)))
	if _lumiere != null:
		# La lumière va du soleil vers le sol.
		_lumiere.global_basis = Basis.looking_at(-vers_soleil, Vector3.FORWARD)
		_lumiere.light_energy = _energie_jour * jour
		# Teinte : chaude quand le soleil est bas, neutre en plein jour.
		var chaud := Color(1.0, 0.72, 0.5).lerp(Color(1.0, 0.97, 0.92), clampf(hauteur_soleil / 30.0, 0.0, 1.0))
		_lumiere.light_color = chaud
	if _lune != null:
		# La lune est à l'opposé du soleil.
		_lune.global_basis = Basis.looking_at(vers_soleil, Vector3.FORWARD)
		_lune.light_energy = _energie_jour * lumiere_nuit * (1.0 - jour)
		_lune.light_color = Color(0.6, 0.7, 1.0)
		_lune.visible = hauteur_soleil < 5.0
	elif _lumiere != null:
		# Sans ciel : la lumière du soleil reste faible la nuit.
		_lumiere.light_energy = _energie_jour * lerpf(lumiere_nuit, 1.0, jour)
		_lumiere.light_color = Color(0.55, 0.65, 1.0).lerp(_lumiere.light_color, jour)
	if _soleil_objet != null:
		var camera := get_viewport().get_camera_3d()
		var centre := camera.global_position if camera != null else Vector3.ZERO
		_soleil_objet.global_position = centre + vers_soleil * DISTANCE_ASTRES
		_soleil_objet.visible = hauteur_soleil > -3.0
		_lune_objet.global_position = centre - vers_soleil * DISTANCE_ASTRES
		_lune_objet.visible = hauteur_soleil < 3.0
	if _env != null:
		_env.ambient_light_energy = _ambiance_jour * lerpf(ambiance_nuit, 1.0, jour)
		_env.ambient_light_color = Color(0.45, 0.55, 0.95).lerp(_couleur_ambiance_jour, jour)
	if _ciel != null:
		# Au lever et au coucher, l'horizon vire à l'orange.
		var crepuscule := clampf(4.0 * jour * (1.0 - jour), 0.0, 1.0)
		var haut := Color(0.01, 0.02, 0.07).lerp(Color(0.22, 0.42, 0.78), jour)
		var horizon := Color(0.04, 0.06, 0.14).lerp(Color(0.65, 0.78, 0.9), jour)
		horizon = horizon.lerp(Color(0.95, 0.5, 0.25), crepuscule * 0.8)
		_ciel.sky_top_color = haut
		_ciel.sky_horizon_color = horizon
		_ciel.ground_horizon_color = horizon
		_ciel.ground_bottom_color = Color(0.02, 0.02, 0.04).lerp(Color(0.18, 0.18, 0.2), jour)


func _mettre_a_jour_affichage() -> void:
	var minute := int(heure * 60.0)
	if minute == _minute_affichee:
		return
	_minute_affichee = minute
	if _joueur == null:
		_joueur = get_tree().get_first_node_in_group(&"joueur")
	if _joueur != null and _joueur.has_method(&"afficher_heure"):
		_joueur.call(&"afficher_heure", texte_heure())
