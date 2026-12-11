# Personal Expense Copilot — resumen (Grupo 5)

Bot de Telegram **@Gestor_de_gastos_05_bot** que registra y analiza gastos personales.
Funciona con **n8n Cloud** (flujo), **Supabase** (base de datos y comprobantes), **Gemini** (lectura de texto, voz, fotos y PDF) y **QuickChart** (gráficos).

## Qué hace

| Función | Cómo se usa |
|---|---|
| Registrar gastos | Texto ("almuerzo 4.50"), nota de voz, foto del ticket o PDF de la factura |
| Validar | Revisa subtotal + IVA = total, suma de artículos, fecha y categoría; si algo no cuadra lo marca "en revisión" |
| Corregir con botones | Debajo de cada gasto: Cambiar categoría · Método de pago · Deshacer (edita el mismo mensaje) |
| Presupuesto | "tengo 200" → se reparte por categoría; el total es un **límite**; avisos al 80 % y al 100 % |
| Reportes | /report, /resumen, /grafico, /history, /promedio, /presupuesto (con gráficos) |
| Preguntas | "¿cuánto gasté este mes?" y seguimientos como "¿y en comida?" (con memoria) |
| Modo inline | En cualquier chat: `@Gestor_de_gastos_05_bot 12 pizza`, con opción 50/50 |

## Últimos cambios

- **v8–v9:** presupuesto como límite, "tengo 15" y "reiniciar", mensajes en lista corta, barras ▰▱.
- **v10:** botones debajo de cada gasto y modo inline 50/50.
- **v11:** arreglo cuando Gemini responde en varias partes ("almuerzo 6.50").
- **v12:** código reescrito en estilo clásico (funciones, if/else, comentarios), sin `?.`, `??` ni ternarios.
- **v13:** notas explicativas en n8n por secciones (① a ⑪) y canvas ordenado.

## Estado (validado el 11/12/2026)

- Flujo publicado (v13): 82 nodos (15 son notas), todos con su credencial y sin conexiones rotas.
- 39 ejecuciones reales en Telegram: 37 correctas; las 2 con error son de las primeras pruebas, ya corregidas.
- Probado en producción con el código nuevo: texto, voz, consultas, /resumen, /presupuesto, reparto y "reiniciar", botones de categoría y método de pago.
- Comparación automática del código viejo vs nuevo: 875 de 875 casos iguales.
- **Falta probar en Telegram:** modo inline y una foto/PDF con la versión nueva (ver [plan_de_pruebas.md](plan_de_pruebas.md), sección 0).

## Archivos

| Carpeta | Contenido |
|---|---|
| [`workflows/CIAP_final_supabase.json`](../workflows/CIAP_final_supabase.json) | El flujo de n8n para importar |
| [`database/sql/`](../database/sql/) | Tablas y funciones de Supabase (ejecutar en el orden de la nota de configuración) |
| [`docs/plan_de_pruebas.md`](plan_de_pruebas.md) | Todas las pruebas con resultado esperado |
| [`docs/arquitectura_evolucion.md`](arquitectura_evolucion.md) | Arquitectura y fases futuras |
| [`docs/GUIA_PASO_A_PASO.md`](GUIA_PASO_A_PASO.md) | Instalación desde cero |

## Cómo compartirlo

1. **Para que alguien lo use:** envíale el enlace **https://t.me/Gestor_de_gastos_05_bot**. Cada persona ve solo sus gastos. No hace falta instalar nada.
2. **Para que alguien vea o copie el proyecto:** comparte el repositorio https://github.com/dbolanos-s/CIAP_GRUPO-05. El `.json` no contiene claves: quien lo importe en su n8n debe crear sus propias credenciales de Telegram, Supabase y Gemini y seguir la nota "⚙️ LEER PRIMERO".
3. **Para trabajar juntos en el mismo flujo:** en n8n → Settings → Users, invita a tus compañeros (según el plan), o en el flujo usa **Share**. Editen de uno en uno y recarguen la página antes de guardar.

**Nunca compartas** el token del bot, la clave `service_role` de Supabase ni la clave de Gemini (tampoco en capturas o en el video).
