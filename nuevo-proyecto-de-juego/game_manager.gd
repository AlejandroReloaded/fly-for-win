extends Node

# Autoload (singleton) que guarda el estado de las vidas entre escenas.
# Registrado en project.godot como "GameManager".

const VIDAS_INICIALES = 3

var vidas: int = VIDAS_INICIALES
# Punto donde reaparece el jugador tras caer al vacío.
var punto_de_reaparicion: Vector3 = Vector3(0, 5, 0)

# La UI puede conectarse a estas señales para actualizarse sola.
signal vidas_cambiadas(nuevo_valor: int)
signal juego_terminado

func perder_vida() -> void:
	vidas -= 1
	vidas_cambiadas.emit(vidas)
	if vidas <= 0:
		juego_terminado.emit()

func reiniciar() -> void:
	vidas = VIDAS_INICIALES
	vidas_cambiadas.emit(vidas)
