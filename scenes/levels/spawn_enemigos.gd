class_name SpawnEnemigos
extends Node2D

# ==============================================================================
# EXPORTS
# ==============================================================================
@export var escena_enemigo: PackedScene
@export var max_enemigos: int = 5

# ==============================================================================
# ONREADY NODES
# ==============================================================================
@onready var spawn_points_container: Node2D = $SpawnPoints
@onready var spawn_timer: Timer = $SpawnTimer

# ==============================================================================
# ENGINE METHODS
# ==============================================================================
func _ready() -> void:
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

# ==============================================================================
# SPAWN LOGIC
# ==============================================================================
func _on_spawn_timer_timeout() -> void:
	if escena_enemigo == null:
		return

	if _contar_enemigos_activos() >= max_enemigos:
		return

	var markers: Array[Marker2D] = _obtener_markers()
	if markers.is_empty():
		return

	var marker_elegido: Marker2D = markers.pick_random()
	var enemigo = escena_enemigo.instantiate()
	enemigo.global_position = marker_elegido.global_position

	if "modo" in enemigo:
		if randf() < 0.7:
			enemigo.modo = enemigo.ModoComportamiento.PERSEGUIR_SIEMPRE
		else:
			enemigo.modo = enemigo.ModoComportamiento.SOLO_IDLE
	get_parent().add_child(enemigo)

func _obtener_markers() -> Array[Marker2D]:
	var resultado: Array[Marker2D] = []
	for hijo in spawn_points_container.get_children():
		if hijo is Marker2D:
			resultado.append(hijo)
	return resultado

func _contar_enemigos_activos() -> int:
	return get_tree().get_nodes_in_group("enemigos").size()
