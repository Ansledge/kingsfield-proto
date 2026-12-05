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
			tour = {"texte": reste, "reponses": []}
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
		elif TONS.has(cle):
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
			(tour["reponses"] as Array).append({"ton": TONS[cle], "texte": texte_reponse, "cible": cible, "tour": numero_cible})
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
