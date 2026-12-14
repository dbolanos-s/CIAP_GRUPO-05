# 💸 Gestor de Gastos y Facturas Personales por Telegram (Personal Expense Copilot)

**Grupo #5 · Área 2: Agentes de IA y Automatización**
Autores: Silvia Pazmiño Montes · Doménica Bolaños Luna · Kelvin Intriago Pacheco

Copiloto financiero en Telegram que registra gastos escritos en lenguaje cotidiano (*"Almuerzo $4.50"*), fotos de tickets o facturas, PDF y notas de voz. Un modelo de visión/audio extrae el contenido, un LLM lo convierte en datos estructurados (monto, categoría, fecha) y todo se guarda en Supabase (PostgreSQL). Desde el mismo chat se consultan reportes, gráficos, presupuestos y consejos de ahorro.

> Orquestación: **n8n** · Interfaz: **Telegram Bot API** · LLM de texto: **Groq (`openai/gpt-oss-120b`)** · Visión/Audio: **Google Gemini (`gemini-3.5-flash-lite`)** · Base de datos: **Supabase / PostgreSQL** · Gráficos: **QuickChart**

---

## Entregables

| Entregable | Dónde está |
|---|---|
| README con esquema relacional y configuración de webhooks | [Sección 4](#4-esquema-relacional-de-la-base-de-datos) y [sección 5](#5-configuración-de-webhooks-y-credenciales) |
| Workflow de n8n exportado en JSON | [`workflows/workflow_principal.json`](workflows/workflow_principal.json) |
| Script de base de datos | [`database/schema.sql`](database/schema.sql) |
| Demo funcional del bot en Telegram | [t.me/AxionLab_bot](https://t.me/AxionLab_bot) (responde mientras el workflow esté publicado en n8n) |
| Diapositivas: diseño del bot y pipeline de visión | [Presentación en Canva](https://www.canva.com/design/DAHddAsh00M/CIn-eW2IPh_JCIKe1LRYAg/view) |
| Video demo | [`docs/demo/demo_gydeon.mp4`](docs/demo/demo_gydeon.mp4) (2 min, simulación del chat) |

El video muestra el envío de texto, voz, fotos y PDF, la validación de sumas, las consultas y los reportes con gráficos. Es una **simulación** de la conversación con datos de ejemplo, no una grabación del bot en vivo.

---

## Contenido

1. [Capacidades](#1-capacidades)
2. [Arquitectura](#2-arquitectura)
3. [Pipeline y rutas del Switch](#3-pipeline-y-rutas-del-switch)
4. [Esquema relacional de la base de datos](#4-esquema-relacional-de-la-base-de-datos)
5. [Configuración de webhooks y credenciales](#5-configuración-de-webhooks-y-credenciales)
6. [Instalación y despliegue](#6-instalación-y-despliegue)
7. [Comandos del bot](#7-comandos-del-bot)
8. [Estructura del repositorio](#8-estructura-del-repositorio)
9. [Limitaciones conocidas](#9-limitaciones-conocidas)
10. [Seguridad](#10-seguridad)

---

## 1. Capacidades

| Capacidad | Cómo funciona |
|---|---|
| **Registro por texto** | El usuario escribe "gasté 5 en comida y 10 en zapatos"; Groq devuelve un JSON con un gasto por cada monto mencionado. |
| **Registro por comando** | `/register_spent 5 almuerzo` envía el texto (sin el comando) al mismo LLM. |
| **Registro por foto o imagen** | Fotos de Telegram o archivos `image/*`: Gemini transcribe comercio, fecha, artículos y total; ese texto pasa al LLM. |
| **Registro por PDF** | Facturas en `application/pdf`: Gemini las lee igual que una imagen. |
| **Registro por voz o audio** | Notas de voz y archivos de audio: Gemini los transcribe al español y el texto pasa al LLM. |
| **Mensaje de gasto completo con botones** | Al guardar un gasto el bot muestra categoría, monto, detalle, fecha ("hoy, viernes 11 de diciembre"), el estado del presupuesto de esa categoría en el mes y el total del mes con lo que queda. Debajo van los botones **Cambiar categoría** y **Método de pago**. |
| **Presupuesto total y por categoría** | `/presupuesto comida 100` fija el tope de una categoría y `/presupuesto total 800` el de todo el mes. Se avisa al 80 % y al superarlo. |
| **Modo inline** | Desde cualquier chat: `@tu_bot 5 almuerzo` registra un gasto (categoría por palabras clave) y `@tu_bot saldo` muestra el saldo del mes. |
| **Validación de sumas del ticket** | Para fotos y PDF de facturas el LLM devuelve cada línea (artículos, IVA, propina, descuentos) y el total impreso; un nodo de código suma las líneas y las compara con el total (tolerancia de $0.02). Si no cuadra, **no guarda** y avisa con el detalle leído. |
| **Consultas en lenguaje natural** | "¿Cuánto gasté en comida esta semana?": el LLM devuelve `accion: "query"` con categoría y periodo; el cálculo lo hace JavaScript sobre los datos reales (el LLM nunca inventa cifras). |
| **Reportes con calendario** | `/report` abre un calendario con botones: eliges la fecha de inicio y luego la final (o los atajos *Hoy*, *Últimos 7 días*, *Este mes*) y recibes el reporte por categoría. También funcionan `/report hoy`, `/report semana`, `/report mes` y `/report 2026-11-20`. |
| **Gráficos** | `/grafico` (mes) o `/grafico semana`: gráfico circular por categoría generado con QuickChart y enviado como foto. |
| **Presupuestos y alertas** | `/presupuesto comida 100` fija un tope mensual; tras cada gasto guardado el bot avisa al llegar al **80 %** y al superar el **100 %**. |
| **Consejos de ahorro con IA** | `/consejos` resume el mes actual y el anterior y pide a Groq 3 consejos basados solo en esos montos. |
| **Gestión de gastos** | `/gastos` lista los últimos 20 numerados; `/borrar N`, `/borrar ultimo`, `/borrar todo` (con confirmación). |
| **Resumen semanal automático** | Un `Schedule Trigger` envía cada semana a todos los usuarios su resumen y la comparación contra la semana anterior. |

## 2. Arquitectura

```mermaid
flowchart LR
    U([👤 Usuario<br/>Telegram]) -->|mensaje / foto / PDF / voz| TG[Telegram Bot API]
    TG -->|webhook HTTPS| N8N{{n8n<br/>Telegram Trigger}}
    N8N --> SW[Switch<br/>comandos]
    N8N --> SM[Switch medios<br/>foto · PDF · voz · texto]
    SM -->|archivo| GM[(Gemini<br/>visión y audio)]
    GM -->|texto transcrito| LLM[(Groq LLM<br/>Basic LLM Chain)]
    SM -->|texto| LLM
    SW -->|/register_spent| LLM
    LLM -->|JSON add / query / otro| N8N
    N8N <-->|CRUD| DB[(Supabase<br/>PostgreSQL)]
    N8N -->|URL del gráfico| QC[QuickChart]
    N8N -->|respuesta| TG --> U
    CRON([⏰ Schedule Trigger<br/>semanal]) --> N8N
```

**Idea clave:** todo tipo de entrada (texto, imagen, PDF, audio) se **normaliza a texto** en un campo `entrada`. A partir de ahí existe una sola ruta de interpretación (Groq) y una sola ruta de persistencia (Supabase).

## 3. Pipeline y rutas del Switch

Los mensajes que recibe el `Telegram Trigger` pasan por **dos Switch en paralelo**; sus reglas son mutuamente excluyentes, de modo que cada mensaje activa una sola rama.

### 3.1 `Switch` (comandos, 10 salidas)

| Salida | Condición (`message.text` empieza con) | Destino |
|---|---|---|
| `grafico` | `/grafico` | Parsear grafico → Get many rows1 → Armar grafico → If2 → Send a photo message |
| `report` | `/report` con argumento (`semana`, `mes`, `hoy`, `AAAA-MM-DD`) | Parsear report → If1 → Get many rows → Code in JavaScript2 → Send a text message |
| `report_calendario` | `/report` solo, sin argumento | Armar calendario → Enviar calendario (teclado inline) |
| `start` | `/start` | Create a row1 (tabla `usuarios`, continúa si ya existe) → Send a text message2 (bienvenida) |
| `help` | `/help` | Send a text message2 (ayuda en HTML) |
| `registrar` | `/register_spent` | Edit Fields3 → Basic LLM Chain |
| `Presupuesto` | `/presupuesto` | Parsear presupuesto → If3 → Delete a row → Create a row2 → Send a text message5 |
| `consejos` | `/consejos` | Get gastos → Resumir gastos → IF → Basic LLM Chain1 → Send a text message6 |
| `gastos` | `/gastos` | Get ultimos → Formatear lista → Send a text message6 |
| `borrar` | `/borrar` | Parsear borrar → Switch borrar (`uno`, `ultimo`, `todo_pedir`, `todo`, `invalido`) |

### 3.2 `Switch medios` (todo lo que no es comando, 7 salidas)

| Salida | Condición | Destino |
|---|---|---|
| `foto` | `message.photo` existe | Get a file → **Analyze an image** → Edit Fields4 |
| `imagen_archivo` | `document.mime_type` empieza con `image/` | Get a file → Analyze an image → Edit Fields4 |
| `PDF` | `document.mime_type = application/pdf` | Get a file2 → **Analyze document** → Edit Fields2 |
| `Voz` | `message.voice` existe | Get a file1 → **Analyze audio** → Edit Fields1 |
| `Audio_mp3` | `message.audio` existe | Get a file1 → Analyze audio → Edit Fields1 |
| `texto` | hay texto que no empieza con ninguno de los 9 comandos | Edit Fields → Basic LLM Chain |
| `fallback` | sin texto, foto, voz, audio, imagen ni PDF | Send a text message1 ("solo puedo procesar texto, fotos, PDF y voz") |

### 3.3 Pipeline de visión y multimodal

```
Telegram ─► Switch medios ─► Get a file ─► Analyze an image / document / audio (Gemini)
         ─► Edit Fields (entrada = content.parts[0].text) ─► Basic LLM Chain (Groq)
         ─► Code in JavaScript1 (parsea el JSON y VALIDA que los artículos sumen el total) ─► IF consulta
              ├─ query ─► Get consultas ─► Responder consulta ─► Send a text message
              └─ add   ─► If (ok, accion=add, monto>0) ─► Create a row (transacciones)
                              ─► Get presupuestos ─► Get transacciones ─► Calcular alertas
                              ─► Send a text message
```

El prompt de Groq recibe la fecha de hoy y el nombre del usuario y responde **solo JSON**:

```json
{"accion":"add|query","gastos":[{"monto":0,"categoria":"comida|transporte|servicios|salud|ocio|ropa|otros","descripcion":"","fecha":"YYYY-MM-DD"}],"consulta":{"categoria":null,"periodo":"hoy|ayer|semana|mes|mes_pasado|todo|fechas","desde":null,"hasta":null},"respuesta":""}
```

`Code in JavaScript1` limpia posibles bloques ```` ```json ````, hace `JSON.parse` y emite un ítem por gasto (o uno solo para `query`/`otro`). Si el JSON es inválido responde "No entendí tu mensaje, ¿puedes repetirlo?".

### 3.3.1 Validación de sumas del ticket

Cuando el texto transcrito por Gemini es un ticket, el prompt de Groq añade al JSON un campo `ticket`:

```json
"ticket": {"comercio": "Pizzería X", "articulos": [{"nombre": "Pizza", "precio_total": 6.00}], "subtotal": 12.00, "iva": 1.80, "descuento": null, "propina": null, "total": 13.80}
```

Reglas (en `Code in JavaScript1`):

1. Si `ticket` es `null` (texto normal, voz sin desglose, `/register_spent`), **no se valida** y el gasto se guarda como siempre.
2. Si hay subtotal e IVA: `subtotal + IVA − descuento + propina` debe ser igual al total (tolerancia $0.02).
3. Si hay artículos: su suma debe coincidir con el total, con el subtotal o con el total sin IVA/propina.
4. Si todo cuadra → se guarda y la respuesta añade `🧾 Total verificado`; el comercio leído aparece en el mensaje "Gasto guardado".
5. Si algo no cuadra → **no se guarda**; el bot explica qué no coincide, lista los artículos leídos y sugiere una foto más clara o `/register_spent monto detalle`.

Los prompts de `Analyze an image` y `Analyze document` están pensados para comprobantes ecuatorianos (arrugados, inclinados o con poca luz): transcriben comercio, fecha (día/mes/año), una línea por artículo, subtotal, descuento, IVA, propina y total, y escriben `ILEGIBLE` en lugar de inventar valores.

### 3.3.2 Calendario interactivo del reporte (botones inline)

El `Telegram Trigger` alimenta **tres** ramas en paralelo: `Switch`, `Switch medios` y `Es callback` (que deja pasar solo las actualizaciones `callback_query`, es decir, los toques de botón).

```
/report ─► Switch [report_calendario] ─► Armar calendario ─► Enviar calendario (teclado inline)

toque de botón ─► Es callback ─► Parsear callback ─┬─► Responder callback (quita el relojito del botón)
                                                   └─► Switch callback
        calendario ─► Borrar calendario anterior + Armar calendario ─► Enviar calendario
        reporte    ─► Borrar calendario anterior + Get transacciones cal ─► Armar reporte calendario ─► Enviar reporte calendario
        ignorar    ─► (días vacíos, encabezados: no hace nada)
```

El estado vive en el `callback_data` de cada botón (máx. 64 bytes; aquí 24):

| `callback_data` | Significado |
|---|---|
| `cs:AAAA-MM` | Navegar el calendario de **inicio** a otro mes |
| `ps:AAAA-MM-DD` | Se eligió la fecha de inicio → se muestra el calendario de **fin** |
| `ce:AAAA-MM:INICIO` | Navegar el calendario de fin a otro mes (recuerda el inicio) |
| `pe:INICIO:FIN` | Se eligió la fecha final → se genera el reporte (si FIN < INICIO se intercambian) |
| `q:hoy` · `q:semana` · `q:mes` | Atajos de rango |
| `n` | Botón decorativo (encabezado, días vacíos o anteriores al inicio) |

El teclado (9 filas: navegación, días de la semana, 6 semanas y atajos) lo construye el nodo de código `Armar calendario` y el nodo Telegram lo pinta con expresiones. Cada paso envía un calendario nuevo y borra el anterior para no llenar el chat.

### 3.3.3 Botones bajo cada gasto

`Calcular alertas` genera un mensaje por gasto guardado (con el `id` de la fila creada) y `Enviar gasto guardado` lo envía con dos botones. Los toques entran por la misma rama de callbacks:

| `callback_data` | Acción |
|---|---|
| `mc:ID` | Muestra el menú de categorías (`Menú categorías`) |
| `ct:ID:categoria` | `Actualizar categoría` (solo si el gasto es del usuario) → `Confirmar cambio` |
| `mp:ID` | Muestra el menú de método de pago (efectivo, tarjeta, transferencia, otro) |
| `pm:ID:metodo` | `Actualizar método de pago` → `Confirmar cambio` |

Al elegir, se borra el menú (`Borrar mensaje anterior`) y se confirma con un mensaje. El método de pago se guarda en la columna nueva `transacciones.metodo_pago`.

### 3.3.4 Modo inline

El `Telegram Trigger` también alimenta `Es inline`, que deja pasar `inline_query` y `chosen_inline_result`:

```
inline_query ─► Parsear inline ─► Es registro inline ─(no)─► Get transacciones inline ─► Get presupuestos inline
                                                            ─► Armar resultados inline ─► Responder inline (answerInlineQuery)
chosen_inline_result ─► Parsear inline ─► Es registro inline ─(sí)─► Crear gasto inline ─► Confirmar gasto inline
```

- `@bot 5 almuerzo` o `@bot almuerzo 5.50`: ofrece el resultado *Registrar $5.00 en comida*; al elegirlo, Telegram envía `chosen_inline_result` y el gasto se guarda (hace falta `/setinlinefeedback`).
- `@bot saldo` (o vacío): muestra gastado, presupuesto total, lo que queda y el desglose por categoría.
- La categoría se asigna por palabras clave (almuerzo → comida, taxi → transporte, etc.) y cae en `otros`; el modo inline **no** usa el LLM.
- El mensaje de confirmación llega al chat privado con el bot.

### 3.3.5 Botones que editan el mensaje

Los botones bajo cada gasto **editan el mismo mensaje** en lugar de enviar mensajes nuevos:

| callback_data | Acción |
|---|---|
| `mc:ID` / `mp:ID` | Muestra el teclado de categorías / de método de pago |
| `ct:ID:cat` / `pm:ID:metodo` | Actualiza la categoría o el método de pago en Supabase y refresca el texto |
| `x:ID` → `xx:ID` | Pide confirmación ("Sí, borrar" / "No") y luego borra el gasto |
| `v:ID` | Volver al teclado principal |

Cada `update`/`delete` filtra por `id` **y** `telegram_user_id`, así nadie puede editar gastos de otra persona. El mensaje "Gasto guardado" incluye el comercio cuando se leyó de un ticket, y la validación del ticket revisa `subtotal + IVA - descuento + propina = total` además de la suma de artículos.

### 3.4 Alertas de presupuesto

Después de guardar un gasto, `Calcular alertas` compara lo gastado en el mes en curso por categoría contra el tope de `presupuestos` y añade al mensaje:
`⚠️ Llevas el 85 % de tu presupuesto de comida` (≥ 80 %) o `🚨 Superaste tu presupuesto de comida` (≥ 100 %).

### 3.5 `Schedule Trigger` (resumen semanal)

`Schedule Trigger` (cada semana) → `Get usuarios` → `Get transacciones1` → `Code in JavaScript` → `Send a text message7`.
El código agrupa por usuario los últimos 7 días, compara contra los 7 anteriores y envía total, desglose por categoría, variación porcentual y mayor gasto. Si un usuario no registró nada, recibe un mensaje de ánimo.

## 4. Esquema relacional de la base de datos

```mermaid
erDiagram
    USUARIOS ||--o{ TRANSACCIONES : "registra (lógica)"
    USUARIOS ||--o{ PRESUPUESTOS  : "define (lógica)"

    USUARIOS {
        text telegram_user_id PK
        text nombre
        text username
        timestamptz fecha_registro "default now()"
    }
    TRANSACCIONES {
        bigint id PK "identity"
        date fecha "NOT NULL"
        numeric monto "NOT NULL"
        text categoria
        text descripcion
        text telegram_user_id "NOT NULL"
        timestamptz registrado_en "default now()"
        text metodo_pago "efectivo, tarjeta, transferencia, otro"
    }
    PRESUPUESTOS {
        bigint id PK "identity"
        text telegram_user_id "NOT NULL"
        text categoria "NOT NULL"
        numeric monto "NOT NULL"
    }
```

### Diccionario de datos

**`usuarios`** — un registro por usuario de Telegram (se crea con `/start`).

| Columna | Tipo | Nulo | Clave | Descripción |
|---|---|---|---|---|
| `telegram_user_id` | text | No | PK | ID numérico de Telegram guardado como texto |
| `nombre` | text | Sí | | `from.first_name` |
| `username` | text | Sí | | `from.username` (vacío si no tiene) |
| `fecha_registro` | timestamptz | Sí | | `default now()` |

**`transacciones`** — un registro por gasto.

| Columna | Tipo | Nulo | Clave | Descripción |
|---|---|---|---|---|
| `id` | bigint (identity) | No | PK | Se usa para `/borrar` |
| `fecha` | date | No | | Fecha del gasto (hoy si el usuario no indica otra) |
| `monto` | numeric | No | | Monto en dólares |
| `categoria` | text | Sí | | `comida`, `transporte`, `servicios`, `salud`, `ocio`, `ropa`, `otros` |
| `descripcion` | text | Sí | | Texto libre extraído por el LLM |
| `telegram_user_id` | text | No | FK lógica → `usuarios` | Dueño del gasto |
| `registrado_en` | timestamptz | Sí | | `default now()` |
| `metodo_pago` | text | Sí | | Se llena con el botón *Método de pago* (efectivo, tarjeta, transferencia, otro) |

**`presupuestos`** — tope mensual por categoría y usuario.

| Columna | Tipo | Nulo | Clave | Descripción |
|---|---|---|---|---|
| `id` | bigint (identity) | No | PK | |
| `telegram_user_id` | text | No | FK lógica → `usuarios` | |
| `categoria` | text | No | | Una de las 7 categorías o `total` (tope de todo el mes) |
| `monto` | numeric | No | | Tope mensual |

### Relaciones

- `usuarios 1 ── N transacciones` y `usuarios 1 ── N presupuestos`, unidas por `telegram_user_id`.
- **No hay claves foráneas declaradas** en la base actual. Es intencional: el flujo permite registrar gastos antes de ejecutar `/start`. `database/schema.sql` incluye las FK como líneas comentadas por si prefieres integridad referencial.
- `presupuestos` no tiene restricción única `(telegram_user_id, categoria)`; el flujo simula un *upsert* con **`Delete a row` + `Create a row2`**.
- Todos los nodos filtran por `telegram_user_id`: cada usuario solo ve y borra sus propios datos.

## 5. Configuración de webhooks y credenciales

### 5.1 Telegram Trigger (webhook)

1. Crea el bot con [@BotFather](https://t.me/BotFather) (`/newbot`) y copia el token.
2. En n8n crea la credencial **Telegram API** y pega el token.
3. En el nodo `Telegram Trigger`: *Updates* = `message`, `callback_query` (toques de botón), `inline_query` y `chosen_inline_result` (modo inline), sin campos adicionales.
4. **Modo inline (BotFather):** `/setinline` → escribe un texto de ayuda (por ejemplo `5 almuerzo`) y, para que el gasto se guarde al elegir el resultado, `/setinlinefeedback` → **Enabled** (100 %).
5. **Activa (publica) el workflow.** Al activarlo n8n llama a `setWebhook` de Telegram con la URL de producción:
   `https://<TU_HOST>/webhook/<webhookId-del-nodo>/webhook`
6. Requisitos del webhook:
   - Debe ser **HTTPS** con certificado válido y accesible desde internet.
   - Un bot solo admite **un webhook a la vez**: si tienes dos workflows (o dos instancias) con el mismo token, el último en activarse gana y el otro deja de recibir mensajes.
   - Si n8n está detrás de un proxy o en local, define `WEBHOOK_URL=https://tu-dominio/` para que n8n registre la URL pública correcta.
   - La URL de *Test* solo funciona mientras el botón **Execute workflow** está activo; la de *Production*, mientras el workflow esté activo.
7. Verificación rápida: `https://api.telegram.org/bot<TOKEN>/getWebhookInfo` debe mostrar tu URL y `pending_update_count` bajo.

### 5.2 Credenciales de n8n

| Credencial en n8n | Tipo | Se usa en | Dónde obtenerla |
|---|---|---|---|
| Telegram account | `telegramApi` | Trigger y todos los nodos de envío / descarga | BotFather |
| Groq account | `groqApi` | `Groq Chat Model`, `Groq Chat Model1` | console.groq.com → API Keys |
| Google Gemini(PaLM) Api account | `googlePalmApi` | `Analyze an image`, `Analyze document`, `Analyze audio` | aistudio.google.com → API key |
| Supabase account 2 | `supabaseApi` | Todos los nodos Supabase | Supabase → Project Settings → API (Project URL + `service_role` key) |

- **Supabase:** el nodo `Create a row` de `transacciones` usa *Use Custom Schema* (esquema `public`). Las tablas deben existir antes de ejecutar el flujo (`database/schema.sql`).
- **QuickChart:** API pública; el gráfico se construye como una URL `https://quickchart.io/chart?...` que Telegram descarga al recibir `sendPhoto`. No requiere clave.
- **Zona horaria:** los nodos de código usan `America/Guayaquil` para "hoy", "semana" y "mes". Cámbiala en los `toLocaleDateString` si despliegas en otro país.
- `.env.example` lista todas las variables como referencia. n8n guarda las credenciales cifradas en su base de datos; el `.env` solo importa para parámetros del servidor (`WEBHOOK_URL`, `GENERIC_TIMEZONE`, etc.).

## 6. Instalación y despliegue

### Paso 1 · Base de datos
1. Crea un proyecto en [Supabase](https://supabase.com).
2. Abre **SQL Editor**, pega el contenido de `database/schema.sql` y ejecútalo.

### Paso 2 · n8n

**Opción A: n8n Cloud** (la usada en este proyecto): crea una cuenta en n8n.cloud y continúa en el Paso 3.

**Opción B: auto-hospedado con Docker** (local o servidor / Railway):

```bash
docker run -it --rm --name n8n -p 5678:5678 \
  -e WEBHOOK_URL=https://TU-DOMINIO-PUBLICO/ \
  -e GENERIC_TIMEZONE=America/Guayaquil \
  -v n8n_data:/home/node/.n8n \
  docker.n8n.io/n8nio/n8n
```

Para pruebas en local expón el puerto con un túnel HTTPS (`ngrok http 5678` o `cloudflared tunnel --url http://localhost:5678`) y usa esa URL en `WEBHOOK_URL`. En Railway basta con desplegar la imagen de n8n y definir `WEBHOOK_URL` con el dominio que Railway asigna.

### Paso 3 · Importar el workflow
1. En n8n: **Workflows → Import from File** y selecciona `workflows/workflow_principal.json` (impórtalo como workflow nuevo).
2. Crea las 4 credenciales de la sección 5.2 y asígnalas donde n8n marque nodos en rojo.
3. Revisa que los nodos Supabase apunten a las tablas `usuarios`, `transacciones` y `presupuestos`.

### Paso 4 · Activar y probar
1. Pulsa **Publish / Active** (esto registra el webhook en Telegram).
2. Escribe a tu bot: `/start`, luego `Almuerzo $4.50`, una foto de un ticket, `/report`, `/grafico`, `/presupuesto comida 100`.
3. Si no responde, revisa **Executions** en n8n y `getWebhookInfo`.

> El workflow importado incluye notas adhesivas (*Sticky Notes*) que documentan cada bloque dentro del propio lienzo.

## 7. Comandos del bot

| Comando | Descripción |
|---|---|
| `/start` | Mensaje de inicio y alta del usuario |
| `/help` | Ayuda y lista de comandos |
| `/register_spent <detalle>` | Registra un gasto. Ej.: `/register_spent 5 almuerzo` |
| `/report` · `/report semana` · `/report mes` · `/report AAAA-MM-DD` | Gastos por periodo |
| `/grafico` · `/grafico semana` | Gráfico circular por categoría |
| `/presupuesto <categoria> <monto>` · `/presupuesto total <monto>` | Tope mensual por categoría o de todo el mes |
| `/consejos` | Consejos de ahorro generados por IA |
| `/gastos` | Últimos gastos, numerados |
| `/borrar <n>` · `/borrar ultimo` · `/borrar todo` | Borra un gasto, el último o todos (pide confirmación) |

Además: texto libre, foto/imagen de ticket, PDF y notas de voz, y el modo inline (`@tu_bot 5 almuerzo`, `@tu_bot saldo`).

## 8. Estructura del repositorio

```
.
├── README.md
├── .env.example
├── .gitignore
├── database/
│   └── schema.sql              # tablas en Supabase
├── docs/
│   └── demo/
│       ├── demo_gydeon.mp4     # video demo
│       ├── ticket_correcto.png # ticket de prueba que cuadra
│       └── ticket_con_error.png# ticket de prueba que no cuadra
└── workflows/
    └── workflow_principal.json # workflow de n8n
```

## 9. Limitaciones conocidas

- **Validación de sumas:** solo aplica a tickets con artículos desglosados. Depende de que Gemini lea bien los precios y de que el modelo no omita líneas (por ejemplo, un ticket con redondeo o un cargo que no figure como línea puede dar un falso "no cuadra"; en ese caso se registra con `/register_spent`).
- **Calidad de OCR:** depende de la imagen (iluminación, enfoque) y del modelo `gemini-3.5-flash-lite`.
- **Método de pago:** si la base ya existía, ejecuta `alter table public.transacciones add column if not exists metodo_pago text null;` antes de usar el botón.
- **Modo inline:** requiere activarlo en BotFather y solo reconoce montos con formato simple (`5 almuerzo`, `almuerzo 5.50`).
- **Sin FK declaradas** entre las tablas (ver sección 4).
- **Un solo webhook por bot:** no se pueden tener dos versiones del flujo activas con el mismo token.
- `/gastos` muestra solo los últimos 20 y `/grafico` solo mes o semana.

## 10. Seguridad

- **No publiques credenciales.** El JSON de este repositorio no incluye claves ni tokens: solo referencias al nombre de cada credencial. Si alguna vez pegaste tokens o claves en el lienzo de n8n, en chats o en commits, **regénéralas** (BotFather `/revoke`, Groq, Google AI Studio, Supabase).
- Usa la `service_role` key de Supabase solo dentro de n8n (nunca en frontend ni en el repositorio).
- Los datos de cada usuario se aíslan por `telegram_user_id` en todas las consultas.

## Despliegue en Railway (opcional)

Para tener el bot siempre activo sin tu computadora:

1. En [railway.app](https://railway.app) crea un proyecto desde la plantilla **n8n** (o un servicio con la imagen `n8nio/n8n`).
2. En *Variables* define: `N8N_HOST` (el dominio público que da Railway), `N8N_PROTOCOL=https`, `WEBHOOK_URL=https://TU-DOMINIO/`, `N8N_ENCRYPTION_KEY` (cadena larga aleatoria, **guárdala**), `GENERIC_TIMEZONE=America/Guayaquil` y `TZ=America/Guayaquil`.
3. Agrega un volumen en `/home/node/.n8n` para no perder workflows ni credenciales.
4. Abre el dominio, crea el usuario, importa `workflows/workflow_principal.json`, asigna tus credenciales y **publica**.
5. Telegram solo envía webhooks por HTTPS: `WEBHOOK_URL` debe ser el dominio público; al publicar, n8n registra el webhook solo.
6. Si usas la versión local con túnel (ngrok/cloudflared), el túnel debe estar activo mientras dure la demo.

Los tickets de prueba están en `docs/demo/`.
