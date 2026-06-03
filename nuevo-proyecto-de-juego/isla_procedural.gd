@tool
extends Node3D

@export_category("Configuración de la Isla")
@export var regenerar: bool = false:
	set(value):
		if value and is_inside_tree():
			call_deferred("generar_isla")
		regenerar = false

@export var resolucion: int = 100
@export var radio_isla: float = 150.0
@export var altura_maxima: float = 60.0

@export_category("Terreno (Ruido)")
@export var ruido_base: FastNoiseLite
@export var domain_warping: FastNoiseLite

# Referencias a los nodos hijos (asegúrate de tenerlos en tu escena)
@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

func generar_isla() -> void:
	if not ruido_base:
		printerr("Generador: Falta asignar el ruido base.")
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var step = (radio_isla * 2.0) / float(resolucion - 1)
	var offset = radio_isla
	var centro = Vector2(0, 0)

	# 1. GENERACIÓN DE VÉRTICES Y MÁSCARA RADIAL
	for z in range(resolucion):
		for x in range(resolucion):
			var pos_x = (x * step) - offset
			var pos_z = (z * step) - offset
			var pos_2d = Vector2(pos_x, pos_z)
			
			# Distancia desde el centro para crear la forma de isla
			var distancia = pos_2d.distance_to(centro)
			var mask = 1.0 - clamp(distancia / radio_isla, 0.0, 1.0)
			
			# Suavizado de la máscara (Smoothstep) para caída orgánica
			mask = mask * mask * (3.0 - 2.0 * mask) 

			# Aplicar Domain Warping para laderas serpenteantes
			var warp_x = pos_x
			var warp_z = pos_z
			if domain_warping:
				warp_x += domain_warping.get_noise_2d(pos_x, pos_z) * 20.0
				warp_z += domain_warping.get_noise_2d(pos_z, pos_x) * 20.0

			var ruido_val = (ruido_base.get_noise_2d(warp_x, warp_z) + 1.0) / 2.0
			var altura_final = (ruido_val * altura_maxima) * mask
			
			if mask < 0.1:
				altura_final -= (0.1 - mask) * 50.0

			# Corrección matemática de UVs
			st.set_uv(Vector2(float(x) / (resolucion - 1), float(z) / (resolucion - 1)))
			st.set_color(Color(altura_final / altura_maxima, mask, 0.0, 1.0))
			st.add_vertex(Vector3(pos_x, altura_final, pos_z))

	# 2. GENERACIÓN DE ÍNDICES
	for z in range(resolucion - 1):
		for x in range(resolucion - 1):
			var i = x + (z * resolucion)
			st.add_index(i)
			st.add_index(i + resolucion)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + resolucion)
			st.add_index(i + resolucion + 1)

	# 3. PULIDO GEOMÉTRICO
	st.generate_normals()
	st.generate_tangents()

	var array_mesh = st.commit()
	mesh_instance.mesh = array_mesh
	call_deferred("_actualizar_colision", array_mesh)

func _actualizar_colision(nueva_malla: Mesh) -> void:
	collision_shape.shape = nueva_malla.create_trimesh_shape()
	print("Isla realista generada con éxito. Triángulos: ", nueva_malla.get_faces().size() / 3)
