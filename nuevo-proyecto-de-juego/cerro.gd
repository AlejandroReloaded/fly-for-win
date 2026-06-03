@tool
extends StaticBody3D
## Cerro generado por ruido (FastNoiseLite). Relieve organico realista,
## con normales suaves, color por altura y colision trimesh.
## Ajusta los parametros desde el inspector y se regenera en vivo (@tool).

@export var ancho: float = 24.0:
	set(v): ancho = v; _actualizar()
@export var alto: float = 14.0:
	set(v): alto = v; _actualizar()
@export var resolucion: int = 60:
	set(v): resolucion = max(2, v); _actualizar()
@export var semilla: int = 0:
	set(v): semilla = v; _actualizar()
@export var frecuencia: float = 0.045:
	set(v): frecuencia = v; _actualizar()
## Textura del cerro (roca/tierra arida). Arrastra aqui la imagen.
## Si se deja vacia, usa color plano por vertice.
@export var textura: Texture2D:
	set(v): textura = v; _actualizar()
## Repeticion de la textura (mayor = baldosas mas chicas)
@export var textura_escala: float = 0.2:
	set(v): textura_escala = v; _actualizar()
## (Opcional) Mapa de normales para relieve fino de la textura
@export var normal_map: Texture2D:
	set(v): normal_map = v; _actualizar()
## Regenerar manualmente (marca y desmarca para forzar)
@export var regenerar: bool = false:
	set(v): regenerar = false; _actualizar()

var _listo := false
var _ruido_color: FastNoiseLite

func _ready() -> void:
	_listo = true
	call_deferred("_actualizar")

func _actualizar() -> void:
	if not _listo:
		return
	if not has_node("Malla") or not has_node("Colision"):
		return
	generar()

func generar() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = semilla
	noise.frequency = frecuencia
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5

	# Ruido secundario para variar el color del pasto (manchas)
	_ruido_color = FastNoiseLite.new()
	_ruido_color.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ruido_color.seed = semilla + 1000
	_ruido_color.frequency = 0.25

	var res := resolucion
	var half := ancho * 0.5
	var paso := ancho / float(res)

	# 1) Mapa de alturas (con caida radial para que sea un cerro, no terreno infinito)
	var H: Array = []
	H.resize(res + 1)
	for i in range(res + 1):
		var fila := PackedFloat32Array()
		fila.resize(res + 1)
		for j in range(res + 1):
			var x := -half + i * paso
			var z := -half + j * paso
			fila[j] = _altura(noise, x, z, half)
		H[i] = fila

	# 2) Construir la malla (normales por diferencias finitas = relieve suave)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Vértices compartidos (optimizados)
	for i in range(res + 1):
		for j in range(res + 1):
			_vert(st, H, i, j, paso, res, half)

	# Índices (Sentido antihorario para culling)
	for i in range(res):
		for j in range(res):
			var idx = i * (res + 1) + j
			# Triangulo 1
			st.add_index(idx)
			st.add_index(idx + 1)
			st.add_index(idx + (res + 1))
			# Triangulo 2
			st.add_index(idx + 1)
			st.add_index(idx + (res + 1) + 1)
			st.add_index(idx + (res + 1))

	st.generate_normals()
	st.generate_tangents() # Vital para Normal Maps
	var array_mesh = st.commit()
	$Malla.mesh = array_mesh

	# 3) Material: color por vertice (tierra -> pasto seco -> roca en la cima)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	if textura:
		# Triplanar: proyecta la textura por los 3 ejes (no estira en pendientes)
		mat.albedo_texture = textura
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(textura_escala, textura_escala, textura_escala)
	if normal_map:
		mat.normal_enabled = true
		mat.normal_texture = normal_map
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(textura_escala, textura_escala, textura_escala)
	$Malla.material_override = mat

	# 4) Colision trimesh (concava) a partir de los mismos triangulos
	call_deferred("_actualizar_colision", array_mesh)

func _actualizar_colision(malla: Mesh) -> void:
	$Colision.shape = malla.create_trimesh_shape()

func _altura(noise: FastNoiseLite, x: float, z: float, half: float) -> float:
	# Domain warp: deforma las coordenadas para laderas/valles serpenteantes
	var wx := noise.get_noise_2d(x * 0.5 + 100.0, z * 0.5) * 8.0
	var wz := noise.get_noise_2d(x * 0.5, z * 0.5 + 100.0) * 8.0
	var xx := x + wx
	var zz := z + wz
	var d := Vector2(x, z).length() / half
	var falloff := 1.0 - smoothstep(0.4, 1.0, d)              # 1 centro, 0 borde
	var base := noise.get_noise_2d(xx, zz) * 0.5 + 0.5        # 0..1 (forma general)
	var ridge := 1.0 - absf(noise.get_noise_2d(xx * 2.0, zz * 2.0))  # crestas afiladas
	var n := lerpf(base, ridge, 0.35)
	n = pow(clampf(n, 0.0, 1.0), 1.25)
	return n * alto * falloff

# Oclusion ambiental aproximada: una hondonada (mas baja que su entorno) se oscurece
func _ao(H: Array, i: int, j: int, res: int) -> float:
	var h0 := _h(H, i, j, res)
	var avg := 0.0
	var cuenta := 0
	for di in [-2, -1, 1, 2]:
		for dj in [-2, -1, 1, 2]:
			avg += _h(H, i + di, j + dj, res)
			cuenta += 1
	avg /= float(cuenta)
	var dif := (h0 - avg) / maxf(alto, 1.0)
	return clampf(1.0 + dif * 1.6, 0.55, 1.0)

func _h(H: Array, i: int, j: int, res: int) -> float:
	return float(H[clampi(i, 0, res)][clampi(j, 0, res)])

func _normal(H: Array, i: int, j: int, paso: float, res: int) -> Vector3:
	var hl := _h(H, i - 1, j, res)
	var hr := _h(H, i + 1, j, res)
	var hd := _h(H, i, j - 1, res)
	var hu := _h(H, i, j + 1, res)
	return Vector3(hl - hr, 2.0 * paso, hd - hu).normalized()

func _color(y: float, slope: float, x: float, z: float) -> Color:
	var t := clampf(y / maxf(alto, 0.001), 0.0, 1.0)
	var rock_f := 1.0 - smoothstep(0.62, 0.82, slope)   # 1 = pendiente empinada
	var v := _ruido_color.get_noise_2d(x, z) * 0.5 + 0.5  # manchas 0..1
	var c: Color
	if textura:
		# Con textura: el color solo MODULA (cerca de blanco = textura tal cual)
		var pasto := Color(1.0, 1.0, 1.0)
		var seco := Color(0.95, 0.9, 0.62)
		var roca := Color(0.62, 0.56, 0.5)
		c = pasto.lerp(seco, smoothstep(0.7, 1.0, t))
		c = c.lerp(roca, rock_f)
		c = c.lerp(c * 0.85, v * 0.4)
	else:
		# Sin textura: degradado de verde pleno
		var verde_oscuro := Color(0.16, 0.31, 0.11)
		var verde := Color(0.27, 0.45, 0.16)
		var verde_seco := Color(0.55, 0.56, 0.27)
		var roca2 := Color(0.40, 0.36, 0.31)
		c = verde_oscuro.lerp(verde, smoothstep(0.0, 0.35, t))
		c = c.lerp(verde_seco, smoothstep(0.62, 1.0, t))
		c = c.lerp(roca2, rock_f)
		c = c.lerp(c * 0.78, v * 0.5)
	return c

func _vert(st: SurfaceTool, H: Array, i: int, j: int, paso: float, res: int, half: float) -> Vector3:
	var x := -half + i * paso
	var z := -half + j * paso
	var y := float(H[i][j])
	var nrm := _normal(H, i, j, paso, res)
	var ao := _ao(H, i, j, res)
	var col := _color(y, nrm.y, x, z)
	st.set_color(Color(col.r * ao, col.g * ao, col.b * ao, 1.0))
	st.set_uv(Vector2(float(i) / res, float(j) / res))
	var p := Vector3(x, y, z)
	st.add_vertex(p)
	return p
