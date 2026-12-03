class_name Player
extends CharacterBody2D

# ==============================================================================
# EXPORTS
# ==============================================================================
@export var velocidad: float = 200.0
@export var vida_maxima_jugador: int = 100
@export var limite_izquierdo: float = -1000.0
@export var limite_derecho: float = 1988.0
@export var gravedad: float = 900.0 # Fuerza de caída
@export var fuerza_salto: float = -500.0 # Impulso hacia arriba (negativo en Godot)
@export var saltos_maximos: int = 2
@export var fuerza_retroceso_x: float = 320.0
@export var fuerza_salto_retroceso: float = -260.0
@export var margen_extra_golpe_fuerte: float = 0.35

# ==============================================================================
# VARIABLES
# ==============================================================================
var direccion_entrada: Vector2 = Vector2.ZERO
var vida_actual_jugador: int
var es_invulnerable: bool = false
var esta_en_retroceso: bool = false
var saltos_restantes: int = 0
var _enemigos_en_excepcion: Array[CollisionObject2D] = []

# Sistema de Combos
var contador_combo: int = 0
var tiempo_limite_combo: float = 0.8
var temporizador_combo: float = 0.0
var esta_atacando: bool = false
var distancia_hitbox_x: float = 0.0

# ==============================================================================
# ONREADY NODES
# ==============================================================================
@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_attack: Area2D = $HitboxAttack
@onready var hitbox_collision: CollisionShape2D = $HitboxAttack/Hitboxshape
@onready var hurtbox_jugador: Area2D = $HurtboxPlayer
@onready var barra_vida: ProgressBar = get_node_or_null("../UI/BarraVida")

# ==============================================================================
# ENGINE METHODS
# ==============================================================================
func _ready() -> void:
	_inicializar_jugador()

func _physics_process(delta: float) -> void:
	if esta_en_retroceso:
		_manejar_fisicas_retroceso(delta)
		_actualizar_animacion()
		return

	if is_on_floor():
		saltos_restantes = saltos_maximos

	_actualizar_temporizador_combo(delta)
	_obtener_entrada()
	_actualizar_orientacion()

	if not is_on_floor():
		velocity.y += gravedad * delta

	velocity.x = direccion_entrada.x * velocidad

	move_and_slide()
	_actualizar_animacion()

func _actualizar_animacion() -> void:
	if esta_en_retroceso or esta_atacando:
		return

	var anim_objetivo: String = ""

	if not is_on_floor():
		anim_objetivo = "jump"
	else:
		var se_esta_moviendo: bool = abs(velocity.x) > 10.0 or abs(direccion_entrada.x) > 0.1
		anim_objetivo = "run" if se_esta_moviendo else "idle"

	if anim_sprite.animation != anim_objetivo or not anim_sprite.is_playing():
		anim_sprite.play(anim_objetivo)

# ==============================================================================
# INITIALIZATION
# ==============================================================================
func _inicializar_jugador() -> void:
	if hitbox_collision:
		hitbox_collision.disabled = true
	distancia_hitbox_x = abs(hitbox_attack.position.x)

	vida_actual_jugador = vida_maxima_jugador

	if barra_vida:
		barra_vida.max_value = vida_maxima_jugador
		barra_vida.value = vida_actual_jugador
		_actualizar_color_barra_vida()

	if hurtbox_jugador:
		hurtbox_jugador.area_entered.connect(_on_hurtbox_jugador_area_entered)
		hurtbox_jugador.body_entered.connect(_on_hurtbox_jugador_body_entered)

# ==============================================================================
# MOVEMENT & INPUTS
# ==============================================================================
func _obtener_entrada() -> void:
	var direccion_x: float = Input.get_axis("ui_left", "ui_right")
	if direccion_x != 0.0:
		direccion_entrada.x = direccion_x
	else:
		direccion_entrada.x = move_toward(direccion_entrada.x, 0.0, 0.2)

	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept"):
		saltar()

	if Input.is_action_just_pressed("attack") or Input.is_key_pressed(KEY_X):
		if not esta_atacando:
			ejecutar_ataque()

func saltar() -> void:
	if saltos_restantes > 0:
		velocity.y = fuerza_salto
		saltos_restantes -= 1

func _actualizar_orientacion() -> void:
	if direccion_entrada.x < 0.0:
		anim_sprite.flip_h = true
		hitbox_attack.scale.x = -1.0
	elif direccion_entrada.x > 0.0:
		anim_sprite.flip_h = false
		hitbox_attack.scale.x = 1.0

func _manejar_fisicas_retroceso(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravedad * delta
	move_and_slide()

# ==============================================================================
# COMBAT & COMBOS
# ==============================================================================
func _actualizar_temporizador_combo(delta: float) -> void:
	if contador_combo > 0:
		temporizador_combo -= delta
		if temporizador_combo <= 0.0:
			reiniciar_combo()

func ejecutar_ataque() -> void:
	if esta_atacando:
		return

	esta_atacando = true
	contador_combo += 1
	temporizador_combo = tiempo_limite_combo

	var es_golpe_fuerte: bool = contador_combo == 5
	var nombre_anim: String = "heavyattack" if es_golpe_fuerte else "attack"

	if contador_combo <= 4:
		print("¡Golpe Normal #", contador_combo, "!")
		if contador_combo == 4:
			temporizador_combo = maxf(temporizador_combo, tiempo_limite_combo + margen_extra_golpe_fuerte)
	elif es_golpe_fuerte:
		print("¡GOLPE FUERTE FINAL (COMBO COMPLETE)! 💥")

	var duracion_anim: float = 0.25
	if anim_sprite and anim_sprite.sprite_frames:
		var frames := anim_sprite.sprite_frames
		var anim_a_usar: String = nombre_anim if frames.has_animation(nombre_anim) else ("attack" if frames.has_animation("attack") else "")
		if anim_a_usar != "":
			var fps := frames.get_animation_speed(anim_a_usar)
			var count := frames.get_frame_count(anim_a_usar)
			if fps > 0.0 and count > 0:
				duracion_anim = float(count) / fps
			anim_sprite.stop()
			anim_sprite.play(anim_a_usar)

	if hitbox_collision:
		hitbox_collision.disabled = false

	var tiempo_hitbox := minf(0.15, duracion_anim)
	await get_tree().create_timer(tiempo_hitbox).timeout

	if hitbox_collision and is_instance_valid(hitbox_collision):
		hitbox_collision.disabled = true

	var tiempo_restante := maxf(0.0, duracion_anim - tiempo_hitbox)
	if tiempo_restante > 0.0:
		await get_tree().create_timer(tiempo_restante).timeout

	if es_golpe_fuerte:
		reiniciar_combo()

	esta_atacando = false

func reiniciar_combo() -> void:
	contador_combo = 0
	print("Combo reiniciado")

# ==============================================================================
# DAMAGE & HEALTH
# ==============================================================================
func _on_hurtbox_jugador_area_entered(area: Area2D) -> void:
	if es_invulnerable:
		return

	if area.name == "HitboxEnemy":
		var enemigo = area.get_parent()
		var pos_enemigo: Vector2 = enemigo.global_position if enemigo else global_position
		print("⚡ Impacto de área: HitboxEnemy | Daño: 15")
		recibir_dano_jugador(15, pos_enemigo, enemigo)
		if enemigo and enemigo.has_method("aplicar_pausa_ataque"):
			enemigo.aplicar_pausa_ataque()

func _on_hurtbox_jugador_body_entered(body: Node2D) -> void:
	if body is DummyEnemy and not es_invulnerable:
		print("⚡ Contacto cuerpo enemigo | Daño: 15")
		recibir_dano_jugador(15, body.global_position, body)
		if body.has_method("aplicar_pausa_ataque"):
			body.aplicar_pausa_ataque()

func recibir_dano_jugador(cantidad: int, posicion_enemigo: Vector2 = global_position, enemigo: Node = null) -> void:
	if es_invulnerable:
		return

	vida_actual_jugador -= cantidad
	print("⚠️ ¡El gato recibió daño (", cantidad, ")! Vida restante: ", vida_actual_jugador, "/", vida_maxima_jugador)

	esta_en_retroceso = true

	var direccion_empuje: float = -1.0 if posicion_enemigo.x >= global_position.x else 1.0
	velocity.x = direccion_empuje * fuerza_retroceso_x
	velocity.y = fuerza_salto_retroceso
	move_and_slide()

	var timer = get_tree().create_timer(0.25)
	timer.timeout.connect(func(): esta_en_retroceso = false)

	if barra_vida:
		barra_vida.value = vida_actual_jugador
		_actualizar_color_barra_vida()

	if vida_actual_jugador <= 0:
		print("💀 ¡Game Over! El gato fue derrotado.")
		if get_tree().current_scene != null:
			get_tree().call_deferred("reload_current_scene")
		return

	activar_invulnerabilidad(enemigo)

func _actualizar_color_barra_vida() -> void:
	var estilo_relleno = barra_vida.get_theme_stylebox("fill") as StyleBoxFlat
	if estilo_relleno:
		var porcentaje: float = float(vida_actual_jugador) / float(vida_maxima_jugador)
		if porcentaje > 0.5:
			estilo_relleno.bg_color = Color.WEB_GREEN
		elif porcentaje > 0.25:
			estilo_relleno.bg_color = Color.YELLOW
		else:
			estilo_relleno.bg_color = Color.RED

func activar_invulnerabilidad(enemigo_causante: Node = null) -> void:
	es_invulnerable = true
	_agregar_excepcion_colision(enemigo_causante)

	for i in range(5):
		if not is_instance_valid(self) or anim_sprite == null:
			return
		anim_sprite.modulate.a = 0.3
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(self) or anim_sprite == null:
			return
		anim_sprite.modulate.a = 1.0
		await get_tree().create_timer(0.1).timeout

	if anim_sprite:
		anim_sprite.modulate.a = 1.0
	_limpiar_excepciones_colision()
	es_invulnerable = false

	# Si al terminar la invulnerabilidad sigue coincidiendo con algún enemigo/HitboxEnemy, vuelve a aplicar daño
	_revisar_coincidencia_activa()

func _agregar_excepcion_colision(enemigo: Node) -> void:
	if enemigo is CollisionObject2D and is_instance_valid(enemigo):
		var obj := enemigo as CollisionObject2D
		if obj not in _enemigos_en_excepcion:
			add_collision_exception_with(obj)
			obj.add_collision_exception_with(self)
			_enemigos_en_excepcion.append(obj)

func _limpiar_excepciones_colision() -> void:
	for obj in _enemigos_en_excepcion:
		if is_instance_valid(obj):
			remove_collision_exception_with(obj)
			obj.remove_collision_exception_with(self)
	_enemigos_en_excepcion.clear()

func _revisar_coincidencia_activa() -> void:
	if not hurtbox_jugador or es_invulnerable:
		return

	for area in hurtbox_jugador.get_overlapping_areas():
		if area.name == "HitboxEnemy":
			var enemigo = area.get_parent()
			var pos_enemigo: Vector2 = enemigo.global_position if enemigo else global_position
			recibir_dano_jugador(15, pos_enemigo, enemigo)
			if enemigo and enemigo.has_method("aplicar_pausa_ataque"):
				enemigo.aplicar_pausa_ataque()
			return

	for body in hurtbox_jugador.get_overlapping_bodies():
		if body is DummyEnemy:
			recibir_dano_jugador(15, body.global_position, body)
			if body.has_method("aplicar_pausa_ataque"):
				body.aplicar_pausa_ataque()
			return
