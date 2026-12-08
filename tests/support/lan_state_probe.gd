extends "res://scripts/multiplayer/lan_game.gd"

## Test-only transport stub; the production _sync_state logic is unchanged.
## Loaded after SceneTree initialization so project autoloads are available.
func _ready() -> void:
	pass


func _exit_tree() -> void:
	pass


func _is_partner(_sender: int) -> bool:
	return true
