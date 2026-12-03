# Personal Expense Copilot: Gestor de Gastos y Facturas Personales por Telegram

**Proyecto 5 · Grupo 5 · ESPOL** · Entrega final: 18 de diciembre de 2026

Un bot de Telegram que registra gastos personales a partir de **texto, fotos de facturas, PDF y notas de voz**,
valida la información con código, la guarda por usuario y permite consultarla con comandos.
Está construido en **n8n** (Community, autoalojado en Docker) con **Gemini** como modelo de lenguaje.

**Equipo:** Doménica Bolaños · Melisa · Kelvin

---

## Contenido

1. [Qué hace](#qué-hace)
2. [Arquitectura](#arquitectura)
3. [Comandos del bot](#comandos-del-bot)
4. [Validación de integridad](#validación-de-integridad)
5. [Base de datos relacional](#base-de-datos-relacional)
6. [Configuración del webhook de Telegram](#configuración-del-webhook-de-telegram)
7. [Cómo ejecutarlo](#cómo-ejecutarlo)
8. [Alternativas a Gemini para imágenes y audio](#alternativas-a-gemini-para-imágenes-y-audio)
9. [Pruebas](#pruebas)
10. [Estado del proyecto](#estado-del-proyecto)
11. [Estructura del repositorio](#estructura-del-repositorio)
12. [Seguridad](#seguridad)

---

## Qué hace

- Recibe mensajes de Telegram y los **enruta por tipo** (texto, foto, imagen como archivo, PDF, nota de voz, audio).
- **Extrae** comercio, categoría, fecha, subtotal, IVA y total con un modelo de lenguaje.
- **Valida en código**, no en el modelo, que los números cuadren (subtotal + IVA = total) y que la categoría y la fecha sean válidas.
- **Guarda** cada gasto asociado al usuario de Telegram, con un `id` consecutivo y un estado (`confirmado` o `revision`).
- Responde con una confirmación y permite **consultar** los gastos por fecha.

> Regla de diseño: el modelo **interpreta** el mensaje; el **código calcula y valida** los números.

## Arquitectura

```
Usuario (Telegram)
      │  mensaje
      ▼
Telegram Trigger ──► Switch (ruteo por tipo / comando)
                        │
      ┌─────────────────┼──────────────────────────────┐
      ▼                 ▼                              ▼
  Comandos          Archivos (foto, PDF, voz)       Texto de gasto
 /help /start       Get a file → lectura            Edit Fields
 /report            (Gemini u OCR/voz alterno)      (campo "entrada")
      │                 └──────────────┬───────────────┘
      │                                ▼
      │                         Message a model  (Gemini 2.5 Flash)
      │                                ▼
      │                      Code in JavaScript  (validación)
      │                                ▼
      │            Leer Usuarios y Transacciones → Calcular IDs
      │                                ▼
      │                 Guardar Usuario → Guardar transacción
      │                                ▼
      │                         Responder gasto
      ▼
 Consulta por fecha → Responder mensaje
```

**Contrato entre nodos:** todas las ramas de entrada entregan un campo `entrada` (texto) al nodo del modelo. Así se puede cambiar
el proveedor de lectura de imágenes o audio sin tocar la validación ni el guardado.

| Componente | Herramienta |
|---|---|
| Orquestación | n8n Community (Docker) |
| Canal | Telegram Bot API (webhook) |
| Modelo de lenguaje | Gemini 2.5 Flash |
| Persistencia actual del workflow | Google Sheets |
| Base de datos relacional | Supabase (PostgreSQL), ya migrada |
| Exposición del webhook en local | ngrok (dominio estático gratuito) |

## Comandos del bot

| Comando | Descripción |
|---|---|
| `/help` · `/start` | Mensaje de bienvenida y lista de comandos |
| `/register_spent <detalle>` | Registra un gasto. Ej.: `/register_spent Almuerzo 5 en Frutanga` |
| `/report [AAAA-MM-DD]` | Gastos del usuario en una fecha, por categoría y con total. Sin fecha usa hoy |
| *(texto libre)* | `Almuerzo 5 en Frutanga` registra el gasto sin comando |
| *(foto, PDF o nota de voz)* | Se convierte a texto y se registra igual |
| `/history` | Últimos 10 gastos *(en desarrollo)* |
| `/resumen` | Resumen de los últimos 7 días *(en desarrollo)* |
| `/promedio` | Promedios por usuario *(en desarrollo)* |

Telegram solo admite minúsculas, números y guion bajo en los comandos, por eso se usa `/register_spent` y no `/register-spent`.

## Validación de integridad

El nodo de código aplica estas reglas antes de guardar:

| Regla | Si falla |
|---|---|
| El comercio debe existir | `estado = revision` |
| `total > 0` | `estado = revision` |
| La categoría debe estar en la lista permitida (Comida, Transporte, Servicios, Salud, Educación, Entretenimiento, Hogar, Compras, Otros) | Se guarda como `Otros` y queda en `revision` |
| La fecha debe tener formato `AAAA-MM-DD` (si falta, se usa hoy en hora de Ecuador) | `estado = revision` |
| `subtotal + iva` debe igualar `total` (tolerancia de 0,02) | `estado = revision` |

Un gasto con todas las reglas cumplidas queda como `confirmado` y `validado = TRUE`. Si el mensaje no es un gasto, no se registra.
La base de datos refuerza lo anterior con restricciones propias (ver más abajo).

## Base de datos relacional

Las pestañas de Excel/Google Sheets se convirtieron en tablas relacionales de **PostgreSQL en Supabase**.
Script completo: [`database/migracion_supabase.sql`](database/migracion_supabase.sql) · Documentación: [`database/esquema.md`](database/esquema.md).

```mermaid
erDiagram
  USUARIOS ||--o{ TRANSACCIONES : registra
  CATEGORIAS ||--o{ TRANSACCIONES : clasifica
  TRANSACCIONES ||--o{ ITEMS : contiene

  USUARIOS {
    int usuario_id PK
    bigint telegram_user_id UK
    text nombre
    text username
    char moneda
    timestamp creado_en
  }
  CATEGORIAS {
    text categoria PK
    text tipo
    numeric presupuesto_mensual
  }
  TRANSACCIONES {
    int id PK
    date fecha
    int usuario_id FK
    text categoria FK
    text comercio
    text descripcion
    numeric subtotal
    numeric iva
    numeric total
    char moneda
    text fuente
    text estado
    boolean validado
    text imagen_url
    timestamp registrado_en
  }
  ITEMS {
    int id_item PK
    int id_transaccion FK
    text descripcion
    numeric cantidad
    numeric precio_unitario
    numeric subtotal_item
  }
```

| Hoja de origen | Resultado en PostgreSQL |
|---|---|
| `Usuarios` | Tabla `usuarios` (`telegram_user_id` único) |
| `Categorias` | Tabla `categorias` (tipo y presupuesto mensual) |
| `Transacciones` | Tabla `transacciones` (FK a usuarios y categorías) |
| `Items` | Tabla `items` (FK a transacciones, borrado en cascada) |
| `Resumen` | Vista `resumen_mensual` (presupuesto contra gastado) |
| *(nueva)* | Vista `resumen_usuario_categoria` (totales y promedios por usuario) |

Integridad impuesta por la base: claves primarias y foráneas, `total > 0`, `estado` en (`confirmado`, `revision`),
`fuente` en (`texto`, `foto`, `voz`), `telegram_user_id` único y Row Level Security activado.

**Verificación de la migración:** 2 usuarios, 9 categorías, 23 transacciones y 7 ítems; suma de totales de **268,50**, igual que la hoja
original, y porcentajes de presupuesto idénticos en `resumen_mensual`.

## Configuración del webhook de Telegram

Cada bot de Telegram admite **un solo webhook**, por lo que solo debe haber **un workflow publicado** por bot.

1. Crear el bot con **@BotFather** (`/newbot`) y guardar el token. **El token no se sube al repositorio.**
2. Exponer n8n local con ngrok usando un dominio estático:

   ```bash
   ngrok http --url=<TU-DOMINIO>.ngrok-free.dev 5678
   ```

3. Iniciar n8n indicando la URL pública para que genere bien los webhooks:

   ```bash
   docker run -d --name n8n -p 5678:5678 \
     -v n8n_data:/home/node/.n8n \
     -e WEBHOOK_URL=https://<TU-DOMINIO>.ngrok-free.dev/ \
     -e GENERIC_TIMEZONE=America/Guayaquil \
     -e TZ=America/Guayaquil \
     docker.n8n.io/n8nio/n8n
   ```

4. En n8n crear la credencial de **Telegram** con el token del bot. El nodo `Telegram Trigger` registra el webhook solo:
   - Modo prueba (`Execute workflow`): URL `…/webhook-test/<id>/webhook`.
   - Modo producción (`Publish`): URL `…/webhook/<id>/webhook`.
5. Para dejar los comandos en el menú del bot, enviar a @BotFather `/setcommands` con:

   ```
   help - Ver los comandos disponibles
   report - Gastos de una fecha. Ej: /report 2026-11-27
   register_spent - Registrar un gasto. Ej: /register_spent 5 almuerzo
   history - Tus últimos 10 gastos
   resumen - Resumen de los últimos 7 días
   promedio - Tus promedios de gasto
   ```

6. Para reconectar Google (OAuth) hay que abrir n8n **por la dirección de ngrok**, no por `localhost`, o el callback devuelve *Unauthorized*.

## Cómo ejecutarlo

1. Instalar **Docker Desktop** y descargar **ngrok**.
2. Seguir la sección anterior para iniciar ngrok y n8n.
3. En n8n: **Create workflow → ⋯ → Import from file** y cargar el JSON de [`workflows/`](workflows/).
4. Reconectar las credenciales (Telegram, Gemini, Google Sheets o Supabase). Las credenciales no viajan en el JSON.
5. Crear la base de datos: abrir el **SQL Editor** de Supabase, pegar [`database/migracion_supabase.sql`](database/migracion_supabase.sql) y ejecutar.
6. Probar con **Execute workflow** y enviar un mensaje al bot. Publicar solo para la demostración.

## Alternativas a Gemini para imágenes y audio

La tarea pide investigar opciones distintas de Gemini para convertir imágenes, audio y voz a texto.
El análisis completo está en [`docs/alternativas_conversion.pdf`](docs/alternativas_conversion.pdf) (fuente LaTeX incluida).

| Formato | Opción propuesta | Alternativas evaluadas |
|---|---|---|
| Imagen y PDF | **OCR.space** (OCR clásico por API) | Tesseract, Google Cloud Vision, Azure |
| Voz y audio | **Groq con Whisper** | Vosk, Azure Speech, Google Speech-to-Text |

Gemini se mantiene como ruta de respaldo y de comparación. Los límites gratuitos de cada servicio cambian: verificarlos antes de la entrega.

## Pruebas

| Mensaje | Resultado esperado |
|---|---|
| `/help` | Lista de comandos |
| `/register_spent Almuerzo 5 en Frutanga` | `Registré $5 en Comida (Frutanga)` |
| `Pagué 14 en Fybeca, subtotal 12.17 e iva 1.83` | Confirmado en Salud |
| `Pagué 12 en Fybeca, subtotal 10 e iva 1` | A revisión: subtotal + iva no coincide con total |
| `Compré algo 12` | Categoría Otros |
| Nota de voz: «Gasté ocho dólares en el bus» | Registro en Transporte |
| `/report 2026-11-27` | Reporte de esa fecha con total por categoría |
| `/report 28/11/2026` | Aviso de formato de fecha inválido |

La evaluación formal de 20 a 30 casos por formato está planificada en el documento de alternativas.

## Estado del proyecto

| Entregable | Estado |
|---|---|
| Workflow integrado en n8n (ruteo, extracción, validación, guardado, `/help`, `/register_spent`, `/report`) | Implementado |
| Lectura de voz, foto y PDF con Gemini | Implementado (la foto se está conectando a la validación y al guardado) |
| Base relacional en Supabase con datos migrados y verificados | Implementado |
| Documento de alternativas a Gemini | Redactado |
| Workflow escribiendo en Supabase en lugar de Google Sheets | En progreso |
| `/history`, `/resumen`, `/promedio` | En progreso |
| Alternativas a Gemini implementadas (OCR.space, Groq Whisper) | Pendiente |
| Tabla `items` con validación de ítems contra subtotal en el flujo | Pendiente |
| Consultas conversacionales con memoria | Pendiente |
| Gráficos con QuickChart | Pendiente |
| Evaluación de 20 a 30 casos | Pendiente |
| Diapositivas y video de demostración | Pendiente |

## Estructura del repositorio

```
.
├── README.md
├── database/
│   ├── migracion_supabase.sql      esquema, datos, vistas y seguridad
│   ├── esquema.md                  diccionario de datos y verificación
│   └── origen_sheets/              CSV originales de Google Sheets
├── docs/
│   ├── alternativas_conversion.pdf propuesta de alternativas a Gemini
│   ├── alternativas_conversion.tex fuente LaTeX
│   └── guia_copiloto_gastos.pdf    guía de implementación
└── workflows/
    └── README.md                   cómo exportar y subir el JSON de n8n
```

## Seguridad

- **No se suben** tokens de Telegram, claves de Gemini, de Groq o de Supabase (`service_role`), ni contraseñas, ni el authtoken de ngrok.
- Las credenciales viven solo en n8n; los JSON exportados llevan únicamente el nombre y el ID de cada credencial.
- Antes de subir un workflow, comprobar que contenga `"pinData": {}` (sin datos de prueba).
- Las tablas de Supabase tienen Row Level Security activado: el workflow debe usar la conexión directa de Postgres o la clave `service_role`, nunca expuesta.
- Los archivos de `database/` incluyen datos de prueba (nombres e identificadores de Telegram del equipo). Si el repositorio es público, sustituirlos por datos ficticios.
