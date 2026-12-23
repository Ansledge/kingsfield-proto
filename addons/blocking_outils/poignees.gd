@tool
extends EditorNode3DGizmoPlugin

# Poignées sur les faces des blocs (bâtiment, caisse, dalle, plateau, mur, muret) : on attrape une face et on tire.
# La face opposée reste fixe. La taille se cale sur le pas d'aimantation (touche G). Annulable avec Ctrl+Z.
# Les blocs donnent leur taille avec taille_poignees() et la reçoivent avec fixer_taille_poignees().
# Poignées : 0 = côté +X, 1 = côté -X, 2 = dessus, 4 = côté +Z, 5 = côté -Z (pas de poignée sous le bloc).

var editeur: EditorPlugin
var _departs := {}   # nœud -> [taille de départ, transformation de départ]


func _init() -> void:
	create_handle_material("poignees")


func _has_gizmo(noeud: Node3D) -> bool:
	return noeud.has_method("taille_poignees") and noeud.has_method("fixer_taille_poignees")


func _get_gizmo_name() -> String:
	return "PoigneesBloc"


func _get_handle_name(_gizmo: EditorNode3DGizmo, id: int, _secondaire: bool) -> String:
	return ["Longueur (+X)", "Longueur (-X)", "Hauteur", "", "Profondeur (+Z)", "Profondeur (-Z)"][id]


# Les centres des faces, dans le repère du bloc (l'origine est le centre de la base).
static func positions_locales(taille: Vector3) -> Array:
	return [
		Vector3(taille.x * 0.5, taille.y * 0.5, 0.0),
		Vector3(-taille.x * 0.5, taille.y * 0.5, 0.0),
		Vector3(0.0, taille.y, 0.0),
		Vector3.ZERO,
		Vector3(0.0, taille.y * 0.5, taille.z * 0.5),
		Vector3(0.0, taille.y * 0.5, -taille.z * 0.5),
	]


# Une pièce peut avoir son milieu à côté de son origine (escalier avec palier).
static func centre_de(noeud: Node3D) -> Vector3:
	return noeud.call("centre_poignees") if noeud.has_method("centre_poignees") else Vector3.ZERO


static func ids_poignees() -> PackedInt32Array:
	return PackedInt32Array([0, 1, 2, 4, 5])


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var noeud := gizmo.get_node_3d()
	if noeud == null or not noeud.has_method("taille_poignees"):
		return
	var positions := positions_locales(noeud.call("taille_poignees"))
	var points := PackedVector3Array()
	for id in ids_poignees():
		points.append(positions[id] + centre_de(noeud))
	gizmo.add_handles(points, get_material("poignees", gizmo), ids_poignees())


func _get_handle_value(gizmo: EditorNode3DGizmo, _id: int, _secondaire: bool) -> Variant:
	var noeud := gizmo.get_node_3d()
	var maintenant := Time.get_ticks_msec()
	# Godot rappelle cette fonction à chaque mouvement : on garde le vrai départ du geste jusqu'à sa fin (relâchement).
	if _departs.has(noeud) and maintenant - int(_departs[noeud][2]) < 3000:
		_departs[noeud][2] = maintenant
		editeur.call("_noter_poses", noeud)
		return _departs[noeud][0]
	_departs[noeud] = [noeud.call("taille_poignees"), noeud.global_transform, maintenant, centre_de(noeud)]
	editeur.call("_noter_poses", noeud)
	return noeud.call("taille_poignees")


func _set_handle(gizmo: EditorNode3DGizmo, id: int, _secondaire: bool, camera: Camera3D, ecran: Vector2) -> void:
	var noeud := gizmo.get_node_3d()
	if not _departs.has(noeud):
		return
	_departs[noeud][2] = Time.get_ticks_msec()
	var taille0: Vector3 = _departs[noeud][0]
	var t0: Transform3D = _departs[noeud][1]
	var axe := 0
	var signe := 1.0
	match id:
		0: axe = 0
		1:
			axe = 0
			signe = -1.0
		2: axe = 1
		4: axe = 2
		5:
			axe = 2
			signe = -1.0
		_: return
	var base := t0.basis.orthonormalized()
	var direction: Vector3 = base[axe] * signe
	var depart: Vector3 = t0.origin + base * ((positions_locales(taille0)[id] as Vector3) + (_departs[noeud][3] as Vector3))
	# Point de l'axe de la poignée le plus proche du rayon de la souris.
	var origine_rayon := camera.project_ray_origin(ecran)
	var rayon := camera.project_ray_normal(ecran)
	var b := direction.dot(rayon)
	var d := direction.dot(depart - origine_rayon)
	var e := rayon.dot(depart - origine_rayon)
	var denominateur := 1.0 - b * b
	if absf(denominateur) < 0.0001:
		return
	var decalage := (b * e - d) / denominateur
	var pas := float(Engine.get_meta("blocking_pas", 0.5))
	var pas_x := pas if pas > 0.0 else 0.01
	var minimum := maxf(pas_x, 0.25)
	var ancienne := taille0[axe]
	var nouvelle := maxf(minimum, snappedf(ancienne + decalage, pas_x))
	var ecart := nouvelle - ancienne
	var taille := taille0
	taille[axe] = nouvelle
	# La face opposée reste fixe : le bloc se décale de la moitié de l'écart (côtés), ou pas du tout (dessus).
	var deplacement := Vector3.ZERO
	if axe != 1:
		deplacement = direction * ecart * 0.5
	# Rien n'a changé depuis le dernier mouvement de souris (la taille se cale sur la grille) : on ne reconstruit pas.
	var position_voulue := t0.origin + deplacement
	if taille.is_equal_approx(noeud.call("taille_poignees")) and noeud.global_position.is_equal_approx(position_voulue):
		return
	if noeud.has_method("fixer_taille_poignees_en_lot"):
		noeud.call("fixer_taille_poignees_en_lot", taille)
	else:
		noeud.call("fixer_taille_poignees", taille)
	noeud.global_position = position_voulue
	noeud.update_gizmos()
	if axe == 1:
		editeur.call("_suivre_direct", noeud)


func _commit_handle(gizmo: EditorNode3DGizmo, _id: int, _secondaire: bool, _restaurer: Variant, annule: bool) -> void:
	var noeud := gizmo.get_node_3d()
	if not _departs.has(noeud):
		return
	var taille0: Vector3 = _departs[noeud][0]
	var t0: Transform3D = _departs[noeud][1]
	_departs.erase(noeud)
	if annule:
		noeud.call("fixer_taille_poignees", taille0)
		noeud.global_transform = t0
		noeud.update_gizmos()
		editeur.call("_annuler_suivi", noeud)
		return
	var taille1: Vector3 = noeud.call("taille_poignees")
	var position1: Vector3 = noeud.global_position
	if taille1.is_equal_approx(taille0) and position1.is_equal_approx(t0.origin):
		return
	editeur.call("_enregistrer_etirement", noeud, taille0, t0.origin, taille1, position1)
