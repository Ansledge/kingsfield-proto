extends Node

# Carte de marche du niveau pour les ennemis (navmesh), construite toute seule au lancement du jeu.
# Elle est faite à partir des formes de décor de la scène (murs, sols, caisses, piliers...) qui ont
# "Use Collision" coché. Les portes, ascenseurs et tout ce qui est sous un corps (joueur, ennemis...)
# ne comptent pas. Rien à régler : un seul nœud "Navigation" dans la scène suffit.
# Les ennemis demandent ensuite leur chemin au serveur de navigation (voir ennemi.gd).

# Taille de l'ennemi : le chemin reste à cette distance des murs.
# (La capsule d'un ennemi fait 0,45 de rayon. La carte est faite avec des cases de 0,1 m pour être précise.)
@export_range(0.2, 1.0, 0.05) var rayon_ennemi := 0.55
@export_range(0.5, 3.0, 0.1) var hauteur_ennemi := 1.8
# Plus haute marche qu'un ennemi peut monter.
@export_range(0.0, 1.0, 0.05) var marche_max := 0.5
@export var afficher_journal := true


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# On attend que les formes du décor soient construites.
	await get_tree().process_frame
	await get_tree().process_frame
	_construire()


func _construire() -> void:
	var donnees := NavigationMeshSourceGeometryData3D.new()
	var nombre := 0
	for noeud in _lister_formes(get_tree().root):
		var forme := noeud as CSGShape3D
		if not forme.use_collision or not forme.is_visible_in_tree():
			continue
		var resultat: Array = forme.get_meshes()
		if resultat.size() < 2 or not (resultat[1] is Mesh):
			continue
		# Une seule fois au lancement : on lit les faces de la forme (sans l'avertissement du serveur de rendu).
		donnees.add_faces((resultat[1] as Mesh).get_faces(), forme.global_transform)
		nombre += 1

	# Les coffres (corps fixes, boîte de collision) comptent aussi comme obstacles.
	for coffre in _lister_coffres(get_tree().root):
		for enfant in coffre.get_children():
			var boite := enfant as CollisionShape3D
			if boite == null or not (boite.shape is BoxShape3D):
				continue
			var maillage := BoxMesh.new()
			maillage.size = (boite.shape as BoxShape3D).size
			donnees.add_faces(maillage.get_faces(), boite.global_transform)
			nombre += 1

	# Le terrain des quartiers importés (une forme libre, voir piece_maillage.gd).
	for terrain in get_tree().get_nodes_in_group(&"terrain_de_marche"):
		donnees.add_faces(terrain.call("faces_de_marche"), (terrain as Node3D).global_transform)
		nombre += 1

	# Cases fines (0,1 m) : le chemin colle mieux aux murs. La carte du monde doit avoir les mêmes cases.
	var monde := get_tree().root.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(monde, 0.1)
	NavigationServer3D.map_set_cell_height(monde, 0.1)
	var carte := NavigationMesh.new()
	carte.cell_size = 0.1
	carte.agent_radius = snappedf(rayon_ennemi, carte.cell_size)
	# Cases de 0,1 m : la hauteur et la marche sont arrondies à 0,1 pour tomber juste.
	carte.cell_height = 0.1
	carte.agent_height = snappedf(hauteur_ennemi, 0.1)
	carte.agent_max_climb = snappedf(marche_max, 0.1)
	NavigationServer3D.bake_from_source_geometry_data(carte, donnees)

	var region := NavigationRegion3D.new()
	region.navigation_mesh = carte
	add_child(region)
	# On laisse le serveur prendre la carte en compte avant de dire aux ennemis qu'elle est prête.
	await get_tree().physics_frame
	await get_tree().physics_frame
	get_tree().set_meta(&"navmesh_pret", true)
	if afficher_journal:
		print("[Navigation] carte prête : %d formes de décor, %d polygones" % [nombre, carte.get_polygon_count()])


# Les formes de décor : des CSG "racines" (pas un enfant d'une autre forme) hors de tout corps physique.
func _lister_formes(racine: Node) -> Array[Node]:
	var liste: Array[Node] = []
	for enfant in racine.get_children():
		if enfant is PhysicsBody3D:
			# Les enfants d'un corps (joueur, ennemis, portes, ascenseurs...) sont ignorés.
			continue
		if enfant is CSGShape3D:
			if (enfant as CSGShape3D).is_root_shape():
				liste.append(enfant)
			continue
		liste.append_array(_lister_formes(enfant))
	return liste


# Les coffres et les meubles à fouiller : corps fixes avec le script des coffres ou des meubles (ils sont ignorés par la liste ci-dessus).
func _lister_coffres(racine: Node) -> Array[Node]:
	var liste: Array[Node] = []
	for enfant in racine.get_children():
		if enfant is StaticBody3D:
			var script := enfant.get_script() as Script
			if script != null and (script.resource_path.ends_with("coffre.gd") or script.resource_path.ends_with("meuble.gd")):
				liste.append(enfant)
		liste.append_array(_lister_coffres(enfant))
	return liste
