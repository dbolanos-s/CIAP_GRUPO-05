-- =====================================================================
-- Datos iniciales copiados del Google Sheets "Gastos_Bot_Grupo5"
-- Ejecutar DESPUÉS de sql/schema.sql (Supabase > SQL Editor > Run).
-- Las categorías y presupuestos ya se cargan en schema.sql.
-- =====================================================================

-- Usuarios de prueba (en la hoja: telegram_chat_id)
insert into usuarios (usuario_id, telegram_user_id, nombre, username, moneda, creado_en) values
  (1, 111111111, 'Domenica Bolaños', 'dom_test', 'USD', '2026-11-01 09:00:00-05'),
  (2, 222222222, 'Luna Salome', 'salome_test', 'USD', '2026-11-01 09:05:00-05')
on conflict (usuario_id) do nothing;

-- Transacciones
insert into transacciones (id, usuario_id, categoria_id, fecha, comercio, descripcion, subtotal, iva, total,
                           moneda, fuente, estado, validado, errores, imagen_url, registrado_en) values
  (1, 1, (select categoria_id from categorias where nombre = 'Comida'), '2026-11-02', 'Restaurante La Esquina', 'Almuerzo', 3.91, 0.59, 4.5, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-02 13:10:00-05'),
  (2, 1, (select categoria_id from categorias where nombre = 'Comida'), '2026-11-03', 'Supermercado Mi Comisariato', 'Compra semanal', 26.09, 3.91, 30, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-03 18:20:00-05'),
  (3, 1, (select categoria_id from categorias where nombre = 'Transporte'), '2026-11-04', 'Uber', 'Viaje a la universidad', 3, 0, 3, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-04 07:15:00-05'),
  (4, 1, (select categoria_id from categorias where nombre = 'Salud'), '2026-11-05', 'Farmacia Fybeca', 'Medicinas', 12.17, 1.83, 14, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-05 16:40:00-05'),
  (5, 1, (select categoria_id from categorias where nombre = 'Servicios'), '2026-11-06', 'CNEL', 'Pago de luz', 25, 0, 25, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-06 10:00:00-05'),
  (6, 1, (select categoria_id from categorias where nombre = 'Entretenimiento'), '2026-11-08', 'Supercines', 'Entradas de cine', 8.7, 1.3, 10, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-08 20:30:00-05'),
  (7, 1, (select categoria_id from categorias where nombre = 'Educación'), '2026-11-09', 'Librería Universitaria', 'Cuadernos', 6.96, 1.04, 8, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-09 12:05:00-05'),
  (8, 1, (select categoria_id from categorias where nombre = 'Transporte'), '2026-11-10', 'Primax', 'Gasolina', 20, 0, 20, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-10 08:50:00-05'),
  (9, 1, (select categoria_id from categorias where nombre = 'Comida'), '2026-11-11', 'Pizzería Napoli', 'Cena', 13.04, 1.96, 15, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-11 21:00:00-05'),
  (10, 1, (select categoria_id from categorias where nombre = 'Hogar'), '2026-11-12', 'Ferretería El Tornillo', 'Focos', 4.35, 0.65, 5, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-12 17:25:00-05'),
  (11, 1, (select categoria_id from categorias where nombre = 'Compras'), '2026-11-13', 'Tienda Moda Centro', 'Camiseta', 17.39, 2.61, 20, 'USD', 'foto', 'confirmado', true, null, null, '2026-11-13 19:10:00-05'),
  (12, 1, (select categoria_id from categorias where nombre = 'Comida'), '2026-11-14', 'Cafetería Central', 'Café y sánduche', 5, 0.75, 5.5, 'USD', 'foto', 'revision', false, 'subtotal $5.00 + IVA $0.75 = $5.75, pero el total dice $5.50', null, '2026-11-14 10:30:00-05'),
  (13, 2, (select categoria_id from categorias where nombre = 'Transporte'), '2026-11-15', 'Taxi', 'Taxi al centro', 2.5, 0, 2.5, 'USD', 'texto', 'confirmado', true, null, null, '2026-11-15 15:45:00-05')
on conflict (id) do nothing;

-- Artículos de los comprobantes (hoja Items)
insert into transaccion_items (id_item, id_transaccion, descripcion, cantidad, precio_unitario, subtotal_item) values
  (1, 1, 'Almuerzo ejecutivo', 1, 3.91, 3.91),
  (2, 2, 'Arroz 2kg', 2, 1.75, 3.5),
  (3, 2, 'Leche', 4, 1.1, 4.4),
  (4, 2, 'Pollo', 1, 8.19, 8.19),
  (5, 2, 'Frutas variadas', 1, 10, 10),
  (6, 12, 'Café', 2, 1.5, 3),
  (7, 12, 'Sánduche', 1, 2, 2)
on conflict (id_item) do nothing;

-- Que los próximos id que genere el bot continúen después de los importados
select setval(pg_get_serial_sequence('usuarios', 'usuario_id'), (select max(usuario_id) from usuarios));
select setval(pg_get_serial_sequence('transacciones', 'id'), (select max(id) from transacciones));
select setval(pg_get_serial_sequence('transaccion_items', 'id_item'), (select max(id_item) from transaccion_items));

-- Para ver estos datos de prueba desde TU Telegram, reemplaza el id ficticio por el tuyo
-- (lo obtienes escribiendo a @userinfobot) y quita los "--":
-- update usuarios set telegram_user_id = 123456789 where usuario_id = 1;  -- Domenica
-- update usuarios set telegram_user_id = 987654321 where usuario_id = 2;  -- Luna Salome
