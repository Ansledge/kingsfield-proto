@tool
extends EditorPlugin

# Ajoute un cadre cliquable autour des objets physiques construits par script.

var _gizmo: EditorNode3DGizmoPlugin


func _enter_tree() -> void:
    _gizmo = preload("res://addons/selection_3d/gizmo_selection.gd").new()
    add_node_3d_gizmo_plugin(_gizmo)


func _exit_tree() -> void:
    remove_node_3d_gizmo_plugin(_gizmo)
