extends RefCounted

# Lit un fichier de conversation (un simple fichier texte) et le transforme en données pour le dialogue.
# Le format est décrit dans le document de projet « dialogues-spec » et illustré par res://dialogues/aldric.txt.

const TONS := {
	"cooperatif": "cooperatif", "empathique": "cooperatif",
	"transactionnel": "transactionnel", "rationnel": "transactionnel",
	"coercitif": "coercitif", "agressif": "coercitif",
	"trompeur": "trompeur", "manipulateur": "trompeur",
	"neutre": "neutre", "investigateur": "neutre",
}

const COULEURS_TONS := {
	"cooperatif": Color(0.35, 0.72, 0.45),
	"transactionnel": Color(0.35, 0.55, 0.88),
	"coercitif": Color(0.85, 0.3, 0.3),
	"trompeur": Color(0.7, 0.42, 0.85),
	"neutre": Color(0.72, 0.72, 0.75),
}

const NOMS_TONS := {
	"cooperatif": "Coopératif",
	"transactionnel": "Transactionnel",
	"coercitif": "Coercitif",
	"trompeur": "Trompeur",
	"neutre": "Neutre",
}


# Minuscules, sans accents ni espaces autour : « Coopératif » devient « cooperatif ».
static func _simple(texte: String) -> String:
	var t := texte.strip_edges().to_lower()
	for paire in [["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["à", "a"], ["â", "a"], ["î", "i"], ["ï", "i"], ["ô", "o"], ["û", "u"], ["ù", "u"], ["ç", "c"]]:
		t = t.replace(paire[0], paire[1])
	return t


# Lit le fichier des profils (res://dialogues/profils.txt) : pour chaque statut, probité ou trait, des bonus et malus par ton.
# Une ligne : « statut noble: coercitif -2, transactionnel +1 ». Résultat : {"statut": {"noble": {"coercitif": -2, ...}}, ...}
static func charger_profils(chemin: String) -> Dictionary:
	var profils := {"statut": {}, "probite": {}, "trait": {}}
	var fichier := FileAccess.open(chemin, FileAccess.READ)
	if fichier == null:
		push_warning("Profils introuvables : %s" % chemin)
		return profils
	var numero_ligne := 0
	for brute in fichier.get_as_text().replace("\r", "").split("\n"):
		numero_ligne += 1
		var ligne: String = brute.strip_edges()
		if ligne == "" or ligne.begins_with("#"):
			continue
		var deux_points := ligne.find(":")
		var debut := _simple(ligne.substr(0, deux_points)) if deux_points >= 0 else ""
		var espace := debut.find(" ")
		var categorie := debut.substr(0, espace) if espace >= 0 else ""
		if deux_points < 0 or not profils.has(categorie):
			push_warning("%s, ligne %d : attendu « statut, probite ou trait » puis un nom, puis « : »." % [chemin, numero_ligne])
			continue
		var nom := debut.substr(espace + 1).strip_edges()
		var bonus := {}
		for morceau in ligne.substr(deux_points + 1).split(","):
			var mots := _simple(morceau).split(" ", false)
			if mots.size() != 2 or not NOMS_TONS.has(String(TONS.get(mots[0], ""))):
				push_warning("%s, ligne %d : « %s » n'est pas un ton suivi d'un nombre." % [chemin, numero_ligne, morceau.strip_edges()])
				continue
			bonus[TONS[mots[0]]] = int(mots[1])
		(profils[categorie] as Dictionary)[nom] = bonus
	return profils


static func charger(chemin: String) -> Dictionary:
	var fichier := FileAccess.open(chemin, FileAccess.READ)
	if fichier == null:
		push_warning("Conversation introuvable : %s" % chemin)
		return {}
	var texte := fichier.get_as_text()
	var donnees := {
		"nom": "", "statut": "", "probite": "", "trait": "", "patience": 3,
		"accueil": "", "pensee": "", "au_revoir": "", "themes": [],
	}
	var theme: Dictionary = {}
	var tour: Dictionary = {}
	var numero_ligne := 0
	for brute in texte.replace("\r", "").split("\n"):
		numero_ligne += 1
		var ligne: String = brute.strip_edges()
		if ligne == "" or ligne.begins_with("#"):
			continue
		var deux_points := ligne.find(":")
		if deux_points < 0:
			push_warning("%s, ligne %d : il manque un « : »." % [chemin, numero_ligne])
			continue
		var cle := _simple(ligne.substr(0, deux_points))
		var reste := ligne.substr(deux_points + 1).strip_edges()
		if cle == "theme":
			theme = {"titre": reste, "refus": "", "tours": {}, "premier": "", "recompense": {}}
			(donnees["themes"] as Array).append(theme)
			tour = {}
		elif cle.begins_with("tour "):
			if theme.is_empty():
				push_warning("%s, ligne %d : un TOUR doit venir après un THEME." % [chemin, numero_ligne])
				continue
			var numero := cle.substr(5).strip_edges()
			tour = {"texte": reste, "reponses": [], "pensee": ""}
			theme["tours"][numero] = tour
			if theme["premier"] == "":
				theme["premier"] = numero
		elif cle == "refus" and not theme.is_empty():
			theme["refus"] = reste
		elif cle == "recompense" and not theme.is_empty():
			var coupe := reste.find(":")
			if coupe < 0:
				theme["recompense"] = {"type": "information", "texte": reste}
			else:
				theme["recompense"] = {"type": _simple(reste.substr(0, coupe)), "texte": reste.substr(coupe + 1).strip_edges()}
		elif cle == "pensee" and not tour.is_empty():
			tour["pensee"] = reste
		elif cle == "reussite" or cle == "echec":
			if tour.is_empty() or (tour["reponses"] as Array).is_empty():
				push_warning("%s, ligne %d : REUSSITE et ECHEC doivent venir sous une réponse." % [chemin, numero_ligne])
				continue
			((tour["reponses"] as Array).back() as Dictionary)[cle] = reste
		elif TONS.has(cle.trim_suffix("+")):
			# Un « + » après le ton (« coercitif+: ... ») = réponse réservée : elle n'apparaît que si une pièce débloque ce ton.
			var reservee := cle.ends_with("+")
			cle = cle.trim_suffix("+")
			if tour.is_empty():
				push_warning("%s, ligne %d : une réponse doit venir après un TOUR." % [chemin, numero_ligne])
				continue
			var fleche := reste.rfind("->")
			var texte_reponse := reste
			var cible := "fin"
			if fleche >= 0:
				texte_reponse = reste.substr(0, fleche).strip_edges()
				cible = _simple(reste.substr(fleche + 2))
			else:
				push_warning("%s, ligne %d : il manque « -> » (suite de la réponse)." % [chemin, numero_ligne])
			var numero_cible := ""
			if cible.begins_with("tour"):
				numero_cible = cible.substr(4).strip_edges()
				cible = "tour"
			elif cible != "fin" and cible != "echec":
				push_warning("%s, ligne %d : la suite doit être TOUR n, FIN ou ECHEC." % [chemin, numero_ligne])
				cible = "fin"
			(tour["reponses"] as Array).append({"ton": TONS[cle], "texte": texte_reponse, "cible": cible, "tour": numero_cible, "reussite": "", "echec": "", "reservee": reservee})
		elif theme.is_empty():
			match cle.replace(" ", ""):
				"nom":
					donnees["nom"] = reste
				"statut":
					donnees["statut"] = _simple(reste)
				"probite":
					donnees["probite"] = _simple(reste)
				"trait":
					donnees["trait"] = _simple(reste)
				"patience":
					donnees["patience"] = int(reste)
				"accueil":
					donnees["accueil"] = reste
				"pensee":
					donnees["pensee"] = reste
				"aurevoir":
					donnees["au_revoir"] = reste
				_:
					push_warning("%s, ligne %d : « %s » n'est pas reconnu." % [chemin, numero_ligne, ligne.substr(0, deux_points)])
		else:
			push_warning("%s, ligne %d : « %s » n'est pas reconnu." % [chemin, numero_ligne, ligne.substr(0, deux_points)])
	return donnees
