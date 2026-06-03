shader_type spatial;

// ============================================================
//  TERRAIN BLEND  — mezcla 3 capas segun ALTURA y PENDIENTE
//  Capa 1 (base):  tierra roja cuarteada  -> superficies bajas/planas
//  Capa 2 (pared): piedra / tierra oscura -> paredes verticales (trincheras)
//  Capa 3 (cima):  pasto seco / muerto    -> superficies altas/planas
//
//  No hay que "pintar" a mano: el shader asigna la textura segun la
//  forma del terreno. Funciona sobre CUALQUIER malla (CSG, heightmap
//  o mesh importada de Blender).
// ============================================================

uniform sampler2D tex_base : source_color, hint_default_white;
uniform sampler2D tex_wall : source_color, hint_default_white;
uniform sampler2D tex_top  : source_color, hint_default_white;

uniform float uv_scale = 0.15;          // escala/tiling de las texturas
uniform float altura_pasto = 8.0;       // altura (local) donde empieza el pasto
uniform float altura_blend = 4.0;       // suavidad de la transicion por altura
uniform float pendiente_pared = 0.6;    // umbral: <este valor = pared vertical
uniform float pendiente_blend = 0.2;    // suavidad de la transicion por pendiente

varying vec3 v_world_pos;     // posicion en mundo (para el triplanar)
varying vec3 v_world_normal;  // normal en mundo (para la pendiente)
varying float v_height;       // altura en espacio del objeto (estable por isla)

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    v_height = VERTEX.y;
}

// Muestreo triplanar: evita que la textura se estire en paredes verticales.
vec3 triplanar(sampler2D t, vec3 p, vec3 n, float scale) {
    vec3 bw = pow(abs(n), vec3(4.0));
    bw /= (bw.x + bw.y + bw.z);
    vec3 cx = texture(t, p.zy * scale).rgb;
    vec3 cy = texture(t, p.xz * scale).rgb;
    vec3 cz = texture(t, p.xy * scale).rgb;
    return cx * bw.x + cy * bw.y + cz * bw.z;
}

void fragment() {
    vec3 c_base = triplanar(tex_base, v_world_pos, v_world_normal, uv_scale);
    vec3 c_wall = triplanar(tex_wall, v_world_pos, v_world_normal, uv_scale);
    vec3 c_top  = triplanar(tex_top,  v_world_pos, v_world_normal, uv_scale);

    // pendiente: 1.0 = superficie plana (mira arriba) ; 0.0 = pared vertical
    float slope = clamp(dot(v_world_normal, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
    float peso_pared = 1.0 - smoothstep(
        pendiente_pared - pendiente_blend,
        pendiente_pared + pendiente_blend,
        slope);

    // altura: en las zonas planas, mezcla base (abajo) -> pasto (arriba)
    float peso_cima = smoothstep(
        altura_pasto - altura_blend,
        altura_pasto + altura_blend,
        v_height);

    // 1) base vs cima por altura ; 2) encima, pared por pendiente
    vec3 col_plano = mix(c_base, c_top, peso_cima);
    vec3 col_final = mix(col_plano, c_wall, peso_pared);

    ALBEDO = col_final;
    ROUGHNESS = 1.0;
}
