class_name DummyEnemy
extends CharacterBody2D

# ==============================================================================
# EXPORTS
# ==============================================================================
@export var velocidad: float = 60.0
@export var rango_deteccion: float = 200.0
@export var vida_maxima: int = 50
@export var gravedad: float = 900.0

enum ModoComportamiento {
	PERSEGUIR_SIEMPRE,
	SOLO_IDLE
}

@export var modo: ModoComportamiento = ModoComportamiento.PERSEGUIR_SIEMPRE

# ==============================================================================
# VARIABLES
# ==============================================================================
var vida_actual: int
var objetivo: CharacterBody2D = null
var _mirando_izquierda: bool = false

# Estados de control
var esta_en_retroceso: bool = false
var esta_pausado: bool = false
var es_invulnerable: bool = false

# ==============================================================================
# ONREADY NODES
# ==============================================================================
@onready var hurtbox: Area2D = $Hurtbox
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

# ==============================================================================
# ENGINE METHODS
# ==============================================================================
func _ready() -> void:
	_inicializar_enemigo()
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING

func _physics_process(delta: float) -> void:
	if esta_en_retroceso:
		_manejar_fisicas_retroceso(delta)
		_actualizar_animacion_enemigo()
		return

	if esta_pausado:
		velocity.x = move_toward(velocity.x, 0.0, velocidad * 0.25)
		if not is_on_floor():
			velocity.y += gravedad * delta
		move_and_slide()
		_actualizar_animacion_enemigo()
		return

	_ejecutar_ia_persecucion()
	_actualizar_animacion_enemigo()

# ==============================================================================
# INITIALIZATION
# ==============================================================================
func _inicializar_enemigo() -> void:
	vida_actual = vida_maxima
	_establecer_orientacion(_mirando_izquierda)

	if hurtbox and not hurtbox.area_entered.is_connected(_on_hurtbox_area_entered):
		hurtbox.area_entered.connect(_on_hurtbox_area_entered)

	var jugadores = get_tree().get_nodes_in_group("jugador")
	if jugadores.size() > 0:
		objetivo = jugadores[0]

# ==============================================================================
# AI & MOVEMENT
# ==============================================================================
func _manejar_fisicas_retroceso(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravedad * delta
	move_and_slide()

func _ejecutar_ia_persecucion() -> void:
	var dt: float = get_physics_process_delta_time()

	if not is_on_floor():
		velocity.y += gravedad * dt

	if modo == ModoComportamiento.SOLO_IDLE:
		velocity.x = move_toward(velocity.x, 0.0, velocidad * 0.2)
		move_and_slide()
		return

	if objetivo != null and is_instance_valid(objetivo):
		var distancia_x: float = objetivo.global_position.x - global_position.x
		var debe_mirar_izq: bool = distancia_x < 0.0

		if abs(distancia_x) > 2.0:
			_establecer_orientacion(debe_mirar_izq)

		if abs(distancia_x) > 15.0:
			var dir_x: float = -1.0 if debe_mirar_izq else 1.0
			velocity.x = dir_x * velocidad
		else:
			velocity.x = move_toward(velocity.x, 0.0, velocidad * 0.2)
	else:
		velocity.x = move_toward(velocity.x, 0.0, velocidad * 0.2)

	move_and_slide()

func _establecer_orientacion(mirar_izquierda: bool) -> void:
	_mirando_izquierda = mirar_izquierda

	if anim_sprite:
		anim_sprite.flip_h = _mirando_izquierda

func _actualizar_animacion_enemigo() -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return

	var anim_objetivo: String = "run" if (is_on_floor() and abs(velocity.x) > 8.0) else "idle"
	if anim_sprite.sprite_frames.has_animation(anim_objetivo):
		if anim_sprite.animation != anim_objetivo or not anim_sprite.is_playing():
			anim_sprite.play(anim_objetivo)

# ==============================================================================
# DAMAGE & COMBAT
# ==============================================================================
func _on_hurtbox_area_entered(area: Area2D) -> void:
	if area.name == "HitboxAttack" and not es_invulnerable:
		var jugador = area.get_parent()
		var dano: int = 10

		if jugador.has_method("ejecutar_ataque") and jugador.contador_combo == 5:
			dano = 30
			print("💥 ¡RECIBIÓ IMPACTO DE GOLPE FUERTE! Daño: ", dano)
		else:
			print("🥊 ¡Recibió golpe normal! Daño: ", dano)

		recibir_dano(dano, jugador.global_position)

func recibir_dano(cantidad: int, posicion_jugador: Vector2) -> void:
	if modo == ModoComportamiento.SOLO_IDLE:
		modo = ModoComportamiento.PERSEGUIR_SIEMPRE

	vida_actual -= cantidad
	print("Vida del Enemigo: ", vida_actual, "/", vida_maxima)

	if vida_actual <= 0:
		print("☠️ ¡Enemigo Derrotado!")
		queue_free()
		return

	esta_en_retroceso = true

	var direccion_empuje: float = -1.0 if posicion_jugador.x > global_position.x else 1.0
	_establecer_orientacion(direccion_empuje < 0.0)

	velocity.x = direccion_empuje * 250.0
	velocity.y = -180.0
	move_and_slide()

	var timer_retroceso = get_tree().create_timer(0.2)
	timer_retroceso.timeout.connect(func(): esta_en_retroceso = false)

	activar_invulnerabilidad()

func activar_invulnerabilidad() -> void:
	es_invulnerable = true
	for i in range(3):
		if anim_sprite:
			anim_sprite.modulate.a = 0.4
		await get_tree().create_timer(0.05).timeout
		if anim_sprite:
			anim_sprite.modulate.a = 1.0
		await get_tree().create_timer(0.05).timeout
	es_invulnerable = false

func aplicar_pausa_ataque() -> void:
	esta_pausado = true
	var timer = get_tree().create_timer(0.25)
	timer.timeout.connect(func(): esta_pausado = false)
