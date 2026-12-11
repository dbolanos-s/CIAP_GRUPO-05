-- =====================================================================
-- Personal Expense Copilot (Grupo 5) — esquema relacional para Supabase
-- Basado en el libro de Google Sheets "Gastos_Bot_Grupo5"
-- (hojas Usuarios, Categorias, Transacciones, Items y Resumen).
--
-- Cómo usarlo: Supabase > SQL Editor > New query > pegar todo > Run
-- Se puede volver a ejecutar completo sin perder datos (para aplicar cambios nuevos).
-- Después (opcional) ejecutar sql/datos_iniciales.sql para cargar los datos de la hoja.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. (Solo si el proyecto ya tenía tablas con estos nombres, por ejemplo
--    de una prueba anterior). Ejecuta ESTE BLOQUE SOLO en una query aparte,
--    quitándole los "--", y después ejecuta el resto del archivo.
--    ¡OJO! Borra esas tablas y sus datos.
-- ---------------------------------------------------------------------
-- drop view  if exists v_presupuesto_mes, v_descuadres, v_gasto_diario, v_gasto_mensual_categoria, v_gastos cascade;
-- drop function if exists public.registrar_gasto(jsonb), public.gastos_usuario(bigint) cascade;
-- drop table if exists presupuesto_categoria, presupuesto_mes, transaccion_items, items, transacciones, categorias, usuarios cascade;

-- ---------------------------------------------------------------------
-- 1. Usuarios  (hoja "Usuarios")
--    En la hoja la columna se llamaba telegram_chat_id; el bot guarda el
--    id del usuario de Telegram (en chats privados es el mismo número).
-- ---------------------------------------------------------------------
create table if not exists usuarios (
  usuario_id        bigserial   primary key,
  telegram_user_id  bigint      not null unique,
  nombre            text        not null default 'Sin nombre',
  username          text,
  moneda            char(3)     not null default 'USD',
  creado_en         timestamptz not null default now()
);

-- Estado de la conversación (p. ej. el bot está esperando que el usuario
-- reparta su presupuesto). Caduca sola a los 30 minutos.
alter table usuarios add column if not exists estado       text;
alter table usuarios add column if not exists estado_hasta timestamptz;

-- ---------------------------------------------------------------------
-- 2. Categorías  (hoja "Categorias": categoria, tipo, presupuesto_mensual)
--    presupuesto_mensual se usa como PESO SUGERIDO cuando el usuario pide
--    "repártelo tú"; el presupuesto real de cada usuario está en la sección 4b.
-- ---------------------------------------------------------------------
create table if not exists categorias (
  categoria_id         smallserial   primary key,
  nombre               text          not null unique,
  tipo                 text          not null default 'discrecional'
                                     check (tipo in ('esencial', 'discrecional')),
  presupuesto_mensual  numeric(10,2) not null default 0 check (presupuesto_mensual >= 0),
  color                char(7)       -- color del gráfico de QuickChart
);

insert into categorias (nombre, tipo, presupuesto_mensual, color) values
  ('Comida',          'esencial',     150, '#4e79a7'),
  ('Transporte',      'esencial',      60, '#f28e2b'),
  ('Servicios',       'esencial',      80, '#e15759'),
  ('Salud',           'esencial',      50, '#76b7b2'),
  ('Educación',       'esencial',     100, '#59a14f'),
  ('Entretenimiento', 'discrecional',  40, '#edc948'),
  ('Hogar',           'esencial',      70, '#b07aa1'),
  ('Compras',         'discrecional',  60, '#ff9da7'),
  ('Otros',           'discrecional',  30, '#9c755f')
on conflict (nombre) do update
  set tipo = excluded.tipo,
      presupuesto_mensual = excluded.presupuesto_mensual,
      color = excluded.color;

-- ---------------------------------------------------------------------
-- 3. Transacciones  (hoja "Transacciones")
-- ---------------------------------------------------------------------
create table if not exists transacciones (
  id             bigserial     primary key,
  usuario_id     bigint        not null references usuarios(usuario_id) on delete cascade,
  categoria_id   smallint      not null references categorias(categoria_id),
  fecha          date          not null,
  comercio       text,
  descripcion    text,
  subtotal       numeric(12,2),
  iva            numeric(12,2),
  total          numeric(12,2) not null check (total > 0),
  moneda         char(3)       not null default 'USD',
  fuente         text          not null check (fuente in ('texto', 'voz', 'foto', 'pdf')),
  estado         text          not null default 'confirmado' check (estado in ('confirmado', 'revision')),
  validado       boolean       not null default true,
  errores        text,         -- motivo por el que quedó en revisión (validación de integridad)
  imagen_url     text,         -- ruta del comprobante en Storage (comprobantes/<usuario>/<archivo>) o file_id de Telegram
  registrado_en  timestamptz   not null default now()
);

create index if not exists idx_trans_usuario_fecha on transacciones (usuario_id, fecha);
create index if not exists idx_trans_categoria     on transacciones (categoria_id);

-- ---------------------------------------------------------------------
-- 4. Artículos del comprobante  (hoja "Items")
-- ---------------------------------------------------------------------
create table if not exists transaccion_items (
  id_item          bigserial     primary key,
  id_transaccion   bigint        not null references transacciones(id) on delete cascade,
  descripcion      text,
  cantidad         numeric(10,3) not null default 1,
  precio_unitario  numeric(12,2),
  subtotal_item    numeric(12,2) not null
);

create index if not exists idx_items_transaccion on transaccion_items (id_transaccion);

-- ---------------------------------------------------------------------
-- 4b. Presupuesto PERSONAL de cada usuario, por mes
--     El usuario lo define conversando: "Tengo $200 para este mes",
--     "almuerzo 30", "transporte 40", "sugerido", "listo".
-- ---------------------------------------------------------------------
create table if not exists presupuesto_mes (
  usuario_id      bigint        not null references usuarios(usuario_id) on delete cascade,
  mes             char(7)       not null check (mes ~ '^[0-9]{4}-[0-9]{2}$'),   -- 'YYYY-MM'
  total           numeric(12,2) not null check (total >= 0),
  actualizado_en  timestamptz   not null default now(),
  primary key (usuario_id, mes)
);

create table if not exists presupuesto_categoria (
  usuario_id      bigint        not null references usuarios(usuario_id) on delete cascade,
  mes             char(7)       not null check (mes ~ '^[0-9]{4}-[0-9]{2}$'),
  categoria_id    smallint      not null references categorias(categoria_id),
  monto           numeric(12,2) not null check (monto >= 0),
  actualizado_en  timestamptz   not null default now(),
  primary key (usuario_id, mes, categoria_id)
);

-- ---------------------------------------------------------------------
-- 5. Vistas para reportes y auditoría
-- ---------------------------------------------------------------------
create or replace view v_gastos with (security_invoker = true) as
select t.id, t.usuario_id, u.telegram_user_id, u.nombre as usuario, t.fecha,
       c.nombre as categoria, c.tipo, t.comercio, t.descripcion,
       t.subtotal, t.iva, t.total, t.fuente, t.estado
from transacciones t
join usuarios   u on u.usuario_id   = t.usuario_id
join categorias c on c.categoria_id = t.categoria_id;

create or replace view v_gasto_mensual_categoria with (security_invoker = true) as
select telegram_user_id, usuario, to_char(fecha, 'YYYY-MM') as mes, categoria,
       count(*) as cantidad, sum(total) as total
from v_gastos
group by 1, 2, 3, 4;

create or replace view v_gasto_diario with (security_invoker = true) as
select telegram_user_id, usuario, fecha, count(*) as cantidad, sum(total) as total
from v_gastos
group by 1, 2, 3;

-- Equivalente a la hoja "Resumen": gastado vs presupuesto PERSONAL del mes actual
drop view if exists v_presupuesto_mes;   -- cambió el origen de la columna presupuesto
create view v_presupuesto_mes with (security_invoker = true) as
select u.telegram_user_id, u.nombre as usuario,
       to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM') as mes,
       c.nombre as categoria, c.tipo, coalesce(pc.monto, 0) as presupuesto,
       coalesce(sum(t.total), 0) as gastado,
       round(100 * coalesce(sum(t.total), 0) / nullif(pc.monto, 0), 1) as porcentaje_usado
from usuarios u
cross join categorias c
left join presupuesto_categoria pc
       on pc.usuario_id = u.usuario_id and pc.categoria_id = c.categoria_id
      and pc.mes = to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM')
left join transacciones t
       on t.usuario_id = u.usuario_id
      and t.categoria_id = c.categoria_id
      and to_char(t.fecha, 'YYYY-MM') = to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM')
group by u.telegram_user_id, u.nombre, c.categoria_id, c.nombre, c.tipo, pc.monto
order by u.nombre, c.categoria_id;

-- Gastos marcados en revisión (descuadres de subtotal + IVA, artículos, lectura dudosa)
create or replace view v_descuadres with (security_invoker = true) as
select t.id, t.fecha, u.nombre as usuario, t.comercio, t.subtotal, t.iva, t.total,
       round(coalesce(t.subtotal, 0) + coalesce(t.iva, 0) - t.total, 2) as diferencia,
       (select round(sum(i.subtotal_item), 2) from transaccion_items i where i.id_transaccion = t.id) as suma_items,
       t.errores
from transacciones t
join usuarios u on u.usuario_id = t.usuario_id
where t.estado = 'revision';

-- ---------------------------------------------------------------------
-- 6. Funciones que llama n8n (API REST de Supabase: POST /rest/v1/rpc/...)
-- ---------------------------------------------------------------------

-- Registra un gasto en una sola transacción: crea o actualiza el usuario,
-- inserta el gasto y sus artículos, y devuelve cómo va el presupuesto.
create or replace function public.registrar_gasto(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  v_usuario  bigint;
  v_cat      smallint;
  v_id       bigint;
  v_fecha    date := (p->>'fecha')::date;
  v_gastado  numeric;
  v_pres     numeric;
  v_pres_tot numeric;
  v_gast_tot numeric;
begin
  insert into usuarios (telegram_user_id, nombre, username)
  values ((p->>'telegram_user_id')::bigint,
          coalesce(nullif(p->>'nombre', ''), 'Sin nombre'),
          nullif(p->>'username', ''))
  on conflict (telegram_user_id) do update
    set nombre = excluded.nombre, username = excluded.username
  returning usuario_id into v_usuario;

  select categoria_id into v_cat from categorias where nombre = p->>'categoria';
  if v_cat is null then
    select categoria_id into v_cat from categorias where nombre = 'Otros';
  end if;

  insert into transacciones (usuario_id, categoria_id, fecha, comercio, descripcion,
                             subtotal, iva, total, fuente, estado, validado, errores, imagen_url)
  values (v_usuario, v_cat, v_fecha, p->>'comercio', p->>'descripcion',
          (p->>'subtotal')::numeric, (p->>'iva')::numeric, (p->>'total')::numeric,
          p->>'fuente', p->>'estado', (p->>'validado')::boolean,
          nullif(p->>'errores', ''), nullif(p->>'imagen_url', ''))
  returning id into v_id;

  insert into transaccion_items (id_transaccion, descripcion, cantidad, precio_unitario, subtotal_item)
  select v_id,
         i->>'descripcion',
         coalesce((i->>'cantidad')::numeric, 1),
         (i->>'precio_unitario')::numeric,
         (i->>'importe')::numeric
  from jsonb_array_elements(coalesce(p->'items', '[]'::jsonb)) as i
  where i->>'importe' is not null;

  select coalesce(sum(total), 0) into v_gastado
  from transacciones
  where usuario_id = v_usuario and categoria_id = v_cat
    and date_trunc('month', fecha) = date_trunc('month', v_fecha);

  -- presupuesto personal del usuario para el mes del gasto (null si no lo configuró)
  select monto into v_pres from presupuesto_categoria
  where usuario_id = v_usuario and mes = to_char(v_fecha, 'YYYY-MM') and categoria_id = v_cat;

  select total into v_pres_tot from presupuesto_mes
  where usuario_id = v_usuario and mes = to_char(v_fecha, 'YYYY-MM');

  select coalesce(sum(total), 0) into v_gast_tot from transacciones
  where usuario_id = v_usuario and to_char(fecha, 'YYYY-MM') = to_char(v_fecha, 'YYYY-MM');

  return jsonb_build_object(
    'id', v_id, 'usuario_id', v_usuario,
    'mes', to_char(v_fecha, 'YYYY-MM'),
    'gastado_mes', v_gastado, 'presupuesto', v_pres,
    'presupuesto_total', v_pres_tot, 'gastado_total_mes', v_gast_tot
  );
end;
$$;

-- Devuelve en un solo JSON los gastos del usuario, las categorías con SU
-- presupuesto del mes actual (0 si no lo configuró) y su presupuesto total:
-- {"gastos":[...], "categorias":[...], "presupuesto_total": 200}
create or replace function public.gastos_usuario(p_telegram_user_id bigint)
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'gastos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'fecha', t.fecha, 'total', t.total, 'categoria', c.nombre,
               'comercio', t.comercio, 'descripcion', t.descripcion, 'estado', t.estado)
             order by t.fecha desc, t.id desc)
      from transacciones t
      join usuarios   u on u.usuario_id   = t.usuario_id
      join categorias c on c.categoria_id = t.categoria_id
      where u.telegram_user_id = p_telegram_user_id), '[]'::jsonb),
    'categorias', coalesce((
      select jsonb_agg(jsonb_build_object(
               'nombre', c.nombre, 'tipo', c.tipo, 'presupuesto_mensual', coalesce(pc.monto, 0))
             order by c.categoria_id)
      from categorias c
      left join presupuesto_categoria pc
             on pc.categoria_id = c.categoria_id
            and pc.mes = to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM')
            and pc.usuario_id = (select usuario_id from usuarios where telegram_user_id = p_telegram_user_id)
    ), '[]'::jsonb),
    'presupuesto_total', (
      select pm.total from presupuesto_mes pm
      join usuarios u on u.usuario_id = pm.usuario_id
      where u.telegram_user_id = p_telegram_user_id
        and pm.mes = to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM'))
  );
$$;

-- Resumen del presupuesto personal de un usuario en un mes
create or replace function public.resumen_presupuesto(p_usuario bigint, p_mes text)
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'mes', p_mes,
    'total', (select total from presupuesto_mes where usuario_id = p_usuario and mes = p_mes),
    'asignado', coalesce((select sum(monto) from presupuesto_categoria
                          where usuario_id = p_usuario and mes = p_mes), 0),
    'gastado_total', coalesce((select sum(total) from transacciones
                               where usuario_id = p_usuario and to_char(fecha, 'YYYY-MM') = p_mes), 0),
    'categorias', coalesce((
      select jsonb_agg(jsonb_build_object(
               'categoria', c.nombre, 'monto', pc.monto,
               'gastado', coalesce((select sum(t.total) from transacciones t
                                    where t.usuario_id = p_usuario and t.categoria_id = pc.categoria_id
                                      and to_char(t.fecha, 'YYYY-MM') = p_mes), 0))
             order by pc.monto desc)
      from presupuesto_categoria pc
      join categorias c on c.categoria_id = pc.categoria_id
      where pc.usuario_id = p_usuario and pc.mes = p_mes), '[]'::jsonb)
  );
$$;

-- Define o ajusta el presupuesto personal. Recibe:
-- {telegram_user_id, nombre, username, mes?, total?, asignaciones:[{categoria, monto, operacion: fijar|sumar}],
--  sugerido?: reparte lo que falta según categorias.presupuesto_mensual, terminar?: cierra la conversación,
--  continuar?: false si es un ajuste suelto y no hay que seguir preguntando cómo repartir,
--  reiniciar?: borra el reparto del mes}
-- El total es un límite: si las asignaciones lo superan, no se guardan y se devuelve rechazado = true.
create or replace function public.configurar_presupuesto(p jsonb)
returns jsonb
language plpgsql
as $$
declare
  v_usuario   bigint;
  v_mes       char(7) := coalesce(nullif(p->>'mes', ''), to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM'));
  v_total     numeric := (p->>'total')::numeric;
  v_tot_act   numeric;
  v_asig      numeric;
  v_reparto   boolean := false;
  v_rechazado boolean := false;   -- el reparto pedido pasaba del total: no se guardó
  v_intentado numeric;            -- cuánto habría quedado repartido
  v_excedido  boolean := false;   -- lo repartido supera el total (p. ej. bajó el total)
  v_cat       smallint;
  a           jsonb;
begin
  insert into usuarios (telegram_user_id, nombre, username)
  values ((p->>'telegram_user_id')::bigint,
          coalesce(nullif(p->>'nombre', ''), 'Sin nombre'),
          nullif(p->>'username', ''))
  on conflict (telegram_user_id) do update
    set nombre = excluded.nombre, username = excluded.username
  returning usuario_id into v_usuario;

  -- 0) "reiniciar": borra el reparto del mes para empezar de cero
  if coalesce((p->>'reiniciar')::boolean, false) then
    delete from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  end if;

  -- 1) total del mes ("Tengo $200 para este mes"). Es un LÍMITE: el bot nunca lo sube solo.
  if v_total is not null and v_total > 0 then
    insert into presupuesto_mes (usuario_id, mes, total) values (v_usuario, v_mes, v_total)
    on conflict (usuario_id, mes) do update set total = excluded.total, actualizado_en = now();
  end if;

  select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;

  -- 2) montos por categoría ("comida 10, transporte 5", "súmale 3 a transporte").
  --    Si con ellos lo repartido pasaría del total, NO se guarda ninguno (se deshace el bloque).
  if jsonb_array_length(coalesce(p->'asignaciones', '[]'::jsonb)) > 0 then
  begin
  for a in select * from jsonb_array_elements(coalesce(p->'asignaciones', '[]'::jsonb)) loop
    select categoria_id into v_cat from categorias where nombre = a->>'categoria';
    continue when v_cat is null or (a->>'monto') is null;
    if coalesce(a->>'operacion', 'fijar') = 'sumar' then
      -- "súmale 10 a transporte" (+10) o "quítale 5 a comida" (-5); nunca baja de 0
      update presupuesto_categoria
         set monto = greatest(0, monto + (a->>'monto')::numeric), actualizado_en = now()
       where usuario_id = v_usuario and mes = v_mes and categoria_id = v_cat;
      if not found then
        insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
        values (v_usuario, v_mes, v_cat, greatest(0, (a->>'monto')::numeric));
      end if;
    else
      insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
      values (v_usuario, v_mes, v_cat, greatest(0, (a->>'monto')::numeric))
      on conflict (usuario_id, mes, categoria_id) do update
        set monto = excluded.monto, actualizado_en = now();
    end if;
  end loop;

  select coalesce(sum(monto), 0) into v_intentado
  from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  if v_tot_act is not null and v_intentado > v_tot_act + 0.004 then
    raise exception 'excede_presupuesto';     -- deshace solo este bloque
  end if;
  exception when raise_exception then
    v_rechazado := true;
  end;
  end if;

  -- 3) "sugerido": reparte lo que falta entre las categorías sin monto
  if coalesce((p->>'sugerido')::boolean, false) then
    select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;
    select coalesce(sum(monto), 0) into v_asig from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
    if v_tot_act is not null and v_tot_act > v_asig then
      insert into presupuesto_categoria (usuario_id, mes, categoria_id, monto)
      select v_usuario, v_mes, c.categoria_id,
             round((v_tot_act - v_asig) * c.presupuesto_mensual / sum(c.presupuesto_mensual) over (), 2)
      from categorias c
      where c.presupuesto_mensual > 0
        and not exists (select 1 from presupuesto_categoria x
                        where x.usuario_id = v_usuario and x.mes = v_mes and x.categoria_id = c.categoria_id);
    end if;
  end if;

  -- 4) solo si NUNCA dio un total, el total pasa a ser lo que repartió
  select coalesce(sum(monto), 0) into v_asig from presupuesto_categoria where usuario_id = v_usuario and mes = v_mes;
  select total into v_tot_act from presupuesto_mes where usuario_id = v_usuario and mes = v_mes;
  if v_asig > 0 and v_tot_act is null then
    insert into presupuesto_mes (usuario_id, mes, total) values (v_usuario, v_mes, v_asig);
    v_tot_act := v_asig;
  end if;
  v_excedido := v_tot_act is not null and v_asig > v_tot_act + 0.004;   -- p. ej. bajó el total

  -- 5) ¿sigue la conversación de reparto? (falta repartir, se pasó o se rechazó, y no dijo "listo")
  v_reparto := coalesce((p->>'continuar')::boolean, true)
               and not coalesce((p->>'terminar')::boolean, false)
               and v_tot_act is not null
               and (v_asig < v_tot_act - 0.004 or v_excedido or v_rechazado);
  update usuarios
     set estado       = case when v_reparto then 'repartiendo_presupuesto' end,
         estado_hasta = case when v_reparto then now() + interval '30 minutes' end
   where usuario_id = v_usuario;

  return public.resumen_presupuesto(v_usuario, v_mes)
         || jsonb_build_object('en_reparto', v_reparto, 'rechazado', v_rechazado,
                               'intentado', v_intentado, 'excedido', v_excedido);
end;
$$;

-- Estado de la conversación + presupuesto del mes actual (lo consulta n8n antes de interpretar cada texto)
create or replace function public.estado_usuario(p_telegram_user_id bigint)
returns jsonb
language sql
stable
as $$
  select coalesce(
    (select jsonb_build_object('estado', case when u.estado_hasta > now() then u.estado end)
            || public.resumen_presupuesto(u.usuario_id, to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM'))
       from usuarios u where u.telegram_user_id = p_telegram_user_id),
    jsonb_build_object('estado', null, 'total', null, 'asignado', 0, 'categorias', '[]'::jsonb,
                       'mes', to_char((now() at time zone 'America/Guayaquil')::date, 'YYYY-MM')));
$$;

-- ---------------------------------------------------------------------
-- 7. Seguridad: solo n8n (con la clave service_role) puede leer y escribir
-- ---------------------------------------------------------------------
alter table usuarios          enable row level security;
alter table categorias        enable row level security;
alter table transacciones     enable row level security;
alter table transaccion_items enable row level security;
alter table presupuesto_mes       enable row level security;
alter table presupuesto_categoria enable row level security;

revoke all on v_gastos, v_gasto_mensual_categoria, v_gasto_diario, v_presupuesto_mes, v_descuadres
  from anon, authenticated;

-- Los proyectos nuevos de Supabase ya no dan permisos automáticos sobre las
-- tablas creadas por SQL: se los damos explícitamente a service_role (n8n).
grant usage on schema public to service_role;
grant select, insert, update, delete
  on usuarios, categorias, transacciones, transaccion_items,
     presupuesto_mes, presupuesto_categoria to service_role;
grant usage, select on all sequences in schema public to service_role;
grant select on v_gastos, v_gasto_mensual_categoria, v_gasto_diario, v_presupuesto_mes, v_descuadres
  to service_role;

revoke execute on function public.registrar_gasto(jsonb) from public, anon, authenticated;
revoke execute on function public.gastos_usuario(bigint) from public, anon, authenticated;
grant  execute on function public.registrar_gasto(jsonb) to service_role;
grant  execute on function public.gastos_usuario(bigint) to service_role;

revoke execute on function public.resumen_presupuesto(bigint, text) from public, anon, authenticated;
revoke execute on function public.configurar_presupuesto(jsonb)      from public, anon, authenticated;
revoke execute on function public.estado_usuario(bigint)              from public, anon, authenticated;
grant  execute on function public.resumen_presupuesto(bigint, text) to service_role;
grant  execute on function public.configurar_presupuesto(jsonb)      to service_role;
grant  execute on function public.estado_usuario(bigint)              to service_role;

-- ---------------------------------------------------------------------
-- 8. Storage: bucket PRIVADO donde n8n guarda las fotos y PDF de los comprobantes
--    (se ven en Supabase > Storage > comprobantes > <telegram_user_id>)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('comprobantes', 'comprobantes', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf'])
on conflict (id) do nothing;

-- Que la API de Supabase recargue las funciones y permisos nuevos
notify pgrst, 'reload schema';
