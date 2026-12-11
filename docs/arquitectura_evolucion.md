# Evolución del bot: arquitectura y fases

## 1. Punto de partida (lo que ya existe)

| Capa | Tecnología | Detalle |
|---|---|---|
| Orquestación | n8n Cloud (workflow `Personal Expense Copilot - Grupo 5 (final)`) | 58 nodos: Telegram Trigger → ruteo por tipo (texto, voz, foto, PDF, comandos) → Gemini → validación → Supabase → respuesta |
| IA | Gemini | Clasificación de texto, transcripción de voz, lectura de tickets/facturas (visión), agente de consultas con memoria |
| Base de datos | Supabase (Postgres + PostgREST) | `usuarios`, `categorias`, `transacciones`, `transaccion_items`, `presupuesto_mes`, `presupuesto_categoria`; funciones RPC `registrar_gasto`, `gastos_usuario`, `estado_usuario`, `configurar_presupuesto`, `resumen_presupuesto` |
| Archivos | Supabase Storage, bucket privado `comprobantes` | Fotos y PDF de comprobantes |
| Gráficos | QuickChart (URL) | Anillo por categoría, barras diarias, gastado vs presupuesto |

**Ya cubierto del pedido:** registro por voz y foto con Gemini (Paso 3 está hecho en su mayor parte), gráficos al vuelo, alertas de presupuesto.

**Regla de diseño:** la lógica de negocio sigue en Supabase (funciones RPC). n8n solo orquesta. Cada fase se agrega como **rama nueva** del workflow o **workflow aparte**, sin tocar el flujo de registro que ya funciona.

## 2. Organización propuesta

En n8n no hay "archivo principal"; lo que se satura es el lienzo. Se divide en workflows:

```
n8n
├── Personal Expense Copilot (actual)         ← entrada única de Telegram
│     ├── Texto / Voz / Foto / PDF → registrar
│     ├── Comandos (/presupuesto, /grafico, …)
│     ├── [Fase 2] callback_query  → Sub: Confirmación con botones
│     └── [Fase 2] inline_query    → Sub: Modo inline
├── Sub - Confirmación con botones            ← Execute Workflow
├── Sub - Modo inline
├── Sub - Exportar mes (xlsx / pdf)           [Fase 4]
├── Cron - Wrapped del domingo                [Fase 3]
└── Webhook - API Mini App                    [Fase 4] (GET /dashboard)

repo gastos-bot-grupo5/
├── database/sql/        schema.sql + migraciones por fase (fase1_*.sql, …)
├── workflows/  exportaciones JSON de cada workflow
├── miniapp/    [Fase 4] index.html + app.js + styles.css (estático)
├── tools/      scripts que generan/actualizan workflows
└── docs/
```

Telegram solo admite **un webhook por bot**, así que el trigger se queda en el workflow actual y reparte `message`, `callback_query` e `inline_query` a los sub-workflows.

## 3. Fases

### Fase 1 · Base de datos y utilidades visuales — HECHA
- **SQL:** `database/sql/fase1_metodo_pago_racha.sql`
  - `transacciones.metodo_pago` (efectivo, tarjeta_debito, tarjeta_credito, transferencia, otro)
  - `transacciones.compartido`, `parte_usuario` (para 50/50)
  - `estadisticas_usuario(telegram_id)` → racha sin gastos hormiga y promedio por categoría (últimos 90 días)
  - El presupuesto ya existía (`presupuesto_mes`, `presupuesto_categoria`).
- **Visual (ya publicado):** barras Unicode `▰▰▰▱▱` en `/presupuesto`, gráficos de anillo con el total al centro, mensajes de presupuesto en lista.
- **Variables / librerías nuevas:** ninguna.

### Fase 2 · Teclados dinámicos y modo inline
- **Confirmación con botones:** al leer un gasto se guarda como `pendiente` y se responde con un teclado `inline_keyboard`:
  - fila 1: categorías sugeridas · fila 2: método de pago · fila 3: Confirmar / Cancelar
  - Cada botón llega como `callback_query`; el nodo Telegram *Edit Message Text* / *Edit Reply Markup* actualiza el mismo mensaje y *Answer Query* quita el reloj.
  - `callback_data` máx. 64 bytes: usar `c:<id>:<cat>`, `m:<id>:<metodo>`, `ok:<id>`, `x:<id>`.
- **Modo inline:** activar con @BotFather → `/setinline` y `/setinlinefeedback` (para `chosen_inline_result`). `@Gestor_de_gastos_05_bot 12 pizza` devuelve dos tarjetas: "Registrar $12" y "Compartido 50/50 ($6 c/u)".
- **Telegram Trigger:** agregar los updates `callback_query`, `inline_query`, `chosen_inline_result`.
- **SQL:** estado `pendiente` en `transacciones` + funciones `confirmar_gasto`, `cancelar_gasto`.
- **Variables nuevas:** ninguna (usa la credencial de Telegram).

### Fase 3 · IA multimodal, alertas, rachas y Wrapped
- Voz y foto ya funcionan; se cambia el final para mostrar la **tarjeta con botones** de la Fase 2 en vez de guardar directo.
- **Alerta inteligente:** después de `registrar_gasto`, llamar `estadisticas_usuario` y avisar si el gasto supera 2× el promedio de su categoría.
- **Racha:** línea corta en la confirmación, por ejemplo "4 días sin gastos hormiga".
- **Wrapped del domingo:** workflow con *Schedule Trigger* (domingo 19:00, America/Guayaquil) → por cada usuario: total de la semana, categoría principal, consejo breve de Gemini, imagen QuickChart → `sendPhoto` con caption HTML.
- **Variables nuevas:** ninguna (Gemini y Supabase ya están).

### Fase 4 · Mini App y exportación
- **Mini App:** HTML/CSS/JS estático con `telegram-web-app.js`, colores desde `Telegram.WebApp.themeParams`; hosting gratis en GitHub Pages o Netlify (HTTPS obligatorio).
  - Datos: webhook de n8n `GET /dashboard` que **valida `initData`** (HMAC-SHA256 con el token del bot) antes de leer Supabase. Nunca poner la service_role key en el frontend.
  - Botón: @BotFather → `/setmenubutton` con la URL de la app.
- **Exportación:** comando `/exportar` → leer gastos del mes → nodo *Convert to File* (xlsx) → `sendDocument`. PDF opcional con plantilla HTML → servicio de PDF.
- **Variables nuevas:** `MINIAPP_URL`; el token del bot se usa en n8n solo para validar `initData`.

## 4. Seguridad
- Claves (token del bot, service_role de Supabase, Gemini) solo en credenciales de n8n; nunca en el repo, la Mini App, diapositivas ni video.
- La Mini App solo habla con el webhook de n8n, que valida `initData` y filtra por el `user.id` firmado.
