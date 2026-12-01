@tool
extends EditorNode3DGizmoPlugin

# Un cadre jaune autour de chaque objet physique avec un script (levier, bouton, coffre, note,
# equipement, porte, ennemi...). Il sert aussi de zone de clic dans la vue 3D.

const TAILLE_MINI := 0.4


func _init() -> void:
    create_material("cadre", Color(1.0, 0.85, 0.2, 0.7))


func _get_gizmo_name() -> String:
    return "Selection"


func _has_gizmo(node: Node3D) -> bool:
    return node is CollisionObject3D and node.get_script() != null


func _redraw(gizmo: EditorNode3DGizmo) -> void:
    gizmo.clear()
    var noeud := gizmo.get_node_3d()
    var zone := AABB()
    var trouve := false
    for enfant in noeud.get_children():
        var forme := enfant as CollisionShape3D
        if forme == null or forme.shape == null:
            continue
        var maillage: Mesh = forme.shape.get_debug_mesh()
        if maillage == null:
            continue
        var boite: AABB = forme.transform * maillage.get_aabb()
        zone = boite if not trouve else zone.merge(boite)
        trouve = true
    if not trouve:
        zone = AABB(Vector3(-0.3, -0.3, -0.3), Vector3(0.6, 0.6, 0.6))
        # Les formes sont peut-etre construites juste apres : on redessine une fois.
        if not noeud.has_meta(&"_cadre_retente"):
            noeud.set_meta(&"_cadre_retente", true)
            noeud.call_deferred(&"update_gizmos")
    var taille := Vector3(maxf(zone.size.x, TAILLE_MINI), maxf(zone.size.y, TAILLE_MINI), maxf(zone.size.z, TAILLE_MINI))
    var centre := zone.get_center()
    zone = AABB(centre - taille / 2.0, taille)

    var p := PackedVector3Array()
    for i in 12:
        var a := zone.get_endpoint(_ARETES[i][0])
        var b := zone.get_endpoint(_ARETES[i][1])
        p.append(a)
        p.append(b)
    gizmo.add_lines(p, get_material("cadre", gizmo))

    var boite_mesh := BoxMesh.new()
    boite_mesh.size = taille
    var faces := boite_mesh.get_faces()
    for i in faces.size():
        faces[i] += centre
    var triangles := TriangleMesh.new()
    triangles.create_from_faces(faces)
    gizmo.add_collision_triangles(triangles)


const _ARETES := [
    [0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3],
    [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7],
]
