# Plan de pruebas — Personal Expense Copilot (Grupo 5)

Bot: **@Gestor_de_gastos_05_bot** · Fecha de pruebas: ______ · Probado por: ______

Antes de empezar:
- Para ver los datos de ejemplo del Excel desde tu Telegram, ejecuta en Supabase
  `update usuarios set telegram_user_id = <TU_ID> where usuario_id = 1;` (tu id sale en @userinfobot).
- Después de cada prueba revisa en n8n → **Executions** que la ejecución esté en verde y, cuando corresponda, en Supabase → **Table Editor → transacciones** que se creó la fila.
- Marca la columna **OK** con ✅ o ❌ y anota lo que pasó si algo falla.
- Antes de probar, **cierra o recarga** cualquier pestaña del editor de n8n abierta desde antes: si guardas desde una pestaña vieja, se reemplaza el flujo nuevo por uno anterior.

## 0. Prueba rápida (10 minutos, hazla primero)

Si todo esto sale bien, el bot está funcionando; luego sigue con las secciones detalladas.

| # | Envía / haz | Resultado esperado | OK |
|---|---|---|---|
| 0.1 | `/help` | Ayuda con las secciones "Después de guardar" (botones y modo inline) y "/grafico … gráfico de anillo" | |
| 0.2 | `almuerzo 6.50` | "✅ Gasto guardado", línea `Comida: $6.50 · Almuerzo` y **3 botones**: Cambiar categoría · Método de pago · Deshacer | |
| 0.3 | Toca **Método de pago → Crédito** | El **mismo mensaje** se edita y aparece `Pago: Tarjeta de crédito` | |
| 0.4 | Toca **Deshacer → Sí, borrar** | El mensaje cambia a "Gasto borrado" y desaparecen los botones | |
| 0.5 | `tengo 15` (si ya tenías un reparto, envía antes `reiniciar`) | "✅ Tu presupuesto de diciembre: $15.00" y te pregunta cómo repartirlo, con la lista de categorías | |
| 0.6 | `comida 10, transporte 92` | "No lo guardé: te pasarías por $87.00." + "Tu límite: $15.00 · Disponible: $15.00" | |
| 0.7 | `comida 10, transporte 5` | Reparto: Comida $10.00, Transporte $5.00 · Total $15.00 de $15.00 | |
| 0.8 | `/presupuesto` | Barra ▰▱ del total y una por categoría + gráfico gastado vs presupuesto | |
| 0.9 | En **otro chat** escribe `@Gestor_de_gastos_05_bot 12 pizza` | Aparecen 2 tarjetas: "Registrar $12.00 · Pizza" y "Compartido 50/50 · $6.00 cada uno" | |
| 0.10 | Elige la tarjeta 50/50 | En ese chat se envía "Pizza: $12.00 entre 2 → $6.00 cada uno." y en el chat del bot llega "✅ Gasto guardado desde el modo inline" | |
| 0.11 | Foto de un ticket | Gasto guardado con comercio, total y "Comprobante guardado en Supabase." | |
| 0.12 | `hola` | "No entendí 🤔 Puedes registrar un gasto…" | |
| 0.13 | n8n → **Executions** | Todas las ejecuciones de esta prueba en verde | |

---

## 1. Comandos básicos

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 1.1 | `/start` | Mensaje de ayuda con todos los comandos | |
| 1.2 | `/help` | El mismo mensaje de ayuda | |
| 1.3 | `/report` | Gastos de hoy por categoría + gráfico de anillo con el total al centro (o "No tienes gastos registrados el …") | |
| 1.4 | `/report 2026-11-02` | Comida $4.50 (dato del Excel) + gráfico | |
| 1.5 | `/report ayer` | "Usa el formato: /report 2026-11-20 …" | |
| 1.6 | `/history` | Últimos 10 gastos; la Cafetería Central aparece con ⚠️ | |
| 1.7 | `/resumen` | Totales de los últimos 7 días + gráfico de barras diario | |
| 1.8 | `/grafico` | Anillo por categoría del mes actual, con el total al centro | |
| 1.9 | `/grafico semana` | Anillo de los últimos 7 días | |
| 1.10 | `/grafico 2026-11` | Anillo de noviembre: Comida $55.00, Transporte $23.00, Servicios $25.00… (datos del Excel) | |
| 1.11 | `/grafico abc` | "Usa: /grafico, /grafico semana o /grafico 2026-11" | |
| 1.12 | `/promedio` | Gastado del mes, promedio diario, por compra, proyección y por categoría | |
| 1.13 | `/presupuesto` | Barra ▰▱ y % del total; por cada categoría: barra, "$X de $Y · quedan $Z" (o "te pasaste por"); "Te pasaste en: …" si aplica + gráfico gastado vs presupuesto | |
| 1.14 | `/report@Gestor_de_gastos_05_bot` | Igual que `/report` (formato que usa Telegram en grupos) | |
| 1.15 | `/comando_inventado` | "No entendí…" | |
| 1.16 | `/grafico semana` justo después de borrar todos tus gastos de la semana | "No tienes gastos en ese periodo." | |

## 2. Registro por texto

| # | Envía | Esperado: total · categoría · fecha | OK |
|---|---|---|---|
| 2.1 | `Almuerzo $4.50` | $4.50 · Comida · hoy, con los 3 botones debajo | |
| 2.1b | `almuerzo 6.50` | $6.50 · Comida (antes daba "No entendí": comprueba que ya no) | |
| 2.2 | `taxi 3,50 ayer` | $3.50 · Transporte · ayer (coma decimal) | |
| 2.3 | `pagué 25 de luz` | $25.00 · Servicios | |
| 2.4 | `cine 8 dólares el sábado` | $8.00 · Entretenimiento · último sábado | |
| 2.5 | `farmacia 12.40 pastillas` | $12.40 · Salud | |
| 2.6 | `compré 3 cuadernos a 2 dólares cada uno` | **$6.00** (no $3) · Educación | |
| 2.7 | `Netflix 10.99` | $10.99 · Entretenimiento | |
| 2.8 | `focos para la casa 7` | $7.00 · Hogar | |
| 2.9 | `zapatos 45 en el mall` | $45.00 · Compras | |
| 2.10 | `/register_spent 5 almuerzo` | $5.00 · Comida | |
| 2.11 | `/register_spent` (sin nada) | "No entendí…" | |
| 2.12 | `almuerzo` (sin monto) | "No entendí…" (no registra) | |
| 2.13 | `Lunch $5 at Subway` (inglés) | $5.00 · Comida · comercio Subway | |
| 2.14 | `almuerzo 5 el 25 de diciembre de 2027` | Registra pero ⚠️ EN REVISIÓN: fecha futura | |
| 2.15 | `hola` / `gracias` | "No entendí…" | |

## 3. Validación de integridad (descuadres)

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 3.1 | `Factura Supermaxi subtotal 10.00 iva 1.50 total 11.50` | ✅ cuadra | |
| 3.2 | `Factura Supermaxi subtotal 10.00 iva 1.50 total 15.00` | ⚠️ EN REVISIÓN: "subtotal $10.00 + IVA $1.50 = $11.50, pero el total dice $15.00" | |
| 3.3 | `Restaurante subtotal 20 iva 3 propina 2 total 25` | ✅ cuadra (la propina se suma) | |
| 3.4 | `Tienda subtotal 50 descuento 5 iva 6.75 total 51.75` | ✅ cuadra (el descuento se resta) | |
| 3.5 | Foto de un ticket tapando con el dedo parte del total | ⚠️ por baja legibilidad o "No pude leer un total…" | |
| 3.6 | En Supabase: `select * from v_descuadres;` | Aparecen la Cafetería Central y la prueba 3.2 con su diferencia | |

## 4. Fotos de tickets (extracción multimodal)

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 4.1 | Foto nítida de un ticket de supermercado | ✅ comercio, fecha, total; "N artículos… cuadra con el total" | |
| 4.2 | Ticket **arrugado** | Lee bien el total o lo marca ⚠️ | |
| 4.3 | Ticket con **poca luz** | Igual que 4.2 | |
| 4.4 | Ticket **inclinado** / foto de lado | Igual que 4.2 | |
| 4.5 | Factura electrónica del SRI (foto de pantalla o impresa) | Comercio = nombre comercial, total = VALOR TOTAL | |
| 4.6 | Ticket de restaurante con 10 % de servicio | Propina/servicio sumado, cuadra | |
| 4.7 | Ticket con descuento | Cuadra con el descuento | |
| 4.8 | Foto que **no** es un ticket (una selfie, un paisaje) | "No pude leer un total en ese comprobante…" | |
| 4.9 | Foto con texto al pie (caption) | Se procesa igual como ticket | |
| 4.10 | Foto enviada **como archivo** (📎 → Archivo, sin comprimir) | Se procesa igual que una foto | |
| 4.11 | En Supabase: `select * from transaccion_items order by id_item desc;` | Aparecen los artículos con cantidad, precio unitario y subtotal | |
| 4.12 | Supabase → **Storage → comprobantes → (tu id)** | Está la foto del ticket; en `transacciones.imagen_url` aparece `comprobantes/...` y el bot dijo "Comprobante guardado en Supabase." | |

## 5. PDF

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 5.1 | PDF de una factura electrónica (RIDE del SRI) | ✅ registrado; en Supabase `fuente = pdf` | |
| 5.2 | PDF que no es factura (un deber, un sílabo) | "No pude leer un total en ese comprobante…" | |
| 5.3 | Un archivo Word o Excel | "Solo puedo procesar mensajes de texto, fotos de tickets, PDF y notas de voz" | |

## 6. Voz y audio

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 6.1 | 🎤 "pagué veinte dólares de internet" | $20.00 · Servicios · `fuente = voz` | |
| 6.2 | 🎤 "gasté cuatro cincuenta en almuerzo ayer" | $4.50 · Comida · ayer | |
| 6.3 | 🎤 "¿cuánto gasté esta semana?" | Responde la consulta (no registra un gasto) | |
| 6.4 | Archivo de audio .mp3 con un gasto dictado | Igual que 6.1 | |
| 6.5 | 🎤 Nota de voz con ruido o en silencio | "No entendí…" | |

## 7. Consultas conversacionales con memoria

Hazlas **en este orden** en la misma conversación:

| # | Pregunta | Resultado esperado | OK |
|---|---|---|---|
| 7.1 | `¿Cuánto he gastado este mes?` | Total del mes (comparar con `/promedio`) | |
| 7.2 | `¿y cuánto de eso fue en comida?` | Solo Comida **del mes** (usa la memoria) | |
| 7.3 | `¿y en transporte?` | Solo Transporte del mes | |
| 7.4 | `¿Cuánto gasté hoy?` | Total de hoy | |
| 7.5 | `¿y la semana pasada?` | Total de lunes a domingo de la semana anterior | |
| 7.6 | `¿En qué categoría gasto más?` | La categoría con mayor total del mes | |
| 7.7 | `¿Cuánto me queda de presupuesto en comida?` | $150 − lo gastado en Comida este mes | |
| 7.8 | `¿Me pasé de algún presupuesto?` | Lista de categorías ≥ 100 % o "no" | |
| 7.9 | `¿Cuánto gasté en noviembre?` | $160.00 para el usuario 1 del Excel (Comida $55, Servicios $25, Transporte $23, Compras $20, Salud $14, Entretenimiento $10, Educación $8, Hogar $5) | |
| 7.10 | `¿Cuál fue mi último gasto?` | El último registrado | |
| 7.11 | `¿Cuál es la capital de Francia?` | "No entendí…" (no responde temas ajenos) | |

**Verificar precisión:** compara 7.1 y 7.2 con el resultado de
`select * from v_gasto_mensual_categoria where telegram_user_id = <TU_ID>;`

## 8. Presupuestos (el total es un límite)

Haz estas pruebas en orden, en el mismo día.

| # | Envía | Resultado esperado | OK |
|---|---|---|---|
| 8.1 | Sin presupuesto: `/presupuesto` | "Aún no tienes presupuesto para diciembre 2026." y cómo crearlo | |
| 8.2 | Sin presupuesto: `Almuerzo $4.50` | Gasto guardado + "Aún no tienes presupuesto para diciembre. Escríbeme, por ejemplo: "Tengo $200 para este mes"." | |
| 8.3 | `tengo 15` | "✅ Tu presupuesto de diciembre: $15.00", "¿Cómo lo repartes?", ejemplo `comida 10, transporte 5`, lista de **Categorías** y las opciones "sugerido" / "listo" | |
| 8.4 | `cuento con 50` / `Tengo $200 para este mes` | Igual que 8.3 con $50 / $200 (siempre se reconoce, no da "No entendí") | |
| 8.5 | (con total $15) `comida 10, transporte 92` | **No lo guardé**: "te pasarías por $87.00" + "Tu límite: $15.00 · Disponible: …" + "Prueba con montos más bajos" | |
| 8.6 | `comida 10` | Reparto: Comida $10.00 · "Te quedan $5.00. ¿A qué categoría van?" | |
| 8.7 | `almuerzo 3` (aún repartiendo) | Lo toma como **presupuesto** de Comida, no como gasto | |
| 8.8 | `gasté 2 en taxi` (aún repartiendo) | Lo registra como **gasto** (tiene verbo de gasto) | |
| 8.9 | `sugerido` | "✅ Repartí lo que faltaba" y reparte el resto entre las demás categorías | |
| 8.10 | `súmale 2 a transporte` cuando ya está todo repartido | No lo guarda: te pasarías del límite | |
| 8.11 | `reiniciar` | "✅ Reparto borrado. Tu presupuesto de diciembre: $15.00" y vuelve a preguntar cómo repartir | |
| 8.12 | `comida 10, transporte 5` → `listo` | "Repartiste todo tu presupuesto." + "Usa /presupuesto para ver cómo vas." | |
| 8.13 | Registra gastos de Comida hasta pasar el 80 % de su presupuesto | En el gasto: "Presupuesto de Comida en diciembre: $X de $10.00 (8X%)." + "Atención: te quedan solo $Y." | |
| 8.14 | Registra otro gasto de Comida hasta pasar el 100 % | "Te pasaste por $X." y la línea "Total de diciembre: $X de $15.00. …" | |
| 8.15 | Gasto en una categoría sin presupuesto (`cine 4`) | "Entretenimiento no tiene presupuesto asignado este mes." + línea del total | |
| 8.16 | `/presupuesto` | Barras ▰▱, "Te pasaste en: Comida." y el ejemplo "Para cambiarlo" | |
| 8.17 | `¿cuánto me queda de presupuesto en comida?` | El agente responde con tu monto personal | |
| 8.18 | Otro usuario: `/presupuesto` | No ve el presupuesto del primero | |
| 8.19 | Supabase: `select * from presupuesto_categoria;` y `select * from v_presupuesto_mes;` | Mismos números que el bot; la suma de categorías nunca supera el total | |

## 9. Varios usuarios

| # | Acción | Resultado esperado | OK |
|---|---|---|---|
| 9.1 | Una compañera escribe `Almuerzo $3` al bot | Se crea un usuario nuevo en `usuarios` | |
| 9.2 | Ella envía `/history` | Ve **solo** sus gastos, no los tuyos | |
| 9.3 | Tú envías `/history` | No ves el gasto de ella | |

## 10. Robustez

| # | Acción | Resultado esperado | OK |
|---|---|---|---|
| 10.1 | Enviar 3 gastos seguidos rápido | Los 3 se registran, ids distintos | |
| 10.2 | Sticker, GIF, ubicación o contacto | "Solo puedo procesar…" | |
| 10.3 | Texto muy largo (un párrafo con varios gastos) | Registra uno o responde "No entendí" sin romperse | |
| 10.4 | Mensaje solo con emojis 🍔💵 | "No entendí…" | |
| 10.5 | Pausar Supabase y registrar un gasto (opcional) | "❌ No pude guardar el gasto en la base de datos…" | |

## 11. Botones debajo de cada gasto

Registra primero `almuerzo 4.50` y usa los botones de ese mensaje. Después de cada toque revisa que se edita **el mismo mensaje** (no llega uno nuevo) y que arriba del chat aparece un aviso corto.

| # | Toca | Resultado esperado | OK |
|---|---|---|---|
| 11.1 | **Cambiar categoría** | Aparecen 9 botones de categorías + "← Volver" | |
| 11.2 | **← Volver** | Vuelven los 3 botones originales | |
| 11.3 | **Cambiar categoría → Transporte** | La línea pasa a `Transporte: $4.50 · Almuerzo`, se quitan las líneas de presupuesto viejas y dice "Categoría cambiada a Transporte. Usa /presupuesto para ver cómo vas." Aviso: "Categoría: Transporte" | |
| 11.4 | **Método de pago** | Botones Efectivo · Débito · Crédito · Transferencia · ← Volver | |
| 11.5 | **Método de pago → Efectivo** | Aparece `Pago: Efectivo` debajo de la fecha | |
| 11.6 | **Método de pago → Crédito** (otra vez) | `Pago: Tarjeta de crédito` reemplaza la línea anterior (no se duplica) | |
| 11.7 | **Deshacer** | "¿Seguro? Toca "Sí, borrar" para confirmar." con botones Sí, borrar · No | |
| 11.8 | **No** | Vuelven los 3 botones; el gasto sigue | |
| 11.9 | **Deshacer → Sí, borrar** | "Gasto borrado", la línea del gasto y "Ya no cuenta en tus totales ni en tu presupuesto." Sin botones | |
| 11.10 | Supabase: `select id, categoria_id, metodo_pago from transacciones order by id desc limit 5;` | Después de 11.3 y 11.6: categoría Transporte y `tarjeta_credito`; después de 11.9 la fila ya no existe | |
| 11.11 | `/history` y `/presupuesto` después de 11.9 | El gasto borrado ya no aparece ni suma | |
| 11.12 | Borra un gasto desde Supabase y luego toca un botón de su mensaje | "No pude actualizarlo. Intenta de nuevo." o "Ese gasto ya fue borrado." (no se rompe) | |
| 11.13 | Foto de ticket → botones | Funcionan igual que con texto | |

## 12. Modo inline (`@Gestor_de_gastos_05_bot`)

Requisitos en @BotFather: `/setinline` (activado) y `/setinlinefeedback` → **Enabled**. Prueba en un chat con otra persona o en "Mensajes guardados".

| # | Escribe en otro chat | Resultado esperado | OK |
|---|---|---|---|
| 12.1 | `@Gestor_de_gastos_05_bot` (sin nada más) | Tarjeta "Escribe monto y concepto · Ejemplo: 12 pizza" | |
| 12.2 | `@Gestor_de_gastos_05_bot 12 pizza` | 2 tarjetas: "Registrar $12.00 · Pizza" (Comida) y "Compartido 50/50 · $6.00 cada uno" | |
| 12.3 | Elige **Registrar** | En el chat se envía "Pizza: $12.00"; en el chat del bot llega "✅ Gasto guardado desde el modo inline", `Comida: $12.00 · Pizza`, total del mes y botones | |
| 12.4 | `@Gestor_de_gastos_05_bot 12 pizza` → **Compartido 50/50** | En el chat: "Pizza: $12.00 entre 2 → $6.00 cada uno."; en el bot: `Comida: $6.00 · Pizza` y "Compartido 50/50: total $12.00, tu parte $6.00." | |
| 12.5 | `@Gestor_de_gastos_05_bot pizza 12` | Igual que 13.2 (monto al final) | |
| 12.6 | `@Gestor_de_gastos_05_bot $3,50 taxi` | $3.50 · Transporte | |
| 12.7 | `@Gestor_de_gastos_05_bot netflix 7.99` / `luz 25` | Entretenimiento / Servicios | |
| 12.8 | `@Gestor_de_gastos_05_bot 20` | "Registrar $20.00 · Gasto" (Otros) | |
| 12.9 | `@Gestor_de_gastos_05_bot hola` / `0 nada` | Solo la tarjeta de ayuda (no registra) | |
| 12.10 | Toca los botones del aviso privado de 12.3 | Funcionan como en la sección 11 | |
| 12.11 | Supabase: `select total, compartido, parte_usuario, descripcion from transacciones order by id desc limit 3;` | 12.4: total 6.00, `compartido = true`, `parte_usuario = 6.00`, descripción "(compartido 50/50, total $12.00)" | |

Si no aparecen tarjetas: revisa `/setinline`. Si aparecen pero no llega el aviso privado: revisa `/setinlinefeedback` y que hayas enviado `/start` al bot alguna vez.

## 13. Revisión después del código limpio (v12)

El código se reescribió sin cambiar el comportamiento (875 casos comparados en la computadora). Estas pruebas confirman en Telegram que cada camino sigue funcionando:

| # | Camino | Envía | Resultado esperado | OK |
|---|---|---|---|---|
| 13.1 | Ruteo de texto | `taxi 3,50 ayer` | Gasto guardado con fecha de ayer | |
| 13.2 | Ruteo de comandos | `/report@Gestor_de_gastos_05_bot` | Igual que `/report` | |
| 13.3 | Comando inválido | `/report ayer` | "Usa el formato: /report 2026-11-20 …" | |
| 13.4 | Foto (Foto - descargar) | Foto comprimida de un ticket | Gasto guardado + comprobante en Storage | |
| 13.5 | Imagen como archivo | 📎 → Archivo → foto del ticket | Igual que 14.4 | |
| 13.6 | PDF | Factura PDF | Gasto guardado, `fuente = pdf` | |
| 13.7 | Voz (Voz - descargar) | 🎤 "pagué veinte de internet" | $20.00 · Servicios | |
| 13.8 | Audio | Archivo .mp3 | Igual que 14.7 | |
| 13.9 | No entendido (texto) | `hola` | "No entendí 🤔 Puedes registrar un gasto…" | |
| 13.10 | No entendido (foto) | Selfie o paisaje | "No pude leer un total en ese comprobante 😕…" | |
| 13.11 | Validación | `Factura Supermaxi subtotal 10.00 iva 1.50 total 15.00` | ⚠️ en revisión con el motivo | |
| 13.12 | Consulta | `¿cuánto he gastado este mes?` | Total correcto | |
| 13.13 | /register_spent | `/register_spent 5 almuerzo` | $5.00 · Comida | |
| 13.14 | No soportado | Sticker | "Solo puedo procesar…" | |
| 13.15 | n8n → Executions | — | Ninguna ejecución en rojo; si hay una, abre el nodo en rojo y anota el error | |

---

## 14. Métricas de evaluación (lo que pide el documento)

### a) Precisión de extracción en tickets reales (15–20 tickets de comercios distintos)

| # | Comercio real | Tipo / condición | Total real | Total leído | ¿Comercio OK? | ¿Fecha OK? | ¿Total OK? | ¿Categoría razonable? | ¿Validación correcta? |
|---|---|---|---|---|---|---|---|---|---|
| 1 | | foto nítida | | | | | | | |
| 2 | | arrugado | | | | | | | |
| 3 | | poca luz | | | | | | | |
| 4 | | PDF SRI | | | | | | | |
| … | | | | | | | | | |
| **%** | | | | | | | | | |

### b) Clasificación de texto (20 frases)

| # | Frase | Categoría esperada | Categoría del bot | ¿Razonable? |
|---|---|---|---|---|
| 1 | | | | |
| … | | | | |
| **%** | | | | |

### c) Precisión de las consultas de balance

| # | Pregunta | Respuesta del bot | Valor en Supabase | ¿Coincide? |
|---|---|---|---|---|
| 1 | ¿Cuánto he gastado este mes? | | | |
| 2 | ¿y cuánto de eso fue en comida? | | | |
| 3 | ¿Cuánto gasté la semana pasada? | | | |

---

## Consultas útiles en Supabase (SQL Editor)

```sql
-- Últimos gastos registrados por el bot
select * from v_gastos order by id desc limit 20;

-- Gastos en revisión y por qué
select * from v_descuadres;

-- Totales por mes y categoría (para comparar con las respuestas del bot)
select * from v_gasto_mensual_categoria order by mes desc, total desc;

-- Presupuesto del mes actual
select * from v_presupuesto_mes;

-- Origen de los registros (texto / voz / foto / pdf)
select fuente, count(*), sum(total) from transacciones group by fuente;
```

## Limitaciones conocidas (para mencionar en la presentación)
- La memoria guarda los **últimos 10 mensajes** de cada chat y se reinicia si n8n se reinicia.
- El agente recibe el detalle de los **últimos 15 gastos** y los totales por día (31 días), semana, mes y categoría. Preguntas por un comercio específico de hace meses pueden no ser exactas: para eso está `/history` o Supabase.
- El plan de prueba de n8n Cloud permite **1000 ejecuciones** (cada mensaje al bot = 1 ejecución) y dura 14 días.
- El plan gratuito de Gemini tiene un límite de solicitudes por minuto. Si se envían muchos tickets seguidos, puede responder con error 429: esperar un minuto.
