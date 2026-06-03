# Guía: importar modelos 3D (IA generativa) a las islas

Workflow para meter modelos generados por IA (Meshy, Tripo, Rodin, etc.)
en las islas, con colisión correcta. Un assets/paises/<pais>/ por país.

## 1. Exportar / formato
- Exporta el modelo como **`.glb`** (glTF binario). Es el mejor formato para Godot:
  embebe la malla, las texturas y los materiales en un solo archivo.
- Si solo tienes `.obj` + texturas, también sirve, pero deja las texturas
  en la misma carpeta.

## 2. Importar
- Arrastra el `.glb` a `assets/paises/<pais>/`. Godot lo importa solo.
- Godot lo trata como una **escena** (no editable directamente). Para usarlo:
  - Arrástralo a la escena de la isla, **o**
  - Click derecho → *New Inherited Scene* si quieres añadirle nodos propios.

## 3. Colisión (¡clave para no caer al vacío!)
El modelo importado NO trae colisión. Para terreno/estructuras pisables:
1. Selecciona el `MeshInstance3D` dentro del modelo.
2. Menú **Mesh** (barra superior del viewport 3D) → **Create Trimesh
   Static Body**.
3. Eso genera un `StaticBody3D` + `CollisionShape3D` con forma **cóncava
   (trimesh)** = la correcta para terreno pisable con grietas y huecos.
- Para props pequeños/decorativos, usa colisión **convexa** o ninguna.
- Capa de colisión del terreno = **1** (ver máscaras en el README de colisiones).

## 4. Escala (islas 5x más grandes)
- Si el modelo viene chico/grande: selecciona el nodo raíz del modelo y ajusta
  **Transform → Scale** (p. ej. `5, 5, 5`), o cambia *Scale* en el panel
  **Import** y reimporta.
- Regenera la colisión DESPUÉS de fijar la escala definitiva.

## 5. Dónde va en la jerarquía
```
Isla (Node3D)
├── Terreno          <- modelo del relieve (con Trimesh Static Body)
├── Estructuras      <- ruinas, búnker, colectivo... (con colisión)
├── Props            <- decoración sin colisión
└── SpawnJugador (Marker3D)
```

## 6. Materiales / shader
- Los modelos de IA suelen venir **ya texturizados** → no necesitan el
  `terrain_blend.gdshader`.
- Ese shader es para una malla de terreno **sin texturizar** (greybox) que
  quieras colorear automáticamente por altura/pendiente. Guárdalo por si
  generas terreno base sin texturas.
