# Guía paso a paso — Personal Expense Copilot (Grupo 5) en n8n Cloud

Orden recomendado: **1 → 5** para dejar el bot funcionando y después **6 → 10** para los entregables.
Tiempo estimado: 2–3 h para dejar el bot funcionando; el resto depende de las pruebas y de la grabación.

---

## PASO 1 — Crear el bot de Telegram (5 min)

1. En Telegram abre **@BotFather** → `/newbot`.
2. Ponle un nombre (ej. `Gastos Grupo 5`) y un usuario que termine en `bot` (ej. `gastos_grupo5_bot`).
3. Copia el **token** (`123456:ABC...`). **No lo subas a GitHub ni lo pongas en las diapositivas.**
4. Registra los comandos: `/setcommands` → elige tu bot → pega:
   ```
   report - Gastos de un día (ej. /report 2026-12-10)
   resumen - Resumen de los últimos 7 días con gráfico
   grafico - Gráfico por categoría (semana o AAAA-MM)
   presupuesto - Cómo vas con tu presupuesto del mes
   history - Tus últimos 10 gastos
   promedio - Promedios y proyección del mes
   register_spent - Registrar un gasto (ej. /register_spent 5 almuerzo)
   help - Ayuda
   ```
5. ⚠️ **Un bot solo puede tener un webhook.** Si cada integrante quiere probar en su propio n8n, cada uno necesita **su propio bot y token**. Para la demo final usen **una sola** cuenta de n8n con **un solo** bot.

## PASO 2 — Crear la base de datos en Supabase (15 min)

1. Entra en **https://supabase.com** → *Start your project* → inicia sesión con GitHub.
2. **New project** → nombre `gastos-grupo5`, contraseña de base de datos (guárdala), región **East US (North Virginia)**, plan **Free** → *Create new project* (tarda ~2 min).
3. Menú izquierdo **SQL Editor → New query** → pega TODO el contenido de `database/sql/schema.sql` → **Run**. Debe decir *Success. No rows returned*.
4. **New query** otra vez → pega `database/sql/datos_iniciales.sql` → **Run**. Carga los 2 usuarios, las 13 transacciones y los 7 artículos de tu Google Sheets.
   - Para ver esos datos desde tu Telegram, al final del archivo hay un `update` para poner tu id real (lo obtienes escribiendo a **@userinfobot**).
5. **Table Editor**: verifica `usuarios` (2), `categorias` (9, con tipo y presupuesto), `transacciones` (13) y `transaccion_items` (7).
6. **Database → Schema Visualizer** → toma una **captura del diagrama** (va al README y a las diapositivas).
7. **Project Settings → Data API / API Keys** y copia:
   - **Project URL**: `https://abcdxyz.supabase.co` → el id del proyecto es `abcdxyz`.
   - **service_role key** (secreta). **No la subas a GitHub ni la muestres en el video.**

## PASO 3 — Clave de Gemini (5 min)

1. Entra en **https://aistudio.google.com/apikey** con una cuenta de Google → *Create API key*.
2. Copia la clave. El plan gratuito alcanza para la demo (tiene límite de solicitudes por minuto; si ves error 429, espera un minuto).

## PASO 4 — Importar y configurar el flujo en n8n Cloud (30–45 min)

### 4.1 Importar
1. Entra a tu espacio de n8n Cloud (`https://<tu-usuario>.app.n8n.cloud`).
2. **Overview → Create Workflow**.
3. Menú **`…`** (arriba a la derecha) → **Import from File…** → elige `workflows/CIAP_final_supabase.json`.
   En el lienzo cada sección tiene una **nota** que explica qué hace (① Entrada, ② Comandos, ③ Visión, ④ Voz y texto, ⑤ Interpretar, ⑥ Validación y guardado, ⑦ Consultas con memoria) y una nota **⚙️ LEER PRIMERO** con este mismo resumen de configuración.
4. Guarda (**Ctrl + S**). Si tenían el flujo viejo `CIAP_integrado` activo, **desactívenlo** (si no, se pelean por el webhook del bot).

### 4.2 Zona horaria
- Menú **`…` → Settings** del flujo → **Timezone = America/Guayaquil** → Save.
  (Esto afecta "hoy", "ayer" y la hora de `registrado_en`).

### 4.3 Credenciales (se crean una vez y se reutilizan)
Abre cada nodo que tenga un triángulo rojo ⚠️ y en **Credential to connect with** elige **Create new credential**:

| Credencial | Dónde se crea | Qué poner |
|---|---|---|
| **Telegram API** | nodo *Telegram Trigger* | Access Token = el token del Paso 1 |
| **Google Gemini (PaLM) API** | nodo *Foto - leer ticket (visión)* | API Key = la clave del Paso 3 (Host se deja igual) |
| **Supabase API** | nodo *Guardar gasto (Supabase)* → *Credential for Supabase API* | Host = Project URL (`https://abcdxyz.supabase.co`), Service Role Secret = la clave `service_role` |

Después asigna la **misma** credencial en todos los nodos del mismo tipo:

- **Telegram API (13 nodos):** Telegram Trigger, Foto - descargar, PDF - descargar, Voz - descargar, Responder ayuda, Responder error de comando, Responder formato no soportado, Enviar gráfico, Responder reporte, Responder gasto, Responder consulta, Responder no entendido.
- **Gemini (5 nodos):** Foto - leer ticket (visión), PDF - leer factura, Voz - transcribir, Texto - extraer o clasificar, **Gemini Chat Model** (este último es el que cuelga debajo de *Agente consultas*).
- **Supabase (3 nodos HTTP Request):** Guardar gasto (Supabase), Cmd - Leer gastos, Consulta - Leer gastos. En cada uno: *Authentication = Predefined Credential Type*, *Credential Type = Supabase API*, y elige tu credencial.

### 4.4 Apuntar a SU proyecto de Supabase
En los **3 nodos HTTP** (*Guardar gasto (Supabase)*, *Cmd - Leer gastos*, *Consulta - Leer gastos*), en el campo **URL** cambia `TU-PROYECTO` por el id de tu proyecto:
`https://abcdxyz.supabase.co/rest/v1/rpc/registrar_gasto` (o `.../rpc/gastos_usuario`).

### 4.5 Modelos de Gemini
- Si en *Foto - leer ticket*, *PDF - leer factura* o *Voz - transcribir* aparece error con `gemini-3-flash-preview`, ábrelo y en **Model** elige el modelo Flash más reciente que te muestre la lista.
- *Texto - extraer o clasificar* y *Gemini Chat Model* usan `gemini-2.5-flash`.

### 4.6 Publicar
1. Guarda.
2. Activa el flujo con el interruptor **Active / Publish** (arriba a la derecha).
   n8n Cloud registra solo el webhook en Telegram (ya es HTTPS público; **no** se necesita ngrok).
3. Verifica en el navegador: `https://api.telegram.org/bot<TOKEN>/getWebhookInfo` → `url` debe apuntar a `...app.n8n.cloud/webhook/...` y `last_error_message` debe estar vacío.

> **Pruebas con "Execute workflow":** el botón de prueba cambia temporalmente el webhook a la URL de test. Al terminar de probar, **desactiva y vuelve a activar** el flujo para que Telegram regrese a la URL de producción.

## PASO 5 — Probar el bot (30 min)

Escribe al bot en este orden y revisa en **Executions** (menú izquierdo) cualquier ejecución en rojo:

| # | Envía | Debe responder |
|---|---|---|
| 1 | `/start` | Mensaje de ayuda |
| 2 | `Almuerzo $4.50` | ✅ Registré $4.50 en Comida… (en Supabase → Table Editor aparece la fila en `transacciones` y tu usuario en `usuarios`) |
| 3 | `taxi 3,50 ayer` | Fecha de ayer, categoría Transporte |
| 4 | Nota de voz: "pagué veinte dólares de internet" | Servicios $20.00 |
| 5 | Foto de un ticket real | ✅ con artículos, subtotal + IVA |
| 6 | Foto de un ticket arrugado o con poca luz | ✅ o ⚠️ en revisión |
| 7 | Un PDF de factura electrónica | ✅ registrado con fuente `pdf` |
| 8 | `¿Cuánto he gastado este mes?` | Total del mes |
| 9 | `¿y cuánto de eso fue en comida?` | Solo Comida del mes (**prueba de memoria**) |
| 10 | `/resumen` | Gráfico de barras + texto |
| 11 | `/grafico` y `/grafico semana` | Gráfico de pastel |
| 12 | `/report` y `/report 2026-12-01` | Reporte del día |
| 13 | `/history` y `/promedio` | Texto |
| 13b | `Tengo $200 para este mes` → `comida 80, transporte 40` → `listo` | El bot pregunta cómo repartir y guarda tu presupuesto |
| 13c | `/presupuesto` | Lista 🟢🟡🔴 por categoría + gráfico gastado vs presupuesto |
| 14 | Un sticker | "Solo puedo procesar…" |
| 15 | `hola` | "No entendí…" |

**Probar la alerta de descuadre:** escribe
`Factura Supermaxi subtotal 10.00 iva 1.50 total 15.00` → debe responder ⚠️ con la diferencia y la fila queda con `estado = revision` (puedes verlas todas en la vista `v_descuadres`).

**Errores típicos**
- *Nada responde:* flujo no activo, otro flujo/otro n8n usa el mismo bot, o revisa `getWebhookInfo`.
- *Error 429 en Gemini:* límite del plan gratuito; espera 1 minuto.
- *"No pude guardar el gasto en la base de datos"*: revisa en **Executions** el nodo *Guardar gasto (Supabase)*. `404` = URL mal escrita o no ejecutaste `schema.sql`; `401` = credencial Supabase incorrecta (debe ser la `service_role`, no la `anon`).
- *`/report` dice que no tienes gastos y sí los hay:* mismo caso en *Cmd - Leer gastos*.

## PASO 6 — Revisar la base de datos para la entrega

Ya quedó hecha en el Paso 2. Para la presentación y el README:
1. Captura del **Schema Visualizer** (relaciones usuarios → transacciones → items, y categorías).
2. En **SQL Editor** prueben las vistas y guarden capturas:
   ```sql
   select * from v_gasto_mensual_categoria;
   select * from v_descuadres;
   ```
3. `select * from v_presupuesto_mes;` reemplaza la hoja *Resumen* del Google Sheets (gastado vs presupuesto por categoría).

## PASO 7 — Repositorio en GitHub

1. En GitHub → **New repository** → nombre `personal-expense-copilot-grupo5` → Public → **sin** README (ya lo tienen).
2. En PowerShell (cambia `<usuario>`):
   ```powershell
   Copy-Item -Recurse "C:\Users\salom\OneDrive\Documents\GitHub\Requerimientos-As-ncronos\gastos-bot-grupo5" "C:\Users\salom\OneDrive\Documents\GitHub\personal-expense-copilot-grupo5"
   cd "C:\Users\salom\OneDrive\Documents\GitHub\personal-expense-copilot-grupo5"
   git init
   git add .
   git commit -m "Bot de gastos: flujo n8n, esquema SQL y README"
   git branch -M main
   git remote add origin https://github.com/<usuario>/personal-expense-copilot-grupo5.git
   git push -u origin main
   ```
3. **Después de terminar de ajustar el flujo en n8n**, expórtalo de nuevo (**`…` → Download**) y reemplaza `workflows/CIAP_final_supabase.json`. El archivo exportado **no** contiene tokens ni claves (solo los nombres de las credenciales), así que se puede subir.
4. Agreguen al repo:
   - `docs/diagrama_bd.png` (captura del Paso 6.3) y `docs/flujo_n8n.png` (captura del lienzo de n8n).
   - `docs/resultados_pruebas.md` con la tabla del Paso 8.
   - `video/` o el enlace al video (si pesa más de 100 MB, súbanlo a YouTube/Drive y pongan el enlace en el README).
   - Los nombres de los integrantes al inicio del README.

## PASO 8 — Pruebas de evaluación (lo que pide el documento)

**a) Precisión de extracción en tickets reales** — junten 15–20 tickets de comercios distintos (supermercado, farmacia, restaurante, gasolinera, tienda, factura PDF) y algunos arrugados o con poca luz. Llenen:

| # | Comercio real | Tipo (foto/PDF, condición) | ¿Comercio OK? | ¿Fecha OK? | ¿Total OK? | ¿Categoría razonable? | ¿Validación correcta? |
|---|---|---|---|---|---|---|---|

Al final calculen el % de aciertos por columna. Esto va al README y a las diapositivas.

**b) Clasificación de texto** — 20 frases cotidianas ("pagué la luz 25", "cine 8", "farmacia 12,40"…) y anoten si la categoría fue razonable.

**c) Consultas** — comparen la respuesta de "¿cuánto gasté este mes?" con `select * from v_gasto_mensual_categoria` en Supabase o con `/grafico`. Deben coincidir.

## PASO 9 — Diapositivas (10–12 láminas)

1. Título, integrantes, materia.
2. Problema: registrar gastos es tedioso; la idea del copiloto.
3. Demo rápida: capturas del chat (texto, foto, gráfico).
4. Arquitectura: captura del flujo de n8n con las 4 entradas (texto, voz, foto, PDF).
5. **Pipeline de visión**: foto → Telegram → Gemini (prompt para tickets arrugados/poca luz) → JSON → validación.
6. Prompt de visión: reglas clave (no inventar, TOTAL A PAGAR, fecha día/mes/año, legibilidad).
7. Validaciones de integridad: subtotal + IVA = total, suma de artículos, ejemplo de alerta ⚠️.
8. Modelo de datos: diagrama de Supabase (usuarios, categorías, transacciones, items).
9. Consultas con memoria: ejemplo "este mes" → "¿y en comida?" y por qué los totales se calculan en JS.
10. Reportes con QuickChart: gráfico de pastel y de barras.
11. Resultados de las pruebas (% de aciertos) y limitaciones.
12. Conclusiones y trabajo futuro (presupuestos, alertas, migración completa a Supabase).

## PASO 10 — Video demo (3–5 min)

Graben la pantalla del celular o de Telegram Desktop junto con n8n y Supabase (OBS o la grabadora de Windows `Win + Alt + R`):

1. (0:00) Presentación y `/start`.
2. (0:20) Texto: `Almuerzo $4.50` → mostrar la fila nueva en Supabase (Table Editor → transacciones).
3. (0:50) Nota de voz.
4. (1:20) Foto de un ticket real → respuesta con artículos y "cuadra con el total".
5. (2:00) Ticket con descuadre → alerta ⚠️ y fila en `revision`.
6. (2:40) Preguntas con memoria: "¿Cuánto he gastado este mes?" → "¿y cuánto de eso fue en comida?".
7. (3:20) `/resumen` y `/grafico` → gráficos en el chat.
8. (3:50) Mostrar brevemente el flujo en n8n y la pestaña **Executions**.

## Lista de verificación final

- [ ] Bot responde a texto, voz, foto y PDF
- [ ] Alerta ⚠️ de descuadre funciona
- [ ] Preguntas de seguimiento usan memoria
- [ ] `/resumen` y `/grafico` muestran gráficos
- [ ] `schema.sql` ejecutado en Supabase + captura del diagrama y de las vistas
- [ ] Repo en GitHub con README, flujo JSON exportado, SQL, capturas y resultados de pruebas
- [ ] Diapositivas
- [ ] Video demo en el repo (o enlace)
- [ ] Ningún token ni clave subido al repo
