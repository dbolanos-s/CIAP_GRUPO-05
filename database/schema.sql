-- Esquema de base de datos (Supabase / PostgreSQL)
-- Bot de gastos por Telegram - Personal Expense Copilot
-- Las tres tablas están en el esquema `public`.

create table public.usuarios (
  telegram_user_id text not null,
  nombre text null,
  username text null,
  fecha_registro timestamp with time zone null default now(),
  constraint usuarios_pkey primary key (telegram_user_id)
) tablespace pg_default;

create table public.transacciones (
  id bigint generated always as identity not null,
  fecha date not null,
  monto numeric not null,
  categoria text null,
  descripcion text null,
  telegram_user_id text not null,
  registrado_en timestamp with time zone null default now(),
  metodo_pago text null,
  constraint transacciones_pkey primary key (id)
) tablespace pg_default;

create table public.presupuestos (
  id bigint generated always as identity not null,
  telegram_user_id text not null,
  categoria text not null,
  monto numeric not null,
  constraint presupuestos_pkey primary key (id)
) tablespace pg_default;

-- Si ya tenías la tabla creada, solo agrega la columna del método de pago:
-- alter table public.transacciones add column if not exists metodo_pago text null;

-- Nota: en `presupuestos`, categoria = 'total' guarda el tope de todo el mes.

-- Índices opcionales (el flujo filtra siempre por telegram_user_id)
-- create index if not exists idx_transacciones_user_fecha on public.transacciones (telegram_user_id, fecha);
-- create index if not exists idx_presupuestos_user_cat on public.presupuestos (telegram_user_id, categoria);

-- Relación lógica (NO declarada como FK en la base actual):
--   transacciones.telegram_user_id -> usuarios.telegram_user_id
--   presupuestos.telegram_user_id  -> usuarios.telegram_user_id
-- No se declara FK porque el flujo permite registrar gastos antes de ejecutar /start
-- (la fila de `usuarios` solo se crea con /start). Si quieres integridad referencial,
-- descomenta lo siguiente y asegúrate de crear el usuario antes del primer gasto:
-- alter table public.transacciones add constraint transacciones_usuario_fk
--   foreign key (telegram_user_id) references public.usuarios (telegram_user_id) on delete cascade;
-- alter table public.presupuestos add constraint presupuestos_usuario_fk
--   foreign key (telegram_user_id) references public.usuarios (telegram_user_id) on delete cascade;
