# Personal Expense Copilot: Gestor de Gastos y Facturas Personales por Telegram

**Proyecto 5 · Grupo 5 · ESPOL** · Entrega final: 18 de diciembre de 2026

Bot de Telegram **[@Gestor_de_gastos_05_bot](https://t.me/Gestor_de_gastos_05_bot)** que registra gastos personales a partir de
**texto, notas de voz, fotos de tickets y facturas en PDF**. Un modelo multimodal (Gemini) extrae los datos, el **código valida** que
los números cuadren, todo se guarda en **Supabase** por usuario y se puede consultar con comandos con **gráficos** o conversando.

**Equipo:** Doménica Bolaños · Melisa · Kelvin

> Resumen de una página: [`docs/RESUMEN.md`](docs/RESUMEN.md) · Pruebas: [`docs/plan_de_pruebas.md`](docs/plan_de_pruebas.md)

---

## Contenido

1. [Qué hace](#qué-hace)
2. [Últimos cambios](#últimos-cambios)
3. [Arquitectura](#arquitectura)
4. [Comandos y uso](#comandos-y-uso)
5. [Validación de integridad](#validación-de-integridad)
6. [Base de datos](#base-de-datos)
7. [Cómo ejecutarlo](#cómo-ejecutarlo)
8. [Alternativas a Gemini para imágenes y audio](#alternativas-a-gemini-para-imágenes-y-audio)
9. [Pruebas](#pruebas)
10. [Estado del proyecto](#estado-del-proyecto)
11. [Estructura del repositorio](#estructura-del-repositorio)
12. [Seguridad](#seguridad)

---

## Qué hace

| Función | Cómo se usa |
|---|---|
| **Registrar gastos** | Texto ("almuerzo 4.50"), nota de voz, foto del ticket o PDF de la factura |
| **Validar** | Revisa subtotal + IVA = total, suma de artículos, fecha y categoría; si algo no cuadra lo guarda "en revisión" y explica por qué |
| **Corregir con botones** | Debajo de cada gasto: *Cambiar categoría · Método de pago · Deshacer* (edita el mismo mensaje) |
| **Presupuesto** | "tengo 200" → el bot pregunta cómo repartirlo; el total es un **límite**; avisos al 80 % y al 100 % |
| **Reportes con gráficos** | `/report`, `/resumen`, `/grafico`, `/history`, `/promedio`, `/presupuesto` (QuickChart) |
| **Preguntas con memoria** | "¿cuánto gasté este mes?" → "¿y en comida?" |
| **Modo inline** | En cualquier chat: `@Gestor_de_gastos_05_bot 12 pizza`, con opción de dividir 50/50 |
| **Comprobantes** | Las fotos y PDF se guardan en Supabase Storage (bucket privado `comprobantes`) |

> Regla de diseño: el modelo **interpreta** el mensaje; el **código calcula y valida** los números.

## Últimos cambios

| Versión | Cambio |
|---|---|
| v5–v6 | Base de datos en **Supabase** (antes Google Sheets), comprobantes en Storage, presupuesto conversacional |
| v7–v9 | El presupuesto total es un **límite**; "tengo 15" y "reiniciar" siempre se reconocen; mensajes en lista corta; barras ▰▱ en `/presupuesto`; gráficos de anillo con el total al centro |
| v10 | **Botones** debajo de cada gasto (categoría, método de pago, deshacer) y **modo inline** con 50/50 |
| v11 | Arreglo cuando Gemini responde en varias partes (antes "almuerzo 6.50" daba "No entendí") |
| v12 | Código reescrito en estilo clásico (funciones con nombre, if/else, comentarios), sin `?.`, `??` ni ternarios; mismo resultado en 875 casos comparados |
| v13 | Notas explicativas por sección (① a ⑪) en el lienzo de n8n y nodos ordenados |

## Arquitectura

```mermaid
flowchart LR
  TG[Telegram Trigger] --> TU{Tipo de update}
  TU -->|toque de botón| BOT[Botones<br/>editar / borrar gasto] --> EDIT[Editar el mismo mensaje]
  TU -->|búsqueda inline| INL[Tarjetas<br/>Registrar · 50/50]
  TU -->|tarjeta elegida| INL2[(rpc/registrar_gasto_inline)] --> AV[Aviso privado con botones]
  TU -->|mensaje| SW{Ruteo por tipo<br/>de mensaje}
  SW -->|/report /history /resumen<br/>/promedio /grafico /presupuesto| CMD[Parsear y procesar comando] --> QC[Gráfico QuickChart + texto]
  SW -->|/help /start| HELP[Ayuda]
  SW -->|foto / imagen / PDF| VIS[Gemini visión]
  SW -->|voz / audio| AUD[Gemini transcribe] --> LLM
  SW -->|texto| LLM[Gemini: extrae o clasifica]
  VIS --> INT[Interpretar IA]
  LLM --> INT
  INT --> RUTA{Ruta IA}
  RUTA -->|gasto| VAL[Validar gasto JS] --> DB[(rpc/registrar_gasto)] --> R2[Confirmación con botones]
  RUTA -->|consulta| CTX[Totales precalculados] --> AG[Agente + memoria] --> R3[Respuesta]
  RUTA -->|presupuesto| PRE[(rpc/configurar_presupuesto)] --> R4[Reparto en lista]
  RUTA -->|otro| R5[No entendí]
  SW -->|sticker, video…| R6[Formato no soportado]
```

El lienzo de n8n tiene una **nota por sección** (① Entrada … ⑪ Modo inline) y una nota "⚙️ LEER PRIMERO" con la configuración.

| Componente | Herramienta |
|---|---|
| Orquestación | **n8n Cloud** (también funciona en n8n Community con Docker) |
| Canal | Telegram Bot API (webhook, botones *inline keyboard*, modo inline) |
| Modelos | Gemini 3 Flash (visión, PDF y audio) · Gemini 2.5 Flash (texto y agente de consultas) |
| Base de datos | **Supabase** (PostgreSQL + Storage), accedida por funciones RPC |
| Gráficos | QuickChart |

## Comandos y uso

| Comando o mensaje | Qué hace |
|---|---|
| texto libre, foto, PDF o voz | Registra un gasto o responde una pregunta |
| `/register_spent 5 almuerzo` | Registra un gasto explícitamente |
| `/report [AAAA-MM-DD]` | Gastos de un día por categoría + gráfico de anillo |
| `/resumen` | Últimos 7 días + gráfico de barras diario |
| `/grafico [semana \| AAAA-MM]` | Gráfico de anillo por categoría (por defecto, el mes actual) |
| `/history` | Últimos 10 gastos (⚠️ marca los que están en revisión) |
| `/promedio` | Promedio diario, por compra, por categoría y proyección del mes |
| `/presupuesto` | Barra ▰▱ del total y de cada categoría, "te pasaste en…", lo sin repartir + gráfico |
| `/help`, `/start` | Ayuda |
| "tengo 200" · "comida 80, transporte 40" · "súmale 10 a salud" · "sugerido" · "listo" · "reiniciar" | Crear y repartir el presupuesto del mes |
| `@Gestor_de_gastos_05_bot 12 pizza` (en cualquier chat) | Registrar desde otro chat, completo o compartido 50/50 |

Para el menú del bot, enviar a @BotFather `/setcommands`:

```
help - Ver los comandos disponibles
report - Gastos de una fecha. Ej: /report 2026-11-27
resumen - Resumen de los últimos 7 días
grafico - Gráfico por categoría. Ej: /grafico semana
presupuesto - Cómo vas con tu presupuesto
history - Tus últimos 10 gastos
promedio - Tus promedios de gasto
register_spent - Registrar un gasto. Ej: /register_spent 5 almuerzo
```

## Validación de integridad

El nodo `Validar gasto` aplica estas reglas antes de guardar. Si alguna falla, el gasto se guarda con `estado = revision` y el bot explica el motivo:

| Regla | Si falla |
|---|---|
| `subtotal + IVA − descuento + propina = total` (tolerancia $0,02) | Muestra la diferencia |
| La suma de los artículos cuadra con el subtotal | Muestra la suma |
| `total > 0` | No se registra y pide el monto |
| Categoría dentro del catálogo (Comida, Transporte, Servicios, Salud, Educación, Entretenimiento, Hogar, Compras, Otros) | Se guarda como Otros |
| Fecha real y no futura (si falta, hoy en hora de Ecuador) | Usa la de hoy o avisa |
| En fotos y PDF: comercio leído y buena legibilidad | Pide revisar el comprobante |

## Base de datos

Supabase (PostgreSQL). Scripts en [`database/sql/`](database/sql/), en este orden:

| Archivo | Qué crea |
|---|---|
| `schema.sql` | Tablas, vistas, el bucket privado `comprobantes` y las funciones `registrar_gasto`, `gastos_usuario`, `estado_usuario`, `configurar_presupuesto` |
| `datos_iniciales.sql` | Datos de prueba migrados del Google Sheets original |
| `actualizar_limite_presupuesto.sql` | El presupuesto total como límite y la opción "reiniciar" |
| `fase1_metodo_pago_racha.sql` | `metodo_pago`, gastos compartidos y la función `estadisticas_usuario` |
| `fase2_botones_inline.sql` | Funciones `editar_gasto`, `eliminar_gasto` y `registrar_gasto_inline` (revisan que el gasto sea del usuario) |

```
usuarios (1) ──< transacciones (N) >── (1) categorias
                       │
                       └──< transaccion_items (desglose del ticket)
usuarios (1) ──< presupuesto_mes ──< presupuesto_categoria
```

| Tabla | Columnas principales |
|---|---|
| `usuarios` | `usuario_id` PK, `telegram_user_id` UNIQUE, `nombre`, `username`, `moneda`, `estado` de la conversación |
| `categorias` | `categoria_id` PK, `nombre` UNIQUE, `tipo` (esencial/discrecional), `presupuesto_mensual` (proporción sugerida) |
| `transacciones` | `id` PK, `usuario_id` FK, `categoria_id` FK, `fecha`, `comercio`, `subtotal`, `iva`, `total` (> 0), `fuente` (texto/voz/foto/pdf), `estado`, `validado`, `errores`, `imagen_url`, `metodo_pago`, `compartido`, `parte_usuario` |
| `transaccion_items` | Artículos del ticket: `descripcion`, `cantidad`, `precio_unitario`, `subtotal_item` |
| `presupuesto_mes` | Total del usuario por mes (`YYYY-MM`) |
| `presupuesto_categoria` | Reparto del total por categoría |

Vistas: `v_gastos`, `v_gasto_mensual_categoria`, `v_gasto_diario`, `v_presupuesto_mes`, `v_descuadres`.
RLS está activado y solo la `service_role` (guardada en las credenciales de n8n) puede ejecutar las funciones.

La primera migración desde Google Sheets (`migracion_supabase.sql`, `esquema.md` y los CSV de `origen_sheets/`) se conserva como historial.

## Cómo ejecutarlo

La guía completa está en [`docs/GUIA_PASO_A_PASO.md`](docs/GUIA_PASO_A_PASO.md). En resumen:

1. **Telegram:** crear el bot con @BotFather (`/newbot`). Para el modo inline: `/setinline` y `/setinlinefeedback` → Enabled.
2. **Supabase:** SQL Editor → ejecutar los 5 scripts de [`database/sql/`](database/sql/) en el orden de la tabla anterior.
3. **n8n:** *Workflows → Import from file* → [`workflows/CIAP_final_supabase.json`](workflows/CIAP_final_supabase.json).
4. **Credenciales en n8n:** *Telegram API* (token del bot), *Google Gemini API* y *Supabase API* (Host = Project URL, Service Role Secret = clave `service_role`). Asignarlas a los nodos marcados y, si se usa otro proyecto de Supabase, cambiar `winjzskdqdwupxovmksd` en las URLs de los 9 nodos HTTP.
5. **Settings → Timezone** = `America/Guayaquil` → **Publish**. El *Telegram Trigger* registra el webhook solo.
   - En n8n con Docker hace falta una URL HTTPS pública (ngrok o cloudflared) en `WEBHOOK_URL`.
   - Un bot solo admite **un** webhook: solo debe haber un flujo publicado por bot.

## Alternativas a Gemini para imágenes y audio

El análisis está en [`docs/alternativas_conversion.pdf`](docs/alternativas_conversion.pdf) (fuente LaTeX incluida).

| Formato | Opción propuesta | Alternativas evaluadas |
|---|---|---|
| Imagen y PDF | **OCR.space** (OCR clásico por API) | Tesseract, Google Cloud Vision, Azure |
| Voz y audio | **Groq con Whisper** | Vosk, Azure Speech, Google Speech-to-Text |

Gemini se mantiene como ruta principal y de comparación.

## Pruebas

El plan completo está en [`docs/plan_de_pruebas.md`](docs/plan_de_pruebas.md): una **prueba rápida de 10 minutos** (sección 0) y secciones de comandos, texto,
validación, fotos, PDF, voz, consultas, presupuesto, varios usuarios, robustez, botones, modo inline y métricas de evaluación.

| Mensaje | Resultado esperado |
|---|---|
| `almuerzo 6.50` | Gasto guardado en Comida con 3 botones debajo |
| *Método de pago → Crédito* | El mismo mensaje muestra `Pago: Tarjeta de crédito` |
| `tengo 15` → `comida 10, transporte 92` | No lo guarda: "te pasarías por $87.00" |
| `Factura subtotal 10.00 iva 1.50 total 15.00` | ⚠️ En revisión con la diferencia |
| `¿cuánto he gastado este mes?` → `¿y en comida?` | Totales correctos, usando la memoria |
| `@Gestor_de_gastos_05_bot 12 pizza` → 50/50 | Guarda $6.00 como tu parte |

## Estado del proyecto

| Entregable | Estado |
|---|---|
| Registro por texto, voz, foto y PDF con validación de integridad | Implementado y probado |
| Base de datos en Supabase (gastos, artículos, presupuestos, comprobantes en Storage) | Implementado |
| `/report`, `/history`, `/resumen`, `/promedio`, `/grafico`, `/presupuesto` con QuickChart | Implementado y probado |
| Consultas conversacionales con memoria | Implementado y probado |
| Presupuesto mensual con límite y alertas | Implementado y probado |
| Botones para corregir o deshacer un gasto | Implementado y probado |
| Modo inline con gasto compartido 50/50 | Implementado (falta prueba en Telegram) |
| Documento de alternativas a Gemini | Redactado |
| Alternativas a Gemini implementadas (OCR.space, Groq Whisper) | Pendiente |
| Alertas de racha, resumen semanal, Mini App y exportar a Excel | Propuesto en [`docs/arquitectura_evolucion.md`](docs/arquitectura_evolucion.md) |
| Evaluación de 20 a 30 casos · diapositivas y video | Pendiente |

## Estructura del repositorio

```
.
├── README.md
├── database/
│   ├── sql/                        scripts actuales de Supabase (ejecutar en orden)
│   ├── migracion_supabase.sql      primera migración desde Google Sheets (historial)
│   ├── esquema.md                  diccionario de datos de esa primera versión
│   └── origen_sheets/              CSV originales de Google Sheets
├── docs/
│   ├── RESUMEN.md                  resumen corto y cómo compartir
│   ├── plan_de_pruebas.md          todas las pruebas con resultado esperado
│   ├── arquitectura_evolucion.md   arquitectura y fases futuras
│   ├── GUIA_PASO_A_PASO.md         instalación desde cero
│   ├── alternativas_conversion.pdf propuesta de alternativas a Gemini (+ .tex)
│   └── guia_copiloto_gastos.pdf    guía de implementación inicial
└── workflows/
    ├── CIAP_final_supabase.json    flujo actual de n8n (v13)
    └── README.md                   cómo exportar e importar
```

## Seguridad

- **No se suben** tokens de Telegram, claves de Gemini o de Supabase (`service_role`) ni contraseñas. Las credenciales viven solo en n8n; el JSON lleva únicamente su nombre e ID.
- El JSON del flujo se sube sin `pinData` (datos de prueba) y sin `webhookId`; n8n crea uno nuevo al importarlo.
- Las funciones de Supabase que editan o borran un gasto verifican que pertenezca al usuario de Telegram que lo pide.
- RLS activado en todas las tablas; el bucket `comprobantes` es privado.
- No mostrar tokens ni claves en capturas, diapositivas o el video de la demostración.
