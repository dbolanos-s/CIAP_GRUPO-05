# Workflows de n8n

Aquí se guardan los workflows exportados de n8n, con un nombre por versión.

| Archivo | Descripción | Estado |
|---|---|---|
| `integrado_v3.json` | Workflow integrado: ruteo, extracción, validación, guardado en Google Sheets y `/report` | **Pendiente de subir** (exportarlo desde n8n) |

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
2. Reconectar las credenciales de cada nodo (Telegram, Gemini, Google Sheets o Supabase).
3. Revisar que los nodos de Google Sheets apunten al documento común del grupo.
4. Los nodos con prefijo `Cmd - ` pertenecen a los comandos (`/report` y los que se agreguen); conservar los nombres, porque el código los referencia.
