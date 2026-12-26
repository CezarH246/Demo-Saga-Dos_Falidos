@tool
extends EditorPlugin
## Registers the optional "VFX" autoload. The engine (maneki-vfx) has its own plugin and autoload
## "ManekiVfx"; enable both. Node types (VFXAttach, VFXMovePlayer...) are global classes.

const AUTOLOAD := "VFX"

func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD, "res://addons/godot_3d_vfx/runtime/vfx_server.gd")

func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD)
