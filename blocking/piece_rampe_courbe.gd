@tool
extends "res://blocking/piece_base.gd"

# Rue courbe en pente : un ruban plein qui tourne et qui monte. Créée par « Importer un quartier », pas à la main :
# le tracé vient du générateur web. On peut la déplacer, la tourner, la copier et la supprimer comme les autres pièces.

# Ce que la rue descend sous sa base, pour rester pleine même là où elle est au ras du sol.
const ENFONCE := 0.3

## Le tracé, tranche par tranche : bord gauche (x, z), bord droit (x, z), hauteur. Donné par le générateur.
@export var bords := PackedFloat32Array():
	set(valeur):
		bords = valeur
		_reconstruire()


func _empreinte() -> Vector2:
	var t := Vector2.ONE
	for i in range(0, bords.size() - 4, 5):
		t = t.max(Vector2(maxf(absf(bords[i]), absf(bords[i + 2])), maxf(absf(bords[i + 1]), absf(bords[i + 3]))) * 2.0)
	return t


func _construire() -> void:
	var n := bords.size() / 5
	if n < 2:
		return
	var haut_g: Array[Vector3] = []
	var haut_d: Array[Vector3] = []
	for i in n:
		var y := maxf(0.0, bords[i * 5 + 4])
		haut_g.append(Vector3(bords[i * 5], y, bords[i * 5 + 1]))
		haut_d.append(Vector3(bords[i * 5 + 2], y, bords[i * 5 + 3]))
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	outil.set_smooth_group(-1)
	for i in n - 1:
		var a := haut_g[i]
		var b := haut_d[i]
		var c := haut_d[i + 1]
		var d := haut_g[i + 1]
		_face(outil, a, d, c, b)                           # dessus
		_face(outil, _bas(b), _bas(c), _bas(d), _bas(a))   # dessous
		_face(outil, a, _bas(a), _bas(d), d)               # côté gauche
		_face(outil, b, c, _bas(c), _bas(b))               # côté droit
	_face(outil, haut_g[0], haut_d[0], _bas(haut_d[0]), _bas(haut_g[0]))
	_face(outil, haut_g[n - 1], _bas(haut_g[n - 1]), _bas(haut_d[n - 1]), haut_d[n - 1])
	outil.generate_normals()
	var forme := CSGMesh3D.new()
	forme.name = "RueCourbe"
	forme.use_collision = true
	forme.mesh = outil.commit()
	forme.material = MAT_FACILE
	_formes.add_child(forme)


func _bas(p: Vector3) -> Vector3:
	return Vector3(p.x, -ENFONCE, p.z)


func _face(outil: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]:
		outil.add_vertex(p)
