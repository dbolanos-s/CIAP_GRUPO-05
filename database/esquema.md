# Esquema relacional (Supabase / PostgreSQL)

> **Versión inicial** (migración desde Google Sheets). El esquema que usa el bot hoy, con presupuestos, botones y modo inline, está en [`sql/schema.sql`](sql/schema.sql) y las migraciones de [`sql/`](sql/). El README resume las tablas actuales.

Convertido desde las pestañas de Google Sheets `Usuarios`, `Categorias`, `Transacciones`, `Items` y `Resumen`.
Script único: [`migracion_supabase.sql`](migracion_supabase.sql). Los CSV originales están en [`origen_sheets/`](origen_sheets/).

## Relaciones

| Relación | Cardinalidad | Clave foránea |
|---|---|---|
| `usuarios` → `transacciones` | 1 a N | `transacciones.usuario_id` → `usuarios.usuario_id` |
| `categorias` → `transacciones` | 1 a N | `transacciones.categoria` → `categorias.categoria` |
| `transacciones` → `items` | 1 a N | `items.id_transaccion` → `transacciones.id` (`ON DELETE CASCADE`) |

## Diccionario de datos

### `usuarios`

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `usuario_id` | INTEGER | PK, identidad | Identificador interno |
| `telegram_user_id` | BIGINT | NOT NULL, UNIQUE | Id del usuario en Telegram (`message.from.id`). Identifica a la persona aunque borre el chat |
| `nombre` | TEXT | | Nombre del perfil de Telegram |
| `username` | TEXT | | Usuario de Telegram, si lo tiene |
| `moneda` | CHAR(3) | NOT NULL, por defecto `USD` | Moneda del usuario |
| `creado_en` | TIMESTAMP | NOT NULL | Primer registro |

### `categorias`

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `categoria` | TEXT | PK | Nombre de la categoría |
| `tipo` | TEXT | `esencial` o `discrecional` | Naturaleza del gasto |
| `presupuesto_mensual` | NUMERIC(10,2) | `>= 0` | Presupuesto mensual de referencia |

### `transacciones`

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `id` | INTEGER | PK, identidad | Consecutivo del gasto |
| `fecha` | DATE | NOT NULL | Fecha del gasto |
| `usuario_id` | INTEGER | FK, NOT NULL | Dueño del gasto |
| `comercio` | TEXT | | Establecimiento |
| `descripcion` | TEXT | | Detalle |
| `categoria` | TEXT | FK, NOT NULL | Categoría del gasto |
| `subtotal` | NUMERIC(10,2) | | Base sin IVA |
| `iva` | NUMERIC(10,2) | | IVA |
| `total` | NUMERIC(10,2) | NOT NULL, `> 0` | Total pagado |
| `moneda` | CHAR(3) | NOT NULL, `USD` | Moneda |
| `fuente` | TEXT | `texto`, `foto` o `voz` | Cómo llegó el gasto |
| `estado` | TEXT | NOT NULL, `confirmado` o `revision` | Resultado de la validación |
| `validado` | BOOLEAN | NOT NULL | `TRUE` si pasó todas las reglas |
| `imagen_url` | TEXT | | Enlace a la imagen del comprobante |
| `registrado_en` | TIMESTAMP | NOT NULL | Momento del registro |

### `items`

| Columna | Tipo | Restricciones | Descripción |
|---|---|---|---|
| `id_item` | INTEGER | PK, identidad | Identificador del ítem |
| `id_transaccion` | INTEGER | FK, NOT NULL | Gasto al que pertenece |
| `descripcion` | TEXT | | Producto |
| `cantidad` | NUMERIC(10,2) | `> 0` | Unidades |
| `precio_unitario` | NUMERIC(10,2) | `>= 0` | Precio por unidad |
| `subtotal_item` | NUMERIC(10,2) | `>= 0` | Cantidad por precio |

### Vistas

| Vista | Reemplaza | Contenido |
|---|---|---|
| `resumen_mensual` | Pestaña `Resumen` | Por mes y categoría: gastado, presupuesto y porcentaje usado |
| `resumen_usuario_categoria` | *(nueva)* | Por usuario y categoría: cantidad de gastos, total y promedio |

## Notas de la migración

- Las hojas usaban **coma decimal** (`"3,91"`). El script ya trae los números con punto, por eso no se deben importar los CSV directamente.
- Después de cargar los ids a mano, el script ajusta los contadores (`setval`) para que el siguiente registro reciba `id` 24.
- La sección 0 del script borra y recrea las tablas: usarla solo en la primera carga.
- Row Level Security está activado **sin políticas**: solo accede la clave `service_role` o la conexión directa de Postgres.

## Consultas de verificación

```sql
-- Conteos y total (esperado: 2, 9, 23, 7 y 268.50)
SELECT
  (SELECT count(*) FROM usuarios)        AS usuarios,
  (SELECT count(*) FROM categorias)      AS categorias,
  (SELECT count(*) FROM transacciones)   AS transacciones,
  (SELECT count(*) FROM items)           AS items,
  (SELECT sum(total) FROM transacciones) AS suma_total;

-- Presupuesto contra gastado
SELECT * FROM resumen_mensual ORDER BY pct_usado DESC;

-- Ítems contra subtotal de la transacción
SELECT t.id, t.subtotal, sum(i.subtotal_item) AS suma_items,
       (t.subtotal = sum(i.subtotal_item)) AS cuadra
FROM transacciones t JOIN items i ON i.id_transaccion = t.id
GROUP BY t.id, t.subtotal ORDER BY t.id;

-- Historial de un usuario
SELECT fecha, comercio, categoria, total
FROM transacciones WHERE usuario_id = 1 ORDER BY id DESC LIMIT 10;

-- Reporte de una fecha
SELECT categoria, sum(total) AS total, count(*) AS gastos
FROM transacciones WHERE usuario_id = 1 AND fecha = '2026-11-27'
GROUP BY categoria;
```
