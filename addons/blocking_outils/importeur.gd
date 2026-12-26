@tool
extends RefCounted

# Import d'un quartier fait avec le « Générateur de quartiers » (page web). Le fichier .json contient la liste des pièces
# de l'outil de blocking. On en fait une NOUVELLE scène : aucune scène existante n'est modifiée ni remplacée.
#
# Rangement de la scène :
# - Decor : le terrain, les rues, les ponts, les bâtiments fermés...
# - Decor/Maison1, Maison2... : une maison à visiter, avec ses étages, ses cloisons, ses meubles et son butin.
# - Decor/Gardes et Decor/Passants.
# - Decor/SousLaVille : les lampes, les flèches et les objets des égouts et des catacombes.
# - Decor/Couvertures : les objets des rues derrière lesquels on se cache.
# - Decor/Cachettes : des coffres vides, à remplir à la main (Contenu > Equipement).

const DOSSIER := "res://scenes/"
const SCENES := {
	"sol_auto": "res://blocking/sol_auto.tscn", "plateau": "res://blocking/plateau.tscn", "eau": "res://blocking/eau.tscn",
	"escalier": "res://blocking/escalier.tscn", "rampe": "res://blocking/rampe.tscn", "rampe_courbe": "res://blocking/rampe_courbe.tscn", "terrain": "res://blocking/terrain.tscn", "marches": "res://blocking/marches.tscn", "batiment": "res://blocking/batiment.tscn", "toit": "res://blocking/toit.tscn",
	"passage": "res://blocking/passage.tscn", "mur": "res://blocking/mur.tscn", "pont": "res://blocking/pont.tscn",
	"echelle": "res://blocking/echelle.tscn", "arbre": "res://blocking/arbre.tscn", "cloison": "res://blocking/cloison.tscn",
	"porte_maison": "res://blocking/porte_maison.tscn", "fenetre_maison": "res://blocking/fenetre_maison.tscn",
	"balcon": "res://blocking/balcon.tscn", "corniche": "res://blocking/corniche.tscn", "colonne": "res://blocking/colonne.tscn",
	"muret": "res://blocking/muret.tscn", "arche": "res://blocking/arche.tscn", "cheminee": "res://blocking/passage.tscn", "atre": "res://blocking/passage.tscn",
	"escalier_maison": "res://blocking/escalier_maison.tscn", "garde": "res://scenes/garde.tscn", "pnj": "res://scenes/pnj.tscn",
	"coffre": "res://blocking/coffre_equipement.tscn",
}
const NOMS := {
	"sol_auto": "SolAuto", "plateau": "Plateau", "eau": "Eau", "escalier": "Escalier", "rampe": "Rampe", "rampe_courbe": "RueCourbe", "terrain": "Terrain", "marches": "Marches", "batiment": "Batiment", "toit": "Toit",
	"passage": "Passage", "mur": "Mur", "pont": "Pont", "echelle": "Echelle", "arbre": "Arbre", "cloison": "Cloison",
	"porte_maison": "Porte", "fenetre_maison": "Fenetre", "escalier_maison": "EscalierMaison", "garde": "Garde", "pnj": "PNJ",
	"meuble": "Meuble", "butin": "Butin", "balcon": "Balcon", "corniche": "Corniche", "colonne": "Colonne", "muret": "Muret", "arche": "Arche", "cheminee": "Cheminee", "atre": "Atre", "coffre": "Cachette", "receleur": "Receleur",
}
# Les pièces du sous-sol, faites par un script.
const SOUS_SOL := {"lampe": ["res://blocking/piece_lampe.gd", "Lampe"], "marque": ["res://blocking/piece_marque.gd", "Marque"], "objet_bas": ["res://blocking/piece_objet_bas.gd", "Objet"]}
const NOMS_MEUBLES := ["Commode", "Tiroir", "Armoire", "CoffreFort"]
# Ce qui se range dans une maison, et ce qui se fixe sur un étage (la pièce suit l'étage quand on le déplace).
const DANS_MAISON := ["cloison", "meuble", "butin", "cheminee", "atre", "receleur"]
const SUR_ETAGE := ["porte_maison", "fenetre_maison", "escalier_maison"]
# Épaisseur de la dalle entre deux étages. Le fichier donne la hauteur jusqu'au plafond : l'escalier doit monter
# jusqu'au sol du dessus, sinon le joueur bute sur la dalle en haut.
const DALLE := 0.3
# Ce qui s'accroche à une façade : ça suit la maison qui est juste derrière.
const SUR_FACADE := ["balcon", "corniche"]
# Valeurs du menu « Butin » d'un garde (voir ennemi.gd).
const POCHE_BUTIN := 9
const POCHE_ARGENT := 10

var erreur := ""
var nombre := 0
var _racine: Node3D
var _compteurs := {}
var _editables: Array[Node] = []
var _pieces_lues: Array = []   # les pièces du fichier, pour retrouver la maison d'un habitant


# Lit le fichier, construit la scène et l'enregistre. Renvoie le chemin de la nouvelle scène, ou "" (voir « erreur »).
func importer(chemin: String) -> String:
	erreur = ""
	var texte := FileAccess.get_file_as_string(chemin)
	if texte == "":
		erreur = "Le fichier est vide ou illisible."
		return ""
	var donnees: Variant = JSON.parse_string(texte)
	if not (donnees is Dictionary) or donnees.get("format") != "quartier-kingsfield" or not (donnees.get("pieces") is Array):
		erreur = "Ce fichier n'est pas un quartier du générateur."
		return ""
	var nom := chemin.get_file().get_basename().validate_filename()
	var racine := construire(donnees)
	var paquet := PackedScene.new()
	var resultat := paquet.pack(racine)
	racine.free()
	if resultat != OK:
		erreur = "Godot n'a pas pu fabriquer la scène (erreur %d)." % resultat
		return ""
	var sortie := DOSSIER + nom + ".tscn"
	var numero := 2
	while FileAccess.file_exists(sortie):
		sortie = DOSSIER + nom + "_" + str(numero) + ".tscn"
		numero += 1
	resultat = ResourceSaver.save(paquet, sortie)
	if resultat != OK:
		erreur = "Godot n'a pas pu enregistrer la scène (erreur %d)." % resultat
		return ""
	return sortie


func construire(donnees: Dictionary) -> Node3D:
	nombre = 0
	_compteurs.clear()
	_editables.clear()
	_racine = Node3D.new()
	_racine.name = "Quartier"
	_ajouter_base(donnees)
	var decor := _noeud("Decor", _racine)
	var pieces: Array = donnees["pieces"]
	_pieces_lues = pieces

	# 1. Les étages des maisons à visiter : un groupe par maison (même emprise au sol).
	var maisons := {}
	var etages: Array = []
	for p in pieces:
		if p["piece"] != "batiment" or not bool(p["reglages"].get("maison_creuse", false)):
			continue
		var cle := "%.2f_%.2f" % [p["x"], p["z"]]
		if not maisons.has(cle):
			var groupe := _noeud("Maison" + str(maisons.size() + 1), decor)
			groupe.position = Vector3(p["x"], p["y"], p["z"])
			groupe.rotation_degrees.y = float(p["rot"])   # une maison en biais : tout son groupe est tourné
			maisons[cle] = groupe
		var etage := _poser(p, maisons[cle], "Etage")
		var l := float(p["reglages"]["largeur"]) * 0.5
		var d := float(p["reglages"]["profondeur"]) * 0.5
		etages.append({"noeud": etage, "groupe": maisons[cle], "bas": float(p["y"]), "haut": float(p["y"]) + float(p["reglages"]["hauteur"]),
				"zone": Rect2(-l, -d, l * 2.0, d * 2.0), "centre": Vector2(p["x"], p["z"]), "angle": deg_to_rad(float(p["rot"]))})

	# 2. Tout le reste.
	var gardes := _noeud("Gardes", decor)
	var passants := _noeud("Passants", decor)
	var murets := _noeud("Murets", decor)
	var facades := _noeud("Facades", decor)
	var cachettes := _noeud("Cachettes", decor)
	var dessous := _noeud("SousLaVille", decor)
	var groupes := {}   # des objets rangés à part, par exemple « Couvertures »
	for p in pieces:
		var type := String(p["piece"])
		if type == "batiment" and bool(p["reglages"].get("maison_creuse", false)):
			continue
		var parent: Node3D = decor
		if type == "garde":
			parent = gardes
		elif type == "pnj":
			parent = passants
		elif type == "muret":
			parent = murets
		elif type == "coffre":
			parent = cachettes
		elif SOUS_SOL.has(type) and p["reglages"].has("groupe"):
			var nom_groupe := String(p["reglages"]["groupe"]).validate_node_name()
			if not groupes.has(nom_groupe):
				groupes[nom_groupe] = _noeud(nom_groupe, decor)
			parent = groupes[nom_groupe]
		elif SOUS_SOL.has(type):
			parent = dessous
		elif type == "colonne":
			parent = facades
		elif type in SUR_FACADE:
			var derriere: Dictionary = (p as Dictionary).duplicate()
			var recul := float(p["reglages"]["profondeur"]) * 0.5 + 0.5
			derriere["x"] = float(p["x"]) + sin(deg_to_rad(float(p["rot"]))) * recul
			derriere["z"] = float(p["z"]) + cos(deg_to_rad(float(p["rot"]))) * recul
			var maison: Dictionary = _etage_de(etages, derriere)
			parent = facades if maison.is_empty() else maison["groupe"]
		elif type in DANS_MAISON or type in SUR_ETAGE or type == "toit":
			var etage := _etage_de(etages, p)
			if not etage.is_empty():
				parent = etage["noeud"] if type in SUR_ETAGE else etage["groupe"]
		_poser(p, parent)
	for vide in [gardes, passants, murets, facades, cachettes, dessous]:
		if vide.get_child_count() == 0:
			decor.remove_child(vide)
			vide.free()
	for noeud in _editables:
		_racine.set_editable_instance(noeud, true)
	return _racine


# L'étage d'une maison qui contient cette pièce. Un toit appartient à la maison sur laquelle il est posé.
func _etage_de(etages: Array, p: Dictionary) -> Dictionary:
	var point := Vector2(p["x"], p["z"])
	var y := float(p["y"])
	for e in etages:
		# Le point, vu depuis la maison (elle peut être tournée).
		var ecart := point - (e["centre"] as Vector2)
		var a := float(e["angle"])
		var dedans := Vector2(ecart.x * cos(a) - ecart.y * sin(a), ecart.x * sin(a) + ecart.y * cos(a))
		if not (e["zone"] as Rect2).has_point(dedans):
			continue
		if p["piece"] == "toit":
			if absf(y - float(e["haut"])) < 0.05:
				return e
		elif y > float(e["bas"]) - 0.05 and y < float(e["haut"]) - 0.05:
			return e
	return {}


# Lumière, ciel, horloge, joueur et carte de marche : comme dans ville_blocking.
func _ajouter_base(donnees: Dictionary) -> void:
	var lumiere := DirectionalLight3D.new()
	lumiere.name = "Lumiere"
	lumiere.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	lumiere.position.y = 5.0
	_adopter(lumiere, _racine)
	var monde := WorldEnvironment.new()
	monde.name = "Environnement"
	var ciel := Environment.new()
	ciel.background_mode = Environment.BG_COLOR
	ciel.background_color = Color(0.05, 0.05, 0.07)
	ciel.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ciel.ambient_light_color = Color(0.75, 0.78, 0.9)
	ciel.ambient_light_energy = 0.6
	monde.environment = ciel
	_adopter(monde, _racine)
	for nom in ["Horloge", "Navigation"]:
		var noeud := Node.new()
		noeud.name = nom
		noeud.set_script(load("res://scripts/horloge.gd" if nom == "Horloge" else "res://scripts/navigation_niveau.gd"))
		_adopter(noeud, _racine)
	# Sous la ville, il fait sombre et les lampes éclairent.
	if donnees.get("sous_sol") is Array and not (donnees["sous_sol"] as Array).is_empty():
		var sous_sol := Node.new()
		sous_sol.name = "SousSol"
		sous_sol.set_script(load("res://scripts/sous_sol.gd"))
		sous_sol.set("volumes", PackedFloat32Array(donnees["sous_sol"]))
		_adopter(sous_sol, _racine)
	var joueur := (load("res://scenes/joueur.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	joueur.name = "Joueur"
	var arrivee: Dictionary = donnees.get("arrivee", {"x": 0.0, "y": 5.0, "z": 0.0})
	joueur.position = Vector3(arrivee["x"], float(arrivee["y"]) + 0.92, arrivee["z"])
	joueur.rotation.y = _regard_de_depart(donnees["pieces"], Vector2(joueur.position.x, joueur.position.z))
	_adopter(joueur, _racine)


# Le joueur regarde du côté le plus dégagé en direction du quartier, pas le nez contre un mur.
func _regard_de_depart(pieces: Array, depart: Vector2) -> float:
	var murs: Array[Rect2] = []
	for p in pieces:
		if p["piece"] == "batiment":
			var taille := Vector2(p["reglages"].get("largeur", 4.0), p["reglages"].get("profondeur", 4.0))
			murs.append(Rect2(Vector2(p["x"], p["z"]) - taille * 0.5, taille))
	var vers_centre := atan2(depart.x, depart.y)
	var meilleur := vers_centre
	var note_max := -1.0
	for i in range(-5, 6):
		var angle := vers_centre + i * deg_to_rad(15.0)
		var pas := Vector2(-sin(angle), -cos(angle))
		var libre := 0.0
		while libre < 60.0 and not murs.any(func(m: Rect2) -> bool: return m.has_point(depart + pas * (libre + 1.0))):
			libre += 1.0
		var note := libre - absf(i) * 0.5
		if note > note_max:
			note_max = note
			meilleur = angle
	return meilleur


func _noeud(nom: String, parent: Node) -> Node3D:
	var noeud := Node3D.new()
	noeud.name = nom
	_adopter(noeud, parent)
	return noeud


func _adopter(noeud: Node, parent: Node) -> void:
	parent.add_child(noeud)
	noeud.owner = _racine


func _poser(p: Dictionary, parent: Node3D, nom_voulu := "") -> Node3D:
	var type := String(p["piece"])
	var reglages: Dictionary = p["reglages"]
	var noeud: Node3D
	var nom: String = nom_voulu if nom_voulu != "" else String(NOMS.get(type, "Piece"))
	if type == "meuble":
		noeud = StaticBody3D.new()
		noeud.set_script(load("res://scripts/meuble.gd"))
		nom = NOMS_MEUBLES[clampi(int(reglages.get("type_meuble", 0)), 0, 3)]
	elif type == "butin":
		noeud = Area3D.new()
		noeud.set_script(load("res://scripts/butin.gd"))
	elif type == "receleur":
		noeud = Area3D.new()
		noeud.set_script(load("res://scripts/receleur.gd"))
	elif SOUS_SOL.has(type):
		noeud = StaticBody3D.new() if type == "objet_bas" else Node3D.new()
		noeud.set_script(load(SOUS_SOL[type][0]))
		nom = String(reglages.get("nom", SOUS_SOL[type][1])).validate_node_name()
	elif SCENES.has(type):
		noeud = (load(SCENES[type]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	else:
		push_warning("Import : pièce inconnue, ignorée : " + type)
		return null
	_compteurs[nom] = int(_compteurs.get(nom, 0)) + 1
	noeud.name = nom + str(_compteurs[nom])
	# Position et rotation données dans le monde, à ramener dans le repère du parent (qui peut être tourné).
	var repere := Transform3D.IDENTITY
	var n: Node = parent
	while n != null and n != _racine:
		if n is Node3D:
			repere = (n as Node3D).transform * repere
		n = n.get_parent()
	var voulu := Transform3D(Basis(Vector3.UP, deg_to_rad(float(p["rot"]))), Vector3(p["x"], p["y"], p["z"]))
	var local := repere.affine_inverse() * voulu
	noeud.position = local.origin.snapped(Vector3.ONE * 0.001)
	noeud.rotation_degrees.y = snappedf(rad_to_deg(local.basis.get_euler().y), 0.01)
	match type:
		"meuble":
			_regler_meuble(noeud, reglages)
		"garde", "pnj":
			pass
		_:
			for cle in reglages:
				if (cle == "nom" or cle == "groupe") and SOUS_SOL.has(type):
					continue
				noeud.set(cle, _valeur(noeud, cle, reglages[cle]))
			if type == "passage":
				noeud.set("creuse_les_blocs", true)
			elif type == "escalier_maison" and not reglages.has("palier"):   # ancien fichier, sans palier
				var marche := float(noeud.get("hauteur_marche"))
				var longueur := roundi(float(reglages["hauteur"]) / marche) * float(noeud.get("profondeur_marche"))
				noeud.set("hauteur", float(reglages["hauteur"]) + DALLE)
				noeud.set("profondeur_marche", longueur / roundi(float(noeud.get("hauteur")) / marche))   # même place au sol
	_adopter(noeud, parent)
	if type == "garde" or type == "pnj":
		_regler_personnage(noeud, reglages)
	nombre += 1
	return noeud


# Le fichier ne connaît que des nombres à virgule : on remet en entier ce qui doit l'être.
func _valeur(noeud: Node, cle: String, valeur: Variant) -> Variant:
	if valeur is float and typeof(noeud.get(cle)) == TYPE_INT:
		return int(valeur)
	if valeur is String and typeof(noeud.get(cle)) == TYPE_COLOR:
		return Color.from_string(valeur, Color.GRAY)
	if valeur is Array and typeof(noeud.get(cle)) == TYPE_PACKED_FLOAT32_ARRAY:
		return PackedFloat32Array(valeur)
	if valeur is Array and typeof(noeud.get(cle)) == TYPE_PACKED_INT32_ARRAY:
		return PackedInt32Array(valeur)
	if valeur is Array and typeof(noeud.get(cle)) == TYPE_PACKED_STRING_ARRAY:
		return PackedStringArray(valeur)
	return valeur


func _regler_meuble(noeud: Node3D, reglages: Dictionary) -> void:
	noeud.set("type_meuble", int(reglages.get("type_meuble", 0)))
	noeud.set("poser_au_sol", true)
	var lot: Array[LigneButin] = []
	for l in reglages.get("lot", []):
		var ligne := LigneButin.new()
		if l.has("argent"):
			ligne.argent = int(l["argent"])
		else:
			ligne.nom = l["nom"]
			ligne.categorie = l["categorie"]
			ligne.rarete = int(l["rarete"])
		lot.append(ligne)
	noeud.set("lot", lot)


# La maison où il habite : celle dont les murs l'entourent.
func _regler_logis(noeud: Node3D) -> void:
	noeud.set("donne_l_alerte", true)
	for p in _pieces_lues:
		var r: Dictionary = p.get("reglages", {})
		if p["piece"] != "batiment" or not r.get("maison_creuse", false):
			continue
		var angle := deg_to_rad(float(p.get("rot", 0.0)))
		var centre := Vector3(p["x"], p["y"], p["z"])
		var local := (noeud.position - centre).rotated(Vector3.UP, -angle)
		if absf(local.x) < float(r["largeur"]) * 0.5 and absf(local.z) < float(r["profondeur"]) * 0.5 \
				and local.y > 0.0 and local.y < float(r["hauteur"]):
			noeud.set("logis_centre", centre)
			noeud.set("logis_taille", Vector2(r["largeur"], r["profondeur"]))
			noeud.set("logis_angle", angle)
			return


func _regler_personnage(noeud: Node3D, reglages: Dictionary) -> void:
	if reglages.has("apparence"):
		noeud.set("apparence", int(reglages["apparence"]))
	if reglages.has("nom_pnj"):
		noeud.set("nom_pnj", reglages["nom_pnj"])
		noeud.set("repliques", reglages.get("repliques", ""))
		# Un habitant (il fait des pauses chez lui) : s'il surprend le joueur dans son logis, il crie et va chercher un garde.
		if reglages.has("ronde") and reglages["ronde"].has("pause"):
			_regler_logis(noeud)
	if reglages.has("poche"):
		var poche: Dictionary = reglages["poche"]
		if poche.has("argent"):
			noeud.set("butin", POCHE_ARGENT)
			noeud.set("butin_argent", int(poche["argent"]))
		else:
			noeud.set("butin", POCHE_BUTIN)
			noeud.set("butin_nom", poche["nom"])
			noeud.set("butin_categorie", poche["categorie"])
			noeud.set("butin_rarete", int(poche["rarete"]))
	if not reglages.has("ronde"):
		return
	# La ronde : le point « Poste » du garde devient une patrouille. L'étape A est sa place de départ.
	var point: PointRoutine = null
	for enfant in noeud.get_children():
		if enfant is PointRoutine:
			point = enfant as PointRoutine
			break
	if point == null:
		return
	_editables.append(noeud)
	point.comportement = PointRoutine.Comportement.PATROUILLE
	point.boucle = bool(reglages["ronde"]["boucle"])
	# Dans les maisons : combien de temps il s'arrête, et de quel côté il regarde à chaque étape.
	var regards: Array = reglages["ronde"].get("regards", [])
	if reglages["ronde"].has("pause"):
		point.pause_patrouille = float(reglages["ronde"]["pause"])
	if not regards.is_empty() and regards[0] != null:
		point.rotation.y = deg_to_rad(float(regards[0])) - noeud.rotation.y
		point.regarder_fleche_patrouille = true
	var inverse := (noeud.transform * point.transform).affine_inverse()
	var etapes: Array = reglages["ronde"]["etapes"]
	for i in range(1, etapes.size()):
		var etape := EtapePatrouille.new()
		etape.name = "Etape" + str(i)
		etape.position = inverse * (Vector3(etapes[i][0], etapes[i][1], etapes[i][2]) + Vector3.UP * 0.05)
		if reglages["ronde"].has("pause"):
			etape.pause = float(reglages["ronde"]["pause"])
		if i < regards.size() and regards[i] != null:
			etape.regarder_dans_le_sens_de_la_fleche = true
			etape.basis = inverse.basis * Basis(Vector3.UP, deg_to_rad(float(regards[i])))
		_adopter(etape, point)
	# La nuit, il va dormir : un deuxième point, à son heure.
	if reglages["ronde"].has("nuit"):
		var nuit: Dictionary = reglages["ronde"]["nuit"]
		point.heure = float(nuit["fin"])
		var lit := PointRoutine.new()
		lit.name = "Nuit"
		lit.heure = float(nuit["debut"])
		lit.comportement = PointRoutine.Comportement.SOMMEIL
		lit.position = noeud.transform.affine_inverse() * (Vector3(nuit["p"][0], nuit["p"][1], nuit["p"][2]) + Vector3.UP * 0.05)
		lit.rotation.y = deg_to_rad(float(nuit["rot"])) - noeud.rotation.y
		_adopter(lit, noeud)
