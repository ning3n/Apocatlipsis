class_name GameUI
extends CanvasLayer

# ==============================================================================
# ONREADY NODES
# ==============================================================================
@onready var barra_vida: ProgressBar = $BarraVida

# ==============================================================================
# ENGINE METHODS
# ==============================================================================
func _process(_delta: float) -> void:
	_actualizar_interfaz()

# ==============================================================================
# UI LOGIC
# ==============================================================================
func _actualizar_interfaz() -> void:
	var nodo_jugador = get_node_or_null("../Player")
	if nodo_jugador and nodo_jugador.has_method("obtener_vida_actual"):
		# Espacio reservado para futuras actualizaciones de UI en tiempo real
		pass
