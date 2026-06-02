extends Area3D

# Zona de muerte: colócala (con su CollisionShape3D) debajo del nivel.
# Cuando un cuerpo cae dentro, comprueba si es el jugador y le resta una vida.

func _ready() -> void:
	# Conexión por código (también puedes conectar la señal desde el editor).
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	# Opción A: identificar al jugador por grupo.
	if not body.is_in_group("player"):
		return

	GameManager.perder_vida()

	if GameManager.vidas > 0:
		_reaparecer(body)
	else:
		# Sin vidas: reinicia la escena (cámbialo por tu pantalla de Game Over).
		GameManager.reiniciar()
		get_tree().reload_current_scene()

func _reaparecer(body: Node3D) -> void:
	body.global_position = GameManager.punto_de_reaparicion
	# Si es un CharacterBody3D, anulamos la velocidad para que no siga "cayendo".
	if body is CharacterBody3D:
		body.velocity = Vector3.ZERO
