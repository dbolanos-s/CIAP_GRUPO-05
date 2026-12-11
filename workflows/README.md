# Workflows de n8n

Aquí se guardan los workflows exportados de n8n, con un nombre por versión.

| Archivo | Descripción | Estado |
|---|---|---|
| `CIAP_final_supabase.json` | **Flujo actual (v13).** Texto, voz, foto y PDF; validación; Supabase; comandos con QuickChart; consultas con memoria; presupuesto con límite; botones debajo de cada gasto y modo inline. Tiene una nota explicativa por sección en el lienzo | Publicado |

## Cómo exportar un workflow

1. Abrir el workflow en n8n y pulsar **Ctrl+S**.
2. Menú **⋯** junto al nombre del workflow → **Export JSON**.
3. Renombrar el archivo con la versión (por ejemplo `integrado_v3.json`).
4. Abrirlo con un editor de texto y comprobar:
   - `"pinData": {}` está vacío (sin datos de prueba).
   - No hay tokens, claves ni contraseñas. Las credenciales solo aparecen como ID y nombre.
5. Subirlo en esta carpeta con **Add file → Upload files**.

## Cómo importarlo

1. En n8n: **Create workflow → ⋯ → Import from file**.
2. Seguir la nota **⚙️ LEER PRIMERO** del lienzo: ejecutar los scripts de [`../database/sql/`](../database/sql/) y reconectar las credenciales (Telegram, Gemini y Supabase API).
3. Conservar los nombres de los nodos: el código los usa con `$('Nombre del nodo')`.
4. Publicar. Antes de guardar cambios, recargar la página: guardar desde una pestaña abierta hace tiempo reemplaza la versión nueva.
5. Al exportar para subir aquí, quitar `pinData` y los `webhookId` (n8n crea unos nuevos al importar).
